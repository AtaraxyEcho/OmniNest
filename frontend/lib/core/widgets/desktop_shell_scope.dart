import 'package:flutter/widgets.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';

/// 标记当前页面由应用级**桌面统一壳**承载。
///
/// 与 [MobileShellScope] 同一手法、不同形态：桌面壳已经提供了标题栏
/// （品牌 / 搜索 / 通知 / 任务 / 账户 / 窗口控件），模块页必须收起自己
/// 那条重复的顶栏，否则同一屏会出现两套品牌与两个搜索入口——这正是
/// 「每个模块都是一个子系统」的观感来源。
///
/// 模块内部的分区导航（影视的 Films/Series、文件的目录树、管理台的
/// 分区轨）属于页面内容，不在此作用域的收起范围内。
class DesktopShellScope extends InheritedWidget {
  const DesktopShellScope({
    required this.hosted,
    this.backdropActive = false,
    this.backdropTone = BackdropVisualTone.darkDefault,
    this.sidebarSlim = false,
    required super.child,
    super.key,
  });

  final bool hosted;

  /// 当前壳层是否已经在绘制背景库。页面内容使用这一位决定是否让出
  /// 实时天象/实底，避免各页面各自读取异步背景状态造成一帧分歧。
  final bool backdropActive;

  /// 当前桌面壁纸的一次性分区明暗采样结果（复用移动端同源采样器）。
  final BackdropVisualTone backdropTone;

  /// 桌面侧边栏是否处于折叠态（`motion.css:136-138` `.body.slim`），
  /// 用于驱动页面最大宽度在 1570 → 1706 间平滑让出给内容区。
  final bool sidebarSlim;

  /// 当前页面是否由桌面统一壳承载。
  static bool isHosted(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<DesktopShellScope>()
            ?.hosted ??
        false;
  }

  static bool isBackdropActive(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<DesktopShellScope>()
            ?.backdropActive ??
        false;
  }

  static BackdropVisualTone backdropToneOf(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<DesktopShellScope>()
            ?.backdropTone ??
        BackdropVisualTone.darkDefault;
  }

  /// 浅色主题且实际渲染暗色壁纸时返回 true，用于将直接压在壁纸上的裸文字
  /// 切为柔白高对比前景，避免无白纱遮罩下深色字沉入暗动态壁纸。
  static bool isLightOnDarkBackdrop(
    BuildContext context, {
    required bool isDarkTheme,
    bool topZone = false,
  }) {
    if (isDarkTheme) {
      return false;
    }
    final scope =
        context.dependOnInheritedWidgetOfExactType<DesktopShellScope>();
    if (scope == null || !scope.backdropActive) {
      return false;
    }
    return topZone
        ? scope.backdropTone.isTopDark
        : scope.backdropTone.isOverallDark;
  }

  static bool isSidebarSlim(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<DesktopShellScope>()
            ?.sidebarSlim ??
        false;
  }

  @override
  bool updateShouldNotify(DesktopShellScope oldWidget) {
    return hosted != oldWidget.hosted ||
        backdropActive != oldWidget.backdropActive ||
        backdropTone != oldWidget.backdropTone ||
        sidebarSlim != oldWidget.sidebarSlim;
  }
}
