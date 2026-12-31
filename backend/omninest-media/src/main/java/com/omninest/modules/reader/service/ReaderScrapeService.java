package com.omninest.modules.reader.service;

import com.omninest.common.access.SharedSpaceAccessQuery;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.messaging.QueueNames;
import com.omninest.common.sync.SyncScope;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.file.service.FileMetadataQueryService;
import com.omninest.modules.media.service.MediaSyncEventService;
import com.omninest.modules.reader.domain.ReaderItem;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderItemDto;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderScrapeApplyRequest;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderScrapeBatchResponse;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderScrapeCandidateDto;
import com.omninest.modules.reader.event.ReaderScrapeEvent;
import com.omninest.modules.reader.repository.ReaderItemRepository;
import com.omninest.modules.reader.service.ReaderMetadataProvider.ReaderScrapeCandidate;
import com.omninest.modules.reader.service.ReaderQueryNormalizer.NormalizedBookQuery;
import com.omninest.modules.reader.service.model.ReaderCoverDraft;
import com.omninest.modules.reader.service.model.ReaderExtractedMetadata;
import com.omninest.modules.task.domain.TaskStatus;
import com.omninest.modules.task.service.TaskDispatchService;
import com.omninest.modules.task.service.TaskHeartbeatRunner;
import com.omninest.modules.task.service.TaskRecordService;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * 阅读器本地元数据回填与多源在线刮削编排服务。
 *
 * <p>所有文件读取与外网 HTTP 请求均严格在事务外执行，落库走短事务并在事务提交后异步持久化封面与失效通知。
 */
@Slf4j
@Service
public class ReaderScrapeService {

    public static final String TASK_TYPE = "READER_SCRAPE";
    private static final int SCRAPE_BATCH_SIZE = 100;
    private static final int MAX_PREVIEW_COVER_BYTES = 4 * 1024 * 1024;
    private static final UUID ZERO_UUID = new UUID(0L, 0L);

    private static final Set<String> ACTIVE_STATUSES = Set.of(
            TaskStatus.QUEUED.getValue(),
            TaskStatus.RUNNING.getValue(),
            TaskStatus.RETRY_WAIT.getValue()
    );

    private final ReaderItemRepository itemRepository;
    private final ReaderItemService readerItemService;
    private final ReaderLocalMetadataExtractorService localExtractor;
    private final ReaderRuntimeConfigService configService;
    private final ReaderOutboundHttpClient httpClient;
    private final ReaderCoverExtractionService coverExtractionService;
    private final List<ReaderMetadataProvider> metadataProviders;
    private final TaskRecordService taskRecordService;
    private final TaskDispatchService taskDispatchService;
    private final TaskHeartbeatRunner taskHeartbeatRunner;
    private final MediaSyncEventService syncEventService;
    private final SharedSpaceAccessQuery sharedSpaceAccessQuery;
    private final TransactionTemplate transactionTemplate;
    private final FileMetadataQueryService fileMetadataQueryService;

    ReaderScrapeService(
            ReaderItemRepository itemRepository,
            ReaderItemService readerItemService,
            ReaderLocalMetadataExtractorService localExtractor,
            ReaderRuntimeConfigService configService,
            ReaderOutboundHttpClient httpClient,
            ReaderCoverExtractionService coverExtractionService,
            List<ReaderMetadataProvider> metadataProviders,
            TaskRecordService taskRecordService,
            TaskDispatchService taskDispatchService,
            TaskHeartbeatRunner taskHeartbeatRunner,
            MediaSyncEventService syncEventService,
            SharedSpaceAccessQuery sharedSpaceAccessQuery,
            TransactionTemplate transactionTemplate
    ) {
        this(itemRepository, readerItemService, localExtractor, configService, httpClient,
                coverExtractionService, metadataProviders, taskRecordService, taskDispatchService,
                taskHeartbeatRunner, syncEventService, sharedSpaceAccessQuery, transactionTemplate, null);
    }

    @Autowired
    public ReaderScrapeService(
            ReaderItemRepository itemRepository,
            ReaderItemService readerItemService,
            ReaderLocalMetadataExtractorService localExtractor,
            ReaderRuntimeConfigService configService,
            ReaderOutboundHttpClient httpClient,
            ReaderCoverExtractionService coverExtractionService,
            List<ReaderMetadataProvider> metadataProviders,
            TaskRecordService taskRecordService,
            TaskDispatchService taskDispatchService,
            TaskHeartbeatRunner taskHeartbeatRunner,
            MediaSyncEventService syncEventService,
            SharedSpaceAccessQuery sharedSpaceAccessQuery,
            TransactionTemplate transactionTemplate,
            FileMetadataQueryService fileMetadataQueryService
    ) {
        this.itemRepository = itemRepository;
        this.readerItemService = readerItemService;
        this.localExtractor = localExtractor;
        this.configService = configService;
        this.httpClient = httpClient;
        this.coverExtractionService = coverExtractionService;
        this.metadataProviders = metadataProviders == null ? List.of() : List.copyOf(metadataProviders);
        this.taskRecordService = taskRecordService;
        this.taskDispatchService = taskDispatchService;
        this.taskHeartbeatRunner = taskHeartbeatRunner;
        this.syncEventService = syncEventService;
        this.sharedSpaceAccessQuery = sharedSpaceAccessQuery;
        this.transactionTemplate = transactionTemplate;
        this.fileMetadataQueryService = fileMetadataQueryService;
    }

    /**
     * 对单本图书重新提取本地内嵌/旁挂元数据（事务外读文件，短事务只补空位）。
     */
    public ReaderItemDto extractLocalForItem(UUID userId, UUID itemId, boolean isAdmin) {
        ReaderItem item = requireMutableItem(userId, itemId, isAdmin);
        ReaderExtractedMetadata extracted = localExtractor.extractForItem(item);
        if (extracted != null && extracted.hasUsefulFields()) {
            transactionTemplate.executeWithoutResult(status -> {
                ReaderItem locked = itemRepository.findByIdForUpdate(itemId)
                        .or(() -> itemRepository.findById(itemId))
                        .orElseThrow(() -> new BusinessException(ErrorCode.BOOK_NOT_FOUND, "阅读条目不存在"));
                boolean changed = ReaderMetadataMergeService.merge(
                        locked,
                        extracted,
                        ReaderMetadataMergeService.MergePolicy.FILL_MISSING_ONLY,
                        "LOCAL_EXTRACTED"
                );
                if (changed) {
                    itemRepository.save(locked);
                    recordSyncInvalidation(locked.getOwnerUserId());
                }
            });
        }
        return readerItemService.getItemDetail(userId, itemId).item();
    }

    /**
     * 恢复条目的本地原始元数据快照。
     */
    public ReaderItemDto restoreOriginalMetadata(UUID userId, UUID itemId, boolean isAdmin) {
        requireMutableItem(userId, itemId, isAdmin);
        transactionTemplate.executeWithoutResult(status -> {
            ReaderItem locked = itemRepository.findByIdForUpdate(itemId)
                    .or(() -> itemRepository.findById(itemId))
                    .orElseThrow(() -> new BusinessException(ErrorCode.BOOK_NOT_FOUND, "阅读条目不存在"));
            if (!ReaderMetadataService.restoreOriginal(locked)) {
                throw new BusinessException(ErrorCode.BAD_REQUEST, "当前条目没有可恢复的原始元数据快照");
            }
            if (locked.getCoverFileId() != null
                    && fileMetadataQueryService != null
                    && fileMetadataQueryService.findById(locked.getCoverFileId()).isEmpty()) {
                // 快照里记录的旧派生封面已在后续替换封面时物理清理，清空失效引用避免 /cover 404。
                locked.setCoverFileId(null);
            }
            itemRepository.save(locked);
            recordSyncInvalidation(locked.getOwnerUserId());
        });
        return readerItemService.getItemDetail(userId, itemId).item();
    }

    /**
     * 交互式多源搜索刮削候选（事务外并发/顺序聚合，按匹配置信分倒序返回）。
     */
    public List<ReaderScrapeCandidateDto> searchCandidates(
            UUID userId,
            UUID itemId,
            boolean isAdmin,
            String customQuery,
            String customIsbn,
            String providerFilter
    ) {
        if (!configService.scrapeEnabled()) {
            throw new BusinessException(
                    ErrorCode.MEDIA_PROVIDER_CONFIG_INVALID,
                    "在线阅读刮削尚未开启，请在配置中心启用 reader.scrape.enabled"
            );
        }
        ReaderItem item = requireMutableItem(userId, itemId, isAdmin);
        NormalizedBookQuery query = ReaderQueryNormalizer.fromItem(item, customQuery, customIsbn);
        List<ReaderMetadataProvider> activeProviders = resolveProviders(query.contentKind(), providerFilter);
        if (activeProviders.isEmpty()) {
            String filter = providerFilter == null ? "" : providerFilter.trim();
            String message = filter.isEmpty() || "ALL".equalsIgnoreCase(filter)
                    ? "当前尚未启用任何在线书目刮削源，请前往配置中心开启 Bangumi、Google Books 或 Open Library"
                    : "所选刮削源（" + filter + "）尚未开启或未配置，请前往配置中心启用后重试";
            throw new BusinessException(ErrorCode.MEDIA_PROVIDER_CONFIG_INVALID, message);
        }
        List<ReaderScrapeCandidate> collected = new ArrayList<>();
        for (ReaderMetadataProvider provider : activeProviders) {
            List<ReaderScrapeCandidate> hits = provider.search(query);
            if (hits != null && !hits.isEmpty()) {
                collected.addAll(hits);
            }
        }
        return deduplicateAndSort(collected).stream()
                .map(this::toCandidateDto)
                .toList();
    }

    /**
     * 经服务端代理拉取刮削候选远程封面预览字节（复用出站代理与 SSRF 校验，解决客户端直连海外图床失败与 Web CORS 问题）。
     */
    public ReaderCoverDraft previewCover(String coverUrl) {
        if (!configService.scrapeEnabled()) {
            throw new BusinessException(
                    ErrorCode.MEDIA_PROVIDER_CONFIG_INVALID,
                    "在线阅读刮削尚未开启，请在配置中心启用 reader.scrape.enabled"
            );
        }
        return httpClient.downloadCoverImage(coverUrl, MAX_PREVIEW_COVER_BYTES);
    }

    /**
     * 按用户勾选字段将指定刮削候选应用到条目（远程封面在事务外下载，提交后落派生资产）。
     */
    public ReaderItemDto applyCandidate(
            UUID userId,
            UUID itemId,
            boolean isAdmin,
            ReaderScrapeApplyRequest request
    ) {
        requireMutableItem(userId, itemId, isAdmin);
        ReaderCoverDraft downloadedCover = request.applyCover()
                && request.coverUrl() != null
                && !request.coverUrl().isBlank()
                ? httpClient.downloadCoverImage(request.coverUrl())
                : null;

        transactionTemplate.executeWithoutResult(status -> {
            ReaderItem locked = itemRepository.findByIdForUpdate(itemId)
                    .or(() -> itemRepository.findById(itemId))
                    .orElseThrow(() -> new BusinessException(ErrorCode.BOOK_NOT_FOUND, "阅读条目不存在"));
            ReaderMetadataService.captureOriginalSnapshot(locked);

            if (request.applyTitle() && hasText(request.title())) {
                locked.setTitle(clamp(request.title(), 500));
            }
            if (request.applyAuthor() && hasText(request.authorName())) {
                locked.setAuthorName(clamp(request.authorName(), 300));
            }
            if (request.applyDescription() && hasText(request.description())) {
                String cleaned = ReaderMetadataSanitizer.sanitizeDescription(request.description());
                if (cleaned != null) {
                    locked.setDescription(cleaned);
                }
            }
            if (request.applyPublisher() && hasText(request.publisher())) {
                String cleaned = ReaderMetadataSanitizer.sanitizePublisher(request.publisher());
                if (cleaned != null) {
                    locked.setPublisher(cleaned);
                }
            }
            if (request.applyLanguage() && hasText(request.language())) {
                String normalized = ReaderMetadataSanitizer.normalizeLanguage(request.language());
                if (normalized != null) {
                    locked.setLanguage(normalized);
                }
            }
            if (request.applyReleaseDate() && request.releaseDate() != null) {
                locked.setReleaseDate(request.releaseDate());
            }
            if (request.applyRating() && request.rating() != null) {
                locked.setRating(request.rating());
            }
            if (request.applyGenres() && request.genres() != null) {
                List<String> sanitizedGenres = ReaderMetadataSanitizer.sanitizeGenres(request.genres());
                if (!sanitizedGenres.isEmpty()) {
                    Map<String, Object> genres = copyMap(locked.getGenres());
                    genres.put("items", sanitizedGenres);
                    locked.setGenres(genres);
                }
            }

            Map<String, Object> externalIds = copyMap(locked.getExternalIds());
            if (request.applyIsbn() && hasText(request.isbn())) {
                String validIsbn = ReaderMetadataSanitizer.extractValidIsbn(List.of(request.isbn()));
                if (validIsbn != null) {
                    externalIds.put("isbn", validIsbn);
                }
            }
            if (request.applySeries()) {
                if (hasText(request.seriesName())) {
                    externalIds.put("seriesName", request.seriesName().strip());
                }
                if (request.volumeNumber() != null) {
                    externalIds.put("volumeNumber", request.volumeNumber());
                }
            }
            if (hasText(request.provider()) && hasText(request.externalId())) {
                externalIds.put("scrapeProvider", request.provider().trim().toUpperCase(Locale.ROOT));
                externalIds.put("scrapeExternalId", request.externalId().trim());
            }
            if (downloadedCover != null) {
                // 清除历史手填的外部封面 URL，防止新下载的托管封面被 visibleCoverUrl 优先级遮盖。
                externalIds.remove("coverImageUrl");
            }
            locked.setExternalIds(externalIds);
            locked.setMetadataStatus("MATCHED");
            locked.setMetadataScrapedAt(Instant.now());
            locked.setMetadataSource(hasText(request.provider())
                    ? request.provider().trim().toUpperCase(Locale.ROOT)
                    : "MANUAL");
            itemRepository.save(locked);
            recordSyncInvalidation(locked.getOwnerUserId());
            if (downloadedCover != null) {
                persistCoverAfterCommit(locked.getId(), downloadedCover, true);
            }
        });

        return readerItemService.getItemDetail(userId, itemId).item();
    }

    /**
     * 提交整库本地元数据回填或在线批量刮削任务（事务内写 sys_tasks + Outbox）。
     */
    public ReaderScrapeBatchResponse submitBatchTask(
            UUID userId,
            boolean isAdmin,
            String mode,
            boolean includeShared
    ) {
        String normalizedMode = normalizeMode(mode);
        if (!ReaderScrapeEvent.MODE_LOCAL_ONLY.equals(normalizedMode) && !configService.scrapeEnabled()) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "在线阅读刮削尚未开启，请在配置中心启用 reader.scrape.enabled");
        }
        boolean effectiveShared = isAdmin && includeShared;
        UUID taskId = transactionTemplate.execute(status -> {
            var active = taskRecordService.findActiveResourceTask(
                    userId,
                    TASK_TYPE,
                    "READER_LIBRARY",
                    userId,
                    ACTIVE_STATUSES
            );
            if (active.isPresent()) {
                return active.get().getId();
            }
            UUID nextTaskId = UUID.randomUUID();
            Map<String, Object> payload = new LinkedHashMap<>();
            payload.put("ownerUserId", userId.toString());
            payload.put("mode", normalizedMode);
            payload.put("includeShared", effectiveShared);
            taskRecordService.createQueuedTask(
                    nextTaskId,
                    userId,
                    TASK_TYPE,
                    QueueNames.READER_SCRAPE_ROUTING_KEY,
                    TaskStatus.QUEUED.getValue(),
                    "READER_LIBRARY",
                    userId,
                    payload
            );
            taskDispatchService.enqueue(
                    nextTaskId,
                    QueueNames.TASK_EXCHANGE,
                    QueueNames.READER_SCRAPE_ROUTING_KEY,
                    new ReaderScrapeEvent(nextTaskId, userId, null, normalizedMode, effectiveShared)
            );
            return nextTaskId;
        });
        return new ReaderScrapeBatchResponse(taskId, normalizedMode, TaskStatus.QUEUED.getValue());
    }

    /**
     * 导入解析完成后按配置决定是否为仍缺少简介的条目排队单本在线刮削。
     */
    public void enqueueAutoScrapeIfNeeded(UUID ownerUserId, UUID itemId) {
        if (!configService.scrapeEnabled() || !configService.scrapeAutoOnImport() || itemId == null) {
            return;
        }
        ReaderItem item = itemRepository.findById(itemId).orElse(null);
        if (item == null
                || hasText(item.getDescription())
                || ReaderMetadataService.hasManualOverride(item)
                || "MANUAL".equalsIgnoreCase(item.getMetadataStatus())) {
            return;
        }
        UUID effectiveOwner = item.getOwnerUserId() != null ? item.getOwnerUserId() : ownerUserId;
        if (effectiveOwner == null) {
            return;
        }
        transactionTemplate.executeWithoutResult(status -> {
            if (taskRecordService.findActiveResourceTask(
                    effectiveOwner,
                    TASK_TYPE,
                    "READER_ITEM",
                    itemId,
                    ACTIVE_STATUSES
            ).isPresent()) {
                return;
            }
            UUID taskId = UUID.randomUUID();
            Map<String, Object> payload = new LinkedHashMap<>();
            payload.put("ownerUserId", effectiveOwner.toString());
            payload.put("itemId", itemId.toString());
            payload.put("mode", ReaderScrapeEvent.MODE_ONLINE_FILL_MISSING);
            payload.put("includeShared", false);
            taskRecordService.createQueuedTask(
                    taskId,
                    effectiveOwner,
                    TASK_TYPE,
                    QueueNames.READER_SCRAPE_ROUTING_KEY,
                    TaskStatus.QUEUED.getValue(),
                    "READER_ITEM",
                    itemId,
                    payload
            );
            taskDispatchService.enqueue(
                    taskId,
                    QueueNames.TASK_EXCHANGE,
                    QueueNames.READER_SCRAPE_ROUTING_KEY,
                    new ReaderScrapeEvent(taskId, effectiveOwner, itemId,
                            ReaderScrapeEvent.MODE_ONLINE_FILL_MISSING, false)
            );
        });
    }

    /**
     * 为指定单个条目提交在线补全刮削任务（批量管理场景调用）。
     */
    public void enqueueSingleScrape(UUID requesterUserId, UUID itemId, boolean isAdmin) {
        if (!configService.scrapeEnabled()) {
            throw new BusinessException(ErrorCode.CONFLICT, "在线元数据刮削功能未启用");
        }
        ReaderItem item = requireMutableItem(requesterUserId, itemId, isAdmin);
        UUID effectiveOwner = item.getOwnerUserId() != null ? item.getOwnerUserId() : requesterUserId;
        transactionTemplate.executeWithoutResult(status -> {
            if (taskRecordService.findActiveResourceTask(
                    effectiveOwner,
                    TASK_TYPE,
                    "READER_ITEM",
                    itemId,
                    ACTIVE_STATUSES
            ).isPresent()) {
                return;
            }
            UUID taskId = UUID.randomUUID();
            Map<String, Object> payload = new LinkedHashMap<>();
            payload.put("ownerUserId", effectiveOwner.toString());
            payload.put("itemId", itemId.toString());
            payload.put("mode", ReaderScrapeEvent.MODE_ONLINE_FILL_MISSING);
            payload.put("includeShared", isAdmin);
            taskRecordService.createQueuedTask(
                    taskId,
                    effectiveOwner,
                    TASK_TYPE,
                    QueueNames.READER_SCRAPE_ROUTING_KEY,
                    TaskStatus.QUEUED.getValue(),
                    "READER_ITEM",
                    itemId,
                    payload
            );
            taskDispatchService.enqueue(
                    taskId,
                    QueueNames.TASK_EXCHANGE,
                    QueueNames.READER_SCRAPE_ROUTING_KEY,
                    new ReaderScrapeEvent(taskId, effectiveOwner, itemId,
                            ReaderScrapeEvent.MODE_ONLINE_FILL_MISSING, isAdmin)
            );
        });
    }

    /**
     * Worker 侧异步执行批量本地回填或在线刮削任务。
     */
    public void executeTask(ReaderScrapeEvent event) {
        if (!taskRecordService.claimForExecution(event.taskId(), "SCRAPING_METADATA")) {
            log.debug("阅读元数据任务未被领取，跳过重复消息: taskId={}", event.taskId());
            return;
        }
        try (TaskHeartbeatRunner.Heartbeat ignored = startHeartbeat(event.taskId())) {
            int updated = 0;
            int matched = 0;
            int processed = 0;
            boolean localOnly = ReaderScrapeEvent.MODE_LOCAL_ONLY.equalsIgnoreCase(event.mode());
            boolean force = ReaderScrapeEvent.MODE_ONLINE_FORCE.equalsIgnoreCase(event.mode());
            Set<UUID> affectedOwners = new LinkedHashSet<>();

            long total;
            if (event.itemId() != null) {
                List<ReaderItem> singleTargets = itemRepository.findById(event.itemId()).map(List::of).orElse(List.of());
                total = singleTargets.size();
                for (ReaderItem target : singleTargets) {
                    if (taskRecordService.isCancelled(event.taskId())) {
                        taskRecordService.markCancelled(event.taskId());
                        return;
                    }
                    processed++;
                    if (applySingleTarget(target, localOnly, force, affectedOwners)) {
                        updated++;
                        if (!localOnly) {
                            matched++;
                        }
                    }
                    taskRecordService.updateProgressImmediately(event.taskId(), 99);
                }
            } else {
                SpaceType sharedScope = event.includeShared() ? SpaceType.SHARED : null;
                total = itemRepository.countScrapeTargets(event.ownerUserId(), sharedScope);
                UUID cursor = ZERO_UUID;
                while (true) {
                    List<ReaderItem> batch = itemRepository.findScrapeTargetsPageAfter(
                            event.ownerUserId(),
                            sharedScope,
                            cursor,
                            PageRequest.of(0, SCRAPE_BATCH_SIZE)
                    );
                    if (batch.isEmpty()) {
                        break;
                    }
                    for (ReaderItem target : batch) {
                        if (taskRecordService.isCancelled(event.taskId())) {
                            taskRecordService.markCancelled(event.taskId());
                            return;
                        }
                        processed++;
                        if (applySingleTarget(target, localOnly, force, affectedOwners)) {
                            updated++;
                            if (!localOnly) {
                                matched++;
                            }
                        }
                        if (total > 0 && (processed == total || processed % 5 == 0)) {
                            int pct = Math.min(99, Math.max(5, (int) Math.round((processed * 100.0) / total)));
                            taskRecordService.updateProgressImmediately(event.taskId(), pct);
                        }
                    }
                    cursor = batch.getLast().getId();
                    if (batch.size() < SCRAPE_BATCH_SIZE) {
                        break;
                    }
                }
            }

            if (updated > 0 && syncEventService != null) {
                if (affectedOwners.isEmpty() && event.ownerUserId() != null) {
                    affectedOwners.add(event.ownerUserId());
                }
                Runnable recordAll = () -> {
                    for (UUID owner : affectedOwners) {
                        syncEventService.invalidate(owner, SyncScope.READER, "READER_LIBRARY", Map.of());
                    }
                };
                if (transactionTemplate != null) {
                    transactionTemplate.executeWithoutResult(status -> recordAll.run());
                } else {
                    recordAll.run();
                }
            }
            taskRecordService.markCompleted(event.taskId(), Map.of(
                    "mode", event.mode(),
                    "total", total,
                    "updated", updated,
                    "matched", matched,
                    "message", localOnly ? "本地元数据回填完成" : "在线元数据刮削完成"
            ));
            log.info("阅读元数据任务完成: taskId={}, mode={}, total={}, updated={}",
                    event.taskId(), event.mode(), total, updated);
        }
    }

    private boolean applySingleTarget(
            ReaderItem target,
            boolean localOnly,
            boolean force,
            Set<UUID> affectedOwners
    ) {
        boolean changed = localOnly
                ? processLocalOne(target)
                : Boolean.TRUE.equals(processOnlineOne(target, force));
        if (changed && target.getOwnerUserId() != null) {
            affectedOwners.add(target.getOwnerUserId());
        }
        return changed;
    }

    private boolean processLocalOne(ReaderItem item) {
        if (ReaderMetadataService.hasManualOverride(item)) {
            return false;
        }
        ReaderExtractedMetadata extracted = localExtractor.extractForItem(item);
        if (extracted == null || !extracted.hasUsefulFields()) {
            return false;
        }
        Boolean changed = transactionTemplate.execute(status -> {
            ReaderItem locked = itemRepository.findByIdForUpdate(item.getId()).orElse(null);
            if (locked == null) {
                return false;
            }
            boolean merged = ReaderMetadataMergeService.merge(
                    locked,
                    extracted,
                    ReaderMetadataMergeService.MergePolicy.FILL_MISSING_ONLY,
                    "LOCAL_EXTRACTED"
            );
            if (merged) {
                itemRepository.save(locked);
            }
            return merged;
        });
        return Boolean.TRUE.equals(changed);
    }

    Boolean processOnlineOne(ReaderItem item, boolean force) {
        if (ReaderMetadataService.hasManualOverride(item)
                || "MANUAL".equalsIgnoreCase(item.getMetadataStatus())) {
            return false;
        }
        if (!force && hasText(item.getDescription()) && "MATCHED".equalsIgnoreCase(item.getMetadataStatus())) {
            return false;
        }
        if (!force && "UNMATCHED".equalsIgnoreCase(item.getMetadataStatus())) {
            return false;
        }
        // 在线刮削前先免费补一次本地提取（可能直接拿到 ISBN 或简介）。
        boolean localUpdated = !hasText(item.getDescription()) && processLocalOne(item);
        ReaderItem fresh = itemRepository.findById(item.getId()).orElse(item);
        if (!force && hasText(fresh.getDescription())) {
            return localUpdated;
        }

        NormalizedBookQuery query = ReaderQueryNormalizer.fromItem(fresh, null, null);
        List<ReaderMetadataProvider> activeProviders = resolveProviders(query.contentKind(), null);
        List<ReaderScrapeCandidate> candidates = new ArrayList<>();
        boolean anySucceeded = false;
        boolean anyTransientError = false;
        for (ReaderMetadataProvider provider : activeProviders) {
            ReaderMetadataProvider.ProviderSearchResult result = provider.searchWithStatus(query);
            if (result.transientError()) {
                anyTransientError = true;
            } else {
                anySucceeded = true;
            }
            List<ReaderScrapeCandidate> hits = result.candidates();
            if (hits != null && !hits.isEmpty()) {
                candidates.addAll(hits);
            }
            boolean hasExactHit = hits != null && hits.stream()
                    .anyMatch(c -> c.matchScore() >= ReaderQueryNormalizer.AUTO_APPLY_THRESHOLD);
            if (hasExactHit) {
                break;
            }
        }
        List<ReaderScrapeCandidate> sorted = deduplicateAndSort(candidates);
        ReaderScrapeCandidate best = sorted.isEmpty() ? null : sorted.getFirst();
        if (best == null || best.matchScore() < ReaderQueryNormalizer.AUTO_APPLY_THRESHOLD) {
            // 仅当全部启用的源均正常响应且无瞬时故障（429/超时/5xx）时才标 UNMATCHED，
            // 避免因网络抖动或上游限流导致条目被永久跳过。
            if (anySucceeded && !anyTransientError) {
                transactionTemplate.executeWithoutResult(status -> itemRepository.findByIdForUpdate(fresh.getId())
                        .ifPresent(locked -> {
                            if (!"MATCHED".equalsIgnoreCase(locked.getMetadataStatus())
                                    && !"MANUAL".equalsIgnoreCase(locked.getMetadataStatus())) {
                                locked.setMetadataStatus("UNMATCHED");
                                locked.setMetadataScrapedAt(Instant.now());
                                itemRepository.save(locked);
                            }
                        }));
            }
            return localUpdated;
        }

        ReaderCoverDraft cover = fresh.getCoverFileId() == null && hasText(best.coverUrl())
                ? httpClient.downloadCoverImage(best.coverUrl())
                : null;
        Boolean updated = transactionTemplate.execute(status -> {
            ReaderItem locked = itemRepository.findByIdForUpdate(fresh.getId()).orElse(null);
            if (locked == null) {
                return false;
            }
            boolean merged = ReaderMetadataMergeService.merge(
                    locked,
                    best.toExtractedMetadata(),
                    ReaderMetadataMergeService.MergePolicy.FILL_MISSING_ONLY,
                    "MATCHED"
            );
            locked.setMetadataStatus("MATCHED");
            locked.setMetadataScrapedAt(Instant.now());
            locked.setMetadataSource(best.provider());
            itemRepository.save(locked);
            if (cover != null && locked.getCoverFileId() == null) {
                persistCoverAfterCommit(locked.getId(), cover, false);
            }
            return merged || cover != null;
        });
        return Boolean.TRUE.equals(updated);
    }

    private List<ReaderMetadataProvider> resolveProviders(String contentKind, String providerFilter) {
        if (!configService.scrapeEnabled()) {
            return List.of();
        }
        String filter = providerFilter == null ? "" : providerFilter.trim().toUpperCase(Locale.ROOT);
        return metadataProviders.stream()
                .filter(ReaderMetadataProvider::isEnabled)
                .filter(p -> filter.isEmpty() || "ALL".equals(filter) || p.providerId().equalsIgnoreCase(filter))
                .sorted(Comparator.comparingInt(p -> p.priorityFor(contentKind)))
                .toList();
    }

    private List<ReaderScrapeCandidate> deduplicateAndSort(List<ReaderScrapeCandidate> raw) {
        Map<String, ReaderScrapeCandidate> unique = new LinkedHashMap<>();
        raw.stream()
                .sorted(Comparator.comparingInt(ReaderScrapeCandidate::matchScore).reversed())
                .forEach(c -> {
                    String key = c.provider() + ":" + c.externalId();
                    unique.putIfAbsent(key, c);
                });
        return unique.values().stream()
                .limit(12)
                .toList();
    }

    private ReaderItem requireMutableItem(UUID userId, UUID itemId, boolean isAdmin) {
        if (isAdmin) {
            ReaderItem item = itemRepository.findById(itemId)
                    .orElseThrow(() -> new BusinessException(ErrorCode.BOOK_NOT_FOUND, "阅读条目不存在"));
            // 管理员权限仅覆盖本人条目与公共共享空间（SHARED），严禁读取或篡改他人私有空间（PERSONAL）书籍。
            if (!userId.equals(item.getOwnerUserId())
                    && !itemRepository.existsActiveInSpace(itemId, SpaceType.SHARED)) {
                throw new BusinessException(ErrorCode.BOOK_NOT_FOUND, "阅读条目不存在");
            }
            return item;
        }
        SpaceType shared = sharedSpaceAccessQuery != null && sharedSpaceAccessQuery.canBrowse(userId)
                ? SpaceType.SHARED
                : null;
        ReaderItem item = itemRepository.findByIdAndOwnerUserId(itemId, userId).orElse(null);
        if (item == null) {
            if (shared != null && itemRepository.existsActiveInSpace(itemId, SpaceType.SHARED)) {
                throw new BusinessException(ErrorCode.FORBIDDEN, "仅条目所有者或管理员可修改元数据");
            }
            throw new BusinessException(ErrorCode.BOOK_NOT_FOUND, "阅读条目不存在");
        }
        return item;
    }

    private ReaderScrapeCandidateDto toCandidateDto(ReaderScrapeCandidate c) {
        return new ReaderScrapeCandidateDto(
                c.provider(),
                c.externalId(),
                c.title(),
                c.authorName(),
                c.description(),
                c.publisher(),
                c.language(),
                c.releaseDate(),
                c.rating(),
                c.genres(),
                c.isbn(),
                c.seriesName(),
                c.volumeNumber(),
                c.coverUrl(),
                c.matchScore()
        );
    }

    private void persistCoverAfterCommit(UUID itemId, ReaderCoverDraft cover, boolean overwrite) {
        Runnable task = () -> {
            try {
                coverExtractionService.store(itemId, cover, overwrite);
            } catch (RuntimeException exception) {
                log.warn("刮削封面持久化失败: itemId={}, err={}", itemId, exception.getMessage());
            }
        };
        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
            task.run();
            return;
        }
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCommit() {
                task.run();
            }
        });
    }

    private void recordSyncInvalidation(UUID ownerUserId) {
        if (syncEventService != null && ownerUserId != null) {
            syncEventService.invalidate(ownerUserId, SyncScope.READER, "READER_LIBRARY", Map.of());
        }
    }

    private TaskHeartbeatRunner.Heartbeat startHeartbeat(UUID taskId) {
        return taskHeartbeatRunner == null || taskId == null ? null : taskHeartbeatRunner.start(taskId);
    }

    private static String normalizeMode(String mode) {
        if (mode == null || mode.isBlank()) {
            return ReaderScrapeEvent.MODE_ONLINE_FILL_MISSING;
        }
        return switch (mode.trim().toUpperCase(Locale.ROOT)) {
            case ReaderScrapeEvent.MODE_LOCAL_ONLY -> ReaderScrapeEvent.MODE_LOCAL_ONLY;
            case ReaderScrapeEvent.MODE_ONLINE_FORCE -> ReaderScrapeEvent.MODE_ONLINE_FORCE;
            default -> ReaderScrapeEvent.MODE_ONLINE_FILL_MISSING;
        };
    }

    private static Map<String, Object> copyMap(Object value) {
        Map<String, Object> copy = new LinkedHashMap<>();
        if (value instanceof Map<?, ?> map) {
            map.forEach((k, v) -> {
                if (k instanceof String name) {
                    copy.put(name, v);
                }
            });
        }
        return copy;
    }

    private static boolean hasText(String value) {
        return value != null && !value.isBlank();
    }

    private static String clamp(String value, int maxLength) {
        String trimmed = value.strip();
        return trimmed.length() > maxLength ? trimmed.substring(0, maxLength).strip() : trimmed;
    }
}
