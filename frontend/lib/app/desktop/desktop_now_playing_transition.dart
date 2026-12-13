import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';

/// 播放条封面（`.pb-art`）与沉浸播放页唱片（`.platter`）的共享元素坐标登记表，
/// 对应样例 `motion.css:42-44` `::view-transition-group(np-art)`（600ms `var(--ease)`）。
class DesktopNowPlayingArtTransition {
  DesktopNowPlayingArtTransition._();

  static final GlobalKey _playerBarArtKey = GlobalKey(
    debugLabel: 'desktop-np-source-art',
  );
  static Rect? _cachedSourceRect;
  static String? _cachedArtUrl;

  static GlobalKey get sourceKey => _playerBarArtKey;

  /// 记录打开沉浸页前播放条封面的屏幕矩形与图片地址。
  static void captureSource({String? artUrl}) {
    _cachedArtUrl = artUrl;
    final box =
        _playerBarArtKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize) {
      _cachedSourceRect = null;
      return;
    }
    final topLeft = box.localToGlobal(Offset.zero);
    _cachedSourceRect = topLeft & box.size;
  }

  static Rect? get sourceRect => _cachedSourceRect;
  static String? get artUrl => _cachedArtUrl;

  static void clear() {
    _cachedSourceRect = null;
    _cachedArtUrl = null;
  }
}

/// 沉浸播放页入/退场共享元素过渡包装器：
/// 当记录到有效的播放条封面起点时，在 600ms 内沿 `DesktopMotion.ease`
/// 叠画封面由 `52×52 (r10)` 飞向左侧唱盘区域，并在末段自然交接给真实唱盘。
class DesktopNowPlayingTransitionWrapper extends StatelessWidget {
  const DesktopNowPlayingTransitionWrapper({
    required this.animation,
    required this.child,
    super.key,
  });

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final sourceRect = DesktopNowPlayingArtTransition.sourceRect;
    final curved = CurvedAnimation(
      parent: animation,
      curve: DesktopMotion.ease,
      reverseCurve: DesktopMotion.ease.flipped,
    );

    final pageLayer = FadeTransition(
      opacity: curved,
      alwaysIncludeSemantics: true,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.06),
          end: Offset.zero,
        ).animate(curved),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.97, end: 1.0).animate(curved),
          child: child,
        ),
      ),
    );

    if (sourceRect == null) {
      return pageLayer;
    }

    return AnimatedBuilder(
      animation: curved,
      child: pageLayer,
      builder: (context, builtPage) {
        final t = curved.value.clamp(0.0, 1.0);
        if (t <= 0.001 || t >= 0.999) {
          return builtPage!;
        }
        final size = MediaQuery.sizeOf(context);
        // 目标区域近似对应 `.platter` 在宽屏双栏左半的中心落点。
        final platterSide = (size.height * 0.44).clamp(240.0, 440.0);
        final targetCenter =
            size.width <= 1000
                ? Offset(size.width * 0.5, size.height * 0.34)
                : Offset(size.width * 0.28, size.height * 0.46);
        final targetRect = Rect.fromCenter(
          center: targetCenter,
          width: platterSide,
          height: platterSide,
        );
        final rect = Rect.lerp(sourceRect, targetRect, t)!;
        final radius = 10 + (rect.width / 2 - 10) * t;
        final artUrl = DesktopNowPlayingArtTransition.artUrl;
        final ghostOpacity = (t < 0.78 ? 1.0 : (1.0 - (t - 0.78) / 0.22)).clamp(
          0.0,
          1.0,
        );
        final vinylSpin = t * math.pi * 0.45;
        final labelScale = 1.0 - 0.65 * t;

        return Stack(
          fit: StackFit.expand,
          children: [
            builtPage!,
            if (ghostOpacity > 0.01)
              Positioned.fromRect(
                rect: rect,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: ghostOpacity,
                    alwaysIncludeSemantics: true,
                    child: Transform.rotate(
                      angle: vinylSpin,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(radius),
                          gradient: RadialGradient(
                            colors: [
                              const Color(0xFF181A1D),
                              const Color(0xFF0A0B0D),
                              const Color(0xFF15171A),
                              const Color(0xFF08090B),
                            ],
                            stops: const [0.0, 0.45, 0.72, 1.0],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.55),
                              blurRadius: 36,
                              offset: const Offset(0, 18),
                              spreadRadius: -8,
                            ),
                          ],
                        ),
                        child: Center(
                          child: FractionallySizedBox(
                            widthFactor: labelScale.clamp(0.32, 1.0),
                            heightFactor: labelScale.clamp(0.32, 1.0),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(radius),
                              child: DesktopCover(
                                url: artUrl,
                                kind: DesktopCoverKind.music,
                                fallbackIcon: DesktopIcons.music,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
