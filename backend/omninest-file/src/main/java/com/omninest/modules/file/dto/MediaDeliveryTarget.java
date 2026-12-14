package com.omninest.modules.file.dto;

import java.net.URI;
import java.time.Instant;
import java.util.Optional;
import org.springframework.core.io.Resource;

/**
 * 媒体与外部文件统一内容分发目标抽象。
 *
 * <p>各 {@code FileContentProvider} 与外部直览服务统一产出此密封类型，
 * 由 {@code ContentDeliveryResponseWriter} 负责统一输出 HTTP 响应（302 预签名直连、
 * Nginx {@code X-Accel-Redirect} 切片缓存、本地 {@code Resource} 或服务端受控 Range 流）。</p>
 *
 * @author OmniNest
 */
public sealed interface MediaDeliveryTarget
        permits MediaDeliveryTarget.LocalResource,
                MediaDeliveryTarget.RedirectUrl,
                MediaDeliveryTarget.InternalAccel,
                MediaDeliveryTarget.StreamRange {

    /**
     * 内容分发上下文，向提供者传递客户端协议与下载模式等协商条件。
     *
     * @param httpsRequest 当前客户端请求是否为 HTTPS（用于避免 HTTPS 页面 302 跳转到 HTTP 触发 Mixed Content）
     * @param attachmentDownload 是否强制以附件下载模式输出
     */
    record DeliveryContext(boolean httpsRequest, boolean attachmentDownload) {

        /** 返回默认的 HTTP 内联上下文。 */
        public static DeliveryContext inline(boolean httpsRequest) {
            return new DeliveryContext(httpsRequest, false);
        }

        /** 返回指定协议与下载模式的上下文。 */
        public static DeliveryContext of(boolean httpsRequest, boolean attachmentDownload) {
            return new DeliveryContext(httpsRequest, attachmentDownload);
        }
    }

    /**
     * 受控 Range 区间打开器；仅在真实 GET 请求时按需打开上游连接，HEAD 请求不会触发上游读流。
     */
    @FunctionalInterface
    interface RangeOpener {

        /**
         * 打开指定字节区间。
         *
         * @param offset 起始偏移（从 0 开始）
         * @param length 请求字节长度（<= 0 表示读至末尾）
         * @return 区间内容流
         */
        Optional<FileContentRange> open(long offset, long length);
    }

    /**
     * 本地磁盘只读资源，交由 Spring Resource 链路处理 Range 与零拷贝传输。
     *
     * @param resource 本地资源对象
     * @param fileName 文件名
     * @param sizeBytes 文件总字节数
     * @param mimeType 媒体类型
     */
    record LocalResource(
            Resource resource,
            String fileName,
            long sizeBytes,
            String mimeType
    ) implements MediaDeliveryTarget {
    }

    /**
     * 302 重定向到对象存储短期预签名直链。
     *
     * @param location 目标预签名 URL
     * @param expiresAt 预签名过期时间
     * @param fileName 文件名
     * @param mimeType 媒体类型
     */
    record RedirectUrl(
            URI location,
            Instant expiresAt,
            String fileName,
            String mimeType,
            long sizeBytes
    ) implements MediaDeliveryTarget {

        /** 兼容未提供文件大小的 4 参构造器。 */
        public RedirectUrl(URI location, Instant expiresAt, String fileName, String mimeType) {
            this(location, expiresAt, fileName, mimeType, -1L);
        }
    }

    /**
     * Nginx {@code X-Accel-Redirect} 内部转发（配合 {@code slice 4m} + {@code proxy_cache}）。
     *
     * @param internalUri Nginx 内部 location 路径（如 {@code /_internal/rclone/[omni-xxx:]/a/b.mkv?v=...}）
     * @param fileName 文件名
     * @param sizeBytes 文件总字节数（仅用于审计/诊断，不得作为响应头写入以免干扰 Nginx slice）
     * @param mimeType 媒体类型
     * @param etag 远端对象 ETag（可为空）
     */
    record InternalAccel(
            String internalUri,
            String fileName,
            long sizeBytes,
            String mimeType,
            String etag
    ) implements MediaDeliveryTarget {
    }

    /**
     * 后端受控 Range 代理流（用于开发环境无 Nginx、HTTPS 混用回退或未开启 302 直连的远程存储）。
     *
     * @param rangeOpener 懒加载区间流打开器
     * @param fileName 文件名
     * @param sizeBytes 文件总字节数（未知时可为 -1）
     * @param mimeType 媒体类型
     * @param etag 远端对象 ETag（可为空）
     */
    record StreamRange(
            RangeOpener rangeOpener,
            String fileName,
            long sizeBytes,
            String mimeType,
            String etag
    ) implements MediaDeliveryTarget {
    }
}
