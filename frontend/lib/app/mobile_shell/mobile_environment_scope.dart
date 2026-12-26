import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';

/// 环境极性与强调色的唯一判定：外观设置（浅色/深色 + accent + solidSurface）就是数据源。
///
/// 壁纸不参与判定。设计基准只有一个全局极性开关，壁纸是被极性处理的一方：
/// 暗态把照片压暗，浅态按档降不透明度并叠一层纸色洗色，两态照片都仍透在画面上。
/// 让壁纸亮度覆盖这一档的后果是：只要设了壁纸，"浅色"就是空操作。
MobileEnvPalette mobileEnvPaletteFor(
  ThemeData theme, {
  DesktopAccent accent = DesktopAccent.sage,
  bool solidSurface = false,
}) {
  return MobileEnvPalette.resolve(
    theme.brightness,
    accent: accent,
    solidSurface: solidSurface,
  );
}

/// 给环境面子树注册当前极性与强调色对应的配色表。
///
/// 极性与强调色只在这里决定；空间根节点各包一次，避免每面重复 copyWith。
/// `ThemeData.copyWith(extensions:)` 是整体替换，因此必须带上既有扩展，
/// 否则模块调色板会丢。
///
/// 需要恒暗的沉浸媒体面（照片查看器、视频播放器）不走这里，而是在自己的
/// 子树里显式注册 `MobileEnvPalette.dark`。
class MobileEnvironmentScope extends StatelessWidget {
  const MobileEnvironmentScope({
    required this.child,
    this.photographic = false,
    this.accent,
    this.brightness,
    super.key,
  });

  /// 浅态下这一子树是否仍是摄影面。样例只把首页（`.home-space`）留在照片上，
  /// 媒体库/阅读/文件都换成纸面画布；暗态两档同表，此参数只在浅态生效。
  final bool photographic;

  /// 可选显式强调色；未指定时自动跟随 [desktopAppearanceProvider]。
  final DesktopAccent? accent;

  /// 可选显式明暗档；用于模态抽屉内即时切换深/浅主题时覆盖快照主题亮度。
  final Brightness? brightness;

  final Widget child;

  Widget _wrap(
    BuildContext context,
    DesktopAccent resolvedAccent,
    bool solidSurface,
  ) {
    final base = Theme.of(context);
    final effectiveBrightness = brightness ?? base.brightness;
    final palette = MobileEnvPalette.resolveFor(
      brightness: effectiveBrightness,
      photographic: photographic,
      accent: resolvedAccent,
      solidSurface: solidSurface,
    );
    return TabletV2AccentScope(
      accent: resolvedAccent,
      child: AnimatedTheme(
        data: base
            .copyWith(brightness: effectiveBrightness)
            .withEnvPalette(palette),
        duration: MotionToken.reduced(context, MotionToken.fast),
        curve: MotionToken.curve,
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scopeSolid = LowPerfScope.isSolidSurface(context);
    if (accent case final DesktopAccent fixedAccent) {
      return _wrap(context, fixedAccent, scopeSolid);
    }
    try {
      // 测试场景可能未包裹 ProviderScope；存在容器时再订阅共享强调色与材质档。
      ProviderScope.containerOf(context, listen: false);
      return Consumer(
        builder: (context, ref, _) {
          final activeAccent = ref.watch(
            desktopAppearanceProvider.select((value) => value.accent),
          );
          return _wrap(context, activeAccent, scopeSolid);
        },
      );
    } on Object {
      return _wrap(context, DesktopAccent.sage, scopeSolid);
    }
  }
}
