import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/features/reader/application/reader_comic_service.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/pages/reader_item_detail_page.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

final _user = UserProfile(
  id: 'u1',
  username: 'tester',
  role: 'ADMIN',
  permissions: const {'media:write'},
);

class _FakeAuthSessionNotifier extends AuthSessionNotifier {
  @override
  Future<AuthSessionState> build() async => AuthSessionState(user: _user);
}

void main() {
  const comic = ReaderItem(
    id: 'comic-1',
    title: 'Sample Comic',
    itemType: 'CBZ',
    contentKind: 'COMIC',
    authorName: 'Sample Author',
    progressPercent: 0.42,
    rating: 8.5,
    updatedAt: null,
  );

  for (final entry in const [
    (width: 390.0, brightness: Brightness.dark),
    (width: 1280.0, brightness: Brightness.light),
  ]) {
    testWidgets('漫画详情在 ${entry.width.toInt()} 宽度和 2.0 文字缩放下无裁切', (
      tester,
    ) async {
      await _setViewport(tester, width: entry.width, height: 1100);
      await tester.pumpWidget(
        _TestApp(
          brightness: entry.brightness,
          textScaler: const TextScaler.linear(2),
          overrides: [
            authSessionProvider.overrideWith(_FakeAuthSessionNotifier.new),
            readerItemDetailProvider(
              'comic-1',
            ).overrideWith((ref) async => ReaderItemDetail(item: comic)),
            comicManifestMonitorProvider('comic-1').overrideWith(
              (ref) => Stream.value(
                ComicManifestMonitorState(
                  manifest: const ComicManifest(
                    itemId: 'comic-1',
                    sources: [],
                    catalog: [
                      ComicCatalogNode(
                        id: 'root',
                        nodeType: 'ROOT',
                        title: 'Root',
                      ),
                    ],
                    pages: [],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sample Comic'), findsWidgets);
      expect(find.text('Continue reading'), findsOneWidget);
      expect(_visibleText(tester), isNot(matches(RegExp(r'[\u4e00-\u9fff]'))));
      expect(tester.takeException(), isNull);
    });
  }
}

Future<void> _setViewport(
  WidgetTester tester, {
  required double width,
  required double height,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, height);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}

String _visibleText(WidgetTester tester) {
  return tester
      .widgetList<Text>(find.byType(Text))
      .map((widget) => widget.data ?? widget.textSpan?.toPlainText() ?? '')
      .join('\n');
}

class _TestApp extends StatelessWidget {
  const _TestApp({
    required this.overrides,
    this.brightness = Brightness.light,
    this.textScaler = TextScaler.noScaling,
  });

  final List<Override> overrides;
  final Brightness brightness;
  final TextScaler textScaler;

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: kOmniNestLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme:
            brightness == Brightness.dark
                ? OmniNestTheme.dark()
                : OmniNestTheme.light(),
        builder: (context, child) {
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: textScaler),
            child: child!,
          );
        },
        home: const MobileShellScope(
          hosted: true,
          child: ReaderItemDetailPage(itemId: 'comic-1'),
        ),
      ),
    );
  }
}
