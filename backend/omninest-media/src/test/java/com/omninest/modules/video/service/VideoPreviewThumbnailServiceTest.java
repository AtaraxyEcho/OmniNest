package com.omninest.modules.video.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.common.processing.TempStagingPort;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.file.dto.FileDescriptor;
import com.omninest.modules.file.service.FileMetadataQueryService;
import com.omninest.modules.file.service.FileProbeSourceService;
import com.omninest.modules.video.domain.MediaVideoItem;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.mockito.ArgumentCaptor;

/**
 * 影视预览关键帧抽取服务单元测试。
 *
 * @author OmniNest
 */
class VideoPreviewThumbnailServiceTest {

    @TempDir
    Path tempDir;

    private final VideoSourceInputResolver sourceInputResolver = mock(VideoSourceInputResolver.class);
    private final VideoFfmpegRuntime ffmpegRuntime = mock(VideoFfmpegRuntime.class);
    private final VideoProcessExecutor processExecutor = mock(VideoProcessExecutor.class);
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

    private final VideoPreviewThumbnailService service = new VideoPreviewThumbnailService(
            sourceInputResolver,
            ffmpegRuntime,
            processExecutor,
            tempStagingPort
    );

    @Test
    void returnsEmptyWhenFfmpegDisabled() throws Exception {
        when(ffmpegRuntime.isDisabled()).thenReturn(true);

        var result = service.loadOrExtractFrame(videoItem(120), 15);

        assertThat(result).isEmpty();
        verify(processExecutor, never()).execute(anyList(), any());
    }

    @Test
    void extractsAndCachesJpegUsingInputFastSeek() throws Exception {
        when(ffmpegRuntime.isDisabled()).thenReturn(false);
        when(ffmpegRuntime.protocolWhitelist("D:/media/demo.mkv")).thenReturn("file,crypto,data");
        when(sourceInputResolver.resolveLocalInput(any(), any())).thenReturn("D:/media/demo.mkv");
        byte[] fakeJpeg = new byte[] {(byte) 0xFF, (byte) 0xD8, 0x01, (byte) 0xFF, (byte) 0xD9};
        when(processExecutor.execute(anyList(), any())).thenAnswer(invocation -> {
            List<String> command = invocation.getArgument(0);
            Path outputPath = Path.of(command.getLast());
            Files.write(outputPath, fakeJpeg);
            return new VideoProcessExecutor.Result(0, "", false, false);
        });

        MediaVideoItem item = videoItem(180);
        var first = service.loadOrExtractFrame(item, 42);
        var second = service.loadOrExtractFrame(item, 42);

        assertThat(first).isPresent().contains(fakeJpeg);
        assertThat(second).isPresent().contains(fakeJpeg);

        @SuppressWarnings("unchecked")
        ArgumentCaptor<List<String>> cmdCaptor = ArgumentCaptor.forClass(List.class);
        verify(processExecutor).execute(cmdCaptor.capture(), any());
        List<String> cmd = cmdCaptor.getValue();
        int ssIndex = cmd.indexOf("-ss");
        int inputIndex = cmd.indexOf("-i");
        assertThat(ssIndex).isGreaterThan(0);
        assertThat(inputIndex).isGreaterThan(ssIndex);
        assertThat(cmd.get(ssIndex + 1)).isEqualTo("42");
        assertThat(cmd).containsSequence("-f", "matroska");
        assertThat(cmd).containsSequence("-update", "1", "-f", "image2");
    }

    @Test
    void rejectsPlaylistOrUnprobedContainerWithoutRunningFfmpeg() throws Exception {
        when(ffmpegRuntime.isDisabled()).thenReturn(false);
        MediaVideoItem hlsItem = videoItem(180);
        hlsItem.setContainerFormat("hls,applehttp");

        assertThat(service.loadOrExtractFrame(hlsItem, 10)).isEmpty();
        verify(processExecutor, never()).execute(anyList(), any());
    }

    @Test
    void fallsBackToHostProcessInputWhenContainerHttpInputFails() throws Exception {
        when(ffmpegRuntime.isDisabled()).thenReturn(false);
        String containerUrl = "http://omninest-minio:9000/bucket/video.mp4?sig=1";
        String hostUrl = "http://localhost:9000/bucket/video.mp4?sig=2";
        when(ffmpegRuntime.protocolWhitelist(containerUrl)).thenReturn("http,https,tcp,tls");
        when(ffmpegRuntime.protocolWhitelist(hostUrl)).thenReturn("http,https,tcp,tls");
        when(sourceInputResolver.resolveLocalInput(any(), any())).thenReturn(containerUrl);
        when(sourceInputResolver.resolveFallbackProcessInput(any(), any())).thenReturn(hostUrl);

        byte[] fakeJpeg = new byte[] {(byte) 0xFF, (byte) 0xD8, 0x02, (byte) 0xFF, (byte) 0xD9};
        when(processExecutor.execute(anyList(), any())).thenAnswer(invocation -> {
            List<String> command = invocation.getArgument(0);
            int inputIdx = command.indexOf("-i");
            String input = command.get(inputIdx + 1);
            if (containerUrl.equals(input)) {
                return new VideoProcessExecutor.Result(1, "Failed to resolve hostname omninest-minio", false, false);
            }
            Path outputPath = Path.of(command.getLast());
            Files.write(outputPath, fakeJpeg);
            return new VideoProcessExecutor.Result(0, "", false, false);
        });

        var result = service.loadOrExtractFrame(videoItem(180), 42);

        assertThat(result).isPresent().contains(fakeJpeg);
        verify(sourceInputResolver).resolveFallbackProcessInput(any(), any());
    }

    @Test
    void extractsFrameWhenContainerUnprobedWithSafeFileHintAndCleanHeader() throws Exception {
        FileMetadataQueryService metadataService = mock(FileMetadataQueryService.class);
        FileProbeSourceService probeSourceService = mock(FileProbeSourceService.class);
        VideoPreviewThumbnailService fullService = new VideoPreviewThumbnailService(
                sourceInputResolver,
                ffmpegRuntime,
                processExecutor,
                tempStagingPort,
                metadataService,
                probeSourceService
        );
        MediaVideoItem item = videoItem(180);
        item.setContainerFormat(null);

        when(ffmpegRuntime.isDisabled()).thenReturn(false);
        when(metadataService.findOwnedActive(item.getOwnerUserId(), item.getFileNodeId()))
                .thenReturn(Optional.of(fileDescriptor(item, "movie.mkv", "video/x-matroska")));
        when(probeSourceService.readOwnedHeaderBytes(
                item.getOwnerUserId(), item.getFileNodeId(), VideoLiveInputFormats.HEADER_SNIFF_BYTES))
                .thenReturn(Optional.of(new byte[] {0x1A, 0x45, (byte) 0xDF, (byte) 0xA3, 0x01, 0x02}));
        when(sourceInputResolver.resolveLocalInput(any(), any())).thenReturn("D:/media/movie.mkv");
        when(ffmpegRuntime.protocolWhitelist("D:/media/movie.mkv")).thenReturn("file,crypto,data");

        byte[] fakeJpeg = new byte[] {(byte) 0xFF, (byte) 0xD8, 0x03, (byte) 0xFF, (byte) 0xD9};
        when(processExecutor.execute(anyList(), any())).thenAnswer(invocation -> {
            List<String> command = invocation.getArgument(0);
            Files.write(Path.of(command.getLast()), fakeJpeg);
            return new VideoProcessExecutor.Result(0, "", false, false);
        });

        var result = fullService.loadOrExtractFrame(item, 25);

        assertThat(result).isPresent().contains(fakeJpeg);
        @SuppressWarnings("unchecked")
        ArgumentCaptor<List<String>> cmdCaptor = ArgumentCaptor.forClass(List.class);
        verify(processExecutor).execute(cmdCaptor.capture(), any());
        assertThat(cmdCaptor.getValue()).containsSequence("-f", "matroska");
    }

    @Test
    void rejectsUnprobedContainerWhenDisguisedPlaylistHeaderDetected() throws Exception {
        FileMetadataQueryService metadataService = mock(FileMetadataQueryService.class);
        FileProbeSourceService probeSourceService = mock(FileProbeSourceService.class);
        VideoPreviewThumbnailService fullService = new VideoPreviewThumbnailService(
                sourceInputResolver,
                ffmpegRuntime,
                processExecutor,
                tempStagingPort,
                metadataService,
                probeSourceService
        );
        MediaVideoItem item = videoItem(180);
        item.setContainerFormat(null);

        when(ffmpegRuntime.isDisabled()).thenReturn(false);
        when(metadataService.findOwnedActive(item.getOwnerUserId(), item.getFileNodeId()))
                .thenReturn(Optional.of(fileDescriptor(item, "fake.mp4", "video/mp4")));
        when(probeSourceService.readOwnedHeaderBytes(
                item.getOwnerUserId(), item.getFileNodeId(), VideoLiveInputFormats.HEADER_SNIFF_BYTES))
                .thenReturn(Optional.of("#EXTM3U\n#EXT-X-MEDIA\nhttp://169.254.169.254/latest".getBytes(StandardCharsets.UTF_8)));

        assertThat(fullService.loadOrExtractFrame(item, 25)).isEmpty();
        verify(processExecutor, never()).execute(anyList(), any());
    }

    @Test
    void rejectsUnprobedContainerWhenExtensionIsForbiddenOrHeaderUnavailable() throws Exception {
        FileMetadataQueryService metadataService = mock(FileMetadataQueryService.class);
        FileProbeSourceService probeSourceService = mock(FileProbeSourceService.class);
        VideoPreviewThumbnailService fullService = new VideoPreviewThumbnailService(
                sourceInputResolver,
                ffmpegRuntime,
                processExecutor,
                tempStagingPort,
                metadataService,
                probeSourceService
        );
        MediaVideoItem item = videoItem(180);
        item.setContainerFormat(null);

        when(ffmpegRuntime.isDisabled()).thenReturn(false);
        when(metadataService.findOwnedActive(item.getOwnerUserId(), item.getFileNodeId()))
                .thenReturn(Optional.of(fileDescriptor(item, "stream.m3u8", "application/vnd.apple.mpegurl")));

        assertThat(fullService.loadOrExtractFrame(item, 10)).isEmpty();

        when(metadataService.findOwnedActive(item.getOwnerUserId(), item.getFileNodeId()))
                .thenReturn(Optional.of(fileDescriptor(item, "valid.mp4", "video/mp4")));
        when(probeSourceService.readOwnedHeaderBytes(
                item.getOwnerUserId(), item.getFileNodeId(), VideoLiveInputFormats.HEADER_SNIFF_BYTES))
                .thenReturn(Optional.empty());

        assertThat(fullService.loadOrExtractFrame(item, 10)).isEmpty();
        verify(processExecutor, never()).execute(anyList(), any());
    }

    private FileDescriptor fileDescriptor(MediaVideoItem item, String name, String mimeType) {
        return new FileDescriptor(
                item.getFileNodeId(),
                item.getOwnerUserId(),
                null,
                "FILE",
                name,
                "/" + name,
                mimeType,
                1024L,
                null,
                "MANAGED",
                false,
                false,
                SpaceType.PERSONAL,
                item.getOwnerUserId(),
                Instant.now(),
                Instant.now()
        );
    }

    private MediaVideoItem videoItem(int durationSeconds) {
        MediaVideoItem item = new MediaVideoItem();
        item.setId(UUID.fromString("10000000-0000-0000-0000-000000000001"));
        item.setOwnerUserId(UUID.fromString("20000000-0000-0000-0000-000000000002"));
        item.setFileNodeId(UUID.fromString("30000000-0000-0000-0000-000000000003"));
        item.setContainerFormat("matroska,webm");
        item.setDurationSeconds(durationSeconds);
        return item;
    }
}
