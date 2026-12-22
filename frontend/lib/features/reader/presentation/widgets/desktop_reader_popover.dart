import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/animated_switcher_semantics.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_reading_palette.dart';

/// 桌面端右侧毛玻璃悬浮抽屉（v5：让出顶栏 64px 热区支持一步无缝切换 + 常驻外壳平滑过渡）。
class DesktopReaderPopover extends StatelessWidget {
  const DesktopReaderPopover({
    required this.width,
    required this.eyebrow,
    required this.onDismissOutside,
    required this.child,
    this.alignLeft = false,
    super.key,
  });

  final bool alignLeft;
  final double width;
  final String eyebrow;
  final VoidCallback onDismissOutside;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final viewport = MediaQuery.sizeOf(context);
    final effectiveWidth = math.min(
      math.max(width, 360.0),
      viewport.width * 0.92,
    );
    final widthDur = MotionToken.reduced(
      context,
      const Duration(milliseconds: 200),
    );
    final sheetRadius =
        alignLeft
            ? const BorderRadius.only(topRight: Radius.circular(18))
            : const BorderRadius.only(topLeft: Radius.circular(18));

    final scrimColor = Colors.black.withValues(alpha: 0.34);

    return Stack(
      fit: StackFit.expand,
      children: [
        // 顶部 64px 同步铺设非拦截暗纱，消除顶栏下方出现未遮盖亮条的视觉断层，
        // 同时保持顶栏按钮可一步点击切换抽屉。
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 64,
          child: IgnorePointer(child: ColoredBox(color: scrimColor)),
        ),
        // 外部点击关闭遮罩从 top: 64 开始，让出顶部 64px 顶栏热区，同时与顶部暗纱无缝衔接。
        Positioned(
          top: 64,
          left: 0,
          right: 0,
          bottom: 0,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onDismissOutside,
            child: ColoredBox(color: scrimColor),
          ),
        ),
        Positioned(
          top: 64,
          bottom: 0,
          left: alignLeft ? 0 : null,
          right: alignLeft ? null : 0,
          child: AnimatedContainer(
            duration: widthDur,
            curve: const Cubic(0.22, 1.0, 0.36, 1.0),
            width: effectiveWidth,
            decoration: BoxDecoration(
              borderRadius: sheetRadius,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.52),
                  blurRadius: 44,
                  offset: Offset(alignLeft ? 10 : -10, 0),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: sheetRadius,
              child: Builder(
                builder: (context) {
                  final disablesBlur = LowPerfScope.disablesBlur(context);
                  final surface = Material(
                    color:
                        disablesBlur
                            ? ReaderReadingPalette.desktopPopoverGlass
                            : ReaderReadingPalette.desktopPopoverGlass
                                .withValues(alpha: 0.96),
                    shape: RoundedRectangleBorder(
                      borderRadius: sheetRadius,
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                    ),
                    child: ReaderPanelSurfaceScope(
                      darkGlass: true,
                      child: Theme(
                        data: Theme.of(context).copyWith(
                          brightness: Brightness.dark,
                          colorScheme: Theme.of(context).colorScheme.copyWith(
                            brightness: Brightness.dark,
                            onSurface:
                                ReaderReadingPalette.desktopPopoverOnSurface,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                14,
                                10,
                                10,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: AnimatedSwitcher(
                                      duration: MotionToken.reduced(
                                        context,
                                        const Duration(milliseconds: 140),
                                      ),
                                      layoutBuilder:
                                          (current, previous) =>
                                              excludeExitingSemanticsStack(
                                                current,
                                                previous,
                                                alignment: Alignment.centerLeft,
                                              ),
                                      transitionBuilder:
                                          semanticsSafeFadeTransition,
                                      child: Text(
                                        eyebrow,
                                        key: ValueKey(eyebrow),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: Colors.white.withValues(
                                            alpha: 0.78,
                                          ),
                                          fontSize: AppTypography.bodyLarge,
                                          fontWeight: FontWeight.w600,
                                          letterSpacing: 0.6,
                                        ),
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: onDismissOutside,
                                    visualDensity: VisualDensity.compact,
                                    splashRadius: 16,
                                    icon: Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                      color: Colors.white.withValues(
                                        alpha: 0.68,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Divider(
                              height: 1,
                              thickness: 1,
                              color: Colors.white.withValues(alpha: 0.09),
                            ),
                            Flexible(
                              child: AnimatedSwitcher(
                                duration: MotionToken.reduced(
                                  context,
                                  const Duration(milliseconds: 150),
                                ),
                                switchInCurve: Curves.easeOutCubic,
                                switchOutCurve: Curves.easeInCubic,
                                layoutBuilder: excludeExitingSemanticsStack,
                                transitionBuilder: semanticsSafeFadeTransition,
                                child: child,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                  if (disablesBlur) {
                    return surface;
                  }
                  return BackdropFilter(
                    filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                    child: surface,
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}
