import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop_smooth_scroll.dart';

/// 全端统一的滚动行为基线：
/// - 手机端与平板端（Android / iOS / Fuchsia）统一采用标准弹性阻尼
///   `BouncingScrollPhysics(decelerationRate: ScrollDecelerationRate.normal)`，
///   消除各模块在回弹与拉伸之间割裂的手感；
/// - 桌面端（Windows / Linux）保持原生 `ClampingScrollPhysics` 以兼容滚动条拖拽，
///   并为鼠标滚轮挂载帧率无关的平滑插值器。
class OmniNestScrollBehavior extends MaterialScrollBehavior {
  const OmniNestScrollBehavior();

  static bool _usesMobileBounce(TargetPlatform platform) {
    return switch (platform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.fuchsia => true,
      TargetPlatform.windows ||
      TargetPlatform.linux ||
      TargetPlatform.macOS => false,
    };
  }

  static bool _usesDesktopSmoothWheel(TargetPlatform platform) {
    return platform == TargetPlatform.windows ||
        platform == TargetPlatform.linux;
  }

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    final platform = getPlatform(context);
    if (_usesMobileBounce(platform)) {
      return const BouncingScrollPhysics(
        decelerationRate: ScrollDecelerationRate.normal,
        parent: RangeMaintainingScrollPhysics(),
      );
    }
    return super.getScrollPhysics(context);
  }

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    if (_usesMobileBounce(getPlatform(context))) {
      return child;
    }
    return super.buildOverscrollIndicator(context, child, details);
  }

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    final platform = getPlatform(context);
    var scrollable = super.buildScrollbar(context, child, details);
    if (_usesDesktopSmoothWheel(platform)) {
      scrollable = DesktopSmoothWheelScope(child: scrollable);
    }
    if (platform != TargetPlatform.windows) {
      return scrollable;
    }
    // Windows AXTree 当前无法稳定处理滚动视口中的 Tooltip 浮层迁移。
    return TooltipVisibility(visible: false, child: scrollable);
  }
}
