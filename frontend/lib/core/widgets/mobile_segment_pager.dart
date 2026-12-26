import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter/widgets.dart';
import 'package:omninest/core/theme/motion_token.dart';

/// 分段区通过标签点选切换，并保留各段自己的滚动位置。
///
/// 分段由标签点选，内容淡入并轻微向上显现；页内轨道继续接收横向手势。
/// 组件是**受控**的：当前分段由外部传入，点选分段条与横滑共用同一条回流，
/// 因为各调用方的分段真相分别住在自己的 Controller 或父级 State 里，组件
/// 自己再存一份就会出现两份状态互相覆盖。
///
/// 原型用标签点选分段；横向手势留给页内海报与专辑轨道消费。
class MobileSegmentPager<T> extends StatefulWidget {
  const MobileSegmentPager({
    required this.sections,
    required this.current,
    required this.onChanged,
    required this.pageBuilder,
    this.controller,
    this.interactionEnabled = true,
    super.key,
  });

  /// 分段次序与标签显示顺序一致。
  final List<T> sections;

  /// 当前分段：唯一真相，来自调用方的状态。
  final T current;

  /// 标签点选后的目标分段。
  final ValueChanged<T> onChanged;

  /// 按分段构建该页内容。
  final Widget Function(BuildContext context, T section) pageBuilder;

  /// 宿主自己持有的分页控制器：分段滑块要读**连续**页码（媒体库的跟手滑块就是
  /// 这样画的），组件内部的控制器对外不可见，所以这里开一个注入口。
  /// 传入时由宿主负责 dispose。
  final PageController? controller;

  /// 兼容旧调用方。分段现在固定由标签切换，不再开放横向翻页手势。
  final bool interactionEnabled;

  @override
  State<MobileSegmentPager<T>> createState() => _MobileSegmentPagerState<T>();
}

class _MobileSegmentPagerState<T> extends State<MobileSegmentPager<T>>
    with SingleTickerProviderStateMixin {
  /// 仅在宿主没有传控制器时创建；宿主传进来的由宿主自己 dispose。
  PageController? _ownedController;
  late final AnimationController _switchController = AnimationController(
    vsync: this,
    duration: MotionToken.pageSwitch,
    value: 1,
  );

  /// 切换方向（+1 向右切、-1 向左切），用于对齐桌面 `DesktopTabTransition` 的轻量水平方向引导。
  double _switchDirection = 1.0;

  PageController get _controller => widget.controller ?? _ownedController!;

  /// 上一次由本组件发起或确认的页码，用于区分「内部落页」与「外部改选」。
  /// 初值必须在 initState 里取：`late` 的初始化式推迟到首次读取，而首次
  /// 读取发生在 didUpdateWidget 里，那时 `widget` 已经换成新配置，初值会直接
  /// 等于目标页码，外部改选因此被当成回声而不再落页。
  late int _lastReported;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _ownedController = PageController(initialPage: _targetIndex);
    }
    _lastReported = _targetIndex;
  }

  int get _targetIndex {
    final index = widget.sections.indexOf(widget.current);
    // 调用方必须保证 current 在 sections 里：不在就没有「邻位内容」可画，
    // 画首段等于把别的分段内容顶掉。这种视图应当直接渲染、不挂分页器
    //（照片的 Tags、影视的管理分区就是这么处理的），这里的归零只是兜底。
    return index < 0 ? 0 : index;
  }

  @override
  void didUpdateWidget(covariant MobileSegmentPager<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      if (widget.controller != null) {
        // 宿主接管分页：回收内建控制器，避免悬空引用与泄漏。
        _ownedController?.dispose();
        _ownedController = null;
      } else {
        _ownedController = PageController(initialPage: _targetIndex);
      }
      _lastReported = _targetIndex;
      return;
    }
    final target = _targetIndex;
    if (_lastReported == target) {
      // 落页由本组件发起，调用方只是把同一个值回灌：不再动画，避免回声。
      return;
    }
    _switchDirection = target >= _lastReported ? 1.0 : -1.0;
    _lastReported = target;
    if (MotionToken.prefersReduced(context)) {
      _switchController.value = 1;
    } else {
      _switchController.forward(from: 0);
    }
    if (!_controller.hasClients) {
      return;
    }
    if ((_controller.page ?? target.toDouble()).round() == target) {
      return;
    }
    // 原型用点选切换分段并淡入呈现内容，不让页面横向滑过屏幕。
    _controller.jumpToPage(target);
  }

  @override
  void dispose() {
    _ownedController?.dispose();
    _switchController.dispose();
    super.dispose();
  }

  void _onPageChanged(int index) {
    final section = widget.sections[index];
    _lastReported = index;
    if (section == widget.current) {
      // 落页由本组件在 didUpdateWidget 里发起，宿主回灌同一个值只是回声。
      return;
    }
    // jumpToPage 会同步触发 onPageChanged，而它发生在宿主的构建阶段：
    // 直接回流会让宿主在 build 中 setState（"setState() or markNeedsBuild()
    // called during build"），Scaffold 的 body 随即变成 RenderErrorBox，
    // 整页黑屏。回流必须推迟到本帧构建结束之后。
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.idle ||
        phase == SchedulerPhase.postFrameCallbacks) {
      widget.onChanged(section);
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onChanged(section);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _switchController,
      child: PageView.builder(
        controller: _controller,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: widget.sections.length,
        onPageChanged: _onPageChanged,
        itemBuilder:
            (context, index) =>
                widget.pageBuilder(context, widget.sections[index]),
      ),
      builder: (context, child) {
        final progress = MotionToken.curve
            .transform(_switchController.value.clamp(0.0, 1.0))
            .clamp(0.0, 1.0);
        // 快速柔和交叉淡入（0.25→1.0 防整页闪白）+ 14px 方向性水平微移，消除 420ms 整屏闪空上浮感。
        final opacity = (0.25 + 0.75 * progress).clamp(0.0, 1.0);
        return Opacity(
          opacity: opacity,
          alwaysIncludeSemantics: true,
          child: Transform.translate(
            offset: Offset(14.0 * (1 - progress) * _switchDirection, 0),
            child: child,
          ),
        );
      },
    );
  }
}
