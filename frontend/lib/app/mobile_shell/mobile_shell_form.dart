import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/app/mobile_shell/mobile_environment_scope.dart';
import 'package:omninest/app/theme/mobile_app_theme.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';

/// 判断当前设备是否应启用统一移动端壳层。
///
/// 严格按设备归属区分，不做按窗口宽度的跨端跳壳：
/// - 原生 Android / iOS 与移动浏览器（Android / iOS Web）恒定走移动/平板壳层；
/// - Windows / macOS / Linux 原生客户端与桌面浏览器恒定走桌面壳层。
bool shouldUseResponsiveMobileShell({
  required bool mobilePlatform,
  required double width,
}) {
  return resolveMobileShell(
    mobilePlatform: mobilePlatform,
    web: kIsWeb,
    hostPlatform: defaultTargetPlatform,
    width: width,
  );
}

/// 模块全屏页「回门户」链接的目标：移动壳层回到 Library 媒体空间，
/// 桌面端维持回到 Portal 首页。
String modulePortalLinkTarget(BuildContext context) {
  return shouldUseResponsiveMobileShell(
        mobilePlatform: isMobilePlatform,
        width: MediaQuery.sizeOf(context).width,
      )
      ? '/library'
      : '/portal';
}

/// [shouldUseResponsiveMobileShell] 的纯函数形态，便于按宿主场景测试。
bool resolveMobileShell({
  required bool mobilePlatform,
  required bool web,
  required TargetPlatform hostPlatform,
  required double width,
}) {
  if (mobilePlatform) {
    return true;
  }
  if (web) {
    return hostPlatform == TargetPlatform.android ||
        hostPlatform == TargetPlatform.iOS;
  }
  return false;
}

/// 根级推入路由的移动形态宿主包装。
///
/// 顶层的模块路由（/notifications 等）在 StatefulShellRoute 之外，天然
/// 拿不到壳层的 MobileShellScope；本包装在移动壳层启用时为路由内容补挂
/// scope，使页面可用 isHosted 分叉移动形态，并让页内工位弹窗经批次化
/// 分流走底部玻璃面板。桌面宽窗原样透传；测试直接 pump 页面组件时不经
/// 路由，scope 不存在，桌面路径不受影响。
///
/// 推入页不再按"实底/非实底"分叉极性：样例的浅态把 `.module-overlay`、
/// `.book-detail`、`.reader-focus` 一律铺成纸面玻璃，只有媒体查看器自己钉暗。
class MobileHostedRoute extends ConsumerWidget {
  const MobileHostedRoute({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = shouldUseResponsiveMobileShell(
      mobilePlatform: isMobilePlatform,
      width: MediaQuery.sizeOf(context).width,
    );
    if (!active) {
      return child;
    }
    final baseTheme = Theme.of(context);
    final accent = ref.watch(
      desktopAppearanceProvider.select((value) => value.accent),
    );
    final solidSurface = ref.watch(
      desktopAppearanceProvider.select((value) => value.mobileChromeSolid),
    );
    final envPalette = mobileEnvPaletteFor(
      baseTheme,
      accent: accent,
      solidSurface: solidSurface,
    );
    final shellTheme = MobileAppTheme.resolve(
      baseTheme,
      envPalette: envPalette,
    ).withEnvPalette(envPalette);
    return AnimatedTheme(
      data: shellTheme,
      duration: MotionToken.reduced(context, MotionToken.fast),
      curve: MotionToken.curve,
      child: MobileShellScope(hosted: true, child: child),
    );
  }
}
