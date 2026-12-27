import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';

/// 平板端模态层呈现形态（手机端统一保持底部抽屉）。
enum MobileSheetPresentation {
  /// 平板端居中精致玻璃弹窗（确认框、短表单、编辑元数据等专注决策）。
  dialog,

  /// 平板横屏/宽屏（宽 ≥ 820）走右侧悬浮玻璃抽屉（播放设置、队列、外观、详情等可对照主画布的面板）；
  /// 平板竖屏与手机自动回落底部抽屉。
  sideDrawer,

  /// 平板端也保持贴底抽屉（操作菜单、轻量快选，避免短列表孤悬屏幕正中）。
  bottomSheet,
}

/// 向模态子树广播当前实际生效的呈现形态，避免内部组件自行猜错圆角、拖手或限高。
class MobileSheetPresentationScope extends InheritedWidget {
  const MobileSheetPresentationScope({
    required this.presentation,
    required super.child,
    super.key,
  });

  final MobileSheetPresentation presentation;

  static MobileSheetPresentation? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<MobileSheetPresentationScope>()
        ?.presentation;
  }

  @override
  bool updateShouldNotify(MobileSheetPresentationScope oldWidget) =>
      presentation != oldWidget.presentation;
}

/// 模态层在当前上下文是否以平板独立容器（居中弹窗或右侧抽屉）呈现。
bool isMobileTabletModal(BuildContext context) {
  final scoped = MobileSheetPresentationScope.maybeOf(context);
  if (scoped != null) {
    return scoped != MobileSheetPresentation.bottomSheet;
  }
  return ResponsiveBreakpoints.isTabletViewport(MediaQuery.sizeOf(context));
}

/// 模态层当前是否处于平板右侧悬浮抽屉形态。
bool isMobileSideDrawer(BuildContext context) {
  return MobileSheetPresentationScope.maybeOf(context) ==
      MobileSheetPresentation.sideDrawer;
}

/// 移动端抽屉/弹窗外框圆角：平板弹窗、右侧浮岛抽屉与平板悬浮底卡统一 `24dp`，
/// 手机贴底抽屉保持顶部圆角 `28dp`。
BorderRadius mobileSheetBorderRadius(BuildContext context) {
  final isTabletViewport = ResponsiveBreakpoints.isTabletViewport(
    MediaQuery.sizeOf(context),
  );
  return (isMobileTabletModal(context) || isTabletViewport)
      ? BorderRadius.circular(24)
      : const BorderRadius.vertical(top: Radius.circular(28));
}

/// 统一模态层玻璃/实底外壳：对齐 `TabletV2Tokens` 的磨砂层次、高光描边与柔和投影，
/// 彻底淘汰平板弹窗里生硬的纯灰不透明方盒。
class MobileModalGlassShell extends StatelessWidget {
  const MobileModalGlassShell({
    required this.child,
    this.borderRadius,
    this.forceDark = false,
    super.key,
  });

  final Widget child;
  final BorderRadius? borderRadius;

  /// 沉浸暗舞台（如照片查看器、播放详情）强制走深色玻璃极性，防止浅色主题串入白底。
  final bool forceDark;

  @override
  Widget build(BuildContext context) {
    final tabletModal = isMobileTabletModal(context);
    final isTabletViewport = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    final floatingSurface = tabletModal || isTabletViewport;
    final radius = borderRadius ?? mobileSheetBorderRadius(context);
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final env =
        forceDark
            ? (solidSurface
                ? MobileEnvPalette.darkSolid
                : MobileEnvPalette.dark)
            : context.env;
    final tokens = TabletV2Tokens.of(context);
    final isDarkSurface = forceDark || env.brightness == Brightness.dark;
    final sigma = solidSurface ? 0.0 : tokens.blurSigma;
    final saturation =
        solidSurface ? 1.0 : (isDarkSurface ? 1.32 : tokens.blurSaturation);
    // 强制暗态（如照片查看器模态层）在全局浅色主题下仍必须使用深色细边与阴影，
    // 避免读取浅色 tokens.panelBorder 导致描边丢失或发脏。
    final darkRimBorder = env.line15;
    final Color? fillColor;
    final Gradient? fillGradient;
    final Color borderColor;
    final List<BoxShadow>? shadows;
    if (solidSurface) {
      fillColor = env.sheetSolid;
      fillGradient = null;
      borderColor = env.line13;
      shadows = floatingSurface ? tokens.panelShadows : null;
    } else if (!isDarkSurface) {
      fillColor = null;
      fillGradient = tokens.panelDenseGradient;
      borderColor = tokens.panelBorder;
      shadows = floatingSurface ? tokens.panelShadows : null;
    } else {
      // 深色玻璃模态提高至 94% 不透明并叠加轻度顶部高光，确保查看器胶片条/底栏图标
      // 不会穿透抽屉正文造成重叠脏乱，同时保留深墨玻璃质感。
      fillColor = null;
      fillGradient = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          env.surfaceRaised.withValues(alpha: 0.96),
          env.sheetSolid.withValues(alpha: 0.94),
        ],
      );
      borderColor = forceDark ? darkRimBorder : tokens.panelBorder;
      shadows = floatingSurface ? tokens.panelShadows : null;
    }
    final border =
        floatingSurface
            ? Border.all(color: borderColor)
            : Border(top: BorderSide(color: borderColor));
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: radius, boxShadow: shadows),
      child: ClipRRect(
        borderRadius: radius,
        child: MobileEnvBlur(
          sigma: sigma,
          saturation: saturation,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: fillColor,
              gradient: fillGradient,
              borderRadius: radius,
              border: border,
            ),
            child: TabletSurfaceContext(
              onCardSurface: true,
              child: Material(color: Colors.transparent, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// 移动端抽屉拖拽条：手机与平板贴底抽屉显示 `40×5` `line25`，平板弹窗/右侧抽屉自动隐藏。
class MobileSheetDragHandle extends StatelessWidget {
  const MobileSheetDragHandle({
    this.topMargin = 10,
    this.bottomMargin = 8,
    super.key,
  });

  final double topMargin;
  final double bottomMargin;

  @override
  Widget build(BuildContext context) {
    if (isMobileTabletModal(context)) {
      return SizedBox(height: topMargin + 4);
    }
    return Center(
      child: Container(
        width: 40,
        height: 5,
        margin: EdgeInsets.only(top: topMargin, bottom: bottomMargin),
        decoration: BoxDecoration(
          color: context.env.line25,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    );
  }
}

/// 移动端抽屉/弹窗统一标题栏：可选眉标 + Instrument Serif 标题 + 右侧精致关闭 `×` 按钮。
class MobileSheetTitleBar extends StatelessWidget {
  const MobileSheetTitleBar({
    required this.title,
    this.eyebrow,
    this.subtitle,
    this.onClose,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(20, 6, 14, 10),
    super.key,
  });

  final String title;
  final String? eyebrow;
  final String? subtitle;
  final VoidCallback? onClose;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final tabletModal = isMobileTabletModal(context);
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (eyebrow != null && eyebrow!.isNotEmpty) ...[
                  Text(
                    eyebrow!.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: env.accentInk,
                      fontSize: AppTypography.labelFloor,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                ],
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTypography.serifFamily,
                    fontFamilyFallback: AppTypography.serifFamilyFallback,
                    color: env.ink,
                    fontSize: AppTypography.headlineSection,
                    fontWeight: FontWeight.w400,
                    height: 1.12,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: env.inkMuted,
                      fontSize: AppTypography.labelSmall,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          const SizedBox(width: 8),
          MobileGlassIconButton(
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            vector: OmniIcons.close,
            size: tabletModal ? 38 : null,
            iconSize: tabletModal ? 17 : 18,
            onPressed: onClose ?? () => Navigator.of(context).maybePop(),
          ),
        ],
      ),
    );
  }
}
