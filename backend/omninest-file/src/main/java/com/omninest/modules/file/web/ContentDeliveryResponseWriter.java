package com.omninest.modules.file.web;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.security.ClientIpResolver;
import com.omninest.common.security.InlineContentPolicy;
import com.omninest.modules.file.dto.FileContentRange;
import com.omninest.modules.file.dto.MediaDeliveryTarget;
import jakarta.servlet.http.HttpServletRequest;
import java.io.FilterInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.channels.Channels;
import java.nio.channels.ReadableByteChannel;
import java.nio.channels.SeekableByteChannel;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Locale;
import java.util.concurrent.atomic.AtomicBoolean;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.core.io.AbstractResource;
import org.springframework.core.io.InputStreamResource;
import org.springframework.core.io.Resource;
import org.springframework.http.CacheControl;
import org.springframework.http.ContentDisposition;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpRange;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.stereotype.Component;

/**
 * 统一媒体与外部文件内容 HTTP 响应输出器。
 *
 * <p>位于 {@code web} 包供 File 与 Media 控制器复用，统一处理 302 预签名直连、
 * Nginx {@code X-Accel-Redirect} 内部切片加速、本地 {@code Resource} 懒加载 Range 流
 * 以及服务端受控 Range 流（对任意代理 Range 强制 16 MiB 单次上限，避免长连接拖垮上游与后端线程）。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Component
public class ContentDeliveryResponseWriter {

    /** 代理流单次 Range 响应上限：16 MiB。 */
    static final long MAX_OPEN_ENDED_CHUNK_BYTES = 16L * 1024L * 1024L;

    private final ClientIpResolver clientIpResolver;

    @Autowired
    public ContentDeliveryResponseWriter(@Autowired(required = false) ClientIpResolver clientIpResolver) {
        this.clientIpResolver = clientIpResolver;
    }

    /** 兼容不注入代理边界解析器的轻量单测构造器。 */
    public ContentDeliveryResponseWriter() {
        this(null);
    }

    /**
     * 按可信代理边界判断当前 HTTP 请求客户端侧是否为 HTTPS。
     *
     * <p>仅当直连对端地址属于配置的可信反向代理时，才采信最右端可信代理写入的
     * {@code X-Forwarded-Proto}，防止恶意客户端伪造请求头绕过 302 直连或破坏 Mixed Content 防护。</p>
     *
     * @param request HTTP 请求
     * @return 客户端侧为 HTTPS 时返回 true
     */
    public boolean isHttps(HttpServletRequest request) {
        if (request == null) {
            return false;
        }
        if (request.isSecure()) {
            return true;
        }
        if (clientIpResolver == null || !clientIpResolver.isTrustedProxy(request.getRemoteAddr())) {
            return false;
        }
        String joinedProto = ClientIpResolver.joinHeaderValues(request.getHeaders("X-Forwarded-Proto"));
        if (joinedProto == null || joinedProto.isBlank()) {
            return false;
        }
        String[] parts = joinedProto.split(",");
        for (int i = parts.length - 1; i >= 0; i--) {
            String candidate = parts[i].trim().toLowerCase(Locale.ROOT);
            if (!candidate.isEmpty()) {
                return "https".equals(candidate);
            }
        }
        return false;
    }

    /**
     * 静态兜底入口（仅校验 Servlet 自身 {@code isSecure()}，不信任未验证的转发头）。
     *
     * @param request HTTP 请求
     * @return 直连是否为 HTTPS
     */
    public static boolean isHttpsRequest(HttpServletRequest request) {
        return request != null && request.isSecure();
    }

    /**
     * 根据分发目标与当前 HTTP 请求构造响应。
     *
     * @param target 分发目标
     * @param request 当前 HTTP 请求
     * @param forceAttachment 是否强制附件下载
     * @return Spring HTTP 响应
     */
    public ResponseEntity<Object> write(
            MediaDeliveryTarget target,
            HttpServletRequest request,
            boolean forceAttachment
    ) {
        boolean headOnly = request != null && HttpMethod.HEAD.matches(request.getMethod());
        return switch (target) {
            case MediaDeliveryTarget.RedirectUrl redirect ->
                    writeRedirect(redirect, headOnly, forceAttachment);
            case MediaDeliveryTarget.InternalAccel accel ->
                    writeInternalAccel(accel, request, headOnly, forceAttachment);
            case MediaDeliveryTarget.LocalResource local ->
                    writeLocalResource(local, request, headOnly, forceAttachment);
            case MediaDeliveryTarget.StreamRange stream ->
                    writeStreamRange(stream, request, headOnly, forceAttachment);
        };
    }

    private ResponseEntity<Object> writeRedirect(
            MediaDeliveryTarget.RedirectUrl redirect,
            boolean headOnly,
            boolean forceAttachment
    ) {
        // S3/MinIO 预签名地址绑定 GET 方法：客户端对 HEAD 响应的 302 跟随 HEAD 会被对象存储 403 拒绝。
        // 已知文件大小时直接由服务端返回 HEAD 元数据，零上游请求且符合 RFC 9110。
        if (headOnly && redirect.sizeBytes() >= 0L) {
            HttpHeaders headers = baseContentHeaders(redirect.fileName(), redirect.mimeType(), forceAttachment);
            headers.setContentLength(redirect.sizeBytes());
            headers.set(HttpHeaders.ACCEPT_RANGES, "bytes");
            return ResponseEntity.ok().headers(headers).build();
        }
        HttpHeaders headers = new HttpHeaders();
        headers.setLocation(redirect.location());
        headers.setCacheControl(CacheControl.noStore().cachePrivate());
        headers.setPragma("no-cache");
        return ResponseEntity.status(HttpStatus.FOUND).headers(headers).build();
    }

    private ResponseEntity<Object> writeInternalAccel(
            MediaDeliveryTarget.InternalAccel accel,
            HttpServletRequest request,
            boolean headOnly,
            boolean forceAttachment
    ) {
        HttpHeaders headers = baseContentHeaders(accel.fileName(), accel.mimeType(), forceAttachment);
        // HEAD 探测与 0 字节文件直接由服务端应答：
        // 1) 避免 Nginx proxy_cache_convert_head + slice 将 HEAD 放大成上游拉流；
        // 2) 避免 0 字节文件进入 slice 4m 触发 rclone 返回 416 Range Not Satisfiable。
        if (headOnly && accel.sizeBytes() >= 0L) {
            headers.setContentLength(accel.sizeBytes());
            headers.set(HttpHeaders.ACCEPT_RANGES, "bytes");
            return ResponseEntity.ok().headers(headers).build();
        }
        if (accel.sizeBytes() == 0L) {
            String rawRangeHeader = request == null ? null : request.getHeader(HttpHeaders.RANGE);
            if (rawRangeHeader != null && !rawRangeHeader.isBlank()) {
                return rangeNotSatisfiable(0L);
            }
            headers.setContentLength(0L);
            headers.set(HttpHeaders.ACCEPT_RANGES, "bytes");
            return ResponseEntity.ok().headers(headers).build();
        }
        // 严禁在 X-Accel-Redirect 响应中预写 Content-Length：
        // Nginx slice 模块会按客户端 Range 自行计算 206 Content-Range 与 Content-Length。
        headers.set("X-Accel-Redirect", accel.internalUri());
        headers.set("X-Accel-Buffering", "no");
        return ResponseEntity.ok().headers(headers).build();
    }

    private ResponseEntity<Object> writeLocalResource(
            MediaDeliveryTarget.LocalResource local,
            HttpServletRequest request,
            boolean headOnly,
            boolean forceAttachment
    ) {
        HttpHeaders headers = baseContentHeaders(local.fileName(), local.mimeType(), forceAttachment);
        long totalBytes = Math.max(0L, local.sizeBytes());
        headers.set(HttpHeaders.ACCEPT_RANGES, "bytes");
        if (headOnly) {
            headers.setContentLength(totalBytes);
            return ResponseEntity.ok().headers(headers).build();
        }
        String rawRangeHeader = request == null ? null : request.getHeader(HttpHeaders.RANGE);
        if (isBytesRangeHeader(rawRangeHeader)) {
            if (totalBytes == 0L) {
                return rangeNotSatisfiable(0L);
            }
            List<HttpRange> ranges;
            try {
                ranges = HttpRange.parseRanges(rawRangeHeader);
            } catch (IllegalArgumentException exception) {
                return rangeNotSatisfiable(totalBytes);
            }
            if (ranges.isEmpty()) {
                return rangeNotSatisfiable(totalBytes);
            }
            if (ranges.size() == 1) {
                HttpRange firstRange = ranges.getFirst();
                long start = firstRange.getRangeStart(totalBytes);
                long end = firstRange.getRangeEnd(totalBytes);
                if (start < 0L || start >= totalBytes || end < start) {
                    return rangeNotSatisfiable(totalBytes);
                }
                long regionLength = end - start + 1L;
                headers.setContentLength(regionLength);
                headers.set(HttpHeaders.CONTENT_RANGE, "bytes " + start + "-" + end + "/" + totalBytes);
                // Spring MVC 7 中 ResponseEntity<Object> 返回 ResourceRegion 会触发 500；
                // 使用按需打开的懒加载 Resource，既经 ResourceHttpMessageConverter 流式写出，
                // 又避免内容协商失败（如 406）时提前打开的底层 FileChannel FD 泄漏。
                Resource body = new LazyLocalRangeResource(local.resource(), start, regionLength, totalBytes);
                return ResponseEntity.status(HttpStatus.PARTIAL_CONTENT).headers(headers).body(body);
            }
        }
        headers.setContentLength(totalBytes);
        return ResponseEntity.ok().headers(headers).body(local.resource());
    }

    private static boolean isBytesRangeHeader(String rawRangeHeader) {
        return rawRangeHeader != null
                && rawRangeHeader.trim().toLowerCase(Locale.ROOT).startsWith("bytes=");
    }

    /** 懒加载本地 Range 资源：仅在 Spring MVC 实际写出响应体时打开并 seek 底层通道。 */
    private static final class LazyLocalRangeResource extends AbstractResource {

        private final Resource delegate;
        private final long start;
        private final long regionLength;
        private final long totalBytes;

        private LazyLocalRangeResource(Resource delegate, long start, long regionLength, long totalBytes) {
            this.delegate = delegate;
            this.start = start;
            this.regionLength = regionLength;
            this.totalBytes = totalBytes;
        }

        @Override
        public String getDescription() {
            return "Local resource range [" + start + ", " + regionLength + "]";
        }

        @Override
        public long contentLength() {
            return regionLength;
        }

        @Override
        public InputStream getInputStream() throws IOException {
            ReadableByteChannel channel = delegate.readableChannel();
            if (channel instanceof SeekableByteChannel seekable) {
                try {
                    seekable.position(start);
                } catch (IOException | RuntimeException exception) {
                    closeSuppressed(seekable, exception);
                    throw exception;
                }
                FileContentRange range = new FileContentRange(Channels.newInputStream(seekable), totalBytes);
                return new BoundedContentInputStream(range, regionLength);
            }
            channel.close();
            InputStream input = delegate.getInputStream();
            try {
                input.skipNBytes(start);
            } catch (IOException | RuntimeException exception) {
                closeSuppressed(input, exception);
                throw exception;
            }
            FileContentRange range = new FileContentRange(input, totalBytes);
            return new BoundedContentInputStream(range, regionLength);
        }

        private static void closeSuppressed(AutoCloseable closeable, Throwable primary) {
            try {
                closeable.close();
            } catch (Throwable closeFailure) {
                primary.addSuppressed(closeFailure);
            }
        }
    }

    private ResponseEntity<Object> writeStreamRange(
            MediaDeliveryTarget.StreamRange stream,
            HttpServletRequest request,
            boolean headOnly,
            boolean forceAttachment
    ) {
        HttpHeaders headers = baseContentHeaders(stream.fileName(), stream.mimeType(), forceAttachment);
        long totalBytes = stream.sizeBytes();
        if (totalBytes >= 0L) {
            headers.set(HttpHeaders.ACCEPT_RANGES, "bytes");
        }
        if (headOnly) {
            if (totalBytes >= 0L) {
                headers.setContentLength(totalBytes);
            }
            return ResponseEntity.ok().headers(headers).build();
        }

        String rawRangeHeader = request == null ? null : request.getHeader(HttpHeaders.RANGE);
        if (rawRangeHeader != null && !rawRangeHeader.isBlank()) {
            if (totalBytes == 0L) {
                return rangeNotSatisfiable(0L);
            }
            if (totalBytes > 0L) {
                return writePartialStreamRange(stream, headers, rawRangeHeader, totalBytes);
            }
        }
        if (totalBytes == 0L) {
            headers.setContentLength(0L);
            return ResponseEntity.ok().headers(headers).build();
        }

        long requestedLength = totalBytes > 0L ? totalBytes : -1L;
        FileContentRange contentRange = stream.rangeOpener().open(0L, requestedLength)
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "文件内容流不可用"));
        long effectiveTotal = totalBytes > 0L ? totalBytes : contentRange.totalBytes();
        if (effectiveTotal >= 0L) {
            headers.setContentLength(effectiveTotal);
        }
        InputStreamResource body = toStreamResource(contentRange, effectiveTotal > 0L ? effectiveTotal : -1L);
        return ResponseEntity.ok().headers(headers).body(body);
    }

    private ResponseEntity<Object> writePartialStreamRange(
            MediaDeliveryTarget.StreamRange stream,
            HttpHeaders headers,
            String rawRangeHeader,
            long totalBytes
    ) {
        List<HttpRange> ranges;
        try {
            ranges = HttpRange.parseRanges(rawRangeHeader);
        } catch (IllegalArgumentException exception) {
            return rangeNotSatisfiable(totalBytes);
        }
        if (ranges.isEmpty()) {
            return rangeNotSatisfiable(totalBytes);
        }
        HttpRange firstRange = ranges.getFirst();
        long start = firstRange.getRangeStart(totalBytes);
        long end = firstRange.getRangeEnd(totalBytes);
        if (start < 0L || start >= totalBytes || end < start) {
            return rangeNotSatisfiable(totalBytes);
        }
        // 对所有代理 Range 统一施加 16 MiB 单段上限（含开放式 bytes=start- 与大跨度显式区间），
        // 防止单次请求长期占满上游网盘连接与服务端输出线程，播放器会按 206 Content-Range 续拉后续区间。
        long maxEnd = start > Long.MAX_VALUE - (MAX_OPEN_ENDED_CHUNK_BYTES - 1L)
                ? Long.MAX_VALUE
                : start + MAX_OPEN_ENDED_CHUNK_BYTES - 1L;
        end = Math.min(end, maxEnd);
        long chunkLength = end - start + 1L;
        FileContentRange contentRange = stream.rangeOpener().open(start, chunkLength)
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "文件内容区间不可用"));
        long effectiveTotal = contentRange.totalBytes() > 0L ? contentRange.totalBytes() : totalBytes;
        if (start >= effectiveTotal) {
            closeQuietly(contentRange);
            return rangeNotSatisfiable(effectiveTotal);
        }
        long effectiveEnd = Math.min(end, effectiveTotal - 1L);
        long effectiveChunkLength = effectiveEnd - start + 1L;
        headers.setContentLength(effectiveChunkLength);
        headers.set(HttpHeaders.CONTENT_RANGE, "bytes " + start + "-" + effectiveEnd + "/" + effectiveTotal);
        InputStreamResource body = toStreamResource(contentRange, effectiveChunkLength);
        return ResponseEntity.status(HttpStatus.PARTIAL_CONTENT).headers(headers).body(body);
    }

    private ResponseEntity<Object> rangeNotSatisfiable(long totalBytes) {
        HttpHeaders headers = new HttpHeaders();
        headers.set(HttpHeaders.CONTENT_RANGE, "bytes */" + Math.max(0L, totalBytes));
        headers.setCacheControl(CacheControl.noStore().cachePrivate());
        return ResponseEntity.status(HttpStatus.REQUESTED_RANGE_NOT_SATISFIABLE).headers(headers).build();
    }

    private HttpHeaders baseContentHeaders(String fileName, String mimeType, boolean forceAttachment) {
        boolean executable = InlineContentPolicy.isExecutable(mimeType);
        boolean asAttachment = forceAttachment || executable;
        HttpHeaders headers = new HttpHeaders();
        headers.setContentType(resolveMediaType(executable ? InlineContentPolicy.FALLBACK_MIME_TYPE : mimeType));
        headers.setCacheControl(CacheControl.noStore().cachePrivate());
        headers.setPragma("no-cache");
        ContentDisposition.Builder disposition = asAttachment
                ? ContentDisposition.attachment()
                : ContentDisposition.inline();
        String safeName = (fileName == null || fileName.isBlank()) ? "file" : fileName;
        headers.setContentDisposition(disposition.filename(safeName, StandardCharsets.UTF_8).build());
        return headers;
    }

    /**
     * 使用精确的 {@link InputStreamResource}（而非 {@code StreamingResponseBody}）作为 {@code ResponseEntity<Object>}
     * 响应体：Spring MVC 的 {@code HttpEntityMethodProcessor} 通过 {@code ResourceHttpMessageConverter}
     * 直接按需流式写出且不会预读测长，同时在响应结束或客户端断开时自动关闭底层上游流。
     */
    private InputStreamResource toStreamResource(FileContentRange contentRange, long maxBytes) {
        return new InputStreamResource(new BoundedContentInputStream(contentRange, maxBytes));
    }

    private static final class BoundedContentInputStream extends FilterInputStream {

        private final FileContentRange contentRange;
        private final boolean bounded;
        private long remaining;
        private final AtomicBoolean closed = new AtomicBoolean(false);

        private BoundedContentInputStream(FileContentRange contentRange, long maxBytes) {
            super(contentRange.inputStream());
            this.contentRange = contentRange;
            this.bounded = maxBytes >= 0L;
            this.remaining = maxBytes;
        }

        @Override
        public int read() throws IOException {
            if (bounded && remaining <= 0L) {
                return -1;
            }
            int value = super.read();
            if (value != -1 && bounded) {
                remaining--;
            }
            return value;
        }

        @Override
        public int read(byte[] buffer, int offset, int length) throws IOException {
            if (bounded && remaining <= 0L) {
                return -1;
            }
            int toRead = bounded ? (int) Math.min(length, remaining) : length;
            int read = super.read(buffer, offset, toRead);
            if (read > 0 && bounded) {
                remaining -= read;
            }
            return read;
        }

        @Override
        public long skip(long n) throws IOException {
            if (n <= 0L || (bounded && remaining <= 0L)) {
                return 0L;
            }
            long toSkip = bounded ? Math.min(n, remaining) : n;
            long skipped = super.skip(toSkip);
            if (skipped > 0L && bounded) {
                remaining -= skipped;
            }
            return skipped;
        }

        @Override
        public int available() throws IOException {
            int avail = super.available();
            return bounded ? (int) Math.min(avail, Math.max(0L, remaining)) : avail;
        }

        @Override
        public void close() throws IOException {
            if (closed.compareAndSet(false, true)) {
                contentRange.close();
            }
        }
    }

    private static void closeQuietly(FileContentRange contentRange) {
        try {
            contentRange.close();
        } catch (IOException ignored) {
            // 仅作异常路径清理，忽略关闭异常。
        }
    }

    private MediaType resolveMediaType(String mimeType) {
        if (mimeType == null || mimeType.isBlank()) {
            return MediaType.APPLICATION_OCTET_STREAM;
        }
        try {
            return MediaType.parseMediaType(mimeType);
        } catch (IllegalArgumentException exception) {
            return MediaType.APPLICATION_OCTET_STREAM;
        }
    }
}
