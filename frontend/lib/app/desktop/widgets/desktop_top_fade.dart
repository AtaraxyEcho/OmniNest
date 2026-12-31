import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';

/// 持有桌面全窗壁纸宿主 `RenderBox` 引用与最新尺寸，供各滚动视口按窗口坐标系 1:1 裁切顶边羽化壁纸带。
class _DesktopBackdropHostHandle {
  RenderBox? box;
  Size? lastSize;
}

/// 桌面壁纸顶边羽化镜像作用域：由桌面壳层挂载于全窗壁纸同级容器之上，
/// 为下游所有 [DesktopContentTopFade] 提供全窗坐标系锚点与只读壁纸镜像构建器。
class DesktopBackdropMirrorScope extends InheritedWidget {
  const DesktopBackdropMirrorScope._({
    required _DesktopBackdropHostHandle hostHandle,
    required this.mirrorBuilder,
    required super.child,
  }) : _hostHandle = hostHandle;

  final _DesktopBackdropHostHandle _hostHandle;
  final WidgetBuilder? mirrorBuilder;

  RenderBox? get hostBox {
    final box = _hostHandle.box;
    if (box == null || !box.attached || !box.hasSize) {
      return null;
    }
    return box;
  }

  /// 读取宿主最近一次 `performLayout` 缓存的尺寸，避免子级在 `performLayout` 期间直读祖先 `RenderBox.size` 触发调试断言。
  Size? get hostSize => _hostHandle.lastSize;

  static DesktopBackdropMirrorScope? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<DesktopBackdropMirrorScope>();
  }

  @override
  bool updateShouldNotify(DesktopBackdropMirrorScope oldWidget) =>
      oldWidget._hostHandle != _hostHandle ||
      oldWidget.mirrorBuilder != mirrorBuilder;
}

/// 挂载在桌面窗口壁纸层外侧的宿主组件：不引入 `GlobalKey`，直接追踪自身 `RenderBox` 供顶边羽化对齐。
class DesktopBackdropMirrorHost extends StatefulWidget {
  const DesktopBackdropMirrorHost({
    required this.mirrorBuilder,
    required this.child,
    super.key,
  });

  final WidgetBuilder? mirrorBuilder;
  final Widget child;

  @override
  State<DesktopBackdropMirrorHost> createState() =>
      _DesktopBackdropMirrorHostState();
}

class _DesktopBackdropMirrorHostState extends State<DesktopBackdropMirrorHost> {
  final _DesktopBackdropHostHandle _hostHandle = _DesktopBackdropHostHandle();

  @override
  void dispose() {
    _hostHandle.box = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _DesktopBackdropHostBox(
      handle: _hostHandle,
      child: DesktopBackdropMirrorScope._(
        hostHandle: _hostHandle,
        mirrorBuilder: widget.mirrorBuilder,
        child: widget.child,
      ),
    );
  }
}

class _DesktopBackdropHostBox extends SingleChildRenderObjectWidget {
  const _DesktopBackdropHostBox({required this.handle, required super.child});

  final _DesktopBackdropHostHandle handle;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderDesktopBackdropHostBox(handle);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderDesktopBackdropHostBox renderObject,
  ) {
    renderObject.handle = handle;
  }
}

class _RenderDesktopBackdropHostBox extends RenderProxyBox {
  _RenderDesktopBackdropHostBox(this._handle);

  _DesktopBackdropHostHandle _handle;

  set handle(_DesktopBackdropHostHandle value) {
    if (_handle == value) return;
    if (_handle.box == this) {
      _handle.box = null;
    }
    _handle = value;
    if (attached) {
      _handle.box = this;
    }
  }

  @override
  void performLayout() {
    super.performLayout();
    _handle.lastSize = size;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _handle.box = this;
  }

  @override
  void detach() {
    if (_handle.box == this) {
      _handle.box = null;
      _handle.lastSize = null;
    }
    super.detach();
  }
}

/// 桌面端滚动内容顶部羽化遮罩（对齐移动端 [MobileContentTopFade]）。
///
/// - **全窗壁纸态（[fadeColor] 为空）**：滚动内容区本身**绝不**包裹整屏 `ShaderMaskLayer`
///   （整屏 `ShaderMaskLayer` 会开辟透明离屏 `saveLayer`，导致内部所有 `DesktopCard` /
///   `DesktopGlassSurface` 的 `BackdropFilter` 采样空透明像素而整体透明化）。改为保持滚动内容
///   直出到主帧缓冲，仅在顶边 `fadeStartPx + fadeSpanPx` 窄带叠加同源全窗壁纸切片并用
///   `dstIn(1 → 0)` 反向羽化——在数学上与整屏 `dstIn(0 → 1)` 完全等价，同时保留 100% 真实卡片磨砂。
/// - **卡片内部局部滚动（[fadeColor] 非空，如文件页内表）**：外层卡片已完成玻璃模糊、内部无嵌套
///   `BackdropFilter`，继续沿用局部 `_DesktopTopFadeMask` 柔顺溶入卡片底色。
/// - **无壁纸纯色画布**：保持固定 `Stack` 拓扑（子滚动视图始终在索引 0），
///   顶部仅在滚离零点后按 [strength] 渐显 `skin.bg → 透明` 柔顺遮罩。
class DesktopContentTopFade extends StatelessWidget {
  const DesktopContentTopFade({
    required this.child,
    required this.fadeStartPx,
    this.fadeSpanPx = 26.0,
    this.strength = 1.0,
    this.enabled = true,
    this.fadeColor,
    super.key,
  });

  final Widget child;
  final double fadeStartPx;
  final double fadeSpanPx;

  /// 羽化强度（`0.0` = 完全关闭，首屏零遮挡；`1.0` = 全额羽化）。
  final double strength;
  final bool enabled;

  /// 无壁纸纯色画布或卡片内部滚动时的顶部淡出底色；为空时默认采用全窗画布语义。
  final Color? fadeColor;

  @override
  Widget build(BuildContext context) {
    final t = strength.clamp(0.0, 1.0);
    final fadeEndPx = fadeStartPx + fadeSpanPx;
    final active = enabled && fadeEndPx > 0 && t > 0.005;
    final backdropActive = DesktopShellScope.isBackdropActive(context);

    if (!backdropActive) {
      final bg = fadeColor ?? DesktopSkin.of(context).bg;
      final startStop =
          fadeEndPx <= 0 ? 0.0 : (fadeStartPx / fadeEndPx).clamp(0.0, 0.90);
      final hasSolidBand = fadeStartPx > 0.5;
      return Stack(
        fit: StackFit.passthrough,
        children: [
          child,
          if (active)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: fadeEndPx,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops:
                          hasSolidBand
                              ? <double>[0.0, startStop, 1.0]
                              : const <double>[0.0, 1.0],
                      colors:
                          hasSolidBand
                              ? <Color>[
                                bg.withValues(alpha: t),
                                bg.withValues(alpha: t),
                                bg.withValues(alpha: 0.0),
                              ]
                              : <Color>[
                                bg.withValues(alpha: t),
                                bg.withValues(alpha: 0.0),
                              ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    }

    final clipOnly = LowPerfScope.isLowPerf(context);
    // 卡片内部局部滚动（显式指定 fadeColor，且外层卡片已完成玻璃模糊）使用局部 ShaderMaskLayer，
    // 避免覆盖卡片自身玻璃底纹。
    if (fadeColor != null) {
      return _DesktopTopFadeMask(
        fadeStartPx: fadeStartPx,
        fadeSpanPx: fadeSpanPx,
        strength: active ? t : 0.0,
        clipOnly: clipOnly,
        child: child,
      );
    }

    final mirrorScope = DesktopBackdropMirrorScope.maybeOf(context);
    final mirrorBuilder = clipOnly ? null : mirrorScope?.mirrorBuilder;
    final clipTop =
        active && fadeStartPx > 0.5 && (clipOnly || t >= 0.995)
            ? fadeStartPx
            : 0.0;
    final blockHitTop = active && fadeStartPx > 0.5 ? fadeStartPx : 0.0;

    // 固定 Stack 拓扑（索引 0 恒为滚动内容槽），禁止滚动起停切换子树导致跳动；
    // 滚动内容直出无 ShaderMaskLayer，确保页面内全部 BackdropFilter 持续采样真实底层壁纸。
    return Stack(
      fit: StackFit.passthrough,
      children: [
        _DesktopScrollViewportClip(
          clipTopPx: clipTop,
          blockTopHitPx: blockHitTop,
          child: child,
        ),
        if (active && mirrorBuilder != null && mirrorScope != null)
          Positioned(
            key: const ValueKey<String>('desktop-top-fade-backdrop-veil'),
            top: 0,
            left: 0,
            right: 0,
            height: fadeEndPx,
            child: ExcludeSemantics(
              child: IgnorePointer(
                child: _DesktopBackdropTopVeil(
                  scope: mirrorScope,
                  fadeStartPx: fadeStartPx,
                  fadeSpanPx: fadeSpanPx,
                  strength: t,
                  // 订阅视口尺寸，保证窗口缩放时镜像层同步按最新全窗尺寸重排。
                  viewportSize: MediaQuery.sizeOf(context),
                  child: mirrorBuilder(context),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// 面向非 [DesktopSliverPage] 滚动容器（如设置、详情、工具、文件网格）的轻量顶部羽化包装：
/// 通过 `NotificationListener<ScrollNotification>` 局部驱动 `ValueNotifier` 强度，
/// 静止在零点时零离屏开销、滚动全程保持平滑顶边羽化且不触发父级重建。
class DesktopScrollTopFade extends StatefulWidget {
  const DesktopScrollTopFade({
    required this.child,
    this.fadeStartPx = 0.0,
    this.fadeSpanPx = 26.0,
    this.rampDistancePx = 24.0,
    this.enabled = true,
    this.fadeColor,
    super.key,
  });

  final Widget child;
  final double fadeStartPx;
  final double fadeSpanPx;
  final double rampDistancePx;
  final bool enabled;
  final Color? fadeColor;

  @override
  State<DesktopScrollTopFade> createState() => _DesktopScrollTopFadeState();
}

class _DesktopScrollTopFadeState extends State<DesktopScrollTopFade> {
  final ValueNotifier<double> _strength = ValueNotifier<double>(0.0);

  void _updateFromPixels(double pixels) {
    final offset = math.max(0.0, pixels);
    final ramp = widget.rampDistancePx <= 0 ? 1.0 : widget.rampDistancePx;
    final next = (offset / ramp).clamp(0.0, 1.0);
    if ((_strength.value - next).abs() > 0.004 ||
        (next == 0.0 && _strength.value != 0.0) ||
        (next == 1.0 && _strength.value != 1.0)) {
      _strength.value = next;
    }
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    _updateFromPixels(notification.metrics.pixels);
    return false;
  }

  @override
  void dispose() {
    _strength.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: _onScrollNotification,
      child: ValueListenableBuilder<double>(
        valueListenable: _strength,
        child: widget.child,
        builder:
            (context, strength, staticChild) => DesktopContentTopFade(
              fadeStartPx: widget.fadeStartPx,
              fadeSpanPx: widget.fadeSpanPx,
              strength: strength,
              enabled: widget.enabled,
              fadeColor: widget.fadeColor,
              child: staticChild!,
            ),
      ),
    );
  }
}

/// 轻量滚动视口顶部裁切与命中拦截：不推 `ShaderMaskLayer`，
/// 仅在吸顶页头下方隐身区裁切溢边并拦截点击穿透。
class _DesktopScrollViewportClip extends SingleChildRenderObjectWidget {
  const _DesktopScrollViewportClip({
    required this.clipTopPx,
    required this.blockTopHitPx,
    required super.child,
  });

  final double clipTopPx;
  final double blockTopHitPx;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderDesktopScrollViewportClip(
        clipTopPx: clipTopPx,
        blockTopHitPx: blockTopHitPx,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderDesktopScrollViewportClip renderObject,
  ) {
    renderObject
      ..clipTopPx = clipTopPx
      ..blockTopHitPx = blockTopHitPx;
  }
}

class _RenderDesktopScrollViewportClip extends RenderProxyBox {
  _RenderDesktopScrollViewportClip({
    required double clipTopPx,
    required double blockTopHitPx,
  }) : _clipTopPx = clipTopPx,
       _blockTopHitPx = blockTopHitPx;

  double _clipTopPx;
  double _blockTopHitPx;

  set clipTopPx(double value) {
    if ((_clipTopPx - value).abs() <= 0.1) return;
    _clipTopPx = value;
    markNeedsPaint();
  }

  set blockTopHitPx(double value) {
    if ((_blockTopHitPx - value).abs() <= 0.1) return;
    _blockTopHitPx = value;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (_blockTopHitPx > 0.5 && position.dy < _blockTopHitPx) {
      return false;
    }
    return super.hitTestChildren(result, position: position);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) {
      layer = null;
      return;
    }
    if (_clipTopPx <= 0.5 || size.height <= _clipTopPx) {
      layer = null;
      super.paint(context, offset);
      return;
    }
    final clipRect = Rect.fromLTRB(0, _clipTopPx, size.width, size.height);
    layer = context.pushClipRect(
      needsCompositing,
      offset,
      clipRect,
      super.paint,
      oldLayer: layer is ClipRectLayer ? layer as ClipRectLayer : null,
    );
  }
}

/// 顶边同源壁纸羽化带：将全窗尺寸的只读壁纸镜像按本节点相对壁纸宿主的精确偏移量平移，
/// 裁切至顶部 `fadeEndPx` 窄条后施加 `BlendMode.dstIn`（上不透明 → 下透明）渐变遮罩。
class _DesktopBackdropTopVeil extends SingleChildRenderObjectWidget {
  const _DesktopBackdropTopVeil({
    required this.scope,
    required this.fadeStartPx,
    required this.fadeSpanPx,
    required this.strength,
    required this.viewportSize,
    required super.child,
  });

  final DesktopBackdropMirrorScope scope;
  final double fadeStartPx;
  final double fadeSpanPx;
  final double strength;
  final Size viewportSize;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderDesktopBackdropTopVeil(
        scope: scope,
        fadeStartPx: fadeStartPx,
        fadeSpanPx: fadeSpanPx,
        strength: strength,
        viewportSize: viewportSize,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderDesktopBackdropTopVeil renderObject,
  ) {
    renderObject
      ..scope = scope
      ..fadeStartPx = fadeStartPx
      ..fadeSpanPx = fadeSpanPx
      ..strength = strength
      ..viewportSize = viewportSize;
  }
}

class _RenderDesktopBackdropTopVeil extends RenderProxyBox {
  _RenderDesktopBackdropTopVeil({
    required DesktopBackdropMirrorScope scope,
    required double fadeStartPx,
    required double fadeSpanPx,
    required double strength,
    required Size viewportSize,
  }) : _scope = scope,
       _fadeStartPx = fadeStartPx,
       _fadeSpanPx = fadeSpanPx,
       _strength = strength,
       _viewportSize = viewportSize;

  DesktopBackdropMirrorScope _scope;
  double _fadeStartPx;
  double _fadeSpanPx;
  double _strength;
  Size _viewportSize;

  ui.Shader? _cachedShader;
  Size? _cachedShaderSize;
  double? _cachedShaderStart;
  double? _cachedShaderSpan;
  double? _cachedShaderStrength;
  final LayerHandle<ClipRectLayer> _clipLayer = LayerHandle<ClipRectLayer>();

  set scope(DesktopBackdropMirrorScope value) {
    if (_scope == value) return;
    _scope = value;
    markNeedsLayout();
  }

  set fadeStartPx(double value) {
    if (_fadeStartPx == value) return;
    _fadeStartPx = value;
    _cachedShader = null;
    markNeedsPaint();
  }

  set fadeSpanPx(double value) {
    if (_fadeSpanPx == value) return;
    _fadeSpanPx = value;
    _cachedShader = null;
    markNeedsPaint();
  }

  set strength(double value) {
    if ((_strength - value).abs() <= 0.002) return;
    _strength = value;
    _cachedShader = null;
    markNeedsPaint();
  }

  set viewportSize(Size value) {
    if (_viewportSize == value) return;
    _viewportSize = value;
    markNeedsLayout();
  }

  @override
  bool get alwaysNeedsCompositing => child != null && _strength > 0.005;

  @override
  void performLayout() {
    size = constraints.biggest;
    final targetChild = child;
    if (targetChild == null) return;
    final cachedHostSize = _scope.hostSize;
    final hostSize =
        cachedHostSize != null && !cachedHostSize.isEmpty
            ? cachedHostSize
            : (_viewportSize.isEmpty ? size : _viewportSize);
    targetChild.layout(BoxConstraints.tight(hostSize), parentUsesSize: false);
  }

  ui.Shader _resolveInverseShader(Size bandSize) {
    final cached = _cachedShader;
    if (cached != null &&
        _cachedShaderSize == bandSize &&
        _cachedShaderStart == _fadeStartPx &&
        _cachedShaderSpan == _fadeSpanPx &&
        _cachedShaderStrength == _strength) {
      return cached;
    }
    final h = bandSize.height;
    final topColor = Colors.black.withValues(alpha: _strength);
    final rect = Offset.zero & bandSize;
    final ui.Shader shader;
    if (_fadeStartPx > 0.5 && h > 0) {
      final startStop = (_fadeStartPx / h).clamp(0.0, 0.95);
      shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[topColor, topColor, Colors.transparent],
        stops: <double>[0.0, startStop, 1.0],
      ).createShader(rect);
    } else {
      shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[topColor, Colors.transparent],
        stops: const <double>[0.0, 1.0],
      ).createShader(rect);
    }
    _cachedShader = shader;
    _cachedShaderSize = bandSize;
    _cachedShaderStart = _fadeStartPx;
    _cachedShaderSpan = _fadeSpanPx;
    _cachedShaderStrength = _strength;
    return shader;
  }

  @override
  void dispose() {
    _clipLayer.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final targetChild = child;
    if (targetChild == null || _strength <= 0.005 || size.isEmpty) {
      _clipLayer.layer = null;
      layer = null;
      return;
    }
    final hostBox = _scope.hostBox;
    if (hostBox == null) {
      _clipLayer.layer = null;
      layer = null;
      return;
    }
    // 动态计算本窄带左上角相对壁纸宿主的精确偏移，保证侧栏伸缩与窗口缩放全程零错位。
    final delta = localToGlobal(Offset.zero, ancestor: hostBox);
    final bandBounds = Offset.zero & size;
    final shader = _resolveInverseShader(size);

    final maskLayer =
        layer is ShaderMaskLayer
            ? layer! as ShaderMaskLayer
            : ShaderMaskLayer();
    maskLayer
      ..shader = shader
      ..maskRect = bandBounds.shift(offset)
      ..blendMode = BlendMode.dstIn;
    layer = maskLayer;

    context.pushLayer(
      maskLayer,
      (innerContext, innerOffset) {
        _clipLayer.layer = innerContext.pushClipRect(
          true,
          innerOffset,
          bandBounds,
          (clippedContext, clippedOffset) {
            clippedContext.paintChild(targetChild, clippedOffset - delta);
          },
          clipBehavior: Clip.hardEdge,
          oldLayer: _clipLayer.layer,
        );
      },
      offset,
      childPaintBounds: bandBounds,
    );
  }
}

class _DesktopTopFadeMask extends SingleChildRenderObjectWidget {
  const _DesktopTopFadeMask({
    required this.fadeStartPx,
    required this.fadeSpanPx,
    required this.strength,
    required this.clipOnly,
    required super.child,
  });

  final double fadeStartPx;
  final double fadeSpanPx;
  final double strength;
  final bool clipOnly;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderDesktopTopFadeMask(
      fadeStartPx: fadeStartPx,
      fadeSpanPx: fadeSpanPx,
      strength: strength,
      clipOnly: clipOnly,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderDesktopTopFadeMask renderObject,
  ) {
    renderObject
      ..fadeStartPx = fadeStartPx
      ..fadeSpanPx = fadeSpanPx
      ..strength = strength
      ..clipOnly = clipOnly;
  }
}

class _RenderDesktopTopFadeMask extends RenderProxyBox {
  _RenderDesktopTopFadeMask({
    required double fadeStartPx,
    required double fadeSpanPx,
    required double strength,
    required bool clipOnly,
  }) : _fadeStartPx = fadeStartPx,
       _fadeSpanPx = fadeSpanPx,
       _strength = strength,
       _clipOnly = clipOnly;

  double _fadeStartPx;
  double _fadeSpanPx;
  double _strength;
  bool _clipOnly;
  ui.Shader? _cachedShader;
  Size? _cachedShaderSize;
  double? _cachedShaderStart;
  double? _cachedShaderSpan;
  double? _cachedShaderStrength;
  bool _cachedShaderTrimmedTop = false;
  final LayerHandle<ClipRectLayer> _innerClipLayer =
      LayerHandle<ClipRectLayer>();

  set fadeStartPx(double value) {
    if (_fadeStartPx == value) return;
    _fadeStartPx = value;
    _cachedShader = null;
    markNeedsPaint();
  }

  set fadeSpanPx(double value) {
    if (_fadeSpanPx == value) return;
    _fadeSpanPx = value;
    _cachedShader = null;
    markNeedsPaint();
  }

  set strength(double value) {
    if ((_strength - value).abs() <= 0.002) return;
    final hadLayer = _needsShaderMask;
    _strength = value;
    final needsLayer = _needsShaderMask;
    _cachedShader = null;
    if (hadLayer != needsLayer) {
      markNeedsCompositingBitsUpdate();
    }
    markNeedsPaint();
  }

  set clipOnly(bool value) {
    if (_clipOnly == value) return;
    final hadLayer = _needsShaderMask;
    _clipOnly = value;
    final needsLayer = _needsShaderMask;
    if (hadLayer != needsLayer) {
      markNeedsCompositingBitsUpdate();
    }
    markNeedsPaint();
  }

  bool get _needsShaderMask => !_clipOnly && _strength > 0.005;

  @override
  bool get alwaysNeedsCompositing => child != null && _needsShaderMask;

  ui.Shader _resolveShader(Rect rect, {required bool trimmedTop}) {
    final cached = _cachedShader;
    if (cached != null &&
        _cachedShaderSize == rect.size &&
        _cachedShaderStart == _fadeStartPx &&
        _cachedShaderSpan == _fadeSpanPx &&
        _cachedShaderStrength == _strength &&
        _cachedShaderTrimmedTop == trimmedTop) {
      return cached;
    }
    final h = rect.height;
    final ui.Shader shader;
    if (trimmedTop) {
      final end = (_fadeSpanPx / h).clamp(0.005, 0.60);
      shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const <Color>[Colors.transparent, Colors.black, Colors.black],
        stops: <double>[0.0, end, 1.0],
      ).createShader(rect);
    } else {
      final fadeEndPx = _fadeStartPx + _fadeSpanPx;
      final start = (_fadeStartPx / h).clamp(0.0, 0.45);
      final end = (fadeEndPx / h).clamp(start + 0.005, 0.60);
      final topMask = Colors.black.withValues(alpha: 1.0 - _strength);
      shader = (_fadeStartPx > 0.5
              ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[topMask, topMask, Colors.black, Colors.black],
                stops: <double>[0.0, start, end, 1.0],
              )
              : LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[topMask, Colors.black, Colors.black],
                stops: <double>[0.0, end, 1.0],
              ))
          .createShader(rect);
    }
    _cachedShader = shader;
    _cachedShaderSize = rect.size;
    _cachedShaderStart = _fadeStartPx;
    _cachedShaderSpan = _fadeSpanPx;
    _cachedShaderStrength = _strength;
    _cachedShaderTrimmedTop = trimmedTop;
    return shader;
  }

  @override
  void dispose() {
    _innerClipLayer.layer = null;
    super.dispose();
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    // 滚入固定顶栏下方的隐身区域（alpha=0）不得接收点击，防止穿透误触背后不可见卡片。
    if (_strength > 0.005 && _fadeStartPx > 0.5 && position.dy < _fadeStartPx) {
      return false;
    }
    return super.hitTestChildren(result, position: position);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) {
      _innerClipLayer.layer = null;
      layer = null;
      return;
    }
    if (_strength <= 0.005 ||
        (_fadeStartPx <= 0 && _fadeSpanPx <= 0) ||
        size.height <= 0) {
      _innerClipLayer.layer = null;
      layer = null;
      super.paint(context, offset);
      return;
    }
    if (_clipOnly) {
      _innerClipLayer.layer = null;
      if (_fadeStartPx <= 0) {
        layer = null;
        super.paint(context, offset);
        return;
      }
      final clipTop = _fadeStartPx.clamp(0.0, size.height);
      final clipRect = Rect.fromLTRB(0, clipTop, size.width, size.height);
      layer = context.pushClipRect(
        needsCompositing,
        offset,
        clipRect,
        super.paint,
        oldLayer: layer is ClipRectLayer ? layer as ClipRectLayer : null,
      );
      return;
    }
    // 满额羽化且顶部存在完全透明的吸顶页头带时，先用内层 ClipRect 裁去 0..fadeStartPx，
    // 再把 ShaderMaskLayer.maskRect 收缩到 fadeStartPx..height，既彻底杜绝标题透底，
    // 又省掉顶部全透明区域的离屏光栅化面积，且根节点仍保持单个 ShaderMaskLayer。
    final trimTop =
        _strength >= 0.995 && _fadeStartPx > 0.5 && _fadeStartPx < size.height;
    final maskTop = trimTop ? _fadeStartPx.floorToDouble() : 0.0;
    final visibleBounds = Rect.fromLTWH(
      0,
      maskTop,
      size.width,
      size.height - maskTop,
    );
    final shader = _resolveShader(
      Offset.zero & visibleBounds.size,
      trimmedTop: trimTop,
    );

    final maskLayer =
        layer is ShaderMaskLayer
            ? layer! as ShaderMaskLayer
            : ShaderMaskLayer();
    maskLayer
      ..shader = shader
      ..maskRect = visibleBounds.shift(offset)
      ..blendMode = BlendMode.dstIn;
    layer = maskLayer;
    if (!trimTop) {
      _innerClipLayer.layer = null;
      context.pushLayer(
        maskLayer,
        super.paint,
        offset,
        childPaintBounds: visibleBounds,
      );
      return;
    }
    context.pushLayer(
      maskLayer,
      (innerContext, innerOffset) {
        _innerClipLayer.layer = innerContext.pushClipRect(
          true,
          innerOffset,
          visibleBounds,
          super.paint,
          clipBehavior: Clip.hardEdge,
          oldLayer: _innerClipLayer.layer,
        );
      },
      offset,
      childPaintBounds: visibleBounds,
    );
  }
}
