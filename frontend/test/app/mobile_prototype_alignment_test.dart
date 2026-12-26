import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/app/mobile_shell/mobile_bottom_dock.dart';
import 'package:omninest/app/mobile_shell/mobile_environment_scope.dart';
import 'package:omninest/app/mobile_shell/mobile_tablet_rail.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/app/theme/mobile_app_theme.dart';
import 'package:omninest/app/theme/mobile_optical_glass_tokens.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/mobile_offline_pill.dart';
import 'package:omninest/core/widgets/mobile_state_view.dart';
import 'package:omninest/core/widgets/mobile_swipe_row.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/features/backdrop/backdrop_ui.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_places_globe.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_viewer_chrome.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_bottom_bar.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_top_bar.dart';

Widget _wrapApp(
  Widget child, {
  Brightness brightness = Brightness.dark,
  bool lowPerf = false,
}) {
  final base =
      brightness == Brightness.dark
          ? OmniNestTheme.dark()
          : OmniNestTheme.light();
  return ProviderScope(
    child: MaterialApp(
      localizationsDelegates: kOmniNestLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('zh'),
      theme: MobileAppTheme.resolve(base),
      home: LowPerfScope(
        enabled: lowPerf,
        child: MobileEnvironmentScope(child: Scaffold(body: child)),
      ),
    ),
  );
}

void main() {
  test('mobileViewportTier 按四档视口矩阵准确分流', () {
    expect(
      ResponsiveBreakpoints.mobileViewportTier(const Size(390, 844)),
      MobileViewportTier.phonePortrait,
    );
    expect(
      ResponsiveBreakpoints.mobileViewportTier(const Size(844, 390)),
      MobileViewportTier.phoneShortLandscape,
    );
    expect(
      ResponsiveBreakpoints.mobileViewportTier(const Size(640, 960)),
      MobileViewportTier.tabletPortrait,
    );
    expect(
      ResponsiveBreakpoints.mobileViewportTier(const Size(820, 1180)),
      MobileViewportTier.tabletRail,
    );
  });

  testWidgets('MobileBottomDock 低开销模式跳过 BackdropFilter 且点击切换索引', (
    tester,
  ) async {
    int selected = 0;
    await tester.pumpWidget(
      _wrapApp(
        MobileBottomDock(
          selectedIndex: selected,
          onSelected: (index) => selected = index,
        ),
        lowPerf: true,
      ),
    );
    expect(find.byType(BackdropFilter), findsNothing);
    await tester.tap(find.text('文件'));
    expect(selected, 3);
  });

  testWidgets('MobileBottomDock 切页时水滴滑移、舱位进入且不抛异常', (tester) async {
    var selected = 0;
    await tester.pumpWidget(
      _wrapApp(
        StatefulBuilder(
          builder: (context, setState) {
            return MobileBottomDock(
              selectedIndex: selected,
              onSelected: (index) => setState(() => selected = index),
            );
          },
        ),
      ),
    );
    await tester.pump();

    // 跨 3 格：药丸按 500ms 档滑移，水滴走远距离关键帧，中间舱位被扫过。
    await tester.tap(find.text('文件'));
    await tester.pump();
    expect(selected, 3);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(tester.takeException(), isNull);

    // 长按拖拽：磁吸预览 + 镜片倾斜，松手回落到选中舱位。
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('文件')),
    );
    await tester.pump(const Duration(milliseconds: 260));
    for (var i = 0; i < 6; i++) {
      await gesture.moveBy(const Offset(-40, 4));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
  });

  testWidgets('MobileTabletRail 矮横屏使用 64dp 窄轨，平板 v2 使用 72dp 侧轨', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrapApp(
        MobileTabletRail(selectedIndex: 0, slim: true, onSelected: (_) {}),
      ),
    );
    expect(tester.getSize(find.byType(MobileTabletRail)).width, 64);

    await tester.pumpWidget(
      _wrapApp(
        MobileTabletRail(selectedIndex: 0, slim: false, onSelected: (_) {}),
      ),
    );
    expect(tester.getSize(find.byType(MobileTabletRail)).width, 72);
  });

  testWidgets('MobileOfflinePill 渲染离线提示文案', (tester) async {
    await tester.pumpWidget(_wrapApp(const MobileOfflinePill(message: '当前离线')));
    expect(find.text('当前离线'), findsOneWidget);
  });

  testWidgets('MobileSwipeRow 左滑露出快捷操作并触发回调', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      _wrapApp(
        MobileSwipeRow(
          actions: [
            MobileSwipeAction(label: '收藏', onPressed: () => tapped = true),
          ],
          child: const SizedBox(
            height: 56,
            child: Center(child: Text('Track')),
          ),
        ),
      ),
    );
    await tester.drag(find.text('Track'), const Offset(-120, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('收藏'));
    await tester.pumpAndSettle();
    expect(tapped, isTrue);
  });

  testWidgets('MobileBusyButton 忙碌态渲染进度圈并阻断重复点击', (tester) async {
    var clicks = 0;
    await tester.pumpWidget(
      _wrapApp(
        MobileBusyButton(label: '提交', busy: true, onPressed: () => clicks++),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.byType(MobileBusyButton));
    expect(clicks, 0);
  });

  testWidgets('PhotoViewerBottomActions 移动端无 Adjust 按钮，对齐原型 7 项操作', (
    tester,
  ) async {
    final photo = PhotoItem(
      id: 'p1',
      fileNodeId: 'p1',
      title: 'Sunset',
      format: 'IMAGE',
      fileSize: 1024,
      metadataStatus: 'READY',
      favorite: false,
      createdAt: DateTime(2026, 12, 1),
    );
    await tester.pumpWidget(
      _wrapApp(
        PhotoViewerBottomActions(
          photo: photo,
          onToggleFavorite: () {},
          onShare: () {},
          onDownload: () {},
          onEdit: () {},
          onRotate: () {},
          onAddToAlbum: () {},
          onToggleInfo: () {},
          onDelete: () {},
          showInfo: false,
        ),
      ),
    );
    expect(find.byIcon(Icons.edit_outlined), findsNothing);
    expect(find.byType(IconButton), findsNWidgets(7));
  });

  testWidgets('LiveAuroraBackdrop 挂接 RepaintBoundary 并在低性能模式下平稳静止', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrapApp(
        const SizedBox.expand(child: LiveAuroraBackdrop()),
        lowPerf: true,
      ),
    );
    expect(find.byType(LiveAuroraBackdrop), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(LiveAuroraBackdrop),
        matching: find.byType(RepaintBoundary),
      ),
      findsAtLeastNWidgets(1),
    );
  });

  testWidgets('PhotoPlacesGlobe 渲染真实 GPS 锚点并响应拖拽旋转', (tester) async {
    String? selected;
    await tester.pumpWidget(
      _wrapApp(
        PhotoPlacesGlobe(
          pins: const [
            PhotoGlobePin(
              key: 'Tokyo',
              label: 'Tokyo',
              count: 12,
              latDeg: 35.6762,
              lonDeg: 139.6503,
            ),
            PhotoGlobePin(
              key: 'Kyoto',
              label: 'Kyoto',
              count: 8,
              latDeg: 35.0116,
              lonDeg: 135.7681,
            ),
          ],
          onSelectPin: (key) => selected = key,
        ),
        lowPerf: true,
      ),
    );
    expect(find.byType(PhotoPlacesGlobe), findsOneWidget);
    await tester.drag(find.byType(PhotoPlacesGlobe), const Offset(48, -16));
    await tester.pump(const Duration(milliseconds: 400));
    expect(selected, isNull);
  });

  testWidgets('Reader 移动端样例皮肤：顶栏仅返回+三圆钮，书名与章节全部落在底栏', (tester) async {
    final settings = ReaderViewSettings();
    await tester.pumpWidget(
      _wrapApp(
        Column(
          children: [
            ReaderViewTopBar(
              settings: settings,
              bookTitle: 'The Left Hand of Darkness',
              chapterTitle: 'Chapter 3',
              sampleChrome: true,
              onBack: () {},
              onSearch: () {},
              onShowShortcuts: () {},
              onAddBookmark: () {},
            ),
            const Spacer(),
            ReaderViewBottomBar(
              settings: settings,
              progress: 0.42,
              isPageMode: true,
              bookTitle: 'The Left Hand of Darkness',
              chapterIndex: 3,
              chapterCount: 18,
              sampleChrome: true,
              onPrevious: () {},
              onNext: () {},
              onShowContents: () {},
              onShowSettings: () {},
              onToggleImmersive: () {},
            ),
          ],
        ),
      ),
    );
    // 样例 `Reader.tsx:300-306`：顶栏只保留返回 + 三圆钮（目录/笔记/排版），
    // 书名、章节与百分比全部下放底栏，规避刘海与灵动岛遮挡。
    expect(
      find.descendant(
        of: find.byType(ReaderViewTopBar),
        matching: find.text('Chapter 3'),
      ),
      findsNothing,
      reason: '顶栏不再展示章节名',
    );
    expect(
      find.descendant(
        of: find.byType(ReaderViewTopBar),
        matching: find.text('The Left Hand of Darkness'),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(ReaderViewBottomBar),
        matching: find.text('The Left Hand of Darkness'),
      ),
      findsOneWidget,
    );
  });

  test('光学折射参数与着色器剖面对齐最新版样例 buildRoundedRectRefractionMap', () {
    // 样例 bezel = Math.min(10, Math.min(w, h) * 0.30)：坞高 60 / 迷你条 56 → 10.0。
    expect(MobileOpticalRefraction.bezelFor(const Size(358, 60)), 10.0);
    expect(MobileOpticalRefraction.bezelFor(const Size(358, 56)), 10.0);
    // 矮玻璃按短边 30% 收窄。
    expect(
      MobileOpticalRefraction.bezelFor(const Size(358, 24)),
      closeTo(7.2, 0.01),
    );
    // 样例位移幅度上限：坞体 116/255 × 16 ≈ 7.28，迷你条 116/255 × 14 ≈ 6.37。
    expect(
      MobileOpticalRefraction.dockMaxDisplacement,
      closeTo(16 * 116 / 255, 0.05),
    );
    expect(
      MobileOpticalRefraction.miniPlayerMaxDisplacement,
      closeTo(14 * 116 / 255, 0.05),
    );
    // 着色器必须保持最新版样例正弦剖面与 1.5dp 边缘淡出，且不带旧原型 RGB 色散。
    final shader = File('assets/shaders/lg_refract.frag').readAsStringSync();
    expect(shader, contains('sin(t * 1.5707963)'));
    expect(shader, contains('1.45'));
    expect(shader, contains('edgeFade'));
    expect(shader, isNot(contains('1.022')));
  });
}
