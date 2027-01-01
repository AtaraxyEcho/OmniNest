package com.omninest.modules.reader.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.messaging.QueueNames;
import com.omninest.common.sync.SyncScope;
import com.omninest.modules.file.dto.FileDescriptor;
import com.omninest.modules.file.service.FileMetadataQueryService;
import com.omninest.modules.media.service.MediaSyncEventService;
import com.omninest.modules.reader.domain.ReaderCatalogNode;
import com.omninest.modules.reader.domain.ReaderItem;
import com.omninest.modules.reader.domain.ReaderItemSource;
import com.omninest.modules.reader.domain.ReaderPage;
import com.omninest.modules.reader.domain.ReaderPageAsset;
import com.omninest.modules.reader.domain.ReaderSourceStatus;
import com.omninest.modules.reader.event.ComicParseTaskEvent;
import com.omninest.modules.reader.repository.ReaderCatalogNodeRepository;
import com.omninest.modules.reader.repository.ReaderItemRepository;
import com.omninest.modules.reader.repository.ReaderItemSourceRepository;
import com.omninest.modules.reader.repository.ReaderPageRepository;
import com.omninest.modules.reader.service.ComicPageAssetService.PageDownloadDescriptor;
import com.omninest.modules.reader.service.ReaderComicManifestDtos.ComicCatalogDto;
import com.omninest.modules.reader.service.ReaderComicManifestDtos.ComicManifestDto;
import com.omninest.modules.reader.service.ReaderComicManifestDtos.ComicPageDto;
import com.omninest.modules.reader.service.ReaderComicManifestDtos.ComicParseTaskDto;
import com.omninest.modules.reader.service.ReaderComicManifestDtos.ComicSourceDto;
import com.omninest.modules.reader.service.ReaderComicArchiveParser.ImageEntry;
import com.omninest.modules.reader.service.ReaderEpubArchiveStager.StagedArchive;
import com.omninest.modules.reader.service.model.ComicManifestDraft;
import com.omninest.modules.reader.service.model.ComicManifestDraft.ComicCatalogDraftNode;
import com.omninest.modules.reader.service.model.ComicManifestDraft.ComicPageDraft;
import com.omninest.modules.reader.service.model.ReaderCoverDraft;
import com.omninest.modules.reader.service.model.ReaderExtractedMetadata;
import com.omninest.modules.task.domain.TaskRecord;
import com.omninest.modules.task.domain.TaskStatus;
import com.omninest.modules.task.service.TaskDispatchService;
import com.omninest.modules.task.service.TaskRecordService;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.nio.ByteBuffer;
import java.nio.charset.CharacterCodingException;
import java.nio.charset.Charset;
import java.nio.charset.CodingErrorAction;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Enumeration;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.zip.ZipEntry;
import java.util.zip.ZipException;
import java.util.zip.ZipFile;
import java.util.zip.ZipInputStream;
import java.util.function.IntConsumer;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/**
 * 漫画清单生成服务：解析 CBZ/CB7/ZIP/EPUB 文件，生成来源、目录树、页面记录。
 *
 * @author OmniNest
 */
@Slf4j
@Service
public class ReaderComicManifestService {

    private final ReaderItemRepository itemRepository;
    private final ReaderItemSourceRepository sourceRepository;
    private final ReaderCatalogNodeRepository catalogRepository;
    private final ReaderPageRepository pageRepository;
    private final FileMetadataQueryService fileMetadataQueryService;
    private final ReaderComicArchiveParser archiveParser;
    private final ComicManifestBuilder manifestBuilder;
    private final ComicPageAssetService pageAssetService;
    private final ReaderArchiveSafetyPolicy archiveSafetyPolicy;
    private final ReaderEpubArchiveStager epubArchiveStager;
    private final TaskDispatchService taskDispatchService;
    private final TaskRecordService taskRecordService;
    private final MediaSyncEventService syncEventService;
    private final ReaderCoverExtractionService coverExtractionService;
    private final TransactionTemplate transactionTemplate;
    private final ReaderCb7ArchiveSupport cb7ArchiveSupport;

    @Autowired
    public ReaderComicManifestService(
            ReaderItemRepository itemRepository,
            ReaderItemSourceRepository sourceRepository,
            ReaderCatalogNodeRepository catalogRepository,
            ReaderPageRepository pageRepository,
            FileMetadataQueryService fileMetadataQueryService,
            ReaderComicArchiveParser archiveParser,
            ComicManifestBuilder manifestBuilder,
            ComicPageAssetService pageAssetService,
            ReaderArchiveSafetyPolicy archiveSafetyPolicy,
            ReaderEpubArchiveStager epubArchiveStager,
            TaskDispatchService taskDispatchService,
            TaskRecordService taskRecordService,
            MediaSyncEventService syncEventService,
            ReaderCoverExtractionService coverExtractionService,
            TransactionTemplate transactionTemplate,
            ReaderCb7ArchiveSupport cb7ArchiveSupport
    ) {
        this.itemRepository = itemRepository;
        this.sourceRepository = sourceRepository;
        this.catalogRepository = catalogRepository;
        this.pageRepository = pageRepository;
        this.fileMetadataQueryService = fileMetadataQueryService;
        this.archiveParser = archiveParser;
        this.manifestBuilder = manifestBuilder;
        this.pageAssetService = pageAssetService;
        this.archiveSafetyPolicy = archiveSafetyPolicy;
        this.epubArchiveStager = epubArchiveStager;
        this.taskDispatchService = taskDispatchService;
        this.taskRecordService = taskRecordService;
        this.syncEventService = syncEventService;
        this.coverExtractionService = coverExtractionService;
        this.transactionTemplate = transactionTemplate;
        this.cb7ArchiveSupport = cb7ArchiveSupport;
    }

    /** 兼容既有单测的 15 参构造。 */
    public ReaderComicManifestService(
            ReaderItemRepository itemRepository,
            ReaderItemSourceRepository sourceRepository,
            ReaderCatalogNodeRepository catalogRepository,
            ReaderPageRepository pageRepository,
            FileMetadataQueryService fileMetadataQueryService,
            ReaderComicArchiveParser archiveParser,
            ComicManifestBuilder manifestBuilder,
            ComicPageAssetService pageAssetService,
            ReaderArchiveSafetyPolicy archiveSafetyPolicy,
            ReaderEpubArchiveStager epubArchiveStager,
            TaskDispatchService taskDispatchService,
            TaskRecordService taskRecordService,
            MediaSyncEventService syncEventService,
            ReaderCoverExtractionService coverExtractionService,
            TransactionTemplate transactionTemplate
    ) {
        this(itemRepository, sourceRepository, catalogRepository, pageRepository, fileMetadataQueryService,
                archiveParser, manifestBuilder, pageAssetService, archiveSafetyPolicy, epubArchiveStager,
                taskDispatchService, taskRecordService, syncEventService, coverExtractionService,
                transactionTemplate, null);
    }

    /**
     * 为已导入的漫画条目生成清单。
     * 支持增量合并：同一 fileNodeId 幂等返回，不同 fileNodeId 合并来源和页面。
     * 从所有来源的目录结构重建层次化目录树。
     *
     * @param item 漫画条目（itemType 为 CBZ 或 ZIP）
     * @return 生成的来源记录
     */
    @Transactional(rollbackFor = Exception.class)
    public ReaderItemSource generateManifest(ReaderItem item) {
        if (item.getFileNodeId() == null) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "条目无关联文件");
        }
        return addSource(item.getId(), item.getFileNodeId(), item.getContentHash(), item.getItemType());
    }

    /**
     * 确保漫画来源解析任务已入队。
     *
     * <p>该方法用于兼容旧的生成清单接口。请求线程只创建或唤醒来源记录，
     * 实际解析由 Worker 异步执行，避免阅读页或详情页同步解析大文件。
     *
     * @param item 漫画条目
     */
    @Transactional(rollbackFor = Exception.class)
    public void enqueueManifestParse(ReaderItem item) {
        if (item.getFileNodeId() == null) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "条目无关联文件");
        }

        ReaderItem lockedItem = itemRepository.findByIdForUpdate(item.getId())
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "条目不存在"));
        ReaderItemSource source = findOrCreatePendingSource(lockedItem);
        if (source.getStatus() == ReaderSourceStatus.READY) {
            refreshItemImportStatus(lockedItem.getId());
            return;
        }

        boolean sourceChanged = source.getStatus() != ReaderSourceStatus.PENDING
                || source.getErrorCode() != null
                || source.getErrorMessage() != null;
        source.setStatus(ReaderSourceStatus.PENDING);
        source.setErrorCode(null);
        source.setErrorMessage(null);
        if (sourceChanged) {
            sourceRepository.save(source);
        }

        lockedItem.setImportStatus("PARSING");
        itemRepository.save(lockedItem);

        enqueueParseTask(lockedItem, source, false);
    }

    /**
     * 重新解析漫画条目的所有来源。
     *
     * <p>重新解析只重建派生清单和页面数据，不创建新的阅读条目。
     * 已处于等待或解析中的来源保持当前任务，避免重复投递。
     *
     * @param itemId 漫画条目 ID
     */
    @Transactional(rollbackFor = Exception.class)
    public void enqueueManifestReparse(UUID itemId) {
        ReaderItem item = itemRepository.findByIdForUpdate(itemId)
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "条目不存在"));
        if (!"COMIC".equalsIgnoreCase(item.getContentKind())) {
            return;
        }

        List<ReaderItemSource> sources = sourceRepository.findByReaderItemId(itemId);
        boolean createdPrimarySource = false;
        if (sources.isEmpty()) {
            if (item.getFileNodeId() == null) {
                throw new BusinessException(ErrorCode.PARAM_ERROR, "条目无关联文件");
            }
            sources = List.of(findOrCreatePendingSource(item));
            createdPrimarySource = true;
        }

        boolean hasQueuedSource = false;
        for (ReaderItemSource source : sources) {
            if (!createdPrimarySource
                    && (source.getStatus() == ReaderSourceStatus.PENDING
                    || source.getStatus() == ReaderSourceStatus.PARSING)) {
                hasQueuedSource = true;
                continue;
            }
            source.setStatus(ReaderSourceStatus.PENDING);
            source.setErrorCode(null);
            source.setErrorMessage(null);
            // 重排目录用的就是这几列，重解析时一并按当前规则回正，脏值才不会在
            // SOURCE_ORDER 里继续把来源排到错误的季节点下。
            applySourceSortMetadata(source, source.getSourceName());
            sourceRepository.save(source);
            enqueueParseTask(item, source, false);
            hasQueuedSource = true;
        }

        if (hasQueuedSource) {
            item.setImportStatus("PARSING");
            item.setParseErrorCode(null);
            item.setParseErrorMessage(null);
            itemRepository.save(item);
        }
    }

    /**
     * 为漫画作品添加新的来源文件并发布异步解析任务。
     *
     * <p>请求线程只创建来源记录和任务事件。页面解析、目录重建、派生图片写入
     * 统一由 Worker 调用 {@link #parseExistingSource(UUID, UUID)} 完成。
     *
     * @param itemId      漫画作品 ID
     * @param fileNodeId  新来源文件的 FileNode ID
     * @param contentHash 文件内容哈希
     * @param fileFormat  文件格式（CBZ/ZIP/EPUB）
     * @return 创建或已有的来源记录
     */
    @Transactional(rollbackFor = Exception.class)
    public ReaderItemSource addSource(UUID itemId, UUID fileNodeId, String contentHash, String fileFormat) {
        ReaderItem item = itemRepository.findByIdForUpdate(itemId)
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "条目不存在"));
        ReaderItemSource existing = sourceRepository.findByReaderItemIdAndFileNodeId(itemId, fileNodeId)
                .orElse(null);
        if (existing != null) {
            if (existing.getStatus() == ReaderSourceStatus.READY
                    || existing.getStatus() == ReaderSourceStatus.PARSING
                    || existing.getStatus() == ReaderSourceStatus.PENDING) {
                log.info("来源已存在，跳过重复入队: itemId={}, fileNodeId={}", itemId, fileNodeId);
                return existing;
            }
            existing.setStatus(ReaderSourceStatus.PENDING);
            existing.setErrorCode(null);
            existing.setErrorMessage(null);
            sourceRepository.save(existing);
            item.setImportStatus("PARSING");
            itemRepository.save(item);
            enqueueParseTask(item, existing, false);
            return existing;
        }

        FileDescriptor fileNode = fileMetadataQueryService.findById(fileNodeId)
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "文件不存在"));

        ReaderItemSource source = new ReaderItemSource();
        source.setReaderItemId(itemId);
        source.setFileNodeId(fileNodeId);
        source.setContentHash(contentHash);
        source.setFileFormat(fileFormat);
        source.setSourceName(fileNode.name());
        applySourceSortMetadata(source, fileNode.name());
        source.setStatus(ReaderSourceStatus.PENDING);
        sourceRepository.save(source);

        item.setImportStatus("PARSING");
        itemRepository.save(item);
        enqueueParseTask(item, source, false);

        log.info("漫画来源已入队解析: itemId={}, sourceId={}, fileNodeId={}, fileFormat={}",
                itemId, source.getId(), fileNodeId, fileFormat);
        return source;
    }

    /**
     * 统一重建漫画清单：排序来源、重排页面、重建目录、递增版本。
     * 委托给 ComicManifestBuilder 执行。
     *
     * @param itemId 漫画作品 ID
     */
    @Transactional(rollbackFor = Exception.class)
    public void rebuildComicManifest(UUID itemId) {
        manifestBuilder.rebuildComicManifest(itemId);
    }

    /**
     * 使用解析器目录草稿重建漫画清单。
     *
     * @param itemId 漫画作品 ID
     * @param catalogDrafts 目录草稿
     */
    @Transactional(rollbackFor = Exception.class)
    public void rebuildComicManifest(UUID itemId, List<ComicCatalogDraftNode> catalogDrafts) {
        manifestBuilder.rebuildComicManifest(itemId, catalogDrafts);
    }

    /**
     * 解析已经存在的来源记录。
     *
     * <p>异步导入和异步重试都通过该方法执行，保证 sourceId 稳定，不重复创建来源。
     * 本方法不得开启外层事务：归档下载与解包写盘的耗时阶段必须落在事务之外，
     * 事务边界由三参重载内部的短事务控制。
     *
     * @param itemId   漫画作品 ID
     * @param sourceId 来源 ID
     */
    public void parseExistingSource(UUID itemId, UUID sourceId) {
        parseExistingSource(itemId, sourceId, ignored -> {
        });
    }

    /**
     * 解析已经存在的来源记录，并按阶段回报任务进度。
     *
     * @param itemId 漫画作品 ID
     * @param sourceId 来源 ID
     * @param progressReporter 任务进度回调
     */
    public void parseExistingSource(UUID itemId, UUID sourceId, IntConsumer progressReporter) {
        progressReporter.accept(20);
        // 整包下载、解压解析与进度上报（REQUIRES_NEW）必须全部落在主事务之外，
        // 避免长事务占住连接池并因内嵌 REQUIRES_NEW 在高并发下触发 HikariCP 自死锁。
        ReaderItemSource source = transactionTemplate.execute(status -> markParsing(itemId, sourceId));
        if (source == null) {
            return;
        }
        FileDescriptor fileNode = loadFileNode(source.getFileNodeId());
        try (StagedArchive staged = epubArchiveStager.stage(fileNode)) {
            progressReporter.accept(30);
            if ("EPUB".equals(source.getFileFormat())) {
                EpubPreparedParse prepared = extractEpubSource(itemId, sourceId, progressReporter, staged);
                progressReporter.accept(90);
                transactionTemplate.executeWithoutResult(status ->
                        persistEpubSource(itemId, sourceId, prepared));
                progressReporter.accept(95);
            } else if ("CB7".equalsIgnoreCase(source.getFileFormat())
                    || (cb7ArchiveSupport != null && ReaderCb7ArchiveSupport.isSevenZipFile(staged.path()))) {
                ZipPreparedParse prepared = extractCb7Source(
                        itemId, sourceId, progressReporter, staged, fileNode.sizeBytes());
                if (prepared.pages().isEmpty()) {
                    transactionTemplate.executeWithoutResult(status ->
                            persistEmptyZipSource(itemId, sourceId));
                    return;
                }
                progressReporter.accept(90);
                transactionTemplate.executeWithoutResult(status ->
                        persistZipSource(itemId, sourceId, prepared));
                progressReporter.accept(95);
            } else {
                ZipPreparedParse prepared = extractZipSource(
                        itemId, sourceId, progressReporter, staged, fileNode.sizeBytes());
                if (prepared.pages().isEmpty()) {
                    transactionTemplate.executeWithoutResult(status ->
                            persistEmptyZipSource(itemId, sourceId));
                    return;
                }
                progressReporter.accept(90);
                transactionTemplate.executeWithoutResult(status ->
                        persistZipSource(itemId, sourceId, prepared));
                progressReporter.accept(95);
            }
        }
    }

    /**
     * 短事务：校验来源归属并标记解析中；已 READY 时只刷新条目状态并返回 null。
     */
    private ReaderItemSource markParsing(UUID itemId, UUID sourceId) {
        ReaderItemSource source = sourceRepository.findById(sourceId)
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "来源不存在"));
        if (!source.getReaderItemId().equals(itemId)) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "来源不属于该作品");
        }
        if (source.getStatus() == ReaderSourceStatus.READY) {
            refreshItemImportStatus(itemId);
            return null;
        }
        source.setStatus(ReaderSourceStatus.PARSING);
        source.setErrorCode(null);
        source.setErrorMessage(null);
        sourceRepository.save(source);
        refreshItemImportStatus(itemId);
        return source;
    }

    /**
     * 短事务：将事务外提取完成的 EPUB 清单草稿与来源状态落库。
     */
    private void persistEpubSource(UUID itemId, UUID sourceId, EpubPreparedParse prepared) {
        ReaderItemSource source = sourceRepository.findById(sourceId)
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "来源不存在"));
        List<ReaderPageAsset> previousPageAssets = pageAssetService.findPageAssets(source.getId());
        manifestBuilder.applyDraft(prepared.draft());
        applyExtractedComicMetadata(itemId, prepared.metadata());
        source.setReadingDirection(normalizeReadingDirection(prepared.readingDirection()));
        source.setStatus(ReaderSourceStatus.READY);
        source.setPageCount(prepared.pageCount());
        sourceRepository.save(source);
        rebuildComicManifest(itemId, prepared.catalogDrafts());
        refreshItemImportStatus(itemId);
        persistCoverAfterCommit(itemId, prepared.cover());
        cleanupPageAssetsAfterCommit(previousPageAssets);
    }

    /**
     * 短事务：将事务外提取完成的 ZIP/CBZ 页面与来源状态落库。
     */
    private void persistZipSource(UUID itemId, UUID sourceId, ZipPreparedParse prepared) {
        ReaderItemSource source = sourceRepository.findById(sourceId)
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "来源不存在"));
        List<ReaderPageAsset> previousPageAssets = pageAssetService.findPageAssets(source.getId());
        // 只有在新压缩包已经成功解析出页面后才替换旧页面，解析失败时保留旧清单。
        pageRepository.deleteBySourceId(source.getId());
        pageRepository.saveAll(prepared.pages());
        if (prepared.readingDirection() != null) {
            source.setReadingDirection(normalizeReadingDirection(prepared.readingDirection()));
        }
        applyExtractedComicMetadata(itemId, prepared.metadata());
        source.setPageCount(prepared.pages().size());
        source.setStatus(ReaderSourceStatus.READY);
        sourceRepository.save(source);
        rebuildComicManifest(itemId);
        refreshItemImportStatus(itemId);
        persistCoverAfterCommit(itemId, prepared.cover());
        cleanupPageAssetsAfterCommit(previousPageAssets);
    }

    /**
     * 短事务：当 ZIP/CBZ 压缩包内无可读图片时将来源标记为失败并刷新条目状态。
     */
    private void persistEmptyZipSource(UUID itemId, UUID sourceId) {
        ReaderItemSource source = sourceRepository.findById(sourceId)
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "来源不存在"));
        source.setPageCount(0);
        source.setStatus(ReaderSourceStatus.FAILED);
        source.setErrorCode("NO_IMAGE_ENTRY");
        source.setErrorMessage("未找到可阅读图片");
        sourceRepository.save(source);
        refreshItemImportStatus(itemId);
    }

    /**
     * 将未完成的漫画来源标记为失败，并刷新阅读条目聚合状态。
     *
     * @param itemId 阅读条目 ID
     * @param sourceId 漫画来源 ID
     * @param errorCode 稳定错误码
     * @param errorMessage 错误摘要
     */
    @Transactional(rollbackFor = Exception.class)
    public void markSourceFailed(
            UUID itemId,
            UUID sourceId,
            String errorCode,
            String errorMessage
    ) {
        ReaderItemSource source = sourceRepository.findById(sourceId).orElse(null);
        if (source != null && source.getStatus() != ReaderSourceStatus.READY) {
            source.setStatus(ReaderSourceStatus.FAILED);
            source.setErrorCode(errorCode);
            source.setErrorMessage(errorMessage);
            sourceRepository.save(source);
        }
        refreshItemImportStatus(itemId);
    }

    /**
     * 根据来源状态刷新条目的聚合导入状态。
     *
     * @param itemId 阅读条目 ID
     */
    @Transactional(rollbackFor = Exception.class)
    public void refreshItemImportStatus(UUID itemId) {
        ReaderItem item = itemRepository.findById(itemId).orElse(null);
        if (item == null) {
            return;
        }
        List<ReaderItemSource> sources = sourceRepository.findByReaderItemId(itemId);
        boolean hasParsing = false;
        boolean hasReady = false;
        boolean hasFailed = false;
        String firstErrorCode = null;
        String firstErrorMessage = null;

        for (ReaderItemSource source : sources) {
            switch (source.getStatus()) {
                case PENDING, PARSING -> hasParsing = true;
                case READY -> hasReady = true;
                case FAILED -> {
                    hasFailed = true;
                    if (firstErrorCode == null) {
                        firstErrorCode = source.getErrorCode();
                        firstErrorMessage = source.getErrorMessage();
                    }
                }
                default -> {
                }
            }
        }

        if (hasParsing) {
            item.setImportStatus("PARSING");
            item.setParseErrorCode(null);
            item.setParseErrorMessage(null);
        } else if (hasReady && hasFailed) {
            item.setImportStatus("PARTIAL_FAILED");
            item.setParseErrorCode(firstErrorCode);
            item.setParseErrorMessage(firstErrorMessage);
            item.setParsedAt(Instant.now());
        } else if (hasReady) {
            item.setImportStatus("READY");
            item.setParseErrorCode(null);
            item.setParseErrorMessage(null);
            item.setParsedAt(Instant.now());
        } else if (hasFailed) {
            item.setImportStatus("FAILED");
            item.setParseErrorCode(firstErrorCode);
            item.setParseErrorMessage(firstErrorMessage);
            item.setParsedAt(Instant.now());
        } else {
            item.setImportStatus("READY");
            item.setParseErrorCode(null);
            item.setParseErrorMessage(null);
        }
        itemRepository.save(item);
        syncEventService.invalidate(item.getOwnerUserId(), SyncScope.READER, "READER_LIBRARY", Map.of());
    }

    /**
     * 获取漫画清单（来源 + 目录 + 页面）。
     *
     * @param itemId 阅读条目 ID
     * @return 漫画清单 DTO
     */
    @Transactional(readOnly = true)
    public ComicManifestDto getManifest(UUID itemId) {
        return getManifest(null, itemId);
    }

    /**
     * 获取漫画清单及当前用户最近一次解析任务状态。
     *
     * @param ownerUserId 当前用户 ID，可为 null
     * @param itemId 阅读条目 ID
     * @return 漫画清单 DTO
     */
    @Transactional(readOnly = true)
    public ComicManifestDto getManifest(UUID ownerUserId, UUID itemId) {
        List<ReaderItemSource> sources = sourceRepository.findByReaderItemId(itemId);
        List<ReaderCatalogNode> catalog = catalogRepository.findByReaderItemIdOrderBySortIndex(itemId);
        List<ReaderPage> pages = pageRepository.findByReaderItemIdOrderByPageIndex(itemId);
        ReaderItem item = itemRepository.findById(itemId).orElse(null);
        int manifestVersion = item != null ? item.getManifestVersion() : 0;
        String importStatus = item != null ? item.getImportStatus() : "READY";
        // 解析任务记录恒挂条目所有者；共享成员按请求者自己的 id 查永远查不到进度与失败原因。
        UUID taskOwnerId = item != null && item.getOwnerUserId() != null
                ? item.getOwnerUserId()
                : ownerUserId;
        ComicParseTaskDto parseTask = taskOwnerId == null ? null : taskRecordService
                .findLatestTaskByPayload(taskOwnerId, "COMIC_PARSE", "itemId", itemId)
                .map(this::toParseTaskDto)
                .orElse(null);
        return new ComicManifestDto(
                itemId,
                importStatus,
                manifestVersion,
                resolveReadingDirection(sources),
                sources.stream().map(this::toSourceDto).toList(),
                catalog.stream().map(this::toCatalogDto).toList(),
                pages.stream().map(this::toPageDto).toList(),
                parseTask);
    }

    /**
     * 校验漫画页面访问权限并准备流式下载描述。
     *
     * @param ownerUserId 请求用户 ID
     * @param pageId 页面 ID
     * @return 页面流式下载描述
     */
    @Transactional(readOnly = true)
    public PageDownloadDescriptor preparePageImageDownload(UUID ownerUserId, UUID pageId) {
        return pageAssetService.preparePageImageDownload(ownerUserId, pageId);
    }

    /**
     * 将漫画页面图片传输到响应输出流。
     *
     * @param descriptor 页面流式下载描述
     * @param outputStream 响应输出流
     * @throws IOException 对象读取或客户端连接写入失败
     */
    public void streamPageImage(
            PageDownloadDescriptor descriptor,
            OutputStream outputStream
    ) throws IOException {
        pageAssetService.streamPageImage(descriptor, outputStream);
    }

    /**
     * 从文件名解析排序元数据，同时设置 sourceSortKey 和结构化排序字段。
     *
     * <p>解析规则：
     * <ul>
     *   <li>季号：S01、Season 1、第1季</li>
     *   <li>卷号：Vol.01、Volume 2、第2卷</li>
     *   <li>章节范围：Ch001-010、第001-010话、Chapter 1</li>
     *   <li>番外：Extra、番外、Special</li>
     * </ul>
     *
     * @param source   来源实体
     * @param fileName 文件名
     */
    public void applySourceSortMetadata(ReaderItemSource source, String fileName) {
        source.setSourceSortKey(parseSourceSortKey(fileName));
        // 先清空再赋值：这五个字段是按规则"命中才写"的，回正旧行时新判据认不出脏值
        // （"Class1" 曾被认成第 1 季）就不会覆盖它，脏季号会永久留在行上，而
        // SOURCE_ORDER 的第一档就是季号。
        source.setSeasonNo(null);
        source.setVolumeNo(null);
        source.setChapterStart(null);
        source.setChapterEnd(null);
        source.setExtraOrder(null);

        if (fileName == null) {
            return;
        }
        String name = ComicVolumeParser.stripExtension(fileName).toLowerCase(Locale.ROOT);

        // 季号：只认 ComicVolumeParser 的带边界判据，"Class1"/"Boss2" 里的 s+数字不算季
        Integer seasonNo = ComicVolumeParser.parseSeasonNo(fileName);
        if (seasonNo != null) {
            source.setSeasonNo(seasonNo);
        }

        // 卷/话/章等分卷信息：统一使用 ComicVolumeParser，兼容卷/册/目/話/繁简
        ComicVolumeParser.PartInfo part = ComicVolumeParser.parse(fileName);
        if (part.matched() && part.partNo() != null) {
            switch (part.partKind()) {
                case "VOL" -> {
                    source.setVolumeNo(part.partNo());
                    source.setChapterStart(null);
                    source.setChapterEnd(null);
                }
                case "SEASON_EP" -> {
                    source.setSeasonNo(part.partNo());
                    source.setChapterStart(part.rangeEnd());
                }
                case "SEASON" -> source.setSeasonNo(part.partNo());
                default -> {
                    source.setChapterStart(part.partNo());
                    source.setChapterEnd(part.rangeEnd());
                }
            }
        }

        // 番外：Extra、番外、Special（使用 extraOrder 区分多个番外）
        if (name.contains("extra") || name.contains("番外") || name.contains("special")) {
            Matcher extraNum = Pattern.compile("(?:extra|番外|special)\\s*(\\d+)").matcher(name);
            source.setExtraOrder(extraNum.find() ? Integer.parseInt(extraNum.group(1)) : 1);
        }
    }

    /**
     * 从文件名解析排序键。
     * 识别 Vol.01、Chapter 003、第001话、001-010、S01E02 等模式。
     * 返回可用于字典排序的字符串。
     *
     * @param fileName 文件名
     * @return 排序键
     */
    private String parseSourceSortKey(String fileName) {
        if (fileName == null) return "";
        String name = ComicVolumeParser.stripExtension(fileName).toLowerCase(Locale.ROOT);

        // 统一使用 ComicVolumeParser：覆盖卷/话/章/册/目/話区间/S01E02/繁简
        ComicVolumeParser.PartInfo part = ComicVolumeParser.parse(fileName);
        if (part.matched() && part.partNo() != null) {
            return switch (part.partKind()) {
                case "VOL" -> String.format("vol%06d", part.partNo());
                case "SEASON_EP" -> String.format("s%03de%06d",
                        part.partNo(), part.rangeEnd() == null ? 0 : part.rangeEnd());
                case "SEASON" -> String.format("season%06d", part.partNo());
                default -> String.format("ch%06d", part.partNo());
            };
        }

        // 兜底：纯数字前缀视为话号
        Matcher num = Pattern.compile("^(\\d{2,4})").matcher(name);
        if (num.find()) {
            return String.format("ch%06d", Integer.parseInt(num.group(1)));
        }

        return name;
    }

    /**
     * 计算页面指纹（基于文件名和大小的 SHA-256 截断），用于检测重复或变更。
     */
    private String computeFingerprint(String name, int size) {
        try {
            MessageDigest md = MessageDigest.getInstance("SHA-256");
            md.update(name.getBytes());
            md.update(String.valueOf(size).getBytes());
            byte[] hash = md.digest();
            StringBuilder hex = new StringBuilder(16);
            for (int i = 0; i < 8; i++) {
                hex.append(String.format("%02x", hash[i]));
            }
            return hex.toString();
        } catch (Exception e) {
            return "";
        }
    }

    private record EpubPreparedParse(
            ComicManifestDraft draft,
            List<ComicCatalogDraftNode> catalogDrafts,
            String readingDirection,
            int pageCount,
            ReaderCoverDraft cover,
            ReaderExtractedMetadata metadata
    ) {
    }

    private record ZipPreparedParse(
            List<ReaderPage> pages,
            String readingDirection,
            ReaderCoverDraft cover,
            ReaderExtractedMetadata metadata
    ) {
    }

    private void applyExtractedComicMetadata(UUID itemId, ReaderExtractedMetadata metadata) {
        if (metadata == null || !metadata.hasUsefulFields()) {
            return;
        }
        itemRepository.findByIdForUpdate(itemId)
                .or(() -> itemRepository.findById(itemId))
                .ifPresent(item -> {
                    if (ReaderMetadataMergeService.merge(
                            item,
                            metadata,
                            ReaderMetadataMergeService.MergePolicy.FILL_MISSING_ONLY,
                            "LOCAL_EXTRACTED")) {
                        itemRepository.save(item);
                    }
                });
    }

    /**
     * 为固定版式 EPUB 创建来源并发布异步解析任务。
     *
     * @param itemId      漫画作品 ID
     * @param fileNodeId  EPUB 文件的 FileNode ID
     * @param contentHash 文件哈希
     * @return 创建或已有的来源记录
     */
    @Transactional(rollbackFor = Exception.class)
    public ReaderItemSource generateEpubManifest(UUID itemId, UUID fileNodeId, String contentHash) {
        return addSource(itemId, fileNodeId, contentHash, "EPUB");
    }

    /**
     * 重试失败的来源解析。
     *
     * <p>该方法保留旧调用入口，实际执行委托给异步重试任务。
     *
     * @param itemId   漫画作品 ID
     * @param sourceId 来源 ID
     */
    @Transactional(rollbackFor = Exception.class)
    public void retrySource(UUID itemId, UUID sourceId) {
        publishRetryTask(itemId, sourceId);
    }

    /**
     * 发布异步重试任务：将失败来源的重试投递到 RabbitMQ。
     * 前端调用此方法后立即返回，Worker 异步执行重试。
     *
     * @param itemId   漫画作品 ID
     * @param sourceId 来源 ID
     */
    @Transactional(rollbackFor = Exception.class)
    public void publishRetryTask(UUID itemId, UUID sourceId) {
        ReaderItemSource source = sourceRepository.findById(sourceId)
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "来源不存在"));
        if (!source.getReaderItemId().equals(itemId)) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "来源不属于该作品");
        }
        if (source.getStatus() != ReaderSourceStatus.FAILED) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "只能重试失败的来源");
        }

        // 标记为 PENDING
        source.setStatus(ReaderSourceStatus.PENDING);
        source.setRetryCount(source.getRetryCount() + 1);
        sourceRepository.save(source);

        ReaderItem item = itemRepository.findById(itemId)
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "条目不存在"));
        item.setImportStatus("PARSING");
        itemRepository.save(item);

        enqueueParseTask(item, source, true);

        log.info("已发布漫画重试任务: itemId={}, sourceId={}", itemId, sourceId);
    }

    /**
     * 查询或创建主来源记录，创建时不执行解析。
     */
    private ReaderItemSource findOrCreatePendingSource(ReaderItem item) {
        ReaderItemSource existing = sourceRepository
                .findByReaderItemIdAndFileNodeId(item.getId(), item.getFileNodeId())
                .orElse(null);
        if (existing != null) {
            return existing;
        }

        FileDescriptor fileNode = fileMetadataQueryService.findById(item.getFileNodeId())
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "文件不存在"));

        ReaderItemSource source = new ReaderItemSource();
        source.setReaderItemId(item.getId());
        source.setFileNodeId(item.getFileNodeId());
        source.setContentHash(item.getContentHash());
        source.setFileFormat(item.getItemType());
        source.setSourceName(fileNode.name());
        source.setStatus(ReaderSourceStatus.PENDING);
        applySourceSortMetadata(source, fileNode.name());
        return sourceRepository.save(source);
    }

    /**
     * 创建漫画解析任务记录并在当前事务内写入 Outbox 投递行。
     *
     * <p>任务记录归条目所有者（取消与任务列表按此过滤），事件里的文件操作用户是源文件节点的真实所有者：
     * 共享漫画的分卷可能由不同成员上传，两者混成一个用户会让 Worker 的生命周期守卫查不到节点，
     * 把合法分卷静默判成已删除。
     */
    private void enqueueParseTask(ReaderItem item, ReaderItemSource source, boolean retry) {
        // 同一源文件已有在跑的解析任务就不再新建：claimForExecution 按 taskId 判重，
        // 全新 taskId 拦不住并发，两个 Worker 会各解一遍同一归档并双倍全量下载。
        if (source.getFileNodeId() != null
                && taskRecordService.findActiveResourceTask(
                        item.getOwnerUserId(),
                        "COMIC_PARSE",
                        "FILE_NODE",
                        source.getFileNodeId(),
                        Set.of(
                                TaskStatus.QUEUED.getValue(),
                                TaskStatus.RETRY_WAIT.getValue(),
                                TaskStatus.RUNNING.getValue()
                        )
                )
                .isPresent()) {
            return;
        }
        UUID taskId = UUID.randomUUID();
        UUID fileOwnerId = source.getFileNodeId() == null
                ? item.getOwnerUserId()
                : fileMetadataQueryService.findById(source.getFileNodeId())
                        .map(FileDescriptor::ownerUserId)
                        .orElse(item.getOwnerUserId());
        taskRecordService.createQueuedTask(taskId, item.getOwnerUserId(), "COMIC_PARSE",
                QueueNames.COMIC_PARSE_ROUTING_KEY, "QUEUED", "FILE_NODE", source.getFileNodeId(), Map.of(
                        "ownerUserId", item.getOwnerUserId().toString(),
                        // 心跳超时恢复从 payload 重建事件，不落源文件真实所有者就会把共享分卷判成已删除。
                        "fileOwnerId", fileOwnerId.toString(),
                        "itemId", item.getId().toString(),
                        "sourceId", source.getId().toString(),
                        "fileNodeId", source.getFileNodeId().toString(),
                        "fileFormat", source.getFileFormat(),
                        // Map.of 不接受 null 值：缺哈希的历史来源会在入队时直接 NPE，
                        // 与文本解析提交侧同样按空串落 payload。
                        "contentHash", source.getContentHash() == null ? "" : source.getContentHash(),
                        "isRetry", retry
                ));
        // 任务记录与 Outbox 投递行在同一事务提交，避免"记录已建而消息丢失"的僵尸任务。
        taskDispatchService.enqueue(
                taskId,
                QueueNames.TASK_EXCHANGE,
                QueueNames.COMIC_PARSE_ROUTING_KEY,
                new ComicParseTaskEvent(
                        taskId,
                        fileOwnerId,
                        item.getId(),
                        source.getId(),
                        source.getFileNodeId(),
                        source.getFileFormat(),
                        source.getContentHash(),
                        retry));
    }

    /**
     * 在事务外流式解析 EPUB 来源，输出可直接落库的草稿与封面。
     */
    private EpubPreparedParse extractEpubSource(
            UUID itemId,
            UUID sourceId,
            IntConsumer progressReporter,
            StagedArchive stagedArchive
    ) {
        try {
            progressReporter.accept(50);
            ComicEpubParser parser = new ComicEpubParser();
            try (EpubArchive archive = new EpubArchive(stagedArchive.path(), archiveSafetyPolicy)) {
                ComicEpubParser.EpubParseResult parseResult = parser.parseMetadata(archive);
                if (parseResult == null) {
                    throw new BusinessException(ErrorCode.PARAM_ERROR, "EPUB 元数据解析失败");
                }
                progressReporter.accept(65);

                List<ComicPageDraft> pageDrafts = parser.extractPageDrafts(archive, parseResult, sourceId);
                if (pageDrafts.isEmpty()) {
                    throw new BusinessException(ErrorCode.PARAM_ERROR, "EPUB 无可阅读页面");
                }
                progressReporter.accept(80);

                List<ComicCatalogDraftNode> catalogDrafts = parser.extractCatalogDrafts(parseResult, sourceId);
                ComicManifestDraft draft = new ComicManifestDraft(
                        itemId, sourceId, pageDrafts, catalogDrafts,
                        parseResult.readingDirection(), parseResult.title(), parseResult.author());
                ReaderCoverDraft cover = parser.extractCover(archive, parseResult);
                return new EpubPreparedParse(
                        draft,
                        catalogDrafts,
                        parseResult.readingDirection(),
                        pageDrafts.size(),
                        cover,
                        parseResult.metadata());
            }
        } catch (BusinessException e) {
            throw e;
        } catch (Exception e) {
            throw new BusinessException(ErrorCode.FILE_UPLOAD_FAILED, "EPUB 解析失败: " + e.getMessage());
        }
    }

    /**
     * 在事务外扫描 CB7（7-Zip）来源的图片条目、ComicInfo.xml 与封面。
     */
    private ZipPreparedParse extractCb7Source(
            UUID itemId,
            UUID sourceId,
            IntConsumer progressReporter,
            StagedArchive stagedArchive,
            long archiveSizeBytes
    ) {
        if (cb7ArchiveSupport == null) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "CB7 解析服务未启用");
        }
        ReaderCb7ArchiveSupport.Cb7ScanResult scan = cb7ArchiveSupport.scanArchive(stagedArchive.path(), archiveSizeBytes);
        List<ImageEntry> imageEntries = scan.images();
        progressReporter.accept(70);
        if (imageEntries.isEmpty()) {
            return new ZipPreparedParse(List.of(), null, null, null);
        }
        List<ReaderPage> newPages = new ArrayList<>(imageEntries.size());
        int sourcePageIndex = 0;
        for (ImageEntry img : imageEntries) {
            ReaderPage page = new ReaderPage();
            page.setReaderItemId(itemId);
            page.setSourceId(sourceId);
            page.setPageIndex(sourcePageIndex);
            page.setSourcePageIndex(sourcePageIndex);
            page.setSourcePath(img.name());
            page.setWidth(img.width() > 0 ? img.width() : null);
            page.setHeight(img.height() > 0 ? img.height() : null);
            page.setFingerprint(computeFingerprint(img.name(), (int) img.size()));
            page.setEntryIndex(img.entryIndex());
            page.setMimeType(ComicPageAssetService.detectMimeType(img.name()));
            page.setByteSize(img.size());
            newPages.add(page);
            sourcePageIndex++;
        }
        ReaderExtractedMetadata comicInfo = scan.comicInfo();
        String comicInfoDirection = comicInfo == null ? null : comicInfo.readingDirection();
        ReaderCoverDraft cover = scan.cover();
        return new ZipPreparedParse(newPages, comicInfoDirection, cover, comicInfo);
    }

    /**
     * 在事务外扫描 CBZ/ZIP 来源的图片条目、ComicInfo.xml 与封面。
     */
    private ZipPreparedParse extractZipSource(
            UUID itemId,
            UUID sourceId,
            IntConsumer progressReporter,
            StagedArchive stagedArchive,
            long archiveSizeBytes
    ) {
        List<ImageEntry> imageEntries = archiveParser.parseEntries(
                stagedArchive::openStream, archiveSizeBytes, "sourceId=" + sourceId);
        progressReporter.accept(70);

        if (imageEntries.isEmpty()) {
            return new ZipPreparedParse(List.of(), null, null, null);
        }

        List<ReaderPage> newPages = new ArrayList<>(imageEntries.size());
        int sourcePageIndex = 0;
        for (ImageEntry img : imageEntries) {
            ReaderPage page = new ReaderPage();
            page.setReaderItemId(itemId);
            page.setSourceId(sourceId);
            page.setPageIndex(sourcePageIndex);
            page.setSourcePageIndex(sourcePageIndex);
            page.setSourcePath(img.name());
            page.setWidth(img.width() > 0 ? img.width() : null);
            page.setHeight(img.height() > 0 ? img.height() : null);
            page.setFingerprint(computeFingerprint(img.name(), (int) img.size()));
            page.setEntryIndex(img.entryIndex());
            page.setMimeType(ComicPageAssetService.detectMimeType(img.name()));
            page.setByteSize(img.size());
            newPages.add(page);
            sourcePageIndex++;
        }

        ReaderExtractedMetadata comicInfo = extractComicInfoMetadata(stagedArchive);
        String comicInfoDirection = comicInfo == null ? null : comicInfo.readingDirection();
        ReaderCoverDraft cover = archiveParser.extractCover(stagedArchive::openStream, imageEntries.getFirst());
        return new ZipPreparedParse(newPages, comicInfoDirection, cover, comicInfo);
    }

    private static final Charset GB18030 = Charset.forName("GB18030");

    /**
     * 解析 CBZ/ZIP 压缩包内的 ComicInfo.xml，提取全量漫画元数据与阅读方向提示。
     *
     * <p>Windows 打包工具常见 GBK/GB18030 条目名与 XML 编码，UTF-8 失败时回退 GB18030。</p>
     */
    private ReaderExtractedMetadata extractComicInfoMetadata(StagedArchive stagedArchive) {
        try {
            return readComicInfoMetadata(stagedArchive, StandardCharsets.UTF_8);
        } catch (IllegalArgumentException | ZipException encodingFailure) {
            log.debug("按 UTF-8 读取 CBZ ComicInfo.xml 失败，回退 GB18030: {}", encodingFailure.getMessage());
            try {
                return readComicInfoMetadata(stagedArchive, GB18030);
            } catch (Exception fallbackFailure) {
                log.debug("按 GB18030 读取 CBZ ComicInfo.xml 失败，忽略 ComicInfo 元数据: {}",
                        fallbackFailure.getMessage());
                return null;
            }
        } catch (Exception exception) {
            log.debug("读取 CBZ ComicInfo.xml 失败，忽略 ComicInfo 元数据: {}", exception.getMessage());
            return null;
        }
    }

    private ReaderExtractedMetadata readComicInfoMetadata(StagedArchive stagedArchive, Charset entryCharset)
            throws IOException {
        final long maxComicInfoBytes = 128L * 1024L;
        ZipFile randomAccessZip = stagedArchive.openZipFile(entryCharset);
        if (randomAccessZip != null) {
            // 真实暂存文件走 ZipFile 中央目录随机定位，接入 archiveSafetyPolicy 防范全包顺序解压与 Zip Bomb。
            try (ZipFile zipFile = randomAccessZip) {
                archiveSafetyPolicy.validateZipFile(zipFile);
                Enumeration<? extends ZipEntry> entries = zipFile.entries();
                while (entries.hasMoreElements()) {
                    ZipEntry entry = entries.nextElement();
                    if (entry.isDirectory() || !isComicInfoEntry(entry.getName())) {
                        continue;
                    }
                    ReaderArchiveSafetyPolicy.ArchiveReadSession session = archiveSafetyPolicy.newReadSession();
                    try (InputStream raw = zipFile.getInputStream(entry);
                         InputStream guarded = session == null
                                 ? raw
                                 : archiveSafetyPolicy.wrapEntryStream(
                                         raw, entry, session.beginRandomAccessRead(entry, maxComicInfoBytes))) {
                        byte[] bytes = guarded.readNBytes((int) maxComicInfoBytes);
                        return ReaderMetadataSanitizer.parseComicInfoXml(decodeXmlWithFallback(bytes));
                    }
                }
            }
            return null;
        }
        // 仅提供字节流的降级路径（如纯流测试替身）仍受条目守卫与 128KB 读取上限约束。
        ReaderArchiveSafetyPolicy.ArchiveReadSession session = archiveSafetyPolicy.newReadSession();
        try (ZipInputStream zip = new ZipInputStream(stagedArchive.openStream(), entryCharset)) {
            ZipEntry entry;
            while ((entry = zip.getNextEntry()) != null) {
                if (entry.isDirectory() || !isComicInfoEntry(entry.getName())) {
                    continue;
                }
                InputStream readable = session == null
                        ? zip
                        : archiveSafetyPolicy.wrapEntryStream(
                                zip, entry, session.beginEntry(entry, maxComicInfoBytes));
                byte[] bytes = readable.readNBytes((int) maxComicInfoBytes);
                return ReaderMetadataSanitizer.parseComicInfoXml(decodeXmlWithFallback(bytes));
            }
        }
        return null;
    }

    private static boolean isComicInfoEntry(String rawName) {
        if (rawName == null || rawName.isBlank()) {
            return false;
        }
        String name = rawName.replace('\\', '/');
        int slash = name.lastIndexOf('/');
        String baseName = slash < 0 ? name : name.substring(slash + 1);
        return "comicinfo.xml".equalsIgnoreCase(baseName);
    }

    private String decodeXmlWithFallback(byte[] bytes) {
        try {
            return StandardCharsets.UTF_8.newDecoder()
                    .onMalformedInput(CodingErrorAction.REPORT)
                    .onUnmappableCharacter(CodingErrorAction.REPORT)
                    .decode(ByteBuffer.wrap(bytes))
                    .toString();
        } catch (CharacterCodingException exception) {
            return new String(bytes, GB18030);
        }
    }

    private void persistCoverAfterCommit(UUID itemId, ReaderCoverDraft cover) {
        if (cover == null) {
            return;
        }
        Runnable persistCover = () -> {
            try {
                coverExtractionService.storeIfAbsent(itemId, cover);
            } catch (RuntimeException exception) {
                log.warn("漫画封面自动保存失败: itemId={}, errorType={}",
                        itemId, exception.getClass().getSimpleName());
            }
        };
        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
            persistCover.run();
            return;
        }
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCommit() {
                persistCover.run();
            }
        });
    }

    /**
     * 加载可供解析的文件节点描述符。
     *
     * @param fileNodeId 文件节点 ID
     * @return 文件节点描述符
     */
    private FileDescriptor loadFileNode(UUID fileNodeId) {
        FileDescriptor fileNode = fileMetadataQueryService.findById(fileNodeId)
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "文件不存在"));
        if (fileNode.deleted() || !"FILE".equals(fileNode.nodeType())) {
            throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "文件不存在");
        }
        return fileNode;
    }

    /**
     * 按请求者身份删除来源及其页面，然后重建清单。
     *
     * <p>共享漫画的分卷由成员各自上传：条目所有者可以删任何来源，分卷上传者只能删自己那份，
     * 否则成员永远无法撤下自己误传的私有分卷。
     *
     * @param requesterId 当前用户 ID
     * @param itemId      漫画作品 ID
     * @param sourceId    来源 ID
     */
    @Transactional(rollbackFor = Exception.class)
    public void deleteSourceAuthorized(UUID requesterId, UUID itemId, UUID sourceId) {
        ReaderItem item = itemRepository.findById(itemId)
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "阅读条目不存在"));
        ReaderItemSource source = sourceRepository.findById(sourceId)
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "来源不存在"));
        if (!source.getReaderItemId().equals(itemId)) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "来源不属于该作品");
        }
        boolean isItemOwner = requesterId.equals(item.getOwnerUserId());
        boolean isSourceUploader = source.getFileNodeId() != null
                && fileMetadataQueryService.findById(source.getFileNodeId())
                        .map(node -> requesterId.equals(node.ownerUserId()))
                        .orElse(false);
        if (!isItemOwner && !isSourceUploader) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "无权删除此漫画来源");
        }
        deleteSource(itemId, sourceId);
    }

    /**
     * 删除来源及其页面，然后重建清单。
     *
     * @param itemId   漫画作品 ID
     * @param sourceId 来源 ID
     */
    @Transactional(rollbackFor = Exception.class)
    public void deleteSource(UUID itemId, UUID sourceId) {
        ReaderItem item = itemRepository.findByIdForUpdate(itemId)
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "阅读条目不存在"));
        ReaderItemSource source = sourceRepository.findById(sourceId)
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "来源不存在"));
        if (!source.getReaderItemId().equals(itemId)) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "来源不属于该作品");
        }
        if (sourceRepository.countByReaderItemId(itemId) <= 1) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "作品至少需要保留一个来源");
        }

        List<ReaderPageAsset> previousPageAssets = pageAssetService.findPageAssets(source.getId());
        pageRepository.deleteBySourceId(source.getId());
        // 删除来源
        sourceRepository.delete(source);
        sourceRepository.flush();
        // 条目主文件指向的必须是一个仍然存在的来源，否则清单重建后主文件悬空、鉴权与封面都会失效；
        // 共享多卷漫画提升副卷时需同步所有权与格式，避免原主与新主均被 requireOwnedItem 锁死。
        UUID previousOwnerId = item.getOwnerUserId();
        if (source.getFileNodeId() != null && source.getFileNodeId().equals(item.getFileNodeId())) {
            List<ReaderItemSource> remaining = new ArrayList<>(sourceRepository.findByReaderItemId(itemId));
            if (!remaining.isEmpty()) {
                remaining.sort(ComicManifestBuilder.SOURCE_ORDER);
                ReaderItemSource nextPrimary = remaining.getFirst();
                item.setFileNodeId(nextPrimary.getFileNodeId());
                item.setContentHash(nextPrimary.getContentHash());
                if (nextPrimary.getFileFormat() != null && !nextPrimary.getFileFormat().isBlank()) {
                    item.setItemType(nextPrimary.getFileFormat());
                }
                if (nextPrimary.getFileNodeId() != null) {
                    fileMetadataQueryService.findById(nextPrimary.getFileNodeId())
                            .map(FileDescriptor::ownerUserId)
                            .ifPresent(item::setOwnerUserId);
                }
                itemRepository.save(item);
            }
        }
        // 重建清单
        rebuildComicManifest(itemId);
        refreshItemImportStatus(itemId);
        if (previousOwnerId != null && !previousOwnerId.equals(item.getOwnerUserId())) {
            syncEventService.invalidate(previousOwnerId, SyncScope.READER, "READER_LIBRARY", Map.of());
        }
        cleanupPageAssetsAfterCommit(previousPageAssets);

        log.info("删除漫画来源: itemId={}, sourceId={}", itemId, sourceId);
    }

    private void cleanupPageAssetsAfterCommit(List<ReaderPageAsset> assets) {
        if (assets == null || assets.isEmpty()) {
            return;
        }
        Runnable cleanup = () -> pageAssetService.cleanupPageAssetsAfterCommit(assets);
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

    private ComicSourceDto toSourceDto(ReaderItemSource source) {
        return new ComicSourceDto(
                source.getId(),
                source.getFileNodeId(),
                source.getFileFormat(),
                source.getSourceName(),
                source.getSourceSortKey(),
                source.getReadingDirection(),
                source.getStatus() != null ? source.getStatus().name() : ReaderSourceStatus.READY.name(),
                source.getErrorCode(),
                source.getErrorMessage(),
                source.getRetryCount(),
                source.getSeasonNo(),
                source.getVolumeNo(),
                source.getChapterStart(),
                source.getChapterEnd(),
                source.getExtraOrder(),
                source.getPageCount(),
                source.getCreatedAt());
    }

    private String resolveReadingDirection(List<ReaderItemSource> sources) {
        for (ReaderItemSource source : sources) {
            String direction = normalizeReadingDirection(source.getReadingDirection());
            if (direction != null) {
                return direction;
            }
        }
        return null;
    }

    private String normalizeReadingDirection(String direction) {
        if (direction == null || direction.isBlank()) {
            return null;
        }
        String normalized = direction.trim().toLowerCase(Locale.ROOT);
        return switch (normalized) {
            case "rtl", "ltr" -> normalized;
            default -> null;
        };
    }

    private ComicCatalogDto toCatalogDto(ReaderCatalogNode node) {
        return new ComicCatalogDto(
                node.getId(),
                node.getParentId(),
                node.getSourceId(),
                node.getNodeType(),
                node.getTitle(),
                node.getSortIndex(),
                node.getPageCount() != null ? node.getPageCount() : 0,
                node.getCatalogKey(),
                node.getPageIndexStart(),
                node.getPageIndexEnd());
    }

    private ComicPageDto toPageDto(ReaderPage page) {
        return new ComicPageDto(
                page.getId(),
                page.getSourceId(),
                page.getCatalogNodeId(),
                page.getCatalogKey(),
                page.getPageIndex(),
                page.getSourcePageIndex(),
                page.getSourcePath(),
                page.getWidth(),
                page.getHeight(),
                page.getFingerprint(),
                page.getEntryIndex(),
                page.getMimeType(),
                page.getByteSize());
    }

    private ComicParseTaskDto toParseTaskDto(TaskRecord task) {
        return new ComicParseTaskDto(
                task.getId(),
                task.getStatus(),
                task.getProgress(),
                task.getErrorMessage(),
                task.getUpdatedAt()
        );
    }

}
