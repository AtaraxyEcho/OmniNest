package com.omninest.modules.reader.dto;

import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.PositiveOrZero;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

/**
 * Reader 模块 DTO 定义。
 */
public final class ReaderDtos {

    private ReaderDtos() {
    }

    // ==================== Response DTOs ====================

    /** 阅读条目摘要。 */
    public record ReaderItemDto(
            UUID id,
            /** 关联文件节点 ID；空间迁移与封面设置依赖该字段 */
            UUID fileNodeId,
            String itemType,
            String contentKind,
            String title,
            String authorName,
            String coverUrl,
            String description,
            String publisher,
            String language,
            BigDecimal rating,
            /** 出版日期，编辑页写入 reader_items.release_date */
            LocalDate releaseDate,
            /** 分类标签，来自 reader_items.genres 的 items 数组 */
            List<String> genres,
            /** 连载状态，存 reader_items.external_ids 的 serialStatus 键 */
            String serialStatus,
            /** ISBN，存 reader_items.external_ids 的 isbn 键 */
            String isbn,
            Instant createdAt,
            Instant updatedAt,
            boolean addedToBookshelf,
            /** 当前用户阅读进度（0-1），未阅读时为 null */
            Double progressPercent,
            String spaceType,
            int manifestVersion,
            /** 导入状态：READY / PARSING / PARTIAL_FAILED / FAILED */
            String importStatus,
            /** 最近一次解析错误码 */
            String parseErrorCode,
            /** 最近一次解析错误信息 */
            String parseErrorMessage,
            String readerType,
            String seriesName,
            Integer volumeNumber,
            String coverImageUrl,
            boolean hasManualMetadataOverride,
            String metadataStatus,
            String metadataSource,
            /** 当前用户阅读状态：UNREAD / READING / COMPLETED */
            String readingStatus,
            /** 是否为用户手动锁定状态 */
            boolean statusManual,
            /** 当前用户最近完读时间 */
            Instant completedAt,
            /** 当前用户最近阅读时间 */
            Instant lastReadAt,
            /** 当前用户将该条目加入的自定义书单 ID 列表 */
            List<UUID> collectionIds
    ) {
        public ReaderItemDto(
                UUID id,
                UUID fileNodeId,
                String itemType,
                String contentKind,
                String title,
                String authorName,
                String coverUrl,
                String description,
                String publisher,
                String language,
                BigDecimal rating,
                LocalDate releaseDate,
                List<String> genres,
                String serialStatus,
                String isbn,
                Instant createdAt,
                Instant updatedAt,
                boolean addedToBookshelf,
                Double progressPercent,
                String spaceType,
                int manifestVersion,
                String importStatus,
                String parseErrorCode,
                String parseErrorMessage,
                String readerType,
                String seriesName,
                Integer volumeNumber,
                String coverImageUrl,
                boolean hasManualMetadataOverride,
                String metadataStatus,
                String metadataSource
        ) {
            this(id, fileNodeId, itemType, contentKind, title, authorName, coverUrl, description,
                    publisher, language, rating, releaseDate, genres, serialStatus, isbn, createdAt, updatedAt,
                    addedToBookshelf, progressPercent, spaceType, manifestVersion, importStatus, parseErrorCode,
                    parseErrorMessage, readerType, seriesName, volumeNumber, coverImageUrl,
                    hasManualMetadataOverride, metadataStatus, metadataSource,
                    inferDefaultStatus(progressPercent), false, null, null, List.of());
        }

        private static String inferDefaultStatus(Double progressPercent) {
            if (progressPercent == null || progressPercent <= 0.0) {
                return "UNREAD";
            }
            return progressPercent >= 0.90 ? "COMPLETED" : "READING";
        }
        public ReaderItemDto(
                UUID id,
                UUID fileNodeId,
                String itemType,
                String contentKind,
                String title,
                String authorName,
                String coverUrl,
                String description,
                String publisher,
                String language,
                BigDecimal rating,
                LocalDate releaseDate,
                List<String> genres,
                String serialStatus,
                String isbn,
                Instant createdAt,
                Instant updatedAt,
                boolean addedToBookshelf,
                Double progressPercent,
                String spaceType,
                int manifestVersion,
                String importStatus,
                String parseErrorCode,
                String parseErrorMessage,
                String readerType,
                String seriesName,
                Integer volumeNumber,
                String coverImageUrl,
                boolean hasManualMetadataOverride
        ) {
            this(id, fileNodeId, itemType, contentKind, title, authorName, coverUrl, description,
                    publisher, language, rating, releaseDate, genres, serialStatus, isbn, createdAt, updatedAt,
                    addedToBookshelf, progressPercent, spaceType, manifestVersion, importStatus, parseErrorCode,
                    parseErrorMessage, readerType, seriesName, volumeNumber, coverImageUrl,
                    hasManualMetadataOverride, null, null);
        }

        public ReaderItemDto(
                UUID id,
                UUID fileNodeId,
                String itemType,
                String contentKind,
                String title,
                String authorName,
                String coverUrl,
                String description,
                String publisher,
                String language,
                BigDecimal rating,
                LocalDate releaseDate,
                List<String> genres,
                String serialStatus,
                String isbn,
                Instant createdAt,
                Instant updatedAt,
                boolean addedToBookshelf,
                Double progressPercent,
                String spaceType,
                int manifestVersion,
                String importStatus,
                String parseErrorCode,
                String parseErrorMessage
        ) {
            this(id, fileNodeId, itemType, contentKind, title, authorName, coverUrl, description,
                    publisher, language, rating, releaseDate, genres, serialStatus, isbn, createdAt, updatedAt,
                    addedToBookshelf, progressPercent, spaceType, manifestVersion, importStatus, parseErrorCode,
                    parseErrorMessage, null, null, null, null, false, null, null);
        }
    }

    /** 阅读条目详情（含当前进度）。 */
    public record ReaderItemDetailDto(
            ReaderItemDto item,
            ReaderProgressDto progress
    ) {
    }

    /** 阅读进度。 */
    public record ReaderProgressDto(
            long charOffset,
            BigDecimal progressPercent,
            String readingMode,
            String chapterId,
            UUID pageId,
            Integer pageIndex,
            String pageFingerprint,
            UUID sourceId,
            Integer sourcePageIndex,
            String catalogKey,
            Integer manifestVersion,
            /** 漫画：页内偏移（滚动模式，0.0-1.0） */
            @DecimalMin(value = "0.0", message = "intraPageOffset 不能小于 0")
            @DecimalMax(value = "1.0", message = "intraPageOffset 不能大于 1")
            Double intraPageOffset,
            Instant updatedAt,
            /** 用户级阅读状态：UNREAD / READING / COMPLETED */
            String readingStatus,
            boolean statusManual,
            Instant startedAt,
            Instant completedAt
    ) {
        public ReaderProgressDto(
                long charOffset,
                BigDecimal progressPercent,
                String readingMode,
                String chapterId,
                UUID pageId,
                Integer pageIndex,
                String pageFingerprint,
                UUID sourceId,
                Integer sourcePageIndex,
                String catalogKey,
                Integer manifestVersion,
                Double intraPageOffset,
                Instant updatedAt
        ) {
            this(charOffset, progressPercent, readingMode, chapterId, pageId, pageIndex,
                    pageFingerprint, sourceId, sourcePageIndex, catalogKey, manifestVersion,
                    intraPageOffset, updatedAt, "UNREAD", false, null, null);
        }
    }

    /** 书签。 */
    public record ReaderBookmarkDto(
            UUID id,
            UUID readerItemId,
            /** 书签所属章节标识；客户端偏移是章节内的，缺实时只能回到当前进度章 */
            String chapterId,
            long charOffset,
            BigDecimal progressPercent,
            String note,
            Instant createdAt
    ) {
    }

    /** 批注（高亮/划线/波浪线 + 附注）。 */
    public record ReaderAnnotationDto(
            UUID id,
            UUID readerItemId,
            String chapterId,
            long startOffset,
            long endOffset,
            String highlightText,
            String note,
            String color,
            String style,
            Instant createdAt,
            /** 服务端乐观锁版本：更新时回传作为并发校验的期望值。 */
            Long version
    ) {
        public ReaderAnnotationDto(
                UUID id,
                UUID readerItemId,
                String chapterId,
                long startOffset,
                long endOffset,
                String highlightText,
                String note,
                String color,
                Instant createdAt,
                Long version
        ) {
            this(id, readerItemId, chapterId, startOffset, endOffset, highlightText, note, color, "highlight",
                    createdAt, version);
        }
    }

    /** 笔记。 */
    public record ReaderNoteDto(
            UUID id,
            UUID readerItemId,
            Long charOffset,
            String title,
            String content,
            Instant createdAt,
            /** 服务端乐观锁版本：更新时回传作为并发校验的期望值。 */
            Long version
    ) {
    }

    /** 仪表盘（概览 + 继续阅读 + 最近条目）。 */
    public record ReaderDashboardDto(
            ReaderOverviewDto overview,
            List<ReaderItemDto> continueReading,
            List<ReaderItemDto> recentItems,
            long itemsAddedToday
    ) {
    }

    /** 概览统计（含最近 14 天逐日阅读分钟数）。 */
    public record ReaderOverviewDto(
            int totalItems,
            int continueCount,
            List<ReaderDailyReadingDto> dailyReading
    ) {
        /** 兼容旧构造：未取日粒度数据时给空列表。 */
        public ReaderOverviewDto(int totalItems, int continueCount) {
            this(totalItems, continueCount, List.of());
        }
    }

    /** 单日阅读分钟数，对应样例概览的 `.bars` 柱图与 `.bar-axis` 日期轴。 */
    public record ReaderDailyReadingDto(String date, long minutes) {
    }

    /** 阅读统计。 */
    public record ReaderReadingStatsDto(
            int totalMinutesToday,
            int totalMinutesThisWeek,
            int currentStreak,
            int longestStreak,
            int totalBooksRead
    ) {
    }

    /** 每日阅读分钟数（按用户本地时区聚合）。 */
    public record ReaderDailyMinutesDto(
            LocalDate date,
            int minutes
    ) {
    }

    /** 阅读统计概览：柱状图数据、完成/在读计数与在读列表。 */
    public record ReaderStatsOverviewDto(
            List<ReaderDailyMinutesDto> dailyMinutes,
            long completedCount,
            long inProgressCount,
            long totalItems,
            List<ReaderItemDto> inProgressItems
    ) {
    }

    // ==================== Request DTOs ====================

    /** 更新阅读进度请求。 */
    public record UpdateProgressRequest(
            @Min(value = 0, message = "charOffset 不能为负数")
            long charOffset,
            @NotNull(message = "progressPercent 不能为空")
            @DecimalMin(value = "0.0", message = "progressPercent 不能小于 0")
            @DecimalMax(value = "1.0", message = "progressPercent 不能大于 1")
            BigDecimal progressPercent,
            @Size(max = 50, message = "readingMode 长度不能超过 50")
            String readingMode,
            @Size(max = 128, message = "chapterId 长度不能超过 128")
            String chapterId,
            /** 漫画：页面 ID 锚点。 */
            UUID pageId,
            /** 漫画：页码索引。 */
            Integer pageIndex,
            /** 漫画：页面指纹（用于目录变更后定位）。 */
            @Size(max = 64, message = "pageFingerprint 长度不能超过 64")
            String pageFingerprint,
            /** 漫画：来源文件 ID。 */
            UUID sourceId,
            /** 漫画：来源文件内页码索引。 */
            Integer sourcePageIndex,
            /** 漫画：目录键。 */
            @Size(max = 500, message = "catalogKey 长度不能超过 500")
            String catalogKey,
            /** 漫画：清单版本号。 */
            Integer manifestVersion,
            /** 漫画：页内偏移（滚动模式，0.0-1.0） */
            @DecimalMin(value = "0.0", message = "intraPageOffset 不能小于 0")
            @DecimalMax(value = "1.0", message = "intraPageOffset 不能大于 1")
            Double intraPageOffset,
            /** 客户端记录本次进度的时刻；离线补传必须沿用记录时刻而非发送时刻。 */
            Instant clientUpdatedAt
    ) {
    }

    /** 创建书签请求。 */
    public record CreateBookmarkRequest(
            @Size(max = 128, message = "chapterId 长度不能超过 128")
            String chapterId,
            @Min(value = 0, message = "charOffset 不能为负数")
            long charOffset,
            // progressPercent 为必填：service 端直接 .max(BigDecimal.ZERO)，
            // 缺参会 NPE 500（D-014），此处以校验注解提前拦截为 400。
            @NotNull(message = "progressPercent 不能为空")
            @DecimalMin(value = "0.0", message = "progressPercent 不能小于 0")
            @DecimalMax(value = "1.0", message = "progressPercent 不能大于 1")
            BigDecimal progressPercent,
            @Size(max = 2000, message = "note 长度不能超过 2000")
            String note,
            @Size(max = 120, message = "clientOperationId 长度不能超过 120")
            String clientOperationId
    ) {
    }

    /** 创建批注请求。 */
    public record CreateAnnotationRequest(
            @Size(max = 128, message = "chapterId 长度不能超过 128")
            String chapterId,
            @Min(value = 0, message = "startOffset 不能为负数")
            long startOffset,
            @Min(value = 0, message = "endOffset 不能为负数")
            long endOffset,
            @Size(max = 4096, message = "highlightText 长度不能超过 4096")
            String highlightText,
            @Size(max = 4096, message = "note 长度不能超过 4096")
            String note,
            @Size(max = 16, message = "color 长度不能超过 16")
            @Pattern(regexp = "^(#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?|[a-zA-Z]{1,16})$", message = "color 必须是十六进制色值或颜色名")
            String color,
            @Size(max = 120, message = "clientOperationId 长度不能超过 120")
            String clientOperationId,
            @Size(max = 16, message = "style 长度不能超过 16")
            @Pattern(regexp = "(?i)^(highlight|underline|wavy)$", message = "style 必须是 highlight、underline 或 wavy")
            String style
    ) {
        public CreateAnnotationRequest(
                String chapterId,
                long startOffset,
                long endOffset,
                String highlightText,
                String note,
                String color,
                String clientOperationId
        ) {
            this(chapterId, startOffset, endOffset, highlightText, note, color, clientOperationId, null);
        }
    }

    /** 更新批注请求。 */
    public record UpdateAnnotationRequest(
            @Size(max = 4096, message = "note 长度不能超过 4096")
            String note,
            @Size(max = 16, message = "color 长度不能超过 16")
            @Pattern(regexp = "^(#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?|[a-zA-Z]{1,16})$", message = "color 必须是十六进制色值或颜色名")
            String color,
            /** 客户端最后看到的版本；缺省时退化为后写覆盖（兼容旧客户端与本地优先队列）。 */
            @PositiveOrZero(message = "expectedVersion 不能为负数")
            Long expectedVersion,
            @Size(max = 16, message = "style 长度不能超过 16")
            @Pattern(regexp = "(?i)^(highlight|underline|wavy)$", message = "style 必须是 highlight、underline 或 wavy")
            String style
    ) {
        public UpdateAnnotationRequest(String note, String color, Long expectedVersion) {
            this(note, color, expectedVersion, null);
        }
    }

    /** 创建笔记请求。 */
    public record CreateNoteRequest(
            Long charOffset,
            @Size(max = 500, message = "title 长度不能超过 500")
            String title,
            @NotBlank
            @Size(max = 20000, message = "content 长度不能超过 20000")
            String content,
            @Size(max = 120, message = "clientOperationId 长度不能超过 120")
            String clientOperationId
    ) {
    }

    /** 更新笔记请求。 */
    public record UpdateNoteRequest(
            @Size(max = 500, message = "title 长度不能超过 500")
            String title,
            @NotBlank
            @Size(max = 20000, message = "content 长度不能超过 20000")
            String content,
            /** 客户端最后看到的版本；缺省时退化为后写覆盖（兼容旧客户端与本地优先队列）。 */
            @PositiveOrZero(message = "expectedVersion 不能为负数")
            Long expectedVersion
    ) {
    }

    /** 更新条目元数据请求。 */
    public record UpdateItemMetadataRequest(
            @Size(max = 500, message = "title 长度不能超过 500")
            String title,
            @Size(max = 300, message = "authorName 长度不能超过 300")
            String authorName,
            @Size(max = 5000, message = "description 长度不能超过 5000")
            String description,
            @Size(max = 300, message = "publisher 长度不能超过 300")
            String publisher,
            @Size(max = 50, message = "language 长度不能超过 50")
            String language,
            LocalDate releaseDate,
            @DecimalMin(value = "0.0", message = "rating 不能小于 0")
            @DecimalMax(value = "10.0", message = "rating 不能大于 10")
            BigDecimal rating,
            @Size(max = 20, message = "genres 数量不能超过 20")
            List<String> genres,
            @Size(max = 50, message = "serialStatus 长度不能超过 50")
            String serialStatus,
            @Size(max = 64, message = "isbn 长度不能超过 64")
            String isbn,
            @Pattern(regexp = "(?i)BOOK|COMIC|MANGA", message = "readerType 必须为 BOOK、COMIC 或 MANGA")
            String readerType,
            @Size(max = 300, message = "seriesName 长度不能超过 300")
            String seriesName,
            @Min(value = 1, message = "volumeNumber 必须大于 0")
            @Max(value = 999, message = "volumeNumber 不能超过 999")
            Integer volumeNumber,
            Boolean clearVolumeNumber,
            @Size(max = 2048, message = "coverImageUrl 长度不能超过 2048")
            String coverImageUrl,
            Boolean restoreOriginal,
            Boolean clearReleaseDate,
            Boolean clearRating,
            Boolean clearCover
    ) {
        public UpdateItemMetadataRequest(
                String title,
                String authorName,
                String description,
                String publisher,
                String language,
                LocalDate releaseDate,
                BigDecimal rating,
                List<String> genres,
                String serialStatus,
                String isbn
        ) {
            this(title, authorName, description, publisher, language, releaseDate, rating, genres, serialStatus,
                    isbn, null, null, null, null, null, null, null, null, null);
        }

        public UpdateItemMetadataRequest(
                String title,
                String authorName,
                String description,
                String publisher,
                String language,
                LocalDate releaseDate,
                BigDecimal rating,
                List<String> genres,
                String serialStatus,
                String isbn,
                String readerType,
                String seriesName,
                Integer volumeNumber,
                Boolean clearVolumeNumber,
                String coverImageUrl,
                Boolean restoreOriginal,
                Boolean clearReleaseDate,
                Boolean clearRating
        ) {
            this(title, authorName, description, publisher, language, releaseDate, rating, genres, serialStatus,
                    isbn, readerType, seriesName, volumeNumber, clearVolumeNumber, coverImageUrl, restoreOriginal,
                    clearReleaseDate, clearRating, null);
        }
    }

    /** 记录阅读会话请求。 */
    public record RecordSessionRequest(
            @Size(max = 128, message = "clientSessionId 长度不能超过 128")
            String clientSessionId,
            @NotNull Instant startedAt,
            @NotNull Instant endedAt,
            @Min(value = 1, message = "durationSeconds 必须大于 0")
            @Max(value = 86400, message = "durationSeconds 不能超过 86400")
            int durationSeconds
    ) {
    }

    // ==================== Metadata Scrape DTOs ====================

    /** 图书/漫画多源刮削候选。 */
    public record ReaderScrapeCandidateDto(
            String provider,
            String externalId,
            String title,
            String authorName,
            String description,
            String publisher,
            String language,
            LocalDate releaseDate,
            BigDecimal rating,
            List<String> genres,
            String isbn,
            String seriesName,
            Integer volumeNumber,
            String coverUrl,
            int matchScore
    ) {
    }

    /** 手动应用刮削候选请求（支持字段级布尔覆盖开关，默认仅补关键元数据）。 */
    public record ReaderScrapeApplyRequest(
            @Size(max = 64) String provider,
            @Size(max = 255) String externalId,
            @Size(max = 500) String title,
            @Size(max = 300) String authorName,
            @Size(max = 5000) String description,
            @Size(max = 300) String publisher,
            @Size(max = 50) String language,
            LocalDate releaseDate,
            @DecimalMin("0.0") @DecimalMax("10.0") BigDecimal rating,
            @Size(max = 20) List<String> genres,
            @Size(max = 64) String isbn,
            @Size(max = 200) String seriesName,
            @Min(1) @Max(99999) Integer volumeNumber,
            @Size(max = 2048) String coverUrl,
            boolean applyTitle,
            boolean applyAuthor,
            boolean applyDescription,
            boolean applyPublisher,
            boolean applyLanguage,
            boolean applyReleaseDate,
            boolean applyRating,
            boolean applyGenres,
            boolean applyIsbn,
            boolean applySeries,
            boolean applyCover
    ) {
    }

    /** 批量本地回填或在线刮削请求。 */
    public record ReaderScrapeBatchRequest(
            boolean force,
            boolean includeShared
    ) {
    }

    /** 批量元数据回填/刮削任务提交响应。 */
    public record ReaderScrapeBatchResponse(
            UUID taskId,
            String mode,
            String status
    ) {
    }

    /** 导入文件请求。 */
    public record ImportFileRequest(
            @NotNull
            UUID fileNodeId,
            boolean force,
            @Size(max = 20, message = "contentKindOverride 长度不能超过 20")
            String contentKindOverride
    ) {
    }

    /** 可导入文件候选条目。 */
    public record ImportCandidateDto(
            UUID fileNodeId,
            String fileName,
            String itemType,
            Long sizeBytes,
            String spaceType,
            Instant createdAt
    ) {
    }

    /**
     * 可导入候选列表：超过服务端上限时按创建时间倒序截断。
     *
     * @param items 候选文件
     * @param truncated 是否还有更多候选未返回
     */
    public record ImportCandidatesResponse(
            List<ImportCandidateDto> items,
            boolean truncated
    ) {
    }

    /** 从文件节点设置封面请求。 */
    public record SetCoverFromFileRequest(
            @NotNull UUID fileNodeId
    ) {
    }

    // ==================== Phase A: 状态 / 书单 / 分面 / 批量操作 ====================

    /** 显式设置阅读状态请求。 */
    public record UpdateReadingStatusRequest(
            @NotBlank(message = "阅读状态不能为空")
            @Pattern(regexp = "^(UNREAD|READING|COMPLETED)$", message = "阅读状态仅支持 UNREAD / READING / COMPLETED")
            String readingStatus,
            boolean resetProgress
    ) {
    }

    /** 自定义书单 DTO。 */
    public record ReaderCollectionDto(
            UUID id,
            String name,
            String description,
            String icon,
            String accentColor,
            int sortOrder,
            boolean pinned,
            long itemCount,
            List<String> previewCoverUrls,
            Instant createdAt,
            Instant updatedAt
    ) {
    }

    /** 新建自定义书单请求。 */
    public record CreateCollectionRequest(
            @NotBlank(message = "书单名称不能为空")
            @Size(max = 120, message = "书单名称长度不能超过 120")
            String name,
            @Size(max = 500, message = "书单简介长度不能超过 500")
            String description,
            @Size(max = 40, message = "图标标识长度不能超过 40")
            String icon,
            @Size(max = 16, message = "主题色长度不能超过 16")
            String accentColor,
            Boolean pinned
    ) {
    }

    /** 更新自定义书单请求。 */
    public record UpdateCollectionRequest(
            @Size(max = 120, message = "书单名称长度不能超过 120")
            String name,
            @Size(max = 500, message = "书单简介长度不能超过 500")
            String description,
            @Size(max = 40, message = "图标标识长度不能超过 40")
            String icon,
            @Size(max = 16, message = "主题色长度不能超过 16")
            String accentColor,
            Integer sortOrder,
            Boolean pinned
    ) {
    }

    /** 书单条目增删请求。 */
    public record CollectionItemsRequest(
            @NotNull(message = "itemIds 不能为空")
            @Size(min = 1, max = 200, message = "单次操作条目数必须在 1 到 200 之间")
            List<UUID> itemIds
    ) {
    }

    /** 书单条目重排请求。 */
    public record ReorderCollectionItemsRequest(
            @NotNull(message = "orderedItemIds 不能为空")
            @Size(min = 1, max = 500, message = "单次重排条目数必须在 1 到 500 之间")
            List<UUID> orderedItemIds
    ) {
    }

    /** 分面标签计数。 */
    public record ReaderFacetCountDto(
            String label,
            long count
    ) {
    }

    /** 书库/书架分面统计响应。 */
    public record ReaderFacetsDto(
            long allCount,
            long unreadCount,
            long readingCount,
            long completedCount,
            List<ReaderFacetCountDto> genres
    ) {
    }

    /** 批量操作请求。 */
    public record ReaderBatchRequest(
            @NotBlank(message = "批量操作类型不能为空")
            @Pattern(
                    regexp = "^(ADD_TO_BOOKSHELF|REMOVE_FROM_BOOKSHELF|SET_STATUS|ADD_TO_COLLECTION|REMOVE_FROM_COLLECTION|QUEUE_SCRAPE|DELETE)$",
                    message = "不支持的批量操作类型"
            )
            String action,
            @NotNull(message = "itemIds 不能为空")
            @Size(min = 1, max = 100, message = "单次批量操作最多支持 100 个条目")
            List<UUID> itemIds,
            String readingStatus,
            Boolean resetProgress,
            UUID collectionId,
            Boolean deleteSourceFiles
    ) {
    }

    /** 批量操作单项失败明细。 */
    public record ReaderBatchFailedItem(
            UUID itemId,
            String reason
    ) {
    }

    /** 批量操作响应。 */
    public record ReaderBatchResponse(
            String action,
            List<UUID> succeededIds,
            List<ReaderBatchFailedItem> failedItems
    ) {
    }

    // ==================== Phase B: 单书活动 / 阅读目标 / 年度热力图 / 系列详情 ====================

    /** 单条阅读会话记录。 */
    public record ReaderSessionRecordDto(
            UUID id,
            Instant startedAt,
            Instant endedAt,
            int durationSeconds
    ) {
    }

    /** 单书阅读活动报告。 */
    public record ReaderItemActivityDto(
            UUID itemId,
            long totalDurationSeconds,
            long sessionCount,
            long avgSessionSeconds,
            Instant firstReadAt,
            Instant lastReadAt,
            List<ReaderDailyMinutesDto> dailyMinutes,
            List<ReaderSessionRecordDto> recentSessions
    ) {
    }

    /** 个人阅读目标与当前达成情况。 */
    public record ReaderReadingGoalDto(
            int dailyMinutesTarget,
            int weeklyMinutesTarget,
            int yearlyBooksTarget,
            int todayMinutes,
            int weekMinutes,
            int yearCompletedBooks,
            Instant updatedAt
    ) {
    }

    /** 更新个人阅读目标请求。 */
    public record UpdateReadingGoalRequest(
            @Min(value = 5, message = "每日目标需在 5 到 720 分钟之间")
            @Max(value = 720, message = "每日目标需在 5 到 720 分钟之间")
            int dailyMinutesTarget,
            @Min(value = 15, message = "每周目标需在 15 到 5040 分钟之间")
            @Max(value = 5040, message = "每周目标需在 15 到 5040 分钟之间")
            int weeklyMinutesTarget,
            @Min(value = 1, message = "年度完本目标需在 1 到 1000 本之间")
            @Max(value = 1000, message = "年度完本目标需在 1 到 1000 本之间")
            int yearlyBooksTarget
    ) {
    }

    /** 年度热力图单日数据。 */
    public record ReaderHeatmapDayDto(
            LocalDate date,
            int minutes,
            int level
    ) {
    }

    /** 年度阅读热力图报告。 */
    public record ReaderHeatmapDto(
            int year,
            long totalMinutes,
            int activeDays,
            int completedBooksInYear,
            List<ReaderHeatmapDayDto> days
    ) {
    }

    /** 书库系列聚合摘要卡片。 */
    public record ReaderSeriesSummaryDto(
            String seriesKey,
            String seriesName,
            String authorName,
            String contentKind,
            int volumeCount,
            int completedVolumeCount,
            double aggregateProgress,
            List<String> previewCoverUrls,
            Instant lastReadAt
    ) {
    }

    /** 统一系列详情（含按卷排序列表与一键续读下一卷 ID）。 */
    public record ReaderSeriesDetailDto(
            String seriesKey,
            String seriesName,
            String authorName,
            String contentKind,
            int volumeCount,
            int completedVolumeCount,
            double aggregateProgress,
            UUID nextVolumeItemId,
            List<ReaderItemDto> volumes
    ) {
    }
}
