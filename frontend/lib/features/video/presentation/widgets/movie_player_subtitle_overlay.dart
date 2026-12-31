import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/feature/video_colors.dart';
import 'package:omninest/features/video/presentation/widgets/subtitle_parser.dart';

class SubtitleOverlay extends StatelessWidget {
  const SubtitleOverlay({
    required this.cues,
    required this.activeCueIndex,
    required this.controlsVisible,
    required this.isMobile,
    this.activeSubtitleText,
    this.fontScale = 1.0,
    this.textColor,
    this.backgroundOpacity,
    super.key,
  });

  final List<SubtitleCue> cues;
  final ValueNotifier<int> activeCueIndex;
  final ValueListenable<String>? activeSubtitleText;
  final bool controlsVisible;
  final bool isMobile;
  final double fontScale;
  final Color? textColor;
  final double? backgroundOpacity;

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final mobileBottom =
        controlsVisible
            ? (screenHeight * 0.22).clamp(112.0, 200.0)
            : (screenHeight * 0.09).clamp(28.0, 72.0);
    final effectiveTextColor =
        textColor ?? context.videoColors.playerControlForeground;
    final effectiveBgColor =
        backgroundOpacity != null
            ? (backgroundOpacity! <= 0.01
                ? Colors.transparent
                : Colors.black.withValues(
                  alpha: backgroundOpacity!.clamp(0.0, 0.9),
                ))
            : context.videoColors.subtitleBg;
    Widget buildCueBox(String text) {
      final hasCue = text.isNotEmpty;
      return Opacity(
        opacity: hasCue ? 1.0 : 0.0,
        alwaysIncludeSemantics: true,
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 960),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: effectiveBgColor,
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: effectiveTextColor,
                fontSize: (isMobile ? 18 : 21) * fontScale,
                fontWeight: FontWeight.w500,
                height: 1.35,
                shadows: const [
                  Shadow(
                    offset: Offset(1, 1),
                    blurRadius: 3,
                    color: Colors.black87,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return AnimatedPositioned(
      duration:
          MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      bottom: isMobile ? mobileBottom : (controlsVisible ? 106 : 28),
      left: 40,
      right: 40,
      child: IgnorePointer(
        child:
            activeSubtitleText != null
                ? ValueListenableBuilder<String>(
                  valueListenable: activeSubtitleText!,
                  builder: (context, text, _) => buildCueBox(text),
                )
                : ValueListenableBuilder<int>(
                  valueListenable: activeCueIndex,
                  builder: (context, index, _) {
                    final text =
                        (index >= 0 && index < cues.length)
                            ? cues[index].text
                            : '';
                    return buildCueBox(text);
                  },
                ),
      ),
    );
  }
}
