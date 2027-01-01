package com.omninest.modules.video.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.json.JsonSupport;
import com.omninest.common.sync.SyncAction;
import com.omninest.common.sync.SyncScope;
import com.omninest.modules.file.service.DerivedAssetStorageService;
import com.omninest.modules.file.service.FileProbeSourceService;
import com.omninest.modules.file.service.MediaProbeSourceStager;
import com.omninest.modules.media.service.MediaSyncEventService;
import com.omninest.modules.task.domain.TaskStatus;
import com.omninest.modules.task.service.TaskRecordService;
import com.omninest.modules.video.domain.MediaSubtitleTrack;
import com.omninest.modules.video.domain.MediaVideoItem;
import com.omninest.modules.video.domain.TrackKind;
import com.omninest.modules.video.event.VideoProbeEvent;
import com.omninest.modules.video.event.VideoSubtitleExtractEvent;
import com.omninest.modules.video.repository.MediaSubtitleTrackRepository;
import com.omninest.modules.video.repository.MediaVideoItemRepository;
import jakarta.annotation.PostConstruct;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.Semaphore;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.dao.OptimisticLockingFailureException;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;
import org.springframework.transaction.support.TransactionTemplate;
import tools.jackson.databind.JsonNode;

/**
 * 视频媒体信息探测与内嵌字幕提取服务。
 *
 * @author OmniNest
 */
@Slf4j
@Service
public class VideoProbeService {
    private static final Duration COMMAND_CHECK_TIMEOUT = Duration.ofSeconds(30);
    private static final Duration PROBE_TIMEOUT = Duration.ofSeconds(60);
    private static final int MAX_PROBE_SAVE_ATTEMPTS = 3;
    /** 同一时刻允许并行的 ffprobe 进程上限。 */
    @Value("${omninest.concurrency.video-probe:2}")
    private int probeConcurrency = 2;
    /** 同一时刻允许并行提取的字幕 ffmpeg 进程上限。 */
    @Value("${omninest.concurrency.video-subtitle:2}")
    private int subtitleExtractConcurrency = 2;

    private final FileProbeSourceService fileProbeSourceService;
    private final MediaVideoItemRepository videoItemRepository;
    private final MediaSubtitleTrackRepository subtitleTrackRepository;
    private final TaskRecordService taskRecordService;
    private final MovieTaskService movieTaskService;
    private final MediaRuntimeConfigService mediaRuntimeConfigService;
    private final VideoTranscodeService videoTranscodeService;
    private final VideoProcessExecutor processExecutor;
    private final DerivedAssetStorageService derivedAssetStorageService;
    private final PlatformTransactionManager transactionManager;
    private final ApplicationEventPublisher applicationEventPublisher;
    private final MediaLibraryAccessService mediaLibraryAccessService;
    private final MediaSyncEventService syncEventService;
    private final MediaContentAccessService mediaContentAccessService;

    VideoProbeService(
            FileProbeSourceService fileProbeSourceService,
            MediaVideoItemRepository videoItemRepository,
            MediaSubtitleTrackRepository subtitleTrackRepository,
            TaskRecordService taskRecordService,
            MovieTaskService movieTaskService,
            MediaRuntimeConfigService mediaRuntimeConfigService,
            VideoTranscodeService videoTranscodeService,
            VideoProcessExecutor processExecutor,
            DerivedAssetStorageService derivedAssetStorageService,
            PlatformTransactionManager transactionManager,
            ApplicationEventPublisher applicationEventPublisher,
            MediaLibraryAccessService mediaLibraryAccessService
    ) {
        this(
                fileProbeSourceService,
                videoItemRepository,
                subtitleTrackRepository,
                taskRecordService,
                movieTaskService,
                mediaRuntimeConfigService,
                videoTranscodeService,
                processExecutor,
                derivedAssetStorageService,
                transactionManager,
                applicationEventPublisher,
                mediaLibraryAccessService,
                null,
                null
        );
    }

    public VideoProbeService(
            FileProbeSourceService fileProbeSourceService,
            MediaVideoItemRepository videoItemRepository,
            MediaSubtitleTrackRepository subtitleTrackRepository,
            TaskRecordService taskRecordService,
            MovieTaskService movieTaskService,
            MediaRuntimeConfigService mediaRuntimeConfigService,
            VideoTranscodeService videoTranscodeService,
            VideoProcessExecutor processExecutor,
            DerivedAssetStorageService derivedAssetStorageService,
            PlatformTransactionManager transactionManager,
            ApplicationEventPublisher applicationEventPublisher,
            MediaLibraryAccessService mediaLibraryAccessService,
            MediaSyncEventService syncEventService
    ) {
        this(
                fileProbeSourceService,
                videoItemRepository,
                subtitleTrackRepository,
                taskRecordService,
                movieTaskService,
                mediaRuntimeConfigService,
                videoTranscodeService,
                processExecutor,
                derivedAssetStorageService,
                transactionManager,
                applicationEventPublisher,
                mediaLibraryAccessService,
                syncEventService,
                null
        );
    }

    @Autowired
    public VideoProbeService(
            FileProbeSourceService fileProbeSourceService,
            MediaVideoItemRepository videoItemRepository,
            MediaSubtitleTrackRepository subtitleTrackRepository,
            TaskRecordService taskRecordService,
            MovieTaskService movieTaskService,
            MediaRuntimeConfigService mediaRuntimeConfigService,
            VideoTranscodeService videoTranscodeService,
            VideoProcessExecutor processExecutor,
            DerivedAssetStorageService derivedAssetStorageService,
            PlatformTransactionManager transactionManager,
            ApplicationEventPublisher applicationEventPublisher,
            MediaLibraryAccessService mediaLibraryAccessService,
            MediaSyncEventService syncEventService,
            MediaContentAccessService mediaContentAccessService
    ) {
        this.fileProbeSourceService = fileProbeSourceService;
        this.videoItemRepository = videoItemRepository;
        this.subtitleTrackRepository = subtitleTrackRepository;
        this.taskRecordService = taskRecordService;
        this.movieTaskService = movieTaskService;
        this.mediaRuntimeConfigService = mediaRuntimeConfigService;
        this.videoTranscodeService = videoTranscodeService;
        this.processExecutor = processExecutor;
        this.derivedAssetStorageService = derivedAssetStorageService;
        this.transactionManager = transactionManager;
        this.applicationEventPublisher = applicationEventPublisher;
        this.mediaLibraryAccessService = mediaLibraryAccessService;
        this.syncEventService = syncEventService;
        this.mediaContentAccessService = mediaContentAccessService;
    }

    /**
     * 字幕提取槽位。
     *
     * <p>每路内嵌字幕都要在 ffmpeg 容器里做一遍 demux（上限 180 分钟），无上限时
     * 并发探测多个视频会同时拉起多路容器进程打满宿主机。取不到槽位即跳过该轨道，
     * 由下一次探测重试，而不是让既有提取一起阻塞。</p>
     */
    private volatile Semaphore subtitleExtractSlotPool;
    private volatile Semaphore probeSlotPool;

    private volatile boolean probeAvailable = true;

    @PostConstruct
    void checkFfprobe() {
        if (tryCommand("ffprobe", "-version")) {
            probeAvailable = true;
            log.info("ffprobe 可用（本地），视频探测功能已启用");
            return;
        }
        probeAvailable = false;
        log.warn("ffprobe 不可用，视频探测功能已禁用。请在后端镜像安装 ffmpeg。");
    }

    private boolean tryCommand(String... command) {
        try {
            VideoProcessExecutor.Result result = processExecutor.execute(
                    List.of(command),
                    COMMAND_CHECK_TIMEOUT
            );
            return result.succeeded();
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return false;
        } catch (IOException e) {
            return false;
        }
    }

    @Async("mediaAsyncExecutor")
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    public void onScrapeComplete(VideoProbeEvent event) {
        if (!probeAvailable || event == null || event.videoItemId() == null) {
            return;
        }
        UUID videoItemId = event.videoItemId();
        try {
            MediaVideoItem item = videoItemRepository.findById(videoItemId).orElse(null);
            if (item == null) {
                log.debug("视频条目已不存在，跳过刮削后探测: itemId={}", videoItemId);
                return;
            }
            probe(item);
            // 门禁 1：外部引用视频禁止自动提取内嵌字幕（避免 ffmpeg 整片 demux 拖回整部云端电影）。
            if (!isExternalReference(item)) {
                extractEmbeddedSubtitles(videoItemId);
            }
        } catch (Exception e) {
            log.warn("视频探测失败: itemId={}", videoItemId, e);
        }
    }

    /**
     * 请求线程外的字幕提取入口：由 {@link #probeByVideoItemId} 发布事件触发，
     * 复用 mediaAsyncExecutor 异步执行；无活动事务时 fallbackExecution 立即投递。
     */
    @Async("mediaAsyncExecutor")
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT, fallbackExecution = true)
    public void onSubtitleExtractRequest(VideoSubtitleExtractEvent event) {
        if (event == null || event.videoItemId() == null) {
            return;
        }
        try {
            extractEmbeddedSubtitles(event.videoItemId());
        } catch (Exception e) {
            log.warn("异步字幕提取失败: itemId={}", event.videoItemId(), e);
        }
    }

    public void probeByVideoItemId(UUID ownerUserId, UUID videoItemId) {
        MediaVideoItem item = videoItemRepository.findById(videoItemId)
                .orElseThrow(() -> new BusinessException(ErrorCode.MEDIA_NOT_FOUND, "视频条目不存在: " + videoItemId));
        // 媒体库条目的 owner 是扫描执行者：其他管理员探测同一库来源时不能 404，
        // 但跨所有者操作只放行 MEDIA_LIBRARY_MANAGE，不退回可读权限。
        if (!item.getOwnerUserId().equals(ownerUserId)) {
            if (item.getLibrarySourceId() == null) {
                throw new BusinessException(ErrorCode.MEDIA_NOT_FOUND, "视频条目不存在: " + videoItemId);
            }
            try {
                mediaLibraryAccessService.requireManage(ownerUserId, item.getLibrarySourceId());
            } catch (BusinessException exception) {
                throw new BusinessException(ErrorCode.MEDIA_NOT_FOUND, "视频条目不存在: " + videoItemId);
            }
        }
        probe(item);
        // 门禁 6：手动探测外部引用视频只做首尾窗口 ffprobe，不触发整片内嵌字幕提取事件。
        if (!isExternalReference(item)) {
            applicationEventPublisher.publishEvent(new VideoSubtitleExtractEvent(item.getId()));
        }
    }

    public void probe(MediaVideoItem item) {
        if (!probeAvailable || item == null) {
            return;
        }
        UUID ownerUserId = item.getOwnerUserId();
        UUID fileNodeId = item.getFileNodeId();
        if (!probeSlots().tryAcquire()) {
            log.warn("ffprobe 并发已达上限: itemId={}, limit={}", item.getId(), probeConcurrency);
            // 手动探测按同步语义返回：静默跳过会让接口回 200，用户误以为探测已完成。
            throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "媒体探测任务繁忙，请稍后重试");
        }
        try {
            // 首尾窗口暂存与 ffprobe 均为 I/O 或 CPU 密集段，置于事务之外，避免独占数据库连接。
            JsonNode probeResult;
            boolean widerTailCouldHelp;
            Optional<MediaProbeSourceStager.StagedSource> staged =
                    fileProbeSourceService.stageOwned(ownerUserId, fileNodeId);
            if (staged.isEmpty()) {
                log.warn("视频探测输入暂存失败: itemId={}, fileNodeId={}", item.getId(), fileNodeId);
                return;
            }
            try (MediaProbeSourceStager.StagedSource source = staged.get()) {
                probeResult = runFfprobe(source.path());
                widerTailCouldHelp = source.widerTailCouldHelp();
            }
            if (probeResult == null && widerTailCouldHelp) {
                // 默认尾窗装不下索引时只放长一次尾窗；两次都读不到才算该内容没有元数据。
                Optional<MediaProbeSourceStager.StagedSource> wide = fileProbeSourceService.stageOwned(
                        ownerUserId,
                        fileNodeId,
                        MediaProbeSourceStager.ESCALATED_TAIL_BYTES
                );
                if (wide.isPresent()) {
                    try (MediaProbeSourceStager.StagedSource source = wide.get()) {
                        probeResult = runFfprobe(source.path());
                    }
                }
            }
            if (probeResult == null && !isExternalReference(item)) {
                // 门禁 2：仅受管与本地挂载视频允许整文件兜底；外部引用严禁整片拉取。
                Optional<MediaProbeSourceStager.StagedSource> full =
                        fileProbeSourceService.stageOwnedFull(ownerUserId, fileNodeId);
                if (full.isPresent()) {
                    try (MediaProbeSourceStager.StagedSource source = full.get()) {
                        probeResult = runFfprobe(source.path());
                    }
                }
            }
            if (probeResult == null) {
                return;
            }
            MediaVideoItem persisted = persistProbeResult(item, probeResult);
            if (persisted != null) {
                // 门禁 1：外部引用视频不自动触发 AAC 音轨提取任务；
                // 且将 REQUIRES_NEW 音轨提取任务创建放到探测写事务之外，避免嵌套事务占满连接池。
                if (!isExternalReference(persisted)) {
                    triggerAudioExtractIfNeeded(persisted);
                }
                log.info("视频探测完成: itemId={}, videoCodec={}, audioCodec={}, resolution={}x{}",
                        persisted.getId(), persisted.getVideoCodec(), persisted.getAudioCodec(),
                        persisted.getResolutionWidth(), persisted.getResolutionHeight());
            }
        } catch (Exception e) {
            log.warn("视频探测处理异常: itemId={}", item.getId(), e);
        } finally {
            probeSlots().release();
        }
    }

    /**
     * 在短事务中按主键重读最新实体再回写探测字段；若探测耗时窗口内发生并发更新，
     * 捕获乐观锁冲突后重加载再试，避免浪费前置 ffprobe 计算结果。
     */
    private MediaVideoItem persistProbeResult(MediaVideoItem fallbackItem, JsonNode result) {
        TransactionTemplate writeTx = new TransactionTemplate(transactionManager);
        OptimisticLockingFailureException lastConflict = null;
        for (int attempt = 1; attempt <= MAX_PROBE_SAVE_ATTEMPTS; attempt++) {
            try {
                return writeTx.execute(status -> {
                    MediaVideoItem target = fallbackItem.getId() == null
                            ? fallbackItem
                            : videoItemRepository.findById(fallbackItem.getId()).orElse(fallbackItem);
                    applyProbeResult(target, result);
                    MediaVideoItem saved = videoItemRepository.save(target);
                    MediaVideoItem effective = saved != null ? saved : target;
                    recordProbeSyncEvent(effective);
                    return effective;
                });
            } catch (OptimisticLockingFailureException conflict) {
                lastConflict = conflict;
                log.debug("视频探测结果落库遇到乐观锁冲突，准备重试: itemId={}, attempt={}",
                        fallbackItem.getId(), attempt);
            }
        }
        throw lastConflict;
    }

    private void recordProbeSyncEvent(MediaVideoItem item) {
        if (syncEventService == null || item.getOwnerUserId() == null || item.getId() == null) {
            return;
        }
        Map<String, Object> payload = new LinkedHashMap<>();
        if (item.getMetadataStatus() != null) {
            payload.put("metadataStatus", item.getMetadataStatus());
        }
        if (item.getVideoCodec() != null) {
            payload.put("videoCodec", item.getVideoCodec());
        }
        if (item.getAudioCodec() != null) {
            payload.put("audioCodec", item.getAudioCodec());
        }
        syncEventService.record(
                item.getOwnerUserId(),
                SyncScope.VIDEO,
                "VIDEO_ITEM",
                item.getId().toString(),
                SyncAction.UPDATED,
                item.getVersion(),
                payload
        );
    }

    /**
     * 探测完成后立即检查音频兼容性，不兼容则自动触发 AAC 提取任务。
     * 避免等到用户首次播放时才实时转码。
     * 使用 REQUIRES_NEW 独立事务，避免任务创建失败导致探测结果回滚。
     */
    private void triggerAudioExtractIfNeeded(MediaVideoItem item) {
        String audioCodec = item.getAudioCodec();
        if (audioCodec == null) {
            return;
        }
        String normalized = audioCodec.trim().toLowerCase(Locale.ROOT);
        if (!VideoStreamService.WEB_UNSUPPORTED_AUDIO.contains(normalized)) {
            return;
        }
        UUID ownerUserId = item.getOwnerUserId();
        UUID videoItemId = item.getId();
        // 保底去重：已有 AUDIO_ONLY 缓存则跳过
        boolean hasCached = videoItemRepository
                .findByOwnerUserIdAndSourceVideoItemIdAndVersionLabel(
                        ownerUserId, videoItemId, "AUDIO_ONLY")
                .isPresent();
        if (hasCached) {
            return;
        }
        // 保底去重：已有进行中的提取任务则跳过
        if (taskRecordService.hasActiveTaskByPayload(
                ownerUserId,
                "AUDIO_EXTRACT",
                "videoItemId",
                videoItemId.toString(),
                List.of(TaskStatus.QUEUED.getValue(), TaskStatus.RUNNING.getValue()))) {
            return;
        }
        if (!mediaRuntimeConfigService.transcodeEnabled()) {
            return;
        }
        // 独立写事务：任务创建失败不影响探测结果
        TransactionTemplate writeTx = new TransactionTemplate(transactionManager);
        writeTx.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
        try {
            writeTx.executeWithoutResult(status -> {
                movieTaskService.createTranscodeTask(ownerUserId, videoItemId, true);
            });
            log.info("探测后自动触发音频提取: videoItemId={}, audioCodec={}", videoItemId, audioCodec);
        } catch (Exception e) {
            log.debug("探测后触发音频提取失败（可能已存在任务）: videoItemId={}, message={}",
                    videoItemId, e.getMessage());
        }
    }

    /**
     * 探测完成后，将内嵌字幕提取为 WebVTT 并存储到 MinIO。
     * 提取后的字幕作为外挂文件使用，前端可直接通过 URL 加载。
     * 仅处理有 streamIndex 且无 fileNodeId 的内嵌字幕轨道。
     */
    private void extractEmbeddedSubtitles(UUID videoItemId) {
        MediaVideoItem item = videoItemRepository.findById(videoItemId).orElse(null);
        if (item == null) {
            return;
        }
        extractEmbeddedSubtitles(item);
    }

    private void extractEmbeddedSubtitles(MediaVideoItem item) {
        if (isExternalReference(item)) {
            return;
        }
        UUID ownerUserId = item.getOwnerUserId();
        UUID videoItemId = item.getId();
        List<MediaSubtitleTrack> tracks = subtitleTrackRepository
                .findByOwnerUserIdAndVideoItemIdOrderBySortOrderAsc(ownerUserId, videoItemId);
        List<MediaSubtitleTrack> pending = tracks.stream()
                .filter(track -> track.getStreamIndex() != null && track.getFileNodeId() == null)
                .toList();
        if (pending.isEmpty()) {
            return;
        }
        if (!subtitleExtractSlots().tryAcquire()) {
            log.warn("字幕提取并发已达上限，跳过本次提取待下次探测重试: videoItemId={}, limit={}",
                    videoItemId, subtitleExtractConcurrency);
            return;
        }
        try {
            // 一次暂存覆盖所有轨道，避免 N 条字幕把整部影片重复下载 N 次。
            Map<Integer, Path> extractedByIndex = new HashMap<>();
            try {
                for (VideoTranscodeService.ExtractedSubtitle extracted : videoTranscodeService
                        .extractSubtitlesToWebVtt(
                                ownerUserId,
                                item.getFileNodeId(),
                                videoItemId,
                                pending.stream().map(MediaSubtitleTrack::getStreamIndex).toList()
                        )) {
                    extractedByIndex.put(extracted.streamIndex(), extracted.file());
                }
                for (MediaSubtitleTrack track : pending) {
                    Path vttFile = extractedByIndex.get(track.getStreamIndex());
                    if (vttFile == null) {
                        continue;
                    }
                    storeExtractedSubtitle(item, track, vttFile);
                }
            } finally {
                extractedByIndex.values().forEach(this::deleteQuietly);
            }
        } finally {
            subtitleExtractSlots().release();
        }
    }

    /**
     * 把已提取的字幕落库并更新字幕轨道引用。
     */
    private void storeExtractedSubtitle(MediaVideoItem item, MediaSubtitleTrack track, Path vttFile) {
        UUID ownerUserId = item.getOwnerUserId();
        UUID videoItemId = item.getId();
        int streamIndex = track.getStreamIndex();
        try {
            long sizeBytes = Files.size(vttFile);
            UUID subtitleFileId = derivedAssetStorageService.store(
                    ownerUserId,
                    "VIDEO",
                    videoItemId,
                    "SUBTITLES",
                    streamIndex + ".vtt",
                    "text/vtt",
                    vttFile
            );

            // 文件资产独立落库后，在短事务中更新字幕轨道引用。
            TransactionTemplate writeTx = new TransactionTemplate(transactionManager);
            writeTx.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
            writeTx.executeWithoutResult(status -> {
                MediaSubtitleTrack targetTrack = track.getId() == null
                        ? track
                        : subtitleTrackRepository.findById(track.getId()).orElse(track);
                targetTrack.setFileNodeId(subtitleFileId);
                targetTrack.setTrackKind("EXTERNAL");
                if (targetTrack.getLabel() != null && !targetTrack.getLabel().contains("[提取]")) {
                    targetTrack.setLabel(targetTrack.getLabel() + " [提取]");
                }
                subtitleTrackRepository.save(targetTrack);
            });

            log.info("字幕提取完成: videoItemId={}, streamIndex={}, sizeBytes={}",
                    videoItemId, streamIndex, sizeBytes);
        } catch (Exception e) {
            log.warn("字幕存储失败: videoItemId={}, streamIndex={}, message={}",
                    videoItemId, streamIndex, e.getMessage());
        }
    }

    private boolean isExternalReference(MediaVideoItem item) {
        return mediaContentAccessService != null && mediaContentAccessService.isExternalReferenceVideo(item);
    }

    private Semaphore probeSlots() {
        Semaphore slots = probeSlotPool;
        if (slots == null) {
            synchronized (this) {
                slots = probeSlotPool;
                if (slots == null) {
                    slots = new Semaphore(Math.max(1, probeConcurrency));
                    probeSlotPool = slots;
                }
            }
        }
        return slots;
    }

    private Semaphore subtitleExtractSlots() {
        Semaphore slots = subtitleExtractSlotPool;
        if (slots == null) {
            synchronized (this) {
                slots = subtitleExtractSlotPool;
                if (slots == null) {
                    slots = new Semaphore(Math.max(1, subtitleExtractConcurrency));
                    subtitleExtractSlotPool = slots;
                }
            }
        }
        return slots;
    }

    private void rejectUnsafeProbeHeader(Path file) throws IOException {
        if (file == null || !Files.isRegularFile(file)) {
            return;
        }
        byte[] buffer = new byte[VideoLiveInputFormats.HEADER_SNIFF_BYTES];
        int read;
        try (var in = Files.newInputStream(file)) {
            read = in.read(buffer);
        }
        VideoLiveInputFormats.rejectPlaylistHeader(buffer, read);
    }

    private void deleteQuietly(Path file) {
        try {
            Files.deleteIfExists(file);
        } catch (IOException ignored) {
            log.debug("忽略: {}", ignored.getMessage());
        }
    }

    private JsonNode runFfprobe(Path file) {
        try {
            // 先拒绝播放列表/拼接脚本魔数，避免本地 file,crypto,data 白名单下 ffprobe 跟随 file:// 读任意本地文件。
            rejectUnsafeProbeHeader(file);
            VideoProcessExecutor.Result result = processExecutor.execute(List.of(
                    "ffprobe",
                    "-v", "quiet",
                    "-protocol_whitelist", "file,crypto,data",
                    "-print_format", "json",
                    "-show_format",
                    "-show_streams",
                    file.toAbsolutePath().toString()
            ), PROBE_TIMEOUT);
            if (result.timedOut()) {
                log.warn("ffprobe 超时");
                return null;
            }
            if (!result.succeeded()) {
                log.warn("ffprobe 退出码异常: exitCode={}", result.exitCode());
                return null;
            }
            return JsonSupport.readTree(result.output());
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            log.warn("ffprobe 执行被中断");
            return null;
        } catch (IOException e) {
            log.warn("ffprobe 执行失败", e);
            return null;
        }
    }

    private void applyProbeResult(MediaVideoItem item, JsonNode probeResult) {
        JsonNode streams = probeResult.path("streams");
        if (!streams.isArray()) {
            return;
        }
        JsonNode selectedVideo = null;
        JsonNode selectedAudio = null;
        List<MediaSubtitleTrack> embeddedSubtitles = new ArrayList<>();

        for (int i = 0; i < streams.size(); i++) {
            JsonNode stream = streams.get(i);
            String codecType = stream.path("codec_type").asString(null);
            if ("video".equals(codecType)) {
                // 内嵌封面（attached_pic=1，如 mjpeg/png）不是正片视频轨，忽略以免覆盖正片编码与分辨率。
                if (stream.path("disposition").path("attached_pic").asInt(0) == 1) {
                    continue;
                }
                if (selectedVideo == null
                        || (stream.path("disposition").path("default").asInt(0) == 1
                                && selectedVideo.path("disposition").path("default").asInt(0) != 1)) {
                    selectedVideo = stream;
                }
            } else if ("audio".equals(codecType)) {
                // 多音轨优先保留默认轨或首条主音轨，避免被末尾评论轨覆盖。
                if (selectedAudio == null
                        || (stream.path("disposition").path("default").asInt(0) == 1
                                && selectedAudio.path("disposition").path("default").asInt(0) != 1)) {
                    selectedAudio = stream;
                }
            } else if ("subtitle".equals(codecType)) {
                MediaSubtitleTrack track = buildEmbeddedSubtitle(item, stream, i);
                if (track != null) {
                    embeddedSubtitles.add(track);
                }
            }
        }
        if (selectedVideo != null) {
            applyVideoStream(item, selectedVideo);
        }
        if (selectedAudio != null) {
            applyAudioStream(item, selectedAudio);
        }
        JsonNode format = probeResult.path("format");
        if (format.isObject()) {
            String formatName = format.path("format_name").asString(null);
            if (formatName != null && !formatName.isBlank()) {
                item.setContainerFormat(formatName);
            }
            // 提取视频总时长（秒），ffprobe 返回浮点字符串如 "7200.123456"
            String durationStr = format.path("duration").asString(null);
            if (durationStr != null && !durationStr.isBlank()) {
                try {
                    item.setDurationSeconds((int) Double.parseDouble(durationStr));
                } catch (NumberFormatException ignored) {
                    log.debug("无法解析视频时长: {}", durationStr);
                }
            }
        }

        syncEmbeddedSubtitleTracks(item, embeddedSubtitles);
    }

    /**
     * 将探测得到的内嵌字幕轨道按 streamIndex 幂等合并。
     *
     * <p>合并基准为该条目下所有携带 streamIndex 的字幕行：既包含未提取的内嵌行
     * （trackKind 为 SUBTITLE 且 fileNodeId 为空），也包含提取后被改写为 EXTERNAL
     * 的行；若只按内嵌判据取基准，已提取行会被当作消失流删除并重新插入未提取行，
     * 导致每次重探测都全量重跑提取。匹配行原位更新并保留 id、fileNodeId 与
     * trackKind，消失流 bulk 删除，仅真正新增的流插入新行。</p>
     */
    private void syncEmbeddedSubtitleTracks(MediaVideoItem item, List<MediaSubtitleTrack> probedTracks) {
        List<MediaSubtitleTrack> existingTracks = subtitleTrackRepository
                .findByOwnerUserIdAndVideoItemIdOrderBySortOrderAsc(item.getOwnerUserId(), item.getId())
                .stream()
                .filter(track -> track.getStreamIndex() != null)
                .filter(track -> TrackKind.SUBTITLE.getValue().equals(track.getTrackKind())
                        || (TrackKind.EXTERNAL.getValue().equals(track.getTrackKind())
                                && track.getFileNodeId() != null))
                .toList();
        Map<Integer, MediaSubtitleTrack> primaryByStreamIndex = new LinkedHashMap<>();
        for (MediaSubtitleTrack track : existingTracks) {
            MediaSubtitleTrack previous = primaryByStreamIndex.get(track.getStreamIndex());
            if (previous == null) {
                primaryByStreamIndex.put(track.getStreamIndex(), track);
            } else if (previous.getFileNodeId() == null && track.getFileNodeId() != null) {
                // 同一流号遗留多行时优先保留已提取行作为合并基准。
                primaryByStreamIndex.put(track.getStreamIndex(), track);
            }
        }

        Set<UUID> keptIds = new HashSet<>();
        List<MediaSubtitleTrack> toSave = new ArrayList<>();
        for (MediaSubtitleTrack probed : probedTracks) {
            MediaSubtitleTrack current = primaryByStreamIndex.get(probed.getStreamIndex());
            if (current == null) {
                toSave.add(probed);
                continue;
            }
            // 复用原行标识与提取结果：已提取行保留 fileNodeId 与 trackKind，
            // 避免重复提取；未提取行仅刷新探测得到的描述字段。
            probed.setId(current.getId());
            probed.setCreatedAt(current.getCreatedAt());
            if (current.getFileNodeId() != null) {
                probed.setFileNodeId(current.getFileNodeId());
                probed.setTrackKind(current.getTrackKind());
                probed.setLabel(current.getLabel());
            }
            keptIds.add(current.getId());
            toSave.add(probed);
        }
        List<UUID> removedIds = existingTracks.stream()
                .filter(track -> !keptIds.contains(track.getId()))
                .map(MediaSubtitleTrack::getId)
                .toList();
        // 消失流与同流号遗留的重复行一并 bulk 删除。
        if (!removedIds.isEmpty()) {
            subtitleTrackRepository.deleteAllByIdIn(item.getOwnerUserId(), removedIds);
        }
        if (!toSave.isEmpty()) {
            subtitleTrackRepository.saveAll(toSave);
        }
    }

    private void applyVideoStream(MediaVideoItem item, JsonNode stream) {
        String codecName = stream.path("codec_name").asString(null);
        if (codecName != null && !codecName.isBlank()) {
            item.setVideoCodec(codecName);
        }
        Integer width = stream.hasNonNull("width") ? stream.path("width").asInt() : null;
        Integer height = stream.hasNonNull("height") ? stream.path("height").asInt() : null;
        if (width != null && width > 0) {
            item.setResolutionWidth(width);
        }
        if (height != null && height > 0) {
            item.setResolutionHeight(height);
        }
    }

    private void applyAudioStream(MediaVideoItem item, JsonNode stream) {
        String codecName = stream.path("codec_name").asString(null);
        if (codecName != null && !codecName.isBlank()) {
            item.setAudioCodec(codecName);
        }
    }

    /** 位图字幕编码（无法转换为 WebVTT 文本，Web 端不支持） */
    private static final List<String> BITMAP_SUBTITLE_CODECS = List.of(
            "hdmv_pgs_subtitle", "dvd_subtitle", "dvb_subtitle"
    );

    private MediaSubtitleTrack buildEmbeddedSubtitle(MediaVideoItem item, JsonNode stream, int index) {
        String codecName = stream.path("codec_name").asString(null);
        if (codecName == null || codecName.isBlank()) {
            return null;
        }
        // 过滤位图字幕（PGS/VobSub/DVB），无法转换为文本格式
        if (BITMAP_SUBTITLE_CODECS.contains(codecName.trim().toLowerCase())) {
            return null;
        }
        String language = stream.path("tags").path("language").asString(null);
        if (language == null || language.isBlank()) {
            JsonNode tags = stream.path("tags");
            language = tags.isObject() ? tags.path("language").asString(null) : null;
        }
        if (language == null || language.isBlank()) {
            language = "und";
        }
        String title = null;
        JsonNode tags = stream.path("tags");
        if (tags.isObject()) {
            title = tags.path("title").asString(null);
        }
        String label = (title != null && !title.isBlank()) ? title : language + " #" + (index + 1);

        int streamIndex = stream.hasNonNull("index") ? stream.path("index").asInt(index) : index;
        MediaSubtitleTrack track = new MediaSubtitleTrack();
        track.setId(UUID.randomUUID());
        track.setOwnerUserId(item.getOwnerUserId());
        track.setVideoItemId(item.getId());
        track.setFileNodeId(null);
        track.setLanguage(language);
        track.setLabel(label);
        track.setTrackKind("SUBTITLE");
        track.setStreamIndex(streamIndex);
        track.setSortOrder(100 + streamIndex);
        return track;
    }
}
