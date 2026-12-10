import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';

/// 详情页顶栏（原型 `.rd-top`）：返回 + 滚动后淡入的标题 + 编辑。
///
/// 标题在正文滚过封面前完全透明，滚过之后与实底模糊一起出现：
/// 读者在首屏看到的是完整书名，不需要一条重复的标题压在上面。
class BookDetailTopBar extends StatelessWidget {
  const BookDetailTopBar({
    required this.title,
    required this.solid,
    required this.onBack,
    required this.onEdit,
    this.backTooltip,
    super.key,
  });

  final String title;
  final bool solid;
  final VoidCallback onBack;
  final VoidCallback onEdit;
  final String? backTooltip;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final sidePadding = wide ? 28.0 : 14.0;
    final bar = SafeArea(
      bottom: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(sidePadding, 14, sidePadding, 8),
        child: Row(
          children: [
            MobileGlassIconButton(
              tooltip:
                  backTooltip ??
                  MaterialLocalizations.of(context).backButtonTooltip,
              vector: OmniIcons.chevronLeft,
              onPressed: onBack,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: AnimatedOpacity(
                  opacity: solid ? 1 : 0,
                  alwaysIncludeSemantics: true,
                  duration: MotionToken.reduced(context, MotionToken.fast),
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: env.ink,
                      fontSize: AppTypography.bodyMedium,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
            MobileGlassIconButton(
              tooltip: AppLocalizations.of(context).readerDetailEditMeta,
              vector: OmniIcons.edit,
              onPressed: onEdit,
            ),
          ],
        ),
      ),
    );
    // 滚过封面后进入吸顶态：经 MobileScrolledBarChrome 300ms 平滑过渡毛玻璃或实底。
    return MobileScrolledBarChrome(scrolled: solid, child: bar);
  }
}
