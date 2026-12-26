import 'package:flutter/widgets.dart';

/// 标记当前页面由应用级移动端壳层承载。
///
/// Feature 页面通过该作用域隐藏自身重复的顶部栏和底部导航，并读取壳层悬浮
/// 控件占用的安全边距（顶栏与底栏/迷你播放器），作用域不包含任何业务状态，
/// 避免核心层反向依赖业务模块。
class MobileShellScope extends InheritedWidget {
  const MobileShellScope({
    required this.hosted,
    required super.child,
    this.overlayInsets = EdgeInsets.zero,
    this.tabletEmbedded = false,
    this.tabletNowCapsuleBuilder,
    super.key,
  });

  final bool hosted;

  /// 壳层悬浮控件（顶栏、底栏与迷你播放器）在当前分支占用的上下内缩。
  final EdgeInsets overlayInsets;

  /// 是否内嵌于平板 v2 72px 侧轨壳层中（用于内页切换为无返回钮的 `TabletTopbar`）。
  final bool tabletEmbedded;

  /// 平板壳层提供的紧凑播放胶囊构造器，供 `TabletTopbar` 无跨模块依赖地挂载。
  final WidgetBuilder? tabletNowCapsuleBuilder;

  /// 返回当前页面是否由应用级移动端壳层承载。
  static bool isHosted(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<MobileShellScope>()
            ?.hosted ??
        false;
  }

  /// 返回当前页面是否内嵌于平板 v2 侧轨壳层（而非手机全屏覆盖层或桌面壳层）。
  static bool isTabletEmbedded(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<MobileShellScope>()
            ?.tabletEmbedded ??
        false;
  }

  /// 构造平板顶栏紧凑播放胶囊（非平板壳层或未注入时返回 null）。
  static Widget? buildTabletNowCapsule(BuildContext context) {
    final builder =
        context
            .dependOnInheritedWidgetOfExactType<MobileShellScope>()
            ?.tabletNowCapsuleBuilder;
    return builder?.call(context);
  }

  /// 返回壳层悬浮控件占用的上下内缩，未宿主时为 [EdgeInsets.zero]。
  static EdgeInsets overlayInsetsOf(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<MobileShellScope>()
            ?.overlayInsets ??
        EdgeInsets.zero;
  }

  @override
  bool updateShouldNotify(MobileShellScope oldWidget) {
    return hosted != oldWidget.hosted ||
        overlayInsets != oldWidget.overlayInsets ||
        tabletEmbedded != oldWidget.tabletEmbedded ||
        tabletNowCapsuleBuilder != oldWidget.tabletNowCapsuleBuilder;
  }
}

/// 通知壳层切换 Home 悬浮顶栏的紧凑时钟状态（由门户滚动条上抛，不携带业务数据）。
class MobileHomeCompactHeaderNotification extends Notification {
  const MobileHomeCompactHeaderNotification({
    required this.compact,
    this.timeLabel = '',
    this.weatherLabel = '',
  });

  final bool compact;
  final String timeLabel;
  final String weatherLabel;
}
