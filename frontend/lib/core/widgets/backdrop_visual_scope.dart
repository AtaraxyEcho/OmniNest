import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';

/// 壁纸分区明暗采样结果（基于静态图或视频封面缩略图的一次性采样）。
///
/// [topLuminance] 覆盖顶部 40%（状态栏、空间顶栏、首页大时钟区），
/// [bottomLuminance] 覆盖底部 28%（底部导航栏与迷你音乐播放器区），
/// [overallLuminance] 覆盖整幅壁纸，用于识别上暗下亮、上亮下暗、纯暗夜景与纯亮雪景等差异。
@immutable
class BackdropVisualTone {
  const BackdropVisualTone({
    required this.topLuminance,
    required this.overallLuminance,
    double? bottomLuminance,
  }) : bottomLuminance = bottomLuminance ?? overallLuminance;

  /// 默认暗态基线：用于极光、内置暗森壁纸及缩略图尚未完成解码时的首帧兜底。
  static const BackdropVisualTone darkDefault = BackdropVisualTone(
    topLuminance: 0.16,
    overallLuminance: 0.22,
    bottomLuminance: 0.20,
  );

  /// 纯亮壁纸基线（雪景、浅色极简等）。
  static const BackdropVisualTone lightDefault = BackdropVisualTone(
    topLuminance: 0.85,
    overallLuminance: 0.85,
    bottomLuminance: 0.85,
  );

  final double topLuminance;
  final double overallLuminance;
  final double bottomLuminance;

  /// 顶部区域是否偏暗：浅色模式下据此决定顶栏/时钟是否翻为亮白字。
  bool get isTopDark => topLuminance < 0.48;

  /// 底部区域是否偏暗：浅色模式下据此决定透明光学底栏与迷你播放器是否翻为亮白字。
  bool get isBottomDark => bottomLuminance < 0.50;

  /// 整体画面是否偏暗：浅色模式下据此决定主体裸露标题/书名是否翻为亮白字。
  bool get isOverallDark => overallLuminance < 0.48;

  /// 整体画面是否高亮（如纯白雪景/晴空）：深色模式下据此适度补强护底压暗。
  bool get isOverallBright => overallLuminance > 0.62;

  @override
  bool operator ==(Object other) {
    return other is BackdropVisualTone &&
        other.topLuminance == topLuminance &&
        other.overallLuminance == overallLuminance &&
        other.bottomLuminance == bottomLuminance;
  }

  @override
  int get hashCode =>
      Object.hash(topLuminance, overallLuminance, bottomLuminance);
}

/// 当前页面实际壁纸渲染态及自适配对比度解析器。
///
/// 核心原则：当 [active] 为 false（无壁纸纯色模式，或「仅首页」作用域下的非首页空间）时，
/// 所有颜色、阴影与背板方法一律退回原生态极性值，保证纯色模式零多余玻璃与零视觉侵入。
@immutable
class BackdropVisualData {
  const BackdropVisualData({
    required this.active,
    this.tone = BackdropVisualTone.darkDefault,
  });

  static const BackdropVisualData inactive = BackdropVisualData(active: false);

  /// 当前路由是否真实渲染了壁纸（已启用、有合法素材且命中作用域）。
  final bool active;

  /// 当前壁纸的一次性分区明暗采样结果。
  final BackdropVisualTone tone;

  /// 顶部裸文字（状态栏、顶栏标题、首页大时钟与天气）是否应使用亮白前景。
  bool shouldUseLightInkOnTop(MobileEnvPalette env) {
    if (!active) {
      return env.brightness == Brightness.dark;
    }
    return env.brightness == Brightness.dark || tone.isTopDark;
  }

  /// 底部悬浮光学玻璃（底栏与迷你播放器）在浅色壁纸态下是否应翻为亮白墨色
  /// （严格对齐 `adaptiveDockInk.ts` + `refglass.css:274-312` `data-lg-tone="dark"`）。
  bool shouldUseLightInkOnBottom(MobileEnvPalette env) {
    if (!active) {
      return env.brightness == Brightness.dark;
    }
    return env.brightness == Brightness.dark || tone.isBottomDark;
  }

  /// 主体区裸文字（分区标题、封面下方书名/专辑名）是否应使用亮白前景。
  bool shouldUseLightInkOnBody(MobileEnvPalette env) {
    if (!active) {
      return env.brightness == Brightness.dark;
    }
    return env.brightness == Brightness.dark || tone.isOverallDark;
  }

  /// 裸文字主色：无壁纸退回 [env.ink]，有壁纸时按区域明暗自适应。
  Color floatingInk(MobileEnvPalette env, {bool topZone = false}) {
    if (!active) {
      return env.ink;
    }
    final useLight =
        topZone ? shouldUseLightInkOnTop(env) : shouldUseLightInkOnBody(env);
    return useLight ? MobileEnvPalette.dark.ink : env.ink;
  }

  /// 裸文字次级色。
  Color floatingMutedInk(MobileEnvPalette env, {bool topZone = false}) {
    if (!active) {
      return env.inkMuted;
    }
    final useLight =
        topZone ? shouldUseLightInkOnTop(env) : shouldUseLightInkOnBody(env);
    return useLight ? MobileEnvPalette.dark.inkMuted : env.inkMuted;
  }

  /// 裸文字眉标色。
  Color floatingEyebrowInk(MobileEnvPalette env, {bool topZone = false}) {
    if (!active) {
      return env.eyebrowInk;
    }
    final useLight =
        topZone ? shouldUseLightInkOnTop(env) : shouldUseLightInkOnBody(env);
    return useLight ? MobileEnvPalette.dark.eyebrowInk : env.eyebrowInk;
  }

  /// 裸文字分组眉标色。
  Color floatingGroupLabelInk(MobileEnvPalette env, {bool topZone = false}) {
    if (!active) {
      return env.groupLabelInk;
    }
    final useLight =
        topZone ? shouldUseLightInkOnTop(env) : shouldUseLightInkOnBody(env);
    return useLight ? MobileEnvPalette.dark.groupLabelInk : env.groupLabelInk;
  }

  /// 裸文字 70% 柔白/柔墨档（如首页问候语）。
  Color floatingWhite70(MobileEnvPalette env, {bool topZone = false}) {
    if (!active) {
      return env.white70;
    }
    final useLight =
        topZone ? shouldUseLightInkOnTop(env) : shouldUseLightInkOnBody(env);
    return useLight ? MobileEnvPalette.dark.white70 : env.white70;
  }

  /// 裸文字 78% 柔白/柔墨档（如首页天气行）。
  Color floatingWhite78(MobileEnvPalette env, {bool topZone = false}) {
    if (!active) {
      return env.white78;
    }
    final useLight =
        topZone ? shouldUseLightInkOnTop(env) : shouldUseLightInkOnBody(env);
    return useLight ? MobileEnvPalette.dark.white78 : env.white78;
  }

  /// 裸文字 52% 柔白/柔墨档（如天气分隔圆点）。
  Color floatingWhite52(MobileEnvPalette env, {bool topZone = false}) {
    if (!active) {
      return env.white52;
    }
    final useLight =
        topZone ? shouldUseLightInkOnTop(env) : shouldUseLightInkOnBody(env);
    return useLight ? MobileEnvPalette.dark.white52 : env.white52;
  }

  /// 裸文字柔和投影：无壁纸时返回 null；有壁纸时仅做极轻可读性托底。
  List<Shadow>? floatingShadows(
    MobileEnvPalette env, {
    bool topZone = false,
    bool strong = false,
  }) {
    if (!active) {
      return null;
    }
    final useLight =
        topZone ? shouldUseLightInkOnTop(env) : shouldUseLightInkOnBody(env);
    if (useLight) {
      return <Shadow>[
        Shadow(
          color: Color(strong ? 0x8F000000 : 0x6B000000),
          blurRadius: strong ? 18 : 10,
          offset: const Offset(0, 1),
        ),
      ];
    }
    // 亮壁纸上的深黑字叠极淡白晕，防止云层/纹理边缘吃掉细笔画。
    return <Shadow>[
      Shadow(color: const Color(0x99FFFFFF), blurRadius: strong ? 12 : 8),
    ];
  }

  /// 分区右侧「查看全部」胶囊填充色：无壁纸沿用 `surfaceTint`，有壁纸给通透护底。
  Color actionPillFill(MobileEnvPalette env) {
    if (!active) {
      return env.surfaceTint;
    }
    return env.brightness == Brightness.light
        ? env.surfaceGlass.withValues(alpha: 0.78)
        : env.stage.withValues(alpha: 0.46);
  }

  /// 分区右侧「查看全部」胶囊文字色。
  Color actionPillInk(MobileEnvPalette env) {
    if (!active) {
      return env.inkMuted;
    }
    return env.brightness == Brightness.light ? env.ink : env.inkMuted;
  }

  /// 工作区轻磨砂背板（如文件页存储条与列表面板）：仅在有壁纸且非纯色时生效，
  /// 无壁纸时返回 null，完全保持扁平无框纸面/板岩风格。
  Color? workspaceSurfaceFill(MobileEnvPalette env) {
    if (!active) {
      return null;
    }
    return env.brightness == Brightness.light
        ? env.surfaceGlass.withValues(alpha: 0.80)
        : env.surfaceRaised.withValues(alpha: 0.60);
  }

  /// 工作区轻磨砂背板发丝描边：无壁纸返回 null。
  Color? workspaceSurfaceBorder(MobileEnvPalette env) {
    if (!active) {
      return null;
    }
    return env.line10;
  }

  /// 文件页个人/共享空间切换轨道底色：无壁纸维持原值，有壁纸时浅色改通透白玻璃轨。
  Color switchTrackFill(MobileEnvPalette env, {required bool solidSurface}) {
    if (solidSurface) {
      return env.sheetSolid;
    }
    final isLight = env.brightness == Brightness.light;
    if (!active) {
      return isLight ? env.ink.withValues(alpha: 0.05) : env.surfaceTint;
    }
    return isLight
        ? env.surfaceGlass.withValues(alpha: 0.62)
        : env.surfaceRaised.withValues(alpha: 0.56);
  }

  /// 文件页搜索框与工具方钮填充色：无壁纸维持 `surfaceTint`，有壁纸给清晰磨砂承托。
  Color toolControlFill(MobileEnvPalette env) {
    if (!active) {
      return env.surfaceTint;
    }
    return env.brightness == Brightness.light
        ? env.surfaceGlass.withValues(alpha: 0.82)
        : env.surfaceRaised.withValues(alpha: 0.66);
  }

  @override
  bool operator ==(Object other) {
    return other is BackdropVisualData &&
        other.active == active &&
        other.tone == tone;
  }

  @override
  int get hashCode => Object.hash(active, tone);
}

/// 将 [AppBackdropHost] 的真实壁纸可见性与明暗采样向子树广播的轻量作用域。
class BackdropVisualScope extends InheritedWidget {
  const BackdropVisualScope({
    required this.data,
    required super.child,
    super.key,
  });

  final BackdropVisualData data;

  static BackdropVisualData of(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<BackdropVisualScope>()
            ?.data ??
        BackdropVisualData.inactive;
  }

  @override
  bool updateShouldNotify(covariant BackdropVisualScope oldWidget) {
    return oldWidget.data != data;
  }
}
