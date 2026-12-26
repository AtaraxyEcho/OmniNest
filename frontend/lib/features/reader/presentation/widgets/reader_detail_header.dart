import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/core/widgets/tablet_topbar.dart';

/// 空间子页固定页头（手机居中 12/600；平板对齐原型 `tablet-v2.css:3600-3644`
/// 左对齐 26px Instrument Serif 标题 + 40px 圆形返回钮）。
class ReaderDetailHeader extends StatelessWidget {
  const ReaderDetailHeader({
    required this.title,
    required this.onBack,
    this.actions = const <Widget>[],
    this.backTooltip,
    this.scrolled = false,
    this.scrollProgress,
    this.solidSurface = false,
    super.key,
  });

  final String title;
  final VoidCallback onBack;

  /// 右侧动作位（样例头部第二枚 `.icon-button`）；按出现顺序右对齐。
  final List<Widget> actions;
  final String? backTooltip;

  /// 下方内容已滚动时置 true，顶栏过渡为毛玻璃背景与底部分割线。
  final bool scrolled;

  /// 连续滚动进度（`0..1`）；传入时直接跟手插值。
  final double? scrollProgress;

  /// Solid 表面风格下禁用背景模糊，直接以实底承载顶栏（对齐 `surface.css:16-18`）。
  final bool solidSurface;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final size = MediaQuery.sizeOf(context);
    final isTablet = ResponsiveBreakpoints.isTabletViewport(size);
    final sidePad = isTablet ? (size.width * 0.04).clamp(28.0, 52.0) : 14.0;
    return MobileScrolledBarChrome(
      scrolled: scrolled,
      scrollProgress: scrollProgress,
      solidOverride: solidSurface,
      child: SafeArea(
        bottom: false,
        child: Container(
          height: isTablet ? 64 : 56,
          padding: EdgeInsets.symmetric(horizontal: sidePad, vertical: 4),
          child: Row(
            children: [
              if (isTablet)
                TabletTopbarActionButton(
                  tooltip:
                      backTooltip ??
                      MaterialLocalizations.of(context).backButtonTooltip,
                  icon: OmniIcons.chevronLeft,
                  diameter: 40,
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
                  padding: EdgeInsets.symmetric(
                    horizontal: isTablet ? 14 : 10,
                  ),
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: isTablet ? TextAlign.left : TextAlign.center,
                    style: TextStyle(
                      color: env.ink,
                      fontFamily: isTablet ? AppTypography.serifFamily : null,
                      fontFamilyFallback:
                          isTablet ? AppTypography.serifFamilyFallback : null,
                      // ignore: font_size_whitelist
                      fontSize: isTablet ? 26 : AppTypography.bodySmall,
                      fontWeight:
                          isTablet ? FontWeight.w400 : FontWeight.w600,
                    ),
                  ),
                ),
              ),
              if (actions.isNotEmpty) ...actions else const SizedBox(width: 48),
            ],
          ),
        ),
      ),
    );
  }
}
