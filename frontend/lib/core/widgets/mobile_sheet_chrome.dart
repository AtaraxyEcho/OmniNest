import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';

/// 移动端弹窗在平板尺寸下转为居中全圆角弹窗的统一判定（对齐原型 `useLayout.ts:8` & `tablet.css:3, 117`）。
bool isMobileTabletModal(BuildContext context) {
  return ResponsiveBreakpoints.isTabletViewport(MediaQuery.sizeOf(context));
}

/// 移动端抽屉/弹窗外框圆角：平板 v2 全圆角 `20`（`--tb-r-l`），手机顶部圆角 `28`（`tablet-v2.css:2336` / `detail.css:346`）。
BorderRadius mobileSheetBorderRadius(BuildContext context) {
  return isMobileTabletModal(context)
      ? BorderRadius.circular(20)
      : const BorderRadius.vertical(top: Radius.circular(28));
}

/// 移动端抽屉拖拽条：手机 `40×5` `line25`，平板居中弹窗自动隐藏（`detail.css:348` / `tablet.css:123`）。
class MobileSheetDragHandle extends StatelessWidget {
  const MobileSheetDragHandle({
    this.topMargin = 10,
    this.bottomMargin = 8,
    super.key,
  });

  final double topMargin;
  final double bottomMargin;

  @override
  Widget build(BuildContext context) {
    if (isMobileTabletModal(context)) {
      return SizedBox(height: topMargin + 4);
    }
    return Center(
      child: Container(
        width: 40,
        height: 5,
        margin: EdgeInsets.only(top: topMargin, bottom: bottomMargin),
        decoration: BoxDecoration(
          color: context.env.line25,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    );
  }
}

/// 移动端抽屉/弹窗统一标题栏：可选眉标 + Instrument Serif 标题 + 右侧 48×48 关闭 `×` 按钮。
class MobileSheetTitleBar extends StatelessWidget {
  const MobileSheetTitleBar({
    required this.title,
    this.eyebrow,
    this.subtitle,
    this.onClose,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(20, 6, 14, 10),
    super.key,
  });

  final String title;
  final String? eyebrow;
  final String? subtitle;
  final VoidCallback? onClose;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (eyebrow != null && eyebrow!.isNotEmpty) ...[
                  Text(
                    eyebrow!.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: env.accentInk,
                      fontSize: AppTypography.labelFloor,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                ],
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTypography.serifFamily,
                    fontFamilyFallback: AppTypography.serifFamilyFallback,
                    color: env.ink,
                    fontSize: AppTypography.headlineSection,
                    fontWeight: FontWeight.w400,
                    height: 1.12,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: env.inkMuted,
                      fontSize: AppTypography.labelSmall,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          const SizedBox(width: 8),
          MobileGlassIconButton(
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            vector: OmniIcons.close,
            iconSize: 18,
            onPressed: onClose ?? () => Navigator.of(context).maybePop(),
          ),
        ],
      ),
    );
  }
}
