import 'package:material_ui/material_ui.dart';

/// AnimatedSwitcher 布局回调：对退场中的旧子树排除语义。
///
/// 默认 AnimatedSwitcher 会把旧子树销毁与新子树创建写进同一批语义更新；
/// Windows 辅助功能桥仍持有旧节点 id 时会报
/// "will not be in the tree and is not the new root"。
/// 这里只排除正在销毁的旧子树，当前子树的语义不受影响。
Stack excludeExitingSemanticsStack(
  Widget? currentChild,
  List<Widget> previousChildren, {
  AlignmentGeometry alignment = AlignmentDirectional.topStart,
  StackFit fit = StackFit.loose,
}) {
  // 对在场与退场子树统一维持相同层级深度的 `ExcludeSemantics`：
  // 必须使用 `child.key`（AnimatedSwitcher 为每个 `_ChildEntry` 生成的稳定唯一键）
  // 而不是 `ObjectKey(child)`；否则父组件每次 rebuild 产生新的 `KeyedSubtree`
  // 包装实例时 `ObjectKey` 都会失配，导致在场子树被误拆重建、单订阅 Stream 二次监听
  // 或在退场切换帧引发 Windows `ui::AXTree` 父子断链。
  return Stack(
    alignment: alignment,
    fit: fit,
    children: <Widget>[
      for (final child in previousChildren)
        ExcludeSemantics(
          key: child.key ?? ObjectKey(child),
          excluding: true,
          child: child,
        ),
      if (currentChild != null)
        ExcludeSemantics(
          key: currentChild.key ?? ObjectKey(currentChild),
          excluding: false,
          child: currentChild,
        ),
    ],
  );
}

/// AnimatedSwitcher 淡入淡出过渡回调：保留语义树节点，避免 Windows
/// 辅助功能桥在 opacity 经过 0 时触发 `ui::AXTree` 断链。
Widget semanticsSafeFadeTransition(Widget child, Animation<double> animation) =>
    FadeTransition(
      opacity: animation,
      alwaysIncludeSemantics: true,
      child: child,
    );
