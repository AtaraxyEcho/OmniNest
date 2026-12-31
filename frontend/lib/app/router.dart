import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/boot_gate.dart';
import 'package:omninest/app/desktop/desktop_shell.dart';
import 'package:omninest/app/desktop/desktop_workspace_keep_alive.dart';
import 'package:omninest/app/desktop/pages/desktop_activity_pages.dart';
import 'package:omninest/app/desktop/pages/desktop_comic_import_page.dart';
import 'package:omninest/app/desktop/pages/desktop_file_preview_page.dart';
import 'package:omninest/app/desktop/pages/desktop_file_share_page.dart';
import 'package:omninest/app/desktop/pages/desktop_home_page.dart';
import 'package:omninest/app/desktop/pages/desktop_login_page.dart';
import 'package:omninest/app/desktop/pages/desktop_music_scan_page.dart';
import 'package:omninest/app/desktop/pages/desktop_photo_secondary_pages.dart';
import 'package:omninest/app/desktop/pages/desktop_reader_secondary_pages.dart';
import 'package:omninest/app/desktop/pages/desktop_reader_series_page.dart';
import 'package:omninest/app/desktop/pages/desktop_server_setup_page.dart';
import 'package:omninest/app/desktop/pages/desktop_shared_photo_pages.dart';
import 'package:omninest/app/desktop/pages/desktop_tools_page.dart';
import 'package:omninest/app/desktop/pages/desktop_movie_detail_page.dart';
import 'package:omninest/app/desktop/pages/desktop_series_detail_page.dart';
import 'package:omninest/app/desktop/pages/desktop_movies_page.dart';
import 'package:omninest/app/desktop/pages/desktop_now_playing_page.dart';
import 'package:omninest/app/desktop/pages/desktop_files_page.dart';
import 'package:omninest/app/desktop/pages/desktop_music_page.dart';
import 'package:omninest/app/desktop/pages/desktop_reader_page.dart';
import 'package:omninest/app/desktop/pages/desktop_book_detail_page.dart';
import 'package:omninest/app/desktop/pages/desktop_splash_page.dart';
import 'package:omninest/app/desktop/pages/desktop_settings_page.dart';
import 'package:omninest/app/desktop/pages/desktop_setup_page.dart';
import 'package:omninest/app/desktop/desktop_now_playing_transition.dart';
import 'package:omninest/app/desktop/desktop_photo_transition.dart';
import 'package:omninest/app/desktop/pages/desktop_photo_viewer_page.dart';
import 'package:omninest/app/desktop/pages/desktop_photos_page.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/app/environment_providers.dart';
import 'package:omninest/app/mobile_shell/mobile_app_shell.dart';
import 'package:omninest/app/phone_form_factor.dart';
import 'package:omninest/app/route/app_route_surface.dart';
import 'package:omninest/app/route/route_surface.dart';
import 'package:omninest/app/route/auth_gate.dart';
import 'package:omninest/app/web_initial_location.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/login_page.dart';
import 'package:omninest/core/server/presentation/server_setup_page.dart';
import 'package:omninest/core/server/server_config_controller.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/features/admin/application/admin_console_access_provider.dart';
import 'package:omninest/features/admin/presentation/pages/admin_dashboard_page.dart';
import 'package:omninest/features/backdrop/domain/app_backdrop_policy.dart';
import 'package:omninest/features/backdrop/application/app_backdrop_scene_controller.dart';
import 'package:omninest/app/mobile_shell/workspace_tools_page.dart';
import 'package:omninest/features/files/application/file_browser_models.dart';
import 'package:omninest/features/files/presentation/pages/file_browser_page.dart';
import 'package:omninest/features/files/presentation/pages/file_preview_route_page.dart';
import 'package:omninest/features/files/presentation/pages/file_share_preview_page.dart';
import 'package:omninest/features/library/presentation/pages/library_space_page.dart';
import 'package:omninest/features/music/presentation/pages/music_center_page.dart';
import 'package:omninest/features/music/presentation/pages/music_history_page.dart';
import 'package:omninest/features/music/presentation/pages/music_scan_page.dart';
import 'package:omninest/features/music/presentation/player/music_immersive_overlay.dart';
import 'package:omninest/features/notifications/presentation/pages/notification_page.dart';
import 'package:omninest/features/profile/presentation/pages/profile_page.dart';
import 'package:omninest/features/photos/application/photo_controller.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/features/photos/presentation/pages/photo_album_detail_page.dart';
import 'package:omninest/features/photos/presentation/pages/photo_album_photo_picker_page.dart';
import 'package:omninest/features/photos/presentation/pages/photo_detail_page.dart';
import 'package:omninest/app/navigation/photo_transition_registry.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_viewer_shared_transition.dart';
import 'package:omninest/features/photos/presentation/pages/photo_editor_page.dart';
import 'package:omninest/features/photos/presentation/pages/photo_groups_page.dart';
import 'package:omninest/features/photos/presentation/pages/photo_shared_album_page.dart';
import 'package:omninest/features/photos/presentation/pages/photo_shared_item_page.dart';
import 'package:omninest/features/photos/presentation/pages/photo_period_page.dart';
import 'package:omninest/features/photos/presentation/pages/photo_slideshow_page.dart';
import 'package:omninest/features/photos/presentation/pages/photos_page.dart';
import 'package:omninest/features/portal/presentation/pages/portal_page.dart';
import 'package:omninest/features/reader/domain/comic_models.dart';
import 'package:omninest/features/reader/presentation/pages/reader_center_page.dart';
import 'package:omninest/features/reader/presentation/pages/reader_bookshelf_page.dart';
import 'package:omninest/features/reader/presentation/pages/reader_stats_page.dart';
import 'package:omninest/features/reader/presentation/pages/reader_admin_page.dart';
import 'package:omninest/features/reader/presentation/pages/reader_series_detail_page.dart';
import 'package:omninest/features/reader/presentation/pages/reader_item_detail_page.dart';
import 'package:omninest/features/reader/presentation/pages/reader_view_page.dart';
import 'package:omninest/features/reader/presentation/pages/comic_reader_page.dart';
import 'package:omninest/features/reader/presentation/pages/pdf_reader_page.dart';
import 'package:omninest/features/reader/presentation/pages/comic_import_confirm_page.dart';
import 'package:omninest/core/search/scoped_search_source.dart';
import 'package:omninest/features/search/presentation/pages/mobile_search_page.dart';
import 'package:omninest/features/setup/application/initial_setup_controller.dart';
import 'package:omninest/features/tasks/presentation/pages/tasks_page.dart';
import 'package:omninest/features/video/application/movie_center_state.dart';
import 'package:omninest/features/video/presentation/pages/movie_center_page.dart';
import 'package:omninest/features/video/presentation/pages/movie_detail_page.dart';
import 'package:omninest/features/video/presentation/pages/movie_player_page.dart';
import 'package:omninest/features/video/presentation/pages/series_detail_page.dart';
import 'package:omninest/core/window/desktop_close_action.dart';
import 'package:omninest/app/mobile_shell/mobile_shell_form.dart';
export 'package:omninest/app/route/auth_gate.dart';

/// 根 Navigator 键：复用 `desktopCloseNavigatorKey`，确保窗口关闭确认弹窗与
/// 沉浸式全窗路由均挂载在桌面工作区壳层之上的同一根导航器中。
final GlobalKey<NavigatorState> rootNavigatorKey = desktopCloseNavigatorKey;

/// 桌面工作区内容 Navigator 键：挂载在 `ShellRoute`（`DesktopWorkspaceShell`）内，
/// 与根 Navigator 分层隔离，使沉浸页推入根层时底层工作区零卸载、零重排。
final GlobalKey<NavigatorState> _desktopWorkspaceNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'desktop-workspace');

/// 四个移动壳层分支各自的 Navigator 键。显式声明而非让 go_router 自动生成，
/// 避免 `GlobalObjectKey(navigatorKey.hashCode)` 在配置重建/分支切换时因
/// 自动生成的键被替换而与旧分支双挂载（Duplicate GlobalKey 断言）。
final GlobalKey<NavigatorState> _portalBranchNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'mobile-branch-portal');
final GlobalKey<NavigatorState> _libraryBranchNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'mobile-branch-library');
final GlobalKey<NavigatorState> _readerBranchNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'mobile-branch-reader');
final GlobalKey<NavigatorState> _filesBranchNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'mobile-branch-files');
final GlobalKey<NavigatorState> _moviesBranchNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'mobile-branch-movies');
final GlobalKey<NavigatorState> _musicBranchNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'mobile-branch-music');
final GlobalKey<NavigatorState> _photosBranchNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'mobile-branch-photos');

/// 供回归测试断言分支 Navigator 键唯一且稳定。
@visibleForTesting
List<GlobalKey<NavigatorState>> get mobileBranchNavigatorKeys => [
  _portalBranchNavigatorKey,
  _libraryBranchNavigatorKey,
  _readerBranchNavigatorKey,
  _filesBranchNavigatorKey,
  _moviesBranchNavigatorKey,
  _musicBranchNavigatorKey,
  _photosBranchNavigatorKey,
];

final appRouterProvider = Provider<GoRouter>((ref) {
  final authRefreshListenable = installBootGate(ref);
  ref.listen(authSessionProvider, (previous, next) {
    authRefreshListenable.value++;
  });
  ref.listen(initialSetupProvider, (previous, next) {
    authRefreshListenable.value++;
  });
  ref.listen(serverConfigProvider, (previous, next) {
    authRefreshListenable.value++;
  });
  // 手机形态变化（分屏、折叠屏开合）影响管理台可达性：触发守卫对当前
  // 路由重估，避免已在 /admin 时形态切换后停留在不可达页面。
  ref.listen(phoneFormFactorProvider, (previous, next) {
    authRefreshListenable.value++;
  });
  // Web 引擎的 defaultRouteName 恒为 '/'，且 Dart 侧 Uri.base 在 isolate
  // 启动时已拿不到地址 hash；go_router 以它们作初始位置会丢失浏览器深链
  // （整页加载/F5/书签/分享链接全部弹回门户）。index.html 在引擎归一化
  // history 之前把原始地址存入 __omninestInitialHref，经条件导入在 Web 端
  // 读取恢复初始路由；原生端无地址栏，固定从门户进入。
  final webInitialLocation = kIsWeb ? readWebInitialLocation() : null;
  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: webInitialLocation ?? '/',
    refreshListenable: authRefreshListenable,
    redirect: (context, state) => _redirect(ref, state),
    routes: [
      GoRoute(path: '/', redirect: (context, state) => '/portal'),
      _animatedRoute(
        '/boot',
        (state) => const DesktopBootSwitch(),
        mobileKind: _MobileRouteTransitionKind.soft,
      ),
      _animatedRoute(
        '/setup',
        (state) => const DesktopSetupSwitch(),
        mobileKind: _MobileRouteTransitionKind.soft,
      ),
      _animatedRoute(
        '/login',
        (state) => const DesktopFormSwitch(
          desktop: DesktopLoginPage(),
          mobile: LoginPage(),
        ),
        mobileKind: _MobileRouteTransitionKind.soft,
      ),
      _animatedRoute(
        '/server-setup',
        (state) => const DesktopFormSwitch(
          desktop: DesktopServerSetupPage(),
          mobile: ServerSetupPage(),
        ),
        mobileKind: _MobileRouteTransitionKind.soft,
      ),
      GoRoute(
        path: '/profile/notifications',
        // 通知偏好并入新个人中心的移动形态二级视图；桌面壳层经
        // ProfileDesktopShell 导航进入原页面，保留桌面可达性。
        redirect: (context, state) => '/profile?section=notifications',
      ),
      // 旧入口保留重定向：/notifications-tasks 是合并中心时期、/activity 是改名前。
      GoRoute(
        path: '/notifications-tasks',
        redirect: (context, state) => '/notifications',
      ),
      GoRoute(
        path: '/activity',
        redirect: (context, state) => '/notifications',
      ),
      GoRoute(
        path: '/settings',
        redirect: (context, state) => '/profile?section=appearance',
      ),
      _animatedRoute('/shared/photos/:token', (state) {
        final token = state.pathParameters['token']!;
        return DesktopFormSwitch(
          desktop: DesktopSharedPhotoAlbumPage(token: token),
          mobile: MobileHostedRoute(child: PhotoSharedAlbumPage(token: token)),
        );
      }),
      _animatedRoute('/shared/photos/item/:token', (state) {
        final token = state.pathParameters['token']!;
        return DesktopFormSwitch(
          desktop: DesktopSharedPhotoItemPage(token: token),
          mobile: MobileHostedRoute(child: PhotoSharedItemPage(token: token)),
        );
      }),
      GoRoute(
        path: '/s/:token',
        pageBuilder: (context, state) {
          final token = state.pathParameters['token']!;
          return _materialTransition(
            context,
            state,
            AppRouteSurface(
              owner: 'route:file-share',
              policy: AppBackdropPolicy.work,
              routePath: '/s',
              child: DesktopFormSwitch(
                desktop: DesktopFileSharePreviewPage(token: token),
                mobile: MobileHostedRoute(
                  child: FileSharePreviewPage(token: token),
                ),
              ),
            ),
          );
        },
      ),
      // 桌面工作区壳层（双层 Navigator 的内层工作区栈）：
      // 桌面端渲染完整工作区 chrome（顶栏 + 侧栏 + _RouteEnter + 详情坞 + 播放条）；
      // 移动端直接透传 child，保持 MobileAppShell 与既有移动导航栈零改动。
      // 沉浸式全窗路由声明 `parentNavigatorKey: rootNavigatorKey` 推入根 Navigator
      // 覆盖在本层之上，进出沉浸页时本层零卸载、零尺寸跳变、零重排。
      ShellRoute(
        navigatorKey: _desktopWorkspaceNavigatorKey,
        pageBuilder: (context, state, child) {
          final content =
              _isDesktopRouteContext(context)
                  ? DesktopWorkspaceShell(
                    path: state.uri.toString(),
                    keepAliveModules: _desktopKeepAliveModules,
                    child: child,
                  )
                  : child;
          return NoTransitionPage<void>(key: state.pageKey, child: content);
        },
        routes: [
          // 通知中心：移动壳层启用时经 MobileHostedRoute 补挂
          // scope，页面分叉移动形态且页内弹窗走底部面板。极性随外观设置。
          _animatedRoute(
            '/tasks',
            (state) => DesktopFormSwitch(
              desktop: const DesktopTasksPage(),
              mobile: MobileHostedRoute(
                child: MobileTasksPage(
                  initialScope: state.uri.queryParameters['scope'],
                  initialFilter: state.uri.queryParameters['filter'],
                ),
              ),
            ),
          ),
          _animatedRoute(
            '/notifications',
            (state) => const DesktopFormSwitch(
              desktop: DesktopNotificationsPage(),
              mobile: MobileHostedRoute(child: NotificationPage()),
            ),
          ),
          _animatedRoute(
            '/tools',
            (_) => const DesktopFormSwitch(
              desktop: DesktopToolsPage(),
              mobile: MobileHostedRoute(child: WorkspaceToolsPage()),
            ),
          ),
          _animatedRoute(
            '/profile',
            (state) => DesktopFormSwitch(
              desktop: DesktopSettingsPage(
                initialSection: state.uri.queryParameters['section'],
                initialFocus: state.uri.queryParameters['focus'],
              ),
              mobile: MobileHostedRoute(
                child: ProfilePage(
                  initialSection: state.uri.queryParameters['section'],
                ),
              ),
            ),
          ),
          StatefulShellRoute(
            pageBuilder: (context, state, navigationShell) {
              final shell = MobileAppShell(navigationShell: navigationShell);
              if (_isDesktopRouteContext(context)) {
                return _desktopWorkspaceTransitionPage(
                  context,
                  state.pageKey,
                  shell,
                );
              }
              return buildAppRoutePage(key: state.pageKey, child: shell);
            },
            navigatorContainerBuilder: _buildSemanticsSafeBranchContainer,
            branches: [
              StatefulShellBranch(
                navigatorKey: _portalBranchNavigatorKey,
                routes: [
                  _animatedRoute(
                    '/portal',
                    (state) => const DesktopFormSwitch(
                      desktop: DesktopHomePage(),
                      mobile: PortalPage(),
                    ),
                  ),
                ],
              ),
              StatefulShellBranch(
                navigatorKey: _libraryBranchNavigatorKey,
                routes: [
                  _animatedRoute(
                    '/library',
                    (state) => const DesktopFormSwitch(
                      desktop: DesktopHomePage(),
                      mobile: LibrarySpacePage(),
                    ),
                    routes: [_libraryPhotoViewerRoute()],
                  ),
                ],
              ),
              StatefulShellBranch(
                navigatorKey: _readerBranchNavigatorKey,
                routes: [
                  _readerRoute(
                    '/reader',
                    (state) => const DesktopFormSwitch(
                      desktop: DesktopReaderPage(),
                      mobile: ReaderCenterPage(),
                    ),
                  ),
                  _readerRoute(
                    '/reader/bookshelf',
                    (state) => const DesktopFormSwitch(
                      desktop: DesktopReaderPage(initialBookshelf: true),
                      mobile: ReaderBookshelfPage(),
                    ),
                  ),
                ],
              ),
              StatefulShellBranch(
                navigatorKey: _filesBranchNavigatorKey,
                routes: [
                  _animatedRoute(
                    '/files',
                    (state) => DesktopFormSwitch(
                      // 工具总入口按分区直达；非枚举名一律回默认分区。
                      desktop: DesktopFilesPage(
                        initialSection: fileManagerSectionFromRouteName(
                          state.uri.queryParameters['section'],
                        ),
                        initialFolderId: state.uri.queryParameters['folderId'],
                        initialFolderName:
                            state.uri.queryParameters['folderName'],
                        initialOAuthStatus: state.uri.queryParameters['oauth'],
                      ),
                      mobile: FileBrowserPage(
                        initialSection: fileManagerSectionFromRouteName(
                          state.uri.queryParameters['section'],
                        ),
                        initialOAuthStatus: state.uri.queryParameters['oauth'],
                      ),
                    ),
                  ),
                ],
              ),
              StatefulShellBranch(
                navigatorKey: _moviesBranchNavigatorKey,
                routes: [
                  _animatedRoute(
                    '/tablet/movies',
                    (state) => DesktopFormSwitch(
                      desktop: DesktopMoviesPage(
                        initialTab: desktopMoviesTabFromSection(
                          state.uri.queryParameters['section'],
                        ),
                      ),
                      mobile: MovieCenterPage(
                        initialSection: movieSectionFromRouteName(
                          state.uri.queryParameters['section'],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              StatefulShellBranch(
                navigatorKey: _musicBranchNavigatorKey,
                routes: [
                  _animatedRoute(
                    '/tablet/music',
                    (state) => const DesktopFormSwitch(
                      desktop: DesktopMusicPage(),
                      mobile: MusicCenterPage(),
                    ),
                  ),
                ],
              ),
              StatefulShellBranch(
                navigatorKey: _photosBranchNavigatorKey,
                routes: [
                  _animatedRoute(
                    '/tablet/photos',
                    (state) => DesktopFormSwitch(
                      desktop: DesktopPhotosPage(
                        initialTab: desktopPhotosTabFromSection(
                          state.uri.queryParameters['section'],
                        ),
                      ),
                      mobile: photosPageFromRoute(state),
                    ),
                  ),
                ],
              ),
            ],
          ),
          // 搜索结果直接打开文件预览：命中项只有文件 ID，先回源节点再渲染。
          _desktopDetailRoute(
            '/files/preview/:fileId',
            (state) => DesktopFormSwitch(
              desktop: DesktopFilePreviewPage(
                fileId: state.pathParameters['fileId']!,
              ),
              mobile: MobileHostedRoute(
                child: FilePreviewRoutePage(
                  fileId: state.pathParameters['fileId']!,
                ),
              ),
            ),
            mobileKind: _MobileRouteTransitionKind.push,
          ),
          // 全局搜索：跨内容类型的统一查找覆盖层，不属于一级导航。
          // 覆盖层自带近乎实底的深色底，因此包 hosted 作用域并列入壳层自有路径，
          // 不接路由级环境档；`scope` 查询参数决定预选的内容档。
          _animatedRoute('/search', (state) {
            final scope = _searchScopeFromQuery(
              state.uri.queryParameters['scope'],
            );
            final initialQuery = state.uri.queryParameters['q'];
            return DesktopFormSwitch(
              desktop: DesktopSearchRoutePage(initialScope: scope),
              mobile: MobileHostedRoute(
                child: MobileSearchPage(
                  initialScope: scope,
                  initialQuery: initialQuery,
                ),
              ),
            );
          }, mobileKind: _MobileRouteTransitionKind.soft),
          // 音乐/照片/影视不再占据一级导航，作为全屏模块页从 Library 或
          // 深链进入；移动壳层启用时经 MobileHostedRoute 补挂 scope，模块
          // 页分叉移动形态（样例 module-overlay）且页内弹窗走底部面板。
          // 桌面端由 DesktopWorkspaceKeepAliveHost 懒挂载保活，切离再切回零冷重建。
          _animatedRoute(
            '/music',
            (state) => const DesktopFormSwitch(
              desktop: DesktopWorkspaceKeepAliveAnchor(
                routePath: '/music',
                fallback: DesktopMusicPage(),
              ),
              mobile: MobileHostedRoute(child: MusicCenterPage()),
            ),
          ),
          _animatedRoute(
            '/photos',
            (state) => DesktopFormSwitch(
              desktop: DesktopWorkspaceKeepAliveAnchor(
                routePath: '/photos',
                fallback: DesktopPhotosPage(
                  initialTab: desktopPhotosTabFromSection(
                    state.uri.queryParameters['section'],
                  ),
                ),
              ),
              mobile: MobileHostedRoute(child: photosPageFromRoute(state)),
            ),
          ),
          _animatedRoute(
            '/video',
            (state) => DesktopFormSwitch(
              desktop: DesktopMoviesPage(
                initialTab: desktopMoviesTabFromSection(
                  state.uri.queryParameters['section'],
                ),
              ),
              mobile: MobileHostedRoute(
                child: MovieCenterPage(
                  initialSection: movieSectionFromRouteName(
                    state.uri.queryParameters['section'],
                  ),
                ),
              ),
            ),
          ),
          _desktopDetailRoute(
            '/video/:videoId',
            (state) => DesktopFormSwitch(
              desktop: DesktopMovieDetailPage(
                videoItemId: state.pathParameters['videoId'] ?? '',
              ),
              mobile: MobileHostedRoute(
                child: MovieDetailPage(
                  videoItemId: state.pathParameters['videoId'] ?? '',
                ),
              ),
            ),
          ),
          _desktopDetailRoute('/video/series/:seriesId', (state) {
            final seriesId = state.pathParameters['seriesId'] ?? '';
            final query = state.uri.queryParameters;
            return DesktopFormSwitch(
              desktop: DesktopSeriesDetailPage(
                seriesId: seriesId,
                initialTab: query['tab'],
                initialSeasonNumber: int.tryParse(query['season'] ?? ''),
                initialEpisodeId: query['episode'],
              ),
              mobile: MobileHostedRoute(
                child: SeriesDetailPage(
                  seriesId: seriesId,
                  initialTab: query['tab'],
                  initialSeasonNumber: int.tryParse(query['season'] ?? ''),
                  initialEpisodeId: query['episode'],
                ),
              ),
            );
          }),
          _desktopDetailRoute(
            '/music/history',
            (_) => const DesktopFormSwitch(
              desktop: DesktopMusicPage(initialTab: DesktopMusicTab.history),
              mobile: MobileHostedRoute(child: MusicHistoryPage()),
            ),
            mobileKind: _MobileRouteTransitionKind.push,
          ),
          _desktopDetailRoute(
            '/music/scan',
            (_) => const DesktopFormSwitch(
              desktop: DesktopMusicScanPage(),
              mobile: MobileHostedRoute(child: MusicScanPage()),
            ),
            mobileKind: _MobileRouteTransitionKind.push,
          ),
          _desktopDetailRoute(
            '/photos/albums/:albumId',
            (state) => DesktopFormSwitch(
              desktop: DesktopPhotosPage(
                initialTab: DesktopPhotosTab.albums,
                initialAlbumId: state.pathParameters['albumId']!,
              ),
              mobile: MobileHostedRoute(
                child: PhotoAlbumDetailPage(
                  albumId: state.pathParameters['albumId']!,
                ),
              ),
            ),
            mobileKind: _MobileRouteTransitionKind.push,
          ),
          _desktopDetailRoute('/photos/albums/:albumId/add', (state) {
            final albumId = state.pathParameters['albumId']!;
            return DesktopFormSwitch(
              desktop: DesktopPhotoAlbumPickerPage(albumId: albumId),
              mobile: MobileHostedRoute(
                child: PhotoAlbumPhotoPickerPage(albumId: albumId),
              ),
            );
          }, mobileKind: _MobileRouteTransitionKind.push),
          _desktopDetailRoute(
            '/photos/groups',
            (_) => const DesktopFormSwitch(
              desktop: DesktopPhotosPage(initialTab: DesktopPhotosTab.albums),
              mobile: MobileHostedRoute(child: PhotoGroupsPage()),
            ),
            mobileKind: _MobileRouteTransitionKind.push,
          ),
          _desktopDetailRoute('/photos/period/:year/:month', (state) {
            final year = int.tryParse(state.pathParameters['year'] ?? '') ?? 0;
            final month =
                int.tryParse(state.pathParameters['month'] ?? '') ?? 0;
            return DesktopFormSwitch(
              desktop: DesktopPhotoPeriodPage(year: year, month: month),
              mobile: MobileHostedRoute(
                child: PhotoPeriodPage(year: year, month: month),
              ),
            );
          }, mobileKind: _MobileRouteTransitionKind.push),
          // 书本详情、统计与管理：桌面端走 Quiet Space 原生页，
          // 移动端挂 MobileHostedRoute 作为顶层二级页，避免叠入壳层顶/底栏。
          _desktopDetailRoute(
            '/reader/stats',
            (_) => const DesktopFormSwitch(
              desktop: DesktopReaderStatsPage(),
              mobile: MobileHostedRoute(child: ReaderStatsPage()),
            ),
            mobileKind: _MobileRouteTransitionKind.push,
          ),
          _desktopDetailRoute(
            '/reader/series/:seriesKey',
            (state) {
              final seriesKey = state.pathParameters['seriesKey'] ?? '';
              return DesktopFormSwitch(
                desktop: DesktopReaderSeriesPage(seriesKey: seriesKey),
                mobile: MobileHostedRoute(
                  child: ReaderSeriesDetailPage(seriesKey: seriesKey),
                ),
              );
            },
            mobileKind: _MobileRouteTransitionKind.push,
          ),
          _desktopDetailRoute(
            '/reader/admin',
            (_) => const DesktopFormSwitch(
              desktop: DesktopReaderAdminPage(),
              mobile: MobileHostedRoute(child: ReaderAdminPage()),
            ),
            mobileKind: _MobileRouteTransitionKind.push,
          ),
          _desktopDetailRoute(
            '/reader/items/:itemId',
            buildReaderItemRoute,
            mobileKind: _MobileRouteTransitionKind.push,
          ),
          _desktopDetailRoute('/reader/items/:itemId/import-status', (state) {
            final args = state.extra as ComicImportConfirmArgs?;
            final itemId = state.pathParameters['itemId']!;
            final manifest =
                args?.manifest ??
                ComicManifest(
                  itemId: itemId,
                  sources: const [],
                  catalog: const [],
                  pages: const [],
                  importStatus: 'PARSING',
                );
            final fileName = args?.fileName ?? '';
            return DesktopFormSwitch(
              desktop: DesktopComicImportPage(
                itemId: itemId,
                manifest: manifest,
                fileName: fileName,
              ),
              mobile: MobileHostedRoute(
                child: ComicImportConfirmPage(
                  itemId: itemId,
                  manifest: manifest,
                  fileName: fileName,
                ),
              ),
            );
          }),
          // Admin 作为 Portal 之上的独立路由节点（push 进入、pop 返回）。
          // 两条路由共用固定 pageKey 保证跨分区跳转原地更新；桌面端统一走
          // `_desktopRoutePage()`，移动端经 MobileHostedRoute 触发 AdminMobileLitePage。
          GoRoute(
            path: '/admin',
            pageBuilder:
                (context, state) => _desktopRoutePage(
                  context,
                  state,
                  routeSurface(
                    '/admin',
                    const MobileHostedRoute(child: AdminDashboardPage()),
                  ),
                  pageKey: _adminPageKey,
                ),
          ),
          GoRoute(
            path: '/admin/:section',
            pageBuilder:
                (context, state) => _desktopRoutePage(
                  context,
                  state,
                  routeSurface(
                    '/admin/:section',
                    MobileHostedRoute(
                      child: AdminDashboardPage(
                        initialSectionSegment: state.pathParameters['section'],
                      ),
                    ),
                  ),
                  pageKey: _adminPageKey,
                ),
          ),
        ],
      ),
      // 沉浸式全窗路由：统一挂载在 `rootNavigatorKey`，直接覆盖完整工作区，
      // 置于工作区 `ShellRoute` 之后以确保 `/photos/groups` 等静态路径优先匹配。
      _desktopViewerRoute(
        '/video/:videoId/play',
        (state) => MoviePlayerPage(
          videoItemId: state.pathParameters['videoId'] ?? '',
          fromStart: state.uri.queryParameters['fromStart'] == '1',
        ),
        duration: DesktopMotion.videoEnter,
        reverseDuration: DesktopMotion.readerExit,
        pureFade: true,
        videoMode: true,
        parentNavigatorKey: rootNavigatorKey,
      ),
      _desktopNowPlayingRoute(
        '/music/now-playing',
        (state) => DesktopFormSwitch(
          desktop: const DesktopNowPlayingPage(),
          mobile: MobileHostedRoute(
            child: Builder(
              builder:
                  (context) => MusicImmersiveOverlay(
                    onClose: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go('/music');
                      }
                    },
                  ),
            ),
          ),
        ),
        parentNavigatorKey: rootNavigatorKey,
      ),
      GoRoute(
        path: '/photos/slideshow',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          final photos = (extra['photos'] as List<PhotoItem>?) ?? [];
          final initialIndex = extra['initialIndex'] as int? ?? 0;
          final initialPhotoId = extra['initialPhotoId'] as String?;
          final source =
              extra['source'] as PhotoBrowseSource? ??
              PhotoBrowseSource.library;
          final sourceKey = extra['sourceKey'] as String?;
          return _immersiveTransitionPage(
            context,
            state,
            routeSurface(
              '/photos/slideshow',
              DesktopFormSwitch(
                desktop: PhotoSlideshowPage(
                  photos: photos,
                  source: source,
                  sourceKey: sourceKey,
                  initialIndex: initialIndex,
                  initialPhotoId: initialPhotoId,
                ),
                mobile: MobileHostedRoute(
                  child: PhotoSlideshowPage(
                    photos: photos,
                    source: source,
                    sourceKey: sourceKey,
                    initialIndex: initialIndex,
                    initialPhotoId: initialPhotoId,
                  ),
                ),
              ),
            ),
            duration: DesktopMotion.photoViewerEnter,
          );
        },
      ),
      _desktopViewerRoute(
        '/photos/:photoId',
        _buildPhotoViewerContent,
        duration: DesktopMotion.photoViewerEnter,
        parentNavigatorKey: rootNavigatorKey,
        photoTransitionIdBuilder: (state) => state.pathParameters['photoId']!,
      ),
      _desktopViewerRoute(
        '/photos/:photoId/edit',
        (state) {
          final photoId = state.pathParameters['photoId']!;
          return DesktopFormSwitch(
            desktop: DesktopPhotoEditorPage(photoId: photoId),
            mobile: MobileHostedRoute(child: PhotoEditorPage(photoId: photoId)),
          );
        },
        duration: DesktopMotion.immersiveViewerEnter,
        parentNavigatorKey: rootNavigatorKey,
      ),
      _desktopViewerRoute(
        '/reader/items/:itemId/chapters/:chapterId',
        (state) => MobileHostedRoute(
          child: ReaderViewPage(
            itemId: state.pathParameters['itemId']!,
            chapterId: state.pathParameters['chapterId']!,
            entry: state.uri.queryParameters['entry'],
            initialCharOffset: int.tryParse(
              state.uri.queryParameters['offset'] ?? '',
            ),
          ),
        ),
        duration: DesktopMotion.readerEnter,
        reverseDuration: DesktopMotion.readerExit,
        readerMode: true,
        parentNavigatorKey: rootNavigatorKey,
      ),
      _desktopViewerRoute(
        '/reader/comics/:itemId/read',
        (state) => MobileHostedRoute(
          child: ComicReaderPage(
            itemId: state.pathParameters['itemId']!,
            initialCatalogNodeId: state.uri.queryParameters['catalogNodeId'],
            initialPageId: state.uri.queryParameters['pageId'],
            fromStart: state.uri.queryParameters['fromStart'] == '1',
          ),
        ),
        duration: DesktopMotion.readerEnter,
        reverseDuration: DesktopMotion.readerExit,
        readerMode: true,
        parentNavigatorKey: rootNavigatorKey,
      ),
      _desktopViewerRoute(
        '/reader/pdfs/:itemId/read',
        (state) => MobileHostedRoute(
          child: PdfReaderPage(
            itemId: state.pathParameters['itemId']!,
            fromStart: state.uri.queryParameters['fromStart'] == '1',
          ),
        ),
        duration: DesktopMotion.readerEnter,
        reverseDuration: DesktopMotion.readerExit,
        readerMode: true,
        parentNavigatorKey: rootNavigatorKey,
      ),
    ],
  );
  // 宿主路由路径驱动背景场景可见性过滤：改为 scheduleMicrotask + lastPath 去重，
  // 避免路由切换同帧内同步写入 Provider 触发冗余重建。
  String? lastPath;
  var syncScheduled = false;
  var disposed = false;

  void flushBackdropScenePath() {
    syncScheduled = false;
    if (disposed) {
      return;
    }
    final nextPath = router.routeInformationProvider.value.uri.path;
    if (nextPath == lastPath) {
      return;
    }
    lastPath = nextPath;
    ref
        .read(appBackdropSceneControllerProvider.notifier)
        .setActivePath(nextPath);
  }

  void updateBackdropScenePath() {
    if (syncScheduled || disposed) {
      return;
    }
    syncScheduled = true;
    scheduleMicrotask(flushBackdropScenePath);
  }

  updateBackdropScenePath();
  router.routeInformationProvider.addListener(updateBackdropScenePath);
  // 单一释放钩子确保先摘除路由监听再销毁 GoRouter，避免调试态 ChangeNotifier 断言失败。
  ref.onDispose(() {
    disposed = true;
    router.routeInformationProvider.removeListener(updateBackdropScenePath);
    router.dispose();
    authRefreshListenable.dispose();
  });
  return router;
});

/// 桌面端工作区独立模块（`/music`、`/photos`）懒挂载保活构造表。
///
/// 两页在移动端需要 `context.push(...)`，不能迁入 `StatefulShellRoute`；
/// 在桌面端通过 `DesktopWorkspaceKeepAliveHost` 按需懒挂载并保活，消除切离再切回的冷重建。
final Map<String, DesktopKeepAliveBuilder> _desktopKeepAliveModules =
    <String, DesktopKeepAliveBuilder>{
      '/music':
          (context, uri, sectionToken) =>
              routeSurface('/music', const DesktopMusicPage()),
      '/photos':
          (context, uri, sectionToken) => routeSurface(
            '/photos',
            DesktopPhotosPage(
              initialTab: desktopPhotosTabFromSection(
                uri.queryParameters['section'],
              ),
              sectionNavigationToken: sectionToken,
            ),
          ),
    };

/// 为 StatefulShellRoute 非活跃分支包裹 `ExcludeSemantics(excluding: index != currentIndex)`
/// 并在根节点声明 `Semantics(explicitChildNodes: true)`，彻底消除 Windows `Offstage`
/// 切换分支引发的 `ui::AXTree` 语义断链。
Widget _buildSemanticsSafeBranchContainer(
  BuildContext context,
  StatefulNavigationShell navigationShell,
  List<Widget> children,
) {
  final currentIndex = navigationShell.currentIndex;
  if (_isDesktopRouteContext(context)) {
    return _DesktopBranchTransitionContainer(
      currentIndex: currentIndex,
      children: children,
    );
  }
  return _MobileBranchTransitionContainer(
    currentIndex: currentIndex,
    children: children,
  );
}

bool _isDesktopRouteContext(BuildContext context) {
  return !shouldUseResponsiveMobileShell(
    mobilePlatform: isMobilePlatform,
    width: MediaQuery.sizeOf(context).width,
  );
}

GoRoute _desktopDetailRoute(
  String path,
  Widget Function(GoRouterState state) builder, {
  _MobileRouteTransitionKind mobileKind = _MobileRouteTransitionKind.rise,
}) {
  return GoRoute(
    path: path,
    pageBuilder:
        (context, state) => _desktopRoutePage(
          context,
          state,
          routeSurface(path, builder(state)),
          mobileKind: mobileKind,
        ),
  );
}

/// 分支内无路由级动效的阅读子路由（由外层壳层过渡统一承载）。
GoRoute _readerRoute(
  String path,
  Widget Function(GoRouterState state) builder,
) {
  return GoRoute(
    path: path,
    pageBuilder: (context, state) {
      final surface = routeSurface(path, builder(state));
      if (path != '/reader' && !_isDesktopRouteContext(context)) {
        return _mobileSecondaryTransitionPage(context, state.pageKey, surface);
      }
      return NoTransitionPage<void>(key: state.pageKey, child: surface);
    },
  );
}

/// 书籍详情的形态分派。桌面端使用当前原型对齐的全屏详情，移动端保留
/// 既有详情页与其 hosted scope，避免深链在桌面误落到旧的移动布局。
@visibleForTesting
Widget buildReaderItemRoute(GoRouterState state) {
  return DesktopFormSwitch(
    desktop: DesktopBookDetailPage(itemId: state.pathParameters['itemId']!),
    mobile: MobileHostedRoute(
      child: ReaderItemDetailPage(itemId: state.pathParameters['itemId']!),
    ),
  );
}

GoRoute _animatedRoute(
  String path,
  Widget Function(GoRouterState state) builder, {
  List<RouteBase> routes = const <RouteBase>[],
  _MobileRouteTransitionKind mobileKind = _MobileRouteTransitionKind.push,
}) {
  return GoRoute(
    path: path,
    pageBuilder:
        (context, state) => _materialTransition(
          context,
          state,
          routeSurface(path, builder(state)),
          desktopNoTransition:
              desktopShellModeForPath(state.uri.path) ==
              DesktopShellMode.chrome,
          mobileKind: mobileKind,
        ),
    routes: routes,
  );
}

/// 解析 `/search?scope=` 的内容档；未知取值回落「全部」而不是报错。
ScopedSearchId? _searchScopeFromQuery(String? raw) {
  for (final scope in ScopedSearchId.values) {
    if (scope.name == raw) {
      return scope;
    }
  }
  return null;
}

/// Admin 仪表盘两条路由共用的页面键，保证跨路由跳转原地更新。
const LocalKey _adminPageKey = ValueKey<String>('admin-dashboard');

/// 使用 Navigator 托管的页面过渡，避免动画监听器持有已失活的路由子树。
Page<void> _materialTransition(
  BuildContext context,
  GoRouterState state,
  Widget child, {
  LocalKey? pageKey,
  bool desktopNoTransition = false,
  _MobileRouteTransitionKind mobileKind = _MobileRouteTransitionKind.push,
}) {
  final key = pageKey ?? state.pageKey;
  if (_isDesktopRouteContext(context)) {
    if (desktopNoTransition) {
      return _desktopWorkspaceTransitionPage(context, key, child);
    }
    return buildAppRoutePage(key: key, child: child);
  }
  return _mobileSecondaryTransitionPage(context, key, child, kind: mobileKind);
}

/// 构建由 Navigator 管理生命周期和平台过渡的应用页面。
@visibleForTesting
MaterialPage<void> buildAppRoutePage({
  required LocalKey key,
  required Widget child,
}) {
  return MaterialPage<void>(key: key, child: child);
}

/// 全局重定向：服务器配置门控优先于安装与登录门控。
String? _redirect(Ref ref, GoRouterState state) {
  final location = state.uri.toString();
  final authState = ref.read(authSessionProvider);
  final waiting = bootGateAllowsWaiting(ref);
  final gate = serverGateRedirectPath(
    isWeb: kIsWeb,
    isConfigLoading: waiting && ref.read(serverConfigProvider).isLoading,
    isConfigured: ref.read(appEnvironmentProvider) != null,
    isAuthenticated: authState.asData?.value.isAuthenticated ?? false,
    location: location,
  );
  if (gate != null) {
    return gate;
  }
  final setupState = ref.read(initialSetupProvider);
  return authRedirectPath(
    isChecking: waiting && authState.isLoading,
    isAuthenticated: authState.asData?.value.isAuthenticated ?? false,
    isSetupChecking: waiting && setupState.isLoading,
    setupRequired: setupState.asData?.value.setupRequired ?? false,
    location: location,
    canAccessAdminConsole: ref.read(canAccessAdminConsoleProvider),
  );
}

/// 音乐沉浸播放页专属上滑淡入（700ms）与下滑淡出（400ms），
/// 带播放条封面到唱盘的共享元素过渡（`motion.css:42-44`）。
GoRoute _desktopNowPlayingRoute(
  String path,
  Widget Function(GoRouterState state) builder, {
  GlobalKey<NavigatorState>? parentNavigatorKey,
}) {
  return GoRoute(
    path: path,
    parentNavigatorKey: parentNavigatorKey,
    pageBuilder: (context, state) {
      final child = routeSurface(path, builder(state));
      if (!_isDesktopRouteContext(context)) {
        return _MobileNowPlayingPage(key: state.pageKey, child: child);
      }
      final hasArtSource = DesktopNowPlayingArtTransition.sourceRect != null;
      return CustomTransitionPage<void>(
        key: state.pageKey,
        transitionDuration:
            hasArtSource
                ? DesktopMotion.npArtTransition
                : DesktopMotion.nowPlayingIn,
        reverseTransitionDuration: DesktopMotion.nowPlayingOut,
        child: DesktopImmersiveOverlay(
          path: state.uri.toString(),
          child: child,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
            return child;
          }
          return DesktopNowPlayingTransitionWrapper(
            animation: animation,
            child: child,
          );
        },
      );
    },
  );
}

Page<void> _immersiveTransitionPage(
  BuildContext context,
  GoRouterState state,
  Widget child, {
  required Duration duration,
  Duration? reverseDuration,
  bool pureFade = false,
  bool readerMode = false,
  bool videoMode = false,
  String? photoTransitionId,
}) {
  final isDesktop = _isDesktopRouteContext(context);
  final wrapped =
      isDesktop
          ? DesktopImmersiveOverlay(path: state.uri.toString(), child: child)
          : child;
  // 对齐原型 polish.css:191-247：手机/平板沉浸阅读器走横向推入（400ms/300ms），不走居中淡缩。
  if (readerMode && !isDesktop) {
    return _mobileSecondaryTransitionPage(
      context,
      state.pageKey,
      wrapped,
      kind: _MobileRouteTransitionKind.push,
    );
  }
  final isDesktopPhotoViewer = isDesktop && photoTransitionId != null;
  final effectiveOpen =
      isDesktopPhotoViewer
          ? DesktopMotion.photoViewerOpen
          : readerMode
          ? DesktopMotion.readerEnter
          : videoMode
          ? (isDesktop
              ? DesktopMotion.videoEnter
              : MotionToken.mobileVideoEnter)
          : duration;
  final effectiveClose =
      isDesktopPhotoViewer
          ? DesktopMotion.photoViewerClose
          : readerMode
          ? DesktopMotion.readerExit
          : videoMode
          ? (isDesktop ? DesktopMotion.readerExit : MotionToken.mobileVideoExit)
          : (reverseDuration ?? duration);
  final photoTransitionRequest =
      !isDesktop && photoTransitionId != null
          ? PhotoTransitionRegistry.requestFor(photoTransitionId)
          : null;
  return CustomTransitionPage<void>(
    key: state.pageKey,
    // 照片查看器按样例 .viewer 全窗浮层叠加在照片墙之上，避免关闭首帧把
    // 下层 DesktopShell 与照片墙从 offstage 重新整树光栅化导致卡顿。
    opaque: !isDesktopPhotoViewer && photoTransitionRequest == null,
    transitionDuration:
        photoTransitionRequest == null
            ? (photoTransitionId != null && !isDesktop
                ? MotionToken.photoViewerEnter
                : effectiveOpen)
            : MotionToken.photoViewerEnter,
    reverseTransitionDuration:
        photoTransitionRequest == null
            ? (photoTransitionId != null && !isDesktop
                ? MotionToken.photoViewerExit
                : effectiveClose)
            : MotionToken.photoViewerExit,
    child: wrapped,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        return child;
      }
      if (isDesktop && photoTransitionId != null) {
        return DesktopPhotoViewerTransition(
          initialPhotoId: photoTransitionId,
          animation: animation,
          child: child,
        );
      }
      if (photoTransitionRequest != null) {
        return PhotoViewerSharedTransition(
          animation: animation,
          request: photoTransitionRequest,
          child: child,
        );
      }
      final curved = CurvedAnimation(
        parent: animation,
        curve: DesktopMotion.ease,
        reverseCurve:
            (readerMode || videoMode)
                ? DesktopMotion.easeOutExit.flipped
                : DesktopMotion.ease.flipped,
      );
      if (videoMode && isDesktop) {
        // 对齐原型 desktop/motion.css:118-119：桌面视频 500ms scale(1.02→1) 入场，300ms 纯淡出。
        final entering = animation.status != AnimationStatus.reverse;
        return FadeTransition(
          opacity: curved,
          alwaysIncludeSemantics: true,
          child:
              entering
                  ? ScaleTransition(
                    scale: Tween<double>(begin: 1.02, end: 1.0).animate(curved),
                    child: child,
                  )
                  : child,
        );
      }
      if (readerMode && isDesktop) {
        // 对齐原型 desktop/motion.css:123-126 `bv-in / bv-out`：
        // 500ms 入 / 300ms 出，opacity + translateY(2.5%) + scale(0.985→1)。
        return FadeTransition(
          opacity: curved,
          alwaysIncludeSemantics: true,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.025),
              end: Offset.zero,
            ).animate(curved),
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.985, end: 1.0).animate(curved),
              child: child,
            ),
          ),
        );
      }
      if (pureFade) {
        return FadeTransition(
          opacity: curved,
          alwaysIncludeSemantics: true,
          child: child,
        );
      }
      return FadeTransition(
        opacity: curved,
        alwaysIncludeSemantics: true,
        child: ScaleTransition(
          scale: Tween<double>(
            begin: photoTransitionId != null && !isDesktop ? 0.92 : 0.985,
            end: 1.0,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// 全局查看器（Video / Reader / Comic / PhotoViewer）的柔和缩放/淡入淡出路由。
GoRoute _desktopViewerRoute(
  String path,
  Widget Function(GoRouterState state) builder, {
  required Duration duration,
  Duration? reverseDuration,
  bool pureFade = false,
  bool readerMode = false,
  bool videoMode = false,
  GlobalKey<NavigatorState>? parentNavigatorKey,
  String Function(GoRouterState state)? photoTransitionIdBuilder,
}) {
  return GoRoute(
    path: path,
    parentNavigatorKey: parentNavigatorKey,
    pageBuilder:
        (context, state) => _immersiveTransitionPage(
          context,
          state,
          routeSurface(path, builder(state)),
          duration: duration,
          reverseDuration: reverseDuration,
          pureFade: pureFade,
          readerMode: readerMode,
          videoMode: videoMode,
          photoTransitionId: photoTransitionIdBuilder?.call(state),
        ),
  );
}

/// 桌面工作区页面统一跨路由交错过渡（严格对齐原型 `motion.css:107-115` View Transitions）：
///
/// 旧页在 `0..300ms` 按 `--motion-ease-out`（`cubic-bezier(.4,0,.6,1)`）淡出并上移
/// `-6px`、微缩 `0.992`；新页延迟 `120ms`（`calc(.3s * .4)`）后在 `120..420ms`
/// 按 `--motion-ease`（`cubic-bezier(.22,.8,.24,1)`）淡入并由 `+14px / 0.992` 落位。
/// `opaque: false` 避免压出黑底闪屏，退场期间屏蔽指针与语义保持 Windows `ui::AXTree` 稳定。
Page<void> _desktopWorkspaceTransitionPage(
  BuildContext context,
  LocalKey key,
  Widget child,
) {
  const double outEnd = 300 / 420;
  const double inStart = 120 / 420;
  return CustomTransitionPage<void>(
    key: key,
    opaque: false,
    transitionDuration: DesktopMotion.routeTransitionTotal,
    reverseTransitionDuration: DesktopMotion.routeTransitionTotal,
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        return child;
      }
      final primaryEnter = CurvedAnimation(
        parent: animation,
        curve: const Interval(inStart, 1.0, curve: DesktopMotion.ease),
        reverseCurve: Interval(
          inStart,
          1.0,
          curve: DesktopMotion.easeOutExit.flipped,
        ),
      );
      final secondaryExit = CurvedAnimation(
        parent: secondaryAnimation,
        curve: const Interval(0.0, outEnd, curve: DesktopMotion.easeOutExit),
        reverseCurve: Interval(0.0, outEnd, curve: DesktopMotion.ease.flipped),
      );

      return AnimatedBuilder(
        animation: Listenable.merge(<Listenable>[
          animation,
          secondaryAnimation,
        ]),
        builder: (context, inner) {
          final isPrimaryExiting = animation.status == AnimationStatus.reverse;
          final isSecondaryActive = secondaryAnimation.value > 0.001;
          final isSecondaryExiting =
              isSecondaryActive &&
              secondaryAnimation.status != AnimationStatus.reverse;
          final isExiting = isPrimaryExiting || isSecondaryExiting;

          final pVal = primaryEnter.value.clamp(0.0, 1.0);
          final sVal = secondaryExit.value.clamp(0.0, 1.0);
          final opacity = (pVal * (1.0 - sVal)).clamp(0.0, 1.0);

          // 区分主进/主退与次退/次返：进场自 +14px 落位，退场向 -6px 退让。
          final primaryDy =
              isPrimaryExiting ? -6.0 * (1.0 - pVal) : 14.0 * (1.0 - pVal);
          final secondaryDy =
              secondaryAnimation.status == AnimationStatus.reverse
                  ? 14.0 * sVal
                  : -6.0 * sVal;
          final dy = primaryDy + secondaryDy;

          final primaryScale = 0.992 + 0.008 * pVal;
          final secondaryScale = 1.0 - 0.008 * sVal;
          final scale = primaryScale * secondaryScale;

          return IgnorePointer(
            ignoring: isExiting,
            child: ExcludeSemantics(
              excluding: isExiting,
              child: Opacity(
                opacity: opacity,
                alwaysIncludeSemantics: true,
                child: Transform.translate(
                  offset: Offset(0, dy),
                  child: Transform.scale(
                    scale: scale,
                    alignment: Alignment.topCenter,
                    child: inner,
                  ),
                ),
              ),
            ),
          );
        },
        child: RepaintBoundary(child: child),
      );
    },
  );
}

/// 桌面端工作区顶层分支切换过渡容器（样例 `quiet.css:39-40` `.route`）。
///
/// 切换侧边栏主模块时，旧分支在 260ms 内平滑淡出（同时屏蔽指针与语义避免
/// Windows AXTree 断链），新分支同步淡入并轻柔上浮 10px，其余分支保持
/// Offstage + TickerMode(false) + ExcludeSemantics 零开销休眠。
class _DesktopBranchTransitionContainer extends StatefulWidget {
  const _DesktopBranchTransitionContainer({
    required this.currentIndex,
    required this.children,
  });

  final int currentIndex;
  final List<Widget> children;

  @override
  State<_DesktopBranchTransitionContainer> createState() =>
      _DesktopBranchTransitionContainerState();
}

class _DesktopBranchTransitionContainerState
    extends State<_DesktopBranchTransitionContainer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: DesktopMotion.routeTransitionTotal,
    value: 1,
  )..addStatusListener(_onStatusChanged);
  int? _exitingIndex;
  late final List<int> _branchEpochs = List<int>.filled(
    widget.children.length,
    0,
    growable: true,
  );

  void _onStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed && _exitingIndex != null) {
      setState(() => _exitingIndex = null);
    }
  }

  void _ensureEpochsLength() {
    while (_branchEpochs.length < widget.children.length) {
      _branchEpochs.add(0);
    }
  }

  @override
  void didUpdateWidget(covariant _DesktopBranchTransitionContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _ensureEpochsLength();
    if (oldWidget.currentIndex == widget.currentIndex) {
      return;
    }
    // 不再在分支切换时递增 `_branchEpochs`：已常驻挂载的页面无需重置为
    // opacity 0 重播长达 ~1s 的区块级联入场，由当前容器的交叉淡入淡出直接承接。
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _exitingIndex = null;
      _controller.value = 1;
      return;
    }
    _exitingIndex = oldWidget.currentIndex;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller
      ..removeStatusListener(_onStatusChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _ensureEpochsLength();
    final current = widget.currentIndex;
    final exiting = _exitingIndex;
    return Semantics(
      explicitChildNodes: true,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          const double outEnd = 300 / 420;
          const double inStart = 120 / 420;
          final raw = _controller.value.clamp(0.0, 1.0);
          final enterRaw = ((raw - inStart) / (1.0 - inStart)).clamp(0.0, 1.0);
          final exitRaw = (raw / outEnd).clamp(0.0, 1.0);
          final enterT = DesktopMotion.ease.transform(enterRaw).clamp(0.0, 1.0);
          final exitProgress = DesktopMotion.easeOutExit
              .transform(exitRaw)
              .clamp(0.0, 1.0);
          final exitT = 1.0 - exitProgress;
          return Stack(
            fit: StackFit.expand,
            children: [
              for (var index = 0; index < widget.children.length; index++)
                _DesktopBranchSlot(
                  key: ValueKey<int>(index),
                  isCurrent: index == current,
                  isExiting: index == exiting && index != current,
                  opacity:
                      index == current
                          ? enterT
                          : (index == exiting ? exitT : 0.0),
                  dy:
                      index == current
                          ? (1.0 - enterT) * 14.0
                          : (index == exiting ? -exitProgress * 6.0 : 0.0),
                  scale:
                      index == current
                          ? 0.992 + 0.008 * enterT
                          : (index == exiting
                              ? 1.0 - 0.008 * exitProgress
                              : 1.0),
                  epoch: _branchEpochs[index],
                  child: widget.children[index],
                ),
            ],
          );
        },
      ),
    );
  }
}

/// 顶层分支槽位：统一使用恒定树深（`IgnorePointer -> ExcludeSemantics ->
/// Offstage -> TickerMode -> Opacity -> Transform -> RepaintBoundary`），
/// 切页退场或休眠时绝不重排父节点或重挂载 StatefulShellBranch Navigator，
/// 从根源消除 Windows `ui::AXTree` 节点父子断链报错。
class _DesktopBranchSlot extends StatelessWidget {
  const _DesktopBranchSlot({
    required this.isCurrent,
    required this.isExiting,
    required this.opacity,
    required this.dy,
    required this.scale,
    required this.epoch,
    required this.child,
    super.key,
  });

  final bool isCurrent;
  final bool isExiting;
  final double opacity;
  final double dy;
  final double scale;
  final int epoch;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !isCurrent,
      child: ExcludeSemantics(
        excluding: !isCurrent,
        child: Offstage(
          offstage: !isCurrent && !isExiting,
          child: TickerMode(
            enabled: isCurrent || isExiting,
            child: Opacity(
              opacity: opacity,
              alwaysIncludeSemantics: true,
              child: Transform.translate(
                offset: Offset(0, dy),
                child: Transform.scale(
                  scale: scale,
                  alignment: Alignment.topCenter,
                  child: RepaintBoundary(
                    child: DesktopRouteEpochScope(epoch: epoch, child: child),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 桌面端二级详情页与管理后台页面构造。
///
/// 工作区（`DesktopShellMode.chrome`）内的常规与二级路由统一交由外层单一
/// `_RouteEnter` 承载 GPU 合成层过渡，此处直接返回 `NoTransitionPage` 消除
/// 双重入场动画打架；移动端保持平台默认 `MaterialPage`。
Page<void> _desktopRoutePage(
  BuildContext context,
  GoRouterState state,
  Widget child, {
  LocalKey? pageKey,
  _MobileRouteTransitionKind mobileKind = _MobileRouteTransitionKind.push,
}) {
  final key = pageKey ?? state.pageKey;
  if (!_isDesktopRouteContext(context)) {
    return _mobileSecondaryTransitionPage(
      context,
      key,
      child,
      kind: mobileKind,
    );
  }
  if (desktopShellModeForPath(state.uri.path) == DesktopShellMode.chrome) {
    return _desktopWorkspaceTransitionPage(context, key, child);
  }
  return CustomTransitionPage<void>(
    key: key,
    transitionDuration: DesktopMotion.routeFade,
    reverseTransitionDuration: DesktopMotion.routeExit,
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        return child;
      }
      final curved = CurvedAnimation(
        parent: animation,
        curve: DesktopMotion.ease,
        reverseCurve: DesktopMotion.easeOutExit.flipped,
      );
      return FadeTransition(
        opacity: curved,
        alwaysIncludeSemantics: true,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.015),
            end: Offset.zero,
          ).animate(curved),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.992, end: 1.0).animate(curved),
            alignment: Alignment.topCenter,
            child: child,
          ),
        ),
      );
    },
  );
}

GoRoute _libraryPhotoViewerRoute() {
  return GoRoute(
    path: 'photo/:photoId',
    parentNavigatorKey: rootNavigatorKey,
    pageBuilder: (context, state) {
      final photoId = state.pathParameters['photoId']!;
      return _immersiveTransitionPage(
        context,
        state,
        routeSurface('/photos/:photoId', _buildPhotoViewerContent(state)),
        duration: DesktopMotion.photoViewerEnter,
        photoTransitionId: photoId,
      );
    },
  );
}

/// 路径参数变化时按 photoId 重建查看器，避免复用上一张照片的页面状态。
Widget _buildPhotoViewerContent(GoRouterState state) {
  final photoId = state.pathParameters['photoId']!;
  return DesktopFormSwitch(
    desktop: DesktopPhotoViewerPage(
      key: ValueKey<String>('desktop-photo-viewer-$photoId'),
      photoId: photoId,
    ),
    mobile: PhotoDetailPage(
      key: ValueKey<String>('mobile-photo-detail-$photoId'),
      photoId: photoId,
    ),
  );
}

/// 移动端二级路由转场形态（对齐原型 `polish.css:188-265`）：
/// - [push]：模块全屏页与阅读器（手机右推 `34%` / 退 `28%`，平板轻滑 `5%`）；
/// - [rise]：详情页（自下浮起 `7%` + `0.98 → 1.0` 轻缩放，退场下沉 `9%`）；
/// - [soft]：全局搜索与视频播放器（`0.985 ↔ 1.0` 柔和缩放淡入淡出）。
enum _MobileRouteTransitionKind { push, rise, soft }

/// 移动端二级路由方向性入场转场（对齐原型 `motion-tokens.css` & `polish.css`）：
/// - 入场 `--motion-t`（400ms）/ 轻层 `--motion-t-fast`（300ms），退场统一 300ms；
/// - 退场期间自动屏蔽指针与语义，并通过 `RepaintBoundary` 隔离重绘。
Page<void> _mobileSecondaryTransitionPage(
  BuildContext context,
  LocalKey key,
  Widget child, {
  _MobileRouteTransitionKind kind = _MobileRouteTransitionKind.push,
}) {
  final enterDuration =
      kind == _MobileRouteTransitionKind.push
          ? MotionToken.mobilePushEnter
          : MotionToken.mobilePushExit;
  return CustomTransitionPage<void>(
    key: key,
    transitionDuration: enterDuration,
    reverseTransitionDuration: MotionToken.mobilePushExit,
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        return child;
      }
      final size = MediaQuery.sizeOf(context);
      final isWideOrLandscape =
          ResponsiveBreakpoints.isTabletViewport(size) ||
          (size.height <= ResponsiveBreakpoints.shortLandscapeMaxHeight &&
              size.width > size.height);
      final merged = Listenable.merge([animation, secondaryAnimation]);
      return AnimatedBuilder(
        animation: merged,
        child: RepaintBoundary(child: child),
        builder: (context, inner) {
          final isReversing = animation.status == AnimationStatus.reverse;
          final rawEnter = animation.value.clamp(0.0, 1.0);
          final enterT = (isReversing
                  ? MotionToken.mobileExitCurve
                  : MotionToken.easeOutMobile)
              .transform(rawEnter)
              .clamp(0.0, 1.0);
          final exitT = MotionToken.easeOutMobile
              .transform(secondaryAnimation.value.clamp(0.0, 1.0))
              .clamp(0.0, 1.0);
          final isCovered = secondaryAnimation.value > 0.001;

          final double dx;
          final double dy;
          final double scale;
          switch (kind) {
            case _MobileRouteTransitionKind.push:
              final shiftRatio =
                  isWideOrLandscape ? 0.05 : (isReversing ? 0.28 : 0.34);
              final parallax = isWideOrLandscape ? 0.02 : 0.06;
              dx =
                  size.width * shiftRatio * (1.0 - enterT) -
                  size.width * parallax * exitT;
              dy = 0.0;
              scale = 1.0;
            case _MobileRouteTransitionKind.rise:
              final riseRatio = isReversing ? 0.09 : 0.07;
              dx = 0.0;
              dy = size.height * riseRatio * (1.0 - enterT);
              scale = 0.98 + 0.02 * enterT;
            case _MobileRouteTransitionKind.soft:
              // 原型 polish.css:263-266：搜索等柔入浮层带 -16px 顶部轻落位移。
              dx = 0.0;
              dy = -16.0 * (1.0 - enterT);
              scale = 0.985 + 0.015 * enterT;
          }

          // 被覆盖的下层页面保持不透明（仅随视差位移），避免二次推入/弹出时把底层壁纸透出来。
          final opacity = enterT.clamp(0.0, 1.0);
          Widget transformed = inner!;
          if (scale != 1.0) {
            transformed = Transform.scale(scale: scale, child: transformed);
          }
          if (dx != 0.0 || dy != 0.0) {
            transformed = Transform.translate(
              offset: Offset(dx, dy),
              child: transformed,
            );
          }
          return IgnorePointer(
            ignoring: isCovered,
            child: ExcludeSemantics(
              excluding: isCovered,
              child: Opacity(
                opacity: opacity,
                alwaysIncludeSemantics: true,
                child: transformed,
              ),
            ),
          );
        },
      );
    },
  );
}

/// 移动端四空间分支切换容器（对齐原型 `foundation.css:48-52` 与 `336-351`）：
/// - 切换动画期间同时保持入场页（active）与退场页（was）可见，消除旧页瞬间消失的闪断感；
/// - 手机竖屏：240ms 双向并行滑移交叉淡化（旧页 `0 → -28px*dir`，新页 `+28px*dir → 0`）；
/// - 平板/横屏：400ms 序贯切换（旧页前 45% 原地淡出，新页 35% 延迟后从 `+16px` 浮入）；
/// - 动画完成后旧分支切回 `Offstage`，不残留后台绘制成本。
class _MobileBranchTransitionContainer extends StatefulWidget {
  const _MobileBranchTransitionContainer({
    required this.currentIndex,
    required this.children,
  });

  final int currentIndex;
  final List<Widget> children;

  @override
  State<_MobileBranchTransitionContainer> createState() =>
      _MobileBranchTransitionContainerState();
}

class _MobileBranchTransitionContainerState
    extends State<_MobileBranchTransitionContainer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: MotionToken.spaceSwitch,
    value: 1,
  )..addStatusListener(_handleStatusChanged);

  int? _previousIndex;
  double _direction = 1.0;

  void _handleStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed && _previousIndex != null) {
      setState(() {
        _previousIndex = null;
      });
    }
  }

  bool _isRailMode(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return ResponsiveBreakpoints.isTabletViewport(size) ||
        (size.height <= ResponsiveBreakpoints.shortLandscapeMaxHeight &&
            size.width > size.height);
  }

  @override
  void didUpdateWidget(covariant _MobileBranchTransitionContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex == widget.currentIndex) {
      return;
    }
    _direction = widget.currentIndex >= oldWidget.currentIndex ? 1.0 : -1.0;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _previousIndex = null;
      _controller.value = 1;
      return;
    }
    _previousIndex = oldWidget.currentIndex;
    _controller.duration =
        _isRailMode(context)
            ? MotionToken.mobileSpaceTablet
            : MotionToken.spaceSwitch;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_handleStatusChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.currentIndex;
    final previous = _previousIndex;
    final isRailMode = _isRailMode(context);
    return Semantics(
      explicitChildNodes: true,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final raw = _controller.value.clamp(0.0, 1.0);
          final double enterOpacity;
          final Offset enterOffset;
          final double exitOpacity;
          final Offset exitOffset;

          if (isRailMode) {
            // 平板/横屏严格序贯切换：旧页前 38% 彻底淡出离场，新页自 38% 起从 +16px 浮入，
            // 避免旧/新空间顶栏在同一帧重叠产生残影（对齐原型 foundation.css:336-351）。
            final outRaw = (raw / 0.38).clamp(0.0, 1.0);
            exitOpacity =
                raw >= 0.38
                    ? 0.0
                    : 1.0 -
                        MotionToken.mobileExitCurve
                            .transform(outRaw)
                            .clamp(0.0, 1.0);
            exitOffset = Offset.zero;

            final inRaw = ((raw - 0.38) / 0.62).clamp(0.0, 1.0);
            final inT = MotionToken.easeOutMobile
                .transform(inRaw)
                .clamp(0.0, 1.0);
            enterOpacity = inT;
            enterOffset = Offset(0, 16.0 * (1.0 - inT));
          } else {
            // 手机竖屏双向并行滑移交叉淡化。
            final t = MotionToken.easeOutMobile.transform(raw).clamp(0.0, 1.0);
            enterOpacity = t;
            enterOffset = Offset(28.0 * _direction * (1.0 - t), 0);
            exitOpacity = (1.0 - t).clamp(0.0, 1.0);
            exitOffset = Offset(-28.0 * _direction * t, 0);
          }

          // 严格保持 Stack 子节点固定顺序 0..N-1，严禁重排：分支内含 Navigator 与
          // InheritedWidget，重排会触发 Element 失活重挂并抛出 `_dependents.isEmpty` 断言。
          return Stack(
            fit: StackFit.expand,
            children: [
              for (var index = 0; index < widget.children.length; index++)
                _MobileBranchSlot(
                  key: ValueKey<int>(index),
                  isCurrent: index == current,
                  isVisible:
                      (index == current && (!isRailMode || raw >= 0.38)) ||
                      (previous != null &&
                          index == previous &&
                          exitOpacity > 0.001 &&
                          raw < 1.0),
                  opacity:
                      index == current
                          ? enterOpacity
                          : (index == previous ? exitOpacity : 0.0),
                  offset:
                      index == current
                          ? enterOffset
                          : (index == previous ? exitOffset : Offset.zero),
                  child: widget.children[index],
                ),
            ],
          );
        },
      ),
    );
  }
}

class _MobileBranchSlot extends StatelessWidget {
  const _MobileBranchSlot({
    required this.isCurrent,
    required this.isVisible,
    required this.opacity,
    required this.offset,
    required this.child,
    super.key,
  });

  final bool isCurrent;
  final bool isVisible;
  final double opacity;
  final Offset offset;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !isCurrent,
      child: ExcludeSemantics(
        excluding: !isCurrent,
        child: Offstage(
          offstage: !isVisible,
          child: TickerMode(
            enabled: isCurrent,
            child: Opacity(
              opacity: opacity,
              alwaysIncludeSemantics: true,
              child: Transform.translate(
                offset: offset,
                child: RepaintBoundary(child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 将移动端正在播放路由的 [AnimationController] 暴露给子树，供后续跟手下拉收起复用。
class MobileNowPlayingTransitionScope extends InheritedWidget {
  const MobileNowPlayingTransitionScope({
    required this.controller,
    required super.child,
    super.key,
  });

  final AnimationController? controller;

  static AnimationController? maybeControllerOf(BuildContext context) {
    return context
        .getInheritedWidgetOfExactType<MobileNowPlayingTransitionScope>()
        ?.controller;
  }

  @override
  bool updateShouldNotify(MobileNowPlayingTransitionScope oldWidget) {
    return oldWidget.controller != controller;
  }
}

/// 移动端 `/music/now-playing` 专属非不透明上滑展开页面。
class _MobileNowPlayingPage extends Page<void> {
  const _MobileNowPlayingPage({required this.child, super.key});

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) {
    return _MobileNowPlayingRoute(settings: this, child: child);
  }
}

class _MobileNowPlayingRoute extends PageRoute<void> {
  _MobileNowPlayingRoute({required this.child, super.settings});

  final Widget child;

  @override
  bool get opaque => false;

  @override
  bool get barrierDismissible => false;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => MotionToken.mobilePushEnter;

  @override
  Duration get reverseTransitionDuration => MotionToken.mobilePushExit;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return MobileNowPlayingTransitionScope(
      controller: controller,
      child: child,
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return child;
    }
    final curved = CurvedAnimation(
      parent: animation,
      curve: MotionToken.easeOutMobile,
      reverseCurve: MotionToken.mobileExitCurve,
    );
    // 保持 100% 不透明纯上滑/下滑，避免 0.92 淡入淡出在进出首尾几帧透出下层首页背景图。
    return SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0, 1),
        end: Offset.zero,
      ).animate(curved),
      child: RepaintBoundary(child: child),
    );
  }
}
