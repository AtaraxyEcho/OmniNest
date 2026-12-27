import 'dart:async';

import 'package:flutter/services.dart'
    show HardwareKeyboard, KeyDownEvent, KeyEvent, LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_focus_outline.dart';
import 'package:omninest/app/desktop/widgets/desktop_press.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/music/application/music_local_preferences_controller.dart';
import 'package:omninest/features/music/application/music_platform_library_controller.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/features/music/presentation/player/music_playback_settings_dialog.dart'
    show musicQualityLabel;

const List<String> _desktopQualityFallbackLevels = <String>[
  'hires',
  'lossless',
  'exhigh',
  'higher',
  'standard',
];

const Map<String, int> _desktopQualityOrder = <String, int>{
  'jymaster': 0,
  'jyeffect': 1,
  'sky': 2,
  'dolby': 3,
  'hires': 4,
  'lossless': 5,
  'exhigh': 6,
  'higher': 7,
  'standard': 8,
};

/// 音质徽章短码：在底部播放条与全屏播控栏以紧凑音频规格标识呈现，
/// 避免把冗长的下拉框塞进音乐页顶部 Tab 导航栏。
String desktopMusicQualityShortTag(String level) {
  return switch (level) {
    'jymaster' => 'MASTER',
    'jyeffect' => 'SURR',
    'sky' => 'SPATIAL',
    'dolby' => 'ATMOS',
    'hires' => 'Hi-Res',
    'lossless' => 'SQ',
    'exhigh' => 'HQ',
    'higher' => 'HIGH',
    'standard' => 'STD',
    _ => level.toUpperCase(),
  };
}

/// 紧凑的桌面端音质切换徽章 + 上浮选单，用于底部播放条与全屏正在播放页。
class DesktopMusicQualityBadge extends ConsumerStatefulWidget {
  const DesktopMusicQualityBadge({
    this.onStage = false,
    this.frameless = false,
    this.foregroundColor,
    super.key,
  });

  /// 沉浸式暗底播控舞台（如全屏正在播放页）使用常亮浅墨描边。
  final bool onStage;

  /// 桌面底栏无框微标模式（`playerctl.css:426-458` `.qchip`）：静止无边框，悬停/展开呈色胶囊。
  final bool frameless;

  /// 液态玻璃等自定义前景墨色覆盖。
  final Color? foregroundColor;

  @override
  ConsumerState<DesktopMusicQualityBadge> createState() =>
      _DesktopMusicQualityBadgeState();
}

class _DesktopMusicQualityBadgeState
    extends ConsumerState<DesktopMusicQualityBadge>
    with SingleTickerProviderStateMixin {
  final LayerLink _link = LayerLink();
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: MotionToken.resolveForPlatform(MotionToken.fast),
    reverseDuration: MotionToken.resolveForPlatform(MotionToken.fast),
  );
  OverlayEntry? _entry;
  bool _open = false;
  bool _openUpward = true;
  double _dx = 0;

  @override
  void dispose() {
    _removeEntry();
    _anim.dispose();
    super.dispose();
  }

  List<String> _resolveLevels(String current) {
    final platform = ref.read(musicPlatformLibraryProvider).asData?.value;
    final available = <String>{
      for (final status
          in platform?.connectedStatuses ?? const <MusicPlatformStatus>[])
        ...status.capabilities.qualityLevels,
    };
    final levels =
        (available.isEmpty ? _desktopQualityFallbackLevels : available).toList()
          ..sort((a, b) {
            final left = _desktopQualityOrder[a] ?? 99;
            final right = _desktopQualityOrder[b] ?? 99;
            return left.compareTo(right);
          });
    if (!levels.contains(current)) {
      levels.add(current);
    }
    return levels;
  }

  Future<void> _selectQuality(String quality, String current) async {
    _close();
    if (quality == current) return;
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(musicLocalPreferencesControllerProvider.notifier)
          .setOnlineQuality(quality);
    } on Object catch (error) {
      if (!mounted) return;
      showDesktopToast(
        context,
        l10n.musicSaveFailed(errorReason(error, l10n)),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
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

  void _toggle() {
    if (_open) {
      _close();
    } else {
      _show();
    }
  }

  void _show() {
    if (_open || _entry != null) return;
    final box = context.findRenderObject() as RenderBox?;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final overlayBox = overlay?.context.findRenderObject() as RenderBox?;
    if (box == null || overlay == null || overlayBox == null) return;

    const menuWidth = 228.0;
    final origin = box.localToGlobal(Offset.zero, ancestor: overlayBox);
    final below = overlayBox.size.height - origin.dy - box.size.height - 12;
    final above = origin.dy - 12;
    // 底部播放条默认向上展开；若上方空间不足再回落向下。
    _openUpward = above >= 200 || above >= below;
    final preferredLeft = origin.dx + box.size.width - menuWidth;
    final clampedLeft = preferredLeft.clamp(
      12.0,
      overlayBox.size.width - menuWidth - 12.0,
    );
    _dx = clampedLeft - origin.dx;

    setState(() => _open = true);
    _syncEscHandler(true);
    final entry = OverlayEntry(builder: _buildOverlay);
    _entry = entry;
    overlay.insert(entry);

    final dur = MotionToken.reduced(context, MotionToken.fast);
    _anim.duration = dur;
    if (dur == Duration.zero) {
      _anim.value = 1;
    } else {
      _anim.forward(from: 0);
    }
  }

  void _close() {
    if (!_open) return;
    setState(() => _open = false);
    _entry?.markNeedsBuild();
    final dur = MotionToken.reduced(context, MotionToken.fast);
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
    // 必须消费 State.context（而非 rootOverlay 的 overlayContext），确保浅色模式下
    // 在纯黑沉浸播放页（DesktopNowPlayingPage）打开时沿用暗舞台主题而非弹出白底菜单。
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final current =
        ref.read(musicLocalPreferencesControllerProvider).asData?.value ??
        'exhigh';
    final levels = _resolveLevels(current);

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _close,
          ),
        ),
        CompositedTransformFollower(
          link: _link,
          showWhenUnlinked: false,
          targetAnchor: _openUpward ? Alignment.topLeft : Alignment.bottomLeft,
          followerAnchor:
              _openUpward ? Alignment.bottomLeft : Alignment.topLeft,
          offset: Offset(_dx, _openUpward ? -10 : 10),
          child: Material(
            type: MaterialType.transparency,
            child: IgnorePointer(
              ignoring: !_open,
              child: AnimatedBuilder(
                animation: _anim,
                builder: (context, child) {
                  final t = DesktopMotion.ease
                      .transform(_anim.value)
                      .clamp(0.0, 1.0);
                  return Opacity(
                    opacity: t,
                    alwaysIncludeSemantics: true,
                    child: Transform.translate(
                      offset: Offset(0, (1 - t) * (_openUpward ? 6 : -6)),
                      child: Transform.scale(
                        scale: 0.96 + 0.04 * t,
                        alignment:
                            _openUpward
                                ? Alignment.bottomRight
                                : Alignment.topRight,
                        child: child,
                      ),
                    ),
                  );
                },
                child: Container(
                  width: 228,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: skin.panelSolid,
                    borderRadius: BorderRadius.circular(
                      DesktopMetrics.radiusContextMenu,
                    ),
                    border: Border.all(color: skin.line2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: skin.isDark ? 0.48 : 0.16,
                        ),
                        blurRadius: skin.isDark ? 42 : 28,
                        spreadRadius: skin.isDark ? -12 : -8,
                        offset: Offset(0, skin.isDark ? 18 : 12),
                      ),
                    ],
                  ),
                  child: DesktopSurfaceContext(
                    onCardSurface: true,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                          child: Text(
                            l10n.musicQualityTitle.toUpperCase(),
                            style: DesktopType.eyebrow(skin.text3),
                          ),
                        ),
                        for (final level in levels)
                          _QualityMenuOption(
                            label: musicQualityLabel(l10n, level),
                            tag: desktopMusicQualityShortTag(level),
                            selected: level == current,
                            onTap:
                                () => unawaited(_selectQuality(level, current)),
                          ),
                      ],
                    ),
                  ),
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
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final current =
        ref.watch(musicLocalPreferencesControllerProvider).asData?.value ??
        'exhigh';
    final shortTag = desktopMusicQualityShortTag(current);
    final fullLabel = musicQualityLabel(l10n, current);
    final isHiRes =
        current == 'hires' ||
        current == 'lossless' ||
        current == 'jymaster' ||
        current == 'jyeffect' ||
        current == 'sky' ||
        current == 'dolby';

    final idleFg =
        widget.onStage
            ? Colors.white.withValues(alpha: 0.86)
            : widget.frameless
            ? (isHiRes ? skin.text2 : skin.text3)
            : (widget.foregroundColor ?? skin.text2);
    final activeFg = widget.onStage ? Colors.white : skin.accent;
    final idleBorder =
        widget.frameless
            ? Colors.transparent
            : widget.onStage
            ? Colors.white.withValues(alpha: 0.22)
            : (widget.foregroundColor ?? skin.text2).withValues(alpha: 0.28);
    final activeBorder =
        widget.frameless
            ? Colors.transparent
            : widget.onStage
            ? Colors.white.withValues(alpha: 0.55)
            : skin.accentWash(0.45);
    final hoverFill =
        widget.onStage ? Colors.white.withValues(alpha: 0.12) : skin.raise2;

    return CompositedTransformTarget(
      link: _link,
      child: Tooltip(
        message: '${l10n.musicQualityTitle}: $fullLabel',
        child: Semantics(
          button: true,
          expanded: _open,
          label: '${l10n.musicQualityTitle}: $fullLabel',
          child: DesktopFocusOutline(
            radius: DesktopMetrics.radiusSmall,
            onActivate: _toggle,
            child: DesktopPressScale(
              enabled: true,
              scale: 0.93,
              child: DesktopHover(
                builder:
                    (context, hovered) => GestureDetector(
                      key: const ValueKey('desktop-music-quality-badge'),
                      onTap: _toggle,
                      behavior: HitTestBehavior.opaque,
                      child: AnimatedContainer(
                        duration: DesktopMotion.of(context, DesktopMotion.fast),
                        curve: DesktopMotion.ease,
                        height: (widget.onStage || widget.frameless) ? 28 : 24,
                        constraints:
                            widget.frameless
                                ? const BoxConstraints(minWidth: 38)
                                : null,
                        padding: EdgeInsets.symmetric(
                          horizontal: widget.frameless ? 8 : 7,
                        ),
                        decoration: BoxDecoration(
                          color:
                              _open
                                  ? (widget.onStage
                                      ? Colors.white.withValues(alpha: 0.18)
                                      : skin.accentWash(0.16))
                                  : hovered
                                  ? hoverFill
                                  : hoverFill.withValues(alpha: 0),
                          borderRadius: BorderRadius.circular(
                            widget.onStage
                                ? DesktopMetrics.radiusPill
                                : widget.frameless
                                ? DesktopMetrics.radiusSmall
                                : DesktopMetrics.radiusToggle,
                          ),
                          border: Border.all(
                            color:
                                widget.frameless
                                    ? Colors.transparent
                                    : _open || isHiRes
                                    ? activeBorder
                                    : hovered
                                    ? idleFg.withValues(alpha: 0.45)
                                    : idleBorder,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              shortTag,
                              style: DesktopType.kbd(
                                _open
                                    ? activeFg
                                    : !widget.frameless && isHiRes
                                    ? activeFg
                                    : hovered
                                    ? (widget.onStage
                                        ? Colors.white
                                        : skin.text)
                                    : idleFg,
                              ).copyWith(
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.5,
                                height: 1.0,
                              ),
                            ),
                          ],
                        ),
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

class _QualityMenuOption extends StatelessWidget {
  const _QualityMenuOption({
    required this.label,
    required this.tag,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String tag;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return DesktopHover(
      builder:
          (context, hovered) => GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              curve: DesktopMotion.ease,
              constraints: const BoxConstraints(minHeight: 34),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color:
                    hovered
                        ? (selected ? skin.accentWash(0.16) : skin.raise2)
                        : selected
                        ? skin.accentWash(0.10)
                        : skin.raise2.withValues(alpha: 0),
                borderRadius: BorderRadius.circular(DesktopMetrics.radiusSmall),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.dense(
                        selected ? skin.accent : skin.text,
                      ).copyWith(
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    tag,
                    style: DesktopType.kbd(selected ? skin.accent : skin.text3),
                  ),
                  if (selected) ...[
                    const SizedBox(width: 6),
                    Icon(DesktopIcons.check, size: 14, color: skin.accent),
                  ],
                ],
              ),
            ),
          ),
    );
  }
}
