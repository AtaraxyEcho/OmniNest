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
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/music/domain/music_playable_item.dart'
    show LocalMusicRef;
import 'package:omninest/features/music/music_portal.dart';

part 'desktop_player_bar_parts.dart';
part 'desktop_player_bar_volume.dart';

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
        final centerMinWidth =
            narrow
                ? DesktopMetrics.playerBarNarrowCenterMinWidth
                : compact
                ? DesktopMetrics.playerBarCompactCenterMinWidth
                : is4k
                ? 340.0
                : is2k
                ? 300.0
                : DesktopMetrics.playerBarWideCenterMinWidth;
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
                            const SizedBox(width: 6),
                            DesktopConfirmPop(
                              active: favorite,
                              child: DesktopIconButton(
                                key: const ValueKey('desktop-player-favorite'),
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
                                        ? l10n.desktopMusicNoFavoritePermission
                                        : l10n.desktopMusicLocalFavoriteOnly,
                                    kind: DesktopToastKind.info,
                                    icon: DesktopIcons.info,
                                  );
                                },
                              ),
                            ),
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
                                              mode != MusicPlayMode.sequential,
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
                  // 播放岛常驻滚动视口正上方：改用单 Pass blur(18)（跳过 compose 色彩矩阵二道离屏 pass），
                  // 配合渐变玻璃层维持通透光泽，大幅压低每帧滚动的 GPU 模糊开销。
                  blur: 18,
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
                  DesktopPalette.cardBaseDark.withValues(alpha: 0.54),
                  DesktopPalette.stageBlack.withValues(alpha: 0.44),
                  DesktopPalette.cardBaseDark.withValues(alpha: 0.50),
                ]
                : [
                  DesktopPalette.cardBaseDark.withValues(alpha: 0.58),
                  DesktopPalette.stageBlack.withValues(alpha: 0.48),
                  DesktopPalette.cardBaseDark.withValues(alpha: 0.54),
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
                Colors.white.withValues(alpha: 0.64),
                DesktopPalette.popBaseLight.withValues(alpha: 0.44),
                Colors.white.withValues(alpha: 0.56),
              ]
              : [
                Colors.white.withValues(alpha: 0.68),
                DesktopPalette.popBaseLight.withValues(alpha: 0.48),
                Colors.white.withValues(alpha: 0.60),
              ],
    ),
    borderRadius: radius,
    border: Border.all(
      color: DesktopPalette.raiseBaseLight.withValues(
        alpha: backdropActive ? 0.12 : 0.10,
      ),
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
