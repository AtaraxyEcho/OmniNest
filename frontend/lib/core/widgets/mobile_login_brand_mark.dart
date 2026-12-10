import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';

/// 移动端登录、两步验证与启动闪屏共用的品牌标记。
class MobileLoginBrandMark extends StatelessWidget {
  const MobileLoginBrandMark({this.size = 33, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final isLight = env.brightness == Brightness.light;
    final scale = size / 33.0;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color:
            isLight
                ? Colors.white.withValues(alpha: 0.86)
                : env.white43.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(11 * scale),
        border: Border.all(color: env.line15),
      ),
      child: Transform.rotate(
        angle: 0.7854,
        child: Container(
          width: 14 * scale,
          height: 14 * scale,
          decoration: BoxDecoration(
            border: Border.all(color: env.accent, width: 2 * scale),
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(4 * scale),
              topRight: Radius.circular(8 * scale),
              bottomLeft: Radius.circular(4 * scale),
              bottomRight: Radius.circular(8 * scale),
            ),
          ),
        ),
      ),
    );
  }
}
