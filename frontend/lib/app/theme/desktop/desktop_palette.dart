import 'package:material_ui/material_ui.dart';

export 'package:omninest/app/appearance/domain/appearance_accent.dart';

/// 桌面/Web 端设计稿色板。
///
/// 逐值对应桌面样例 `src/desktop/desktop.css` 的 `.root[data-theme]` 令牌，
/// 与移动端色板完全分离：移动壳层不读本文件，桌面重构因此不会漂移到手机。
///
/// 强调色档位逐值取自样例 `Settings.tsx:14`，包括样例明确提供的 Iris 选项。
abstract final class DesktopPalette {
  // ── 强调色档（quiet.css:135-138 跨端统一四强调色板）──────────────────
  static const Color sageDark = Color(0xFFB8C4A6);
  static const Color sageLight = Color(0xFF4B633C);
  static const Color sageDarkInk = Color(0xFF141C12);
  static const Color mistDark = Color(0xFF8FB2D6);
  static const Color mistLight = Color(0xFF3A6694);
  static const Color mistDarkInk = Color(0xFF0E1722);
  static const Color copperDark = Color(0xFFD6A67A);
  static const Color copperLight = Color(0xFF945724);
  static const Color copperDarkInk = Color(0xFF1F140A);
  static const Color irisDark = Color(0xFFA99BD8);
  static const Color irisLight = Color(0xFF6552A8);
  static const Color irisDarkInk = Color(0xFF161224);

  // ── 深色主题（quiet.css:2-8 暖矿物灰炭色系）─────────────────────────
  static const Color bgDark = Color(0xFF141514);
  static const Color bg2Dark = Color(0xFF191A18);

  /// 登录页与启动页深色样例的径向起始色（`desktop.css:494` / `Auth.tsx`）。
  static const Color authGlowDark = Color(0xFF14201D);
  static const Color panelBaseDark = Color(0xFF1D1E1B);
  static const Color panelSolidDark = Color(0xFF20211E);

  /// 桌面主内容区 `.main .card` 深色基底（`polish.css:660`：`rgba(14, 18, 22, .58)`）。
  static const Color cardBaseDark = Color(0xFF0E1216);

  /// `.drawer` 通用左侧阴影。
  static const Color drawerShadow = Color(0x99000000);
  static const Color popBaseDark = Color(0xFF232420);
  static const Color textDark = Color(0xFFEBECE5);
  static const Color text2Dark = Color(0xFFADAFA6);
  static const Color text3Dark = Color(0xFF95988F);
  static const Color accentInkDark = Color(0xFF141C12);
  static const Color warmDark = Color(0xFFC0AB89);
  static const Color veilDark = Color(0xFF080B0E);
  static const Color raiseBaseDark = Color(0xFFE5E5D0);
  static const Color shadowDark = Color(0xA6000000);
  static const Color shadowSoftDark = Color(0x4D000000);

  // ── 浅色主题（quiet.css:188 + legible.css:44 暖亚麻石纸色系）─────────
  static const Color bgLight = Color(0xFFECEAE2);
  static const Color bg2Light = Color(0xFFE4E2D9);
  static const Color panelSolidLight = Color(0xFFFDFCF9);
  static const Color panelBaseLight = Color(0xFFFBFAF6);
  static const Color popBaseLight = Color(0xFFFCFDFB);
  static const Color textLight = Color(0xFF232720);
  static const Color text2Light = Color(0xFF3B4638);
  static const Color text3Light = Color(0xFF515D4C);
  static const Color accentInkLight = Color(0xFFFFFFFF);
  static const Color warmLight = Color(0xFF85582C);
  static const Color veilLight = Color(0xFFEEF0EC);
  static const Color backdropDimDark = Color(0xFF05080A);
  static const Color backdropDimLight = Color(0xFFF3F2ED);
  static const Color lightGlassCardTop = Color(0xA3FFFFFF);
  static const Color lightGlassCardBottom = Color(0x75F8FBF9);
  static const Color lightGlassCardBorder = Color(0x75FFFFFF);
  static const Color lightGlassCardShadow = Color(0x470A120E);
  static const Color canvasDarkText = Color(0xFF151C19);
  static const Color canvasDarkText2 = Color(0xFF2F3C35);
  static const Color canvasDarkText3 = Color(0xFF46544C);
  static const Color wallpaperControlSolidFill = Color(0xB8080C10);
  static const Color wallpaperControlSolidHover = Color(0xD6080C10);
  static const Color wallpaperControlGlassTop = Color(0x33FFFFFF);
  static const Color wallpaperControlGlassBottom = Color(0x1AFFFFFF);
  static const Color wallpaperControlGlassHover = Color(0x3DFFFFFF);
  static const Color wallpaperControlBorder = Color(0x42FFFFFF);
  static const Color wallpaperControlSegIndicator = Color(0x47FFFFFF);
  static const Color wallpaperControlInk = Color(0xFFFFFFFF);
  static const Color wallpaperControlInkMuted = Color(0xE0FFFFFF);
  static const Color brightWallpaperControlGlass = Color(0xC2FAFCF8);
  static const Color brightWallpaperControlHover = Color(0xE0FFFFFF);
  static const Color brightWallpaperControlBorder = Color(0x8FFFFFFF);
  static const Color brightWallpaperSegIndicator = Color(0xFFFFFFFF);
  static const Color wallpaperTextShadowNear = Color(0x85000000);
  static const Color wallpaperTextShadowFar = Color(0x52000000);

  // ── 8 态桌面控件光学玻璃与哑光实底令牌 ─────────────────────────────
  // 1) Dark + Glass + Dark Wallpaper（深烟光学磨砂）
  static const Color darkGlassControlFill = Color(0x8A0B1014);
  static const Color darkGlassControlHover = Color(0xB30B1014);
  static const Color darkGlassControlSubtle = Color(0x590B1014);
  static const Color darkGlassControlBorder = Color(0x33FFFFFF);
  static const Color darkGlassControlBorderHover = Color(0x52FFFFFF);
  static const Color darkGlassSegThumb = Color(0x38FFFFFF);
  static const Color darkGlassSegThumbBorder = Color(0x47FFFFFF);

  // 2) Light + Glass + Dark Wallpaper（晶透烟玻璃，与顶栏/侧栏同源）
  static const Color lightOnDarkGlassControlFill = Color(0x6610161C);
  static const Color lightOnDarkGlassControlHover = Color(0x8A10161C);
  static const Color lightOnDarkGlassControlSubtle = Color(0x4710161C);
  static const Color lightOnDarkGlassControlBorder = Color(0x47FFFFFF);
  static const Color lightOnDarkGlassSegThumb = Color(0x47FFFFFF);

  // 3) Bright Wallpaper + Glass（柔白霜玻璃）
  static const Color brightGlassControlFill = Color(0xBAFAFCF9);
  static const Color brightGlassControlHover = Color(0xE0FFFFFF);
  static const Color brightGlassControlSubtle = Color(0x99FAFCF9);
  static const Color brightGlassControlBorder = Color(0x2414201A);
  static const Color brightGlassSegThumb = Color(0xFFFFFFFF);
  static const Color brightGlassSegThumbShadow = Color(0x2414201A);

  // 4) 无壁纸 / 卡片内 / Solid 哑光分段凹槽与抬升滑块（零模糊高触感）
  static const Color lightMatteSegTrack = Color(0x1418241E);
  static const Color lightMatteSegTrackSubtle = Color(0x0D18241E);
  static const Color lightMatteSegTrackBorder = Color(0x1418241E);
  static const Color lightMatteSegThumb = Color(0xF2FFFFFF);
  static const Color lightMatteSegThumbSubtle = Color(0xCCFFFFFF);
  static const Color lightMatteSegThumbBorder = Color(0x1718241E);
  static const Color lightMatteSegThumbShadow = Color(0x1818241E);
  static const Color lightCardControlFill = Color(0x1218241E);
  static const Color lightCardControlHover = Color(0x1E18241E);
  static const Color lightCardFieldFill = Color(0x88FFFFFF);
  static const Color lightCardFieldFocus = Color(0xD9FFFFFF);
  static const Color darkMatteSegTrack = Color(0xFF191A18);
  static const Color darkCardSegTrack = Color(0x52080B0A);
  static const Color darkCardSegTrackSubtle = Color(0x33080B0A);
  static const Color darkMatteSegThumb = Color(0xFF2B2D29);
  static const Color darkSolidSegThumb = Color(0xFF333530);
  static const Color darkMatteSegThumbBorder = Color(0x1EFFFFFF);
  static const Color solidWallpaperShadowDark = Color(0x4A000000);
  static const Color solidWallpaperShadowLight = Color(0x1F18241E);

  static const Color filesMainSurfaceLight = Color(0xCCF7F9F6);
  static const Color filesHeadSurfaceLight = Color(0xEBF7F9F6);
  static const Color raiseBaseLight = Color(0xFF18241E);
  static const Color lineBaseLight = Color(0xFF363E2B);
  static const Color shadowLight = Color(0x59283730);
  static const Color shadowSoftLight = Color(0x1A283730);

  // ── Quiet Space 首页模块台账强调色（quiet.css:211）──────────────────
  static const Color shortcutMovies = Color(0xFFC9966A);
  static const Color shortcutMusic = Color(0xFFA58FA8);
  static const Color shortcutPhotos = Color(0xFF7FA08D);
  static const Color shortcutReader = Color(0xFFB8AA78);

  // ── Quiet Space 路由环境光池色（Shell.tsx:25-29）────────────────────
  static const Color quietLightHome = Color(0xFFA48861);
  static const Color quietLightMovies = Color(0xFFC58C5C);
  static const Color quietLightPhotos = Color(0xFF827C6C);
  static const Color quietLightReader = Color(0xFFB59870);
  static const Color quietLightNeutral = Color(0xFF7A827B);

  // ── Quiet Hero 视窗与天气玻璃前景色（quiet.css:52, 169-171）─────────
  static const Color quietWindowBase = Color(0xFF4D5349);
  static const Color quietWindowInk = Color(0xFFF6F4EA);
  static const Color quietWindowDot = Color(0xFFF3E9CC);
  static const Color quietWeatherIcon = Color(0xFFF3E2BD);
  static const Color weatherSunTop = Color(0xFFFFF0A8);
  static const Color weatherSunBottom = Color(0xFFF3B342);
  static const Color weatherMoonTop = Color(0xFFFAF0D1);
  static const Color weatherMoonBottom = Color(0xFFD6C08E);
  static const Color weatherCloudTop = Color(0xFFFCFDFF);
  static const Color weatherCloudBottom = Color(0xFFDCE5EE);
  static const Color weatherCloudBackTop = Color(0xB8EEF4FA);
  static const Color weatherCloudBackBottom = Color(0x70C6D5E4);
  static const Color weatherCloudStormTop = Color(0xFFE3EAF2);
  static const Color weatherCloudStormBottom = Color(0xFF9EB0C4);
  static const Color weatherRainDrop = Color(0xFF96D4FF);
  static const Color weatherBolt = Color(0xFFFFD86B);
  static const Color weatherSnow = Color(0xFFEBF5FF);
  static const Color quietWindowCornerScrimNear = Color(0x7809100E);
  static const Color quietWindowCornerScrimMid = Color(0x2E09100E);
  static const Color quietWindowCornerScrimClear = Color(0x0009100E);
  static const Color quietWeatherShadowNear = Color(0x99000000);
  static const Color quietWeatherShadowFar = Color(0x59000000);

  /// 弹窗/抽屉遮罩（样例 `--scrim-bg: rgba(4,7,9,.4)`）。
  static const Color scrim = Color(0x66040809);

  /// Solid 模式弹窗遮罩（样例 `surface.css:5, 9`：`rgba(4,7,9,.62)` / `rgba(20,28,24,.42)`）。
  static const Color solidScrimDark = Color(0x9E040709);
  static const Color solidScrimLight = Color(0x6B141C18);

  /// Solid 模式浮于影像之上的深底控件（样例 `surface.css:6, 28-30`）。
  static const Color solidGlassFill = Color(0xBD080A0C);
  static const Color solidGlassFillHover = Color(0xD8080A0C);
  static const Color solidGlassEdge = Color(0x29FFFFFF);
  static const Color solidGlassInk = Color(0xFFF6F6F2);

  /// Solid 模式浅色卡片与弹窗纯白底（`surface.css:10` / `playerctl.css:159`）。
  static const Color solidPanelLight = Color(0xFFFAF9F5);
  static const Color solidPopLight = Color(0xFFFFFFFF);
  static const Color solidPlayerDark = Color(0xFF14171A);
  static const Color solidVolumePopDark = Color(0xFF171B20);
  static const Color solidVolumePopLight = Color(0xFFFFFFFF);

  /// 浅色模式高对比语义状态标签（`legible.css:163-165`）。
  static const Color tagOkLight = Color(0xFF195630);
  static const Color tagOkBgLight = Color(0x1F1C5C34);
  static const Color tagOkLineLight = Color(0x421C5C34);
  static const Color tagWarnLight = Color(0xFF874C0C);
  static const Color tagWarnBgLight = Color(0x219A5A12);
  static const Color tagWarnLineLight = Color(0x479A5A12);
  static const Color tagBadLight = Color(0xFF9C2220);
  static const Color tagBadBgLight = Color(0x1FA62926);
  static const Color tagBadLineLight = Color(0x42A62926);

  /// 桌面播放栏收藏红心与音质浮层底色（`playerctl.css:313-314, 480, 490`）。
  static const Color playerLikedDark = Color(0xFFFF6B87);
  static const Color playerLikedLight = Color(0xFFD93A5E);
  static const Color qualityPopDark = Color(0xF014191C);
  static const Color qualityPopLight = Color(0xF2FAFCF9);

  /// 已有一层弹层时的浅遮罩（样例 `desktop.css:140` 的 `.2` alpha）。
  static const Color scrimNested = Color(0x33040809);

  // ── 语义色（样例 .tag / .toast / .btn.danger）───────────────────────
  static const Color ok = Color(0xFF7FCF9F);
  static const Color okSeed = Color(0xFF6FBF8F);
  static const Color warn = Color(0xFFE0A05A);
  static const Color bad = Color(0xFFE57A74);
  static const Color badSeed = Color(0xFFE0655F);
  static const Color info = Color(0xFF7FB0E0);
  static const Color danger = Color(0xFFC9534B);
  static const Color liked = Color(0xFFE0777A);
  static const Color likedImmersive = Color(0xFFFF6B8B);
  static const Color photoHeart = Color(0xFFFF3B52);
  static const Color photoHeartBg = Color(0x520C0E10);

  // ── 文件类别色（深色柔亮 / 浅色高对比，确保玻璃与实底卡面清晰辨识）─────
  static const Color kindFolder = Color(0xFFE0B17A);
  static const Color kindFolderLight = Color(0xFFB36B1E);
  static const Color kindDocument = Color(0xFFE0918B);
  static const Color kindDocumentLight = Color(0xFFC0453E);
  static const Color kindVideo = Color(0xFFE0BA6E);
  static const Color kindVideoLight = Color(0xFF9F7014);
  static const Color kindAudio = Color(0xFF7EC2D0);
  static const Color kindAudioLight = Color(0xFF1F788A);
  static const Color kindImage = Color(0xFF88CAA2);
  static const Color kindImageLight = Color(0xFF287D55);
  static const Color kindText = Color(0xFFB0ABE0);
  static const Color kindTextLight = Color(0xFF5A52A8);
  static const Color kindArchive = Color(0xFFD99E68);
  static const Color kindArchiveLight = Color(0xFFA65E1A);

  /// 存储分布图的类别色，对应样例 `data.ts:157` 的固定类别色。
  static const Color storageVideo = Color(0xFFC58C5C);
  static const Color storagePhotos = Color(0xFF6F9A93);
  static const Color storageMusic = Color(0xFF8B7AA5);
  static const Color storageDocuments = Color(0xFF6D8BB0);

  // ── 环境光斑（样例 .blob.b3）───────────────────────────────────────
  static const Color ambientCool = Color(0xFF5D6FA8);

  /// 样例 `.grain` 的 5% 叠加噪点。
  static const Color grain = Color(0x0DFFFFFF);

  /// hero 的两道压暗（样例 `.sky-shade`），保证白字在任何天象上可读。
  static const Color heroShade = Color(0x8C050A12);
  static const Color heroShadeSoft = Color(0x80050A12);
  static const Color heroShadeClear = Color(0x00050A12);

  // ── 沉浸舞台（样例 .video / .viewer / .np / .pl-hero 的底色）───────────
  static const Color stageBlack = Color(0xFF05080A);
  static const Color playerBlack = Color(0xFF07090B);
  static const Color placesHeroDark = Color(0xFF070A0C);
  static const Color placesHeroChipInkDark = Color(0xFF0B0D0F);
  static const Color placesHeroLight = Color(0xFFF3F5F1);
  static const Color onStage = Color(0xFFFFFFFF);

  // ── 阅读器纸张（样例 .bookview 三档）───────────────────────────────
  static const Color paperPlain = Color(0xFFF6F1E4);
  static const Color inkPlain = Color(0xFF2B2620);
  static const Color deskPlain = Color(0xFF1B1F22);
  static const Color paperEdgePlain = Color(0xFFE4DCC8);
  static const Color paperSepia = Color(0xFFEAD9B6);
  static const Color inkSepia = Color(0xFF3D2F1B);
  static const Color deskSepia = Color(0xFF2A2118);
  static const Color paperEdgeSepia = Color(0xFFD6C196);
  static const Color paperNight = Color(0xFF1C2024);
  static const Color inkNight = Color(0xFFC9CDC8);
  static const Color deskNight = Color(0xFF0B0D0F);
  static const Color paperEdgeNight = Color(0xFF14171A);

  // ── 头像与人物（样例 .cast i / .avatar.sm）─────────────────────────
  static const Color portrait = Color(0xFFD6C0A9);
  static const Color portraitInk = Color(0xFF2C211A);

  // ── 高亮批注（样例 Reader.tsx .hl --c）─────────────────────────────
  static const Color highlightAmber = Color(0xFFF2D36B);

  // ── 首页天象（样例 Sky.tsx 的时段渐变与降水配色）───────────────────
  static const Color skyNightTop = Color(0xFF070B16);
  static const Color skyNightMid = Color(0xFF111A2E);
  static const Color skyNightLow = Color(0xFF1D2A40);
  static const Color skyDawnTop = Color(0xFF2A3550);
  static const Color skyDawnMid = Color(0xFFA77F78);
  static const Color skyDawnLow = Color(0xFFE4B48C);
  static const Color skyDayTop = Color(0xFF3D6F9E);
  static const Color skyDayMid = Color(0xFF7FA9C8);
  static const Color skyDayLow = Color(0xFFCFE0E6);
  static const Color skyDuskTop = Color(0xFF2C3E66);
  static const Color skyDuskMid = Color(0xFFA8728A);
  static const Color skyDuskLow = Color(0xFFEFAC7A);
  static const Color skyLateTop = Color(0xFF3A4766);
  static const Color skyLateMid = Color(0xFF6B6A86);
  static const Color skyLateLow = Color(0xFFA58A8C);
  static const Color skyOvercastDay = Color(0xFF7B8793);
  static const Color skyOvercastNight = Color(0xFF161D2A);
  static const Color sunGlow = Color(0xFFFFD696);
  static const Color sunBody = Color(0xFFFFE7BD);
  static const Color moonGlow = Color(0xFFBECDFF);
  static const Color moonBody = Color(0xFFE8EEFF);
  static const Color cloudHeavyDay = Color(0xFF96A0AF);
  static const Color cloudLightDay = Color(0xFFFFFFFF);
  static const Color cloudHeavyNight = Color(0xFF374054);
  static const Color cloudLightNight = Color(0xFF5A6482);
  static const Color fogDay = Color(0xFFE1E8EC);
  static const Color fogNight = Color(0xFF465268);
  static const Color precipitation = Color(0xFFC8D7EB);
  static const Color ridgeFarDay = Color(0xFF4A6A7C);
  static const Color ridgeMidDay = Color(0xFF2F4A58);
  static const Color ridgeNearDay = Color(0xFF1B2F3A);
  static const Color ridgeFarNight = Color(0xFF101A2C);
  static const Color ridgeMidNight = Color(0xFF0B1220);
  static const Color ridgeNearNight = Color(0xFF070D17);

  /// 图书纸封的取色轮转：样例给每本书一个 tone/ink，真实书目没有这两个
  /// 字段，按 id 稳定取色，同一本书每次进页面颜色不变。
  static const List<({Color tone, Color ink})> bookTones = [
    (tone: Color(0xFFC9B97F), ink: Color(0xFF2B2924)),
    (tone: Color(0xFF8F988D), ink: Color(0xFF161C19)),
    (tone: Color(0xFFC4AEA2), ink: Color(0xFF2C211A)),
    (tone: Color(0xFFD5CCAD), ink: Color(0xFF2C2C26)),
    (tone: Color(0xFF9FB3A8), ink: Color(0xFF17211C)),
    (tone: Color(0xFFD8C3A5), ink: Color(0xFF2E2419)),
  ];

  /// 按稳定标识取纸封配色。
  static ({Color tone, Color ink}) bookToneFor(String id) {
    var hash = 7;
    for (final unit in id.codeUnits) {
      hash = (hash * 31 + unit) & 0x7FFFFFFF;
    }
    return bookTones[hash % bookTones.length];
  }
}
