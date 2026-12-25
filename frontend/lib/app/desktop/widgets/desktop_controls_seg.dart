part of 'desktop_controls.dart';

/// 样例 `.seg`：分段控件，指示块按选中项实测宽度滑动。
class DesktopSeg<T> extends StatefulWidget {
  const DesktopSeg({
    required this.options,
    required this.value,
    required this.onChanged,
    required this.labelOf,
    this.small = false,
    super.key,
  });

  final List<T> options;
  final T value;
  final ValueChanged<T> onChanged;
  final String Function(T) labelOf;
  final bool small;

  @override
  State<DesktopSeg<T>> createState() => _DesktopSegState<T>();
}

class _DesktopSegState<T> extends State<DesktopSeg<T>> {
  final Map<T, GlobalKey> _keys = <T, GlobalKey>{};
  final GlobalKey _stackKey = GlobalKey();
  Rect _indicator = Rect.zero;

  GlobalKey _keyFor(T option) => _keys.putIfAbsent(option, GlobalKey.new);

  void _measure() {
    final box =
        _keys[widget.value]?.currentContext?.findRenderObject() as RenderBox?;
    final host = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || host == null || !box.attached || !host.attached) {
      return;
    }
    final origin = box.localToGlobal(Offset.zero, ancestor: host);
    final next = Rect.fromLTWH(
      origin.dx,
      origin.dy,
      box.size.width,
      box.size.height,
    );
    if (next != _indicator) {
      setState(() => _indicator = next);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _measure();
      }
    });
  }

  @override
  void didUpdateWidget(DesktopSeg<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _measure();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final solid = LowPerfScope.isSolidSurface(context);
    final onCard = DesktopSurfaceContext.isOnCardSurface(context);
    final backdropActive =
        !onCard && DesktopShellScope.isBackdropActive(context);
    final overDarkBd =
        !solid &&
        backdropActive &&
        DesktopShellScope.isLightOnDarkBackdrop(
          context,
          isDarkTheme: skin.isDark,
        );
    final darkOnDarkBd =
        !solid &&
        backdropActive &&
        skin.isDark &&
        DesktopShellScope.resolvedBackdropInkIsLight(
          context,
          isDarkTheme: true,
        );
    final overBrightBd =
        !solid &&
        backdropActive &&
        !DesktopShellScope.resolvedBackdropInkIsLight(
          context,
          isDarkTheme: skin.isDark,
        );
    final solidOverBd = solid && backdropActive;
    final vertical = widget.small ? 4.0 : 6.0;
    final horizontal = widget.small ? 11.0 : 14.0;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color:
            overDarkBd
                ? DesktopPalette.wallpaperControlGlassBottom
                : darkOnDarkBd
                ? DesktopPalette.wallpaperControlSolidFill
                : overBrightBd
                ? DesktopPalette.brightWallpaperControlGlass
                : solidOverBd
                ? skin.panelSolid
                : skin.raise,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color:
              overDarkBd || darkOnDarkBd
                  ? DesktopPalette.wallpaperControlBorder
                  : overBrightBd
                  ? DesktopPalette.brightWallpaperControlBorder
                  : skin.line,
        ),
      ),
      child: Stack(
        key: _stackKey,
        children: [
          if (_indicator != Rect.zero)
            AnimatedPositioned(
              // 样例 `.seg i { transition: transform .45s var(--spring),
              // width .45s var(--spring) }`。
              duration: MotionToken.reduced(context, DesktopMotion.modal),
              curve: DesktopMotion.spring,
              left: _indicator.left,
              top: _indicator.top,
              width: _indicator.width,
              height: _indicator.height,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color:
                      overDarkBd
                          ? DesktopPalette.wallpaperControlSegIndicator
                          : overBrightBd
                          ? DesktopPalette.brightWallpaperSegIndicator
                          : skin.raise3,
                  borderRadius: BorderRadius.circular(
                    DesktopMetrics.radiusSmall,
                  ),
                  // 样例 `desktop.css:90`：指示块带一层 1px/6px 的投影。
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      blurRadius: 6,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
              ),
            ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final option in widget.options)
                // 样例 `ui.tsx:28-30`：分段控件是 tablist，每段是带
                // aria-selected 的 tab。
                Semantics(
                  button: true,
                  selected: option == widget.value,
                  inMutuallyExclusiveGroup: true,
                  child: DesktopFocusOutline(
                    radius: DesktopMetrics.radiusSmall,
                    onActivate: () => widget.onChanged(option),
                    child: DesktopPressScale(
                      enabled: true,
                      scale: 0.975,
                      child: DesktopHover(
                        builder: (context, hovered) {
                          final active = option == widget.value || hovered;
                          final textColor =
                              overDarkBd
                                  ? (active
                                      ? DesktopPalette.wallpaperControlInk
                                      : DesktopPalette.wallpaperControlInkMuted)
                                  : overBrightBd
                                  ? (active
                                      ? DesktopPalette.canvasDarkText
                                      : DesktopPalette.canvasDarkText2)
                                  : (active ? skin.text : skin.text2);
                          return GestureDetector(
                            key: _keyFor(option),
                            onTap: () => widget.onChanged(option),
                            behavior: HitTestBehavior.opaque,
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: horizontal,
                                vertical: vertical,
                              ),
                              child: Text(
                                widget.labelOf(option),
                                style: (widget.small
                                        ? DesktopType.navItem(textColor)
                                        : DesktopType.dense(textColor))
                                    .copyWith(
                                      fontWeight: FontWeight.w500,
                                      shadows:
                                          overDarkBd
                                              ? const [
                                                Shadow(
                                                  color:
                                                      DesktopPalette
                                                          .wallpaperTextShadowNear,
                                                  blurRadius: 8,
                                                  offset: Offset(0, 1),
                                                ),
                                              ]
                                              : null,
                                    ),
                              ),
                            ),
                          );
                        },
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
