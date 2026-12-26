import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/music_chrome_colors.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/application/music_playback_session.dart';
import 'package:omninest/features/music/domain/music_playable_item.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_primitives.dart';
import 'package:omninest/features/music/presentation/widgets/music_playing_bars.dart';

/// 平板 v2 首页合一卡下半区的交互式在听控制台（对齐 `tablet-v2.css:869-1047` `.tb-home-np`）。
///
/// 独立放在 `features/music/` 并经 `music_shell_ui.dart` 导出，确保 Portal 层不产生跨模块内部依赖。
class TabletHomeNowPlayingSection extends ConsumerStatefulWidget {
  const TabletHomeNowPlayingSection({
    required this.onOpenNowPlaying,
    required this.onOpenMusic,
    super.key,
  });

  final VoidCallback onOpenNowPlaying;
  final VoidCallback onOpenMusic;

  @override
  ConsumerState<TabletHomeNowPlayingSection> createState() =>
      _TabletHomeNowPlayingSectionState();
}

class _TabletHomeNowPlayingSectionState
    extends ConsumerState<TabletHomeNowPlayingSection> {
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;
  final ValueNotifier<Duration> _position = ValueNotifier<Duration>(
    Duration.zero,
  );
  final ValueNotifier<Duration> _duration = ValueNotifier<Duration>(
    Duration.zero,
  );
  final ValueNotifier<double?> _dragFraction = ValueNotifier<double?>(null);
  final GlobalKey _scrubTrackKey = GlobalKey();
  bool _scrubHovered = false;
  late final Listenable _timelineListenable;

  @override
  void initState() {
    super.initState();
    _timelineListenable = Listenable.merge([
      _position,
      _duration,
      _dragFraction,
    ]);
    final player = ref.read(musicPlaybackSessionProvider).player;
    _position.value = player.state.position;
    _duration.value = player.state.duration;
    _posSub = player.stream.position.listen((value) {
      if (!mounted || _dragFraction.value != null) return;
      if ((value - _position.value).inMilliseconds.abs() >= 250) {
        _position.value = value;
      }
    });
    _durSub = player.stream.duration.listen((value) {
      if (!mounted) return;
      if (value != _duration.value) {
        _duration.value = value;
      }
    });
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _durSub?.cancel();
    _position.dispose();
    _duration.dispose();
    _dragFraction.dispose();
    super.dispose();
  }

  String _formatClock(Duration d) {
    final total = d.inSeconds < 0 ? 0 : d.inSeconds;
    final m = total ~/ 60;
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } on Object catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      showOmniFeedback(
        context,
        errorReason(error, l10n),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final accent = ref.watch(
      desktopAppearanceProvider.select((value) => value.accent),
    );
    final tb = TabletV2Tokens.of(context, accent: accent);
    final center = ref.watch(musicCenterControllerProvider).asData?.value;
    final currentItem = center?.currentItem;
    final track = currentItem?.track ?? center?.activeTrack;
    final isPlaying = center?.isPlaying == true;
    final controller = ref.read(musicCenterControllerProvider.notifier);

    if (track == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.musicDeckNowPlaying.toUpperCase(),
              style: TextStyle(
                color: tb.panelMuted,
                fontSize: AppTypography.labelMicro,
                letterSpacing: 1.3,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: widget.onOpenMusic,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: tb.line,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: OmniIcon(
                        icon: OmniIcons.music,
                        size: 22,
                        color: tb.panelMuted,
                      ),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.musicNotPlaying,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: AppTypography.serifFamily,
                              fontFamilyFallback:
                                  AppTypography.serifFamilyFallback,
                              fontSize: AppTypography.titleLarge,
                              color: tb.panelInk,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            l10n.musicDeckSelectTrack,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppTypography.bodySmall,
                              color: tb.panelMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: tb.btnAccent,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: OmniIcon(
                        icon: OmniIcons.play,
                        size: 16,
                        filled: true,
                        color: tb.btnAccentInk,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    final canFavorite =
        currentItem?.ref is LocalMusicRef &&
        ref.watch(userCapabilitiesProvider).canManageOwnActivity;
    final liked = track.favorite;

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.musicDeckNowPlaying.toUpperCase(),
            style: TextStyle(
              color: tb.panelMuted,
              fontSize: AppTypography.labelMicro,
              letterSpacing: 1.3,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    OmniHaptic.tap();
                    widget.onOpenNowPlaying();
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Row(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: tb.line),
                            boxShadow: const [
                              BoxShadow(
                                color: TabletV2Tokens.coverDropShadow,
                                blurRadius: 12,
                                spreadRadius: -4,
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                          child: MusicDeckArtwork(
                            title: track.title,
                            imageUrl: track.listCoverUrl,
                            borderRadius: 9,
                          ),
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      track.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: AppTypography.serifFamily,
                                        fontFamilyFallback:
                                            AppTypography.serifFamilyFallback,
                                        // ignore: font_size_whitelist
                                        fontSize: 24,
                                        height: 1.06,
                                        color: tb.panelInk,
                                      ),
                                    ),
                                  ),
                                  if (isPlaying) ...[
                                    const SizedBox(width: 7),
                                    MusicPlayingBars(
                                      size: 11,
                                      barWidth: 2,
                                      color: tb.progAccent,
                                      active: true,
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                track.albumTitle.isNotEmpty
                                    ? '${track.artistName} · ${track.albumTitle}'
                                    : track.artistName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: AppTypography.bodySmall,
                                  color: tb.panelMuted,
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
              if (canFavorite) ...[
                const SizedBox(width: 6),
                MobilePressable(
                  semanticLabel:
                      liked ? l10n.favoriteRemoved : l10n.favoriteAdded,
                  pressedScale: 0.88,
                  onTap: () {
                    OmniHaptic.tap();
                    unawaited(_run(() => controller.toggleFavorite(track)));
                  },
                  child: SizedBox.square(
                    dimension: 36,
                    child: Center(
                      child: OmniIcon(
                        icon: OmniIcons.heart,
                        size: 18,
                        filled: liked,
                        color:
                            liked
                                ? MusicChromeColors.favoriteHeart
                                : tb.panelMuted,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          AnimatedBuilder(
            animation: _timelineListenable,
            builder: (context, _) {
              final total =
                  _duration.value.inMilliseconds > 0
                      ? _duration.value
                      : Duration(seconds: track.durationSeconds ?? 0);
              final totalMs = total.inMilliseconds;
              final drag = _dragFraction.value;
              final fraction =
                  drag ??
                  (totalMs > 0
                      ? (_position.value.inMilliseconds / totalMs).clamp(
                        0.0,
                        1.0,
                      )
                      : 0.0);
              final shownPos =
                  drag != null && totalMs > 0
                      ? Duration(milliseconds: (drag * totalMs).round())
                      : _position.value;
              final dragging = drag != null;
              final clampedFraction = fraction.clamp(0.0, 1.0);
              void seekToFraction(double targetFraction) {
                if (totalMs <= 0) return;
                final clamped = targetFraction.clamp(0.0, 1.0);
                final target = Duration(
                  milliseconds: (clamped * totalMs).round(),
                );
                _position.value = target;
                unawaited(
                  _run(
                    () => ref
                        .read(musicPlaybackSessionProvider)
                        .player
                        .seek(target),
                  ),
                );
              }

              double fractionForLocalX(double dx) {
                final box =
                    _scrubTrackKey.currentContext?.findRenderObject()
                        as RenderBox?;
                final width =
                    box != null && box.hasSize && box.size.width > 0
                        ? box.size.width
                        : 1.0;
                return (dx / width).clamp(0.0, 1.0);
              }

              final showThumb = dragging || _scrubHovered;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 对齐原型 `.tb-home-np-scrub`：静止 3px 细线，悬停或拖动时加粗至 5px 并显出 11px 指示点；
                  // 不使用 LayoutBuilder，使竖屏合并卡可安全套用 IntrinsicHeight 自适应高度。
                  Semantics(
                    slider: true,
                    value: '${(clampedFraction * 100).round()}%',
                    onIncrease:
                        () => seekToFraction(
                          (clampedFraction + 0.05).clamp(0.0, 1.0),
                        ),
                    onDecrease:
                        () => seekToFraction(
                          (clampedFraction - 0.05).clamp(0.0, 1.0),
                        ),
                    child: MouseRegion(
                      onEnter: (_) => setState(() => _scrubHovered = true),
                      onExit: (_) => setState(() => _scrubHovered = false),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapUp:
                            (details) => seekToFraction(
                              fractionForLocalX(details.localPosition.dx),
                            ),
                        onHorizontalDragStart:
                            (details) =>
                                _dragFraction.value = fractionForLocalX(
                                  details.localPosition.dx,
                                ),
                        onHorizontalDragUpdate:
                            (details) =>
                                _dragFraction.value = fractionForLocalX(
                                  details.localPosition.dx,
                                ),
                        onHorizontalDragEnd: (_) {
                          final committed = _dragFraction.value;
                          _dragFraction.value = null;
                          if (committed != null) {
                            seekToFraction(committed);
                          }
                        },
                        onHorizontalDragCancel:
                            () => _dragFraction.value = null,
                        child: SizedBox(
                          key: _scrubTrackKey,
                          height: 20,
                          width: double.infinity,
                          child: Stack(
                            clipBehavior: Clip.none,
                            alignment: Alignment.centerLeft,
                            children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                height: showThumb ? 5 : 3,
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  color: tb.line2,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                clipBehavior: Clip.antiAlias,
                                alignment: Alignment.centerLeft,
                                child: FractionallySizedBox(
                                  widthFactor: clampedFraction,
                                  child: ColoredBox(
                                    color: tb.progAccent,
                                    child: const SizedBox.expand(),
                                  ),
                                ),
                              ),
                              if (showThumb)
                                Align(
                                  alignment: Alignment(
                                    clampedFraction * 2 - 1,
                                    0,
                                  ),
                                  child: Container(
                                    width: 11,
                                    height: 11,
                                    decoration: BoxDecoration(
                                      color: tb.progAccent,
                                      shape: BoxShape.circle,
                                      boxShadow: const [
                                        BoxShadow(
                                          color: TabletV2Tokens.coverDropShadow,
                                          blurRadius: 6,
                                          offset: Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _formatClock(shownPos),
                        style: TextStyle(
                          fontSize: AppTypography.labelMicro,
                          color: tb.panelMuted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        _formatClock(total),
                        style: TextStyle(
                          fontSize: AppTypography.labelMicro,
                          color: tb.panelMuted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              MobilePressable(
                semanticLabel: l10n.corePrevious,
                pressedScale: 0.88,
                onTap: () {
                  OmniHaptic.tap();
                  unawaited(_run(controller.previousTrack));
                },
                child: SizedBox.square(
                  dimension: 38,
                  child: Center(
                    child: Icon(
                      Icons.skip_previous_rounded,
                      size: 22,
                      color: tb.panelInk2,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 20),
              MobilePressable(
                semanticLabel: isPlaying ? l10n.musicPause : l10n.musicPlay,
                pressedScale: 0.91,
                onTap: () {
                  OmniHaptic.tap();
                  unawaited(_run(controller.togglePlayback));
                },
                child: Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: tb.btnAccent,
                    shape: BoxShape.circle,
                    boxShadow: const [
                      BoxShadow(
                        color: TabletV2Tokens.playButtonDropShadow,
                        blurRadius: 16,
                        spreadRadius: -6,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: OmniIcon(
                    icon: isPlaying ? OmniIcons.pause : OmniIcons.play,
                    size: 18,
                    filled: true,
                    color: tb.btnAccentInk,
                  ),
                ),
              ),
              const SizedBox(width: 20),
              MobilePressable(
                semanticLabel: l10n.coreNext,
                pressedScale: 0.88,
                onTap: () {
                  OmniHaptic.tap();
                  unawaited(_run(controller.nextTrack));
                },
                child: SizedBox.square(
                  dimension: 38,
                  child: Center(
                    child: Icon(
                      Icons.skip_next_rounded,
                      size: 22,
                      color: tb.panelInk2,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
