import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/environment.dart';
import 'package:omninest/app/environment_providers.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/mobile_shell/mobile_account_sheet.dart';
import 'package:omninest/app/mobile_shell/mobile_ambient_header_left.dart';
import 'package:omninest/app/mobile_shell/mobile_app_shell.dart';
import 'package:omninest/app/mobile_shell/mobile_navigation_config.dart';
import 'package:omninest/app/mobile_shell/mobile_shell_feature_bindings.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_optical_glass_tokens.dart';
import 'package:omninest/core/widgets/brand_logo.dart';
import 'package:omninest/core/widgets/mobile_floating_glass_chrome.dart';
import 'package:omninest/core/widgets/mobile_glass_painters.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/notifications/application/notification_controller.dart';
import 'package:omninest/features/music/application/music_audio_playback.dart';
import 'package:omninest/features/music/application/music_playback_session.dart';
import 'package:omninest/features/music/application/music_spectrum_frame.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

/// 移动端壳层 chrome 规范测试（360×860 视口，配色取自设计原型）：
/// - 一级导航为四个空间：首页·媒体库·阅读·文件（浮动胶囊底栏）；
/// - 顶栏无背景：元素直接呈现在环境上，仅搜索 + 头像两个动作；
/// - 底栏为 0.78 烟熏玻璃胶囊（70 高、左右 12 留边、max(12, inset) 底距），
///   选中胶囊为原型 lime 强调色；
/// - 壳层极性只由外观设置（根主题明暗）决定，壁纸在场也不参与判定。
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  const branchKeys = <String, Key>{
    '/portal': Key('branch-portal'),
    '/library': Key('branch-library'),
    '/reader': Key('branch-reader'),
    '/files': Key('branch-files'),
  };

  Widget host({
    required String initialLocation,
    Brightness brightness = Brightness.dark,
    bool backdropActive = false,
    bool filesSubpageActive = false,
  }) {
    final router = GoRouter(
      initialLocation: initialLocation,
      routes: [
        StatefulShellRoute.indexedStack(
          builder:
              (context, state, navigationShell) =>
                  MobileAppShell(navigationShell: navigationShell),
          branches: [
            for (final entry in branchKeys.entries)
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: entry.key,
                    builder: (context, state) => Scaffold(key: entry.value),
                  ),
                ],
              ),
          ],
        ),
        GoRoute(
          path: '/search',
          builder: (context, state) => const Scaffold(key: Key('page-search')),
        ),
      ],
    );
    return ProviderScope(
      overrides: [
        presetAppEnvironmentProvider.overrideWithValue(
          const AppEnvironment(
            apiBaseUrl: 'http://localhost:8080/api/v1',
            wsBaseUrl: 'ws://localhost:8080/ws',
          ),
        ),
        mobileShellLocalBackdropActiveProvider.overrideWithValue(
          backdropActive,
        ),
        unreadCountProvider.overrideWith(_ZeroUnreadCount.new),
        mobileShellSelectionActiveProvider.overrideWith((ref, branch) => false),
        mobileShellSubpageActiveProvider.overrideWith(
          (ref, branch) =>
              filesSubpageActive &&
              branch == MobileNavigationConfig.filesBranch,
        ),
        musicAudioPlaybackProvider.overrideWith(
          (ref) => const _SilentMusicAudioPlayback(),
        ),
      ],
      child: MaterialApp.router(
        theme:
            brightness == Brightness.light
                ? OmniNestTheme.light()
                : OmniNestTheme.dark(),
        routerConfig: router,
        localizationsDelegates: kOmniNestLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('zh'),
      ),
    );
  }

  Future<void> pumpShell(
    WidgetTester tester, {
    required String initialLocation,
    Brightness brightness = Brightness.dark,
    bool backdropActive = false,
    bool filesSubpageActive = false,
    Size surface = const Size(360, 860),
    double textScale = 1.0,
  }) async {
    if (textScale != 1.0) {
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    }
    await tester.binding.setSurfaceSize(surface);
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });
    await tester.pumpWidget(
      host(
        initialLocation: initialLocation,
        brightness: brightness,
        backdropActive: backdropActive,
        filesSubpageActive: filesSubpageActive,
      ),
    );
    await tester.pumpAndSettle();
  }

  /// 浮动底栏玻璃底色层（MobileFloatingGlassChrome 内的 glass-fill）。
  DecoratedBox bottomChromeOf(WidgetTester tester) {
    final nav = find.byKey(const ValueKey('omninest.mobile.bottom-nav'));
    expect(nav, findsOneWidget);
    final fill = find.descendant(
      of: nav,
      matching: find.byKey(const ValueKey('omninest.mobile.glass-fill')),
    );
    expect(fill, findsOneWidget);
    return tester.widget<DecoratedBox>(fill);
  }

  /// 顶栏内容带（keyed 顶栏直上、唯一带定高的 SizedBox）。
  SizedBox topBarBandOf(WidgetTester tester) {
    final topBar = find.byKey(const ValueKey('omninest.mobile.top-bar'));
    expect(topBar, findsOneWidget);
    final bands =
        tester
            .widgetList<SizedBox>(
              find.ancestor(of: topBar, matching: find.byType(SizedBox)),
            )
            .where((widget) => widget.height != null)
            .toList();
    expect(bands, hasLength(1), reason: '顶栏只有一个定高内容带');
    return bands.single;
  }

  /// 底栏的选中水滴滑块层（在四个舱位间以弹簧滑过）。
  Finder bottomNavPill() {
    return find.descendant(
      of: find.byKey(const ValueKey('omninest.mobile.bottom-nav')),
      matching: find.byKey(const ValueKey('omninest.mobile.bottom-nav-pill')),
    );
  }

  OmniIcon navIconOfType(WidgetTester tester, OmniIconsData icon) {
    return tester.widget<OmniIcon>(
      find.descendant(
        of: find.byKey(const ValueKey('omninest.mobile.bottom-nav')),
        matching: find.byWidgetPredicate(
          (widget) => widget is OmniIcon && widget.icon == icon,
        ),
      ),
    );
  }

  Future<void> tapNav(WidgetTester tester, String label) async {
    final nav = find.byKey(const ValueKey('omninest.mobile.bottom-nav'));
    await tester.tap(find.descendant(of: nav, matching: find.text(label)));
    await tester.pumpAndSettle();
  }

  testWidgets('横屏手机（844×390）使用 64dp 矮横屏左侧窄轨且留足主内容高度', (tester) async {
    for (final location in const ['/portal', '/library', '/reader', '/files']) {
      await pumpShell(
        tester,
        initialLocation: location,
        surface: const Size(844, 390),
      );
      expect(tester.takeException(), isNull, reason: '$location 横屏渲染不应抛异常或溢出');
      final rail = find.byKey(const ValueKey('omninest.mobile.tablet-rail'));
      final topBar = find.byKey(const ValueKey('omninest.mobile.top-bar'));
      expect(rail, findsOneWidget, reason: '$location 矮横屏走左侧窄轨');
      expect(tester.getSize(rail).width, 64);
      final topRect = tester.getRect(topBar);
      expect(
        390 - topRect.height,
        greaterThan(240),
        reason: '$location 横屏去底栏后内容高度充裕',
      );
    }
  });

  testWidgets('一级导航顺序为 首页·媒体库·阅读·文件', (tester) async {
    await pumpShell(tester, initialLocation: '/portal');
    final labels = <String>['首页', '媒体库', '阅读', '文件'];
    final nav = find.byKey(const ValueKey('omninest.mobile.bottom-nav'));
    var previousDx = -1.0;
    for (final label in labels) {
      final item = find.descendant(of: nav, matching: find.text(label));
      expect(item, findsOneWidget, reason: '底栏应包含 $label');
      final dx = tester.getTopLeft(item).dx;
      expect(dx, greaterThan(previousDx), reason: '$label 应位于前一项右侧');
      previousDx = dx;
    }
  });

  testWidgets('顶栏无背景：首页只有搜索 + 头像，不设品牌位', (tester) async {
    await pumpShell(tester, initialLocation: '/portal');
    // 图形标记是 512px 人物插画，压进 48px 顶栏后没有可读性，还会与右侧
    // 账户头像构成两个人像。品牌归启动、登录与关于，常驻外壳不再承载。
    expect(find.byType(BrandLogo), findsNothing);
    expect(find.text('OmniNest'), findsNothing);
    expect(find.byIcon(Icons.wallpaper_rounded), findsNothing);
    expect(find.byIcon(Icons.notifications_none), findsNothing);
    // 搜索为样例玻璃圆钮：描边图标取环境墨色。
    final searchIcon = tester.widget<OmniIcon>(
      find.descendant(
        of: find.byType(Tooltip),
        matching: find.byWidgetPredicate(
          (widget) => widget is OmniIcon && widget.icon == OmniIcons.search,
        ),
      ),
    );
    expect(searchIcon.color, MobileEnvPalette.dark.ink);
    // 顶栏内容行之上没有带颜色背景的装饰盒（透明呈现在环境上）。
    // 基准内容带 64，无障碍字号下由 scaleHeight 自撑，因此只断言下限。
    final topBar = find.byKey(const ValueKey('omninest.mobile.top-bar'));
    expect(topBarBandOf(tester).height, greaterThanOrEqualTo(64));
    final paintedAncestor =
        find
            .ancestor(of: topBar, matching: find.byType(DecoratedBox))
            .evaluate()
            .where((element) => element.widget is DecoratedBox)
            .where(
              (element) =>
                  (element.widget as DecoratedBox).decoration is BoxDecoration,
            )
            .toList();
    expect(paintedAncestor, isEmpty, reason: '顶栏不应绘制背景装饰');
  });

  testWidgets('1.6x 无障碍字号下顶栏自撑高度且无溢出', (tester) async {
    // 微型字号是签名密度不放大，标题/副题靠内容带自撑吸收。
    await pumpShell(tester, initialLocation: '/library', textScale: 1.6);
    expect(topBarBandOf(tester).height, greaterThan(64));
    expect(tester.takeException(), isNull, reason: '大字号下顶栏不得溢出');
  });

  testWidgets('手机宽度浮动胶囊底栏：光学液态玻璃配方 + 外侧挖空投影', (tester) async {
    await pumpShell(tester, initialLocation: '/portal');
    final nav = find.byKey(const ValueKey('omninest.mobile.bottom-nav'));
    final size = tester.getSize(nav);
    expect(size.width, 328, reason: '360 视口两侧各留 16dp');
    expect(size.height, 60, reason: '坞高 = 内边距 6×2 + 舱位 48');
    final rect = tester.getRect(nav);
    expect(rect.left, 16);
    expect(rect.bottom, 832, reason: '底边距 max(12, safe inset) + 16 = 28');
    // 样例 `.optical-glass`：全圆角胶囊（999）+ 极淡本体 + 单层 BackdropFilter + 一组内倒角。
    final clip = tester.widget<ClipRRect>(
      find.descendant(of: nav, matching: find.byType(ClipRRect)).first,
    );
    expect(clip.borderRadius, BorderRadius.circular(999));
    final chrome = bottomChromeOf(tester);
    final decoration = chrome.decoration as BoxDecoration;
    expect(decoration.color, MobileOpticalGlassTokens.dark.dockBody);
    expect(decoration.gradient, isNull, reason: '本体只有一层极淡底色');
    expect(
      find.descendant(of: nav, matching: find.byType(BackdropFilter)),
      findsOneWidget,
      reason:
          '仅坞体挂单层 BackdropFilter，水滴复用水滴下方的单层滤镜（对齐浏览器 Backdrop Root，避免二次模糊与暗态爆色）',
    );
    expect(
      tester.getSize(
        find.descendant(of: nav, matching: find.byType(BackdropFilter)).first,
      ),
      size,
      reason: '坞体 BackdropFilter 与内倒角/内壁环须完整铺满坞体，不得因 SizedBox.shrink 塌陷为 0×0',
    );
    final dockChrome = tester.widget<MobileFloatingGlassChrome>(
      find.descendant(
        of: nav,
        matching: find.byType(MobileFloatingGlassChrome),
      ),
    );
    expect(
      dockChrome.refract,
      isTrue,
      reason: '最新版样例明暗两态 `.optical-glass` 统一启用 10dp 窄边缘 SDF 折射',
    );
    // 禁止绘制 3dp 内壁描边形成双层边框（最新版样例已移除 `.optical-glass::after`）。
    final innerBorderBoxes = tester
        .widgetList<DecoratedBox>(
          find.descendant(
            of: find.byType(MobileFloatingGlassChrome),
            matching: find.byType(DecoratedBox),
          ),
        )
        .where(
          (w) =>
              w.decoration is BoxDecoration &&
              (w.decoration as BoxDecoration).border != null,
        );
    expect(
      innerBorderBoxes,
      isEmpty,
      reason: '最新版样例已删除 `.optical-glass::after` 内壁描边，玻璃壳不得出现双层边框',
    );
    // 水滴内不得嵌套第二层 BackdropFilter，且外投影须落在水滴主圆角裁切之外。
    expect(
      find.descendant(
        of: bottomNavPill(),
        matching: find.byType(BackdropFilter),
      ),
      findsNothing,
      reason: '水滴禁止嵌套第二层 BackdropFilter，避免在 Flutter 中二次模糊与过饱和爆色',
    );
    expect(
      find.descendant(
        of: bottomNavPill(),
        matching: find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is MobileGlassOuterShadowPainter,
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: nav,
        matching: find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is MobileGlassInnerShadowPainter,
        ),
      ),
      findsAtLeastNWidgets(1),
      reason: '底栏须绘制一组内倒角（坞体与水滴各一组）',
    );
    // 禁止 DecoratedBox.boxShadow 实心内填污染 BackdropFilter。
    final pollutedShadows = tester
        .widgetList<DecoratedBox>(
          find.descendant(of: nav, matching: find.byType(DecoratedBox)),
        )
        .where(
          (w) =>
              w.decoration is BoxDecoration &&
              ((w.decoration as BoxDecoration).boxShadow?.isNotEmpty ?? false),
        );
    expect(
      pollutedShadows,
      isEmpty,
      reason: '外侧投影须走独立挖空画笔，严禁 BoxShadow 实心填充污染模糊背景',
    );
  });

  testWidgets('选中水滴为清透光学水珠，选中只换墨色不使用强调色', (tester) async {
    await pumpShell(tester, initialLocation: '/portal');
    expect(bottomNavPill(), findsOneWidget);
    expect(
      navIconOfType(tester, OmniIcons.home).color,
      MobileOpticalGlassTokens.dark.ink,
    );
    expect(
      navIconOfType(tester, OmniIcons.folder).color,
      MobileOpticalGlassTokens.dark.inkVariant,
    );

    // 切换空间：水滴以分档时长的过冲弹簧滑过去，而不是瞬移到新舱位。
    final startCenter = tester.getCenter(bottomNavPill()).dx;
    final nav = find.byKey(const ValueKey('omninest.mobile.bottom-nav'));
    await tester.tap(find.descendant(of: nav, matching: find.text('媒体库')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final midwayCenter = tester.getCenter(bottomNavPill()).dx;
    expect(midwayCenter, greaterThan(startCenter + 1));

    await tester.pumpAndSettle();
    expect(bottomNavPill(), findsOneWidget, reason: '选中水滴唯一');
    expect(
      navIconOfType(tester, OmniIcons.library).color,
      MobileOpticalGlassTokens.dark.ink,
    );
    expect(
      navIconOfType(tester, OmniIcons.home).color,
      MobileOpticalGlassTokens.dark.inkVariant,
    );

    // 点按已选中的舱位：水滴应触发原地落位回弹（is-settling）且不抛异常。
    await tester.tap(find.descendant(of: nav, matching: find.text('媒体库')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('壳层极性随根主题，无壁纸时壳底取对应舞台色', (tester) async {
    await pumpShell(tester, initialLocation: '/library');
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor,
      MobileEnvPalette.dark.stage,
      reason: '暗根主题下壳层维持暗环境基底',
    );
    await pumpShell(
      tester,
      initialLocation: '/library',
      brightness: Brightness.light,
    );
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor,
      MobileEnvPalette.light.stage,
      reason: '无壁纸的实底壳随根主题翻浅，不再强制暗栈',
    );
    // 壁纸在场时壳底透明，由环境层绘制底。
    await pumpShell(
      tester,
      initialLocation: '/library',
      brightness: Brightness.light,
      backdropActive: true,
    );
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor,
      Colors.transparent,
    );
  });

  testWidgets('设了壁纸也必须照外观设置翻浅（采样不得再接管极性）', (tester) async {
    await pumpShell(
      tester,
      initialLocation: '/library',
      brightness: Brightness.light,
      backdropActive: true,
    );

    final nav = find.byKey(const ValueKey('omninest.mobile.bottom-nav'));
    final chrome = bottomChromeOf(tester);
    final decoration = chrome.decoration as BoxDecoration;
    expect(
      decoration.color,
      MobileOpticalGlassTokens.light.dockBody,
      reason: '浅外观光学玻璃采用极淡本体，靠滤镜与冷灰外影建立层次',
    );
    expect(
      find.descendant(of: nav, matching: find.byType(BackdropFilter)),
      findsOneWidget,
      reason: '浅态同样仅坞体挂单层 BackdropFilter，水滴不叠加二次模糊以保持清透锐利',
    );
    final lightDockChrome = tester.widget<MobileFloatingGlassChrome>(
      find.descendant(
        of: nav,
        matching: find.byType(MobileFloatingGlassChrome),
      ),
    );
    expect(
      lightDockChrome.refract,
      isTrue,
      reason: '最新版样例浅态 `.optical-glass` 启用 10dp 窄边缘 SDF 折射',
    );
    expect(
      navIconOfType(tester, OmniIcons.library).color,
      MobileOpticalGlassTokens.light.ink,
      reason: '选中舱位只换墨色，不使用强调色',
    );
    expect(
      navIconOfType(tester, OmniIcons.home).color,
      MobileOpticalGlassTokens.light.inkVariant,
    );
  });

  testWidgets('浅色模式在首页打开个人中心抽屉必须落浅色纸面深字，不得白底白字', (tester) async {
    await pumpShell(
      tester,
      initialLocation: '/portal',
      brightness: Brightness.light,
      backdropActive: true,
    );

    // 首页顶栏在浅色模式下处于 photographic: true 摄影作用域，点击头像打开账户抽屉。
    await tester.tap(find.byType(MobileAccountAvatar));
    await tester.pumpAndSettle();

    final settingsText = tester.widget<Text>(find.text('设置'));
    expect(
      settingsText.style?.color,
      MobileEnvPalette.light.ink,
      reason: '账户抽屉须退回非摄影面浅色深字，严禁继承 lightPhotographic 导致白底白字',
    );
  });

  testWidgets('非首页空间顶栏永久无框透明并展示衬线日期与天气标头（无重复时钟）', (tester) async {
    await pumpShell(tester, initialLocation: '/library');
    final topBar = find.byKey(const ValueKey('omninest.mobile.top-bar'));
    expect(
      find.descendant(
        of: topBar,
        matching: find.byType(MobileAmbientHeaderLeft),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: topBar, matching: find.text('${DateTime.now().day}')),
      findsOneWidget,
    );
    // 顶栏永久透明无框，不挂背景装饰盒。
    final paintedAncestor =
        find
            .ancestor(of: topBar, matching: find.byType(DecoratedBox))
            .evaluate()
            .where((element) => element.widget is DecoratedBox)
            .where(
              (element) =>
                  (element.widget as DecoratedBox).decoration is BoxDecoration,
            )
            .toList();
    expect(paintedAncestor, isEmpty, reason: '非首页空间顶栏须遵循原型保持永久透明无框');
    await tapNav(tester, '文件');
    expect(
      find.descendant(
        of: topBar,
        matching: find.byType(MobileAmbientHeaderLeft),
      ),
      findsOneWidget,
    );
  });

  // 样例 FeaturePage 是 `.module-overlay { inset: 0; z-index: 100 }`：整屏层
  // 自带 90 高页头与返回钮，壳层顶栏与 tab 组都要让位，否则四页读起来仍是
  // 「文件空间里的一块面板」而不是独立页面。照片/音乐/影视走根级路由，
  // 文件分区在 branch 内，只能由壳层显式收起。
  testWidgets('文件子页态：顶栏与底栏让位', (tester) async {
    await pumpShell(
      tester,
      initialLocation: '/files',
      filesSubpageActive: true,
    );
    // 分支页在场，证明是壳层收起了 chrome，而不是整棵树没挂上。
    expect(find.byKey(const Key('branch-files')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('omninest.mobile.top-bar')),
      findsNothing,
      reason: '子页态不叠壳层顶栏',
    );
    expect(
      find.byKey(const ValueKey('omninest.mobile.bottom-nav')),
      findsNothing,
      reason: '子页态整屏接管，tab 组一并收起',
    );
  });

  testWidgets('文件模块首页仍用壳层 chrome', (tester) async {
    await pumpShell(tester, initialLocation: '/files');
    expect(
      find.byKey(const ValueKey('omninest.mobile.top-bar')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('omninest.mobile.bottom-nav')),
      findsOneWidget,
    );
  });

  testWidgets('搜索入口进入全局搜索覆盖层而非第二条导航', (tester) async {
    await pumpShell(tester, initialLocation: '/library');
    await tester.tap(find.byType(OmniIcon).first);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('page-search')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('omninest.mobile.bottom-nav')),
      findsNothing,
    );
  });

  testWidgets('头像入口打开账户面板承载原型精简系统能力', (tester) async {
    await pumpShell(tester, initialLocation: '/portal');
    expect(find.text('管理账户'), findsNothing);
    await tester.tap(find.byTooltip('账户'));
    await tester.pumpAndSettle();
    expect(find.text('通知中心'), findsOneWidget);
    expect(find.text('后台任务'), findsOneWidget);
    expect(find.text('设置'), findsOneWidget);
    expect(find.text('管理账户'), findsNothing);
    expect(find.text('设备与会话'), findsNothing);
  });

  testWidgets('四空间循环切换不触发壳层断言', (tester) async {
    await pumpShell(tester, initialLocation: '/portal');
    for (final label in <String>['媒体库', '阅读', '文件', '首页']) {
      await tapNav(tester, label);
    }
    expect(find.byKey(const Key('branch-portal')), findsOneWidget);
    expect(find.byKey(const Key('branch-library')), findsNothing);
  });

  testWidgets('竖屏小平板（600–699dp）：底栏收成 460×60 居中胶囊，不切左侧轨', (tester) async {
    await pumpShell(
      tester,
      initialLocation: '/portal',
      surface: const Size(640, 960),
    );
    final nav = find.byKey(const ValueKey('omninest.mobile.bottom-nav'));
    expect(tester.getSize(nav), const Size(460.0, 60));
    expect(tester.getRect(nav).left, closeTo((640 - 460.0) / 2, 0.5));
    expect(
      find.byKey(const ValueKey('omninest.mobile.tablet-rail')),
      findsNothing,
    );
  });

  testWidgets('平板横/竖宽（>= 700dp）：切 72dp 左侧玻璃轨并收起底栏与旧透明顶栏', (tester) async {
    await pumpShell(
      tester,
      initialLocation: '/portal',
      surface: const Size(820, 1080),
    );
    final rail = find.byKey(const ValueKey('omninest.mobile.tablet-rail'));
    expect(rail, findsOneWidget);
    expect(tester.getSize(rail).width, 72);
    expect(
      find.byKey(const ValueKey('omninest.mobile.bottom-nav')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('omninest.mobile.top-bar')), findsNothing);
  });
}

class _ZeroUnreadCount extends UnreadCountNotifier {
  @override
  int build() => 0;
}

class _SilentMusicAudioPlayback implements MusicAudioPlayback {
  const _SilentMusicAudioPlayback();

  @override
  MusicAudioPlayerState get state => const MusicAudioPlayerState();

  @override
  MusicAudioPlayerStreams get stream => const MusicAudioPlayerStreams(
    position: Stream<Duration>.empty(),
    duration: Stream<Duration>.empty(),
    volume: Stream<double>.empty(),
    completed: Stream<bool>.empty(),
    log: Stream<MusicAudioLog>.empty(),
  );

  @override
  ValueListenable<MusicSpectrumFrame> get spectrum =>
      const _SilentSpectrumListenable();

  @override
  Future<void> openUrl(String url, {required bool play}) async {}

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> seek(Duration position) async {}

  @override
  void setVolume(double volume) {}
  @override
  void setRelativePlaySpeed(double speed) {}

  @override
  void setSpectrumTrack(MusicTrack? track) {}

  @override
  MusicSpectrumFrame? readSpectrumFrame({required MusicTrack track}) => null;

  @override
  Future<void> dispose() async {}
}

class _SilentSpectrumListenable implements ValueListenable<MusicSpectrumFrame> {
  const _SilentSpectrumListenable();

  @override
  MusicSpectrumFrame get value => MusicSpectrumFrame.silent();

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}
