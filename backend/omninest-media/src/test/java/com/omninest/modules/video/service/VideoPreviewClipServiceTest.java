package com.omninest.modules.video.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.common.processing.TempStagingPort;
import com.omninest.modules.video.domain.MediaVideoItem;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.attribute.FileTime;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Executor;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.mockito.ArgumentCaptor;

/**
 * 影视悬停 Animated WebP 预览生成与 LRU 缓存测试。
 *
 * @author OmniNest
 */
class VideoPreviewClipServiceTest {

    @TempDir
    Path tempDir;

    private final VideoSourceInputResolver sourceInputResolver = mock(VideoSourceInputResolver.class);
    private final VideoFfmpegRuntime ffmpegRuntime = mock(VideoFfmpegRuntime.class);
    private final VideoProcessExecutor processExecutor = mock(VideoProcessExecutor.class);
    private final Executor directExecutor = Runnable::run;

    private final TempStagingPort tempStagingPort = new TempStagingPort() {
        @Override
        public Path createTempFile(String segment, String prefix, String suffix) {
            try {
                Path dir = ensureDirectory(segment);
                return Files.createTempFile(dir, prefix, suffix);
            } catch (IOException ex) {
                throw new IllegalStateException(ex);
            }
        }

        @Override
        public Path ensureDirectory(String segment) {
            try {
                Path dir = tempDir.resolve(segment);
                Files.createDirectories(dir);
                return dir;
            } catch (IOException ex) {
                throw new IllegalStateException(ex);
            }
        }

        @Override
        public void deleteQuietly(Path path) {
            if (path == null) {
                return;
            }
            try {
                Files.deleteIfExists(path);
            } catch (IOException ignored) {
                // 测试临时目录清理忽略。
            }
        }
    };

    private VideoPreviewClipService newService(long maxCacheBytes) {
        return new VideoPreviewClipService(
                sourceInputResolver,
                ffmpegRuntime,
                processExecutor,
                tempStagingPort,
                directExecutor,
                maxCacheBytes
        );
    }

    @Test
    void skipsWhenAnimatedWebpEncoderUnavailable() throws Exception {
        when(ffmpegRuntime.supportsAnimatedWebp()).thenReturn(false);
        VideoPreviewClipService service = newService(1024 * 1024);

        boolean triggered = service.triggerAsyncGeneration(videoItem(1, 300), 300);

        assertThat(triggered).isFalse();
        verify(processExecutor, never()).execute(anyList(), any());
    }

    @Test
    void generatesMultiSegmentAnimatedWebpWithPerInputProtocolWhitelist() throws Exception {
        when(ffmpegRuntime.supportsAnimatedWebp()).thenReturn(true);
        when(ffmpegRuntime.protocolWhitelist("D:/media/movie.mkv")).thenReturn("file,crypto,data");
        when(sourceInputResolver.resolveLocalInput(any(), any())).thenReturn("D:/media/movie.mkv");
        byte[] fakeWebp = new byte[] {'R', 'I', 'F', 'F', 1, 2, 3, 4};
        when(processExecutor.execute(anyList(), any())).thenAnswer(invocation -> {
            List<String> command = invocation.getArgument(0);
            Files.write(Path.of(command.getLast()), fakeWebp);
            return new VideoProcessExecutor.Result(0, "", false, false);
        });

        VideoPreviewClipService service = newService(1024 * 1024);
        MediaVideoItem item = videoItem(1, 600);

        assertThat(service.triggerAsyncGeneration(item, 600)).isTrue();
        assertThat(service.isClipReady(item)).isTrue();
        assertThat(service.loadCachedClip(item)).isPresent().contains(fakeWebp);

        @SuppressWarnings("unchecked")
        ArgumentCaptor<List<String>> cmdCaptor = ArgumentCaptor.forClass(List.class);
        verify(processExecutor).execute(cmdCaptor.capture(), any());
        List<String> cmd = cmdCaptor.getValue();
        // 3 段输入必须逐个带 -protocol_whitelist，防止后续输入绕过协议限制。
        long whitelistCount = cmd.stream().filter("-protocol_whitelist"::equals).count();
        long inputCount = cmd.stream().filter("-i"::equals).count();
        long demuxerCount = cmd.stream().filter("-f"::equals).count();
        assertThat(inputCount).isEqualTo(3);
        assertThat(whitelistCount).isEqualTo(3);
        assertThat(demuxerCount).isEqualTo(3);
        assertThat(cmd).containsSequence("-c:v", "libwebp_anim");
        assertThat(cmd).contains("-filter_complex");
    }

    @Test
    void rejectsPlaylistContainerWithoutRunningFfmpeg() throws Exception {
        when(ffmpegRuntime.supportsAnimatedWebp()).thenReturn(true);
        VideoPreviewClipService service = newService(1024 * 1024);
        MediaVideoItem hlsItem = videoItem(9, 120);
        hlsItem.setContainerFormat("hls");

        assertThat(service.generateClipNow(hlsItem, 120)).isFalse();
        verify(processExecutor, never()).execute(anyList(), any());
    }

    @Test
    void fallsBackToHostHttpInputWhenContainerEndpointFails() throws Exception {
        when(ffmpegRuntime.supportsAnimatedWebp()).thenReturn(true);
        String containerUrl = "http://omninest-minio:9000/bucket/a.mp4?sig=1";
        String hostUrl = "http://localhost:9000/bucket/a.mp4?sig=2";
        when(ffmpegRuntime.protocolWhitelist(containerUrl)).thenReturn("http,https,tcp,tls");
        when(ffmpegRuntime.protocolWhitelist(hostUrl)).thenReturn("http,https,tcp,tls");
        when(sourceInputResolver.resolveLocalInput(any(), any())).thenReturn(containerUrl);
        when(sourceInputResolver.resolveFallbackProcessInput(any(), any())).thenReturn(hostUrl);

        byte[] fakeWebp = new byte[] {'R', 'I', 'F', 'F', 9, 8, 7};
        when(processExecutor.execute(anyList(), any())).thenAnswer(invocation -> {
            List<String> command = invocation.getArgument(0);
            int idx = command.indexOf("-i");
            if (containerUrl.equals(command.get(idx + 1))) {
                return new VideoProcessExecutor.Result(1, "Failed to resolve hostname omninest-minio", false, false);
            }
            Files.write(Path.of(command.getLast()), fakeWebp);
            return new VideoProcessExecutor.Result(0, "", false, false);
        });

        VideoPreviewClipService service = newService(1024 * 1024);
        MediaVideoItem item = videoItem(2, 10);

        assertThat(service.generateClipNow(item, 10)).isTrue();
        assertThat(service.loadCachedClip(item)).isPresent().contains(fakeWebp);
        verify(sourceInputResolver).resolveFallbackProcessInput(any(), any());
    }

    @Test
    void prunesOldestClipsWhenExceedingMaxCacheBytes() throws Exception {
        when(ffmpegRuntime.supportsAnimatedWebp()).thenReturn(true);
        when(ffmpegRuntime.protocolWhitelist("D:/media/new.mkv")).thenReturn("file,crypto,data");
        when(sourceInputResolver.resolveLocalInput(any(), any())).thenReturn("D:/media/new.mkv");

        Path cacheDir = tempStagingPort.ensureDirectory("video-preview-clips");
        Path oldest = cacheDir.resolve("00000000-0000-0000-0000-000000000001_old.webp");
        Files.write(oldest, new byte[80]);
        Files.setLastModifiedTime(oldest, FileTime.from(Instant.now().minusSeconds(3600)));

        when(processExecutor.execute(anyList(), any())).thenAnswer(invocation -> {
            List<String> command = invocation.getArgument(0);
            Files.write(Path.of(command.getLast()), new byte[80]);
            return new VideoProcessExecutor.Result(0, "", false, false);
        });

        // 上限 100 字节：新写入 80 字节后总计 160 字节，必须淘汰最旧的 80 字节文件。
        VideoPreviewClipService service = newService(100);
        MediaVideoItem fresh = videoItem(3, 12);

        assertThat(service.generateClipNow(fresh, 12)).isTrue();
        assertThat(Files.exists(oldest)).isFalse();
        assertThat(service.isClipReady(fresh)).isTrue();
    }

    private MediaVideoItem videoItem(int seed, int durationSeconds) {
        MediaVideoItem item = new MediaVideoItem();
        item.setId(UUID.fromString(String.format("10000000-0000-0000-0000-%012d", seed)));
        item.setOwnerUserId(UUID.fromString("20000000-0000-0000-0000-000000000001"));
        item.setFileNodeId(UUID.fromString(String.format("30000000-0000-0000-0000-%012d", seed)));
        item.setContainerFormat("matroska,webm");
        item.setDurationSeconds(durationSeconds);
        return item;
    }
}
