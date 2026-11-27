package com.omninest.modules.video.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.modules.file.domain.MediaContentPurpose;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.file.dto.FileContentResource;
import com.omninest.modules.file.dto.FileContentStream;
import com.omninest.modules.file.service.FileContentAccessService;
import com.omninest.modules.file.service.FileLifecycleGuard;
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
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * 将媒体业务授权和 File Provider 安全读取连接为受控内容边界。
 *
 * @author OmniNest
 */
@Service
@RequiredArgsConstructor
public class MediaContentAccessService {

    private final MediaVideoItemRepository videoItemRepository;
    private final MediaTvSeriesRepository tvSeriesRepository;
    private final MediaMovieRepository movieRepository;
    private final MediaLibraryAccessService libraryAccessService;
    private final FileContentAccessService fileContentAccessService;
    private final FileLifecycleGuard fileLifecycleGuard;
    private final MediaPlaybackTokenService tokenService;
    private final ContentAssetRepository contentAssetRepository;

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
     * 使用短期媒体令牌打开已授权播放会话的媒体内容（本地影片走 Range 资源）。
     *
     * <p>不开事务：取流会向对象存储发起 GET，只读事务会把连接占用到首字节返回；
     * 令牌校验与业务定位是各自独立的只读查询，PostgreSQL 的 READ COMMITTED 本来也是语句级快照。</p>
     */
    public FileContentResource openPlaybackContent(String token, UUID videoItemId) {
        MediaPlaybackTokenService.MediaGrant grant = tokenService.requirePlaybackGrant(token, videoItemId);
        MediaVideoItem item = requireReadableVideo(grant.requesterUserId(), videoItemId);
        // 网盘来源（非本地媒体库）的跨用户原片访问必须走 FileDownloadService 校验 CAN_DOWNLOAD，
        // 禁止借公开媒体内容端点直接按 catalogOwner 身份拉取他人共享视频原字节。
        if (item.getLibrarySourceId() == null && !grant.requesterUserId().equals(item.getOwnerUserId())) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "非本地媒体库共享视频不允许通过此端点直出原片");
        }
        FileContentResource content = fileContentAccessService.openAuthorizedMediaResource(
                item.getFileNodeId(),
                MediaContentPurpose.MEDIA_PLAYBACK,
                item.getOwnerUserId()
        );
        return withWebmFamilyMimeType(item, content);
    }

    /// WebM 是 Matroska 子集：av1/vp9/vp8 + opus/vorbis 的 matroska 内容
    /// 浏览器可直播，但按 x-matroska MIME 会被 video 元素拒绝；
    /// 直播判定成立时统一改按 video/webm 提供（D-007）。
    private FileContentResource withWebmFamilyMimeType(MediaVideoItem item, FileContentResource content) {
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
        if (webmFamily && webmVideo && webmAudio && !"video/webm".equalsIgnoreCase(content.mimeType())) {
            return new FileContentResource(
                    content.resource(),
                    content.fileName(),
                    content.sizeBytes(),
                    "video/webm"
            );
        }
        return content;
    }

    /** 校验短期令牌并返回可读影片与请求者，用于按观看者替换旧转码流。 */
    @Transactional(readOnly = true)
    public TokenVideoAccess requireTokenVideoAccess(String token, UUID videoItemId) {
        MediaPlaybackTokenService.MediaGrant grant = tokenService.requireGrant(token, videoItemId);
        return new TokenVideoAccess(
                requireReadableVideo(grant.requesterUserId(), videoItemId),
                grant.requesterUserId()
        );
    }

    /**
     * 转码流令牌解析结果。
     *
     * @param item 可读影片
     * @param requesterUserId 实际请求者
     */
    public record TokenVideoAccess(MediaVideoItem item, UUID requesterUserId) {
    }

    /** 使用影片令牌读取与该影片关联的 MinIO 派生资源。 */
    public FileContentStream openVideoAsset(String token, UUID videoItemId, UUID fileNodeId) {
        MediaPlaybackTokenService.MediaGrant grant = tokenService.requireGrant(token, videoItemId);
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
