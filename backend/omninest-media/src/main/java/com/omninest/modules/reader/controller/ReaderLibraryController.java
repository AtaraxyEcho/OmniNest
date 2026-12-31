package com.omninest.modules.reader.controller;

import com.omninest.common.api.ApiResponse;
import com.omninest.common.audit.AdminAuditRecorder;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.ratelimit.RateLimitService;
import com.omninest.common.security.CurrentUser;
import com.omninest.common.security.CurrentUserContext;
import com.omninest.common.security.Permissions;
import com.omninest.modules.reader.domain.ReaderItem;
import com.omninest.modules.file.dto.FilePurgeTaskDto;
import com.omninest.modules.reader.dto.ReaderDtos;
import com.omninest.modules.reader.dto.ReaderDtos.CreateAnnotationRequest;
import com.omninest.modules.reader.dto.ReaderDtos.CreateBookmarkRequest;
import com.omninest.modules.reader.dto.ReaderDtos.CreateNoteRequest;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderAnnotationDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderBookmarkDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderDashboardDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderItemDetailDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderItemDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderNoteDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderReadingStatsDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderScrapeApplyRequest;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderScrapeBatchRequest;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderScrapeBatchResponse;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderScrapeCandidateDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderStatsOverviewDto;
import com.omninest.modules.reader.dto.ReaderDtos.RecordSessionRequest;
import com.omninest.modules.reader.dto.ReaderDtos.UpdateAnnotationRequest;
import com.omninest.modules.reader.dto.ReaderDtos.UpdateItemMetadataRequest;
import com.omninest.modules.reader.dto.ReaderDtos.UpdateNoteRequest;
import com.omninest.modules.reader.dto.ReaderDtos.UpdateProgressRequest;
import com.omninest.modules.reader.dto.ReaderFileTicketDto;
import com.omninest.modules.reader.event.ReaderScrapeEvent;
import com.omninest.modules.reader.service.ComicPageAssetService.PageDownloadDescriptor;
import com.omninest.common.api.PageResponse;
import com.omninest.modules.reader.service.ReaderComicManifestDtos.ComicManifestDto;
import com.omninest.modules.reader.service.ReaderAnnotationService;
import com.omninest.modules.reader.service.ReaderBookshelfService;
import com.omninest.modules.reader.service.ReaderBookmarkService;
import com.omninest.modules.reader.service.ReaderDashboardService;
import com.omninest.modules.reader.service.ReaderComicManifestService;
import com.omninest.modules.reader.service.ReaderCoverThumbnailService;
import com.omninest.modules.reader.service.ReaderImportService;
import com.omninest.modules.reader.service.ReaderItemService;
import com.omninest.modules.reader.service.ReaderNoteService;
import com.omninest.modules.reader.service.ReaderProgressService;
import com.omninest.modules.reader.service.ReaderScrapeService;
import com.omninest.modules.reader.service.ReaderStatsService;
import com.omninest.modules.reader.service.model.ReaderCoverDraft;
import com.omninest.modules.reader.service.ReaderTextManifestService;
import com.omninest.modules.reader.service.ReaderTextParseSubmissionService;
import com.omninest.modules.reader.service.ReaderTxtChapterTextService;
import com.omninest.common.security.FreshAdminActorVerifier;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import java.util.Locale;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.validation.Valid;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.http.HttpStatus;
import org.springframework.http.CacheControl;
import java.util.ArrayList;
import java.time.Duration;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.Size;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.ContentDisposition;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.servlet.mvc.method.annotation.StreamingResponseBody;

/**
 * 阅读器控制器：提供阅读条目、进度、书签、批注、笔记、书架、统计等 REST API。
 */
@Tag(name = "阅读器", description = "阅读资源的管理与阅读操作")
@RestController
public class ReaderLibraryController {

    /** 旧版全量列表接口的返回上限，避免无界加载。 */
    private static final int LEGACY_LIST_LIMIT = 500;
    private static final int MAX_SCRAPE_COVER_URL_LENGTH = 2048;

    private final CurrentUserContext currentUserContext;
    private final ReaderDashboardService readerDashboardService;
    private final ReaderItemService readerItemService;
    private final ReaderCoverThumbnailService readerCoverThumbnailService;
    private final ReaderProgressService readerProgressService;
    private final ReaderBookmarkService readerBookmarkService;
    private final ReaderAnnotationService readerAnnotationService;
    private final ReaderNoteService readerNoteService;
    private final ReaderBookshelfService readerBookshelfService;
    private final ReaderStatsService readerStatsService;
    private final ReaderImportService readerImportService;
    private final ReaderComicManifestService comicManifestService;
    private final ReaderTextManifestService textManifestService;
    private final ReaderTxtChapterTextService chapterTextService;
    private final ReaderTextParseSubmissionService textParseSubmissionService;
    private final ReaderScrapeService readerScrapeService;
    private final FreshAdminActorVerifier adminActorGuard;
    private final AdminAuditRecorder adminAuditRecorder;
    private final RateLimitService rateLimitService;

    @Autowired
    public ReaderLibraryController(
            CurrentUserContext currentUserContext,
            ReaderDashboardService readerDashboardService,
            ReaderItemService readerItemService,
            ReaderCoverThumbnailService readerCoverThumbnailService,
            ReaderProgressService readerProgressService,
            ReaderBookmarkService readerBookmarkService,
            ReaderAnnotationService readerAnnotationService,
            ReaderNoteService readerNoteService,
            ReaderBookshelfService readerBookshelfService,
            ReaderStatsService readerStatsService,
            ReaderImportService readerImportService,
            ReaderComicManifestService comicManifestService,
            ReaderTextManifestService textManifestService,
            ReaderTxtChapterTextService chapterTextService,
            ReaderTextParseSubmissionService textParseSubmissionService,
            ReaderScrapeService readerScrapeService,
            FreshAdminActorVerifier adminActorGuard,
            AdminAuditRecorder adminAuditRecorder,
            RateLimitService rateLimitService
    ) {
        this.currentUserContext = currentUserContext;
        this.readerDashboardService = readerDashboardService;
        this.readerItemService = readerItemService;
        this.readerCoverThumbnailService = readerCoverThumbnailService;
        this.readerProgressService = readerProgressService;
        this.readerBookmarkService = readerBookmarkService;
        this.readerAnnotationService = readerAnnotationService;
        this.readerNoteService = readerNoteService;
        this.readerBookshelfService = readerBookshelfService;
        this.readerStatsService = readerStatsService;
        this.readerImportService = readerImportService;
        this.comicManifestService = comicManifestService;
        this.textManifestService = textManifestService;
        this.chapterTextService = chapterTextService;
        this.textParseSubmissionService = textParseSubmissionService;
        this.readerScrapeService = readerScrapeService;
        this.adminActorGuard = adminActorGuard;
        this.adminAuditRecorder = adminAuditRecorder;
        this.rateLimitService = rateLimitService;
    }

    /** 兼容既有单测的 18 参构造器。 */
    ReaderLibraryController(
            CurrentUserContext currentUserContext,
            ReaderDashboardService readerDashboardService,
            ReaderItemService readerItemService,
            ReaderCoverThumbnailService readerCoverThumbnailService,
            ReaderProgressService readerProgressService,
            ReaderBookmarkService readerBookmarkService,
            ReaderAnnotationService readerAnnotationService,
            ReaderNoteService readerNoteService,
            ReaderBookshelfService readerBookshelfService,
            ReaderStatsService readerStatsService,
            ReaderImportService readerImportService,
            ReaderComicManifestService comicManifestService,
            ReaderTextManifestService textManifestService,
            ReaderTxtChapterTextService chapterTextService,
            ReaderTextParseSubmissionService textParseSubmissionService,
            ReaderScrapeService readerScrapeService,
            FreshAdminActorVerifier adminActorGuard,
            AdminAuditRecorder adminAuditRecorder
    ) {
        this(
                currentUserContext,
                readerDashboardService,
                readerItemService,
                readerCoverThumbnailService,
                readerProgressService,
                readerBookmarkService,
                readerAnnotationService,
                readerNoteService,
                readerBookshelfService,
                readerStatsService,
                readerImportService,
                comicManifestService,
                textManifestService,
                chapterTextService,
                textParseSubmissionService,
                readerScrapeService,
                adminActorGuard,
                adminAuditRecorder,
                null
        );
    }

    // ==================== Dashboard ====================

    /**
     * 获取阅读仪表盘数据。
     */
    @Operation(summary = "获取阅读仪表盘", description = "返回用户的阅读概览信息，包括继续阅读、最近条目等")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/reader/dashboard")
    ApiResponse<ReaderDashboardDto> dashboard() {
        return ApiResponse.success(readerDashboardService.getDashboard(currentUserContext.requireCurrentUserId()));
    }

    // ==================== Items ====================

    /**
     * 列出阅读条目，支持按类型和关键词过滤。
     *
     * @deprecated 请改用 {@code GET /api/v1/reader/items/page}；本接口最多返回 500 条。
     */
    @Deprecated
    @Operation(summary = "获取阅读条目列表（已废弃）", description = "请改用分页接口 /api/v1/reader/items/page；本接口最多返回 500 条")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/reader/items")
    ApiResponse<List<ReaderItemDto>> listItems(
            @RequestParam(required = false) String itemType,
            @RequestParam(required = false) String contentKind,
            @RequestParam(required = false) String readerType,
            @RequestParam(required = false) String query,
            HttpServletResponse response
    ) {
        response.setHeader("Deprecation", "true");
        response.setHeader("Sunset", "Sat, 31 Oct 2026 00:00:00 GMT");
        response.setHeader("Link", "</api/v1/reader/items/page>; rel=\"successor-version\"");
        var page = readerItemService.listItemsPage(
                currentUserContext.requireCurrentUserId(),
                itemType,
                contentKind,
                readerType,
                query,
                false,
                0,
                LEGACY_LIST_LIMIT);
        return ApiResponse.success(page.getContent());
    }

    @Operation(summary = "分页获取阅读条目列表", description = "按文件类型、解析类型、展示类型、阅读状态、书单、标签、系列、空间、关键词与白名单排序过滤后分页返回")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/reader/items/page")
    ApiResponse<PageResponse<ReaderItemDto>> listItemsPage(
            @RequestParam(required = false) String itemType,
            @RequestParam(required = false) String contentKind,
            @RequestParam(required = false) String readerType,
            @RequestParam(required = false) String query,
            @RequestParam(defaultValue = "false") boolean bookshelfOnly,
            @RequestParam(required = false) String readingStatus,
            @RequestParam(required = false) UUID collectionId,
            @RequestParam(required = false) String genre,
            @RequestParam(required = false) String seriesName,
            @RequestParam(required = false) String spaceType,
            @RequestParam(required = false) String sortBy,
            @RequestParam(required = false) String sortDir,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "50") int size
    ) {
        boolean hasExtendedFilters = (readingStatus != null && !readingStatus.isBlank())
                || collectionId != null
                || (genre != null && !genre.isBlank())
                || (seriesName != null && !seriesName.isBlank())
                || (spaceType != null && !spaceType.isBlank())
                || (sortBy != null && !sortBy.isBlank())
                || (sortDir != null && !sortDir.isBlank());
        var result = hasExtendedFilters
                ? readerItemService.listItemsPage(
                        currentUserContext.requireCurrentUserId(), itemType, contentKind, readerType, query,
                        bookshelfOnly, readingStatus, collectionId, genre, seriesName, spaceType, sortBy, sortDir,
                        page, size)
                : readerItemService.listItemsPage(
                        currentUserContext.requireCurrentUserId(), itemType, contentKind, readerType, query,
                        bookshelfOnly, page, size);
        return ApiResponse.success(PageResponse.of(
                result.getContent(), result.getNumber(), result.getSize(), result.getTotalElements()));
    }

    /**
     * 获取阅读条目详情（含当前阅读进度）。
     */
    @Operation(summary = "获取阅读条目详情", description = "返回指定阅读条目的详细信息，包含当前阅读进度")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/reader/items/{itemId}")
    ApiResponse<ReaderItemDetailDto> getItemDetail(@PathVariable UUID itemId) {
        return ApiResponse.success(readerItemService.getItemDetail(currentUserContext.requireCurrentUserId(), itemId));
    }

    /**
     * 删除阅读条目及所有关联数据。
     */
    @Operation(summary = "删除阅读条目", description = "删除指定的阅读条目及其关联的进度、书签、批注、笔记等数据")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_WRITE + "')")
    @DeleteMapping("/api/v1/reader/items/{itemId}")
    ApiResponse<FilePurgeTaskDto> deleteItem(
            @PathVariable UUID itemId,
            @RequestParam(defaultValue = "false") boolean cascade
    ) {
        UUID taskId = readerItemService.deleteItem(
                currentUserContext.requireCurrentUserId(),
                itemId,
                cascade
        );
        return ApiResponse.success(FilePurgeTaskDto.queued(taskId));
    }

    /**
     * 下载阅读条目的源文件。
     */
    @Operation(summary = "下载阅读文件", description = "下载指定阅读条目的源文件（EPUB/TXT）")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping(value = "/api/v1/reader/items/{itemId}/file", produces = MediaType.APPLICATION_OCTET_STREAM_VALUE)
    ResponseEntity<StreamingResponseBody> downloadFile(@PathVariable UUID itemId) {
        ReaderItemService.DownloadDescriptor descriptor = readerItemService.prepareDownload(
                currentUserContext.requirePrincipal(), itemId);
        // 使用 Spring 内置 ContentDisposition 处理 RFC 6266 编码
        ContentDisposition disposition = ContentDisposition
                .attachment()
                .filename(descriptor.fileName(), StandardCharsets.UTF_8)
                .build();
        StreamingResponseBody body = outputStream -> readerItemService.streamFile(descriptor, outputStream);
        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_DISPOSITION, disposition.toString())
                .contentLength(descriptor.sizeBytes())
                .body(body);
    }

    /**
     * 获取阅读源文件临时下载票据。
     *
     * @param itemId 阅读条目标识
     * @return 临时下载票据
     */
    @Operation(summary = "获取阅读文件下载票据", description = "返回经过当前用户授权的临时签名下载地址")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/reader/items/{itemId}/file-ticket")
    ApiResponse<ReaderFileTicketDto> createFileTicket(@PathVariable UUID itemId) {
        return ApiResponse.success(
                readerItemService.createFileTicket(currentUserContext.requirePrincipal(), itemId));
    }

    // ==================== Progress ====================

    /**
     * 更新阅读进度。
     */
    @Operation(summary = "更新阅读进度", description = "更新指定阅读条目的阅读进度（Upsert 语义）")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_WRITE + "')")
    @PutMapping("/api/v1/reader/items/{itemId}/progress")
    ApiResponse<Void> updateProgress(@PathVariable UUID itemId, @Valid @RequestBody UpdateProgressRequest request) {
        readerProgressService.updateProgress(currentUserContext.requireCurrentUserId(), itemId, request);
        return ApiResponse.success();
    }

    // ==================== Bookmarks ====================

    /**
     * 列出指定条目的所有书签。
     */
    @Operation(summary = "获取书签列表", description = "返回指定阅读条目的所有书签")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_READ + "')")
    @GetMapping("/api/v1/reader/items/{itemId}/bookmarks")
    ApiResponse<List<ReaderBookmarkDto>> listBookmarks(@PathVariable UUID itemId) {
        return ApiResponse.success(readerBookmarkService.listBookmarks(currentUserContext.requireCurrentUserId(), itemId));
    }

    /**
     * 创建书签。
     */
    @Operation(summary = "创建书签", description = "在指定阅读条目中创建书签")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_WRITE + "')")
    @PostMapping("/api/v1/reader/items/{itemId}/bookmarks")
    ApiResponse<ReaderBookmarkDto> createBookmark(@PathVariable UUID itemId, @Valid @RequestBody CreateBookmarkRequest request) {
        return ApiResponse.success(readerBookmarkService.createBookmark(currentUserContext.requireCurrentUserId(), itemId, request));
    }

    /**
     * 删除书签。
     */
    @Operation(summary = "删除书签", description = "删除指定的书签")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_WRITE + "')")
    @DeleteMapping("/api/v1/reader/bookmarks/{bookmarkId}")
    ApiResponse<Void> deleteBookmark(@PathVariable UUID bookmarkId) {
        readerBookmarkService.deleteBookmark(currentUserContext.requireCurrentUserId(), bookmarkId);
        return ApiResponse.success();
    }

    // ==================== Annotations ====================

    /**
     * 列出指定条目的所有批注。
     */
    @Operation(summary = "获取批注列表", description = "返回指定阅读条目的所有批注（高亮 + 附注）")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_READ + "')")
    @GetMapping("/api/v1/reader/items/{itemId}/annotations")
    ApiResponse<List<ReaderAnnotationDto>> listAnnotations(@PathVariable UUID itemId) {
        return ApiResponse.success(readerAnnotationService.listAnnotations(currentUserContext.requireCurrentUserId(), itemId));
    }

    /**
     * 创建批注。
     */
    @Operation(summary = "创建批注", description = "在指定阅读条目中创建高亮批注")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_WRITE + "')")
    @PostMapping("/api/v1/reader/items/{itemId}/annotations")
    ApiResponse<ReaderAnnotationDto> createAnnotation(
            @PathVariable UUID itemId,
            @Valid @RequestBody CreateAnnotationRequest request
    ) {
        return ApiResponse.success(readerAnnotationService.createAnnotation(currentUserContext.requireCurrentUserId(), itemId, request));
    }

    /**
     * 更新批注（仅允许更新备注和颜色）。
     */
    @Operation(summary = "更新批注", description = "更新指定批注的备注和颜色")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_WRITE + "')")
    @PutMapping("/api/v1/reader/annotations/{annotationId}")
    ApiResponse<ReaderAnnotationDto> updateAnnotation(@PathVariable UUID annotationId, @Valid @RequestBody UpdateAnnotationRequest request) {
        return ApiResponse.success(readerAnnotationService.updateAnnotation(currentUserContext.requireCurrentUserId(), annotationId, request));
    }

    /**
     * 删除批注。
     */
    @Operation(summary = "删除批注", description = "删除指定的批注")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_WRITE + "')")
    @DeleteMapping("/api/v1/reader/annotations/{annotationId}")
    ApiResponse<Void> deleteAnnotation(@PathVariable UUID annotationId) {
        readerAnnotationService.deleteAnnotation(currentUserContext.requireCurrentUserId(), annotationId);
        return ApiResponse.success();
    }

    // ==================== Notes ====================

    /**
     * 列出指定条目的所有笔记。
     */
    @Operation(summary = "获取笔记列表", description = "返回指定阅读条目的所有笔记")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_READ + "')")
    @GetMapping("/api/v1/reader/items/{itemId}/notes")
    ApiResponse<List<ReaderNoteDto>> listNotes(@PathVariable UUID itemId) {
        return ApiResponse.success(readerNoteService.listNotes(currentUserContext.requireCurrentUserId(), itemId));
    }

    /**
     * 创建笔记。
     */
    @Operation(summary = "创建笔记", description = "在指定阅读条目中创建笔记")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_WRITE + "')")
    @PostMapping("/api/v1/reader/items/{itemId}/notes")
    ApiResponse<ReaderNoteDto> createNote(@PathVariable UUID itemId, @Valid @RequestBody CreateNoteRequest request) {
        return ApiResponse.success(readerNoteService.createNote(currentUserContext.requireCurrentUserId(), itemId, request));
    }

    /**
     * 更新笔记。
     */
    @Operation(summary = "更新笔记", description = "更新指定笔记的内容")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_WRITE + "')")
    @PutMapping("/api/v1/reader/notes/{noteId}")
    ApiResponse<ReaderNoteDto> updateNote(@PathVariable UUID noteId, @Valid @RequestBody UpdateNoteRequest request) {
        return ApiResponse.success(readerNoteService.updateNote(currentUserContext.requireCurrentUserId(), noteId, request));
    }

    /**
     * 删除笔记。
     */
    @Operation(summary = "删除笔记", description = "删除指定的笔记")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_WRITE + "')")
    @DeleteMapping("/api/v1/reader/notes/{noteId}")
    ApiResponse<Void> deleteNote(@PathVariable UUID noteId) {
        readerNoteService.deleteNote(currentUserContext.requireCurrentUserId(), noteId);
        return ApiResponse.success();
    }

    // ==================== Bookshelf ====================

    /**
     * 设置书架状态：传入 bookshelf 时按目标状态幂等设定，缺省时保留翻转语义。
     */
    @Operation(summary = "设置书架状态", description = "将指定阅读条目加入书架或移除；传 bookshelf 为幂等设定，不传则翻转")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_WRITE + "')")
    @PostMapping("/api/v1/reader/items/{itemId}/bookshelf")
    ApiResponse<Boolean> toggleBookshelf(
            @PathVariable UUID itemId,
            @RequestParam(required = false) Boolean bookshelf
    ) {
        UUID ownerUserId = currentUserContext.requireCurrentUserId();
        if (bookshelf == null) {
            return ApiResponse.success(readerBookshelfService.toggleBookshelf(ownerUserId, itemId));
        }
        return ApiResponse.success(readerBookshelfService.setBookshelf(ownerUserId, itemId, bookshelf));
    }

    // ==================== Sessions ====================

    /**
     * 记录一次阅读会话。
     */
    @Operation(summary = "记录阅读会话", description = "记录用户的一次阅读会话（时长、起止时间）")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_WRITE + "')")
    @PostMapping("/api/v1/reader/items/{itemId}/sessions")
    ApiResponse<Void> recordSession(
            @PathVariable UUID itemId,
            @Valid @RequestBody RecordSessionRequest request
    ) {
        readerStatsService.recordSession(currentUserContext.requireCurrentUserId(), itemId, request);
        return ApiResponse.success();
    }

    // ==================== Stats ====================

    /**
     * 获取用户的阅读统计数据。
     */
    @Operation(summary = "获取阅读统计", description = "返回用户的阅读统计数据，包括今日时长、本周时长、连续天数等")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/reader/stats")
    ApiResponse<ReaderReadingStatsDto> getStats() {
        return ApiResponse.success(readerStatsService.getStats(currentUserContext.requireCurrentUserId()));
    }

    /**
     * 获取阅读统计概览（统计页）：每日分钟数、完成/在读计数与在读列表。
     */
    @Operation(summary = "获取阅读统计概览", description = "返回最近 N 天每日阅读时长、完成/在读计数与在读条目列表")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/reader/stats/overview")
    ApiResponse<ReaderStatsOverviewDto> getStatsOverview(
            @RequestParam(name = "days", defaultValue = "14") int days) {
        return ApiResponse.success(
                readerStatsService.getStatsOverview(currentUserContext.requireCurrentUserId(), days));
    }

    // ==================== Admin ====================

    /**
     * 更新自己的条目元数据（用户级，首次打开时前端回传 EPUB 元数据）。
     */
    @Operation(summary = "更新条目元数据", description = "更新指定阅读条目的标题、作者等元数据（仅限自己的条目）")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_WRITE + "')")
    @PutMapping("/api/v1/reader/items/{itemId}/metadata")
    ApiResponse<Void> updateMyItemMetadata(@PathVariable UUID itemId, @Valid @RequestBody UpdateItemMetadataRequest request) {
        readerItemService.updateMetadata(currentUserContext.requireCurrentUserId(), itemId, request);
        return ApiResponse.success();
    }

    /**
     * 管理员更新任意条目元数据。
     */
    @Operation(summary = "管理员更新元数据", description = "管理员更新指定阅读条目的元数据（任意条目）")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_LIBRARY_MANAGE + "')")
    @PutMapping("/api/v1/admin/reader/items/{itemId}/metadata")
    ApiResponse<Void> updateItemMetadata(@PathVariable UUID itemId, @Valid @RequestBody UpdateItemMetadataRequest request) {
        UUID actorUserId = currentUserContext.requireCurrentUserId();
        adminActorGuard.requireFreshAdminActor(actorUserId, Permissions.MEDIA_LIBRARY_MANAGE);
        readerItemService.updateMetadataAsAdmin(actorUserId, itemId, request);
        adminAuditRecorder.recordWithMetadata(
                actorUserId,
                "ADMIN_READER_METADATA_UPDATE",
                "reader_items",
                itemId,
                Map.of()
        );
        return ApiResponse.success();
    }

    /**
     * 重新提取单本图书的本地内嵌与旁挂元数据（只补空位，不覆盖手工编辑）。
     */
    @Operation(summary = "重新提取本地元数据", description = "从 EPUB/CBZ/PDF/TXT 源文件及同目录旁挂文件重新提取简介、类型、出版社与 ISBN 等元数据")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_WRITE + "')")
    @PostMapping("/api/v1/reader/items/{itemId}/metadata/extract-local")
    ApiResponse<ReaderItemDto> extractLocalMetadata(@PathVariable UUID itemId) {
        CurrentUser user = currentUserContext.requireCurrentUser();
        enforceScrapeRateLimit(user.userId(), "extract-local", 30, Duration.ofMinutes(1));
        boolean isAdmin = resolveFreshLibraryManager(user);
        ReaderItemDto result = readerScrapeService.extractLocalForItem(user.userId(), itemId, isAdmin);
        recordAdminScrapeAudit(user.userId(), isAdmin, "ADMIN_READER_METADATA_EXTRACT_LOCAL", itemId);
        return ApiResponse.success(result);
    }

    /**
     * 恢复单本图书的本地原始元数据快照。
     */
    @Operation(summary = "恢复原始元数据", description = "将手工或刮削覆盖后的元数据恢复为本地原始快照")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_WRITE + "')")
    @PostMapping("/api/v1/reader/items/{itemId}/metadata/restore")
    ApiResponse<ReaderItemDto> restoreOriginalMetadata(@PathVariable UUID itemId) {
        CurrentUser user = currentUserContext.requireCurrentUser();
        enforceScrapeRateLimit(user.userId(), "restore", 30, Duration.ofMinutes(1));
        boolean isAdmin = resolveFreshLibraryManager(user);
        ReaderItemDto result = readerScrapeService.restoreOriginalMetadata(user.userId(), itemId, isAdmin);
        recordAdminScrapeAudit(user.userId(), isAdmin, "ADMIN_READER_METADATA_RESTORE", itemId);
        return ApiResponse.success(result);
    }

    /**
     * 异步批量补全存量图书的本地内嵌元数据。
     */
    @Operation(summary = "批量回填本地元数据", description = "提交异步任务扫描并补全存量图书缺失的本地简介、标签、出版社与 ISBN")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_WRITE + "')")
    @PostMapping("/api/v1/reader/metadata/backfill-local")
    ApiResponse<ReaderScrapeBatchResponse> backfillLocalMetadata(
            @RequestBody(required = false) ReaderScrapeBatchRequest request
    ) {
        CurrentUser user = currentUserContext.requireCurrentUser();
        enforceScrapeRateLimit(user.userId(), "batch", 5, Duration.ofMinutes(5));
        boolean isAdmin = resolveFreshLibraryManager(user);
        boolean includeShared = request != null && request.includeShared();
        return ApiResponse.success(readerScrapeService.submitBatchTask(
                user.userId(), isAdmin, ReaderScrapeEvent.MODE_LOCAL_ONLY, includeShared));
    }

    /**
     * 查询单本图书的多源在线刮削候选。
     */
    @Operation(summary = "查询图书刮削候选", description = "按书名、作者或 ISBN 从已启用的在线元数据提供方检索候选")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_WRITE + "')")
    @GetMapping("/api/v1/reader/items/{itemId}/scrape/candidates")
    ApiResponse<List<ReaderScrapeCandidateDto>> searchScrapeCandidates(
            @PathVariable UUID itemId,
            @RequestParam(required = false) String query,
            @RequestParam(required = false) String isbn,
            @RequestParam(required = false) String provider
    ) {
        CurrentUser user = currentUserContext.requireCurrentUser();
        enforceScrapeRateLimit(user.userId(), "candidates", 30, Duration.ofMinutes(1));
        boolean isAdmin = resolveFreshLibraryManager(user);
        return ApiResponse.success(readerScrapeService.searchCandidates(
                user.userId(), itemId, isAdmin, query, isbn, provider));
    }

    /**
     * 经服务端出站代理拉取在线刮削候选的远程封面预览图片。
     */
    @Operation(summary = "预览刮削候选封面", description = "通过服务端安全出站客户端代理获取刮削候选的远程封面图片")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_WRITE + "')")
    @GetMapping("/api/v1/reader/scrape/cover-preview")
    ResponseEntity<byte[]> previewScrapeCover(@RequestParam @Size(max = MAX_SCRAPE_COVER_URL_LENGTH) String url) {
        UUID userId = currentUserContext.requireCurrentUserId();
        enforceScrapeRateLimit(userId, "cover-preview", 90, Duration.ofMinutes(1));
        if (url == null || url.isBlank() || url.trim().length() > MAX_SCRAPE_COVER_URL_LENGTH) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "远程封面地址无效或过长");
        }
        ReaderCoverDraft draft = readerScrapeService.previewCover(url);
        if (draft == null || draft.content() == null || draft.content().length == 0) {
            return ResponseEntity.notFound().build();
        }
        MediaType mediaType = MediaType.IMAGE_JPEG;
        try {
            if (draft.mimeType() != null && !draft.mimeType().isBlank()) {
                mediaType = MediaType.parseMediaType(draft.mimeType());
            }
        } catch (IllegalArgumentException ignored) {
            mediaType = MediaType.IMAGE_JPEG;
        }
        return ResponseEntity.ok()
                .contentType(mediaType)
                .contentLength(draft.content().length)
                .cacheControl(CacheControl.maxAge(Duration.ofMinutes(30)).cachePrivate())
                .header("X-Content-Type-Options", "nosniff")
                .body(draft.content());
    }

    /**
     * 按字段勾选应用选定的刮削候选到图书条目。
     */
    @Operation(summary = "应用刮削候选", description = "将选定的在线元数据候选按勾选字段应用到指定阅读条目")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_WRITE + "')")
    @PostMapping("/api/v1/reader/items/{itemId}/scrape/apply")
    ApiResponse<ReaderItemDto> applyScrapeCandidate(
            @PathVariable UUID itemId,
            @Valid @RequestBody ReaderScrapeApplyRequest request
    ) {
        CurrentUser user = currentUserContext.requireCurrentUser();
        enforceScrapeRateLimit(user.userId(), "apply", 30, Duration.ofMinutes(1));
        boolean isAdmin = resolveFreshLibraryManager(user);
        ReaderItemDto result = readerScrapeService.applyCandidate(user.userId(), itemId, isAdmin, request);
        recordAdminScrapeAudit(user.userId(), isAdmin, "ADMIN_READER_SCRAPE_APPLY", itemId);
        return ApiResponse.success(result);
    }

    /**
     * 提交整库或缺失项的批量在线刮削异步任务。
     */
    @Operation(summary = "批量在线刮削", description = "提交异步任务对缺失元数据的阅读条目执行多源在线刮削")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_WRITE + "')")
    @PostMapping("/api/v1/reader/scrape/batch")
    ApiResponse<ReaderScrapeBatchResponse> submitBatchScrape(
            @RequestBody(required = false) ReaderScrapeBatchRequest request
    ) {
        CurrentUser user = currentUserContext.requireCurrentUser();
        enforceScrapeRateLimit(user.userId(), "batch", 5, Duration.ofMinutes(5));
        boolean isAdmin = resolveFreshLibraryManager(user);
        String mode = request != null && request.force()
                ? ReaderScrapeEvent.MODE_ONLINE_FORCE
                : ReaderScrapeEvent.MODE_ONLINE_FILL_MISSING;
        boolean includeShared = request != null && request.includeShared();
        return ApiResponse.success(readerScrapeService.submitBatchTask(
                user.userId(), isAdmin, mode, includeShared));
    }

    /**
     * 令牌内携带媒体库管理权限声明时，向数据库实时复核管理员角色状态；
     * 若角色已被降权或撤销，仅降级为普通用户权限（不影响本人自有书籍操作）。
     */
    private boolean resolveFreshLibraryManager(CurrentUser user) {
        if (!hasLibraryManagePermission(user)) {
            return false;
        }
        if (adminActorGuard == null) {
            return true;
        }
        try {
            adminActorGuard.requireFreshAdminActor(user.userId(), Permissions.MEDIA_LIBRARY_MANAGE);
            return true;
        } catch (BusinessException revoked) {
            return false;
        }
    }

    private void enforceScrapeRateLimit(UUID userId, String action, int limit, Duration window) {
        if (rateLimitService == null) {
            return;
        }
        String key = "user:" + userId + ":reader-scrape:" + action;
        if (!rateLimitService.tryAcquire(key, limit, window)) {
            throw new BusinessException(ErrorCode.RATE_LIMITED, "阅读元数据刮削请求过于频繁，请稍后再试");
        }
    }

    private boolean hasLibraryManagePermission(CurrentUser user) {
        return user != null
                && user.permissions() != null
                && user.permissions().contains(Permissions.MEDIA_LIBRARY_MANAGE);
    }

    private void recordAdminScrapeAudit(UUID actorUserId, boolean isAdmin, String action, UUID itemId) {
        if (!isAdmin || adminAuditRecorder == null) {
            return;
        }
        adminAuditRecorder.recordWithMetadata(
                actorUserId,
                action,
                "reader_items",
                itemId,
                Map.of()
        );
    }

    /**
     * 下载封面图片。
     */
    @Operation(summary = "下载封面图片", description = "下载指定阅读条目的封面图片，支持 width=300|600 缩略图与 ETag 缓存")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping(value = "/api/v1/reader/items/{itemId}/cover")
    ResponseEntity<StreamingResponseBody> downloadCover(
            @PathVariable UUID itemId,
            @RequestParam(required = false) Integer width,
            @RequestParam(required = false) String v,
            @RequestHeader(value = "If-None-Match", required = false) String ifNoneMatch
    ) {
        UUID ownerUserId = currentUserContext.requireCurrentUserId();
        ReaderItemService.DownloadDescriptor source = readerItemService.prepareCoverDownload(ownerUserId, itemId);
        ReaderCoverThumbnailService.CoverResponsePlan plan = readerCoverThumbnailService.prepareCover(source, width, v);
        if (readerCoverThumbnailService.isNotModified(ifNoneMatch, plan.etag())) {
            return ResponseEntity.status(HttpStatus.NOT_MODIFIED)
                    .eTag(plan.etag())
                    .header(HttpHeaders.CACHE_CONTROL, plan.cacheControl())
                    .header("X-Content-Type-Options", "nosniff")
                    .build();
        }
        StreamingResponseBody body = outputStream -> readerCoverThumbnailService.streamCover(plan, outputStream);
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType(plan.descriptor().contentType()))
                .contentLength(plan.descriptor().sizeBytes())
                .eTag(plan.etag())
                .header(HttpHeaders.CACHE_CONTROL, plan.cacheControl())
                .header("X-Content-Type-Options", "nosniff")
                .body(body);
    }

    /**
     * 上传封面图片。
     */
    @Operation(summary = "上传封面图片", description = "为指定阅读条目上传封面图片")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_WRITE + "')")
    @PostMapping("/api/v1/reader/items/{itemId}/cover")
    ApiResponse<Void> uploadCover(@PathVariable UUID itemId, @RequestParam("file") MultipartFile file) {
        readerItemService.uploadCover(currentUserContext.requireCurrentUserId(), itemId, file);
        return ApiResponse.success();
    }

    /**
     * 从文件节点设置封面。
     */
    @Operation(summary = "从文件节点设置封面", description = "将已上传的文件节点设为阅读条目的封面")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_WRITE + "')")
    @PostMapping("/api/v1/reader/items/{itemId}/cover/file")
    ApiResponse<Void> setCoverFromFile(@PathVariable UUID itemId, @Valid @RequestBody ReaderDtos.SetCoverFromFileRequest request) {
        readerItemService.setCoverFromFile(currentUserContext.requireCurrentUserId(), itemId, request.fileNodeId());
        return ApiResponse.success();
    }

    /**
     * 重新解析阅读条目。
     */
    @Operation(summary = "重新解析阅读条目", description = "文本条目用于前端清理派生缓存，漫画条目会重建来源清单和页面索引")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_WRITE + "')")
    @PostMapping("/api/v1/reader/items/{itemId}/reparse")
    ApiResponse<ReaderItemDto> reparseItem(@PathVariable UUID itemId) {
        UUID ownerUserId = currentUserContext.requireCurrentUserId();
        ReaderItem item = readerItemService.requireOwnedItem(ownerUserId, itemId);
        if ("COMIC".equalsIgnoreCase(item.getContentKind())) {
            comicManifestService.enqueueManifestReparse(itemId);
            item = readerItemService.requireOwnedItem(ownerUserId, itemId);
        } else if ("PDF".equalsIgnoreCase(item.getItemType())) {
            // PDF 没有文本章节清单，投给文本解析引擎只会把它写成 FAILED
            readerImportService.reparsePdfItem(ownerUserId, item);
            item = readerItemService.requireOwnedItem(ownerUserId, itemId);
        } else {
            textParseSubmissionService.submit(item, true);
            item = readerItemService.requireOwnedItem(ownerUserId, itemId);
        }
        boolean onBookshelf = readerBookshelfService.isOnBookshelf(ownerUserId, itemId);
        return ApiResponse.success(readerItemService.toDto(item, onBookshelf));
    }

    // ── 漫画清单 ────────────────────────────────────────────────

    /**
     * 请求异步生成漫画清单。
     */
    @Operation(summary = "请求异步生成漫画清单", description = "创建或唤醒漫画来源解析任务，页面清单由 Worker 异步生成")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_WRITE + "')")
    @PostMapping("/api/v1/reader/items/{itemId}/comic/manifest")
    ApiResponse<ComicManifestDto> generateComicManifest(@PathVariable UUID itemId) {
        UUID ownerUserId = currentUserContext.requireCurrentUserId();
        ReaderItem item = readerItemService.requireOwnedItem(ownerUserId, itemId);
        comicManifestService.enqueueManifestParse(item);
        return ApiResponse.success(comicManifestService.getManifest(ownerUserId, itemId));
    }

    /**
     * 获取漫画清单。
     */
    @Operation(summary = "获取漫画清单", description = "返回漫画条目的来源文件、目录树和页面列表")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/reader/items/{itemId}/comic/manifest")
    ApiResponse<ComicManifestDto> getComicManifest(@PathVariable UUID itemId) {
        UUID ownerUserId = currentUserContext.requireCurrentUserId();
        readerItemService.requireItem(ownerUserId, itemId);
        return ApiResponse.success(comicManifestService.getManifest(ownerUserId, itemId));
    }

    // ── 漫画来源管理 ──────────────────────────────────────────────

    /**
     * 重试失败的漫画来源解析。
     */
    @Operation(summary = "重试漫画来源解析", description = "重新解析失败的漫画来源文件，共享漫画成员可重试自己可读条目的失败分卷")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_WRITE + "')")
    @PostMapping("/api/v1/reader/items/{itemId}/comic/sources/{sourceId}/retry")
    ApiResponse<Void> retryComicSource(
            @PathVariable UUID itemId,
            @PathVariable UUID sourceId) {
        UUID ownerUserId = currentUserContext.requireCurrentUserId();
        readerItemService.requireItem(ownerUserId, itemId);
        comicManifestService.publishRetryTask(itemId, sourceId);
        return ApiResponse.success(null);
    }

    /**
     * 删除漫画来源及其页面。
     */
    @Operation(summary = "删除漫画来源", description = "删除指定漫画来源及其页面，条目所有者与该分卷上传者均可执行")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_WRITE + "')")
    @DeleteMapping("/api/v1/reader/items/{itemId}/comic/sources/{sourceId}")
    ApiResponse<Void> deleteComicSource(
            @PathVariable UUID itemId,
            @PathVariable UUID sourceId) {
        UUID ownerUserId = currentUserContext.requireCurrentUserId();
        comicManifestService.deleteSourceAuthorized(ownerUserId, itemId, sourceId);
        return ApiResponse.success(null);
    }

    // ── 漫画页面图片 ──────────────────────────────────────────────

    /**
     * 获取漫画页面图片。
     *
     * 优先流式返回页面派生对象，兼容从 CBZ/ZIP 来源流式提取旧数据页面。
     */
    @Operation(summary = "获取漫画页面图片", description = "从 CBZ/ZIP 存档中提取指定页面的图片")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping(value = "/api/v1/reader/pages/{pageId}/image", produces = MediaType.APPLICATION_OCTET_STREAM_VALUE)
    ResponseEntity<StreamingResponseBody> getPageImage(
            @PathVariable UUID pageId,
            @RequestHeader(value = "If-None-Match", required = false) String ifNoneMatch
    ) {
        UUID ownerUserId = currentUserContext.requireCurrentUserId();
        PageDownloadDescriptor descriptor = comicManifestService.preparePageImageDownload(
                ownerUserId,
                pageId
        );
        String etag = "\"" + pageId + "-" + descriptor.sizeBytes() + "-" + descriptor.sourceUpdatedAtMillis() + "\"";
        CacheControl cacheControl = CacheControl.maxAge(Duration.ofHours(24)).cachePrivate();
        if (ifNoneMatch != null && ifNoneMatch.trim().equals(etag)) {
            return ResponseEntity.status(HttpStatus.NOT_MODIFIED)
                    .cacheControl(cacheControl)
                    .eTag(etag)
                    .build();
        }
        String normalizedMime = descriptor.mimeType() == null
                ? MediaType.APPLICATION_OCTET_STREAM_VALUE
                : descriptor.mimeType().toLowerCase(Locale.ROOT);
        boolean safeBitmap = normalizedMime.startsWith("image/") && !normalizedMime.contains("svg");
        MediaType contentType = safeBitmap
                ? MediaType.parseMediaType(descriptor.mimeType())
                : MediaType.APPLICATION_OCTET_STREAM;
        StreamingResponseBody body = outputStream -> comicManifestService.streamPageImage(
                descriptor,
                outputStream
        );
        ResponseEntity.BodyBuilder response = ResponseEntity.ok()
                .header("X-Content-Type-Options", "nosniff")
                .contentType(contentType)
                .cacheControl(cacheControl)
                .eTag(etag);
        if (!safeBitmap) {
            response.header(HttpHeaders.CONTENT_DISPOSITION, "attachment");
        }
        if (descriptor.sizeBytes() > 0) {
            response.contentLength(descriptor.sizeBytes());
        }
        return response.body(body);
    }

    /**
     * 获取服务端持久化的文本书籍章节清单。
     *
     * @param itemId 阅读条目 ID
     * @return 文本章节清单
     */
    @Operation(summary = "获取文本书籍清单", description = "返回 EPUB/TXT 的服务端解析元数据和稳定章节顺序")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/reader/items/{itemId}/text/manifest")
    ApiResponse<ReaderTextManifestService.TextManifestDto> getTextManifest(@PathVariable UUID itemId) {
        return ApiResponse.success(textManifestService.getManifest(
                currentUserContext.requireCurrentUserId(),
                itemId
        ));
    }

    /**
     * 获取 TXT 单章正文（服务端解码后的 UTF-8）。
     *
     * @param itemId 阅读条目 ID
     * @param chapterIndex 章节顺序
     * @return 单章正文
     */
    @Operation(summary = "获取 TXT 单章正文",
            description = "返回服务端解析时派生的 UTF-8 单章正文；派生文件尚未生成时返回 6003，客户端可回退本地解析")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/reader/items/{itemId}/text/chapters/{chapterIndex}")
    ApiResponse<ReaderTxtChapterTextService.ChapterTextDto> getChapterText(
            @PathVariable UUID itemId,
            @PathVariable int chapterIndex
    ) {
        return ApiResponse.success(chapterTextService.readChapterText(
                currentUserContext.requireCurrentUserId(),
                itemId,
                chapterIndex
        ));
    }

    // ── 导入 ──────────────────────────────────────────────────────

    @Operation(summary = "导入文件到阅读器", description = "从文件管理导入 EPUB/TXT/CBZ/ZIP 文件，支持内容级去重")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_WRITE + "')")
    @PostMapping("/api/v1/reader/import")
    ApiResponse<ReaderItemDto> importFile(@Valid @RequestBody ReaderDtos.ImportFileRequest request) {
        UUID ownerUserId = currentUserContext.requireCurrentUserId();
        ReaderItem item = readerImportService.importFile(
                ownerUserId,
                request.fileNodeId(),
                request.force(),
                request.contentKindOverride());
        boolean onBookshelf = true; // 导入时自动加入书架
        return ApiResponse.success(readerItemService.toDto(item, onBookshelf));
    }

    @Operation(summary = "批量从文件库导入到阅读器", description = "接收多个 fileNodeId 批量导入 EPUB/TXT/CBZ/ZIP/PDF，单文件失败容错跳过并返回明细")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_WRITE + "')")
    @PostMapping("/api/v1/reader/items/import-from-files")
    ApiResponse<BatchImportFromFilesResponse> importFromFiles(
            @Valid @RequestBody BatchImportFromFilesRequest request
    ) {
        UUID ownerUserId = currentUserContext.requireCurrentUserId();
        List<ReaderItemDto> imported = new ArrayList<>();
        List<BatchImportSkippedItem> skipped = new ArrayList<>();
        boolean force = Boolean.TRUE.equals(request.force());
        for (UUID fileNodeId : request.fileNodeIds()) {
            if (fileNodeId == null) {
                continue;
            }
            try {
                ReaderItem item = readerImportService.importFile(
                        ownerUserId,
                        fileNodeId,
                        force,
                        request.contentKindOverride());
                imported.add(readerItemService.toDto(item, true));
            } catch (BusinessException exception) {
                skipped.add(new BatchImportSkippedItem(
                        fileNodeId,
                        exception.getMessage() == null ? "导入失败" : exception.getMessage()));
            } catch (RuntimeException exception) {
                skipped.add(new BatchImportSkippedItem(fileNodeId, "导入失败"));
            }
        }
        return ApiResponse.success(new BatchImportFromFilesResponse(imported.size(), imported, skipped));
    }

    public record BatchImportFromFilesRequest(
            @NotEmpty
            @Size(max = 50, message = "单次批量导入最多支持 50 个文件")
            List<UUID> fileNodeIds,
            Boolean force,
            String contentKindOverride
    ) {
    }

    public record BatchImportSkippedItem(
            UUID fileNodeId,
            String reason
    ) {
    }

    public record BatchImportFromFilesResponse(
            int importedCount,
            List<ReaderItemDto> items,
            List<BatchImportSkippedItem> skippedItems
    ) {
    }

    @Operation(summary = "取消阅读导入", description = "取消排队中或执行中的解析任务，保留源文件和可重试条目")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_WRITE + "')")
    @PostMapping("/api/v1/reader/items/{itemId}/import/cancel")
    ApiResponse<Void> cancelImport(@PathVariable UUID itemId) {
        readerImportService.cancelImport(currentUserContext.requireCurrentUserId(), itemId);
        return ApiResponse.success(null);
    }

    @Operation(summary = "列出可导入的文件", description = "列出个人空间和共享空间中可导入的 EPUB/TXT/CBZ/ZIP 文件，超出上限时截断")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/reader/import/candidates")
    ApiResponse<ReaderDtos.ImportCandidatesResponse> importCandidates() {
        UUID ownerUserId = currentUserContext.requireCurrentUserId();
        return ApiResponse.success(readerImportService.importCandidates(ownerUserId));
    }
}
