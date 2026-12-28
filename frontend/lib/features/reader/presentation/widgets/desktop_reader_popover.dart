import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/animated_switcher_semantics.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_reading_palette.dart';

const double _kTopBarHeight = 64.0;
const double _kFloatingTopGap = 8.0;
const double _kFloatingEdgeInset = 12.0;
const double _kFloatingRadius = 16.0;

/// 桌面端悬浮检视抽屉宿主：独立驱动遮罩淡入淡出与抽屉水平阻尼滑入滑出。
///
/// 相比用全屏 `AnimatedSwitcher` 整体缩放/斜移遮罩与抽屉，本宿主保证：
/// 1. 遮罩严格锚定在顶栏（64px）以下，绝不位移或缩放，仅平滑过渡透明度；
/// 2. 抽屉卡片独立沿水平轴柔和滑入/滑出，退场瞬间释放指针命中，不阻塞正文阅读；
/// 3. 面板间切换（目录/批注/设置/搜索）时外壳常驻，宽度、遮罩浓度与内容平滑过渡；
/// 4. 表面色板实时跟随当前浅色 / 护眼 / 深色纸面主题。
class DesktopReaderPopoverHost extends StatefulWidget {
  const DesktopReaderPopoverHost({
    required this.isOpen,
    required this.width,
    required this.eyebrow,
    required this.palette,
    required this.onDismissOutside,
    required this.child,
    this.showScrim = true,
    this.alignLeft = false,
    this.includeSafeArea = false,
    this.subtitle,
    this.maxViewportWidthRatio,
    super.key,
  });

  final bool isOpen;
  final double width;
  final String eyebrow;
  final ReaderReadingPalette palette;
  final VoidCallback onDismissOutside;
  final Widget? child;
  final bool showScrim;
  final bool alignLeft;

  /// 平板全屏模式：开启后遮罩铺满整屏、浮卡避让状态栏与底部安全区（不再空出桌面 64px 顶栏位）。
  final bool includeSafeArea;

  /// 可选顶部副眉标（如平板阅读器展示当前书名）。
  final String? subtitle;

  /// 可选相对视口宽度的上限比例（平板约束为 0.44 以保左侧正文可见）。
  final double? maxViewportWidthRatio;

  @override
  State<DesktopReaderPopoverHost> createState() =>
      _DesktopReaderPopoverHostState();
}

class _DesktopReaderPopoverHostState extends State<DesktopReaderPopoverHost>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: MotionToken.resolveForPlatform(MotionToken.spaceSwitch),
    reverseDuration: MotionToken.resolveForPlatform(MotionToken.press),
    value: widget.isOpen ? 1.0 : 0.0,
  );

  late final CurvedAnimation _scrimAnimation = CurvedAnimation(
    parent: _controller,
    curve: MotionToken.curve,
    reverseCurve: MotionToken.curveIn,
  );

  late final CurvedAnimation _cardSlideCurve = CurvedAnimation(
    parent: _controller,
    curve: MotionToken.pageCurve,
    reverseCurve: MotionToken.curveIn,
  );

  late final CurvedAnimation _cardOpacity = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.0, 0.72, curve: Curves.easeOut),
    reverseCurve: const Interval(0.18, 1.0, curve: Curves.easeIn),
  );

  Widget? _cachedChild;
  double _cachedWidth = 360.0;
  String _cachedEyebrow = '';
  bool _cachedShowScrim = true;

  @override
  void initState() {
    super.initState();
    _syncCacheFromWidget();
    _controller.addStatusListener(_handleStatusChanged);
  }

  void _syncCacheFromWidget() {
    if (widget.isOpen && widget.child != null) {
      _cachedChild = widget.child;
      _cachedWidth = widget.width;
      _cachedEyebrow = widget.eyebrow;
      _cachedShowScrim = widget.showScrim;
    }
  }

  void _handleStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && !widget.isOpen && mounted) {
      setState(() {
        _cachedChild = null;
      });
    }
  }

  @override
  void didUpdateWidget(covariant DesktopReaderPopoverHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncCacheFromWidget();

    final reduced = MotionToken.prefersReduced(context);
    _controller.duration = reduced ? Duration.zero : MotionToken.spaceSwitch;
    _controller.reverseDuration = reduced ? Duration.zero : MotionToken.press;

    if (widget.isOpen != oldWidget.isOpen) {
      if (reduced) {
        _controller.value = widget.isOpen ? 1.0 : 0.0;
        if (!widget.isOpen) {
          _cachedChild = null;
        }
      } else if (widget.isOpen) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_handleStatusChanged);
    _scrimAnimation.dispose();
    _cardSlideCurve.dispose();
    _cardOpacity.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeChild = widget.isOpen ? widget.child : _cachedChild;
    if (activeChild == null ||
        (!widget.isOpen && _controller.status == AnimationStatus.dismissed)) {
      return const SizedBox.shrink();
    }

    final surfaceColors = DesktopReaderSurfaceColors.fromPalette(
      widget.palette,
    );
    final effectiveWidth = widget.isOpen ? widget.width : _cachedWidth;
    final effectiveEyebrow = widget.isOpen ? widget.eyebrow : _cachedEyebrow;
    final effectiveShowScrim =
        widget.isOpen ? widget.showScrim : _cachedShowScrim;
    final scrimTargetColor =
        effectiveShowScrim ? surfaceColors.scrimColor : Colors.transparent;
    final slideTween = Tween<Offset>(
      begin: Offset(widget.alignLeft ? -0.09 : 0.09, 0),
      end: Offset.zero,
    );

    final safePad =
        widget.includeSafeArea
            ? MediaQuery.paddingOf(context)
            : EdgeInsets.zero;
    final scrimTop = widget.includeSafeArea ? 0.0 : _kTopBarHeight;
    final cardTop =
        widget.includeSafeArea
            ? safePad.top + _kFloatingEdgeInset
            : _kTopBarHeight + _kFloatingTopGap;
    final cardBottom =
        widget.includeSafeArea
            ? safePad.bottom + _kFloatingEdgeInset
            : _kFloatingEdgeInset;
    final cardHorizontalEdge =
        widget.includeSafeArea
            ? (widget.alignLeft ? safePad.left : safePad.right) +
                _kFloatingEdgeInset
            : _kFloatingEdgeInset;

    return Stack(
      fit: StackFit.expand,
      children: [
        // 桌面遮罩锚定顶栏以下正文区，平板全屏遮罩铺满；固定不位移不缩放，仅淡入淡出。
        Positioned(
          top: scrimTop,
          left: 0,
          right: 0,
          bottom: 0,
          child: IgnorePointer(
            ignoring: !widget.isOpen,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onDismissOutside,
              child: FadeTransition(
                opacity: _scrimAnimation,
                alwaysIncludeSemantics: true,
                child: AnimatedContainer(
                  duration: MotionToken.reduced(context, MotionToken.fast),
                  curve: MotionToken.curve,
                  color: scrimTargetColor,
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: cardTop,
          bottom: cardBottom,
          left: widget.alignLeft ? cardHorizontalEdge : null,
          right: widget.alignLeft ? null : cardHorizontalEdge,
          child: IgnorePointer(
            ignoring: !widget.isOpen,
            child: FadeTransition(
              opacity: _cardOpacity,
              alwaysIncludeSemantics: true,
              child: SlideTransition(
                position: slideTween.animate(_cardSlideCurve),
                child: _FloatingInspectorCard(
                  width: effectiveWidth,
                  eyebrow: effectiveEyebrow,
                  subtitle: widget.subtitle,
                  maxViewportWidthRatio: widget.maxViewportWidthRatio,
                  removeBottomSafeArea: widget.includeSafeArea,
                  palette: widget.palette,
                  surfaceColors: surfaceColors,
                  onDismissOutside: widget.onDismissOutside,
                  child: activeChild,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 桌面端右侧悬浮检视抽屉（独立渲染态，供 PDF / 漫画等直接挂载场景复用）。
class DesktopReaderPopover extends StatelessWidget {
  const DesktopReaderPopover({
    required this.width,
    required this.eyebrow,
    required this.onDismissOutside,
    required this.child,
    this.palette = ReaderReadingPalette.dark,
    this.showScrim = true,
    this.alignLeft = false,
    super.key,
  });

  final bool alignLeft;
  final double width;
  final String eyebrow;
  final ReaderReadingPalette palette;
  final bool showScrim;
  final VoidCallback onDismissOutside;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final surfaceColors = DesktopReaderSurfaceColors.fromPalette(palette);
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          top: _kTopBarHeight,
          left: 0,
          right: 0,
          bottom: 0,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onDismissOutside,
            child: ColoredBox(
              color: showScrim ? surfaceColors.scrimColor : Colors.transparent,
            ),
          ),
        ),
        Positioned(
          top: _kTopBarHeight + _kFloatingTopGap,
          bottom: _kFloatingEdgeInset,
          left: alignLeft ? _kFloatingEdgeInset : null,
          right: alignLeft ? null : _kFloatingEdgeInset,
          child: _FloatingInspectorCard(
            width: width,
            eyebrow: eyebrow,
            palette: palette,
            surfaceColors: surfaceColors,
            onDismissOutside: onDismissOutside,
            child: child,
          ),
        ),
      ],
    );
  }
}

class _FloatingInspectorCard extends StatelessWidget {
  const _FloatingInspectorCard({
    required this.width,
    required this.eyebrow,
    required this.palette,
    required this.surfaceColors,
    required this.onDismissOutside,
    required this.child,
    this.subtitle,
    this.maxViewportWidthRatio,
    this.removeBottomSafeArea = false,
  });

  final double width;
  final String eyebrow;
  final String? subtitle;
  final double? maxViewportWidthRatio;
  final bool removeBottomSafeArea;
  final ReaderReadingPalette palette;
  final DesktopReaderSurfaceColors surfaceColors;
  final VoidCallback onDismissOutside;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final viewport = MediaQuery.sizeOf(context);
    final ratioCap =
        maxViewportWidthRatio != null
            ? viewport.width * maxViewportWidthRatio!
            : viewport.width - _kFloatingEdgeInset * 2;
    final effectiveWidth = math.min(
      math.max(width, 320.0),
      math.min(viewport.width - _kFloatingEdgeInset * 2, ratioCap),
    );
    final morphDur = MotionToken.reduced(context, MotionToken.pageSwitch);
    final fastDur = MotionToken.reduced(context, MotionToken.fast);
    final radius = BorderRadius.circular(_kFloatingRadius);
    final disablesBlur =
        LowPerfScope.disablesBlur(context) ||
        LowPerfScope.isSolidSurface(context);
    final cardBg =
        disablesBlur
            ? surfaceColors.panelSurface
            : surfaceColors.panelSurfaceTranslucent;
    final brightness =
        surfaceColors.isDark ? Brightness.dark : Brightness.light;

    final panelBody = AnimatedContainer(
      duration: fastDur,
      curve: MotionToken.curve,
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: radius,
        border: Border.all(color: surfaceColors.panelBorder),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: ReaderPanelSurfaceScope(
          darkGlass: surfaceColors.isDark,
          desktopPanel: true,
          palette: palette,
          child: Theme(
            data: Theme.of(context).copyWith(
              brightness: brightness,
              colorScheme: Theme.of(context).colorScheme.copyWith(
                brightness: brightness,
                surface: surfaceColors.panelSurface,
                onSurface: surfaceColors.onSurface,
                primary: surfaceColors.accent,
                onPrimary: surfaceColors.onAccent,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.max,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: subtitle != null && subtitle!.isNotEmpty ? 58 : 52,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 12, 0),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (subtitle != null && subtitle!.isNotEmpty)
                                Text(
                                  subtitle!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: surfaceColors.accent,
                                    fontSize: AppTypography.labelNano,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                              AnimatedSwitcher(
                                duration: fastDur,
                                layoutBuilder:
                                    (current, previous) =>
                                        excludeExitingSemanticsStack(
                                          current,
                                          previous,
                                          alignment: Alignment.centerLeft,
                                        ),
                                transitionBuilder: semanticsSafeFadeTransition,
                                child: Text(
                                  eyebrow,
                                  key: ValueKey(eyebrow),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: surfaceColors.onSurface,
                                    fontSize: AppTypography.titleMedium,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: -0.1,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        _InspectorCloseButton(
                          surfaceColors: surfaceColors,
                          touchTarget: removeBottomSafeArea,
                          onTap: onDismissOutside,
                        ),
                      ],
                    ),
                  ),
                ),
                Divider(height: 1, thickness: 1, color: surfaceColors.line),
                Expanded(
                  child: MediaQuery.removePadding(
                    context: context,
                    removeBottom: removeBottomSafeArea,
                    child: AnimatedSwitcher(
                      duration: fastDur,
                      switchInCurve: MotionToken.curve,
                      switchOutCurve: MotionToken.curveIn,
                      layoutBuilder:
                          (current, previous) => excludeExitingSemanticsStack(
                            current,
                            previous,
                            fit: StackFit.expand,
                          ),
                      transitionBuilder: semanticsSafeFadeTransition,
                      child: child,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return AnimatedContainer(
      duration: morphDur,
      curve: MotionToken.opticalGlideCurve,
      width: effectiveWidth,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: surfaceColors.shadowAmbient,
            blurRadius: 32,
            spreadRadius: -4,
            offset: const Offset(0, 14),
          ),
          BoxShadow(
            color: surfaceColors.shadowKey,
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child:
            disablesBlur
                ? panelBody
                : BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                  child: panelBody,
                ),
      ),
    );
  }
}

class _InspectorCloseButton extends StatefulWidget {
  const _InspectorCloseButton({
    required this.surfaceColors,
    required this.onTap,
    this.touchTarget = false,
  });

  final DesktopReaderSurfaceColors surfaceColors;
  final VoidCallback onTap;

  /// 平板触控模式扩大热区至 44×44，视觉徽章保持 32×32 不挤压头部排版。
  final bool touchTarget;

  @override
  State<_InspectorCloseButton> createState() => _InspectorCloseButtonState();
}

class _InspectorCloseButtonState extends State<_InspectorCloseButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final hitExtent = widget.touchTarget ? 44.0 : 30.0;
    final visualExtent = widget.touchTarget ? 32.0 : 30.0;
    return Tooltip(
      message: MaterialLocalizations.of(context).closeButtonTooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: SizedBox(
            width: hitExtent,
            height: hitExtent,
            child: Center(
              child: AnimatedContainer(
                duration: MotionToken.reduced(context, MotionToken.fast),
                curve: MotionToken.curve,
                width: visualExtent,
                height: visualExtent,
                decoration: BoxDecoration(
                  color:
                      _hovered
                          ? widget.surfaceColors.hoverFill
                          : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.close_rounded,
                  size: widget.touchTarget ? 19 : 17,
                  color:
                      _hovered
                          ? widget.surfaceColors.onSurface
                          : widget.surfaceColors.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
