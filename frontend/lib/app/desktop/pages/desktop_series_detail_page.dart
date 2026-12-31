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
import 'package:omninest/app/desktop/widgets/desktop_cinema_detail_kit.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover_field.dart';
import 'package:omninest/app/desktop/widgets/desktop_detail_kit.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop/widgets/desktop_error_view.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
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
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/errors/error_message.dart';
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

part 'desktop_series_detail_tabs.dart';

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
  bool _markingAllWatched = false;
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
        final heroHeight = (MediaQuery.sizeOf(context).height * 0.50).clamp(
          380.0,
          520.0,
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
              const SizedBox(height: 18),
              const DesktopSkeletonBox(
                width: 300,
                height: 38,
                radius: 10,
                index: 1,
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
            onBack:
                () => exitDetailRoute(
                  context,
                  fallbackRoute: DesktopRoutes.movies,
                ),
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
        final canWriteActivity =
            ref.watch(userCapabilitiesProvider).canManageOwnActivity;
        final allEpisodes =
            ref
                .watch(movieSeriesEpisodesProvider(widget.seriesId))
                .asData
                ?.value ??
            const <MovieVideoItem>[];
        final seriesHistory =
            ref
                .watch(movieSeriesHistoryProvider(widget.seriesId))
                .asData
                ?.value ??
            const <MovieWatchHistory>[];
        final completedIds = <String>{
          for (final entry in seriesHistory)
            if (entry.completed) entry.videoItemId,
        };
        final allWatched =
            allEpisodes.isNotEmpty &&
            allEpisodes.every((ep) => completedIds.contains(ep.id));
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
        ].take(8).toList(growable: false);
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
                    seasonsList: detail.seasons,
                    favorite: favorite,
                    allWatched: allWatched,
                    busy: _playing || _savingFavorite || _markingAllWatched,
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
                    onToggleAllWatched:
                        canWriteActivity && detail.seasons.isNotEmpty
                            ? () => _toggleAllWatched(!allWatched)
                            : null,
                  ),
                  const SizedBox(height: 16),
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
            SliverToBoxAdapter(
              child: DesktopTabTransition(
                tabIndex: _tab.index,
                minHeight: 380,
                child: KeyedSubtree(
                  key: ValueKey(_tab),
                  child: switch (_tab) {
                    _SeriesTab.overview => _OverviewTab(
                      detail: detail,
                      onSelectSeason:
                          (seasonNumber) =>
                              _openEpisodes(seasonNumber: seasonNumber),
                      onOpenFiles:
                          () => setState(() => _tab = _SeriesTab.files),
                      onPlayEpisode: (episode) => _playEpisode(episode.id),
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
                    _SeriesTab.files => _FilesTab(
                      seriesId: series.id,
                      seasons: detail.seasons,
                      writable: detail.writable,
                      onPlay: (episode) => _playEpisode(episode.id),
                    ),
                    _SeriesTab.subtitles => _SubtitlesTab(seriesId: series.id),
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

  Future<void> _toggleAllWatched(bool targetWatched) async {
    if (_markingAllWatched) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _markingAllWatched = true);
    try {
      await ref
          .read(movieEngagementActionsProvider)
          .setSeriesWatched(seriesId: widget.seriesId, watched: targetWatched);
      if (!mounted) return;
      ref.invalidate(movieSeriesHistoryProvider(widget.seriesId));
      ref.invalidate(seriesPlayIntentProvider(widget.seriesId));
      ref.invalidate(movieDashboardProvider);
      ref.invalidate(movieCenterControllerProvider);
      showDesktopToast(
        context,
        targetWatched
            ? l10n.desktopMoviesMarkAllWatched
            : l10n.desktopMoviesMarkAllUnwatched,
        kind: DesktopToastKind.success,
        icon: DesktopIcons.check,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.videoWatched, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    } finally {
      if (mounted) setState(() => _markingAllWatched = false);
    }
  }
}

/// 影院级剧集沉浸剧照顶幕（方案 A）：
/// 剧照底部羽化融入画布，单行刊头聚合评分/年份/季集数/分级/类型，
/// 彻底移除冗余的五格统计条与歪斜海报。
class _SeriesHero extends StatelessWidget {
  const _SeriesHero({
    required this.series,
    required this.seasonsList,
    required this.favorite,
    required this.busy,
    required this.onBack,
    required this.onPlay,
    required this.onToggleFavorite,
    this.allWatched = false,
    this.onToggleAllWatched,
    this.onOpenEpisodes,
    this.resumeProgress = 0,
    this.onFromStart,
  });

  final MovieSeries series;
  final List<MovieSeason> seasonsList;
  final bool favorite;
  final bool allWatched;
  final bool busy;
  final VoidCallback onBack;
  final VoidCallback onPlay;
  final VoidCallback onToggleFavorite;
  final VoidCallback? onToggleAllWatched;
  final VoidCallback? onOpenEpisodes;
  final double resumeProgress;
  final VoidCallback? onFromStart;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final seasonCount = seasonsList.length;
    final episodeCount = seasonsList.fold<int>(
      0,
      (sum, season) => sum + (season.episodeCount ?? 0),
    );
    final hasEpisodeCount =
        seasonsList.any((season) => season.episodeCount != null) &&
        episodeCount > 0;

    final badges = <Widget>[
      DesktopChip(_seriesTypeLabel(series.seriesType, l10n), solid: true),
      if (_seriesNotScraped(series))
        DesktopChip(l10n.desktopMoviesNotScraped, tone: DesktopPalette.warn),
    ];

    final facts = <DesktopCinemaFact>[
      if (series.rating != null)
        DesktopCinemaFact(
          '★ ${series.rating!.toStringAsFixed(1)}',
          highlight: true,
        ),
      if (series.firstAirDate != null)
        DesktopCinemaFact('${series.firstAirDate!.year}'),
      if (seasonCount > 0)
        DesktopCinemaFact(
          hasEpisodeCount
              ? '${l10n.desktopSeriesSeasonCount(seasonCount)} · ${l10n.desktopSeriesEpisodesCount(episodeCount)}'
              : l10n.desktopSeriesSeasonCount(seasonCount),
          onTap: onOpenEpisodes,
        ),
      if ((series.contentRating ?? '').trim().isNotEmpty)
        DesktopCinemaFact(series.contentRating!.trim()),
    ];

    final actions = <Widget>[
      DesktopButton(
        label: resumeProgress > 0.02 ? l10n.videoHeroResume : l10n.videoPlay,
        icon: DesktopIcons.play,
        variant: DesktopButtonVariant.primary,
        large: true,
        busy: busy,
        onPressed: busy ? null : onPlay,
      ),
      if (resumeProgress > 0.02 && onFromStart != null)
        DesktopButton(
          label: l10n.desktopMoviesFromStart,
          variant: DesktopButtonVariant.glass,
          large: true,
          onPressed: busy ? null : onFromStart,
        ),
      DesktopButton.iconOnly(
        icon: favorite ? DesktopIcons.heartFilled : DesktopIcons.heart,
        variant: DesktopButtonVariant.glass,
        large: true,
        active: favorite,
        foregroundOverride:
            favorite ? DesktopPalette.likedImmersive : skin.onStage,
        tooltip: l10n.videoFavorite,
        onPressed: busy ? null : onToggleFavorite,
      ),
      if (onToggleAllWatched != null)
        DesktopButton.iconOnly(
          icon: DesktopIcons.check,
          variant: DesktopButtonVariant.glass,
          large: true,
          active: allWatched,
          tooltip:
              allWatched
                  ? l10n.desktopMoviesMarkAllUnwatched
                  : l10n.desktopMoviesMarkAllWatched,
          onPressed: busy ? null : onToggleAllWatched,
        ),
    ];

    return DesktopCinemaHero(
      title: series.title,
      backLabel: l10n.desktopNavMovies,
      onBack: onBack,
      backdropUrl: series.backdropImageUrl,
      posterUrl: series.posterImageUrl,
      badges: badges,
      facts: facts,
      progress: resumeProgress > 0.02 ? resumeProgress : null,
      progressLabel:
          resumeProgress > 0.02 ? '${(resumeProgress * 100).round()}%' : null,
      actions: actions,
    );
  }
}

bool _seriesNotScraped(MovieSeries series) {
  final status = series.metadataStatus.toUpperCase();
  return status.isEmpty || status == 'PENDING' || status == 'FAILED';
}

String _seriesTypeLabel(String rawType, AppLocalizations l10n) {
  return switch (rawType.trim().toUpperCase()) {
    'ANIME' => l10n.videoLibraryTypeAnime,
    'TV' || 'SERIES' => l10n.videoLibraryTypeTvSeries,
    'MOVIE' => l10n.videoLibraryTypeMovie,
    _ => rawType,
  };
}

String _seriesMetadataStatusLabel(String rawStatus, BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return switch (rawStatus.trim().toUpperCase()) {
    'MATCHED' => l10n.videoRedesignStatusMatched,
    'MANUAL' => l10n.videoMetadataStatusManual,
    'PENDING' => l10n.videoRedesignStatusPending,
    'FAILED' => l10n.videoMetadataStatusFailed,
    _ => rawStatus.isEmpty ? '—' : rawStatus,
  };
}

class _SeriesFactsCard extends StatelessWidget {
  const _SeriesFactsCard({
    required this.series,
    required this.seasons,
    required this.episodes,
    this.onOpenFiles,
    this.manageLabel,
    this.manageActions,
  });

  final MovieSeries series;
  final List<MovieSeason> seasons;
  final List<MovieVideoItem> episodes;
  final VoidCallback? onOpenFiles;
  final String? manageLabel;
  final Widget? manageActions;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final preferZh = Localizations.localeOf(
      context,
    ).languageCode.toLowerCase().startsWith('zh');
    final editorial = extractVideoEditorialMeta(
      series.metadata,
      preferZh: preferZh,
    );
    final specs = _aggregateSeriesSpecs(episodes);
    final totalEpisodes =
        episodes.isNotEmpty
            ? episodes.length
            : seasons.fold<int>(
              0,
              (sum, season) => sum + (season.episodeCount ?? 0),
            );
    final availableEpisodes = episodes.where((ep) => ep.available).length;
    final statusLabel = _seriesMetadataStatusLabel(
      series.metadataStatus,
      context,
    );

    final topBadges = <Widget>[
      if (specs.resolutionLabel != null)
        DesktopChip(specs.resolutionLabel!, tone: skin.accent),
      if (specs.videoCodec != null) DesktopChip(specs.videoCodec!),
      if (specs.audioCodec != null) DesktopChip(specs.audioCodec!),
      if (specs.container != null) DesktopChip(specs.container!),
      if (specs.storageSourceKind != null)
        MovieSourceBadge(storageSourceKind: specs.storageSourceKind!),
      DesktopChip(statusLabel),
    ];

    final videoSummary = [
      if (specs.videoCodec != null) specs.videoCodec!,
      if (specs.resolutionDimensions != null) specs.resolutionDimensions!,
      if (specs.container != null) specs.container!,
    ].join(' · ');

    final filesDisplay =
        episodes.isNotEmpty && availableEpisodes != totalEpisodes
            ? '$availableEpisodes / $totalEpisodes'
            : (totalEpisodes > 0
                ? l10n.desktopSeriesEpisodesCount(totalEpisodes)
                : null);

    final visibilityLabel = switch (specs.libraryVisibility) {
      'PUBLIC' || 'MEMBERS' => l10n.videoLibraryVisibilityMembers,
      'SELECTED' => l10n.videoLibraryVisibilitySelected,
      'PRIVATE' => l10n.videoLibraryVisibilityPrivate,
      _ => null,
    };

    final cells = <DesktopCinemaSpecCell>[
      if (videoSummary.isNotEmpty)
        DesktopCinemaSpecCell(label: l10n.videoVideo, value: videoSummary),
      if (specs.audioCodec != null)
        DesktopCinemaSpecCell(label: l10n.videoAudio, value: specs.audioCodec!),
      if (filesDisplay != null)
        DesktopCinemaSpecCell(
          label: l10n.desktopSeriesFiles,
          value: filesDisplay,
          onTap: onOpenFiles,
        ),
      if (specs.librarySourceName != null)
        DesktopCinemaSpecCell(
          label: l10n.desktopMoviesDetailLibrary,
          value: specs.librarySourceName!,
        ),
      if (visibilityLabel != null)
        DesktopCinemaSpecCell(
          label: l10n.desktopMoviesDetailVisibility,
          value: visibilityLabel,
        ),
      DesktopCinemaSpecCell(
        label: l10n.videoScrapeStatus,
        value: editorial.externalSourceLabel ?? statusLabel,
      ),
      if (series.updatedAt != null)
        DesktopCinemaSpecCell(
          label: l10n.readerDetailAdded,
          value: _formatSeriesDate(series.updatedAt!),
        ),
    ];

    return DesktopCinemaSpecsGrid(
      title: l10n.desktopMoviesSpecsArchive,
      badges: topBadges,
      cells: cells,
      manageLabel: manageLabel,
      manageActions: manageActions,
    );
  }
}

class _SeriesAggregatedSpecs {
  const _SeriesAggregatedSpecs({
    this.resolutionLabel,
    this.resolutionDimensions,
    this.videoCodec,
    this.audioCodec,
    this.container,
    this.storageSourceKind,
    this.librarySourceName,
    this.libraryVisibility,
  });

  final String? resolutionLabel;
  final String? resolutionDimensions;
  final String? videoCodec;
  final String? audioCodec;
  final String? container;
  final String? storageSourceKind;
  final String? librarySourceName;
  final String? libraryVisibility;
}

_SeriesAggregatedSpecs _aggregateSeriesSpecs(List<MovieVideoItem> episodes) {
  if (episodes.isEmpty) return const _SeriesAggregatedSpecs();

  String? pickDominant(Iterable<String?> rawValues) {
    final counts = <String, int>{};
    for (final raw in rawValues) {
      final clean = (raw ?? '').trim().toUpperCase();
      if (clean.isEmpty) continue;
      counts[clean] = (counts[clean] ?? 0) + 1;
    }
    if (counts.isEmpty) return null;
    return (counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
        .first
        .key;
  }

  int maxHeight = 0;
  int maxWidth = 0;
  for (final ep in episodes) {
    final h = ep.resolutionHeight ?? 0;
    if (h > maxHeight) {
      maxHeight = h;
      maxWidth = ep.resolutionWidth ?? 0;
    }
  }
  final resolutionLabel =
      maxHeight >= 2160
          ? '4K'
          : maxHeight >= 1080
          ? '1080p'
          : maxHeight > 0
          ? '${maxHeight}p'
          : null;
  final resolutionDimensions =
      maxWidth > 0 && maxHeight > 0 ? '$maxWidth×$maxHeight' : null;

  final firstLibrary =
      episodes
          .map((ep) => (ep.librarySourceName ?? '').trim())
          .where((name) => name.isNotEmpty)
          .firstOrNull;
  final firstVisibility =
      episodes
          .map((ep) => (ep.libraryVisibility ?? '').trim().toUpperCase())
          .where((v) => v.isNotEmpty)
          .firstOrNull;
  final firstStorage =
      episodes
          .map((ep) => ep.storageSourceKind.trim())
          .where((s) => s.isNotEmpty)
          .firstOrNull;

  return _SeriesAggregatedSpecs(
    resolutionLabel: resolutionLabel,
    resolutionDimensions: resolutionDimensions,
    videoCodec: pickDominant(episodes.map((ep) => ep.videoCodec)),
    audioCodec: pickDominant(episodes.map((ep) => ep.audioCodec)),
    container: pickDominant(episodes.map((ep) => ep.containerFormat)),
    storageSourceKind: firstStorage,
    librarySourceName: firstLibrary,
    libraryVisibility: firstVisibility,
  );
}

String _formatSeriesDate(DateTime value) {
  final local = value.toLocal();
  final m = local.month.toString().padLeft(2, '0');
  final d = local.day.toString().padLeft(2, '0');
  return '${local.year}-$m-$d';
}

/// 卡片与详情共用同一剧集编辑器；卡片先补齐演员数据，不复制表单实现。
Future<void> showDesktopSeriesMetadataDialog(
  BuildContext context,
  WidgetRef ref,
  MovieSeries series,
) async {
  final l10n = AppLocalizations.of(context);
  try {
    final detail = await ref.read(movieSeriesDetailProvider(series.id).future);
    if (!context.mounted) return;
    if (!detail.writable) {
      showDesktopToast(
        context,
        l10n.errorForbidden,
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
      return;
    }
    await showDesktopDrawer<void>(
      context,
      width: 520,
      builder:
          (_) => _SeriesEditDialog(series: detail.series, cast: detail.cast),
    );
  } on Object catch (error) {
    if (!context.mounted) return;
    showDesktopToast(
      context,
      failureToast(l10n, l10n.desktopMoviesEditDetails, error),
      kind: DesktopToastKind.error,
      icon: DesktopIcons.info,
    );
  }
}

class _OverviewTab extends ConsumerWidget {
  const _OverviewTab({
    required this.detail,
    required this.onSelectSeason,
    required this.onOpenFiles,
    required this.onPlayEpisode,
  });

  final MovieSeriesDetail detail;
  final ValueChanged<int> onSelectSeason;
  final VoidCallback onOpenFiles;
  final ValueChanged<MovieVideoItem> onPlayEpisode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final series = detail.series;
    final synopsis =
        series.overview?.trim().isNotEmpty == true
            ? series.overview!
            : l10n.desktopMoviesNoMetadataHint;
    final preferZh = Localizations.localeOf(
      context,
    ).languageCode.toLowerCase().startsWith('zh');
    final genres = normalizeVideoGenres(series.genres, preferZh: preferZh);
    final editorial = extractVideoEditorialMeta(
      series.metadata,
      preferZh: preferZh,
    );
    final originalTitle = (series.originalTitle ?? '').trim();
    final showOriginalTitle =
        originalTitle.isNotEmpty &&
        originalTitle.toLowerCase() != series.title.trim().toLowerCase();

    final castPeople = <DesktopCinemaPerson>[
      for (final person in detail.cast.take(16))
        DesktopCinemaPerson(
          name: person.name,
          role: person.character ?? l10n.videoCast,
          imageUrl: person.profilePath,
        ),
    ];
    final mergedCastCount =
        DesktopCinemaCastRail.mergeDuplicates(castPeople).length;
    final coreCrewGroups = groupVideoCrewByRole(
      detail.crew.map(
        (member) => (
          name: member.name,
          job: member.job,
          department: member.department,
        ),
      ),
      preferZh: preferZh,
    );

    final episodes =
        ref.watch(movieSeriesEpisodesProvider(series.id)).asData?.value ??
        const <MovieVideoItem>[];
    final historyList =
        ref.watch(movieSeriesHistoryProvider(series.id)).asData?.value ??
        const <MovieWatchHistory>[];
    final historyByItem = <String, MovieWatchHistory>{
      for (final entry in historyList) entry.videoItemId: entry,
    };
    final playIntent =
        ref.watch(seriesPlayIntentProvider(series.id)).asData?.value;

    final totalEpisodes =
        episodes.isNotEmpty
            ? episodes.length
            : detail.seasons.fold<int>(
              0,
              (sum, season) => sum + (season.episodeCount ?? 0),
            );
    final watchedEpisodes =
        episodes.where((ep) => historyByItem[ep.id]?.completed == true).length;
    final resumeEpisode =
        playIntent?.kind == SeriesPlayIntentKind.resume &&
                playIntent?.videoItemId != null
            ? episodes
                .where((ep) => ep.id == playIntent!.videoItemId)
                .firstOrNull
            : null;
    final showWatchBanner =
        (totalEpisodes > 0 && watchedEpisodes > 0) || resumeEpisode != null;
    final watchFraction =
        totalEpisodes > 0
            ? (watchedEpisodes / totalEpisodes).clamp(0.0, 1.0)
            : 0.0;

    final previewFrames =
        ref.watch(movieSeriesPreviewFramesProvider(series.id)).asData?.value;
    final galleryItems = _buildSeriesGalleryItems(
      series: series,
      previewFrames: previewFrames,
    );

    Widget buildStorySection(double maxTextWidth) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                l10n.videoOverview.toUpperCase(),
                style: DesktopType.eyebrow(skin.text3),
              ),
              for (final genre in genres) DesktopChip(genre),
            ],
          ),
          if (showOriginalTitle || editorial.hasEditorialLine) ...[
            const SizedBox(height: 10),
            DesktopCinemaEditorialMetaLine(
              editorial: editorial,
              originalTitle: showOriginalTitle ? originalTitle : null,
            ),
          ],
          const SizedBox(height: 12),
          _SeriesSynopsis(text: synopsis, maxWidth: maxTextWidth),
          if (showWatchBanner) ...[
            const SizedBox(height: 16),
            DesktopCinemaWatchBanner(
              label:
                  totalEpisodes > 0
                      ? l10n.seriesEpisodesWatchedProgress(
                        watchedEpisodes,
                        totalEpisodes,
                      )
                      : l10n.desktopSeriesContinue,
              sublabel:
                  totalEpisodes > 0
                      ? '${(watchFraction * 100).round()}%'
                      : null,
              fraction: watchFraction,
              actionLabel:
                  resumeEpisode != null
                      ? '${l10n.videoHeroResume} ${l10n.videoEpisodeShortLabel(resumeEpisode.seasonNumber ?? 0, resumeEpisode.episodeNumber ?? 0)}'
                      : null,
              onAction:
                  resumeEpisode != null
                      ? () => onPlayEpisode(resumeEpisode)
                      : null,
            ),
          ],
        ],
      );
    }

    final specsCard = _SeriesFactsCard(
      series: series,
      seasons: detail.seasons,
      episodes: episodes,
      onOpenFiles: onOpenFiles,
      manageLabel: detail.writable ? l10n.desktopFilesManage : null,
      manageActions:
          detail.writable
              ? DesktopSeriesOverviewActions(
                series: series,
                horizontal: true,
                onEdit:
                    () => unawaited(
                      showDesktopDrawer<void>(
                        context,
                        width: 520,
                        builder:
                            (_) => _SeriesEditDialog(
                              series: series,
                              cast: detail.cast,
                            ),
                      ),
                    ),
              )
              : null,
    );

    // 方案 A：全宽纵深编辑流——分集速览、简介+核心主创自洽平齐、剧照画廊、全宽演员表、底部横向规格档案。
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (detail.seasons.isNotEmpty) ...[
          _SeriesOverviewEpisodesStrip(
            seasons: detail.seasons,
            episodes: episodes,
            historyByItem: historyByItem,
            playIntent: playIntent,
            onSelectSeason: onSelectSeason,
            onPlayEpisode: onPlayEpisode,
          ),
          const SizedBox(height: 16),
        ],
        DesktopDetailPanel(
          padding: const EdgeInsets.all(24),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final showSideCrew =
                  coreCrewGroups.isNotEmpty && constraints.maxWidth >= 740;
              if (!showSideCrew) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    buildStorySection(constraints.maxWidth),
                    if (coreCrewGroups.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      Divider(height: 1, color: skin.line),
                      const SizedBox(height: 14),
                      DesktopCinemaCrewGrid(groups: coreCrewGroups),
                    ],
                  ],
                );
              }
              const crewWidth = 272.0;
              const dividerSpace = 41.0;
              final storyWidth = math.max(
                240.0,
                constraints.maxWidth - crewWidth - dividerSpace,
              );
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: buildStorySection(storyWidth)),
                    Container(
                      width: 1,
                      margin: const EdgeInsets.symmetric(horizontal: 20),
                      color: skin.line,
                    ),
                    SizedBox(
                      width: crewWidth,
                      child: DesktopCinemaCrewSidebar(
                        title: l10n.videoCrew,
                        groups: coreCrewGroups,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        if (galleryItems.isNotEmpty) ...[
          const SizedBox(height: 16),
          DesktopDetailPanel(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      l10n.desktopMoviesGallery.toUpperCase(),
                      style: DesktopType.eyebrow(skin.text3),
                    ),
                    const SizedBox(width: 8),
                    DesktopChip('${galleryItems.length}'),
                  ],
                ),
                const SizedBox(height: 14),
                DesktopCinemaGalleryRail(items: galleryItems),
              ],
            ),
          ),
        ],
        if (mergedCastCount > 0) ...[
          const SizedBox(height: 16),
          DesktopDetailPanel(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      l10n.videoCast.toUpperCase(),
                      style: DesktopType.eyebrow(skin.text3),
                    ),
                    const SizedBox(width: 8),
                    DesktopChip('$mergedCastCount'),
                  ],
                ),
                const SizedBox(height: 10),
                DesktopCinemaCastRail(people: castPeople),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        specsCard,
      ],
    );
  }
}

List<DesktopCinemaGalleryItem> _buildSeriesGalleryItems({
  required MovieSeries series,
  required VideoPreviewFrames? previewFrames,
}) {
  final result = <DesktopCinemaGalleryItem>[];
  final seen = <String>{};
  final heroBackdrop = (series.backdropImageUrl ?? '').trim();

  for (final asset in series.assets.values) {
    final url = (asset.url ?? '').trim();
    if (url.isEmpty) continue;
    final type = asset.assetType.trim().toUpperCase();
    if (type != 'SCREENSHOT' && type != 'BACKDROP') continue;
    if (type == 'BACKDROP' && url == heroBackdrop) continue;
    if (seen.add(url)) {
      result.add(DesktopCinemaGalleryItem(url: url));
    }
  }
  if (result.isEmpty && previewFrames != null) {
    for (final frame in previewFrames.frames) {
      final url = frame.url.trim();
      if (url.isEmpty || !seen.add(url)) continue;
      result.add(
        DesktopCinemaGalleryItem(
          url: url,
          timestampLabel: formatPreviewTimestamp(frame.positionSeconds),
        ),
      );
    }
  }
  return result.take(12).toList(growable: false);
}

/// 剧集概览首屏追更分集速览条：
/// - 铺满整行宽展示大尺寸 16:9 剧集卡片，支持鼠标按住横向拖拽与边缘翻页；
/// - 点击分季胶囊可在原地切换预览季（不跳 Tab、不乱跳滚动条），点击「全部剧集」直达剧集分页；
/// - 隐藏无效的「未知时长」，仅展示真实时长、简介摘要与进度状态。
class _SeriesOverviewEpisodesStrip extends StatefulWidget {
  const _SeriesOverviewEpisodesStrip({
    required this.seasons,
    required this.episodes,
    required this.historyByItem,
    required this.playIntent,
    required this.onSelectSeason,
    required this.onPlayEpisode,
  });

  final List<MovieSeason> seasons;
  final List<MovieVideoItem> episodes;
  final Map<String, MovieWatchHistory> historyByItem;
  final SeriesPlayIntent? playIntent;
  final ValueChanged<int> onSelectSeason;
  final ValueChanged<MovieVideoItem> onPlayEpisode;

  @override
  State<_SeriesOverviewEpisodesStrip> createState() =>
      _SeriesOverviewEpisodesStripState();
}

class _SeriesOverviewEpisodesStripState
    extends State<_SeriesOverviewEpisodesStrip> {
  int? _previewSeasonNumber;

  int _resolveActiveSeason() {
    final chosen = _previewSeasonNumber;
    if (chosen != null &&
        widget.seasons.any((season) => season.seasonNumber == chosen)) {
      return chosen;
    }
    return widget.playIntent?.seasonNumber ??
        widget.seasons
            .where((season) => season.seasonNumber > 0)
            .firstOrNull
            ?.seasonNumber ??
        widget.seasons.first.seasonNumber;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final activeSeasonNum = _resolveActiveSeason();
    final previewEpisodes = widget.episodes
        .where((ep) => ep.seasonNumber == activeSeasonNum)
        .toList(growable: false)
      ..sort((a, b) => (a.episodeNumber ?? 0).compareTo(b.episodeNumber ?? 0));

    return DesktopDetailPanel(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      l10n.desktopSeriesEpisodes.toUpperCase(),
                      style: DesktopType.eyebrow(skin.text3),
                    ),
                    for (final season in widget.seasons)
                      _SeasonQuickPill(
                        label: seriesSeasonDisplayLabel(l10n, season),
                        episodeCount: season.episodeCount,
                        selected: season.seasonNumber == activeSeasonNum,
                        interactive: widget.seasons.length > 1,
                        onTap:
                            widget.seasons.length > 1
                                ? () => setState(
                                  () =>
                                      _previewSeasonNumber =
                                          season.seasonNumber,
                                )
                                : null,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              DesktopLink(
                label: l10n.seriesAllEpisodes,
                onPressed: () => widget.onSelectSeason(activeSeasonNum),
              ),
            ],
          ),
          if (previewEpisodes.isNotEmpty) ...[
            const SizedBox(height: 16),
            // 剧集缩略图高 148px，翻页钮定位于 148/2 - 34/2 = 57px，精准居中剧照区域不遮标题。
            DesktopDraggableHorizontalScroll(
              scrollStep: 560,
              arrowTopOffset: 57,
              arrowSize: 34,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < previewEpisodes.length; i++) ...[
                    if (i > 0) const SizedBox(width: 14),
                    _QuickEpisodeCard(
                      episode: previewEpisodes[i],
                      history: widget.historyByItem[previewEpisodes[i].id],
                      isResumeTarget:
                          widget.playIntent?.kind ==
                              SeriesPlayIntentKind.resume &&
                          widget.playIntent?.videoItemId ==
                              previewEpisodes[i].id,
                      onPlay: () => widget.onPlayEpisode(previewEpisodes[i]),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SeasonQuickPill extends StatelessWidget {
  const _SeasonQuickPill({
    required this.label,
    required this.episodeCount,
    required this.selected,
    required this.interactive,
    this.onTap,
  });

  final String label;
  final int? episodeCount;
  final bool selected;
  final bool interactive;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final countText =
        episodeCount != null && episodeCount! > 0
            ? l10n.desktopSeriesEpisodesCount(episodeCount!)
            : null;
    Widget buildBody(bool hovered) {
      return AnimatedContainer(
        duration: DesktopMotion.of(context, DesktopMotion.fast),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color:
              selected
                  ? skin.accentWash(hovered ? 0.22 : 0.16)
                  : (hovered ? skin.raise2 : skin.raise),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color:
                selected
                    ? skin.accent.withValues(alpha: 0.45)
                    : (hovered ? skin.line2 : skin.line),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: DesktopType.chip(selected ? skin.accent : skin.text),
            ),
            if (countText != null) ...[
              Container(
                width: 3,
                height: 3,
                margin: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color:
                      selected
                          ? skin.accent.withValues(alpha: 0.65)
                          : skin.text3,
                ),
              ),
              Text(
                countText,
                style: DesktopType.nano(
                  selected ? skin.accent.withValues(alpha: 0.90) : skin.text3,
                ),
              ),
            ],
          ],
        ),
      );
    }

    if (!interactive || onTap == null) {
      return buildBody(false);
    }
    return DesktopHover(
      cursor: SystemMouseCursors.click,
      builder:
          (context, hovered) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: buildBody(hovered),
          ),
    );
  }
}

class _QuickEpisodeCard extends StatelessWidget {
  const _QuickEpisodeCard({
    required this.episode,
    required this.history,
    required this.isResumeTarget,
    required this.onPlay,
  });

  final MovieVideoItem episode;
  final MovieWatchHistory? history;
  final bool isResumeTarget;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final watched = history?.completed == true;
    final progress =
        history != null && history!.durationSeconds > 0
            ? (history!.positionSeconds / history!.durationSeconds).clamp(
              0.0,
              1.0,
            )
            : 0.0;
    final epNum = episode.episodeNumber ?? 0;
    final title =
        episode.cleanEpisodeTitle ??
        (episode.episodeNumber != null
            ? l10n.videoEpisodeLabel(episode.episodeNumber!)
            : episode.title);
    final hasRealRuntime =
        episode.runtimeSeconds != null && episode.runtimeSeconds! > 0;
    final runtimeLabel = hasRealRuntime ? episode.runtimeText.trim() : null;
    final overview = (episode.overview ?? '').trim();
    final shortCode = l10n.videoEpisodeShortLabel(
      episode.seasonNumber ?? 0,
      epNum,
    );

    return DesktopHover(
      enabled: episode.available,
      cursor: SystemMouseCursors.click,
      builder:
          (context, hovered) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: episode.available ? onPlay : null,
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              width: 264,
              decoration: BoxDecoration(
                color: hovered ? skin.raise2 : skin.raise,
                borderRadius: BorderRadius.circular(14),
              ),
              // 边框必须置于 foregroundDecoration：顶部 16:9 剧照铺满卡片边缘，
              // 放在 decoration 里会被图片像素完全遮挡，导致选中态高亮边框只剩下半截。
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color:
                      isResumeTarget
                          ? skin.accent
                          : hovered
                          ? skin.line2
                          : skin.line,
                  width: isResumeTarget ? 1.5 : 1,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 显式 ClipRect 裁切 16:9 封面区，防止悬停缩放图片溢出到遮罩外或底部白底上。
                  ClipRect(
                    child: SizedBox(
                      height: 148,
                      width: double.infinity,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Positioned.fill(
                            child: AnimatedScale(
                              scale: hovered ? 1.04 : 1.0,
                              duration: DesktopMotion.of(
                                context,
                                DesktopMotion.cardSlide,
                              ),
                              curve: DesktopMotion.ease,
                              child: DesktopCover(
                                url:
                                    episode.backdropImageUrl ??
                                    episode.posterImageUrl,
                                fallbackIcon: DesktopIcons.film,
                                cacheKey: 'desktop-episode-quick:${episode.id}',
                                cacheWidth: 540,
                              ),
                            ),
                          ),
                          // 底部轻暗纱，保证集号与时长角标在亮色剧照上依然清晰锐利。
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            height: 54,
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      DesktopPalette.stageBlack.withValues(
                                        alpha: 0.0,
                                      ),
                                      DesktopPalette.stageBlack.withValues(
                                        alpha: 0.72,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned.fill(
                            child: IgnorePointer(
                              child: AnimatedOpacity(
                                opacity: hovered && episode.available ? 1 : 0,
                                duration: DesktopMotion.of(
                                  context,
                                  DesktopMotion.fast,
                                ),
                                alwaysIncludeSemantics: true,
                                child: ColoredBox(
                                  color: DesktopPalette.stageBlack.withValues(
                                    alpha: 0.34,
                                  ),
                                  child: Center(
                                    child: AnimatedScale(
                                      scale: hovered ? 1.0 : 0.88,
                                      duration: DesktopMotion.of(
                                        context,
                                        DesktopMotion.fast,
                                      ),
                                      curve: DesktopMotion.ease,
                                      child: Container(
                                        width: 42,
                                        height: 42,
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(
                                            alpha: 0.94,
                                          ),
                                          shape: BoxShape.circle,
                                          boxShadow: [
                                            BoxShadow(
                                              color: DesktopPalette.stageBlack
                                                  .withValues(alpha: 0.30),
                                              blurRadius: 14,
                                              offset: const Offset(0, 4),
                                            ),
                                          ],
                                        ),
                                        child: Icon(
                                          DesktopIcons.play,
                                          size: 22,
                                          color: DesktopPalette.stageBlack,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: 10,
                            bottom: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    isResumeTarget
                                        ? skin.accent
                                        : DesktopPalette.stageBlack.withValues(
                                          alpha: 0.68,
                                        ),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'E${epNum.toString().padLeft(2, '0')}',
                                style: DesktopType.nano(
                                  isResumeTarget
                                      ? skin.accentInk
                                      : Colors.white,
                                ),
                              ),
                            ),
                          ),
                          if (runtimeLabel != null && runtimeLabel.isNotEmpty)
                            Positioned(
                              right: 10,
                              bottom: 10,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: DesktopPalette.stageBlack.withValues(
                                    alpha: 0.62,
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  runtimeLabel,
                                  style: DesktopType.nano(Colors.white),
                                ),
                              ),
                            ),
                          if (watched)
                            Positioned(
                              right: 10,
                              top: 10,
                              child: Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: skin.accent,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  DesktopIcons.check,
                                  size: 14,
                                  color: skin.accentInk,
                                ),
                              ),
                            ),
                          if (progress > 0 && !watched)
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: Container(
                                height: 3,
                                color: DesktopPalette.stageBlack.withValues(
                                  alpha: 0.45,
                                ),
                                alignment: Alignment.centerLeft,
                                child: FractionallySizedBox(
                                  widthFactor: progress,
                                  child: ColoredBox(color: skin.accent),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.rowTitle(skin.text),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          overview.isNotEmpty ? overview : shortCode,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.caption(skin.text3),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
    );
  }
}

/// 样例 `.bp-about.clamp`：三行折叠 + accent 链接。
class _SeriesSynopsis extends StatefulWidget {
  const _SeriesSynopsis({required this.text, required this.maxWidth});

  final String text;
  final double maxWidth;

  @override
  State<_SeriesSynopsis> createState() => _SeriesSynopsisState();
}

class _SeriesSynopsisState extends State<_SeriesSynopsis> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final style = DesktopType.detailProse(skin.text2);
    final painter = TextPainter(
      text: TextSpan(text: widget.text, style: style),
      maxLines: 7,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: math.max(120.0, widget.maxWidth));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedSize(
          duration: DesktopMotion.of(context, DesktopMotion.fast),
          curve: DesktopMotion.ease,
          alignment: Alignment.topLeft,
          child: Text(
            widget.text,
            maxLines: _expanded ? null : 7,
            overflow: _expanded ? TextOverflow.visible : TextOverflow.ellipsis,
            style: style,
          ),
        ),
        if (painter.didExceedMaxLines) ...[
          const SizedBox(height: 4),
          DesktopLink(
            label:
                _expanded
                    ? l10n.desktopMoviesShowLess
                    : l10n.desktopMoviesReadMore,
            trailing: false,
            onPressed: () => setState(() => _expanded = !_expanded),
          ),
        ],
      ],
    );
  }
}

class _SeriesEditDialog extends ConsumerStatefulWidget {
  const _SeriesEditDialog({required this.series, required this.cast});

  final MovieSeries series;
  final List<MovieCastMember> cast;

  @override
  ConsumerState<_SeriesEditDialog> createState() => _SeriesEditDialogState();
}

/// 样例 `FilmEditor` 的剧集分支：统一封面控件 + 标题/类型/年份/时长/评分/
/// 演员/简介 + 恢复原始元数据，字段与影片共用一套排版。
class _SeriesEditDialogState extends ConsumerState<_SeriesEditDialog> {
  late final TextEditingController _title = TextEditingController(
    text: widget.series.title,
  );
  late final TextEditingController _genre = TextEditingController(
    text: widget.series.genres.join(', '),
  );
  late final TextEditingController _year = TextEditingController(
    text: widget.series.firstAirDate?.year.toString() ?? '',
  );
  late final TextEditingController _runtime = TextEditingController(
    text: (widget.series.metadata['manualRuntime'] ?? '').toString(),
  );
  late final TextEditingController _rating = TextEditingController(
    text: widget.series.rating?.toStringAsFixed(1) ?? '',
  );
  late final TextEditingController _cast = TextEditingController(
    text: widget.cast.map((member) => member.name).join(', '),
  );
  late final TextEditingController _posterUrl = TextEditingController(
    text: _initialExternalPosterUrl(widget.series),
  );
  late final String _initialPosterUrl = _posterUrl.text;
  late final TextEditingController _overview = TextEditingController(
    text: widget.series.overview ?? '',
  );
  DesktopPickedCover? _pickedPoster;
  bool _clearPoster = false;
  bool _saving = false;
  String? _titleError;
  String? _yearError;
  String? _ratingError;
  String? _posterUrlError;

  bool get _canRestoreOriginal =>
      widget.series.metadata['manualMetadataOriginal'] is Map;

  static String _initialExternalPosterUrl(MovieSeries series) {
    final manual = series.metadata['manualPosterUrl']?.toString().trim();
    if (manual != null && manual.isNotEmpty) {
      return manual;
    }
    final fallback = series.posterUrl?.trim();
    if (series.posterFileId == null &&
        fallback != null &&
        _isHttpUrl(fallback)) {
      return fallback;
    }
    return '';
  }

  static bool _isHttpUrl(String value) {
    if (value.length > 2048) return false;
    final uri = Uri.tryParse(value);
    return uri != null &&
        (uri.scheme.toLowerCase() == 'http' ||
            uri.scheme.toLowerCase() == 'https') &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty;
  }

  @override
  void dispose() {
    _title.dispose();
    _genre.dispose();
    _year.dispose();
    _runtime.dispose();
    _rating.dispose();
    _cast.dispose();
    _posterUrl.dispose();
    _overview.dispose();
    super.dispose();
  }

  List<String> _split(String value) => value
      .split(',')
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty)
      .toList(growable: false);

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final title = _title.text.trim();
    final yearText = _year.text.trim();
    final ratingText = _rating.text.trim();
    final posterUrl = _posterUrl.text.trim();
    final year = int.tryParse(yearText);
    final rating = double.tryParse(ratingText);
    setState(() {
      _titleError = title.isEmpty ? l10n.videoTitleRequired : null;
      _yearError =
          yearText.isNotEmpty &&
                  (!RegExp(r'^\d{4}$').hasMatch(yearText) || year == null)
              ? 'YYYY'
              : null;
      _ratingError =
          ratingText.isNotEmpty &&
                  (rating == null ||
                      !rating.isFinite ||
                      rating < 0 ||
                      rating > 10)
              ? '0.0 – 10.0'
              : null;
      _posterUrlError =
          _pickedPoster == null &&
                  !_clearPoster &&
                  posterUrl.isNotEmpty &&
                  !_isHttpUrl(posterUrl)
              ? l10n.videoMetaPosterUrlInvalid
              : null;
    });
    if (_titleError != null ||
        _yearError != null ||
        _ratingError != null ||
        _posterUrlError != null) {
      return;
    }
    setState(() => _saving = true);
    try {
      final posterUrlChanged = posterUrl != _initialPosterUrl.trim();
      await ref
          .read(movieCenterControllerProvider.notifier)
          .updateSeriesMetadata(
            seriesId: widget.series.id,
            title: title,
            overview: _overview.text.trim(),
            seriesType: widget.series.seriesType,
            firstAirDate:
                year == null
                    ? null
                    : (widget.series.firstAirDate?.year == year
                        ? widget.series.firstAirDate
                        : DateTime(year, DateTime.january, 1)),
            rating: rating,
            genres: _split(_genre.text),
            cast: _split(_cast.text),
            runtime: _runtime.text.trim(),
            posterUrl:
                !_clearPoster && _pickedPoster == null && posterUrlChanged
                    ? posterUrl
                    : null,
            posterBytes: _pickedPoster?.bytes,
            posterFileName: _pickedPoster?.fileName,
            clearPoster: _clearPoster && _pickedPoster == null,
          );
      if (!mounted) return;
      ref.invalidate(movieSeriesDetailProvider(widget.series.id));
      ref.invalidate(movieDashboardProvider);
      showDesktopToast(
        context,
        l10n.videoMetadataSaved,
        kind: DesktopToastKind.success,
        icon: DesktopIcons.check,
      );
      closeDesktopModal(context);
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.desktopMoviesEditDetails, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _restoreOriginal() async {
    if (_saving || !_canRestoreOriginal) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _saving = true);
    try {
      await ref
          .read(movieCenterControllerProvider.notifier)
          .updateSeriesMetadata(
            seriesId: widget.series.id,
            title:
                _title.text.trim().isEmpty
                    ? widget.series.title
                    : _title.text.trim(),
            restoreOriginal: true,
          );
      if (!mounted) return;
      ref.invalidate(movieSeriesDetailProvider(widget.series.id));
      ref.invalidate(movieDashboardProvider);
      showDesktopToast(
        context,
        l10n.readerMetadataRestored,
        kind: DesktopToastKind.success,
        icon: DesktopIcons.undo,
      );
      closeDesktopModal(context);
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.desktopMoviesEditDetails, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    return DesktopDrawerFrame(
      eyebrow: l10n.videoMetaEyebrow,
      title: l10n.videoMetaEditDetails,
      footer: Row(
        children: [
          if (_canRestoreOriginal)
            DesktopButton(
              label: l10n.readerRestoreOriginalMetadata,
              icon: DesktopIcons.undo,
              onPressed: _saving ? null : () => unawaited(_restoreOriginal()),
            ),
          const Spacer(),
          DesktopButton(
            label: l10n.coreCancel,
            onPressed: _saving ? null : () => closeDesktopModal(context),
          ),
          const SizedBox(width: 10),
          DesktopButton(
            label: l10n.videoDetailSave,
            variant: DesktopButtonVariant.primary,
            busy: _saving,
            onPressed: _saving ? null : () => unawaited(_save()),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DesktopCoverField(
            label: l10n.videoMetaFieldPosterUrl,
            shape: DesktopCoverFieldShape.poster,
            previewUrl: widget.series.posterImageUrl,
            fallbackIcon: DesktopIcons.film,
            urlController: _posterUrl,
            pickedCover: _pickedPoster,
            cleared: _clearPoster,
            urlError: _posterUrlError,
            enabled: !_saving,
            onPicked: (picked) {
              setState(() {
                _pickedPoster = picked;
                _clearPoster = false;
                _posterUrlError = null;
              });
            },
            onClear: () {
              setState(() {
                _pickedPoster = null;
                _clearPoster = true;
                _posterUrlError = null;
              });
            },
            onUrlChanged: (_) {
              setState(() {
                _pickedPoster = null;
                _clearPoster = false;
                _posterUrlError = null;
              });
            },
          ),
          const SizedBox(height: 16),
          DesktopTextField(
            controller: _title,
            label: l10n.videoMetaFieldTitle,
            required: true,
            error: _titleError,
            autofocus: true,
            onChanged: (_) => setState(() => _titleError = null),
          ),
          const SizedBox(height: 14),
          DesktopTextField(
            controller: _genre,
            label: l10n.videoMetaFieldGenre,
            hint: l10n.videoMetaCommaSeparated,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                flex: 8,
                child: DesktopTextField(
                  controller: _year,
                  label: l10n.videoMetaFieldYear,
                  hint: '2024',
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  error: _yearError,
                  onChanged: (_) => setState(() => _yearError = null),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                flex: 14,
                child: DesktopTextField(
                  controller: _runtime,
                  label: l10n.videoMetaFieldRuntime,
                  hint: '48m',
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                flex: 8,
                child: DesktopTextField(
                  controller: _rating,
                  label: l10n.videoMetaFieldRating,
                  hint: '8.0',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  error: _ratingError,
                  onChanged: (_) => setState(() => _ratingError = null),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          DesktopTextField(
            controller: _cast,
            label: l10n.videoMetaFieldCast,
            hint: l10n.videoMetaCommaSeparated,
          ),
          const SizedBox(height: 14),
          DesktopTextField(
            controller: _overview,
            label: l10n.videoMetaFieldSynopsis,
            maxLines: 5,
            height: 124,
          ),
          const SizedBox(height: 14),
          Text(
            l10n.videoMetadataScopeNote,
            style: DesktopType.caption(skin.text3),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class _RelatedSeriesRail extends StatelessWidget {
  const _RelatedSeriesRail({required this.items});

  final List<MovieSeries> items;

  @override
  Widget build(BuildContext context) {
    final viewportWidth = MediaQuery.sizeOf(context).width;
    // 次级推荐书架：限定海报宽 138~164px、间距 16px，避免在大屏上被撑成巨幅看板。
    const gap = 16.0;
    const maxCardWidth = 164.0;
    final minimum = (viewportWidth * 0.105).clamp(138.0, 158.0);
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns =
            math
                .max(
                  2,
                  ((constraints.maxWidth + gap) / (minimum + gap)).floor(),
                )
                .toInt();
        final cardWidth = math.min(
          maxCardWidth,
          (constraints.maxWidth - gap * (columns - 1)) / columns,
        );
        final tone = DesktopCanvasTextTone.of(context);
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final series in items)
              SizedBox(
                width: cardWidth,
                child: DesktopHoverLift(
                  onTap:
                      () => desktopPush(context, '/video/series/${series.id}'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AspectRatio(
                        aspectRatio: 2 / 3,
                        child: DesktopCover(
                          url: series.posterImageUrl,
                          fallbackIcon: DesktopIcons.film,
                          cacheKey: 'desktop-related-series:${series.id}',
                          cacheWidth: 360,
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        series.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.dense(
                          tone.text,
                        ).copyWith(shadows: tone.textShadows),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          if (series.firstAirDate != null)
                            '${series.firstAirDate!.year}',
                          ...normalizeVideoGenres(
                            series.genres,
                            preferZh: Localizations.localeOf(
                              context,
                            ).languageCode.toLowerCase().startsWith('zh'),
                          ).take(2),
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.nano(
                          tone.text3,
                        ).copyWith(shadows: tone.textShadows),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
