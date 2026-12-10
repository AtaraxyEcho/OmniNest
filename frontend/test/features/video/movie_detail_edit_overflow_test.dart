import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/features/video/application/movie_controller.dart';
import 'package:omninest/features/video/domain/movie_files.dart';
import 'package:omninest/features/video/domain/movie_library_models.dart';
import 'package:omninest/features/video/presentation/pages/movie_detail_page.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

void main() {
  for (final scale in <double>[1.15, 1.3]) {
    testWidgets('详情页编辑态在字体档位 $scale 下不溢出', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            movieDetailProvider('video-1').overrideWith((ref) async => _item),
            videoFavoriteStatusProvider(
              'video-1',
            ).overrideWith((ref) async => false),
            authSessionProvider.overrideWith(() => _AdminSessionNotifier()),
          ],
          child: MaterialApp(
            theme: ThemeData.dark(),
            localizationsDelegates: kOmniNestLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('zh'),
            builder: (context, child) {
              return MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child ?? const SizedBox.shrink(),
              );
            },
            home: const MovieDetailPage(videoItemId: 'video-1'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('编辑'));
      await tester.pump();

      expect(find.byType(TextField), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('影片文件与字幕通过详情内 BottomSheet 展开', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          movieDetailProvider('video-1').overrideWith((ref) async => _item),
          videoFavoriteStatusProvider(
            'video-1',
          ).overrideWith((ref) async => false),
          movieItemFilesProvider('video-1').overrideWith(
            (ref) async =>
                const MovieFiles(files: [], transcodingEnabled: false),
          ),
          movieVersionsProvider('video-1').overrideWith((ref) async => []),
          movieSubtitlesProvider('video-1').overrideWith((ref) async => []),
          authSessionProvider.overrideWith(() => _AdminSessionNotifier()),
        ],
        child: MaterialApp(
          theme: ThemeData.dark(),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          home: const MovieDetailPage(videoItemId: 'video-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 原型详情页没有「文件 / 字幕」这一行 chip，两个管理入口收在「更多」面板里。
    final moreButton = find.byTooltip('更多操作');
    expect(moreButton, findsOneWidget);
    await tester.tap(moreButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('管理媒体'));
    await tester.pumpAndSettle();
    expect(find.text('文件'), findsOneWidget);

    await tester.ensureVisible(find.text('文件'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('文件'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('暂无媒体文件'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close_rounded).last);
    await tester.pumpAndSettle();

    await tester.tap(moreButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('管理媒体'));
    await tester.pumpAndSettle();
    // 模态 sheet 自身可滚，必须滚 sheet 内的 Scrollable 才能访问较后的行。
    final sheetScrollable =
        find
            .descendant(
              of: find.byType(BottomSheet),
              matching: find.byType(Scrollable),
            )
            .first;
    // 按组件定位磁贴：sheet 内可能存在其它「字幕」文本，按文本取 first 会点错。
    final subtitlesTile = find.text('字幕');
    expect(subtitlesTile, findsOneWidget);
    await tester.scrollUntilVisible(
      subtitlesTile,
      120,
      scrollable: sheetScrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(subtitlesTile);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('暂无字幕'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

final MovieVideoItem _item = MovieVideoItem(
  id: 'video-1',
  fileNodeId: 'file-1',
  mediaType: 'MOVIE',
  title: 'A Long Movie Title For Overflow Check',
  releaseDate: DateTime(2024, 3, 8),
  runtimeSeconds: 7200,
  metadataStatus: 'READY',
  nfoStatus: 'READY',
  updatedAt: DateTime(2024, 6, 1),
  metadata: const <String, dynamic>{},
  genres: const ['Sci-Fi', 'Drama', 'Thriller'],
  crewMembers: const [MovieCrewMember(name: 'Nolan', job: 'Director')],
  rating: 8.1,
);

class _AdminSessionNotifier extends AuthSessionNotifier {
  @override
  Future<AuthSessionState> build() async => AuthSessionState(
    user: UserProfile(
      id: 'user-1',
      username: 'admin',
      role: 'ADMIN',
      permissions: const <String>{'media:write'},
    ),
  );
}
