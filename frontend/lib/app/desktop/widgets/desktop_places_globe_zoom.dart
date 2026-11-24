part of 'desktop_places_globe.dart';

/// 地球底部统一浮动毛玻璃控制胶囊（对齐样例 `Globe.tsx:312-314` & `polish.css:818-828`）：
/// 整合自动旋转、旅行路线、飞越路线与缩放控件；操作提示仅在悬停控制条时浮现于上方。
class _GlobeControlBar extends StatefulWidget {
  const _GlobeControlBar({
    required this.heroTheme,
    required this.autoRotate,
    required this.routeOn,
    required this.canShowRoute,
    required this.flying,
    required this.zoom,
    required this.canZoomOut,
    required this.canZoomIn,
    required this.onToggleAuto,
    required this.onToggleRoute,
    required this.onToggleFlight,
    required this.onZoomOut,
    required this.onResetZoom,
    required this.onZoomIn,
    required this.isZh,
  });

  final bool heroTheme;
  final bool autoRotate;
  final bool routeOn;
  final bool canShowRoute;
  final bool flying;
  final double zoom;
  final bool canZoomOut;
  final bool canZoomIn;
  final VoidCallback onToggleAuto;
  final VoidCallback onToggleRoute;
  final VoidCallback onToggleFlight;
  final VoidCallback onZoomOut;
  final VoidCallback onResetZoom;
  final VoidCallback onZoomIn;
  final bool isZh;

  @override
  State<_GlobeControlBar> createState() => _GlobeControlBarState();
}

class _GlobeControlBarState extends State<_GlobeControlBar> {
  bool _barHovered = false;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final isDark = skin.isDark;
    final fg =
        widget.heroTheme
            ? (isDark ? Colors.white : skin.text)
            : skin.text;
    final fg2 =
        widget.heroTheme
            ? (isDark ? Colors.white.withValues(alpha: 0.72) : skin.text2)
            : skin.text2;
    final glass2 =
        widget.heroTheme
            ? (isDark
                ? Colors.white.withValues(alpha: 0.16)
                : Colors.white)
            : skin.raise2;
    final line =
        widget.heroTheme
            ? (isDark ? Colors.white.withValues(alpha: 0.12) : skin.line)
            : skin.line2;

    final hintText =
        widget.isZh
            ? '拖拽旋转 · 双击或 Ctrl + 滚轮缩放 · ← → 切换地点'
            : 'Drag to rotate · Pinch, Ctrl + scroll or double-click to zoom · ← → switch';

    return MouseRegion(
      onEnter: (_) => setState(() => _barHovered = true),
      onExit: (_) => setState(() => _barHovered = false),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          // 样例 polish.css:826-827：仅悬停控制胶囊时在上方浮现提示气泡。
          Positioned(
            bottom: 42,
            child: IgnorePointer(
              child: AnimatedOpacity(
                duration: DesktopMotion.of(context, DesktopMotion.fast),
                curve: DesktopMotion.ease,
                opacity: _barHovered ? 1.0 : 0.0,
                alwaysIncludeSemantics: true,
                child: AnimatedSlide(
                  duration: DesktopMotion.of(context, DesktopMotion.fast),
                  curve: DesktopMotion.ease,
                  offset: _barHovered ? Offset.zero : const Offset(0, 0.22),
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 340),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isDark ? skin.pop : glass2,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: line),
                      boxShadow: skin.shadow,
                    ),
                    child: Text(
                      hintText,
                      textAlign: TextAlign.center,
                      style: DesktopType.caption(fg2),
                    ),
                  ),
                ),
              ),
            ),
          ),
          // 控制胶囊紧贴 60fps 旋转地球上方：改用高透实底替代 BackdropFilter，
          // 彻底消除旋转/拖拽期间每帧触发全窗离屏模糊回读造成的掉帧卡顿。
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color:
                  widget.heroTheme
                      ? (isDark
                          ? skin.pop.withValues(alpha: 0.86)
                          : Colors.white.withValues(alpha: 0.86))
                      : skin.pop.withValues(alpha: 0.90),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: line),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.14),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                  spreadRadius: -10,
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _BarPillButton(
                  icon:
                      widget.autoRotate
                          ? DesktopIcons.pause
                          : DesktopIcons.play,
                  label:
                      widget.isZh
                          ? (widget.autoRotate ? '自动旋转' : '已暂停')
                          : (widget.autoRotate ? 'Auto-rotate' : 'Paused'),
                  active: widget.autoRotate,
                  fg: fg,
                  fg2: fg2,
                  activeBg: glass2,
                  onTap: widget.onToggleAuto,
                ),
                if (widget.canShowRoute) ...[
                  const SizedBox(width: 2),
                  _BarPillButton(
                    icon: DesktopIcons.pin,
                    label: widget.isZh ? '路线' : 'Route',
                    active: widget.routeOn,
                    fg: fg,
                    fg2: fg2,
                    activeBg: glass2,
                    onTap: widget.onToggleRoute,
                  ),
                ],
                if (widget.routeOn && widget.canShowRoute) ...[
                  const SizedBox(width: 2),
                  _BarPillButton(
                    icon:
                        widget.flying
                            ? DesktopIcons.pause
                            : DesktopIcons.play,
                    label:
                        widget.isZh
                            ? (widget.flying ? '停止' : '飞越路线')
                            : (widget.flying ? 'Stop' : 'Fly route'),
                    active: widget.flying,
                    fg: fg,
                    fg2: fg2,
                    activeBg: glass2,
                    onTap: widget.onToggleFlight,
                  ),
                ],
                Container(
                  width: 1,
                  height: 16,
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  color: line,
                ),
                _ZoomIconButton(
                  icon: DesktopIcons.zoomOut,
                  enabled: widget.canZoomOut,
                  color: fg2,
                  hoverBg: glass2,
                  tooltip: widget.isZh ? '缩小' : 'Zoom out',
                  onTap: widget.onZoomOut,
                ),
                Tooltip(
                  message:
                      widget.isZh
                          ? '重置为 1.0× 并居中'
                          : 'Reset to 1.0× and center',
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: widget.onResetZoom,
                      behavior: HitTestBehavior.opaque,
                      child: SizedBox(
                        width: 36,
                        child: Text(
                          '${widget.zoom.toStringAsFixed(1)}×',
                          textAlign: TextAlign.center,
                          style: DesktopType.caption(fg2).copyWith(
                            fontFeatures: const [
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                _ZoomIconButton(
                  icon: DesktopIcons.zoomIn,
                  enabled: widget.canZoomIn,
                  color: fg2,
                  hoverBg: glass2,
                  tooltip: widget.isZh ? '放大' : 'Zoom in',
                  onTap: widget.onZoomIn,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BarPillButton extends StatefulWidget {
  const _BarPillButton({
    required this.icon,
    required this.label,
    required this.active,
    required this.fg,
    required this.fg2,
    required this.activeBg,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final Color fg;
  final Color fg2;
  final Color activeBg;
  final VoidCallback onTap;

  @override
  State<_BarPillButton> createState() => _BarPillButtonState();
}

class _BarPillButtonState extends State<_BarPillButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final highlighted = widget.active || _hovered;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: DesktopMotion.of(context, DesktopMotion.fast),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: highlighted ? widget.activeBg : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                widget.icon,
                size: 13,
                color: highlighted ? widget.fg : widget.fg2,
              ),
              const SizedBox(width: 5),
              Text(
                widget.label,
                style: DesktopType.caption(
                  highlighted ? widget.fg : widget.fg2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ZoomIconButton extends StatefulWidget {
  const _ZoomIconButton({
    required this.icon,
    required this.enabled,
    required this.color,
    required this.hoverBg,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final Color color;
  final Color hoverBg;
  final String tooltip;
  final VoidCallback onTap;

  @override
  State<_ZoomIconButton> createState() => _ZoomIconButtonState();
}

class _ZoomIconButtonState extends State<_ZoomIconButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor:
            widget.enabled
                ? SystemMouseCursors.click
                : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.enabled ? widget.onTap : null,
          behavior: HitTestBehavior.opaque,
          child: Opacity(
            opacity: widget.enabled ? 1.0 : 0.35,
            alwaysIncludeSemantics: true,
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color:
                    widget.enabled && _hovered
                        ? widget.hoverBg
                        : Colors.transparent,
              ),
              alignment: Alignment.center,
              child: Icon(widget.icon, size: 14, color: widget.color),
            ),
          ),
        ),
      ),
    );
  }
}
