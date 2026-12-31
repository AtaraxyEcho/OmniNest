package com.omninest.modules.reader.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.modules.file.dto.FileContentStream;
import com.omninest.modules.file.dto.FileDescriptor;
import com.omninest.modules.file.service.FileLifecycleGuard;
import com.omninest.modules.file.service.FileMetadataQueryService;
import com.omninest.modules.file.service.FileQueryService;
import com.omninest.modules.reader.domain.ReaderItem;
import com.omninest.modules.reader.domain.ReaderReadingStatus;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderCollectionDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderItemDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderSeriesDetailDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderSeriesSummaryDto;
import com.omninest.modules.user.service.WebShareBaseUrlService;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.URI;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.Page;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * OPDS 1.2（Atom XML）与 OPDS 2.0（JSON）外部电子书目录编排服务。
 *
 * <p>复用现有可见性、书单、系列与文件流权限校验链路，对外提供导航目录、
 * 收购目录、OpenSearch 检索以及带 OPDS 凭据直连的封面与原文件下载流。</p>
 *
 * @author OmniNest
 */
@Service
public class ReaderOpdsCatalogService {

    public static final String OPDS_V12_BASE = "/api/v1/reader/opds/v1.2";
    public static final String OPDS_V20_BASE = "/api/v1/reader/opds/v2";
    private static final String OPDS_ITEMS_BASE = "/api/v1/reader/opds/items";

    private static final String MIME_OPDS_NAV = "application/atom+xml;profile=opds-catalog;kind=navigation";
    private static final String MIME_OPDS_ACQ = "application/atom+xml;profile=opds-catalog;kind=acquisition";
    private static final String MIME_OPDS_V2 = "application/opds+json";

    private final ReaderItemService readerItemService;
    private final ReaderSeriesService readerSeriesService;
    private final ReaderCollectionService readerCollectionService;
    private final ReaderRuntimeConfigService runtimeConfigService;
    private final FileLifecycleGuard fileLifecycleGuard;
    private final FileMetadataQueryService fileMetadataQueryService;
    private final FileQueryService fileQueryService;
    private final WebShareBaseUrlService webShareBaseUrlService;

    @Autowired
    public ReaderOpdsCatalogService(
            ReaderItemService readerItemService,
            ReaderSeriesService readerSeriesService,
            ReaderCollectionService readerCollectionService,
            ReaderRuntimeConfigService runtimeConfigService,
            FileLifecycleGuard fileLifecycleGuard,
            FileMetadataQueryService fileMetadataQueryService,
            FileQueryService fileQueryService,
            @Autowired(required = false) WebShareBaseUrlService webShareBaseUrlService
    ) {
        this.readerItemService = readerItemService;
        this.readerSeriesService = readerSeriesService;
        this.readerCollectionService = readerCollectionService;
        this.runtimeConfigService = runtimeConfigService;
        this.fileLifecycleGuard = fileLifecycleGuard;
        this.fileMetadataQueryService = fileMetadataQueryService;
        this.fileQueryService = fileQueryService;
        this.webShareBaseUrlService = webShareBaseUrlService;
    }

    ReaderOpdsCatalogService(
            ReaderItemService readerItemService,
            ReaderSeriesService readerSeriesService,
            ReaderCollectionService readerCollectionService,
            ReaderRuntimeConfigService runtimeConfigService,
            FileLifecycleGuard fileLifecycleGuard,
            FileMetadataQueryService fileMetadataQueryService,
            FileQueryService fileQueryService
    ) {
        this(readerItemService, readerSeriesService, readerCollectionService, runtimeConfigService,
                fileLifecycleGuard, fileMetadataQueryService, fileQueryService, null);
    }

    /**
     * 解析 OPDS 链接对外可见的子路径前缀（如 {@code /omninest}）。
     *
     * <p>生产 Nginx 子路径部署在网关层剥离前缀且关闭转发头策略，
     * {@code request.getContextPath()} 恒为空串，因此优先从 {@code omninest.setup.web-base-url}
     * 路径段提取权威子路径前缀。</p>
     */
    public String resolvePublicBasePath(String servletContextPath) {
        if (webShareBaseUrlService != null) {
            String shareBase = webShareBaseUrlService.resolveShareBaseUrl();
            if (shareBase != null && !shareBase.isBlank()) {
                try {
                    String path = URI.create(shareBase).getPath();
                    String normalized = normalizeContextPath(path);
                    if (!normalized.isEmpty()) {
                        return normalized;
                    }
                } catch (IllegalArgumentException ignored) {
                    // 回退 servletContextPath
                }
            }
        }
        return normalizeContextPath(servletContextPath);
    }

    // -------------------------------------------------------------------------
    // OPDS 1.2 (Atom XML)
    // -------------------------------------------------------------------------

    @Transactional(readOnly = true)
    public String buildV12RootFeed(String contextPath) {
        String base = normalizeContextPath(contextPath) + OPDS_V12_BASE;
        String updated = Instant.now().toString();
        StringBuilder xml = new StringBuilder(2048);
        appendAtomHeader(xml, "urn:omninest:opds:root", "OmniNest Library", updated, base, true, base + "/opensearch.xml");
        appendNavEntry(xml, "urn:omninest:opds:recent", "最近入库 / Recently Added", updated,
                "按入库时间浏览最新添加的图书与漫画", base + "/recent", MIME_OPDS_ACQ);
        appendNavEntry(xml, "urn:omninest:opds:reading", "正在阅读 / Currently Reading", updated,
                "当前阅读中的书目", base + "/reading", MIME_OPDS_ACQ);
        appendNavEntry(xml, "urn:omninest:opds:all", "全部书库 / All Books", updated,
                "浏览个人与共享空间的全部可读条目", base + "/all", MIME_OPDS_ACQ);
        appendNavEntry(xml, "urn:omninest:opds:series", "按系列浏览 / Series", updated,
                "多卷图书与漫画系列聚合目录", base + "/series", MIME_OPDS_NAV);
        appendNavEntry(xml, "urn:omninest:opds:collections", "自定义书单 / Collections", updated,
                "按个人自定义书单浏览", base + "/collections", MIME_OPDS_NAV);
        xml.append("</feed>\n");
        return xml.toString();
    }

    public String buildV12OpenSearchXml(String contextPath) {
        String searchTemplate = normalizeContextPath(contextPath) + OPDS_V12_BASE + "/search?q={searchTerms}";
        return "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
                + "<OpenSearchDescription xmlns=\"http://a9.com/-/spec/opensearch/1.1/\">\n"
                + "  <ShortName>OmniNest Library</ShortName>\n"
                + "  <Description>Search books and comics in OmniNest</Description>\n"
                + "  <InputEncoding>UTF-8</InputEncoding>\n"
                + "  <OutputEncoding>UTF-8</OutputEncoding>\n"
                + "  <Url type=\"" + MIME_OPDS_ACQ + "\" template=\"" + xmlEscape(searchTemplate) + "\"/>\n"
                + "</OpenSearchDescription>\n";
    }

    @Transactional(readOnly = true)
    public String buildV12AcquisitionFeed(
            UUID userId,
            String contextPath,
            String feedId,
            String title,
            String selfPath,
            String query,
            String readingStatus,
            UUID collectionId,
            String sortBy,
            int page
    ) {
        int safePage = Math.max(0, page);
        int size = runtimeConfigService.opdsPageSize();
        Page<ReaderItemDto> itemPage = readerItemService.listItemsPage(
                userId,
                null,
                null,
                null,
                query,
                false,
                readingStatus,
                collectionId,
                null,
                null,
                null,
                sortBy,
                "collection_order".equals(sortBy) ? "asc" : "desc",
                safePage,
                size
        );
        return renderV12AcquisitionXml(
                contextPath,
                feedId,
                title,
                selfPath,
                itemPage.getContent(),
                safePage,
                itemPage.hasNext(),
                itemPage.getTotalElements()
        );
    }

    @Transactional(readOnly = true)
    public String buildV12SeriesIndexFeed(UUID userId, String contextPath, int page) {
        int safePage = Math.max(0, page);
        int size = runtimeConfigService.opdsPageSize();
        Page<ReaderSeriesSummaryDto> seriesPage = readerSeriesService.listSeries(
                userId, null, safePage, size);
        String base = normalizeContextPath(contextPath) + OPDS_V12_BASE;
        String selfHref = base + "/series?page=" + safePage;
        String updated = Instant.now().toString();
        StringBuilder xml = new StringBuilder(2048);
        appendAtomHeader(xml, "urn:omninest:opds:series", "系列目录 / Series", updated, selfHref, true,
                base + "/opensearch.xml");
        if (safePage > 0) {
            appendLink(xml, "previous", base + "/series?page=" + (safePage - 1), MIME_OPDS_NAV);
        }
        if (seriesPage.hasNext()) {
            appendLink(xml, "next", base + "/series?page=" + (safePage + 1), MIME_OPDS_NAV);
        }
        for (ReaderSeriesSummaryDto summary : seriesPage.getContent()) {
            String summaryText = "共 " + summary.volumeCount() + " 卷 · 已完读 " + summary.completedVolumeCount() + " 卷";
            appendNavEntry(
                    xml,
                    "urn:omninest:opds:series:" + summary.seriesKey(),
                    summary.seriesName(),
                    summary.lastReadAt() != null ? summary.lastReadAt().toString() : updated,
                    summaryText,
                    base + "/series/" + urlEncode(summary.seriesKey()),
                    MIME_OPDS_ACQ
            );
        }
        xml.append("</feed>\n");
        return xml.toString();
    }

    @Transactional(readOnly = true)
    public String buildV12SeriesDetailFeed(UUID userId, String contextPath, String seriesKey) {
        ReaderSeriesDetailDto detail = readerSeriesService.getSeriesDetail(userId, seriesKey, null);
        return renderV12AcquisitionXml(
                contextPath,
                "urn:omninest:opds:series:" + detail.seriesKey(),
                detail.seriesName(),
                OPDS_V12_BASE + "/series/" + urlEncode(detail.seriesKey()),
                detail.volumes(),
                0,
                false,
                detail.volumes().size()
        );
    }

    @Transactional(readOnly = true)
    public String buildV12CollectionsIndexFeed(UUID userId, String contextPath) {
        List<ReaderCollectionDto> collections = readerCollectionService.listCollections(userId);
        String base = normalizeContextPath(contextPath) + OPDS_V12_BASE;
        String updated = Instant.now().toString();
        StringBuilder xml = new StringBuilder(2048);
        appendAtomHeader(xml, "urn:omninest:opds:collections", "自定义书单 / Collections", updated,
                base + "/collections", true, base + "/opensearch.xml");
        for (ReaderCollectionDto col : collections) {
            String summary = (col.description() != null && !col.description().isBlank()
                    ? col.description() + " · "
                    : "") + col.itemCount() + " 本";
            appendNavEntry(
                    xml,
                    "urn:omninest:opds:collection:" + col.id(),
                    col.name(),
                    col.updatedAt() != null ? col.updatedAt().toString() : updated,
                    summary,
                    base + "/collections/" + col.id(),
                    MIME_OPDS_ACQ
            );
        }
        xml.append("</feed>\n");
        return xml.toString();
    }

    // -------------------------------------------------------------------------
    // OPDS 2.0 (JSON)
    // -------------------------------------------------------------------------

    @Transactional(readOnly = true)
    public Map<String, Object> buildV2RootFeed(String contextPath) {
        String base = normalizeContextPath(contextPath) + OPDS_V20_BASE;
        Map<String, Object> feed = new LinkedHashMap<>();
        feed.put("metadata", Map.of(
                "title", "OmniNest Library",
                "modified", Instant.now().toString()
        ));
        feed.put("links", List.of(
                Map.of("rel", "self", "href", base, "type", MIME_OPDS_V2),
                Map.of("rel", "search", "href", base + "/search{?q}", "type", MIME_OPDS_V2, "templated", true)
        ));
        feed.put("navigation", List.of(
                Map.of("title", "最近入库 / Recently Added", "href", base + "/recent", "type", MIME_OPDS_V2),
                Map.of("title", "正在阅读 / Currently Reading", "href", base + "/reading", "type", MIME_OPDS_V2),
                Map.of("title", "全部书库 / All Books", "href", base + "/all", "type", MIME_OPDS_V2),
                Map.of("title", "按系列浏览 / Series", "href", base + "/series", "type", MIME_OPDS_V2),
                Map.of("title", "自定义书单 / Collections", "href", base + "/collections", "type", MIME_OPDS_V2)
        ));
        return feed;
    }

    @Transactional(readOnly = true)
    public Map<String, Object> buildV2AcquisitionFeed(
            UUID userId,
            String contextPath,
            String title,
            String selfPath,
            String query,
            String readingStatus,
            UUID collectionId,
            String sortBy,
            int page
    ) {
        int safePage = Math.max(0, page);
        int size = runtimeConfigService.opdsPageSize();
        Page<ReaderItemDto> itemPage = readerItemService.listItemsPage(
                userId,
                null,
                null,
                null,
                query,
                false,
                readingStatus,
                collectionId,
                null,
                null,
                null,
                sortBy,
                "collection_order".equals(sortBy) ? "asc" : "desc",
                safePage,
                size
        );
        return renderV2PublicationFeed(
                contextPath,
                title,
                selfPath,
                itemPage.getContent(),
                safePage,
                size,
                itemPage.hasNext(),
                itemPage.getTotalElements()
        );
    }

    @Transactional(readOnly = true)
    public Map<String, Object> buildV2SeriesIndexFeed(UUID userId, String contextPath, int page) {
        int safePage = Math.max(0, page);
        int size = runtimeConfigService.opdsPageSize();
        Page<ReaderSeriesSummaryDto> seriesPage = readerSeriesService.listSeries(
                userId, null, safePage, size);
        String base = normalizeContextPath(contextPath) + OPDS_V20_BASE;
        List<Map<String, Object>> nav = new ArrayList<>();
        for (ReaderSeriesSummaryDto s : seriesPage.getContent()) {
            nav.add(Map.of(
                    "title", Objects.requireNonNullElse(s.seriesName(), ""),
                    "href", base + "/series/" + urlEncode(Objects.requireNonNullElse(s.seriesKey(), "")),
                    "type", MIME_OPDS_V2,
                    "properties", Map.of("numberOfItems", s.volumeCount())
            ));
        }
        Map<String, Object> feed = new LinkedHashMap<>();
        feed.put("metadata", Map.of(
                "title", "系列目录 / Series",
                "numberOfItems", seriesPage.getTotalElements(),
                "itemsPerPage", size,
                "currentPage", safePage + 1
        ));
        feed.put("links", buildV2Links(base + "/series", safePage, seriesPage.hasNext()));
        feed.put("navigation", nav);
        return feed;
    }

    @Transactional(readOnly = true)
    public Map<String, Object> buildV2SeriesDetailFeed(UUID userId, String contextPath, String seriesKey) {
        ReaderSeriesDetailDto detail = readerSeriesService.getSeriesDetail(userId, seriesKey, null);
        return renderV2PublicationFeed(
                contextPath,
                detail.seriesName(),
                OPDS_V20_BASE + "/series/" + urlEncode(detail.seriesKey()),
                detail.volumes(),
                0,
                Math.max(1, detail.volumes().size()),
                false,
                detail.volumes().size()
        );
    }

    @Transactional(readOnly = true)
    public Map<String, Object> buildV2CollectionsIndexFeed(UUID userId, String contextPath) {
        List<ReaderCollectionDto> collections = readerCollectionService.listCollections(userId);
        String base = normalizeContextPath(contextPath) + OPDS_V20_BASE;
        List<Map<String, Object>> nav = new ArrayList<>();
        for (ReaderCollectionDto col : collections) {
            nav.add(Map.of(
                    "title", Objects.requireNonNullElse(col.name(), ""),
                    "href", base + "/collections/" + col.id(),
                    "type", MIME_OPDS_V2,
                    "properties", Map.of("numberOfItems", col.itemCount())
            ));
        }
        Map<String, Object> feed = new LinkedHashMap<>();
        feed.put("metadata", Map.of("title", "自定义书单 / Collections", "numberOfItems", collections.size()));
        feed.put("links", List.of(Map.of("rel", "self", "href", base + "/collections", "type", MIME_OPDS_V2)));
        feed.put("navigation", nav);
        return feed;
    }

    // -------------------------------------------------------------------------
    // OPDS Authorized Acquisition & Cover Streaming (outside transaction)
    // -------------------------------------------------------------------------

    public OpdsDownloadHandle prepareDownload(UUID userId, UUID itemId) {
        ReaderItem item = readerItemService.requireItem(userId, itemId);
        if (item.getFileNodeId() == null) {
            throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "该条目未关联可下载文件");
        }
        // 原文件下载必须校验共享空间 CAN_DOWNLOAD 权限，防止仅具浏览权限的成员借 OPDS 绕过下载限制。
        FileDescriptor descriptor = fileLifecycleGuard.requireReadable(userId, item.getFileNodeId());
        fileLifecycleGuard.requireDownloadableByUser(userId, item.getFileNodeId());
        String fileName = descriptor.name() != null && !descriptor.name().isBlank()
                ? descriptor.name()
                : safeDownloadFileName(item);
        String mime = acquisitionMimeType(item.getItemType());
        return new OpdsDownloadHandle(descriptor.ownerUserId(), descriptor.id(), fileName, mime, descriptor.sizeBytes());
    }

    public void streamFile(OpdsDownloadHandle handle, OutputStream outputStream) throws IOException {
        try (FileContentStream stream = fileQueryService.openOwnedFileContent(handle.fileOwnerId(), handle.fileNodeId());
             InputStream in = stream.inputStream()) {
            in.transferTo(outputStream);
        }
    }

    public OpdsDownloadHandle prepareCoverDownload(UUID userId, UUID itemId) {
        try {
            ReaderItemService.DownloadDescriptor descriptor = readerItemService.prepareCoverDownload(userId, itemId);
            return new OpdsDownloadHandle(
                    descriptor.requesterUserId(),
                    descriptor.fileNodeId(),
                    descriptor.fileName() != null && !descriptor.fileName().isBlank()
                            ? descriptor.fileName()
                            : "cover.jpg",
                    descriptor.contentType(),
                    descriptor.sizeBytes()
            );
        } catch (BusinessException ex) {
            if (ex.errorCode() == ErrorCode.FILE_NOT_FOUND) {
                return null;
            }
            throw ex;
        }
    }

    public record OpdsDownloadHandle(
            UUID fileOwnerId,
            UUID fileNodeId,
            String fileName,
            String mimeType,
            long sizeBytes
    ) {
    }

    // -------------------------------------------------------------------------
    // Helpers
    // -------------------------------------------------------------------------

    private String renderV12AcquisitionXml(
            String contextPath,
            String feedId,
            String title,
            String selfPath,
            List<ReaderItemDto> items,
            int page,
            boolean hasNext,
            long totalElements
    ) {
        String ctx = normalizeContextPath(contextPath);
        String selfBase = ctx + selfPath;
        String joiner = selfBase.contains("?") ? "&" : "?";
        String updated = Instant.now().toString();
        StringBuilder xml = new StringBuilder(4096);
        appendAtomHeader(xml, feedId, title, updated, selfBase + joiner + "page=" + page, false,
                ctx + OPDS_V12_BASE + "/opensearch.xml");
        xml.append("  <opensearch:totalResults>").append(totalElements).append("</opensearch:totalResults>\n");
        if (page > 0) {
            appendLink(xml, "previous", selfBase + joiner + "page=" + (page - 1), MIME_OPDS_ACQ);
        }
        if (hasNext) {
            appendLink(xml, "next", selfBase + joiner + "page=" + (page + 1), MIME_OPDS_ACQ);
        }
        for (ReaderItemDto item : items) {
            xml.append("  <entry>\n");
            xml.append("    <id>urn:omninest:book:").append(item.id()).append("</id>\n");
            xml.append("    <title>").append(xmlEscape(item.title())).append("</title>\n");
            xml.append("    <updated>")
                    .append(item.updatedAt() != null ? item.updatedAt().toString() : updated)
                    .append("</updated>\n");
            if (item.authorName() != null && !item.authorName().isBlank()) {
                xml.append("    <author><name>").append(xmlEscape(item.authorName())).append("</name></author>\n");
            }
            if (item.language() != null && !item.language().isBlank()) {
                xml.append("    <dc:language>").append(xmlEscape(item.language())).append("</dc:language>\n");
            }
            if (item.publisher() != null && !item.publisher().isBlank()) {
                xml.append("    <dc:publisher>").append(xmlEscape(item.publisher())).append("</dc:publisher>\n");
            }
            if (item.description() != null && !item.description().isBlank()) {
                xml.append("    <summary type=\"text\">").append(xmlEscape(item.description())).append("</summary>\n");
            }
            if (hasLocalCover(item)) {
                String coverHref = ctx + OPDS_ITEMS_BASE + "/" + item.id() + "/cover";
                xml.append("    <link rel=\"http://opds-spec.org/image\" href=\"")
                        .append(xmlEscape(coverHref)).append("\" type=\"image/jpeg\"/>\n");
                xml.append("    <link rel=\"http://opds-spec.org/image/thumbnail\" href=\"")
                        .append(xmlEscape(coverHref)).append("\" type=\"image/jpeg\"/>\n");
            }
            String downloadHref = ctx + OPDS_ITEMS_BASE + "/" + item.id() + "/download";
            xml.append("    <link rel=\"http://opds-spec.org/acquisition\" href=\"")
                    .append(xmlEscape(downloadHref))
                    .append("\" type=\"")
                    .append(xmlEscape(acquisitionMimeType(item.itemType())))
                    .append("\"/>\n");
            xml.append("  </entry>\n");
        }
        xml.append("</feed>\n");
        return xml.toString();
    }

    private Map<String, Object> renderV2PublicationFeed(
            String contextPath,
            String title,
            String selfPath,
            List<ReaderItemDto> items,
            int page,
            int size,
            boolean hasNext,
            long totalElements
    ) {
        String ctx = normalizeContextPath(contextPath);
        String selfBase = ctx + selfPath;
        List<Map<String, Object>> publications = new ArrayList<>(items.size());
        for (ReaderItemDto item : items) {
            Map<String, Object> meta = new LinkedHashMap<>();
            meta.put("@type", "http://schema.org/Book");
            meta.put("identifier", "urn:omninest:book:" + item.id());
            meta.put("title", item.title());
            if (item.authorName() != null && !item.authorName().isBlank()) {
                meta.put("author", Map.of("name", item.authorName()));
            }
            if (item.language() != null && !item.language().isBlank()) {
                meta.put("language", item.language());
            }
            if (item.publisher() != null && !item.publisher().isBlank()) {
                meta.put("publisher", item.publisher());
            }
            if (item.description() != null && !item.description().isBlank()) {
                meta.put("description", item.description());
            }
            if (item.seriesName() != null && !item.seriesName().isBlank()) {
                Map<String, Object> seriesMeta = new LinkedHashMap<>();
                seriesMeta.put("name", item.seriesName());
                if (item.volumeNumber() != null) {
                    seriesMeta.put("position", item.volumeNumber());
                }
                meta.put("belongsTo", Map.of("series", seriesMeta));
            }
            if (item.updatedAt() != null) {
                meta.put("modified", item.updatedAt().toString());
            }
            Map<String, Object> pub = new LinkedHashMap<>();
            pub.put("metadata", meta);
            pub.put("links", List.of(Map.of(
                    "rel", "http://opds-spec.org/acquisition",
                    "href", ctx + OPDS_ITEMS_BASE + "/" + item.id() + "/download",
                    "type", acquisitionMimeType(item.itemType())
            )));
            if (hasLocalCover(item)) {
                pub.put("images", List.of(Map.of(
                        "href", ctx + OPDS_ITEMS_BASE + "/" + item.id() + "/cover",
                        "type", "image/jpeg"
                )));
            }
            publications.add(pub);
        }
        Map<String, Object> feed = new LinkedHashMap<>();
        feed.put("metadata", Map.of(
                "title", Objects.requireNonNullElse(title, ""),
                "numberOfItems", totalElements,
                "itemsPerPage", size,
                "currentPage", page + 1
        ));
        feed.put("links", buildV2Links(selfBase, page, hasNext));
        feed.put("publications", publications);
        return feed;
    }

    private static boolean hasLocalCover(ReaderItemDto item) {
        return item != null
                && item.coverUrl() != null
                && item.coverUrl().startsWith("/api/v1/reader/items/");
    }

    private List<Map<String, Object>> buildV2Links(String selfBase, int page, boolean hasNext) {
        String joiner = selfBase.contains("?") ? "&" : "?";
        List<Map<String, Object>> links = new ArrayList<>();
        links.add(Map.of("rel", "self", "href", selfBase + joiner + "page=" + page, "type", MIME_OPDS_V2));
        if (page > 0) {
            links.add(Map.of("rel", "previous", "href", selfBase + joiner + "page=" + (page - 1), "type", MIME_OPDS_V2));
        }
        if (hasNext) {
            links.add(Map.of("rel", "next", "href", selfBase + joiner + "page=" + (page + 1), "type", MIME_OPDS_V2));
        }
        return links;
    }

    private void appendAtomHeader(
            StringBuilder xml,
            String id,
            String title,
            String updated,
            String selfHref,
            boolean navigation,
            String openSearchHref
    ) {
        xml.append("<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n");
        xml.append("<feed xmlns=\"http://www.w3.org/2005/Atom\" ")
                .append("xmlns:dc=\"http://purl.org/dc/terms/\" ")
                .append("xmlns:opds=\"http://opds-spec.org/2010/catalog\" ")
                .append("xmlns:opensearch=\"http://a9.com/-/spec/opensearch/1.1/\">\n");
        xml.append("  <id>").append(xmlEscape(id)).append("</id>\n");
        xml.append("  <title>").append(xmlEscape(title)).append("</title>\n");
        xml.append("  <updated>").append(xmlEscape(updated)).append("</updated>\n");
        appendLink(xml, "self", selfHref, navigation ? MIME_OPDS_NAV : MIME_OPDS_ACQ);
        appendLink(xml, "start", openSearchHref.replace("/opensearch.xml", ""), MIME_OPDS_NAV);
        appendLink(xml, "search", openSearchHref, "application/opensearchdescription+xml");
    }

    private void appendNavEntry(
            StringBuilder xml,
            String id,
            String title,
            String updated,
            String summary,
            String href,
            String type
    ) {
        xml.append("  <entry>\n");
        xml.append("    <id>").append(xmlEscape(id)).append("</id>\n");
        xml.append("    <title>").append(xmlEscape(title)).append("</title>\n");
        xml.append("    <updated>").append(xmlEscape(updated)).append("</updated>\n");
        xml.append("    <content type=\"text\">").append(xmlEscape(summary)).append("</content>\n");
        xml.append("    <link rel=\"subsection\" href=\"").append(xmlEscape(href))
                .append("\" type=\"").append(xmlEscape(type)).append("\"/>\n");
        xml.append("  </entry>\n");
    }

    private void appendLink(StringBuilder xml, String rel, String href, String type) {
        xml.append("  <link rel=\"").append(xmlEscape(rel))
                .append("\" href=\"").append(xmlEscape(href))
                .append("\" type=\"").append(xmlEscape(type)).append("\"/>\n");
    }

    public static String acquisitionMimeType(String itemType) {
        if (itemType == null) {
            return "application/octet-stream";
        }
        return switch (itemType.toUpperCase(Locale.ROOT)) {
            case "EPUB" -> "application/epub+zip";
            case "PDF" -> "application/pdf";
            case "TXT" -> "text/plain;charset=utf-8";
            case "MD" -> "text/markdown;charset=utf-8";
            case "CBZ", "ZIP" -> "application/vnd.comicbook+zip";
            case "CB7" -> "application/x-7z-compressed";
            case "MOBI" -> "application/x-mobipocket-ebook";
            case "AZW3" -> "application/vnd.amazon.ebook";
            default -> "application/octet-stream";
        };
    }

    public static String readingStatusFilterReading() {
        return ReaderReadingStatus.READING;
    }

    private static String safeDownloadFileName(ReaderItem item) {
        String ext = item.getItemType() == null ? "bin" : item.getItemType().toLowerCase(Locale.ROOT);
        String title = item.getTitle() == null || item.getTitle().isBlank() ? item.getId().toString() : item.getTitle();
        String sanitized = title.replaceAll("[\\\\/:*?\"<>|]+", "_").trim();
        return sanitized.isEmpty() ? item.getId() + "." + ext : sanitized + "." + ext;
    }

    private static String normalizeContextPath(String contextPath) {
        if (contextPath == null || contextPath.isBlank() || "/".equals(contextPath)) {
            return "";
        }
        return contextPath.endsWith("/") ? contextPath.substring(0, contextPath.length() - 1) : contextPath;
    }

    private static String urlEncode(String raw) {
        return URLEncoder.encode(raw, StandardCharsets.UTF_8);
    }

    private static String xmlEscape(String value) {
        if (value == null) {
            return "";
        }
        StringBuilder sb = new StringBuilder(value.length() + 16);
        for (int i = 0; i < value.length(); i++) {
            char c = value.charAt(i);
            switch (c) {
                case '&' -> sb.append("&amp;");
                case '<' -> sb.append("&lt;");
                case '>' -> sb.append("&gt;");
                case '"' -> sb.append("&quot;");
                case '\'' -> sb.append("&apos;");
                default -> {
                    if (c >= 0x20 || c == '\n' || c == '\r' || c == '\t') {
                        sb.append(c);
                    }
                }
            }
        }
        return sb.toString();
    }
}
