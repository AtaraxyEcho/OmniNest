import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/video_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/utils/platform_helper.dart';

/// 片尾自动连播提示卡：倒计时结束前可改成立即播放或取消。
class MoviePlayerAutoplayNotice extends StatelessWidget {
  const MoviePlayerAutoplayNotice({
    required this.episodeTitle,
    required this.secondsLeft,
    required this.onPlayNow,
    required this.onCancel,
    super.key,
  });

  final String episodeTitle;
  final int secondsLeft;
  final VoidCallback onPlayNow;
  final VoidCallback onCancel;

  static const Duration countdown = Duration(seconds: 5);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final size = MediaQuery.sizeOf(context);
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final compact = isMobilePlatform || size.width < 600;
    final maxWidth = math.min(
      math.max(200.0, size.width - 32.0),
      math.max(240.0, size.width * 0.42),
    );
    final darkEnv = context.env;
    return Positioned(
      right: compact ? 16 : 24,
      bottom: bottomInset + (compact ? 124 : 96),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Material(
          color: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: context.videoColors.playerPanelSurface.withValues(
                alpha: 0.94,
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.videoAutoplayCountdown(secondsLeft),
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: AppTypography.labelMedium,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  episodeTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: AppTypography.bodyMedium,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    FilledButton(
                      onPressed: onPlayNow,
                      style: FilledButton.styleFrom(
                        backgroundColor: darkEnv.accent,
                        foregroundColor: darkEnv.onAccentDeep,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      child: Text(l10n.videoHeroWatchNow),
                    ),
                    TextButton(
                      onPressed: onCancel,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white.withValues(alpha: 0.88),
                        visualDensity: VisualDensity.compact,
                      ),
                      child: Text(l10n.coreCancel),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
