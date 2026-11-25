part of 'desktop_controls.dart';

/// 样例 `.toggle`：38×22 轨道 + 16 圆点。
class DesktopToggle extends StatelessWidget {
  const DesktopToggle({
    required this.value,
    required this.onChanged,
    this.label,
    super.key,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Semantics(
      // 样例 `ui.tsx:36`：开关是 `role=switch aria-checked`，不是按钮。
      toggled: value,
      label: label,
      child: DesktopFocusOutline(
        radius: DesktopMetrics.radiusPill,
        onActivate: () => onChanged(!value),
        child: DesktopHover(
          builder:
              (context, _) => GestureDetector(
                onTap: () => onChanged(!value),
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  // 样例 `.toggle { transition: background .25s }`。
                  duration: MotionToken.reduced(
                    context,
                    DesktopMotion.springHover,
                  ),
                  curve: MotionToken.curve,
                  width: 38,
                  height: 22,
                  decoration: BoxDecoration(
                    color: value ? skin.accent : skin.raise3,
                    borderRadius: BorderRadius.circular(
                      DesktopMetrics.radiusPill,
                    ),
                  ),
                  child: AnimatedAlign(
                    // 样例 `.toggle i { transition: transform .35s var(--spring) }`；
                    // 位移 16px 由 38 - 16 - 3×2 自然推出。
                    duration: MotionToken.reduced(context, DesktopMotion.lift),
                    curve: DesktopMotion.spring,
                    alignment:
                        value ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      width: 16,
                      height: 16,
                      margin: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: DesktopSkin.of(context).onStage,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.35),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
        ),
      ),
    );
  }
}
