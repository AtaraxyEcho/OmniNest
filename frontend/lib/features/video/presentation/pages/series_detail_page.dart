import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/status_tint_colors.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/core/widgets/animated_switcher_semantics.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/mobile_sample_kit.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/admin/application/admin_console_access_provider.dart';
import 'package:omninest/features/video/application/movie_controller.dart';
import 'package:omninest/features/video/application/movie_detail_action_controller.dart';
import 'package:omninest/features/video/application/movie_detail_backend_actions.dart';
import 'package:omninest/features/video/domain/movie_detail_routes.dart';
import 'package:omninest/features/video/domain/movie_models.dart';
import 'package:omninest/features/video/domain/series_play_target.dart';
import 'package:omninest/features/video/presentation/widgets/movie_detail_sheet.dart';
import 'package:omninest/features/video/presentation/widgets/movie_feedback.dart';
import 'package:omninest/features/video/presentation/widgets/movie_poster_image.dart';
import 'package:omninest/features/video/presentation/widgets/series_detail_metadata_sheet.dart';
import 'package:omninest/features/video/presentation/widgets/series_season_label.dart';
import 'package:omninest/features/video/presentation/widgets/subtitle_file_decoder.dart';
import 'package:omninest/features/video/presentation/widgets/video_subtitle_language_sheet.dart';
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

enum _SeriesTab { overview, episodes }

_SeriesTab _parseSeriesTab(String? rawTab) {
  return rawTab?.trim().toLowerCase() == 'episodes'
      ? _SeriesTab.episodes
      : _SeriesTab.overview;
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
    final bg = context.env.stage.withValues(alpha: hosted ? 0.94 : 1.0);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ColoredBox(color: bg, child: child),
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
  late _SeriesTab _tab = _parseSeriesTab(widget.initialTab);
  late int? _selectedSeasonNumber = widget.initialSeasonNumber;
  late String? _focusEpisodeId = widget.initialEpisodeId;

  bool _resolvingPlay = false;
  bool _probingSeries = false;
  bool _exportingSeriesNfo = false;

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
        widget.initialTab != null) {
      if (_isSeriesManagementTab(widget.initialTab)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            unawaited(_showManagementSheet(widget.initialTab!));
          }
        });
      } else {
        _tab = _parseSeriesTab(widget.initialTab);
      }
    }
    if (oldWidget.initialSeasonNumber != widget.initialSeasonNumber &&
        widget.initialSeasonNumber != null) {
      _selectedSeasonNumber = widget.initialSeasonNumber;
    }
    if (oldWidget.initialEpisodeId != widget.initialEpisodeId) {
      _focusEpisodeId = widget.initialEpisodeId;
    }
  }

  void _openEpisodes({int? seasonNumber, String? episodeId}) {
    setState(() {
      _tab = _SeriesTab.episodes;
      if (seasonNumber != null) {
        _selectedSeasonNumber = seasonNumber;
      }
      if (episodeId != null) {
        _focusEpisodeId = episodeId;
      }
    });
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
      final export = await ref
          .read(movieSeriesBackendActionsProvider)
          .exportSeriesNfo(series.id);
      if (!mounted) {
        return;
      }
      ref.invalidate(movieSeriesDetailProvider(series.id));
      showMovieFeedback(
        context,
        export.exportPath.isEmpty
            ? l10n.desktopMoviesNfoExported
            : '${l10n.desktopMoviesNfoExported} · ${export.exportPath}',
      );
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final canEdit = widget.detail.writable;
    final canWriteActivity =
        ref.watch(userCapabilitiesProvider).canManageOwnActivity;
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
            favorited: favorited,
            canEdit: canEdit && !saving,
            onBack: () => exitDetailRoute(context, fallbackRoute: '/video'),
            onEdit: () => unawaited(_openMetadataSheet()),
            onToggleFavorite:
                canWriteActivity
                    ? () => unawaited(_toggleFavorite(favorited))
                    : null,
            onMore:
                canEdit
                    ? () => unawaited(
                      showSeriesDetailActionsSheet(
                        context,
                        scraped: scraped,
                        onEditDetails: () => unawaited(_openMetadataSheet()),
                        onMatch:
                            () => unawaited(
                              showSeriesMatchCandidatesSheet(context, series),
                            ),
                        onReprobe: () => unawaited(_probeSeries()),
                        onExportNfo: () => unawaited(_exportSeriesNfo()),
                      ),
                    )
                    : null,
          ),
          SliverPadding(
            padding: EdgeInsets.only(
              top: 12,
              bottom: 36 + MediaQuery.paddingOf(context).bottom,
            ),
            sliver: SliverToBoxAdapter(
              child: MobileConstrainedContent(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: MobileShellScope.isHosted(context) ? 16 : 20,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _SeriesPosterIdentityBlock(
                        series: series,
                        seasonCount: widget.detail.seasons.length,
                        scraped: scraped,
                      ),
                      const SizedBox(height: 18),
                      _SeriesPlayAndMetricsStrip(
                        series: series,
                        seasonCount: widget.detail.seasons.length,
                        intent: playIntent,
                        activeResume: activeResume,
                        busyPlay: _resolvingPlay,
                        onPlay: () => unawaited(_playSeries()),
                        onFromStart:
                            activeResume == null
                                ? null
                                : () => context.push(
                                  moviePlayRoute(
                                    activeResume!.id,
                                    fromStart: true,
                                  ),
                                ),
                        onOpenEpisodes:
                            widget.detail.seasons.isNotEmpty
                                ? () => _openEpisodes()
                                : null,
                      ),
                      const SizedBox(height: 18),
                      _SeriesTabBar(
                        active: _tab,
                        onSelect: (tab) => setState(() => _tab = tab),
                      ),
                      const SizedBox(height: 12),
                      _SeriesToolsRow(
                        onFiles: () => unawaited(_showManagementSheet('files')),
                        onSubtitles:
                            () => unawaited(_showManagementSheet('subtitles')),
                      ),
                      const SizedBox(height: 18),
                      AnimatedSwitcher(
                        duration: MotionToken.reduced(
                          context,
                          MotionToken.pageSwitch,
                        ),
                        switchInCurve: MotionToken.curve,
                        switchOutCurve: MotionToken.curveIn,
                        layoutBuilder: excludeExitingSemanticsStack,
                        transitionBuilder: semanticsSafeFadeTransition,
                        child: switch (_tab) {
                          _SeriesTab.overview => _SeriesOverviewTab(
                            key: const ValueKey(_SeriesTab.overview),
                            detail: widget.detail,
                            scraped: scraped,
                            probing: _probingSeries,
                            exporting: _exportingSeriesNfo,
                            onSelectSeason:
                                (seasonNumber) =>
                                    _openEpisodes(seasonNumber: seasonNumber),
                            onEditDetails:
                                () => unawaited(_openMetadataSheet()),
                            onMatch:
                                () => unawaited(
                                  showSeriesMatchCandidatesSheet(
                                    context,
                                    series,
                                  ),
                                ),
                            onReprobe: () => unawaited(_probeSeries()),
                            onExportNfo: () => unawaited(_exportSeriesNfo()),
                          ),
                          _SeriesTab.episodes => _SeriesEpisodesTab(
                            key: const ValueKey(_SeriesTab.episodes),
                            detail: widget.detail,
                            selectedSeasonNumber: _selectedSeasonNumber,
                            focusEpisodeId: _focusEpisodeId,
                            onSelectSeason:
                                (seasonNumber) => setState(() {
                                  _selectedSeasonNumber = seasonNumber;
                                  _focusEpisodeId = null;
                                }),
                          ),
                        },
                      ),
                      if (related.isNotEmpty) ...[
                        const SizedBox(height: 28),
                        _RelatedSeriesRail(
                          title: l10n.desktopMoviesMoreLikeThis,
                          items: related,
                        ),
                      ],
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
