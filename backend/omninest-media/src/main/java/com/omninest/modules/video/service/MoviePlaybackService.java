package com.omninest.modules.video.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.security.RequestPrincipal;
import com.omninest.modules.file.dto.FileContentStream;
import com.omninest.modules.file.dto.FileDownloadUrlDto;
import com.omninest.modules.file.service.FileQueryService;
import com.omninest.modules.file.service.PlaybackSessionService;
import com.omninest.modules.file.service.RcloneContentProvider;
import com.omninest.modules.file.service.S3ExternalContentProvider;
import com.omninest.modules.media.domain.MediaPlaybackProgress;
import com.omninest.modules.media.domain.MediaPlaybackType;
import com.omninest.modules.media.config.MediaProcessingLimitsProperties;
import com.omninest.modules.media.service.MediaPlaybackProgressService;
import com.omninest.modules.video.domain.MediaSubtitleTrack;
import com.omninest.modules.video.domain.MediaVideoItem;
import com.omninest.modules.video.dto.MovieDtos.PlaybackPlanDto;
import com.omninest.modules.video.dto.MovieDtos.PlaybackProgressRequest;
import com.omninest.modules.video.dto.MovieDtos.PlaybackSubtitleDto;
import com.omninest.modules.video.dto.MovieDtos.VideoPreviewFrameDto;
import com.omninest.modules.video.dto.MovieDtos.VideoPreviewFramesDto;
import com.omninest.modules.video.repository.MediaSubtitleTrackRepository;
import com.omninest.modules.video.repository.MediaMovieRepository;
import com.omninest.modules.video.repository.MediaTvEpisodeRepository;
import com.omninest.modules.video.repository.MediaVideoItemRepository;
import com.omninest.modules.video.repository.MediaWatchHistoryRepository;
import java.io.IOException;
import java.io.OutputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Instant;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.Semaphore;
import java.util.concurrent.TimeUnit;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.support.TransactionTemplate;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * 影视播放计划、进度与字幕内容服务。
 *
 * @author OmniNest
 */
@Slf4j
@Service
public class MoviePlaybackService {


    private static final int MAX_CONCURRENT_ON_DEMAND_SUBTITLE_EXTRACTS = 2;
    private static final long ON_DEMAND_SUBTITLE_WAIT_SECONDS = 10L;

    /** 限制未提取内嵌字幕的在线 FFmpeg 提取并发数，避免无界全片暂存与线程耗尽。 */
    private final Semaphore onDemandSubtitleExtractSlots =
            new Semaphore(MAX_CONCURRENT_ON_DEMAND_SUBTITLE_EXTRACTS, true);

    private final MediaVideoItemRepository videoItemRepository;
    private final MediaMovieRepository movieRepository;
    private final MediaTvEpisodeRepository episodeRepository;
    private final MediaPlaybackProgressService progressService;
    private final MediaSubtitleTrackRepository subtitleTrackRepository;
    private final FileQueryService fileQueryService;
    private final MediaWatchHistoryRepository historyRepository;
    private final MovieTaskService movieTaskService;
    private final MediaProcessingLimitsProperties processingLimits;
    private final MediaRuntimeConfigService mediaRuntimeConfigService;
    private final PlatformTransactionManager transactionManager;
    private final VideoTranscodeService videoTranscodeService;
    private final MediaContentAccessService mediaContentAccessService;
    private final MediaPlaybackTokenService mediaPlaybackTokenService;
    private final VideoPreviewThumbnailService videoPreviewThumbnailService;
    private final VideoPreviewClipService videoPreviewClipService;
    private final PlaybackSessionService playbackSessionService;

    MoviePlaybackService(
            MediaVideoItemRepository videoItemRepository,
            MediaMovieRepository movieRepository,
            MediaTvEpisodeRepository episodeRepository,
            MediaPlaybackProgressService progressService,
            MediaSubtitleTrackRepository subtitleTrackRepository,
            FileQueryService fileQueryService,
            MediaWatchHistoryRepository historyRepository,
            MovieTaskService movieTaskService,
            MediaProcessingLimitsProperties processingLimits,
            MediaRuntimeConfigService mediaRuntimeConfigService,
            PlatformTransactionManager transactionManager,
            VideoTranscodeService videoTranscodeService,
            MediaContentAccessService mediaContentAccessService,
            MediaPlaybackTokenService mediaPlaybackTokenService
    ) {
        this(
                videoItemRepository,
                movieRepository,
                episodeRepository,
                progressService,
                subtitleTrackRepository,
                fileQueryService,
                historyRepository,
                movieTaskService,
                processingLimits,
                mediaRuntimeConfigService,
                transactionManager,
                videoTranscodeService,
                mediaContentAccessService,
                mediaPlaybackTokenService,
                null,
                null,
                null
        );
    }

    public MoviePlaybackService(
            MediaVideoItemRepository videoItemRepository,
            MediaMovieRepository movieRepository,
            MediaTvEpisodeRepository episodeRepository,
            MediaPlaybackProgressService progressService,
            MediaSubtitleTrackRepository subtitleTrackRepository,
            FileQueryService fileQueryService,
            MediaWatchHistoryRepository historyRepository,
            MovieTaskService movieTaskService,
            MediaProcessingLimitsProperties processingLimits,
            MediaRuntimeConfigService mediaRuntimeConfigService,
            PlatformTransactionManager transactionManager,
            VideoTranscodeService videoTranscodeService,
            MediaContentAccessService mediaContentAccessService,
            MediaPlaybackTokenService mediaPlaybackTokenService,
            VideoPreviewThumbnailService videoPreviewThumbnailService,
            VideoPreviewClipService videoPreviewClipService
    ) {
        this(
                videoItemRepository,
                movieRepository,
                episodeRepository,
                progressService,
                subtitleTrackRepository,
                fileQueryService,
                historyRepository,
                movieTaskService,
                processingLimits,
                mediaRuntimeConfigService,
                transactionManager,
                videoTranscodeService,
                mediaContentAccessService,
                mediaPlaybackTokenService,
                videoPreviewThumbnailService,
                videoPreviewClipService,
                null
        );
    }

    @Autowired
    public MoviePlaybackService(
            MediaVideoItemRepository videoItemRepository,
            MediaMovieRepository movieRepository,
            MediaTvEpisodeRepository episodeRepository,
            MediaPlaybackProgressService progressService,
            MediaSubtitleTrackRepository subtitleTrackRepository,
            FileQueryService fileQueryService,
            MediaWatchHistoryRepository historyRepository,
            MovieTaskService movieTaskService,
            MediaProcessingLimitsProperties processingLimits,
            MediaRuntimeConfigService mediaRuntimeConfigService,
            PlatformTransactionManager transactionManager,
            VideoTranscodeService videoTranscodeService,
            MediaContentAccessService mediaContentAccessService,
            MediaPlaybackTokenService mediaPlaybackTokenService,
            VideoPreviewThumbnailService videoPreviewThumbnailService,
            VideoPreviewClipService videoPreviewClipService,
            PlaybackSessionService playbackSessionService
    ) {
        this.videoItemRepository = videoItemRepository;
        this.movieRepository = movieRepository;
        this.episodeRepository = episodeRepository;
        this.progressService = progressService;
        this.subtitleTrackRepository = subtitleTrackRepository;
        this.fileQueryService = fileQueryService;
        this.historyRepository = historyRepository;
        this.movieTaskService = movieTaskService;
        this.processingLimits = processingLimits;
        this.mediaRuntimeConfigService = mediaRuntimeConfigService;
        this.transactionManager = transactionManager;
        this.videoTranscodeService = videoTranscodeService;
        this.mediaContentAccessService = mediaContentAccessService;
        this.mediaPlaybackTokenService = mediaPlaybackTokenService;
        this.videoPreviewThumbnailService = videoPreviewThumbnailService;
        this.videoPreviewClipService = videoPreviewClipService;
        this.playbackSessionService = playbackSessionService;
    }

    public PlaybackPlanDto playbackPlan(RequestPrincipal requester, UUID videoItemId) {
        return playbackPlan(requester, null, videoItemId);
    }

    public PlaybackPlanDto playbackPlan(RequestPrincipal requester, UUID authSessionId, UUID videoItemId) {
        UUID requesterUserId = requester.userId();
        // 查询在只读事务中执行
        TransactionTemplate readOnlyTx = new TransactionTemplate(transactionManager);
        readOnlyTx.setReadOnly(true);
        readOnlyTx.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRED);
        PlaybackPlanDto plan = readOnlyTx.execute(status -> {
            MediaVideoItem item = findVideo(requesterUserId, videoItemId);
            MediaPlaybackProgress progress = progressService
                    .find(requesterUserId, MediaPlaybackType.VIDEO, videoItemId.toString())
                    .orElse(null);
            return buildPlaybackPlan(requester, authSessionId, item, progress);
        });
        // 门禁 3：外部引用视频禁止自动触发音频转码，避免后台下载完整云端原片。
        if (plan != null && !isExternalSourceKind(plan.storageSourceKind())) {
            TransactionTemplate writeTx = new TransactionTemplate(transactionManager);
            writeTx.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
            writeTx.executeWithoutResult(status ->
                    autoTriggerAudioTranscode(requesterUserId, plan));
        }
        return plan;
    }

    private PlaybackPlanDto buildPlaybackPlan(
            RequestPrincipal requester,
            UUID authSessionId,
            MediaVideoItem item,
            MediaPlaybackProgress progress
    ) {
        UUID requesterUserId = requester.userId();
        String container = item.getContainerFormat();
        String videoCodec = item.getVideoCodec();
        String audioCodec = item.getAudioCodec();
        String mode = playbackMode(container, videoCodec, audioCodec);
        String storageSourceKind = mediaContentAccessService.resolveStorageSourceKind(item);
        boolean externalSource = isExternalSourceKind(storageSourceKind);

        UUID catalogOwnerId = item.getOwnerUserId();
        Optional<PlaybackSessionService.IssuedPlaybackSession> issuedSession = playbackSessionService == null
                ? Optional.empty()
                : playbackSessionService.tryCreateSession(
                        requesterUserId,
                        authSessionId,
                        PlaybackSessionService.RESOURCE_VIDEO_ITEM,
                        item.getId(),
                        null
                );
        String playbackToken;
        Instant tokenExpiresAt;
        String playbackSessionId;
        if (issuedSession.isPresent()) {
            playbackToken = issuedSession.get().token();
            tokenExpiresAt = issuedSession.get().expiresAt();
            playbackSessionId = issuedSession.get().sessionId();
        } else {
            MediaPlaybackTokenService.IssuedMediaToken mediaToken = mediaPlaybackTokenService.issue(
                    requesterUserId,
                    item.getId()
            );
            playbackToken = mediaToken.token();
            tokenExpiresAt = mediaToken.expiresAt();
            playbackSessionId = null;
        }
        // 原片地址必须按请求者签发：FileDownloadService 的下载判定是"传入主体是否所有者"，
        // 传 catalogOwnerId 会让共享空间成员绕过 CAN_DOWNLOAD 直接取得原件字节。
        FileDownloadUrlDto downloadUrl = item.getLibrarySourceId() == null
                ? fileQueryService.createDownloadUrl(requester, item.getFileNodeId())
                : new FileDownloadUrlDto(
                        item.getFileNodeId(),
                        null,
                        "/api/v1/public/video/items/" + item.getId() + "/content?token=" + playbackToken,
                        tokenExpiresAt
                );
        String streamUrl = null;
        boolean hasAudioCache = false;
        String webFallbackReason = null;

        if ("TRANSCODE_REQUIRED".equals(mode)) {
            if (externalSource) {
                webFallbackReason = "EXTERNAL_TRANSCODE_UNSUPPORTED";
            } else {
                // 检查是否有已缓存的 AAC 音频（仅音频转码，视频流 copy）
                MediaVideoItem audioCached = videoItemRepository
                        .findByOwnerUserIdAndSourceVideoItemIdAndVersionLabel(catalogOwnerId, item.getId(), "AUDIO_ONLY")
                        .orElse(null);
                hasAudioCache = audioCached != null;
                streamUrl = "/api/v1/public/video/items/" + item.getId() + "/stream?token=" + playbackToken;
            }
        }

        log.info("播放计划: videoItemId={}, sourceKind={}, container={}, videoCodec={}, audioCodec={}, mode={}, hasAudioCache={}",
                item.getId(), storageSourceKind, container, videoCodec, audioCodec, mode, hasAudioCache);

        List<PlaybackSubtitleDto> subtitles = subtitleTrackRepository
                .findByOwnerUserIdAndVideoItemIdOrderBySortOrderAsc(catalogOwnerId, item.getId())
                .stream()
                .map(track -> toSubtitleDto(item.getId(), playbackToken, track))
                .toList();
        long safeDur = safeDuration(item);
        long progressDur = progress == null ? 0 : progress.getDurationSeconds();
        // 门禁 4：外部引用视频不提供服务端抽帧模板，避免按时间点频繁拉取远端视频片段。
        String previewFrameUrlTemplate = externalSource
                ? null
                : previewFrameUrlTemplate(item.getId(), playbackToken);
        return new PlaybackPlanDto(
                item.getId(),
                mode,
                downloadUrl.downloadUrl(),
                downloadUrl.expiresAt(),
                progress == null ? 0 : progress.getPositionSeconds(),
                Math.max(safeDur, progressDur),
                container,
                videoCodec,
                audioCodec,
                subtitles,
                streamUrl,
                hasAudioCache,
                previewFrameUrlTemplate,
                playbackSessionId,
                storageSourceKind,
                webFallbackReason,
                externalSource
        );
    }

    private static boolean isExternalSourceKind(String sourceKind) {
        return S3ExternalContentProvider.PROVIDER_TYPE.equals(sourceKind)
                || RcloneContentProvider.PROVIDER_TYPE.equals(sourceKind);
    }

    /**
     * 为影片或分集卡片生成悬停预览关键帧清单（含带短期令牌的抽帧地址）。
     *
     * @param requesterUserId 请求者用户 ID
     * @param videoItemId 视频条目 ID
     * @param requestedCount 期望采样的关键帧数（钳制到 1..10）
     * @return 预览关键帧清单
     */
    @Transactional(readOnly = true)
    public VideoPreviewFramesDto previewFrames(UUID requesterUserId, UUID videoItemId, int requestedCount) {
        MediaVideoItem item = findVideo(requesterUserId, videoItemId);
        return buildPreviewFrames(requesterUserId, item, requestedCount);
    }

    /**
     * 为剧集系列选取代表分集并生成悬停预览关键帧清单。
     *
     * @param requesterUserId 请求者用户 ID
     * @param seriesId 剧集系列 ID
     * @param requestedCount 期望采样的关键帧数（钳制到 1..10）
     * @return 预览关键帧清单
     */
    @Transactional(readOnly = true)
    public VideoPreviewFramesDto seriesPreviewFrames(UUID requesterUserId, UUID seriesId, int requestedCount) {
        MediaVideoItem item = mediaContentAccessService.findRepresentativeSeriesVideo(requesterUserId, seriesId)
                .orElseThrow(() -> new BusinessException(ErrorCode.MEDIA_NOT_FOUND, "剧集暂无可预览的视频条目"));
        return buildPreviewFrames(requesterUserId, item, requestedCount);
    }

    /**
     * 通过短期媒体令牌按需抽取并返回指定时间点的视频缩略图。
     *
     * <p>刻意不开启数据库事务：ffmpeg 抽帧属于外部子进程执行，不能在等待期间持有数据库连接。</p>
     */
    public Optional<byte[]> loadPreviewFrameByToken(String token, UUID videoItemId, long positionSeconds) {
        if (videoPreviewThumbnailService == null) {
            return Optional.empty();
        }
        // 悬停预览清单签发的是用途受限的 PREVIEW 令牌（同时兼容播放器进度条的 PLAYBACK 令牌），
        // 必须走预览授权入口，不能走拒绝 PREVIEW 的完整流播放校验。
        MediaContentAccessService.TokenVideoAccess access =
                mediaContentAccessService.requirePreviewTokenVideoAccess(token, videoItemId);
        // 门禁 4：外部引用视频禁止后端 ffmpeg 抽帧。
        if (mediaContentAccessService.isExternalReferenceVideo(access.item())) {
            return Optional.empty();
        }
        return videoPreviewThumbnailService.loadOrExtractFrame(access.item(), positionSeconds);
    }

    /**
     * 通过短期媒体令牌读取已缓存的 Animated WebP 预览动图；未就绪时异步触发生成并返回空。
     */
    public Optional<byte[]> loadPreviewClipByToken(String token, UUID videoItemId) {
        if (videoPreviewClipService == null) {
            return Optional.empty();
        }
        MediaContentAccessService.TokenVideoAccess access =
                mediaContentAccessService.requirePreviewTokenVideoAccess(token, videoItemId);
        // 门禁 4：外部引用视频禁止触发远程预览动图生成。
        if (mediaContentAccessService.isExternalReferenceVideo(access.item())) {
            return Optional.empty();
        }
        Optional<byte[]> cached = videoPreviewClipService.loadCachedClip(access.item());
        if (cached.isEmpty()) {
            videoPreviewClipService.triggerAsyncGeneration(access.item(), safeDuration(access.item()));
        }
        return cached;
    }

    private VideoPreviewFramesDto buildPreviewFrames(
            UUID requesterUserId,
            MediaVideoItem item,
            int requestedCount
    ) {
        int count = Math.clamp(requestedCount, 1, 10);
        MediaPlaybackProgress progress = progressService
                .find(requesterUserId, MediaPlaybackType.VIDEO, item.getId().toString())
                .orElse(null);
        long safeDur = safeDuration(item);
        long progressDur = progress == null ? 0L : progress.getDurationSeconds();
        long duration = Math.max(safeDur, progressDur);
        // 门禁 4：外部引用视频直接返回空预览清单，不触发服务端抽帧或 WebP 生成。
        if (mediaContentAccessService.isExternalReferenceVideo(item)) {
            return new VideoPreviewFramesDto(item.getId(), duration, null, List.of(), null, false);
        }

        MediaPlaybackTokenService.IssuedMediaToken mediaToken = mediaPlaybackTokenService.issuePreview(
                requesterUserId,
                item.getId()
        );
        String template = previewFrameUrlTemplate(item.getId(), mediaToken.token());
        String previewClipUrl = previewClipUrl(item.getId(), mediaToken.token());
        boolean previewClipReady = videoPreviewClipService != null && videoPreviewClipService.isClipReady(item);
        if (!previewClipReady && videoPreviewClipService != null) {
            videoPreviewClipService.triggerAsyncGeneration(item, duration);
        }
        List<Long> positions = samplePreviewPositions(duration, count);
        List<VideoPreviewFrameDto> frames = new ArrayList<>(positions.size());
        for (long second : positions) {
            frames.add(new VideoPreviewFrameDto(second, template + "&t=" + second));
        }
        return new VideoPreviewFramesDto(
                item.getId(),
                duration,
                template,
                List.copyOf(frames),
                previewClipUrl,
                previewClipReady
        );
    }

    private List<Long> samplePreviewPositions(long durationSeconds, int count) {
        if (durationSeconds <= 2) {
            return List.of(1L);
        }
        if (count == 1) {
            return List.of(Math.max(1L, Math.round(durationSeconds * 0.25)));
        }
        Set<Long> positions = new LinkedHashSet<>();
        double startRatio = 0.08;
        double endRatio = 0.86;
        for (int index = 0; index < count; index++) {
            double ratio = startRatio + ((endRatio - startRatio) * index) / (count - 1);
            long second = Math.clamp(Math.round(durationSeconds * ratio), 1L, durationSeconds - 1L);
            positions.add(second);
        }
        return List.copyOf(positions);
    }

    private String previewFrameUrlTemplate(UUID videoItemId, String token) {
        return "/api/v1/public/video/items/" + videoItemId + "/preview-frame?token=" + token;
    }

    private String previewClipUrl(UUID videoItemId, String token) {
        return "/api/v1/public/video/items/" + videoItemId + "/preview-clip?token=" + token;
    }

    /**
     * 保存播放进度与观看历史。
     *
     * <p>心跳每 20 秒一次，且暂停与退出各一次，因此这里不重算播放计划：{@code buildPlaybackPlan}
     * 每次都要签发播放 Token、回查文件节点与对象、签下载 URL、查转码缓存与全部字幕轨道，
     * 而客户端心跳根本不读取响应体。</p>
     */
    @Transactional(rollbackFor = Exception.class)
    public void updateProgress(UUID requesterUserId, UUID videoItemId, PlaybackProgressRequest request) {
        MediaVideoItem item = findVideo(requesterUserId, videoItemId);
        long duration = request.durationSeconds() > 0 ? request.durationSeconds() : safeDuration(item);
        long position = Math.max(0, request.positionSeconds());
        MediaPlaybackProgress progress = progressService.save(
                requesterUserId,
                MediaPlaybackType.VIDEO,
                videoItemId.toString(),
                position,
                duration,
                request.completed(),
                request.clientUpdatedAt(),
                request.deviceId()
        );
        historyRepository.upsertWatched(
                UUID.randomUUID(),
                requesterUserId,
                videoItemId,
                progress.getPositionSeconds(),
                progress.getDurationSeconds(),
                progress.isCompleted(),
                Instant.now()
        );
    }

    private MediaVideoItem findVideo(UUID requesterUserId, UUID videoItemId) {
        return mediaContentAccessService.requireReadableVideo(requesterUserId, videoItemId);
    }

    private PlaybackSubtitleDto toSubtitleDto(UUID videoItemId, String token, MediaSubtitleTrack track) {
        String url = "/api/v1/public/video/items/" + videoItemId
                + "/subtitles/" + track.getId() + "?token=" + token;
        return new PlaybackSubtitleDto(
                track.getId(),
                track.getLanguage(),
                track.getLabel(),
                track.getTrackKind(),
                url,
                track.getStreamIndex()
        );
    }

    /**
     * 使用媒体短期令牌流式写出字幕，且每次请求重新校验媒体库授权。
     *
     * <p>刻意不开事务：本方法可能一路走到下面的 ffmpeg 提取，只读事务会在整个流式期间
     * 占住一个连接池连接，而 {@code VideoTranscodeService} 对 ffmpeg 的超时上限是 180 分钟，
     * 并发几条字幕请求即可耗尽连接。鉴权与取数由各自带事务的协作者完成。
     */
    public void writeSubtitleContentByToken(String token, UUID videoItemId, UUID subtitleId, OutputStream out)
            throws IOException {
        MediaPlaybackTokenService.MediaGrant grant = requireSubtitleTrackByToken(token, videoItemId, subtitleId);
        writeSubtitleContent(grant.requesterUserId(), subtitleId, out);
    }

    /**
     * 只校验字幕访问令牌与轨道归属，不写响应；供控制器先完成校验再设置响应头。
     *
     * @param token 媒体播放令牌
     * @param videoItemId 影片条目 ID
     * @param subtitleId 字幕轨道 ID
     * @return 已校验的媒体授权
     */
    public MediaPlaybackTokenService.MediaGrant requireSubtitleTrackByToken(
            String token, UUID videoItemId, UUID subtitleId) {
        UUID requesterUserId = mediaContentAccessService.resolveSubtitleRequester(token, videoItemId);
        MediaSubtitleTrack track = subtitleTrackRepository.findById(subtitleId)
                .orElseThrow(() -> new BusinessException(ErrorCode.MEDIA_NOT_FOUND, "字幕轨道不存在"));
        if (!videoItemId.equals(track.getVideoItemId())) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "媒体令牌不能访问其他影片的字幕");
        }
        MediaVideoItem item = mediaContentAccessService.requireReadableVideo(requesterUserId, videoItemId);
        requireSubtitleDeliverable(item, track);
        return new MediaPlaybackTokenService.MediaGrant(requesterUserId, "VIDEO_ITEM", videoItemId, Instant.now());
    }

    /**
     * 校验字幕存在、影片可读性与外部源内嵌字幕门禁，不写响应；供控制器先校验再设置响应头。
     *
     * @param requesterUserId 当前用户 ID
     * @param subtitleId 字幕轨道 ID
     */
    public void requireSubtitleContentAccess(UUID requesterUserId, UUID subtitleId) {
        MediaSubtitleTrack track = subtitleTrackRepository.findById(subtitleId)
                .orElseThrow(() -> new BusinessException(ErrorCode.MEDIA_NOT_FOUND, "字幕轨道不存在"));
        MediaVideoItem item = mediaContentAccessService.requireReadableVideo(requesterUserId, track.getVideoItemId());
        requireSubtitleDeliverable(item, track);
    }

    private void requireSubtitleDeliverable(MediaVideoItem item, MediaSubtitleTrack track) {
        // 门禁 5：必须在响应头固定为 text/plain 前拦截外部源未提取的内嵌字幕，确保返回标准 JSON 错误。
        if (track.getFileNodeId() == null
                && track.getStreamIndex() != null
                && mediaContentAccessService.isExternalReferenceVideo(item)) {
            throw new BusinessException(
                    ErrorCode.MEDIA_FORMAT_UNSUPPORTED,
                    "远程外部视频暂不支持在线提取内嵌字幕，请使用外挂字幕、客户端原生解码内嵌字幕或先复制到 OmniNest"
            );
        }
    }

    /**
     * 延迟获取输出流的函数式接口：允许在所有鉴权、并发槽位与文件大小校验通过后再设置响应头并打开输出流。
     */
    @FunctionalInterface
    public interface OutputStreamOpener {
        OutputStream open() throws IOException;
    }

    /**
     * 通过短期媒体令牌写出字幕内容（支持延迟打开响应流，确保 503/413 等错误仍可按 JSON 返回）。
     */
    public void writeSubtitleContentByToken(
            String token,
            UUID videoItemId,
            UUID subtitleId,
            OutputStreamOpener outOpener
    ) throws IOException {
        MediaContentAccessService.TokenVideoAccess access =
                mediaContentAccessService.requireTokenVideoAccess(token, videoItemId);
        MediaSubtitleTrack track = subtitleTrackRepository.findById(subtitleId)
                .orElseThrow(() -> new BusinessException(ErrorCode.MEDIA_NOT_FOUND, "字幕轨道不存在"));
        if (!access.item().getId().equals(track.getVideoItemId())) {
            throw new BusinessException(ErrorCode.MEDIA_NOT_FOUND, "字幕轨道不属于当前视频");
        }
        writeSubtitleContent(access.requesterUserId(), subtitleId, outOpener);
    }

    /**
     * 流式写出字幕文件内容（兼容既有直接传入 OutputStream 的调用方）。
     */
    public void writeSubtitleContent(UUID requesterUserId, UUID subtitleId, OutputStream out)
            throws IOException {
        writeSubtitleContent(requesterUserId, subtitleId, () -> out);
    }

    /**
     * 流式写出字幕文件内容，在所有业务校验、限流获取及抽帧大小校验通过后才打开输出流。
     *
     * <p>不开事务的理由同 {@link #writeSubtitleContentByToken}：内嵌字幕在没提取过时要现场
     * 跑 ffmpeg，时长量级是分钟而不是毫秒，绝不能把它包在持库连接的事务里。
     */
    public void writeSubtitleContent(UUID requesterUserId, UUID subtitleId, OutputStreamOpener outOpener)
            throws IOException {
        MediaSubtitleTrack track = subtitleTrackRepository.findById(subtitleId)
                .orElseThrow(() -> new BusinessException(ErrorCode.MEDIA_NOT_FOUND, "字幕轨道不存在"));
        MediaVideoItem item = mediaContentAccessService.requireReadableVideo(requesterUserId, track.getVideoItemId());
        // 先把要用的标量取出来：之后既不再读库，也不依赖仍处托管态的实体。
        UUID catalogOwnerId = item.getOwnerUserId();
        UUID videoFileNodeId = item.getFileNodeId();
        UUID videoItemId = item.getId();
        UUID subtitleFileNodeId = track.getFileNodeId();
        Integer subtitleStreamIndex = track.getStreamIndex();
        try {
            if (subtitleFileNodeId != null) {
                try (FileContentStream content = fileQueryService.openOwnedFileContent(
                        catalogOwnerId,
                        subtitleFileNodeId
                )) {
                    if (content.sizeBytes() > processingLimits.getMaxSubtitleBytes()) {
                        throw new BusinessException(ErrorCode.FILE_SIZE_EXCEEDED, "字幕文件超过大小限制");
                    }
                    content.inputStream().transferTo(outOpener.open());
                }
            } else if (subtitleStreamIndex != null) {
                // 门禁 5：外部引用视频禁止在线 ffmpeg 提取内嵌字幕，避免为单条字幕下载整片远端原文件。
                if (mediaContentAccessService.isExternalReferenceVideo(item)) {
                    throw new BusinessException(
                            ErrorCode.MEDIA_FORMAT_UNSUPPORTED,
                            "远程外部视频暂不支持在线提取内嵌字幕，请使用外挂字幕、客户端原生解码内嵌字幕或先复制到 OmniNest"
                    );
                }
                if (!onDemandSubtitleExtractSlots.tryAcquire(ON_DEMAND_SUBTITLE_WAIT_SECONDS, TimeUnit.SECONDS)) {
                    throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "内嵌字幕提取繁忙，请稍后重试");
                }
                try {
                    Path vttFile = videoTranscodeService.extractSubtitleToWebVtt(
                            catalogOwnerId, videoFileNodeId, videoItemId, subtitleStreamIndex);
                    try {
                        if (Files.size(vttFile) > processingLimits.getMaxSubtitleBytes()) {
                            throw new BusinessException(ErrorCode.FILE_SIZE_EXCEEDED, "字幕文件超过大小限制");
                        }
                        Files.copy(vttFile, outOpener.open());
                    } finally {
                        Files.deleteIfExists(vttFile);
                    }
                } finally {
                    onDemandSubtitleExtractSlots.release();
                }
            } else {
                throw new BusinessException(ErrorCode.MEDIA_NOT_FOUND, "字幕轨道无可用内容");
            }
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "内嵌字幕提取被中断，请稍后重试");
        } catch (BusinessException e) {
            throw e;
        } catch (IOException e) {
            throw e;
        } catch (Exception e) {
            throw new BusinessException(ErrorCode.MEDIA_NOT_FOUND, "字幕内容读取失败: " + e.getMessage());
        }
    }

    private long safeDuration(MediaVideoItem item) {
        // 优先使用 ffprobe 探测到的实际文件时长（精确到秒，避免导演剪辑版/加长版与 TMDB 分钟估算偏差）
        if (item.getDurationSeconds() != null && item.getDurationSeconds() > 0) {
            return item.getDurationSeconds().longValue();
        }
        // 未探测时回退元数据时长（TMDB 等来源）
        if (item.getMovieId() != null) {
            long movieDur = movieRepository.findById(item.getMovieId())
                    .map(m -> m.getRuntimeSeconds() == null ? 0L : (long) m.getRuntimeSeconds())
                    .orElse(0L);
            if (movieDur > 0) return movieDur;
        }
        if (item.getEpisodeId() != null) {
            long episodeDur = episodeRepository.findById(item.getEpisodeId())
                    .map(e -> e.getRuntimeSeconds() == null ? 0L : (long) e.getRuntimeSeconds())
                    .orElse(0L);
            if (episodeDur > 0) return episodeDur;
        }
        return 0L;
    }

    private String playbackMode(String container, String videoCodec, String audioCodec) {
        String normalizedContainer = normalize(container);
        String normalizedVideo = normalize(videoCodec);
        String normalizedAudio = normalize(audioCodec);
        // WebM 本是 Matroska 子集：Chrome/Edge 的解复用器可直接播放
        // matroska 容器中的 av1/vp9/vp8 + opus/vorbis 轨道（按 video/webm 提供）。
        // 此前仅因容器名 MATROSKA 落入转码流，Seek 精度受限（D-007）。
        boolean webmFamily = normalizedContainer != null
                && (normalizedContainer.contains("webm") || normalizedContainer.contains("matroska"));
        boolean webmVideo = normalizedVideo != null
                && (normalizedVideo.equals("av1")
                        || normalizedVideo.equals("vp9")
                        || normalizedVideo.equals("vp8"));
        boolean webmAudio = normalizedAudio == null
                || normalizedAudio.equals("opus")
                || normalizedAudio.equals("vorbis");
        if (webmFamily && webmVideo && webmAudio) {
            return "DIRECT_PLAY";
        }
        // ffprobe 对标准 MP4/M4V 返回复合容器名 "mov,mp4,m4a,3gp,3g2,mj2"；按逗号分词匹配 mp4/m4v，
        // 同时保持纯 webm 仅在非 matroska 复合名时进入直放，避免 MKV+H264 绕过浏览器容器兼容检查。
        boolean directContainer = normalizedContainer == null
                || normalizedContainer.equals("webm")
                || containsContainerToken(normalizedContainer, "mp4")
                || containsContainerToken(normalizedContainer, "m4v");
        // hevc/h265: Chrome 107+ 支持硬件解码（需 GPU + 硬件加速），Safari 原生支持
        boolean directVideo = normalizedVideo == null
                || normalizedVideo.equals("h264")
                || normalizedVideo.equals("avc")
                || normalizedVideo.equals("hevc")
                || normalizedVideo.equals("h265")
                || normalizedVideo.equals("vp9")
                || normalizedVideo.equals("av1");
        boolean directAudio = normalizedAudio == null
                || normalizedAudio.equals("aac")
                || normalizedAudio.equals("mp3")
                || normalizedAudio.equals("opus");
        return directContainer && directVideo && directAudio ? "DIRECT_PLAY" : "TRANSCODE_REQUIRED";
    }

    private boolean containsContainerToken(String normalizedContainer, String token) {
        for (String part : normalizedContainer.split(",")) {
            if (token.equals(part.trim())) {
                return true;
            }
        }
        return false;
    }

    private String normalize(String value) {
        return value == null ? null : value.trim().toLowerCase(Locale.ROOT);
    }

    /**
     * 首次播放时自动触发音频转码后台任务（仅提取 AAC 音频轨道）。
     * 条件：源视频需要转码（TRANSCODE_REQUIRED）+ 无 AUDIO_ONLY 缓存版本。
     * 仅转音频（~35MB），视频流播放时从原始文件 copy，不额外占用存储。
     * 在独立写事务中执行，与 playbackPlan 的只读事务隔离。
     */
    private void autoTriggerAudioTranscode(UUID requesterUserId, PlaybackPlanDto plan) {
        if (!mediaRuntimeConfigService.transcodeEnabled()) {
            return;
        }
        if (!"TRANSCODE_REQUIRED".equals(plan.mode())) {
            return;
        }
        UUID videoItemId = plan.videoItemId();
        MediaVideoItem item = mediaContentAccessService.requireReadableVideo(requesterUserId, videoItemId);
        UUID catalogOwnerId = item.getOwnerUserId();
        boolean hasAudioCache = videoItemRepository
                .findByOwnerUserIdAndSourceVideoItemIdAndVersionLabel(catalogOwnerId, videoItemId, "AUDIO_ONLY")
                .isPresent();
        if (hasAudioCache) {
            return;
        }
        try {
            // 任务必须记在请求者名下：传片库所有者会让观看者既看不到也取消不了自己触发的作业。
            movieTaskService.createTranscodeTask(requesterUserId, videoItemId, true);
            log.info("自动触发音频转码: videoItemId={}", videoItemId);
        } catch (Exception e) {
            log.debug("自动触发音频转码失败（可能已存在任务）: videoItemId={}, message={}",
                    videoItemId, e.getMessage());
        }
    }
}
