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
import 'package:omninest/app/desktop/pages/desktop_home_albums_strip.dart';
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

    // 桌面端由 OmniNestScrollBehavior 统一挂载单一 Scrollbar，并切为 DesktopSliverPage
    // 按分区 Sliver 懒加载，降低冷启动构建与滚动重排开销。
    return DesktopSliverPage(
      scrollStorageKey: const PageStorageKey<String>('desktop-home-scroll'),
      controller: _scroll,
      topPadding:
          compact
              ? DesktopMetrics.pageTopPaddingCompact
              : DesktopMetrics.pageTopPadding,
      slivers: [
        SliverToBoxAdapter(
          child: DesktopSkeletonSwitcher(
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
                    desktopPush(
                      context,
                      movieDetailRouteFromIds(
                        videoItemId: id,
                        seriesId: movieSnapshot.resumeSeriesId,
                      ),
                    );
                  },
                  onStartListening: () {
                    final trackId = musicSnapshot.trackId;
                    if (trackId == null) {
                      context.go(DesktopRoutes.music);
                      return;
                    }
                    ref.read(musicPortalActionsProvider).playTrackById(trackId);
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
        ),
        const SliverToBoxAdapter(child: DesktopNewMoviesSection()),
        SliverToBoxAdapter(
          child: _TwoColumns(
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
        ),
        const SliverToBoxAdapter(child: DesktopHomeAlbumsSection()),
        SliverToBoxAdapter(
          child: DesktopSection(
            quiet: true,
            eyebrow: l10n.desktopFreshArrivals,
            title: l10n.desktopRecentPhotos,
            actionLabel: l10n.desktopOpenPhotos,
            onAction: () => context.go(DesktopRoutes.photos),
            child: const DesktopPhotoStrip(),
          ),
        ),
        SliverToBoxAdapter(
          child: _TwoColumns(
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
        ),
      ],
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

/// Quiet Space 首页两栏 Hero（样例 `Home.tsx:36-68` + `quiet.css:47-64, 154-180`）。
///
/// 左侧为日期眉标、衬线问候与主续播胶囊；右侧为 10px 圆角视窗卡与
/// 叠在右上角的毛玻璃天气卡。自定义壁纸在场时，右侧视窗自动退让背景并
/// 给左侧文案增加柔和底影保证可读性。
class _QuietHero extends StatelessWidget {
  const _QuietHero({
    required this.showSky,
    required this.contentFailed,
    required this.retryLabel,
    required this.onRetryContent,
    required this.dateLabel,
    required this.greeting,
    required this.firstName,
    required this.hour,
    required this.weather,
    required this.reduceMotion,
    required this.backdropActive,
    required this.compact,
    required this.weatherFahrenheit,
    required this.onStartListening,
    this.resumeTitle,
    this.resumeArtUrl,
    this.resumeSubtitle,
    this.resumeProgress = 0,
    this.onResume,
    this.onOpenWindow,
  });

  final bool showSky;
  final bool contentFailed;
  final String retryLabel;
  final VoidCallback onRetryContent;
  final String dateLabel;
  final String greeting;
  final String firstName;
  final double hour;
  final WeatherData? weather;
  final bool reduceMotion;
  final bool backdropActive;
  final bool compact;
  final bool weatherFahrenheit;
  final VoidCallback onStartListening;
  final String? resumeTitle;
  final String? resumeArtUrl;
  final String? resumeSubtitle;
  final double resumeProgress;
  final VoidCallback? onResume;
  final VoidCallback? onOpenWindow;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final narrow = width <= 700;
    final medium = width <= 1180;
    final gap =
        compact
            ? 28.0
            : medium
            ? 25.0
            : 42.0;

    final intro = _QuietIntro(
      dateLabel: dateLabel,
      greeting: greeting,
      firstName: firstName,
      narrow: narrow,
      backdropActive: backdropActive,
      contentFailed: contentFailed,
      retryLabel: retryLabel,
      onRetryContent: onRetryContent,
      resumeTitle: resumeTitle,
      resumeProgress: resumeProgress,
      onResume: onResume,
      onFallbackAction: onStartListening,
    );

    final stage = _QuietStage(
      showSky: showSky,
      hour: hour,
      weather: weather,
      reduceMotion: reduceMotion,
      backdropActive: backdropActive,
      narrow: narrow,
      weatherFahrenheit: weatherFahrenheit,
      resumeTitle: resumeTitle,
      resumeArtUrl: resumeArtUrl,
      resumeSubtitle: resumeSubtitle,
      resumeProgress: resumeProgress,
      onOpenWindow: onOpenWindow,
    );

    final densityDuration = DesktopMotion.of(context, DesktopMotion.soft);

    if (narrow) {
      return AnimatedPadding(
        duration: densityDuration,
        curve: DesktopMotion.ease,
        padding: EdgeInsets.only(bottom: compact ? 16 : 34),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            intro,
            AnimatedContainer(
              duration: densityDuration,
              curve: DesktopMotion.ease,
              height: gap,
            ),
            stage,
          ],
        ),
      );
    }

    return AnimatedPadding(
      duration: densityDuration,
      curve: DesktopMotion.ease,
      padding: EdgeInsets.only(bottom: compact ? 16 : 34),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(flex: medium ? 90 : 85, child: intro),
          AnimatedContainer(
            duration: densityDuration,
            curve: DesktopMotion.ease,
            width: gap,
          ),
          Expanded(flex: medium ? 125 : 145, child: stage),
        ],
      ),
    );
  }
}

class _QuietIntro extends StatelessWidget {
  const _QuietIntro({
    required this.dateLabel,
    required this.greeting,
    required this.firstName,
    required this.narrow,
    required this.backdropActive,
    required this.contentFailed,
    required this.retryLabel,
    required this.onRetryContent,
    required this.onFallbackAction,
    this.resumeTitle,
    this.resumeProgress = 0,
    this.onResume,
  });

  final String dateLabel;
  final String greeting;
  final String firstName;
  final bool narrow;
  final bool backdropActive;
  final bool contentFailed;
  final String retryLabel;
  final VoidCallback onRetryContent;
  final VoidCallback onFallbackAction;
  final String? resumeTitle;
  final double resumeProgress;
  final VoidCallback? onResume;

  @override
  Widget build(BuildContext context) {
    final tone = DesktopCanvasTextTone.of(context, topZone: true);
    final l10n = AppLocalizations.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final heroStyle = DesktopType.quietHeroTitle(
      tone.text,
      width,
    ).copyWith(shadows: tone.textShadows);
    final accentStyle = heroStyle.copyWith(
      color: tone.accent,
      fontStyle: FontStyle.italic,
      shadows: tone.textShadows,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          dateLabel.toUpperCase(),
          style: DesktopType.quietEyebrow(
            tone.text3,
          ).copyWith(shadows: tone.textShadows),
        ),
        SizedBox(height: narrow ? 15 : 23),
        Text.rich(
          TextSpan(
            style: heroStyle,
            children: [
              TextSpan(text: '$greeting,'),
              TextSpan(text: narrow ? ' ' : '\n'),
              if (firstName.isNotEmpty)
                TextSpan(text: '$firstName.', style: accentStyle),
            ],
          ),
        ),
        const SizedBox(height: 21),
        // 样例 quiet.css:51 `.quiet-intro p`：12px / line-height 1.9。
        Text(
          l10n.desktopHomeQuietSubtitle,
          style: DesktopType.caption(
            tone.text2,
          ).copyWith(height: 1.9, shadows: tone.textShadows),
        ),
        const SizedBox(height: 24),
        if (contentFailed)
          DesktopButton(
            label: retryLabel,
            icon: DesktopIcons.retry,
            variant: DesktopButtonVariant.soft,
            onPressed: onRetryContent,
          )
        else
          _QuietResumeButton(
            title:
                resumeTitle != null
                    ? l10n.desktopHomeQuietResumeTitle
                    : l10n.desktopStartListening,
            subtitle:
                resumeTitle != null
                    ? '$resumeTitle · ${resumeProgress.round()}%'
                    : l10n.desktopNavMusic,
            icon: resumeTitle != null ? DesktopIcons.play : DesktopIcons.music,
            onTap: onResume ?? onFallbackAction,
          ),
      ],
    );
  }
}

class _QuietResumeButton extends StatefulWidget {
  const _QuietResumeButton({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  State<_QuietResumeButton> createState() => _QuietResumeButtonState();
}

class _QuietResumeButtonState extends State<_QuietResumeButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final hoverBg = Color.lerp(skin.panel, skin.accent, 0.08)!;
    final hoverBorder = Color.lerp(skin.line2, skin.accent, 0.60)!;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedScale(
          duration: DesktopMotion.of(context, DesktopMotion.fast),
          curve: DesktopMotion.ease,
          scale: _pressed ? 0.98 : 1.0,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(end: _hovered ? 1.0 : 0.0),
            duration: DesktopMotion.of(context, DesktopMotion.soft),
            curve: DesktopMotion.ease,
            builder: (context, hoverT, child) {
              // 使用标量 hoverT 驱动悬停染色，背景与描边随 AnimatedTheme 同步变色，不二次滞后。
              final bg = Color.lerp(skin.panel, hoverBg, hoverT)!;
              final border = Color.lerp(skin.line2, hoverBorder, hoverT)!;
              final shadowColor =
                  Color.lerp(
                    Colors.black.withValues(alpha: skin.isDark ? 0.50 : 0.16),
                    Color.lerp(
                      Colors.black,
                      skin.accent,
                      0.70,
                    )!.withValues(alpha: skin.isDark ? 0.60 : 0.32),
                    hoverT,
                  )!;
              return Transform.translate(
                offset: Offset(0, -2.0 * hoverT),
                child: Container(
                  decoration: BoxDecoration(
                    // 样例 quiet.css:154-155：纯 panel 材质 + hover 8% 强调色染底与 60% 强调色描边。
                    color: bg,
                    borderRadius: BorderRadius.circular(
                      DesktopMetrics.radiusPill,
                    ),
                    border: Border.all(color: border),
                    boxShadow: [
                      BoxShadow(
                        color: shadowColor,
                        blurRadius: 24 + 4 * hoverT,
                        spreadRadius: -18,
                        offset: Offset(0, 10 + 6 * hoverT),
                      ),
                    ],
                  ),
                  child: child,
                ),
              );
            },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(DesktopMetrics.radiusPill),
              child: Stack(
                children: [
                  // 样例 quiet.css:154 `inset 0 1px 0 color-mix(#fff 40%, transparent)` 顶边微光。
                  Positioned(
                    top: 0,
                    left: 16,
                    right: 16,
                    height: 1,
                    child: IgnorePointer(
                      child: ColoredBox(
                        color: Colors.white.withValues(
                          alpha: skin.isDark ? 0.14 : 0.40,
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 6, 16, 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedScale(
                          duration: DesktopMotion.of(
                            context,
                            DesktopMotion.soft,
                          ),
                          curve: DesktopMotion.spring,
                          scale: _hovered ? 1.08 : 1.0,
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: skin.accent,
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  left:
                                      widget.icon == DesktopIcons.play ? 2 : 0,
                                ),
                                child: Icon(
                                  widget.icon,
                                  size: 14,
                                  color: skin.accentInk,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 13),
                        Flexible(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 220),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // 样例 quiet.css:162-163：主标题 12px w600，副标题 10px text3。
                                Text(
                                  widget.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: DesktopType.caption(
                                    skin.text,
                                  ).copyWith(
                                    fontWeight: FontWeight.w600,
                                    height: 1.25,
                                    letterSpacing: -0.06,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  widget.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: DesktopType.quietMicro(skin.text3),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        AnimatedContainer(
                          duration: DesktopMotion.of(
                            context,
                            DesktopMotion.soft,
                          ),
                          curve: DesktopMotion.ease,
                          transform: Matrix4.translationValues(
                            _hovered ? 4 : 0,
                            0,
                            0,
                          ),
                          child: Icon(
                            DesktopIcons.east,
                            size: 16,
                            color: _hovered ? skin.accent : skin.text3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QuietStage extends StatelessWidget {
  const _QuietStage({
    required this.showSky,
    required this.hour,
    required this.weather,
    required this.reduceMotion,
    required this.backdropActive,
    required this.narrow,
    required this.weatherFahrenheit,
    this.resumeTitle,
    this.resumeArtUrl,
    this.resumeSubtitle,
    this.resumeProgress = 0,
    this.onOpenWindow,
  });

  final bool showSky;
  final double hour;
  final WeatherData? weather;
  final bool reduceMotion;
  final bool backdropActive;
  final bool narrow;
  final bool weatherFahrenheit;
  final String? resumeTitle;
  final String? resumeArtUrl;
  final String? resumeSubtitle;
  final double resumeProgress;
  final VoidCallback? onOpenWindow;

  @override
  Widget build(BuildContext context) {
    final isDay = hour >= 5.5 && hour < 20.5;
    final window = _QuietWindow(
      showSky: showSky,
      hour: hour,
      isDay: isDay,
      weather: weather,
      reduceMotion: reduceMotion,
      narrow: narrow,
      resumeTitle: resumeTitle,
      resumeArtUrl: resumeArtUrl,
      resumeSubtitle: resumeSubtitle,
      resumeProgress: resumeProgress,
      onTap: onOpenWindow,
    );

    final weatherCard = _QuietWeatherGlass(
      weather: weather,
      isDay: isDay,
      compact: narrow,
      backdropActive: backdropActive,
      fahrenheit: weatherFahrenheit,
      onTap: () => desktopGo(context, DesktopRoutes.settingsWeather),
    );

    if (narrow) {
      // 窄屏同样将无底纯文本天气叠于视窗右上角暗角之上，避免白字越出视窗落到浅色画布上并留下死白空隙。
      return Stack(
        children: [
          window,
          Positioned(
            top: 16,
            right: 16,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 196),
              child: weatherCard,
            ),
          ),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final weatherWidth = math.min(280.0, constraints.maxWidth - 36.0);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            window,
            if (weatherWidth >= 180)
              Positioned(
                top: 18,
                right: 22,
                width: weatherWidth,
                child: weatherCard,
              ),
          ],
        );
      },
    );
  }
}

class _QuietWindow extends StatefulWidget {
  const _QuietWindow({
    required this.showSky,
    required this.hour,
    required this.isDay,
    required this.weather,
    required this.reduceMotion,
    required this.narrow,
    this.resumeTitle,
    this.resumeArtUrl,
    this.resumeSubtitle,
    this.resumeProgress = 0,
    this.onTap,
  });

  final bool showSky;
  final double hour;
  final bool isDay;
  final WeatherData? weather;
  final bool reduceMotion;
  final bool narrow;
  final String? resumeTitle;
  final String? resumeArtUrl;
  final String? resumeSubtitle;
  final double resumeProgress;
  final VoidCallback? onTap;

  @override
  State<_QuietWindow> createState() => _QuietWindowState();
}

class _QuietWindowState extends State<_QuietWindow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final height =
        widget.narrow ? 300.0 : (viewportWidth * 0.29).clamp(310.0, 430.0);
    final hasArt =
        widget.resumeArtUrl != null && widget.resumeArtUrl!.isNotEmpty;
    final condition =
        widget.weather == null
            ? DesktopSkyCondition.clear
            : desktopSkyConditionOf(
              iconCode: widget.weather!.icon,
              text: widget.weather!.text,
            );

    return MouseRegion(
      cursor:
          widget.onTap != null
              ? SystemMouseCursors.click
              : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: DesktopOutsetShadow(
          borderRadius: BorderRadius.circular(10),
          shadows: const [
            BoxShadow(
              color: Color(0xCC000000),
              blurRadius: 65,
              spreadRadius: -40,
              offset: Offset(0, 25),
            ),
          ],
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Container(
              height: height,
              // 有海报图时底色压暗为 stageBlack，避免悬停放大期间非整数 DPI
              // 抗锯齿把浅灰绿 quietWindowBase 渗到卡片左侧形成亮边痕迹。
              color:
                  hasArt
                      ? DesktopPalette.stageBlack
                      : DesktopPalette.quietWindowBase,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (hasArt)
                    Positioned(
                      left: -2,
                      top: -2,
                      right: -2,
                      bottom: -2,
                      child: AnimatedScale(
                        duration: DesktopMotion.of(
                          context,
                          DesktopMotion.quietWindowHover,
                        ),
                        curve: Curves.ease,
                        scale: _hovered ? 1.035 : 1.0,
                        child: ColorFiltered(
                          colorFilter: desktopColorGrade(
                            saturation: 0.65,
                            brightness: 0.80,
                          ),
                          child: DesktopImage(
                            url: widget.resumeArtUrl!,
                            cacheWidth: (viewportWidth * 1.2).round().clamp(
                              960,
                              1800,
                            ),
                            fit: BoxFit.cover,
                            fallbackIcon: DesktopIcons.film,
                          ),
                        ),
                      ),
                    )
                  else if (widget.showSky)
                    Positioned(
                      left: -2,
                      top: -2,
                      right: -2,
                      bottom: -2,
                      child: RepaintBoundary(
                        child: ColorFiltered(
                          colorFilter: desktopColorGrade(saturation: 0.82),
                          child: DesktopSky(
                            condition: condition,
                            hour: widget.hour,
                            isDay: widget.isDay,
                            reduceMotion: widget.reduceMotion,
                          ),
                        ),
                      ),
                    ),
                  // quiet.css:55 底部与顶部两道暗纱，外扩 2px 避免边缘亚像素漏底。
                  const Positioned(
                    left: -2,
                    top: -2,
                    right: -2,
                    bottom: -2,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [Color(0xD40F1613), Color(0x000F1613)],
                          stops: [0.0, 0.70],
                        ),
                      ),
                    ),
                  ),
                  const Positioned(
                    left: -2,
                    top: -2,
                    right: -2,
                    bottom: -2,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x3B0A120F), Color(0x000A120F)],
                          stops: [0.0, 0.35],
                        ),
                      ),
                    ),
                  ),
                  // 右上角自然羽化暗角（挂在整幅视窗层上而非裁切小盒，供纯透明天气排版托底）。
                  const Positioned(
                    left: -2,
                    top: -2,
                    right: -2,
                    bottom: -2,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment(0.95, -0.95),
                          radius: 0.92,
                          colors: [
                            DesktopPalette.quietWindowCornerScrimNear,
                            DesktopPalette.quietWindowCornerScrimMid,
                            DesktopPalette.quietWindowCornerScrimClear,
                          ],
                          stops: [0.0, 0.44, 1.0],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 23,
                    left: 25,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 4,
                          height: 4,
                          decoration: const BoxDecoration(
                            color: DesktopPalette.quietWindowDot,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          (widget.resumeTitle != null
                                  ? l10n.desktopContinueWatching
                                  : l10n.desktopHomeQuietMoment)
                              .toUpperCase(),
                          style: DesktopType.quietMicro(
                            DesktopPalette.quietWindowInk,
                          ),
                        ),
                        if (widget.resumeTitle != null &&
                            widget.resumeProgress > 0) ...[
                          const SizedBox(width: 8),
                          Text(
                            '· ${widget.resumeProgress.round()}%',
                            style: DesktopType.quietMicro(
                              DesktopPalette.quietWindowInk.withValues(
                                alpha: 0.82,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Positioned(
                    left: 28,
                    right: 28,
                    bottom: 29,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                l10n.desktopHomeQuietFromMovies.toUpperCase(),
                                style: DesktopType.quietMicro(
                                  DesktopPalette.quietWindowInk.withValues(
                                    alpha: 0.65,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 9),
                              Text(
                                widget.resumeTitle ?? l10n.desktopNavMovies,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: DesktopType.quietWindowTitle(
                                  DesktopPalette.quietWindowInk,
                                  viewportWidth,
                                ),
                              ),
                              if (widget.resumeSubtitle != null &&
                                  widget.resumeSubtitle!.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  widget.resumeSubtitle!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: DesktopType.quietMicro(
                                    DesktopPalette.quietWindowInk.withValues(
                                      alpha: 0.60,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 15),
                        Container(
                          width: 35,
                          height: 35,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.27),
                            ),
                          ),
                          child: const Center(
                            child: Icon(
                              DesktopIcons.east,
                              size: 19,
                              color: DesktopPalette.quietWindowInk,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Quiet Space 首页四模块台账（样例 `Home.tsx:69-76` + `quiet.css:92, 192-257`）。
///
/// 顶底 hairline 分隔线配合四列 14px 列间距与每格左侧 hairline；悬停任一格时
/// 图标、数字与右箭头平滑转为模块主题色、说明文字提亮、其余三格柔和退暗至 50%，
/// 无顶部横条（样例 `quiet.css:195` 末尾 `inset: auto` 使 `::before` 宽为 0 不渲染）。
class _QuietShortcuts extends StatefulWidget {
  const _QuietShortcuts({
    required this.movieCount,
    required this.moviesInProgress,
    required this.trackCount,
    required this.listeningHours,
    required this.photoCount,
    required this.photosAddedToday,
    required this.bookCount,
    required this.readingStreak,
    required this.backdropActive,
    required this.compact,
  });

  final int movieCount;
  final int moviesInProgress;
  final int trackCount;
  final double listeningHours;
  final int photoCount;
  final int photosAddedToday;
  final int bookCount;
  final int readingStreak;
  final bool backdropActive;
  final bool compact;

  @override
  State<_QuietShortcuts> createState() => _QuietShortcutsState();
}

class _QuietShortcutsState extends State<_QuietShortcuts> {
  int? _hoveredIndex;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final fmt = NumberFormat.decimalPattern(locale);

    final items = <_ShortcutEntry>[
      _ShortcutEntry(
        route: DesktopRoutes.movies,
        icon: DesktopIcons.film,
        label: l10n.desktopNavMovies,
        numText: fmt.format(widget.movieCount),
        unit: l10n.desktopHomeQuietUnitTitles,
        detail: l10n.desktopHomeQuietMoviesDetail(widget.moviesInProgress),
        tone: DesktopPalette.shortcutMovies,
      ),
      _ShortcutEntry(
        route: DesktopRoutes.music,
        icon: DesktopIcons.music,
        label: l10n.desktopNavMusic,
        numText: fmt.format(widget.trackCount),
        unit: l10n.desktopHomeQuietUnitTracks,
        detail: l10n.desktopHomeQuietMusicDetail(
          widget.listeningHours.toStringAsFixed(1),
        ),
        tone: DesktopPalette.shortcutMusic,
      ),
      _ShortcutEntry(
        route: DesktopRoutes.photos,
        icon: DesktopIcons.image,
        label: l10n.desktopNavPhotos,
        numText: fmt.format(widget.photoCount),
        unit: l10n.desktopHomeQuietUnitPhotos,
        detail: l10n.desktopHomeQuietPhotosDetail(widget.photosAddedToday),
        tone: DesktopPalette.shortcutPhotos,
      ),
      _ShortcutEntry(
        route: DesktopRoutes.reader,
        icon: DesktopIcons.book,
        label: l10n.desktopNavReader,
        numText: fmt.format(widget.bookCount),
        unit: l10n.desktopHomeQuietUnitBooks,
        detail: l10n.desktopHomeQuietReaderDetail(widget.readingStreak),
        tone: DesktopPalette.shortcutReader,
      ),
    ];

    return AnimatedPadding(
      duration: DesktopMotion.of(context, DesktopMotion.soft),
      curve: DesktopMotion.ease,
      padding: EdgeInsets.only(bottom: widget.compact ? 32 : 44),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final viewportWidth = MediaQuery.sizeOf(context).width;
          final twoCol = viewportWidth <= 700 || constraints.maxWidth < 560;
          final narrow = viewportWidth <= 950;
          final medium = viewportWidth <= 1180;

          Widget buildCell(int index, {required bool hasLeftBorder}) {
            final dimmed = _hoveredIndex != null && _hoveredIndex != index;
            return _QuietShortcutCell(
              entry: items[index],
              isZh: isZh,
              dimmed: dimmed,
              narrow: narrow,
              medium: medium,
              compact: widget.compact,
              backdropActive: widget.backdropActive,
              hasLeftBorder: hasLeftBorder,
              onHoverChanged: (hover) {
                if (hover) {
                  setState(() => _hoveredIndex = index);
                } else if (_hoveredIndex == index) {
                  setState(() => _hoveredIndex = null);
                }
              },
              onTap: () => context.go(items[index].route),
            );
          }

          if (twoCol) {
            final hairline = DesktopCanvasTextTone.of(context).hairline;
            final showHairlines = !widget.backdropActive;
            return Container(
              decoration:
                  showHairlines
                      ? BoxDecoration(
                        border: Border(
                          top: BorderSide(color: hairline),
                          bottom: BorderSide(color: hairline),
                        ),
                      )
                      : null,
              child: Column(
                children: [
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: buildCell(0, hasLeftBorder: showHairlines),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: buildCell(1, hasLeftBorder: showHairlines),
                        ),
                      ],
                    ),
                  ),
                  if (showHairlines)
                    Container(height: 1, color: hairline)
                  else
                    const SizedBox(height: 12),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: buildCell(2, hasLeftBorder: showHairlines),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: buildCell(3, hasLeftBorder: showHairlines),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }

          final hairline = DesktopCanvasTextTone.of(context).hairline;
          final showHairlines = !widget.backdropActive;
          return Container(
            decoration:
                showHairlines
                    ? BoxDecoration(
                      border: Border(
                        top: BorderSide(color: hairline),
                        bottom: BorderSide(color: hairline),
                      ),
                    )
                    : null,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0) const SizedBox(width: 14),
                    Expanded(child: buildCell(i, hasLeftBorder: showHairlines)),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

@immutable
class _ShortcutEntry {
  const _ShortcutEntry({
    required this.route,
    required this.icon,
    required this.label,
    required this.numText,
    required this.unit,
    required this.detail,
    required this.tone,
  });

  final String route;
  final IconData icon;
  final String label;
  final String numText;
  final String detail;
  final String unit;
  final Color tone;
}

class _QuietShortcutCell extends StatefulWidget {
  const _QuietShortcutCell({
    required this.entry,
    required this.isZh,
    required this.dimmed,
    required this.narrow,
    required this.medium,
    required this.compact,
    required this.backdropActive,
    required this.hasLeftBorder,
    required this.onHoverChanged,
    required this.onTap,
  });

  final _ShortcutEntry entry;
  final bool isZh;
  final bool dimmed;
  final bool narrow;
  final bool medium;
  final bool compact;
  final bool backdropActive;
  final bool hasLeftBorder;
  final ValueChanged<bool> onHoverChanged;
  final VoidCallback onTap;

  @override
  State<_QuietShortcutCell> createState() => _QuietShortcutCellState();
}

class _QuietShortcutCellState extends State<_QuietShortcutCell> {
  bool _hovered = false;
  bool _focused = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final active = _hovered || _focused;
    final toneInk =
        skin.isDark
            ? widget.entry.tone
            : Color.lerp(widget.entry.tone, Colors.black, 0.40)!;
    final padding =
        widget.compact
            ? const EdgeInsets.fromLTRB(20, 10, 20, 12)
            : widget.medium
            ? const EdgeInsets.symmetric(horizontal: 18, vertical: 20)
            : const EdgeInsets.fromLTRB(24, 22, 24, 24);

    final numBaseStyle = DesktopType.quietFigure(
      skin.text,
      compact: widget.medium,
    );
    // 样例 quiet.css:251-252：中文 12px w500 字距 .06em，西文 11px w500 大写字距 .12em。
    final labelStyle =
        widget.isZh
            ? DesktopType.caption(
              skin.text2,
            ).copyWith(fontWeight: FontWeight.w500, letterSpacing: 0.72)
            : DesktopType.micro(
              skin.text2,
            ).copyWith(fontWeight: FontWeight.w500, letterSpacing: 1.32);

    Widget inner = TweenAnimationBuilder<double>(
      tween: Tween<double>(end: active ? 1.0 : 0.0),
      duration: DesktopMotion.of(context, DesktopMotion.soft),
      curve: DesktopMotion.ease,
      builder: (context, activeT, _) {
        final iconColor = Color.lerp(skin.text3, toneInk, activeT)!;
        final numColor = Color.lerp(skin.text, toneInk, activeT)!;
        final detailColor = Color.lerp(skin.text3, skin.text2, activeT)!;
        return AnimatedPadding(
          duration: DesktopMotion.of(context, DesktopMotion.soft),
          curve: DesktopMotion.ease,
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: Center(
                      child: Icon(
                        widget.entry.icon,
                        size: 18,
                        color: iconColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.isZh
                          ? widget.entry.label
                          : widget.entry.label.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: labelStyle,
                    ),
                  ),
                  if (!widget.narrow)
                    AnimatedOpacity(
                      duration: DesktopMotion.of(context, DesktopMotion.soft),
                      curve: DesktopMotion.ease,
                      opacity: active ? 1 : 0,
                      alwaysIncludeSemantics: true,
                      child: AnimatedSlide(
                        duration: DesktopMotion.of(context, DesktopMotion.dock),
                        curve: DesktopMotion.ease,
                        offset:
                            _pressed
                                ? const Offset(0.2, 0)
                                : active
                                ? Offset.zero
                                : const Offset(-0.65, 0),
                        child: Icon(
                          DesktopIcons.east,
                          size: 15,
                          color: toneInk,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Flexible(
                    child: Text(
                      widget.entry.numText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: numBaseStyle.copyWith(color: numColor),
                    ),
                  ),
                  if (!widget.medium) ...[
                    const SizedBox(width: 8),
                    Text(
                      widget.entry.unit,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.micro(skin.text3),
                    ),
                  ],
                ],
              ),
              if (!widget.narrow) ...[
                const SizedBox(height: 8),
                Text(
                  widget.entry.detail,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: DesktopType.quietCaption(detailColor),
                ),
              ],
            ],
          ),
        );
      },
    );

    if (widget.backdropActive) {
      final solidSurface = LowPerfScope.isSolidSurface(context);
      final bgDecoration =
          solidSurface
              ? BoxDecoration(color: skin.panelSolid)
              : (skin.isDark
                  ? BoxDecoration(
                    color: DesktopPalette.stageBlack.withValues(alpha: 0.46),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                  )
                  : BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.white.withValues(alpha: 0.78),
                        skin.panelSolid.withValues(alpha: 0.66),
                      ],
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.52),
                    ),
                  ));
      inner = DesktopGlassSurface(
        borderRadius: BorderRadius.zero,
        blur: 22,
        saturation: skin.isDark ? 1.45 : 1.36,
        child: DecoratedBox(decoration: bgDecoration, child: inner),
      );
    }

    return AnimatedOpacity(
      duration: DesktopMotion.of(context, DesktopMotion.themeFade),
      curve: DesktopMotion.ease,
      opacity: widget.dimmed ? 0.5 : 1.0,
      alwaysIncludeSemantics: true,
      // 显式 MouseRegion 确保桌面端鼠标悬停立即触发，不依赖 FocusHighlightMode。
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) {
          if (!_hovered) {
            setState(() => _hovered = true);
            widget.onHoverChanged(true);
          }
        },
        onExit: (_) {
          if (_hovered) {
            setState(() => _hovered = false);
            widget.onHoverChanged(false);
          }
        },
        child: FocusableActionDetector(
          onShowFocusHighlight: (focus) {
            if (_focused != focus) {
              setState(() => _focused = focus);
            }
          },
          shortcuts: const <ShortcutActivator, Intent>{
            SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
          },
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                widget.onTap();
                return null;
              },
            ),
          },
          child: GestureDetector(
            onTap: widget.onTap,
            onTapDown: (_) => setState(() => _pressed = true),
            onTapUp: (_) => setState(() => _pressed = false),
            onTapCancel: () => setState(() => _pressed = false),
            behavior: HitTestBehavior.opaque,
            child: Container(
              decoration: BoxDecoration(
                border: Border(
                  left:
                      widget.hasLeftBorder
                          ? BorderSide(
                            color: DesktopCanvasTextTone.of(context).hairline,
                          )
                          : BorderSide.none,
                ),
                boxShadow:
                    _focused
                        ? [
                          BoxShadow(
                            color: widget.entry.tone,
                            spreadRadius: -4,
                            blurRadius: 0,
                          ),
                        ]
                        : null,
              ),
              child: inner,
            ),
          ),
        ),
      ),
    );
  }
}
