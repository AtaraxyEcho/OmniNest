import 'dart:ui' show PointerDeviceKind, Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/desktop_smooth_scroll.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
import 'package:omninest/app/desktop/widgets/desktop_press.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/desktop/widgets/desktop_top_fade.dart'
    show DesktopBackdropMirrorHost;
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';

import 'desktop_test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  DesktopSkin skinAt(WidgetTester tester, Finder finder) =>
      DesktopSkin.of(tester.element(finder));

  testWidgets('筛选胶囊默认选中是实心强调底 + accentInk + 600 字重', (tester) async {
    await tester.pumpWidget(
      wrapDesktop(
        Center(
          child: DesktopChipButton(
            label: 'Documents',
            selected: true,
            onTap: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    final skin = skinAt(tester, find.byType(DesktopChipButton));
    final box = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byType(DesktopChipButton),
        matching: find.byType(AnimatedContainer),
      ),
    );
    final decoration = box.decoration! as BoxDecoration;
    expect(decoration.color, skin.accent);
    expect((decoration.border! as Border).top.color, skin.accent);

    final text = tester.widget<Text>(find.text('Documents'));
    expect(text.style!.fontWeight, FontWeight.w600);
    expect(text.style!.color, skin.accentInk);
  });

  testWidgets('筛选胶囊 soft 模式选中是 18% 淡底 + 45% 描边 + 正文色', (tester) async {
    await tester.pumpWidget(
      wrapDesktop(
        Center(
          child: DesktopChipButton(
            label: 'Tracks',
            selected: true,
            soft: true,
            onTap: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    final skin = skinAt(tester, find.byType(DesktopChipButton));
    final box = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byType(DesktopChipButton),
        matching: find.byType(AnimatedContainer),
      ),
    );
    final decoration = box.decoration! as BoxDecoration;
    expect(decoration.color, skin.accentWash(0.18));
    expect((decoration.border! as Border).top.color, skin.accentWash(0.45));

    final text = tester.widget<Text>(find.text('Tracks'));
    expect(text.style!.fontWeight, FontWeight.w600);
    expect(text.style!.color, skin.text);
  });

  testWidgets('按钮按下缩到 0.96，图标按钮仍是 0.88', (tester) async {
    await tester.pumpWidget(
      wrapDesktop(
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DesktopButton(label: 'Save', onPressed: () {}),
              DesktopIconButton(
                icon: Icons.close,
                onPressed: () {},
                tooltip: 'Close',
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    final scales =
        tester
            .widgetList<DesktopPressScale>(find.byType(DesktopPressScale))
            .map((widget) => widget.scale)
            .toList();
    expect(scales, containsAll(<double>[0.96, 0.88]));
  });

  testWidgets('分段控件的指示块带 1/6 投影', (tester) async {
    await tester.pumpWidget(
      wrapDesktop(
        Center(
          child: DesktopSeg<String>(
            options: const ['day', 'week'],
            value: 'day',
            labelOf: (option) => option,
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pump();

    final plates =
        tester
            .widgetList<DecoratedBox>(
              find.descendant(
                of: find.byType(DesktopSeg<String>),
                matching: find.byType(DecoratedBox),
              ),
            )
            .toList();
    final indicator = plates
        .map((box) => box.decoration as BoxDecoration)
        .firstWhere((decoration) => decoration.boxShadow != null);
    expect(indicator.boxShadow, isNotEmpty);
    expect(indicator.boxShadow!.first.blurRadius, 6);
  });

  testWidgets('开关是 switch 语义：有 toggled、没有 button 角色', (tester) async {
    final handle = tester.ensureSemantics();
    var value = true;
    await tester.pumpWidget(
      wrapDesktop(
        StatefulBuilder(
          builder:
              (context, setState) => Center(
                child: DesktopToggle(
                  value: value,
                  label: 'Two factor',
                  onChanged: (next) => setState(() => value = next),
                ),
              ),
        ),
      ),
    );
    await tester.pump();

    final data =
        tester.getSemantics(find.byType(DesktopToggle)).getSemanticsData();
    expect(data.flagsCollection.isToggled, Tristate.isTrue);
    expect(data.flagsCollection.isButton, isFalse);
    handle.dispose();
  });

  testWidgets('输入框默认 40 高，页面表面档是 36 + 页面底色 + 9 圆角', (tester) async {
    await tester.pumpWidget(
      wrapDesktop(
        Center(
          child: SizedBox(
            width: 320,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DesktopTextField(
                  controller: TextEditingController(),
                  keyName: 'panel-field',
                ),
                DesktopTextField(
                  controller: TextEditingController(),
                  keyName: 'page-field',
                  height: 36,
                  tone: DesktopFieldTone.page,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final skin = skinAt(
      tester,
      find.byKey(const ValueKey<String>('panel-field')),
    );
    // v16 起底色 / 描边 / 光环统一画在外层 AnimatedContainer，TextField 透明铺满，
    // 因此高度与装饰都要按外层容器断言（键仍挂在 TextField 上用于定位与取控件）。
    Finder boxOf(String key) =>
        find
            .ancestor(
              of: find.byKey(ValueKey<String>(key)),
              matching: find.byType(AnimatedContainer),
            )
            .first;
    expect(tester.getSize(boxOf('panel-field')).height, 40);
    expect(tester.getSize(boxOf('page-field')).height, 36);

    BoxDecoration decorationOf(String key) =>
        tester.widget<AnimatedContainer>(boxOf(key)).decoration!
            as BoxDecoration;
    expect(decorationOf('panel-field').color, skin.raise);
    expect(decorationOf('page-field').color, skin.bg);
    expect(
      decorationOf('page-field').borderRadius,
      BorderRadius.circular(DesktopMetrics.radiusIconButton),
    );
  });

  testWidgets('键盘聚焦画出 2px 焦点环，Enter 也能触发', (tester) async {
    var pressed = 0;
    await tester.pumpWidget(
      wrapDesktop(
        Center(child: DesktopButton(label: 'Save', onPressed: () => pressed++)),
      ),
    );
    await tester.pump();

    // 先把焦点走进去（按键触发的 traditional 高亮模式才会画环）。
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();

    final ring = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .where((paint) => paint.foregroundPainter != null);
    expect(ring, isNotEmpty);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(pressed, 1);
  });

  testWidgets('文件页面包屑标题是 26 衬线', (tester) async {
    await tester.pumpWidget(
      wrapDesktop(
        Center(
          child: Text(
            'Files',
            style: DesktopType.crumbTitle(const Color(0xFF000000)),
          ),
        ),
      ),
    );
    await tester.pump();

    final style = tester.widget<Text>(find.text('Files')).style!;
    expect(style.fontFamily, DesktopType.serifFamily);
    expect(style.fontSize, DesktopType.sizeCrumb);
  });

  testWidgets('分段控件支持空选中态并在重新选中后展示指示块', (tester) async {
    String? value;
    await tester.pumpWidget(
      wrapDesktop(
        StatefulBuilder(
          builder:
              (context, setState) => Center(
                child: DesktopSeg<String>(
                  options: const ['day', 'week'],
                  value: value,
                  labelOf: (option) => option,
                  onChanged: (next) => setState(() => value = next),
                ),
              ),
        ),
      ),
    );
    await tester.pump();

    expect(
      find.descendant(
        of: find.byType(DesktopSeg<String>),
        matching: find.byType(AnimatedPositioned),
      ),
      findsNothing,
    );

    await tester.tap(find.text('day'));
    await tester.pump();
    await tester.pump();

    expect(
      find.descendant(
        of: find.byType(DesktopSeg<String>),
        matching: find.byType(AnimatedPositioned),
      ),
      findsOneWidget,
    );
  });

  testWidgets('DesktopSliverPage 静止在顶部不施加羽化遮罩，下滑后才渐显羽化', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      wrapDesktop(
        DesktopSliverPage(
          controller: controller,
          slivers: [
            const DesktopStickySliver(
              child: DesktopPageHead(title: 'Reader', sticky: true),
            ),
            SliverList.builder(
              itemCount: 30,
              itemBuilder:
                  (context, index) =>
                      SizedBox(height: 80, child: Text('Item $index')),
            ),
          ],
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    DesktopContentTopFade topFade() => tester.widget<DesktopContentTopFade>(
      find.byType(DesktopContentTopFade),
    );

    // 首屏零滚动时羽化强度为 0，卡片顶部零遮挡。
    expect(topFade().strength, 0.0);
    final initialScrollState = tester.state<ScrollableState>(
      find.byType(Scrollable),
    );

    // 下滑 80px 后羽化开启，再回滚至顶部不重挂 Scrollable（杜绝回顶跳动错位）。
    controller.jumpTo(80);
    await tester.pump();
    expect(topFade().strength, greaterThan(0.9));
    expect(
      identical(
        tester.state<ScrollableState>(find.byType(Scrollable)),
        initialScrollState,
      ),
      isTrue,
    );

    controller.jumpTo(0);
    await tester.pump();
    expect(topFade().strength, 0.0);
    expect(
      identical(
        tester.state<ScrollableState>(find.byType(Scrollable)),
        initialScrollState,
      ),
      isTrue,
    );
  });

  testWidgets('壁纸态下滚动过程中顶部羽化全程保持 ShaderMaskLayer 连续生效，不因滚轮活跃而消失', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      wrapDesktop(
        DesktopBackdropMirrorHost(
          mirrorBuilder: (_) => const ColoredBox(color: Colors.black),
          child: DesktopShellScope(
            hosted: true,
            backdropActive: true,
            child: DesktopSmoothWheelScope(
              child: DesktopSliverPage(
                controller: controller,
                slivers: [
                  const DesktopStickySliver(
                    child: DesktopPageHead(title: 'Music', sticky: true),
                  ),
                  SliverList.builder(
                    itemCount: 40,
                    itemBuilder:
                        (context, index) =>
                            SizedBox(height: 72, child: Text('Track $index')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    final fadeWidgetFinder = find.byType(DesktopContentTopFade);
    expect(fadeWidgetFinder, findsOneWidget);

    // 模拟真实鼠标滚轮向下滚动，触发 DesktopSmoothWheelScope 活跃滚动期。
    final center = tester.getCenter(find.byType(CustomScrollView));
    tester.binding.handlePointerEvent(
      PointerScrollEvent(
        position: center,
        kind: PointerDeviceKind.mouse,
        scrollDelta: const Offset(0, 120),
      ),
    );
    await tester.pump(const Duration(milliseconds: 32));
    await tester.pump(const Duration(milliseconds: 32));

    expect(controller.offset, greaterThan(0));
    expect(DesktopScrollMotion.isWheelScrolling, isTrue);

    final topFade = tester.widget<DesktopContentTopFade>(fadeWidgetFinder);
    expect(topFade.strength, greaterThan(0.5));
    expect(topFade.fadeSpanPx, 28.0);

    // 关键回归断言：活跃滚轮期间顶边壁纸羽化带实际合成层持续为 ShaderMaskLayer，
    // 不因滚轮活跃退化消失，且不给整页滚动区套离屏层破坏卡片磨砂。
    final fadeElement = tester.element(fadeWidgetFinder);
    RenderObject? veilRender;
    void visit(Element element) {
      if (element.renderObject?.runtimeType.toString() ==
          '_RenderDesktopBackdropTopVeil') {
        veilRender = element.renderObject;
        return;
      }
      element.visitChildren(visit);
    }

    fadeElement.visitChildren(visit);
    expect(veilRender, isNotNull);
    expect(veilRender!.debugLayer, isA<ShaderMaskLayer>());

    // 滚动落稳后同样持续保持顶边壁纸羽化带 ShaderMaskLayer。
    await tester.pumpAndSettle();
    expect(DesktopScrollMotion.isWheelScrolling, isFalse);
    expect(veilRender!.debugLayer, isA<ShaderMaskLayer>());
  });

  testWidgets('无吸顶头的 DesktopSliverPage 与 DesktopScrollTopFade 在滚动后均启用顶部柔羽化', (
    tester,
  ) async {
    final sliverController = ScrollController();
    addTearDown(sliverController.dispose);
    await tester.pumpWidget(
      wrapDesktop(
        DesktopShellScope(
          hosted: true,
          backdropActive: true,
          child: DesktopSliverPage(
            controller: sliverController,
            slivers: [
              SliverList.builder(
                itemCount: 30,
                itemBuilder:
                    (context, index) =>
                        SizedBox(height: 80, child: Text('HomeCard $index')),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    DesktopContentTopFade sliverFade() => tester.widget<DesktopContentTopFade>(
      find.byType(DesktopContentTopFade),
    );
    expect(sliverFade().strength, 0.0);
    expect(sliverFade().fadeStartPx, 0.0);
    expect(sliverFade().fadeSpanPx, 26.0);

    sliverController.jumpTo(60);
    await tester.pump();
    expect(sliverFade().strength, 1.0);

    final scrollController = ScrollController();
    addTearDown(scrollController.dispose);
    await tester.pumpWidget(
      wrapDesktop(
        DesktopShellScope(
          hosted: true,
          backdropActive: true,
          child: DesktopScrollTopFade(
            child: SingleChildScrollView(
              controller: scrollController,
              child: const SizedBox(height: 1600, width: 800),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(sliverFade().strength, 0.0);

    scrollController.jumpTo(48);
    await tester.pump();
    expect(sliverFade().strength, 1.0);

    scrollController.jumpTo(0);
    await tester.pump();
    expect(sliverFade().strength, 0.0);
  });

  testWidgets('固定顶栏在滚入后拦截不可见区域点击穿透，且 Solid + 壁纸态保留羽化、切换吸顶态不重挂滚动视图', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    var ghostHits = 0;
    var showSticky = true;
    var itemCount = 40;
    late StateSetter rebuildHost;

    await tester.pumpWidget(
      wrapDesktop(
        DesktopBackdropMirrorHost(
          mirrorBuilder: (_) => const ColoredBox(color: Colors.black),
          child: LowPerfScope(
            enabled: false,
            solidSurface: true,
            child: DesktopShellScope(
              hosted: true,
              backdropActive: true,
              child: StatefulBuilder(
                builder: (context, setState) {
                  rebuildHost = setState;
                  return DesktopSliverPage(
                    controller: controller,
                    slivers: [
                      if (showSticky)
                        const DesktopStickySliver(
                          child: DesktopPageHead(title: 'Music', sticky: true),
                        ),
                      SliverList.builder(
                        itemCount: itemCount,
                        itemBuilder:
                            (context, index) => GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => ghostHits++,
                              child: SizedBox(
                                height: 72,
                                child: Text('Row $index'),
                              ),
                            ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    final initialScrollState = tester.state<ScrollableState>(
      find.byType(Scrollable),
    );

    // 向下滚动 240px 后，点击固定顶栏区域（y = 32）绝不能穿透触发背后隐身行的 onTap。
    controller.jumpTo(240);
    await tester.pump();

    await tester.tapAt(const Offset(500, 32));
    await tester.pump();
    expect(ghostHits, 0);

    // Solid 实底材质 + 壁纸态必须仍保留顶边同源壁纸羽化带的 ShaderMaskLayer，不退化为硬裁切。
    final fadeElement = tester.element(find.byType(DesktopContentTopFade));
    RenderObject? veilRender;
    void visit(Element element) {
      if (element.renderObject?.runtimeType.toString() ==
          '_RenderDesktopBackdropTopVeil') {
        veilRender = element.renderObject;
        return;
      }
      element.visitChildren(visit);
    }

    fadeElement.visitChildren(visit);
    expect(veilRender, isNotNull);
    expect(veilRender!.debugLayer, isA<ShaderMaskLayer>());

    // 切换 topSticky（模拟进入/退出音乐专辑详情）不得卸载重挂 CustomScrollView。
    rebuildHost(() => showSticky = false);
    await tester.pump();
    expect(
      identical(
        tester.state<ScrollableState>(find.byType(Scrollable)),
        initialScrollState,
      ),
      isTrue,
    );

    rebuildHost(() => showSticky = true);
    await tester.pump();
    expect(
      identical(
        tester.state<ScrollableState>(find.byType(Scrollable)),
        initialScrollState,
      ),
      isTrue,
    );

    // 列表突然收缩到无滚动空间（maxScrollExtent == 0）时，通过 ScrollMetricsNotification
    // 即时将羽化强度归零，避免首屏顶部永久卡死在羽化态。
    rebuildHost(() => itemCount = 2);
    await tester.pump();
    await tester.pump();
    expect(controller.offset, 0.0);
    final topFade = tester.widget<DesktopContentTopFade>(
      find.byType(DesktopContentTopFade),
    );
    expect(topFade.strength, 0.0);
  });
}
