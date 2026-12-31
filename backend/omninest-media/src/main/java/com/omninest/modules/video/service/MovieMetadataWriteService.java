package com.omninest.modules.video.service;

import com.omninest.common.cache.ReadThroughCache;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.sync.SyncAction;
import com.omninest.common.sync.SyncScope;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.media.domain.AssetType;
import com.omninest.modules.media.domain.MetadataStatus;
import com.omninest.modules.media.domain.ResourceType;
import com.omninest.modules.media.service.MediaSyncEventService;
import com.omninest.modules.video.domain.MediaMovie;
import com.omninest.modules.video.domain.MediaTvEpisode;
import com.omninest.modules.video.domain.MediaTvSeries;
import com.omninest.modules.video.domain.MediaVideoItem;
import com.omninest.modules.video.domain.SeriesType;
import com.omninest.modules.video.dto.MovieDtos.MovieMetadataUpdateRequest;
import com.omninest.modules.video.dto.MovieDtos.UpdateSeriesMetadataRequest;
import com.omninest.modules.video.repository.MediaMovieRepository;
import com.omninest.modules.video.repository.MediaTvEpisodeRepository;
import com.omninest.modules.video.repository.MediaTvSeriesRepository;
import com.omninest.modules.video.repository.MediaVideoItemRepository;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;
import java.util.function.Supplier;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/** 影视人工元数据写入、权限校验与原始快照恢复。 */
@Service
public class MovieMetadataWriteService {

    private final MediaVideoItemRepository videoItemRepository;
    private final MediaTvSeriesRepository tvSeriesRepository;
    private final ContentAssetService contentAssetService;
    private final MediaMovieRepository movieRepository;
    private final MediaTvEpisodeRepository episodeRepository;
    private final ReadThroughCache readThroughCache;
    private final MediaSyncEventService syncEventService;
    private final MediaLibraryAccessService mediaLibraryAccessService;
    private final MediaContentAccessService mediaContentAccessService;
    private final PlatformTransactionManager transactionManager;

    MovieMetadataWriteService(
            MediaVideoItemRepository videoItemRepository,
            MediaTvSeriesRepository tvSeriesRepository,
            ContentAssetService contentAssetService,
            MediaMovieRepository movieRepository,
            MediaTvEpisodeRepository episodeRepository,
            ReadThroughCache readThroughCache,
            MediaSyncEventService syncEventService,
            MediaLibraryAccessService mediaLibraryAccessService,
            MediaContentAccessService mediaContentAccessService
    ) {
        this(
                videoItemRepository,
                tvSeriesRepository,
                contentAssetService,
                movieRepository,
                episodeRepository,
                readThroughCache,
                syncEventService,
                mediaLibraryAccessService,
                mediaContentAccessService,
                null
        );
    }

    @Autowired
    public MovieMetadataWriteService(
            MediaVideoItemRepository videoItemRepository,
            MediaTvSeriesRepository tvSeriesRepository,
            ContentAssetService contentAssetService,
            MediaMovieRepository movieRepository,
            MediaTvEpisodeRepository episodeRepository,
            ReadThroughCache readThroughCache,
            MediaSyncEventService syncEventService,
            MediaLibraryAccessService mediaLibraryAccessService,
            MediaContentAccessService mediaContentAccessService,
            PlatformTransactionManager transactionManager
    ) {
        this.videoItemRepository = videoItemRepository;
        this.tvSeriesRepository = tvSeriesRepository;
        this.contentAssetService = contentAssetService;
        this.movieRepository = movieRepository;
        this.episodeRepository = episodeRepository;
        this.readThroughCache = readThroughCache;
        this.syncEventService = syncEventService;
        this.mediaLibraryAccessService = mediaLibraryAccessService;
        this.mediaContentAccessService = mediaContentAccessService;
        this.transactionManager = transactionManager;
    }

    private <T> T executeInTransaction(Supplier<T> action) {
        if (transactionManager == null) {
            return action.get();
        }
        return new TransactionTemplate(transactionManager).execute(status -> action.get());
    }

    public MediaTvSeries updateSeriesMetadata(
            UUID ownerUserId,
            UUID seriesId,
            UpdateSeriesMetadataRequest request
    ) {
        // 库来源条目的跨所有者维护只放行媒体库管理员，不能退回可读校验。
        MediaTvSeries precheck = requireWritableSeries(ownerUserId, seriesId);
        UUID catalogOwnerId = precheck.getOwnerUserId();
        boolean restoreOriginal = Boolean.TRUE.equals(request.restoreOriginal());
        if (!restoreOriginal) {
            String preTitle = request.title() == null ? "" : request.title().trim();
            if (preTitle.isEmpty()) {
                throw new BusinessException(ErrorCode.PARAM_ERROR, "剧集标题不能为空");
            }
            if (request.rating() != null
                    && (!Double.isFinite(request.rating()) || request.rating() < 0 || request.rating() > 10)) {
                throw new BusinessException(ErrorCode.PARAM_ERROR, "评分须为 0 到 10 之间的数字");
            }
        }
        UUID stagedPosterId = null;
        if (!restoreOriginal && !Boolean.TRUE.equals(request.clearPoster()) && request.posterFileId() != null) {
            // 远端图片派生拷贝必须在数据库事务外完成，避免持连接等待对象存储 I/O。
            stagedPosterId = contentAssetService.materializeDerivedImageFromUserFile(
                    catalogOwnerId,
                    ownerUserId,
                    precheck.getId(),
                    ResourceType.TV_SERIES.getValue(),
                    AssetType.POSTER.getValue(),
                    request.posterFileId());
        }
        final UUID derivedPosterId = stagedPosterId;
        try {
            return executeInTransaction(() -> {
                MediaTvSeries series = requireWritableSeries(ownerUserId, seriesId);
                if (restoreOriginal) {
                    restoreSeriesOriginal(catalogOwnerId, series);
                    series.setUpdatedAt(Instant.now());
                    tvSeriesRepository.save(series);
                } else {
                    String title = request.title() == null ? "" : request.title().trim();
                    if (title.isEmpty()) {
                        throw new BusinessException(ErrorCode.PARAM_ERROR, "剧集标题不能为空");
                    }
                    captureSeriesOriginal(catalogOwnerId, series);
                    series.setTitle(title);
                    if (request.overview() != null) {
                        series.setOverview(request.overview());
                    }
                    if (request.seriesType() != null && !request.seriesType().isBlank()) {
                        String normalizedType = request.seriesType().trim().toUpperCase(Locale.ROOT);
                        if (!SeriesType.TV.getValue().equals(normalizedType)
                                && !SeriesType.ANIME.getValue().equals(normalizedType)) {
                            throw new BusinessException(ErrorCode.PARAM_ERROR, "不支持的剧集类型");
                        }
                        series.setSeriesType(normalizedType);
                    }
                    if (request.firstAirDate() != null) {
                        series.setFirstAirDate(request.firstAirDate());
                    }
                    if (request.rating() != null) {
                        if (!Double.isFinite(request.rating()) || request.rating() < 0 || request.rating() > 10) {
                            throw new BusinessException(ErrorCode.PARAM_ERROR, "评分须为 0 到 10 之间的数字");
                        }
                        series.setRating(request.rating());
                    }
                    if (request.genres() != null) {
                        series.setGenres(request.genres().stream()
                                .filter(name -> name != null && !name.isBlank())
                                .map(name -> Map.<String, Object>of("name", name.trim()))
                                .toList());
                    }
                    if (request.cast() != null) {
                        series.setCastMembers(request.cast().stream()
                                .filter(name -> name != null && !name.isBlank())
                                .map(name -> Map.<String, Object>of("name", name.trim()))
                                .toList());
                    }
                    // 手填运行时没有实体列，与客户端读取的 manualPosterUrl 一样落在 provider_metadata。
                    Map<String, Object> metadata = new LinkedHashMap<>(
                            series.getMetadata() == null ? Map.of() : series.getMetadata());
                    metadata.put("manualEdited", true);
                    metadata.put("manualEditedAt", Instant.now().toString());
                    if (request.runtime() != null) {
                        String runtime = request.runtime().trim();
                        if (runtime.isEmpty()) {
                            metadata.remove("manualRuntime");
                        } else {
                            metadata.put("manualRuntime", runtime);
                        }
                    }
                    if (Boolean.TRUE.equals(request.clearPoster())) {
                        contentAssetService.clearPrimaryAsset(
                                catalogOwnerId,
                                series.getId(),
                                ResourceType.TV_SERIES.getValue(),
                                AssetType.POSTER.getValue());
                        series.setPosterFileId(null);
                        metadata.remove("manualPosterUrl");
                    } else if (derivedPosterId != null) {
                        series.setPosterFileId(contentAssetService.setPrimaryFileAsset(
                                catalogOwnerId,
                                series.getId(),
                                ResourceType.TV_SERIES.getValue(),
                                AssetType.POSTER.getValue(),
                                derivedPosterId));
                        metadata.remove("manualPosterUrl");
                    } else if (request.posterUrl() != null) {
                        String posterUrl = MovieMetadataService.validatePosterUrl(request.posterUrl());
                        if (posterUrl == null) {
                            contentAssetService.clearPrimaryAsset(
                                    catalogOwnerId,
                                    series.getId(),
                                    ResourceType.TV_SERIES.getValue(),
                                    AssetType.POSTER.getValue());
                            series.setPosterFileId(null);
                            metadata.remove("manualPosterUrl");
                        } else {
                            series.setPosterFileId(contentAssetService.setPrimaryRemoteAsset(
                                    catalogOwnerId,
                                    series.getId(),
                                    ResourceType.TV_SERIES.getValue(),
                                    AssetType.POSTER.getValue(),
                                    posterUrl));
                            metadata.put("manualPosterUrl", posterUrl);
                        }
                    }
                    series.setMetadata(metadata);
                    series.setUpdatedAt(Instant.now());
                    tvSeriesRepository.save(series);
                }
                syncEventService.record(
                        series.getOwnerUserId(),
                        SyncScope.VIDEO,
                        "VIDEO_SERIES",
                        seriesId.toString(),
                        SyncAction.UPDATED,
                        series.getVersion(),
                        Map.of("manualEdited", true)
                );
                VideoDashboardCacheInvalidator.invalidateAfterCommit(readThroughCache, catalogOwnerId);
                return series;
            });
        } catch (RuntimeException exception) {
            contentAssetService.deleteDerivedAssetQuietly(catalogOwnerId, derivedPosterId);
            throw exception;
        }
    }

    public MediaVideoItem updateMetadata(
            UUID ownerUserId,
            UUID videoItemId,
            MovieMetadataUpdateRequest request
    ) {
        MediaVideoItem precheck = requireWritableVideo(ownerUserId, videoItemId);
        UUID catalogOwnerId = precheck.getOwnerUserId();
        boolean restoreOriginal = Boolean.TRUE.equals(request.restoreOriginal());
        if (!restoreOriginal && (request.title() == null || request.title().isBlank())) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "标题不能为空");
        }
        String newStatus = normalizeMetadataStatus(request.metadataStatus());
        boolean clearPoster = Boolean.TRUE.equals(request.clearPoster());
        UUID pendingMovieId = precheck.getMovieId() == null && precheck.getEpisodeId() == null
                ? UUID.randomUUID()
                : null;
        UUID targetResourceId = precheck.getEpisodeId() != null
                ? precheck.getId()
                : (precheck.getMovieId() != null ? precheck.getMovieId() : pendingMovieId);
        String targetResourceType = precheck.getEpisodeId() != null
                ? ResourceType.VIDEO_ITEM.getValue()
                : ResourceType.MOVIE.getValue();

        UUID stagedPosterId = null;
        UUID stagedBackdropId = null;
        try {
            if (!restoreOriginal && !clearPoster && request.posterFileId() != null) {
                stagedPosterId = contentAssetService.materializeDerivedImageFromUserFile(
                        catalogOwnerId,
                        ownerUserId,
                        targetResourceId,
                        targetResourceType,
                        AssetType.POSTER.getValue(),
                        request.posterFileId());
            }
            if (!restoreOriginal && precheck.getEpisodeId() == null && request.backdropFileId() != null) {
                stagedBackdropId = contentAssetService.materializeDerivedImageFromUserFile(
                        catalogOwnerId,
                        ownerUserId,
                        targetResourceId,
                        ResourceType.MOVIE.getValue(),
                        AssetType.BACKDROP.getValue(),
                        request.backdropFileId());
            }
            final UUID derivedPosterId = stagedPosterId;
            final UUID derivedBackdropId = stagedBackdropId;
            return executeInTransaction(() -> executeVideoMetadataUpdate(
                    ownerUserId,
                    videoItemId,
                    request,
                    restoreOriginal,
                    newStatus,
                    clearPoster,
                    pendingMovieId,
                    derivedPosterId,
                    derivedBackdropId));
        } catch (RuntimeException exception) {
            contentAssetService.deleteDerivedAssetQuietly(catalogOwnerId, stagedPosterId);
            contentAssetService.deleteDerivedAssetQuietly(catalogOwnerId, stagedBackdropId);
            throw exception;
        }
    }

    private MediaVideoItem executeVideoMetadataUpdate(
            UUID ownerUserId,
            UUID videoItemId,
            MovieMetadataUpdateRequest request,
            boolean restoreOriginal,
            String newStatus,
            boolean clearPoster,
            UUID pendingMovieId,
            UUID derivedPosterId,
            UUID derivedBackdropId
    ) {
        MediaVideoItem item = requireWritableVideo(ownerUserId, videoItemId);
        UUID catalogOwnerId = item.getOwnerUserId();
        if (item.getMovieId() == null && item.getEpisodeId() == null) {
            if (restoreOriginal) {
                throw new BusinessException(ErrorCode.PARAM_ERROR, "没有可恢复的原始影片元数据");
            }
            MediaMovie created = new MediaMovie();
            created.setId(pendingMovieId != null ? pendingMovieId : UUID.randomUUID());
            created.setOwnerUserId(item.getOwnerUserId());
            created.setLibrarySourceId(item.getLibrarySourceId());
            created.setTitle(request.title().trim());
            created.setMetadataStatus(newStatus);
            created = movieRepository.save(created);
            item.setMovieId(created.getId());
        }
        if (item.getMovieId() != null) {
            MediaMovie movie = movieRepository.findById(item.getMovieId()).orElse(null);
            if (movie != null) {
                if (restoreOriginal) {
                    MovieMetadataService.RestoredPoster restored = MovieMetadataService.restoreOriginal(movie);
                    if (!restored.restored()) {
                        throw new BusinessException(ErrorCode.PARAM_ERROR, "没有可恢复的原始影片元数据");
                    }
                    if (restored.externalUrl() != null && !restored.externalUrl().isBlank()) {
                        movie.setPosterFileId(contentAssetService.setPrimaryRemoteAsset(
                                catalogOwnerId,
                                movie.getId(),
                                ResourceType.MOVIE.getValue(),
                                AssetType.POSTER.getValue(),
                                restored.fileNodeId(),
                                restored.externalUrl()));
                    } else if (restored.fileNodeId() != null) {
                        movie.setPosterFileId(contentAssetService.restorePrimaryFileAsset(
                                catalogOwnerId,
                                movie.getId(),
                                ResourceType.MOVIE.getValue(),
                                AssetType.POSTER.getValue(),
                                restored.fileNodeId()));
                    } else {
                        contentAssetService.clearPrimaryAsset(
                                catalogOwnerId,
                                movie.getId(),
                                ResourceType.MOVIE.getValue(),
                                AssetType.POSTER.getValue());
                        movie.setPosterFileId(null);
                    }
                    newStatus = movie.getMetadataStatus();
                } else {
                    if (!MovieMetadataService.hasOriginal(movie)) {
                        String posterExternalUrl = contentAssetService.primaryExternalUrl(
                                catalogOwnerId,
                                movie.getId(),
                                ResourceType.MOVIE.getValue(),
                                AssetType.POSTER.getValue());
                        UUID posterFileNodeId = contentAssetService.primaryFileNodeId(
                                catalogOwnerId,
                                movie.getId(),
                                ResourceType.MOVIE.getValue(),
                                AssetType.POSTER.getValue());
                        MovieMetadataService.captureOriginal(movie, posterExternalUrl, posterFileNodeId);
                    }
                    movie.setTitle(request.title().trim());
                    movie.setOriginalTitle(blankToNull(request.originalTitle()));
                    movie.setReleaseDate(request.releaseDate());
                    movie.setOverview(blankToNull(request.overview()));
                    if (clearPoster) {
                        contentAssetService.clearPrimaryAsset(
                                catalogOwnerId,
                                movie.getId(),
                                ResourceType.MOVIE.getValue(),
                                AssetType.POSTER.getValue());
                        movie.setPosterFileId(null);
                    } else if (derivedPosterId != null) {
                        movie.setPosterFileId(contentAssetService.setPrimaryFileAsset(
                                catalogOwnerId,
                                movie.getId(),
                                ResourceType.MOVIE.getValue(),
                                AssetType.POSTER.getValue(),
                                derivedPosterId));
                    } else if (request.posterUrl() != null) {
                        String posterUrl = MovieMetadataService.validatePosterUrl(request.posterUrl());
                        if (posterUrl != null) {
                            movie.setPosterFileId(contentAssetService.setPrimaryRemoteAsset(
                                    catalogOwnerId,
                                    movie.getId(),
                                    ResourceType.MOVIE.getValue(),
                                    AssetType.POSTER.getValue(),
                                    posterUrl));
                        } else {
                            contentAssetService.clearPrimaryAsset(
                                    catalogOwnerId,
                                    movie.getId(),
                                    ResourceType.MOVIE.getValue(),
                                    AssetType.POSTER.getValue());
                            movie.setPosterFileId(null);
                        }
                    }
                    if (derivedBackdropId != null) {
                        movie.setBackdropFileId(contentAssetService.setPrimaryFileAsset(
                                catalogOwnerId,
                                movie.getId(),
                                ResourceType.MOVIE.getValue(),
                                AssetType.BACKDROP.getValue(),
                                derivedBackdropId));
                    }
                    if (request.runtimeSeconds() != null && request.runtimeSeconds() > 0) {
                        movie.setRuntimeSeconds(request.runtimeSeconds());
                    } else if (Boolean.TRUE.equals(request.clearRuntime())) {
                        movie.setRuntimeSeconds(null);
                    }
                    movie.setMetadataStatus(newStatus);
                    MovieMetadataService.applySupplemental(movie, request);
                    if (clearPoster || request.posterFileId() != null) {
                        Map<String, Object> metadata = new LinkedHashMap<>(
                                movie.getMetadata() == null ? Map.of() : movie.getMetadata());
                        metadata.remove("manualPosterUrl");
                        movie.setMetadata(metadata);
                    }
                }
                movieRepository.save(movie);
            }
        } else if (item.getEpisodeId() != null) {
            if (restoreOriginal) {
                throw new BusinessException(ErrorCode.PARAM_ERROR, "剧集元数据没有原始快照");
            }
            MediaTvEpisode episode = episodeRepository.findById(item.getEpisodeId()).orElse(null);
            if (episode != null) {
                episode.setTitle(request.title().trim());
                episode.setOriginalTitle(blankToNull(request.originalTitle()));
                episode.setOverview(blankToNull(request.overview()));
                if (request.releaseDate() != null) {
                    episode.setAirDate(request.releaseDate());
                }
                if (request.rating() != null) {
                    if (!Double.isFinite(request.rating()) || request.rating() < 0 || request.rating() > 10) {
                        throw new BusinessException(ErrorCode.PARAM_ERROR, "评分须为 0 到 10 之间的数字");
                    }
                    episode.setRating(request.rating());
                }
                if (request.runtimeSeconds() != null && request.runtimeSeconds() > 0) {
                    episode.setRuntimeSeconds(request.runtimeSeconds());
                } else if (Boolean.TRUE.equals(request.clearRuntime())) {
                    episode.setRuntimeSeconds(null);
                }
                episode.setMetadataStatus(newStatus);
                Map<String, Object> metadata = episode.getMetadata() == null
                        ? new LinkedHashMap<>()
                        : new LinkedHashMap<>(episode.getMetadata());
                metadata.put("manualEdited", true);
                metadata.put("manualEditedAt", Instant.now().toString());
                if (request.genres() != null) {
                    metadata.put("manualGenres", request.genres().stream()
                            .filter(Objects::nonNull)
                            .map(String::trim)
                            .filter(value -> !value.isEmpty())
                            .distinct()
                            .toList());
                }
                if (request.cast() != null) {
                    metadata.put("manualCast", request.cast().stream()
                            .filter(Objects::nonNull)
                            .map(String::trim)
                            .filter(value -> !value.isEmpty())
                            .distinct()
                            .toList());
                }
                if (clearPoster) {
                    contentAssetService.clearPrimaryAsset(
                            catalogOwnerId,
                            item.getId(),
                            ResourceType.VIDEO_ITEM.getValue(),
                            AssetType.POSTER.getValue());
                    episode.setStillFileId(null);
                    metadata.remove("manualPosterUrl");
                } else if (derivedPosterId != null) {
                    episode.setStillFileId(contentAssetService.setPrimaryFileAsset(
                            catalogOwnerId,
                            item.getId(),
                            ResourceType.VIDEO_ITEM.getValue(),
                            AssetType.POSTER.getValue(),
                            derivedPosterId));
                    metadata.remove("manualPosterUrl");
                } else if (request.posterUrl() != null) {
                    String posterUrl = MovieMetadataService.validatePosterUrl(request.posterUrl());
                    if (posterUrl != null) {
                        episode.setStillFileId(contentAssetService.setPrimaryRemoteAsset(
                                catalogOwnerId,
                                item.getId(),
                                ResourceType.VIDEO_ITEM.getValue(),
                                AssetType.POSTER.getValue(),
                                posterUrl));
                        metadata.put("manualPosterUrl", posterUrl);
                    } else {
                        contentAssetService.clearPrimaryAsset(
                                catalogOwnerId,
                                item.getId(),
                                ResourceType.VIDEO_ITEM.getValue(),
                                AssetType.POSTER.getValue());
                        episode.setStillFileId(null);
                        metadata.remove("manualPosterUrl");
                    }
                }
                episode.setMetadata(metadata);
                episodeRepository.save(episode);
            }
        }
        item.setMetadataStatus(newStatus);
        videoItemRepository.save(item);
        recordVideoEvent(item.getOwnerUserId(), item, SyncAction.UPDATED);
        invalidateDashboardCache(item.getOwnerUserId());
        if (!item.getOwnerUserId().equals(ownerUserId)) {
            invalidateDashboardCache(ownerUserId);
        }
        return item;
    }

    @Transactional(readOnly = true)
    public MediaTvSeries requireReadableSeries(UUID operatorUserId, UUID seriesId) {
        MediaTvSeries series = tvSeriesRepository.findById(seriesId)
                .orElseThrow(() -> new BusinessException(ErrorCode.MEDIA_NOT_FOUND, "剧集不存在"));
        requireReadableSeriesOrNotFound(operatorUserId, series);
        return series;
    }

    @Transactional(readOnly = true)
    public UUID resolvePrimarySeriesFileNodeId(UUID operatorUserId, UUID seriesId, boolean requireWritable) {
        if (requireWritable) {
            requireWritableSeries(operatorUserId, seriesId);
        } else {
            requireReadableSeries(operatorUserId, seriesId);
        }
        var scope = mediaLibraryAccessService.visibilityScope(operatorUserId);
        List<MediaVideoItem> items = videoItemRepository.findReadableBySeriesId(
                operatorUserId,
                scope.sharedSpaceReadable(),
                SpaceType.SHARED,
                scope.librarySourceIds(),
                seriesId
        );
        return items.stream()
                .map(MediaVideoItem::getFileNodeId)
                .filter(Objects::nonNull)
                .findFirst()
                .orElseThrow(() -> new BusinessException(ErrorCode.MEDIA_NOT_FOUND, "该剧集下没有可用的分集文件"));
    }

    @Transactional(readOnly = true)
    public List<UUID> resolveWritableSeriesVideoItemIds(UUID operatorUserId, UUID seriesId) {
        requireWritableSeries(operatorUserId, seriesId);
        var scope = mediaLibraryAccessService.visibilityScope(operatorUserId);
        List<MediaVideoItem> items = videoItemRepository.findReadableBySeriesId(
                operatorUserId,
                scope.sharedSpaceReadable(),
                SpaceType.SHARED,
                scope.librarySourceIds(),
                seriesId
        );
        if (items.isEmpty()) {
            throw new BusinessException(ErrorCode.MEDIA_NOT_FOUND, "该剧集下没有可探测的分集");
        }
        return items.stream().map(MediaVideoItem::getId).toList();
    }

    private MediaTvSeries requireWritableSeries(UUID operatorUserId, UUID seriesId) {
        MediaTvSeries series = tvSeriesRepository.findById(seriesId)
                .orElseThrow(() -> new BusinessException(ErrorCode.MEDIA_NOT_FOUND, "媒体资源不存在"));
        if (series.getOwnerUserId().equals(operatorUserId)) {
            return series;
        }
        requireReadableSeriesOrNotFound(operatorUserId, series);
        if (series.getLibrarySourceId() != null) {
            try {
                mediaLibraryAccessService.requireManage(operatorUserId, series.getLibrarySourceId());
                return series;
            } catch (BusinessException exception) {
                throw new BusinessException(ErrorCode.FORBIDDEN, "无权修改该媒体资源元数据");
            }
        }
        throw new BusinessException(ErrorCode.FORBIDDEN, "无权修改该媒体资源元数据");
    }

    private void requireReadableSeriesOrNotFound(UUID viewerUserId, MediaTvSeries series) {
        var scope = mediaLibraryAccessService.visibilityScope(viewerUserId);
        boolean readable = tvSeriesRepository.findActiveReadableById(
                series.getId(),
                viewerUserId,
                scope.sharedSpaceReadable(),
                SpaceType.SHARED,
                scope.librarySourceIds()
        ).isPresent();
        if (!readable) {
            throw new BusinessException(ErrorCode.MEDIA_NOT_FOUND, "媒体资源不存在");
        }
    }

    private MediaVideoItem requireWritableVideo(UUID operatorUserId, UUID videoItemId) {
        MediaVideoItem item = videoItemRepository.findById(videoItemId)
                .orElseThrow(() -> new BusinessException(ErrorCode.MEDIA_NOT_FOUND, "媒体资源不存在"));
        if (item.getOwnerUserId().equals(operatorUserId)) {
            return item;
        }
        if (mediaContentAccessService.findReadableVideo(operatorUserId, videoItemId).isEmpty()) {
            throw new BusinessException(ErrorCode.MEDIA_NOT_FOUND, "媒体资源不存在");
        }
        if (item.getLibrarySourceId() != null) {
            try {
                mediaLibraryAccessService.requireManage(operatorUserId, item.getLibrarySourceId());
                return item;
            } catch (BusinessException exception) {
                throw new BusinessException(ErrorCode.FORBIDDEN, "无权修改该媒体资源元数据");
            }
        }
        throw new BusinessException(ErrorCode.FORBIDDEN, "无权修改该媒体资源元数据");
    }

    private void invalidateDashboardCache(UUID ownerUserId) {
        VideoDashboardCacheInvalidator.invalidateAfterCommit(readThroughCache, ownerUserId);
    }

    private void recordVideoEvent(UUID ownerUserId, MediaVideoItem item, SyncAction action) {
        syncEventService.record(
                ownerUserId,
                SyncScope.VIDEO,
                "VIDEO_ITEM",
                item.getId().toString(),
                action,
                item.getVersion(),
                Map.of()
        );
    }

    private String blankToNull(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        return value.trim();
    }

    private String normalizeMetadataStatus(String value) {
        if (value == null || value.isBlank()) {
            return "MANUAL";
        }
        String normalized = value.trim().toUpperCase(Locale.ROOT);
        return switch (normalized) {
            case "PENDING", "MATCHED", "MANUAL", "FAILED" -> normalized;
            default -> MetadataStatus.MANUAL.getValue();
        };
    }

    private void captureSeriesOriginal(UUID ownerUserId, MediaTvSeries series) {
        Map<String, Object> metadata = new LinkedHashMap<>(
                series.getMetadata() == null ? Map.of() : series.getMetadata());
        if (metadata.containsKey("manualMetadataOriginal")) {
            return;
        }
        Map<String, Object> original = new LinkedHashMap<>();
        original.put("title", series.getTitle());
        original.put("overview", series.getOverview());
        original.put("seriesType", series.getSeriesType());
        original.put("firstAirDate", series.getFirstAirDate() == null ? null : series.getFirstAirDate().toString());
        original.put("rating", series.getRating());
        original.put("genres", series.getGenres() == null ? List.of() : new ArrayList<>(series.getGenres()));
        original.put("castMembers", series.getCastMembers() == null ? List.of() : new ArrayList<>(series.getCastMembers()));
        UUID posterFileNodeId = contentAssetService.primaryFileNodeId(
                ownerUserId,
                series.getId(),
                ResourceType.TV_SERIES.getValue(),
                AssetType.POSTER.getValue());
        UUID effectivePosterId = posterFileNodeId != null ? posterFileNodeId : series.getPosterFileId();
        original.put("posterFileId", effectivePosterId == null ? null : effectivePosterId.toString());
        original.put("posterExternalUrl", contentAssetService.primaryExternalUrl(
                ownerUserId,
                series.getId(),
                ResourceType.TV_SERIES.getValue(),
                AssetType.POSTER.getValue()));
        original.put("metadata", new LinkedHashMap<>(metadata));
        metadata.put("manualMetadataOriginal", original);
        series.setMetadata(metadata);
    }

    @SuppressWarnings("unchecked")
    private void restoreSeriesOriginal(UUID catalogOwnerId, MediaTvSeries series) {
        Map<String, Object> metadata = series.getMetadata() == null ? Map.of() : series.getMetadata();
        Object rawOriginal = metadata.get("manualMetadataOriginal");
        if (!(rawOriginal instanceof Map<?, ?> originalMap) || originalMap.isEmpty()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "没有可恢复的原始剧集元数据");
        }
        Object title = originalMap.get("title");
        if (title != null) {
            series.setTitle(title.toString());
        }
        series.setOverview(originalMap.get("overview") == null ? null : originalMap.get("overview").toString());
        if (originalMap.get("seriesType") != null) {
            series.setSeriesType(originalMap.get("seriesType").toString());
        }
        Object firstAirDate = originalMap.get("firstAirDate");
        series.setFirstAirDate(firstAirDate == null || firstAirDate.toString().isBlank()
                ? null
                : LocalDate.parse(firstAirDate.toString()));
        Object rating = originalMap.get("rating");
        series.setRating(rating instanceof Number number ? number.doubleValue() : null);
        if (originalMap.get("genres") instanceof List<?> genresList) {
            series.setGenres((List<Map<String, Object>>) (List<?>) new ArrayList<>(genresList));
        }
        if (originalMap.get("castMembers") instanceof List<?> castList) {
            series.setCastMembers((List<Map<String, Object>>) (List<?>) new ArrayList<>(castList));
        }
        String posterExternalUrl = originalMap.get("posterExternalUrl") == null
                ? null
                : originalMap.get("posterExternalUrl").toString();
        String posterFileIdText = originalMap.get("posterFileId") == null
                ? null
                : originalMap.get("posterFileId").toString();
        UUID posterFileId = posterFileIdText == null || posterFileIdText.isBlank()
                ? null
                : UUID.fromString(posterFileIdText);
        if (posterExternalUrl != null && !posterExternalUrl.isBlank()) {
            series.setPosterFileId(contentAssetService.setPrimaryRemoteAsset(
                    catalogOwnerId,
                    series.getId(),
                    ResourceType.TV_SERIES.getValue(),
                    AssetType.POSTER.getValue(),
                    posterFileId,
                    posterExternalUrl));
        } else if (posterFileId != null) {
            series.setPosterFileId(contentAssetService.restorePrimaryFileAsset(
                    catalogOwnerId,
                    series.getId(),
                    ResourceType.TV_SERIES.getValue(),
                    AssetType.POSTER.getValue(),
                    posterFileId));
        } else {
            contentAssetService.clearPrimaryAsset(
                    catalogOwnerId,
                    series.getId(),
                    ResourceType.TV_SERIES.getValue(),
                    AssetType.POSTER.getValue());
            series.setPosterFileId(null);
        }
        Map<String, Object> restoredMetadata = new LinkedHashMap<>();
        if (originalMap.get("metadata") instanceof Map<?, ?> inner) {
            inner.forEach((k, v) -> {
                if (k instanceof String key) {
                    restoredMetadata.put(key, v);
                }
            });
        }
        series.setMetadata(restoredMetadata);
    }
}
