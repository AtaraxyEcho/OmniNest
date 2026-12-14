package com.omninest.modules.file.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.time.Instant;

/**
 * 外部存储文件直览与下载票据数据结构。
 *
 * @author OmniNest
 */
public final class ExternalContentTicketDtos {

    private ExternalContentTicketDtos() {
    }

    /**
     * 申请外部文件直览/下载票据请求。
     *
     * @param path 外部存储内的文件相对路径
     * @param disposition 期望响应方式（{@code inline} 或 {@code attachment}，默认 {@code inline}）
     */
    @Schema(description = "申请外部文件直览或直下票据请求")
    public record CreateExternalContentTicketRequest(
            @NotBlank @Size(max = 2048) String path,
            @Size(max = 24) String disposition
    ) {
    }

    /**
     * 外部文件直览/下载票据响应。
     *
     * @param playbackSessionId 滑动播放会话 ID（供音视频或 PDF 长时间直览期间心跳续约与关闭销毁；Redis 降级时为空）
     * @param contentUrl 内联直览地址（用于视频/音频/图片/PDF/文本预览）
     * @param downloadUrl 附件直下地址（触发浏览器附件下载）
     * @param fileName 文件名
     * @param sizeBytes 文件大小（字节）
     * @param mimeType 推导或探测到的 MIME 类型
     * @param expiresAt 当前票据过期时间
     * @param storageSourceKind 外部存储源类型（{@code S3_EXTERNAL} / {@code RCLONE_EXTERNAL}）
     */
    @Schema(description = "外部文件直览或直下票据")
    public record ExternalContentTicketDto(
            String playbackSessionId,
            String contentUrl,
            String downloadUrl,
            String fileName,
            long sizeBytes,
            String mimeType,
            Instant expiresAt,
            String storageSourceKind
    ) {
    }
}
