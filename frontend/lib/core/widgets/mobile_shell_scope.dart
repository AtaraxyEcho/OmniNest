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
    super.key,
  });

  final bool hosted;

  /// 壳层悬浮控件（顶栏、底栏与迷你播放器）在当前分支占用的上下内缩。
  final EdgeInsets overlayInsets;

  /// 返回当前页面是否由应用级移动端壳层承载。
  static bool isHosted(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<MobileShellScope>()
            ?.hosted ??
        false;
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
        overlayInsets != oldWidget.overlayInsets;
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
