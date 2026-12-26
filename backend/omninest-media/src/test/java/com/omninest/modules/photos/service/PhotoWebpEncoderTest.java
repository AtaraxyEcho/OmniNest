package com.omninest.modules.photos.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.util.Base64;
import javax.imageio.ImageIO;
import org.junit.jupiter.api.Test;

/**
 * 验证纯 Java TwelveMonkeys WebP 解码器在类路径上正确注册，且不再加载旧版原生 JNI WebP 写入器。
 *
 * <p>读取侧由 TwelveMonkeys 纯 Java 实现承接，消除旧版 {@code webp-imageio} 原生 libwebp
 * 的内存安全风险与 JDK 25 原生访问告警；写入侧由隔离的 FFmpeg {@code libwebp} 子进程承担。</p>
 *
 * @author OmniNest
 */
class PhotoWebpEncoderTest {

    // 最小合法 1×1 VP8 WebP 图像（Base64），用于验证 TwelveMonkeys 纯 Java 解码链路真实可用。
    private static final byte[] MINIMAL_1X1_WEBP = Base64.getDecoder().decode(
            "UklGRiQAAABXRUJQVlA4IBgAAAAwAQCdASoBAAEAAwA0JaQAA3AA/vuUAAA="
    );

    @Test
    void webpImageReaderShouldBeRegisteredAndDecodeRealWebp() throws Exception {
        assertTrue(ImageIO.getImageReadersByFormatName("webp").hasNext(),
                "缺少纯 Java WebP ImageIO 解码器，上传的 WebP 照片无法生成缩略图");

        BufferedImage decoded = ImageIO.read(new ByteArrayInputStream(MINIMAL_1X1_WEBP));

        assertThat(decoded).isNotNull();
        assertThat(decoded.getWidth()).isEqualTo(1);
        assertThat(decoded.getHeight()).isEqualTo(1);
    }

    @Test
    void nativeJniWebpImageWriterShouldNotBeRegistered() {
        assertFalse(ImageIO.getImageWritersByFormatName("webp").hasNext(),
                "不应在 JVM 内注册原生 JNI WebP ImageIO 写入器，WebP 编码应统一经隔离的 FFmpeg 子进程执行");
    }
}
