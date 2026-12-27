part of 'mobile_ui.dart';

/// 玻璃面的高斯模糊与色彩提饱和层（对齐 CSS `backdrop-filter: blur(N) saturate(S)`）。
///
/// 两态都需要：样例的 `.bottom-nav`、`.mini-player` 在浅态仍是半透明白
/// 加 `backdrop-filter: blur(22px) saturate(1.6)`，暗态为 `blur(22px) saturate(1.45)`；
/// 仅做裸高斯模糊会把背景像素均值化成灰泥，提饱和才能还原通透玻璃色泽。
/// 开启低性能模式（`LowPerfScope`）时自动跳过模糊；窄屏（≤360dp）上限按 [narrowMaxSigma] 降档。
class MobileEnvBlur extends StatelessWidget {
  const MobileEnvBlur({
    required this.sigma,
    required this.child,
    this.saturation = 1.0,
    this.narrowMaxSigma = 12.0,
    super.key,
  });

  final double sigma;
  final double saturation;
  final double narrowMaxSigma;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (LowPerfScope.disablesBlur(context) || sigma <= 0) {
      return child;
    }
    final width = MediaQuery.sizeOf(context).width;
    final effectiveSigma =
        width <= 360 && sigma > narrowMaxSigma ? narrowMaxSigma : sigma;
    final blurFilter = ImageFilter.blur(
      sigmaX: effectiveSigma,
      sigmaY: effectiveSigma,
      tileMode: TileMode.clamp,
    );
    // 与浏览器 CSS `blur() saturate()` 合成顺序一致：先模糊再提饱和，
    // 饱和度为 1 时避免额外的 compose 离屏开销。
    final filter =
        (saturation - 1.0).abs() < 1e-3
            ? blurFilter
            : ImageFilter.compose(
              outer: ColorFilter.matrix(_mobileSaturationMatrix(saturation)),
              inner: blurFilter,
            );
    // BackdropFilter 无裁剪边界时会向上扩散模糊整屏内容；
    // 内置 ClipRect 将模糊严格限定在当前组件矩形内，防止任意调用点漏包裁剪。
    return ClipRect(child: BackdropFilter(filter: filter, child: child));
  }
}

List<double> _mobileSaturationMatrix(double s) {
  final inv = 1.0 - s;
  final r = 0.2126 * inv;
  final g = 0.7152 * inv;
  final b = 0.0722 * inv;
  return <double>[
    r + s,
    g,
    b,
    0,
    0,
    r,
    g + s,
    b,
    0,
    0,
    r,
    g,
    b + s,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ];
}

/// 模块全屏页的玻璃圆动作钮（样例 .icon-button：48px 圆、深绿玻璃底、
/// 白 10% 细描边）。图标可给 Material [IconData] 或样例同源矢量
/// [OmniIconsData]，二者取其一。
class MobileGlassIconButton extends StatelessWidget {
  const MobileGlassIconButton({
    required this.tooltip,
    this.icon,
    this.vector,
    this.iconSize = 20,
    this.size,
    this.backgroundColor,
    this.compact = false,
    required this.onPressed,
    super.key,
  }) : assert(icon != null || vector != null, '图标二选一');

  final String tooltip;
  final IconData? icon;
  final OmniIconsData? vector;
  final double iconSize;

  /// 可选显式外径（如平板弹窗 40dp 关闭按钮）；缺省时按 compact/标准 44/48dp。
  final double? size;

  /// 浅色玻璃底可覆写；默认沿用 env.iconButtonGlass 以保持既有极性基线。
  final Color? backgroundColor;

  /// 手机矮横屏顶栏（60dp）下收紧到 44dp，避免 48dp 按钮纵向溢出裁切。
  final bool compact;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final crystal =
        backgroundColor == null &&
        BackdropVisualScope.of(
          context,
        ).isLightGlassOverDarkWallpaper(env, solidSurface: solidSurface);
    final glyphColor = crystal ? MobileEnvPalette.dark.ink : env.ink;
    final glyph =
        vector != null
            ? OmniIcon(icon: vector!, size: iconSize, color: glyphColor)
            : Icon(icon, size: iconSize, color: glyphColor);
    final fill =
        backgroundColor ??
        (solidSurface
            ? env.surfaceRaised
            : (crystal
                ? MobileSurfaceTokens.crystalGlassFill
                : env.iconButtonGlass));
    final borderColor =
        solidSurface
            ? env.line12
            : (crystal ? MobileSurfaceTokens.crystalGlassBorder : env.line10);
    final dimension = size ?? (compact ? 44.0 : 48.0);
    final button = SizedBox.square(
      dimension: dimension,
      child: Tooltip(
        message: tooltip,
        child: IconButton(
          onPressed: onPressed,
          icon: glyph,
          padding: EdgeInsets.zero,
          style: IconButton.styleFrom(
            backgroundColor: fill,
            foregroundColor: glyphColor,
            side: BorderSide(color: borderColor),
            minimumSize: Size.square(dimension),
            shape: const CircleBorder(),
          ),
        ),
      ),
    );
    if (solidSurface || LowPerfScope.disablesBlur(context)) {
      return button;
    }
    return ClipOval(
      child: MobileEnvBlur(sigma: 12, saturation: 1.5, child: button),
    );
  }
}

/// 原型 `.recycle-actions button` / 眉标动作位的行内图标钮：38 见方、
/// 透明底、弱化前景；用于删除、新建这类挂在行内或眉标右侧的轻动作。
class MobileEnvInlineIconButton extends StatelessWidget {
  const MobileEnvInlineIconButton({
    required this.tooltip,
    required this.onTap,
    this.icon,
    this.vector,
    this.iconSize = 18,
    super.key,
  }) : assert(icon != null || vector != null);

  final String tooltip;
  final IconData? icon;
  final OmniIconsData? vector;
  final VoidCallback onTap;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: SizedBox.square(
            dimension: 48,
            child:
                vector != null
                    ? Center(
                      child: OmniIcon(
                        icon: vector!,
                        size: iconSize,
                        color: context.env.inkMuted,
                      ),
                    )
                    : Icon(icon!, size: iconSize, color: context.env.inkMuted),
          ),
        ),
      ),
    );
  }
}

/// 移动端悬浮顶栏滚动过渡壳（对齐原型 `polish.css:86,169,174`）：
/// 静止态完全透明且不挂 BackdropFilter；优先跟随 [scrollProgress]（`0..1`）做
/// 逐帧跟手插值，未传 [scrollProgress] 时回退为 [scrolled] 的 300ms `easeOutCubic` 过渡。
/// 背景层作为 `Stack` 底层兄弟节点独立挂载，避免 `progress` 跨越 `0` 时重挂 [child]
/// 导致按钮与标题子树重建闪跳。
class MobileScrolledBarChrome extends StatelessWidget {
  const MobileScrolledBarChrome({
    this.scrolled = false,
    this.scrollProgress,
    required this.child,
    this.solidOverride = false,
    super.key,
  });

  final bool scrolled;

  /// 连续滚动进度（`0.0..1.0`）；传入时直接按滚动像素实时插值，零延迟跟手。
  final double? scrollProgress;
  final Widget child;
  final bool solidOverride;

  /// 将滚动像素偏移映射为 `0.0..1.0` 的线性进度，供各详情页/模块顶栏复用。
  static double ramp(double offset, {double start = 0, double end = 64}) {
    if (end <= start) {
      return offset > start ? 1.0 : 0.0;
    }
    return ((offset - start) / (end - start)).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final direct = scrollProgress;
    if (direct != null) {
      return _buildChrome(context, direct.clamp(0.0, 1.0), child);
    }
    final duration = MotionToken.reduced(context, MotionToken.normal);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: scrolled ? 1.0 : 0.0),
      duration: duration,
      curve: Curves.easeOutCubic,
      child: child,
      builder:
          (context, progress, barChild) =>
              _buildChrome(context, progress, barChild!),
    );
  }

  Widget _buildChrome(BuildContext context, double progress, Widget barChild) {
    final env = context.env;
    final isLight = env.brightness == Brightness.light;
    final solidSurface = solidOverride || LowPerfScope.isSolidSurface(context);
    final disableBlur = solidSurface || LowPerfScope.disablesBlur(context);
    final targetBg =
        solidSurface
            ? (isLight
                ? MobileSurfaceTokens.solidBarLight
                : MobileSurfaceTokens.solidBarDark)
            : (isLight
                ? MobileSurfaceTokens.gHeaderLight
                : MobileSurfaceTokens.gHeaderDark);
    final targetBorder = solidSurface ? env.line12 : env.line09;
    final bgT = Curves.easeOutCubic.transform(progress);
    final borderT = Curves.easeOut.transform(
      ((progress - 0.20) / 0.80).clamp(0.0, 1.0),
    );

    Widget backdrop;
    if (progress <= 0.001) {
      backdrop = const SizedBox.shrink();
    } else {
      final surface = DecoratedBox(
        decoration: BoxDecoration(
          color: targetBg,
          border: Border(
            bottom: BorderSide(
              color: Color.lerp(Colors.transparent, targetBorder, borderT)!,
              width: 1,
            ),
          ),
        ),
        child: const SizedBox.expand(),
      );
      // 固定模糊参数配合透明度淡入，避免滚动前 40px 逐像素重分配 ImageFilter 模糊着色器。
      backdrop =
          disableBlur
              ? Opacity(
                opacity: bgT,
                alwaysIncludeSemantics: true,
                child: surface,
              )
              : RepaintBoundary(
                child: Opacity(
                  opacity: bgT,
                  alwaysIncludeSemantics: true,
                  child: MobileEnvBlur(
                    sigma: 24.0,
                    saturation: 1.4,
                    child: surface,
                  ),
                ),
              );
    }

    return Stack(
      children: [
        Positioned.fill(child: IgnorePointer(child: backdrop)),
        barChild,
      ],
    );
  }
}

/// 模块全屏页玻璃横幅（样例 module-overlay > header）：返回圆钮 +
/// 居中标题/副题 + 右侧动作钮位；hosted 模块页（音乐/照片/影视/通知）
/// 由根级路由承载时统一使用。
class MobileModuleHeader extends StatelessWidget {
  const MobileModuleHeader({
    required this.title,
    required this.subtitle,
    required this.onBack,
    this.backTooltip,
    this.actions = const <Widget>[],
    this.scrolled = false,
    this.scrollProgress,
    this.horizontalPadding,
    super.key,
  });

  final String title;
  final String subtitle;
  final VoidCallback onBack;
  final String? backTooltip;
  final List<Widget> actions;
  final bool scrolled;
  final double? scrollProgress;
  final double? horizontalPadding;

  /// 按当前窗口形态返回模块顶栏不含状态栏安全区的内容高度（横屏矮屏 60 / 常规 84）。
  static double preferredHeight(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final shortLandscape =
        size.height <= ResponsiveBreakpoints.shortLandscapeMaxHeight &&
        size.width > size.height;
    return shortLandscape ? 60.0 : 84.0;
  }

  /// 模块顶栏包含状态栏补偿后的总高度（对齐原型 `calc(84px + var(--st-x))` / 矮横屏 `60px` / 平板 14D 顶栏）。
  static double totalHeight(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final shortLandscape =
        size.height <= ResponsiveBreakpoints.shortLandscapeMaxHeight &&
        size.width > size.height;
    if (shortLandscape) {
      return 60.0;
    }
    final topPad = MediaQuery.paddingOf(context).top;
    if (ResponsiveBreakpoints.isTabletViewport(size)) {
      final effectiveTop = math.max(22.0, topPad);
      return effectiveTop + 68.0;
    }
    final stX = math.max(0.0, topPad - 20.0);
    return 84.0 + stX;
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final shortLandscape =
        size.height <= ResponsiveBreakpoints.shortLandscapeMaxHeight &&
        size.width > size.height;
    if (ResponsiveBreakpoints.isTabletViewport(size) && !shortLandscape) {
      return _buildTabletEditorialHeader(context);
    }
    return MobileScrolledBarChrome(
      scrolled: scrolled,
      scrollProgress: scrollProgress,
      child: _buildHeaderContent(context),
    );
  }

  /// 平板子页统一编辑感顶栏（严格对齐原型 `tablet-v2.css:3646-3714` Section 14D）：
  /// `max-width: 1120px` 居中，40px 圆形返回钮 + 左对齐 28px Serif 标题与副标 + 1px 底部分隔线。
  Widget _buildTabletEditorialHeader(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final topPad = MediaQuery.paddingOf(context).top;
    final effectiveTop = math.max(22.0, topPad);
    final tokens = TabletV2Tokens.of(context);
    final hPad = (size.width * 0.04).clamp(28.0, 52.0);
    final barHeight = totalHeight(context);
    final disableBlur = tokens.isSolid || LowPerfScope.disablesBlur(context);
    final backLabel =
        backTooltip ?? MaterialLocalizations.of(context).backButtonTooltip;
    // 浅色玻璃下 panelColor 为 null（填充在 panelGradient），统一用 DecoratedBox 渲染圆钮。
    final backCircle = Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: tokens.panelColor,
        gradient: tokens.panelGradient,
        shape: BoxShape.circle,
        border: Border.all(color: tokens.line2),
      ),
      alignment: Alignment.center,
      child: OmniIcon(
        icon: OmniIcons.chevronLeft,
        size: 20,
        color: tokens.panelInk,
      ),
    );
    final Widget backButton = Tooltip(
      message: backLabel,
      child: MobilePressable(
        semanticLabel: backLabel,
        pressedScale: 0.92,
        onTap: onBack,
        child: ClipOval(
          child:
              disableBlur
                  ? backCircle
                  : MobileEnvBlur(
                    sigma: tokens.blurSigma,
                    saturation: tokens.blurSaturation,
                    child: backCircle,
                  ),
        ),
      ),
    );

    // 对齐原型 tablet-v2.css:3647-3669 Section 14D：平板子页页头落于纯净 --tb-page，
    // 仅保留 1120px 居中 1px 底部分隔线，不再叠加全宽双层 MobileScrolledBarChrome 边线。
    return ColoredBox(
      color: tokens.pageBg,
      child: SizedBox(
        height: barHeight,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Container(
              padding: EdgeInsets.fromLTRB(hPad, effectiveTop, hPad, 16),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: tokens.line)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  backButton,
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: AppTypography.serifFamily,
                            fontFamilyFallback:
                                AppTypography.serifFamilyFallback,
                            fontSize: AppTypography.headlineMedium,
                            fontWeight: FontWeight.w400,
                            height: 1.05,
                            color: tokens.panelInk,
                          ),
                        ),
                        if (subtitle.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppTypography.pageScrollHeadSubtitle,
                              color: tokens.panelMuted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (actions.isNotEmpty) ...[
                    const SizedBox(width: 12),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < actions.length; i++) ...[
                          if (i > 0) const SizedBox(width: 8),
                          actions[i],
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderContent(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final topPad = MediaQuery.paddingOf(context).top;
    final shortLandscape =
        size.height <= ResponsiveBreakpoints.shortLandscapeMaxHeight &&
        size.width > size.height;
    final barHeight = totalHeight(context);
    // 原型 `polish.css:262,275`：安全区替代 18px 上内边距而非叠加；矮横屏 60dp 下收紧上下边距防溢出。
    final effectiveTop =
        shortLandscape ? math.max(6.0, topPad) : math.max(18.0, topPad);
    // 平板全屏模块页顶栏默认对齐原型 tablet.css:6-8 (`clamp(24px, 3.6vw, 56px)`)，
    // 不再按 650px 窄栏把返回/动作按钮挤向画面中央；窄栏页可显式传入 horizontalPadding。
    final hPad =
        horizontalPadding ??
        (ResponsiveBreakpoints.isTabletViewport(size)
            ? (size.width * 0.036).clamp(24.0, 56.0)
            : 14.0);
    final barPadding = EdgeInsets.fromLTRB(
      hPad,
      effectiveTop,
      hPad,
      shortLandscape ? 6 : 6,
    );
    // 严格三列居中：左右两侧均按动作槽宽度保留对称内边距，避免 2 个动作钮把标题挤偏。
    final rightSlotWidth =
        actions.isEmpty ? 56.0 : (actions.length * 56.0).clamp(56.0, 124.0);
    final sideReserve = rightSlotWidth;
    return SizedBox(
      height: barHeight,
      child: Padding(
        padding: barPadding,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: MobileGlassIconButton(
                tooltip:
                    backTooltip ??
                    MaterialLocalizations.of(context).backButtonTooltip,
                vector: OmniIcons.chevronLeft,
                compact: shortLandscape,
                onPressed: onBack,
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: sideReserve),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: AppTypography.bodyMedium,
                      fontWeight: FontWeight.w700,
                      color: context.env.ink,
                    ),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: AppTypography.labelSmall,
                        color: context.env.inkMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (actions.isNotEmpty)
              Align(
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < actions.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      actions[i],
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 模块全屏覆盖层统一脚手架（对齐原型 `.module-overlay` + `topbar.ts`）：
/// - `<header>` 绝对定位悬浮于顶部，静止态全透明，内容下滑 `> 4px` 后自动切换为
///   玻璃模糊态（`blur(24px) saturate(1.4)`）或实底纯色态（`--solid-bar`）；
/// - `<main>` 满高通屏渲染，通过 `bodyBuilder(context, topInset)` 获得顶部安全区 +
///   顶栏高度 + 8px 留白，使分段条与列表内容自然从顶栏下方穿过并被实时模糊；
/// - 同时追踪 `depth == 0` 与内层滚动偏移，兼容单层 `ListView` 与 `NestedScrollView`。
class MobileOverlayScaffold extends StatefulWidget {
  const MobileOverlayScaffold({
    required this.title,
    required this.subtitle,
    required this.onBack,
    required this.bodyBuilder,
    this.backTooltip,
    this.actions = const <Widget>[],
    this.scrollResetKey,
    this.bottomOverlay,
    this.headerHorizontalPadding,
    super.key,
  });

  final String title;
  final String subtitle;
  final VoidCallback onBack;
  final String? backTooltip;
  final List<Widget> actions;
  final Object? scrollResetKey;
  final Widget Function(BuildContext context, double topInset) bodyBuilder;
  final Widget? bottomOverlay;
  final double? headerHorizontalPadding;

  @override
  State<MobileOverlayScaffold> createState() => _MobileOverlayScaffoldState();
}

class _MobileOverlayScaffoldState extends State<MobileOverlayScaffold> {
  final ValueNotifier<double> _scrollProgress = ValueNotifier<double>(0.0);
  double _outerPixels = 0;
  double _innerPixels = 0;

  @override
  void didUpdateWidget(covariant MobileOverlayScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollResetKey != widget.scrollResetKey) {
      _outerPixels = 0;
      _innerPixels = 0;
      if (_scrollProgress.value != 0.0) {
        _scrollProgress.value = 0.0;
      }
    }
  }

  @override
  void dispose() {
    _scrollProgress.dispose();
    super.dispose();
  }

  bool _handleScroll(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) {
      return false;
    }
    if (notification.depth == 0) {
      _outerPixels = notification.metrics.pixels;
    } else {
      _innerPixels = notification.metrics.pixels;
    }
    final maxPixels = math.max(_outerPixels, _innerPixels);
    final next = MobileScrolledBarChrome.ramp(maxPixels, start: 0, end: 40);
    if ((_scrollProgress.value - next).abs() > 0.002) {
      _scrollProgress.value = next;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MobileModuleHeader.totalHeight(context) + 8;
    return Stack(
      children: [
        Positioned.fill(
          child: NotificationListener<ScrollNotification>(
            onNotification: _handleScroll,
            child: widget.bodyBuilder(context, topInset),
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: ValueListenableBuilder<double>(
            valueListenable: _scrollProgress,
            builder:
                (context, progress, _) => MobileModuleHeader(
                  title: widget.title,
                  subtitle: widget.subtitle,
                  onBack: widget.onBack,
                  backTooltip: widget.backTooltip,
                  actions: widget.actions,
                  scrolled: progress > 0.05,
                  scrollProgress: progress,
                  horizontalPadding: widget.headerHorizontalPadding,
                ),
          ),
        ),
        if (widget.bottomOverlay != null) widget.bottomOverlay!,
      ],
    );
  }
}

/// 样例形态确认面板（底部玻璃 sheet）：对齐原型 `.danger-confirm`——
/// 52 图块 + 衬线 23 标题 + 9px 说明 + 两个等宽按钮，危险动作为 #b95f5f
/// 实底白字，常规动作为酸绿实底深字。
///
/// 托管态所有二次确认统一走本入口，替代工位直角确认窗。
/// 移动端统一模态抽屉路由：在原生 `ModalBottomSheetRoute` 的遮罩层上叠加全屏
/// `BackdropFilter(blur: 8)`（低开销模式下回退纯暗遮罩），确保状态栏区域无断层、
/// 点击遮罩任意处均可关闭且保留原生下滑手势与语义。
class _MobileBlurredSheetRoute<T> extends ModalBottomSheetRoute<T> {
  _MobileBlurredSheetRoute({
    required super.builder,
    required this.blurSigma,
    super.capturedThemes,
    super.barrierLabel,
    super.barrierOnTapHint,
    super.backgroundColor,
    super.elevation,
    super.shape,
    super.clipBehavior,
    super.constraints,
    super.modalBarrierColor,
    super.isDismissible = true,
    super.enableDrag = true,
    super.showDragHandle,
    required super.isScrollControlled,
    super.scrollControlDisabledMaxHeightRatio,
    super.settings,
    super.requestFocus,
    super.transitionAnimationController,
    super.anchorPoint,
    super.useSafeArea = false,
    super.sheetAnimationStyle,
  });

  final double blurSigma;

  @override
  Widget buildModalBarrier() {
    final barrier = super.buildModalBarrier();
    if (blurSigma <= 0 || offstage) {
      return barrier;
    }
    final routeAnim = animation;
    if (routeAnim == null) {
      return BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: barrier,
      );
    }
    return AnimatedBuilder(
      animation: routeAnim,
      builder: (context, child) {
        final t = barrierCurve.transform(routeAnim.value.clamp(0.0, 1.0));
        final sigma = blurSigma * t;
        if (sigma <= 0.05) {
          return child!;
        }
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
          child: child,
        );
      },
      child: barrier,
    );
  }
}

/// 移动端抽屉/平板弹窗宽度规格（对齐原型 `tablet.css:117-128`：标准 560 / 紧凑 400 / 宽幅 760）。
enum MobileSheetSize { standard, compact, wide }

bool _isSheetSolidColor(Color? color, MobileEnvPalette env) {
  if (color == null) return false;
  return color == env.sheetSolid ||
      color == MobileEnvPalette.dark.sheetSolid ||
      color == MobileEnvPalette.darkSolid.sheetSolid ||
      color == MobileEnvPalette.light.sheetSolid ||
      color == MobileEnvPalette.lightSolid.sheetSolid;
}

/// 移动端统一模态层入口：手机走模糊底部抽屉，平板按 [presentation] 区分
/// 居中玻璃弹窗（`dialog`）、右侧浮岛抽屉（`sideDrawer`）与贴底抽屉（`bottomSheet`）。
Future<T?> showMobileModalSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Color? backgroundColor,
  Color? barrierColor,
  double? elevation,
  ShapeBorder? shape,
  Clip? clipBehavior,
  BoxConstraints? constraints,
  MobileSheetSize sheetSize = MobileSheetSize.standard,
  MobileSheetPresentation presentation = MobileSheetPresentation.dialog,
  bool isScrollControlled = true,
  bool useRootNavigator = false,
  bool isDismissible = true,
  bool enableDrag = true,
  bool? showDragHandle,
  bool useSafeArea = false,
  RouteSettings? routeSettings,
  AnimationController? transitionAnimationController,
  Offset? anchorPoint,
  AnimationStyle? sheetAnimationStyle,
  bool? requestFocus,
  double? blurSigma,
}) {
  assert(debugCheckHasMediaQuery(context));
  assert(debugCheckHasMaterialLocalizations(context));

  final rootCheckMedia = MediaQuery.of(
    Navigator.of(context, rootNavigator: true).context,
  );
  final isTablet = ResponsiveBreakpoints.isTabletViewport(rootCheckMedia.size);
  final resolvedPresentation =
      !isTablet
          ? MobileSheetPresentation.bottomSheet
          : (presentation == MobileSheetPresentation.sideDrawer &&
              rootCheckMedia.size.width < 820)
          ? MobileSheetPresentation.bottomSheet
          : presentation;
  final navigator = Navigator.of(
    context,
    rootNavigator: useRootNavigator || isTablet,
  );
  final localizations = MaterialLocalizations.of(context);
  final disableScrimBlur = LowPerfScope.isLowPerf(context);
  final media = MediaQuery.of(navigator.context);
  final env = context.env;
  final defaultBlur = switch (resolvedPresentation) {
    MobileSheetPresentation.sideDrawer => 6.0,
    MobileSheetPresentation.dialog => 16.0,
    MobileSheetPresentation.bottomSheet => isTablet ? 10.0 : 8.0,
  };
  final effectiveBlur = disableScrimBlur ? 0.0 : (blurSigma ?? defaultBlur);
  final effectiveBarrierColor =
      barrierColor ??
      (resolvedPresentation == MobileSheetPresentation.sideDrawer
          ? env.modalScrim.withValues(alpha: disableScrimBlur ? 0.42 : 0.28)
          : (disableScrimBlur
              ? env.modalScrim.withValues(alpha: 0.62)
              : env.modalScrim));
  final defaultMaxWidth = switch (sheetSize) {
    MobileSheetSize.compact => 400.0,
    MobileSheetSize.standard => isTablet ? 500.0 : 560.0,
    MobileSheetSize.wide => 680.0,
  };

  final upgradeSheetSolidToGlass = _isSheetSolidColor(backgroundColor, env);
  final effectiveModalBg =
      upgradeSheetSolidToGlass ? Colors.transparent : backgroundColor;
  Widget wrapBuilderContent(BuildContext innerContext) {
    final built = Builder(builder: builder);
    return upgradeSheetSolidToGlass
        ? MobileModalGlassShell(child: built)
        : built;
  }

  if (isTablet && resolvedPresentation != MobileSheetPresentation.bottomSheet) {
    final isSideDrawer =
        resolvedPresentation == MobileSheetPresentation.sideDrawer;
    final defaultDrawerWidth = switch (sheetSize) {
      MobileSheetSize.compact => 348.0,
      MobileSheetSize.standard => 396.0,
      MobileSheetSize.wide => 448.0,
    };
    final capturedThemes = InheritedTheme.capture(
      from: context,
      to: navigator.context,
    );
    final duration = MotionToken.reduced(context, MotionToken.sheetEnter);
    return navigator.push<T>(
      RawDialogRoute<T>(
        settings: routeSettings,
        barrierDismissible: isDismissible,
        barrierLabel: localizations.scrimLabel,
        // 遮罩着色与全屏 BackdropFilter 统一放在 transitionBuilder 的 Positioned.fill 内，
        // 避免 Impeller/Skia 将模糊裁切到弹窗卡片自身绘制边界。
        barrierColor: Colors.transparent,
        transitionDuration: duration,
        pageBuilder: (dialogContext, _, _) {
          final dialogMedia = MediaQuery.of(dialogContext);
          final kbBottom = dialogMedia.viewInsets.bottom;
          final topSafe = math.max(dialogMedia.padding.top, 12.0);
          final bottomSafe = math.max(dialogMedia.padding.bottom, 12.0);
          final Widget body;
          if (isSideDrawer) {
            final maxDrawerWidth = math.min(
              constraints?.maxWidth.isFinite == true
                  ? constraints!.maxWidth
                  : defaultDrawerWidth,
              math.max(320.0, dialogMedia.size.width * 0.46),
            );
            final maxDrawerHeight = math.max(
              280.0,
              dialogMedia.size.height - topSafe - bottomSafe - 12.0 - kbBottom,
            );
            body = Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  topSafe + 6,
                  14,
                  bottomSafe + 6 + kbBottom,
                ),
                child: GestureDetector(
                  onHorizontalDragEnd:
                      isDismissible
                          ? (details) {
                            if ((details.primaryVelocity ?? 0) > 280) {
                              Navigator.of(dialogContext).maybePop();
                            }
                          }
                          : null,
                  child: SizedBox(
                    width: maxDrawerWidth,
                    height: maxDrawerHeight,
                    child: MediaQuery.removeViewInsets(
                      context: dialogContext,
                      removeBottom: true,
                      child: MediaQuery.removePadding(
                        context: dialogContext,
                        removeTop: true,
                        removeBottom: true,
                        child: MobileSheetPresentationScope(
                          presentation: MobileSheetPresentation.sideDrawer,
                          child: TabletSurfaceContext(
                            onCardSurface: true,
                            child: Material(
                              color: effectiveModalBg ?? Colors.transparent,
                              elevation: elevation ?? 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
                              ),
                              clipBehavior:
                                  clipBehavior ??
                                  (effectiveModalBg == null ||
                                          effectiveModalBg == Colors.transparent
                                      ? Clip.none
                                      : Clip.antiAlias),
                              child: wrapBuilderContent(dialogContext),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          } else {
            final dialogMaxWidth =
                constraints?.maxWidth.isFinite == true
                    ? constraints!.maxWidth
                    : defaultMaxWidth;
            final maxDialogHeight = math.min(
              math.max(
                240.0,
                dialogMedia.size.height -
                    topSafe -
                    bottomSafe -
                    32.0 -
                    kbBottom,
              ),
              840.0,
            );
            body = Center(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  24,
                  topSafe + 16,
                  24,
                  bottomSafe + 16 + kbBottom,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: dialogMaxWidth,
                    maxHeight: maxDialogHeight,
                  ),
                  child: MediaQuery.removeViewInsets(
                    context: dialogContext,
                    removeBottom: true,
                    child: MediaQuery.removePadding(
                      context: dialogContext,
                      removeBottom: true,
                      child: MobileSheetPresentationScope(
                        presentation: MobileSheetPresentation.dialog,
                        child: TabletSurfaceContext(
                          onCardSurface: true,
                          child: Material(
                            color: effectiveModalBg ?? Colors.transparent,
                            elevation: elevation ?? 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                            clipBehavior:
                                clipBehavior ??
                                (effectiveModalBg == null ||
                                        effectiveModalBg == Colors.transparent
                                    ? Clip.none
                                    : Clip.antiAlias),
                            child: wrapBuilderContent(dialogContext),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }
          return capturedThemes.wrap(body);
        },
        transitionBuilder: (dialogContext, animation, _, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: MotionToken.curve,
            reverseCurve: MotionToken.curveIn,
          );
          final Widget animatedChild =
              isSideDrawer
                  ? FadeTransition(
                    opacity: curved,
                    alwaysIncludeSemantics: true,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0.18, 0),
                        end: Offset.zero,
                      ).animate(curved),
                      child: child,
                    ),
                  )
                  : FadeTransition(
                    opacity: curved,
                    alwaysIncludeSemantics: true,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.025),
                        end: Offset.zero,
                      ).animate(curved),
                      child: ScaleTransition(
                        scale: Tween<double>(
                          begin: 0.96,
                          end: 1.0,
                        ).animate(curved),
                        child: child,
                      ),
                    ),
                  );
          final Widget scrimLayer =
              effectiveBlur > 0
                  ? RepaintBoundary(
                    child: ClipRect(
                      child: BackdropFilter(
                        filter: ImageFilter.blur(
                          sigmaX: effectiveBlur,
                          sigmaY: effectiveBlur,
                          tileMode: TileMode.clamp,
                        ),
                        child: ColoredBox(color: effectiveBarrierColor),
                      ),
                    ),
                  )
                  : ColoredBox(color: effectiveBarrierColor);
          return Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap:
                      isDismissible
                          ? () => Navigator.of(dialogContext).maybePop()
                          : null,
                  child: FadeTransition(
                    opacity: curved,
                    alwaysIncludeSemantics: true,
                    child: scrimLayer,
                  ),
                ),
              ),
              animatedChild,
            ],
          );
        },
      ),
    );
  }
  final availableHeight = media.size.height - media.padding.top - 12;
  final bottomMaxWidth =
      isTablet ? math.min(defaultMaxWidth, 560.0) : defaultMaxWidth;
  final effectiveConstraints =
      constraints ??
      (availableHeight > 0
          ? BoxConstraints(maxWidth: bottomMaxWidth, maxHeight: availableHeight)
          : BoxConstraints(maxWidth: bottomMaxWidth));

  final effectiveShape =
      shape ??
      (isTablet
          ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))
          : const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ));
  return navigator.push(
    _MobileBlurredSheetRoute<T>(
      builder: (routeContext) {
        final content = MobileSheetPresentationScope(
          presentation: MobileSheetPresentation.bottomSheet,
          child: TabletSurfaceContext(
            onCardSurface: true,
            child: wrapBuilderContent(routeContext),
          ),
        );
        // 平板端保留 bottomSheet 形态时以悬浮圆角浮岛离地呈现，避免紧贴底边像断截灰块。
        if (!isTablet) return content;
        final safeBottom = math.max(
          MediaQuery.paddingOf(routeContext).bottom,
          12.0,
        );
        return Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, safeBottom + 10),
          child: content,
        );
      },
      blurSigma: effectiveBlur,
      capturedThemes: InheritedTheme.capture(
        from: context,
        to: navigator.context,
      ),
      isScrollControlled: isScrollControlled,
      barrierLabel: localizations.scrimLabel,
      barrierOnTapHint: localizations.scrimOnTapHint(
        localizations.bottomSheetLabel,
      ),
      backgroundColor: effectiveModalBg ?? Colors.transparent,
      elevation: elevation ?? 0,
      shape: effectiveShape,
      clipBehavior: clipBehavior,
      constraints: effectiveConstraints,
      isDismissible: isDismissible,
      modalBarrierColor: effectiveBarrierColor,
      enableDrag: enableDrag,
      showDragHandle: showDragHandle,
      settings: routeSettings,
      transitionAnimationController: transitionAnimationController,
      anchorPoint: anchorPoint,
      useSafeArea: useSafeArea,
      // 对齐原型 photos.css:5-6 / polish.css:25-27：手机底抽屉 280ms 入 / 250ms 出，
      // 且在开启减弱动效时彻底关闭抽屉动画。
      sheetAnimationStyle:
          sheetAnimationStyle ??
          (MotionToken.prefersReduced(context)
              ? AnimationStyle.noAnimation
              : const AnimationStyle(
                duration: MotionToken.sheetEnter,
                reverseDuration: MotionToken.sheetExit,
              )),
      requestFocus: requestFocus,
    ),
  );
}

Future<bool> showMobileConfirmSheet(
  BuildContext context, {
  required String title,
  required String message,
  String? eyebrow,
  String? confirmLabel,
  String? cancelLabel,
  bool destructive = false,
}) async {
  final l10n = MaterialLocalizations.of(context);
  final ambience = MobileSheetAmbience.capture(context);
  final env = context.env;
  final result = await showMobileModalSheet<bool>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    sheetSize: MobileSheetSize.compact,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      final isTablet = isMobileTabletModal(sheetContext);
      return MobileSheetSemantics(
        child: ambience.wrap(
          MobileModalGlassShell(
            child: SafeArea(
              top: false,
              bottom: !isTablet,
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(20, isTablet ? 20 : 10, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!isTablet)
                      Center(
                        child: Container(
                          width: 40,
                          height: 5,
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: env.line25,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (eyebrow != null && eyebrow.isNotEmpty)
                                Text(
                                  eyebrow.toUpperCase(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: AppTypography.labelFloor,
                                    letterSpacing: 1.4,
                                    fontWeight: FontWeight.w700,
                                    color: env.accentInk,
                                  ),
                                ),
                              if (eyebrow != null && eyebrow.isNotEmpty)
                                const SizedBox(height: 3),
                              Text(
                                title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: AppTypography.serifFamily,
                                  fontFamilyFallback:
                                      AppTypography.serifFamilyFallback,
                                  fontSize: AppTypography.headlineSection,
                                  height: 1.08,
                                  fontWeight: FontWeight.w400,
                                  color: env.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        MobileGlassIconButton(
                          tooltip:
                              MaterialLocalizations.of(
                                sheetContext,
                              ).closeButtonTooltip,
                          onPressed:
                              () => Navigator.of(sheetContext).pop(false),
                          vector: OmniIcons.close,
                          size: isTablet ? 38 : null,
                          iconSize: isTablet ? 17 : 18,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      message,
                      style: TextStyle(
                        fontSize: AppTypography.bodySmall,
                        height: 1.55,
                        color: env.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: _MobileConfirmButton(
                            label: cancelLabel ?? l10n.cancelButtonLabel,
                            background: env.line09,
                            foreground: env.ink,
                            onTap: () => Navigator.of(sheetContext).pop(false),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _MobileConfirmButton(
                            label: confirmLabel ?? l10n.okButtonLabel,
                            background:
                                destructive ? env.statusDanger : env.actionFill,
                            foreground:
                                destructive
                                    ? (env.brightness == Brightness.light
                                        ? MobileEnvPalette.light.onAccent
                                        : env.stageSolid)
                                    : env.actionFillInk,
                            bold: true,
                            onTap: () => Navigator.of(sheetContext).pop(true),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
  return result ?? false;
}

/// 确认面板底部按钮：48 高、r14、12px 标签（对齐原型 `.m-sheet-foot .m-btn`）。
class _MobileConfirmButton extends StatelessWidget {
  const _MobileConfirmButton({
    required this.label,
    required this.background,
    required this.foreground,
    required this.onTap,
    this.bold = false,
  });

  final String label;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return MobilePressable(
      semanticLabel: label,
      pressedScale: 0.96,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(14),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: AppTypography.bodySmall,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
            color: foreground,
          ),
        ),
      ),
    );
  }
}

/// 移动端胶囊开关（对齐原型 `settings.css .m-switch`：52×32 轨道 + 26px 白圆点 + 250ms 弹簧）。
class MobilePillSwitch extends StatelessWidget {
  const MobilePillSwitch({
    required this.value,
    required this.onChanged,
    required this.trackOn,
    required this.trackOff,
    required this.knobOn,
    required this.knobOff,
    this.knobShadow,
    this.width = 52,
    this.height = 32,
    this.thumbDiameter = 26,
    super.key,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color trackOn;
  final Color trackOff;
  final Color knobOn;
  final Color knobOff;
  final List<BoxShadow>? knobShadow;
  final double width;
  final double height;
  final double thumbDiameter;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      toggled: value,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: AppSwitchTrack(
          value: value,
          trackOn: trackOn,
          trackOff: trackOff,
          thumbOn: knobOn,
          thumbOff: knobOff,
          thumbShadow: knobShadow,
          width: width,
          height: height,
          thumbDiameter: thumbDiameter,
          duration: MotionToken.spring,
          curve: MotionToken.springCurve,
        ),
      ),
    );
  }
}

/// 环境面板用的 `.m-switch`：52×32 轨道 + 26px 纯白弹簧滑块 + 浅/暗分离投影。
class MobileEnvSwitch extends StatelessWidget {
  const MobileEnvSwitch({
    required this.value,
    required this.onChanged,
    this.width = 52,
    this.height = 32,
    this.thumbDiameter = 26,
    super.key,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final double width;
  final double height;
  final double thumbDiameter;

  @override
  Widget build(BuildContext context) {
    return MobilePillSwitch(
      value: value,
      onChanged:
          onChanged == null
              ? null
              : (next) {
                OmniHaptic.tap();
                onChanged!(next);
              },
      trackOn: context.env.switchOn,
      trackOff: context.env.switchOff,
      knobOn: context.env.switchKnobOn,
      knobOff: context.env.switchKnobOff,
      width: width,
      height: height,
      thumbDiameter: thumbDiameter,
      knobShadow: [
        BoxShadow(
          color:
              context.env.brightness == Brightness.light
                  ? const Color(0x4D121814)
                  : const Color(0x59000000),
          offset: const Offset(0, 1),
          blurRadius: 4,
        ),
      ],
    );
  }
}

/// 样例 section-title 段头：眉标（9px 语义档·字距 1.5·w700 弱化）+
/// Instrument Serif 标题 + 右侧动作钮位；模块页 hosted 内容统一使用。
class MobileEnvSectionHeader extends StatelessWidget {
  const MobileEnvSectionHeader({
    required this.title,
    this.eyebrow,
    this.action,
    super.key,
  });

  final String title;
  final String? eyebrow;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return MobileDensityBuilder(
      builder: (context, density) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (eyebrow != null && eyebrow!.isNotEmpty)
              Text(
                eyebrow!.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                // 样例 .section-title > small 眉标：9px + 字距 1.5，浅态第 4 层把它
                // 与 .notif-group 一起换成 rgba(26,29,27,.58)，暗态是主墨 43%——同一档
                // groupLabelInk。行高 1.45 只在浅层声明，暗态无人声明，两态按 1.45 走。
                style: TextStyle(
                  color: context.env.groupLabelInk,
                  fontSize: AppTypography.labelNano,
                  height: 1.45,
                  letterSpacing: 1.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppTypography.serifFamily,
                      fontFamilyFallback: AppTypography.serifFamilyFallback,
                      color: context.env.ink,
                      // 样例 .section-title 的 h2 是 21，不是卡片区头档（24）。
                      fontSize: AppTypography.headlineSection,
                      fontWeight: FontWeight.w600,
                      height: 1.15,
                    ),
                  ),
                ),
                if (action != null) ...[
                  SizedBox(width: density.listRowGap),
                  action!,
                ],
              ],
            ),
          ],
        );
      },
    );
  }
}

/// rootNavigator 模态层的宿主环境快照。
///
/// `showModalBottomSheet` 默认经根导航器呈现，面板子树不在移动壳层的
/// Theme 与 `MobileShellScope` 内：壳层暗皮肤、模块调色板重绑与托管标记
/// 全部丢失，表现为白底输入框与浅色面板。打开面板前在宿主页面上下文
/// 捕获环境，面板 builder 用 [wrap] 重放；非托管态原样返回子级。
class MobileSheetAmbience {
  MobileSheetAmbience.capture(BuildContext context)
    : _theme = Theme.of(context),
      _hosted = MobileShellScope.isHosted(context);

  final ThemeData _theme;
  final bool _hosted;

  /// 面板是否由移动壳层承载（决定圆角与实底面板色等形态）。
  bool get hosted => _hosted;

  /// 在面板子树重放宿主主题与托管标记。
  Widget wrap(Widget child) {
    if (!_hosted) {
      return child;
    }
    return Theme(
      data: _theme,
      child: MobileShellScope(hosted: true, child: child),
    );
  }
}

/// 原型 `.feature-list > button` 行：42 图标舱 + 名称/明细 + 尾部状态位
/// 与可选箭头，发丝线分隔；用于挂载账户、导入任务、共享条目等
/// 无进度条的条目列表。
///
/// 与 `.transfer-row` 的差别是不带 3px 进度条，行高 69 由内容自撑。
class MobileFeatureListRow extends StatelessWidget {
  const MobileFeatureListRow({
    required this.icon,
    required this.title,
    required this.detail,
    this.trailing,
    this.onTap,
    this.showChevron = false,
    this.neutralIcon = false,
    super.key,
  });

  final OmniIconsData icon;
  final String title;
  final String detail;

  /// 尾部状态丸等控件；无内容时不占位。
  final Widget? trailing;
  final VoidCallback? onTap;

  /// 可进入下一层的行显示 16px 弱化箭头（原型行尾 chevron）。
  final bool showChevron;

  /// 原型 `.notif-icon.neutral`：弱化前景 + 白 5% 底，用于无状态条目。
  final bool neutralIcon;

  @override
  Widget build(BuildContext context) {
    return MobileDensityBuilder(
      builder: (context, density) {
        final row = Container(
          constraints: BoxConstraints(minHeight: density.rowMinHeight),
          padding: EdgeInsets.symmetric(vertical: density.rowVerticalPadding),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: context.env.line07)),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color:
                      neutralIcon
                          ? context.env.surfaceTint
                          : context.env.accentInk.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: OmniIcon(
                  icon: icon,
                  size: 18,
                  color:
                      neutralIcon
                          ? context.env.inkMuted
                          : context.env.accentInk,
                ),
              ),
              SizedBox(width: density.rowHorizontalGap),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppTypography.bodySmall,
                        fontWeight: FontWeight.w600,
                        color: context.env.ink,
                      ),
                    ),
                    SizedBox(height: density.rowTitleDetailGap),
                    Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppTypography.labelFloor,
                        color: context.env.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...[
                SizedBox(width: density.rowHorizontalGap),
                trailing!,
              ],
              if (showChevron) ...[
                const SizedBox(width: 8),
                OmniIcon(
                  icon: OmniIcons.chevron,
                  size: 16,
                  color: context.env.ink40,
                ),
              ],
            ],
          ),
        );
        if (onTap == null) {
          return row;
        }
        return MobilePressable(semanticLabel: title, onTap: onTap, child: row);
      },
    );
  }
}
