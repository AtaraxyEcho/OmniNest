import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
import 'package:omninest/app/desktop/widgets/desktop_select.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/features/admin/presentation/theme/admin_workstation_theme.dart';

import 'desktop_test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('下拉展开后选择新值并收起', (tester) async {
    var value = 'a';
    await tester.pumpWidget(
      wrapDesktop(
        StatefulBuilder(
          builder:
              (context, setState) => Center(
                child: SizedBox(
                  width: 240,
                  child: DesktopSelect<String>(
                    value: value,
                    options: const [
                      DesktopSelectOption(value: 'a', label: 'Alpha'),
                      DesktopSelectOption(value: 'b', label: 'Beta'),
                      DesktopSelectOption(value: 'c', label: 'Gamma'),
                    ],
                    onChanged: (next) => setState(() => value = next),
                  ),
                ),
              ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Alpha'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.text('Beta'), findsOneWidget);
    expect(find.text('Gamma'), findsOneWidget);

    await tester.tap(find.text('Beta'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.text('Beta'), findsOneWidget);
    expect(find.text('Gamma'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('选项超过 12 个时出现搜索框并可过滤', (tester) async {
    var value = '0';
    await tester.pumpWidget(
      wrapDesktop(
        StatefulBuilder(
          builder:
              (context, setState) => Center(
                child: SizedBox(
                  width: 240,
                  child: DesktopSelect<String>(
                    value: value,
                    options: [
                      for (var i = 0; i < 15; i++)
                        DesktopSelectOption(value: '$i', label: 'Option $i'),
                    ],
                    onChanged: (next) => setState(() => value = next),
                  ),
                ),
              ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Option 0'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Option 1'), findsWidgets);

    await tester.enterText(find.byType(TextField), '14');
    await tester.pump();
    expect(find.text('Option 14'), findsOneWidget);
    expect(find.text('Option 3'), findsNothing);

    await tester.tap(find.text('Option 14'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.text('Option 14'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('收起时方向键即可展开，End + Enter 选中末项', (tester) async {
    var value = 'a';
    await tester.pumpWidget(
      wrapDesktop(
        StatefulBuilder(
          builder:
              (context, setState) => Center(
                child: SizedBox(
                  width: 240,
                  child: DesktopSelect<String>(
                    value: value,
                    options: const [
                      DesktopSelectOption(value: 'a', label: 'Alpha'),
                      DesktopSelectOption(value: 'b', label: 'Beta'),
                      DesktopSelectOption(value: 'c', label: 'Gamma'),
                    ],
                    onChanged: (next) => setState(() => value = next),
                  ),
                ),
              ),
        ),
      ),
    );
    await tester.pump();

    // 触发器自持 FocusNode，这里借 Text 的祖先把它取出来。
    final trigger = tester.widget<Focus>(
      find.ancestor(of: find.text('Alpha'), matching: find.byType(Focus)).first,
    );
    trigger.focusNode!.requestFocus();
    await tester.pump();

    // 样例 `Select.tsx:56-62`：收起态箭头键就能展开，不必先点开。
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.text('Beta'), findsOneWidget);

    // Home / End 直接跳到首尾，再按 Enter 提交。
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));

    expect(value, 'c');
    expect(find.text('Gamma'), findsOneWidget);
    expect(find.text('Beta'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('触发器支持前导图标与错误描边', (tester) async {
    await tester.pumpWidget(
      wrapDesktop(
        Center(
          child: SizedBox(
            width: 240,
            child: DesktopSelect<String>(
              value: 'a',
              icon: DesktopIcons.search,
              invalid: true,
              options: const [DesktopSelectOption(value: 'a', label: 'Alpha')],
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byIcon(DesktopIcons.search), findsOneWidget);
    final trigger = tester.widget<Container>(
      find
          .ancestor(of: find.text('Alpha'), matching: find.byType(Container))
          .first,
    );
    expect(
      (trigger.decoration! as BoxDecoration).border!.top.color,
      DesktopPalette.bad,
    );
  });

  testWidgets('选项右侧附注按 11.5 渲染在标签之后', (tester) async {
    await tester.pumpWidget(
      wrapDesktop(
        Center(
          child: SizedBox(
            width: 240,
            child: DesktopSelect<String>(
              value: 'a',
              options: const [
                DesktopSelectOption(
                  value: 'a',
                  label: 'Alpha',
                  hint: '12 files',
                ),
              ],
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Alpha'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));

    final hint = tester.widget<Text>(find.text('12 files'));
    expect(hint.style!.fontSize, 11.5);
    // 触发器与选项各有一份 Alpha，取选项那一份（后构建）比位置。
    expect(
      tester.getCenter(find.text('12 files')).dx,
      greaterThan(tester.getCenter(find.text('Alpha').last).dx),
    );
  });

  testWidgets('align=end 的弹层不越出右缘', (tester) async {
    await tester.pumpWidget(
      wrapDesktop(
        Align(
          alignment: Alignment.topRight,
          child: Padding(
            padding: const EdgeInsets.only(right: 4, top: 40),
            child: SizedBox(
              width: 200,
              child: DesktopSelect<String>(
                value: 'a',
                align: DesktopSelectAlign.end,
                options: const [
                  DesktopSelectOption(value: 'a', label: 'Alpha'),
                  DesktopSelectOption(value: 'b', label: 'Beta'),
                ],
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Alpha'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));

    final screen =
        tester.view.physicalSize.width / tester.view.devicePixelRatio;
    // 样例把弹层钳进视口 8px 内，贴右缘的触发器也不会把面板顶出去。
    expect(
      tester.getRect(find.text('Beta')).right,
      lessThanOrEqualTo(screen - 8),
    );
  });

  testWidgets('展开时按 Tab 收起面板并把焦点交还出去', (tester) async {
    await tester.pumpWidget(
      wrapDesktop(
        Center(
          child: SizedBox(
            width: 240,
            child: DesktopSelect<String>(
              value: 'a',
              options: const [
                DesktopSelectOption(value: 'a', label: 'Alpha'),
                DesktopSelectOption(value: 'b', label: 'Beta'),
              ],
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Alpha'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.text('Beta'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));

    expect(find.text('Beta'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('field 变体默认高度与 DesktopTextField 保持 40px 一致且支持显式覆盖', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapDesktop(
        Center(
          child: SizedBox(
            width: 280,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DesktopTextField(controller: controller),
                const SizedBox(height: 8),
                DesktopSelect<String>(
                  key: const ValueKey('default-field-select'),
                  value: 'a',
                  options: const [
                    DesktopSelectOption(value: 'a', label: 'Alpha'),
                  ],
                  onChanged: (_) {},
                ),
                const SizedBox(height: 8),
                DesktopSelect<String>(
                  key: const ValueKey('compact-field-select'),
                  value: 'a',
                  height: 36,
                  options: const [
                    DesktopSelectOption(value: 'a', label: 'Alpha'),
                  ],
                  onChanged: (_) {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final textFieldHeight =
        tester.getSize(find.byType(DesktopTextField)).height;
    final defaultSelectHeight =
        tester
            .getSize(find.byKey(const ValueKey('default-field-select')))
            .height;
    final compactSelectHeight =
        tester
            .getSize(find.byKey(const ValueKey('compact-field-select')))
            .height;

    expect(textFieldHeight, 40);
    expect(defaultSelectHeight, textFieldHeight);
    expect(compactSelectHeight, 36);
  });

  testWidgets('DesktopTextField 在工位作用域与桌面主题下文本均严格垂直居中且与下拉等高', (tester) async {
    final ctrl40 = TextEditingController(text: '家庭媒体');
    final ctrl36 = TextEditingController(text: '紧凑输入');
    final ctrl32 = TextEditingController(text: '工具栏');
    addTearDown(() {
      ctrl40.dispose();
      ctrl36.dispose();
      ctrl32.dispose();
    });

    await tester.pumpWidget(
      wrapDesktop(
        AdminWorkstationScope(
          child: Center(
            child: SizedBox(
              width: 320,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DesktopTextField(
                    key: const ValueKey('field-40'),
                    controller: ctrl40,
                    hint: '例如：家庭媒体',
                  ),
                  const SizedBox(height: 8),
                  DesktopSelect<String>(
                    key: const ValueKey('select-40'),
                    value: 'library',
                    options: const [
                      DesktopSelectOption(value: 'library', label: 'library'),
                    ],
                    onChanged: (_) {},
                  ),
                  const SizedBox(height: 8),
                  DesktopTextField(
                    key: const ValueKey('field-36'),
                    controller: ctrl36,
                    height: 36,
                  ),
                  const SizedBox(height: 8),
                  DesktopSelect<String>(
                    key: const ValueKey('select-36'),
                    value: 'a',
                    height: 36,
                    options: const [
                      DesktopSelectOption(value: 'a', label: 'Alpha'),
                    ],
                    onChanged: (_) {},
                  ),
                  const SizedBox(height: 8),
                  DesktopTextField(
                    key: const ValueKey('field-32'),
                    controller: ctrl32,
                    height: 32,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    void expectCentered(String key, double expectedHeight) {
      final box = find.byKey(ValueKey(key));
      final editable = find.descendant(
        of: box,
        matching: find.byType(EditableText),
      );
      final boxRect = tester.getRect(box);
      final editableRect = tester.getRect(editable);
      expect(
        boxRect.height,
        expectedHeight,
        reason: '$key 外框高度应为 $expectedHeight',
      );
      expect(
        (editableRect.center.dy - boxRect.center.dy).abs(),
        lessThanOrEqualTo(1.0),
        reason:
            '$key 内部 EditableText 未垂直居中：box=$boxRect, editable=$editableRect',
      );
    }

    expectCentered('field-40', 40);
    expectCentered('field-36', 36);
    expectCentered('field-32', 32);

    final select40Rect = tester.getRect(
      find.byKey(const ValueKey('select-40')),
    );
    final select40TextRect = tester.getRect(find.text('library'));
    expect(select40Rect.height, 40);
    expect(
      (select40TextRect.center.dy - select40Rect.center.dy).abs(),
      lessThanOrEqualTo(1.0),
      reason: 'DesktopSelect 文案应垂直居中',
    );
    expect(tester.getRect(find.byKey(const ValueKey('select-36'))).height, 36);
  });

  test('所有 isCollapsed: true 的 InputDecoration 都必须显式重置 constraints', () {
    final libDir = Directory('lib');
    final violations = <String>[];
    final pattern = RegExp(r'InputDecoration\s*\(([\s\S]*?)\)');
    for (final entity in libDir.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final content = entity.readAsStringSync();
      if (!content.contains('isCollapsed: true')) continue;
      for (final match in pattern.allMatches(content)) {
        final body = match.group(1) ?? '';
        if (body.contains('isCollapsed: true') &&
            !body.contains('constraints:')) {
          final line =
              '\n'.allMatches(content.substring(0, match.start)).length + 1;
          violations.add('${entity.path}:$line');
        }
      }
    }
    expect(
      violations,
      isEmpty,
      reason:
          'isCollapsed: true 的 InputDecoration 必须显式传 constraints: const BoxConstraints()，'
          '否则会继承主题 InputDecorationTheme.constraints 导致文本贴顶。违规：$violations',
    );
  });
}
