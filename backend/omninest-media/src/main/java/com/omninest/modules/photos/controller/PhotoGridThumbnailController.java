package com.omninest.modules.photos.controller;

import com.omninest.common.security.CurrentUserContext;
import com.omninest.common.security.Permissions;
import com.omninest.modules.photos.service.PhotoGridThumbnailService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.servlet.mvc.method.annotation.StreamingResponseBody;

/**
 * 照片墙网格 360px 轻量微缩图流式下载控制器。
 *
 * <p>提供稳定路径（无短期签名轮换）、强 ETag / 304 协商缓存与长期 immutable 缓存头，
 * 避免照片墙大库滚动反复解码 1024px/原图。</p>
 *
 * @author OmniNest
 */
@Tag(name = "照片库", description = "照片网格轻量微缩图")
@RestController
@RequiredArgsConstructor
public class PhotoGridThumbnailController {

    private static final String IMMUTABLE_CACHE_CONTROL = "private, max-age=2592000, immutable";
    private static final String STABLE_FALLBACK_CACHE_CONTROL = "private, max-age=86400";
    private static final String RETRY_SOON_CACHE_CONTROL = "private, max-age=60";

    private final CurrentUserContext currentUserContext;
    private final PhotoGridThumbnailService gridThumbnailService;

    @PreAuthorize("hasAuthority('" + Permissions.PHOTO_READ + "')")
    @Operation(summary = "下载照片网格微缩图", description = "按需派生并流式返回 360px 轻量微缩图，支持 ETag/304")
    @GetMapping("/api/v1/photos/{photoId}/grid-thumbnail")
    ResponseEntity<StreamingResponseBody> downloadGridThumbnail(
            @PathVariable UUID photoId,
            @RequestHeader(value = HttpHeaders.IF_NONE_MATCH, required = false) String ifNoneMatch
    ) {
        UUID ownerUserId = currentUserContext.requireCurrentUserId();
        PhotoGridThumbnailService.GridThumbnailStream stream =
                gridThumbnailService.prepareGridThumbnail(ownerUserId, photoId);
        String cacheControl = cacheControlFor(stream.freshness());
        String etag = etagFor(stream);
        if (etagMatches(ifNoneMatch, etag)) {
            return ResponseEntity.status(HttpStatus.NOT_MODIFIED)
                    .eTag(etag)
                    .header("X-Content-Type-Options", "nosniff")
                    .header(HttpHeaders.CACHE_CONTROL, cacheControl)
                    .build();
        }
        StreamingResponseBody body = outputStream ->
                gridThumbnailService.streamGridThumbnail(stream, outputStream);
        return ResponseEntity.ok()
                .eTag(etag)
                .contentType(MediaType.parseMediaType(stream.contentType()))
                .contentLength(stream.sizeBytes())
                .header("X-Content-Type-Options", "nosniff")
                .header(HttpHeaders.CACHE_CONTROL, cacheControl)
                .body(body);
    }

    private static String cacheControlFor(PhotoGridThumbnailService.Freshness freshness) {
        return switch (freshness) {
            case DERIVED -> IMMUTABLE_CACHE_CONTROL;
            case STABLE_FALLBACK -> STABLE_FALLBACK_CACHE_CONTROL;
            case RETRY_SOON -> RETRY_SOON_CACHE_CONTROL;
        };
    }

    private static String etagFor(PhotoGridThumbnailService.GridThumbnailStream stream) {
        return "\"photo-grid-" + stream.fileId() + "-" + stream.sizeBytes() + "-"
                + stream.freshness().name() + "\"";
    }

    private static boolean etagMatches(String ifNoneMatch, String currentEtag) {
        if (ifNoneMatch == null || ifNoneMatch.isBlank()) {
            return false;
        }
        String normalizedCurrent = stripWeakPrefix(currentEtag.trim());
        for (String token : ifNoneMatch.split(",")) {
            String candidate = token.trim();
            if ("*".equals(candidate)) {
                return true;
            }
            if (normalizedCurrent.equals(stripWeakPrefix(candidate))) {
                return true;
            }
        }
        return false;
    }

    private static String stripWeakPrefix(String tag) {
        if (tag.startsWith("W/") || tag.startsWith("w/")) {
            return tag.substring(2).trim();
        }
        return tag;
    }
}
