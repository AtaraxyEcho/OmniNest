import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/status_tint_colors.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/mobile_sample_kit.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/features/admin/application/admin_console_access_provider.dart';
import 'package:omninest/features/tasks/application/task_controller.dart';
import 'package:omninest/features/video/application/movie_controller.dart';
import 'package:omninest/features/video/application/movie_detail_action_controller.dart';
import 'package:omninest/features/video/application/movie_detail_backend_actions.dart';
import 'package:omninest/features/video/application/movie_engagement_actions.dart';
import 'package:omninest/features/video/application/movie_watchlist_controller.dart';
import 'package:omninest/features/video/domain/movie_detail_routes.dart';
import 'package:omninest/features/video/domain/movie_models.dart';
import 'package:omninest/features/video/domain/series_play_target.dart';
import 'package:omninest/features/video/presentation/theme/movie_redesign_theme.dart';
import 'package:omninest/features/video/presentation/widgets/movie_detail_sheet.dart';
import 'package:omninest/features/video/presentation/widgets/movie_feedback.dart';
import 'package:omninest/features/video/presentation/widgets/movie_poster_image.dart';
import 'package:omninest/features/video/presentation/widgets/movie_source_badge.dart';
import 'package:omninest/features/video/presentation/widgets/series_detail_metadata_sheet.dart';
import 'package:omninest/features/video/presentation/widgets/video_detail_tablet_layout.dart';
import 'package:omninest/features/video/presentation/widgets/subtitle_file_decoder.dart';
import 'package:omninest/features/video/presentation/widgets/video_subtitle_language_sheet.dart';
import 'package:omninest/features/video/presentation/widgets/video_detail_action_sheets.dart';
import 'package:omninest/platform/file_pick.dart';

part 'series_detail_header_widgets.dart';
part 'series_detail_overview_cast.dart';
part 'series_detail_episodes.dart';
part 'series_detail_files_subtitles.dart';

/// 剧集/动漫详情页（Living Glass 全极性适配）。
///
/// 采用 CustomScrollView + SliverAppBar(pinned: true) 折叠吸顶顶栏，
/// 顶栏编辑按钮统一直达完整 8 字段元数据编辑 Sheet，概览/分集页签使用语义安全动效切换。
class SeriesDetailPage extends ConsumerWidget {
  const SeriesDetailPage({
    required this.seriesId,
    this.initialTab,
    this.initialSeasonNumber,
    this.initialEpisodeId,
    super.key,
  });

  final String seriesId;
  final String? initialTab;
  final int? initialSeasonNumber;
  final String? initialEpisodeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(movieSeriesDetailProvider(seriesId));
    return detailAsync.when(
      loading:
          () => _SeriesSurfaceScaffold(
            child: _SeriesDetailSkeleton(
              onBack: () => exitDetailRoute(context, fallbackRoute: '/video'),
            ),
          ),
      error:
          (error, _) => _SeriesSurfaceScaffold(
            child: _SeriesErrorView(
              message: movieErrorMessage(error, AppLocalizations.of(context)),
              onBack: () => exitDetailRoute(context, fallbackRoute: '/video'),
              onRetry:
                  () => ref.invalidate(movieSeriesDetailProvider(seriesId)),
            ),
          ),
      data:
          (detail) => _SeriesDetailView(
            key: ValueKey(detail.series.id),
            detail: detail,
            initialTab: initialTab,
            initialSeasonNumber: initialSeasonNumber,
            initialEpisodeId: initialEpisodeId,
          ),
    );
  }
}

bool _isSeriesManagementTab(String? rawTab) {
  final value = rawTab?.trim().toLowerCase();
  return value == 'files' || value == 'subtitles';
}

class _SeriesSurfaceScaffold extends StatelessWidget {
  const _SeriesSurfaceScaffold({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final hosted = MobileShellScope.isHosted(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body:
          hosted
              ? MobilePageSurface(child: child)
              : ColoredBox(color: context.env.stage, child: child),
    );
  }
}

class _SeriesErrorView extends StatelessWidget {
  const _SeriesErrorView({
    required this.message,
    required this.onBack,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onBack;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: MobileGlassIconButton(
                tooltip: l10n.videoDetailBack,
                vector: OmniIcons.chevronLeft,
                onPressed: onBack,
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: AppTypography.bodyLarge,
                        color: env.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.tonalIcon(
                      onPressed: onRetry,
                      icon: Icon(
                        Icons.refresh_rounded,
                        size: 18,
                        color: env.accentInk,
                      ),
                      label: Text(
                        l10n.coreRetry,
                        style: TextStyle(color: env.ink),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: env.surfaceRaised,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: env.line12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SeriesDetailView extends ConsumerStatefulWidget {
  const _SeriesDetailView({
    required this.detail,
    this.initialTab,
    this.initialSeasonNumber,
    this.initialEpisodeId,
    super.key,
  });

  final MovieSeriesDetail detail;
  final String? initialTab;
  final int? initialSeasonNumber;
  final String? initialEpisodeId;

  @override
  ConsumerState<_SeriesDetailView> createState() => _SeriesDetailViewState();
}

class _SeriesDetailViewState extends ConsumerState<_SeriesDetailView> {
  late int? _selectedSeasonNumber = widget.initialSeasonNumber;
  late String? _focusEpisodeId = widget.initialEpisodeId;

  bool _resolvingPlay = false;
  bool _probingSeries = false;
  bool _exportingSeriesNfo = false;
  bool _bulkHistoryBusy = false;

  MovieSeries get series => widget.detail.series;

  @override
  void initState() {
    super.initState();
    if (_isSeriesManagementTab(widget.initialTab)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_showManagementSheet(widget.initialTab!));
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant _SeriesDetailView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab &&
        widget.initialTab != null &&
        _isSeriesManagementTab(widget.initialTab)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_showManagementSheet(widget.initialTab!));
        }
      });
    }
    if (oldWidget.initialSeasonNumber != widget.initialSeasonNumber &&
        widget.initialSeasonNumber != null) {
      _selectedSeasonNumber = widget.initialSeasonNumber;
    }
    if (oldWidget.initialEpisodeId != widget.initialEpisodeId) {
      _focusEpisodeId = widget.initialEpisodeId;
    }
  }

  Future<void> _showManagementSheet(String tab) async {
    final l10n = AppLocalizations.of(context);
    final isFiles = tab.toLowerCase() == 'files';
    await showMovieDetailManagementSheet(
      context: context,
      title: isFiles ? l10n.desktopSeriesFiles : l10n.desktopSeriesSubtitles,
      child:
          isFiles
              ? _SeriesFilesTab(seriesId: series.id, canEdit: _canEdit)
              : _SeriesSubtitlesTab(seriesId: series.id, canEdit: _canEdit),
    );
  }

  bool get _canEdit => widget.detail.writable;

  Future<void> _openMetadataSheet() async {
    await showSeriesMetadataSheet(
      context,
      series: series,
      cast: widget.detail.cast,
    );
  }

  bool _watchlistBusy = false;

  Future<void> _toggleWatchlist({
    required List<MovieVideoItem> allEpisodes,
    required MovieVideoItem? targetEpisode,
    required List<MovieVideoItem> currentWatchlist,
  }) async {
    if (_watchlistBusy || targetEpisode == null) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final watchlistIds = currentWatchlist.map((w) => w.id).toSet();
    final existing =
        allEpisodes.where((ep) => watchlistIds.contains(ep.id)).toList();
    final toggleTarget = existing.isNotEmpty ? existing.first : targetEpisode;
    setState(() => _watchlistBusy = true);
    try {
      final added = await ref
          .read(movieWatchlistProvider.notifier)
          .toggle(toggleTarget);
      if (!mounted || added == null) {
        return;
      }
      showOmniFeedback(
        context,
        added ? l10n.desktopMoviesInWatchlist : l10n.desktopMoviesAddWatchlist,
        severity: OmniFeedbackSeverity.success,
      );
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      showMovieFeedback(
        context,
        failureToast(l10n, l10n.desktopMoviesAddWatchlist, error),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _watchlistBusy = false);
      }
    }
  }

  Future<void> _toggleFavorite(bool current) async {
    final l10n = AppLocalizations.of(context);
    final actions = ref.read(movieDetailActionProvider.notifier);
    try {
      await actions.toggleFavorite(
        itemId: series.id,
        current: current,
        apply: (_) async {
          await ref
              .read(movieCenterControllerProvider.notifier)
              .setSeriesFavorite(series.id, favorite: !current);
        },
      );
      if (!mounted) {
        return;
      }
      try {
        final _ = await ref.refresh(seriesFavoriteProvider(series.id).future);
      } on Object {
        // 服务端已写入成功，仅刷新查询失败时保留当前乐观覆盖。
      }
      if (!mounted) {
        return;
      }
      actions.clearFavoriteOverride();
      showOmniFeedback(
        context,
        current ? l10n.favoriteRemoved : l10n.favoriteAdded,
        severity: OmniFeedbackSeverity.success,
      );
      ref.invalidate(seriesFavoriteProvider(series.id));
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      showMovieFeedback(
        context,
        failureToast(l10n, l10n.videoFavorite, error),
        isError: true,
      );
    }
  }

  Future<void> _setEpisodesWatched({
    required bool watched,
    int? seasonNumber,
  }) async {
    if (_bulkHistoryBusy) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() => _bulkHistoryBusy = true);
    try {
      final episodes = await ref.read(
        movieSeriesEpisodesProvider(series.id).future,
      );
      if (!mounted) {
        return;
      }
      final history = await ref.read(
        movieSeriesHistoryProvider(series.id).future,
      );
      if (!mounted) {
        return;
      }
      final completedIds = {
        for (final entry in history)
          if (entry.completed) entry.videoItemId,
      };
      final targets = episodes.where((episode) {
        if (seasonNumber != null && episode.seasonNumber != seasonNumber) {
          return false;
        }
        return completedIds.contains(episode.id) != watched;
      });
      for (final episode in targets) {
        await ref
            .read(movieEngagementActionsProvider)
            .setWatched(
              videoItemId: episode.id,
              watched: watched,
              durationSeconds: episode.runtimeSeconds ?? 0,
            );
        if (!mounted) {
          return;
        }
      }
      ref.invalidate(movieSeriesHistoryProvider(series.id));
      ref.invalidate(movieCenterControllerProvider);
      ref.invalidate(seriesPlayIntentProvider(series.id));
      final isSeasonAction = seasonNumber != null;
      showMovieFeedback(context, switch ((isSeasonAction, watched)) {
        (true, true) => l10n.desktopMoviesMarkSeasonWatched,
        (true, false) => l10n.desktopMoviesMarkSeasonUnwatched,
        (false, true) => l10n.desktopMoviesMarkAllWatched,
        (false, false) => l10n.desktopMoviesMarkAllUnwatched,
      });
    } on Object catch (error) {
      if (mounted) {
        ref.invalidate(movieSeriesHistoryProvider(series.id));
        ref.invalidate(movieCenterControllerProvider);
        showMovieFeedback(
          context,
          failureToast(l10n, l10n.desktopMoviesMarkWatched, error),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _bulkHistoryBusy = false);
      }
    }
  }

  Future<void> _probeSeries() async {
    if (_probingSeries) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() => _probingSeries = true);
    try {
      await ref.read(movieSeriesBackendActionsProvider).probeSeries(series.id);
      if (!mounted) {
        return;
      }
      ref.invalidate(movieSeriesDetailProvider(series.id));
      ref.invalidate(movieSeriesEpisodesProvider(series.id));
      showMovieFeedback(context, l10n.desktopMoviesProbeDone);
    } on Object catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          failureToast(l10n, l10n.desktopMoviesReprobe, error),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _probingSeries = false);
      }
    }
  }

  Future<void> _exportSeriesNfo() async {
    if (_exportingSeriesNfo) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() => _exportingSeriesNfo = true);
    try {
      await ref
          .read(movieSeriesBackendActionsProvider)
          .exportSeriesNfo(series.id);
      if (!mounted) {
        return;
      }
      ref.invalidate(movieSeriesDetailProvider(series.id));
      showMovieFeedback(context, l10n.desktopMoviesNfoExported);
    } on Object catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          failureToast(l10n, l10n.desktopMoviesExportNfo, error),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _exportingSeriesNfo = false);
      }
    }
  }

  /// 按续播 / 下一集 / 首集意图解析目标分集并跳转播放。
  Future<void> _playSeries() async {
    if (_resolvingPlay) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() => _resolvingPlay = true);
    try {
      final intent = await ref.read(seriesPlayIntentProvider(series.id).future);
      if (!mounted) {
        return;
      }
      final String? targetId;
      if (intent.kind == SeriesPlayIntentKind.resume &&
          intent.videoItemId != null) {
        targetId = intent.videoItemId;
      } else {
        final episodes = sortEpisodesForPlay(
          await ref.read(movieSeriesEpisodesProvider(series.id).future),
        );
        if (!mounted) {
          return;
        }
        targetId = pickSeriesPlayEpisodeId(
          orderedEpisodes: episodes,
          afterVideoItemId:
              intent.kind == SeriesPlayIntentKind.nextEpisode
                  ? intent.afterVideoItemId
                  : null,
        );
      }
      if (!mounted) {
        return;
      }
      if (targetId == null || targetId.isEmpty) {
        showMovieFeedback(
          context,
          l10n.videoDetailNoPlayableEpisode,
          isError: true,
        );
        return;
      }
      context.push(moviePlayRoute(targetId));
    } on Object catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          failureToast(l10n, l10n.videoDetailPlay, error),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _resolvingPlay = false);
      }
    }
  }

  String _detailLink(String path) {
    final uri = Uri.base;
    final origin =
        uri.scheme == 'http' || uri.scheme == 'https' ? uri.origin : '';
    final detailSegment = uri.path.indexOf('/video/');
    final basePath =
        detailSegment < 0 ? '' : uri.path.substring(0, detailSegment);
    return '$origin$basePath$path';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final canEdit = widget.detail.writable;
    final canWriteActivity =
        ref.watch(userCapabilitiesProvider).canManageOwnActivity;
    final capabilities = ref.watch(userCapabilitiesProvider);
    final mediaManager = capabilities.canManageMediaLibrary;
    final actionState = ref.watch(movieDetailActionProvider);
    final favoriteAsync = ref.watch(seriesFavoriteProvider(series.id));
    final favorited =
        actionState.favoriteOverrideFor(series.id) ??
        favoriteAsync.asData?.value ??
        series.isFavorite;
    final saving = actionState.saving;
    final scraped =
        series.metadataStatus.toUpperCase() == 'MATCHED' ||
        series.metadataStatus.toUpperCase() == 'MANUAL';

    final center = ref.watch(movieCenterControllerProvider).asData?.value;
    final dashboard = center?.dashboard;
    final playIntent =
        ref.watch(seriesPlayIntentProvider(series.id)).asData?.value;
    final allEpisodes =
        widget.detail.seasons.isEmpty
            ? const <MovieVideoItem>[]
            : ref.watch(movieSeriesEpisodesProvider(series.id)).asData?.value ??
                const <MovieVideoItem>[];
    final watchlistItems = ref.watch(movieWatchlistProvider);
    final watchlistIds = watchlistItems.map((w) => w.id).toSet();
    final watchlisted = allEpisodes.any((ep) => watchlistIds.contains(ep.id));
    final watchlistTarget = allEpisodes.isNotEmpty ? allEpisodes.first : null;
    final history =
        widget.detail.seasons.isEmpty
            ? const <MovieWatchHistory>[]
            : ref.watch(movieSeriesHistoryProvider(series.id)).asData?.value ??
                const <MovieWatchHistory>[];
    final completedIds = {
      for (final entry in history)
        if (entry.completed) entry.videoItemId,
    };
    final watchedCount =
        allEpisodes
            .where((episode) => completedIds.contains(episode.id))
            .length;
    final totalCount =
        allEpisodes.isNotEmpty
            ? allEpisodes.length
            : widget.detail.seasons.fold<int>(
              0,
              (sum, season) => sum + (season.episodeCount ?? 0),
            );
    final targetSeasonNumber =
        widget.detail.seasons.isEmpty
            ? null
            : resolveInitialSeriesSeasonNumber(
              seasons: widget.detail.seasons,
              preferredSeasonNumber: _selectedSeasonNumber,
              resumeSeasonNumber: playIntent?.seasonNumber,
            );
    final selectedEpisodes =
        targetSeasonNumber == null
            ? const <MovieVideoItem>[]
            : allEpisodes
                .where((episode) => episode.seasonNumber == targetSeasonNumber)
                .toList(growable: false);
    final selectedWatchedCount =
        selectedEpisodes
            .where((episode) => completedIds.contains(episode.id))
            .length;
    final selectedSeason =
        targetSeasonNumber == null
            ? null
            : widget.detail.seasons
                .where((season) => season.seasonNumber == targetSeasonNumber)
                .firstOrNull;
    final selectedTotalCount =
        selectedEpisodes.isNotEmpty
            ? selectedEpisodes.length
            : selectedSeason?.episodeCount ?? 0;
    final hasMultipleSeasons = widget.detail.seasons.length > 1;
    MovieContinueWatching? activeResume;
    if (playIntent?.kind == SeriesPlayIntentKind.resume &&
        playIntent?.videoItemId != null) {
      for (final entry
          in dashboard?.continueWatching ?? const <MovieContinueWatching>[]) {
        if (entry.id == playIntent!.videoItemId) {
          activeResume = entry;
          break;
        }
      }
    }

    final seenSeriesIds = <String>{series.id};
    final related = <MovieSeries>[
      for (final candidate in [
        ...?center?.tvSeries,
        ...?center?.animeSeries,
        ...?dashboard?.series,
      ])
        if (seenSeriesIds.add(candidate.id) &&
            (candidate.genres.any(series.genres.contains) ||
                candidate.seriesType == series.seriesType))
          candidate,
    ].take(6).toList(growable: false);

    void openFiles() => unawaited(_showManagementSheet('files'));
    void openSubtitles() => unawaited(_showManagementSheet('subtitles'));

    void openManage() {
      unawaited(
        showVideoManageSheet(
          context,
          title: l10n.desktopMoviesManageMedia,
          eyebrow: series.title,
          rows: [
            if (canEdit)
              VideoManageSheetRow(
                label: l10n.desktopMoviesEditDetails,
                state: l10n.desktopMoviesManageEditState,
                icon: OmniIcons.edit,
                onPressed: () => unawaited(_openMetadataSheet()),
              ),
            if (mediaManager)
              VideoManageSheetRow(
                label:
                    scraped
                        ? l10n.desktopMoviesRematchMetadata
                        : l10n.desktopMoviesMatchMetadata,
                state:
                    scraped
                        ? l10n.desktopMoviesManageMatched
                        : l10n.desktopMoviesManageNotMatched,
                icon: OmniIcons.sparkle,
                onPressed:
                    () => unawaited(
                      showSeriesMatchCandidatesSheet(context, series),
                    ),
              ),
            if (mediaManager)
              VideoManageSheetRow(
                label: l10n.desktopMoviesReprobe,
                state: l10n.desktopMoviesProbeQueued,
                icon: OmniIcons.refresh,
                onPressed: () => unawaited(_probeSeries()),
              ),
            if (mediaManager || canEdit)
              VideoManageSheetRow(
                label: l10n.desktopSeriesSubtitles,
                state: l10n.desktopSeriesManageSubtitlesState,
                icon: OmniIcons.captions,
                onPressed: openSubtitles,
              ),
            VideoManageSheetRow(
              label: l10n.desktopSeriesFiles,
              state: l10n.seriesEpisodesSeasonsSummary(
                totalCount,
                widget.detail.seasons.length,
              ),
              icon: OmniIcons.folder,
              onPressed: openFiles,
            ),
            if (canEdit)
              VideoManageSheetRow(
                label: l10n.desktopMoviesExportNfo,
                state: l10n.desktopMoviesManageExportNfoState,
                icon: OmniIcons.download,
                onPressed: () => unawaited(_exportSeriesNfo()),
              ),
          ],
        ),
      );
    }

    void openMore() {
      final actions = <VideoDetailSheetAction>[
        // 原型 Movies.tsx:346-353：整剧与当前季各只展示 1 条切换项，避免部分已看时并排出现 4 条。
        if (canWriteActivity && totalCount > 0)
          if (totalCount > watchedCount)
            VideoDetailSheetAction(
              label: l10n.desktopMoviesMarkAllWatched,
              icon: OmniIcons.check,
              onPressed: () => unawaited(_setEpisodesWatched(watched: true)),
            )
          else
            VideoDetailSheetAction(
              label: l10n.desktopMoviesMarkAllUnwatched,
              icon: OmniIcons.eye,
              onPressed: () => unawaited(_setEpisodesWatched(watched: false)),
            ),
        if (canWriteActivity &&
            hasMultipleSeasons &&
            targetSeasonNumber != null &&
            selectedTotalCount > 0)
          if (selectedTotalCount > selectedWatchedCount)
            VideoDetailSheetAction(
              label: l10n.desktopMoviesMarkSeasonWatched,
              icon: OmniIcons.check,
              onPressed:
                  () => unawaited(
                    _setEpisodesWatched(
                      watched: true,
                      seasonNumber: targetSeasonNumber,
                    ),
                  ),
            )
          else
            VideoDetailSheetAction(
              label: l10n.desktopMoviesMarkSeasonUnwatched,
              icon: OmniIcons.eye,
              onPressed:
                  () => unawaited(
                    _setEpisodesWatched(
                      watched: false,
                      seasonNumber: targetSeasonNumber,
                    ),
                  ),
            ),
        VideoDetailSheetAction(
          label: l10n.desktopMoviesManageMedia,
          icon: OmniIcons.sparkle,
          onPressed: openManage,
        ),
        VideoDetailSheetAction(
          label: l10n.desktopMoviesCopyLink,
          icon: OmniIcons.link,
          onPressed: () {
            final url = _detailLink(
              '/video/series/${Uri.encodeComponent(series.id)}',
            );
            unawaited(Clipboard.setData(ClipboardData(text: url)));
            showMovieFeedback(context, l10n.filesCopiedClipboard);
          },
        ),
      ];
      unawaited(
        showVideoDetailMoreSheet(
          context,
          title: series.title,
          eyebrow:
              series.seriesType.toUpperCase() == 'ANIME'
                  ? l10n.videoSectionAnime
                  : l10n.videoSectionSeries,
          actions: actions,
        ),
      );
    }

    final basePrimaryLabel = switch (playIntent?.kind) {
      SeriesPlayIntentKind.resume => l10n.videoDetailContinueWatching,
      SeriesPlayIntentKind.nextEpisode => l10n.videoDetailPlayNextEpisode,
      _ => l10n.videoDetailPlay,
    };
    // 与 _playSeries() 共用同一套 sortEpisodesForPlay + pickSeriesPlayEpisodeId 解析，
    // 保证主 CTA 标注的「S{n} E{m}」与实际起播分集严格一致。
    final orderedEpisodes = sortEpisodesForPlay(allEpisodes);
    final String? resolvedTargetId =
        playIntent?.kind == SeriesPlayIntentKind.resume &&
                playIntent?.videoItemId != null
            ? playIntent!.videoItemId
            : pickSeriesPlayEpisodeId(
              orderedEpisodes: orderedEpisodes,
              afterVideoItemId:
                  playIntent?.kind == SeriesPlayIntentKind.nextEpisode
                      ? playIntent?.afterVideoItemId
                      : null,
            );
    MovieVideoItem? targetEp;
    if (resolvedTargetId != null) {
      for (final ep in orderedEpisodes) {
        if (ep.id == resolvedTargetId) {
          targetEp = ep;
          break;
        }
      }
    }
    targetEp ??= orderedEpisodes.isNotEmpty ? orderedEpisodes.first : null;
    final epTag =
        targetEp?.seasonNumber != null && targetEp?.episodeNumber != null
            ? ' · S${targetEp!.seasonNumber} E${targetEp.episodeNumber}'
            : '';
    final primaryLabel = '$basePrimaryLabel$epTag';

    final viewport = MediaQuery.sizeOf(context);
    final isTablet = ResponsiveBreakpoints.isTabletViewport(viewport);
    final isWideTablet = isTablet && viewport.width >= 900;
    final actionsColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SeriesPosterIdentityBlock(
          series: series,
          hasEpisodes: widget.detail.seasons.isNotEmpty,
        ),
        const SizedBox(height: 18),
        _SeriesPlayAndMetricsStrip(
          busyPlay: _resolvingPlay,
          primaryLabel: primaryLabel,
          watchlisted: watchlisted,
          favorited: favorited,
          engagingWatchlist: _watchlistBusy,
          onPlay: () => unawaited(_playSeries()),
          onMore: openMore,
          onToggleWatchlist:
              canWriteActivity && watchlistTarget != null
                  ? () => unawaited(
                    _toggleWatchlist(
                      allEpisodes: allEpisodes,
                      targetEpisode: watchlistTarget,
                      currentWatchlist: watchlistItems,
                    ),
                  )
                  : null,
          onToggleFavorite:
              canWriteActivity
                  ? () => unawaited(_toggleFavorite(favorited))
                  : null,
        ),
        const SizedBox(height: 4),
        _SeriesIssueBanner(
          series: series,
          hasEpisodes: widget.detail.seasons.isNotEmpty,
          canManage: mediaManager || canEdit,
          canMatch: mediaManager,
          onMatch:
              () => unawaited(showSeriesMatchCandidatesSheet(context, series)),
          onEdit: () => unawaited(_openMetadataSheet()),
          onAddSubtitle: openSubtitles,
        ),
        _SeriesResumeStrip(
          watched: watchedCount,
          total: totalCount,
          activeResume: activeResume,
          onFromStart:
              activeResume == null
                  ? null
                  : () => context.push(
                    moviePlayRoute(activeResume!.id, fromStart: true),
                  ),
        ),
      ],
    );
    final seriesDetailsCard = VideoDetailTabletSideDetailsCard(
      eyebrow: l10n.videoDetailTabOverview,
      entries: <(String, String)>[
        (l10n.videoYear, series.year.isEmpty ? '—' : series.year),
        (
          l10n.desktopSeriesSeasonCountLabel,
          l10n.seriesEpisodesSeasonsSummary(
            totalCount,
            widget.detail.seasons.length,
          ),
        ),
        (l10n.videoGenre, series.genres.isEmpty ? '—' : series.genres.first),
        (
          l10n.videoRating,
          series.rating != null
              ? '★ ${series.rating!.toStringAsFixed(1)}'
              : '—',
        ),
      ],
    );
    // 对齐原型 Movies.tsx + tablet-v2.css 14A：平板端采用 Up Next 聚光卡 -> 分集 -> 1.55fr:320px 双栏简介/演职员/详情 -> 相似推荐。
    final bodySections = <Widget>[
      if (widget.detail.seasons.isNotEmpty) ...[
        _SeriesUpNextCard(seriesId: series.id),
        const SizedBox(height: 24),
      ],
      if (!isTablet) ...[
        _SeriesOverviewTab(detail: widget.detail, includeCast: false),
        const SizedBox(height: 20),
      ],
      if (widget.detail.seasons.isNotEmpty) ...[
        _SeriesEpisodesTab(
          detail: widget.detail,
          selectedSeasonNumber: _selectedSeasonNumber,
          focusEpisodeId: _focusEpisodeId,
          onSelectSeason:
              (seasonNumber) => setState(() {
                _selectedSeasonNumber = seasonNumber;
                _focusEpisodeId = null;
              }),
        ),
        const SizedBox(height: 28),
      ],
      if (isWideTablet)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 155,
              child: _SeriesOverviewTab(
                detail: widget.detail,
                includeCast: true,
                tabletEditorial: true,
              ),
            ),
            const SizedBox(width: 44),
            SizedBox(width: 320, child: seriesDetailsCard),
          ],
        )
      else if (isTablet) ...[
        _SeriesOverviewTab(
          detail: widget.detail,
          includeCast: true,
          tabletEditorial: true,
        ),
        const SizedBox(height: 24),
        seriesDetailsCard,
      ] else ...[
        _SeriesFacts(series: series, seasonCount: widget.detail.seasons.length),
        if (widget.detail.cast.isNotEmpty || widget.detail.crew.isNotEmpty) ...[
          const SizedBox(height: 24),
          _SeriesCastSection(detail: widget.detail),
        ],
      ],
      if (related.isNotEmpty) ...[
        const SizedBox(height: 36),
        _RelatedSeriesRail(
          title: l10n.desktopMoviesMoreLikeThis,
          items: related,
        ),
      ],
    ];

    if (isTablet) {
      return _SeriesSurfaceScaffold(
        child: VideoDetailTabletShell(
          title: series.title,
          posterHeroTag: 'series-poster-${series.id}',
          backdropUrl: series.backdropImageUrl ?? series.posterImageUrl,
          backdropCacheKey: 'movie-series-backdrop:${series.id}',
          posterUrl: series.posterImageUrl ?? series.backdropImageUrl,
          posterCacheKey: 'movie-series-poster:${series.id}',
          canEdit: canEdit && !saving,
          onBack: () => exitDetailRoute(context, fallbackRoute: '/video'),
          onEdit: () => unawaited(_openMetadataSheet()),
          rightColumn: actionsColumn,
          bodyChildren: bodySections,
        ),
      );
    }

    return _SeriesSurfaceScaffold(
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          _SeriesSliverBackdropBar(
            title: series.title,
            backdropUrl: series.backdropImageUrl ?? series.posterImageUrl,
            backdropCacheKey: 'movie-series-backdrop:${series.id}',
            canEdit: canEdit && !saving,
            onBack: () => exitDetailRoute(context, fallbackRoute: '/video'),
            onEdit: () => unawaited(_openMetadataSheet()),
          ),
          SliverPadding(
            padding: EdgeInsets.only(
              top: 12,
              bottom: 36 + MediaQuery.paddingOf(context).bottom,
            ),
            sliver: SliverToBoxAdapter(
              child: MobileConstrainedContent(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      actionsColumn,
                      const SizedBox(height: 14),
                      ...bodySections,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
