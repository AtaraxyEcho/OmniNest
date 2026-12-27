import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/core/widgets/animated_switcher_semantics.dart';

/// 桌面详情页 Tab 切换过渡容器。
///
/// 采用主流无跳动方案：
/// - 去掉会逐帧改写滚动容器 `maxScrollExtent` 的 `AnimatedSize`，避免高页签切矮页签时
///   滚动条被连续钳制回弹导致顶幕和 Tab 栏乱跳；
/// - 支持通过 [minHeight] 给页签内容舞台设保底高度，切换页签时视口位置稳如磐石；
/// - 保留克制的方向感微位移（±10px）与交叉淡变，严格遵循 Windows `ui::AXTree` 语义规范。
class DesktopTabTransition extends StatefulWidget {
  const DesktopTabTransition({
    required this.tabIndex,
    required this.child,
    this.minHeight = 0,
    super.key,
  });

  final int tabIndex;
  final Widget child;
  final double minHeight;

  @override
  State<DesktopTabTransition> createState() => _DesktopTabTransitionState();
}

class _DesktopTabTransitionState extends State<DesktopTabTransition> {
  int _prevIndex = 0;
  double _direction = 1;

  @override
  void initState() {
    super.initState();
    _prevIndex = widget.tabIndex;
  }

  @override
  void didUpdateWidget(covariant DesktopTabTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.tabIndex != _prevIndex) {
      _direction = widget.tabIndex >= _prevIndex ? 1 : -1;
      _prevIndex = widget.tabIndex;
    }
  }

  @override
  Widget build(BuildContext context) {
    final inDuration = DesktopMotion.of(
      context,
      const Duration(milliseconds: 220),
    );
    final outDuration = DesktopMotion.of(
      context,
      const Duration(milliseconds: 120),
    );
    final reduced = inDuration == Duration.zero;

    return ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: double.infinity,
        minHeight: widget.minHeight,
      ),
      child: AnimatedSwitcher(
        duration: inDuration,
        reverseDuration: outDuration,
        switchInCurve: DesktopMotion.ease,
        switchOutCurve: DesktopMotion.easeOutExit.flipped,
        layoutBuilder:
            (currentChild, previousChildren) => excludeExitingSemanticsStack(
              currentChild,
              previousChildren,
              alignment: AlignmentDirectional.topStart,
            ),
        transitionBuilder: (child, animation) {
          final isEntering = child.key == widget.child.key;
          final faded = SizedBox(
            width: double.infinity,
            child: FadeTransition(
              opacity: animation,
              alwaysIncludeSemantics: true,
              child:
                  reduced
                      ? child
                      : AnimatedBuilder(
                        animation: animation,
                        builder: (context, inner) {
                          final t = animation.value;
                          final dx =
                              isEntering
                                  ? (1 - t) * 10.0 * _direction
                                  : (1 - t) * -8.0 * _direction;
                          return Transform.translate(
                            offset: Offset(dx, 0),
                            child: inner,
                          );
                        },
                        child: child,
                      ),
            ),
          );
          if (isEntering) {
            return faded;
          }
          return IgnorePointer(child: faded);
        },
        child: widget.child,
      ),
    );
  }
}
