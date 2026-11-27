import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/pages/desktop_reader_progress.dart';
import 'package:omninest/app/desktop/widgets/desktop_window_controls.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/app/router.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_theme.dart';
import 'package:omninest/core/window/desktop_close_action.dart';
import 'package:omninest/core/window/desktop_close_behavior_controller.dart';
import 'package:omninest/core/window/desktop_close_flow.dart';
import 'package:omninest/core/window/window_chrome_controller.dart';
import 'package:omninest/features/notifications/application/notification_foreground_presenter.dart';
import 'package:omninest/features/notifications/application/notification_preferences_controller.dart';
import 'package:omninest/features/notifications/domain/notification_models.dart';
import 'package:omninest/features/notifications/domain/notification_preferences.dart';
import 'package:omninest/features/notifications/presentation/widgets/notification_foreground_toast.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeNotificationPrefs extends NotificationPreferencesController {
  @override
  Future<NotificationPreferences> build() async =>
      const NotificationPreferences();
}

class _FullscreenChrome extends WindowChromeController {
  @override
  WindowChromeState build() => const WindowChromeState(isFullscreen: true);
}

void main() {
  group('normalizeReaderProgressPercent', () {
    test('将领域 0.0..1.0 进度换算为 0..100 百分比并兼容旧桩值', () {
      expect(normalizeReaderProgressPercent(null), 0);
      expect(normalizeReaderProgressPercent(0), 0);
      expect(normalizeReaderProgressPercent(0.45), closeTo(45.0, 0.001));
      expect(normalizeReaderProgressPercent(0.92), closeTo(92.0, 0.001));
      expect(normalizeReaderProgressPercent(1.0), 100.0);
      expect(normalizeReaderProgressPercent(64), 64.0);
      expect(normalizeReaderProgressPercent(120), 100.0);
      expect(normalizeReaderProgressFraction(0.5), closeTo(0.5, 0.001));
      expect(normalizeReaderProgressFraction(1.0), 1.0);
    });
  });

  group('DesktopCloseBehaviorController 实时同步', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      DesktopCloseFlow.instance.reset();
    });

    test('DesktopCloseFlow.rememberAction 写入后同步更新 provider 状态', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(await container.read(desktopCloseBehaviorProvider.future), isNull);

      await DesktopCloseFlow.instance.rememberAction(
        DesktopCloseAction.minimizeToTray,
      );
      expect(
        container.read(desktopCloseBehaviorProvider).asData?.value,
        DesktopCloseAction.minimizeToTray,
      );

      await DesktopCloseFlow.instance.rememberAction(null);
      expect(
        container.read(desktopCloseBehaviorProvider).asData?.value,
        isNull,
      );
    });
  });

  group('DesktopShellController 图层收束与互斥', () {
    test('快捷键表与命令面板互斥，且按视觉层叠顺序逐层关闭', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(desktopShellProvider.notifier);

      notifier.setDock(true);
      notifier.setCommandPalette(true);
      notifier.setShortcuts(true);

      final state = container.read(desktopShellProvider);
      expect(state.shortcutsOpen, isTrue);
      expect(state.commandPaletteOpen, isFalse);

      expect(notifier.dismissTopLayer(), isTrue);
      expect(container.read(desktopShellProvider).shortcutsOpen, isFalse);
      expect(notifier.dismissTopLayer(), isTrue);
      expect(container.read(desktopShellProvider).dockOpen, isFalse);
      expect(notifier.dismissTopLayer(), isFalse);
    });
  });

  group('DesktopImmersiveWindowControls 平台与全屏守卫', () {
    Widget wrapControls({List<dynamic> overrides = const []}) {
      return ProviderScope(
        key: UniqueKey(),
        overrides: overrides.cast(),
        child: MaterialApp(
          theme: DesktopTheme.resolve(isDark: true, accent: DesktopAccent.sage),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          home: const SizedBox(
            width: 300,
            height: 80,
            child: DesktopImmersiveWindowControls(),
          ),
        ),
      );
    }

    testWidgets('Windows 非全屏渲染三键，macOS 与全屏态隐藏', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      try {
        await tester.pumpWidget(wrapControls());
        expect(find.byType(DesktopWindowControls), findsOneWidget);

        await tester.pumpWidget(
          wrapControls(
            overrides: [
              windowChromeControllerProvider.overrideWith(
                _FullscreenChrome.new,
              ),
            ],
          ),
        );
        expect(find.byType(DesktopWindowControls), findsNothing);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }

      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      try {
        await tester.pumpWidget(wrapControls());
        expect(find.byType(DesktopWindowControls), findsNothing);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  });

  group('NotificationForegroundToast 桌面桥接', () {
    testWidgets('位于 DesktopToastScope 内时走新版桌面 Toast 且触发自定义查看回调', (
      tester,
    ) async {
      final events = StreamController<NotificationDto>.broadcast();
      addTearDown(events.close);
      var openedDrawer = false;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const SizedBox.shrink(),
          ),
        ],
      );
      addTearDown(router.dispose);

      final container = ProviderContainer(
        overrides: [
          notificationForegroundEventsStreamProvider.overrideWith(
            (ref) => events.stream,
          ),
          notificationPreferencesProvider.overrideWith(
            _FakeNotificationPrefs.new,
          ),
          appRouterProvider.overrideWithValue(router),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: DesktopTheme.resolve(
              isDark: true,
              accent: DesktopAccent.sage,
            ),
            localizationsDelegates: kOmniNestLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('zh'),
            home: DesktopToastScope(
              child: NotificationForegroundToast(
                onOpenNotifications: () => openedDrawer = true,
                child: const Stack(children: [DesktopToasts()]),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      events.add(
        NotificationDto(
          id: 'n-1',
          type: 'SYSTEM',
          title: '导入任务已完成',
          read: false,
          createdAt: DateTime.utc(2026, 11, 27),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final toasts = container.read(desktopToastProvider);
      expect(toasts, hasLength(1));
      expect(toasts.first.message, '导入任务已完成');
      expect(toasts.first.onAction, isNotNull);

      toasts.first.onAction!.call();
      expect(openedDrawer, isTrue);

      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
    });
  });
}
