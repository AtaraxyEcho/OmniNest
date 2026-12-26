import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';

/// living-glass 空态族：描边图标 + 衬线标题 + 引导句 + 可选行动。
///
/// 移动壳层各空间（Library/Files/搜索）共用；标题用 Instrument Serif，
/// 描述与行动用环境色阶。
class EnvEmptyState extends StatelessWidget {
  const EnvEmptyState({
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
    this.compact = false,
    super.key,
  });

  final OmniIconsData icon;
  final String title;

  /// 引导句；无对应文案时可缺省，此时只排图标与标题。
  final String? message;

  /// 行动按钮文案；为空时不渲染行动。
  final String? actionLabel;
  final VoidCallback? onAction;

  /// 紧凑形态：用于轨道内空态（高度受限场景）。
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    final tb = TabletV2Tokens.of(context);
    final titleColor = isTablet ? tb.canvasInk : context.env.ink;
    final bodyColor = isTablet ? tb.canvasMuted : context.env.inkMuted;
    final iconColor = isTablet ? tb.canvasAccent : context.env.accentInk;
    final shadows = isTablet ? tb.canvasShadows : null;
    final btnFill = isTablet ? tb.btnAccent : context.env.actionFill;
    final btnInk = isTablet ? tb.btnAccentInk : context.env.actionFillInk;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, compact ? 18 : 38, 20, 10),
      // 宽度取满宿主可用宽：Column 默认收缩到最宽子项，放任其 shrink-wrap
      // 时整块会贴左，提示词看起来未居中。
      child: SizedBox(
        width: double.infinity,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // 原型 .empty-action：54 r18 强调色 8% 图块 + 同色描边图标。
            Container(
              width: compact ? 40 : 54,
              height: compact ? 40 : 54,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: isTablet ? 0.14 : 0.08),
                borderRadius: BorderRadius.circular(compact ? 14 : 18),
              ),
              alignment: Alignment.center,
              child: OmniIcon(
                icon: icon,
                size: compact ? 18 : 24,
                color: iconColor,
              ),
            ),
            SizedBox(height: compact ? 10 : 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: titleColor,
                fontFamily: AppTypography.serifFamily,
                fontFamilyFallback: AppTypography.serifFamilyFallback,
                // 原型 .empty-action strong 为衬线 400 字重 20 号；紧凑档
                // 沿用标题号。
                fontSize: compact ? AppTypography.titleLarge : 20,
                fontWeight: FontWeight.w400,
                height: 1.1,
                shadows: shadows,
              ),
            ),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: bodyColor,
                  // 空态引导句是整句中文，取句子档；样例的 9px 只服务拉丁短标签。
                  fontSize: AppTypography.labelSmall,
                  height: 1.55,
                  shadows: shadows,
                ),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 13),
              // 原型是酸绿实底小钮，不是纯文本链接；钮上文案按短标签下限取。
              MobilePressable(
                semanticLabel: actionLabel!,
                onTap: onAction,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 40),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: btnFill,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    actionLabel!,
                    style: TextStyle(
                      fontSize: AppTypography.labelMicro,
                      fontWeight: FontWeight.w700,
                      color: btnInk,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
