import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart'
    show PointerScrollEvent, PointerSignalEvent;
import 'package:flutter/services.dart'
    show HardwareKeyboard, KeyDownEvent, KeyEvent, LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_now_playing_transition.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/desktop/widgets/desktop_glass.dart';
import 'package:omninest/app/desktop/widgets/desktop_music_quality_badge.dart';
import 'package:omninest/app/desktop/widgets/desktop_presence.dart';
import 'package:omninest/app/desktop/widgets/desktop_press.dart';
import 'package:omninest/app/desktop/widgets/desktop_track_hue.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/window/window_chrome_controller.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/music/domain/music_playable_item.dart'
    show LocalMusicRef;
import 'package:omninest/features/music/music_portal.dart';

/// 格式化播放时间：超过一小时补时位，秒始终两位。
String formatDesktopClock(Duration value) {
  final total = value.inSeconds < 0 ? 0 : value.inSeconds;
  final hours = total ~/ 3600;
  final minutes = (total % 3600) ~/ 60;
  final seconds = total % 60;
  final mm = hours > 0 ? minutes.toString().padLeft(2, '0') : '$minutes';
  final ss = seconds.toString().padLeft(2, '0');
  return hours > 0 ? '$hours:$mm:$ss' : '$mm:$ss';
}

/// 桌面常驻悬浮播放岛（严格对齐 `playerctl.css` & `Shell.tsx:314-595`）。
///
/// 挂在 `.main-stage` 主内容区底部，采用 900×84（2K 1020×88 / 4K 1100×92）
/// 均衡三栏布局：左栏封面+标题微均衡器+红心 / 中栏几何居中播控+进度条 /
/// 右栏无框音质标签+队列+向上垂直音量胶囊+展开全屏。
class DesktopPlayerBar extends ConsumerStatefulWidget {
  const DesktopPlayerBar({super.key});

  @override
  ConsumerState<DesktopPlayerBar> createState() => _DesktopPlayerBarState();
}

class _DesktopPlayerBarState extends ConsumerState<DesktopPlayerBar> {
  double _lastAudibleVolume = 100;

  Future<void> _toggleFavorite(MusicTrack track) async {
    try {
      await ref
          .read(musicCenterControllerProvider.notifier)
          .toggleFavorite(track);
    } on Object catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      showDesktopToast(
        context,
        failureToast(l10n, l10n.photosFavorite, error),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final snapshot = ref.watch(musicPortalSnapshotProvider).asData?.value;
    final track = snapshot?.activeTrack;
    final playing = snapshot?.isPlaying ?? false;
    final currentItem = ref.watch(
      musicCenterControllerProvider.select(
        (state) => state.asData?.value.currentItem,
      ),
    );
    final mode = ref.watch(
      musicCenterControllerProvider.select(
        (state) => state.asData?.value.playMode ?? MusicPlayMode.sequential,
      ),
    );
    final canManageOwnActivity = ref.watch(
      userCapabilitiesProvider.select((caps) => caps.canManageOwnActivity),
    );
    final current = currentItem?.track;
    final canFavorite =
        current != null &&
        currentItem?.ref is LocalMusicRef &&
        canManageOwnActivity;
    final engine = track == null ? null : ref.watch(musicAudioPlaybackProvider);
    final metaDuration = current?.durationSeconds ?? 0;
    final durationSeconds =
        metaDuration > 0
            ? metaDuration
            : (engine?.state.duration.inSeconds ?? 0);
    final favorite = current?.favorite ?? false;
    final coverTint = desktopTrackHue(current?.hue, skin.accent);
    final actions = ref.watch(musicPortalActionsProvider);
    final dockOpen = ref.watch(desktopShellProvider.select((s) => s.dockOpen));
    final dockTab = ref.watch(desktopShellProvider.select((s) => s.dockTab));
    final shellController = ref.read(desktopShellProvider.notifier);

    return LayoutBuilder(
      builder: (context, stageConstraints) {
        final stageWidth = stageConstraints.maxWidth;
        final is4k = viewportWidth >= DesktopMetrics.tier4kBreakpoint;
        final is2k = viewportWidth >= DesktopMetrics.tier2kBreakpoint;
        final compact = stageWidth <= DesktopMetrics.playerBarCompactBreakpoint;
        final narrow = stageWidth <= DesktopMetrics.playerBarNarrowBreakpoint;

        final gutter =
            viewportWidth <= 640
                ? 16.0
                : viewportWidth <= 700
                ? 20.0
                : (viewportWidth * 0.035).clamp(
                  DesktopMetrics.pageHorizontalMin,
                  DesktopMetrics.pageHorizontalMax,
                );
        final maxPanelWidth =
            is4k
                ? DesktopMetrics.playerBar4kMaxWidth
                : is2k
                ? DesktopMetrics.playerBar2kMaxWidth
                : DesktopMetrics.playerBarMaxWidth;
        final available = stageWidth - 2 * gutter;
        final panelWidth =
            available <= 0 ? 0.0 : math.min(maxPanelWidth, available);
        final barHeight =
            narrow
                ? DesktopMetrics.playerBarNarrowHeight
                : is4k
                ? DesktopMetrics.playerBar4kHeight
                : is2k
                ? DesktopMetrics.playerBar2kHeight
                : DesktopMetrics.playerBarHeight;
        final radius = BorderRadius.circular(
          narrow
              ? DesktopMetrics.radiusPlayerBarNarrow
              : DesktopMetrics.radiusPlayerBar,
        );
        final sectionGap =
            narrow
                ? DesktopMetrics.playerBarNarrowSectionGap
                : compact
                ? 14.0
                : DesktopMetrics.playerBarWideSectionGap;
        final ultraNarrow = panelWidth < 460;
        final rawCenterMinWidth =
            narrow
                ? DesktopMetrics.playerBarNarrowCenterMinWidth
                : compact
                ? DesktopMetrics.playerBarCompactCenterMinWidth
                : is4k
                ? 340.0
                : is2k
                ? 300.0
                : DesktopMetrics.playerBarWideCenterMinWidth;
        final centerMinWidth =
            compact
                ? math.min(
                  rawCenterMinWidth,
                  math.max(132.0, panelWidth * 0.36),
                )
                : rawCenterMinWidth;
        final centerMaxWidth =
            narrow
                ? 260.0
                : compact
                ? 340.0
                : is4k
                ? DesktopMetrics.playerBar4kCenterMaxWidth
                : is2k
                ? DesktopMetrics.playerBar2kCenterMaxWidth
                : DesktopMetrics.playerBarCenterMaxWidth;
        final panelPadding =
            narrow
                ? const EdgeInsets.fromLTRB(10, 0, 12, 0)
                : compact
                ? const EdgeInsets.fromLTRB(12, 0, 14, 0)
                : is4k
                ? const EdgeInsets.fromLTRB(18, 0, 24, 0)
                : is2k
                ? const EdgeInsets.fromLTRB(16, 0, 22, 0)
                : const EdgeInsets.fromLTRB(14, 0, 18, 0);

        final backdropActive = DesktopShellScope.isBackdropActive(context);
        final solidSurface = LowPerfScope.isSolidSurface(context);
        final shadows = _playerBarShadows(
          isDark: skin.isDark,
          solidSurface: solidSurface,
        );
        final likedColor =
            skin.isDark
                ? DesktopPalette.playerLikedDark
                : DesktopPalette.playerLikedLight;

        final panel = DesktopSurfaceContext(
          onCardSurface: true,
          child: Container(
            key: const ValueKey('desktop-player-bar-panel'),
            padding: panelPadding,
            decoration: _playerBarDecoration(
              skin: skin,
              radius: radius,
              solidSurface: solidSurface,
              backdropActive: backdropActive,
              coverTint: coverTint,
            ),
            child:
                track == null
                    ? _IdleBar(
                      onOpenMusic:
                          () => desktopGo(context, DesktopRoutes.music),
                    )
                    : Builder(
                      builder: (context) {
                        void openNowPlaying() {
                          DesktopNowPlayingArtTransition.captureSource(
                            artUrl: track.coverUrl ?? track.listCoverUrl,
                          );
                          desktopPush(context, DesktopRoutes.nowPlaying);
                        }

                        final leftCol = Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: _TrackCell(
                                track: track,
                                playing: playing,
                                narrow: narrow,
                                onOpen: openNowPlaying,
                              ),
                            ),
                            if (!ultraNarrow) ...[
                              const SizedBox(width: 6),
                              DesktopConfirmPop(
                                active: favorite,
                                child: DesktopIconButton(
                                  key: const ValueKey(
                                    'desktop-player-favorite',
                                  ),
                                  icon:
                                      favorite
                                          ? DesktopIcons.heartFilled
                                          : DesktopIcons.heart,
                                  size: 34,
                                  iconSize: 16,
                                  tooltip: l10n.desktopFavorite,
                                  color: favorite ? likedColor : skin.text3,
                                  onPressed: () {
                                    if (canFavorite) {
                                      unawaited(_toggleFavorite(current));
                                      return;
                                    }
                                    showDesktopToast(
                                      context,
                                      !canManageOwnActivity
                                          ? l10n
                                              .desktopMusicNoFavoritePermission
                                          : l10n.desktopMusicLocalFavoriteOnly,
                                      kind: DesktopToastKind.info,
                                      icon: DesktopIcons.info,
                                    );
                                  },
                                ),
                              ),
                            ],
                          ],
                        );

                        final centerCol = ConstrainedBox(
                          constraints: BoxConstraints(
                            minWidth: centerMinWidth,
                            maxWidth: centerMaxWidth,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        if (!ultraNarrow) ...[
                                          DesktopIconButton(
                                            key: const ValueKey(
                                              'desktop-player-mode',
                                            ),
                                            icon: switch (mode) {
                                              MusicPlayMode.sequential =>
                                                DesktopIcons.listOrder,
                                              MusicPlayMode.repeatAll =>
                                                DesktopIcons.repeatAll,
                                              MusicPlayMode.shuffle =>
                                                DesktopIcons.shuffle,
                                              MusicPlayMode.repeatOne =>
                                                DesktopIcons.repeatOne,
                                            },
                                            size: 34,
                                            iconSize: 16,
                                            active:
                                                mode !=
                                                MusicPlayMode.sequential,
                                            tooltip:
                                                '${switch (mode) {
                                                  MusicPlayMode.sequential => l10n.desktopPlayInOrder,
                                                  MusicPlayMode.repeatAll => l10n.desktopRepeatAll,
                                                  MusicPlayMode.shuffle => l10n.desktopShuffle,
                                                  MusicPlayMode.repeatOne => l10n.desktopRepeatOne,
                                                }} — ${l10n.desktopClickToSwitch}',
                                            onPressed:
                                                () =>
                                                    ref
                                                        .read(
                                                          musicCenterControllerProvider
                                                              .notifier,
                                                        )
                                                        .cyclePlayMode(),
                                          ),
                                          const SizedBox(width: 6),
                                        ],
                                        DesktopIconButton(
                                          key: const ValueKey(
                                            'desktop-player-previous',
                                          ),
                                          icon: DesktopIcons.previous,
                                          size: 36,
                                          iconSize: 18,
                                          color: skin.text,
                                          tooltip: l10n.desktopPrevious,
                                          onPressed:
                                              () => actions.previousTrack(),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  _PlayButton(
                                    key: const ValueKey('desktop-player-play'),
                                    playing: playing,
                                    onPressed: () => actions.togglePlayback(),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.start,
                                      children: [
                                        DesktopIconButton(
                                          key: const ValueKey(
                                            'desktop-player-next',
                                          ),
                                          icon: DesktopIcons.next,
                                          size: 36,
                                          iconSize: 18,
                                          color: skin.text,
                                          tooltip: l10n.desktopNext,
                                          onPressed: () => actions.nextTrack(),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              _IsolatedPlayerSeekBar(
                                durationSeconds: durationSeconds,
                                showTimes: !narrow,
                              ),
                            ],
                          ),
                        );

                        final rightCol = Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (!narrow && panelWidth >= 620) ...[
                              const DesktopMusicQualityBadge(frameless: true),
                              const SizedBox(width: 4),
                            ],
                            DragTarget<List<MusicPlayableItem>>(
                              onWillAcceptWithDetails:
                                  (details) => details.data.isNotEmpty,
                              onAcceptWithDetails: (details) {
                                ref
                                    .read(
                                      musicCenterControllerProvider.notifier,
                                    )
                                    .enqueueItems(
                                      details.data,
                                      playNext: false,
                                    );
                                showDesktopToast(
                                  context,
                                  l10n.musicAddToQueue,
                                  icon: DesktopIcons.queue,
                                );
                              },
                              builder: (context, candidateData, _) {
                                final dropActive = candidateData.isNotEmpty;
                                return AnimatedContainer(
                                  duration: DesktopMotion.of(
                                    context,
                                    DesktopMotion.fast,
                                  ),
                                  decoration:
                                      dropActive
                                          ? BoxDecoration(
                                            color: skin.accentWash(0.18),
                                            borderRadius: BorderRadius.circular(
                                              DesktopMetrics.radiusButton,
                                            ),
                                            border: Border.all(
                                              color: skin.accent,
                                            ),
                                          )
                                          : null,
                                  child: DesktopIconButton(
                                    key: const ValueKey('desktop-player-queue'),
                                    icon: DesktopIcons.queue,
                                    size: 34,
                                    iconSize: 17,
                                    tooltip: l10n.desktopDockQueue,
                                    active:
                                        dropActive ||
                                        (dockOpen &&
                                            dockTab == DesktopDockTab.queue),
                                    onPressed: () {
                                      if (dockOpen &&
                                          dockTab == DesktopDockTab.queue) {
                                        shellController.setDock(false);
                                      } else {
                                        shellController.setDockTab(
                                          DesktopDockTab.queue,
                                        );
                                      }
                                    },
                                  ),
                                );
                              },
                            ),
                            const SizedBox(width: 4),
                            if (engine == null)
                              _DesktopVolumeControl(
                                volume: _lastAudibleVolume,
                                dockOpen: dockOpen,
                                enabled: false,
                                onVolumeChanged: (_) {},
                                onToggleMute: () {},
                              )
                            else
                              StreamBuilder<double>(
                                stream: engine.stream.volume,
                                initialData: engine.state.volume,
                                builder: (context, volumeSnap) {
                                  final volume =
                                      (volumeSnap.data ?? engine.state.volume)
                                          .clamp(0.0, 100.0)
                                          .toDouble();
                                  if (volume > 0) {
                                    _lastAudibleVolume = volume;
                                  }
                                  return _DesktopVolumeControl(
                                    volume: volume,
                                    dockOpen: dockOpen,
                                    enabled: true,
                                    onVolumeChanged: engine.setVolume,
                                    onToggleMute:
                                        () => engine.setVolume(
                                          volume <= 0 ? _lastAudibleVolume : 0,
                                        ),
                                  );
                                },
                              ),
                            if (panelWidth >= 420) ...[
                              const SizedBox(width: 4),
                              DesktopIconButton(
                                key: const ValueKey('desktop-player-expand'),
                                icon: DesktopIcons.expand,
                                size: 34,
                                iconSize: 16,
                                tooltip: l10n.desktopExpand,
                                onPressed: openNowPlaying,
                              ),
                            ],
                          ],
                        );

                        return Row(
                          children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: leftCol,
                              ),
                            ),
                            SizedBox(width: sectionGap),
                            if (compact)
                              Flexible(flex: 2, child: centerCol)
                            else
                              centerCol,
                            SizedBox(width: sectionGap),
                            if (compact)
                              rightCol
                            else
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: rightCol,
                                ),
                              ),
                          ],
                        );
                      },
                    ),
          ),
        );

        final barWithSurface =
            solidSurface
                ? ClipRRect(borderRadius: radius, child: panel)
                : DesktopGlassSurface(
                  key: const ValueKey('desktop-player-bar-glass'),
                  borderRadius: radius,
                  // 独立于页面 BackdropGroup 采样，避免滚动区 ShaderMask 或页面卡片
                  // 先行捕获组快照导致播放岛下方封面图完全不模糊透穿；
                  // 活跃滚动期间跳过离屏高斯模糊以释放核显带宽。
                  grouped: false,
                  pauseBlurDuringScroll: true,
                  blur: 22,
                  // 去掉饱和度矩阵，避免每滚动帧在 blur 之上额外触发一次 ImageFilter.compose 离屏 Pass。
                  saturation: 1.0,
                  brightness: 1.0,
                  child: Stack(
                    children: [
                      // 左向封面微染环境光（playerctl.css:78,100,114,135）
                      if (track != null)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: RadialGradient(
                                  center: const Alignment(-0.84, 0),
                                  radius: 0.95,
                                  stops: const [0.0, 0.66],
                                  colors: [
                                    coverTint.withValues(
                                      alpha:
                                          skin.isDark
                                              ? (backdropActive ? 0.12 : 0.14)
                                              : (backdropActive ? 0.08 : 0.09),
                                    ),
                                    coverTint.withValues(alpha: 0),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      panel,
                    ],
                  ),
                );

        return Center(
          child: SizedBox(
            key: const ValueKey('desktop-player-bar'),
            width: panelWidth,
            height: barHeight,
            // 外投影独立缓存为底层静态 RepaintBoundary，滚动内容或 60fps 进度条重绘时
            // 不再每帧重新执行 DesktopOutsetShadow 的 saveLayer + MaskFilter.blur + BlendMode.clear。
            child: Stack(
              fit: StackFit.expand,
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: RepaintBoundary(
                      child: DesktopOutsetShadow(
                        borderRadius: radius,
                        shadows: shadows,
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
                barWithSurface,
              ],
            ),
          ),
        );
      },
    );
  }
}

BoxDecoration _playerBarDecoration({
  required DesktopSkin skin,
  required BorderRadius radius,
  required bool solidSurface,
  required bool backdropActive,
  required Color coverTint,
}) {
  if (solidSurface) {
    return BoxDecoration(
      color:
          skin.isDark
              ? Color.lerp(DesktopPalette.solidPlayerDark, coverTint, 0.10)
              : DesktopPalette.solidPopLight,
      borderRadius: radius,
      border: Border.all(
        color:
            skin.isDark
                ? Colors.white.withValues(alpha: 0.07)
                : DesktopPalette.raiseBaseLight.withValues(alpha: 0.09),
      ),
    );
  }
  if (skin.isDark) {
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0.0, 0.52, 1.0],
        colors:
            backdropActive
                ? [
                  DesktopPalette.cardBaseDark.withValues(alpha: 0.66),
                  DesktopPalette.stageBlack.withValues(alpha: 0.58),
                  DesktopPalette.cardBaseDark.withValues(alpha: 0.62),
                ]
                : [
                  DesktopPalette.cardBaseDark.withValues(alpha: 0.70),
                  DesktopPalette.stageBlack.withValues(alpha: 0.62),
                  DesktopPalette.cardBaseDark.withValues(alpha: 0.66),
                ],
      ),
      borderRadius: radius,
      border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
    );
  }
  return BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      stops: const [0.0, 0.52, 1.0],
      colors:
          backdropActive
              ? [
                Colors.white.withValues(alpha: 0.80),
                DesktopPalette.popBaseLight.withValues(alpha: 0.70),
                Colors.white.withValues(alpha: 0.76),
              ]
              : [
                Colors.white.withValues(alpha: 0.84),
                DesktopPalette.popBaseLight.withValues(alpha: 0.74),
                Colors.white.withValues(alpha: 0.80),
              ],
    ),
    borderRadius: radius,
    border: Border.all(
      color:
          backdropActive
              ? Colors.white.withValues(alpha: 0.68)
              : DesktopPalette.raiseBaseLight.withValues(alpha: 0.12),
    ),
  );
}

List<BoxShadow> _playerBarShadows({
  required bool isDark,
  required bool solidSurface,
}) {
  final shadowBase = isDark ? Colors.black : DesktopPalette.raiseBaseLight;
  if (solidSurface) {
    return [
      BoxShadow(
        color: shadowBase.withValues(alpha: isDark ? 0.82 : 0.18),
        blurRadius: isDark ? 36 : 30,
        spreadRadius: isDark ? -10 : -12,
        offset: Offset(0, isDark ? 16 : 14),
      ),
      BoxShadow(
        color: shadowBase.withValues(alpha: isDark ? 0.44 : 0.07),
        blurRadius: isDark ? 8 : 6,
        spreadRadius: isDark ? 0 : -1,
        offset: const Offset(0, 2),
      ),
    ];
  }
  return [
    BoxShadow(
      color: shadowBase.withValues(alpha: isDark ? 0.68 : 0.22),
      blurRadius: isDark ? 46 : 44,
      spreadRadius: isDark ? -14 : -16,
      offset: Offset(0, isDark ? 22 : 20),
    ),
    BoxShadow(
      color: shadowBase.withValues(alpha: isDark ? 0.32 : 0.08),
      blurRadius: isDark ? 14 : 12,
      spreadRadius: -4,
      offset: const Offset(0, 4),
    ),
  ];
}

/// 空闲态条：样例在没有曲目时仍保留同一块玻璃面板，只是换成引导入口。
class _IdleBar extends StatelessWidget {
  const _IdleBar({required this.onOpenMusic});

  final VoidCallback onOpenMusic;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        const SizedBox(width: 4),
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: skin.raise2,
            borderRadius: BorderRadius.circular(DesktopMetrics.radius),
          ),
          child: Icon(DesktopIcons.music, size: 22, color: skin.text3),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.desktopNothingPlaying,
                style: DesktopType.denseStrong(skin.text),
              ),
              Text(
                l10n.desktopNothingPlayingHint,
                style: DesktopType.micro(skin.text3),
              ),
            ],
          ),
        ),
        const DesktopMusicQualityBadge(frameless: true),
        const SizedBox(width: 10),
        DesktopButton(
          label: l10n.desktopOpenMusic,
          icon: DesktopIcons.chevron,
          variant: DesktopButtonVariant.soft,
          onPressed: onOpenMusic,
        ),
      ],
    );
  }
}

class _TrackCell extends StatelessWidget {
  const _TrackCell({
    required this.track,
    required this.playing,
    required this.narrow,
    required this.onOpen,
  });

  final MusicPortalTrack track;
  final bool playing;
  final bool narrow;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    return DesktopHover(
      builder:
          (context, hovered) => Tooltip(
            message: l10n.desktopOpenNowPlaying,
            child: GestureDetector(
              onTap: onOpen,
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: DesktopMotion.of(context, DesktopMotion.fast),
                curve: DesktopMotion.ease,
                padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
                decoration: BoxDecoration(
                  color: hovered ? skin.raise : skin.raise.withValues(alpha: 0),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedScale(
                      duration: DesktopMotion.of(context, DesktopMotion.soft),
                      curve: DesktopMotion.ease,
                      scale: hovered ? 1.03 : 1.0,
                      child: _PlayerArt(
                        track: track,
                        playing: playing,
                        size: narrow ? 48 : 56,
                        radius:
                            narrow
                                ? DesktopMetrics.radiusSm
                                : DesktopMetrics.radius,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      fit: FlexFit.loose,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: DesktopRise(
                                  key: ValueKey<String>(track.id),
                                  duration: DesktopMotion.pane,
                                  offset: 8,
                                  child: Text(
                                    track.title,
                                    maxLines: 1,
                                    softWrap: false,
                                    overflow: TextOverflow.ellipsis,
                                    style: DesktopType.bodyStrong(skin.text),
                                  ),
                                ),
                              ),
                              _PlayingMicroEq(
                                playing: playing,
                                color: skin.accent,
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            track.artistName,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: DesktopType.fieldHint(skin.text3),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
    );
  }
}

/// 播放条三柱微均衡器（`playerctl.css:280-309`）：播放时平滑展开 11×11 强调色脉冲。
class _PlayingMicroEq extends StatefulWidget {
  const _PlayingMicroEq({required this.playing, required this.color});

  final bool playing;
  final Color color;

  @override
  State<_PlayingMicroEq> createState() => _PlayingMicroEqState();
}

class _PlayingMicroEqState extends State<_PlayingMicroEq>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: DesktopMotion.equalizerPulse,
  );
  bool _reduced = false;
  bool _lifecycleFocused = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    desktopWindowFocusedNotifier.addListener(_sync);
    desktopModalOpenCountNotifier.addListener(_sync);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _lifecycleFocused =
        lifecycle == null || lifecycle == AppLifecycleState.resumed;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycleFocused = state == AppLifecycleState.resumed;
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _sync();
  }

  @override
  void didUpdateWidget(covariant _PlayingMicroEq oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    // 窗口失焦或全窗桌面弹层覆盖时暂停微均衡器动画，避免 60-120fps 重绘穿透全窗 BackdropFilter。
    final active =
        widget.playing &&
        !_reduced &&
        _lifecycleFocused &&
        desktopWindowFocusedNotifier.value &&
        desktopModalOpenCountNotifier.value == 0;
    if (active) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else if (_controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    desktopWindowFocusedNotifier.removeListener(_sync);
    desktopModalOpenCountNotifier.removeListener(_sync);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: DesktopMotion.of(context, DesktopMotion.fast),
      curve: DesktopMotion.ease,
      width: widget.playing ? 18 : 0,
      height: 11,
      padding: EdgeInsets.only(left: widget.playing ? 7 : 0),
      clipBehavior: Clip.hardEdge,
      decoration: const BoxDecoration(),
      child: OverflowBox(
        alignment: Alignment.centerLeft,
        minWidth: 11,
        maxWidth: 11,
        minHeight: 11,
        maxHeight: 11,
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              double barHeight(double phase) {
                if (!widget.playing || _reduced) {
                  return 6;
                }
                final wave =
                    0.5 +
                    0.5 * math.sin((_controller.value * 2 * math.pi) + phase);
                return 4 + 7 * wave;
              }

              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final phase in const [0.0, 2.1, 4.2])
                    Container(
                      width: 2,
                      height: barHeight(phase),
                      decoration: BoxDecoration(
                        color: widget.color,
                        borderRadius: BorderRadius.circular(
                          DesktopMetrics.radiusPill,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// 播放条 56×56（窄屏 48×48）圆角方形封面 + 共享元素飞入锚点。
class _PlayerArt extends StatelessWidget {
  const _PlayerArt({
    required this.track,
    required this.playing,
    required this.size,
    required this.radius,
  });

  final MusicPortalTrack track;
  final bool playing;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final br = BorderRadius.circular(radius);
    return Container(
      key: DesktopNowPlayingArtTransition.sourceKey,
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: br,
        border: Border.all(color: skin.line),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.42),
            blurRadius: 16,
            spreadRadius: -4,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: br,
        child: DesktopCover(
          url: track.listCoverUrl ?? track.coverUrl,
          kind: DesktopCoverKind.music,
          fallbackIcon: DesktopIcons.music,
          cacheKey: 'desktop-player-${track.id}',
          iconSize: 20,
        ),
      ),
    );
  }
}

/// 42×42 强调色主播放按钮（`playerctl.css:344-362`）。
class _PlayButton extends StatelessWidget {
  const _PlayButton({
    super.key,
    required this.playing,
    required this.onPressed,
  });

  final bool playing;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final label = playing ? l10n.desktopPause : l10n.desktopPlay;
    return Semantics(
      button: true,
      label: label,
      child: DesktopHover(
        builder:
            (context, hovered) => GestureDetector(
              onTap: onPressed,
              behavior: HitTestBehavior.opaque,
              child: Tooltip(
                message: label,
                child: DesktopPressScale(
                  enabled: true,
                  scale: 0.92,
                  child: AnimatedScale(
                    duration: DesktopMotion.of(
                      context,
                      DesktopMotion.playerControlSwap,
                    ),
                    curve: DesktopMotion.ease,
                    scale: hovered ? 1.06 : 1,
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: skin.accent,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: skin.accentWash(hovered ? 0.82 : 0.68),
                            blurRadius: hovered ? 22 : 18,
                            offset: Offset(0, hovered ? 8 : 6),
                            spreadRadius: -6,
                          ),
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.28),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Icon(
                        playing ? DesktopIcons.pause : DesktopIcons.play,
                        size: 20,
                        color: skin.accentInk,
                      ),
                    ),
                  ),
                ),
              ),
            ),
      ),
    );
  }
}

/// 独立订阅 `musicPortalPlaybackTimelineProvider` 的进度条与时间文案容器。
class _IsolatedPlayerSeekBar extends StatefulWidget {
  const _IsolatedPlayerSeekBar({
    required this.durationSeconds,
    required this.showTimes,
  });

  final int durationSeconds;
  final bool showTimes;

  @override
  State<_IsolatedPlayerSeekBar> createState() => _IsolatedPlayerSeekBarState();
}

class _IsolatedPlayerSeekBarState extends State<_IsolatedPlayerSeekBar> {
  double? _scrubSeconds;

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (context, ref, _) {
        final timeline = ref.watch(musicPortalPlaybackTimelineProvider);
        final engine = ref.watch(musicAudioPlaybackProvider);
        return StreamBuilder<Duration>(
          stream: widget.durationSeconds > 0 ? null : engine.stream.duration,
          initialData: engine.state.duration,
          builder: (context, durationSnap) {
            final effectiveDuration =
                widget.durationSeconds > 0
                    ? widget.durationSeconds
                    : (durationSnap.data?.inSeconds ?? 0);
            return _PlayerSeekBar(
              timeline: timeline,
              scrubSeconds: _scrubSeconds,
              durationSeconds: effectiveDuration,
              showTimes: widget.showTimes,
              onScrub: (value) => setState(() => _scrubSeconds = value),
              onCommit: (value) {
                setState(() => _scrubSeconds = null);
                timeline.seek(Duration(milliseconds: (value * 1000).round()));
              },
            );
          },
        );
      },
    );
  }
}

class _PlayerSeekBar extends StatelessWidget {
  const _PlayerSeekBar({
    required this.timeline,
    required this.scrubSeconds,
    required this.durationSeconds,
    required this.showTimes,
    required this.onScrub,
    required this.onCommit,
  });

  final MusicPortalPlaybackTimeline timeline;
  final double? scrubSeconds;
  final int durationSeconds;
  final bool showTimes;
  final ValueChanged<double> onScrub;
  final ValueChanged<double> onCommit;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final trackColor =
        skin.isDark
            ? Colors.white.withValues(alpha: 0.22)
            : DesktopPalette.raiseBaseLight.withValues(alpha: 0.22);
    final timeColor = skin.isDark ? skin.text3 : skin.text2;
    return RepaintBoundary(
      child: SizedBox(
        height: DesktopMetrics.playerBarSeekHeight,
        child: StreamBuilder<Duration>(
          // 播放进度流以 60Hz 推送供逐字歌词消费；底栏进度条按 200ms 步进节流，
          // 配合独立 RepaintBoundary 避免每 16ms 重绘整条磨砂底栏。
          stream: timeline.positionStream.distinct(
            (previous, next) =>
                (previous.inMilliseconds ~/ 200) ==
                (next.inMilliseconds ~/ 200),
          ),
          initialData: timeline.position,
          builder: (context, snapshot) {
            final positionSeconds =
                scrubSeconds ??
                (snapshot.data ?? Duration.zero).inMilliseconds / 1000;
            return Row(
              children: [
                if (showTimes) ...[
                  SizedBox(
                    width: DesktopMetrics.playerBarSeekTimeWidth,
                    child: Text(
                      formatDesktopClock(
                        Duration(
                          milliseconds: (positionSeconds * 1000).round(),
                        ),
                      ),
                      textAlign: TextAlign.right,
                      style: DesktopType.numeric(timeColor).copyWith(height: 1),
                    ),
                  ),
                  SizedBox(width: DesktopMetrics.playerBarSeekGap),
                ],
                Expanded(
                  child: DesktopSlider(
                    height: DesktopMetrics.playerBarSeekHeight,
                    value: positionSeconds,
                    max: durationSeconds <= 0 ? 1 : durationSeconds.toDouble(),
                    trackColor: trackColor,
                    fillColor: skin.accent,
                    onChanged: durationSeconds <= 0 ? (_) {} : onScrub,
                    onCommit: durationSeconds <= 0 ? null : onCommit,
                  ),
                ),
                if (showTimes) ...[
                  SizedBox(width: DesktopMetrics.playerBarSeekGap),
                  SizedBox(
                    width: DesktopMetrics.playerBarSeekTimeWidth,
                    child: Text(
                      formatDesktopClock(Duration(seconds: durationSeconds)),
                      textAlign: TextAlign.left,
                      style: DesktopType.numeric(timeColor).copyWith(height: 1),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 桌面播放栏向上弹出垂直音量胶囊控件（严格对齐 `Shell.tsx:357-502` & `playerctl.css:526-668`）。
///
/// 交互契约：
/// - 3 态图标（静音 / 低音量 <=50% / 常规音量）
/// - 滚轮快速微调（每次 ±5%）
/// - 右键快速切换静音
/// - 点击打开向上垂直胶囊浮层（宽 46px、圆角 999、顶部百分比、112px 垂直滑块、底部静音钮）
/// - 详情坞开关切换、点击外部或按 Esc 自动关闭
class _DesktopVolumeControl extends StatefulWidget {
  const _DesktopVolumeControl({
    required this.volume,
    required this.dockOpen,
    required this.onVolumeChanged,
    required this.onToggleMute,
    required this.enabled,
  });

  final double volume;
  final bool dockOpen;
  final ValueChanged<double> onVolumeChanged;
  final VoidCallback onToggleMute;
  final bool enabled;

  @override
  State<_DesktopVolumeControl> createState() => _DesktopVolumeControlState();
}

class _DesktopVolumeControlState extends State<_DesktopVolumeControl>
    with SingleTickerProviderStateMixin {
  final LayerLink _link = LayerLink();
  final Object _tapRegionGroup = Object();
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: DesktopMotion.volumePop,
    reverseDuration: DesktopMotion.fast,
  );
  OverlayEntry? _entry;
  bool _open = false;

  @override
  void didUpdateWidget(covariant _DesktopVolumeControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 对齐 Shell.tsx:385：详情坞开合动画会移动播放条位置，立即关闭浮层避免锚点滞后。
    if (oldWidget.dockOpen != widget.dockOpen && _open) {
      _close();
    } else if (_open) {
      // 推迟至帧尾刷新浮层，防止音量流驱动父级构建期间触发 markNeedsBuild 断言。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _open) {
          _entry?.markNeedsBuild();
        }
      });
    }
  }

  bool _escListening = false;

  bool _handleKey(KeyEvent event) {
    if (_open &&
        event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _close();
      return true;
    }
    return false;
  }

  void _syncEscHandler(bool listen) {
    if (_escListening == listen) return;
    _escListening = listen;
    if (listen) {
      HardwareKeyboard.instance.addHandler(_handleKey);
    } else {
      HardwareKeyboard.instance.removeHandler(_handleKey);
    }
  }

  @override
  void dispose() {
    _syncEscHandler(false);
    _removeEntry();
    _anim.dispose();
    super.dispose();
  }

  IconData _iconFor(double v) {
    if (v <= 0) {
      return DesktopIcons.mute;
    }
    if (v <= 50) {
      return DesktopIcons.volumeLow;
    }
    return DesktopIcons.volume;
  }

  void _handleWheel(PointerSignalEvent event) {
    if (!widget.enabled || event is! PointerScrollEvent) {
      return;
    }
    final step = event.scrollDelta.dy < 0 ? 5.0 : -5.0;
    widget.onVolumeChanged((widget.volume + step).clamp(0.0, 100.0));
  }

  void _toggle() {
    if (!widget.enabled) {
      return;
    }
    if (_open) {
      _close();
    } else {
      _show();
    }
  }

  void _show() {
    if (_open || _entry != null) {
      return;
    }
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) {
      return;
    }
    setState(() => _open = true);
    _syncEscHandler(true);
    final entry = OverlayEntry(builder: _buildOverlay);
    _entry = entry;
    overlay.insert(entry);

    final dur = DesktopMotion.of(context, DesktopMotion.volumePop);
    _anim.duration = dur;
    if (dur == Duration.zero) {
      _anim.value = 1;
    } else {
      _anim.forward(from: 0);
    }
  }

  void _close() {
    if (!_open) {
      return;
    }
    setState(() => _open = false);
    _entry?.markNeedsBuild();
    final dur = DesktopMotion.of(context, DesktopMotion.fast);
    _anim.reverseDuration = dur;
    if (dur == Duration.zero) {
      _removeEntry();
    } else {
      _anim.reverse().whenComplete(() {
        if (!_open) {
          _removeEntry();
        }
      });
    }
  }

  void _removeEntry() {
    _syncEscHandler(false);
    final entry = _entry;
    _entry = null;
    entry?.remove();
    entry?.dispose();
  }

  Widget _buildOverlay(BuildContext overlayContext) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final pct = widget.volume.round().clamp(0, 100);
    final icon = _iconFor(widget.volume);

    final radius = BorderRadius.circular(DesktopMetrics.radiusCapsule);
    final fg =
        skin.isDark ? DesktopPalette.quietWindowInk : DesktopPalette.textLight;
    final boxDecoration =
        solidSurface
            ? BoxDecoration(
              color:
                  skin.isDark
                      ? DesktopPalette.solidVolumePopDark
                      : DesktopPalette.solidVolumePopLight,
              borderRadius: radius,
              border: Border.all(
                color:
                    skin.isDark
                        ? Colors.white.withValues(alpha: 0.10)
                        : DesktopPalette.raiseBaseLight.withValues(alpha: 0.11),
              ),
              boxShadow: [
                BoxShadow(
                  color: (skin.isDark
                          ? Colors.black
                          : DesktopPalette.raiseBaseLight)
                      .withValues(alpha: skin.isDark ? 0.86 : 0.22),
                  blurRadius: 40,
                  spreadRadius: skin.isDark ? -10 : -12,
                  offset: const Offset(0, 18),
                ),
              ],
            )
            : BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors:
                    skin.isDark
                        ? [
                          DesktopPalette.cardBaseDark.withValues(alpha: 0.62),
                          DesktopPalette.stageBlack.withValues(alpha: 0.50),
                        ]
                        : [
                          Colors.white.withValues(alpha: 0.68),
                          DesktopPalette.popBaseLight.withValues(alpha: 0.48),
                        ],
              ),
              borderRadius: radius,
              border: Border.all(
                color:
                    skin.isDark
                        ? Colors.white.withValues(alpha: 0.18)
                        : DesktopPalette.raiseBaseLight.withValues(alpha: 0.10),
              ),
            );

    final shadows =
        solidSurface
            ? const <BoxShadow>[]
            : [
              BoxShadow(
                color: (skin.isDark
                        ? Colors.black
                        : DesktopPalette.raiseBaseLight)
                    .withValues(alpha: skin.isDark ? 0.68 : 0.24),
                blurRadius: 46,
                spreadRadius: skin.isDark ? -12 : -14,
                offset: const Offset(0, 22),
              ),
              BoxShadow(
                color: (skin.isDark
                        ? Colors.black
                        : DesktopPalette.raiseBaseLight)
                    .withValues(alpha: skin.isDark ? 0.34 : 0.08),
                blurRadius: 14,
                spreadRadius: -4,
                offset: const Offset(0, 4),
              ),
            ];

    final capsule = DesktopSurfaceContext(
      onCardSurface: true,
      child: Listener(
        onPointerSignal: _handleWheel,
        child: Container(
          key: const ValueKey('desktop-player-volume-popover'),
          width: 46,
          padding: const EdgeInsets.fromLTRB(0, 11, 0, 8),
          decoration: boxDecoration,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$pct',
                style: DesktopType.quietMicro(
                  fg.withValues(alpha: 0.78),
                ).copyWith(fontWeight: FontWeight.w600, height: 1),
              ),
              const SizedBox(height: 9),
              _VerticalVolumeSlider(
                value: widget.volume,
                isDark: skin.isDark,
                accent: skin.accent,
                onChanged: widget.onVolumeChanged,
              ),
              const SizedBox(height: 9),
              Tooltip(
                message: l10n.desktopMute,
                preferBelow: true,
                verticalOffset: 18,
                child: DesktopIconButton(
                  key: const ValueKey('desktop-player-mute'),
                  icon: icon,
                  size: 30,
                  iconSize: 15,
                  active: widget.volume <= 0,
                  color:
                      widget.volume <= 0
                          ? skin.accent
                          : fg.withValues(alpha: 0.8),
                  onPressed: widget.onToggleMute,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final visual = DesktopOutsetShadow(
      borderRadius: radius,
      shadows: shadows,
      child:
          solidSurface
              ? ClipRRect(borderRadius: radius, child: capsule)
              : DesktopGlassSurface(
                borderRadius: radius,
                blur: 28,
                saturation: skin.isDark ? 1.9 : 1.95,
                brightness: skin.isDark ? 1.04 : 1.12,
                child: capsule,
              ),
    );

    return Stack(
      children: [
        CompositedTransformFollower(
          link: _link,
          showWhenUnlinked: false,
          targetAnchor: Alignment.topCenter,
          followerAnchor: Alignment.bottomCenter,
          offset: const Offset(0, -14),
          child: TapRegion(
            groupId: _tapRegionGroup,
            onTapOutside: (_) => _close(),
            child: Material(
              type: MaterialType.transparency,
              child: IgnorePointer(
                ignoring: !_open,
                child: AnimatedBuilder(
                  animation: _anim,
                  builder: (context, child) {
                    final t = DesktopMotion.volumePopCurve
                        .transform(_anim.value)
                        .clamp(0.0, 1.2);
                    final op = _anim.value.clamp(0.0, 1.0);
                    return Opacity(
                      opacity: op,
                      alwaysIncludeSemantics: true,
                      child: Transform.translate(
                        offset: Offset(0, 10 * (1 - op)),
                        child: Transform.scale(
                          scale: 0.92 + 0.08 * t,
                          alignment: Alignment.bottomCenter,
                          child: child,
                        ),
                      ),
                    );
                  },
                  child: visual,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final pct = widget.volume.round().clamp(0, 100);
    return TapRegion(
      groupId: _tapRegionGroup,
      child: CompositedTransformTarget(
        link: _link,
        child: Listener(
          onPointerSignal: _handleWheel,
          child: GestureDetector(
            onSecondaryTap: widget.enabled ? widget.onToggleMute : null,
            child: DesktopIconButton(
              key: const ValueKey('desktop-player-volume'),
              icon: _iconFor(widget.volume),
              size: 34,
              iconSize: 17,
              active: _open,
              color: widget.volume <= 0 ? skin.text3 : null,
              // 胶囊展开时收起触发按钮自身 Tooltip，避免与向上弹出的垂直滑条重叠遮挡。
              tooltip: _open ? null : '${l10n.desktopMute} · $pct%',
              onPressed: widget.enabled ? _toggle : null,
            ),
          ),
        ),
      ),
    );
  }
}

class _VerticalVolumeSlider extends StatefulWidget {
  const _VerticalVolumeSlider({
    required this.value,
    required this.isDark,
    required this.accent,
    required this.onChanged,
  });

  final double value;
  final bool isDark;
  final Color accent;
  final ValueChanged<double> onChanged;

  @override
  State<_VerticalVolumeSlider> createState() => _VerticalVolumeSliderState();
}

class _VerticalVolumeSliderState extends State<_VerticalVolumeSlider> {
  static const double _trackHeight = 112;
  bool _hovered = false;
  bool _dragging = false;

  void _updateFromDy(double dy) {
    final ratio = (1.0 - dy / _trackHeight).clamp(0.0, 1.0);
    widget.onChanged(ratio * 100.0);
  }

  @override
  Widget build(BuildContext context) {
    final fraction = (widget.value / 100.0).clamp(0.0, 1.0);
    final active = _hovered || _dragging;
    final trackW = active ? 7.0 : 5.0;
    final trackBg =
        widget.isDark
            ? Colors.white.withValues(alpha: 0.20)
            : DesktopPalette.raiseBaseLight.withValues(alpha: 0.15);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) => _updateFromDy(d.localPosition.dy),
        onVerticalDragStart: (d) {
          setState(() => _dragging = true);
          _updateFromDy(d.localPosition.dy);
        },
        onVerticalDragUpdate: (d) => _updateFromDy(d.localPosition.dy),
        onVerticalDragEnd: (_) => setState(() => _dragging = false),
        onVerticalDragCancel: () => setState(() => _dragging = false),
        child: SizedBox(
          width: 28,
          height: _trackHeight,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              AnimatedContainer(
                duration: DesktopMotion.of(context, DesktopMotion.fast),
                curve: DesktopMotion.ease,
                width: trackW,
                height: _trackHeight,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: trackBg,
                  borderRadius: BorderRadius.circular(
                    DesktopMetrics.radiusPill,
                  ),
                ),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: FractionallySizedBox(
                    heightFactor: fraction,
                    widthFactor: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: widget.accent,
                        borderRadius: BorderRadius.circular(
                          DesktopMetrics.radiusPill,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: fraction * _trackHeight - 6.5,
                child: AnimatedScale(
                  duration: DesktopMotion.of(context, DesktopMotion.fast),
                  curve: DesktopMotion.ease,
                  scale: active ? 1.06 : 0.86,
                  child: Container(
                    width: 13,
                    height: 13,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: widget.isDark ? Colors.white : widget.accent,
                      border:
                          widget.isDark
                              ? Border.all(
                                color: Colors.black.withValues(alpha: 0.08),
                              )
                              : Border.all(color: Colors.white, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: widget.isDark ? 0.38 : 0.24,
                          ),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
