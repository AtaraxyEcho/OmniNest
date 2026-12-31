import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/pages/desktop_photos_page.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_theme.dart';
import 'package:omninest/features/photos/photo_dashboard.dart';
import 'package:omninest/features/photos/application/photo_display_order_controller.dart';
import 'package:omninest/features/photos/data/photo_api.dart';
import 'package:omninest/features/photos/domain/photo_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'desktop_test_harness.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpPhotos(
    WidgetTester tester, {
    bool empty = false,
    List<Override> extra = const <Override>[],
  }) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [...desktopSeedOverrides(empty: empty), ...extra],
        child: wrapDesktop(const DesktopPhotosPage()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));
  }

  testWidgets('图库按日分组并铺成等高一排', (tester) async {
    await pumpPhotos(tester);

    expect(find.textContaining('4382'), findsOneWidget);
    expect(find.text('Library'), findsWidgets);
    expect(find.text('Favorites'), findsWidgets);
    expect(find.text('Albums'), findsWidgets);

    // 七张种子照片都没有拍摄时间，落到同一个「未知日期」分组里。
    expect(find.textContaining('7 items'), findsOneWidget);
    expect(find.text('Frame 1'), findsOneWidget);
  });

  testWidgets('悬停日期组显示左侧批量选择并可全选该日', (tester) async {
    await pumpPhotos(tester);
    final selectDay = find.byTooltip('Select this day');
    expect(selectDay, findsOneWidget);

    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(pointer.hover(tester.getCenter(selectDay)));
    await tester.pump(const Duration(milliseconds: 320));
    final fade = find.ancestor(
      of: selectDay,
      matching: find.byType(AnimatedOpacity),
    );
    expect(tester.widget<AnimatedOpacity>(fade.first).opacity, 1);

    await tester.tap(selectDay);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.byTooltip('Deselect this day'), findsOneWidget);
    expect(find.text('7 selected'), findsAtLeastNWidgets(1));
  });

  testWidgets('Ctrl 点选进入选中态，再点第二张是切换而不是打开', (tester) async {
    await pumpPhotos(tester);

    // Ctrl + 点击第一张：进选中集（不跳大图）。
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.tap(find.text('Frame 1'));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.text('1 selected'), findsOneWidget);

    // 选中态下普通点击也是切换：不然一点就跳走，第二张永远选不中。
    await tester.tap(find.text('Frame 2'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.text('2 selected'), findsOneWidget);

    // 最终 polish.css 用 3px 强调色与 5px 白色的双内环，而非外投影。
    expect(
      find.byKey(const ValueKey('desktop-photo-selected-ring-p-0')),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Clear selection'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.text('1 selected'), findsNothing);
    expect(find.text('2 selected'), findsNothing);
  });

  testWidgets('长按已选照片拖到目标位：整组选中项一起换位并在松开后保存', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final api = _FakePhotoApi();
    await pumpPhotos(tester, extra: [photoApiProvider.overrideWithValue(api)]);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.tap(find.text('Frame 1'));
    await tester.tap(find.text('Frame 2'));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(find.text('2 selected'), findsOneWidget);

    final source = find.byKey(const ValueKey('desktop-photo-p-0'));
    final target = find.byKey(const ValueKey('desktop-photo-p-2'));
    final gesture = await tester.startGesture(
      tester.getCenter(source),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 220));
    expect(
      find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == '_PhotoDragFeedback',
      ),
      findsOneWidget,
    );
    await gesture.moveTo(tester.getCenter(target));
    await tester.pump();
    await gesture.up();
    await tester.pump();
    // 落位要经过两帧 postFrame 才启动 420ms 归位，再等动画跑完提交顺序。
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(DesktopPhotosPage)),
    );
    expect(container.read(photoDisplayOrderProvider)['library:unknown'], [
      'p-2',
      'p-0',
      'p-1',
      'p-3',
      'p-4',
      'p-5',
      'p-6',
    ]);
    expect(
      container.read(desktopToastProvider).single.message,
      'Moved 2 photos',
    );
    expect(api.savedOrders['library:unknown'], <String>[
      'p-2',
      'p-0',
      'p-1',
      'p-3',
      'p-4',
      'p-5',
      'p-6',
    ]);
  });

  testWidgets('Escape 取消长按拖动后清理预览，再点击打开所点照片', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final router = GoRouter(
      initialLocation: '/photos',
      routes: [
        GoRoute(
          path: '/photos',
          builder: (context, state) => const DesktopPhotosPage(),
        ),
        GoRoute(
          path: '/photos/:photoId',
          builder:
              (context, state) => Center(
                child: Text('viewer:${state.pathParameters['photoId']}'),
              ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: desktopSeedOverrides(),
        child: MaterialApp.router(
          routerConfig: router,
          theme: DesktopTheme.resolve(isDark: true, accent: DesktopAccent.sage),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          builder:
              (context, child) => DesktopRouterScope(
                router: router,
                child: child ?? const SizedBox.shrink(),
              ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));

    final source = find.byKey(const ValueKey<String>('desktop-photo-p-0'));
    final gesture = await tester.startGesture(
      tester.getCenter(source),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump(const Duration(milliseconds: 320));
    expect(
      find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == '_PhotoDragFeedback',
      ),
      findsOneWidget,
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    // v10 先在当帧把实体图恢复 1.0，幽灵 Overlay 在下一帧回收。
    await tester.pump();
    expect(
      find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == '_PhotoDragFeedback',
      ),
      findsNothing,
    );
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const ValueKey<String>('desktop-photo-p-2')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.text('viewer:p-2'), findsOneWidget);
  });

  testWidgets('长按后原地松手不留预览，再点击打开所点照片', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final router = GoRouter(
      initialLocation: '/photos',
      routes: [
        GoRoute(
          path: '/photos',
          builder: (context, state) => const DesktopPhotosPage(),
        ),
        GoRoute(
          path: '/photos/:photoId',
          builder:
              (context, state) => Center(
                child: Text('viewer:${state.pathParameters['photoId']}'),
              ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: desktopSeedOverrides(),
        child: MaterialApp.router(
          routerConfig: router,
          theme: DesktopTheme.resolve(isDark: true, accent: DesktopAccent.sage),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          builder:
              (context, child) => DesktopRouterScope(
                router: router,
                child: child ?? const SizedBox.shrink(),
              ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));

    final source = find.byKey(const ValueKey<String>('desktop-photo-p-0'));
    final gesture = await tester.startGesture(
      tester.getCenter(source),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump(const Duration(milliseconds: 320));
    await gesture.up();
    await tester.pump();
    // 原型在每次已激活的长按拖动结束后都屏蔽 250ms 尾随 click：原地
    // 松手只能收起预览，不能误打开被长按的那张照片。
    expect(find.text('viewer:p-0'), findsNothing);
    await tester.pump(const Duration(milliseconds: 300));

    final feedback = find.byWidgetPredicate(
      (widget) => widget.runtimeType.toString() == '_PhotoDragFeedback',
    );
    expect(feedback, findsNothing);

    await tester.tap(find.byKey(const ValueKey<String>('desktop-photo-p-2')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.text('viewer:p-2'), findsOneWidget);
    expect(feedback, findsNothing);
  });

  testWidgets('常规单击（按下 120ms 越过 90ms 按压预览阈值但未达 300ms 拖拽）首次点击即打开详情页', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final router = GoRouter(
      initialLocation: '/photos',
      routes: [
        GoRoute(
          path: '/photos',
          builder: (context, state) => const DesktopPhotosPage(),
        ),
        GoRoute(
          path: '/photos/:photoId',
          builder:
              (context, state) => Center(
                child: Text('viewer:${state.pathParameters['photoId']}'),
              ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: desktopSeedOverrides(),
        child: MaterialApp.router(
          routerConfig: router,
          theme: DesktopTheme.resolve(isDark: true, accent: DesktopAccent.sage),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          builder:
              (context, child) => DesktopRouterScope(
                router: router,
                child: child ?? const SizedBox.shrink(),
              ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));

    final target = find.byKey(const ValueKey<String>('desktop-photo-p-1'));
    final gesture = await tester.startGesture(
      tester.getCenter(target),
      kind: PointerDeviceKind.mouse,
    );
    // 模拟真实鼠标按住 120ms（越过 90ms photoReorderPressPreview 触发点但未达 300ms 拖拽阈值）。
    await tester.pump(const Duration(milliseconds: 120));
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.text('viewer:p-1'), findsOneWidget);
  });

  testWidgets('收藏页只列收藏的照片', (tester) async {
    await pumpPhotos(tester);
    await tester.tap(find.text('Favorites').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.text('Golden hour'), findsWidgets);
    expect(find.text('Frame 1'), findsNothing);
  });

  testWidgets('地点按 GPS 聚合，卡片给出地名与张数', (tester) async {
    await pumpPhotos(
      tester,
      extra: [
        photoLocationGroupsProvider.overrideWith(
          (ref) async => [
            PhotoGroup(
              groupKey: 'Kyoto',
              photoCount: 12,
              photos: [seededPhoto],
            ),
          ],
        ),
      ],
    );

    await tester.tap(find.text('Places').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    // 地点列表与下方选中地点的标题各出现一次。
    expect(find.text('Kyoto'), findsWidgets);
    expect(find.text('12 photos'), findsWidgets);
  });

  testWidgets('回收站分区给出保留期说明', (tester) async {
    await pumpPhotos(tester);

    await tester.tap(find.text('Trash').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(
      find.textContaining('kept until you delete them permanently'),
      findsWidgets,
    );
  });

  testWidgets('相册页列出相册名与张数', (tester) async {
    await pumpPhotos(tester);
    await tester.tap(find.text('Albums').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.text('Golden hour'), findsOneWidget);
    expect(find.text('42 items'), findsOneWidget);
  });

  testWidgets('空库时落到空态', (tester) async {
    await pumpPhotos(tester, empty: true);

    expect(find.text('No photos yet.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('悬停点击照片收藏钮 0ms 乐观切红心，且不等待远端往返也不拉起中心控制器', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final completer = Completer<void>();
    final repo = _DeferredFavoritePhotoRepository(completer);
    final baseOverrides = desktopSeedOverrides()
        .where((o) => !o.toString().contains('photoRepositoryProvider'))
        .toList(growable: true);
    // 直接嵌套一层 ProviderScope 覆盖 photoRepositoryProvider，避免同级重复 override。
    await tester.pumpWidget(
      ProviderScope(
        overrides: baseOverrides,
        child: ProviderScope(
          overrides: [photoRepositoryProvider.overrideWithValue(repo)],
          child: wrapDesktop(const DesktopPhotosPage()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));

    final pageElement = tester.element(find.byType(DesktopPhotosPage));
    final l10n = AppLocalizations.of(pageElement);
    // p-0 在种子数据中已收藏，选用未收藏的 p-1 验证悬停显心与 0ms 乐观切红心。
    final tile = find.byKey(const ValueKey<String>('desktop-photo-p-1'));
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(pointer.hover(tester.getCenter(tile)));
    await tester.pump();

    final favBtn = find.descendant(
      of: tile,
      matching: find.byTooltip(l10n.photosFavorite),
    );
    expect(favBtn, findsOneWidget);
    // 已移除无意义的右上角详情按钮，悬停只保留收藏钮。
    expect(
      find.descendant(
        of: tile,
        matching: find.byTooltip(l10n.desktopOpenDetails),
      ),
      findsNothing,
    );

    // 点击收藏：在远端 addFavorite 尚未返回前（Completer 未完成），UI 已同步乐观翻为红心，
    // 且不会无故拉起未挂载的 photoCenterControllerProvider 全库初始化请求。
    await tester.tap(favBtn);
    await tester.pump();
    expect(repo.addedIds, ['p-1']);
    expect(
      find.descendant(
        of: tile,
        matching: find.byTooltip(l10n.photosUnfavorite),
      ),
      findsOneWidget,
    );
    final container = ProviderScope.containerOf(pageElement);
    expect(container.exists(photoCenterControllerProvider), isFalse);

    completer.complete();
    await tester.pump(const Duration(milliseconds: 520));
    expect(
      find.descendant(
        of: tile,
        matching: find.byTooltip(l10n.photosUnfavorite),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}

class _DeferredFavoritePhotoRepository implements PhotoRepository {
  _DeferredFavoritePhotoRepository(this._completer);

  final Completer<void> _completer;
  final List<String> addedIds = <String>[];

  @override
  Future<PhotoPage> listPhotos({
    int page = 0,
    String? query,
    int size = 50,
    String sort = 'dateTaken,desc',
  }) async => PhotoPage(
    items: seededPhotoDashboard.recentPhotos,
    page: 0,
    size: 50,
    totalElements: seededPhotoDashboard.recentPhotos.length,
    totalPages: 1,
  );

  @override
  Future<PhotoPage> listFavorites({
    int page = 0,
    String? query,
    int size = 50,
    String sort = 'dateTaken,desc',
  }) async => PhotoPage(
    items: seededPhotoDashboard.favoritePhotos,
    page: 0,
    size: 50,
    totalElements: seededPhotoDashboard.favoritePhotos.length,
    totalPages: 1,
  );

  @override
  Future<void> addFavorite(String photoId) {
    addedIds.add(photoId);
    return _completer.future;
  }

  @override
  Future<void> removeFavorite(String photoId) => _completer.future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// 只实现展示排序端点的照片 API 桩：其余方法在测试里不应被触达。
class _FakePhotoApi implements PhotoApi {
  final Map<String, List<String>> savedOrders = <String, List<String>>{};

  @override
  Future<void> saveDisplayOrder(
    String contextKey,
    List<String> photoIds,
  ) async {
    savedOrders[contextKey] = List<String>.of(photoIds);
  }

  @override
  Future<Map<String, List<String>>> listDisplayOrders() async {
    return <String, List<String>>{
      for (final entry in savedOrders.entries)
        entry.key: List<String>.of(entry.value),
    };
  }

  @override
  Future<void> deleteDisplayOrder(String contextKey) async {
    savedOrders.remove(contextKey);
  }

  @override
  Future<void> reorderAlbumItems({
    required String albumId,
    required List<String> photoIds,
  }) async {
    savedOrders['album:$albumId'] = List<String>.of(photoIds);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
