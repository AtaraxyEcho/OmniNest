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

/// 桌面端悬浮检视抽屉的完整主题表面色板，严格跟随浅色 / 护眼 / 深色纸面主题。
@immutable
class DesktopReaderSurfaceColors {
  const DesktopReaderSurfaceColors({
    required this.panelSurface,
    required this.panelSurfaceTranslucent,
    required this.cardSurface,
    required this.controlFill,
    required this.controlActiveFill,
    required this.hoverFill,
    required this.panelBorder,
    required this.line,
    required this.onSurface,
    required this.onSurfaceVariant,
    required this.faint,
    required this.accent,
    required this.accentSoft,
    required this.onAccent,
    required this.scrimColor,
    required this.shadowAmbient,
    required this.shadowKey,
    required this.isDark,
  });

  final Color panelSurface;
  final Color panelSurfaceTranslucent;
  final Color cardSurface;
  final Color controlFill;
  final Color controlActiveFill;
  final Color hoverFill;
  final Color panelBorder;
  final Color line;
  final Color onSurface;
  final Color onSurfaceVariant;
  final Color faint;
  final Color accent;
  final Color accentSoft;
  final Color onAccent;
  final Color scrimColor;
  final Color shadowAmbient;
  final Color shadowKey;
  final bool isDark;

  static const light = DesktopReaderSurfaceColors(
    panelSurface: Color(0xFFFBF9F4),
    panelSurfaceTranslucent: Color(0xF5FBF9F4),
    cardSurface: Color(0xFFF3EEE3),
    controlFill: Color(0xFFEBE4D7),
    controlActiveFill: Color(0xFFFFFFFF),
    hoverFill: Color(0x0D2B2620),
    panelBorder: Color(0x212B2620),
    line: Color(0x142B2620),
    onSurface: Color(0xFF26211B),
    onSurfaceVariant: Color(0xFF635B50),
    faint: Color(0xFF8E8679),
    accent: Color(0xFF21685D),
    accentSoft: Color(0x1A21685D),
    onAccent: Color(0xFFFFFFFF),
    scrimColor: Color(0x172B2620),
    shadowAmbient: Color(0x1F1E1912),
    shadowKey: Color(0x0F1E1912),
    isDark: false,
  );

  static const eyeCare = DesktopReaderSurfaceColors(
    panelSurface: Color(0xFFF4E9D2),
    panelSurfaceTranslucent: Color(0xF5F4E9D2),
    cardSurface: Color(0xFFEADBBF),
    controlFill: Color(0xFFE1CFAF),
    controlActiveFill: Color(0xFFFAF3E3),
    hoverFill: Color(0x0E3D2F1B),
    panelBorder: Color(0x243D2F1B),
    line: Color(0x173D2F1B),
    onSurface: Color(0xFF352815),
    onSurfaceVariant: Color(0xFF624E34),
    faint: Color(0xFF8B7558),
    accent: Color(0xFF236459),
    accentSoft: Color(0x1D236459),
    onAccent: Color(0xFFFAF5EB),
    scrimColor: Color(0x1C2E2314),
    shadowAmbient: Color(0x242D2111),
    shadowKey: Color(0x122D2111),
    isDark: false,
  );

  static const dark = DesktopReaderSurfaceColors(
    panelSurface: Color(0xFF23262C),
    panelSurfaceTranslucent: Color(0xF223262C),
    cardSurface: Color(0xFF2A2E35),
    controlFill: Color(0xFF1A1D22),
    controlActiveFill: Color(0xFF373C45),
    hoverFill: Color(0x12FFFFFF),
    panelBorder: Color(0x1CFFFFFF),
    line: Color(0x12FFFFFF),
    onSurface: Color(0xFFEAECEF),
    onSurfaceVariant: Color(0xFF9EA6B2),
    faint: Color(0xFF6E7785),
    accent: Color(0xFF8CC5B2),
    accentSoft: Color(0x208CC5B2),
    onAccent: Color(0xFF101815),
    scrimColor: Color(0x42000000),
    shadowAmbient: Color(0x52000000),
    shadowKey: Color(0x2E000000),
    isDark: true,
  );

  static const green = DesktopReaderSurfaceColors(
    panelSurface: Color(0xFFF2F6EF),
    panelSurfaceTranslucent: Color(0xF5F2F6EF),
    cardSurface: Color(0xFFE6EDE2),
    controlFill: Color(0xFFDCE4D7),
    controlActiveFill: Color(0xFFFAFDF8),
    hoverFill: Color(0x0D29322C),
    panelBorder: Color(0x202A3A30),
    line: Color(0x142A3A30),
    onSurface: Color(0xFF232C26),
    onSurfaceVariant: Color(0xFF5D6860),
    faint: Color(0xFF8C968E),
    accent: Color(0xFF326D56),
    accentSoft: Color(0x1A326D56),
    onAccent: Color(0xFFFFFFFF),
    scrimColor: Color(0x17213026),
    shadowAmbient: Color(0x1E1E2E24),
    shadowKey: Color(0x0F1E2E24),
    isDark: false,
  );

  static const comicLight = DesktopReaderSurfaceColors(
    panelSurface: Color(0xFFFAF9F6),
    panelSurfaceTranslucent: Color(0xF5FAF9F6),
    cardSurface: Color(0xFFEFECE6),
    controlFill: Color(0xFFE6E3DC),
    controlActiveFill: Color(0xFFFFFFFF),
    hoverFill: Color(0x0C1D1F1D),
    panelBorder: Color(0x1F1D1F1D),
    line: Color(0x121D1F1D),
    onSurface: Color(0xFF1D1F1D),
    onSurfaceVariant: Color(0xFF5E615C),
    faint: Color(0xFF8D908B),
    accent: Color(0xFF236459),
    accentSoft: Color(0x1A236459),
    onAccent: Color(0xFFFFFFFF),
    scrimColor: Color(0x161D1F1D),
    shadowAmbient: Color(0x1C181C19),
    shadowKey: Color(0x0E181C19),
    isDark: false,
  );

  static DesktopReaderSurfaceColors fromPalette(ReaderReadingPalette palette) {
    return switch (palette.id) {
      'light' => light,
      'eyeCare' => eyeCare,
      'green' => green,
      'comicLight' => comicLight,
      _ => dark,
    };
  }
}

/// 面板语义色板：自动适配桌面主题悬浮检视抽屉与移动端纸面抽屉，
/// 彻底消除浅色/护眼/绿色主题下的割裂感与可读性异常。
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
    this.isDesktopPanel = false,
    this.isDark = true,
    this.hoverFill = const Color(0x10FFFFFF),
    this.onAccent = const Color(0xFF0E1412),
    this.panelBorder = const Color(0x1AFFFFFF),
    this.panelSurface = const Color(0xFF23262C),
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
  final bool isDesktopPanel;
  final bool isDark;
  final Color hoverFill;
  final Color onAccent;
  final Color panelBorder;
  final Color panelSurface;

  factory ReaderPanelColors.desktopInspector(ReaderReadingPalette palette) {
    final surface = DesktopReaderSurfaceColors.fromPalette(palette);
    return ReaderPanelColors(
      onSurface: surface.onSurface,
      onSurfaceVariant: surface.onSurfaceVariant,
      faint: surface.faint,
      line: surface.line,
      controlFill: surface.controlFill,
      controlActiveFill: surface.controlActiveFill,
      cardSurface: surface.cardSurface,
      accent: surface.accent,
      accentSoft: surface.accentSoft,
      isDarkGlass: surface.isDark,
      isDesktopPanel: true,
      isDark: surface.isDark,
      hoverFill: surface.hoverFill,
      onAccent: surface.onAccent,
      panelBorder: surface.panelBorder,
      panelSurface: surface.panelSurface,
    );
  }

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
      isDesktopPanel: false,
      isDark: true,
      hoverFill: Colors.white.withValues(alpha: 0.08),
      onAccent: ReaderReadingPalette.onAccentInk,
      panelBorder: Colors.white.withValues(alpha: 0.12),
      panelSurface: ReaderReadingPalette.desktopPopoverGlass,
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
      isDesktopPanel: false,
      isDark: isDark,
      hoverFill:
          isDark
              ? Colors.white.withValues(alpha: 0.07)
              : palette.onSurface.withValues(alpha: 0.05),
      onAccent: isDark ? ReaderReadingPalette.onAccentInk : Colors.white,
      panelBorder: palette.line,
      panelSurface: palette.glassSolid,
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
      isDesktopPanel: false,
      isDark: !isLight,
      hoverFill: env.surfaceTint,
      onAccent: isLight ? Colors.white : ReaderReadingPalette.onAccentInk,
      panelBorder: env.line09,
      panelSurface: env.sheetSolid,
    );
  }

  static ReaderPanelColors resolve(
    BuildContext context,
    ReaderReadingPalette palette,
  ) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<ReaderPanelSurfaceScope>();
    if (scope?.desktopPanel ?? false) {
      return ReaderPanelColors.desktopInspector(scope!.palette ?? palette);
    }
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
    this.desktopPanel = false,
    this.palette,
    required super.child,
    super.key,
  });

  final bool darkGlass;
  final bool appSheetTheme;
  final bool desktopPanel;
  final ReaderReadingPalette? palette;

  /// 是否处于暗色浮层内，供只做取色分支的浮层组件直接判定。
  static bool isDarkGlass(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<ReaderPanelSurfaceScope>();
    return scope?.darkGlass ?? false;
  }

  /// 是否处于桌面悬浮检视抽屉内。
  static bool isDesktopPanel(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<ReaderPanelSurfaceScope>();
    return scope?.desktopPanel ?? false;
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
      oldWidget.appSheetTheme != appSheetTheme ||
      oldWidget.desktopPanel != desktopPanel ||
      oldWidget.palette != palette;
}
