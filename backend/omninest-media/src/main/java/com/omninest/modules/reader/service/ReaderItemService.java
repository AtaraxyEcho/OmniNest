package com.omninest.modules.reader.service;
import com.omninest.modules.media.config.MediaProcessingLimitsProperties;

import com.omninest.common.access.SharedSpaceAccessQuery;
import com.omninest.common.api.PageClamps;
import com.omninest.common.util.LikePatterns;
import com.omninest.common.enums.ErrorCode;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.common.error.BusinessException;
import com.omninest.common.processing.TempStagingPort;
import com.omninest.common.security.RequestPrincipal;
import com.omninest.common.sync.SyncAction;
import com.omninest.common.sync.SyncScope;
import com.omninest.modules.file.domain.MediaContentPurpose;
import com.omninest.modules.file.dto.FileContentStream;
import com.omninest.modules.file.dto.FileDescriptor;
import com.omninest.modules.file.dto.FileDownloadUrlDto;
import com.omninest.modules.file.service.FileContentAccessService;
import com.omninest.modules.file.service.DerivedAssetStorageService;
import com.omninest.modules.file.service.FileDeletionService;
import com.omninest.modules.file.service.FileLifecycleGuard;
import com.omninest.modules.file.service.FilePurgeOrigin;
import com.omninest.modules.file.service.FileMetadataQueryService;
import com.omninest.modules.file.service.FileQueryService;

import com.omninest.modules.media.service.MediaSyncEventService;
import com.omninest.modules.photos.service.PhotoInputGuard;
import com.omninest.modules.reader.domain.ReaderBookshelf;
import com.omninest.modules.reader.domain.ReaderCollectionItem;
import com.omninest.modules.reader.domain.ReaderItem;
import com.omninest.modules.reader.domain.ReaderItemSource;
import com.omninest.modules.reader.domain.ReaderPageAsset;
import com.omninest.modules.reader.domain.ReaderProgress;
import com.omninest.modules.reader.domain.ReaderReadingStatus;
import com.omninest.modules.reader.domain.ReaderTextChapter;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderFacetCountDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderFacetsDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderItemDetailDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderItemDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderProgressDto;
import com.omninest.modules.reader.dto.ReaderDtos.UpdateItemMetadataRequest;
import com.omninest.modules.reader.dto.ReaderFileTicketDto;
import com.omninest.modules.reader.repository.ReaderAnnotationRepository;
import com.omninest.modules.reader.repository.ReaderBookmarkRepository;
import com.omninest.modules.reader.repository.ReaderBookshelfRepository;
import com.omninest.modules.reader.repository.ReaderCollectionItemRepository;
import com.omninest.modules.reader.repository.ReaderItemQueryRepository;
import com.omninest.modules.reader.repository.ReaderItemRepository;
import com.omninest.modules.reader.repository.ReaderNoteRepository;
import com.omninest.modules.reader.repository.ReaderCatalogNodeRepository;
import com.omninest.modules.reader.repository.ReaderItemSourceRepository;
import com.omninest.modules.reader.repository.ReaderPageAssetRepository;
import com.omninest.modules.reader.repository.ReaderPageRepository;
import com.omninest.modules.reader.repository.ReaderProgressRepository;
import com.omninest.modules.reader.repository.ReaderReadingSessionRepository;
import com.omninest.modules.reader.repository.ReaderTextChapterRepository;
import com.omninest.modules.task.service.TaskRecordService;
import jakarta.annotation.PostConstruct;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Collection;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.multipart.MultipartFile;

/**
 * 阅读条目服务：条目查询、元数据更新、封面上传、文件下载与删除。
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
@Transactional(readOnly = true)
public class ReaderItemService {

    /** reader_items.genres 里存放标签列表的键 */
    private static final String GENRES_ITEMS_KEY = "items";

    /** reader_items.external_ids 里存放连载状态的键 */
    private static final String SERIAL_STATUS_KEY = "serialStatus";

    /** reader_items.external_ids 里存放 ISBN 的键 */
    private static final String ISBN_KEY = "isbn";


    private final MediaProcessingLimitsProperties processingLimits;
    private final ReaderItemRepository itemRepository;
    private final ReaderProgressRepository progressRepository;
    private final ReaderBookshelfRepository bookshelfRepository;
    private final ReaderBookmarkRepository bookmarkRepository;
    private final ReaderAnnotationRepository annotationRepository;
    private final ReaderNoteRepository noteRepository;
    private final ReaderReadingSessionRepository sessionRepository;
    private final ReaderPageAssetRepository pageAssetRepository;
    private final ReaderPageRepository pageRepository;
    private final ReaderCatalogNodeRepository catalogRepository;
    private final ReaderItemSourceRepository sourceRepository;
    private final ReaderTextChapterRepository textChapterRepository;
    private final TaskRecordService taskRecordService;
    private final FileMetadataQueryService fileMetadataQueryService;
    private final FileQueryService fileQueryService;
    private final FileContentAccessService fileContentAccessService;
    private final FileLifecycleGuard fileLifecycleGuard;
    private final FileDeletionService fileDeletionService;
    private final DerivedAssetStorageService derivedAssetStorageService;
    private final MediaSyncEventService syncEventService;
    private final PhotoInputGuard photoInputGuard;
    private final SharedSpaceAccessQuery sharedSpaceAccessQuery;
    private final TempStagingPort tempStagingPort;
    private final PlatformTransactionManager transactionManager;
    private final ReaderCoverThumbnailService coverThumbnailService;

    private ReaderItemQueryRepository itemQueryRepository;
    private ReaderCollectionItemRepository collectionItemRepository;

    private TransactionTemplate transactionTemplate;

    @Autowired(required = false)
    void setItemQueryRepository(ReaderItemQueryRepository itemQueryRepository) {
        this.itemQueryRepository = itemQueryRepository;
    }

    @Autowired(required = false)
    void setCollectionItemRepository(ReaderCollectionItemRepository collectionItemRepository) {
        this.collectionItemRepository = collectionItemRepository;
    }

    /**
     * 初始化封面上传使用的短事务模板。
     */
    @PostConstruct
    void initTransactionTemplate() {
        this.transactionTemplate = new TransactionTemplate(transactionManager);
    }

    /**
     * 列出阅读条目，支持按类型、内容类型和关键词过滤。
     *
     * @param ownerUserId 所有者用户 ID
     * @param itemType    条目类型过滤（EPUB / TXT / CBZ），可为 null
     * @param contentKind 内容类型过滤（TEXT / COMIC），可为 null
     * @param query       标题关键词，可为 null
     * @return 条目 DTO 列表
     */
    @Transactional(readOnly = true)
    public Page<ReaderItemDto> listItemsPage(
            UUID ownerUserId, String itemType, String contentKind, String query,
            boolean bookshelfOnly, int page, int size) {
        return listItemsPage(ownerUserId, itemType, contentKind, null, query, bookshelfOnly, page, size);
    }

    /**
     * 阅读库展示类型筛选与内容解析类型分离，避免手动归类改变阅读器解析路径。
     */
    @Transactional(readOnly = true)
    public Page<ReaderItemDto> listItemsPage(
            UUID ownerUserId, String itemType, String contentKind, String readerType, String query,
            boolean bookshelfOnly, int page, int size) {
        return listItemsPage(
                ownerUserId, itemType, contentKind, readerType, query, bookshelfOnly,
                null, null, null, null, null, null, null, page, size);
    }

    /**
     * 服务端多维筛选与白名单排序分页查询。
     */
    @Transactional(readOnly = true)
    public Page<ReaderItemDto> listItemsPage(
            UUID ownerUserId,
            String itemType,
            String contentKind,
            String readerType,
            String query,
            boolean bookshelfOnly,
            String readingStatus,
            UUID collectionId,
            String genre,
            String seriesName,
            String spaceType,
            String sortBy,
            String sortDir,
            int page,
            int size
    ) {
        Pageable pageable = PageRequest.of(PageClamps.safePage(page), PageClamps.safeSize(size));
        String normalizedQuery = query == null || query.isBlank()
                ? ""
                : LikePatterns.escapeSpecials(query.trim());
        String normalizedReaderType = readerType == null ? "" : readerType.trim().toUpperCase(Locale.ROOT);
        if (!normalizedReaderType.isEmpty()
                && !Set.of("BOOK", "COMIC", "MANGA", "COMICS").contains(normalizedReaderType)) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "readerType 过滤值不受支持");
        }
        SpaceType shared = sharedVisibility(ownerUserId);
        boolean hasAdvancedQuery = (readingStatus != null && !readingStatus.isBlank())
                || collectionId != null
                || (genre != null && !genre.isBlank())
                || (seriesName != null && !seriesName.isBlank())
                || (spaceType != null && !spaceType.isBlank())
                || (sortBy != null && !sortBy.isBlank())
                || (sortDir != null && !sortDir.isBlank());
        Page<ReaderItem> itemPage;
        if (itemQueryRepository != null) {
            itemPage = itemQueryRepository.findFilteredPage(
                    new ReaderItemQueryRepository.QueryCriteria(
                            ownerUserId,
                            shared != null,
                            itemType == null ? "" : itemType.trim(),
                            contentKind == null ? "" : contentKind.trim(),
                            normalizedReaderType,
                            normalizedQuery,
                            bookshelfOnly,
                            readingStatus,
                            collectionId,
                            genre,
                            seriesName,
                            spaceType,
                            sortBy,
                            sortDir
                    ),
                    pageable
            );
        } else {
            if (hasAdvancedQuery) {
                ReaderReadingStatus.normalizeFilterOrNull(readingStatus);
            }
            itemPage = normalizedReaderType.isEmpty()
                    ? itemRepository.findVisibleItemsPage(
                            ownerUserId,
                            shared,
                            itemType == null ? "" : itemType.trim(),
                            contentKind == null ? "" : contentKind.trim(),
                            normalizedQuery,
                            bookshelfOnly,
                            pageable)
                    : itemRepository.findVisibleItemsPageByReaderType(
                            ownerUserId,
                            shared,
                            itemType == null ? "" : itemType.trim(),
                            contentKind == null ? "" : contentKind.trim(),
                            normalizedReaderType,
                            normalizedQuery,
                            bookshelfOnly,
                            pageable);
        }
        if (itemPage.isEmpty()) {
            return new PageImpl<>(List.of(), itemPage.getPageable(), itemPage.getTotalElements());
        }
        List<ReaderItem> pageItems = itemPage.getContent();
        List<UUID> itemIds = pageItems.stream().map(ReaderItem::getId).toList();
        Set<UUID> shelfIds = bookshelfOnly
                ? Set.copyOf(itemIds)
                : bookshelfItemIds(ownerUserId, itemIds);
        List<UUID> fileNodeIds = pageItems.stream()
                .map(ReaderItem::getFileNodeId)
                .filter(Objects::nonNull)
                .distinct()
                .toList();
        Map<UUID, String> spaceTypeMap = fileNodeIds.isEmpty()
                ? Map.of()
                : fileMetadataQueryService.findAllByIds(fileNodeIds)
                        .stream()
                        .collect(Collectors.toMap(
                                FileDescriptor::id,
                                file -> file.spaceType().getValue()
                        ));
        Map<UUID, ReaderProgress> progressMap = progressRepository
                .findByOwnerUserIdAndReaderItemIdIn(ownerUserId, itemIds)
                .stream()
                .collect(Collectors.toMap(ReaderProgress::getReaderItemId, progress -> progress));
        Map<UUID, List<UUID>> collectionIdsMap = collectionIdsByItem(ownerUserId, itemIds);
        List<ReaderItemDto> dtos = pageItems.stream()
                .map(item -> toDto(
                        item,
                        shelfIds.contains(item.getId()),
                        spaceTypeMap,
                        progressMap,
                        collectionIdsMap))
                .toList();
        return new PageImpl<>(dtos, itemPage.getPageable(), itemPage.getTotalElements());
    }

    /**
     * 获取当前可见库的状态分面计数与 Top 24 高频标签。
     */
    @Transactional(readOnly = true)
    public ReaderFacetsDto getFacets(
            UUID ownerUserId,
            String readerType,
            boolean bookshelfOnly,
            UUID collectionId,
            String spaceType
    ) {
        String normalizedReaderType = readerType == null ? "" : readerType.trim().toUpperCase(Locale.ROOT);
        if (!normalizedReaderType.isEmpty()
                && !Set.of("BOOK", "COMIC", "MANGA", "COMICS").contains(normalizedReaderType)) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "readerType 过滤值不受支持");
        }
        if (itemQueryRepository == null) {
            return new ReaderFacetsDto(0L, 0L, 0L, 0L, List.of());
        }
        ReaderItemQueryRepository.FacetsAggregate agg = itemQueryRepository.aggregateFacets(
                ownerUserId,
                sharedVisibility(ownerUserId) != null,
                normalizedReaderType,
                bookshelfOnly,
                collectionId,
                spaceType
        );
        return new ReaderFacetsDto(
                agg.allCount(),
                agg.unreadCount(),
                agg.readingCount(),
                agg.completedCount(),
                agg.genres().stream().map(g -> new ReaderFacetCountDto(g.label(), g.count())).toList()
        );
    }

    Map<UUID, List<UUID>> collectionIdsByItem(UUID ownerUserId, Collection<UUID> itemIds) {
        if (collectionItemRepository == null || itemIds == null || itemIds.isEmpty()) {
            return Map.of();
        }
        Map<UUID, List<UUID>> map = new LinkedHashMap<>();
        for (ReaderCollectionItem mapping
                : collectionItemRepository.findByOwnerUserIdAndReaderItemIdIn(ownerUserId, itemIds)) {
            map.computeIfAbsent(mapping.getReaderItemId(), ignored -> new ArrayList<>())
                    .add(mapping.getCollectionId());
        }
        return map;
    }

    /**
     * 获取条目详情（含当前阅读进度）。
     *
     * @param ownerUserId 所有者用户 ID
     * @param itemId      条目 ID
     * @return 条目详情 DTO
     */
    public ReaderItemDetailDto getItemDetail(UUID ownerUserId, UUID itemId) {
        ReaderItem item = requireItem(ownerUserId, itemId);
        boolean onBookshelf = bookshelfRepository.existsByOwnerUserIdAndReaderItemId(ownerUserId, itemId);
        ReaderProgress progress = progressRepository
                .findByOwnerUserIdAndReaderItemId(ownerUserId, itemId)
                .orElse(null);
        Map<UUID, List<UUID>> collectionIdsMap = collectionIdsByItem(ownerUserId, List.of(itemId));
        ReaderItemDto itemDto = toDto(
                item,
                onBookshelf,
                null,
                progress == null ? Map.of() : Map.of(item.getId(), progress),
                collectionIdsMap
        );
        ReaderProgressDto progressDto = progress == null
                ? null
                : new ReaderProgressDto(
                        progress.getCharOffset(),
                        progress.getProgressPercent(),
                        progress.getReadingMode(),
                        progress.getChapterId(),
                        progress.getPageId(),
                        progress.getPageIndex(),
                        progress.getPageFingerprint(),
                        progress.getSourceId(),
                        progress.getSourcePageIndex(),
                        progress.getCatalogKey(),
                        progress.getManifestVersion(),
                        progress.getIntraPageOffset(),
                        progress.getUpdatedAt(),
                        ReaderReadingStatus.effectiveStatus(progress),
                        progress.isStatusManual(),
                        progress.getStartedAt(),
                        progress.getCompletedAt()
                );
        return new ReaderItemDetailDto(itemDto, progressDto);
    }

    /**
     * 从书库删除当前用户拥有的阅读条目，默认保留源文件。
     *
     * @param ownerUserId 所有者用户 ID
     * @param itemId      条目 ID
     */
    @Transactional(propagation = Propagation.NOT_SUPPORTED)
    public UUID deleteItem(UUID ownerUserId, UUID itemId) {
        return deleteItem(ownerUserId, itemId, false);
    }

    /**
     * 删除阅读条目；仅在明确启用级联时永久删除源文件。
     * 不加外层事务：cascade=true 时 FileDeletionService 内部持 Redis 锁并开启 REQUIRES_NEW，
     * 外层事务会导致双连接占池死锁；非级联分支通过短事务模板保证条目清理原子性。
     *
     * @param ownerUserId 所有者用户 ID
     * @param itemId 条目 ID
     * @param cascade 是否允许级联清理其他业务引用
     * @return 任务 ID
     */
    @Transactional(propagation = Propagation.NOT_SUPPORTED)
    public UUID deleteItem(UUID ownerUserId, UUID itemId, boolean cascade) {
        ReaderItem item = itemRepository.findByIdAndOwnerUserId(itemId, ownerUserId)
                .orElseThrow(() -> new BusinessException(ErrorCode.BOOK_NOT_FOUND, "阅读条目不存在或无权删除"));
        if (!cascade || item.getFileNodeId() == null) {
            return transactionTemplate != null
                    ? transactionTemplate.execute(status -> deleteLibraryItem(ownerUserId, item))
                    : deleteLibraryItem(ownerUserId, item);
        }
        // 多卷漫画的"源文件"是全部卷：只提交主卷会让其余分卷留在网盘，
        // 清理参与者看到还有分卷存活就只抽走一卷，作品永远删不掉。
        List<UUID> volumeFileIds = cascadeFileNodeIds(ownerUserId, item);
        FilePurgeOrigin origin = new FilePurgeOrigin("READER", itemId);
        UUID taskId = volumeFileIds.size() == 1
                ? fileDeletionService.deletePermanently(
                        ownerUserId, volumeFileIds.getFirst(), cascade, origin, null)
                : fileDeletionService.deletePermanentlyBatch(
                        ownerUserId, volumeFileIds, cascade, List.of(origin));
        log.info("阅读条目永久删除任务已创建: taskId={}, userId={}, itemId={}, fileNodeCount={}",
                taskId, ownerUserId, itemId, volumeFileIds.size());
        return taskId;
    }

    /**
     * 收集整本书可以随条目永久删除的源文件节点。
     *
     * <p>主文件永远保留在结果里（批量与单节点删除都以它的归属判定权限，行为与改动前一致）；
     * 其余分卷只收当前用户自己拥有的节点，别人上传的分卷仍由网盘侧管理，塞进同一批会让整本
     * 删除直接失败。
     */
    private List<UUID> cascadeFileNodeIds(UUID ownerUserId, ReaderItem item) {
        LinkedHashSet<UUID> candidates = new LinkedHashSet<>();
        candidates.add(item.getFileNodeId());
        List<UUID> volumeFileIds = sourceRepository.findByReaderItemId(item.getId()).stream()
                .map(ReaderItemSource::getFileNodeId)
                .filter(Objects::nonNull)
                .filter(fileNodeId -> !fileNodeId.equals(item.getFileNodeId()))
                .distinct()
                .toList();
        if (!volumeFileIds.isEmpty()) {
            // 分卷归属要批量判定：逐条 findById 在几十卷的有声书/漫画上就是几十次查询。
            fileMetadataQueryService.findAllByIds(volumeFileIds).stream()
                    .filter(descriptor -> ownerUserId.equals(descriptor.ownerUserId()))
                    .map(descriptor -> descriptor.id())
                    .forEach(candidates::add);
        }
        return List.copyOf(candidates);
    }

    private UUID deleteLibraryItem(UUID ownerUserId, ReaderItem item) {
        UUID itemId = item.getId();
        List<UUID> itemIds = List.of(itemId);
        // 删除条目时封面必须一起清：派生封面不在网盘里，任何清理任务都不会再枚举它。
        UUID coverFileId = unreferencedCoverFileId(item);
        List<ReaderItemSource> sources = sourceRepository.findByReaderItemId(itemId);
        List<UUID> sourceFileIds = new ArrayList<>();
        if (item.getFileNodeId() != null) {
            sourceFileIds.add(item.getFileNodeId());
        }
        sourceFileIds.addAll(sources.stream()
                .map(ReaderItemSource::getFileNodeId)
                .filter(Objects::nonNull)
                .toList());
        taskRecordService.cancelActiveResourceTasks(
                ownerUserId,
                "FILE_NODE",
                sourceFileIds.stream().distinct().toList(),
                List.of("QUEUED", "RUNNING", "RETRY_WAIT"),
                "FILE_PURGE"
        );
        // 文本书籍的解析任务挂在 READER_ITEM 资源上，只按 FILE_NODE 取消会留下无人认领的在途任务。
        taskRecordService.cancelActiveResourceTasks(
                ownerUserId,
                "READER_ITEM",
                itemIds,
                List.of("QUEUED", "RUNNING", "RETRY_WAIT"),
                "FILE_PURGE"
        );
        List<ReaderPageAsset> pageAssets = List.copyOf(
                pageAssetRepository.findByReaderItemIdIn(itemIds)
        );
        List<UUID> chapterAssetIds = textChapterRepository.findByReaderItemIdIn(itemIds).stream()
                .map(ReaderTextChapter::getContentFileNodeId)
                .filter(Objects::nonNull)
                .toList();
        progressRepository.deleteByReaderItemIdIn(itemIds);
        bookshelfRepository.deleteByReaderItemIdIn(itemIds);
        if (collectionItemRepository != null) {
            collectionItemRepository.deleteByReaderItemIdIn(itemIds);
        }
        bookmarkRepository.deleteByReaderItemIdIn(itemIds);
        annotationRepository.deleteByReaderItemIdIn(itemIds);
        noteRepository.deleteByReaderItemIdIn(itemIds);
        sessionRepository.deleteByReaderItemIdIn(itemIds);
        // 页面资产行必须留到派生文件清理成功之后再删：先删行再清对象，
        // 一旦对象存储删除失败就失去唯一定位派生节点的线索，形成永久孤儿。
        pageRepository.deleteByReaderItemIdIn(itemIds);
        catalogRepository.deleteByReaderItemIdIn(itemIds);
        sourceRepository.deleteByReaderItemIdIn(itemIds);
        textChapterRepository.deleteByReaderItemIdIn(itemIds);
        itemRepository.delete(item);
        UUID taskId = UUID.randomUUID();
        taskRecordService.createQueuedTask(
                taskId,
                ownerUserId,
                "READER_ITEM_DELETE",
                "local.reader.item.delete",
                "DELETING",
                "READER_ITEM",
                itemId,
                Map.of("itemId", itemId.toString(), "sourceFilesRetained", true)
        );
        taskRecordService.markCompleted(taskId, Map.of("sourceFilesRetained", true));
        // 软删除同样要推送条目级事件：其他在线客户端的书架只靠库级失效无法精确移除已删条目。
        syncEventService.record(
                ownerUserId,
                SyncScope.READER,
                "READER_ITEM",
                itemId.toString(),
                SyncAction.DELETED,
                item.getVersion(),
                Map.of()
        );
        syncEventService.invalidate(ownerUserId, SyncScope.READER, "READER_LIBRARY", Map.of());
        registerPageAssetCleanupAfterCommit(pageAssets);
        registerChapterAssetCleanupAfterCommit(chapterAssetIds);
        registerCoverCleanupAfterCommit(item.getOwnerUserId(), coverFileId, null);
        log.info("阅读条目已删除并保留源文件: userId={}, itemId={}", ownerUserId, itemId);
        return taskId;
    }

    /**
     * 取可以随条目一起清理的封面节点。
     *
     * <p>导入去重后不同条目会共用同一份派生封面：删一本就把共用的封面清掉，
     * 另一本会永久破图，因此只有"没有别的条目引用"时才放行清理。
     *
     * @param item 即将删除或替换封面的条目
     * @return 可清理的封面节点 ID；为空表示没有封面或仍被引用
     */
    private UUID unreferencedCoverFileId(ReaderItem item) {
        UUID coverFileId = item.getCoverFileId();
        if (coverFileId == null) {
            return null;
        }
        if (itemRepository.existsByCoverFileIdAndIdNot(coverFileId, item.getId())) {
            log.info("派生封面仍被其他阅读条目引用，跳过清理: coverFileId={}", coverFileId);
            return null;
        }
        return coverFileId;
    }

    /**
     * 事务提交后删除被替换或被随条目移除的派生封面节点。
     *
     * <p>对象删除必须在提交之后：提交失败回滚时条目仍指向旧封面，先把对象删掉
     * 就只剩一个指向空对象的节点。同一路径的派生存储会原地复用同一个 FileNode，
     * 因此"新旧同一个节点"时绝不能清——那会把刚写好的封面一起删掉。
     * 删除失败只记日志，不能把已经成功的写入回报为失败。
     *
     * @param previousCoverFileId 被替换或被随条目移除的封面节点 ID
     * @param currentCoverFileId 条目现在指向的封面节点 ID；null 表示条目已删除
     */
    private void registerCoverCleanupAfterCommit(
            UUID ownerUserId,
            UUID previousCoverFileId,
            UUID currentCoverFileId) {
        if (previousCoverFileId == null || previousCoverFileId.equals(currentCoverFileId)) {
            return;
        }
        Runnable cleanup = () -> {
            if (coverThumbnailService != null) {
                coverThumbnailService.deleteThumbnails(ownerUserId, previousCoverFileId);
            }
            try {
                derivedAssetStorageService.deleteDerivedFileNode(previousCoverFileId);
            } catch (RuntimeException exception) {
                log.warn("阅读派生封面清理失败: coverFileId={}, errorType={}",
                        previousCoverFileId, exception.getClass().getSimpleName());
            }
        };
        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
            cleanup.run();
            return;
        }
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCommit() {
                cleanup.run();
            }
        });
    }

    private void registerPageAssetCleanupAfterCommit(List<ReaderPageAsset> assets) {
        if (assets.isEmpty()) {
            return;
        }
        Runnable cleanup = () -> {
            List<UUID> deletedIds = new ArrayList<>();
            int failedCount = 0;
            for (ReaderPageAsset asset : assets) {
                try {
                    derivedAssetStorageService.deleteDerivedFileNode(asset.getFileNodeId());
                    deletedIds.add(asset.getId());
                } catch (RuntimeException exception) {
                    failedCount++;
                    log.warn("阅读旧页面对象清理失败，将保留该资产记录: assetId={}, errorType={}",
                            asset.getId(), exception.getClass().getSimpleName());
                }
            }
            if (!deletedIds.isEmpty()) {
                try {
                    pageAssetRepository.deleteAllById(deletedIds);
                } catch (RuntimeException exception) {
                    log.warn("阅读页面资产元数据清理失败: assetCount={}, errorType={}",
                            deletedIds.size(), exception.getClass().getSimpleName());
                }
            }
            if (failedCount > 0) {
                log.warn("阅读页面资产部分未完成清理: deletedCount={}, failedCount={}",
                        deletedIds.size(), failedCount);
            }
        };
        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
            cleanup.run();
            return;
        }
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCommit() {
                cleanup.run();
            }
        });
    }

    /**
     * 事务提交后删除 TXT 每章正文派生节点。
     *
     * <p>章节行随条目一起删除，节点引用只有在这里还能拿到；单个对象删除失败只记录，
     * 不能把已经成功的条目删除回报为失败。
     *
     * @param fileNodeIds 待删除的派生节点 ID
     */
    private void registerChapterAssetCleanupAfterCommit(List<UUID> fileNodeIds) {
        if (fileNodeIds.isEmpty()) {
            return;
        }
        Runnable cleanup = () -> {
            for (UUID fileNodeId : fileNodeIds) {
                try {
                    derivedAssetStorageService.deleteDerivedFileNode(fileNodeId);
                } catch (RuntimeException exception) {
                    log.warn("TXT 章节正文对象清理失败: errorType={}",
                            exception.getClass().getSimpleName());
                }
            }
        };
        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
            cleanup.run();
            return;
        }
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCommit() {
                cleanup.run();
            }
        });
    }

    /**
     * 更新条目元数据。
     *
     * @param ownerUserId 所有者用户 ID
     * @param itemId      条目 ID
     * @param request     更新请求
     */
    @Transactional(rollbackFor = Exception.class)
    public void updateMetadata(UUID ownerUserId, UUID itemId, UpdateItemMetadataRequest request) {
        if (request == null) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "元数据更新请求参数不能为空");
        }
        ReaderItem item = requireOwnedItem(ownerUserId, itemId);
        UUID previousCoverFileId = unreferencedCoverFileId(item);
        if (Boolean.TRUE.equals(request.restoreOriginal())) {
            if (ReaderMetadataService.restoreOriginal(item)) {
                sanitizeRestoredCoverFileId(item);
                itemRepository.save(item);
                recordItemEvent(ownerUserId, item, SyncAction.UPDATED);
                registerCoverCleanupAfterCommit(item.getOwnerUserId(), previousCoverFileId, item.getCoverFileId());
            }
            return;
        }
        ReaderMetadataService.apply(item, request);
        itemRepository.save(item);
        recordItemEvent(ownerUserId, item, SyncAction.UPDATED);
        if (Boolean.TRUE.equals(request.clearCover())) {
            registerCoverCleanupAfterCommit(item.getOwnerUserId(), previousCoverFileId, item.getCoverFileId());
        }
        log.info("更新条目元数据: userId={}, itemId={}", ownerUserId, itemId);
    }

    /**
     * 管理员更新条目元数据。
     *
     * <p>管理权只覆盖公共共享空间：他人私人空间（PERSONAL）的条目一律按不存在处理，
     * 管理员不得借该入口篡改用户私人书库。</p>
     *
     * @param operatorUserId 操作者用户 ID
     * @param itemId         条目 ID
     * @param request        更新请求
     */
    @Transactional(rollbackFor = Exception.class)
    public void updateMetadataAsAdmin(UUID operatorUserId, UUID itemId, UpdateItemMetadataRequest request) {
        if (request == null) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "元数据更新请求参数不能为空");
        }
        ReaderItem item = itemRepository.findById(itemId)
                .orElseThrow(() -> new BusinessException(ErrorCode.BOOK_NOT_FOUND, "阅读条目不存在"));
        if (!item.getOwnerUserId().equals(operatorUserId)) {
            String spaceType = item.getFileNodeId() == null
                    ? null
                    : fileMetadataQueryService.findById(item.getFileNodeId())
                            .map(file -> file.spaceType().getValue())
                            .orElse(null);
            if (!SpaceType.SHARED.getValue().equals(spaceType)) {
                throw new BusinessException(ErrorCode.BOOK_NOT_FOUND, "阅读条目不存在");
            }
        }
        UUID previousCoverFileId = unreferencedCoverFileId(item);
        if (Boolean.TRUE.equals(request.restoreOriginal())) {
            if (ReaderMetadataService.restoreOriginal(item)) {
                sanitizeRestoredCoverFileId(item);
                itemRepository.save(item);
                recordItemEvent(item.getOwnerUserId(), item, SyncAction.UPDATED);
                registerCoverCleanupAfterCommit(item.getOwnerUserId(), previousCoverFileId, item.getCoverFileId());
            }
            return;
        }
        ReaderMetadataService.apply(item, request);
        itemRepository.save(item);
        recordItemEvent(item.getOwnerUserId(), item, SyncAction.UPDATED);
        if (Boolean.TRUE.equals(request.clearCover())) {
            registerCoverCleanupAfterCommit(item.getOwnerUserId(), previousCoverFileId, item.getCoverFileId());
        }
        log.info("管理员更新条目元数据: operatorUserId={}, itemId={}", operatorUserId, itemId);
    }

    /**
     * 恢复本地快照时复核旧封面节点是否仍存在，避免先前已清理的派生封面留下悬空指针导致 404。
     */
    private void sanitizeRestoredCoverFileId(ReaderItem item) {
        UUID restoredCoverId = item.getCoverFileId();
        if (restoredCoverId == null) {
            return;
        }
        if (fileMetadataQueryService.findActiveById(restoredCoverId).isEmpty()) {
            item.setCoverFileId(null);
        }
    }

    /**
     * 从 genres JSONB 中取出标签列表，形状不符时按空列表处理而不是抛出。
     */
    private List<String> extractGenres(ReaderItem item) {
        if (item.getGenres() == null) {
            return List.of();
        }
        Object raw = item.getGenres().get(GENRES_ITEMS_KEY);
        if (!(raw instanceof Collection<?> values)) {
            return List.of();
        }
        return values.stream().filter(Objects::nonNull).map(String::valueOf).toList();
    }

    /**
     * 从 external_ids JSONB 中取出字符串值。
     */
    private String extractExternalString(ReaderItem item, String key) {
        if (item.getExternalIds() == null) {
            return null;
        }
        Object value = item.getExternalIds().get(key);
        return value == null ? null : String.valueOf(value);
    }

    /**
     * 上传封面图片。
     *
     * <p>类级只读事务在这里必须显式挂起：临时文件写入、解码校验和对象存储上传都在远程
     * IO 上耗时，留在事务里会让线程在整个传输期间持有数据库连接，而派生元数据落库
     * 还会再开一个独立事务。鉴权与落库各自走一次短事务。</p>
     *
     * @param ownerUserId 所有者用户 ID
     * @param itemId      条目 ID
     * @param file        上传的文件
     */
    @Transactional(propagation = Propagation.NOT_SUPPORTED)
    public void uploadCover(UUID ownerUserId, UUID itemId, MultipartFile file) {
        if (file == null || file.isEmpty()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "封面文件不能为空");
        }
        if (file.getSize() <= 0 || file.getSize() > processingLimits.getMaxReaderCoverBytes()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "封面文件大小超出限制");
        }
        String extension = getExtension(file.getOriginalFilename()).toLowerCase(Locale.ROOT);
        // 只放行各端渲染器都能直接解码的位图：TIFF 在此前会被接受，
        // 存下来后客户端 Image.memory 解不开，封面永远显示成错误占位。
        String mimeType = switch (extension) {
            case ".jpg", ".jpeg" -> "image/jpeg";
            case ".png" -> "image/png";
            case ".webp" -> "image/webp";
            case ".gif" -> "image/gif";
            case ".bmp" -> "image/bmp";
            default -> throw new BusinessException(ErrorCode.PARAM_ERROR, "封面格式不受支持");
        };
        UUID previousCoverFileId = transactionTemplate.execute(status ->
                unreferencedCoverFileId(requireOwnedItem(ownerUserId, itemId)));
        Path staged = null;
        UUID coverFileId;
        try {
            staged = tempStagingPort.createTempFile("reader-cover", "omninest-reader-cover-", ".upload");
            file.transferTo(staged);
            photoInputGuard.inspectForDecode(staged, file.getOriginalFilename());
            try (InputStream data = Files.newInputStream(staged)) {
                String fileName = "cover_" + itemId + getExtension(file.getOriginalFilename());
                coverFileId = derivedAssetStorageService.store(
                        ownerUserId, "READER_ITEM", itemId, "COVER", fileName,
                        mimeType, data);
            }
        } catch (IOException ex) {
            throw new BusinessException(ErrorCode.FILE_UPLOAD_FAILED, "封面文件读取失败");
        } finally {
            tempStagingPort.deleteQuietly(staged);
        }
        applyUploadedCover(ownerUserId, itemId, coverFileId, previousCoverFileId);
        log.info("上传封面: userId={}, itemId={}", ownerUserId, itemId);
    }

    /**
     * 短事务：把已上传的封面节点写回条目，并记录同步事件。
     *
     * <p>落库失败时条目仍指向旧封面；新节点已经登记在 {@code file_nodes}，
     * 没有业务行引用它，由派生资产对账按年龄回收。</p>
     */
    private void applyUploadedCover(UUID ownerUserId, UUID itemId, UUID coverFileId, UUID previousCoverFileId) {
        transactionTemplate.executeWithoutResult(status -> {
            ReaderItem item = requireOwnedItem(ownerUserId, itemId);
            item.setCoverFileId(coverFileId);
            ReaderMetadataService.clearCoverImageUrl(item);
            itemRepository.save(item);
            recordItemEvent(ownerUserId, item, SyncAction.UPDATED);
            registerCoverCleanupAfterCommit(ownerUserId, previousCoverFileId, coverFileId);
        });
    }

    /**
     * 从已有的文件节点设置封面。
     *
     * <p>事务外校验权限并将源文件复制为条目所有者名下的 DERIVED 派生节点，避免把他人共享/定向分享
     * 文件节点直接挂在个人书架上导致绕过 CAN_DOWNLOAD 或分享撤销后永久 IDOR。</p>
     *
     * @param ownerUserId 所有者用户 ID
     * @param itemId      条目 ID
     * @param fileNodeId  文件节点 ID
     */
    @Transactional(propagation = Propagation.NOT_SUPPORTED)
    public void setCoverFromFile(UUID ownerUserId, UUID itemId, UUID fileNodeId) {
        CoverFileSelection selection = transactionTemplate.execute(status -> {
            ReaderItem item = requireOwnedItem(ownerUserId, itemId);
            FileDescriptor coverFile = fileLifecycleGuard.requireReadable(ownerUserId, fileNodeId);
            // 与 prepareCoverDownload 同一份白名单：SVG 在这里放行会变成"设封面成功但封面永远 400"，
            // 因为内联直出只接受位图，避免给同源可执行类型开一条通道。
            String coverMimeType = coverFile.mimeType();
            String normalizedType = coverMimeType == null
                    ? ""
                    : coverMimeType.toLowerCase(Locale.ROOT);
            if (!normalizedType.startsWith("image/") || normalizedType.contains("svg")) {
                throw new BusinessException(ErrorCode.PARAM_ERROR, "封面仅支持位图类图片");
            }
            if (coverFile.sizeBytes() <= 0 || coverFile.sizeBytes() > processingLimits.getMaxReaderCoverBytes()) {
                throw new BusinessException(ErrorCode.FILE_SIZE_EXCEEDED, "封面文件大小超出限制");
            }
            if (!ownerUserId.equals(coverFile.ownerUserId())
                    && coverFile.spaceType() == SpaceType.SHARED
                    && !sharedSpaceAccessQuery.canDownload(ownerUserId)) {
                throw new BusinessException(ErrorCode.FORBIDDEN, "您没有共享空间文件下载权限");
            }
            return new CoverFileSelection(
                    coverFile.ownerUserId(),
                    coverFile.name(),
                    normalizedType,
                    unreferencedCoverFileId(item)
            );
        });
        if (selection == null) {
            return;
        }
        String suffix = getExtension(selection.fileName());
        if (suffix.isBlank()) {
            suffix = ".jpg";
        }
        String derivedName = "cover_" + UUID.randomUUID().toString().substring(0, 8) + "_" + itemId + suffix;
        UUID derivedCoverId;
        try (FileContentStream stream = fileContentAccessService.openAuthorizedMediaStream(
                fileNodeId,
                MediaContentPurpose.MEDIA_ASSET,
                selection.sourceOwnerUserId()
        )) {
            derivedCoverId = derivedAssetStorageService.store(
                    ownerUserId,
                    "READER_ITEM",
                    itemId,
                    "COVER",
                    derivedName,
                    selection.mimeType(),
                    stream.inputStream()
            );
        } catch (IOException ex) {
            throw new BusinessException(ErrorCode.FILE_UPLOAD_FAILED, "封面文件读取失败");
        }
        applyUploadedCover(ownerUserId, itemId, derivedCoverId, selection.previousCoverFileId());
        log.info("从文件节点派生设置封面: userId={}, itemId={}, sourceFileNodeId={}, derivedCoverId={}",
                ownerUserId, itemId, fileNodeId, derivedCoverId);
    }

    private record CoverFileSelection(
            UUID sourceOwnerUserId,
            String fileName,
            String mimeType,
            UUID previousCoverFileId
    ) {
    }

    /**
     * 校验封面访问权限并准备流式下载描述。
     *
     * @param ownerUserId 所有者用户 ID
     * @param itemId 条目 ID
     * @return 封面流式下载描述
     */
    public DownloadDescriptor prepareCoverDownload(UUID ownerUserId, UUID itemId) {
        ReaderItem item = requireItem(ownerUserId, itemId);
        if (item.getCoverFileId() == null) {
            throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "条目无封面");
        }
        FileDescriptor fileNode = fileMetadataQueryService.findById(item.getCoverFileId())
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "封面文件不存在"));
        if (fileNode.deleted() || !"FILE".equals(fileNode.nodeType())) {
            throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "封面文件不存在");
        }
        // 兼容历史未派生化的跨所有者封面引用：非条目所有者名下的非 DERIVED 文件必须实时复检访问与下载权限，
        // 防止分享撤销或移回个人空间后仍借书架封面接口越权下载原图。
        if (!fileNode.ownerUserId().equals(item.getOwnerUserId())
                && !"DERIVED".equalsIgnoreCase(fileNode.sourceType())) {
            fileLifecycleGuard.requireReadable(ownerUserId, fileNode.id());
            if (fileNode.spaceType() == SpaceType.SHARED
                    && !ownerUserId.equals(fileNode.ownerUserId())
                    && !sharedSpaceAccessQuery.canDownload(ownerUserId)) {
                throw new BusinessException(ErrorCode.FORBIDDEN, "您没有共享空间文件下载权限");
            }
        }
        if (fileNode.sizeBytes() > processingLimits.getMaxReaderCoverBytes()) {
            throw new BusinessException(ErrorCode.FILE_SIZE_EXCEEDED, "封面文件超过读取限制");
        }
        String contentType = fileNode.mimeType();
        if (contentType == null || contentType.isBlank()) {
            contentType = "image/jpeg";
        }
        // 封面以内联方式直出：仅放行位图类图片，svg 等浏览器可执行类型拒绝，
        // 阻断把上传文件设为封面获得同源 inline image/svg+xml 的通道
        String normalizedType = contentType.toLowerCase(Locale.ROOT);
        if (!normalizedType.startsWith("image/") || normalizedType.contains("svg")) {
            throw new BusinessException(ErrorCode.FILE_PATH_INVALID, "封面仅支持位图类图片");
        }
        // 授权已由 requireItem 校验完毕；共享书库封面的文件节点归属上传者，
        // DownloadDescriptor 必须携带 fileNode.ownerUserId()，否则非上传者成员读取封面 403。
        return new DownloadDescriptor(
                fileNode.ownerUserId(),
                fileNode.id(),
                fileNode.name(),
                fileNode.sizeBytes(),
                fileMetadataQueryService.findContentSha256(fileNode.id()).orElse(null),
                contentType,
                true
        );
    }

    /**
     * 查找条目并校验访问权限（个人拥有 或 共享空间文件）。
     */
    public ReaderItem requireItem(UUID ownerUserId, UUID itemId) {
        ReaderItem item = itemRepository.findById(itemId)
                .orElseThrow(() -> new BusinessException(ErrorCode.BOOK_NOT_FOUND, "阅读条目不存在"));
        if (item.getFileNodeId() == null) {
            throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "阅读条目未关联源文件");
        }
        fileLifecycleGuard.requireReadable(ownerUserId, item.getFileNodeId());
        return item;
    }

    /**
     * 查找当前用户拥有且源文件仍可修改的阅读条目。
     *
     * @param ownerUserId 所有者用户 ID
     * @param itemId 条目 ID
     * @return 阅读条目
     */
    public ReaderItem requireOwnedItem(UUID ownerUserId, UUID itemId) {
        ReaderItem item = itemRepository.findById(itemId)
                .orElseThrow(() -> new BusinessException(ErrorCode.BOOK_NOT_FOUND, "阅读条目不存在"));
        if (!ownerUserId.equals(item.getOwnerUserId())) {
            // 他人条目按不存在处理，避免通过 403/404 差异枚举私有资源 UUID。
            throw new BusinessException(ErrorCode.BOOK_NOT_FOUND, "阅读条目不存在");
        }
        if (item.getFileNodeId() == null) {
            throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "阅读条目未关联源文件");
        }
        fileLifecycleGuard.requireOwnedWritable(ownerUserId, item.getFileNodeId());
        return item;
    }

    /**
     * 批量查询用户已加入书架的条目 ID（1 次查询替代逐条判断）。
     *
     * @param ownerUserId 所属用户 ID
     * @param itemIds 待判定条目 ID
     * @return 已在书架上的条目 ID 集合
     */
    @Transactional(readOnly = true)
    public Set<UUID> bookshelfItemIds(UUID ownerUserId, Collection<UUID> itemIds) {
        if (itemIds.isEmpty()) {
            return Set.of();
        }
        return bookshelfRepository.findByOwnerUserIdAndReaderItemIdIn(ownerUserId, itemIds)
                .stream()
                .map(ReaderBookshelf::getReaderItemId)
                .collect(Collectors.toSet());
    }

    /**
     * 实体转 DTO（无预加载数据，进度为空）。
     */
    public ReaderItemDto toDto(ReaderItem item, boolean addedToBookshelf) {
        return toDto(item, addedToBookshelf, null, null);
    }

    /**
     * 实体转 DTO（使用预加载的空间类型映射，避免逐条查询文件节点）。
     *
     * @param item          阅读条目
     * @param addedToBookshelf 是否已加入书架
     * @param spaceTypeMap  文件节点 ID → 空间类型值 的预加载映射
     * @return 条目 DTO
     */
    public ReaderItemDto toDto(ReaderItem item, boolean addedToBookshelf, Map<UUID, String> spaceTypeMap) {
        return toDto(item, addedToBookshelf, spaceTypeMap, null);
    }

    /**
     * 实体转 DTO（使用预加载的空间类型映射与进度映射，避免逐条查询）。
     *
     * @param item          阅读条目
     * @param addedToBookshelf 是否已加入书架
     * @param spaceTypeMap  文件节点 ID → 空间类型值 的预加载映射
     * @param progressMap   阅读条目 ID → 进度 的预加载映射，可为 null
     * @return 条目 DTO
     */
    public ReaderItemDto toDto(
            ReaderItem item,
            boolean addedToBookshelf,
            Map<UUID, String> spaceTypeMap,
            Map<UUID, ? extends ReaderProgress> progressMap
    ) {
        return toDto(item, addedToBookshelf, spaceTypeMap, progressMap, null);
    }

    /**
     * 实体转 DTO（使用预加载的空间类型、进度与书单归属映射，避免逐条查询）。
     */
    public ReaderItemDto toDto(
            ReaderItem item,
            boolean addedToBookshelf,
            Map<UUID, String> spaceTypeMap,
            Map<UUID, ? extends ReaderProgress> progressMap,
            Map<UUID, List<UUID>> collectionIdsMap
    ) {
        // 原始封面仍走鉴权封面端点；用户覆盖 URL 作为元数据随条目同步给各客户端。
        String coverUrl = ReaderMetadataService.visibleCoverUrl(item);
        if (coverUrl != null && coverUrl.startsWith("/api/v1/reader/items/") && item.getCoverFileId() != null) {
            coverUrl = coverUrl + (coverUrl.contains("?") ? "&v=" : "?v=") + item.getCoverFileId();
        }

        // 从预加载映射获取空间类型，默认 PERSONAL
        String spaceType = "PERSONAL";
        if (item.getFileNodeId() != null && spaceTypeMap != null && spaceTypeMap.containsKey(item.getFileNodeId())) {
            spaceType = spaceTypeMap.get(item.getFileNodeId());
        } else if (item.getFileNodeId() != null) {
            spaceType = fileMetadataQueryService.findById(item.getFileNodeId())
                    .map(file -> file.spaceType().getValue())
                    .orElse("PERSONAL");
        }
        ReaderProgress progress = progressMap != null ? progressMap.get(item.getId()) : null;
        Double progressPercent = progress != null && progress.getProgressPercent() != null
                ? progress.getProgressPercent().doubleValue()
                : null;
        String readingStatus = ReaderReadingStatus.effectiveStatus(progress);
        boolean statusManual = progress != null && progress.isStatusManual();
        Instant completedAt = progress != null ? progress.getCompletedAt() : null;
        Instant lastReadAt = progress != null && !ReaderReadingStatus.UNREAD.equals(readingStatus)
                ? progress.getUpdatedAt()
                : null;
        List<UUID> collectionIds = collectionIdsMap != null
                ? collectionIdsMap.getOrDefault(item.getId(), List.of())
                : List.of();

        return new ReaderItemDto(
                item.getId(),
                item.getFileNodeId(),
                item.getItemType(),
                item.getContentKind(),
                item.getTitle(),
                item.getAuthorName(),
                coverUrl,
                item.getDescription(),
                item.getPublisher(),
                item.getLanguage(),
                item.getRating(),
                item.getReleaseDate(),
                extractGenres(item),
                extractExternalString(item, SERIAL_STATUS_KEY),
                extractExternalString(item, ISBN_KEY),
                item.getCreatedAt(),
                item.getUpdatedAt(),
                addedToBookshelf,
                progressPercent,
                spaceType,
                item.getManifestVersion(),
                item.getImportStatus(),
                item.getParseErrorCode(),
                item.getParseErrorMessage(),
                ReaderMetadataService.readerType(item),
                ReaderMetadataService.seriesName(item),
                ReaderMetadataService.volumeNumber(item),
                ReaderMetadataService.coverImageUrl(item),
                ReaderMetadataService.hasManualOverride(item),
                item.getMetadataStatus(),
                item.getMetadataSource(),
                readingStatus,
                statusManual,
                completedAt,
                lastReadAt,
                collectionIds
        );
    }

    /**
     * 创建阅读源文件临时下载票据。
     *
     * @param requester 当前请求主体
     * @param itemId 阅读条目标识
     * @return 临时下载票据
     */
    public ReaderFileTicketDto createFileTicket(RequestPrincipal requester, UUID itemId) {
        DownloadDescriptor descriptor = prepareDownload(requester, itemId);
        FileDownloadUrlDto download = fileQueryService.createReadableDownloadUrl(
                requester,
                descriptor.fileNodeId()
        );
        return new ReaderFileTicketDto(
                itemId,
                descriptor.fileName(),
                download.downloadUrl(),
                descriptor.sizeBytes(),
                descriptor.sha256(),
                download.expiresAt()
        );
    }

    /**
     * 校验阅读条目访问权限并准备流式下载描述。
     *
     * @param requester 当前请求主体
     * @param itemId 阅读条目标识
     * @return 流式下载描述
     */
    public DownloadDescriptor prepareDownload(RequestPrincipal requester, UUID itemId) {
        UUID requesterUserId = requester.userId();
        ReaderItem item = requireItem(requesterUserId, itemId);
        if (item.getFileNodeId() == null) {
            throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "条目未关联文件");
        }
        FileDescriptor fileNode = fileLifecycleGuard.requireDownloadable(requester, item.getFileNodeId());
        // 使用条目标题和文件扩展名构建下载文件名
        String downloadFileName = buildDownloadFileName(item.getTitle(), fileNode.name());
        return new DownloadDescriptor(
                requesterUserId,
                fileNode.id(),
                downloadFileName,
                fileNode.sizeBytes(),
                fileMetadataQueryService.findContentSha256(fileNode.id()).orElse(null),
                fileNode.mimeType(),
                false
        );
    }

    /**
     * 将阅读源文件传输到响应输出流。
     *
     * <p>类级只读事务在这里必须挂起：整个传输由这条连接完成，事务会把数据库连接
     * 一直占到大文件读完为止，而这里只需要几条已定位好的元数据。</p>
     *
     * @param descriptor 下载描述
     * @param outputStream 响应输出流
     * @throws IOException 对象读取或客户端连接写入失败
     */
    @Transactional(propagation = Propagation.NOT_SUPPORTED)
    public void streamFile(DownloadDescriptor descriptor, OutputStream outputStream) throws IOException {
        try (FileContentStream content = descriptor.mediaAsset()
                ? fileContentAccessService.openAuthorizedMediaStream(
                        descriptor.fileNodeId(),
                        MediaContentPurpose.MEDIA_ASSET,
                        descriptor.requesterUserId())
                : fileQueryService.openReadableFileContent(
                        descriptor.requesterUserId(),
                        descriptor.fileNodeId())) {
            content.inputStream().transferTo(outputStream);
        }
    }

    /**
     * 阅读源文件流式下载描述。
     *
     * @param requesterUserId 请求用户 ID
     * @param fileNodeId 文件节点 ID
     * @param fileName 下载文件名
     * @param sizeBytes 文件大小
     * @param sha256 文件摘要
     * @param contentType 内容类型
     * @param mediaAsset 是否作为已授权媒体资产读取
     * @author OmniNest
     */
    public record DownloadDescriptor(
            UUID requesterUserId,
            UUID fileNodeId,
            String fileName,
            long sizeBytes,
            String sha256,
            String contentType,
            boolean mediaAsset
    ) {
    }

    /**
     * 根据条目标题和原始文件名构建下载文件名。
     * 优先使用条目标题，保留原始文件扩展名。
     */
    private String buildDownloadFileName(String title, String originalFileName) {
        String extension = getExtension(originalFileName);
        if (title != null && !title.isBlank()) {
            return title + extension;
        }
        return originalFileName != null ? originalFileName : "download" + extension;
    }

    /**
     * 从文件名提取扩展名（含点号）。
     */
    private String getExtension(String fileName) {
        if (fileName == null || !fileName.contains(".")) {
            return "";
        }
        return fileName.substring(fileName.lastIndexOf('.'));
    }

    /**
     * 阅读列表与统计的共享空间可见范围。
     *
     * <p>共享空间总开关关闭或角色缺少 CAN_BROWSE 时返回 {@code null}，仓储按“只查个人空间”
     * 处理。列表、仪表盘与统计必须共用这一判据，否则会出现列表可见、点开 403 的割裂。</p>
     *
     * @param ownerUserId 当前用户 ID
     * @return 可浏览时返回 SHARED，否则返回 null
     */
    SpaceType sharedVisibility(UUID ownerUserId) {
        return sharedSpaceAccessQuery.canBrowse(ownerUserId) ? SpaceType.SHARED : null;
    }

    private void recordItemEvent(UUID ownerUserId, ReaderItem item, SyncAction action) {
        syncEventService.record(
                ownerUserId,
                SyncScope.READER,
                "READER_ITEM",
                item.getId().toString(),
                action,
                item.getVersion(),
                Map.of()
        );
    }
}
