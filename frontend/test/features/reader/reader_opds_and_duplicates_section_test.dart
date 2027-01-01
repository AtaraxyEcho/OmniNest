import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/environment.dart';
import 'package:omninest/app/environment_providers.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/app/theme/app_theme_palette.dart';
import 'package:omninest/features/reader/application/reader_opds_providers.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_opds_and_duplicates_section.dart';

class _FakeOpdsOverviewController extends ReaderOpdsOverviewController {
  @override
  Future<ReaderOpdsOverview> build() async => const ReaderOpdsOverview(
    enabled: true,
    opdsV12Path: '/api/v1/reader/opds/v1.2',
    opdsV20Path: '/api/v1/reader/opds/v2',
    tokens: <ReaderOpdsToken>[],
  );
}

class _FakeDuplicatesController extends ReaderDuplicatesController {
  @override
  Future<List<ReaderDuplicateGroup>> build() async =>
      const <ReaderDuplicateGroup>[];
}

void main() {
  testWidgets('OPDS 与重复书面板在英文 Locale 下全部渲染 ARB 英文文案，无硬编码中文泄漏', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appEnvironmentProvider.overrideWithValue(
            const AppEnvironment(
              apiBaseUrl: 'https://nest.example/api/v1',
              wsBaseUrl: 'wss://nest.example/ws',
            ),
          ),
          readerOpdsOverviewProvider.overrideWith(
            _FakeOpdsOverviewController.new,
          ),
          readerDuplicatesProvider.overrideWith(_FakeDuplicatesController.new),
        ],
        child: MaterialApp(
          theme: OmniNestTheme.from(AppThemePalette.dark),
          locale: const Locale('en'),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  ReaderOpdsTokensSection(),
                  ReaderDuplicatesSection(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('OPDS External Readers'), findsOneWidget);
    expect(find.text('Generate token'), findsOneWidget);
    expect(find.text('Duplicate Audit (0)'), findsOneWidget);
    expect(find.text('Rescan'), findsOneWidget);
    expect(find.textContaining('OPDS 外部阅读器接入'), findsNothing);
    expect(find.textContaining('语义重复书审计'), findsNothing);
    expect(
      find.text('https://nest.example/api/v1/reader/opds/v1.2'),
      findsOneWidget,
    );
  });
}
