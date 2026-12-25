import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/desktop/desktop_ambient_hints.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/pages/desktop_series_detail_actions.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover_field.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop/widgets/desktop_error_view.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
import 'package:omninest/app/desktop/widgets/desktop_glass.dart';
import 'package:omninest/app/desktop/widgets/desktop_select.dart';
import 'package:omninest/app/desktop/widgets/desktop_skeleton.dart';
import 'package:omninest/app/desktop/widgets/desktop_subtitle_panel.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/desktop/widgets/desktop_tab_transition.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/tasks/application/task_controller.dart';
import 'package:omninest/features/video/domain/series_play_target.dart';
import 'package:omninest/features/video/domain/movie_library_models.dart'
    show MovieCastMember, MovieSeason;
import 'package:omninest/features/video/presentation/widgets/movie_source_badge.dart';
import 'package:omninest/features/video/presentation/widgets/series_season_label.dart';
import 'package:omninest/features/video/presentation/widgets/subtitle_file_decoder.dart';
import 'package:omninest/features/video/video_dashboard.dart';
import 'package:omninest/platform/file_pick.dart';

part 'desktop_series_detail_hero.dart';
part 'desktop_series_detail_sections.dart';
part 'desktop_series_detail_episode_sections.dart';
part 'desktop_series_detail_season_card.dart';
part 'desktop_series_detail_files_sections.dart';
part 'desktop_series_detail_subtitle_sections.dart';

/// 桌面剧集详情使用 series/season/episode 真实数据，不复用移动详情的黑金画布。
class DesktopSeriesDetailPage extends ConsumerStatefulWidget {
  const DesktopSeriesDetailPage({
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
  ConsumerState<DesktopSeriesDetailPage> createState() =>
      _DesktopSeriesDetailPageState();
}

enum _SeriesTab { overview, episodes, files, subtitles }

_SeriesTab _parseSeriesTab(String? rawTab) {
  return switch (rawTab?.trim().toLowerCase()) {
    'episodes' => _SeriesTab.episodes,
    'files' => _SeriesTab.files,
    'subtitles' => _SeriesTab.subtitles,
    _ => _SeriesTab.overview,
  };
}

class _DesktopSeriesDetailPageState
    extends ConsumerState<DesktopSeriesDetailPage> {
  late _SeriesTab _tab = _parseSeriesTab(widget.initialTab);
  late int? _selectedSeasonNumber = widget.initialSeasonNumber;
  late String? _focusEpisodeId = widget.initialEpisodeId;
  bool _playing = false;
  bool _savingFavorite = false;
  String? _lastSyncedAmbientCover;

  @override
  void didUpdateWidget(covariant DesktopSeriesDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.seriesId != widget.seriesId) {
      _lastSyncedAmbientCover = null;
      _tab = _parseSeriesTab(widget.initialTab);
      _selectedSeasonNumber = widget.initialSeasonNumber;
      _focusEpisodeId = widget.initialEpisodeId;
      return;
    }
    if (oldWidget.initialTab != widget.initialTab &&
        widget.initialTab != null) {
      _tab = _parseSeriesTab(widget.initialTab);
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

  void _syncAmbientCover(String? url) {
    final normalized = url?.trim();
    final effective =
        (normalized != null && normalized.isNotEmpty) ? normalized : null;
    if (effective == null || _lastSyncedAmbientCover == effective) {
      return;
    }
    _lastSyncedAmbientCover = effective;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(desktopAmbientHintProvider.notifier).setMoviesCover(effective);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final detailAsync = ref.watch(movieSeriesDetailProvider(widget.seriesId));
    return detailAsync.when(
      loading: () {
        final heroHeight = (MediaQuery.sizeOf(context).height * 0.48).clamp(
          360.0,
          500.0,
        );
        return SingleChildScrollView(
          child: DesktopPage(
            maxWidth: DesktopMetrics.filmDetailMaxWidthFor(
              MediaQuery.sizeOf(context).width,
            ),
            topPadding: DesktopMetrics.pageTopPaddingCompact,
            staggerChildren: false,
            children: [
              const SizedBox(height: 6),
              DesktopSkeletonBox(
                height: heroHeight,
                radius: DesktopMetrics.radiusHero,
                index: 0,
              ),
              const SizedBox(height: 22),
              const DesktopSkeletonBox(height: 82, radius: 16, index: 1),
              const SizedBox(height: 22),
              const DesktopSkeletonBox(
                width: 300,
                height: 38,
                radius: 10,
                index: 2,
              ),
              const SizedBox(height: 20),
              const DesktopSkeletonRows(count: 4, avatar: false),
            ],
          ),
        );
      },
      error:
          (error, _) => DesktopErrorView(
            message: failureToast(l10n, l10n.desktopNavMovies, error),
            onRetry:
                () =>
                    ref.invalidate(movieSeriesDetailProvider(widget.seriesId)),
          ),
      data: (detail) {
        final dashboard = ref.watch(movieDashboardProvider).asData?.value;
        final favoriteAsync = ref.watch(
          seriesFavoriteProvider(widget.seriesId),
        );
        final favorite =
            favoriteAsync.asData?.value ?? detail.series.isFavorite;
        final series = detail.series;
        final playIntent =
            ref.watch(seriesPlayIntentProvider(widget.seriesId)).asData?.value;
        MovieContinueWatching? activeResume;
        if (playIntent?.kind == SeriesPlayIntentKind.resume &&
            playIntent?.videoItemId != null) {
          for (final entry
              in dashboard?.continueWatching ??
                  const <MovieContinueWatching>[]) {
            if (entry.id == playIntent!.videoItemId) {
              activeResume = entry;
              break;
            }
          }
        }
        final resumeProgress =
            activeResume != null
                ? (activeResume.progressPercent / 100).clamp(0.0, 1.0)
                : 0.0;
        _syncAmbientCover(series.backdropImageUrl ?? series.posterImageUrl);
        final center = ref.watch(movieCenterControllerProvider).asData?.value;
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
        ].take(5).toList(growable: false);
        final tabs = <(_SeriesTab, String)>[
          (_SeriesTab.overview, l10n.videoDetailTabOverview),
          (_SeriesTab.episodes, l10n.desktopSeriesEpisodes),
          (_SeriesTab.files, l10n.desktopSeriesFiles),
          (_SeriesTab.subtitles, l10n.desktopSeriesSubtitles),
        ];
        return DesktopSliverPage(
          maxWidth: DesktopMetrics.filmDetailMaxWidthFor(
            MediaQuery.sizeOf(context).width,
          ),
          topPadding: DesktopMetrics.pageTopPaddingCompact,
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 6),
                  _SeriesHero(
                    series: series,
                    seasons: detail.seasons.length,
                    favorite: favorite,
                    busy: _playing || _savingFavorite,
                    resumeProgress: resumeProgress,
                    onBack:
                        () => exitDetailRoute(context, fallbackRoute: '/video'),
                    onOpenEpisodes: () => _openEpisodes(),
                    onPlay: _play,
                    onFromStart:
                        activeResume == null
                            ? null
                            : () => desktopPush(
                              context,
                              DesktopRoutes.moviePlay(
                                activeResume!.id,
                                fromStart: true,
                              ),
                            ),
                    onToggleFavorite: () => _toggleFavorite(favorite),
                  ),
                  const SizedBox(height: 22),
                  _SeriesMetaStrip(
                    series: series,
                    seasons: detail.seasons,
                    onOpenEpisodes: () => _openEpisodes(),
                  ),
                  const SizedBox(height: 22),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: DesktopSeg<_SeriesTab>(
                      options: tabs.map((entry) => entry.$1).toList(),
                      value: _tab,
                      labelOf:
                          (tab) =>
                              tabs.firstWhere((entry) => entry.$1 == tab).$2,
                      onChanged: (value) => setState(() => _tab = value),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
            if (_tab == _SeriesTab.files)
              _FilesTab(seriesId: series.id)
            else
              SliverToBoxAdapter(
                child: DesktopTabTransition(
                  tabIndex: _tab.index,
                  child: KeyedSubtree(
                    key: ValueKey(_tab),
                    child: switch (_tab) {
                      _SeriesTab.overview => _OverviewTab(
                        detail: detail,
                        onSelectSeason:
                            (seasonNumber) =>
                                _openEpisodes(seasonNumber: seasonNumber),
                      ),
                      _SeriesTab.episodes => _EpisodesTab(
                        detail: detail,
                        selectedSeasonNumber: _selectedSeasonNumber,
                        focusEpisodeId: _focusEpisodeId,
                        onSelectSeason:
                            (seasonNumber) => setState(() {
                              _selectedSeasonNumber = seasonNumber;
                              _focusEpisodeId = null;
                            }),
                        onPlay: (episode) => _playEpisode(episode.id),
                      ),
                      _SeriesTab.subtitles => _SubtitlesTab(
                        seriesId: series.id,
                      ),
                      _SeriesTab.files => const SizedBox.shrink(),
                    },
                  ),
                ),
              ),
            if (related.isNotEmpty)
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 40),
                    Text(
                      l10n.desktopMoviesMoreLikeThis,
                      style: DesktopType.sectionTitle(
                        DesktopCanvasTextTone.of(context).text,
                      ).copyWith(
                        shadows: DesktopCanvasTextTone.of(context).textShadows,
                      ),
                    ),
                    const SizedBox(height: 18),
                    _RelatedSeriesRail(items: related),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Future<void> _play() async {
    if (_playing) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _playing = true);
    try {
      final intent = await ref.read(
        seriesPlayIntentProvider(widget.seriesId).future,
      );
      if (!mounted) return;
      String? targetId = intent.videoItemId;
      if (intent.kind != SeriesPlayIntentKind.resume || targetId == null) {
        final episodes = await ref.read(
          movieSeriesEpisodesProvider(widget.seriesId).future,
        );
        if (!mounted) return;
        targetId = pickSeriesPlayEpisodeId(
          orderedEpisodes: sortEpisodesForPlay(episodes),
          afterVideoItemId:
              intent.kind == SeriesPlayIntentKind.nextEpisode
                  ? intent.afterVideoItemId
                  : null,
        );
      }
      if (targetId == null || targetId.isEmpty) {
        showDesktopToast(
          context,
          l10n.videoDetailNoPlayableEpisode,
          kind: DesktopToastKind.warn,
          icon: DesktopIcons.info,
        );
        return;
      }
      desktopPush(context, DesktopRoutes.moviePlay(targetId));
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.videoPlay, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    } finally {
      if (mounted) setState(() => _playing = false);
    }
  }

  Future<void> _playEpisode(String episodeId) async {
    if (episodeId.isEmpty) return;
    desktopPush(context, DesktopRoutes.moviePlay(episodeId));
  }

  Future<void> _toggleFavorite(bool current) async {
    if (_savingFavorite) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _savingFavorite = true);
    try {
      await ref
          .read(movieCenterControllerProvider.notifier)
          .setSeriesFavorite(widget.seriesId, favorite: !current);
      if (!mounted) return;
      ref.invalidate(seriesFavoriteProvider(widget.seriesId));
      showDesktopToast(
        context,
        current ? l10n.favoriteRemoved : l10n.favoriteAdded,
        icon: current ? DesktopIcons.heart : DesktopIcons.check,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.videoFavorite, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    } finally {
      if (mounted) setState(() => _savingFavorite = false);
    }
  }
}
