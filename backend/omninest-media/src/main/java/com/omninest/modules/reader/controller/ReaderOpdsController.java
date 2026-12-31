package com.omninest.modules.reader.controller;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.security.OpdsTokenAuthenticator.OpdsPrincipal;
import com.omninest.modules.reader.service.ReaderOpdsCatalogService;
import com.omninest.modules.reader.service.ReaderOpdsCatalogService.OpdsDownloadHandle;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.servlet.http.HttpServletRequest;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.http.CacheControl;
import org.springframework.http.ContentDisposition;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.servlet.mvc.method.annotation.StreamingResponseBody;

/**
 * OPDS 1.2（Atom XML）与 OPDS 2.0（JSON）外部电子书目录控制器。
 *
 * <p>挂载在 {@code /api/v1/reader/opds/**}，由独立 {@code OpdsBasicTokenAuthFilter} 安全链保护。</p>
 *
 * @author OmniNest
 */
@Tag(name = "阅读器 OPDS 目录", description = "OPDS 1.2 与 OPDS 2.0 外部阅读器目录接口")
@RestController
@RequestMapping("/api/v1/reader/opds")
@RequiredArgsConstructor
public class ReaderOpdsController {

    private static final MediaType OPDS_XML_MEDIA_TYPE =
            MediaType.parseMediaType("application/atom+xml;profile=opds-catalog;charset=utf-8");
    private static final MediaType OPENSEARCH_MEDIA_TYPE =
            MediaType.parseMediaType("application/opensearchdescription+xml;charset=utf-8");
    private static final MediaType OPDS_JSON_MEDIA_TYPE =
            MediaType.parseMediaType("application/opds+json;charset=utf-8");

    private final ReaderOpdsCatalogService catalogService;

    // -------------------------------------------------------------------------
    // OPDS 1.2 (Atom XML)
    // -------------------------------------------------------------------------

    @GetMapping(value = {"/v1.2", "/v1.2/"}, produces = "application/atom+xml;charset=utf-8")
    public ResponseEntity<String> v12Root(Authentication authentication, HttpServletRequest request) {
        requirePrincipal(authentication);
        return ResponseEntity.ok()
                .contentType(OPDS_XML_MEDIA_TYPE)
                .body(catalogService.buildV12RootFeed(publicBasePath(request)));
    }

    @GetMapping(value = "/v1.2/opensearch.xml", produces = "application/opensearchdescription+xml;charset=utf-8")
    public ResponseEntity<String> v12OpenSearch(Authentication authentication, HttpServletRequest request) {
        requirePrincipal(authentication);
        return ResponseEntity.ok()
                .contentType(OPENSEARCH_MEDIA_TYPE)
                .body(catalogService.buildV12OpenSearchXml(publicBasePath(request)));
    }

    @GetMapping(value = "/v1.2/recent", produces = "application/atom+xml;charset=utf-8")
    public ResponseEntity<String> v12Recent(
            Authentication authentication,
            HttpServletRequest request,
            @RequestParam(defaultValue = "0") int page
    ) {
        UUID userId = requirePrincipal(authentication).userId();
        return ResponseEntity.ok()
                .contentType(OPDS_XML_MEDIA_TYPE)
                .body(catalogService.buildV12AcquisitionFeed(
                        userId, publicBasePath(request), "urn:omninest:opds:recent",
                        "最近入库 / Recently Added", ReaderOpdsCatalogService.OPDS_V12_BASE + "/recent",
                        null, null, null, "created_at", page));
    }

    @GetMapping(value = "/v1.2/reading", produces = "application/atom+xml;charset=utf-8")
    public ResponseEntity<String> v12Reading(
            Authentication authentication,
            HttpServletRequest request,
            @RequestParam(defaultValue = "0") int page
    ) {
        UUID userId = requirePrincipal(authentication).userId();
        return ResponseEntity.ok()
                .contentType(OPDS_XML_MEDIA_TYPE)
                .body(catalogService.buildV12AcquisitionFeed(
                        userId, publicBasePath(request), "urn:omninest:opds:reading",
                        "正在阅读 / Currently Reading", ReaderOpdsCatalogService.OPDS_V12_BASE + "/reading",
                        null, ReaderOpdsCatalogService.readingStatusFilterReading(), null, "recent_read", page));
    }

    @GetMapping(value = "/v1.2/all", produces = "application/atom+xml;charset=utf-8")
    public ResponseEntity<String> v12All(
            Authentication authentication,
            HttpServletRequest request,
            @RequestParam(defaultValue = "0") int page
    ) {
        UUID userId = requirePrincipal(authentication).userId();
        return ResponseEntity.ok()
                .contentType(OPDS_XML_MEDIA_TYPE)
                .body(catalogService.buildV12AcquisitionFeed(
                        userId, publicBasePath(request), "urn:omninest:opds:all",
                        "全部书库 / All Books", ReaderOpdsCatalogService.OPDS_V12_BASE + "/all",
                        null, null, null, "updated_at", page));
    }

    @GetMapping(value = "/v1.2/search", produces = "application/atom+xml;charset=utf-8")
    public ResponseEntity<String> v12Search(
            Authentication authentication,
            HttpServletRequest request,
            @RequestParam(name = "q", defaultValue = "") String query,
            @RequestParam(defaultValue = "0") int page
    ) {
        UUID userId = requirePrincipal(authentication).userId();
        return ResponseEntity.ok()
                .contentType(OPDS_XML_MEDIA_TYPE)
                .body(catalogService.buildV12AcquisitionFeed(
                        userId, publicBasePath(request), "urn:omninest:opds:search",
                        "搜索: " + query, ReaderOpdsCatalogService.OPDS_V12_BASE + "/search?q=" + URLEncoder.encode(query, StandardCharsets.UTF_8),
                        query, null, null, "updated_at", page));
    }

    @GetMapping(value = "/v1.2/series", produces = "application/atom+xml;charset=utf-8")
    public ResponseEntity<String> v12SeriesIndex(
            Authentication authentication,
            HttpServletRequest request,
            @RequestParam(defaultValue = "0") int page
    ) {
        UUID userId = requirePrincipal(authentication).userId();
        return ResponseEntity.ok()
                .contentType(OPDS_XML_MEDIA_TYPE)
                .body(catalogService.buildV12SeriesIndexFeed(userId, publicBasePath(request), page));
    }

    @GetMapping(value = "/v1.2/series/{seriesKey}", produces = "application/atom+xml;charset=utf-8")
    public ResponseEntity<String> v12SeriesDetail(
            Authentication authentication,
            HttpServletRequest request,
            @PathVariable String seriesKey
    ) {
        UUID userId = requirePrincipal(authentication).userId();
        return ResponseEntity.ok()
                .contentType(OPDS_XML_MEDIA_TYPE)
                .body(catalogService.buildV12SeriesDetailFeed(userId, publicBasePath(request), seriesKey));
    }

    @GetMapping(value = "/v1.2/collections", produces = "application/atom+xml;charset=utf-8")
    public ResponseEntity<String> v12Collections(Authentication authentication, HttpServletRequest request) {
        UUID userId = requirePrincipal(authentication).userId();
        return ResponseEntity.ok()
                .contentType(OPDS_XML_MEDIA_TYPE)
                .body(catalogService.buildV12CollectionsIndexFeed(userId, publicBasePath(request)));
    }

    @GetMapping(value = "/v1.2/collections/{collectionId}", produces = "application/atom+xml;charset=utf-8")
    public ResponseEntity<String> v12CollectionItems(
            Authentication authentication,
            HttpServletRequest request,
            @PathVariable UUID collectionId,
            @RequestParam(defaultValue = "0") int page
    ) {
        UUID userId = requirePrincipal(authentication).userId();
        return ResponseEntity.ok()
                .contentType(OPDS_XML_MEDIA_TYPE)
                .body(catalogService.buildV12AcquisitionFeed(
                        userId, publicBasePath(request), "urn:omninest:opds:collection:" + collectionId,
                        "书单 / Collection", ReaderOpdsCatalogService.OPDS_V12_BASE + "/collections/" + collectionId,
                        null, null, collectionId, "collection_order", page));
    }

    // -------------------------------------------------------------------------
    // OPDS 2.0 (JSON)
    // -------------------------------------------------------------------------

    @GetMapping(value = {"/v2", "/v2/"}, produces = "application/opds+json;charset=utf-8")
    public ResponseEntity<Map<String, Object>> v2Root(Authentication authentication, HttpServletRequest request) {
        requirePrincipal(authentication);
        return ResponseEntity.ok()
                .contentType(OPDS_JSON_MEDIA_TYPE)
                .body(catalogService.buildV2RootFeed(publicBasePath(request)));
    }

    @GetMapping(value = "/v2/recent", produces = "application/opds+json;charset=utf-8")
    public ResponseEntity<Map<String, Object>> v2Recent(
            Authentication authentication,
            HttpServletRequest request,
            @RequestParam(defaultValue = "0") int page
    ) {
        UUID userId = requirePrincipal(authentication).userId();
        return ResponseEntity.ok()
                .contentType(OPDS_JSON_MEDIA_TYPE)
                .body(catalogService.buildV2AcquisitionFeed(
                        userId, publicBasePath(request), "最近入库 / Recently Added",
                        ReaderOpdsCatalogService.OPDS_V20_BASE + "/recent",
                        null, null, null, "created_at", page));
    }

    @GetMapping(value = "/v2/reading", produces = "application/opds+json;charset=utf-8")
    public ResponseEntity<Map<String, Object>> v2Reading(
            Authentication authentication,
            HttpServletRequest request,
            @RequestParam(defaultValue = "0") int page
    ) {
        UUID userId = requirePrincipal(authentication).userId();
        return ResponseEntity.ok()
                .contentType(OPDS_JSON_MEDIA_TYPE)
                .body(catalogService.buildV2AcquisitionFeed(
                        userId, publicBasePath(request), "正在阅读 / Currently Reading",
                        ReaderOpdsCatalogService.OPDS_V20_BASE + "/reading",
                        null, ReaderOpdsCatalogService.readingStatusFilterReading(), null, "recent_read", page));
    }

    @GetMapping(value = "/v2/all", produces = "application/opds+json;charset=utf-8")
    public ResponseEntity<Map<String, Object>> v2All(
            Authentication authentication,
            HttpServletRequest request,
            @RequestParam(defaultValue = "0") int page
    ) {
        UUID userId = requirePrincipal(authentication).userId();
        return ResponseEntity.ok()
                .contentType(OPDS_JSON_MEDIA_TYPE)
                .body(catalogService.buildV2AcquisitionFeed(
                        userId, publicBasePath(request), "全部书库 / All Books",
                        ReaderOpdsCatalogService.OPDS_V20_BASE + "/all",
                        null, null, null, "updated_at", page));
    }

    @GetMapping(value = "/v2/search", produces = "application/opds+json;charset=utf-8")
    public ResponseEntity<Map<String, Object>> v2Search(
            Authentication authentication,
            HttpServletRequest request,
            @RequestParam(name = "q", defaultValue = "") String query,
            @RequestParam(defaultValue = "0") int page
    ) {
        UUID userId = requirePrincipal(authentication).userId();
        return ResponseEntity.ok()
                .contentType(OPDS_JSON_MEDIA_TYPE)
                .body(catalogService.buildV2AcquisitionFeed(
                        userId, publicBasePath(request), "搜索: " + query,
                        ReaderOpdsCatalogService.OPDS_V20_BASE + "/search?q=" + URLEncoder.encode(query, StandardCharsets.UTF_8),
                        query, null, null, "updated_at", page));
    }

    @GetMapping(value = "/v2/series", produces = "application/opds+json;charset=utf-8")
    public ResponseEntity<Map<String, Object>> v2Series(
            Authentication authentication,
            HttpServletRequest request,
            @RequestParam(defaultValue = "0") int page
    ) {
        UUID userId = requirePrincipal(authentication).userId();
        return ResponseEntity.ok()
                .contentType(OPDS_JSON_MEDIA_TYPE)
                .body(catalogService.buildV2SeriesIndexFeed(userId, publicBasePath(request), page));
    }

    @GetMapping(value = "/v2/series/{seriesKey}", produces = "application/opds+json;charset=utf-8")
    public ResponseEntity<Map<String, Object>> v2SeriesDetail(
            Authentication authentication,
            HttpServletRequest request,
            @PathVariable String seriesKey
    ) {
        UUID userId = requirePrincipal(authentication).userId();
        return ResponseEntity.ok()
                .contentType(OPDS_JSON_MEDIA_TYPE)
                .body(catalogService.buildV2SeriesDetailFeed(userId, publicBasePath(request), seriesKey));
    }

    @GetMapping(value = "/v2/collections", produces = "application/opds+json;charset=utf-8")
    public ResponseEntity<Map<String, Object>> v2Collections(Authentication authentication, HttpServletRequest request) {
        UUID userId = requirePrincipal(authentication).userId();
        return ResponseEntity.ok()
                .contentType(OPDS_JSON_MEDIA_TYPE)
                .body(catalogService.buildV2CollectionsIndexFeed(userId, publicBasePath(request)));
    }

    @GetMapping(value = "/v2/collections/{collectionId}", produces = "application/opds+json;charset=utf-8")
    public ResponseEntity<Map<String, Object>> v2CollectionItems(
            Authentication authentication,
            HttpServletRequest request,
            @PathVariable UUID collectionId,
            @RequestParam(defaultValue = "0") int page
    ) {
        UUID userId = requirePrincipal(authentication).userId();
        return ResponseEntity.ok()
                .contentType(OPDS_JSON_MEDIA_TYPE)
                .body(catalogService.buildV2AcquisitionFeed(
                        userId, publicBasePath(request), "书单 / Collection",
                        ReaderOpdsCatalogService.OPDS_V20_BASE + "/collections/" + collectionId,
                        null, null, collectionId, "collection_order", page));
    }

    // -------------------------------------------------------------------------
    // Acquisition & Cover Streaming
    // -------------------------------------------------------------------------

    @GetMapping("/items/{itemId}/download")
    public ResponseEntity<StreamingResponseBody> downloadItem(
            Authentication authentication,
            @PathVariable UUID itemId
    ) {
        UUID userId = requirePrincipal(authentication).userId();
        OpdsDownloadHandle handle = catalogService.prepareDownload(userId, itemId);
        ContentDisposition disposition = ContentDisposition.attachment()
                .filename(handle.fileName(), StandardCharsets.UTF_8)
                .build();
        ResponseEntity.BodyBuilder builder = ResponseEntity.ok()
                .contentType(MediaType.parseMediaType(handle.mimeType()))
                .header(HttpHeaders.CONTENT_DISPOSITION, disposition.toString());
        if (handle.sizeBytes() > 0) {
            builder.contentLength(handle.sizeBytes());
        }
        return builder.body(out -> catalogService.streamFile(handle, out));
    }

    @GetMapping("/items/{itemId}/cover")
    public ResponseEntity<StreamingResponseBody> coverImage(
            Authentication authentication,
            @PathVariable UUID itemId
    ) {
        UUID userId = requirePrincipal(authentication).userId();
        OpdsDownloadHandle handle = catalogService.prepareCoverDownload(userId, itemId);
        if (handle == null) {
            return ResponseEntity.notFound().build();
        }
        ResponseEntity.BodyBuilder builder = ResponseEntity.ok()
                .contentType(MediaType.parseMediaType(handle.mimeType()))
                .cacheControl(CacheControl.maxAge(Duration.ofHours(6)).cachePrivate());
        if (handle.sizeBytes() > 0) {
            builder.contentLength(handle.sizeBytes());
        }
        return builder.body(out -> catalogService.streamFile(handle, out));
    }

    private String publicBasePath(HttpServletRequest request) {
        return catalogService.resolvePublicBasePath(request.getContextPath());
    }

    private OpdsPrincipal requirePrincipal(Authentication authentication) {
        if (authentication == null || !(authentication.getPrincipal() instanceof OpdsPrincipal principal)) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED, "OPDS 令牌未认证");
        }
        return principal;
    }
}
