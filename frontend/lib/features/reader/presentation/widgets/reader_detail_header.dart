import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';

/// 空间子页固定页头（样例 `.detail-header.rl-top`：静止时透明，滚动超过阈值后
/// 过渡为毛玻璃底 + 1px 底边线，Solid 态不模糊直接走实底；左右各一枚 48 圆钮，
/// 中间单行标题 12/600）。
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
    return MobileScrolledBarChrome(
      scrolled: scrolled,
      scrollProgress: scrollProgress,
      solidOverride: solidSurface,
      child: SafeArea(
        bottom: false,
        child: Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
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
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: env.ink,
                      fontSize: AppTypography.bodySmall,
                      fontWeight: FontWeight.w600,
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
