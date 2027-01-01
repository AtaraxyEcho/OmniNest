import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/desktop/pages/desktop_reader_series_page.dart';
import 'package:omninest/app/desktop/pages/desktop_reader_secondary_pages.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_goals_and_heatmap.dart';
import 'package:omninest/features/reader/reader_dashboard.dart';

import '../../app/desktop/desktop_test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase B domain models & series key', () {
    test('encode/decode seriesKey round-trip supports CJK and symbols', () {
      const series = '地球往事 / 三体全集';
      final encoded = encodeReaderSeriesKey(series);
      expect(encoded.contains('='), isFalse);
      expect(encoded.contains('/'), isFalse);
      expect(encoded.contains('+'), isFalse);
      expect(decodeReaderSeriesKey(encoded), equals(series));
    });

    test('ReaderReadingGoal clamps progress between 0 and 1', () {
      const goal = ReaderReadingGoal(
        dailyMinutesTarget: 30,
        weeklyMinutesTarget: 200,
        yearlyBooksTarget: 10,
        todayMinutes: 45,
        weekMinutes: 100,
        yearCompletedBooks: 3,
      );
      expect(goal.dailyProgress, equals(1.0));
      expect(goal.weeklyProgress, closeTo(0.5, 0.001));
      expect(goal.yearlyProgress, closeTo(0.3, 0.001));
    });

    test('ReaderItemActivity parses dailyMinutes and recentSessions', () {
      final activity = ReaderItemActivity.fromJson({
        'itemId': 'book-1',
        'totalDurationSeconds': 5400,
        'sessionCount': 3,
        'avgSessionSeconds': 1800,
        'firstReadAt': '2026-12-20T08:00:00Z',
        'lastReadAt': '2026-12-29T21:15:00Z',
        'dailyMinutes': [
          {'date': '2026-12-28', 'minutes': 40},
          {'date': '2026-12-29', 'minutes': 50},
        ],
        'recentSessions': [
          {
            'id': 's-1',
            'startedAt': '2026-12-29T20:25:00Z',
            'endedAt': '2026-12-29T21:15:00Z',
            'durationSeconds': 3000,
          },
        ],
      });
      expect(activity.totalDurationSeconds, equals(5400));
      expect(activity.sessionCount, equals(3));
      expect(activity.dailyMinutes.length, equals(2));
      expect(activity.recentSessions.single.durationSeconds, equals(3000));
    });

    test('ReaderSeriesDetail resolves nextVolume from nextVolumeItemId', () {
      final detail = ReaderSeriesDetail.fromJson({
        'seriesKey': encodeReaderSeriesKey('Dune'),
        'seriesName': 'Dune',
        'authorName': 'Frank Herbert',
        'contentKind': 'TEXT',
        'volumeCount': 2,
        'completedVolumeCount': 1,
        'aggregateProgress': 0.72,
        'nextVolumeItemId': 'vol-2',
        'volumes': [
          {
            'id': 'vol-1',
            'title': 'Dune',
            'itemType': 'EPUB',
            'volumeNumber': 1,
            'progressPercent': 100,
            'readingStatus': 'COMPLETED',
          },
          {
            'id': 'vol-2',
            'title': 'Dune Messiah',
            'itemType': 'EPUB',
            'volumeNumber': 2,
            'progressPercent': 44,
            'readingStatus': 'READING',
          },
        ],
      });
      expect(detail.nextVolume?.id, equals('vol-2'));
      expect(detail.volumes.length, equals(2));
    });
  });

  group('Phase B desktop widgets', () {
    testWidgets(
      'DesktopReaderStatsPage renders goals card and 365-day heatmap',
      (tester) async {
        tester.view.physicalSize = kDesktopViewport;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final year = DateTime.now().year;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              ...desktopSeedOverrides(
                readerHeatmap:
                    (requestedYear) => ReaderHeatmap(
                      year: requestedYear,
                      totalMinutes: 640,
                      activeDays: 18,
                      completedBooksInYear: 4,
                      days: [
                        ReaderHeatmapDay(
                          date: DateTime(requestedYear, 3, 15),
                          minutes: 45,
                          level: 2,
                        ),
                        ReaderHeatmapDay(
                          date: DateTime(requestedYear, 12, 29),
                          minutes: 95,
                          level: 4,
                        ),
                      ],
                    ),
              ),
              readerStatsOverviewProvider.overrideWith(
                (ref) async => ReaderStatsOverview(
                  dailyMinutes: [
                    ReaderDailyMinutes(
                      date: DateTime(year, 12, 28),
                      minutes: 35,
                    ),
                    ReaderDailyMinutes(
                      date: DateTime(year, 12, 29),
                      minutes: 25,
                    ),
                  ],
                  completedCount: 4,
                  inProgressCount: 2,
                  totalItems: 10,
                  inProgressItems: const [],
                ),
              ),
              readerStatsProvider.overrideWith(
                (ref) async => const ReaderReadingStats(
                  totalMinutesToday: 25,
                  totalMinutesThisWeek: 145,
                  currentStreak: 3,
                  longestStreak: 7,
                  totalBooksRead: 4,
                ),
              ),
            ],
            child: wrapDesktop(
              const DesktopShellScope(
                hosted: true,
                child: DesktopReaderStatsPage(),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(tester.takeException(), isNull);
        expect(find.byType(ReaderReadingGoalsCard), findsOneWidget);
        expect(find.byType(ReaderYearlyHeatmapCard), findsOneWidget);
        expect(find.text('READING GOALS'), findsOneWidget);
        expect(find.text('$year READING HEATMAP'), findsOneWidget);
        expect(find.textContaining('18 active days'), findsOneWidget);
      },
    );

    testWidgets('DesktopReaderSeriesPage renders volumes and next volume CTA', (
      tester,
    ) async {
      tester.view.physicalSize = kDesktopViewport;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final key = encodeReaderSeriesKey('Chainsaw Man');
      final seriesDetail = ReaderSeriesDetail(
        seriesKey: key,
        seriesName: 'Chainsaw Man',
        authorName: 'Tatsuki Fujimoto',
        contentKind: 'COMIC',
        volumeCount: 2,
        completedVolumeCount: 1,
        aggregateProgress: 0.65,
        nextVolumeItemId: 'c-2',
        volumes: [
          ReaderItem(
            id: 'c-1',
            itemType: 'CBZ',
            contentKind: 'COMIC',
            readerType: 'MANGA',
            title: 'Chainsaw Man Vol. 1',
            authorName: 'Tatsuki Fujimoto',
            seriesName: 'Chainsaw Man',
            volumeNumber: 1,
            progressPercent: 100,
            readingStatus: ReaderReadingStatus.completed,
            updatedAt: DateTime(2026, 12, 28),
          ),
          ReaderItem(
            id: 'c-2',
            itemType: 'CBZ',
            contentKind: 'COMIC',
            readerType: 'MANGA',
            title: 'Chainsaw Man Vol. 2',
            authorName: 'Tatsuki Fujimoto',
            seriesName: 'Chainsaw Man',
            volumeNumber: 2,
            progressPercent: 30,
            readingStatus: ReaderReadingStatus.reading,
            updatedAt: DateTime(2026, 12, 29),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...desktopSeedOverrides(),
            readerSeriesDetailProvider.overrideWith(
              (ref, k) async => seriesDetail,
            ),
          ],
          child: wrapDesktop(
            DesktopShellScope(
              hosted: true,
              child: DesktopReaderSeriesPage(seriesKey: key),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(tester.takeException(), isNull);
      expect(find.text('Chainsaw Man'), findsWidgets);
      expect(find.text('Continue · Vol. 2'), findsOneWidget);
      expect(find.text('Chainsaw Man Vol. 1'), findsWidgets);
      expect(find.text('Chainsaw Man Vol. 2'), findsWidgets);
    });
  });
}
