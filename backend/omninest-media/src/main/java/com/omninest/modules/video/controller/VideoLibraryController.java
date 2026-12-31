package com.omninest.modules.video.controller;

import com.omninest.common.api.ApiResponse;
import com.omninest.common.api.PageResponse;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.ratelimit.RateLimitService;
import com.omninest.common.security.CurrentUserContext;
import com.omninest.common.security.Permissions;
import com.omninest.modules.file.dto.FilePurgeTaskDto;
import com.omninest.modules.video.dto.MovieDtos.MovieContentAssetDto;
import com.omninest.modules.video.dto.MovieDtos.MovieDashboardDto;
import com.omninest.modules.video.dto.MovieDtos.MovieCollectionDto;
import com.omninest.modules.video.dto.MovieDtos.MovieCollectionItemRequest;
import com.omninest.modules.video.dto.MovieDtos.MovieCollectionRequest;
import com.omninest.modules.video.dto.MovieDtos.MovieContinueWatchingDto;
import com.omninest.modules.video.dto.MovieDtos.MovieFavoriteStateDto;
import com.omninest.modules.video.dto.MovieDtos.MovieWatchlistStateDto;
import com.omninest.modules.video.dto.MovieDtos.MovieLibraryItemDto;
import com.omninest.modules.video.dto.MovieDtos.MovieMetadataUpdateRequest;
import com.omninest.modules.video.dto.MovieDtos.MovieFilesDto;
import com.omninest.modules.video.dto.MovieDtos.MovieScanRequest;
import com.omninest.modules.video.dto.MovieDtos.MovieSeasonDetailDto;
import com.omninest.modules.video.dto.MovieDtos.MovieSeriesDto;
import com.omninest.modules.video.dto.MovieDtos.MovieSeriesWatchedStateDto;
import com.omninest.modules.video.dto.MovieDtos.UpdateSeriesMetadataRequest;
import com.omninest.modules.video.dto.MovieDtos.MovieSeriesDetailDto;
import com.omninest.modules.video.dto.MovieDtos.MovieTaskDto;
import com.omninest.modules.video.dto.MovieDtos.MovieVideoItemDto;
import com.omninest.modules.video.dto.MovieDtos.MovieWatchHistoryDto;
import com.omninest.modules.video.dto.MovieDtos.NfoExportDto;
import com.omninest.modules.video.dto.MovieDtos.PlaybackPlanDto;
import com.omninest.modules.video.dto.MovieDtos.PlaybackProgressRequest;
import com.omninest.modules.video.dto.MovieDtos.ScrapeCandidateDto;
import com.omninest.modules.video.dto.MovieDtos.ScrapeRequest;
import com.omninest.modules.video.dto.MovieDtos.SeriesScrapeRequest;
import com.omninest.modules.video.dto.MovieDtos.ScrapeTaskDto;
import com.omninest.modules.video.dto.MovieDtos.SubtitleTrackDto;
import com.omninest.modules.video.dto.MovieDtos.SubtitleUpdateRequest;
import com.omninest.modules.video.dto.MovieDtos.SubtitleUploadRequest;
import com.omninest.modules.video.dto.MovieDtos.VideoPosterUploadDto;
import com.omninest.modules.video.dto.MovieDtos.VideoPreviewFramesDto;
import com.omninest.modules.video.service.ExternalMediaPromotionService;
import com.omninest.modules.video.service.MediaPlaybackTokenService;
import com.omninest.modules.video.service.MetadataProvider;
import com.omninest.modules.video.service.MovieEngagementService;
import com.omninest.modules.video.service.MovieLibraryService;
import com.omninest.modules.video.service.MovieNfoService;
import com.omninest.modules.video.service.MoviePlaybackService;
import com.omninest.modules.video.service.MovieScrapeService;
import com.omninest.modules.video.service.MovieTaskService;
import com.omninest.modules.video.service.MovieVideoFileService;
import com.omninest.modules.video.service.SubtitleManagementService;
import com.omninest.modules.video.service.VideoProbeService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.validation.Valid;
import java.io.IOException;
import java.time.Duration;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.http.CacheControl;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.GrantedAuthority;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

@Tag(name = "视频库", description = "视频资源的管理与元数据操作")
@RestController
@RequiredArgsConstructor
public class VideoLibraryController {
    /** 单次同步剧集探测上限，防止长篇剧集在 HTTP 线程内独占探测信号量。 */
    private static final int MAX_SYNC_SERIES_PROBE_EPISODES = 20;

    private final CurrentUserContext currentUserContext;
    private final MovieLibraryService movieLibraryService;
    private final MoviePlaybackService moviePlaybackService;
    private final MovieScrapeService movieScrapeService;
    private final MovieNfoService movieNfoService;
    private final MovieEngagementService movieEngagementService;
    private final MovieTaskService movieTaskService;
    private final MovieVideoFileService movieVideoFileService;
    private final SubtitleManagementService subtitleManagementService;
    private final VideoProbeService videoProbeService;
    private final RateLimitService rateLimitService;
    private final MediaPlaybackTokenService mediaPlaybackTokenService;
    private final ExternalMediaPromotionService externalMediaPromotionService;

    @Operation(summary = "获取视频仪表盘", description = "返回用户的视频概览信息，包括最近观看、收藏数量等")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/video/dashboard")
    ApiResponse<MovieDashboardDto> dashboard() {
        return ApiResponse.success(movieLibraryService.dashboard(currentUserContext.requireCurrentUserId()));
    }

    @Operation(summary = "获取视频库", description = "按媒体类型（电影、剧集）返回用户的视频列表")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/video/library")
    @Deprecated(forRemoval = false)
    ApiResponse<List<MovieVideoItemDto>> library(@RequestParam(defaultValue = "MOVIE") String mediaType) {
        UUID ownerUserId = currentUserContext.requireCurrentUserId();
        if ("EPISODE".equalsIgnoreCase(mediaType) || "TVSHOW".equalsIgnoreCase(mediaType)) {
            return ApiResponse.success(movieLibraryService.episodes(ownerUserId));
        }
        return ApiResponse.success(movieLibraryService.movies(ownerUserId));
    }

    @Operation(summary = "分页获取视频库", description = "按媒体类型分页返回影视库卡片所需的轻量数据，支持标题关键词检索（覆盖全库）")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/video/library/page")
    ApiResponse<PageResponse<MovieLibraryItemDto>> libraryPage(
            @RequestParam(defaultValue = "MOVIE") String mediaType,
            @RequestParam(required = false) String metadataStatus,
            @RequestParam(required = false) String q,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "36") int size,
            @RequestParam(defaultValue = "updatedAt,desc") String sort
    ) {
        return ApiResponse.success(movieLibraryService.libraryPage(
                currentUserContext.requireCurrentUserId(),
                mediaType,
                metadataStatus,
                page,
                size,
                sort,
                q
        ));
    }

    @Operation(summary = "获取最近添加", description = "返回最近添加到视频库的视频列表")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_READ + "')")
    @GetMapping("/api/v1/video/recent")
    ApiResponse<List<MovieVideoItemDto>> recent(@RequestParam(defaultValue = "30") int days) {
        return ApiResponse.success(movieLibraryService.recent(currentUserContext.requireCurrentUserId(), days));
    }

    @Operation(summary = "获取继续观看列表", description = "返回用户未看完的视频列表")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_READ + "')")
    @GetMapping("/api/v1/video/continue")
    ApiResponse<List<MovieContinueWatchingDto>> continueWatching() {
        return ApiResponse.success(movieLibraryService.continueWatching(currentUserContext.requireCurrentUserId()));
    }

    @Operation(summary = "获取收藏视频", description = "返回用户收藏的所有视频")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_READ + "')")
    @GetMapping("/api/v1/video/favorites")
    ApiResponse<List<MovieVideoItemDto>> favorites() {
        return ApiResponse.success(movieEngagementService.favorites(currentUserContext.requireCurrentUserId()));
    }

    @Operation(summary = "分页获取收藏视频", description = "按收藏时间倒序分页返回收藏视频，供滚动加载")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_READ + "')")
    @GetMapping("/api/v1/video/favorites/page")
    ApiResponse<PageResponse<MovieVideoItemDto>> favoritesPage(
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "50") int size
    ) {
        var result = movieEngagementService.favoritesPage(currentUserContext.requireCurrentUserId(), page, size);
        return ApiResponse.success(PageResponse.of(
                result.getContent(), result.getNumber(), result.getSize(), result.getTotalElements()));
    }

    @Operation(summary = "获取收藏系列", description = "返回用户收藏的剧集与动漫，按收藏时间倒序")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_READ + "')")
    @GetMapping("/api/v1/video/favorites/series")
    ApiResponse<List<MovieSeriesDto>> favoriteSeries() {
        return ApiResponse.success(movieLibraryService.favoriteSeries(currentUserContext.requireCurrentUserId()));
    }

    @Operation(summary = "分页获取收藏系列", description = "按收藏时间倒序分页返回收藏系列，供滚动加载")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_READ + "')")
    @GetMapping("/api/v1/video/favorites/series/page")
    ApiResponse<PageResponse<MovieSeriesDto>> favoriteSeriesPage(
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "50") int size
    ) {
        var result = movieLibraryService.favoriteSeriesPage(currentUserContext.requireCurrentUserId(), page, size);
        return ApiResponse.success(PageResponse.of(
                result.getContent(), result.getNumber(), result.getSize(), result.getTotalElements()));
    }

    @Operation(summary = "获取收藏状态", description = "查询指定视频的收藏状态")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_READ + "')")
    @GetMapping("/api/v1/video/items/{videoItemId}/favorite/status")
    ApiResponse<MovieFavoriteStateDto> favoriteStatus(@PathVariable UUID videoItemId) {
        return ApiResponse.success(movieEngagementService.favoriteStatus(currentUserContext.requireCurrentUserId(), videoItemId));
    }

    @Operation(summary = "获取影视待看清单", description = "返回当前用户跨设备同步的待看视频")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_READ + "')")
    @GetMapping("/api/v1/video/watchlist")
    ApiResponse<List<MovieVideoItemDto>> watchlist() {
        return ApiResponse.success(movieEngagementService.watchlist(currentUserContext.requireCurrentUserId()));
    }

    @Operation(summary = "获取影视待看状态", description = "查询指定视频是否已加入待看清单")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_READ + "')")
    @GetMapping("/api/v1/video/items/{videoItemId}/watchlist/status")
    ApiResponse<MovieWatchlistStateDto> watchlistStatus(@PathVariable UUID videoItemId) {
        return ApiResponse.success(movieEngagementService.watchlistStatus(
                currentUserContext.requireCurrentUserId(), videoItemId));
    }

    @Operation(summary = "设置影视待看状态", description = "按目标状态幂等加入或移出跨设备待看清单")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_WRITE + "')")
    @PutMapping("/api/v1/video/items/{videoItemId}/watchlist")
    ApiResponse<MovieWatchlistStateDto> setWatchlist(
            @PathVariable UUID videoItemId,
            @RequestParam boolean watchlisted
    ) {
        return ApiResponse.success(movieEngagementService.setWatchlist(
                currentUserContext.requireCurrentUserId(), videoItemId, watchlisted));
    }

    @Operation(summary = "收藏/取消收藏视频", description = "切换指定视频的收藏状态")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_WRITE + "')")
    @PutMapping("/api/v1/video/items/{videoItemId}/favorite")
    ApiResponse<MovieFavoriteStateDto> favorite(
            @PathVariable UUID videoItemId,
            @RequestParam(defaultValue = "true") boolean favorite
    ) {
        return ApiResponse.success(movieEngagementService.favorite(currentUserContext.requireCurrentUserId(), videoItemId, favorite));
    }

    @Operation(summary = "获取观看历史", description = "返回用户的视频观看历史记录")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_READ + "')")
    @GetMapping("/api/v1/video/history")
    ApiResponse<List<MovieWatchHistoryDto>> history() {
        return ApiResponse.success(movieEngagementService.history(currentUserContext.requireCurrentUserId()));
    }

    @Operation(summary = "分页获取观看历史", description = "按播放时间倒序分页返回观看历史，供滚动加载")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_READ + "')")
    @GetMapping("/api/v1/video/history/page")
    ApiResponse<PageResponse<MovieWatchHistoryDto>> historyPage(
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "50") int size
    ) {
        var result = movieEngagementService.historyPage(currentUserContext.requireCurrentUserId(), page, size);
        return ApiResponse.success(PageResponse.of(
                result.getContent(), result.getNumber(), result.getSize(), result.getTotalElements()));
    }

    @Operation(summary = "获取单集观看历史", description = "只查询指定视频条目的最近一条观看记录")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_READ + "')")
    @GetMapping("/api/v1/video/history/item/{videoItemId}")
    ApiResponse<MovieWatchHistoryDto> historyForItem(@PathVariable UUID videoItemId) {
        return ApiResponse.success(movieEngagementService.historyForItem(
                currentUserContext.requireCurrentUserId(), videoItemId));
    }

    @Operation(summary = "获取系列观看历史", description = "按系列过滤观看历史，供详情页续播与下一集判断")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_READ + "')")
    @GetMapping("/api/v1/video/history/series/{seriesId}")
    ApiResponse<List<MovieWatchHistoryDto>> historyForSeries(@PathVariable UUID seriesId) {
        return ApiResponse.success(movieEngagementService.historyForSeries(
                currentUserContext.requireCurrentUserId(), seriesId));
    }

    @Operation(summary = "删除观看记录", description = "删除指定的观看历史记录")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_WRITE + "')")
    @DeleteMapping("/api/v1/video/history/{historyId}")
    ApiResponse<Void> deleteHistoryItem(@PathVariable UUID historyId) {
        movieEngagementService.deleteHistoryItem(currentUserContext.requireCurrentUserId(), historyId);
        return ApiResponse.success();
    }

    @Operation(summary = "清空观看历史", description = "清空用户的全部观看历史记录")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_WRITE + "')")
    @DeleteMapping("/api/v1/video/history")
    ApiResponse<Void> clearHistory() {
        movieEngagementService.clearHistory(currentUserContext.requireCurrentUserId());
        return ApiResponse.success();
    }

    @Operation(summary = "获取剧集列表", description = "返回指定剧集的所有分集")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/video/series/{seriesId}/episodes")
    ApiResponse<List<MovieVideoItemDto>> seriesEpisodes(@PathVariable UUID seriesId) {
        return ApiResponse.success(movieLibraryService.episodes(currentUserContext.requireCurrentUserId(), seriesId));
    }

    @Operation(summary = "按类型获取剧集", description = "按类型（TV、动漫等）返回剧集列表")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/video/series/by-type")
    ApiResponse<List<MovieSeriesDto>> seriesByType(
            @RequestParam(defaultValue = "TV") String seriesType) {
        return ApiResponse.success(movieLibraryService.seriesByType(currentUserContext.requireCurrentUserId(), seriesType));
    }

    @Operation(summary = "按类型分页获取剧集", description = "按更新时间倒序分页返回指定类型剧集，供滚动加载；"
            + "q 为标题关键词，在 SQL 侧覆盖全库，超过 200 字符返回参数错误")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/video/series/by-type/page")
    ApiResponse<PageResponse<MovieSeriesDto>> seriesByTypePage(
            @RequestParam(defaultValue = "TV") String seriesType,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "50") int size,
            @RequestParam(required = false) String q
    ) {
        var result = movieLibraryService.seriesByTypePage(
                currentUserContext.requireCurrentUserId(), seriesType, page, size, q);
        return ApiResponse.success(PageResponse.of(
                result.getContent(), result.getNumber(), result.getSize(), result.getTotalElements()));
    }

    @Operation(summary = "获取剧集详情", description = "返回指定剧集的详细信息")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/video/series/{seriesId}")
    ApiResponse<MovieSeriesDetailDto> seriesDetail(@PathVariable UUID seriesId) {
        return ApiResponse.success(movieLibraryService.seriesDetail(currentUserContext.requireCurrentUserId(), seriesId));
    }

    @Operation(summary = "更新剧集元数据", description = "手动更新剧集的标题与简介；本人剧集或可管理的公共媒体库")
    @PreAuthorize("hasAnyAuthority('" + Permissions.MEDIA_WRITE + "','" + Permissions.MEDIA_LIBRARY_MANAGE + "')")
    @PutMapping("/api/v1/admin/video/series/{seriesId}/metadata")
    ApiResponse<MovieSeriesDto> updateSeriesMetadata(
            @PathVariable UUID seriesId,
            @Valid @RequestBody UpdateSeriesMetadataRequest request
    ) {
        return ApiResponse.success(movieLibraryService.updateSeriesMetadata(
                currentUserContext.requireCurrentUserId(),
                seriesId,
                request
        ));
    }

    @Operation(summary = "获取季详情", description = "返回指定剧集的指定季详细信息")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/video/series/{seriesId}/seasons/{seasonNumber}")
    ApiResponse<MovieSeasonDetailDto> seasonDetail(
            @PathVariable UUID seriesId,
            @PathVariable int seasonNumber
    ) {
        return ApiResponse.success(movieLibraryService.seasonDetail(currentUserContext.requireCurrentUserId(), seriesId, seasonNumber));
    }

    @Operation(summary = "获取视频资源列表", description = "返回指定视频的所有内容资源（字幕、音轨等）")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/video/items/{videoItemId}/assets")
    ApiResponse<List<MovieContentAssetDto>> itemAssets(@PathVariable UUID videoItemId) {
        return ApiResponse.success(movieLibraryService.itemAssets(currentUserContext.requireCurrentUserId(), videoItemId));
    }

    @Operation(summary = "收藏/取消收藏剧集", description = "传 favorite 时按目标状态幂等设定，不传则翻转指定剧集的收藏状态")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_WRITE + "')")
    @PostMapping("/api/v1/video/series/{seriesId}/favorite")
    ApiResponse<Map<String, Boolean>> toggleSeriesFavorite(
            @PathVariable UUID seriesId,
            @RequestParam(required = false) Boolean favorite
    ) {
        UUID ownerUserId = currentUserContext.requireCurrentUserId();
        boolean result = favorite == null
                ? movieEngagementService.toggleSeriesFavorite(ownerUserId, seriesId)
                : movieEngagementService.setSeriesFavorite(ownerUserId, seriesId, favorite);
        return ApiResponse.success(Map.of("favorite", result));
    }

    @Operation(summary = "获取剧集收藏状态", description = "查询指定剧集的收藏状态")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_READ + "')")
    @GetMapping("/api/v1/video/series/{seriesId}/favorite/status")
    ApiResponse<Map<String, Boolean>> seriesFavoriteStatus(@PathVariable UUID seriesId) {
        boolean favorite = movieEngagementService.seriesFavoriteStatus(currentUserContext.requireCurrentUserId(), seriesId);
        return ApiResponse.success(Map.of("favorite", favorite));
    }

    @Operation(summary = "批量标记剧集或单季已看状态", description = "传 seasonNumber 时仅更新该季分集，不传则更新整个剧集全部可读分集")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_WRITE + "')")
    @PutMapping("/api/v1/video/series/{seriesId}/watched")
    ApiResponse<MovieSeriesWatchedStateDto> setSeriesWatched(
            @PathVariable UUID seriesId,
            @RequestParam(required = false) Integer seasonNumber,
            @RequestParam(defaultValue = "true") boolean watched
    ) {
        return ApiResponse.success(movieEngagementService.setSeriesWatched(
                currentUserContext.requireCurrentUserId(), seriesId, seasonNumber, watched));
    }

    @Operation(summary = "获取合集列表", description = "返回用户的所有视频合集")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/video/collections")
    ApiResponse<List<MovieCollectionDto>> collections() {
        return ApiResponse.success(movieEngagementService.collections(currentUserContext.requireCurrentUserId()));
    }

    @Operation(summary = "创建合集", description = "创建一个新的视频合集")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_WRITE + "')")
    @PostMapping("/api/v1/video/collections")
    ApiResponse<MovieCollectionDto> createCollection(@Valid @RequestBody MovieCollectionRequest request) {
        return ApiResponse.success(movieEngagementService.createCollection(currentUserContext.requireCurrentUserId(), request));
    }

    @Operation(summary = "获取合集内容", description = "返回指定合集中的所有视频")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/video/collections/{collectionId}/items")
    ApiResponse<List<MovieVideoItemDto>> collectionItems(@PathVariable UUID collectionId) {
        return ApiResponse.success(movieEngagementService.collectionItems(currentUserContext.requireCurrentUserId(), collectionId));
    }

    @Operation(summary = "添加视频到合集", description = "向指定合集中添加视频")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_WRITE + "')")
    @PostMapping("/api/v1/video/collections/{collectionId}/items")
    ApiResponse<MovieCollectionDto> addCollectionItem(
            @PathVariable UUID collectionId,
            @Valid @RequestBody MovieCollectionItemRequest request
    ) {
        return ApiResponse.success(movieEngagementService.addCollectionItem(
                currentUserContext.requireCurrentUserId(),
                collectionId,
                request
        ));
    }

    @Operation(summary = "删除合集", description = "删除指定的视频合集")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_WRITE + "')")
    @DeleteMapping("/api/v1/video/collections/{collectionId}")
    ApiResponse<Void> deleteCollection(@PathVariable UUID collectionId) {
        movieEngagementService.deleteCollection(currentUserContext.requireCurrentUserId(), collectionId);
        return ApiResponse.success();
    }

    @Operation(summary = "从合集移除视频", description = "从指定合集中移除视频")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_WRITE + "')")
    @DeleteMapping("/api/v1/video/collections/{collectionId}/items/{videoItemId}")
    ApiResponse<Void> removeCollectionItem(
            @PathVariable UUID collectionId,
            @PathVariable UUID videoItemId
    ) {
        movieEngagementService.removeCollectionItem(currentUserContext.requireCurrentUserId(), collectionId, videoItemId);
        return ApiResponse.success();
    }

    @Operation(summary = "获取视频详情", description = "返回指定视频的详细信息")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/video/items/{videoItemId}")
    ApiResponse<MovieVideoItemDto> detail(@PathVariable UUID videoItemId) {
        return ApiResponse.success(movieLibraryService.detail(currentUserContext.requireCurrentUserId(), videoItemId));
    }

    @Operation(summary = "获取视频版本列表", description = "返回指定视频的所有版本（不同清晰度等）")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/video/items/{videoItemId}/versions")
    ApiResponse<List<MovieVideoItemDto>> versions(@PathVariable UUID videoItemId) {
        return ApiResponse.success(movieLibraryService.versions(currentUserContext.requireCurrentUserId(), videoItemId));
    }

    @Operation(summary = "获取视频文件清单", description = "返回可读的原始与派生视频文件信息，不包含存储路径")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/video/items/{videoItemId}/files")
    ApiResponse<MovieFilesDto> files(@PathVariable UUID videoItemId) {
        UUID userId = currentUserContext.requireCurrentUserId();
        return ApiResponse.success(new MovieFilesDto(
                movieVideoFileService.files(userId, videoItemId),
                movieTaskService.transcodeEnabled()
        ));
    }

    @Operation(summary = "设为默认播放版本", description = "将指定原始视频版本持久化设为该影片或单集的默认播放版本")
    @PreAuthorize("hasAnyAuthority('" + Permissions.MEDIA_WRITE + "','" + Permissions.MEDIA_LIBRARY_MANAGE + "')")
    @PutMapping("/api/v1/video/items/{videoItemId}/default-version")
    ApiResponse<MovieFilesDto> setDefaultVersion(@PathVariable UUID videoItemId) {
        UUID userId = currentUserContext.requireCurrentUserId();
        return ApiResponse.success(new MovieFilesDto(
                movieVideoFileService.setDefaultVersion(userId, videoItemId),
                movieTaskService.transcodeEnabled()
        ));
    }

    @Operation(summary = "删除视频", description = "删除指定的视频资源")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_WRITE + "')")
    @DeleteMapping("/api/v1/video/items/{videoItemId}")
    ApiResponse<FilePurgeTaskDto> deleteItem(
            @PathVariable UUID videoItemId,
            @RequestParam(defaultValue = "false") boolean cascade
    ) {
        UUID taskId = movieLibraryService.deleteItem(
                currentUserContext.requireCurrentUserId(),
                videoItemId,
                cascade
        );
        return ApiResponse.success(FilePurgeTaskDto.queued(taskId));
    }

    @Operation(summary = "获取播放计划", description = "返回指定视频的播放 URL 和元数据")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/video/items/{videoItemId}/playback")
    ApiResponse<PlaybackPlanDto> playbackPlan(@PathVariable UUID videoItemId) {
        return ApiResponse.success(moviePlaybackService.playbackPlan(
                currentUserContext.requirePrincipal(),
                currentUserContext.currentSessionId(),
                videoItemId
        ));
    }

    @Operation(summary = "复制外部视频到 OmniNest", description = "管理员原地晋升到受管存储，或普通成员另存到个人网盘")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @PostMapping("/api/v1/video/items/{videoItemId}/promote")
    ApiResponse<ScrapeTaskDto> promoteExternalVideo(
            @PathVariable UUID videoItemId,
            @RequestParam(required = false) String mode,
            Authentication authentication
    ) {
        List<String> authorities = authentication == null
                ? List.of()
                : authentication.getAuthorities().stream()
                        .map(GrantedAuthority::getAuthority)
                        .toList();
        return ApiResponse.success(externalMediaPromotionService.requestPromotion(
                currentUserContext.requireCurrentUserId(),
                videoItemId,
                mode,
                authorities
        ));
    }

    @Operation(summary = "获取视频悬停预览关键帧清单", description = "返回用于悬停帧预览的时间点与带令牌抽帧地址")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/video/items/{videoItemId}/preview-frames")
    ApiResponse<VideoPreviewFramesDto> itemPreviewFrames(
            @PathVariable UUID videoItemId,
            @RequestParam(defaultValue = "6") int count
    ) {
        return ApiResponse.success(moviePlaybackService.previewFrames(
                currentUserContext.requireCurrentUserId(),
                videoItemId,
                count
        ));
    }

    @Operation(summary = "获取剧集悬停预览关键帧清单", description = "按剧集代表分集返回用于悬停帧预览的时间点与带令牌抽帧地址")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/video/series/{seriesId}/preview-frames")
    ApiResponse<VideoPreviewFramesDto> seriesPreviewFrames(
            @PathVariable UUID seriesId,
            @RequestParam(defaultValue = "6") int count
    ) {
        return ApiResponse.success(moviePlaybackService.seriesPreviewFrames(
                currentUserContext.requireCurrentUserId(),
                seriesId,
                count
        ));
    }

    @Operation(summary = "更新播放进度", description = "更新指定视频的播放进度与观看历史；播放计划请按 GET 播放计划接口获取")
    @PreAuthorize("hasAuthority('" + Permissions.ACTIVITY_WRITE + "')")
    @PutMapping("/api/v1/video/items/{videoItemId}/progress")
    ApiResponse<Void> updateProgress(
            @PathVariable UUID videoItemId,
            @Valid @RequestBody PlaybackProgressRequest request
    ) {
        moviePlaybackService.updateProgress(currentUserContext.requireCurrentUserId(), videoItemId, request);
        return ApiResponse.success();
    }

    @Operation(summary = "获取字幕列表", description = "返回指定视频的所有字幕轨道")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/video/items/{videoItemId}/subtitles")
    ApiResponse<List<SubtitleTrackDto>> listSubtitles(@PathVariable UUID videoItemId) {
        return ApiResponse.success(subtitleManagementService.list(currentUserContext.requireCurrentUserId(), videoItemId));
    }

    @Operation(summary = "上传字幕", description = "为指定视频上传字幕文件")
    @PostMapping("/api/v1/video/items/{videoItemId}/subtitles")
    @PreAuthorize("hasAnyAuthority('" + Permissions.MEDIA_WRITE + "','" + Permissions.MEDIA_LIBRARY_MANAGE + "')")
    ApiResponse<SubtitleTrackDto> uploadSubtitle(
            @PathVariable UUID videoItemId,
            @Valid @RequestBody SubtitleUploadRequest request
    ) {
        return ApiResponse.success(subtitleManagementService.upload(currentUserContext.requireCurrentUserId(), videoItemId, request));
    }

    @Operation(summary = "更新字幕", description = "更新指定字幕的内容或语言信息")
    @PutMapping("/api/v1/video/subtitles/{subtitleId}")
    @PreAuthorize("hasAnyAuthority('" + Permissions.MEDIA_WRITE + "','" + Permissions.MEDIA_LIBRARY_MANAGE + "')")
    ApiResponse<SubtitleTrackDto> updateSubtitle(
            @PathVariable UUID subtitleId,
            @Valid @RequestBody SubtitleUpdateRequest request
    ) {
        return ApiResponse.success(subtitleManagementService.update(currentUserContext.requireCurrentUserId(), subtitleId, request));
    }

    @Operation(summary = "删除字幕", description = "删除指定的字幕轨道")
    @DeleteMapping("/api/v1/video/subtitles/{subtitleId}")
    @PreAuthorize("hasAnyAuthority('" + Permissions.MEDIA_WRITE + "','" + Permissions.MEDIA_LIBRARY_MANAGE + "')")
    ApiResponse<Void> deleteSubtitle(@PathVariable UUID subtitleId) {
        subtitleManagementService.delete(currentUserContext.requireCurrentUserId(), subtitleId);
        return ApiResponse.success();
    }

    @Operation(summary = "获取字幕内容", description = "返回指定字幕的纯文本内容")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    @GetMapping("/api/v1/video/subtitles/{subtitleId}/content")
    void subtitleContent(@PathVariable UUID subtitleId, HttpServletResponse response) throws IOException {
        // 先校验字幕与影片权限，待限流、抽取与大小校验全部通过后再固定 text/plain 并打开输出流。
        UUID userId = currentUserContext.requireCurrentUserId();
        moviePlaybackService.requireSubtitleContentAccess(userId, subtitleId);
        moviePlaybackService.writeSubtitleContent(userId, subtitleId, () -> {
            response.setContentType("text/plain; charset=utf-8");
            return response.getOutputStream();
        });
    }

    @Operation(summary = "获取刮削候选", description = "从已启用的元数据提供器获取指定文件的候选条目，支持自定义关键词、年份与来源过滤")
    @GetMapping("/api/v1/video/scrape/candidates")
    @PreAuthorize("hasAnyAuthority('" + Permissions.MEDIA_WRITE + "','" + Permissions.MEDIA_LIBRARY_MANAGE + "')")
    ApiResponse<List<ScrapeCandidateDto>> scrapeCandidates(
            @RequestParam UUID fileNodeId,
            @RequestParam(required = false) String query,
            @RequestParam(required = false) Integer year,
            @RequestParam(required = false) String provider
    ) {
        UUID userId = currentUserContext.requireCurrentUserId();
        if (!rateLimitService.tryAcquire("video:scrape:candidates:" + userId, 20, Duration.ofMinutes(1))) {
            throw new BusinessException(ErrorCode.RATE_LIMITED, "刮削候选查询过于频繁，请稍后再试");
        }
        return ApiResponse.success(movieScrapeService.candidates(userId, fileNodeId, query, year, provider));
    }

    @Operation(summary = "预览影视刮削候选图片", description = "经服务端安全出站代理拉取刮削候选海报或剧照预览图")
    @GetMapping("/api/v1/video/scrape/image-preview")
    @PreAuthorize("hasAnyAuthority('" + Permissions.MEDIA_WRITE + "','" + Permissions.MEDIA_LIBRARY_MANAGE + "')")
    ResponseEntity<byte[]> previewScrapeImage(@RequestParam String url) {
        UUID userId = currentUserContext.requireCurrentUserId();
        if (!rateLimitService.tryAcquire("video:scrape:image-preview:" + userId, 90, Duration.ofMinutes(1))) {
            throw new BusinessException(ErrorCode.RATE_LIMITED, "预览图加载过于频繁，请稍后再试");
        }
        MetadataProvider.ImagePreview preview = movieScrapeService.previewImage(url);
        if (preview == null || preview.content() == null || preview.content().length == 0) {
            return ResponseEntity.notFound().build();
        }
        MediaType mediaType = MediaType.IMAGE_JPEG;
        try {
            if (preview.mimeType() != null && !preview.mimeType().isBlank()) {
                mediaType = MediaType.parseMediaType(preview.mimeType());
            }
        } catch (IllegalArgumentException ignored) {
            mediaType = MediaType.IMAGE_JPEG;
        }
        return ResponseEntity.ok()
                .contentType(mediaType)
                .contentLength(preview.content().length)
                .cacheControl(CacheControl.maxAge(Duration.ofMinutes(30)).cachePrivate())
                .header("X-Content-Type-Options", "nosniff")
                .body(preview.content());
    }

    @Operation(summary = "创建刮削任务", description = "为指定文件创建 TMDB 元数据刮削任务")
    @PostMapping("/api/v1/video/scrape/tasks")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_WRITE + "')")
    ApiResponse<ScrapeTaskDto> createScrapeTask(@Valid @RequestBody ScrapeRequest request) {
        return ApiResponse.success(movieScrapeService.createScrapeTask(
                currentUserContext.requireCurrentUserId(),
                request.fileNodeId(),
                request.force(),
                request.provider(),
                request.externalId()
        ));
    }

    @Operation(summary = "探测视频信息", description = "对指定视频执行 FFprobe 探测，更新媒体信息")
    @PostMapping("/api/v1/video/items/{videoItemId}/probe")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_WRITE + "')")
    ApiResponse<Boolean> probeItem(@PathVariable UUID videoItemId) {
        UUID userId = currentUserContext.requireCurrentUserId();
        // 同步探测最多跑 3 次 ffprobe，非本地来源还要整文件暂存：按用户限流，
        // 避免单个账号把请求线程与转码槽位同时占满。
        if (!rateLimitService.tryAcquire("video:probe:" + userId, 10, Duration.ofMinutes(1))) {
            throw new BusinessException(ErrorCode.RATE_LIMITED, "探测操作过于频繁，请稍后再试");
        }
        videoProbeService.probeByVideoItemId(userId, videoItemId);
        return ApiResponse.success(true);
    }

    @Operation(summary = "预览 NFO", description = "预览指定视频的 NFO 元数据导出内容")
    @GetMapping("/api/v1/video/items/{videoItemId}/nfo")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    ApiResponse<NfoExportDto> nfoPreview(@PathVariable UUID videoItemId) {
        return ApiResponse.success(movieNfoService.preview(currentUserContext.requireCurrentUserId(), videoItemId));
    }

    @Operation(summary = "导出 NFO", description = "生成 NFO 内容并落盘为派生资产，同时返回内容供客户端直接保存")
    @PostMapping("/api/v1/video/items/{videoItemId}/nfo")
    @PreAuthorize("hasAnyAuthority('" + Permissions.MEDIA_WRITE + "','" + Permissions.MEDIA_LIBRARY_MANAGE + "')")
    ApiResponse<NfoExportDto> exportNfo(@PathVariable UUID videoItemId) {
        return ApiResponse.success(movieNfoService.export(currentUserContext.requireCurrentUserId(), videoItemId));
    }

    @Operation(summary = "获取剧集/番剧刮削候选", description = "自动选取系列首个有效分集检索元数据候选，支持自定义关键词、年份与来源过滤")
    @GetMapping("/api/v1/video/series/{seriesId}/scrape/candidates")
    @PreAuthorize("hasAnyAuthority('" + Permissions.MEDIA_WRITE + "','" + Permissions.MEDIA_LIBRARY_MANAGE + "')")
    ApiResponse<List<ScrapeCandidateDto>> seriesScrapeCandidates(
            @PathVariable UUID seriesId,
            @RequestParam(required = false) String query,
            @RequestParam(required = false) Integer year,
            @RequestParam(required = false) String provider
    ) {
        UUID userId = currentUserContext.requireCurrentUserId();
        if (!rateLimitService.tryAcquire("video:scrape:candidates:" + userId, 20, Duration.ofMinutes(1))) {
            throw new BusinessException(ErrorCode.RATE_LIMITED, "刮削候选查询过于频繁，请稍后再试");
        }
        UUID fileNodeId = movieLibraryService.resolvePrimarySeriesFileNodeId(userId, seriesId, false);
        return ApiResponse.success(movieScrapeService.candidates(userId, fileNodeId, query, year, provider));
    }

    @Operation(summary = "创建剧集/番剧刮削任务", description = "自动选取系列首个有效分集提交全系列刮削任务，保留 ANIME 类型不降级")
    @PostMapping("/api/v1/video/series/{seriesId}/scrape/tasks")
    @PreAuthorize("hasAnyAuthority('" + Permissions.MEDIA_WRITE + "','" + Permissions.MEDIA_LIBRARY_MANAGE + "')")
    ApiResponse<ScrapeTaskDto> createSeriesScrapeTask(
            @PathVariable UUID seriesId,
            @RequestBody(required = false) SeriesScrapeRequest request
    ) {
        UUID userId = currentUserContext.requireCurrentUserId();
        UUID fileNodeId = movieLibraryService.resolvePrimarySeriesFileNodeId(userId, seriesId, true);
        boolean force = request != null && request.force();
        String provider = request == null ? null : request.provider();
        String externalId = request == null ? null : request.externalId();
        return ApiResponse.success(movieScrapeService.createScrapeTask(
                userId, fileNodeId, force, provider, externalId));
    }

    @Operation(summary = "批量探测剧集/番剧分集信息", description = "对该系列下有效分集执行 FFprobe 探测（单次同步上限 20 集）")
    @PostMapping("/api/v1/video/series/{seriesId}/probe")
    @PreAuthorize("hasAnyAuthority('" + Permissions.MEDIA_WRITE + "','" + Permissions.MEDIA_LIBRARY_MANAGE + "')")
    ApiResponse<Map<String, Integer>> probeSeries(@PathVariable UUID seriesId) {
        UUID userId = currentUserContext.requireCurrentUserId();
        if (!rateLimitService.tryAcquire("video:probe:series:" + userId, 3, Duration.ofMinutes(1))) {
            throw new BusinessException(ErrorCode.RATE_LIMITED, "批量探测操作过于频繁，请稍后再试");
        }
        List<UUID> itemIds = movieLibraryService.resolveWritableSeriesVideoItemIds(userId, seriesId);
        int limit = Math.min(itemIds.size(), MAX_SYNC_SERIES_PROBE_EPISODES);
        int probedCount = 0;
        for (int index = 0; index < limit; index++) {
            videoProbeService.probeByVideoItemId(userId, itemIds.get(index));
            probedCount++;
        }
        return ApiResponse.success(Map.of("probedCount", probedCount, "totalCount", itemIds.size()));
    }

    @Operation(summary = "预览剧集/番剧 NFO", description = "生成并预览标准 <tvshow> NFO 元数据内容")
    @GetMapping("/api/v1/video/series/{seriesId}/nfo")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    ApiResponse<NfoExportDto> seriesNfoPreview(@PathVariable UUID seriesId) {
        return ApiResponse.success(movieNfoService.previewSeries(
                currentUserContext.requireCurrentUserId(), seriesId));
    }

    @Operation(summary = "导出剧集/番剧 NFO", description = "生成标准 <tvshow> NFO 并落盘为派生资产")
    @PostMapping("/api/v1/video/series/{seriesId}/nfo")
    @PreAuthorize("hasAnyAuthority('" + Permissions.MEDIA_WRITE + "','" + Permissions.MEDIA_LIBRARY_MANAGE + "')")
    ApiResponse<NfoExportDto> exportSeriesNfo(@PathVariable UUID seriesId) {
        return ApiResponse.success(movieNfoService.exportSeries(
                currentUserContext.requireCurrentUserId(), seriesId));
    }


    @Operation(summary = "获取任务列表", description = "返回当前用户影视相关任务列表（转码、刮削、扫描等）")
    @GetMapping("/api/v1/video/tasks")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_READ + "')")
    ApiResponse<List<MovieTaskDto>> tasks(@RequestParam(required = false) String type) {
        return ApiResponse.success(movieTaskService.list(currentUserContext.requireCurrentUserId(), type));
    }

    @Operation(summary = "创建转码任务", description = "为指定视频创建转码任务，支持仅音频转码模式")
    @PostMapping("/api/v1/video/items/{videoItemId}/transcode/tasks")
    @PreAuthorize("hasAnyAuthority('" + Permissions.MEDIA_WRITE + "','" + Permissions.MEDIA_LIBRARY_MANAGE + "')")
    ApiResponse<ScrapeTaskDto> createTranscodeTask(
            @PathVariable UUID videoItemId,
            @RequestParam(defaultValue = "false") boolean audioOnly) {
        return ApiResponse.success(movieTaskService.createTranscodeTask(
                currentUserContext.requireCurrentUserId(), videoItemId, audioOnly));
    }

    @Operation(summary = "扫描视频库", description = "触发视频库扫描，检测新增或变更的视频文件")
    @PostMapping("/api/v1/video/scan/tasks")
    @PreAuthorize("hasAuthority('" + Permissions.MEDIA_WRITE + "')")
    ApiResponse<ScrapeTaskDto> scanLibrary(@Valid @RequestBody MovieScanRequest request) {
        return ApiResponse.success(movieTaskService.scanLibrary(currentUserContext.requireCurrentUserId(), request));
    }

    @Operation(summary = "更新视频元数据", description = "手动更新视频的标题、年份、简介等元数据；本人视频或可管理的公共媒体库")
    @PutMapping("/api/v1/admin/video/items/{videoItemId}/metadata")
    @PreAuthorize("hasAnyAuthority('" + Permissions.MEDIA_WRITE + "','" + Permissions.MEDIA_LIBRARY_MANAGE + "')")
    ApiResponse<MovieVideoItemDto> updateMetadata(
            @PathVariable UUID videoItemId,
            @Valid @RequestBody MovieMetadataUpdateRequest request
    ) {
        return ApiResponse.success(movieLibraryService.updateMetadata(
                currentUserContext.requireCurrentUserId(),
                videoItemId,
                request
        ));
    }

    @Operation(summary = "上传影视海报", description = "上传本地海报图片并保存为派生资产，返回可用于元数据更新的 fileNodeId")
    @PreAuthorize("hasAnyAuthority('" + Permissions.MEDIA_WRITE + "','" + Permissions.MEDIA_LIBRARY_MANAGE + "')")
    @PostMapping(value = "/api/v1/video/posters", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    ApiResponse<VideoPosterUploadDto> uploadPoster(@RequestParam("file") MultipartFile file) {
        return ApiResponse.success(movieLibraryService.uploadPoster(
                currentUserContext.requireCurrentUserId(),
                file
        ));
    }
}
