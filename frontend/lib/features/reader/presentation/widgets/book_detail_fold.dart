import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';

/// 详情页折叠块（原型 `.rd-head.rd-fold` + `.rd-collapse`）。
///
/// 原型用 grid-rows 0fr→1fr 做高度过渡并叠一层透明度淡变；这里用
/// `Align(heightFactor)` 承担同一件事：收起时正文仍按原尺寸布局但被裁掉，
/// 这样展开时高度动画与内容尺寸一致，不会先跳再补。
class BookDetailFold extends StatelessWidget {
  const BookDetailFold({
    required this.eyebrow,
    required this.heading,
    required this.open,
    required this.onToggle,
    required this.child,
    this.trailing,
    super.key,
  });

  final String eyebrow;
  final String heading;
  final bool open;
  final VoidCallback onToggle;
  final Widget child;

  /// 眉标右侧的计数等次要信息（原型 `.rd-head` 里的数量位）。
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MobilePressable(
          semanticLabel: heading,
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              eyebrow.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: env.inkMuted,
                                fontSize: AppTypography.labelMicro,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.5,
                              ),
                            ),
                          ),
                          if (trailing != null) ...[
                            const SizedBox(width: 8),
                            // 计数在 2.0 文字缩放下比整行还宽，必须与眉标一起收缩，
                            // 否则大字号用户会直接吃到溢出裁切。
                            Flexible(child: trailing!),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        heading,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: env.ink,
                          fontFamily: AppTypography.serifFamily,
                          fontFamilyFallback: AppTypography.serifFamilyFallback,
                          fontSize: AppTypography.sectionHeadingLarge,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: env.surfaceTint,
                    shape: BoxShape.circle,
                  ),
                  child: AnimatedRotation(
                    turns: open ? 0.25 : 0,
                    duration: MotionToken.reduced(context, MotionToken.modePop),
                    curve: MotionToken.curve,
                    child: OmniIcon(
                      icon: OmniIcons.chevron,
                      size: 16,
                      color: env.inkMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: MotionToken.reduced(context, MotionToken.slow),
          curve: MotionToken.curve,
          alignment: Alignment.topCenter,
          child: ClipRect(
            child: Align(
              heightFactor: open ? 1 : 0,
              child: IgnorePointer(
                ignoring: !open,
                child: AnimatedOpacity(
                  opacity: open ? 1 : 0,
                  alwaysIncludeSemantics: true,
                  duration: MotionToken.reduced(context, MotionToken.normal),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
