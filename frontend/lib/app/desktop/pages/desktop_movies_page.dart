import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:omninest/app/desktop/desktop_ambient_hints.dart';
import 'package:omninest/app/desktop_smooth_scroll.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_import_filter.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/pages/desktop_movie_detail_actions.dart';
import 'package:omninest/app/desktop/pages/desktop_series_detail_actions.dart';
import 'package:omninest/app/desktop/pages/desktop_series_detail_page.dart';
import 'package:omninest/app/session/session_epoch.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/desktop/widgets/desktop_detail_kit.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
import 'package:omninest/app/desktop/widgets/desktop_glass.dart';
import 'package:omninest/app/desktop/widgets/desktop_hover_preview.dart';
import 'package:omninest/app/desktop/widgets/desktop_media_import_dialog.dart'
    show
        DesktopMediaImportKind,
        DesktopMediaImportSelection,
        showDesktopMediaImportDialog;
import 'package:omninest/app/desktop/widgets/desktop_skeleton.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/desktop/widgets/desktop_tilt.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/features/files/media_import_ui.dart'
    show MediaImportButton, MediaImportButtonState;
import 'package:omninest/features/files/application/file_browser_controller.dart';
import 'package:omninest/features/files/application/media_import_queue_controller.dart';
import 'package:omninest/features/files/application/media_import_service.dart'
    show MediaImportBatchResult;
import 'package:omninest/features/video/application/media_import_task_waiter.dart';
import 'package:omninest/features/video/presentation/widgets/movie_collections.dart';
import 'package:omninest/features/video/video_dashboard.dart';

// 一个页面三个部分：浏览骨架、影院轮播、海报与轨道。三块合起来超过
// 单文件 800 行的源码闸门，按职责拆成 part 而不是压行数。
part 'desktop_movies_cinema.dart';
part 'desktop_movies_cards.dart';
part 'desktop_movies_channel.dart';

/// 桌面影视页（样例 `Movies.tsx` 的 `Browse`）。
enum DesktopMoviesTab {
  forYou,
  continueWatching,
  movies,
  series,
  anime,
  favorites,
  watchlist,
  history,
}

/// 主内容分区（4 项）：精选 / 电影 / 剧集 / 动漫，与个人清单解耦以消除拥挤。
const desktopMoviesPrimaryTabs = <DesktopMoviesTab>[
  DesktopMoviesTab.forYou,
  DesktopMoviesTab.movies,
  DesktopMoviesTab.series,
  DesktopMoviesTab.anime,
];

/// 个人片单分区（3 项）：收藏 / 待看清单 / 观看历史，位于顶栏次级组。
const desktopMoviesPersonalTabs = <DesktopMoviesTab>[
  DesktopMoviesTab.favorites,
  DesktopMoviesTab.watchlist,
  DesktopMoviesTab.history,
];

const desktopMoviesSegTabs = <DesktopMoviesTab>[
  ...desktopMoviesPrimaryTabs,
  ...desktopMoviesPersonalTabs,
];

class DesktopMoviesPage extends ConsumerStatefulWidget {
  const DesktopMoviesPage({
    this.initialTab = DesktopMoviesTab.forYou,
    super.key,
  });

  final DesktopMoviesTab initialTab;

  @override
  ConsumerState<DesktopMoviesPage> createState() => _DesktopMoviesPageState();
}

/// 侧栏固定区的入口用查询参数直达分区（`/video?section=history`），
/// 桌面页把它映射到自己的分页，移动页仍走原来的 section 枚举。
DesktopMoviesTab desktopMoviesTabFromSection(String? section) {
  return switch (section) {
    'history' => DesktopMoviesTab.history,
    'continueWatching' || 'continue' => DesktopMoviesTab.continueWatching,
    'favorites' => DesktopMoviesTab.favorites,
    'watchlist' => DesktopMoviesTab.watchlist,
    'series' || 'tvShows' => DesktopMoviesTab.series,
    'anime' => DesktopMoviesTab.anime,
    'library' || 'movies' => DesktopMoviesTab.movies,
    _ => DesktopMoviesTab.forYou,
  };
}

class _DesktopMoviesPageState extends ConsumerState<DesktopMoviesPage> {
  late DesktopMoviesTab _tab = widget.initialTab;
  _MoviesSort _sort = _MoviesSort.recent;
  _MoviesQuickStatus _status = _MoviesQuickStatus.all;
  _MoviesViewMode _viewMode = _MoviesViewMode.posters;
  bool _filtersExpanded = true;
  final TextEditingController _search = TextEditingController();
  String? _genre;
  String? _country;
  String? _yearKey;
  bool _restoredStorage = false;
  final ScrollController _scroll = ScrollController();

  static const String _tabStorageKey = 'desktop-movies-tab';
  static const String _sortStorageKey = 'desktop-movies-sort';
  static const String _viewModeStorageKey = 'desktop-movies-view-mode';
  static const String _filtersExpandedStorageKey =
      'desktop-movies-filters-open';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_restoredStorage) return;
    _restoredStorage = true;
    final bucket = PageStorage.maybeOf(context);
    if (bucket == null) return;
    if (widget.initialTab == DesktopMoviesTab.forYou) {
      final savedTab = bucket.readState(context, identifier: _tabStorageKey);
      if (savedTab is DesktopMoviesTab) _tab = savedTab;
    }
    final savedSort = bucket.readState(context, identifier: _sortStorageKey);
    if (savedSort is _MoviesSort) _sort = savedSort;
    final savedViewMode = bucket.readState(
      context,
      identifier: _viewModeStorageKey,
    );
    if (savedViewMode is _MoviesViewMode) _viewMode = savedViewMode;
    final savedExpanded = bucket.readState(
      context,
      identifier: _filtersExpandedStorageKey,
    );
    if (savedExpanded is bool) _filtersExpanded = savedExpanded;
  }

  final GlobalKey<MediaImportButtonState> _mediaImportKey =
      GlobalKey<MediaImportButtonState>();
  bool _matchMetadataAfterImport = true;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _ensureDesktopMoviesTabData(ref, _tab);
    });
  }

  void _onScroll() => _handleDesktopMoviesScroll(ref, _scroll, _tab);

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(DesktopMoviesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab) {
      final hadSearch = _search.text.trim().isNotEmpty;
      _tab = widget.initialTab;
      _genre = null;
      _country = null;
      _yearKey = null;
      _status = _MoviesQuickStatus.all;
      if (hadSearch) {
        _search.clear();
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (hadSearch) {
          ref.read(movieCenterControllerProvider.notifier).setSearchQuery('');
        }
        _ensureDesktopMoviesTabData(ref, _tab);
        if (_scroll.hasClients) {
          _scroll.jumpTo(0);
        }
      });
    }
  }

  void _openTab(DesktopMoviesTab tab) {
    final tabChanged = _tab != tab;
    if (tabChanged) {
      final hadSearch = _search.text.trim().isNotEmpty;
      setState(() {
        _tab = tab;
        _genre = null;
        _country = null;
        _yearKey = null;
        _status = _MoviesQuickStatus.all;
        if (hadSearch) {
          _search.clear();
        }
      });
      PageStorage.maybeOf(
        context,
      )?.writeState(context, tab, identifier: _tabStorageKey);
      if (hadSearch) {
        // 切换分区时同步清空共享控制器的服务端检索词，避免「为你推荐」等隐藏搜索栏的页签残留旧筛选结果。
        ref.read(movieCenterControllerProvider.notifier).setSearchQuery('');
      }
      _ensureDesktopMoviesTabData(ref, tab);
      // 跨分区切换时内容总高会突变（例如从「为你推荐」长页切到 1 部电影的短页），
      // 必须立即归零滚动位，避免 400ms animateTo 与 maxScrollExtent 收缩互搏引发反复回弹。
      if (_scroll.hasClients && _scroll.offset > 0) {
        _scroll.jumpTo(0);
      }
      return;
    }
    if (_scroll.hasClients && _scroll.offset > 1.0) {
      _scroll.animateTo(
        0,
        duration: DesktopMotion.fade,
        curve: DesktopMotion.ease,
      );
    }
  }

  List<String> _collectGenres(
    Iterable<List<String>> genreLists, {
    required bool preferZh,
  }) {
    final unique = <String>{};
    for (final list in genreLists) {
      for (final genre in normalizeVideoGenres(list, preferZh: preferZh)) {
        unique.add(genre);
      }
    }
    return unique.toList()..sort();
  }

  List<MovieVideoItem> _filterMovies(
    List<MovieVideoItem> items, {
    required bool preferZh,
    required Set<String> watchedMovieIds,
    required _YearFilterOption? activeYearOption,
  }) {
    final needle = _search.text.trim().toLowerCase();
    return items
        .where((item) {
          switch (_status) {
            case _MoviesQuickStatus.unwatched:
              if (watchedMovieIds.contains(item.id)) return false;
            case _MoviesQuickStatus.watched:
              if (!watchedMovieIds.contains(item.id)) return false;
            case _MoviesQuickStatus.topRated:
              if ((item.rating ?? 0) < 8.0) return false;
            case _MoviesQuickStatus.uhd4k:
              if (!_isMovie4k(item)) return false;
            case _MoviesQuickStatus.all:
            case _MoviesQuickStatus.watching:
            case _MoviesQuickStatus.ongoing:
            case _MoviesQuickStatus.ended:
              break;
          }
          if (activeYearOption != null &&
              !activeYearOption.matches(item.releaseDate?.year)) {
            return false;
          }
          if (_country != null) {
            final itemCountries =
                extractVideoEditorialMeta(
                  item.metadata,
                  preferZh: preferZh,
                ).countries;
            if (!itemCountries.contains(_country)) return false;
          }
          final normalizedGenres = normalizeVideoGenres(
            item.genres,
            preferZh: preferZh,
          );
          if (_genre != null && !normalizedGenres.contains(_genre)) {
            return false;
          }
          if (needle.isEmpty) {
            return true;
          }
          final hay =
              '${item.title} ${normalizedGenres.join(' ')} ${item.overview ?? ''}'
                  .toLowerCase();
          return hay.contains(needle);
        })
        .toList(growable: false);
  }

  List<MovieSeries> _filterSeries(
    List<MovieSeries> items, {
    required bool preferZh,
    required Set<String> watchingSeriesIds,
    required _YearFilterOption? activeYearOption,
  }) {
    final needle = _search.text.trim().toLowerCase();
    return items
        .where((item) {
          switch (_status) {
            case _MoviesQuickStatus.watching:
              if (!watchingSeriesIds.contains(item.id)) return false;
            case _MoviesQuickStatus.ongoing:
              if (!_isSeriesOngoing(item)) return false;
            case _MoviesQuickStatus.ended:
              if (!_isSeriesEnded(item)) return false;
            case _MoviesQuickStatus.topRated:
              if ((item.rating ?? 0) < 8.0) return false;
            case _MoviesQuickStatus.all:
            case _MoviesQuickStatus.unwatched:
            case _MoviesQuickStatus.watched:
            case _MoviesQuickStatus.uhd4k:
              break;
          }
          if (activeYearOption != null &&
              !activeYearOption.matches(item.firstAirDate?.year)) {
            return false;
          }
          if (_country != null) {
            final itemCountries =
                extractVideoEditorialMeta(
                  item.metadata,
                  preferZh: preferZh,
                ).countries;
            if (!itemCountries.contains(_country)) return false;
          }
          final normalizedGenres = normalizeVideoGenres(
            item.genres,
            preferZh: preferZh,
          );
          if (_genre != null && !normalizedGenres.contains(_genre)) {
            return false;
          }
          if (needle.isEmpty) {
            return true;
          }
          final hay =
              '${item.title} ${normalizedGenres.join(' ')} ${item.overview ?? ''}'
                  .toLowerCase();
          return hay.contains(needle);
        })
        .toList(growable: false);
  }

  List<MovieVideoItem> _sorted(List<MovieVideoItem> items) {
    final copy = [...items];
    switch (_sort) {
      case _MoviesSort.recent:
        copy.sort((a, b) => _updatedAt(b).compareTo(_updatedAt(a)));
      case _MoviesSort.rating:
        copy.sort((a, b) => (b.rating ?? 0).compareTo(a.rating ?? 0));
      case _MoviesSort.year:
        copy.sort(
          (a, b) =>
              (b.releaseDate?.year ?? 0).compareTo(a.releaseDate?.year ?? 0),
        );
      case _MoviesSort.title:
        copy.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
    }
    return copy;
  }

  List<MovieSeries> _sortedSeries(List<MovieSeries> items) {
    final copy = [...items];
    switch (_sort) {
      case _MoviesSort.recent:
        copy.sort(
          (a, b) => (b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0))
              .compareTo(a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0)),
        );
      case _MoviesSort.rating:
        copy.sort((a, b) => (b.rating ?? 0).compareTo(a.rating ?? 0));
      case _MoviesSort.year:
        copy.sort(
          (a, b) =>
              (b.firstAirDate?.year ?? 0).compareTo(a.firstAirDate?.year ?? 0),
        );
      case _MoviesSort.title:
        copy.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
    }
    return copy;
  }

  bool _isEmptyTab({
    required List<MovieVideoItem> movies,
    required List<MovieSeries> series,
    required List<MovieSeries> anime,
    required List<MovieVideoItem> favorites,
    required List<MovieSeries> favoriteSeries,
    required List<MovieWatchHistory> history,
    required List<MovieContinueWatching> continueWatching,
    required List<MovieVideoItem> watchlistItems,
  }) {
    return switch (_tab) {
      DesktopMoviesTab.forYou =>
        movies.isEmpty &&
            series.isEmpty &&
            anime.isEmpty &&
            continueWatching.isEmpty,
      DesktopMoviesTab.continueWatching => continueWatching.isEmpty,
      DesktopMoviesTab.movies => movies.isEmpty,
      DesktopMoviesTab.series => series.isEmpty,
      DesktopMoviesTab.anime => anime.isEmpty,
      DesktopMoviesTab.favorites => favorites.isEmpty && favoriteSeries.isEmpty,
      DesktopMoviesTab.watchlist => watchlistItems.isEmpty,
      DesktopMoviesTab.history => history.isEmpty,
    };
  }

  Widget _importAction(BuildContext context, AppLocalizations l10n) {
    final appContainer = ProviderScope.containerOf(context, listen: false);
    bool isCurrentSession(int epoch) =>
        appContainer.read(sessionEpochProvider) == epoch;

    Future<void> refresh({int? sessionEpoch}) async {
      if (sessionEpoch != null && !isCurrentSession(sessionEpoch)) return;
      await appContainer.read(movieCenterControllerProvider.notifier).refresh();
      if (sessionEpoch != null && !isCurrentSession(sessionEpoch)) return;
      appContainer.invalidate(movieDashboardProvider);
    }

    Future<void> completeImport(
      MediaImportBatchResult result, {
      required bool matchMetadata,
      required int sessionEpoch,
    }) async {
      if (result.imported.isEmpty || !isCurrentSession(sessionEpoch)) return;
      final taskWaiter = appContainer.read(mediaImportTaskWaiterProvider);
      for (final file in result.imported) {
        if (!isCurrentSession(sessionEpoch)) return;
        final taskId = file.mediaAutoImportTaskId;
        if (taskId == null || taskId.isEmpty) continue;
        try {
          await taskWaiter.waitForTerminal(taskId);
        } on Object catch (error) {
          if (isCurrentSession(sessionEpoch) && mounted && context.mounted) {
            showDesktopToast(
              context,
              failureToast(l10n, l10n.videoAutoImportStatusUnknown, error),
              kind: DesktopToastKind.warn,
            );
          }
        }
        if (!isCurrentSession(sessionEpoch)) return;
        if (matchMetadata) {
          try {
            await appContainer
                .read(movieCenterControllerProvider.notifier)
                .createScrapeTaskForFileNodeId(file.fileNodeId);
          } on Object catch (error) {
            if (isCurrentSession(sessionEpoch) && mounted && context.mounted) {
              showDesktopToast(
                context,
                failureToast(l10n, l10n.desktopMoviesMatchMetadata, error),
                kind: DesktopToastKind.warn,
              );
            }
          }
        }
      }
      await refresh(sessionEpoch: sessionEpoch);
    }

    return MediaImportButton(
      key: _mediaImportKey,
      subsystemDirectory: 'Media',
      allowSharedSpace: true,
      acceptedExtensions: importExtensionsFor(DesktopImportModule.film),
      label: l10n.filesImport,
      onPressedOverride: () => unawaited(_openImportDialog(context, l10n)),
      buttonBuilder:
          (context, {required onPressed, required busy}) => DesktopButton(
            label: l10n.filesImport,
            icon: DesktopIcons.download,
            variant: DesktopButtonVariant.soft,
            subtle: true,
            topZone: true,
            onPressed: onPressed,
            busy: busy,
          ),
      onFilesPicked: (files, spaceType) {
        final matchMetadata = _matchMetadataAfterImport;
        final importSessionEpoch = appContainer.read(sessionEpochProvider);
        ref
            .read(mediaImportQueueProvider.notifier)
            .enqueue(
              files: files,
              directoryName: 'Media',
              spaceType: spaceType,
              reuseExistingFiles: false,
              titleForFile:
                  (file) =>
                      '${l10n.desktopMediaImportTaskMovies} · ${file.name}',
              onComplete: (result) async {
                await completeImport(
                  result,
                  matchMetadata: matchMetadata,
                  sessionEpoch: importSessionEpoch,
                );
                if (!isCurrentSession(importSessionEpoch) ||
                    !mounted ||
                    !context.mounted) {
                  return;
                }
                if (result.failures.isEmpty) {
                  showDesktopToast(
                    context,
                    l10n.importComplete(result.imported.length),
                    icon: DesktopIcons.check,
                  );
                } else {
                  showDesktopToast(
                    context,
                    l10n.importFailed,
                    kind: DesktopToastKind.warn,
                  );
                }
              },
            );
        showDesktopToast(
          context,
          l10n.desktopMediaImportQueued(files.length),
          icon: DesktopIcons.download,
          actionLabel: l10n.desktopViewTasks,
          onAction:
              () => appContainer
                  .read(desktopShellProvider.notifier)
                  .setPanel(DesktopPanel.tasks),
        );
      },
      onImportComplete: refresh,
      onImportCompleteWithResult: (result) async {
        await completeImport(
          result,
          matchMetadata: _matchMetadataAfterImport,
          sessionEpoch: appContainer.read(sessionEpochProvider),
        );
        return null;
      },
    );
  }

  Future<void> _openImportDialog(
    BuildContext context,
    AppLocalizations l10n,
  ) async {
    final selection = await showDesktopMediaImportDialog(
      context,
      kind: DesktopMediaImportKind.movies,
      allowSharedSpace: true,
    );
    if (!mounted || !context.mounted || selection == null) return;
    _matchMetadataAfterImport = selection.matchMetadata;
    if (selection.deviceFiles.isNotEmpty) {
      await _mediaImportKey.currentState?.importFiles(
        selection.deviceFiles,
        spaceType: selection.spaceType,
      );
      return;
    }
    if (selection.fileNodeIds.isNotEmpty) {
      await _importExistingFiles(context, l10n, selection);
    }
  }

  Future<void> _importExistingFiles(
    BuildContext context,
    AppLocalizations l10n,
    DesktopMediaImportSelection selection,
  ) async {
    try {
      final tasks = await ref
          .read(fileBrowserControllerProvider.notifier)
          .requestMediaImports(
            fileNodeIds: selection.fileNodeIds,
            mediaType: 'VIDEO',
          );
      if (!mounted || !context.mounted) return;
      showDesktopToast(
        context,
        l10n.importProcessing(tasks.length),
        kind: DesktopToastKind.info,
      );
      final taskWaiter = ref.read(mediaImportTaskWaiterProvider);
      for (final task in tasks) {
        try {
          await taskWaiter.waitForTerminal(task.taskId);
        } on Object catch (error) {
          if (!mounted || !context.mounted) return;
          showDesktopToast(
            context,
            failureToast(l10n, l10n.videoAutoImportStatusUnknown, error),
            kind: DesktopToastKind.warn,
          );
          continue;
        }
        if (!mounted || !context.mounted) return;
        if (selection.matchMetadata) {
          try {
            await ref
                .read(movieCenterControllerProvider.notifier)
                .createScrapeTaskForFileNodeId(task.fileNodeId);
          } on Object catch (error) {
            if (!mounted || !context.mounted) return;
            showDesktopToast(
              context,
              failureToast(l10n, l10n.desktopMoviesMatchMetadata, error),
              kind: DesktopToastKind.warn,
            );
          }
        }
      }
      if (!mounted || !context.mounted) return;
      await ref.read(movieCenterControllerProvider.notifier).refresh();
      if (!mounted || !context.mounted) return;
      ref.invalidate(movieDashboardProvider);
    } on Object catch (error) {
      if (!mounted || !context.mounted) return;
      showDesktopToast(
        context,
        failureToast(l10n, l10n.filesImport, error),
        kind: DesktopToastKind.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dashboardState = ref.watch(movieDashboardProvider);
    final dashboard = dashboardState.asData?.value;
    final recentMovies = dashboard?.recentlyAdded ?? const <MovieVideoItem>[];
    final continueWatching =
        dashboard?.continueWatching ?? const <MovieContinueWatching>[];
    final centerState = ref.watch(movieCenterControllerProvider);
    final center = centerState.asData?.value;
    final series = center?.tvSeries ?? const <MovieSeries>[];
    final allMovies =
        center != null && center.movies.isNotEmpty
            ? center.movies
            : recentMovies;
    final movies = allMovies
        .where((item) => item.mediaType == 'MOVIE')
        .toList(growable: false);
    final favorites = center?.favoriteItems ?? const <MovieVideoItem>[];
    final favoriteSeries = center?.favoriteSeries ?? const <MovieSeries>[];
    final history = center?.watchHistory ?? const <MovieWatchHistory>[];
    final anime = center?.animeSeries ?? const <MovieSeries>[];
    final watchlistItems = ref.watch(movieWatchlistProvider);
    final heroItems = _buildDesktopHeroItems(
      recentItems: recentMovies,
      movies: movies,
      series: series,
      anime: anime,
    );
    final initialLoading =
        (dashboard == null && dashboardState.isLoading) ||
        (center == null && centerState.isLoading);
    final loadError =
        !initialLoading &&
        ((dashboard == null && dashboardState.hasError) ||
            (center == null && centerState.hasError));
    final tabLoading =
        !initialLoading && _isDesktopMoviesTabLoading(center, _tab);
    final capabilities = ref.watch(userCapabilitiesProvider);
    final activeTabCount = switch (_tab) {
      DesktopMoviesTab.continueWatching => continueWatching.length,
      DesktopMoviesTab.movies => movies.length,
      DesktopMoviesTab.series => series.length,
      DesktopMoviesTab.anime => anime.length,
      DesktopMoviesTab.favorites => favorites.length + favoriteSeries.length,
      DesktopMoviesTab.watchlist => watchlistItems.length,
      DesktopMoviesTab.history =>
        (center?.historyPaging.total ?? -1) > history.length
            ? center!.historyPaging.total
            : history.length,
      DesktopMoviesTab.forYou => movies.length + series.length + anime.length,
    };
    final activeTabTitle = switch (_tab) {
      DesktopMoviesTab.continueWatching => l10n.desktopContinueWatching,
      DesktopMoviesTab.movies => l10n.desktopMoviesFeatureFilms,
      DesktopMoviesTab.series => l10n.videoSectionSeries,
      DesktopMoviesTab.anime => l10n.videoSectionAnime,
      DesktopMoviesTab.favorites => l10n.photosTabFavorites,
      DesktopMoviesTab.watchlist => l10n.desktopWatchlist,
      DesktopMoviesTab.history => l10n.desktopHistory,
      DesktopMoviesTab.forYou => l10n.desktopForYou,
    };

    final isLibraryTab =
        _tab == DesktopMoviesTab.movies ||
        _tab == DesktopMoviesTab.series ||
        _tab == DesktopMoviesTab.anime;
    final isPersonalTab =
        _tab == DesktopMoviesTab.favorites ||
        _tab == DesktopMoviesTab.watchlist ||
        _tab == DesktopMoviesTab.history ||
        _tab == DesktopMoviesTab.continueWatching;
    final preferZh = Localizations.localeOf(
      context,
    ).languageCode.toLowerCase().startsWith('zh');
    final availableGenres = switch (_tab) {
      DesktopMoviesTab.movies => _collectGenres(
        movies.map((m) => m.genres),
        preferZh: preferZh,
      ),
      DesktopMoviesTab.series => _collectGenres(
        series.map((s) => s.genres),
        preferZh: preferZh,
      ),
      DesktopMoviesTab.anime => _collectGenres(
        anime.map((s) => s.genres),
        preferZh: preferZh,
      ),
      _ => const <String>[],
    };
    final availableCountries = switch (_tab) {
      DesktopMoviesTab.movies => _collectCountries(
        movies.map((m) => m.metadata),
        preferZh: preferZh,
      ),
      DesktopMoviesTab.series => _collectCountries(
        series.map((s) => s.metadata),
        preferZh: preferZh,
      ),
      DesktopMoviesTab.anime => _collectCountries(
        anime.map((s) => s.metadata),
        preferZh: preferZh,
      ),
      _ => const <String>[],
    };
    final availableYearOptions = switch (_tab) {
      DesktopMoviesTab.movies => _buildSmartYearOptions(
        movies.map((m) => m.releaseDate?.year),
        l10n,
      ),
      DesktopMoviesTab.series => _buildSmartYearOptions(
        series.map((s) => s.firstAirDate?.year),
        l10n,
      ),
      DesktopMoviesTab.anime => _buildSmartYearOptions(
        anime.map((s) => s.firstAirDate?.year),
        l10n,
      ),
      _ => const <_YearFilterOption>[],
    };
    final activeYearOption =
        _yearKey == null
            ? null
            : availableYearOptions
                .where((option) => option.key == _yearKey)
                .firstOrNull;
    final watchedMovieIds = <String>{
      for (final entry in history)
        if (entry.completed &&
            (entry.seriesId == null || entry.seriesId!.isEmpty))
          entry.videoItemId,
    };
    final movieProgressById = <String, double>{
      for (final entry in continueWatching)
        if (entry.seriesId == null || entry.seriesId!.isEmpty)
          entry.id: (entry.progressPercent / 100.0).clamp(0.0, 1.0),
    };
    final seriesProgressById = <String, double>{
      for (final entry in continueWatching)
        if ((entry.seriesId ?? '').isNotEmpty)
          entry.seriesId!: (entry.progressPercent / 100.0).clamp(0.0, 1.0),
    };
    final watchingSeriesIds = seriesProgressById.keys.toSet();

    final visibleMovies =
        _tab == DesktopMoviesTab.movies
            ? _sorted(
              _filterMovies(
                movies,
                preferZh: preferZh,
                watchedMovieIds: watchedMovieIds,
                activeYearOption: activeYearOption,
              ),
            )
            : movies;
    final visibleSeries =
        _tab == DesktopMoviesTab.series
            ? _sortedSeries(
              _filterSeries(
                series,
                preferZh: preferZh,
                watchingSeriesIds: watchingSeriesIds,
                activeYearOption: activeYearOption,
              ),
            )
            : series;
    final visibleAnime =
        _tab == DesktopMoviesTab.anime
            ? _sortedSeries(
              _filterSeries(
                anime,
                preferZh: preferZh,
                watchingSeriesIds: watchingSeriesIds,
                activeYearOption: activeYearOption,
              ),
            )
            : anime;
    final activeFilterCount =
        (_status != _MoviesQuickStatus.all ? 1 : 0) +
        (_genre != null ? 1 : 0) +
        (_country != null ? 1 : 0) +
        (activeYearOption != null ? 1 : 0);
    final hasLocalFilter =
        activeFilterCount > 0 || _search.text.trim().isNotEmpty;
    final authoritativeMoviesCount =
        !hasLocalFilter &&
                dashboard != null &&
                dashboard.stats.movieCount > visibleMovies.length
            ? dashboard.stats.movieCount
            : visibleMovies.length;
    final authoritativeSeriesCount =
        !hasLocalFilter &&
                (center?.tvSeriesPaging.total ?? -1) > visibleSeries.length
            ? center!.tvSeriesPaging.total
            : visibleSeries.length;
    final authoritativeAnimeCount =
        !hasLocalFilter &&
                (center?.animeSeriesPaging.total ?? -1) > visibleAnime.length
            ? center!.animeSeriesPaging.total
            : visibleAnime.length;
    final statsTotal =
        dashboard != null
            ? dashboard.stats.movieCount + dashboard.stats.seriesCount
            : 0;
    final loadedTotal = movies.length + series.length + anime.length;
    final totalTitleCount = statsTotal > 0 ? statsTotal : loadedTotal;
    final headerCount = switch (_tab) {
      DesktopMoviesTab.forYou =>
        totalTitleCount > 0 ? '$totalTitleCount' : null,
      DesktopMoviesTab.movies => '$authoritativeMoviesCount',
      DesktopMoviesTab.series => '$authoritativeSeriesCount',
      DesktopMoviesTab.anime => '$authoritativeAnimeCount',
      _ => activeTabCount > 0 ? '$activeTabCount' : null,
    };
    final visibleLibraryCount = switch (_tab) {
      DesktopMoviesTab.movies => authoritativeMoviesCount,
      DesktopMoviesTab.series => authoritativeSeriesCount,
      DesktopMoviesTab.anime => authoritativeAnimeCount,
      _ => 0,
    };

    final headWidget = _Head(
      tab: _tab,
      title: isPersonalTab ? activeTabTitle : l10n.moduleMoviesTitle,
      countLabel: headerCount,
      showBack: isPersonalTab,
      onBack: () => _openTab(DesktopMoviesTab.forYou),
      onChanged: _openTab,
      importAction:
          capabilities.canManageMediaLibrary
              ? _importAction(context, l10n)
              : const SizedBox.shrink(),
    );

    return DesktopSliverPage(
      controller: _scroll,
      scrollStorageKey: const PageStorageKey<String>('desktop-movies-scroll'),
      topPadding: DesktopMetrics.pageTopPaddingCompact,
      slivers: [
        DesktopStickySliver(child: headWidget),
        if (_tab == DesktopMoviesTab.forYou)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 24),
              child:
                  heroItems.isNotEmpty
                      ? _Cinema(
                        items: heroItems,
                        continueWatching: continueWatching,
                      )
                      : initialLoading
                      ? const _CinemaSkeleton()
                      : const _CinemaPlaceholder(),
            ),
          ),
        if (isLibraryTab && !initialLoading && !tabLoading)
          SliverToBoxAdapter(
            child: _MoviesLibraryIndexPanel(
              tab: _tab,
              totalVisibleCount: visibleLibraryCount,
              search: _search,
              sort: _sort,
              status: _status,
              genre: _genre,
              country: _country,
              yearKey: activeYearOption?.key,
              viewMode: _viewMode,
              filtersExpanded: _filtersExpanded,
              genres: availableGenres,
              countries: availableCountries,
              yearOptions: availableYearOptions,
              activeFilterCount: activeFilterCount,
              onSearchChanged: () {
                setState(() {});
                ref
                    .read(movieCenterControllerProvider.notifier)
                    .setSearchQuery(_search.text);
              },
              onSortChanged: (v) {
                setState(() => _sort = v);
                PageStorage.maybeOf(
                  context,
                )?.writeState(context, v, identifier: _sortStorageKey);
              },
              onStatusChanged: (v) {
                setState(() => _status = v);
                if (v == _MoviesQuickStatus.watched ||
                    v == _MoviesQuickStatus.unwatched) {
                  // 桌面「已看/未看」筛选依赖观看历史，首次选择时按需拉取，避免空历史导致已看恒为 0。
                  unawaited(
                    ref
                        .read(movieCenterControllerProvider.notifier)
                        .ensureSectionLoaded(MovieSection.history),
                  );
                }
              },
              onGenreChanged: (v) => setState(() => _genre = v),
              onCountryChanged: (v) => setState(() => _country = v),
              onYearChanged: (v) => setState(() => _yearKey = v),
              onViewModeChanged: (v) {
                setState(() => _viewMode = v);
                PageStorage.maybeOf(
                  context,
                )?.writeState(context, v, identifier: _viewModeStorageKey);
              },
              onToggleFilters: () {
                final next = !_filtersExpanded;
                setState(() => _filtersExpanded = next);
                PageStorage.maybeOf(context)?.writeState(
                  context,
                  next,
                  identifier: _filtersExpandedStorageKey,
                );
              },
              onClearFilters: () {
                final hadSearch = _search.text.trim().isNotEmpty;
                setState(() {
                  _search.clear();
                  _genre = null;
                  _country = null;
                  _yearKey = null;
                  _status = _MoviesQuickStatus.all;
                });
                if (hadSearch) {
                  ref
                      .read(movieCenterControllerProvider.notifier)
                      .setSearchQuery('');
                }
              },
            ),
          ),
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (loadError)
                DesktopEmpty(
                  icon: DesktopIcons.info,
                  message: userFacingErrorText(
                    dashboardState.error ?? centerState.error ?? '',
                  ),
                  actionLabel: l10n.coreRetry,
                  onAction: () {
                    ref.invalidate(movieDashboardProvider);
                    ref.invalidate(movieCenterControllerProvider);
                  },
                  large: true,
                )
              else if (initialLoading || tabLoading)
                _MoviesLoadingTracks(tab: _tab)
              else if (_tab == DesktopMoviesTab.forYou) ...[
                if (continueWatching.isNotEmpty)
                  DesktopSection(
                    title: l10n.desktopContinueWatching,
                    actionLabel: l10n.desktopSeeAll,
                    onAction: () => _openTab(DesktopMoviesTab.history),
                    child: _WideRail(items: continueWatching),
                  ),
                if (movies.isNotEmpty)
                  DesktopSection(
                    title: l10n.desktopMoviesFeatureFilms,
                    actionLabel: l10n.desktopSeeAllCount(movies.length),
                    onAction: () => _openTab(DesktopMoviesTab.movies),
                    child: _PosterRail(
                      items: _sorted(movies).take(10).toList(),
                    ),
                  ),
                if (series.isNotEmpty)
                  DesktopSection(
                    title: l10n.videoSectionSeries,
                    actionLabel: l10n.desktopSeeAllCount(series.length),
                    onAction: () => _openTab(DesktopMoviesTab.series),
                    child: _SeriesRail(
                      items: _sortedSeries(series).take(10).toList(),
                    ),
                  ),
                if (anime.isNotEmpty)
                  DesktopSection(
                    title: l10n.videoSectionAnime,
                    actionLabel: l10n.desktopSeeAllCount(anime.length),
                    onAction: () => _openTab(DesktopMoviesTab.anime),
                    child: _SeriesRail(
                      items: _sortedSeries(anime).take(10).toList(),
                    ),
                  ),
                const _DesktopCollectionsSection(),
              ] else if (_tab == DesktopMoviesTab.history &&
                  history.isNotEmpty &&
                  capabilities.canManageOwnActivity) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: DesktopButton(
                      label: l10n.videoClearHistory,
                      icon: DesktopIcons.trash,
                      variant: DesktopButtonVariant.dangerGhost,
                      onPressed: () async {
                        final confirmed = await showDesktopConfirm(
                          context,
                          title: l10n.videoClearHistory,
                          message: l10n.videoClearHistoryConfirm,
                          confirmLabel: l10n.videoClearHistory,
                          cancelLabel: l10n.coreCancel,
                          destructive: true,
                        );
                        if (!confirmed || !context.mounted) {
                          return;
                        }
                        final snapshot = List<MovieWatchHistory>.of(history);
                        try {
                          await ref
                              .read(movieCenterControllerProvider.notifier)
                              .clearHistory();
                          if (!context.mounted) {
                            return;
                          }
                          showDesktopToast(
                            context,
                            l10n.videoClearHistory,
                            kind: DesktopToastKind.success,
                            actionLabel: l10n.desktopUndo,
                            onAction:
                                () => unawaited(_restoreHistory(snapshot)),
                          );
                        } on Exception catch (error) {
                          if (!context.mounted) {
                            return;
                          }
                          showDesktopToast(
                            context,
                            userFacingErrorText(error),
                            kind: DesktopToastKind.error,
                          );
                        }
                      },
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (!initialLoading &&
            !tabLoading &&
            !loadError &&
            _tab == DesktopMoviesTab.continueWatching &&
            continueWatching.isNotEmpty)
          _WideSliverGrid(items: continueWatching),
        if (!initialLoading &&
            !tabLoading &&
            !loadError &&
            _tab == DesktopMoviesTab.movies &&
            visibleMovies.isNotEmpty)
          _viewMode == _MoviesViewMode.showcase
              ? _ShowcaseMovieSliverGrid(
                items: visibleMovies,
                progressById: movieProgressById,
              )
              : _LibraryMovieSliverGrid(
                items: visibleMovies,
                progressById: movieProgressById,
              ),
        if (!initialLoading &&
            !tabLoading &&
            !loadError &&
            _tab == DesktopMoviesTab.favorites &&
            favorites.isNotEmpty) ...[
          if (favoriteSeries.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(
                  l10n.videoSectionFilms,
                  style: DesktopType.sectionTitle(
                    DesktopCanvasTextTone.of(context).text,
                  ).copyWith(
                    shadows: DesktopCanvasTextTone.of(context).textShadows,
                  ),
                ),
              ),
            ),
          _PosterSliverGrid(items: _sorted(favorites)),
        ],
        if (!initialLoading &&
            !tabLoading &&
            !loadError &&
            _tab == DesktopMoviesTab.favorites &&
            favoriteSeries.isNotEmpty) ...[
          if (favorites.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 28, bottom: 14),
                child: Text(
                  l10n.videoSectionSeries,
                  style: DesktopType.sectionTitle(
                    DesktopCanvasTextTone.of(context).text,
                  ).copyWith(
                    shadows: DesktopCanvasTextTone.of(context).textShadows,
                  ),
                ),
              ),
            ),
          _SeriesSliverGrid(items: _sortedSeries(favoriteSeries)),
        ],
        if (!initialLoading &&
            !tabLoading &&
            !loadError &&
            _tab == DesktopMoviesTab.watchlist &&
            watchlistItems.isNotEmpty)
          _PosterSliverGrid(items: _sorted(watchlistItems)),
        if (!initialLoading &&
            !tabLoading &&
            !loadError &&
            _tab == DesktopMoviesTab.series &&
            visibleSeries.isNotEmpty)
          _viewMode == _MoviesViewMode.showcase
              ? _ShowcaseSeriesSliverGrid(
                items: visibleSeries,
                progressBySeriesId: seriesProgressById,
              )
              : _LibrarySeriesSliverGrid(
                items: visibleSeries,
                progressBySeriesId: seriesProgressById,
              ),
        if (!initialLoading &&
            !tabLoading &&
            !loadError &&
            _tab == DesktopMoviesTab.anime &&
            visibleAnime.isNotEmpty)
          _viewMode == _MoviesViewMode.showcase
              ? _ShowcaseSeriesSliverGrid(
                items: visibleAnime,
                progressBySeriesId: seriesProgressById,
              )
              : _LibrarySeriesSliverGrid(
                items: visibleAnime,
                progressBySeriesId: seriesProgressById,
              ),
        if (!initialLoading &&
            !tabLoading &&
            !loadError &&
            _tab == DesktopMoviesTab.history &&
            history.isNotEmpty)
          _HistorySliverGrid(entries: history),
        if (!initialLoading &&
            !tabLoading &&
            !loadError &&
            !dashboardState.isLoading &&
            !centerState.isLoading &&
            _isEmptyTab(
              movies: visibleMovies,
              series: visibleSeries,
              anime: visibleAnime,
              favorites: favorites,
              favoriteSeries: favoriteSeries,
              history: history,
              continueWatching: continueWatching,
              watchlistItems: watchlistItems,
            ))
          SliverToBoxAdapter(child: _MoviesEmpty(tab: _tab)),
      ],
    );
  }

  Future<void> _restoreHistory(List<MovieWatchHistory> snapshot) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(movieCenterControllerProvider.notifier)
          .restoreHistory(snapshot);
      if (!mounted) return;
      showDesktopToast(
        context,
        l10n.videoHistoryRestored,
        icon: DesktopIcons.undo,
        kind: DesktopToastKind.success,
      );
    } on Exception catch (error) {
      if (!mounted) return;
      showDesktopToast(
        context,
        userFacingErrorText(error),
        icon: DesktopIcons.info,
        kind: DesktopToastKind.error,
      );
    }
  }
}

/// E-06：使用 `SliverLayoutBuilder` + `SliverGrid.builder` 恢复视口懒加载虚拟化。
class _PosterSliverGrid extends StatelessWidget {
  const _PosterSliverGrid({required this.items});

  final List<MovieVideoItem> items;

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final columns = _posterGridColumns(
          context,
          constraints.crossAxisExtent,
        );
        return SliverPadding(
          padding: const EdgeInsets.only(bottom: DesktopMetrics.sectionGap + 8),
          sliver: SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 22,
              mainAxisSpacing: 22,
              childAspectRatio: 2 / 3,
            ),
            itemCount: items.length,
            itemBuilder:
                (context, index) =>
                    RepaintBoundary(child: _PosterCard(item: items[index])),
          ),
        );
      },
    );
  }
}

class _SeriesSliverGrid extends StatelessWidget {
  const _SeriesSliverGrid({required this.items});

  final List<MovieSeries> items;

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final columns = _posterGridColumns(
          context,
          constraints.crossAxisExtent,
        );
        return SliverPadding(
          padding: const EdgeInsets.only(bottom: DesktopMetrics.sectionGap + 8),
          sliver: SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 22,
              mainAxisSpacing: 22,
              childAspectRatio: 2 / 3,
            ),
            itemCount: items.length,
            itemBuilder:
                (context, index) =>
                    RepaintBoundary(child: _SeriesPoster(series: items[index])),
          ),
        );
      },
    );
  }
}

class _HistorySliverGrid extends StatelessWidget {
  const _HistorySliverGrid({required this.entries});

  final List<MovieWatchHistory> entries;

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final columns = _posterGridColumns(
          context,
          constraints.crossAxisExtent,
        );
        return SliverPadding(
          padding: const EdgeInsets.only(bottom: DesktopMetrics.sectionGap + 8),
          sliver: SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 22,
              mainAxisSpacing: 22,
              childAspectRatio: 2 / 3,
            ),
            itemCount: entries.length,
            itemBuilder:
                (context, index) => RepaintBoundary(
                  child: _HistoryPoster(entry: entries[index]),
                ),
          ),
        );
      },
    );
  }
}

/// 构造桌面影院 Hero 横幅条目：优先精选带背景图条目，缺电影时回退已扫描系列，避免纯剧集库误显空态。
List<MovieVideoItem> _buildDesktopHeroItems({
  required List<MovieVideoItem> recentItems,
  required List<MovieVideoItem> movies,
  required List<MovieSeries> series,
  required List<MovieSeries> anime,
}) {
  final featured =
      recentItems
          .where((item) => item.backdropImageUrl != null)
          .take(3)
          .toList();
  if (featured.isNotEmpty) {
    return featured;
  }
  if (movies.isNotEmpty) {
    return movies.take(3).toList();
  }
  final allSeries = [...series, ...anime];
  allSeries.sort((a, b) {
    final aHasArt = (a.backdropImageUrl ?? a.posterImageUrl) != null ? 1 : 0;
    final bHasArt = (b.backdropImageUrl ?? b.posterImageUrl) != null ? 1 : 0;
    return bHasArt.compareTo(aHasArt);
  });
  return [
    for (final s in allSeries.take(3))
      MovieVideoItem(
        id: '',
        fileNodeId: '',
        mediaType: 'EPISODE',
        title: s.title,
        originalTitle: s.originalTitle,
        releaseDate: s.firstAirDate,
        overview: s.overview,
        backdropUrl: s.backdropImageUrl ?? s.posterImageUrl,
        posterUrl: s.posterImageUrl,
        rating: s.rating,
        genres: s.genres,
        seriesId: s.id,
        metadataStatus: 'MATCHED',
        nfoStatus: 'DISABLED',
        updatedAt: null,
        metadata: const {},
      ),
  ];
}

/// 桌面切栏或首屏进入需按需加载的分页数据时静默触发对应分区加载。
void _ensureDesktopMoviesTabData(WidgetRef ref, DesktopMoviesTab tab) {
  final notifier = ref.read(movieCenterControllerProvider.notifier);
  switch (tab) {
    case DesktopMoviesTab.favorites:
      unawaited(notifier.ensureSectionLoaded(MovieSection.favorites));
    case DesktopMoviesTab.history:
      unawaited(notifier.ensureSectionLoaded(MovieSection.history));
    case DesktopMoviesTab.series:
      unawaited(notifier.ensureSectionLoaded(MovieSection.tvShows));
    case DesktopMoviesTab.anime:
      unawaited(notifier.ensureSectionLoaded(MovieSection.anime));
    case DesktopMoviesTab.forYou:
    case DesktopMoviesTab.movies:
    case DesktopMoviesTab.continueWatching:
    case DesktopMoviesTab.watchlist:
      break;
  }
}

bool _isDesktopMoviesTabLoading(
  MovieCenterState? center,
  DesktopMoviesTab tab,
) {
  if (center == null) return false;
  return switch (tab) {
    DesktopMoviesTab.favorites => center.loadingSections.contains(
      MovieSection.favorites,
    ),
    DesktopMoviesTab.history => center.loadingSections.contains(
      MovieSection.history,
    ),
    DesktopMoviesTab.series => center.loadingSections.contains(
      MovieSection.tvShows,
    ),
    DesktopMoviesTab.anime => center.loadingSections.contains(
      MovieSection.anime,
    ),
    _ => false,
  };
}

/// 接近桌面影库底部时为当前可分页标签触发下一页拉取。
void _handleDesktopMoviesScroll(
  WidgetRef ref,
  ScrollController scroll,
  DesktopMoviesTab tab,
) {
  if (!scroll.hasClients) return;
  final position = scroll.position;
  if (position.maxScrollExtent <= 0 ||
      position.pixels < position.maxScrollExtent - 320) {
    return;
  }
  final notifier = ref.read(movieCenterControllerProvider.notifier);
  switch (tab) {
    case DesktopMoviesTab.movies:
      unawaited(notifier.loadMoreMovies());
    case DesktopMoviesTab.series:
      unawaited(notifier.loadMoreSeries(anime: false));
    case DesktopMoviesTab.anime:
      unawaited(notifier.loadMoreSeries(anime: true));
    case DesktopMoviesTab.history:
      unawaited(notifier.loadMoreHistory());
    case DesktopMoviesTab.favorites:
      unawaited(notifier.loadMoreFavorites());
      unawaited(notifier.loadMoreFavoriteSeries());
    case DesktopMoviesTab.forYou:
    case DesktopMoviesTab.continueWatching:
    case DesktopMoviesTab.watchlist:
      break;
  }
}

/// 分档空态（样例 `Movies.tsx:83` 的 `Empty size="lg"`）。
class _MoviesEmpty extends StatelessWidget {
  const _MoviesEmpty({required this.tab});

  final DesktopMoviesTab tab;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final l10nIcons = switch (tab) {
      DesktopMoviesTab.favorites => DesktopIcons.heart,
      DesktopMoviesTab.watchlist => DesktopIcons.plus,
      DesktopMoviesTab.history ||
      DesktopMoviesTab.continueWatching => DesktopIcons.history,
      DesktopMoviesTab.anime => DesktopIcons.sparkle,
      _ => DesktopIcons.film,
    };
    final title = switch (tab) {
      DesktopMoviesTab.favorites => l10n.desktopMoviesEmptyFavoritesTitle,
      DesktopMoviesTab.watchlist => l10n.desktopMoviesEmptyWatchlistTitle,
      DesktopMoviesTab.series => l10n.desktopMoviesEmptySeriesTitle,
      DesktopMoviesTab.anime => l10n.desktopMoviesEmptyAnimeTitle,
      DesktopMoviesTab.history ||
      DesktopMoviesTab.continueWatching => l10n.desktopMoviesEmptyHistoryTitle,
      _ => l10n.libraryNoMovies,
    };
    final body = switch (tab) {
      DesktopMoviesTab.favorites => l10n.desktopMoviesEmptyFavoritesBody,
      DesktopMoviesTab.watchlist => l10n.desktopMoviesEmptyWatchlistBody,
      DesktopMoviesTab.series => l10n.desktopMoviesEmptySeriesBody,
      DesktopMoviesTab.anime => l10n.desktopMoviesEmptyAnimeBody,
      DesktopMoviesTab.history ||
      DesktopMoviesTab.continueWatching => l10n.desktopMoviesEmptyHistoryBody,
      _ => l10n.desktopMoviesEmptyLibraryBody,
    };
    return DesktopEmpty(
      icon: l10nIcons,
      message: title,
      description: body,
      large: true,
    );
  }
}

enum _MoviesSort { recent, rating, year, title }

class _Head extends StatelessWidget {
  const _Head({
    required this.tab,
    required this.title,
    required this.onChanged,
    required this.importAction,
    this.countLabel,
    this.showBack = false,
    this.onBack,
  });

  final DesktopMoviesTab tab;
  final String title;
  final String? countLabel;
  final bool showBack;
  final VoidCallback? onBack;
  final ValueChanged<DesktopMoviesTab> onChanged;
  final Widget importAction;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final activePrimary = desktopMoviesPrimaryTabs.contains(tab) ? tab : null;
    return DesktopPageHead(
      title: title,
      countLabel: countLabel,
      leading:
          showBack && onBack != null
              ? DesktopButton.iconOnly(
                icon: DesktopIcons.left,
                variant: DesktopButtonVariant.soft,
                subtle: true,
                topZone: true,
                tooltip: l10n.desktopForYou,
                onPressed: onBack,
              )
              : null,
      sticky: true,
      actionsRightAlignedWhenWrapped: true,
      actions: [
        DesktopSeg<DesktopMoviesTab>(
          options: desktopMoviesPrimaryTabs,
          value: activePrimary,
          topZone: true,
          labelOf:
              (value) => switch (value) {
                DesktopMoviesTab.forYou => l10n.desktopForYou,
                DesktopMoviesTab.movies => l10n.videoSectionFilms,
                DesktopMoviesTab.series => l10n.videoSectionSeries,
                DesktopMoviesTab.anime => l10n.videoSectionAnime,
                _ => l10n.desktopForYou,
              },
          onChanged: onChanged,
        ),
      ],
      secondaryActions: [
        for (final personal in desktopMoviesPersonalTabs)
          DesktopButton(
            label: switch (personal) {
              DesktopMoviesTab.favorites => l10n.photosTabFavorites,
              DesktopMoviesTab.watchlist => l10n.desktopWatchlist,
              DesktopMoviesTab.history => l10n.desktopHistory,
              _ => '',
            },
            icon: switch (personal) {
              DesktopMoviesTab.favorites => DesktopIcons.heart,
              DesktopMoviesTab.watchlist => DesktopIcons.bookmark,
              DesktopMoviesTab.history => DesktopIcons.history,
              _ => DesktopIcons.film,
            },
            variant:
                tab == personal
                    ? DesktopButtonVariant.primary
                    : DesktopButtonVariant.soft,
            subtle: tab != personal,
            topZone: true,
            onPressed: () => onChanged(personal),
          ),
        importAction,
      ],
    );
  }
}

/// 影视页右键「侧栏快速查看」：把条目折成详情坞数据，动作回调由坞传入活跃 context。
void _showMovieQuickLook(
  WidgetRef ref,
  AppLocalizations l10n,
  MovieVideoItem item,
) {
  final rawYear =
      item.releaseDate?.year.toString() ??
      item.metadata['year']?.toString().trim() ??
      '';
  final hasYear =
      item.metadataStatus.toUpperCase() != 'PENDING' && rawYear.isNotEmpty;
  final yearText = hasYear ? rawYear : '';
  final runtimeText = item.runtimeText.trim();
  final subtitle = [
    if (hasYear) yearText,
    if (runtimeText.isNotEmpty) runtimeText,
    if (item.genres.isNotEmpty) item.genres.join(' / '),
  ].join(' · ');
  final facts = <MapEntry<String, String>>[
    if (hasYear) MapEntry(l10n.desktopSortYear, yearText),
    if (runtimeText.isNotEmpty) MapEntry(l10n.musicFieldDuration, runtimeText),
    if (item.rating != null)
      MapEntry(l10n.desktopSortRating, '★ ${item.rating!.toStringAsFixed(1)}'),
    if (item.genres.isNotEmpty)
      MapEntry(l10n.desktopBookType, item.genres.join(' · ')),
  ];
  ref
      .read(desktopShellProvider.notifier)
      .showDetail(
        DesktopDetailData(
          id: 'film:${item.id}',
          kind: 'film',
          title: item.title,
          subtitle: subtitle.isEmpty ? null : subtitle,
          imageUrl:
              item.backdropImageUrl ??
              item.posterImageUrl ??
              item.posterUrl ??
              item.backdropUrl,
          badge:
              item.rating != null
                  ? '★ ${item.rating!.toStringAsFixed(1)}'
                  : null,
          about: item.overview,
          chips: item.castMembers.map((e) => e.name).take(8).toList(),
          factsLabel: l10n.desktopOpenDetails,
          facts: facts,
          primary: DesktopDetailAction(
            label: l10n.desktopPlay,
            icon: DesktopIcons.play,
            onPressed:
                (ctx, r) => desktopPush(ctx, DesktopRoutes.moviePlay(item.id)),
          ),
          secondary: DesktopDetailAction(
            label: l10n.desktopOpenDetails,
            icon: DesktopIcons.info,
            onPressed: (ctx, r) => desktopPush(ctx, movieDetailRoute(item)),
          ),
        ),
      );
}

void _showSeriesQuickLook(
  WidgetRef ref,
  AppLocalizations l10n,
  MovieSeries series,
) {
  final yearText =
      series.firstAirDate != null ? '${series.firstAirDate!.year}' : '';
  final subtitle = [
    if (yearText.isNotEmpty) yearText,
    if (series.genres.isNotEmpty) series.genres.join(' / '),
  ].join(' · ');
  final facts = <MapEntry<String, String>>[
    if (yearText.isNotEmpty) MapEntry(l10n.desktopSortYear, yearText),
    if (series.rating != null)
      MapEntry(
        l10n.desktopSortRating,
        '★ ${series.rating!.toStringAsFixed(1)}',
      ),
    if (series.genres.isNotEmpty)
      MapEntry(l10n.desktopBookType, series.genres.join(' · ')),
  ];
  final route = '/video/series/${series.id}';
  ref
      .read(desktopShellProvider.notifier)
      .showDetail(
        DesktopDetailData(
          id: 'series:${series.id}',
          kind: 'film',
          title: series.title,
          subtitle: subtitle.isEmpty ? l10n.videoSectionSeries : subtitle,
          imageUrl:
              series.backdropImageUrl ??
              series.posterImageUrl ??
              series.backdropUrl ??
              series.posterUrl,
          badge:
              series.rating != null
                  ? '★ ${series.rating!.toStringAsFixed(1)}'
                  : null,
          about: series.overview,
          factsLabel: l10n.desktopOpenDetails,
          facts: facts,
          primary: DesktopDetailAction(
            label: l10n.desktopOpenDetails,
            icon: DesktopIcons.info,
            onPressed: (ctx, r) => desktopPush(ctx, route),
          ),
        ),
      );
}

void _showContinueQuickLook(
  WidgetRef ref,
  AppLocalizations l10n,
  MovieContinueWatching item,
  String detailRoute,
) {
  final episodeTag =
      item.seasonNumber != null && item.episodeNumber != null
          ? 'S${item.seasonNumber}E${item.episodeNumber}'
          : null;
  final subtitle = [
    if (episodeTag != null) episodeTag,
    if (item.mediaType != null && item.mediaType!.isNotEmpty) item.mediaType!,
  ].join(' · ');
  ref
      .read(desktopShellProvider.notifier)
      .showDetail(
        DesktopDetailData(
          id: 'continue:${item.id}',
          kind: 'film',
          title: item.title,
          subtitle: subtitle.isEmpty ? null : subtitle,
          imageUrl: item.posterUrl,
          progress: (item.progressPercent / 100).clamp(0.0, 1.0),
          factsLabel: l10n.desktopOpenDetails,
          facts: [
            if (episodeTag != null)
              MapEntry(l10n.videoSectionSeries, episodeTag),
            MapEntry(
              l10n.desktopBookProgress,
              '${item.progressPercent.round()}%',
            ),
          ],
          primary: DesktopDetailAction(
            label: l10n.desktopContinue,
            icon: DesktopIcons.play,
            onPressed:
                (ctx, r) => desktopPush(ctx, DesktopRoutes.moviePlay(item.id)),
          ),
          secondary: DesktopDetailAction(
            label: l10n.desktopOpenDetails,
            icon: DesktopIcons.info,
            onPressed: (ctx, r) => desktopPush(ctx, detailRoute),
          ),
        ),
      );
}
