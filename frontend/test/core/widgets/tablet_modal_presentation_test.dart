import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';

void main() {
  testWidgets('平板横屏 showMobileModalSheet 正确分流右侧抽屉、底部抽屉与居中弹窗', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late BuildContext hostContext;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              hostContext = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    bool? capturedSideDrawer;
    BorderRadius? capturedRadius;
    showMobileModalSheet<void>(
      context: hostContext,
      presentation: MobileSheetPresentation.sideDrawer,
      builder: (ctx) {
        capturedSideDrawer = isMobileSideDrawer(ctx);
        capturedRadius = mobileSheetBorderRadius(ctx);
        return const MobileModalGlassShell(
          child: SizedBox.expand(child: Text('side-drawer-body')),
        );
      },
    );
    await tester.pumpAndSettle();

    expect(find.text('side-drawer-body'), findsOneWidget);
    expect(capturedSideDrawer, isTrue);
    expect(capturedRadius, BorderRadius.circular(24));
    final drawerRect = tester.getRect(find.text('side-drawer-body'));
    expect(drawerRect.left, greaterThan(700));
    Navigator.of(hostContext, rootNavigator: true).pop();
    await tester.pumpAndSettle();

    bool? capturedBottomTabletModal;
    showMobileModalSheet<void>(
      context: hostContext,
      presentation: MobileSheetPresentation.bottomSheet,
      builder: (ctx) {
        capturedBottomTabletModal = isMobileTabletModal(ctx);
        return const MobileModalGlassShell(
          child: SizedBox(height: 220, child: Text('bottom-sheet-body')),
        );
      },
    );
    await tester.pumpAndSettle();

    expect(find.text('bottom-sheet-body'), findsOneWidget);
    expect(capturedBottomTabletModal, isFalse);
    final bottomRect = tester.getRect(find.text('bottom-sheet-body'));
    // 平板 bottomSheet 形态以离地浮岛呈现（safeBottom 12 + 10 = 22dp 底边距）。
    expect(bottomRect.bottom, closeTo(778, 4));
    Navigator.of(hostContext, rootNavigator: true).pop();
    await tester.pumpAndSettle();
  });

  testWidgets('平板竖屏 sideDrawer 自动回落底部抽屉', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(760, 1024);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late BuildContext hostContext;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              hostContext = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    bool? capturedSideDrawer;
    showMobileModalSheet<void>(
      context: hostContext,
      presentation: MobileSheetPresentation.sideDrawer,
      builder: (ctx) {
        capturedSideDrawer = isMobileSideDrawer(ctx);
        return const MobileModalGlassShell(
          child: SizedBox(height: 240, child: Text('portrait-fallback')),
        );
      },
    );
    await tester.pumpAndSettle();

    expect(find.text('portrait-fallback'), findsOneWidget);
    expect(capturedSideDrawer, isFalse);
  });

  testWidgets('传入 env.sheetSolid 背景时自动升级为 MobileModalGlassShell', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late BuildContext hostContext;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              hostContext = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    showMobileModalSheet<void>(
      context: hostContext,
      backgroundColor: hostContext.env.sheetSolid,
      builder: (_) => const SizedBox(height: 180, child: Text('auto-glass')),
    );
    await tester.pumpAndSettle();

    expect(find.text('auto-glass'), findsOneWidget);
    expect(find.byType(MobileModalGlassShell), findsOneWidget);
  });
}
