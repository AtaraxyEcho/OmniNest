import 'dart:async';
import 'dart:math' as math;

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
import 'package:omninest/app/desktop/widgets/desktop_presence.dart';
import 'package:omninest/app/desktop/widgets/desktop_press.dart';
import 'package:omninest/app/desktop/widgets/desktop_visualizer.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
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

/// 常驻播放条（样例 `.playerbar`）。
///
/// 它挂在壳层而不是音乐页里：切模块音乐不停、控件不消失，这正是「一个
/// 产品一套壳」相对「每模块一个子系统」的关键差别。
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
    final compact = viewportWidth <= DesktopMetrics.playerBarCompactBreakpoint;
    final narrow = viewportWidth <= DesktopMetrics.playerBarNarrowBreakpoint;
    final trackCellWidth =
        narrow
            ? DesktopMetrics.playerBarNarrowTrackWidth
            : compact
            ? DesktopMetrics.playerBarCompactTrackWidth
            : DesktopMetrics.playerBarWideTrackWidth;
    final sectionGap =
        narrow
            ? DesktopMetrics.playerBarNarrowSectionGap
            : DesktopMetrics.playerBarWideSectionGap;
    final showVolume = !compact;
    final showVisualizer =
        viewportWidth >= DesktopMetrics.playerBarVisualizerBreakpoint;
    final snapshot = ref.watch(musicPortalSnapshotProvider).asData?.value;
    final track = snapshot?.activeTrack;
    final playing = snapshot?.isPlaying ?? false;
    // 只订阅播放条真正渲染的三个字段：中心控制器每次重建都会带上整份
    // 曲库快照（专辑/艺人/歌单/分页），直接 watch 整份 AsyncValue 会让
    // 后台次级回填把这条 36σ 毛玻璃底栏一起重建。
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
    // 时间轴订阅已隔离至 `_IsolatedPlayerSeekBar` 内部：此处不再于顶层
    // 订阅 `musicPortalPlaybackTimelineProvider`，避免播放期间每帧进度
    // tick 触发外层 36σ 毛玻璃容器整条重建。
    final actions = ref.watch(musicPortalActionsProvider);
    final dockOpen = ref.watch(desktopShellProvider.select((s) => s.dockOpen));
    final dockTab = ref.watch(desktopShellProvider.select((s) => s.dockTab));
    final shellController = ref.read(desktopShellProvider.notifier);

    return LayoutBuilder(
      builder: (context, viewport) {
        // 样例叠加顺序：desktop.css 给 left/right 16；extra.css 改成
        // left/right 0 + margin auto；more.css 覆盖成 width:min(1080,100%-40)。
        // 所以终值是「居中、面板宽 1080、两侧至少留 20px」，不是贴左。
        final margin =
            viewport.maxWidth <= 700
                ? 9.0
                : compact
                ? DesktopMetrics.playerBarCompactMargin
                : DesktopMetrics.playerBarWideMargin;
        final maxPanelWidth =
            compact
                ? DesktopMetrics.playerBarCompactMaxWidth
                : DesktopMetrics.playerBarMaxWidth;
        final available = viewport.maxWidth - 2 * margin;
        final panelWidth =
            available <= 0 ? 0.0 : math.min(maxPanelWidth, available);

        final backdropActive = DesktopShellScope.isBackdropActive(context);
        final solidSurface = LowPerfScope.isSolidSurface(context);
        final useGlass = backdropActive && !solidSurface;
        final useFrostedCard = !backdropActive && !solidSurface;
        // 对齐原型 glassbar.css & FLUTTER-GLASS.md:26：开壁纸且非实底时用 20px 圆角
        // 液态玻璃（blur 12 / sat 1.5 / 三层深浅投影 + 高光边）；无壁纸或实底回退不透明抬升面。
        final radius = BorderRadius.circular(
          useGlass ? 20.0 : DesktopMetrics.radiusPlayerBar,
        );
        final shadowColor =
            skin.isDark ? Colors.black : const Color(0xFF1C2834);
        final shadows =
            useGlass
                ? [
                  BoxShadow(
                    color: shadowColor.withValues(
                      alpha: skin.isDark ? 0.16 : 0.10,
                    ),
                    spreadRadius: 0.5,
                  ),
                  BoxShadow(
                    color: shadowColor.withValues(
                      alpha: skin.isDark ? 0.12 : 0.06,
                    ),
                    blurRadius: 16,
                    spreadRadius: -6,
                  ),
                  BoxShadow(
                    color: shadowColor.withValues(
                      alpha: skin.isDark ? 0.35 : 0.18,
                    ),
                    blurRadius: 20,
                    spreadRadius: -10,
                    offset: const Offset(0, 8),
                  ),
                ]
                : [
                  BoxShadow(
                    color: shadowColor.withValues(
                      alpha: skin.isDark ? 0.45 : 0.14,
                    ),
                    blurRadius: 32,
                    offset: const Offset(0, 14),
                    spreadRadius: -12,
                  ),
                  BoxShadow(
                    color: shadowColor.withValues(
                      alpha: skin.isDark ? 0.12 : 0.06,
                    ),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ];

        return Center(
          child: SizedBox(
            key: const ValueKey('desktop-player-bar'),
            width: panelWidth,
            height: DesktopMetrics.playerBarHeight,
            child: DesktopOutsetShadow(
              borderRadius: radius,
              shadows: shadows,
              child: Builder(
                builder: (context) {
                  final panel = Container(
                    key: const ValueKey('desktop-player-bar-panel'),
                    padding: const EdgeInsets.fromLTRB(10, 0, 18, 0),
                    decoration: BoxDecoration(
                      color: skin.playerBarSurfaceFor(
                        solid: solidSurface,
                        backdropActive: backdropActive,
                      ),
                      borderRadius: radius,
                      border: Border.all(
                        width: useGlass ? 1.2 : 1.0,
                        color:
                            useGlass
                                ? Colors.white.withValues(
                                  alpha: skin.isDark ? 0.24 : 0.72,
                                )
                                : skin.line,
                      ),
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
                                    artUrl:
                                        track.coverUrl ?? track.listCoverUrl,
                                  );
                                  desktopPush(
                                    context,
                                    DesktopRoutes.nowPlaying,
                                  );
                                }

                                return Row(
                                  children: [
                                    SizedBox(
                                      width: trackCellWidth,
                                      child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: _TrackCell(
                                          track: track,
                                          playing: playing,
                                          showArtist: !narrow,
                                          onOpen: openNowPlaying,
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: sectionGap),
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
                                        tooltip: l10n.desktopFavorite,
                                        color: favorite ? skin.liked : null,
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
                                                : l10n
                                                    .desktopMusicLocalFavoriteOnly,
                                            kind: DesktopToastKind.info,
                                            icon: DesktopIcons.info,
                                          );
                                        },
                                      ),
                                    ),
                                    SizedBox(width: sectionGap),
                                    Expanded(
                                      child: Center(
                                        child: ConstrainedBox(
                                          constraints: BoxConstraints(
                                            minWidth:
                                                narrow
                                                    ? DesktopMetrics
                                                        .playerBarNarrowCenterMinWidth
                                                    : compact
                                                    ? DesktopMetrics
                                                        .playerBarCompactCenterMinWidth
                                                    : DesktopMetrics
                                                        .playerBarWideCenterMinWidth,
                                            maxWidth:
                                                DesktopMetrics
                                                    .playerBarCenterMaxWidth,
                                          ),
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              SizedBox(
                                                height: 34,
                                                child: Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    DesktopIconButton(
                                                      key: const ValueKey(
                                                        'desktop-player-mode',
                                                      ),
                                                      icon: switch (mode) {
                                                        MusicPlayMode
                                                            .sequential =>
                                                          DesktopIcons
                                                              .listOrder,
                                                        MusicPlayMode
                                                            .repeatAll =>
                                                          DesktopIcons
                                                              .repeatAll,
                                                        MusicPlayMode.shuffle =>
                                                          DesktopIcons.shuffle,
                                                        MusicPlayMode
                                                            .repeatOne =>
                                                          DesktopIcons
                                                              .repeatOne,
                                                      },
                                                      size: 28,
                                                      iconSize: 15,
                                                      active:
                                                          mode !=
                                                          MusicPlayMode
                                                              .sequential,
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
                                                    const SizedBox(width: 4),
                                                    DesktopIconButton(
                                                      key: const ValueKey(
                                                        'desktop-player-previous',
                                                      ),
                                                      icon:
                                                          DesktopIcons.previous,
                                                      size: 28,
                                                      iconSize: 18,
                                                      tooltip:
                                                          l10n.desktopPrevious,
                                                      onPressed:
                                                          () =>
                                                              actions
                                                                  .previousTrack(),
                                                    ),
                                                    const SizedBox(width: 4),
                                                    _PlayButton(
                                                      key: const ValueKey(
                                                        'desktop-player-play',
                                                      ),
                                                      playing: playing,
                                                      onPressed:
                                                          () =>
                                                              actions
                                                                  .togglePlayback(),
                                                    ),
                                                    const SizedBox(width: 4),
                                                    DesktopIconButton(
                                                      key: const ValueKey(
                                                        'desktop-player-next',
                                                      ),
                                                      icon: DesktopIcons.next,
                                                      size: 28,
                                                      iconSize: 18,
                                                      tooltip: l10n.desktopNext,
                                                      onPressed:
                                                          () =>
                                                              actions
                                                                  .nextTrack(),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              // 关键：只有这一行随 16ms 播放位置流重建。此前 StreamBuilder 包住
                                              // 整个 Row（封面、按钮、频谱），音乐播放时每帧重建几十个 widget，
                                              // 连带玻璃面板的 child 每帧换新，backdrop 层也跟着重录。
                                              Transform.translate(
                                                offset: const Offset(0, -2),
                                                child: _IsolatedPlayerSeekBar(
                                                  durationSeconds:
                                                      durationSeconds,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: sectionGap),
                                    // 样例 `.pb-viz`：extra.css 默认 `display:none`，
                                    // 只有 ≥1360 宽才显示 64×26、85% 不透明度。
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (showVisualizer) ...[
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              right: 8,
                                            ),
                                            child: SizedBox(
                                              width: 64,
                                              height: 26,
                                              child: Opacity(
                                                opacity: 0.85,
                                                alwaysIncludeSemantics: true,
                                                child: DesktopVisualizer(
                                                  playing: playing,
                                                  color: skin.accent,
                                                  bars: 14,
                                                ),
                                              ),
                                            ),
                                          ),
                                          SizedBox(
                                            width:
                                                DesktopMetrics
                                                    .playerBarControlGap,
                                          ),
                                        ],
                                        DesktopIconButton(
                                          key: const ValueKey(
                                            'desktop-player-queue',
                                          ),
                                          icon: DesktopIcons.queue,
                                          tooltip: l10n.desktopDockQueue,
                                          active:
                                              dockOpen &&
                                              dockTab == DesktopDockTab.queue,
                                          onPressed: () {
                                            // 样例 Shell.tsx:280 是 setDock(!a.dock)：
                                            // 再点一次收起，而不是无条件打开队列。
                                            if (dockOpen &&
                                                dockTab ==
                                                    DesktopDockTab.queue) {
                                              shellController.setDock(false);
                                            } else {
                                              shellController.setDockTab(
                                                DesktopDockTab.queue,
                                              );
                                            }
                                          },
                                        ),
                                        SizedBox(
                                          width:
                                              DesktopMetrics
                                                  .playerBarControlGap,
                                        ),
                                        if (engine == null) ...[
                                          DesktopIconButton(
                                            key: const ValueKey(
                                              'desktop-player-mute',
                                            ),
                                            icon: DesktopIcons.volume,
                                            tooltip: l10n.desktopMute,
                                            onPressed: null,
                                          ),
                                          if (showVolume) ...[
                                            SizedBox(
                                              width:
                                                  DesktopMetrics
                                                      .playerBarControlGap,
                                            ),
                                            DesktopSlider(
                                              key: const ValueKey(
                                                'desktop-player-volume',
                                              ),
                                              width: 92,
                                              value: _lastAudibleVolume,
                                              max: 100,
                                              trackColor: skin.raise3,
                                              fillColor: skin.accent,
                                              thumbAlwaysVisible: false,
                                              onChanged: (_) {},
                                            ),
                                          ],
                                        ] else
                                          StreamBuilder<double>(
                                            stream: engine.stream.volume,
                                            initialData: engine.state.volume,
                                            builder: (context, volumeSnap) {
                                              final volume =
                                                  (volumeSnap.data ??
                                                          engine.state.volume)
                                                      .clamp(0.0, 100.0)
                                                      .toDouble();
                                              if (volume > 0) {
                                                _lastAudibleVolume = volume;
                                              }
                                              return Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  DesktopIconButton(
                                                    key: const ValueKey(
                                                      'desktop-player-mute',
                                                    ),
                                                    icon:
                                                        volume <= 0
                                                            ? DesktopIcons.mute
                                                            : DesktopIcons
                                                                .volume,
                                                    tooltip: l10n.desktopMute,
                                                    onPressed:
                                                        () => engine.setVolume(
                                                          volume <= 0
                                                              ? _lastAudibleVolume
                                                              : 0,
                                                        ),
                                                  ),
                                                  if (showVolume) ...[
                                                    SizedBox(
                                                      width:
                                                          DesktopMetrics
                                                              .playerBarControlGap,
                                                    ),
                                                    DesktopSlider(
                                                      key: const ValueKey(
                                                        'desktop-player-volume',
                                                      ),
                                                      width: 92,
                                                      value: volume,
                                                      max: 100,
                                                      trackColor: skin.raise3,
                                                      fillColor: skin.accent,
                                                      thumbAlwaysVisible: false,
                                                      onChanged:
                                                          engine.setVolume,
                                                    ),
                                                  ],
                                                ],
                                              );
                                            },
                                          ),
                                        SizedBox(
                                          width:
                                              DesktopMetrics
                                                  .playerBarControlGap,
                                        ),
                                        DesktopIconButton(
                                          key: const ValueKey(
                                            'desktop-player-expand',
                                          ),
                                          icon: DesktopIcons.expand,
                                          tooltip: l10n.desktopExpand,
                                          onPressed: openNowPlaying,
                                        ),
                                      ],
                                    ),
                                  ],
                                );
                              },
                            ),
                  );
                  if (useGlass) {
                    return DesktopGlassSurface(
                      key: const ValueKey('desktop-player-bar-glass'),
                      borderRadius: radius,
                      blur: 12,
                      saturation: 1.5,
                      child: panel,
                    );
                  }
                  if (useFrostedCard) {
                    // 对齐 motion.css:55：无壁纸 Glass 态仍保留 blur(28px) saturate(1.4) 磨砂卡片。
                    return DesktopGlassSurface(
                      key: const ValueKey('desktop-player-bar-frosted'),
                      borderRadius: radius,
                      blur: 28,
                      saturation: 1.4,
                      child: panel,
                    );
                  }
                  return ClipRRect(borderRadius: radius, child: panel);
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TrackCell extends StatelessWidget {
  const _TrackCell({
    required this.track,
    required this.playing,
    required this.showArtist,
    required this.onOpen,
  });

  final MusicPortalTrack track;
  final bool playing;
  final bool showArtist;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    return DesktopHover(
      builder:
          (context, hovered) => Tooltip(
            // 样例 `.pb-track` 的 title 挂在整个按钮上，不是塞一个 0×4 的
            // Tooltip 到行尾——那样鼠标移到封面上没有任何提示。
            message: l10n.desktopOpenNowPlaying,
            child: GestureDetector(
              onTap: onOpen,
              behavior: HitTestBehavior.opaque,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: hovered ? skin.raise : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _SpinningArt(track: track, playing: playing),
                    const SizedBox(width: 10),
                    Flexible(
                      fit: FlexFit.loose,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          DesktopRise(
                            key: ValueKey<String>(track.id),
                            duration: DesktopMotion.pane,
                            offset: 8,
                            child: Text(
                              track.title,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: DesktopType.denseStrong(
                                skin.text,
                              ).copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                          if (showArtist) ...[
                            const SizedBox(height: 1),
                            Text(
                              track.artistName,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: DesktopType.fieldHint(skin.text3),
                            ),
                          ],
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

/// 播放条封面（样例 `polish.css:705-710` + `motion.css:56`）：
/// 稳态 `52×52` 圆角 `10px` 方形封面（不旋转、不裁圆、无孔洞）；播放时在底部与四周
/// 柔和呼吸 2.8s 强调色微光，并挂载共享元素锚点键供沉浸页飞入过渡使用。
class _SpinningArt extends StatefulWidget {
  const _SpinningArt({required this.track, required this.playing});

  final MusicPortalTrack track;
  final bool playing;

  @override
  State<_SpinningArt> createState() => _SpinningArtState();
}

class _SpinningArtState extends State<_SpinningArt>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breathe = AnimationController(
    vsync: this,
    // repeat(reverse: true) 单程取半周期（1400ms），使完整呼吸引擎严格等于 2800ms（polish.css:709）。
    duration: Duration(
      milliseconds: DesktopMotion.playerBreathe.inMilliseconds ~/ 2,
    ),
  );

  bool _reducedMotion = false;

  @override
  void initState() {
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_reducedMotion != reduced) {
      _reducedMotion = reduced;
    }
    _sync();
  }

  @override
  void didUpdateWidget(_SpinningArt oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final animate = widget.playing && !_reducedMotion;
    if (animate) {
      if (!_breathe.isAnimating) {
        _breathe.repeat(reverse: true);
      }
    } else {
      _breathe.stop();
      _breathe.value = 0;
    }
  }

  @override
  void dispose() {
    _breathe.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final radius = BorderRadius.circular(DesktopMetrics.radiusSm);
    return AnimatedBuilder(
      animation: _breathe,
      builder: (context, child) {
        final glow =
            widget.playing ? Curves.easeInOut.transform(_breathe.value) : 0.0;
        return Container(
          key: DesktopNowPlayingArtTransition.sourceKey,
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.40),
                blurRadius: widget.playing ? 22 : 18,
                offset: const Offset(0, 6),
              ),
              if (widget.playing) ...[
                BoxShadow(
                  color: skin.accentWash(0.28 + 0.27 * glow),
                  blurRadius: 0,
                  spreadRadius: 1.5 + 0.5 * glow,
                ),
                BoxShadow(
                  color: skin.accentWash(0.18 + 0.17 * glow),
                  blurRadius: 14 + 8 * glow,
                ),
              ],
            ],
          ),
          child: ClipRRect(borderRadius: radius, child: child),
        );
      },
      child: DesktopCover(
        url: widget.track.listCoverUrl ?? widget.track.coverUrl,
        kind: DesktopCoverKind.music,
        fallbackIcon: DesktopIcons.music,
        cacheKey: 'desktop-player-${widget.track.id}',
        iconSize: 18,
      ),
    );
  }
}

/// 独立订阅 `musicPortalPlaybackTimelineProvider` 的进度条与时间文案容器：
/// 将时间轴订阅与拖拽态（`_scrubSeconds`）隔离在独立 `Consumer` 子树内，
/// 避免播放期间每帧进度 tick 或拖拽导致外层 36σ 毛玻璃播放栏整条重建。
class _IsolatedPlayerSeekBar extends StatefulWidget {
  const _IsolatedPlayerSeekBar({required this.durationSeconds});

  final int durationSeconds;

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
