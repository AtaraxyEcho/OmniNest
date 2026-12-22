part of 'mobile_env_palette.dart';

/// 原型 `src/mobile/surface.css` Pure-Neutral Apple/iOS Solid 双极性色板，
/// 以及 `src/mobile/glass.css:91-122` 浅色玻璃 + 暗壁纸透明水晶卡常量。
abstract final class MobileSurfaceTokens {
  static const Color crystalGlassTop = Color(0x2EFFFFFF);
  static const Color crystalGlassMid = Color(0x0FFFFFFF);
  static const Color crystalGlassBottom = Color(0x1CFFFFFF);
  static const Color crystalGlassBorder = Color(0x4DFFFFFF);
  static const Color crystalGlassFill = Color(0x24FFFFFF);
  static const Color crystalGlassInk = Color(0xFFFFFFFF);
  static const Color crystalGlassMuted = Color(0xD1FFFFFF);

  /// 常规分段控件选中滑块中性色（`glass.css:38-41` / `surface.css:24, 56`）。
  static const Color segSelectedDarkGlass = Color(0x33FFFFFF);
  static const Color segSelectedLightGlass = Color(0xEBFFFFFF);
  static const Color segSelectedDarkSolid = Color(0xFF323236);
  static const Color segSelectedLightSolid = Color(0xFFFFFFFF);

  /// 滚动顶栏与全屏浮层/抽屉的 G1 玻璃与 Solid 实底语义常量（`glass.css:26-32, 66-72` / `surface.css:18, 50`）。
  static const Color solidBarDark = Color(0xFF121214);
  static const Color solidBarLight = Color(0xFFF2F2F7);
  static const Color g3SheetDark = Color(0xBD141418);
  static const Color g3SheetLight = Color(0xDBF8F9FC);
  static const Color gOverlayDark = Color(0xD60E0F13);
  static const Color gOverlayLight = Color(0xE6F4F5F9);
  static const Color gHeaderDark = Color(0x8A101014);
  static const Color gHeaderLight = Color(0xA3F5F6FA);

  /// 浅色玻璃无壁纸中性空气感画布（`glass.css:154-158`）。
  static const Color lightAirTop = Color(0xFFFFFFFF);
  static const Color lightAirMid = Color(0xFFF1F3F7);
  static const Color lightAirBottom = Color(0xFFE5E9F0);
  static const Color lightAirGlow = Color(0x4DBAD0E8);
  static const Color lightAirGlowTransparent = Color(0x00BAD0E8);

  /// 实景照片上方文字可读性投影（`light.css:58-62`）。
  static const Color photoHeroTextShadow = Color(0x73000000);
}

const MobileEnvPalette _mobileDarkSolidPalette = MobileEnvPalette(
  brightness: Brightness.dark,
  stage: Color(0xFF0A0A0C),
  stageSolid: Color(0xFF0A0A0C),
  ink: Color(0xFFF5F5F7),
  inkMuted: Color(0xFF8E8E93),
  inkFaint: Color(0x9EF5F5F7),
  groupLabelInk: Color(0x8CF5F5F7),
  eyebrowInk: Color(0xFF8E8E93),
  ink40: Color(0x66F5F5F7),
  white52: Color(0x85FFFFFF),
  white46: Color(0x75FFFFFF),
  white43: Color(0x6EFFFFFF),
  white70: Color(0xB3FFFFFF),
  white78: Color(0xC7FFFFFF),
  line13: Color(0x1FFFFFFF),
  line10: Color(0x17FFFFFF),
  line07: Color(0x13FFFFFF),
  line09: Color(0x14FFFFFF),
  line15: Color(0x24FFFFFF),
  line25: Color(0x3DFFFFFF),
  line12: Color(0x1FFFFFFF),
  accent: Color(0xFFB8C4A6),
  accentInk: Color(0xFFB8C4A6),
  onAccent: Color(0xFF172014),
  onAccentDeep: Color(0xFF151C13),
  statusWarning: Color(0xFFE9BD7C),
  statusDanger: Color(0xFFE69696),
  segmentBg: Color(0xFF121214),
  actionFill: Color(0xFFB8C4A6),
  actionFillInk: Color(0xFF172014),
  segmentActiveBg: Color(0xFF323236),
  appearanceOptionBg: Color(0xFF242426),
  appearanceOptionBorder: Color(0x1FFFFFFF),
  appearanceOptionInk: Color(0xB3F5F5F7),
  microLabelInk: Color(0xFF8E8E93),
  settingIconBg: Color(0x1AB8C4A6),
  segmentActiveInk: Color(0xFFF5F5F7),
  segmentBorder: Color(0x14FFFFFF),
  switchOn: Color(0xFFB8C4A6),
  switchOff: Color(0xFF2C2C2E),
  switchKnobOff: Color(0xFFF5F5F7),
  switchKnobOn: Color(0xFFFFFFFF),
  iconButtonGlass: Color(0xFF2C2C2E),
  posterPlayBg: Color(0xFFF5F5F7),
  posterPlayFg: Color(0xFF111113),
  searchOverlayBg: Color(0xFF0A0A0C),
  modalScrim: Color(0x990A0A0C),
  surfaceGlass: Color(0xFF1C1C1E),
  surfaceRaised: Color(0xFF242426),
  surfaceTint: Color(0xFF2C2C2E),
  elevShadow: Color(0x59000000),
  cardGlow: Color(0x00000000),
  pillGlow: Color(0x00000000),
  artworkGlow: Color(0x33000000),
  navGlass: Color(0xFF161618),
  miniPlayer: Color(0xFF1C1C1F),
  sheetSolid: Color(0xFF1C1C1E),
  sheetGlow: Color(0x8C000000),
  focusGradientStart: Color(0xFF1C1C1E),
  focusGradientEnd: Color(0xFF1C1C1E),
  sceneVeilTop: Color(0x0D0A0A0C),
  sceneVeilBottom: Color(0xFF1C1C1E),
  heroGlow: Color(0x8A000000),
  featureHeroStart: Color(0xFF242426),
  featureHeroEnd: Color(0xFF1C1C1E),
  featureHeroLine: Color(0x1FFFFFFF),
  featureHeroIconBg: Color(0xFF2C2C2E),
  metricCell: Color(0xFF1C1C1E),
  avatarBg: Color(0xFFD6C0A9),
  avatarFg: Color(0xFF2C211A),
  bookMiniBg: Color(0xFFD8CFB5),
  bookMiniFg: Color(0xFF27261F),
  bookMiniSpine: Color(0xFF948F7D),
  folderGlyph: Color(0xFF91BAF2),
  folderGlyphBg: Color(0x2B4C84D2),
  storageProgressFill: Color(0xFF8FB6EC),
  storageCloud: Color(0xFFB9D2FF),
  storageCloudBg: Color(0x295D8EE0),
  readerCoverBg: Color(0xFFD5CCAD),
  readerCoverSpine: Color(0xFF827D6C),
  readerCoverFg: Color(0xFF2C2C26),
  selectionBar: Color(0xFFB8C4A6),
  onSelectionBar: Color(0xFF162014),
  buttonInk: Color(0xFFF5F5F7),
  onButtonInk: Color(0xFF111113),
);

const MobileEnvPalette _mobileLightSolidPalette = MobileEnvPalette(
  brightness: Brightness.light,
  stage: Color(0xFFF2F2F7),
  stageSolid: Color(0xFFF2F2F7),
  ink: Color(0xFF111113),
  inkMuted: Color(0xFF6C6C70),
  inkFaint: Color(0x9E111113),
  groupLabelInk: Color(0x9E111113),
  eyebrowInk: Color(0xFF4B633C),
  ink40: Color(0x66111113),
  white52: Color(0xB3111113),
  white46: Color(0xFF6C6C70),
  white43: Color(0x6E111113),
  white70: Color(0xB3111113),
  white78: Color(0xC7111113),
  line13: Color(0x17000000),
  line10: Color(0x14000000),
  line07: Color(0x0E000000),
  line09: Color(0x11000000),
  line15: Color(0x1C000000),
  line25: Color(0x33000000),
  line12: Color(0x16000000),
  accent: Color(0xFF4B633C),
  accentInk: Color(0xFF4B633C),
  onAccent: Color(0xFFFFFFFF),
  onAccentDeep: Color(0xFFFFFFFF),
  statusWarning: Color(0xFF7A5200),
  statusDanger: Color(0xFFBA1A1A),
  segmentBg: Color(0xFFE5E5EA),
  actionFill: Color(0xFF4B633C),
  actionFillInk: Color(0xFFFFFFFF),
  segmentActiveBg: Color(0xFFFFFFFF),
  appearanceOptionBg: Color(0xFFFFFFFF),
  appearanceOptionBorder: Color(0x11000000),
  appearanceOptionInk: Color(0xB8111113),
  microLabelInk: Color(0xFF6C6C70),
  settingIconBg: Color(0xFFE5E5EA),
  segmentActiveInk: Color(0xFF111113),
  segmentBorder: Color(0x0E000000),
  switchOn: Color(0xFF4B633C),
  switchOff: Color(0xFFD1D1D6),
  switchKnobOff: Color(0xFFFFFFFF),
  switchKnobOn: Color(0xFFFFFFFF),
  iconButtonGlass: Color(0xFFE5E5EA),
  posterPlayBg: Color(0xFFFFFFFF),
  posterPlayFg: Color(0xFF111113),
  searchOverlayBg: Color(0xFFF2F2F7),
  modalScrim: Color(0x47111113),
  surfaceGlass: Color(0xFFFFFFFF),
  surfaceRaised: Color(0xFFFFFFFF),
  surfaceTint: Color(0xFFE5E5EA),
  elevShadow: Color(0x14000000),
  cardGlow: Color(0x0A000000),
  pillGlow: Color(0x0A000000),
  artworkGlow: Color(0x14000000),
  navGlass: Color(0xFFFFFFFF),
  miniPlayer: Color(0xFFFFFFFF),
  sheetSolid: Color(0xFFF2F2F7),
  sheetGlow: Color(0x1F000000),
  focusGradientStart: Color(0xFFFFFFFF),
  focusGradientEnd: Color(0xFFFFFFFF),
  sceneVeilTop: Color(0x00F2F2F7),
  sceneVeilBottom: Color(0x99F2F2F7),
  heroGlow: Color(0x26000000),
  featureHeroStart: Color(0xFFFFFFFF),
  featureHeroEnd: Color(0xFFFFFFFF),
  featureHeroLine: Color(0x11000000),
  featureHeroIconBg: Color(0xFFE5E5EA),
  metricCell: Color(0xFFFFFFFF),
  avatarBg: Color(0xFFD6C0A9),
  avatarFg: Color(0xFF2C211A),
  bookMiniBg: Color(0xFFD8CFB5),
  bookMiniFg: Color(0xFF111113),
  bookMiniSpine: Color(0xFF948F7D),
  folderGlyph: Color(0xFF5B45C4),
  folderGlyphBg: Color(0xFFEBE7FB),
  storageProgressFill: Color(0xFF3B82D6),
  storageCloud: Color(0xFF1F5FB8),
  storageCloudBg: Color(0xFFE1EDFB),
  readerCoverBg: Color(0xFFD5CCAD),
  readerCoverSpine: Color(0xFF827D6C),
  readerCoverFg: Color(0xFF111113),
  selectionBar: Color(0xFF4B633C),
  onSelectionBar: Color(0xFFFFFFFF),
  buttonInk: Color(0xFFFFFFFF),
  onButtonInk: Color(0xFF111113),
);
