import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/core/errors/app_exception.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:toastification/toastification.dart';

Widget _host(Widget child) {
  return OmniFeedbackClearanceHost(
    child: ToastificationWrapper(
      config: omniFeedbackToastConfig,
      child: MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: kOmniNestLocalizationsDelegates,
        supportedLocales: const [Locale('zh'), Locale('en')],
        home: Scaffold(body: Center(child: child)),
      ),
    ),
  );
}

/// 条目经 post-frame 回调挂入 AnimatedList，且入场动画需要时间推进，
/// 两次空帧加一段时长推进后才可见。
Future<void> _show(WidgetTester tester, String message) async {
  await tester.tap(find.byKey(ValueKey('trigger-$message')));
  await tester.pump();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

/// 冲刷自动关闭计时器与移除动画，避免测试结束残留 pending timer。
Future<void> _flush(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 10));
  await tester.pumpAndSettle();
}

Widget _trigger(
  String message, {
  OmniFeedbackSeverity severity = OmniFeedbackSeverity.info,
}) {
  return Builder(
    builder:
        (context) => TextButton(
          key: ValueKey('trigger-$message'),
          onPressed:
              () => showOmniFeedback(context, message, severity: severity),
          child: Text('触发-$message'),
        ),
  );
}

void main() {
  // toastification 为全局单例，manager 持有已销毁树的 overlayEntry 时会
  // 跳过 holder 重建，导致后续测试的条目永不渲染；每个用例前清空。
  setUp(() {
    toastification.managers.clear();
    resetOmniFeedbackClearanceForTest();
  });

  tearDown(() {
    resetOmniFeedbackClearanceForTest();
  });

  test('底部避让公式正确处理常驻底栏与软键盘且不重复叠加安全区', () {
    // 桌面未入壳宽屏：无底栏无键盘，保留 24dp 呼吸距。
    expect(
      resolveOmniFeedbackExtraBottomMargin(
        viewPaddingBottom: 0,
        viewInsetsBottom: 0,
        activeClearance: 0,
        isWideViewport: true,
      ),
      24.0,
    );
    // 手机手势区 24dp + 底栏与迷你播放器占位 156dp：需追加 156 - 24 = 132dp。
    expect(
      resolveOmniFeedbackExtraBottomMargin(
        viewPaddingBottom: 24,
        viewInsetsBottom: 0,
        activeClearance: 156,
        isWideViewport: false,
      ),
      132.0,
    );
    // 软键盘弹出 300dp 时，直接停靠键盘上方 12dp（312 - 24 = 288dp），不叠加底栏。
    expect(
      resolveOmniFeedbackExtraBottomMargin(
        viewPaddingBottom: 24,
        viewInsetsBottom: 300,
        activeClearance: 156,
        isWideViewport: false,
      ),
      288.0,
    );
  });

  testWidgets('三端全局反馈默认底部居中展示并支持向下轻扫关闭', (tester) async {
    expect(
      omniFeedbackToastConfig.alignment,
      AlignmentDirectional.bottomCenter,
    );
    await tester.pumpWidget(_host(_trigger('已加入收藏')));
    await _show(tester, '已加入收藏');

    final viewport = tester.getSize(find.byType(MaterialApp));
    final cardRect = tester.getRect(find.byType(Dismissible));
    // 提示卡片锚定在视口下半区且水平精确居中。
    expect(cardRect.center.dy, greaterThan(viewport.height * 0.7));
    expect((cardRect.center.dx - viewport.width / 2).abs(), lessThan(1.0));

    // 向下轻扫立即关闭提示条。
    await tester.drag(find.text('已加入收藏'), const Offset(0, 140));
    await tester.pumpAndSettle();
    expect(find.text('已加入收藏'), findsNothing);
  });

  testWidgets('底部避让作用域抬升提示条，覆盖路由弹出后自动回落', (tester) async {
    await tester.pumpWidget(
      _host(
        OmniFeedbackBottomClearance(
          bottom: 140,
          child: Builder(
            builder:
                (context) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _trigger('带底栏提示'),
                    TextButton(
                      key: const ValueKey('open-dialog'),
                      onPressed:
                          () => showDialog<void>(
                            context: context,
                            builder:
                                (dialogCtx) => AlertDialog(
                                  content: TextButton(
                                    key: const ValueKey('trigger-dialog-toast'),
                                    onPressed:
                                        () => showOmniFeedback(
                                          dialogCtx,
                                          '弹窗内提示',
                                        ),
                                    child: const Text('弹窗内触发'),
                                  ),
                                ),
                          ),
                      child: const Text('打开弹窗'),
                    ),
                  ],
                ),
          ),
        ),
      ),
    );
    await _show(tester, '带底栏提示');
    final liftedTop = tester.getRect(find.text('带底栏提示')).top;
    await _flush(tester);

    // 打开居中弹窗后，后台页面的 140dp 底栏避让自动让位，提示回落到靠近屏底位置。
    await tester.tap(find.byKey(const ValueKey('open-dialog')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('trigger-dialog-toast')));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    final loweredTop = tester.getRect(find.text('弹窗内提示')).top;

    expect(loweredTop, greaterThan(liftedTop + 80));
    await _flush(tester);
  });

  testWidgets('按 info 分级时长自动消失', (tester) async {
    await tester.pumpWidget(_host(_trigger('已复制')));
    await _show(tester, '已复制');
    expect(find.text('已复制'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('已复制'), findsNothing);
  });

  testWidgets('error 分级停留时间长于 info', (tester) async {
    await tester.pumpWidget(
      _host(_trigger('操作失败', severity: OmniFeedbackSeverity.error)),
    );
    await _show(tester, '操作失败');
    // info 默认 2 秒已消失的时点，error（4 秒）仍应可见。
    await tester.pump(const Duration(seconds: 2, milliseconds: 400));
    expect(find.text('操作失败'), findsOneWidget);
    await _flush(tester);
  });

  testWidgets('同文案合并为一条并重置计时', (tester) async {
    await tester.pumpWidget(_host(_trigger('已保存')));
    await _show(tester, '已保存');
    await tester.pump(const Duration(seconds: 1));
    await _show(tester, '已保存');
    // 旧条移除与新条重挂存在一个空窗期，需要额外 settle。
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('已保存'), findsOneWidget);
    await _flush(tester);
  });

  testWidgets('不同文案可并存且超出上限淘汰最旧', (tester) async {
    await tester.pumpWidget(
      _host(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final message in ['第一条', '第二条', '第三条', '第四条'])
              _trigger(message),
          ],
        ),
      ),
    );
    await _show(tester, '第一条');
    await _show(tester, '第二条');
    await _show(tester, '第三条');
    expect(find.text('第一条'), findsOneWidget);
    expect(find.text('第三条'), findsOneWidget);
    await _show(tester, '第四条');
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('第一条'), findsNothing);
    expect(find.text('第四条'), findsOneWidget);
    await _flush(tester);
  });

  testWidgets('动作按钮渲染在文案下方并回调', (tester) async {
    var fired = false;
    await tester.pumpWidget(
      _host(
        Builder(
          builder:
              (context) => TextButton(
                key: const ValueKey('trigger-action'),
                onPressed:
                    () => showOmniFeedback(
                      context,
                      '已移入回收站',
                      actionLabel: '撤销',
                      onAction: () => fired = true,
                    ),
                child: const Text('触发动作'),
              ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('trigger-action')));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('已移入回收站'), findsOneWidget);
    // 带动作的提示不允许整卡点按关闭：误触外围会丢掉唯一补救入口。
    await tester.tap(find.text('已移入回收站'));
    await tester.pump();
    expect(find.text('已移入回收站'), findsOneWidget);
    await tester.tap(find.text('撤销'));
    await tester.pump();
    expect(fired, isTrue);
    await tester.pumpAndSettle();
    expect(find.text('已移入回收站'), findsNothing);
  });

  testWidgets('showOmniError 走错误码本地化链路', (tester) async {
    await tester.pumpWidget(
      _host(
        Builder(
          builder:
              (context) => TextButton(
                key: const ValueKey('trigger-error'),
                onPressed:
                    () => showOmniError(
                      context,
                      const AppException(code: 'NETWORK_ERROR', message: 'raw'),
                    ),
                child: const Text('触发错误'),
              ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('trigger-error')));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    final l10n = AppLocalizations.of(
      tester.element(find.byType(Scaffold).first),
    );
    expect(find.text(l10n.errorNetworkError), findsOneWidget);
    expect(find.text('raw'), findsNothing);
    await _flush(tester);
  });

  testWidgets('unmounted 上下文调用安全返回', (tester) async {
    late BuildContext captured;
    await tester.pumpWidget(
      _host(
        Builder(
          builder: (context) {
            captured = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    showOmniFeedback(captured, '不应出现');
    await tester.pump();
    expect(find.text('不应出现'), findsNothing);
  });
}
