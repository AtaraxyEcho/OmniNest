import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/video/presentation/theme/movie_redesign_theme.dart';

/// 新版分区标题：衬线中文主标题 + 英文辅助小字 + 条目计数 + 副标题 + 底部分隔线。
class MovieRedesignSectionHeader extends StatelessWidget {
  const MovieRedesignSectionHeader({
    required this.title,
    this.subtitleEn,
    this.count,
    this.subtitle,
    super.key,
  });

  final String title;

  /// 标题右侧的英文辅助标注。
  final String? subtitleEn;

  /// 条目计数，为空时不显示。
  final int? count;

  /// 分区副标题。
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final palette = context.movieRedesign;
    final text = context.movieRedesignText;
    final l10n = AppLocalizations.of(context);
    final desktopHosted = DesktopShellScope.isHosted(context);
    final canvasTone = desktopHosted ? DesktopCanvasTextTone.of(context) : null;
    final titleColor = canvasTone?.text;
    final mutedColor = canvasTone?.text3 ?? palette.mutedForeground;
    final borderColor = canvasTone?.hairline ?? palette.border;
    final shadows = canvasTone?.textShadows;
    // 对应原型 text-2xl sm:text-3xl 的响应式标题字号。
    final atSm = movieRedesignAtSm(MediaQuery.sizeOf(context).width);
    final titleSize = atSm ? 30.0 : 24.0;
    final secondarySize = atSm ? 14.0 : 12.0;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  title,
                  style: text
                      .display(size: titleSize, color: titleColor)
                      .copyWith(shadows: shadows),
                  maxLines: 1,
                ),
              ),
              if (subtitleEn != null) ...[
                const SizedBox(width: 10),
                Text(
                  subtitleEn!,
                  style: text
                      .body(size: secondarySize, color: mutedColor)
                      .copyWith(shadows: shadows),
                ),
              ],
              if (count != null) ...[
                const SizedBox(width: 10),
                Text(
                  l10n.videoRedesignItemsCount(count!),
                  style: text
                      .mono(size: AppTypography.bodySmall, color: mutedColor)
                      .copyWith(shadows: shadows),
                ),
              ],
            ],
          ),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              style: text
                  .body(size: secondarySize, color: mutedColor)
                  .copyWith(shadows: shadows),
            ),
          ],
        ],
      ),
    );
  }
}
