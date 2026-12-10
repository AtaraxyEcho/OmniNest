import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/browser_theme_color.dart';
import 'package:omninest/app/mobile_shell/mobile_shell_form.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/utils/platform_helper.dart';

/// 把浏览器界面栏配色绑到当前主题的页面底色上。
///
/// 必须挂在 `MaterialApp` 的 `builder` 里：那里才拿得到已按 `themeMode` 与
/// 系统亮度解析完的 `Theme`。挂在根 widget 之上只能自己再推一遍极性，
/// 就会和真正生效的主题不一致。
class BrowserThemeColorBinding extends StatefulWidget {
  const BrowserThemeColorBinding({required this.child, super.key});

  final Widget child;

  @override
  State<BrowserThemeColorBinding> createState() =>
      _BrowserThemeColorBindingState();
}

class _BrowserThemeColorBindingState extends State<BrowserThemeColorBinding> {
  Color? _applied;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final theme = Theme.of(context);
    final mobileShell = shouldUseResponsiveMobileShell(
      mobilePlatform: isMobilePlatform,
      width: MediaQuery.sizeOf(context).width,
    );
    final Color surface;
    if (mobileShell) {
      surface =
          theme.brightness == Brightness.light
              ? MobileEnvPalette.light.stageSolid
              : MobileEnvPalette.dark.stage;
    } else {
      surface = theme.scaffoldBackgroundColor;
    }
    if (_applied == surface) {
      return;
    }
    _applied = surface;
    setBrowserThemeColor(surface);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
