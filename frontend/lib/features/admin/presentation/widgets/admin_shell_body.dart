part of 'admin_shell.dart';

/// 管理台内容区滚动与过渡容器。
///
/// 托管模式下允许叠加额外的右侧留白进入滚动视图内边距，保证卡片边缘空白也能响应滚轮，
/// 且不改动原有内容宽度。
class _AdminShellBody extends StatelessWidget {
  const _AdminShellBody({
    required this.section,
    required this.isWide,
    required this.isUltraWide,
    this.extraRightPadding = 0,
    this.bottomClearance = 92,
    required this.child,
  });

  final AdminSection section;
  final bool isWide;
  final bool isUltraWide;
  final double extraRightPadding;
  final double bottomClearance;
  final Widget child;

  /// 需要填满剩余空间的页面（如带 TabBarView 的日志中心）。
  static const Set<AdminSection> _fillSections = {
    AdminSection.logs,
    AdminSection.tasks,
    AdminSection.config,
  };

  @override
  Widget build(BuildContext context) {
    final baseHorizontal = isWide ? 40.0 : 18.0;
    final padding = EdgeInsets.fromLTRB(
      baseHorizontal,
      32,
      baseHorizontal + extraRightPadding,
      isWide
          ? DesktopMetrics.playerBarClearance
          : bottomClearance + MediaQuery.paddingOf(context).bottom,
    );
    final reduced = MotionToken.prefersReduced(context);
    final sectionKey = ValueKey<AdminSection>(section);
    // 分区切换联动主区：淡入交叉过渡叠加 6px 柔滑落位（减少动态效果时归零）。
    final content = AnimatedSwitcher(
      duration: MotionToken.reduced(context, _sectionFadeDuration),
      reverseDuration: MotionToken.reduced(context, MotionToken.fast),
      switchInCurve: MotionToken.curve,
      switchOutCurve: MotionToken.curveIn,
      // 分区切换会整棵替换内容，退场子树保持语义隔离且不销毁重构 Element。
      layoutBuilder: excludeExitingSemanticsStack,
      transitionBuilder: (child, animation) {
        final isEntering = child.key == sectionKey;
        return FadeTransition(
          opacity: animation,
          alwaysIncludeSemantics: true,
          child:
              reduced || !isEntering
                  ? child
                  : AnimatedBuilder(
                    animation: animation,
                    builder:
                        (context, inner) => Transform.translate(
                          offset: Offset(
                            0,
                            (1 - animation.value.clamp(0.0, 1.0)) * 6.0,
                          ),
                          child: inner,
                        ),
                    child: child,
                  ),
        );
      },
      child: Align(
        key: sectionKey,
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          // 超宽屏（≥1920）解除内容宽度上限，充分利用 4K 全屏空间；
          // 常规宽度仍居中限宽 1920，宽屏下高密表格优先铺满工作区，
          // 避免两侧大块空白（旧 1600 上限与表格 maxTableWidth 双重收窄
          // 曾导致列表居中且两侧留白）。
          constraints: BoxConstraints(
            maxWidth: isUltraWide ? double.infinity : 1920,
          ),
          child: child,
        ),
      ),
    );
    // 桌面统一壳下，配置管理使用视口内独立滚动区 + 固定悬浮保存栏（避免长参数列表
    // 把底部未保存操作条挤出视野）；仅在存在有限高度约束时启用 fill，兼容外层
    // 嵌套滚动容器的布局测试。
    final boundedFill =
        _fillSections.contains(section) &&
        (!DesktopShellScope.isHosted(context) ||
            section == AdminSection.config);
    if (boundedFill) {
      final fillPadding =
          DesktopShellScope.isHosted(context) && section == AdminSection.config
              ? EdgeInsets.fromLTRB(
                baseHorizontal,
                24,
                baseHorizontal + extraRightPadding,
                0,
              )
              : padding;
      return LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.hasBoundedHeight) {
            return Padding(padding: fillPadding, child: content);
          }
          return SingleChildScrollView(padding: padding, child: content);
        },
      );
    }
    return SingleChildScrollView(padding: padding, child: content);
  }
}
