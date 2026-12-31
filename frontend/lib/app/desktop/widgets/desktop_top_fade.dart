import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';

/// 桌面端滚动内容顶部羽化遮罩（对齐移动端 [MobileContentTopFade]）。
///
/// - **开启壁纸（无论 Glass 还是 Solid）**：通过自绘 [RenderProxyBox] +
///   [ShaderMaskLayer]（`BlendMode.dstIn`）在滚动与静止全程将内容在页头下缘平滑消融为透明，
///   底层动态壁纸 100% 连续无切割、彻底消除滚动中羽化消失及生硬横条裁切；
///   当 [strength] 归零时直接 `super.paint` 零离屏开销、**不切换子树拓扑**，
///   彻底杜绝向上回滚接近顶部时因重挂滚动视图导致的跳动错位。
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

  /// 无壁纸纯色画布或卡片内部滚动时的顶部淡出底色；为空时默认采用 `skin.bg`。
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
    // 仅低性能模式退化为顶部裁切；Solid 实底材质 + 壁纸态仍保留连续 ShaderMaskLayer 羽化，
    // 避免滚动开始/结束反复切换合成层导致羽化突然消失或硬切闪烁。
    return _DesktopTopFadeMask(
      fadeStartPx: fadeStartPx,
      fadeSpanPx: fadeSpanPx,
      strength: active ? t : 0.0,
      clipOnly: clipOnly,
      child: child,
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
