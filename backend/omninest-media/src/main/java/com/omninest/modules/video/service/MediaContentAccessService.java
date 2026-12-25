package com.omninest.modules.video.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.playback.PlaybackSessionRecord;
import com.omninest.modules.file.domain.MediaContentPurpose;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.file.dto.FileContentResource;
import com.omninest.modules.file.dto.FileContentStream;
import com.omninest.modules.file.dto.MediaDeliveryTarget;
import com.omninest.modules.file.service.FileContentAccessService;
import com.omninest.modules.file.service.FileLifecycleGuard;
import com.omninest.modules.file.service.PlaybackSessionService;
import com.omninest.modules.media.domain.ResourceType;
import com.omninest.modules.video.domain.ContentAsset;
import com.omninest.modules.video.domain.MediaMovie;
import com.omninest.modules.video.domain.MediaVideoItem;
import com.omninest.modules.video.domain.MediaTvSeries;
import com.omninest.modules.video.repository.ContentAssetRepository;
import com.omninest.modules.video.repository.MediaMovieRepository;
import com.omninest.modules.video.repository.MediaTvSeriesRepository;
import com.omninest.modules.video.repository.MediaVideoItemRepository;
import java.util.Locale;
import java.util.Optional;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * 将媒体业务授权和 File Provider 安全读取连接为受控内容边界。
 *
 * @author OmniNest
 */
@Service
public class MediaContentAccessService {

    private final MediaVideoItemRepository videoItemRepository;
    private final MediaTvSeriesRepository tvSeriesRepository;
    private final MediaMovieRepository movieRepository;
    private final MediaLibraryAccessService libraryAccessService;
    private final FileContentAccessService fileContentAccessService;
    private final FileLifecycleGuard fileLifecycleGuard;
    private final MediaPlaybackTokenService tokenService;
    private final ContentAssetRepository contentAssetRepository;
    private final PlaybackSessionService playbackSessionService;

    @Autowired
    public MediaContentAccessService(
            MediaVideoItemRepository videoItemRepository,
            MediaTvSeriesRepository tvSeriesRepository,
            MediaMovieRepository movieRepository,
            MediaLibraryAccessService libraryAccessService,
            FileContentAccessService fileContentAccessService,
            FileLifecycleGuard fileLifecycleGuard,
            MediaPlaybackTokenService tokenService,
            ContentAssetRepository contentAssetRepository,
            PlaybackSessionService playbackSessionService
    ) {
        this.videoItemRepository = videoItemRepository;
        this.tvSeriesRepository = tvSeriesRepository;
        this.movieRepository = movieRepository;
        this.libraryAccessService = libraryAccessService;
        this.fileContentAccessService = fileContentAccessService;
        this.fileLifecycleGuard = fileLifecycleGuard;
        this.tokenService = tokenService;
        this.contentAssetRepository = contentAssetRepository;
        this.playbackSessionService = playbackSessionService;
    }

    /** 兼容旧单测的 8 参构造器。 */
    public MediaContentAccessService(
            MediaVideoItemRepository videoItemRepository,
            MediaTvSeriesRepository tvSeriesRepository,
            MediaMovieRepository movieRepository,
            MediaLibraryAccessService libraryAccessService,
            FileContentAccessService fileContentAccessService,
            FileLifecycleGuard fileLifecycleGuard,
            MediaPlaybackTokenService tokenService,
            ContentAssetRepository contentAssetRepository
    ) {
        this(videoItemRepository, tvSeriesRepository, movieRepository, libraryAccessService,
                fileContentAccessService, fileLifecycleGuard, tokenService, contentAssetRepository, null);
    }

    /** 校验请求用户并返回可读视频。 */
    @Transactional(readOnly = true)
    public MediaVideoItem requireReadableVideo(UUID requesterUserId, UUID videoItemId) {
        MediaVideoItem item = videoItemRepository.findById(videoItemId)
                .orElseThrow(() -> new BusinessException(ErrorCode.MEDIA_NOT_FOUND, "媒体资源不存在"));
        if (item.getLibrarySourceId() != null) {
            libraryAccessService.requireRead(requesterUserId, item.getLibrarySourceId());
            return item;
        }
        libraryAccessService.requireReadPermission(requesterUserId);
        // 文件来源认网盘空间：File 模块的生命周期守卫已把"本人文件"与
        // "共享空间 + CAN_BROWSE"合成一处，影视侧不再复制 owner 比对。
        fileLifecycleGuard.requireReadable(requesterUserId, item.getFileNodeId());
        return item;
    }

    /** 校验请求用户并返回可读系列。 */
    @Transactional(readOnly = true)
    public MediaTvSeries requireReadableSeries(UUID requesterUserId, UUID seriesId) {
        MediaTvSeries series = tvSeriesRepository.findById(seriesId)
                .orElseThrow(() -> new BusinessException(ErrorCode.MEDIA_NOT_FOUND, "剧集不存在"));
        if (series.getLibrarySourceId() != null) {
            libraryAccessService.requireRead(requesterUserId, series.getLibrarySourceId());
            return series;
        }
        libraryAccessService.requireReadPermission(requesterUserId);
        if (series.getOwnerUserId().equals(requesterUserId)) {
            return series;
        }
        // 共享空间成员只能看到确有可读文件的系列，判据与列表查询共用同一套二分条件。
        MediaLibraryAccessService.MediaVisibilityScope scope =
                libraryAccessService.visibilityScope(requesterUserId);
        return tvSeriesRepository
                .findActiveReadableById(
                        seriesId,
                        scope.requesterUserId(),
                        scope.sharedSpaceReadable(),
                        SpaceType.SHARED,
                        scope.librarySourceIds()
                )
                .orElseThrow(() -> new BusinessException(ErrorCode.MEDIA_NOT_FOUND, "剧集不存在"));
    }

    /** 查找系列中第一个可读的原始分集视频条目，用于系列卡片预览关键帧。 */
    @Transactional(readOnly = true)
    public Optional<MediaVideoItem> findRepresentativeSeriesVideo(UUID requesterUserId, UUID seriesId) {
        requireReadableSeries(requesterUserId, seriesId);
        MediaLibraryAccessService.MediaVisibilityScope scope =
                libraryAccessService.visibilityScope(requesterUserId);
        return videoItemRepository.findReadableBySeriesId(
                        scope.requesterUserId(),
                        scope.sharedSpaceReadable(),
                        SpaceType.SHARED,
                        scope.librarySourceIds(),
                        seriesId
                )
                .stream()
                .findFirst();
    }

    /**
     * 只读探测请求者能否读取该视频条目。
     *
     * <p>访问判定本身以异常表达拒绝，这里的调用方（如 Web 端"是否需要转码"探测）只需要
     * 一个存在性结论；只收敛业务异常，数据库或存储故障照常上抛。</p>
     *
     * @param requesterUserId 请求用户 ID
     * @param videoItemId 视频条目标识
     * @return 可读时返回条目，否则返回空
     */
    @Transactional(readOnly = true)
    public Optional<MediaVideoItem> findReadableVideo(UUID requesterUserId, UUID videoItemId) {
        try {
            return Optional.of(requireReadableVideo(requesterUserId, videoItemId));
        } catch (BusinessException exception) {
            return Optional.empty();
        }
    }

    /**
     * 使用滑动播放会话令牌或降级短期媒体令牌解析统一分发目标（支持本地、MinIO、外部 S3 与外部 Rclone）。
     *
     * <p>不开事务：解析交付目标可能发起 S3 预签名或 Rclone remote 检查，避免在只读事务中占用数据库连接。</p>
     */
    public MediaDeliveryTarget resolvePlaybackDelivery(
            String token,
            UUID videoItemId,
            MediaDeliveryTarget.DeliveryContext context
    ) {
        UUID requesterUserId = resolvePlaybackRequester(token, videoItemId);
        MediaVideoItem item = requireReadableVideo(requesterUserId, videoItemId);
        if (item.getLibrarySourceId() == null && !requesterUserId.equals(item.getOwnerUserId())) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "非本地媒体库共享视频不允许通过此端点直出原片");
        }
        MediaDeliveryTarget target = fileContentAccessService.resolveAuthorizedMediaDelivery(
                item.getFileNodeId(),
                MediaContentPurpose.MEDIA_PLAYBACK,
                item.getOwnerUserId(),
                context
        );
        return withWebmFamilyMimeType(item, target);
    }

    /**
     * 使用短期媒体令牌打开已授权播放会话的媒体内容（本地影片走 Range 资源）。
     *
     * <p>不开事务：取流会向对象存储发起 GET，只读事务会把连接占用到首字节返回；
     * 令牌校验与业务定位是各自独立的只读查询，PostgreSQL 的 READ COMMITTED 本来也是语句级快照。</p>
     */
    public FileContentResource openPlaybackContent(String token, UUID videoItemId) {
        UUID requesterUserId = resolvePlaybackRequester(token, videoItemId);
        MediaVideoItem item = requireReadableVideo(requesterUserId, videoItemId);
        // 网盘来源（非本地媒体库）的跨用户原片访问必须走 FileDownloadService 校验 CAN_DOWNLOAD，
        // 禁止借公开媒体内容端点直接按 catalogOwner 身份拉取他人共享视频原字节。
        if (item.getLibrarySourceId() == null && !requesterUserId.equals(item.getOwnerUserId())) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "非本地媒体库共享视频不允许通过此端点直出原片");
        }
        FileContentResource content = fileContentAccessService.openAuthorizedMediaResource(
                item.getFileNodeId(),
                MediaContentPurpose.MEDIA_PLAYBACK,
                item.getOwnerUserId()
        );
        return withWebmFamilyMimeType(item, content);
    }

    /**
     * 解析视频存储源类型编码（{@code MANAGED} / {@code LOCAL_FILESYSTEM} / {@code S3_EXTERNAL} / {@code RCLONE_EXTERNAL}）。
     */
    public String resolveStorageSourceKind(MediaVideoItem item) {
        if (item == null || item.getFileNodeId() == null) {
            return "MANAGED";
        }
        return fileContentAccessService.resolveStorageSourceKind(item.getFileNodeId());
    }

    /**
     * 判断视频对应的文件节点是否为尚未晋升的外部只读引用节点。
     */
    public boolean isExternalReferenceVideo(MediaVideoItem item) {
        return item != null
                && item.getFileNodeId() != null
                && fileContentAccessService.isExternalReferenceNode(item.getFileNodeId());
    }

    /**
     * 校验视频预览令牌（兼容 Redis 滑动会话令牌与 PLAYBACK/PREVIEW 令牌，拒绝 ASSET 海报令牌）。
     */
    public UUID resolveVideoTokenRequester(String token, UUID videoItemId) {
        if (playbackSessionService != null && playbackSessionService.isPlaybackSessionToken(token)) {
            PlaybackSessionRecord session = playbackSessionService.requireValidSession(
                    token,
                    PlaybackSessionService.RESOURCE_VIDEO_ITEM,
                    videoItemId
            );
            return session.userId();
        }
        return tokenService.requirePreviewGrant(token, videoItemId).requesterUserId();
    }

    /** 校验请求用户对指定视频具备原片/另存下载权限（非本地媒体库共享视频必须具备 CAN_DOWNLOAD）。 */
    @Transactional(readOnly = true)
    public void requireDownloadableVideo(UUID requesterUserId, MediaVideoItem item) {
        if (item == null || item.getLibrarySourceId() != null || requesterUserId.equals(item.getOwnerUserId())) {
            return;
        }
        fileLifecycleGuard.requireDownloadableByUser(requesterUserId, item.getFileNodeId());
    }

    /**
     * 校验字幕读取授权（接受 Redis 滑动播放会话、PLAYBACK 与专用 SUBTITLE 令牌，拒绝 ASSET/PREVIEW 令牌）。
     */
    public UUID resolveSubtitleRequester(String token, UUID videoItemId) {
        if (playbackSessionService != null && playbackSessionService.isPlaybackSessionToken(token)) {
            PlaybackSessionRecord session = playbackSessionService.requireValidSession(
                    token,
                    PlaybackSessionService.RESOURCE_VIDEO_ITEM,
                    videoItemId
            );
            return session.userId();
        }
        return tokenService.requireSubtitleGrant(token, videoItemId).requesterUserId();
    }

    /**
     * 校验完整播放授权（仅接受 Redis 滑动播放会话或 PLAYBACK 用途令牌，拒绝 ASSET/PREVIEW/SUBTITLE 越权访问原片与转码流）。
     */
    public UUID resolvePlaybackRequester(String token, UUID videoItemId) {
        if (playbackSessionService != null && playbackSessionService.isPlaybackSessionToken(token)) {
            PlaybackSessionRecord session = playbackSessionService.requireValidSession(
                    token,
                    PlaybackSessionService.RESOURCE_VIDEO_ITEM,
                    videoItemId
            );
            return session.userId();
        }
        return tokenService.requirePlaybackGrant(token, videoItemId).requesterUserId();
    }

    private MediaDeliveryTarget withWebmFamilyMimeType(MediaVideoItem item, MediaDeliveryTarget target) {
        if (!isWebmFamilyCompatible(item)) {
            return target;
        }
        return switch (target) {
            case MediaDeliveryTarget.LocalResource local -> "video/webm".equalsIgnoreCase(local.mimeType())
                    ? local
                    : new MediaDeliveryTarget.LocalResource(
                            local.resource(), local.fileName(), local.sizeBytes(), "video/webm");
            case MediaDeliveryTarget.InternalAccel accel -> "video/webm".equalsIgnoreCase(accel.mimeType())
                    ? accel
                    : new MediaDeliveryTarget.InternalAccel(
                            accel.internalUri(), accel.fileName(), accel.sizeBytes(), "video/webm", accel.etag());
            case MediaDeliveryTarget.StreamRange stream -> "video/webm".equalsIgnoreCase(stream.mimeType())
                    ? stream
                    : new MediaDeliveryTarget.StreamRange(
                            stream.rangeOpener(), stream.fileName(), stream.sizeBytes(), "video/webm", stream.etag());
            case MediaDeliveryTarget.RedirectUrl redirect -> redirect;
        };
    }

    /// WebM 是 Matroska 子集：av1/vp9/vp8 + opus/vorbis 的 matroska 内容
    /// 浏览器可直播，但按 x-matroska MIME 会被 video 元素拒绝；
    /// 直播判定成立时统一改按 video/webm 提供（D-007）。
    private FileContentResource withWebmFamilyMimeType(MediaVideoItem item, FileContentResource content) {
        if (isWebmFamilyCompatible(item) && !"video/webm".equalsIgnoreCase(content.mimeType())) {
            return new FileContentResource(
                    content.resource(),
                    content.fileName(),
                    content.sizeBytes(),
                    "video/webm"
            );
        }
        return content;
    }

    private boolean isWebmFamilyCompatible(MediaVideoItem item) {
        String container = item.getContainerFormat() == null
                ? ""
                : item.getContainerFormat().trim().toLowerCase(Locale.ROOT);
        String video = item.getVideoCodec() == null
                ? ""
                : item.getVideoCodec().trim().toLowerCase(Locale.ROOT);
        String audio = item.getAudioCodec() == null
                ? ""
                : item.getAudioCodec().trim().toLowerCase(Locale.ROOT);
        boolean webmFamily = container.contains("webm") || container.contains("matroska");
        boolean webmVideo = video.equals("av1") || video.equals("vp9") || video.equals("vp8");
        boolean webmAudio = audio.isEmpty() || audio.equals("opus") || audio.equals("vorbis");
        return webmFamily && webmVideo && webmAudio;
    }

    /** 校验预览令牌并返回可读影片与请求者，用于抽帧与悬停动图入口（允许 PREVIEW/PLAYBACK 与播放会话，拒绝 ASSET 令牌）。 */
    @Transactional(readOnly = true)
    public TokenVideoAccess requirePreviewTokenVideoAccess(String token, UUID videoItemId) {
        UUID requesterUserId = resolveVideoTokenRequester(token, videoItemId);
        return new TokenVideoAccess(
                requireReadableVideo(requesterUserId, videoItemId),
                requesterUserId
        );
    }

    /** 校验完整播放令牌并返回可读影片与请求者，用于转码流入口（拒绝 ASSET/PREVIEW/SUBTITLE 令牌及无下载权的非媒体库共享视频）。 */
    @Transactional(readOnly = true)
    public TokenVideoAccess requireTokenVideoAccess(String token, UUID videoItemId) {
        UUID requesterUserId = resolvePlaybackRequester(token, videoItemId);
        MediaVideoItem item = requireReadableVideo(requesterUserId, videoItemId);
        // 与 resolvePlaybackDelivery / openPlaybackContent 保持同一安全边界：
        // 非媒体库共享视频不得绕过 CAN_DOWNLOAD 通过 /stream 以 -c:v copy 方式无损导出原片。
        if (item.getLibrarySourceId() == null && !requesterUserId.equals(item.getOwnerUserId())) {
            fileLifecycleGuard.requireDownloadableByUser(requesterUserId, item.getFileNodeId());
        }
        return new TokenVideoAccess(item, requesterUserId);
    }

    /**
     * 转码流令牌解析结果。
     *
     * @param item 可读影片
     * @param requesterUserId 实际请求者
     */
    public record TokenVideoAccess(MediaVideoItem item, UUID requesterUserId) {
    }

    /** 使用影片令牌读取与该影片关联的 MinIO 派生资源（允许 ASSET/PLAYBACK 令牌）。 */
    public FileContentStream openVideoAsset(String token, UUID videoItemId, UUID fileNodeId) {
        MediaPlaybackTokenService.MediaGrant grant = tokenService.requireAssetGrant(token, videoItemId);
        MediaVideoItem item = requireReadableVideo(grant.requesterUserId(), videoItemId);
        boolean linked = contentAssetRepository.findByOwnerUserIdAndFileNodeId(item.getOwnerUserId(), fileNodeId)
                .stream()
                .anyMatch(asset -> belongsToVideo(asset, item));
        if (!linked) {
            // 元数据编辑直写的 legacy posterFileId/backdropFileId 未登记
            // ContentAsset，但归属同一影片所有者，允许命中以免封面永久 403。
            linked = matchesVideoLegacyArtwork(item, fileNodeId);
        }
        if (!linked) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "媒体令牌不能访问其他影片的派生资源");
        }
        return fileContentAccessService.openAuthorizedMediaStream(
                fileNodeId, MediaContentPurpose.MEDIA_ASSET, item.getOwnerUserId());
    }

    /** 使用系列令牌读取与该系列关联的 MinIO 派生资源。 */
    public FileContentStream openSeriesAsset(String token, UUID seriesId, UUID fileNodeId) {
        MediaPlaybackTokenService.MediaGrant grant = tokenService.requireSeriesGrant(token, seriesId);
        MediaTvSeries series = requireReadableSeries(grant.requesterUserId(), seriesId);
        boolean linked = contentAssetRepository.findByOwnerUserIdAndFileNodeId(series.getOwnerUserId(), fileNodeId)
                .stream()
                .anyMatch(asset -> ResourceType.TV_SERIES.getValue().equals(asset.getResourceType())
                        && seriesId.equals(asset.getResourceId()));
        if (!linked) {
            // legacy 字段回退同影片：允许系列自身直写的海报/背景图。
            linked = matchesLegacyArtwork(series, fileNodeId);
        }
        if (!linked) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "媒体令牌不能访问其他系列的派生资源");
        }
        return fileContentAccessService.openAuthorizedMediaStream(
                fileNodeId, MediaContentPurpose.MEDIA_ASSET, series.getOwnerUserId());
    }

    /**
     * 判断文件节点是否命中影片条目关联的 legacy 海报/背景图直写字段。
     *
     * <p>条目本身不承载海报字段，按电影、系列的 legacy 字段逐一回退。</p>
     */
    private boolean matchesVideoLegacyArtwork(MediaVideoItem item, UUID fileNodeId) {
        if (item.getMovieId() != null
                && movieRepository.findById(item.getMovieId())
                        .map(movie -> matchesLegacyArtwork(movie, fileNodeId))
                        .orElse(false)) {
            return true;
        }
        return item.getSeriesId() != null
                && tvSeriesRepository.findById(item.getSeriesId())
                        .map(series -> matchesLegacyArtwork(series, fileNodeId))
                        .orElse(false);
    }

    /** 判断文件节点是否为电影自身 legacy 字段登记的海报或背景图。 */
    private boolean matchesLegacyArtwork(MediaMovie movie, UUID fileNodeId) {
        return fileNodeId.equals(movie.getPosterFileId()) || fileNodeId.equals(movie.getBackdropFileId());
    }

    /** 判断文件节点是否为系列自身 legacy 字段登记的海报或背景图。 */
    private boolean matchesLegacyArtwork(MediaTvSeries series, UUID fileNodeId) {
        return fileNodeId.equals(series.getPosterFileId()) || fileNodeId.equals(series.getBackdropFileId());
    }

    private boolean belongsToVideo(ContentAsset asset, MediaVideoItem item) {
        if (ResourceType.VIDEO_ITEM.getValue().equals(asset.getResourceType())) {
            return item.getId().equals(asset.getResourceId());
        }
        if (ResourceType.MOVIE.getValue().equals(asset.getResourceType())) {
            return item.getMovieId() != null && item.getMovieId().equals(asset.getResourceId());
        }
        if (ResourceType.TV_SERIES.getValue().equals(asset.getResourceType())) {
            return item.getSeriesId() != null && item.getSeriesId().equals(asset.getResourceId());
        }
        return false;
    }
}
