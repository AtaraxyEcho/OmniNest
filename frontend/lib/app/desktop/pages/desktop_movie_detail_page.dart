import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:omninest/app/desktop/desktop_ambient_hints.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/pages/desktop_movie_detail_actions.dart';
import 'package:omninest/app/desktop/widgets/desktop_cinema_detail_kit.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_detail_kit.dart';
import 'package:omninest/app/desktop/widgets/desktop_error_view.dart';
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
import 'package:omninest/core/utils/file_size_formatter.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/features/tasks/application/task_controller.dart';
import 'package:omninest/features/video/presentation/widgets/movie_source_badge.dart';
import 'package:omninest/features/video/presentation/widgets/subtitle_file_decoder.dart';
import 'package:omninest/features/video/video_dashboard.dart';
import 'package:omninest/platform/file_pick.dart';

/// 桌面影视详情（样例 `FilmDetail`）。
///
/// 样例把详情页直接挂在 `.main` 里，因此这里是工作区内的普通内容页：
/// 标题栏、侧栏、坞和播放条全程在场，圆角英雄区只是页面第一块内容。
/// 数据走模块门面：详情、观看历史、字幕、收藏状态各一个 provider；
/// 播放仍跳既有播放路由，播放器覆盖层另批处理。
class DesktopMovieDetailPage extends ConsumerStatefulWidget {
  const DesktopMovieDetailPage({required this.videoItemId, super.key});

  final String videoItemId;

  @override
  ConsumerState<DesktopMovieDetailPage> createState() =>
      _DesktopMovieDetailPageState();
}

class _DesktopMovieDetailPageState
    extends ConsumerState<DesktopMovieDetailPage> {
  _MovieDetailTab _tab = _MovieDetailTab.overview;
  bool _savingFavorite = false;
  bool _transcoding = false;
  bool _promoting = false;
  String? _selectedVersionId;
  String? _settingDefaultVersionId;
  String? _lastSyncedAmbientCover;

  @override
  void didUpdateWidget(covariant DesktopMovieDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoItemId != widget.videoItemId) {
      _lastSyncedAmbientCover = null;
      _selectedVersionId = null;
      _tab = _MovieDetailTab.overview;
    }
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
    final detail = ref.watch(movieDetailProvider(widget.videoItemId));
    final item = detail.asData?.value;
    if (item == null) {
      if (detail.hasError) {
        return DesktopErrorView(
          message: failureToast(l10n, l10n.videoRedesignDetail, detail.error!),
          onBack:
              () =>
                  exitDetailRoute(context, fallbackRoute: DesktopRoutes.movies),
          onRetry:
              () => ref.invalidate(movieDetailProvider(widget.videoItemId)),
        );
      }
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
              width: 260,
              height: 38,
              radius: 10,
              index: 1,
            ),
            const SizedBox(height: 20),
            const DesktopSkeletonRows(count: 4, avatar: false),
          ],
        ),
      );
    }
    _syncAmbientCover(item.backdropImageUrl ?? item.posterImageUrl);
    final versions =
        ref.watch(movieVersionsProvider(item.id)).asData?.value ??
        const <MovieVideoItem>[];
    final activeItem =
        _selectedVersionId != null
            ? versions.where((v) => v.id == _selectedVersionId).firstOrNull ??
                item
            : item;
    final history =
        _selectedVersionId != null
            ? ref.watch(movieItemHistoryProvider(activeItem.id)).asData?.value
            : (ref
                    .watch(movieItemHistoryProvider(activeItem.id))
                    .asData
                    ?.value ??
                ref
                    .watch(movieItemHistoryProvider(widget.videoItemId))
                    .asData
                    ?.value);
    final favorite =
        ref
            .watch(videoFavoriteStatusProvider(widget.videoItemId))
            .asData
            ?.value ??
        false;
    final watched = history?.completed ?? false;
    final watchlistItems = ref.watch(movieWatchlistProvider);
    final watchlisted = watchlistItems.any(
      (candidate) => candidate.id == item.id,
    );
    final engagementState = ref.watch(movieDetailActionProvider);
    final dashboard = ref.watch(movieDashboardProvider).asData?.value;
    final seenWorkKeys = <String>{};
    final related = <MovieVideoItem>[
      for (final candidate in [
        ...?dashboard?.recentlyAdded,
        ...?dashboard?.continueWatching.map(_resumeAsItem),
      ])
        if (candidate.id != item.id &&
            (candidate.seriesId == null ||
                candidate.seriesId != item.seriesId) &&
            (candidate.genres.any(item.genres.contains) ||
                candidate.mediaType == item.mediaType) &&
            seenWorkKeys.add(
              candidate.seriesId ?? candidate.movieId ?? candidate.id,
            ))
          candidate,
    ].take(8).toList(growable: false);

    return DesktopScrollTopFade(
      child: SingleChildScrollView(
        child: DesktopPage(
          maxWidth: DesktopMetrics.filmDetailMaxWidthFor(
            MediaQuery.sizeOf(context).width,
          ),
          // 样例 `.film-page { padding-top: 14px }` + `.fd-hero { margin: 6px 0 22px }`。
          topPadding: DesktopMetrics.pageTopPaddingCompact,
          children: [
            const SizedBox(height: 6),
            _Hero(
              item: activeItem,
              versions: versions,
              history: history,
              favorite: favorite,
              watched: watched,
              watchlisted: watchlisted,
              saving: _savingFavorite,
              engaging: engagementState.engaging,
              onBack: () => exitDetailRoute(context, fallbackRoute: '/video'),
              onPlay:
                  () => desktopPush(
                    context,
                    DesktopRoutes.moviePlay(activeItem.id),
                  ),
              onFromStart:
                  () => desktopPush(
                    context,
                    DesktopRoutes.moviePlay(activeItem.id, fromStart: true),
                  ),
              onSelectVersion:
                  (versionId) => setState(() => _selectedVersionId = versionId),
              onToggleFavorite: () => _toggleFavorite(item, favorite),
              onToggleWatched: () => _toggleWatched(activeItem, history),
              onToggleWatchlist: () => _toggleWatchlist(item),
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: DesktopSeg<_MovieDetailTab>(
                options: _MovieDetailTab.values,
                value: _tab,
                onChanged: (value) => setState(() => _tab = value),
                labelOf:
                    (value) => switch (value) {
                      _MovieDetailTab.overview => l10n.videoDetailTabOverview,
                      _MovieDetailTab.files => l10n.videoDetailTabFiles,
                      _MovieDetailTab.subtitles => l10n.desktopSeriesSubtitles,
                    },
              ),
            ),
            const SizedBox(height: 20),
            DesktopTabTransition(
              tabIndex: _tab.index,
              minHeight: 380,
              child: KeyedSubtree(
                key: ValueKey(_tab),
                child: switch (_tab) {
                  _MovieDetailTab.overview => _Overview(
                    item: activeItem,
                    history: history,
                    watched: watched,
                    onOpenFiles:
                        () => setState(() => _tab = _MovieDetailTab.files),
                    onOpenSubtitles:
                        () => setState(() => _tab = _MovieDetailTab.subtitles),
                  ),
                  _MovieDetailTab.files => _MovieFilesTab(
                    item: item,
                    activeVersionId: activeItem.id,
                    originalVersionIds: {
                      for (final version in versions) version.id,
                    },
                    settingDefaultVersionId: _settingDefaultVersionId,
                    transcoding: _transcoding,
                    promoting: _promoting,
                    onSelectVersion:
                        (versionId) =>
                            setState(() => _selectedVersionId = versionId),
                    onPlayFile:
                        (fileVideoItemId) => desktopPush(
                          context,
                          DesktopRoutes.moviePlay(fileVideoItemId),
                        ),
                    onSetDefaultVersion:
                        (versionId) => _setDefaultVersion(item, versionId),
                    onTranscode: () => _queueTranscode(activeItem),
                    onPromote: () => _promoteExternal(activeItem),
                  ),
                  _MovieDetailTab.subtitles => _Subtitles(
                    videoItemId: activeItem.id,
                  ),
                },
              ),
            ),
            if (related.isNotEmpty) ...[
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
              _RelatedRail(items: related),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _toggleFavorite(MovieVideoItem item, bool favorite) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _savingFavorite = true);
    try {
      await ref
          .read(movieCenterControllerProvider.notifier)
          .toggleFavorite(item, favorite: !favorite);
      if (!mounted) {
        return;
      }
      ref.invalidate(videoFavoriteStatusProvider(item.id));
      showDesktopToast(
        context,
        favorite ? l10n.favoriteRemoved : l10n.favoriteAdded,
        kind: favorite ? DesktopToastKind.info : DesktopToastKind.success,
        icon: DesktopIcons.heart,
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
      if (mounted) {
        setState(() => _savingFavorite = false);
      }
    }
  }

  Future<void> _toggleWatched(
    MovieVideoItem item,
    MovieWatchHistory? history,
  ) async {
    final l10n = AppLocalizations.of(context);
    final watched = history?.completed ?? false;
    final historyDuration = history?.durationSeconds ?? 0;
    final durationSeconds =
        historyDuration > 0 ? historyDuration : (item.runtimeSeconds ?? 0);
    try {
      final completed = await ref
          .read(movieDetailActionProvider.notifier)
          .engage(
            () => ref
                .read(movieEngagementActionsProvider)
                .setWatched(
                  videoItemId: item.id,
                  watched: !watched,
                  durationSeconds: durationSeconds,
                ),
          );
      if (!mounted || !completed) {
        return;
      }
      ref.invalidate(movieItemHistoryProvider(item.id));
      if (item.id != widget.videoItemId) {
        ref.invalidate(movieItemHistoryProvider(widget.videoItemId));
      }
      ref.invalidate(movieDashboardProvider);
      ref.invalidate(movieCenterControllerProvider);
      showDesktopToast(
        context,
        watched
            ? l10n.desktopMoviesMarkedUnwatched(item.title)
            : l10n.desktopMoviesMarkedWatched(item.title),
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
    }
  }

  Future<void> _toggleWatchlist(MovieVideoItem item) async {
    final l10n = AppLocalizations.of(context);
    bool? added;
    try {
      final completed = await ref
          .read(movieDetailActionProvider.notifier)
          .engage(() async {
            added = await ref
                .read(movieWatchlistProvider.notifier)
                .toggle(item);
          });
      if (!mounted || !completed || added == null) {
        return;
      }
      showDesktopToast(
        context,
        added!
            ? l10n.desktopMoviesAddedWatchlist
            : l10n.desktopMoviesRemovedWatchlist,
        kind: added! ? DesktopToastKind.success : DesktopToastKind.info,
        icon: added! ? DesktopIcons.check : DesktopIcons.trash,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.desktopMoviesWatchlist, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    }
  }

  Future<void> _promoteExternal(MovieVideoItem item) async {
    if (_promoting) return;
    final l10n = AppLocalizations.of(context);
    final permissions =
        ref.read(authSessionProvider).value?.user?.permissions ??
        const <String>{};
    final mode = resolveExternalPromoteMode(item, permissions);
    setState(() => _promoting = true);
    try {
      await ref
          .read(movieDetailBackendActionsProvider)
          .promoteExternalVideo(item.id, mode: mode);
      if (!mounted) return;
      ref.invalidate(activeTaskSummaryProvider);
      showDesktopToast(
        context,
        l10n.videoPromoteQueued,
        kind: DesktopToastKind.success,
        icon: DesktopIcons.check,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(
            l10n,
            externalPromoteActionLabel(l10n, item, permissions),
            error,
          ),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    } finally {
      if (mounted) setState(() => _promoting = false);
    }
  }

  Future<void> _queueTranscode(MovieVideoItem item) async {
    if (_transcoding) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _transcoding = true);
    try {
      await ref
          .read(movieSeriesBackendActionsProvider)
          .createTranscodeTask(item.id);
      if (!mounted) return;
      ref.invalidate(movieItemFilesProvider(item.id));
      ref.invalidate(activeTaskSummaryProvider);
      final container = ProviderScope.containerOf(context, listen: false);
      showDesktopToast(
        context,
        l10n.desktopMoviesTranscodeQueued,
        kind: DesktopToastKind.success,
        icon: DesktopIcons.check,
        actionLabel: l10n.desktopBackgroundTasks,
        onAction:
            () => container
                .read(desktopShellProvider.notifier)
                .setPanel(DesktopPanel.tasks),
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.videoTranscode, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    } finally {
      if (mounted) setState(() => _transcoding = false);
    }
  }

  Future<void> _setDefaultVersion(MovieVideoItem item, String versionId) async {
    if (_settingDefaultVersionId != null) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _settingDefaultVersionId = versionId);
    try {
      await ref
          .read(movieMediaPresentationActionsProvider)
          .setDefaultVersion(versionId);
      if (!mounted) return;
      setState(() => _selectedVersionId = versionId);
      ref.invalidate(movieItemFilesProvider(item.id));
      ref.invalidate(movieVersionsProvider(item.id));
      ref.invalidate(movieDetailProvider(widget.videoItemId));
      showDesktopToast(
        context,
        l10n.desktopMoviesDefaultVersionUpdated,
        kind: DesktopToastKind.success,
        icon: DesktopIcons.check,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.desktopMoviesSetDefaultVersion, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    } finally {
      if (mounted) setState(() => _settingDefaultVersionId = null);
    }
  }
}

MovieVideoItem _resumeAsItem(MovieContinueWatching entry) => MovieVideoItem(
  id: entry.id,
  fileNodeId: '',
  mediaType: entry.mediaType ?? '',
  title: entry.title,
  metadataStatus: '',
  nfoStatus: '',
  updatedAt: null,
  metadata: const {},
  posterUrl: entry.posterUrl,
);

/// 影院级沉浸剧照顶幕：剧照舒展羽化融入画布，单行刊头聚合核心元数据，
/// 彻底去除重复的五格统计条与右下角歪斜海报。
class _Hero extends StatelessWidget {
  const _Hero({
    required this.item,
    required this.versions,
    required this.history,
    required this.favorite,
    required this.watched,
    required this.watchlisted,
    required this.saving,
    required this.engaging,
    required this.onBack,
    required this.onPlay,
    required this.onFromStart,
    required this.onSelectVersion,
    required this.onToggleFavorite,
    required this.onToggleWatched,
    required this.onToggleWatchlist,
  });

  final MovieVideoItem item;
  final List<MovieVideoItem> versions;
  final MovieWatchHistory? history;
  final bool favorite;
  final bool watched;
  final bool watchlisted;
  final bool saving;
  final bool engaging;
  final VoidCallback onBack;
  final VoidCallback onPlay;
  final VoidCallback onFromStart;
  final ValueChanged<String> onSelectVersion;
  final VoidCallback onToggleFavorite;
  final VoidCallback onToggleWatched;
  final VoidCallback onToggleWatchlist;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final progress = watched ? 0.0 : _progress(history);
    final inProgress = progress > 0.02 && progress < 0.98;
    final resumeLabel = inProgress ? l10n.videoHeroResume : l10n.videoPlay;

    final badges = <Widget>[
      if (item.resolutionHeight != null && item.resolutionHeight! > 0)
        DesktopChip(_qualityLabel(item, l10n), solid: true),
      DesktopChip(_kindLabel(item, l10n), tone: Colors.white),
      if (watched)
        DesktopChip(
          l10n.videoWatched,
          icon: DesktopIcons.check,
          tone: Colors.white,
        ),
      if (_notScraped(item))
        DesktopChip(l10n.desktopMoviesNotScraped, tone: DesktopPalette.warn),
    ];

    final runtime = _formatRuntime(item.runtimeSeconds);
    final facts = <DesktopCinemaFact>[
      if (item.rating != null)
        DesktopCinemaFact(
          '★ ${item.rating!.toStringAsFixed(1)}',
          highlight: true,
        ),
      if (item.releaseDate != null)
        DesktopCinemaFact('${item.releaseDate!.year}'),
      if (runtime != '—') DesktopCinemaFact(runtime),
      if ((item.contentRating ?? '').trim().isNotEmpty)
        DesktopCinemaFact(item.contentRating!.trim()),
    ];

    final actions = <Widget>[
      DesktopButton(
        label: resumeLabel,
        icon: DesktopIcons.play,
        variant: DesktopButtonVariant.primary,
        large: true,
        onPressed: onPlay,
      ),
      if (inProgress)
        DesktopButton(
          label: l10n.desktopMoviesFromStart,
          variant: DesktopButtonVariant.glass,
          large: true,
          onPressed: onFromStart,
        ),
      if (versions.length > 1)
        _HeroVersionPicker(
          activeItem: item,
          versions: versions,
          onSelect: onSelectVersion,
        ),
      DesktopButton.iconOnly(
        icon: favorite ? DesktopIcons.heartFilled : DesktopIcons.heart,
        variant: DesktopButtonVariant.glass,
        large: true,
        foregroundOverride:
            favorite ? DesktopPalette.likedImmersive : skin.onStage,
        tooltip: l10n.videoFavorite,
        onPressed: saving ? null : onToggleFavorite,
      ),
      DesktopButton.iconOnly(
        icon: DesktopIcons.check,
        variant: DesktopButtonVariant.glass,
        large: true,
        active: watched,
        tooltip:
            watched
                ? l10n.desktopMoviesMarkUnwatched
                : l10n.desktopMoviesMarkWatched,
        onPressed: engaging ? null : onToggleWatched,
      ),
      DesktopButton.iconOnly(
        icon: watchlisted ? DesktopIcons.bookmarkFilled : DesktopIcons.bookmark,
        variant: DesktopButtonVariant.glass,
        large: true,
        active: watchlisted,
        tooltip:
            watchlisted
                ? l10n.desktopMoviesRemoveWatchlist
                : l10n.desktopMoviesAddWatchlist,
        onPressed: engaging ? null : onToggleWatchlist,
      ),
    ];

    return DesktopCinemaHero(
      title: item.title,
      backLabel: l10n.desktopNavMovies,
      onBack: onBack,
      backdropUrl: item.backdropImageUrl,
      posterUrl: item.posterImageUrl,
      badges: badges,
      tagline: item.tagline,
      facts: facts,
      progress: inProgress ? progress : null,
      progressLabel:
          inProgress
              ? '${(progress * 100).round()}% · ${l10n.videoHeroMinutesLeft(_remainingMinutes(item, progress))}'
              : null,
      actions: actions,
    );
  }
}

String _qualityLabel(MovieVideoItem item, AppLocalizations l10n) {
  final height = item.resolutionHeight;
  if (height == null || height <= 0) return l10n.desktopMoviesQuality;
  final resolution =
      height >= 2160
          ? '4K'
          : height >= 1080
          ? '1080p'
          : '${height}p';
  final hdr = item.metadata['hdr']?.toString().toUpperCase() ?? '';
  if (hdr.contains('HDR10')) return '$resolution · HDR10';
  if (hdr.contains('HDR')) return '$resolution · HDR';
  return resolution;
}

String _kindLabel(MovieVideoItem item, AppLocalizations l10n) {
  return switch (item.mediaType.toUpperCase()) {
    'MOVIE' => l10n.videoLibraryTypeMovie,
    'ANIME' => l10n.videoLibraryTypeAnime,
    'SERIES' => l10n.videoLibraryTypeTvSeries,
    _ => l10n.videoSectionMovies,
  };
}

int _remainingMinutes(MovieVideoItem item, double progress) {
  final seconds = item.runtimeSeconds ?? 0;
  return ((1 - progress) * seconds / 60).round();
}

double _progress(MovieWatchHistory? history) {
  if (history == null || history.durationSeconds <= 0) {
    return 0;
  }
  return (history.positionSeconds / history.durationSeconds).clamp(0.0, 1.0);
}

String _formatRuntime(int? seconds) {
  if (seconds == null || seconds <= 0) {
    return '—';
  }
  final duration = Duration(seconds: seconds);
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60);
  return hours > 0 ? '${hours}h ${minutes}m' : '${minutes}m';
}

/// 样例 `scraped=false` 的徽章口径：只有已匹配或手动维护过的条目算已完成刮削。
bool _notScraped(MovieVideoItem item) {
  final status = item.metadataStatus.toUpperCase();
  return status.isEmpty || status == 'PENDING' || status == 'FAILED';
}

enum _MovieDetailTab { overview, files, subtitles }

class _Overview extends ConsumerStatefulWidget {
  const _Overview({
    required this.item,
    required this.history,
    required this.watched,
    required this.onOpenFiles,
    required this.onOpenSubtitles,
  });

  final MovieVideoItem item;
  final MovieWatchHistory? history;
  final bool watched;
  final VoidCallback onOpenFiles;
  final VoidCallback onOpenSubtitles;

  @override
  ConsumerState<_Overview> createState() => _OverviewState();
}

class _OverviewState extends ConsumerState<_Overview> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final preferZh = Localizations.localeOf(
      context,
    ).languageCode.toLowerCase().startsWith('zh');
    final genres = normalizeVideoGenres(item.genres, preferZh: preferZh);
    final editorial = extractVideoEditorialMeta(
      item.metadata,
      preferZh: preferZh,
    );
    final originalTitle = (item.originalTitle ?? '').trim();
    final showOriginalTitle =
        originalTitle.isNotEmpty &&
        originalTitle.toLowerCase() != item.title.trim().toLowerCase();
    final scraped = !_notScraped(item);
    final synopsis =
        item.overview?.trim().isNotEmpty == true
            ? item.overview!.trim()
            : (scraped
                ? l10n.desktopMoviesNoOverview
                : l10n.desktopMoviesNoMetadataHint);
    final tagline = (item.tagline ?? '').trim();
    final progress = widget.watched ? 1.0 : _progress(widget.history);
    final hasWatchProgress = widget.watched || progress > 0.02;

    final castPeople = _buildMovieCastPeople(item, l10n);
    final mergedCastCount =
        DesktopCinemaCastRail.mergeDuplicates(castPeople).length;
    final coreCrewGroups = groupVideoCrewByRole(
      item.crewMembers.map(
        (member) => (
          name: member.name,
          job: member.job,
          department: member.department,
        ),
      ),
      preferZh: preferZh,
    );

    final assets =
        ref.watch(movieItemAssetsProvider(item.id)).asData?.value ??
        const <MovieContentAsset>[];
    final previewFrames =
        ref.watch(movieItemPreviewFramesProvider(item.id)).asData?.value;
    final galleryItems = _buildMovieGalleryItems(
      item: item,
      assets: assets,
      previewFrames: previewFrames,
    );

    Widget buildStorySection(double maxTextWidth) {
      final style = DesktopType.detailProse(skin.text2);
      final painter = TextPainter(
        text: TextSpan(text: synopsis, style: style),
        maxLines: 7,
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: math.max(120.0, maxTextWidth));
      final canExpand = scraped && painter.didExceedMaxLines;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                l10n.videoOverviewLabel.toUpperCase(),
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
          if (tagline.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.only(left: 12),
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(color: skin.accent, width: 2.5),
                ),
              ),
              child: Text(tagline, style: DesktopType.quote(skin.text)),
            ),
          ],
          const SizedBox(height: 12),
          AnimatedSize(
            duration: DesktopMotion.of(context, DesktopMotion.fast),
            curve: DesktopMotion.ease,
            alignment: Alignment.topLeft,
            child: Text(
              synopsis,
              maxLines: _expanded ? null : 7,
              overflow:
                  _expanded ? TextOverflow.visible : TextOverflow.ellipsis,
              style: style,
            ),
          ),
          if (canExpand) ...[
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
          if (hasWatchProgress) ...[
            const SizedBox(height: 16),
            DesktopCinemaWatchBanner(
              label:
                  widget.watched
                      ? l10n.videoWatched
                      : '${(progress * 100).round()}%',
              sublabel:
                  widget.watched
                      ? null
                      : l10n.videoHeroMinutesLeft(
                        _remainingMinutes(item, progress),
                      ),
              fraction: progress,
            ),
          ],
        ],
      );
    }

    // 方案 A：全宽纵深编辑流——简介+核心主创自洽平齐、剧照画廊、全宽演员表、底部横向规格档案，
    // 彻底消除旧版左右 66/34 双栏的高度博弈与下方大片空白。
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
        _SpecCard(
          item: item,
          showActions: item.writable,
          onOpenFiles: widget.onOpenFiles,
          onOpenSubtitles: widget.onOpenSubtitles,
        ),
      ],
    );
  }
}

List<DesktopCinemaGalleryItem> _buildMovieGalleryItems({
  required MovieVideoItem item,
  required List<MovieContentAsset> assets,
  required VideoPreviewFrames? previewFrames,
}) {
  final result = <DesktopCinemaGalleryItem>[];
  final seen = <String>{};
  final heroBackdrop = (item.backdropImageUrl ?? '').trim();

  for (final asset in assets) {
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

class _HeroVersionPicker extends StatelessWidget {
  const _HeroVersionPicker({
    required this.activeItem,
    required this.versions,
    required this.onSelect,
  });

  final MovieVideoItem activeItem;
  final List<MovieVideoItem> versions;
  final ValueChanged<String> onSelect;

  String _versionTitle(MovieVideoItem version, AppLocalizations l10n) {
    final label = (version.versionLabel ?? '').trim();
    final quality =
        version.resolutionHeight != null && version.resolutionHeight! > 0
            ? _qualityLabel(version, l10n)
            : '';
    final codec = (version.videoCodec ?? '').trim().toUpperCase();
    final parts = <String>[
      if (label.isNotEmpty)
        label
      else if (quality.isNotEmpty)
        quality
      else
        l10n.videoDefaultVersion,
      if (codec.isNotEmpty && !label.toUpperCase().contains(codec)) codec,
    ];
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    return PopupMenuButton<String>(
      tooltip: l10n.videoSelectVersion,
      color: skin.pop,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: skin.line2),
      ),
      onSelected: onSelect,
      itemBuilder:
          (context) => [
            for (final version in versions)
              PopupMenuItem<String>(
                value: version.id,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      version.id == activeItem.id
                          ? DesktopIcons.check
                          : DesktopIcons.film,
                      size: 15,
                      color:
                          version.id == activeItem.id
                              ? skin.accent
                              : skin.text3,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _versionTitle(version, l10n),
                      style: DesktopType.dense(
                        version.id == activeItem.id ? skin.accent : skin.text,
                      ),
                    ),
                    if (version.isDefaultVersion) ...[
                      const SizedBox(width: 8),
                      DesktopChip(l10n.videoDefaultVersion, tone: skin.accent),
                    ],
                  ],
                ),
              ),
          ],
      child: IgnorePointer(
        child: DesktopButton(
          label: _versionTitle(activeItem, l10n),
          icon: DesktopIcons.film,
          variant: DesktopButtonVariant.glass,
          large: true,
          onPressed: () {},
        ),
      ),
    );
  }
}

List<DesktopCinemaPerson> _buildMovieCastPeople(
  MovieVideoItem item,
  AppLocalizations l10n,
) {
  return <DesktopCinemaPerson>[
    for (var index = 0; index < item.castMembers.length && index < 16; index++)
      DesktopCinemaPerson(
        name: item.castMembers[index].name,
        role:
            item.castMembers[index].character?.trim().isNotEmpty == true
                ? item.castMembers[index].character!.trim()
                : (index == 0
                    ? l10n.desktopMoviesLead
                    : l10n.desktopMoviesCastMember),
        imageUrl: item.castMembers[index].profilePath,
      ),
  ];
}

class _MovieFilesTab extends ConsumerWidget {
  const _MovieFilesTab({
    required this.item,
    required this.activeVersionId,
    required this.originalVersionIds,
    required this.settingDefaultVersionId,
    required this.transcoding,
    required this.promoting,
    required this.onSelectVersion,
    required this.onPlayFile,
    required this.onSetDefaultVersion,
    required this.onTranscode,
    required this.onPromote,
  });

  final MovieVideoItem item;
  final String activeVersionId;
  final Set<String> originalVersionIds;
  final String? settingDefaultVersionId;
  final bool transcoding;
  final bool promoting;
  final ValueChanged<String> onSelectVersion;
  final ValueChanged<String> onPlayFile;
  final ValueChanged<String> onSetDefaultVersion;
  final VoidCallback onTranscode;
  final VoidCallback onPromote;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final permissions =
        ref.watch(authSessionProvider).value?.user?.permissions ??
        const <String>{};
    final files = ref.watch(movieItemFilesProvider(item.id));
    return files.when(
      loading: () => const DesktopSkeletonRows(count: 3, avatar: false),
      error:
          (error, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                failureToast(l10n, l10n.desktopMoviesFileUnavailable, error),
                style: DesktopType.caption(skin.bad),
              ),
              const SizedBox(height: 10),
              DesktopButton(
                label: l10n.commonRetry,
                icon: DesktopIcons.retry,
                variant: DesktopButtonVariant.soft,
                onPressed:
                    () => ref.invalidate(movieItemFilesProvider(item.id)),
              ),
            ],
          ),
      data: (result) {
        if (result.files.isEmpty) {
          return DesktopDetailPanel(
            padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 24),
            child: DesktopEmpty(
              icon: DesktopIcons.folder,
              message: l10n.desktopSeriesFilesEmpty,
              actionLabel: null,
            ),
          );
        }
        final totalBytes = result.files.fold<int>(
          0,
          (sum, file) => sum + file.sizeBytes,
        );
        return DesktopDetailPanel(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.videoDetailTabFiles.toUpperCase(),
                        style: DesktopType.eyebrow(skin.text3),
                      ),
                      const SizedBox(width: 10),
                      DesktopChip('${result.files.length}'),
                      if (totalBytes > 0) ...[
                        const SizedBox(width: 8),
                        Text(
                          formatFileSize(totalBytes),
                          style: DesktopType.numeric(skin.text2),
                        ),
                      ],
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.videoInfoStorageSource,
                        style: DesktopType.caption(skin.text3),
                      ),
                      const SizedBox(width: 8),
                      MovieSourceBadge(
                        storageSourceKind: item.storageSourceKind,
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              for (var index = 0; index < result.files.length; index++)
                Padding(
                  padding: EdgeInsets.only(
                    bottom: index == result.files.length - 1 ? 0 : 10,
                  ),
                  child: _MovieFileRow(
                    file: result.files[index],
                    selected:
                        result.files[index].videoItemId == activeVersionId,
                    canSetDefault:
                        item.writable &&
                        !result.files[index].primary &&
                        (originalVersionIds.isEmpty ||
                            originalVersionIds.contains(
                              result.files[index].videoItemId,
                            )),
                    settingDefault:
                        settingDefaultVersionId ==
                        result.files[index].videoItemId,
                    anyBusy: settingDefaultVersionId != null,
                    onSelect:
                        () => onSelectVersion(result.files[index].videoItemId),
                    onPlay: () => onPlayFile(result.files[index].videoItemId),
                    onSetDefault:
                        () => onSetDefaultVersion(
                          result.files[index].videoItemId,
                        ),
                  ),
                ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: skin.raise,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: skin.line),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final actionTitle =
                        item.isExternalSource
                            ? l10n.videoInfoStorageSource
                            : l10n.desktopMoviesTranscoding;
                    final switchControl =
                        item.isExternalSource
                            ? DesktopButton(
                              label: externalPromoteActionLabel(
                                l10n,
                                item,
                                permissions,
                              ),
                              icon: DesktopIcons.cloud,
                              variant: DesktopButtonVariant.soft,
                              busy: promoting,
                              onPressed: promoting ? null : onPromote,
                            )
                            : result.transcodingEnabled
                            ? DesktopButton(
                              label: l10n.videoTranscode,
                              icon: DesktopIcons.film,
                              variant: DesktopButtonVariant.soft,
                              busy: transcoding,
                              onPressed: transcoding ? null : onTranscode,
                            )
                            : DesktopChip(
                              l10n.desktopMoviesTranscodeAdminManaged,
                            );
                    final description = Text(
                      item.isExternalSource
                          ? l10n.videoExternalTranscodeHint
                          : result.transcodingEnabled
                          ? l10n.desktopMoviesTranscodingEnabledDescription
                          : l10n.desktopMoviesTranscodingDisabledDescription,
                      style: DesktopType.caption(skin.text3),
                    );
                    final leadingIcon = Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: skin.raise2,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        item.isExternalSource
                            ? DesktopIcons.cloud
                            : DesktopIcons.film,
                        size: 18,
                        color: skin.text2,
                      ),
                    );
                    if (constraints.maxWidth < 560) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              leadingIcon,
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  actionTitle,
                                  style: DesktopType.rowTitle(skin.text),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          description,
                          const SizedBox(height: 12),
                          switchControl,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        leadingIcon,
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                actionTitle,
                                style: DesktopType.rowTitle(skin.text),
                              ),
                              const SizedBox(height: 4),
                              description,
                            ],
                          ),
                        ),
                        const SizedBox(width: 20),
                        switchControl,
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MovieFileRow extends StatelessWidget {
  const _MovieFileRow({
    required this.file,
    required this.selected,
    required this.canSetDefault,
    required this.settingDefault,
    required this.anyBusy,
    required this.onSelect,
    required this.onPlay,
    required this.onSetDefault,
  });

  final MovieVideoFile file;
  final bool selected;
  final bool canSetDefault;
  final bool settingDefault;
  final bool anyBusy;
  final VoidCallback onSelect;
  final VoidCallback onPlay;
  final VoidCallback onSetDefault;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final resolution =
        file.resolutionWidth != null && file.resolutionHeight != null
            ? '${file.resolutionWidth}×${file.resolutionHeight}'
            : null;
    final containerBadge =
        (file.containerFormat ?? '').trim().isNotEmpty
            ? file.containerFormat!.trim().toUpperCase()
            : 'VID';
    final badges = <Widget>[
      DesktopChip(
        file.primary
            ? l10n.videoDefaultVersion
            : l10n.desktopMoviesAlternateFile,
        tone: file.primary ? skin.accent : null,
      ),
      if (resolution != null) DesktopChip(resolution),
      if ((file.videoCodec ?? '').trim().isNotEmpty)
        DesktopChip(file.videoCodec!.trim().toUpperCase()),
      if ((file.audioCodec ?? '').trim().isNotEmpty)
        DesktopChip(file.audioCodec!.trim().toUpperCase()),
      if ((file.versionLabel ?? '').trim().isNotEmpty)
        DesktopChip(file.versionLabel!.trim()),
    ];
    return DesktopHover(
      cursor: SystemMouseCursors.click,
      builder:
          (context, hovered) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onSelect,
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                color: hovered ? skin.raise2 : skin.raise,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color:
                      selected || file.primary
                          ? skin.accent.withValues(alpha: hovered ? 0.56 : 0.34)
                          : (hovered ? skin.line2 : skin.line),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color:
                          selected || file.primary
                              ? skin.accentWash(0.14)
                              : skin.raise2,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      containerBadge.length > 4
                          ? containerBadge.substring(0, 4)
                          : containerBadge,
                      style: DesktopType.mono(
                        selected || file.primary ? skin.accent : skin.text2,
                      ).copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          file.fileName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.rowTitle(skin.text),
                        ),
                        const SizedBox(height: 8),
                        Wrap(spacing: 6, runSpacing: 6, children: badges),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    formatFileSize(file.sizeBytes),
                    style: DesktopType.numeric(skin.text2),
                  ),
                  const SizedBox(width: 12),
                  if (canSetDefault) ...[
                    DesktopButton(
                      label: l10n.desktopMoviesSetDefaultVersion,
                      variant: DesktopButtonVariant.ghost,
                      busy: settingDefault,
                      onPressed: anyBusy ? null : onSetDefault,
                    ),
                    const SizedBox(width: 6),
                  ],
                  DesktopButton(
                    label: l10n.videoPlay,
                    icon: DesktopIcons.play,
                    variant: DesktopButtonVariant.soft,
                    onPressed: onPlay,
                  ),
                ],
              ),
            ),
          ),
    );
  }
}

class _RelatedRail extends StatelessWidget {
  const _RelatedRail({required this.items});

  final List<MovieVideoItem> items;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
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
            for (final item in items)
              SizedBox(
                width: cardWidth,
                child: DesktopHoverLift(
                  onTap: () => desktopPush(context, movieDetailRoute(item)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AspectRatio(
                        aspectRatio: 2 / 3,
                        child: DesktopImage(
                          url: item.posterImageUrl,
                          cacheWidth: 360,
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.dense(
                          tone.text,
                        ).copyWith(shadows: tone.textShadows),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          if (item.releaseDate != null)
                            '${item.releaseDate!.year}',
                          ...() {
                            final normalized = normalizeVideoGenres(
                              item.genres,
                              preferZh: Localizations.localeOf(
                                context,
                              ).languageCode.toLowerCase().startsWith('zh'),
                            );
                            return normalized.isNotEmpty
                                ? normalized.take(2)
                                : [_kindLabel(item, l10n)];
                          }(),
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

class _SpecCard extends ConsumerWidget {
  const _SpecCard({
    required this.item,
    required this.onOpenFiles,
    required this.onOpenSubtitles,
    this.showActions = false,
  });

  final MovieVideoItem item;
  final VoidCallback onOpenFiles;
  final VoidCallback onOpenSubtitles;
  final bool showActions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final preferZh = Localizations.localeOf(
      context,
    ).languageCode.toLowerCase().startsWith('zh');
    final editorial = extractVideoEditorialMeta(
      item.metadata,
      preferZh: preferZh,
    );
    final resolution =
        item.resolutionWidth != null && item.resolutionHeight != null
            ? '${item.resolutionWidth}×${item.resolutionHeight}'
            : null;
    final video = [
      if ((item.videoCodec ?? '').trim().isNotEmpty)
        item.videoCodec!.trim().toUpperCase(),
      if (resolution != null) resolution,
      if ((item.containerFormat ?? '').trim().isNotEmpty)
        item.containerFormat!.trim().toUpperCase(),
    ].join(' · ');
    final audio = (item.audioCodec ?? '').trim().toUpperCase();
    final libraryName = (item.librarySourceName ?? '').trim();
    final visibilityLabel = switch (item.libraryVisibility) {
      'PUBLIC' || 'MEMBERS' => l10n.videoLibraryVisibilityMembers,
      'SELECTED' => l10n.videoLibraryVisibilitySelected,
      _ => l10n.videoLibraryVisibilityPrivate,
    };
    final subtitles = ref.watch(movieSubtitlesProvider(item.id)).asData?.value;
    final filesResult =
        ref.watch(movieItemFilesProvider(item.id)).asData?.value;
    final primaryFile =
        filesResult?.files.where((file) => file.primary).firstOrNull ??
        filesResult?.files.firstOrNull;
    final scrapeLabel = switch (item.metadataStatus.trim().toUpperCase()) {
      'MATCHED' => l10n.videoRedesignStatusMatched,
      'MANUAL' => l10n.videoMetadataStatusManual,
      'FAILED' => l10n.videoMetadataStatusFailed,
      _ => l10n.videoRedesignStatusPending,
    };
    final nfoLabel = switch (item.nfoStatus.trim().toUpperCase()) {
      'PRESENT' || 'EXPORTED' => l10n.videoExported,
      _ => null,
    };

    final topBadges = <Widget>[
      if (item.resolutionHeight != null && item.resolutionHeight! > 0)
        DesktopChip(_qualityLabel(item, l10n), tone: skin.accent),
      if ((item.videoCodec ?? '').trim().isNotEmpty)
        DesktopChip(item.videoCodec!.trim().toUpperCase()),
      if (audio.isNotEmpty) DesktopChip(audio),
      if ((item.containerFormat ?? '').trim().isNotEmpty)
        DesktopChip(item.containerFormat!.trim().toUpperCase()),
      MovieSourceBadge(storageSourceKind: item.storageSourceKind),
      DesktopChip(scrapeLabel),
    ];

    final cells = <DesktopCinemaSpecCell>[
      if (video.isNotEmpty)
        DesktopCinemaSpecCell(label: l10n.videoVideo, value: video),
      if (audio.isNotEmpty)
        DesktopCinemaSpecCell(label: l10n.videoAudio, value: audio),
      if (primaryFile != null)
        DesktopCinemaSpecCell(
          label: l10n.photosFileSize,
          value: formatFileSize(primaryFile.sizeBytes),
          onTap: onOpenFiles,
        ),
      if (filesResult != null && filesResult.files.length > 1)
        DesktopCinemaSpecCell(
          label: l10n.videoDetailTabFiles,
          value: '${filesResult.files.length}',
          onTap: onOpenFiles,
        ),
      DesktopCinemaSpecCell(
        label: l10n.videoSubtitles,
        value: subtitles == null ? '—' : '${subtitles.length}',
        onTap: onOpenSubtitles,
      ),
      DesktopCinemaSpecCell(
        label: l10n.desktopMoviesDetailLibrary,
        value: libraryName.isEmpty ? l10n.filesLocalLibrary : libraryName,
      ),
      DesktopCinemaSpecCell(
        label: l10n.desktopMoviesDetailVisibility,
        value: visibilityLabel,
      ),
      if (editorial.externalSourceLabel != null)
        DesktopCinemaSpecCell(
          label: l10n.videoScrapeStatus,
          value: editorial.externalSourceLabel!,
        ),
      if (nfoLabel != null)
        DesktopCinemaSpecCell(label: l10n.videoNfo, value: nfoLabel),
      if (item.updatedAt != null)
        DesktopCinemaSpecCell(
          label: l10n.readerDetailAdded,
          value: _formatDate(item.updatedAt!),
        ),
    ];

    return DesktopCinemaSpecsGrid(
      title: l10n.desktopMoviesSpecsArchive,
      badges: topBadges,
      cells: cells,
      manageLabel: showActions ? l10n.desktopFilesManage : null,
      manageActions:
          showActions
              ? DesktopMovieDetailActions(item: item, horizontal: true)
              : null,
    );
  }
}

String _formatDate(DateTime value) {
  final local = value.toLocal();
  String two(int part) => part.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)}';
}

class _Subtitles extends ConsumerStatefulWidget {
  const _Subtitles({required this.videoItemId});

  final String videoItemId;

  @override
  ConsumerState<_Subtitles> createState() => _SubtitlesState();
}

class _SubtitlesState extends ConsumerState<_Subtitles> {
  bool _uploading = false;
  String? _deletingId;

  Future<void> _pickAndUpload() async {
    final l10n = AppLocalizations.of(context);
    try {
      final picked = await FilePick.pickFiles(
        allowedExtensions: const ['srt', 'vtt'],
      );
      final file = picked.singleOrNull;
      if (file == null || !mounted) return;
      final length = await file.length();
      if (!mounted) return;
      if (length != null && length > maxLocalSubtitleBytes) {
        showDesktopToast(
          context,
          l10n.videoSubtitleFileTooLarge,
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
        return;
      }
      final bytes = await file.readBytes();
      if (!mounted || bytes.isEmpty) return;
      if (bytes.length > maxLocalSubtitleBytes) {
        showDesktopToast(
          context,
          l10n.videoSubtitleFileTooLarge,
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
        return;
      }
      setState(() => _uploading = true);
      await ref
          .read(movieCenterControllerProvider.notifier)
          .uploadSubtitle(
            videoItemId: widget.videoItemId,
            fileName: file.name,
            bytes: bytes,
            mimeType: _subtitleMime(file.extension),
            language: inferSubtitleLanguage(file.name),
          );
      if (!mounted) return;
      ref.invalidate(movieSubtitlesProvider(widget.videoItemId));
      showDesktopToast(
        context,
        l10n.videoSubtitleUploaded,
        kind: DesktopToastKind.success,
        icon: DesktopIcons.check,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.videoUploadSubtitle, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _delete(SubtitleTrack track) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _deletingId = track.id);
    try {
      await ref
          .read(movieCenterControllerProvider.notifier)
          .deleteSubtitle(
            videoItemId: widget.videoItemId,
            subtitleId: track.id,
          );
      if (!mounted) return;
      ref.invalidate(movieSubtitlesProvider(widget.videoItemId));
      showDesktopToast(
        context,
        l10n.videoSubtitleDeleted,
        kind: DesktopToastKind.success,
        icon: DesktopIcons.check,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.videoDeleteSubtitleTooltip, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    } finally {
      if (mounted) setState(() => _deletingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final subtitles = ref.watch(movieSubtitlesProvider(widget.videoItemId));
    final tracks = subtitles.asData?.value ?? const <SubtitleTrack>[];
    if (subtitles.isLoading && tracks.isEmpty) {
      return const DesktopSkeletonRows(count: 2, avatar: false);
    }
    return DesktopSubtitlePanel(
      tracks: tracks,
      uploading: _uploading,
      deletingTrackId: _deletingId,
      onUpload: () => unawaited(_pickAndUpload()),
      onDelete: _delete,
    );
  }
}

String _subtitleMime(String? extension) => switch (extension?.toLowerCase()) {
  'vtt' => 'text/vtt',
  'srt' => 'application/x-subrip',
  _ => 'text/plain',
};
