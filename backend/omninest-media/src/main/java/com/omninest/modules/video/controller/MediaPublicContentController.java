package com.omninest.modules.video.controller;

import com.omninest.modules.file.dto.FileContentStream;
import com.omninest.modules.file.dto.MediaDeliveryTarget;
import com.omninest.modules.file.web.ContentDeliveryResponseWriter;
import com.omninest.common.security.InlineContentPolicy;
import com.omninest.modules.video.service.MediaContentAccessService;
import com.omninest.modules.video.service.MoviePlaybackService;
import com.omninest.modules.video.service.VideoStreamService;
import io.swagger.v3.oas.annotations.Operation;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.servlet.http.HttpServletRequest;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Locale;
import java.util.Optional;
import java.util.UUID;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.CacheControl;
import org.springframework.http.ContentDisposition;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestMethod;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.servlet.mvc.method.annotation.StreamingResponseBody;

/**
 * 使用用途受限媒体令牌提供原片 Range 读取和实时转码流。
 *
 * @author OmniNest
 */
@Slf4j
@RestController
public class MediaPublicContentController {

    private final MediaContentAccessService mediaContentAccessService;
    private final MoviePlaybackService moviePlaybackService;
    private final VideoStreamService videoStreamService;
    private final ContentDeliveryResponseWriter contentDeliveryResponseWriter;

    @Autowired
    public MediaPublicContentController(
            MediaContentAccessService mediaContentAccessService,
            MoviePlaybackService moviePlaybackService,
            VideoStreamService videoStreamService,
            ContentDeliveryResponseWriter contentDeliveryResponseWriter
    ) {
        this.mediaContentAccessService = mediaContentAccessService;
        this.moviePlaybackService = moviePlaybackService;
        this.videoStreamService = videoStreamService;
        this.contentDeliveryResponseWriter = contentDeliveryResponseWriter;
    }

    /** 兼容旧单测的 3 参构造器。 */
    public MediaPublicContentController(
            MediaContentAccessService mediaContentAccessService,
            MoviePlaybackService moviePlaybackService,
            VideoStreamService videoStreamService
    ) {
        this(mediaContentAccessService, moviePlaybackService, videoStreamService, new ContentDeliveryResponseWriter());
    }

    @Operation(summary = "读取媒体原片", description = "校验媒体级短期令牌或滑动播放会话并支持 HTTP Range / 302 / X-Accel-Redirect")
    @RequestMapping(
            value = "/api/v1/public/video/items/{videoItemId}/content",
            method = {RequestMethod.GET, RequestMethod.HEAD}
    )
    ResponseEntity<Object> content(
            @PathVariable UUID videoItemId,
            @RequestParam String token,
            HttpServletRequest request
    ) {
        MediaDeliveryTarget.DeliveryContext context = MediaDeliveryTarget.DeliveryContext.inline(
                contentDeliveryResponseWriter.isHttps(request)
        );
        MediaDeliveryTarget target = mediaContentAccessService.resolvePlaybackDelivery(token, videoItemId, context);
        return contentDeliveryResponseWriter.write(target, request, false);
    }

    @Operation(summary = "读取视频预览关键帧", description = "校验媒体级短期令牌并按时间点输出 JPEG 缩略图")
    @GetMapping("/api/v1/public/video/items/{videoItemId}/preview-frame")
    ResponseEntity<byte[]> previewFrame(
            @PathVariable UUID videoItemId,
            @RequestParam String token,
            @RequestParam(defaultValue = "0") long t
    ) {
        Optional<byte[]> bytes = moviePlaybackService.loadPreviewFrameByToken(token, videoItemId, t);
        if (bytes.isEmpty()) {
            return ResponseEntity.noContent().build();
        }
        return ResponseEntity.ok()
                .contentType(MediaType.IMAGE_JPEG)
                .contentLength(bytes.get().length)
                .cacheControl(CacheControl.maxAge(Duration.ofHours(1)).cachePrivate())
                .body(bytes.get());
    }

    @Operation(summary = "读取视频悬停预览动图", description = "校验媒体级短期令牌并输出静音 Animated WebP；未就绪时异步生成并返回 202")
    @GetMapping("/api/v1/public/video/items/{videoItemId}/preview-clip")
    ResponseEntity<byte[]> previewClip(
            @PathVariable UUID videoItemId,
            @RequestParam String token
    ) {
        Optional<byte[]> bytes = moviePlaybackService.loadPreviewClipByToken(token, videoItemId);
        if (bytes.isEmpty()) {
            // 未就绪时禁止浏览器缓存空响应，避免后台生成完成后客户端仍命中旧结果。
            return ResponseEntity.accepted()
                    .cacheControl(CacheControl.noStore())
                    .build();
        }
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType("image/webp"))
                .contentLength(bytes.get().length)
                .cacheControl(CacheControl.maxAge(Duration.ofHours(1)).cachePrivate())
                .body(bytes.get());
    }

    @Operation(summary = "读取媒体转码流", description = "校验媒体级短期令牌并输出浏览器兼容的 MP4 流")
    @GetMapping("/api/v1/public/video/items/{videoItemId}/stream")
    void stream(
            @PathVariable UUID videoItemId,
            @RequestParam String token,
            @RequestParam(defaultValue = "0") long start,
            @RequestParam(defaultValue = "cached") String audioMode,
            HttpServletResponse response
    ) throws IOException {
        MediaContentAccessService.TokenVideoAccess access =
                mediaContentAccessService.requireTokenVideoAccess(token, videoItemId);
        // 转码开关与容器格式都可能快速失败：先校验再固定 media 响应头，
        // 否则 503/400 会以 video/mp4 的损坏流发给播放器。
        videoStreamService.requireStreamable(access.item());
        // 先终止同一观看者的旧流：槽位满载且包含该观看者自己的旧 ffmpeg 时，
        // 直接申请新槽位只会等待超时返回 503（拖动进度条自死锁）。
        videoStreamService.terminateActiveStreamForRequester(
                access.requesterUserId(), access.item().getOwnerUserId(), access.item().getId());
        // 并发槽位是唯一仍需等待的资源性检查，同样必须在响应提交前占好：
        // 满载时抛出 503，播放器可以重试而不是收到一段标记为 video/mp4 的空流。
        videoStreamService.acquireStreamSlot(access.item().getId());
        try {
            response.setContentType("video/mp4");
            response.setHeader(HttpHeaders.CACHE_CONTROL, "no-store");
            response.setHeader("Transfer-Encoding", "chunked");
            videoStreamService.streamByAudioMode(
                    access.item().getOwnerUserId(),
                    access.item().getId(),
                    access.requesterUserId(),
                    Math.max(0, start),
                    audioMode,
                    response.getOutputStream(),
                    true
            );
        } finally {
            videoStreamService.releaseStreamSlotForRequest();
        }
    }

    @Operation(summary = "读取媒体字幕", description = "校验媒体级短期令牌并返回 UTF-8 字幕")
    @GetMapping("/api/v1/public/video/items/{videoItemId}/subtitles/{subtitleId}")
    void subtitle(
            @PathVariable UUID videoItemId,
            @PathVariable UUID subtitleId,
            @RequestParam String token,
            HttpServletResponse response
    ) throws IOException {
        // 先校验令牌与轨道归属，并在所有并发槽位与大小校验通过后才设置 text/plain 并打开输出流，
        // 避免 401/404/413/503 被已固定的文本响应头阻断导致无法输出标准 JSON 错误体。
        moviePlaybackService.requireSubtitleTrackByToken(token, videoItemId, subtitleId);
        moviePlaybackService.writeSubtitleContentByToken(
                token, videoItemId, subtitleId, () -> {
                    response.setContentType("text/plain; charset=utf-8");
                    response.setHeader(HttpHeaders.CACHE_CONTROL, "no-store");
                    return response.getOutputStream();
                });
    }

    @Operation(summary = "读取影片派生资源", description = "校验影片令牌和资源归属后转发海报或背景图")
    @GetMapping("/api/v1/public/video/items/{videoItemId}/assets/{fileNodeId}")
    ResponseEntity<StreamingResponseBody> videoAsset(
            @PathVariable UUID videoItemId,
            @PathVariable UUID fileNodeId,
            @RequestParam String token,
            HttpServletRequest request
    ) {
        return streamAsset(
                mediaContentAccessService.openVideoAsset(token, videoItemId, fileNodeId),
                HttpMethod.HEAD.matches(request.getMethod()));
    }

    @Operation(summary = "读取系列派生资源", description = "校验系列令牌和资源归属后转发海报或背景图")
    @GetMapping("/api/v1/public/video/series/{seriesId}/assets/{fileNodeId}")
    ResponseEntity<StreamingResponseBody> seriesAsset(
            @PathVariable UUID seriesId,
            @PathVariable UUID fileNodeId,
            @RequestParam String token,
            HttpServletRequest request
    ) {
        return streamAsset(
                mediaContentAccessService.openSeriesAsset(token, seriesId, fileNodeId),
                HttpMethod.HEAD.matches(request.getMethod()));
    }

    private ResponseEntity<StreamingResponseBody> streamAsset(FileContentStream content, boolean headOnly) {
        boolean executable = InlineContentPolicy.isExecutable(content.mimeType());
        HttpHeaders headers = new HttpHeaders();
        headers.setContentType(resolveMediaType(executable
                ? InlineContentPolicy.FALLBACK_MIME_TYPE
                : content.mimeType()));
        headers.setContentLength(content.sizeBytes());
        // 海报/剧照按 fileNodeId 不可变；允许浏览器私有缓存一小时，避免每次进页面重下原图。
        headers.setCacheControl(CacheControl.maxAge(Duration.ofHours(1)).cachePrivate());
        headers.setContentDisposition((executable
                ? ContentDisposition.attachment()
                : ContentDisposition.inline())
                .filename(content.fileName(), StandardCharsets.UTF_8)
                .build());
        // HEAD 预检不会执行 StreamingResponseBody 回调：此处必须立即关闭已打开的
        // 底层流，否则浏览器每次探测海报/剧照都会永久泄漏一个句柄。
        if (headOnly) {
            try {
                content.close();
            } catch (IOException exception) {
                log.debug("HEAD 预检关闭媒体流失败: message={}", exception.getMessage());
            }
            return ResponseEntity.ok().headers(headers).build();
        }
        StreamingResponseBody body = outputStream -> {
            try (content) {
                content.inputStream().transferTo(outputStream);
            } catch (IOException exception) {
                if (isClientDisconnect(exception)) {
                    log.debug("视频派生资源流已中断: message={}", exception.getMessage());
                } else {
                    log.warn("视频派生资源流输出失败: message={}", exception.getMessage());
                }
            }
        };
        return ResponseEntity.ok().headers(headers).body(body);
    }

    private MediaType resolveMediaType(String mimeType) {
        if (mimeType == null || mimeType.isBlank()) {
            return MediaType.APPLICATION_OCTET_STREAM;
        }
        try {
            return MediaType.parseMediaType(mimeType);
        } catch (IllegalArgumentException e) {
            return MediaType.APPLICATION_OCTET_STREAM;
        }
    }

    /**
     * 判断异常是否属于客户端断开或异步取消。
     *
     * <p>流式写出被中断不代表内容源故障，不应升级为错误响应。</p>
     */
    private boolean isClientDisconnect(Throwable throwable) {
        Throwable current = throwable;
        while (current != null) {
            if (current instanceof InterruptedException) {
                return true;
            }
            String message = current.getMessage();
            if (message != null) {
                String lower = message.toLowerCase(Locale.ROOT);
                if (lower.contains("broken pipe")
                        || lower.contains("connection reset")
                        || lower.contains("connection aborted")
                        || lower.contains("client abort")
                        || lower.contains("an established connection was aborted")) {
                    return true;
                }
            }
            current = current.getCause() == current ? null : current.getCause();
        }
        return false;
    }
}
