package com.omninest.modules.music.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.json.JsonSupport;
import com.omninest.common.messaging.QueueNames;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.file.service.DerivedAssetRequest;
import com.omninest.modules.file.service.DerivedAssetStorageService;
import com.omninest.modules.media.domain.MetadataStatus;
import com.omninest.modules.media.service.MediaSyncEventService;
import com.omninest.modules.music.domain.MusicAlbum;
import com.omninest.modules.music.domain.MusicArtist;
import com.omninest.modules.music.domain.MusicScanJob;
import com.omninest.modules.music.domain.MusicTrack;
import com.omninest.common.sync.SyncAction;
import com.omninest.common.sync.SyncScope;
import com.omninest.modules.music.dto.MusicDtos.MusicScanJobDto;
import com.omninest.modules.music.dto.MusicDtos.MusicScrapeApplyRequest;
import com.omninest.modules.music.dto.MusicDtos.MusicScrapeCandidateDto;
import com.omninest.modules.music.dto.MusicDtos.MusicTrackDto;
import com.omninest.modules.music.event.MusicScrapeEvent;
import com.omninest.modules.music.repository.MusicFavoriteRepository;
import com.omninest.modules.music.repository.MusicScanJobRepository;
import com.omninest.modules.music.repository.MusicTrackRepository;
import com.omninest.modules.notification.port.NotificationPublisher;
import com.omninest.modules.task.domain.TaskStatus;
import com.omninest.modules.task.service.TaskDispatchService;
import com.omninest.modules.task.service.TaskHeartbeatRunner;
import com.omninest.modules.task.service.TaskRecordService;
import jakarta.annotation.PostConstruct;
import java.io.ByteArrayInputStream;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * 音乐元数据刮削服务，负责多源候选查询（iTunes + MusicBrainz）、安全封面预览代理、
 * 字段级手动应用（含 LRCLIB 同步歌词与原始快照保留）以及瀑布流整库异步刮削。
 *
 * @author OmniNest
 */
@Slf4j
@Service
public class MusicScrapeService {
    private static final int AUTO_APPLY_THRESHOLD = 50;
    /** 整库瀑布流短路阈值：主力源（iTunes）达到该分数且带封面时，跳过低速兜底源。 */
    private static final int WATERFALL_SATISFIED_THRESHOLD = 75;
    private static final int SCRAPE_BATCH_SIZE = 200;
    private static final String TASK_TYPE = "MUSIC_SCRAPE";
    /** 与 MusicCoverReconciliationService 共用同一派生前缀，确保孤儿封面可被自动对账清理。 */
    private static final String COVER_RESOURCE_TYPE = "MUSIC_COVER";
    private static final String COVER_ASSET_TYPE = "COVER";
    /** 远程刮削封面严格体积上限（16 MiB），拦截超大任意远程内容写入免配额派生空间。 */
    private static final long MAX_REMOTE_COVER_BYTES = 16L * 1024 * 1024;
    /** 封面预览代理上限（4 MiB）。 */
    private static final int MAX_PREVIEW_COVER_BYTES = 4 * 1024 * 1024;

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
    private final MusicOutboundHttpClient outboundHttpClient;
    private final MusicCoverAssetStore coverAssetStore;
    private final LrclibLyricsService lrclibLyricsService;
    private final MusicRuntimeConfigService configService;
    private final MediaSyncEventService syncEventService;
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
                transactionManager, null, null, null, null, null, null);
    }

    public MusicScrapeService(
            MusicTrackRepository trackRepository, MusicFavoriteRepository favoriteRepository,
            MusicScanJobRepository scanJobRepository, MusicLibraryService musicLibraryService,
            NotificationPublisher notificationService, MusicCatalogService catalogService,
            MusicCoverRetentionService coverRetentionService, DerivedAssetStorageService derivedAssetStorageService,
            List<MusicMetadataProvider> metadataProviders, TaskRecordService taskRecordService,
            TaskDispatchService taskDispatchService, TaskHeartbeatRunner taskHeartbeatRunner,
            PlatformTransactionManager transactionManager, MusicCoverService musicCoverService) {
        this(trackRepository, favoriteRepository, scanJobRepository, musicLibraryService,
                notificationService, catalogService, coverRetentionService, derivedAssetStorageService,
                metadataProviders, taskRecordService, taskDispatchService, taskHeartbeatRunner,
                transactionManager, musicCoverService, null, null, null, null, null);
    }

    @Autowired
    public MusicScrapeService(
            MusicTrackRepository trackRepository, MusicFavoriteRepository favoriteRepository,
            MusicScanJobRepository scanJobRepository, MusicLibraryService musicLibraryService,
            NotificationPublisher notificationService, MusicCatalogService catalogService,
            MusicCoverRetentionService coverRetentionService, DerivedAssetStorageService derivedAssetStorageService,
            List<MusicMetadataProvider> metadataProviders, TaskRecordService taskRecordService,
            TaskDispatchService taskDispatchService, TaskHeartbeatRunner taskHeartbeatRunner,
            PlatformTransactionManager transactionManager, MusicCoverService musicCoverService,
            MusicOutboundHttpClient outboundHttpClient, MusicCoverAssetStore coverAssetStore,
            LrclibLyricsService lrclibLyricsService, MusicRuntimeConfigService configService,
            MediaSyncEventService syncEventService) {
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
        this.outboundHttpClient = outboundHttpClient;
        this.coverAssetStore = coverAssetStore;
        this.lrclibLyricsService = lrclibLyricsService;
        this.configService = configService;
        this.syncEventService = syncEventService;
    }

    /**
     * 初始化短事务模板：手动应用候选时封面下载在事务外，字段写入在事务内。
     */
    @PostConstruct
    void initTransactionTemplate() {
        this.transactionTemplate = new TransactionTemplate(transactionManager);
        this.transactionTemplate.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRED);
    }

    /** 查询单个曲目的元数据候选（默认使用曲目标签与全部已启用源）。 */
    public List<MusicScrapeCandidateDto> candidates(UUID ownerUserId, UUID trackId) {
        return candidates(ownerUserId, trackId, null, null, null);
    }

    /**
     * 查询单个曲目的元数据候选，支持手动关键词、艺人精修与指定数据源筛选。
     *
     * <p>不声明事务：公网查询放在只读事务里会整段占住一条数据库连接。</p>
     *
     * @param ownerUserId 所属用户 ID
     * @param trackId 曲目 ID
     * @param customQuery 用户手动输入的搜索词（可为空）
     * @param customArtist 用户手动输入的艺人过滤词（可为空）
     * @param providerFilter 指定提供方（{@code all} / {@code itunes} / {@code musicbrainz}）
     * @return 排序后的刮削候选列表
     */
    public List<MusicScrapeCandidateDto> candidates(
            UUID ownerUserId,
            UUID trackId,
            String customQuery,
            String customArtist,
            String providerFilter
    ) {
        log.info("查询音乐刮削候选: trackId={}, providerFilter={}", trackId, providerFilter);
        MusicTrack track = musicLibraryService.requireTrack(ownerUserId, trackId);
        return searchCandidates(track, customQuery, customArtist, providerFilter, false);
    }

    /**
     * 经服务端统一出站客户端代理拉取远程封面预览字节。
     *
     * @param coverUrl 候选封面 URL（需符合白名单主机规则）
     * @return 封面字节与 MIME 描述
     */
    public MusicOutboundHttpClient.MusicCoverDraft previewCover(String coverUrl) {
        if (outboundHttpClient == null) {
            throw new BusinessException(ErrorCode.NOT_FOUND, "封面预览服务未就绪");
        }
        MusicOutboundHttpClient.MusicCoverDraft draft =
                outboundHttpClient.downloadCoverImage(coverUrl, MAX_PREVIEW_COVER_BYTES);
        if (draft == null) {
            throw new BusinessException(ErrorCode.NOT_FOUND, "未能加载远程封面预览");
        }
        return draft;
    }

    /**
     * 手动应用指定元数据候选（支持全量应用与字段级勾选 Diff，且自动保留原始元数据快照）。
     *
     * <p>封面下载必须在写事务之外完成，避免公网 IO 长时间占用数据库连接。</p>
     *
     * @param ownerUserId 所属用户 ID
     * @param trackId 曲目 ID
     * @param request 候选应用请求
     * @return 更新后的曲目 DTO
     */
    public MusicTrackDto applyCandidate(UUID ownerUserId, UUID trackId, MusicScrapeApplyRequest request) {
        log.info("手动应用刮削结果: trackId={}, provider={}", trackId, request.provider());
        MusicTrack track = musicLibraryService.requireTrack(ownerUserId, trackId);
        Set<String> selectedFields = normalizeFields(request.fields());
        boolean fullApply = selectedFields.isEmpty();

        if ((fullApply || selectedFields.contains("title")) && !hasText(request.title())) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "曲目标题不能为空");
        }
        boolean applyCover = fullApply || selectedFields.contains("cover");
        String effectiveCoverUrl = resolveHdCoverUrl(request);
        UUID coverFileId = !applyCover || !hasText(effectiveCoverUrl)
                ? null
                : storeRemoteCover(ownerUserId, trackId, effectiveCoverUrl);
        try {
            return transactionTemplate.execute(status ->
                    applyCandidateInTransaction(
                            ownerUserId, track, request, selectedFields, fullApply, coverFileId, effectiveCoverUrl));
        } catch (RuntimeException ex) {
            deleteDerivedCoverQuietly(ownerUserId, coverFileId);
            throw ex;
        }
    }

    private MusicTrackDto applyCandidateInTransaction(
            UUID ownerUserId,
            MusicTrack track,
            MusicScrapeApplyRequest request,
            Set<String> selectedFields,
            boolean fullApply,
            UUID coverFileId,
            String effectiveCoverUrl
    ) {
        UUID trackId = track.getId();
        UUID previousArtistId = track.getArtistId();
        UUID previousAlbumId = track.getAlbumId();
        UUID previousCoverFileId = track.getCoverFileId();

        // 在线匹配前先留存原始快照，确保用户刮错后可随时一键恢复（且保护快照引用的旧封面不被误删）。
        MusicMetadataService.captureOriginal(track);
        UUID protectedOriginalCoverFileId = MusicMetadataService.originalCoverFileId(track);

        boolean applyCover = fullApply || selectedFields.contains("cover");
        boolean applyTitle = fullApply || selectedFields.contains("title");
        boolean applyArtist = fullApply || selectedFields.contains("artist");
        boolean applyAlbum = fullApply || selectedFields.contains("album");
        boolean applyReleaseDate = fullApply || selectedFields.contains("releaseDate");
        boolean applyTrackNumber = fullApply || selectedFields.contains("trackNumber");
        boolean applyDiscNumber = fullApply || selectedFields.contains("discNumber");
        boolean applyGenre = fullApply || selectedFields.contains("genre");
        boolean applyLyrics = selectedFields.contains("lyrics");

        if (applyCover && coverFileId != null) {
            MusicMetadataService.resetCoverOverride(track);
        }

        String providerKey = normalizeProviderKey(request.provider());
        Map<String, Object> externalIds = candidateExternalIds(request, providerKey);
        Map<String, Object> providerMetadata = candidateProviderMetadata(
                request, applyCover ? effectiveCoverUrl : null);
        String musicBrainzArtistId = text(externalIds.get("musicbrainzArtistId"));
        String musicBrainzReleaseId = text(externalIds.get("musicbrainzReleaseId"));
        String musicBrainzReleaseGroupId = text(externalIds.get("musicbrainzReleaseGroupId"));

        if (applyTitle && hasText(request.title())) {
            track.setTitle(request.title().trim());
        }
        if (applyArtist && hasText(request.artistName())) {
            track.setArtistName(request.artistName().trim());
        }
        if (applyAlbum && hasText(request.albumTitle())) {
            track.setAlbumTitle(request.albumTitle().trim());
        }
        if (applyReleaseDate && request.releaseDate() != null) {
            track.setReleaseDate(request.releaseDate());
        }
        if (applyTrackNumber && request.trackNumber() != null) {
            track.setTrackNumber(request.trackNumber());
        }
        if (applyDiscNumber && request.discNumber() != null) {
            track.setDiscNumber(request.discNumber());
        }
        if (fullApply && request.durationSeconds() != null && request.durationSeconds() > 0) {
            track.setDurationSeconds(request.durationSeconds());
        }
        if (applyGenre && hasText(request.genre())) {
            track.setGenre(request.genre().trim());
        }
        if (applyLyrics && hasText(request.lyricsRaw())) {
            track.setLyricsRaw(request.lyricsRaw());
            // 替换原文歌词时清空旧译文与逐字时间轴，避免与新 LRC 错位（旧值已在快照中保留）。
            track.setLyricsTranslation(null);
            track.setLyricsWords(null);
            track.getProviderMetadata().put("lyricsProvider", "LRCLIB");
        }

        boolean catalogChanged = false;
        if (applyArtist && hasText(track.getArtistName())) {
            var artist = catalogService.resolveArtist(
                    ownerUserId,
                    track.getArtistName(),
                    musicBrainzArtistId,
                    providerMetadata
            );
            track.setArtistId(artist.getId());
            catalogChanged = true;
        }
        if ((applyAlbum || applyReleaseDate || applyArtist) && hasText(track.getAlbumTitle())) {
            LocalDate albumReleaseDate = applyReleaseDate ? track.getReleaseDate() : null;
            var album = catalogService.resolveAlbum(
                    ownerUserId,
                    track.getAlbumTitle(),
                    track.getArtistName(),
                    albumReleaseDate,
                    musicBrainzReleaseId,
                    musicBrainzReleaseGroupId,
                    providerMetadata
            );
            track.setAlbumId(album.getId());
            catalogChanged = true;
        }

        mergeExternalIdsForProvider(track.getExternalIds(), providerKey, request.externalId(), externalIds);
        track.getProviderMetadata().put("provider", request.provider());
        track.getProviderMetadata().put(providerKey, providerMetadata);
        // 仅当远端封面通过校验或为受信任 http(s) 地址时才写入 providerMetadata，阻断 javascript:/data: 等非法 URL 注入。
        if (applyCover && hasText(effectiveCoverUrl)
                && (coverFileId != null || isHttpCoverUrl(effectiveCoverUrl))) {
            track.getProviderMetadata().put("coverUrl", effectiveCoverUrl.trim());
        }
        if (request.score() != null) {
            track.getProviderMetadata().put(providerKey + "Score", request.score());
        }
        track.setMetadataStatus(MetadataStatus.MATCHED.getValue());
        boolean coverChanged = applyCover && coverFileId != null && !coverFileId.equals(previousCoverFileId);
        if (coverChanged) {
            track.setCoverFileId(coverFileId);
        }
        MusicTrack saved = trackRepository.save(track);

        // 仅回收非快照保护的旧中间封面，确保「恢复原始元数据」仍能读回原封面。
        if (coverChanged
                && previousCoverFileId != null
                && !previousCoverFileId.equals(protectedOriginalCoverFileId)) {
            releaseCoverQuietly(saved.getOwnerUserId(), previousCoverFileId);
        }

        if (catalogChanged) {
            catalogService.refreshStatistics(ownerUserId, previousArtistId, previousAlbumId, saved);
        }
        if (syncEventService != null) {
            syncEventService.record(
                    ownerUserId,
                    SyncScope.MUSIC,
                    "MUSIC_TRACK",
                    saved.getId().toString(),
                    SyncAction.UPDATED,
                    saved.getVersion(),
                    Map.of()
            );
        }
        return musicLibraryService.toTrackDto(saved, isFavorite(ownerUserId, trackId));
    }

    private static boolean isHttpCoverUrl(String url) {
        String trimmed = url.trim().toLowerCase(Locale.ROOT);
        return trimmed.startsWith("https://") || trimmed.startsWith("http://");
    }

    private UUID storeRemoteCover(UUID ownerUserId, UUID trackId, String coverUrl) {
        UUID coverFileId = null;
        try {
            if (outboundHttpClient != null && coverAssetStore != null) {
                MusicOutboundHttpClient.MusicCoverDraft draft =
                        outboundHttpClient.downloadCoverImage(coverUrl.trim(), (int) MAX_REMOTE_COVER_BYTES);
                if (draft == null) {
                    return null;
                }
                coverFileId = coverAssetStore.storeCopiedCover(
                        ownerUserId,
                        SpaceType.PERSONAL,
                        "cover-" + trackId + extensionForContentType(draft.contentType()),
                        draft.contentType(),
                        new ByteArrayInputStream(draft.bytes())
                );
            } else {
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
            }
            if (coverFileId != null
                    && musicCoverService != null
                    && !musicCoverService.validateStoredCoverAsset(ownerUserId, coverFileId, MAX_REMOTE_COVER_BYTES)) {
                log.warn("[封面校验拦截] 远程内容超限或非有效图片，已清理: trackId={}, coverFileId={}", trackId, coverFileId);
                deleteDerivedCoverQuietly(ownerUserId, coverFileId);
                return null;
            }
            return coverFileId;
        } catch (BusinessException ex) {
            deleteDerivedCoverQuietly(ownerUserId, coverFileId);
            throw ex;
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
     * 在事务内把已下载封面回填到曲目，并按引用回收被替换的旧资产（跳过原始快照保护的封面）。
     */
    private void applyDownloadedCover(MusicTrack track, UUID coverFileId, UUID protectedOriginalCoverFileId) {
        if (coverFileId == null) {
            return;
        }
        UUID previousCoverFileId = track.getCoverFileId();
        applyCoverFileId(track, coverFileId);
        if (previousCoverFileId != null
                && !previousCoverFileId.equals(coverFileId)
                && !previousCoverFileId.equals(protectedOriginalCoverFileId)) {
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
        job.setMessage("音乐元数据刮削任务已排队");
        job.setDetails(scrapeDetails(force, 0, 0, 0, 0, 0));
        scanJobRepository.save(job);

        MusicScrapeEvent event = new MusicScrapeEvent(taskId, ownerUserId, force);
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
        job.setMessage("音乐元数据刮削中");
        job.setDetails(scrapeDetails(force, 0, 0, 0, 0, 0));
        job = scanJobRepository.save(job);

        int processed = 0;
        int matched = 0;
        int skipped = 0;
        int unmatched = 0;
        int failed = 0;
        int visited = 0;

        try (TaskHeartbeatRunner.Heartbeat ignored = taskHeartbeatRunner.start(taskId)) {
            Set<UUID> favoriteTrackIds = Set.copyOf(
                    favoriteRepository.findFavoriteTrackIdsByOwnerUserId(ownerUserId));

            Map<String, MusicArtist> artistCache = new LinkedHashMap<>();
            Map<String, MusicAlbum> albumCache = new LinkedHashMap<>();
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
                        List<MusicScrapeCandidateDto> candidates = searchCandidatesWaterfall(track);
                        MusicScrapeCandidateDto best = candidates.isEmpty() ? null : candidates.get(0);
                        if (best == null || (best.score() != null && best.score() < AUTO_APPLY_THRESHOLD)) {
                            Integer bestScore = best == null ? null : best.score();
                            log.info("[刮削] 未命中: trackId={}, 候选数={}, 最佳score={} (阈值={})",
                                    track.getId(), candidates.size(), bestScore, AUTO_APPLY_THRESHOLD);
                            unmatched++;
                            job = updateScrapeProgress(job, totalTracks, visited, force, processed, matched, skipped, unmatched, failed);
                            continue;
                        }
                        log.info("[刮削] 命中: trackId={}, provider={}, score={}",
                                track.getId(), best.provider(), best.score());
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

            log.info("批量刷新统计: artists={}, albums={}", affectedArtistIds.size(), affectedAlbumIds.size());
            catalogService.refreshStatisticsBatch(ownerUserId, affectedArtistIds, affectedAlbumIds);
            if (matched > 0 && syncEventService != null) {
                int finalMatched = matched;
                Runnable recordSync = () -> syncEventService.invalidate(
                        ownerUserId,
                        SyncScope.MUSIC,
                        "MUSIC_LIBRARY",
                        Map.of("source", "SCRAPE", "matched", finalMatched)
                );
                if (transactionTemplate != null) {
                    transactionTemplate.executeWithoutResult(status -> recordSync.run());
                } else {
                    recordSync.run();
                }
            }
            job.setStatus(TaskStatus.COMPLETED.getValue());
            job.setScannedFiles(processed);
            job.setMessage("音乐元数据刮削完成，已命中 " + matched + " 个条目");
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
            boolean terminal = isNonRetryable(ex) || taskRecordService.hasExhaustedRetries(taskId);
            MusicScanJob failedJob = scanJobRepository.findById(jobId).orElse(job);
            failedJob.setStatus(terminal ? TaskStatus.FAILED.getValue() : TaskStatus.RUNNING.getValue());
            failedJob.setMessage(terminal
                    ? "音乐刮削失败: " + ex.getMessage()
                    : "音乐刮削失败，等待重试: " + ex.getMessage());
            failedJob.setDetails(scrapeDetails(force, processed, matched, skipped, unmatched, failed));
            scanJobRepository.save(failedJob);
            if (terminal) {
                notificationService.notifyOrLog(ownerUserId, "TASK_FAILED",
                        "音乐刮削失败", "刮削失败: " + ex.getMessage(),
                        Map.of("jobId", job.getId().toString()));
            }
            throw ex;
        }
    }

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

    private List<MusicScrapeCandidateDto> searchCandidates(
            MusicTrack track,
            String customQuery,
            String customArtist,
            String providerFilter,
            boolean batchMode
    ) {
        if (metadataProviders.isEmpty()) {
            log.debug("无元数据提供者注册，跳过: trackId={}", track.getId());
            return List.of();
        }
        String normalizedFilter = providerFilter == null ? "" : providerFilter.trim().toLowerCase(Locale.ROOT);
        boolean filterAll = normalizedFilter.isEmpty() || "all".equals(normalizedFilter);

        List<MusicMetadataProvider> orderedProviders = metadataProviders.stream()
                .sorted(Comparator.comparingInt(MusicMetadataProvider::priority))
                .toList();
        List<MusicScrapeCandidateDto> candidates = new ArrayList<>();
        int matchedProviders = 0;
        int enabledProviders = 0;
        for (MusicMetadataProvider provider : orderedProviders) {
            if (!filterAll && !matchesProviderFilter(provider, normalizedFilter)) {
                continue;
            }
            matchedProviders++;
            if (!provider.isEnabled()) {
                continue;
            }
            enabledProviders++;
            List<MusicScrapeCandidateDto> providerCandidates =
                    provider.search(track, customQuery, customArtist, batchMode);
            log.info("提供者返回候选: provider={}, count={}, trackId={}",
                    provider.providerName(), providerCandidates.size(), track.getId());
            candidates.addAll(providerCandidates);
        }
        if (!batchMode && matchedProviders > 0 && enabledProviders == 0) {
            String message = filterAll
                    ? "音乐在线刮削尚未开启，请在配置中心启用 iTunes 或 MusicBrainz 元数据提供方"
                    : "所选音乐刮削源（" + providerFilter.trim() + "）尚未开启，请前往配置中心启用后重试";
            throw new BusinessException(ErrorCode.MEDIA_PROVIDER_CONFIG_INVALID, message);
        }
        candidates.sort((left, right) -> Integer.compare(
                right.score() == null ? 0 : right.score(),
                left.score() == null ? 0 : left.score()
        ));
        return candidates;
    }

    /** 批量任务瀑布流查询：主力源高分且带封面即短路，跳过低速兜底源。 */
    private List<MusicScrapeCandidateDto> searchCandidatesWaterfall(MusicTrack track) {
        if (metadataProviders.isEmpty()) {
            return List.of();
        }
        List<MusicMetadataProvider> orderedProviders = metadataProviders.stream()
                .sorted(Comparator.comparingInt(MusicMetadataProvider::priority))
                .toList();
        List<MusicScrapeCandidateDto> candidates = new ArrayList<>();
        for (MusicMetadataProvider provider : orderedProviders) {
            List<MusicScrapeCandidateDto> providerCandidates = provider.search(track, null, null, true);
            if (!providerCandidates.isEmpty()) {
                candidates.addAll(providerCandidates);
                MusicScrapeCandidateDto top = providerCandidates.get(0);
                if (top.score() != null
                        && top.score() >= WATERFALL_SATISFIED_THRESHOLD
                        && hasText(top.coverUrl())) {
                    break;
                }
            }
        }
        candidates.sort((left, right) -> Integer.compare(
                right.score() == null ? 0 : right.score(),
                left.score() == null ? 0 : left.score()
        ));
        return candidates;
    }

    private boolean matchesProviderFilter(MusicMetadataProvider provider, String normalizedFilter) {
        String id = provider.providerId();
        String name = provider.providerName() == null ? "" : provider.providerName().trim().toLowerCase(Locale.ROOT);
        return normalizedFilter.equals(id) || normalizedFilter.equals(name);
    }

    private boolean shouldSkip(MusicTrack track) {
        if (MetadataStatus.MANUAL.getValue().equals(track.getMetadataStatus())) {
            return true;
        }
        Map<String, Object> externalIds = track.getExternalIds();
        if (externalIds == null) {
            return false;
        }
        return hasNonBlankEntry(externalIds, "itunesTrackId")
                || hasNonBlankEntry(externalIds, "musicbrainzRecordingId");
    }

    private boolean hasNonBlankEntry(Map<String, Object> map, String key) {
        Object value = map.get(key);
        return value != null && !value.toString().isBlank();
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

    /**
     * 带缓存的批量刮削应用：使用 artist/album/cover 缓存减少 DB 与下载往返，并在缺词时自动通过 LRCLIB 补齐同步歌词。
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

        String providerKey = normalizeProviderKey(candidate.provider());
        Map<String, Object> externalIds = candidate.externalIds() == null
                ? new LinkedHashMap<>()
                : new LinkedHashMap<>(candidate.externalIds());
        Map<String, Object> providerMetadata = candidate.providerMetadata() == null
                ? new LinkedHashMap<>()
                : new LinkedHashMap<>(candidate.providerMetadata());
        providerMetadata.putIfAbsent("provider", candidate.provider());
        String musicBrainzArtistId = text(externalIds.get("musicbrainzArtistId"));
        String musicBrainzReleaseId = text(externalIds.get("musicbrainzReleaseId"));
        String musicBrainzReleaseGroupId = text(externalIds.get("musicbrainzReleaseGroupId"));

        String resolvedTitle = hasText(candidate.title()) ? candidate.title().trim() : track.getTitle();
        String resolvedArtist = hasText(candidate.artistName()) ? candidate.artistName().trim() : track.getArtistName();
        String resolvedAlbum = hasText(candidate.albumTitle()) ? candidate.albumTitle().trim() : track.getAlbumTitle();

        var artist = catalogService.resolveArtistCached(ownerUserId, resolvedArtist,
                musicBrainzArtistId, providerMetadata, artistCache);
        var album = catalogService.resolveAlbumCached(ownerUserId, resolvedAlbum, resolvedArtist,
                candidate.releaseDate(), musicBrainzReleaseId, musicBrainzReleaseGroupId, providerMetadata, albumCache);

        // 批量刮削覆盖前先保留原始快照，保证 force=true 后用户仍可一键恢复原元数据与原封面。
        MusicMetadataService.captureOriginal(track);

        track.setTitle(resolvedTitle);
        track.setArtistName(resolvedArtist);
        track.setAlbumTitle(resolvedAlbum);
        track.setReleaseDate(candidate.releaseDate());
        track.setTrackNumber(candidate.trackNumber());
        track.setDiscNumber(candidate.discNumber());
        if (candidate.durationSeconds() != null && candidate.durationSeconds() > 0) {
            track.setDurationSeconds(candidate.durationSeconds());
        }
        if (hasText(candidate.genre())) {
            track.setGenre(candidate.genre().trim());
        }
        track.setArtistId(artist.getId());
        track.setAlbumId(album.getId());

        mergeExternalIdsForProvider(track.getExternalIds(), providerKey, candidate.externalId(), externalIds);
        track.getProviderMetadata().put("provider", candidate.provider());
        track.getProviderMetadata().put(providerKey, providerMetadata);
        String hdCoverUrl = resolveHdCoverUrl(candidate.coverUrl(), providerMetadata);
        if (hasText(hdCoverUrl)) {
            track.getProviderMetadata().put("coverUrl", hdCoverUrl.trim());
        }
        if (candidate.score() != null) {
            track.getProviderMetadata().put(providerKey + "Score", candidate.score());
        }

        UUID previousCoverFileId = track.getCoverFileId();
        UUID protectedOriginalCoverFileId = MusicMetadataService.originalCoverFileId(track);

        // 批量刮削时自动通过 LRCLIB 补齐缺失歌词（已有本地或手工歌词时不覆盖）。
        maybeAutoFetchLyrics(track);

        // 先下载或命中缓存封面，再一次性 save(track)，彻底消除无事务场景下二次 save 触发的
        // ObjectOptimisticLockingFailureException（首 save 递增 @Version 后丢弃返回值，次 save 必撞乐观锁）。
        UUID resolvedCoverFileId = resolveBatchCoverFileId(ownerUserId, track, hdCoverUrl, force, coverCache);
        boolean coverChanged = resolvedCoverFileId != null && !resolvedCoverFileId.equals(previousCoverFileId);
        if (coverChanged) {
            track.setCoverFileId(resolvedCoverFileId);
        }

        track.setMetadataStatus(MetadataStatus.MATCHED.getValue());
        track = trackRepository.save(track);
        log.info("[刮削应用] trackId={}, provider={}, score={}, hasCover={}",
                track.getId(), candidate.provider(), candidate.score(), hasText(hdCoverUrl));

        if (coverChanged
                && previousCoverFileId != null
                && !previousCoverFileId.equals(protectedOriginalCoverFileId)) {
            releaseCoverQuietly(track.getOwnerUserId(), previousCoverFileId);
        }

        if (previousArtistId != null) {
            affectedArtistIds.add(previousArtistId);
        }
        affectedArtistIds.add(artist.getId());
        if (previousAlbumId != null) {
            affectedAlbumIds.add(previousAlbumId);
        }
        affectedAlbumIds.add(album.getId());
    }

    private void maybeAutoFetchLyrics(MusicTrack track) {
        if (lrclibLyricsService == null
                || configService == null
                || !configService.lrclibAutoFetchEnabled()
                || hasText(track.getLyricsRaw())) {
            return;
        }
        LrclibLyricsService.LyricsResult lyricsResult = lrclibLyricsService.search(
                track.getArtistName(),
                track.getTitle(),
                track.getAlbumTitle(),
                track.getDurationSeconds()
        );
        if (lyricsResult != null && hasText(lyricsResult.preferredLyrics())) {
            track.setLyricsRaw(lyricsResult.preferredLyrics());
            track.getProviderMetadata().put("lyricsProvider", "LRCLIB");
        }
    }

    private Set<String> normalizeFields(Set<String> rawFields) {
        if (rawFields == null || rawFields.isEmpty()) {
            return Set.of();
        }
        return rawFields.stream()
                .filter(this::hasText)
                .map(String::trim)
                .collect(Collectors.toSet());
    }

    private String normalizeProviderKey(String provider) {
        if (provider == null || provider.isBlank()) {
            return "musicbrainz";
        }
        return provider.trim().toLowerCase(Locale.ROOT);
    }

    private void mergeExternalIdsForProvider(
            Map<String, Object> target,
            String providerKey,
            String externalId,
            Map<String, Object> incoming
    ) {
        if (target == null) {
            return;
        }
        if (incoming != null) {
            incoming.forEach((key, value) -> mergeExternalId(target, key, text(value)));
        }
        if ("itunes".equals(providerKey)) {
            mergeExternalId(target, "itunesTrackId", externalId);
        } else if ("musicbrainz".equals(providerKey)) {
            mergeExternalId(target, "musicbrainzRecordingId", externalId);
        } else {
            mergeExternalId(target, providerKey + "Id", externalId);
        }
    }

    private void mergeExternalId(Map<String, Object> externalIds, String key, String value) {
        if (externalIds == null || value == null || value.isBlank()) {
            return;
        }
        externalIds.put(key, value.trim());
    }

    private Map<String, Object> candidateExternalIds(MusicScrapeApplyRequest request, String providerKey) {
        Map<String, Object> values = request.externalIds() == null
                ? new LinkedHashMap<>()
                : new LinkedHashMap<>(request.externalIds());
        if ("itunes".equals(providerKey)) {
            mergeExternalId(values, "itunesTrackId", request.externalId());
        } else if ("musicbrainz".equals(providerKey)) {
            mergeExternalId(values, "musicbrainzRecordingId", request.externalId());
        }
        return values;
    }

    private Map<String, Object> candidateProviderMetadata(MusicScrapeApplyRequest request, String effectiveCoverUrl) {
        Map<String, Object> values = request.providerMetadata() == null
                ? new LinkedHashMap<>()
                : new LinkedHashMap<>(request.providerMetadata());
        values.putIfAbsent("provider", request.provider());
        if (hasText(effectiveCoverUrl)) {
            values.put("coverUrl", effectiveCoverUrl.trim());
        }
        if (request.score() != null) {
            values.putIfAbsent("score", request.score());
        }
        return values;
    }

    private String resolveHdCoverUrl(MusicScrapeApplyRequest request) {
        return resolveHdCoverUrl(request.coverUrl(), request.providerMetadata());
    }

    private String resolveHdCoverUrl(String coverUrl, Map<String, Object> providerMetadata) {
        String hdFromMeta = providerMetadata == null ? null : text(providerMetadata.get("hdCoverUrl"));
        String candidate = hasText(hdFromMeta) ? hdFromMeta : coverUrl;
        if (!hasText(candidate)) {
            return null;
        }
        return ItunesMusicMetadataProvider.upgradeArtworkUrl(candidate.trim(), 1000);
    }

    private String extensionForContentType(String contentType) {
        if (contentType == null) {
            return ".jpg";
        }
        return switch (contentType.toLowerCase(Locale.ROOT)) {
            case "image/png" -> ".png";
            case "image/webp" -> ".webp";
            case "image/gif" -> ".gif";
            default -> ".jpg";
        };
    }

    private String text(Object value) {
        return value == null ? null : value.toString();
    }

    private boolean hasText(String value) {
        return value != null && !value.isBlank();
    }

    private UUID resolveBatchCoverFileId(
            UUID ownerUserId,
            MusicTrack track,
            String coverUrl,
            boolean overwriteExisting,
            Map<String, UUID> coverCache
    ) {
        if (coverUrl == null || coverUrl.isBlank()) {
            return null;
        }
        if (!overwriteExisting && track.getCoverFileId() != null) {
            log.debug("封面已存在，跳过下载: trackId={}, coverFileId={}", track.getId(), track.getCoverFileId());
            return null;
        }
        String cacheKey = coverUrl.trim();
        UUID cached = coverCache == null ? null : coverCache.get(cacheKey);
        if (cached != null) {
            return cached;
        }
        UUID coverFileId;
        try {
            coverFileId = storeRemoteCover(ownerUserId, track.getId(), cacheKey);
        } catch (BusinessException ex) {
            log.warn("[批量封面校验拒绝] trackId={}, error={}", track.getId(), ex.getMessage());
            return null;
        }
        if (coverFileId != null && coverCache != null) {
            coverCache.put(cacheKey, coverFileId);
        }
        if (coverFileId != null) {
            log.info("[封面下载] trackId={}, coverFileId={}", track.getId(), coverFileId);
        }
        return coverFileId;
    }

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
        UUID protectedOriginalCoverFileId = MusicMetadataService.originalCoverFileId(track);
        UUID coverFileId = storeRemoteCover(ownerUserId, track.getId(), cacheKey);
        if (coverFileId == null) {
            return;
        }
        applyCoverFileId(track, coverFileId);
        if (coverCache != null) {
            coverCache.put(cacheKey, coverFileId);
        }
        if (previousCoverFileId != null
                && !previousCoverFileId.equals(coverFileId)
                && !previousCoverFileId.equals(protectedOriginalCoverFileId)) {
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
