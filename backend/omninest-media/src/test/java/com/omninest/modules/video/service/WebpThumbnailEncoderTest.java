package com.omninest.modules.video.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;

/**
 * 隔离 FFmpeg WebP 缩略图编码器单元测试。
 *
 * @author OmniNest
 */
class WebpThumbnailEncoderTest {

    private final VideoProcessExecutor processExecutor = mock(VideoProcessExecutor.class);
    private final VideoFfmpegRuntime ffmpegRuntime = mock(VideoFfmpegRuntime.class);
    private final WebpThumbnailEncoder encoder = new WebpThumbnailEncoder(ffmpegRuntime, processExecutor);

    @Test
    void encodesLocalImageWithProtocolWhitelistAndClampedQuality() throws Exception {
        Path source = Files.createTempFile("webp-src-", ".png");
        Path target = Files.createTempFile("webp-out-", ".webp");
        Files.write(source, new byte[]{1, 2, 3, 4});
        try {
            when(ffmpegRuntime.supportsWebp()).thenReturn(true);
            when(ffmpegRuntime.localCommand(any(), anyList())).thenAnswer(invocation -> {
                String input = invocation.getArgument(0);
                List<String> args = invocation.getArgument(1);
                List<String> command = new ArrayList<>();
                command.add("ffmpeg");
                command.add("-y");
                command.add("-protocol_whitelist");
                command.add("file,crypto,data");
                command.add("-i");
                command.add(input);
                command.addAll(args);
                return command;
            });
            when(processExecutor.execute(anyList(), any(Duration.class))).thenAnswer(invocation -> {
                Files.write(target, new byte[]{'R', 'I', 'F', 'F', 1, 2, 3, 4});
                return new VideoProcessExecutor.Result(0, "", false, false);
            });

            boolean encoded = encoder.encode(source, target, 120);

            assertThat(encoded).isTrue();
            @SuppressWarnings("unchecked")
            ArgumentCaptor<List<String>> commandCaptor = ArgumentCaptor.forClass(List.class);
            verify(processExecutor).execute(commandCaptor.capture(), any(Duration.class));
            List<String> command = commandCaptor.getValue();
            assertThat(command).containsSequence("-protocol_whitelist", "file,crypto,data");
            assertThat(command).containsSequence("-c:v", "libwebp");
            assertThat(command).containsSequence("-quality", "100");
            assertThat(command).contains("-nostdin");
        } finally {
            Files.deleteIfExists(source);
            Files.deleteIfExists(target);
        }
    }

    @Test
    void returnsFalseWhenFfmpegWebpUnavailable() throws Exception {
        Path source = Files.createTempFile("webp-src-", ".png");
        Path target = Files.createTempFile("webp-out-", ".webp");
        Files.write(source, new byte[]{1, 2, 3});
        try {
            when(ffmpegRuntime.supportsWebp()).thenReturn(false);

            assertThat(encoder.encode(source, target, 82)).isFalse();
            verifyNoInteractions(processExecutor);
        } finally {
            Files.deleteIfExists(source);
            Files.deleteIfExists(target);
        }
    }

    @Test
    void clampsNonPositiveQualityToOneAndRejectsMissingInputsOrFailedSubprocess() throws Exception {
        Path source = Files.createTempFile("webp-src-min-", ".png");
        Path target = Files.createTempFile("webp-out-min-", ".webp");
        Files.write(source, new byte[]{1, 2, 3, 4});
        try {
            assertThat(encoder.encode(null, target, 80)).isFalse();
            assertThat(encoder.encode(source, null, 80)).isFalse();
            assertThat(encoder.encode(source.resolveSibling("missing-file.png"), target, 80)).isFalse();
            verifyNoInteractions(processExecutor);

            when(ffmpegRuntime.supportsWebp()).thenReturn(true);
            when(ffmpegRuntime.localCommand(any(), anyList())).thenAnswer(invocation -> {
                List<String> command = new ArrayList<>();
                command.add("ffmpeg");
                command.add("-i");
                command.add(invocation.getArgument(0));
                command.addAll(invocation.getArgument(1));
                return command;
            });
            // 质量 <= 0 时钳制为 1；子进程非零退出码返回 false。
            when(processExecutor.execute(anyList(), any(Duration.class)))
                    .thenReturn(new VideoProcessExecutor.Result(1, "encode error", false, false));

            assertThat(encoder.encode(source, target, -10)).isFalse();
            @SuppressWarnings("unchecked")
            ArgumentCaptor<List<String>> commandCaptor = ArgumentCaptor.forClass(List.class);
            verify(processExecutor).execute(commandCaptor.capture(), any(Duration.class));
            assertThat(commandCaptor.getValue()).containsSequence("-quality", "1");

            // 子进程返回 0 但输出文件为 0 字节时仍视为失败。
            Files.write(target, new byte[0]);
            when(processExecutor.execute(anyList(), any(Duration.class)))
                    .thenReturn(new VideoProcessExecutor.Result(0, "", false, false));
            assertThat(encoder.encode(source, target, 0)).isFalse();
        } finally {
            Files.deleteIfExists(source);
            Files.deleteIfExists(target);
        }
    }
}
