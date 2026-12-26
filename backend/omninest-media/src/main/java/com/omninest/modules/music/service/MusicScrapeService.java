package com.omninest.modules.music.service;

import com.omninest.common.json.JsonSupport;
import com.omninest.common.enums.ErrorCode;
import com.omninest.modules.media.domain.MetadataStatus;
import com.omninest.modules.task.domain.TaskStatus;
import com.omninest.common.error.BusinessException;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.common.messaging.QueueNames;
import com.omninest.modules.file.service.DerivedAssetRequest;
import com.omninest.modules.file.service.DerivedAssetStorageService;
import com.omninest.modules.music.domain.MusicScanJob;
import com.omninest.modules.music.domain.MusicAlbum;
import com.omninest.modules.music.domain.MusicArtist;
import com.omninest.modules.music.domain.MusicTrack;
import com.omninest.modules.music.event.MusicScrapeEvent;
import com.omninest.modules.music.dto.MusicDtos.MusicScanJobDto;
import com.omninest.modules.music.dto.MusicDtos.MusicScrapeApplyRequest;
import com.omninest.modules.music.dto.MusicDtos.MusicScrapeCandidateDto;
import com.omninest.modules.music.dto.MusicDtos.MusicTrackDto;
import com.omninest.modules.music.repository.MusicFavoriteRepository;
import com.omninest.modules.music.repository.MusicScanJobRepository;
import com.omninest.modules.music.repository.MusicTrackRepository;
import com.omninest.modules.notification.port.NotificationPublisher;
import com.omninest.modules.task.service.TaskDispatchService;
import com.omninest.modules.task.service.TaskHeartbeatRunner;
import com.omninest.modules.task.service.TaskRecordService;
import jakarta.annotation.PostConstruct;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * 音乐元数据刮削服务，负责候选查询、手动应用和批量异步刮削。
 *
 * @author OmniNest
 */
@Slf4j
@Service
public class MusicScrapeService {
    private static final int AUTO_APPLY_THRESHOLD = 50;
    private static final int SCRAPE_BATCH_SIZE = 200;
    private static final String TASK_TYPE = "MUSIC_SCRAPE";
    /** 与 MusicCoverReconciliationService 共用同一派生前缀，确保孤儿封面可被自动对账清理。 */
    private static final String COVER_RESOURCE_TYPE = "MUSIC_COVER";
    private static final String COVER_ASSET_TYPE = "COVER";
    /** 远程刮削封面严格体积上限（16 MiB），拦截超大任意远程内容写入免配额派生空间。 */
    private static final long MAX_REMOTE_COVER_BYTES = 16L * 1024 * 1024;

    /** 仍在队列或执行中的状态：用于整库刮削的幂等去重。 */
    private static final List<String> ACTIVE_TASK_STATUSES = List.of(
            TaskStatus.QUEUED.getValue(),
            TaskStatus.RUNNING.getValue(),
            TaskStatus.RETRY_WAIT.getValue()
    );

    private final MusicTrackRepository trackRepository;
    private final MusicFavoriteRepository favoriteRepository;
    private final MusicScanJobRepository scanJobRepository;
    private final MusicLibraryService musicLibraryService;
    private final NotificationPublisher notificationService;
    private final MusicCatalogService catalogService;
    private final MusicCoverRetentionService coverRetentionService;
    private final DerivedAssetStorageService derivedAssetStorageService;
    private final List<MusicMetadataProvider> metadataProviders;
    private final TaskRecordService taskRecordService;
    private final TaskDispatchService taskDispatchService;
    private final TaskHeartbeatRunner taskHeartbeatRunner;
    private final PlatformTransactionManager transactionManager;
    private final MusicCoverService musicCoverService;
    private TransactionTemplate transactionTemplate;

    public MusicScrapeService(
            MusicTrackRepository trackRepository, MusicFavoriteRepository favoriteRepository,
            MusicScanJobRepository scanJobRepository, MusicLibraryService musicLibraryService,
            NotificationPublisher notificationService, MusicCatalogService catalogService,
            MusicCoverRetentionService coverRetentionService, DerivedAssetStorageService derivedAssetStorageService,
            List<MusicMetadataProvider> metadataProviders, TaskRecordService taskRecordService,
            TaskDispatchService taskDispatchService, TaskHeartbeatRunner taskHeartbeatRunner,
            PlatformTransactionManager transactionManager) {
        this(trackRepository, favoriteRepository, scanJobRepository, musicLibraryService,
                notificationService, catalogService, coverRetentionService, derivedAssetStorageService,
                metadataProviders, taskRecordService, taskDispatchService, taskHeartbeatRunner,
                transactionManager, null);
    }

    @Autowired
    public MusicScrapeService(
            MusicTrackRepository trackRepository, MusicFavoriteRepository favoriteRepository,
            MusicScanJobRepository scanJobRepository, MusicLibraryService musicLibraryService,
            NotificationPublisher notificationService, MusicCatalogService catalogService,
            MusicCoverRetentionService coverRetentionService, DerivedAssetStorageService derivedAssetStorageService,
            List<MusicMetadataProvider> metadataProviders, TaskRecordService taskRecordService,
            TaskDispatchService taskDispatchService, TaskHeartbeatRunner taskHeartbeatRunner,
            PlatformTransactionManager transactionManager, MusicCoverService musicCoverService) {
        this.trackRepository = trackRepository;
        this.favoriteRepository = favoriteRepository;
        this.scanJobRepository = scanJobRepository;
        this.musicLibraryService = musicLibraryService;
        this.notificationService = notificationService;
        this.catalogService = catalogService;
        this.coverRetentionService = coverRetentionService;
        this.derivedAssetStorageService = derivedAssetStorageService;
        this.metadataProviders = metadataProviders;
        this.taskRecordService = taskRecordService;
        this.taskDispatchService = taskDispatchService;
        this.taskHeartbeatRunner = taskHeartbeatRunner;
        this.transactionManager = transactionManager;
        this.musicCoverService = musicCoverService;
    }

    /**
     * 初始化短事务模板：手动应用候选时封面下载在事务外，字段写入在事务内。
     */
    @PostConstruct
    void initTransactionTemplate() {
        this.transactionTemplate = new TransactionTemplate(transactionManager);
        this.transactionTemplate.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRED);
    }

    /**
     * 查询单个曲目的元数据候选。
     *
     * <p>不声明事务：{@code provider.search} 是带 1 req/s 限流的公网请求，
     * 放在只读事务里会整段占住一条数据库连接。曲目按 id 读取即为完整实体，
     * 批量刮削路径本来也是在无事务状态下调用同一方法。</p>
     *
     * @param ownerUserId 所属用户 ID
     * @param trackId 曲目 ID
     * @return 刮削候选列表
     */
    public List<MusicScrapeCandidateDto> candidates(UUID ownerUserId, UUID trackId) {
        log.info("查询刮削候选: trackId={}", trackId);
        MusicTrack track = musicLibraryService.requireTrack(ownerUserId, trackId);
        return searchCandidates(track);
    }

    /**
     * 手动应用指定元数据候选。
     *
     * <p>封面下载（公网拉取 + {@code REQUIRES_NEW} 落派生资产）必须在写事务之外完成，
     * 否则一次手动应用会长时间持有连接并额外申请第二条。</p>
     *
     * @param ownerUserId 所属用户 ID
     * @param trackId 曲目 ID
     * @param request 候选应用请求
     * @return 更新后的曲目 DTO
     */
    public MusicTrackDto applyCandidate(UUID ownerUserId, UUID trackId, MusicScrapeApplyRequest request) {
        log.info("手动应用刮削结果: trackId={}, provider={}", trackId, request.provider());
        MusicTrack track = musicLibraryService.requireTrack(ownerUserId, trackId);
        UUID coverFileId = request.coverUrl() == null || request.coverUrl().isBlank()
                ? null
                : storeRemoteCover(ownerUserId, trackId, request.coverUrl());
        try {
            return transactionTemplate.execute(status ->
                    applyCandidateInTransaction(ownerUserId, track, request, coverFileId));
        } catch (RuntimeException ex) {
            deleteDerivedCoverQuietly(ownerUserId, coverFileId);
            throw ex;
        }
    }

    private MusicTrackDto applyCandidateInTransaction(
            UUID ownerUserId,
            MusicTrack track,
            MusicScrapeApplyRequest request,
            UUID coverFileId
    ) {
        UUID trackId = track.getId();
        UUID previousArtistId = track.getArtistId();
        UUID previousAlbumId = track.getAlbumId();
        UUID snapshotCoverFileId = MusicMetadataService.originalCoverFileId(track);
        UUID previousCoverFileId = track.getCoverFileId();

        MusicMetadataService.clearOriginal(track);
        MusicMetadataService.resetCoverOverride(track);

        Map<String, Object> externalIds = candidateExternalIds(request);
        Map<String, Object> providerMetadata = candidateProviderMetadata(request);
        String musicBrainzArtistId = text(externalIds.get("musicbrainzArtistId"));
        String musicBrainzReleaseId = text(externalIds.get("musicbrainzReleaseId"));
        String musicBrainzReleaseGroupId = text(externalIds.get("musicbrainzReleaseGroupId"));

        var artist = catalogService.resolveArtist(
                ownerUserId,
                request.artistName(),
                musicBrainzArtistId,
                providerMetadata
        );
        var album = catalogService.resolveAlbum(
                ownerUserId,
                request.albumTitle(),
                request.artistName(),
                request.releaseDate(),
                musicBrainzReleaseId,
                musicBrainzReleaseGroupId,
                providerMetadata
        );

        track.setTitle(request.title().trim());
        track.setArtistName(request.artistName().trim());
        track.setAlbumTitle(request.albumTitle().trim());
        track.setReleaseDate(request.releaseDate());
        track.setTrackNumber(request.trackNumber());
        track.setDiscNumber(request.discNumber());
        if (request.durationSeconds() != null && request.durationSeconds() > 0) {
            track.setDurationSeconds(request.durationSeconds());
        }
        if (request.genre() != null && !request.genre().isBlank()) {
            track.setGenre(request.genre().trim());
        }
        track.setArtistId(artist.getId());
        track.setAlbumId(album.getId());
        mergeExternalId(track.getExternalIds(), "musicbrainzRecordingId", request.externalId());
        mergeExternalId(track.getExternalIds(), "musicbrainzReleaseId", musicBrainzReleaseId);
        mergeExternalId(track.getExternalIds(), "musicbrainzReleaseGroupId", musicBrainzReleaseGroupId);
        mergeExternalId(track.getExternalIds(), "musicbrainzArtistId", musicBrainzArtistId);
        track.getProviderMetadata().put("musicbrainz", providerMetadata);
        if (request.coverUrl() != null && !request.coverUrl().isBlank()) {
            track.getProviderMetadata().put("coverUrl", request.coverUrl().trim());
        }
        if (request.score() != null) {
            track.getProviderMetadata().put("musicbrainzScore", request.score());
        }
        track.setMetadataStatus(MetadataStatus.MATCHED.getValue());
        trackRepository.save(track);

        // 手动应用候选的意图就是纠错：允许替换旧封面并按引用回收旧资产。
        applyDownloadedCover(track, coverFileId);
        if (snapshotCoverFileId != null
                && !snapshotCoverFileId.equals(previousCoverFileId)
                && !snapshotCoverFileId.equals(track.getCoverFileId())) {
            releaseCoverQuietly(track.getOwnerUserId(), snapshotCoverFileId);
        }

        catalogService.refreshStatistics(ownerUserId, previousArtistId, previousAlbumId, track);
        return musicLibraryService.toTrackDto(track, isFavorite(ownerUserId, trackId));
    }

    private UUID storeRemoteCover(UUID ownerUserId, UUID trackId, String coverUrl) {
        UUID coverFileId = null;
        try {
            UUID resourceId = UUID.randomUUID();
            coverFileId = derivedAssetStorageService.storeRemote(new DerivedAssetRequest(
                    ownerUserId,
                    coverUrl.trim(),
                    COVER_RESOURCE_TYPE,
                    resourceId,
                    COVER_ASSET_TYPE,
                    "cover-" + trackId + ".jpg",
                    "image/jpeg",
                    SpaceType.PERSONAL
            ));
            if (coverFileId != null
                    && musicCoverService != null
                    && !musicCoverService.validateStoredCoverAsset(ownerUserId, coverFileId, MAX_REMOTE_COVER_BYTES)) {
                log.warn("[封面校验拦截] 远程内容超限或非有效图片，已清理: trackId={}, coverFileId={}", trackId, coverFileId);
                deleteDerivedCoverQuietly(ownerUserId, coverFileId);
                return null;
            }
            return coverFileId;
        } catch (RuntimeException ex) {
            deleteDerivedCoverQuietly(ownerUserId, coverFileId);
            log.warn("[封面下载失败] trackId={}, errorType={}", trackId, ex.getClass().getSimpleName());
            return null;
        }
    }

    private void deleteDerivedCoverQuietly(UUID ownerUserId, UUID coverFileId) {
        if (ownerUserId == null || coverFileId == null) {
            return;
        }
        try {
            derivedAssetStorageService.deleteOwned(ownerUserId, coverFileId);
        } catch (RuntimeException ex) {
            log.warn("远程封面补偿清理失败: coverFileId={}, errorType={}", coverFileId, ex.getClass().getSimpleName());
        }
    }

    /**
     * 在事务内把已下载封面回填到曲目，并按引用回收被替换的旧资产。
     */
    private void applyDownloadedCover(MusicTrack track, UUID coverFileId) {
        if (coverFileId == null) {
            return;
        }
        UUID previousCoverFileId = track.getCoverFileId();
        applyCoverFileId(track, coverFileId);
        if (previousCoverFileId != null && !previousCoverFileId.equals(coverFileId)) {
            releaseCoverQuietly(track.getOwnerUserId(), previousCoverFileId);
        }
    }

    /**
     * 创建音乐库批量刮削任务并发布到任务队列。
     *
     * @param ownerUserId 所属用户 ID
     * @param force 是否强制覆盖已匹配条目
     * @return 刮削任务 DTO
     */
    @Transactional(rollbackFor = Exception.class)
    public MusicScanJobDto scrapeLibrary(UUID ownerUserId, boolean force) {
        // 整库刮削是重任务：已有排队或执行中的同类任务时直接复用，
        // 否则连点会把多份 MusicBrainz 全库作业刷进队列。
        MusicScanJob running = taskRecordService
                .findActiveTaskForOwner(ownerUserId, TASK_TYPE, ACTIVE_TASK_STATUSES)
                .flatMap(task -> scanJobRepository.findByIdAndOwnerUserId(task.getId(), ownerUserId))
                .orElse(null);
        if (running != null) {
            return toDto(running);
        }
        UUID taskId = UUID.randomUUID();
        taskRecordService.createQueuedTask(taskId, ownerUserId, TASK_TYPE, QueueNames.MUSIC_SCRAPE_ROUTING_KEY, Map.of(
                "jobId", taskId.toString(),
                "ownerUserId", ownerUserId.toString(),
                "force", force
        ));
        MusicScanJob job = new MusicScanJob();
        job.setId(taskId);
        job.setTaskId(taskId);
        job.setOwnerUserId(ownerUserId);
        job.setStatus(TaskStatus.QUEUED.getValue());
        job.setMessage("MusicBrainz 刮削任务已排队");
        job.setDetails(scrapeDetails(force, 0, 0, 0, 0, 0));
        scanJobRepository.save(job);

        MusicScrapeEvent event = new MusicScrapeEvent(taskId, ownerUserId, force);
        // 任务记录与 Outbox 投递行在同一事务提交，避免"记录已建而消息丢失"的僵尸任务。
        taskDispatchService.enqueue(
                taskId,
                QueueNames.TASK_EXCHANGE,
                QueueNames.MUSIC_SCRAPE_ROUTING_KEY,
                event
        );
        return toDto(job);
    }

    /**
     * 执行音乐库批量刮削任务，由 Worker 消费者调用。
     *
     * @param jobId 任务 ID
     * @param ownerUserId 所属用户 ID
     * @param force 是否强制覆盖已匹配条目
     */
    // 长任务由任务记录和逐项保存维护状态，不使用跨整库扫描的长事务。
    public void executeScrapeLibrary(UUID jobId, UUID ownerUserId, boolean force) {
        MusicScanJob job = scanJobRepository.findById(jobId)
                .orElseThrow(() -> new BusinessException(ErrorCode.NOT_FOUND, "音乐刮削任务不存在"));
        if (!ownerUserId.equals(job.getOwnerUserId())) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "无权执行音乐刮削任务");
        }
        UUID taskId = systemTaskId(job);
        if (!taskRecordService.claimForExecution(taskId, "SCRAPING")) {
            return;
        }
        long totalTracks = trackRepository.countVisibleByOwnerUserId(ownerUserId);
        log.info("开始批量刮削: jobId={}, userId={}, trackCount={}, force={}", jobId, ownerUserId, totalTracks, force);
        job.setStatus(TaskStatus.RUNNING.getValue());
        job.setMessage("MusicBrainz 刮削中");
        job.setDetails(scrapeDetails(force, 0, 0, 0, 0, 0));
        // executeScrapeLibrary 无外层事务，job 为脱管实体：merge 返回的新受管实例
        // 才携带推进后的 version；不接住返回值则后续每次保存仍带旧版本，
        // 必然触发乐观锁异常并使任务行停留在 RUNNING（同 D-009）。
        job = scanJobRepository.save(job);

        int processed = 0;
        int matched = 0;
        int skipped = 0;
        int unmatched = 0;
        int failed = 0;
        int visited = 0;

        // 逐曲目刮削要走 1 req/s 限流的公网查询与封面下载，处理 20 首就可能超过
        // 恢复调度器的 stale 阈值；独立心跳线程只刷新 heartbeat_at，
        // 进度仍由 updateScrapeProgress 按批推进。
        try (TaskHeartbeatRunner.Heartbeat ignored = taskHeartbeatRunner.start(taskId)) {
            Set<UUID> favoriteTrackIds = Set.copyOf(
                    favoriteRepository.findFavoriteTrackIdsByOwnerUserId(ownerUserId));

            // N+1 优化：artist/album 缓存加批量统计刷新。
            Map<String, MusicArtist> artistCache = new LinkedHashMap<>();
            Map<String, MusicAlbum> albumCache = new LinkedHashMap<>();
            // 同专辑多曲目共用同一封面地址：缓存已入库的派生节点，避免重复下载与重复建对象。
            Map<String, UUID> coverCache = new LinkedHashMap<>();
            Set<UUID> affectedArtistIds = new HashSet<>();
            Set<UUID> affectedAlbumIds = new HashSet<>();

            UUID cursor = new UUID(0L, 0L);
            while (true) {
                List<MusicTrack> batch = trackRepository.findScrapePageAfter(
                        ownerUserId, cursor, PageRequest.of(0, SCRAPE_BATCH_SIZE));
                if (batch.isEmpty()) {
                    break;
                }
                for (MusicTrack track : batch) {
                    visited++;
                    if (!force && shouldSkip(track)) {
                        log.debug("[刮削] 跳过: trackId={}, status={}",
                                track.getId(), track.getMetadataStatus());
                        skipped++;
                        job = updateScrapeProgress(job, totalTracks, visited, force, processed, matched, skipped, unmatched, failed);
                        continue;
                    }
                    processed++;
                    try {
                        List<MusicScrapeCandidateDto> candidates = searchCandidates(track);
                        MusicScrapeCandidateDto best = candidates.isEmpty() ? null : candidates.get(0);
                        if (best == null || (best.score() != null && best.score() < AUTO_APPLY_THRESHOLD)) {
                            Integer bestScore = best == null ? null : best.score();
                            log.info("[刮削] 未命中: trackId={}, 候选数={}, 最佳score={} (阈值={})",
                                    track.getId(), candidates.size(), bestScore, AUTO_APPLY_THRESHOLD);
                            unmatched++;
                            job = updateScrapeProgress(job, totalTracks, visited, force, processed, matched, skipped, unmatched, failed);
                            continue;
                        }
                        log.info("[刮削] 命中: trackId={}, score={}", track.getId(), best.score());
                        applyCandidateBatchCached(ownerUserId, track, best,
                                favoriteTrackIds.contains(track.getId()), force,
                                artistCache, albumCache,
                                affectedArtistIds, affectedAlbumIds, coverCache);
                        matched++;
                    } catch (RuntimeException ex) {
                        log.warn("刮削失败: trackId={}, errorType={}",
                                track.getId(), ex.getClass().getSimpleName());
                        failed++;
                    }
                    job = updateScrapeProgress(job, totalTracks, visited, force, processed, matched, skipped, unmatched, failed);
                }
                cursor = batch.getLast().getId();
                if (batch.size() < SCRAPE_BATCH_SIZE) {
                    break;
                }
            }

            // 批量刷新统计，每个 artist/album 只刷新一次。
            log.info("批量刷新统计: artists={}, albums={}", affectedArtistIds.size(), affectedAlbumIds.size());
            catalogService.refreshStatisticsBatch(ownerUserId, affectedArtistIds, affectedAlbumIds);
            job.setStatus(TaskStatus.COMPLETED.getValue());
            job.setScannedFiles(processed);
            job.setMessage("MusicBrainz 刮削完成，已命中 " + matched + " 个条目");
            job.setDetails(scrapeDetails(force, processed, matched, skipped, unmatched, failed));
            job = scanJobRepository.save(job);
            taskRecordService.markCompleted(systemTaskId(job), new LinkedHashMap<>(Map.of(
                    "processed", processed,
                    "matched", matched,
                    "skipped", skipped,
                    "unmatched", unmatched,
                    "failed", failed
            )));
            log.info("批量刮削完成: jobId={}, matched={}, skipped={}, unmatched={}, failed={}",
                    job.getId(), matched, skipped, unmatched, failed);
            notificationService.notifyOrLog(ownerUserId, "TASK_COMPLETED",
                    "音乐刮削完成", "已命中 " + matched + " 个条目",
                    Map.of("jobId", job.getId().toString(), "matched", matched));
        } catch (RuntimeException ex) {
            log.error("音乐刮削任务失败: jobId={}", jobId, ex);
            // 与扫描同口径：瞬态失败且仍可重试时不写终态，交 MusicTaskRetryService
            // 置 RETRY_WAIT；否则一次网络抖动就会让重试消息被终态守卫丢掉。
            boolean terminal = isNonRetryable(ex) || taskRecordService.hasExhaustedRetries(taskId);
            // 失败路径按 id 重新加载最新版本实体后再写终态，避免此前保存抛出的
            // 乐观锁异常在收尾时二次抛出、使任务行永久停留在 RUNNING。
            MusicScanJob failedJob = scanJobRepository.findById(jobId).orElse(job);
            failedJob.setStatus(terminal ? TaskStatus.FAILED.getValue() : TaskStatus.RUNNING.getValue());
            failedJob.setMessage(terminal
                    ? "音乐刮削失败: " + ex.getMessage()
                    : "音乐刮削失败，等待重试: " + ex.getMessage());
            failedJob.setDetails(scrapeDetails(force, processed, matched, skipped, unmatched, failed));
            scanJobRepository.save(failedJob);
            if (terminal) {
                // 失败通知只在终态发一次：重试期间由重试服务在死信终态统一收口。
                notificationService.notifyOrLog(ownerUserId, "TASK_FAILED",
                        "音乐刮削失败", "刮削失败: " + ex.getMessage(),
                        Map.of("jobId", job.getId().toString()));
            }
            throw ex;
        }
    }

    /**
     * 明确的业务错误没有重试价值；网络、依赖不可用与未分类运行时异常都按瞬时故障处理。
     */
    private boolean isNonRetryable(Throwable exception) {
        if (!(exception instanceof BusinessException businessException)) {
            return false;
        }
        return switch (businessException.errorCode()) {
            case PARAM_ERROR, BAD_REQUEST, VALIDATION_FAILED, NOT_FOUND, TASK_NOT_FOUND,
                    FORBIDDEN, FILE_NOT_FOUND, MUSIC_PLATFORM_NOT_CONNECTED,
                    MUSIC_PLATFORM_AUTH_EXPIRED -> true;
            default -> false;
        };
    }

    private MusicScanJob updateScrapeProgress(
            MusicScanJob job,
            long totalTracks,
            int visited,
            boolean force,
            int processed,
            int matched,
            int skipped,
            int unmatched,
            int failed
    ) {
        job.setScannedFiles(processed);
        job.setDetails(scrapeDetails(force, processed, matched, skipped, unmatched, failed));
        if (totalTracks > 0 && (visited == totalTracks || visited % 20 == 0)) {
            int progress = 10 + (int) Math.floor((visited * 80.0) / totalTracks);
            taskRecordService.updateExecution(systemTaskId(job), "SCRAPING", progress);
            // 脱管实体 merge 返回携带新版本号的实例，必须回传给调用方，
            // 否则下一次保存仍携带旧版本触发乐观锁异常（同 D-009）。
            return scanJobRepository.save(job);
        }
        return job;
    }

    private UUID systemTaskId(MusicScanJob job) {
        return job.getTaskId() == null ? job.getId() : job.getTaskId();
    }

    private String scrapeDetails(boolean force, int processed, int matched, int skipped, int unmatched, int failed) {
        return JsonSupport.toJson(new LinkedHashMap<>(Map.of(
                "force", force,
                "processed", processed,
                "matched", matched,
                "skipped", skipped,
                "unmatched", unmatched,
                "failed", failed
        )));
    }

    private List<MusicScrapeCandidateDto> searchCandidates(MusicTrack track) {
        if (metadataProviders.isEmpty()) {
            log.debug("无元数据提供者注册，跳过: trackId={}", track.getId());
            return List.of();
        }
        List<MusicScrapeCandidateDto> candidates = new ArrayList<>();
        for (MusicMetadataProvider provider : metadataProviders) {
            List<MusicScrapeCandidateDto> providerCandidates = provider.search(track);
            log.info("提供者返回候选: provider={}, count={}, trackId={}",
                    provider.providerName(), providerCandidates.size(), track.getId());
            candidates.addAll(providerCandidates);
        }
        candidates.sort((left, right) -> Integer.compare(
                right.score() == null ? 0 : right.score(),
                left.score() == null ? 0 : left.score()
        ));
        return candidates;
    }

    private boolean shouldSkip(MusicTrack track) {
        if (MetadataStatus.MANUAL.getValue().equals(track.getMetadataStatus())) {
            return true;
        }
        Object recordingId = track.getExternalIds() == null ? null : track.getExternalIds().get("musicbrainzRecordingId");
        return recordingId != null && !recordingId.toString().isBlank();
    }

    private MusicScanJobDto toDto(MusicScanJob job) {
        return new MusicScanJobDto(
                job.getId(),
                job.getStatus(),
                scanProgress(job),
                job.getScannedFiles(),
                job.getMessage(),
                job.getDetails(),
                job.getCreatedAt(),
                job.getUpdatedAt()
        );
    }

    private int scanProgress(MusicScanJob job) {
        return switch (job.getStatus()) {
            case "COMPLETED" -> 100;
            case "FAILED" -> 100;
            case "RUNNING" -> 50;
            default -> 0;
        };
    }

    private boolean isFavorite(UUID ownerUserId, UUID trackId) {
        return favoriteRepository.findByOwnerUserIdAndTrackId(ownerUserId, trackId).isPresent();
    }

    private void applyCandidateBatch(UUID ownerUserId, MusicTrack track, MusicScrapeCandidateDto candidate, boolean favorite) {
        UUID previousArtistId = track.getArtistId();
        UUID previousAlbumId = track.getAlbumId();

        Map<String, Object> externalIds = candidate.externalIds() == null ? new LinkedHashMap<>() : new LinkedHashMap<>(candidate.externalIds());
        Map<String, Object> providerMetadata = candidate.providerMetadata() == null ? new LinkedHashMap<>() : new LinkedHashMap<>(candidate.providerMetadata());
        String musicBrainzArtistId = text(externalIds.get("musicbrainzArtistId"));
        String musicBrainzReleaseId = text(externalIds.get("musicbrainzReleaseId"));
        String musicBrainzReleaseGroupId = text(externalIds.get("musicbrainzReleaseGroupId"));

        var artist = catalogService.resolveArtist(ownerUserId, candidate.artistName(), musicBrainzArtistId, providerMetadata);
        var album = catalogService.resolveAlbum(ownerUserId, candidate.albumTitle(), candidate.artistName(),
                candidate.releaseDate(), musicBrainzReleaseId, musicBrainzReleaseGroupId, providerMetadata);

        track.setTitle(candidate.title().trim());
        track.setArtistName(candidate.artistName().trim());
        track.setAlbumTitle(candidate.albumTitle().trim());
        track.setReleaseDate(candidate.releaseDate());
        track.setTrackNumber(candidate.trackNumber());
        track.setDiscNumber(candidate.discNumber());
        if (candidate.durationSeconds() != null && candidate.durationSeconds() > 0) {
            track.setDurationSeconds(candidate.durationSeconds());
        }
        if (candidate.genre() != null && !candidate.genre().isBlank()) {
            track.setGenre(candidate.genre().trim());
        }
        track.setArtistId(artist.getId());
        track.setAlbumId(album.getId());
        mergeExternalId(track.getExternalIds(), "musicbrainzRecordingId", candidate.externalId());
        mergeExternalId(track.getExternalIds(), "musicbrainzReleaseId", musicBrainzReleaseId);
        mergeExternalId(track.getExternalIds(), "musicbrainzReleaseGroupId", musicBrainzReleaseGroupId);
        mergeExternalId(track.getExternalIds(), "musicbrainzArtistId", musicBrainzArtistId);
        track.getProviderMetadata().put("musicbrainz", providerMetadata);
        if (candidate.coverUrl() != null && !candidate.coverUrl().isBlank()) {
            track.getProviderMetadata().put("coverUrl", candidate.coverUrl().trim());
        }
        if (candidate.score() != null) {
            track.getProviderMetadata().put("musicbrainzScore", candidate.score());
        }
        track.setMetadataStatus(MetadataStatus.MATCHED.getValue());
        trackRepository.save(track);
        log.info("[刮削应用] trackId={}, score={}, hasCover={}, mbRecordingIdPresent={}",
                track.getId(), candidate.score(), candidate.coverUrl() != null && !candidate.coverUrl().isBlank(),
                externalIds.get("musicbrainzRecordingId") != null);

        // 未缓存的批量路径没有 force 上下文：保持“已有封面不覆盖”的旧语义。
        downloadCover(ownerUserId, track, candidate.coverUrl(), false, null);

        catalogService.refreshStatistics(ownerUserId, previousArtistId, previousAlbumId, track);
    }

    /**
     * 带缓存的批量刮削应用。使用 artist/album 缓存减少 DB 查询，
     * 收集受影响的 ID 用于后续批量刷新统计。
     */
    private void applyCandidateBatchCached(
            UUID ownerUserId, MusicTrack track, MusicScrapeCandidateDto candidate, boolean favorite,
            boolean force,
            Map<String, MusicArtist> artistCache,
            Map<String, MusicAlbum> albumCache,
            Set<UUID> affectedArtistIds, Set<UUID> affectedAlbumIds,
            Map<String, UUID> coverCache
    ) {
        UUID previousArtistId = track.getArtistId();
        UUID previousAlbumId = track.getAlbumId();

        Map<String, Object> externalIds = candidate.externalIds() == null ? new LinkedHashMap<>() : new LinkedHashMap<>(candidate.externalIds());
        Map<String, Object> providerMetadata = candidate.providerMetadata() == null ? new LinkedHashMap<>() : new LinkedHashMap<>(candidate.providerMetadata());
        String musicBrainzArtistId = text(externalIds.get("musicbrainzArtistId"));
        String musicBrainzReleaseId = text(externalIds.get("musicbrainzReleaseId"));
        String musicBrainzReleaseGroupId = text(externalIds.get("musicbrainzReleaseGroupId"));

        var artist = catalogService.resolveArtistCached(ownerUserId, candidate.artistName(),
                musicBrainzArtistId, providerMetadata, artistCache);
        var album = catalogService.resolveAlbumCached(ownerUserId, candidate.albumTitle(), candidate.artistName(),
                candidate.releaseDate(), musicBrainzReleaseId, musicBrainzReleaseGroupId, providerMetadata, albumCache);

        track.setTitle(candidate.title().trim());
        track.setArtistName(candidate.artistName().trim());
        track.setAlbumTitle(candidate.albumTitle().trim());
        track.setReleaseDate(candidate.releaseDate());
        track.setTrackNumber(candidate.trackNumber());
        track.setDiscNumber(candidate.discNumber());
        if (candidate.durationSeconds() != null && candidate.durationSeconds() > 0) {
            track.setDurationSeconds(candidate.durationSeconds());
        }
        if (candidate.genre() != null && !candidate.genre().isBlank()) {
            track.setGenre(candidate.genre().trim());
        }
        track.setArtistId(artist.getId());
        track.setAlbumId(album.getId());
        mergeExternalId(track.getExternalIds(), "musicbrainzRecordingId", candidate.externalId());
        mergeExternalId(track.getExternalIds(), "musicbrainzReleaseId", musicBrainzReleaseId);
        mergeExternalId(track.getExternalIds(), "musicbrainzReleaseGroupId", musicBrainzReleaseGroupId);
        mergeExternalId(track.getExternalIds(), "musicbrainzArtistId", musicBrainzArtistId);
        track.getProviderMetadata().put("musicbrainz", providerMetadata);
        if (candidate.coverUrl() != null && !candidate.coverUrl().isBlank()) {
            track.getProviderMetadata().put("coverUrl", candidate.coverUrl().trim());
        }
        if (candidate.score() != null) {
            track.getProviderMetadata().put("musicbrainzScore", candidate.score());
        }
        track.setMetadataStatus(MetadataStatus.MATCHED.getValue());
        trackRepository.save(track);
        log.info("[刮削应用] trackId={}, score={}, hasCover={}, mbRecordingIdPresent={}",
                track.getId(), candidate.score(), candidate.coverUrl() != null && !candidate.coverUrl().isBlank(),
                externalIds.get("musicbrainzRecordingId") != null);

        // 自动扫描默认保留原封面；显式强制重刮时才覆盖，并复用同专辑已下载的封面。
        downloadCover(ownerUserId, track, candidate.coverUrl(), force, coverCache);

        // 收集受影响的 artist/album ID（不逐个刷新，最后批量刷新）
        if (previousArtistId != null) affectedArtistIds.add(previousArtistId);
        affectedArtistIds.add(artist.getId());
        if (previousAlbumId != null) affectedAlbumIds.add(previousAlbumId);
        affectedAlbumIds.add(album.getId());
    }

    private void mergeExternalId(Map<String, Object> externalIds, String key, String value) {
        if (externalIds == null || value == null || value.isBlank()) {
            return;
        }
        externalIds.put(key, value.trim());
    }

    private Map<String, Object> candidateExternalIds(MusicScrapeApplyRequest request) {
        Map<String, Object> values = request.externalIds() == null ? new LinkedHashMap<>() : new LinkedHashMap<>(request.externalIds());
        mergeExternalId(values, "musicbrainzRecordingId", request.externalId());
        return values;
    }

    private Map<String, Object> candidateProviderMetadata(MusicScrapeApplyRequest request) {
        Map<String, Object> values = request.providerMetadata() == null ? new LinkedHashMap<>() : new LinkedHashMap<>(request.providerMetadata());
        values.putIfAbsent("provider", request.provider());
        values.putIfAbsent("coverUrl", request.coverUrl());
        values.putIfAbsent("score", request.score());
        return values;
    }

    private String text(Object value) {
        return value == null ? null : value.toString();
    }

    /**
     * 下载封面图片到 MinIO 并设置 track.coverFileId。
     * 跳过条件：coverUrl 为空、track 已有 coverFileId、或下载失败。
     */
    private void downloadCover(
            UUID ownerUserId,
            MusicTrack track,
            String coverUrl,
            boolean overwriteExisting,
            Map<String, UUID> coverCache
    ) {
        if (coverUrl == null || coverUrl.isBlank()) {
            return;
        }
        if (!overwriteExisting && track.getCoverFileId() != null) {
            log.debug("封面已存在，跳过下载: trackId={}, coverFileId={}", track.getId(), track.getCoverFileId());
            return;
        }
        String cacheKey = coverUrl.trim();
        UUID cached = coverCache == null ? null : coverCache.get(cacheKey);
        if (cached != null) {
            applyCoverFileId(track, cached);
            return;
        }
        UUID previousCoverFileId = track.getCoverFileId();
        UUID coverFileId = storeRemoteCover(ownerUserId, track.getId(), cacheKey);
        if (coverFileId == null) {
            return;
        }
        applyCoverFileId(track, coverFileId);
        if (coverCache != null) {
            coverCache.put(cacheKey, coverFileId);
        }
        if (previousCoverFileId != null && !previousCoverFileId.equals(coverFileId)) {
            releaseCoverQuietly(track.getOwnerUserId(), previousCoverFileId);
        }
        log.info("[封面下载] trackId={}, coverFileId={}", track.getId(), coverFileId);
    }

    private void applyCoverFileId(MusicTrack track, UUID coverFileId) {
        if (coverFileId.equals(track.getCoverFileId())) {
            return;
        }
        track.setCoverFileId(coverFileId);
        trackRepository.save(track);
    }

    private void releaseCoverQuietly(UUID ownerUserId, UUID coverFileId) {
        try {
            coverRetentionService.releaseUnreferenced(ownerUserId, coverFileId);
        } catch (RuntimeException ex) {
            log.warn("旧封面回收失败: coverFileId={}, errorType={}",
                    coverFileId, ex.getClass().getSimpleName());
        }
    }
}
