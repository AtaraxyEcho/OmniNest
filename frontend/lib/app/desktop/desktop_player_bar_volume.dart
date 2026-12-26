part of 'desktop_player_bar.dart';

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
      _entry?.markNeedsBuild();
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
