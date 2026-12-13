import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/desktop_backdrop_layer.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/desktop/pages/desktop_home_lists.dart';
import 'package:omninest/app/desktop/pages/desktop_home_sections.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_glass.dart';
import 'package:omninest/app/desktop/widgets/desktop_skeleton.dart';
import 'package:omninest/app/desktop/widgets/desktop_sky.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/files/file_dashboard.dart';
import 'package:omninest/features/music/music_portal.dart';
import 'package:omninest/features/photos/photo_dashboard.dart';
import 'package:omninest/features/portal/portal_weather.dart';
import 'package:omninest/features/reader/reader_dashboard.dart';
import 'package:omninest/features/video/video_dashboard.dart';

part 'desktop_home_hero.dart';
part 'desktop_home_shortcuts.dart';
part 'desktop_home_weather.dart';

/// 桌面首页（样例 `Home.tsx` + `quiet.css`）：两栏 Quiet Hero + 四格模块台账 +
/// 继续观看 + 此刻聆听 / 在读 + 最近照片 + 最近文件 / 动态。
///
/// 全部数据来自各模块的只读门面，没有演示占位：空库时每个分区落到各自的空态与入口。
class DesktopHomePage extends ConsumerStatefulWidget {
  const DesktopHomePage({super.key});

  /// 问候语与天象都跟当前时刻走。视觉基线需要确定的时刻，
  /// 测试在此注入固定时钟，生产路径始终读真实时间。
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  @override
  ConsumerState<DesktopHomePage> createState() => _DesktopHomePageState();
}

class _DesktopHomePageState extends ConsumerState<DesktopHomePage> {
  static const Duration _trunkGateTimeout = Duration(milliseconds: 500);
  static const Duration _clockRefreshInterval = Duration(seconds: 15);

  final ScrollController _scroll = ScrollController();
  Timer? _trunkGateTimer;
  Timer? _clockTimer;
  DateTime _now = DesktopHomePage.clock();
  bool _trunkGateReleased = false;

  bool _isAsyncSettled(AsyncValue<Object?> state) =>
      !(state.isLoading && !state.hasValue);

  bool _hasAnyCachedTrunk() {
    return ref.read(movieDashboardProvider).hasValue ||
        ref.read(photoDashboardProvider).hasValue ||
        ref.read(musicPortalSnapshotProvider).hasValue ||
        ref.read(readerDashboardProvider).hasValue;
  }

  bool _isCoreTrunkSettled() {
    // 已有任一核心模块缓存时立即直出（对齐原型 ui.tsx:169-178 会话内不再重复闪骨架）；
    // 仅冷启动完全无缓存时等待核心概览与存储统计或 500ms 软超时门控。
    if (_hasAnyCachedTrunk()) {
      return true;
    }
    return _isAsyncSettled(ref.read(movieDashboardProvider)) &&
        _isAsyncSettled(ref.read(photoDashboardProvider)) &&
        _isAsyncSettled(ref.read(musicPortalSnapshotProvider)) &&
        _isAsyncSettled(ref.read(readerDashboardProvider)) &&
        _isAsyncSettled(ref.read(fileStorageStatsProvider));
  }

  @override
  void initState() {
    super.initState();
    _now = DesktopHomePage.clock();
    // 对齐样例 Home.tsx:25：每 15s 检查一次时间，跨分钟或跨时段时刷新问候与天象。
    _clockTimer = Timer.periodic(_clockRefreshInterval, (_) {
      if (!mounted) return;
      final next = DesktopHomePage.clock();
      if (next.minute != _now.minute ||
          next.hour != _now.hour ||
          next.day != _now.day) {
        setState(() => _now = next);
      }
    });
    // 已有缓存时直出不闪；冷启动无缓存时启动 500ms 软超时门控。
    if (_isCoreTrunkSettled()) {
      _trunkGateReleased = true;
    } else {
      _trunkGateTimer = Timer(_trunkGateTimeout, () {
        if (!mounted || _trunkGateReleased) {
          return;
        }
        setState(() => _trunkGateReleased = true);
      });
    }
  }

  @override
  void dispose() {
    _trunkGateTimer?.cancel();
    _clockTimer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final now = DesktopHomePage.clock();
    _now = now;
    final hour = now.hour + now.minute / 60;
    final user = ref.watch(authSessionProvider).asData?.value.user;
    final fullName =
        (user?.displayName?.trim().isNotEmpty ?? false)
            ? user!.displayName!.trim()
            : (user?.username ?? '');
    final firstName = fullName.split(' ').first;
    final appearance = ref.watch(desktopAppearanceProvider);
    final compact = appearance.compact;

    final movieSnapshot = ref.watch(
      movieDashboardProvider.select((state) {
        final dashboard = state.asData?.value;
        final resume =
            dashboard != null && dashboard.continueWatching.isNotEmpty
                ? dashboard.continueWatching.first
                : null;
        return (
          count: dashboard?.stats.movieCount ?? 0,
          seriesCount: dashboard?.stats.seriesCount ?? 0,
          inProgressCount: dashboard?.continueWatching.length ?? 0,
          resumeId: resume?.id,
          resumeSeriesId: resume?.seriesId,
          resumeTitle: resume?.title,
          resumeArtUrl: resume?.posterUrl,
          resumeMediaType: resume?.mediaType,
          resumeProgress: resume?.progressPercent ?? 0,
          loading: state.isLoading && !state.hasValue,
          failed: state.hasError && !state.hasValue,
        );
      }),
    );
    final photoSnapshot = ref.watch(
      photoDashboardProvider.select((state) {
        return (
          count: state.asData?.value.totalPhotos ?? 0,
          addedToday: state.asData?.value.itemsAddedToday ?? 0,
          loading: state.isLoading && !state.hasValue,
          failed: state.hasError && !state.hasValue,
        );
      }),
    );
    final readerSnapshot = ref.watch(
      readerDashboardProvider.select((state) {
        return (
          total: state.asData?.value.overview.totalItems ?? 0,
          loading: state.isLoading && !state.hasValue,
          failed: state.hasError && !state.hasValue,
        );
      }),
    );
    final readingStats = ref.watch(
      readerStatsProvider.select((state) {
        return (streak: state.asData?.value.currentStreak ?? 0);
      }),
    );
    final storageLoading = ref.watch(
      fileStorageStatsProvider.select(
        (state) => state.isLoading && !state.hasValue,
      ),
    );
    final musicSnapshot = ref.watch(
      musicPortalSnapshotProvider.select((state) {
        final music = state.asData?.value;
        final track = music?.featuredTrack ?? music?.activeTrack;
        return (
          trackId: track?.id,
          listeningHours: (music?.weekListeningSeconds ?? 0) / 3600,
          trackCount: music?.trackCount ?? 0,
          loading: state.isLoading && !state.hasValue,
          failed: state.hasError && !state.hasValue,
        );
      }),
    );
    final weather = ref.watch(
      realtimeWeatherProvider.select((state) => state.asData?.value),
    );
    final backdropActive =
        DesktopShellScope.isHosted(context)
            ? DesktopShellScope.isBackdropActive(context)
            : desktopBackdropVisibleForRoute(ref, DesktopRoutes.home);

    final greeting =
        hour < 5
            ? l10n.desktopGreetingNight
            : hour < 12
            ? l10n.desktopGreetingMorning
            : hour < 18
            ? l10n.desktopGreetingAfternoon
            : l10n.desktopGreetingEvening;
    final homeContentLoading =
        movieSnapshot.loading ||
        photoSnapshot.loading ||
        musicSnapshot.loading ||
        readerSnapshot.loading;
    final homeContentFailed =
        movieSnapshot.failed ||
        photoSnapshot.failed ||
        musicSnapshot.failed ||
        readerSnapshot.failed;

    final coreTrunkReady = !homeContentLoading && !storageLoading;
    if (coreTrunkReady && !_trunkGateReleased) {
      _trunkGateReleased = true;
      _trunkGateTimer?.cancel();
      _trunkGateTimer = null;
    }
    final trunkLoading = !_trunkGateReleased;

    final resumeSubtitleParts = <String>[
      if ((movieSnapshot.resumeMediaType ?? '').isNotEmpty)
        switch (movieSnapshot.resumeMediaType!.toUpperCase()) {
          'EPISODE' || 'SERIES' => l10n.videoSectionSeries,
          'MOVIE' => l10n.videoSectionFilms,
          _ => movieSnapshot.resumeMediaType!,
        },
      if (movieSnapshot.resumeId != null)
        l10n.desktopPercentLeft(
          (100 - movieSnapshot.resumeProgress).round().clamp(0, 100),
        ),
    ];

    return Scrollbar(
      controller: _scroll,
      child: SingleChildScrollView(
        key: const PageStorageKey<String>('desktop-home-scroll'),
        controller: _scroll,
        child: DesktopPage(
          topPadding:
              compact
                  ? DesktopMetrics.pageTopPaddingCompact
                  : DesktopMetrics.pageTopPadding,
          children: [
            DesktopSkeletonSwitcher(
              regionId: 'home-trunk',
              hasData: !trunkLoading,
              loading: trunkLoading,
              skeleton: const _HomeTrunkSkeleton(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _QuietHero(
                    showSky: !backdropActive,
                    dateLabel: DateFormat.MMMMEEEEd(locale).format(now),
                    greeting: greeting,
                    firstName: firstName,
                    hour: hour,
                    weather: weather,
                    contentFailed: homeContentFailed,
                    retryLabel: l10n.commonRetry,
                    onRetryContent: () {
                      ref.invalidate(movieDashboardProvider);
                      ref.invalidate(photoDashboardProvider);
                      ref.invalidate(musicPortalSnapshotProvider);
                      ref.invalidate(readerDashboardProvider);
                    },
                    reduceMotion: appearance.reduceMotion,
                    backdropActive: backdropActive,
                    compact: compact,
                    weatherFahrenheit: appearance.weatherFahrenheit,
                    resumeTitle: movieSnapshot.resumeTitle,
                    resumeArtUrl: movieSnapshot.resumeArtUrl,
                    resumeSubtitle: resumeSubtitleParts.join(' · '),
                    resumeProgress: movieSnapshot.resumeProgress,
                    onResume:
                        movieSnapshot.resumeId == null
                            ? null
                            : () => context.push(
                              DesktopRoutes.moviePlay(movieSnapshot.resumeId!),
                            ),
                    onOpenWindow: () {
                      final id = movieSnapshot.resumeId;
                      if (id == null) {
                        context.go(DesktopRoutes.movies);
                        return;
                      }
                      ref
                          .read(desktopShellProvider.notifier)
                          .showDetail(
                            DesktopDetailData(
                              id: 'film:$id',
                              kind: 'film',
                              title: movieSnapshot.resumeTitle ?? '',
                              subtitle: resumeSubtitleParts.join(' · '),
                              imageUrl: movieSnapshot.resumeArtUrl,
                              progress: movieSnapshot.resumeProgress / 100,
                              factsLabel: l10n.desktopOpenDetails,
                              primary: DesktopDetailAction(
                                label: l10n.desktopPlay,
                                icon: DesktopIcons.play,
                                onPressed:
                                    (ctx, r) => desktopPush(
                                      ctx,
                                      DesktopRoutes.moviePlay(id),
                                    ),
                              ),
                              secondary: DesktopDetailAction(
                                label: l10n.desktopOpenDetails,
                                icon: DesktopIcons.info,
                                onPressed:
                                    (ctx, r) => desktopPush(
                                      ctx,
                                      movieDetailRouteFromIds(
                                        videoItemId: id,
                                        seriesId: movieSnapshot.resumeSeriesId,
                                      ),
                                    ),
                              ),
                            ),
                          );
                    },
                    onStartListening: () {
                      final trackId = musicSnapshot.trackId;
                      if (trackId == null) {
                        context.go(DesktopRoutes.music);
                        return;
                      }
                      ref
                          .read(musicPortalActionsProvider)
                          .playTrackById(trackId);
                      context.push(DesktopRoutes.nowPlaying);
                    },
                  ),
                  _QuietShortcuts(
                    movieCount: movieSnapshot.count + movieSnapshot.seriesCount,
                    moviesInProgress: movieSnapshot.inProgressCount,
                    trackCount: musicSnapshot.trackCount,
                    listeningHours: musicSnapshot.listeningHours,
                    photoCount: photoSnapshot.count,
                    photosAddedToday: photoSnapshot.addedToday,
                    bookCount: readerSnapshot.total,
                    readingStreak: readingStats.streak,
                    backdropActive: backdropActive,
                    compact: compact,
                  ),
                  DesktopSection(
                    quiet: true,
                    eyebrow: l10n.desktopHomeQuietInProgress,
                    title: l10n.desktopContinueWatching,
                    actionLabel: l10n.desktopAllMovies,
                    onAction: () => context.go(DesktopRoutes.movies),
                    child: const DesktopContinueRail(),
                  ),
                ],
              ),
            ),
            const DesktopNewMoviesSection(),
            _TwoColumns(
              left: DesktopSection(
                quiet: true,
                eyebrow: l10n.desktopHomeQuietMadeForMoment,
                title: l10n.desktopEveningListening,
                actionLabel: l10n.desktopOpenMusic,
                onAction: () => context.go(DesktopRoutes.music),
                child: const DesktopListeningRow(),
              ),
              right: DesktopSection(
                quiet: true,
                eyebrow: l10n.desktopBooksEyebrow,
                title: l10n.desktopCurrentlyReading,
                actionLabel: l10n.desktopOpenReader,
                onAction: () => context.go(DesktopRoutes.reader),
                child: const DesktopReadingCard(),
              ),
            ),
            DesktopSection(
              quiet: true,
              eyebrow: l10n.desktopFreshArrivals,
              title: l10n.desktopRecentPhotos,
              actionLabel: l10n.desktopOpenPhotos,
              onAction: () => context.go(DesktopRoutes.photos),
              child: const DesktopPhotoStrip(),
            ),
            _TwoColumns(
              equal: true,
              left: DesktopSection(
                quiet: true,
                title: l10n.desktopRecentFiles,
                actionLabel: l10n.desktopOpenFiles,
                onAction: () => context.go(DesktopRoutes.files),
                child: const DesktopRecentFiles(),
              ),
              right: DesktopSection(
                quiet: true,
                title: l10n.desktopActivity,
                actionLabel: l10n.desktopNotifications,
                onAction:
                    () => ref
                        .read(desktopShellProvider.notifier)
                        .togglePanel(DesktopPanel.notifications),
                child: const DesktopActivityTimeline(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 首屏主干联合骨架：对齐 Quiet Hero + 四格模块台账 + 三栏 Continue 网格。
class _HomeTrunkSkeleton extends StatelessWidget {
  const _HomeTrunkSkeleton();

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              flex: 85,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  DesktopSkeletonBox(
                    width: 120,
                    height: 10,
                    radius: 4,
                    index: 0,
                  ),
                  SizedBox(height: 22),
                  DesktopSkeletonBox(
                    width: 260,
                    height: 48,
                    radius: 8,
                    index: 1,
                  ),
                  SizedBox(height: 12),
                  DesktopSkeletonBox(
                    width: 180,
                    height: 48,
                    radius: 8,
                    index: 2,
                  ),
                  SizedBox(height: 22),
                  DesktopSkeletonBox(
                    width: 240,
                    height: 14,
                    radius: 5,
                    index: 3,
                  ),
                  SizedBox(height: 24),
                  DesktopSkeletonBox(
                    width: 240,
                    height: 48,
                    radius: 24,
                    index: 4,
                  ),
                ],
              ),
            ),
            SizedBox(width: 42),
            Expanded(
              flex: 145,
              child: DesktopSkeletonBox(height: 350, radius: 10, index: 5),
            ),
          ],
        ),
        const SizedBox(height: 34),
        Container(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: skin.line),
              bottom: BorderSide(color: skin.line),
            ),
          ),
          child: Row(
            children: [
              for (var i = 0; i < 4; i++)
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
                    decoration: BoxDecoration(
                      border: Border(
                        left:
                            i > 0
                                ? BorderSide(color: skin.line)
                                : BorderSide.none,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        DesktopSkeletonBox(
                          width: 90,
                          height: 12,
                          radius: 4,
                          index: i * 3,
                        ),
                        const SizedBox(height: 18),
                        DesktopSkeletonBox(
                          width: 110,
                          height: 34,
                          radius: 6,
                          index: i * 3 + 1,
                        ),
                        const SizedBox(height: 8),
                        DesktopSkeletonBox(
                          width: 140,
                          height: 11,
                          radius: 4,
                          index: i * 3 + 2,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 44),
        const DesktopSkeletonBox(width: 168, height: 22, radius: 6, index: 1),
        const SizedBox(height: 17),
        Row(
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 19),
              Expanded(
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: DesktopSkeletonBox(radius: 8, index: i),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 32),
      ],
    );
  }
}

/// 样例 `.home .cols-2`：宽屏 `1.2fr 1fr`（gap 32），950px 以下叠成单列。
class _TwoColumns extends StatelessWidget {
  const _TwoColumns({
    required this.left,
    required this.right,
    this.equal = false,
  });

  final Widget left;
  final Widget right;
  final bool equal;

  @override
  Widget build(BuildContext context) {
    final viewportWidth = MediaQuery.sizeOf(context).width;
    if (viewportWidth <= 950) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [left, right],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: equal ? 10 : 12, child: left),
        const SizedBox(width: 32),
        Expanded(flex: 10, child: right),
      ],
    );
  }
}
