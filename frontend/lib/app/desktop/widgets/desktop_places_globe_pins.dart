part of 'desktop_places_globe.dart';

class _ProjectedPinItem {
  const _ProjectedPinItem({
    required this.place,
    required this.q,
    required this.x,
    required this.y,
  });

  final DesktopGlobePlace place;
  final _Projected q;
  final double x;
  final double y;
}

class _PinCluster {
  _PinCluster({
    required this.items,
    required this.x,
    required this.y,
    required this.z,
    required this.selected,
  });

  final List<_ProjectedPinItem> items;
  double x;
  double y;
  final double z;
  final bool selected;
}

class _GlobePin extends StatelessWidget {
  const _GlobePin({
    required this.place,
    required this.position,
    required this.pinOpacity,
    required this.selected,
    required this.hovered,
    required this.routeOrder,
    required this.ping,
    required this.accent,
    required this.popColor,
    required this.line2Color,
    required this.textColor,
    required this.text3Color,
    required this.chipOnBg,
    required this.chipOnFg,
    required this.shadow,
    required this.countLabel,
    required this.onHoverChanged,
    required this.onTap,
    super.key,
  });

  final DesktopGlobePlace place;
  final Offset position;
  final double pinOpacity;
  final bool selected;
  final bool hovered;
  final int? routeOrder;
  final Animation<double> ping;
  final Color accent;
  final Color popColor;
  final Color line2Color;
  final Color textColor;
  final Color text3Color;
  final Color chipOnBg;
  final Color chipOnFg;
  final List<BoxShadow> shadow;
  final String countLabel;
  final ValueChanged<bool> onHoverChanged;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final showCard = selected || hovered;
    final shortName = place.name.split(RegExp(r'[,，]')).first.trim();
    final displayName = shortName.isEmpty ? place.name : shortName;

    return Positioned(
      left: position.dx - 9,
      top: position.dy - 9,
      width: 18,
      height: 18,
      child: Opacity(
        opacity: pinOpacity,
        alwaysIncludeSemantics: true,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            // `.pin b`: ping 2.4s ease-out infinite —— 独立 RepaintBoundary 避免重绘整颗地球。
            if (selected)
              Positioned(
                left: -6,
                top: -6,
                right: -6,
                bottom: -6,
                child: IgnorePointer(
                  child: RepaintBoundary(
                    key: const ValueKey('places-globe-ping'),
                    child: AnimatedBuilder(
                      animation: ping,
                      builder: (context, _) {
                        final t = Curves.easeOut.transform(ping.value);
                        return Opacity(
                          opacity: (0.9 * (1.0 - t)).clamp(0.0, 1.0),
                          alwaysIncludeSemantics: true,
                          child: Transform.scale(
                            scale: 0.5 + 1.7 * t,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: accent, width: 1.5),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            // `.pin-ord`: 路线模式下的站点序号徽章（polish.css:792, 820）
            if (routeOrder != null)
              Positioned(
                top: -20,
                child: IgnorePointer(
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 16),
                    height: 16,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: chipOnBg,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '$routeOrder',
                      style: DesktopType.caption(chipOnFg).copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1,
                      ),
                    ),
                  ),
                ),
              ),
            // `.pin-tag`: 选中地点下方地名小胶囊，悬停时隐去让位给 .pin-card（polish.css:729-730）
            if (selected)
              Positioned(
                top: 24,
                child: IgnorePointer(
                  child: AnimatedOpacity(
                    duration: DesktopMotion.of(context, DesktopMotion.fast),
                    opacity: hovered ? 0.0 : 1.0,
                    alwaysIncludeSemantics: true,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: popColor.withValues(alpha: 0.84),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: line2Color),
                      ),
                      child: Text(
                        displayName,
                        maxLines: 1,
                        style: DesktopType.caption(textColor).copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            // `.pin-card`: 悬停或选中时浮现毛玻璃缩略图卡片
            Positioned(
              bottom: 26,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  duration: DesktopMotion.of(context, DesktopMotion.soft),
                  curve: DesktopMotion.ease,
                  opacity: showCard ? 1.0 : 0.0,
                  alwaysIncludeSemantics: true,
                  child: AnimatedSlide(
                    duration: DesktopMotion.of(context, DesktopMotion.soft),
                    curve: DesktopMotion.spring,
                    offset: showCard ? Offset.zero : const Offset(0, 0.18),
                    child: AnimatedScale(
                      duration: DesktopMotion.of(context, DesktopMotion.soft),
                      curve: DesktopMotion.spring,
                      scale: showCard ? 1.0 : 0.9,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
                        decoration: BoxDecoration(
                          color: popColor,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: line2Color),
                          boxShadow: shadow,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 40,
                              height: 40,
                              child: DesktopImage(
                                url: place.coverPhoto?.coverUrl,
                                cacheWidth: 160,
                                fallbackIcon: DesktopIcons.pin,
                                borderRadius: BorderRadius.circular(9),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: DesktopType.rowTitle(
                                    textColor,
                                  ).copyWith(fontSize: DesktopType.sizeBody),
                                ),
                                Text(
                                  countLabel,
                                  maxLines: 1,
                                  style: DesktopType.caption(text3Color),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // `.pin i`: 中心圆点 + 悬停/选中 1.6x 弹簧放大
            MouseRegion(
              cursor: SystemMouseCursors.click,
              onEnter: (_) => onHoverChanged(true),
              onExit: (_) => onHoverChanged(false),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: Center(
                  child: AnimatedScale(
                    duration: DesktopMotion.of(context, DesktopMotion.soft),
                    curve: DesktopMotion.spring,
                    scale: showCard ? 1.6 : 1.0,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: accent,
                        boxShadow: [
                          BoxShadow(
                            color: accent.withValues(alpha: 0.30),
                            blurRadius: 0,
                            spreadRadius: 3,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 邻近地标聚合点（`Globe.tsx:303-306` & `polish.css:778-780`）：
/// 屏幕距离 `< 28px` 的非选中地标自动合并，悬停预览地点名，点击转向并放大 2×。
class _GlobeClusterPin extends StatefulWidget {
  const _GlobeClusterPin({
    required this.cluster,
    required this.accent,
    required this.accentInk,
    required this.popColor,
    required this.line2Color,
    required this.textColor,
    required this.text3Color,
    required this.shadow,
    required this.zoomInHint,
    required this.onTap,
    super.key,
  });

  final _PinCluster cluster;
  final Color accent;
  final Color accentInk;
  final Color popColor;
  final Color line2Color;
  final Color textColor;
  final Color text3Color;
  final List<BoxShadow> shadow;
  final String zoomInHint;
  final VoidCallback onTap;

  @override
  State<_GlobeClusterPin> createState() => _GlobeClusterPinState();
}

class _GlobeClusterPinState extends State<_GlobeClusterPin> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.cluster;
    final names = c.items
        .map((item) => item.place.name.split(RegExp(r'[,，]')).first.trim())
        .where((s) => s.isNotEmpty)
        .join(' · ');

    return Positioned(
      left: c.x - 13,
      top: c.y - 13,
      width: 26,
      height: 26,
      child: Opacity(
        opacity: (c.z * 3.0).clamp(0.0, 1.0),
        alwaysIncludeSemantics: true,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Positioned(
              bottom: 32,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  duration: DesktopMotion.of(context, DesktopMotion.soft),
                  opacity: _hovered ? 1.0 : 0.0,
                  alwaysIncludeSemantics: true,
                  child: AnimatedSlide(
                    duration: DesktopMotion.of(context, DesktopMotion.soft),
                    curve: DesktopMotion.spring,
                    offset: _hovered ? Offset.zero : const Offset(0, 0.16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: widget.popColor,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: widget.line2Color),
                        boxShadow: widget.shadow,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            names,
                            maxLines: 1,
                            style: DesktopType.denseStrong(widget.textColor),
                          ),
                          Text(
                            widget.zoomInHint,
                            maxLines: 1,
                            style: DesktopType.caption(widget.text3Color),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            MouseRegion(
              cursor: SystemMouseCursors.click,
              onEnter: (_) => setState(() => _hovered = true),
              onExit: (_) => setState(() => _hovered = false),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onTap,
                child: AnimatedScale(
                  scale: _hovered ? 1.15 : 1.0,
                  duration: DesktopMotion.of(context, DesktopMotion.soft),
                  curve: DesktopMotion.spring,
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color.lerp(widget.accent, Colors.white, 0.12),
                      boxShadow: [
                        BoxShadow(
                          color: widget.accent.withValues(alpha: 0.28),
                          blurRadius: 0,
                          spreadRadius: 4,
                        ),
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.55),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                          spreadRadius: -4,
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${c.items.length}',
                      style: DesktopType.caption(widget.accentInk).copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
