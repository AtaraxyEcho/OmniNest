import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';

/// 样例 `HoverPreview.tsx` + `motion.css:31-40`：
/// 悬停 800ms 后淡入模拟推镜预览层（8s 缓慢推进 + 底部 3px 强调色进度条 + 右上 PREVIEW 徽标）。
class DesktopHoverPreview extends StatefulWidget {
  const DesktopHoverPreview({
    required this.active,
    required this.imageUrl,
    this.badgeLabel = 'PREVIEW',
    super.key,
  });

  final bool active;
  final String? imageUrl;
  final String badgeLabel;

  @override
  State<DesktopHoverPreview> createState() => _DesktopHoverPreviewState();
}

class _DesktopHoverPreviewState extends State<DesktopHoverPreview>
    with SingleTickerProviderStateMixin {
  Timer? _delayTimer;
  Timer? _stopTimer;
  bool _previewing = false;
  late final AnimationController _pan = AnimationController(
    vsync: this,
    duration: DesktopMotion.hoverPreviewPan,
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) {
      _scheduleStart();
    }
  }

  @override
  void didUpdateWidget(DesktopHoverPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active != oldWidget.active ||
        widget.imageUrl != oldWidget.imageUrl) {
      if (widget.active) {
        _scheduleStart();
      } else {
        _stop();
      }
    }
  }

  void _scheduleStart() {
    _delayTimer?.cancel();
    _stopTimer?.cancel();
    if (widget.imageUrl == null || widget.imageUrl!.isEmpty) {
      return;
    }
    _delayTimer = Timer(DesktopMotion.hoverPreviewDelay, () {
      if (!mounted || !widget.active) {
        return;
      }
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        return;
      }
      setState(() => _previewing = true);
      _pan.forward(from: 0);
      _stopTimer = Timer(DesktopMotion.hoverPreviewPan, _stop);
    });
  }

  void _stop() {
    _delayTimer?.cancel();
    _delayTimer = null;
    _stopTimer?.cancel();
    _stopTimer = null;
    _pan.stop();
    if (_previewing && mounted) {
      setState(() => _previewing = false);
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _stopTimer?.cancel();
    _pan.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final source = widget.imageUrl;
    if (source == null || source.isEmpty) {
      return const SizedBox.shrink();
    }
    final skin = DesktopSkin.of(context);
    return IgnorePointer(
      child: AnimatedOpacity(
        duration: DesktopMotion.of(context, DesktopMotion.hoverPreviewFade),
        curve: DesktopMotion.ease,
        opacity: _previewing ? 1 : 0,
        alwaysIncludeSemantics: true,
        child:
            _previewing
                ? RepaintBoundary(
                  child: ColoredBox(
                    color: Colors.black,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        AnimatedBuilder(
                          animation: _pan,
                          builder: (context, child) {
                            final t = Curves.easeInOut.transform(_pan.value);
                            final scale = 1.05 + 0.25 * t;
                            final dx = -0.04 * t;
                            final dy = -0.03 * t;
                            return FractionalTranslation(
                              translation: Offset(dx, dy),
                              child: Transform.scale(
                                scale: scale,
                                alignment: const Alignment(-0.4, -0.2),
                                child: child,
                              ),
                            );
                          },
                          child: DesktopCover(
                            url: source,
                            fallbackIcon: DesktopIcons.film,
                          ),
                        ),
                        Positioned(
                          top: 12,
                          right: 12,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(
                              DesktopMetrics.radiusPill,
                            ),
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                color: Colors.black.withValues(alpha: 0.50),
                                child: Text(
                                  widget.badgeLabel.toUpperCase(),
                                  style: DesktopType.eyebrow(
                                    DesktopPalette.onStage,
                                  ).copyWith(letterSpacing: 0.84),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          height: 3,
                          child: ColoredBox(
                            color: Colors.white.withValues(alpha: 0.22),
                            child: AnimatedBuilder(
                              animation: _pan,
                              builder:
                                  (context, _) => Align(
                                    alignment: Alignment.centerLeft,
                                    child: FractionallySizedBox(
                                      widthFactor: _pan.value.clamp(0.0, 1.0),
                                      child: ColoredBox(color: skin.accent),
                                    ),
                                  ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                : const SizedBox.shrink(),
      ),
    );
  }
}
