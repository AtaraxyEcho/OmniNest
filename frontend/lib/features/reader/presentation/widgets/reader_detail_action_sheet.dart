import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';

/// 「更多」面板的单行（原型 `.m-row`：52 高、图标 18、13px 文案、危险行换红）。
class ReaderActionRow {
  const ReaderActionRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final OmniIconsData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;
}

/// 详情页「更多」面板（原型 `ActionSheet`）。
///
/// 顶栏不再挂「更多」：原型把全部次要动作收进这一片浮层，删除仍走原有的
/// 永久删除确认框，面板只负责收起自己再执行被选动作。
class ReaderDetailActionSheet extends StatelessWidget {
  const ReaderDetailActionSheet({
    required this.title,
    required this.eyebrow,
    required this.rows,
    super.key,
  });

  final String title;
  final String eyebrow;
  final List<ReaderActionRow> rows;

  @override
  Widget build(BuildContext context) {
    final isTablet = isMobileTabletModal(context);
    return Align(
      alignment: isTablet ? Alignment.center : Alignment.bottomCenter,
      heightFactor: 1.0,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: isTablet ? 560 : 520),
        child: Container(
          decoration: BoxDecoration(
            color: context.env.sheetSolid,
            borderRadius: mobileSheetBorderRadius(context),
            border: isTablet ? Border.all(color: context.env.line13) : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            bottom: !isTablet,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                isTablet ? 20 : 16,
                isTablet ? 18 : 10,
                isTablet ? 20 : 16,
                16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!isTablet)
                    const MobileSheetDragHandle(topMargin: 0, bottomMargin: 12),
                  _SheetHead(eyebrow: eyebrow, title: title),
                    for (var index = 0; index < rows.length; index++)
                      _ActionRowView(
                        row: rows[index],
                        last: index == rows.length - 1,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
  }
}

class _ActionRowView extends StatelessWidget {
  const _ActionRowView({required this.row, required this.last});

  final ReaderActionRow row;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final foreground = row.danger ? env.statusDanger : env.ink;
    return MobilePressable(
      semanticLabel: row.label,
      onTap: () {
        Navigator.of(context).pop();
        row.onTap();
      },
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        decoration: BoxDecoration(
          border: last ? null : Border(bottom: BorderSide(color: env.line07)),
        ),
        child: Row(
          children: [
            OmniIcon(icon: row.icon, size: 18, color: foreground),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                row.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: foreground,
                  fontSize: AppTypography.bodyMedium,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 面板头（样例 `.sheet-head`）：等宽眉标 + 衬线面板名。
class _SheetHead extends StatelessWidget {
  const _SheetHead({required this.eyebrow, required this.title});

  final String eyebrow;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            eyebrow.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: context.env.accentInk,
              fontSize: AppTypography.labelMicro,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.4,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: context.env.ink,
              fontFamily: AppTypography.serifFamily,
              fontFamilyFallback: AppTypography.serifFamilyFallback,
              fontSize: AppTypography.headlineSection,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}
