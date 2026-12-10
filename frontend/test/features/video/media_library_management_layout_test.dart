import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/features/video/application/movie_controller.dart';
import 'package:omninest/features/video/domain/movie_models.dart';
import 'package:omninest/features/video/presentation/widgets/movie_management.dart';
import 'package:omninest/features/video/presentation/widgets/movie_shell.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

void main() {
  testWidgets('review workspace exposes candidate hierarchy inline', (
    tester,
  ) async {
    await _pumpReviewWorkspace(
      tester,
      reviewRun: _readyRun,
      reviewPage: _reviewPage,
      reviewChildNodeId: 'SERIES:1',
      reviewChildPage: _reviewChildPage,
    );

    // 媒体树为父子嵌套列表：根层节点直接可见，无右侧详情面板。
    expect(find.text('候选电影'), findsOneWidget);
    expect(find.text('示例剧集'), findsOneWidget);
    expect(find.textContaining('选择左侧候选'), findsNothing);

    // 文件夹节点原地展开懒加载子节点。
    await tester.tap(find.text('示例剧集'));
    await tester.pumpAndSettle();

    expect(find.text('示例剧集 第1集'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('access workspace switches to paged selected users', (
    tester,
  ) async {
    await _pumpAccessPanel(tester);

    expect(
      find.widgetWithText(RadioListTile<MediaLibraryVisibility>, '私人'),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(RadioListTile<MediaLibraryVisibility>, '指定用户'),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(RadioListTile<MediaLibraryVisibility>, '全部成员'),
      findsOneWidget,
    );

    await tester.tap(
      find.widgetWithText(RadioListTile<MediaLibraryVisibility>, '指定用户'),
    );
    await tester.pumpAndSettle();

    expect(find.text('家庭成员'), findsOneWidget);
    expect(find.text('@member'), findsOneWidget);
    expect(find.text('保存访问权限'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('management navigation follows media library permission', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Future<void> pumpShell(bool canManage) {
      return tester.pumpWidget(
        ProviderScope(
          overrides: [
            userCapabilitiesProvider.overrideWithValue(
              UserCapabilities.fromUser(
                UserProfile(
                  id: 'user-1',
                  username: 'user',
                  role: 'USER',
                  permissions: {if (canManage) 'media:library:manage'},
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: OmniNestTheme.light(),
            localizationsDelegates: kOmniNestLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('zh'),
            home: const MobileShellScope(
              hosted: true,
              child: Scaffold(
                body: MovieShell(
                  section: MovieSection.movies,
                  childFor: _sectionBody,
                ),
              ),
            ),
          ),
        ),
      );
    }

    void openHub() {
      final button = tester.widget<MobileGlassIconButton>(
        find.byWidgetPredicate(
          (widget) =>
              widget is MobileGlassIconButton &&
              widget.vector == OmniIcons.bookmark,
        ),
      );
      button.onPressed();
    }

    await pumpShell(false);
    await tester.pumpAndSettle();
    openHub();
    await tester.pumpAndSettle();
    expect(find.text('影片管理'), findsNothing);
    Navigator.of(
      tester.element(find.text('支持用户自定义或自动生成合集，例如电影宇宙、导演作品集和家庭收藏。')),
    ).pop();
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await pumpShell(true);
    await tester.pumpAndSettle();
    openHub();
    await tester.pumpAndSettle();
    expect(find.text('影片管理'), findsOneWidget);
  });
}

Widget _sectionBody(MovieSection section) => Text('body:${section.name}');

Future<void> _pumpReviewWorkspace(
  WidgetTester tester, {
  MediaScanRun? reviewRun,
  MediaPage<MediaScanTreeNode>? reviewPage,
  String? reviewChildNodeId,
  MediaPage<MediaScanTreeNode>? reviewChildPage,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        latestMediaScanRunProvider(
          'movie',
        ).overrideWith((ref) => Stream.value(reviewRun)),
        if (reviewRun != null && reviewPage != null)
          mediaScanTreeProvider((
            runId: reviewRun.id,
            parentNodeId: null,
            page: 0,
            scope: 'PENDING',
          )).overrideWith((ref) async => reviewPage),
        if (reviewRun != null &&
            reviewChildNodeId != null &&
            reviewChildPage != null)
          mediaScanTreeProvider((
            runId: reviewRun.id,
            parentNodeId: reviewChildNodeId,
            page: 0,
            scope: 'PENDING',
          )).overrideWith((ref) async => reviewChildPage),
      ],
      child: MaterialApp(
        theme: OmniNestTheme.light(),
        localizationsDelegates: kOmniNestLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('zh'),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 900,
              child: MediaLibraryReviewWorkspace(
                source: _librarySources.first,
                treeHeight: 400,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpAccessPanel(WidgetTester tester) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        mediaLibraryAccessProvider('movie').overrideWith(
          (ref) async => const MediaLibraryAccessSettings(
            librarySourceId: 'movie',
            visibility: MediaLibraryVisibility.private,
            selectedUserIds: <String>{},
            version: 0,
          ),
        ),
        mediaLibraryAccessUsersProvider((query: '', page: 0)).overrideWith(
          (ref) async => const MediaPage<MediaLibraryUserCandidate>(
            items: [
              MediaLibraryUserCandidate(
                id: 'member-id',
                username: 'member',
                displayName: '家庭成员',
                status: 'ACTIVE',
              ),
            ],
            page: 0,
            size: 50,
            totalElements: 1,
            totalPages: 1,
          ),
        ),
      ],
      child: MaterialApp(
        theme: OmniNestTheme.light(),
        localizationsDelegates: kOmniNestLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('zh'),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 480,
              child: MediaLibraryAccessPanel(source: _librarySources.first),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

const _librarySources = [
  VideoLibrarySource(
    id: 'movie',
    name: '电影收藏',
    storageLocationId: 'storage',
    relativeRoot: 'Movie',
    libraryType: VideoLibraryType.movie,
    importPolicy: 'MANUAL_REVIEW',
    visibility: MediaLibraryVisibility.private,
    enabled: true,
    scanStatus: 'READY',
    healthStatus: 'AVAILABLE',
    lastScannedCount: 24,
    lastCreatedCount: 0,
    lastCandidateCount: 3,
    lastMissingCount: 0,
    version: 0,
  ),
];

const _readyRun = MediaScanRun(
  id: 'run-ready',
  librarySourceId: 'movie',
  generation: 2,
  selectionRevision: 4,
  status: 'READY',
  phase: 'DISCOVERY',
  discoveredCount: 26,
  candidateCount: 24,
  existingCount: 2,
  conflictCount: 1,
  unmatchedCount: 0,
  missingCount: 0,
  selectedCount: 3,
  appliedCount: 0,
  failedCount: 0,
);

const _reviewChildPage = MediaPage<MediaScanTreeNode>(
  items: [
    MediaScanTreeNode(
      nodeId: 'EPISODE:1',
      nodeType: 'FILE',
      title: '示例剧集 第1集',
      hasChildren: false,
      childCount: 0,
      candidateCount: 1,
      selectedCount: 1,
      issueCount: 0,
      selectionState: 'ALL',
      matchStatus: 'NEW',
    ),
  ],
  page: 0,
  size: 100,
  totalElements: 1,
  totalPages: 1,
);

const _reviewPage = MediaPage<MediaScanTreeNode>(
  items: [
    MediaScanTreeNode(
      nodeId: 'MOVIE:1',
      nodeType: 'MOVIE',
      title: '候选电影',
      subtitle: 'Movie/Candidate.2026.mkv',
      hasChildren: false,
      childCount: 0,
      candidateCount: 1,
      selectedCount: 1,
      issueCount: 0,
      selectionState: 'ALL',
      matchStatus: 'NEW',
    ),
    MediaScanTreeNode(
      nodeId: 'SERIES:1',
      nodeType: 'SERIES',
      title: '示例剧集',
      hasChildren: true,
      childCount: 2,
      candidateCount: 23,
      selectedCount: 2,
      issueCount: 1,
      selectionState: 'PARTIAL',
      matchStatus: 'AMBIGUOUS',
    ),
  ],
  page: 0,
  size: 100,
  totalElements: 2,
  totalPages: 1,
);
