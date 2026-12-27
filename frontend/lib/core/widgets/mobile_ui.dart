import 'dart:math' as math;
import 'dart:ui' show ImageFilter, TileMode;

import 'package:omninest/core/widgets/app_switch.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_sliding_segment_row.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/app/theme/mobile_density_metrics.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/mobile_sheet_chrome.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';

export 'package:omninest/core/widgets/mobile_floating_glass_chrome.dart';
export 'package:omninest/core/widgets/mobile_meta_form_kit.dart';
export 'package:omninest/core/widgets/mobile_sheet_chrome.dart';
export 'package:omninest/core/widgets/mobile_space_header_kit.dart';
export 'package:omninest/core/widgets/tablet_tab_kit.dart';

part 'mobile_env_widgets.dart';

/// 移动端页面的半透明内容表面。
class MobilePageSurface extends StatelessWidget {
  const MobilePageSurface({
    required this.child,
    this.exposeBackdrop = true,
    this.backdropOpacity,
    super.key,
  });

  final Widget child;
  final bool exposeBackdrop;
  final double? backdropOpacity;

  @override
  Widget build(BuildContext context) {
    // 托管页可以整页不带 Scaffold：那样子树里没有 Material 装 DefaultTextStyle，
    // 每个 Text 都会去继承 MaterialApp 的兜底样式（monospace / 48px /
    // 黄色双下划线），字重与字号被各自的 style 盖掉之后，只剩那条双下划线
    // 画在每一行字下面。这里补一层正常正文；子树里的 Material 仍会覆盖它。
    return DefaultTextStyle(
      style:
          Theme.of(context).textTheme.bodyMedium ??
          const TextStyle(inherit: false),
      child: _surfaceBody(context),
    );
  }

  Widget _surfaceBody(BuildContext context) {
    // 托管模块页固定环境深底（样例 module-overlay rgba(10,15,14,.94)）；
    // Solid 实底模式下切纯色 stageSolid，确保不透出背后壁纸。
    if (MobileShellScope.isHosted(context)) {
      final env = context.env;
      final solidSurface = LowPerfScope.isSolidSurface(context);
      final isLight = env.brightness == Brightness.light;
      // 平板 v2 内嵌空间（Movies/Music/Photos/Reader/Files）直接透出 AppBackdropHost 的
      // "内页关窗" 22px/34px 环境层（Light Glass 零白雾）；Solid 模式下仅在未开启自定义壁纸时
      // 铺纯净硬件实底，开启自定义壁纸（.has-backdrop）时保持透明让壁纸透出。
      if (MobileShellScope.isTabletEmbedded(context)) {
        final bv = BackdropVisualScope.of(context);
        final hasCustomBackdrop = bv.isCustomBackdrop;
        if (solidSurface && !hasCustomBackdrop) {
          return ColoredBox(
            color:
                isLight
                    ? TabletV2Tokens.solidLightPageBg
                    : TabletV2Tokens.solidDarkPageBg,
            child: BackdropVisualScope(
              data: BackdropVisualData.inactive,
              child: child,
            ),
          );
        }
        // 平板内页在开启壁纸（含无法全屏实时模糊的视频壁纸）时叠一层轻量护眼氛围幕，
        // 既保留壁纸流动与情绪，又兜住局部纯白高光，确保全屏任何角落文字与控件清晰可读。
        if (bv.active) {
          final Gradient veil =
              !isLight
                  ? const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: <double>[0.0, 0.45, 1.0],
                    colors: <Color>[
                      TabletV2Tokens.tabletInnerVeilDarkTop,
                      TabletV2Tokens.tabletInnerVeilDarkMid,
                      TabletV2Tokens.tabletInnerVeilDarkBottom,
                    ],
                  )
                  : const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      TabletV2Tokens.tabletInnerVeilLightTop,
                      TabletV2Tokens.tabletInnerVeilLightBottom,
                    ],
                  );
          return Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(gradient: veil),
                  ),
                ),
              ),
              child,
            ],
          );
        }
        return child;
      }
      final double alpha =
          (backdropOpacity ?? (isLight ? 0.90 : 0.84))
              .clamp(0.0, 1.0)
              .toDouble();
      // 当不透明/高不透明舞台面遮盖壁纸时，子控件实际落在 env.stage（浅态为纸面）
      // 而非暗壁纸上；此处将壁纸视觉上下文重置为 inactive，避免顶栏玻璃按钮白底白字。
      final masksWallpaper = solidSurface || alpha >= 0.5;
      final content =
          masksWallpaper
              ? BackdropVisualScope(
                data: BackdropVisualData.inactive,
                child: child,
              )
              : child;
      if (solidSurface) {
        return ColoredBox(color: env.stageSolid, child: content);
      }
      final baseOverlay =
          backdropOpacity != null
              ? env.stage.withValues(alpha: alpha)
              : (isLight
                  ? MobileSurfaceTokens.gOverlayLight
                  : MobileSurfaceTokens.gOverlayDark);
      if (LowPerfScope.disablesBlur(context)) {
        return ColoredBox(color: baseOverlay, child: content);
      }
      // 模糊背板独立挂在 Stack 底层并套 RepaintBoundary，避免前景列表滚动时每帧把全屏模糊层标脏重算。
      return Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: MobileEnvBlur(
                  sigma: 28,
                  saturation: 1.4,
                  child: ColoredBox(color: baseOverlay),
                ),
              ),
            ),
          ),
          content,
        ],
      );
    }
    return ColoredBox(
      color:
          exposeBackdrop
              ? context.mobileColors.pageMask.withValues(
                alpha: (backdropOpacity ?? 0.56).clamp(0, 1),
              )
              : context.mobileColors.pageMask,
      child: child,
    );
  }
}

/// 移动端单栏内容在平板宽度上的居中限宽容器（650 / 760 两档）。
class MobileConstrainedContent extends StatelessWidget {
  const MobileConstrainedContent({
    required this.child,
    this.maxWidth,
    super.key,
  });

  final Widget child;
  final double? maxWidth;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isTablet = ResponsiveBreakpoints.isTabletViewport(size);
    final cap =
        maxWidth ??
        (isTablet || size.width >= ResponsiveBreakpoints.tabletRail
            ? ResponsiveBreakpoints.moduleMainWideMaxWidth
            : ResponsiveBreakpoints.moduleMainMaxWidth);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: cap),
        child: child,
      ),
    );
  }
}

/// 移动端模块内的一级分段导航（对齐原型 `.segmented.ink` + `kit.tsx:useInk`）。
///
/// - 外层统一圆角 16dp 玻璃/实底凹槽包裹内层横向滚动，溢出时左右圆角不裁切；
/// - 选中项变化时，外层横向滚动条自动平滑居中该选项（溢出标签左/右自然露出邻项）；
/// - Glass 态使用 `rgba(stage, 0.72)` + `blur(22)` + 滑块投影，Solid 态切纯色卡片底且去模糊去投影。
class MobileSegmentedControl<T> extends StatefulWidget {
  const MobileSegmentedControl({
    required this.values,
    required this.selected,
    required this.labelBuilder,
    required this.onSelected,
    this.shrinkToFit = false,
    this.expand = false,
    this.tabletFloatingPills,
    this.onDarkStage = false,
    super.key,
  });

  final List<T> values;
  final T selected;
  final String Function(T value) labelBuilder;
  final ValueChanged<T> onSelected;

  /// 放不下时转等分档（默认 false，按原型 `max-content + overflow-x: auto` 自动居中滚动）。
  final bool shrinkToFit;

  /// 强制等分铺满可用宽度（如 Music 4 项满宽分段或平板横屏左侧固定筛选栏）。
  final bool expand;

  /// 平板端是否渲染为五态材质分段条（默认在平板内嵌空间且非满宽时启用）。
  final bool? tabletFloatingPills;

  /// 是否处于全屏暗色沉浸舞台（如 Now Playing 播放页），用于匹配暗舞台玻璃/实底控件色板。
  final bool onDarkStage;

  @override
  State<MobileSegmentedControl<T>> createState() =>
      _MobileSegmentedControlState<T>();
}

class _MobileSegmentedControlState<T> extends State<MobileSegmentedControl<T>> {
  final ScrollController _scrollController = ScrollController();

  bool _usesTabletStyle(BuildContext context) {
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    return widget.tabletFloatingPills ??
        (isTablet &&
            MobileShellScope.isTabletEmbedded(context) &&
            !widget.expand);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollActiveIntoCenter(animate: false);
    });
  }

  @override
  void didUpdateWidget(covariant MobileSegmentedControl<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected ||
        oldWidget.values.length != widget.values.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollActiveIntoCenter(animate: true);
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollActiveIntoCenter({required bool animate}) {
    if (!mounted || !_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.maxScrollExtent <= 1.0) return;
    final selectedIndex = widget.values.indexOf(widget.selected);
    if (selectedIndex < 0) return;
    final labels = [for (final v in widget.values) widget.labelBuilder(v)];
    final tabletStyle = _usesTabletStyle(context);
    final centerX = MobileSlidingSegmentRow.segmentCenterOffset(
      context: context,
      labels: labels,
      selectedIndex: selectedIndex,
      gap: tabletStyle ? 18 : 4,
      containerPadding: tabletStyle ? 0 : 4,
      minimumSegmentWidth: tabletStyle ? 44 : 66,
      labelPadding: tabletStyle ? 4 : 14,
      labelSize: tabletStyle ? AppTypography.bodyMedium : 12,
    );
    final target = (centerX - position.viewportDimension / 2).clamp(
      0.0,
      position.maxScrollExtent,
    );
    if ((target - position.pixels).abs() < 1.0) return;
    final duration = MotionToken.reduced(context, MotionToken.pageSwitch);
    if (!animate || duration == Duration.zero) {
      _scrollController.jumpTo(target);
    } else {
      _scrollController.animateTo(
        target,
        duration: duration,
        curve: MobileLayoutTokens.motionCurve,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final isLight = env.brightness == Brightness.light;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final selectedIndex = widget.values.indexOf(widget.selected);
    final labels = [
      for (final value in widget.values) widget.labelBuilder(value),
    ];
    final containerBg =
        solidSurface
            ? env.segmentBg
            : (isLight
                ? env.sheetSolid.withValues(alpha: 0.86)
                : env.surfaceTint);
    final containerBorder =
        solidSurface ? env.line12 : (isLight ? env.line09 : Colors.transparent);
    final pillColor =
        solidSurface
            ? (isLight
                ? MobileSurfaceTokens.segSelectedLightSolid
                : MobileSurfaceTokens.segSelectedDarkSolid)
            : (isLight
                ? MobileSurfaceTokens.segSelectedLightGlass
                : MobileSurfaceTokens.segSelectedDarkGlass);
    final pillDecoration = BoxDecoration(
      color: pillColor,
      borderRadius: BorderRadius.circular(12),
      border:
          solidSurface
              ? null
              : Border.all(color: isLight ? env.line09 : env.line15),
      boxShadow:
          solidSurface
              ? null
              : [
                BoxShadow(
                  color: env.pillGlow,
                  offset: const Offset(0, 3),
                  blurRadius: 10,
                ),
              ],
    );

    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    final useFloatingPills = _usesTabletStyle(context);
    if (useFloatingPills) {
      return _buildTabletFloatingPills(context, labels: labels);
    }
    Widget buildRow(double? equalSegmentWidth) {
      return MobileSlidingSegmentRow(
        labels: labels,
        selectedIndex: selectedIndex < 0 ? 0 : selectedIndex,
        onTap: (index) => widget.onSelected(widget.values[index]),
        activeInk: env.ink,
        idleInk: env.inkMuted,
        equalSegmentWidth: equalSegmentWidth,
        minimumSegmentWidth: widget.expand ? 0 : 66,
        segmentHeight: isTablet ? 44 : 40,
        pill: pillDecoration,
      );
    }

    Widget capsule({required Widget child}) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: MobileEnvBlur(
          sigma: 22,
          saturation: 1.0,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: containerBg,
              borderRadius: BorderRadius.circular(16),
              border:
                  containerBorder == Colors.transparent
                      ? null
                      : Border.all(color: containerBorder),
            ),
            child: child,
          ),
        ),
      );
    }

    Widget scrollableCapsule(double? equalSegmentWidth) {
      // 对齐原型 `.segmented { width: max-content; max-width: 100%; }`：
      // 用 Align(centerLeft) 解除 ListView / SliverToBoxAdapter 的紧宽度约束，
      // 防止短分段被强行拉满屏宽留出右侧大片空白。
      return Align(
        alignment: Alignment.centerLeft,
        child: capsule(
          child: SingleChildScrollView(
            controller: _scrollController,
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: buildRow(equalSegmentWidth),
          ),
        ),
      );
    }

    return Semantics(
      container: true,
      child:
          widget.expand
              ? LayoutBuilder(
                builder: (context, constraints) {
                  if (!constraints.hasBoundedWidth || labels.isEmpty) {
                    return scrollableCapsule(null);
                  }
                  final chrome = 4 * 2 + 4 * (labels.length - 1);
                  return capsule(
                    child: buildRow(
                      (constraints.maxWidth - chrome) / labels.length,
                    ),
                  );
                },
              )
              : widget.shrinkToFit
              ? LayoutBuilder(
                builder: (context, constraints) {
                  if (!constraints.hasBoundedWidth) {
                    return scrollableCapsule(null);
                  }
                  final natural = MobileSlidingSegmentRow.naturalExtent(
                    context: context,
                    labels: labels,
                  );
                  if (natural <= constraints.maxWidth) {
                    return scrollableCapsule(null);
                  }
                  final chrome = 4 * 2 + 4 * (labels.length - 1);
                  return scrollableCapsule(
                    (constraints.maxWidth - chrome) / labels.length,
                  );
                },
              )
              : scrollableCapsule(null),
    );
  }

  /// 平板端无外框极简编辑式 Tab 栏（Apple TV / Infuse 杂志流）：
  /// 彻底取消厚重外槽与刺眼纯白实心砖块；激活态以清晰亮/深墨加粗字 + 底缘 2.5px 圆头主题流光滑条承载，
  /// 未激活态保持柔和次级文字，与上方衬线大标题、右侧工具胶囊及下方二级轻胶囊形成清晰主次层级。
  Widget _buildTabletFloatingPills(
    BuildContext context, {
    required List<String> labels,
  }) {
    final tokens = TabletV2Tokens.of(context);
    final selectedIndex = widget.values.indexOf(widget.selected);
    final safeIdx = selectedIndex < 0 ? 0 : selectedIndex;
    final isDarkVisual = widget.onDarkStage || tokens.usesLightCanvasInk;
    final activeInk =
        widget.onDarkStage ? TabletV2Tokens.photoWindowInk : tokens.canvasInk;
    final idleInk =
        widget.onDarkStage
            ? TabletV2Tokens.photoWindowInk.withValues(alpha: 0.62)
            : tokens.canvasMuted;
    final indicatorColor =
        widget.onDarkStage || tokens.usesLightCanvasInk
            ? tokens.btnAccent
            : tokens.progAccent;
    final hoverFill =
        isDarkVisual
            ? TabletV2Tokens.photoWindowInk.withValues(alpha: 0.08)
            : TabletV2Tokens.solidDarkPageBg.withValues(alpha: 0.06);

    final row = MobileSlidingSegmentRow(
      labels: labels,
      selectedIndex: safeIdx,
      onTap: (index) {
        if (index == safeIdx) return;
        OmniHaptic.select();
        widget.onSelected(widget.values[index]);
      },
      pill: BoxDecoration(
        color: indicatorColor,
        borderRadius: BorderRadius.circular(999),
        boxShadow:
            isDarkVisual
                ? <BoxShadow>[
                  BoxShadow(
                    color: indicatorColor.withValues(alpha: 0.42),
                    blurRadius: 8,
                    offset: const Offset(0, 1),
                  ),
                ]
                : const <BoxShadow>[],
      ),
      activeInk: activeInk,
      idleInk: idleInk,
      hoverColor: hoverFill,
      textShadows: widget.onDarkStage ? null : tokens.canvasShadows,
      splashless: true,
      underlineIndicator: true,
      underlineHeight: 2.5,
      slideDuration: MotionToken.tabletRailGlider,
      slideCurve: MotionToken.tabletRailCurve,
      gap: 18,
      containerPadding: 0,
      segmentHeight: 42,
      minimumSegmentWidth: 44,
      labelPadding: 4,
      labelSize: AppTypography.bodyMedium,
      cornerRadius: 8,
    );

    return Semantics(
      container: true,
      child: Align(
        alignment: Alignment.centerLeft,
        child: SingleChildScrollView(
          controller: _scrollController,
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: row,
        ),
      ),
    );
  }
}

/// 提供统一按压缩放、透明度降档与可选桌面悬浮微抬的移动端交互容器（对齐 `foundation.css:28` / `polish.css:28`）。
class MobilePressable extends StatefulWidget {
  const MobilePressable({
    required this.child,
    required this.onTap,
    this.semanticLabel,
    this.onLongPress,
    this.pressedScale = 0.985,
    this.pressedOpacity = 0.72,
    this.hoverLift = false,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? semanticLabel;
  final double pressedScale;
  final double pressedOpacity;
  final bool hoverLift;

  @override
  State<MobilePressable> createState() => _MobilePressableState();
}

class _MobilePressableState extends State<MobilePressable> {
  bool _pressed = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration =
        reduceMotion ? Duration.zero : MobileLayoutTokens.pressDuration;
    final scale =
        !reduceMotion && enabled && _pressed ? widget.pressedScale : 1.0;
    final opacity = !enabled ? 0.45 : (_pressed ? widget.pressedOpacity : 1.0);
    final offset =
        !reduceMotion && enabled && widget.hoverLift && _hovered && !_pressed
            ? const Offset(0, -2)
            : Offset.zero;

    return Semantics(
      button: widget.onTap != null,
      enabled: enabled,
      label: widget.semanticLabel,
      child: MouseRegion(
        onEnter:
            enabled && widget.hoverLift
                ? (_) => setState(() => _hovered = true)
                : null,
        onExit:
            enabled && widget.hoverLift
                ? (_) => setState(() => _hovered = false)
                : null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          onTapDown: !enabled ? null : (_) => setState(() => _pressed = true),
          onTapCancel: !enabled ? null : () => setState(() => _pressed = false),
          onTapUp: !enabled ? null : (_) => setState(() => _pressed = false),
          child: AnimatedOpacity(
            opacity: opacity,
            alwaysIncludeSemantics: true,
            duration: duration,
            curve: MobileLayoutTokens.motionCurve,
            child: AnimatedScale(
              scale: scale,
              duration: duration,
              curve: MobileLayoutTokens.motionCurve,
              child:
                  widget.hoverLift
                      ? AnimatedContainer(
                        duration: duration,
                        curve: MobileLayoutTokens.motionCurve,
                        transform: Matrix4.translationValues(
                          offset.dx,
                          offset.dy,
                          0,
                        ),
                        child: widget.child,
                      )
                      : widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// 移动端加载占位规则（本文件两个件共同构成）：
///
/// - 一屏之内的**动画指示至多一处**：整页/整区首屏用 [AppLoading] 或
///   [MobileLoadingLine]，页面内某个子块在已有内容旁边等数据时用
///   [MobileSkeletonBlock]（静态，不产生第二个动画）。
/// - [MobileSkeletonBlock] 早期版本在盒内塞一个 24px 转圈：同屏放两块就是
///   两个转圈，放进 16px 高的槽位还会溢出，故改为静态占位。
///
/// 静态占位块：等一块内容就绪时保持版面稳定，不模拟最终形状（只是一条
/// 圆角弱底），因此不会与真实内容形状错位。
class MobileSkeletonBlock extends StatelessWidget {
  const MobileSkeletonBlock({
    required this.height,
    this.width = double.infinity,
    super.key,
  });

  final double height;
  final double width;

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return SizedBox(
      width: width,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: onSurface.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: onSurface.withValues(alpha: 0.05)),
        ),
      ),
    );
  }
}

/// 区级不定量细进度线：一屏只放一处，用于"整区正在取数、但已有内容要保留"
/// 的场景（首屏整页加载仍用 [AppLoading] 的居中环）。
class MobileLoadingLine extends StatelessWidget {
  const MobileLoadingLine({this.top = false, super.key});

  /// true 时贴区域顶部（不带上下留白），否则自带 12 上下间距。
  final bool top;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: top ? 0 : 12, horizontal: 2),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(2),
        child: SizedBox(
          height: 2,
          child: LinearProgressIndicator(
            minHeight: 2,
            backgroundColor: env.ink.withValues(alpha: 0.07),
            valueColor: AlwaysStoppedAnimation<Color>(env.accent),
          ),
        ),
      ),
    );
  }
}

/// 移动端设置页使用的无卡片分组。
class MobileSettingsGroup extends StatelessWidget {
  const MobileSettingsGroup({
    required this.title,
    required this.children,
    super.key,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title,
            style: TextStyle(
              color: context.env.inkMuted,
              fontSize: AppTypography.bodyMedium,
              fontWeight: FontWeight.w700,
              height: 1.3,
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: context.mobileColors.surface,
            borderRadius: BorderRadius.circular(MobileLayoutTokens.radius),
          ),
          child: Column(
            children: [
              for (var index = 0; index < children.length; index++) ...[
                children[index],
                if (index != children.length - 1)
                  Divider(
                    height: 1,
                    indent: 60,
                    color: context.mobileColors.outline.withValues(alpha: 0.5),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// 移动端设置或个人中心使用的稳定列表行。
class MobileSettingsTile extends StatelessWidget {
  const MobileSettingsTile({
    required this.title,
    this.icon,
    this.vector,
    this.vectorFilled = false,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.iconColor,
    this.destructive = false,
    super.key,
  }) : assert(icon != null || vector != null);

  final IconData? icon;
  final OmniIconsData? vector;
  final bool vectorFilled;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? iconColor;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final foreground = destructive ? context.env.statusDanger : context.env.ink;
    return Semantics(
      button: onTap != null,
      label: title,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(MobileLayoutTokens.radius),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: MobileLayoutTokens.listRowHeight,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  SizedBox.square(
                    dimension: 36,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: (iconColor ?? foreground).withValues(
                          alpha: 0.12,
                        ),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child:
                          vector != null
                              ? Center(
                                child: OmniIcon(
                                  icon: vector!,
                                  size: 20,
                                  color: iconColor ?? foreground,
                                  filled: vectorFilled,
                                ),
                              )
                              : Icon(
                                icon!,
                                size: 20,
                                color: iconColor ?? foreground,
                              ),
                    ),
                  ),
                  const SizedBox(width: 12),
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
                            color: foreground,
                            fontSize: AppTypography.titleMedium,
                            fontWeight: FontWeight.w600,
                            height: 1.25,
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 3),
                          Text(
                            subtitle!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.env.inkMuted,
                              fontSize: AppTypography.bodySmall,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  trailing ??
                      (onTap == null
                          ? const SizedBox.shrink()
                          : Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                            color: context.env.inkMuted,
                          )),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
