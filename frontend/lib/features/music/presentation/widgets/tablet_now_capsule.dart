import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/music/application/music_audio_playback.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/application/music_playback_session.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_primitives.dart';

/// 平板 v2 顶栏常驻紧凑播放胶囊（对齐原型 `TabletChrome.tsx` + `tablet-v2.css:593-680` `.tb-cap`）。
///
/// 尺寸 `42×256`（`<=840px` 收紧至 `214px`）、`r=21`：
/// - 左侧 32×32 圆形封面 + 单行歌名/艺人，点击打开全屏播放页；
/// - 右侧 32×32 柔和粉彩播放/暂停圆钮（`--tb-btn-accent`）；
/// - 底部 2px 实时进度细线（`--tb-prog`），通过独立 ValueNotifier 隔绝高频进度重绘。
class TabletNowCapsule extends ConsumerStatefulWidget {
  const TabletNowCapsule({required this.onOpen, super.key});

  final VoidCallback onOpen;

  @override
  ConsumerState<TabletNowCapsule> createState() => _TabletNowCapsuleState();
}

class _TabletNowCapsuleState extends ConsumerState<TabletNowCapsule> {
  MusicAudioPlayback? _boundPlayer;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;
  final ValueNotifier<double> _progress = ValueNotifier<double>(0.0);
  Duration _lastPos = Duration.zero;
  Duration _lastDur = Duration.zero;

  void _bindPlayer(MusicAudioPlayback player) {
    if (identical(_boundPlayer, player)) return;
    _posSub?.cancel();
    _durSub?.cancel();
    _boundPlayer = player;
    _lastPos = player.state.position;
    _lastDur = player.state.duration;
    _syncProgress();
    _posSub = player.stream.position.listen((value) {
      if (!mounted) return;
      if ((value - _lastPos).inMilliseconds.abs() >= 250) {
        _lastPos = value;
        _syncProgress();
      }
    });
    _durSub = player.stream.duration.listen((value) {
      if (!mounted) return;
      if (value != _lastDur) {
        _lastDur = value;
        _syncProgress();
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _bindPlayer(ref.read(musicPlaybackSessionProvider).player);
  }

  void _syncProgress() {
    final totalMs = _lastDur.inMilliseconds;
    final next =
        totalMs > 0 ? (_lastPos.inMilliseconds / totalMs).clamp(0.0, 1.0) : 0.0;
    if ((next - _progress.value).abs() >= 0.002 || next == 0.0) {
      _progress.value = next;
    }
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _durSub?.cancel();
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final player = ref.watch(
      musicPlaybackSessionProvider.select((session) => session.player),
    );
    _bindPlayer(player);
    final center = ref.watch(musicCenterControllerProvider).asData?.value;
    final track = center?.currentItem?.track ?? center?.activeTrack;
    if (track == null) {
      return const SizedBox.shrink();
    }
    final playing = center?.isPlaying == true;
    final l10n = AppLocalizations.of(context);
    final accent = ref.watch(
      desktopAppearanceProvider.select((value) => value.accent),
    );
    final tb = TabletV2Tokens.of(context, accent: accent);
    final noBlur = tb.isSolid || LowPerfScope.disablesBlur(context);
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final capsuleWidth = viewportWidth <= 840 ? 214.0 : 256.0;
    const radius = BorderRadius.all(Radius.circular(21));

    final inner = Container(
      key: const ValueKey<String>('omninest.tablet.now-capsule'),
      width: capsuleWidth,
      height: 42,
      decoration:
          tb.isSolid
              ? BoxDecoration(
                color: tb.panelColor,
                borderRadius: radius,
                border: Border.all(color: tb.line),
              )
              : tb.panelDecoration(borderRadius: radius),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    button: true,
                    label:
                        '${l10n.musicDeckNowPlaying} · ${track.title} · ${track.artistName}',
                    child: InkWell(
                      borderRadius: radius,
                      onTap: () {
                        OmniHaptic.tap();
                        widget.onOpen();
                      },
                      child: Row(
                        children: [
                          SizedBox.square(
                            dimension: 32,
                            child: ClipOval(
                              child:
                                  track.listCoverUrl != null &&
                                          track.listCoverUrl!.isNotEmpty
                                      ? MusicDeckArtwork(
                                        title: track.title,
                                        imageUrl: track.listCoverUrl,
                                        borderRadius: 16,
                                      )
                                      : ColoredBox(
                                        color: tb.line,
                                        child: Center(
                                          child: OmniIcon(
                                            icon: OmniIcons.music,
                                            size: 14,
                                            color: tb.panelMuted,
                                          ),
                                        ),
                                      ),
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  track.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: tb.panelInk,
                                    fontSize: AppTypography.bodySmall,
                                    fontWeight: FontWeight.w600,
                                    height: 1.15,
                                  ),
                                ),
                                Text(
                                  track.artistName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: tb.panelMuted,
                                    fontSize: AppTypography.labelSmall,
                                    height: 1.15,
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
                const SizedBox(width: 8),
                MobilePressable(
                  semanticLabel:
                      '${playing ? l10n.musicPause : l10n.musicPlay} · ${track.title}',
                  pressedScale: 0.90,
                  onTap: () {
                    OmniHaptic.tap();
                    unawaited(
                      ref
                          .read(musicCenterControllerProvider.notifier)
                          .togglePlayback(),
                    );
                  },
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: tb.btnAccent,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: OmniIcon(
                      icon: playing ? OmniIcons.pause : OmniIcons.play,
                      size: 14,
                      filled: true,
                      color: tb.btnAccentInk,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 2,
            child: IgnorePointer(
              child: ValueListenableBuilder<double>(
                valueListenable: _progress,
                builder: (context, value, _) {
                  if (value <= 0) {
                    return const SizedBox.shrink();
                  }
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: value,
                      child: ColoredBox(
                        color: tb.progAccent,
                        child: const SizedBox.expand(),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );

    return ClipRRect(
      borderRadius: radius,
      child:
          noBlur
              ? inner
              : MobileEnvBlur(
                sigma: tb.blurSigma,
                saturation: tb.blurSaturation,
                child: inner,
              ),
    );
  }
}
