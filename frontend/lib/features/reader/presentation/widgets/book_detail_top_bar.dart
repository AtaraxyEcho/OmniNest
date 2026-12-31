import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/tablet_topbar.dart';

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
    this.barProgress,
    this.titleProgress,
    this.backTooltip,
    super.key,
  });

  final String title;
  final bool solid;

  /// 顶栏背景/模糊连续进度（`0..1`）；缺省时按 [solid] 驱动。
  final double? barProgress;

  /// 居中书名淡入上移连续进度（`0..1`）；缺省时按 [solid] 驱动。
  final double? titleProgress;
  final VoidCallback onBack;
  final VoidCallback? onEdit;
  final String? backTooltip;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final size = MediaQuery.sizeOf(context);
    final wide = size.shortestSide >= 700;
    final sidePadding = wide ? (size.width * 0.036).clamp(24.0, 44.0) : 14.0;
    final titleText = Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: TextStyle(
        color: env.ink,
        fontFamily: wide ? AppTypography.serifFamily : null,
        fontFamilyFallback: wide ? AppTypography.serifFamilyFallback : null,
        fontSize: wide ? AppTypography.loginOtpDigit : AppTypography.bodyMedium,
        fontWeight: wide ? FontWeight.w400 : FontWeight.w600,
      ),
    );
    final Widget titleWidget;
    final directTitle = titleProgress;
    if (directTitle != null) {
      final t = directTitle.clamp(0.0, 1.0);
      final opacity = Curves.easeOut.transform(t);
      final dy =
          MotionToken.prefersReduced(context)
              ? 0.0
              : (1.0 - Curves.easeOutCubic.transform(t)) * 6.0;
      titleWidget = Opacity(
        opacity: opacity,
        alwaysIncludeSemantics: true,
        child: Transform.translate(offset: Offset(0, dy), child: titleText),
      );
    } else {
      titleWidget = AnimatedOpacity(
        opacity: solid ? 1 : 0,
        alwaysIncludeSemantics: true,
        duration: MotionToken.reduced(context, MotionToken.fast),
        curve: Curves.easeOutCubic,
        child: titleText,
      );
    }
    final bar = SafeArea(
      bottom: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(sidePadding, 14, sidePadding, 8),
        child: Row(
          children: [
            if (wide)
              TabletTopbarActionButton(
                tooltip:
                    backTooltip ??
                    MaterialLocalizations.of(context).backButtonTooltip,
                icon: OmniIcons.chevronLeft,
                iconSize: 20,
                onTap: onBack,
              )
            else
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
                child: titleWidget,
              ),
            ),
            if (onEdit != null)
              if (wide)
                TabletTopbarActionButton(
                  tooltip: AppLocalizations.of(context).readerDetailEditMeta,
                  icon: OmniIcons.edit,
                  onTap: onEdit!,
                )
              else
                MobileGlassIconButton(
                  tooltip: AppLocalizations.of(context).readerDetailEditMeta,
                  vector: OmniIcons.edit,
                  onPressed: onEdit!,
                )
            else
              SizedBox(width: wide ? 42 : 40),
          ],
        ),
      ),
    );
    return MobileScrolledBarChrome(
      scrolled: solid,
      scrollProgress: barProgress,
      child: bar,
    );
  }
}
