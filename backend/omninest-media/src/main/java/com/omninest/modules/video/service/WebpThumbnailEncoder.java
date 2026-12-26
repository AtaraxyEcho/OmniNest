package com.omninest.modules.video.service;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.util.List;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;

/**
 * 基于独立 FFmpeg 子进程的静态 WebP 编码器。
 *
 * <p>用于替代 JVM 内原生 JNI {@code webp-imageio} 编码路径，将 libwebp 原生代码隔离在受控、
 * 有超时的外部子进程中执行，避免原生内存错误波及主 JVM，同时保留现有 {@code thumb.webp}
 * 与壁纸缩略图的 WebP 存储格式兼容。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class WebpThumbnailEncoder {

    private static final Duration ENCODE_TIMEOUT = Duration.ofSeconds(30);
    private static final int MIN_QUALITY = 1;
    private static final int MAX_QUALITY = 100;

    private final VideoFfmpegRuntime ffmpegRuntime;
    private final VideoProcessExecutor processExecutor;

    /**
     * 判断当前运行环境是否具备基于 FFmpeg {@code libwebp} 的 WebP 编码能力。
     *
     * @return FFmpeg 可用且内置 libwebp 编码器时返回 true
     */
    public boolean isAvailable() {
        return ffmpegRuntime.supportsWebp();
    }

    /**
     * 将本地光栅图片编码为静态 WebP 文件。
     *
     * <p>通过 {@link VideoFfmpegRuntime#localCommand} 显式收紧 {@code -protocol_whitelist}
     * 为 {@code file,crypto,data}，仅读取调用方已落盘的受控临时文件，杜绝子进程跟随外部引用出网。</p>
     *
     * @param sourceImage 已缩放的本地中间图片（如 PNG）
     * @param targetWebp 目标 WebP 输出路径
     * @param quality WebP 质量（1-100）
     * @return 编码成功且输出文件非空时返回 true
     */
    public boolean encode(Path sourceImage, Path targetWebp, int quality) {
        if (sourceImage == null || targetWebp == null || !Files.isRegularFile(sourceImage)) {
            return false;
        }
        if (!isAvailable()) {
            return false;
        }
        int clampedQuality = Math.max(MIN_QUALITY, Math.min(MAX_QUALITY, quality));
        List<String> command = ffmpegRuntime.localCommand(
                sourceImage.toAbsolutePath().toString(),
                List.of(
                        "-nostdin",
                        "-frames:v", "1",
                        "-c:v", "libwebp",
                        "-quality", Integer.toString(clampedQuality),
                        targetWebp.toAbsolutePath().toString()
                )
        );
        try {
            VideoProcessExecutor.Result result = processExecutor.execute(command, ENCODE_TIMEOUT);
            if (result.succeeded() && Files.isRegularFile(targetWebp) && Files.size(targetWebp) > 0) {
                return true;
            }
            log.debug("FFmpeg WebP 编码未产生有效输出: exitCode={}", result.exitCode());
            return false;
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
            log.warn("FFmpeg WebP 编码被中断");
            return false;
        } catch (IOException exception) {
            log.warn("FFmpeg WebP 编码执行失败: {}", exception.getMessage());
            return false;
        }
    }
}
