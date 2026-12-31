package com.omninest.modules.backdrop.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.argThat;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.modules.media.support.TestTempStagingPort;
import com.omninest.modules.video.service.VideoProcessExecutor;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.util.List;
import java.util.Optional;
import org.junit.jupiter.api.Test;

/**
 * 背景视频首帧抽帧与编码探测回归测试。
 *
 * @author OmniNest
 */
class BackdropVideoThumbnailExtractorTest {

    @Test
    void extractFirstFrameSkipsZeroFallbackWhenFirstAttemptTimedOut() throws Exception {
        VideoProcessExecutor executor = mock(VideoProcessExecutor.class);
        TestTempStagingPort stagingPort = new TestTempStagingPort();
        Path video = Files.createTempFile("backdrop-timeout-", ".mp4");
        try {
            Files.write(video, new byte[]{0, 1, 2, 3});
            when(executor.execute(List.of("ffmpeg", "-version"), Duration.ofSeconds(10)))
                    .thenReturn(new VideoProcessExecutor.Result(0, "ffmpeg version", false, false));
            when(executor.execute(argThat(cmd -> cmd.contains("00:00:01")), any(Duration.class)))
                    .thenReturn(new VideoProcessExecutor.Result(-1, "", true, false));

            BackdropVideoThumbnailExtractor extractor = new BackdropVideoThumbnailExtractor(executor, stagingPort);
            Optional<Path> frame = extractor.extractFirstFrame(video, Duration.ofSeconds(30));

            assertThat(frame).isEmpty();
            verify(executor, times(1)).execute(argThat(cmd -> cmd.contains("00:00:01")), any(Duration.class));
            verify(executor, never()).execute(argThat(cmd -> cmd.contains("00:00:00")), any(Duration.class));
        } finally {
            Files.deleteIfExists(video);
        }
    }

    @Test
    void probeVideoCodecChecksFfprobeIndependentlyFromFfmpeg() throws Exception {
        VideoProcessExecutor executor = mock(VideoProcessExecutor.class);
        TestTempStagingPort stagingPort = new TestTempStagingPort();
        Path video = Files.createTempFile("backdrop-probe-", ".mp4");
        try {
            Files.write(video, new byte[]{0, 1, 2, 3});
            when(executor.execute(List.of("ffprobe", "-version"), Duration.ofSeconds(10)))
                    .thenReturn(new VideoProcessExecutor.Result(0, "ffprobe version", false, false));
            when(executor.execute(argThat(cmd -> cmd.contains("ffprobe") && cmd.contains("-show_entries")), any()))
                    .thenReturn(new VideoProcessExecutor.Result(0, "h264\n", false, false));

            BackdropVideoThumbnailExtractor extractor = new BackdropVideoThumbnailExtractor(executor, stagingPort);
            Optional<String> codec = extractor.probeVideoCodec(video, Duration.ofSeconds(15));

            assertThat(codec).contains("h264");
            verify(executor, never()).execute(List.of("ffmpeg", "-version"), Duration.ofSeconds(10));
        } finally {
            Files.deleteIfExists(video);
        }
    }
}
