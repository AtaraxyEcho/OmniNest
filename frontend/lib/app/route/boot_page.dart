import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/mobile_shell/mobile_environment_scope.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/mobile_login_brand_mark.dart';

/// 认证/安装检查在途时的品牌启动停泊页（对齐原型 `BootScreen` `App.tsx:939-947`）：
/// 受保护路由在会话恢复完成前不构建，避免未携带凭据的首批业务请求触发 401 风暴。
class BootPage extends StatefulWidget {
  const BootPage({super.key});

  @override
  State<BootPage> createState() => _BootPageState();
}

class _BootPageState extends State<BootPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this, duration: MotionToken.stagger);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse
        ..stop()
        ..value = 1.0;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    return MobileEnvironmentScope(
      child: Builder(
        builder: (scopedContext) {
          final env = scopedContext.env;
          final subtitle =
              isZh ? '正在连接…' : (l10n != null ? 'Connecting…' : 'Connecting…');
          return Scaffold(
            backgroundColor: env.stageSolid,
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedBuilder(
                    animation: _pulse,
                    builder: (context, child) {
                      final t = Curves.easeInOut.transform(_pulse.value);
                      return Transform.scale(
                        scale: 0.96 + 0.06 * t,
                        child: Opacity(
                          opacity: 0.78 + 0.22 * t,
                          alwaysIncludeSemantics: true,
                          child: child,
                        ),
                      );
                    },
                    child: const MobileLoginBrandMark(size: 44),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'OmniNest',
                    style: TextStyle(
                      fontFamily: AppTypography.serifFamily,
                      fontFamilyFallback: AppTypography.serifFamilyFallback,
                      color: env.ink,
                      fontSize: AppTypography.headlineSmall,
                      fontWeight: FontWeight.w400,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: env.inkMuted,
                      fontSize: AppTypography.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
