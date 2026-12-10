import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/app_typography.dart';

/// 移动端顶部悬浮离线状态胶囊（对齐原型 `index.css:920 .m-offline`：双极性固定暖黄 `#f2d36b` 底 + `#3a2a06` 字）。
///
/// 全局仅由 `MobileAppShell` 在离线时渲染一枚，避免与 `OfflineBannerLayer` 叠出两条。
class MobileOfflinePill extends StatelessWidget {
  const MobileOfflinePill({required this.message, super.key});

  static const Color _pillBg = Color(0xFFF2D36B);
  static const Color _pillInk = Color(0xFF3A2A06);

  final String message;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Semantics(
        liveRegion: true,
        label: message,
        child: SafeArea(
          bottom: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.only(top: 8, left: 16, right: 16),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: _pillBg,
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.22),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  child: Text(
                    message,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: AppTypography.labelSmall,
                      fontWeight: FontWeight.w600,
                      color: _pillInk,
                    ),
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
