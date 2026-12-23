import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';

/// 实际阅读画布使用的独立色板。
///
/// 角色与值取自移动端阅读器稿 `src/mobile/Reader.tsx`：三档对应
/// `light`（浅色纸面）、`eyeCare`（护眼米黄纸）与 `dark`（夜间深炭灰纸），
/// 并保留 `green`（sage）常量以向后兼容；历史已保存的 `'dusk'` 自动平滑迁移至 `dark`。
/// `selection`/`annotation` 稿子里没有（它不做选区与高亮），沿用应用既有值。
@immutable
class ReaderReadingPalette {
  const ReaderReadingPalette({
    required this.id,
    required this.surface,
    required this.elevated,
    required this.onSurface,
    required this.onSurfaceVariant,
    required this.faint,
    required this.line,
    required this.accent,
    required this.accentSoft,
    required this.controlSurface,
    required this.bookDesk,
    required this.bookDeskText,
    required this.paperEdge,
    required this.glass,
    required this.glassSolid,
    required this.shadow,
    required this.selection,
    required this.annotation,
  });

  final String id;

  /// `--page`：正文画布底。
  final Color surface;

  /// `--page-elevated`：图标舱、卡片这类浮在画布上的实底。
  final Color elevated;
  final Color onSurface;
  final Color onSurfaceVariant;

  /// `--faint`：进度尾注、禁用态这类三级信息。
  final Color faint;

  /// `--line`：压在画布上的发丝描边。
  final Color line;
  final Color accent;

  /// `--accent-soft`：强调色的低透明铺底（主操作钮、引用条）。
  final Color accentSoft;

  /// 控制层底色：面板框、顶/底栏和弹出菜单共用。必须实底，这些面直接压在正文上。
  final Color controlSurface;

  /// 双页书本模式下正文纸页以外的桌面底色。
  final Color bookDesk;

  /// 双页书本模式控制栏在桌面底色上的文字色。
  final Color bookDeskText;

  /// 双页纸叠边缘色（样例 `--paper-edge`）。
  final Color paperEdge;

  /// `--glass`：底栏玻璃条的半透明底，只用在真有 backdrop 模糊的那一层。
  final Color glass;

  /// `--glass-solid`：底部抽屉的实底。
  final Color glassSolid;

  /// `--shadow`：浮层投影与图标舱阴影的着色。
  final Color shadow;
  final Color selection;
  final Color annotation;

  /// 稿子 `.theme-paper`（index.css:73）。
  static const light = ReaderReadingPalette(
    id: 'light',
    surface: Color(0xFFF6F1E4),
    elevated: Color(0xFFFFFFFF),
    onSurface: Color(0xFF2B2620),
    onSurfaceVariant: Color(0xFF6D685E),
    faint: Color(0xFFA19B8F),
    line: Color(0x1C2B2620),
    accent: Color(0xFF246D62),
    accentSoft: Color(0x1C246D62),
    controlSurface: Color(0xFFFAF6EC),
    bookDesk: Color(0xFF181A1E),
    bookDeskText: Color(0xFFE8ECEA),
    paperEdge: Color(0xFFE4DCC8),
    glass: Color(0xD6FFFFFF),
    glassSolid: Color(0xFFFAFAF7),
    shadow: Color(0x1F1C211D),
    selection: Color(0x663F7CAC),
    annotation: Color(0xFFFFD65A),
  );

  /// 稿子 `.reader` 基线（index.css:52），护眼米黄纸配中性深炭灰书桌背景（避免棕配棕发闷）。
  static const eyeCare = ReaderReadingPalette(
    id: 'eyeCare',
    surface: Color(0xFFEAD9B6),
    elevated: Color(0xFFFDF8EC),
    onSurface: Color(0xFF3D2F1B),
    onSurfaceVariant: Color(0xFF5F4C34),
    faint: Color(0xFF8C775A),
    line: Color(0x1F3D2F1B),
    accent: Color(0xFF286E61),
    accentSoft: Color(0x1F286E61),
    controlSurface: Color(0xFFF0E1C2),
    bookDesk: Color(0xFF181A1E),
    bookDeskText: Color(0xFFE8ECEA),
    paperEdge: Color(0xFFD6C196),
    glass: Color(0xE0FAF7EF),
    glassSolid: Color(0xFFF5F1E8),
    shadow: Color(0x242F2B23),
    selection: Color(0x665E7C52),
    annotation: Color(0xFFEBCB62),
  );

  /// 夜间主题（中性深炭灰纸面与纯暗石墨书桌，无发棕偏色）。
  static const dark = ReaderReadingPalette(
    id: 'dark',
    surface: Color(0xFF1E2024),
    elevated: Color(0xFF2F333A),
    onSurface: Color(0xFFDCE0E6),
    onSurfaceVariant: Color(0xFF9AA1AC),
    faint: Color(0xFF6A717D),
    line: Color(0x1AE8ECF2),
    accent: Color(0xFF8CC5B2),
    accentSoft: Color(0x1F8CC5B2),
    controlSurface: Color(0xFF24272C),
    bookDesk: Color(0xFF111316),
    bookDeskText: Color(0xFFE8ECEA),
    paperEdge: Color(0xFF2C2F36),
    glass: Color(0xE0181A1E),
    glassSolid: Color(0xFF1D2024),
    shadow: Color(0x52000000),
    selection: Color(0x665F9FCE),
    annotation: Color(0xFFD8B94F),
  );

  /// 稿子 `.theme-sage`（index.css:87），保留以向后兼容已保存 `'green'` 偏好的读者。
  static const green = ReaderReadingPalette(
    id: 'green',
    surface: Color(0xFFE9EEE5),
    elevated: Color(0xFFF0F3ED),
    onSurface: Color(0xFF29322C),
    onSurfaceVariant: Color(0xFF69736B),
    faint: Color(0xFF98A097),
    line: Color(0x1F2A3A30),
    accent: Color(0xFF39765E),
    accentSoft: Color(0x1F39765E),
    controlSurface: Color(0xFFEDF2EA),
    bookDesk: Color(0xFF181A1E),
    bookDeskText: Color(0xFFE8ECEA),
    paperEdge: Color(0xFFD5DED0),
    glass: Color(0xD6EDF2EA),
    glassSolid: Color(0xFFEDF2EA),
    shadow: Color(0x211E2E24),
    selection: Color(0x66568A64),
    annotation: Color(0xFFE2C75D),
  );

  /// 漫画浅色纸底色板：中性微暖白纸贴合黑白漫画白边（不偏黄不刺眼），
  /// 不加入文字阅读器三档 [values]，仅由漫画画布浅色模式独立选用。
  static const comicLight = ReaderReadingPalette(
    id: 'comicLight',
    surface: Color(0xFFF3F2EE),
    elevated: Color(0xFFFFFFFF),
    onSurface: Color(0xFF1D1F1D),
    onSurfaceVariant: Color(0xFF636661),
    faint: Color(0xFF969994),
    line: Color(0x181D1F1D),
    accent: Color(0xFF286E61),
    accentSoft: Color(0x1E286E61),
    controlSurface: Color(0xFFFAFAF8),
    bookDesk: Color(0xFFEAE8E2),
    bookDeskText: Color(0xFF1D1F1D),
    paperEdge: Color(0xFFE0DDD5),
    glass: Color(0xEBFAFAF8),
    glassSolid: Color(0xFFFAFAF8),
    shadow: Color(0x1F181C19),
    selection: Color(0x663F7CAC),
    annotation: Color(0xFFFFD65A),
  );

  /// 桌面毛玻璃浮层（样例 `.bk-pop`）的暗色玻璃底，四档色板共用同一层桌面 chrome。
  static const desktopPopoverGlass = Color(0xF01A1E22);

  /// 桌面毛玻璃浮层上的主文字色（比夜间纸面文字更亮）。
  static const desktopPopoverOnSurface = Color(0xFFEFF2F5);

  /// 桌面毛玻璃浮层上的次级文字色（与 [ReaderPanelColors.darkGlass] 同源）。
  static const desktopPopoverMuted = Color(0xFFAAB4BE);

  /// 选区浮动工具条（样例 `.sel-pop`）的暗色胶囊底。
  static const selectionToolbarSurface = Color(0xFF1C2125);

  /// 选区浮动工具条的主强调色（保存批注与聚焦描边）。
  static const selectionToolbarAccent = Color(0xFFF2D36B);

  /// 强调色圆角角标上的反白文字。
  static const onAccentInk = Color(0xFF0E1412);

  /// 书内搜索命中词的半透明强调底（`<mark class="hit">`）。
  static const searchHit = Color(0x738CC5B2);

  /// 护眼暖色滤镜的暖色基色；强度由 `warmth` 调制。
  static const comfortWarmTint = Color(0xFFFF9628);

  /// 仿真硬壳书封的哑光深炭灰外框与书脊阴影（中性色，不发棕）。
  static const bookShellLeather = Color(0xFF2A2D32);
  static const bookSpineShadow = Color(0xFF0E1013);

  static const values = [light, eyeCare, dark];

  static ReaderReadingPalette fromId(String id) {
    if (id == green.id) return green;
    if (id == 'dusk') return dark;
    return values.firstWhere((palette) => palette.id == id, orElse: () => dark);
  }

  static String idFromLegacyIndex(int index) {
    // 兼容历史 4 档下标（0=light, 1=eyeCare, 2=dusk→dark, 3=dark）。
    return switch (index) {
      0 => light.id,
      1 => eyeCare.id,
      _ => dark.id,
    };
  }

  static int legacyIndexFromId(String id) {
    final index = values.indexWhere((palette) => palette.id == id);
    return index < 0 ? values.indexOf(dark) : index;
  }
}

/// 面板语义色板：自动适配桌面暗色毛玻璃浮层与移动端纸面抽屉，
/// 彻底消除浅色/护眼/绿色主题下深色墨字绘制在暗色玻璃上的可读性异常。
@immutable
class ReaderPanelColors {
  const ReaderPanelColors({
    required this.onSurface,
    required this.onSurfaceVariant,
    required this.faint,
    required this.line,
    required this.controlFill,
    required this.controlActiveFill,
    required this.cardSurface,
    required this.accent,
    required this.accentSoft,
    required this.isDarkGlass,
  });

  final Color onSurface;
  final Color onSurfaceVariant;
  final Color faint;
  final Color line;
  final Color controlFill;
  final Color controlActiveFill;
  final Color cardSurface;
  final Color accent;
  final Color accentSoft;
  final bool isDarkGlass;

  factory ReaderPanelColors.darkGlass({required Color accentColor}) {
    final accent =
        accentColor.computeLuminance() < 0.28
            ? Color.lerp(accentColor, Colors.white, 0.36)!
            : accentColor;
    return ReaderPanelColors(
      onSurface: const Color(0xFFEFF2F5),
      onSurfaceVariant: const Color(0xFFAAB4BE),
      faint: const Color(0xFF727D88),
      line: Colors.white.withValues(alpha: 0.11),
      controlFill: Colors.white.withValues(alpha: 0.08),
      controlActiveFill: Colors.white.withValues(alpha: 0.20),
      cardSurface: Colors.white.withValues(alpha: 0.06),
      accent: accent,
      accentSoft: accent.withValues(alpha: 0.20),
      isDarkGlass: true,
    );
  }

  factory ReaderPanelColors.fromPalette(ReaderReadingPalette palette) {
    final isDark = palette.surface.computeLuminance() < 0.35;
    return ReaderPanelColors(
      onSurface: palette.onSurface,
      onSurfaceVariant: palette.onSurfaceVariant,
      faint: palette.faint,
      line: palette.line,
      controlFill:
          isDark
              ? Colors.white.withValues(alpha: 0.08)
              : palette.onSurface.withValues(alpha: 0.08),
      controlActiveFill: palette.elevated,
      cardSurface:
          isDark
              ? Colors.white.withValues(alpha: 0.06)
              : palette.onSurface.withValues(alpha: 0.05),
      accent: palette.accent,
      accentSoft: palette.accentSoft,
      isDarkGlass: false,
    );
  }

  factory ReaderPanelColors.fromMobileEnv(MobileEnvPalette env) {
    final isLight = env.brightness == Brightness.light;
    return ReaderPanelColors(
      onSurface: env.ink,
      onSurfaceVariant: env.inkMuted,
      faint: env.inkFaint,
      line: env.line09,
      controlFill: env.segmentBg,
      controlActiveFill:
          isLight
              ? env.segmentActiveBg
              : MobileSurfaceTokens.segSelectedDarkGlass,
      cardSurface: env.surfaceTint,
      accent: env.accentInk,
      accentSoft: env.accent.withValues(alpha: 0.16),
      isDarkGlass: false,
    );
  }

  static ReaderPanelColors resolve(
    BuildContext context,
    ReaderReadingPalette palette,
  ) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<ReaderPanelSurfaceScope>();
    if (scope?.darkGlass ?? false) {
      return ReaderPanelColors.darkGlass(accentColor: palette.accent);
    }
    if (scope?.appSheetTheme ?? false) {
      return ReaderPanelColors.fromMobileEnv(context.env);
    }
    return ReaderPanelColors.fromPalette(palette);
  }
}

class ReaderPanelSurfaceScope extends InheritedWidget {
  const ReaderPanelSurfaceScope({
    required this.darkGlass,
    this.appSheetTheme = false,
    required super.child,
    super.key,
  });

  final bool darkGlass;
  final bool appSheetTheme;

  /// 是否处于桌面暗色毛玻璃浮层内，供只做取色分支的浮层组件直接判定。
  static bool isDarkGlass(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<ReaderPanelSurfaceScope>();
    return scope?.darkGlass ?? false;
  }

  /// 是否处于移动应用主题（m-sheet）底部面板内。
  static bool isAppSheetTheme(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<ReaderPanelSurfaceScope>();
    return scope?.appSheetTheme ?? false;
  }

  @override
  bool updateShouldNotify(ReaderPanelSurfaceScope oldWidget) =>
      oldWidget.darkGlass != darkGlass ||
      oldWidget.appSheetTheme != appSheetTheme;
}
