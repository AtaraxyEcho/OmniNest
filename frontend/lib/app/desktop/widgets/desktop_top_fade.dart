import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';

/// 桌面端滚动内容顶部羽化遮罩（对齐移动端 [MobileContentTopFade]）。
///
/// - **开启壁纸（无论 Glass 还是 Solid）**：通过自绘 [RenderProxyBox] +
///   [ShaderMaskLayer]（`BlendMode.dstIn`）将滚动内容在页头下缘平滑消融为透明，
///   底层动态壁纸 100% 连续无切割、彻底消除 Solid 模式下生硬的纯色横条遮挡；
///   并且当 [strength] 归零时直接 `super.paint` 零离屏开销、**不切换子树拓扑**，
///   彻底杜绝向上回滚接近顶部时因重挂 `CustomScrollView` 导致的跳动错位。
/// - **无壁纸纯色画布**：保持固定 `Stack` 拓扑（子滚动视图始终在索引 0），
///   顶部仅在滚离零点后按 [strength] 渐显 `skin.bg → 透明` 柔顺遮罩。
class DesktopContentTopFade extends StatelessWidget {
  const DesktopContentTopFade({
    required this.child,
    required this.fadeStartPx,
    this.fadeSpanPx = 26.0,
    this.strength = 1.0,
    this.enabled = true,
    super.key,
  });

  final Widget child;
  final double fadeStartPx;
  final double fadeSpanPx;

  /// 羽化强度（`0.0` = 完全关闭，首屏零遮挡；`1.0` = 全额羽化）。
  final double strength;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final t = strength.clamp(0.0, 1.0);
    final active = enabled && fadeStartPx > 0 && t > 0.005;
    final fadeEndPx = fadeStartPx + fadeSpanPx;
    final backdropActive = DesktopShellScope.isBackdropActive(context);

    if (!backdropActive) {
      final bg = DesktopSkin.of(context).bg;
      final startStop =
          fadeEndPx <= 0 ? 0.0 : (fadeStartPx / fadeEndPx).clamp(0.0, 0.90);
      return Stack(
        fit: StackFit.expand,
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
                      stops: <double>[0.0, startStop, 1.0],
                      colors: <Color>[
                        bg.withValues(alpha: t),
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

    return _DesktopTopFadeMask(
      fadeStartPx: fadeStartPx,
      fadeSpanPx: fadeSpanPx,
      strength: active ? t : 0.0,
      child: child,
    );
  }
}

class _DesktopTopFadeMask extends SingleChildRenderObjectWidget {
  const _DesktopTopFadeMask({
    required this.fadeStartPx,
    required this.fadeSpanPx,
    required this.strength,
    required super.child,
  });

  final double fadeStartPx;
  final double fadeSpanPx;
  final double strength;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderDesktopTopFadeMask(
      fadeStartPx: fadeStartPx,
      fadeSpanPx: fadeSpanPx,
      strength: strength,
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
      ..strength = strength;
  }
}

class _RenderDesktopTopFadeMask extends RenderProxyBox {
  _RenderDesktopTopFadeMask({
    required double fadeStartPx,
    required double fadeSpanPx,
    required double strength,
  }) : _fadeStartPx = fadeStartPx,
       _fadeSpanPx = fadeSpanPx,
       _strength = strength;

  double _fadeStartPx;
  double _fadeSpanPx;
  double _strength;
  ui.Shader? _cachedShader;
  Size? _cachedShaderSize;
  double? _cachedShaderStart;
  double? _cachedShaderSpan;
  double? _cachedShaderStrength;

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
    final hadLayer = _strength > 0.005;
    final needsLayer = value > 0.005;
    _strength = value;
    _cachedShader = null;
    if (hadLayer != needsLayer) {
      markNeedsCompositingBitsUpdate();
    }
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => child != null && _strength > 0.005;

  ui.Shader _resolveShader(Rect rect) {
    final cached = _cachedShader;
    if (cached != null &&
        _cachedShaderSize == rect.size &&
        _cachedShaderStart == _fadeStartPx &&
        _cachedShaderSpan == _fadeSpanPx &&
        _cachedShaderStrength == _strength) {
      return cached;
    }
    final h = rect.height;
    final fadeEndPx = _fadeStartPx + _fadeSpanPx;
    final start = (_fadeStartPx / h).clamp(0.0, 0.45);
    final end = (fadeEndPx / h).clamp(start + 0.01, 0.60);
    final topMask = Colors.black.withValues(alpha: 1.0 - _strength);
    final shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: <Color>[topMask, topMask, Colors.black, Colors.black],
      stops: <double>[0.0, start, end, 1.0],
    ).createShader(rect);
    _cachedShader = shader;
    _cachedShaderSize = rect.size;
    _cachedShaderStart = _fadeStartPx;
    _cachedShaderSpan = _fadeSpanPx;
    _cachedShaderStrength = _strength;
    return shader;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) {
      layer = null;
      return;
    }
    if (_strength <= 0.005 || _fadeStartPx <= 0 || size.height <= 0) {
      layer = null;
      super.paint(context, offset);
      return;
    }
    final rect = Offset.zero & size;
    final shader = _resolveShader(rect);

    final maskLayer = (layer as ShaderMaskLayer?) ?? ShaderMaskLayer();
    maskLayer
      ..shader = shader
      ..maskRect = offset & size
      ..blendMode = BlendMode.dstIn;
    layer = maskLayer;
    context.pushLayer(maskLayer, super.paint, offset, childPaintBounds: rect);
  }
}
