import 'package:material_ui/material_ui.dart';

/// 低性能与实底表面降级作用域（对应原型 `html[data-perf="low"]` 与 `data-surface="solid"`）。
///
/// 挂载在应用根部，由 `MobileEnvBlur`、模态遮罩与顶栏等组件读取：
/// - 低性能模式或实底表面开启后，全局关闭 `BackdropFilter` 模糊层并回落不透明底色。
class LowPerfScope extends InheritedWidget {
  const LowPerfScope({
    required this.enabled,
    this.solidSurface = false,
    required super.child,
    super.key,
  });

  final bool enabled;
  final bool solidSurface;

  static bool isLowPerf(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<LowPerfScope>()
            ?.enabled ??
        false;
  }

  static bool isSolidSurface(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<LowPerfScope>()
            ?.solidSurface ??
        false;
  }

  /// 低性能或实底模式任一开启即禁用全局模糊（对齐 `surface.css:12-13`）。
  static bool disablesBlur(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<LowPerfScope>();
    return (scope?.enabled ?? false) || (scope?.solidSurface ?? false);
  }

  @override
  bool updateShouldNotify(LowPerfScope oldWidget) =>
      oldWidget.enabled != enabled || oldWidget.solidSurface != solidSurface;
}
