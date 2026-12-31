import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_router/go_router.dart';

import 'package:omninest/app/appearance/application/appearance_controller.dart';
import 'package:omninest/app/desktop/desktop_backdrop_layer.dart';
import 'package:omninest/app/desktop/desktop_backdrop_scope.dart';
import 'package:omninest/features/backdrop/backdrop_ui.dart';
import 'package:omninest/app/desktop/desktop_command_palette.dart';
import 'package:omninest/app/desktop/desktop_dock.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_keyboard_scope.dart';
import 'package:omninest/app/desktop/desktop_overlays.dart';
import 'package:omninest/app/desktop/desktop_photo_transition.dart';
import 'package:omninest/app/desktop/desktop_player_bar.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/desktop/desktop_sidebar.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/desktop_workspace_keep_alive.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop/widgets/desktop_error_boundary.dart';
import 'package:omninest/app/desktop/widgets/desktop_focus_outline.dart';
import 'package:omninest/app/desktop/widgets/desktop_presence.dart';
import 'package:omninest/app/desktop/widgets/desktop_skeleton.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/desktop/widgets/desktop_top_fade.dart';
import 'package:omninest/app/desktop/widgets/desktop_track_hue.dart';
import 'package:omninest/app/desktop/widgets/desktop_window_frame.dart';
import 'package:omninest/app/desktop/widgets/desktop_window_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_popovers.dart';
import 'package:omninest/app/desktop/desktop_title_bar.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/mobile_shell/mobile_shell_form.dart';
import 'package:omninest/app/providers.dart';
import 'package:omninest/app/session/session_epoch.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_theme.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/core/window/window_chrome_controller.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/backdrop/application/app_backdrop_tone_sampler.dart';
import 'package:omninest/features/music/music_portal.dart';

/// 壳层对当前路由的三种姿态。
enum DesktopShellMode {
  /// 常规工作区：标题栏 + 侧栏 + 内容 + 详情坞 + 播放条。
  chrome,

  /// 沉浸消费（播放/阅读/查看/编辑）：内容满铺，壳层让位。
  immersive,

  /// 未认证与公开分享页：自带构图，不套工作区。
  standalone,
}

/// 路由 → 壳层姿态。抽成纯函数以便直接断言，不用 pump 整个应用。
DesktopShellMode desktopShellModeForPath(String path) {
  if (path == '/login' ||
      path == '/setup' ||
      path == '/server-setup' ||
      path == '/boot' ||
      path.startsWith('/shared/') ||
      path.startsWith('/s/')) {
    return DesktopShellMode.standalone;
  }
  // 单张照片的查看器是满铺覆盖层（样例 `.viewer`），与相册详情那种
  // 多段路径的页面不同：只匹配 `/photos/<id>` 这一段。
  if (RegExp(r'^(?:/photos|/library/photo)/[^/]+$').hasMatch(path)) {
    return DesktopShellMode.immersive;
  }
  // 影视详情是内容区里的 `.page.film-page`：样例 `Movies.tsx:15` 把
  // `FilmDetail` 直接渲染在 `.main` 里，标题栏与侧栏始终在场。海报英雄区
  // 只是页面内的圆角卡，不再是满铺沉浸画布。
  // 剧集详情仍保留独立沉浸画布（`.video`），两者不共用路由姿态。
  // 样例的 `FilmDetail` 同时承载 Film 与 Series，剧集详情也是 `.main` 里的
  // `.page.film-page`，因此与影视详情一样保留工作区 chrome。
  // 书本详情对齐样例 Reader.tsx:37-44，渲染在工作区 .main 内容区内（保留侧栏与顶栏）。
  if (path == '/music/now-playing' ||
      path == '/photos/slideshow' ||
      path.endsWith('/play') ||
      path.endsWith('/edit') ||
      path.endsWith('/read') ||
      path.contains('/chapters/')) {
    return DesktopShellMode.immersive;
  }
  return DesktopShellMode.chrome;
}

/// 取当前真正压在栈顶的路由位置。
///
/// `StatefulShellRoute.indexedStack` 下，`currentConfiguration.uri` 只代表
/// 当前 branch（如 `/portal`）；`push('/photos/p-1')` 之后真正的新页面是
/// `matches.last` 的 `ImperativeRouteMatch`。只读 uri 会让壳层一直以为还在
/// `/portal`，于是查看器被当成普通内容页，侧栏/顶栏/播放条继续盖在上面。
String desktopActiveRouteLocation(GoRouter router) {
  final configuration = router.routerDelegate.currentConfiguration;
  RouteMatchBase? current =
      configuration.matches.isNotEmpty ? configuration.matches.last : null;
  // 桌面详情页（/video/:id、/video/series/:id、/reader/items/:id）挂在 ShellRoute 内，
  // 必须递归穿透 ShellRouteMatch 才能拿到真正压在栈顶的叶子路由位置。
  while (current is ShellRouteMatch && current.matches.isNotEmpty) {
    current = current.matches.last;
  }
  if (current != null && current.matchedLocation.isNotEmpty) {
    return current.matchedLocation;
  }
  return configuration.uri.toString();
}

String desktopActiveRoutePath(GoRouter router) =>
    Uri.parse(desktopActiveRouteLocation(router)).path;

/// 桌面统一壳的宿主。
///
/// 挂在 Router 之上（`MaterialApp.builder` 内），因此换模块只替换内容区，
/// 标题栏/侧栏/详情坞/播放条全程常驻——音乐跨模块不停、上下文不丢。
/// 移动形态不构造本组件，移动壳层与其测试完全不受影响。
class DesktopShellHost extends ConsumerStatefulWidget {
  const DesktopShellHost({
    required this.router,
    required this.child,
    this.workspaceManagedByRouter = false,
    super.key,
  });

  final GoRouter router;
  final Widget child;

  /// 当 `GoRouter` 已通过桌面工作区 `ShellRoute` 托管 [DesktopWorkspaceShell] 时为 true：
  /// 宿主层只负责外层窗口框、壁纸/环境光、全局快捷键与作用域，不再在
  /// `chrome` ↔ `immersive` 切换时卸载 `_Workspace` 或 reparent `Router`。
  /// 独立单测直接传入简易 `GoRouter` 时默认为 false，保持既有测试兼容。
  final bool workspaceManagedByRouter;

  @override
  ConsumerState<DesktopShellHost> createState() => _DesktopShellHostState();
}

class _DesktopShellHostState extends ConsumerState<DesktopShellHost> {
  /// 本帧是否已经排过一次历史记录同步（delegate 与 routeInformationProvider
  /// 会在同一次 go 里先后通知）。
  bool _historySyncScheduled = false;

  /// 程序化前进/后退的目标路径，用于替代单次布尔防抖，避免快速连点导致历史游标错位。
  String? _pendingProgrammaticTarget;

  /// 上一次同步到壳层的路由位置，用于在同帧内去重更新。
  String _lastSyncedPath = '';

  /// 上一次所在的主模块标识，用于主模块切换时清理详情坞旧状态。
  String? _lastModule;
  bool _autoFoldedSidebar = false;

  static bool _isDetailAutoFoldRoute(String path) {
    final routePath = Uri.tryParse(path)?.path ?? path.split('?').first;
    if (routePath.startsWith('/video/series/') &&
        routePath.length > '/video/series/'.length) {
      return true;
    }
    if (routePath.startsWith('/video/') &&
        routePath.length > '/video/'.length &&
        !routePath.endsWith('/play')) {
      return true;
    }
    if (routePath.startsWith('/reader/items/') &&
        routePath.length > '/reader/items/'.length &&
        !routePath.contains('/chapters/') &&
        !routePath.endsWith('/import-status')) {
      return true;
    }
    return false;
  }

  /// 对齐原型 DesktopApp.tsx:52-59（`useEffect` 在路由提交后触发）：
  /// 1) 仅在工作区 chrome 路由间同步自动折叠/恢复；推入沉浸全屏层时不破坏 `_autoFoldedSidebar`；
  /// 2) 统一在帧尾提交状态，让侧栏 300ms 缓出动画从干净首帧起跑，避免被路由首帧构建吞掉前 100ms。
  void _syncSidebarAutoFold(String nextPath, {required bool allowSync}) {
    final routePath = Uri.tryParse(nextPath)?.path ?? nextPath.split('?').first;
    if (desktopShellModeForPath(routePath) != DesktopShellMode.chrome) {
      return;
    }
    void applyCurrent() {
      if (!mounted) {
        return;
      }
      final livePath = _routePath;
      if (desktopShellModeForPath(livePath) != DesktopShellMode.chrome) {
        return;
      }
      final shellState = ref.read(desktopShellProvider);
      final viewportWidth = MediaQuery.sizeOf(context).width;
      // 对齐原型 DesktopApp.tsx:56-96：仅在窄桌面宽度（<1240，或开 Dock 时 <1440）才自动折叠侧栏。
      final narrowForDetail =
          viewportWidth < 1240 || (shellState.dockOpen && viewportWidth < 1440);
      final wantsAutoFold = _isDetailAutoFoldRoute(livePath) && narrowForDetail;
      if (wantsAutoFold && !_autoFoldedSidebar) {
        if (shellState.sidebarExpanded) {
          _autoFoldedSidebar = true;
          ref.read(desktopShellProvider.notifier).setSidebarExpanded(false);
        }
      } else if (!wantsAutoFold && _autoFoldedSidebar) {
        _autoFoldedSidebar = false;
        if (!shellState.sidebarExpanded) {
          ref.read(desktopShellProvider.notifier).setSidebarExpanded(true);
        }
      }
    }

    if (allowSync) {
      applyCurrent();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        applyCurrent();
        if (mounted) {
          WidgetsBinding.instance.scheduleFrame();
        }
      });
      WidgetsBinding.instance.scheduleFrame();
    }
  }

  /// 用独立 ValueNotifier 向下游分发路由变化，避免每次切页在顶层
  /// `_DesktopShellHostState` 调用 `setState` 重建整棵 `Theme` / Scope 树。
  late final ValueNotifier<String> _pathNotifier = ValueNotifier<String>(_path);

  /// 仅记录常规工作区（`DesktopShellMode.chrome`）的路由位置。
  /// 当沉浸页推入根 `Navigator` 覆盖在工作区之上时本值保持冻结，
  /// 确保底层 [DesktopWorkspaceShell] 与 `_RouteEnter` 零重建、零反向淡入。
  late final ValueNotifier<String> _workspacePathNotifier =
      ValueNotifier<String>(_initialWorkspacePath(_path));

  static String _initialWorkspacePath(String path) {
    final routePath = Uri.tryParse(path)?.path ?? path.split('?').first;
    return desktopShellModeForPath(routePath) == DesktopShellMode.chrome
        ? path
        : DesktopRoutes.home;
  }

  /// 音乐中心状态变化后，同一帧只排一次播放会话同步。
  ///
  /// 桌面没有移动端的 MiniPlayerSlot / MusicCenterPage 常驻监听，播放条与
  /// 沉浸播放页都只改中心状态；不在这里补一次同步，按钮会翻图标但音频
  /// 引擎始终停在初始状态，表现为「播放器没接上」。
  bool _playbackSyncScheduled = false;

  /// 首帧构建是否已完成；`runApp` 首次挂载 `GoRouter` 时 `schedulerPhase` 仍为
  /// `idle`，此时同步写 `_pathNotifier` 会触发 `markNeedsBuild during build`。
  bool _firstFrameCompleted = false;

  /// 当前 location 取 routerDelegate 的**匹配结果**。
  ///
  /// 守卫 redirect（未登录 → /login?redirect=…）之后，delegate 持有最终
  /// 匹配，而 routeInformationProvider 可能仍停在浏览器原始地址；取后者
  /// 会让登录页被套进工作区 chrome，出现「侧栏 + 登录卡」同屏。
  String get _path => desktopActiveRouteLocation(widget.router);

  /// 姿态判定只看 path：带 `?redirect=…` 时全等比较会漏判。
  String get _routePath => desktopActiveRoutePath(widget.router);

  @override
  void initState() {
    super.initState();
    _lastSyncedPath = _path;
    _lastModule = _desktopTopLevelModule(_lastSyncedPath);
    _pathNotifier.value = _lastSyncedPath;
    _workspacePathNotifier.value = _initialWorkspacePath(_lastSyncedPath);
    widget.router.routerDelegate.addListener(_onRouteChanged);
    HardwareKeyboard.instance.addHandler(_handleKey);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _firstFrameCompleted = true;
      if (!mounted) {
        return;
      }
      ref.read(desktopAppearanceProvider.notifier).load();
      ref.read(desktopHistoryProvider.notifier).record(_path);
      // 样例是自绘无边框窗口：壳层常驻期间窗口不画原生标题栏，否则
      // 系统的最小化/最大化/关闭会和自绘的那三个按钮同屏出现两套。
      ref.read(windowChromeControllerProvider.notifier).setFrameless(true);
      // 冷启动时把已恢复的播放计划交给音频会话；后续状态变化由 build 里的监听接管。
      _schedulePlaybackSync();
      // 若冷启动或深链直接落在影视/书籍详情页，自动折叠侧栏。
      _syncSidebarAutoFold(_path, allowSync: true);
    });
  }

  @override
  void didUpdateWidget(covariant DesktopShellHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.router != widget.router) {
      oldWidget.router.routerDelegate.removeListener(_onRouteChanged);
      widget.router.routerDelegate.addListener(_onRouteChanged);
      _lastSyncedPath = _path;
      _lastModule = _desktopTopLevelModule(_lastSyncedPath);
      _pathNotifier.value = _lastSyncedPath;
      _workspacePathNotifier.value = _initialWorkspacePath(_lastSyncedPath);
    }
  }

  @override
  void dispose() {
    widget.router.routerDelegate.removeListener(_onRouteChanged);
    HardwareKeyboard.instance.removeHandler(_handleKey);
    _pathNotifier.dispose();
    _workspacePathNotifier.dispose();
    super.dispose();
  }

  static String? _desktopTopLevelModule(String path) {
    final routePath = Uri.tryParse(path)?.path ?? path.split('?').first;
    if (routePath == '/' || routePath == DesktopRoutes.home) {
      return DesktopRoutes.home;
    }
    if (routePath == DesktopRoutes.movies ||
        routePath.startsWith('${DesktopRoutes.movies}/')) {
      return DesktopRoutes.movies;
    }
    if (routePath == DesktopRoutes.photos ||
        routePath.startsWith('${DesktopRoutes.photos}/')) {
      return DesktopRoutes.photos;
    }
    if (routePath == DesktopRoutes.music ||
        routePath.startsWith('${DesktopRoutes.music}/')) {
      return DesktopRoutes.music;
    }
    if (routePath == DesktopRoutes.reader ||
        routePath.startsWith('${DesktopRoutes.reader}/')) {
      return DesktopRoutes.reader;
    }
    if (routePath == DesktopRoutes.files ||
        routePath.startsWith('${DesktopRoutes.files}/')) {
      return DesktopRoutes.files;
    }
    if (routePath == DesktopRoutes.settings ||
        routePath.startsWith('${DesktopRoutes.settings}/')) {
      return DesktopRoutes.settings;
    }
    if (routePath == DesktopRoutes.admin ||
        routePath.startsWith('${DesktopRoutes.admin}/')) {
      return DesktopRoutes.admin;
    }
    return null;
  }

  void _onRouteChanged() {
    if (!mounted) {
      return;
    }
    final nextPath = _path;
    final phase = SchedulerBinding.instance.schedulerPhase;
    var moduleChanged = false;
    // 非持久回调构建期同步更新 `_pathNotifier`，确保 `_RouteEnter`
    // 在新页面挂载的同一帧拿到最新 path，消除 1 帧闪现。
    if (nextPath != _lastSyncedPath) {
      _lastSyncedPath = nextPath;
      final nextModule = _desktopTopLevelModule(nextPath);
      if (nextModule != null &&
          _lastModule != null &&
          nextModule != _lastModule) {
        moduleChanged = true;
      }
      if (nextModule != null) {
        _lastModule = nextModule;
      }
      final nextRoutePath =
          Uri.tryParse(nextPath)?.path ?? nextPath.split('?').first;
      final isChromeRoute =
          desktopShellModeForPath(nextRoutePath) == DesktopShellMode.chrome;
      if (_firstFrameCompleted && phase != SchedulerPhase.persistentCallbacks) {
        _pathNotifier.value = nextPath;
        if (isChromeRoute) {
          _workspacePathNotifier.value = nextPath;
        }
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _pathNotifier.value = _lastSyncedPath;
            final syncedRoutePath =
                Uri.tryParse(_lastSyncedPath)?.path ??
                _lastSyncedPath.split('?').first;
            if (desktopShellModeForPath(syncedRoutePath) ==
                DesktopShellMode.chrome) {
              _workspacePathNotifier.value = _lastSyncedPath;
            }
          }
        });
      }
    }
    if (moduleChanged) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        ref.read(desktopShellProvider.notifier).clearDetail();
      });
    }
    // 对齐原型 DesktopApp.tsx:52-59：路由提交后的帧尾触发侧栏收放，避免首帧页面构建吞掉动画前段。
    _syncSidebarAutoFold(nextPath, allowSync: false);
    if (_historySyncScheduled) {
      return;
    }
    _historySyncScheduled = true;
    // Provider 写入一律延到帧后，避免路由在构建期通知时触发 Riverpod 断言。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _historySyncScheduled = false;
      if (!mounted) {
        return;
      }
      final currentPath = _path;
      final historyNotifier = ref.read(desktopHistoryProvider.notifier);
      final pendingTarget = _pendingProgrammaticTarget;
      if (pendingTarget != null) {
        if (currentPath == pendingTarget) {
          _pendingProgrammaticTarget = null;
          historyNotifier.record(currentPath);
          return;
        }
        final historyState = ref.read(desktopHistoryProvider);
        if (historyState.entries.contains(currentPath)) {
          // 忽略快速连点前进/后退途中到达的过期中间路由，等待最终目标路径落位。
          return;
        }
        // 已发生非历史栈跳转或重定向：清除待匹配目标并确保新路径被记录。
        _pendingProgrammaticTarget = null;
        historyNotifier.record(currentPath);
        final after = ref.read(desktopHistoryProvider);
        if (after.cursor < 0 || after.entries[after.cursor] != currentPath) {
          historyNotifier.record(currentPath);
        }
        return;
      }
      historyNotifier.record(currentPath);
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  void _schedulePlaybackSync() {
    if (_playbackSyncScheduled) {
      return;
    }
    _playbackSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _playbackSyncScheduled = false;
      if (!mounted) {
        return;
      }
      ref.read(musicPortalActionsProvider).syncPlayback().ignore();
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  bool _handleKey(KeyEvent event) {
    if (event is! KeyDownEvent || !mounted) {
      return false;
    }
    // 前景桌面弹层/抽屉打开时完全让出键盘（尤其是 Esc），避免关闭底层详情坞。
    if (hasOpenDesktopModal) {
      return false;
    }
    final mode = desktopShellModeForPath(_routePath);
    if (mode == DesktopShellMode.standalone) {
      return false;
    }
    final shellState = ref.read(desktopShellProvider);
    final shell = ref.read(desktopShellProvider.notifier);
    final keyboard = HardwareKeyboard.instance;
    final mod = keyboard.isControlPressed || keyboard.isMetaPressed;
    final key = event.logicalKey;
    final inChrome = mode == DesktopShellMode.chrome;

    if (key == LogicalKeyboardKey.escape) {
      return inChrome ? shell.dismissTopLayer() : false;
    }
    if (shellState.commandPaletteOpen || shellState.shortcutsOpen) {
      return false;
    }
    if (isDesktopTextInputFocused()) {
      return false;
    }
    if (mod && key == LogicalKeyboardKey.keyB) {
      shell.toggleSidebar();
      return true;
    }
    if (mod && key == LogicalKeyboardKey.period) {
      shell.toggleDock();
      return true;
    }
    if (mod && key == LogicalKeyboardKey.comma) {
      widget.router.go(DesktopRoutes.settings);
      return true;
    }
    if (inChrome && mod && key == LogicalKeyboardKey.arrowRight) {
      ref.read(musicPortalActionsProvider).nextTrack();
      return true;
    }
    if (inChrome && mod && key == LogicalKeyboardKey.arrowLeft) {
      ref.read(musicPortalActionsProvider).previousTrack();
      return true;
    }
    if (keyboard.isAltPressed) {
      final digits = <LogicalKeyboardKey, int>{
        LogicalKeyboardKey.digit1: 0,
        LogicalKeyboardKey.digit2: 1,
        LogicalKeyboardKey.digit3: 2,
        LogicalKeyboardKey.digit4: 3,
        LogicalKeyboardKey.digit5: 4,
        LogicalKeyboardKey.digit6: 5,
      };
      final index = digits[key];
      if (index != null) {
        final items = desktopNavItems(AppLocalizations.of(context));
        widget.router.go(items[index].route);
        return true;
      }
      final history = ref.read(desktopHistoryProvider.notifier);
      if (key == LogicalKeyboardKey.arrowLeft) {
        final target = history.back();
        if (target != null) {
          _pendingProgrammaticTarget = target;
          widget.router.go(target);
          return true;
        }
      }
      if (key == LogicalKeyboardKey.arrowRight) {
        final target = history.forward();
        if (target != null) {
          _pendingProgrammaticTarget = target;
          widget.router.go(target);
          return true;
        }
      }
      return false;
    }
    if (inChrome &&
        (key == LogicalKeyboardKey.question ||
            event.character == '?' ||
            (key == LogicalKeyboardKey.slash && keyboard.isShiftPressed))) {
      shell.setShortcuts(true);
      return true;
    }
    if (inChrome &&
        key == LogicalKeyboardKey.space &&
        shellState.panel == DesktopPanel.none &&
        !shellState.commandPaletteOpen &&
        !_spaceTakenByFocus()) {
      ref.read(musicPortalActionsProvider).togglePlayback();
      return true;
    }
    return false;
  }

  /// 样例 `DesktopApp.tsx:73`：焦点在按钮 / 滑块 / 弹层里时，Space 归控件自己
  /// （按钮是「按一下」，滑块是步进，弹层里常是输入与开关）。
  bool _spaceTakenByFocus() {
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused == null) {
      return false;
    }
    if (focused.widget is ButtonStyleButton) {
      return true;
    }
    return focused.findAncestorWidgetOfExactType<DesktopFocusOutline>() !=
            null ||
        focused.findAncestorWidgetOfExactType<DesktopSlider>() != null ||
        focused.findAncestorWidgetOfExactType<DesktopModalResultScope>() !=
            null;
  }

  @override
  Widget build(BuildContext context) {
    // 监听顶栏前进/后退引起游标移动（entries 未变），记录预期目标路径供防抖匹配。
    ref.listen<DesktopHistory>(desktopHistoryProvider, (previous, next) {
      if (previous != null &&
          identical(previous.entries, next.entries) &&
          previous.cursor != next.cursor &&
          next.cursor >= 0 &&
          next.cursor < next.entries.length) {
        _pendingProgrammaticTarget = next.entries[next.cursor];
      }
    });
    // 桌面播放条与沉浸播放页只改音乐中心状态；真正开流由播放会话完成。
    // 这里只盯播放相关的三个字段，避免听歌时长写回时把音频层一起抖动。
    ref.listen(
      musicCenterControllerProvider.select((async) {
        final state = async.asData?.value;
        return (
          state?.currentItem?.playableKey,
          state?.playbackPlan?.url,
          state?.isPlaying,
        );
      }),
      (_, _) => _schedulePlaybackSync(),
    );
    final themeMode = ref.watch(appearanceControllerProvider);
    // 根级 Theme 只依赖强调色。整份 watch 会让拖动「环境光」滑杆时每改一格
    // 都重新 resolve 一份 ThemeData，把全应用所有 `Theme.of` 依赖者拖进重建。
    final accent = ref.watch(
      desktopAppearanceProvider.select((appearance) => appearance.accent),
    );
    final solidSurface = ref.watch(
      desktopAppearanceProvider.select(
        (appearance) => appearance.mobileChromeSolid,
      ),
    );
    final reduceMotion = ref.watch(
      desktopAppearanceProvider.select((appearance) => appearance.reduceMotion),
    );
    final media = MediaQuery.of(context);
    final effectiveDisableAnimations = reduceMotion || media.disableAnimations;
    final isDark =
        themeMode == ThemeMode.dark ||
        (themeMode == ThemeMode.system &&
            media.platformBrightness == Brightness.dark);
    final theme = DesktopTheme.resolve(
      isDark: isDark,
      accent: accent,
      solidSurface: solidSurface,
    );
    final bodyTextStyle = DesktopType.body(
      theme.extension<DesktopSkin>()!.text,
    );

    return MediaQuery(
      data:
          effectiveDisableAnimations == media.disableAnimations
              ? media
              : media.copyWith(disableAnimations: effectiveDisableAnimations),
      child: AnimatedTheme(
        data: theme,
        duration:
            effectiveDisableAnimations
                ? Duration.zero
                : DesktopMotion.themeFade,
        curve: Curves.ease,
        // 壳层挂在 Router 之上，拿不到路由页的 Material 与 Overlay：
        // 缺 DefaultTextStyle 时 Text 会继承 WidgetsApp 的兜底样式（黄色
        // 双下划线），缺 Overlay 时 Tooltip 直接建不起来。两者都在这里补齐。
        child: DefaultTextStyle(
          style: bodyTextStyle,
          child: DesktopSkeletonShimmerScope(
            child: DesktopToastScope(
              child: DesktopRouterScope(
                router: widget.router,
                child: _DesktopWorkspacePathScope(
                  notifier: _workspacePathNotifier,
                  child: ValueListenableBuilder<String>(
                    valueListenable: _pathNotifier,
                    child: widget.child,
                    builder: (context, path, child) {
                      return _DesktopShellBody(
                        path: path,
                        scaffoldBackgroundColor: theme.scaffoldBackgroundColor,
                        bodyTextStyle: bodyTextStyle,
                        workspaceManagedByRouter:
                            widget.workspaceManagedByRouter,
                        child: child!,
                      );
                    },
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

class DesktopThemeScope extends ConsumerStatefulWidget {
  const DesktopThemeScope({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<DesktopThemeScope> createState() => _DesktopThemeScopeState();
}

class _DesktopThemeScopeState extends ConsumerState<DesktopThemeScope> {
  @override
  void initState() {
    super.initState();
    // 未登录时壳层不构造，设备本地外观偏好由这里加载，
    // 否则登录页永远停在默认强调色，登出瞬间像换了个产品。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(desktopAppearanceProvider.notifier).load();
        // 启动页/登录页走的是本作用域而非工作区壳：无边框样式仍要在这里
        // 再声明一次，否则卡在 /boot 时窗口只靠启动期那一次下发，失败就
        // 留下系统描边。setFrameless 自带状态去重，与壳层重复调用无副作用。
        ref.read(windowChromeControllerProvider.notifier).setFrameless(true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final ref = this.ref;
    final themeMode = ref.watch(appearanceControllerProvider);
    // 同壳层：登录/启动页的根级 Theme 也只跟强调色走。
    final accent = ref.watch(
      desktopAppearanceProvider.select((appearance) => appearance.accent),
    );
    final solidSurface = ref.watch(
      desktopAppearanceProvider.select(
        (appearance) => appearance.mobileChromeSolid,
      ),
    );
    final reduceMotion = ref.watch(
      desktopAppearanceProvider.select((appearance) => appearance.reduceMotion),
    );
    final media = MediaQuery.of(context);
    final effectiveDisableAnimations = reduceMotion || media.disableAnimations;
    final isDark =
        themeMode == ThemeMode.dark ||
        (themeMode == ThemeMode.system &&
            media.platformBrightness == Brightness.dark);
    final theme = DesktopTheme.resolve(
      isDark: isDark,
      accent: accent,
      solidSurface: solidSurface,
    );
    return MediaQuery(
      data:
          effectiveDisableAnimations == media.disableAnimations
              ? media
              : media.copyWith(disableAnimations: effectiveDisableAnimations),
      child: AnimatedTheme(
        data: theme,
        duration:
            effectiveDisableAnimations
                ? Duration.zero
                : DesktopMotion.themeFade,
        curve: Curves.ease,
        child: DefaultTextStyle(
          style: DesktopType.body(theme.extension<DesktopSkin>()!.text),
          child: DesktopSkeletonShimmerScope(
            child: DesktopToastScope(
              child: Material(
                type: MaterialType.transparency,
                child: BackdropGroup(
                  child: Overlay.wrap(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Overlay.wrap(
                          child: DesktopModalOverlayScope(
                            child: ColoredBox(
                              color: theme.scaffoldBackgroundColor,
                              child: DesktopWindowChrome(child: widget.child),
                            ),
                          ),
                        ),
                        const DesktopToasts(bottomOffset: 24),
                      ],
                    ),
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

/// 桌面路由切换：同一入口按形态分派桌面新页与移动既有页。
///
/// 路由表保持不变（深链、分支声明、返回栈都不动），形态判定收敛在这里，
/// 窗口缩放时随 MediaQuery 重建，不需要重挂路由。
class DesktopFormSwitch extends StatelessWidget {
  const DesktopFormSwitch({
    required this.desktop,
    required this.mobile,
    super.key,
  });

  final Widget desktop;
  final Widget mobile;

  @override
  Widget build(BuildContext context) {
    final mobileForm = shouldUseResponsiveMobileShell(
      mobilePlatform: isMobilePlatform,
      width: MediaQuery.sizeOf(context).width,
    );
    return mobileForm ? mobile : desktop;
  }
}

/// 桌面端根 `Navigator` 沉浸式全窗路由覆盖壳层。
///
/// 用于 `parentNavigatorKey: rootNavigatorKey` 的沉浸路由页面：补齐无边框窗口
/// 顶部拖拽条、`DesktopToasts()` 与 `DesktopShellScope(hosted: false)`；
/// 无桌面壳宿主（移动端或未登录过渡态）时直接透传 `child`。
class DesktopImmersiveOverlay extends ConsumerWidget {
  const DesktopImmersiveOverlay({
    required this.path,
    required this.child,
    super.key,
  });

  final String path;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasDesktopHost =
        context.dependOnInheritedWidgetOfExactType<DesktopRouterScope>() !=
            null &&
        Theme.of(context).extension<DesktopSkin>() != null;
    if (!hasDesktopHost) {
      return child;
    }
    final routePath = Uri.tryParse(path)?.path ?? path.split('?').first;
    final backdropConfigured = ref.watch(
      appBackdropControllerProvider.select(
        (async) => async.asData?.value.hasActiveBackdrop ?? false,
      ),
    );
    final backdropScope = ref.watch(desktopBackdropScopeProvider);
    final backdropActive =
        backdropConfigured &&
        desktopBackdropAppliesToRoute(backdropScope, routePath);
    return DesktopShellScope(
      hosted: false,
      backdropActive: backdropActive,
      child: _DesktopImmersiveCanvas(path: path, child: child),
    );
  }
}

/// 沉浸路由前景覆盖层（与常规工作区共享底层 `_AmbientLayer` 与 `DesktopBackdropLayer`）。
class _DesktopImmersiveCanvas extends ConsumerWidget {
  const _DesktopImmersiveCanvas({required this.path, required this.child});

  final String path;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isFullscreen = ref.watch(
      windowChromeControllerProvider.select((state) => state.isFullscreen),
    );
    final isMacOS = Theme.of(context).platform == TargetPlatform.macOS;
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        if (isDesktopPlatform && !isFullscreen)
          Positioned(
            top: 0,
            left: isMacOS ? 80 : 0,
            right: 0,
            height: 12,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onPanStart:
                  (_) =>
                      ref
                          .read(windowChromeControllerProvider.notifier)
                          .startDragging(),
              onDoubleTap:
                  () =>
                      ref
                          .read(windowChromeControllerProvider.notifier)
                          .toggleMaximize(),
              child: const SizedBox.expand(),
            ),
          ),
      ],
    );
  }
}

/// Quiet Space 双光池环境层（样例 `Shell.tsx:22-35` + `quiet.css:15-17, 184, 187-188`）：
/// 仅在右上角投射随当前空间平滑变色的主光池，并在左下角投射暖色平衡光池；
/// 个人照片与重型模糊底图永不进入环境光层，稳态零重绘且保持克制中性画布。
class _AmbientLayer extends ConsumerWidget {
  const _AmbientLayer({required this.path, super.key});

  final String path;

  Color _resolvePoolColor(WidgetRef ref) {
    final routePath = Uri.tryParse(path)?.path ?? path.split('?').first;
    if (routePath == '/' || routePath == '/portal') {
      return DesktopPalette.quietLightHome;
    }
    if (routePath.startsWith('/video')) {
      return DesktopPalette.quietLightMovies;
    }
    if (routePath.startsWith('/music')) {
      final trackHue = ref.watch(
        musicCenterControllerProvider.select(
          (snapshot) => snapshot.asData?.value.currentItem?.track.hue,
        ),
      );
      if (trackHue != null) {
        return desktopTrackHue(trackHue, DesktopPalette.quietLightHome);
      }
      return DesktopPalette.quietLightHome;
    }
    if (routePath.startsWith('/photos')) {
      return DesktopPalette.quietLightPhotos;
    }
    if (routePath.startsWith('/reader')) {
      return DesktopPalette.quietLightReader;
    }
    return DesktopPalette.quietLightNeutral;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = DesktopSkin.of(context);
    final poolColor = _resolvePoolColor(ref);
    // 对齐原型 motion.css:94：浅色模式关闭角部光池（opacity: 0），保持纸面清透。
    final lightBlend = skin.lightProgress;
    final primaryAlpha = ui.lerpDouble(0.17, 0.0, lightBlend)!;
    final counterAlpha = ui.lerpDouble(0.07, 0.0, lightBlend)!;

    return ExcludeSemantics(
      child: IgnorePointer(
        child: RepaintBoundary(
          key: const ValueKey('quiet-ambient'),
          child: TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: poolColor),
            duration: DesktopMotion.of(context, DesktopMotion.quietLight),
            curve: Curves.ease,
            builder: (context, animatedColor, _) {
              final resolved = animatedColor ?? poolColor;
              return CustomPaint(
                painter: _QuietAmbientPainter(
                  primaryColor: resolved,
                  primaryAlpha: primaryAlpha,
                  warmColor: skin.warm,
                  counterAlpha: counterAlpha,
                ),
                child: const SizedBox.expand(),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// 按样例 `quiet.css:15-17, 184, 187-188` 精确复现角部双椭圆光池：
/// - 在全窗画布上绘制，避免子矩形边界裁切出水平分层线；
/// - 使用 `farthest-corner` 椭圆衰减半径 (`66%` / `68%`) 与视口外中心偏移，
///   消除正圆过大引起的屏幕中央交叠及浅/深色背景圆环色带。
class _QuietAmbientPainter extends CustomPainter {
  const _QuietAmbientPainter({
    required this.primaryColor,
    required this.primaryAlpha,
    required this.warmColor,
    required this.counterAlpha,
  });

  final Color primaryColor;
  final double primaryAlpha;
  final Color warmColor;
  final double counterAlpha;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }

    // 右上主光池：`width: min(900px, 75vw); height: 640px; right: -120px; top: -260px`
    // CSS `radial-gradient(ellipse, ..., transparent 66%)` 归零半轴 = 半宽高 * sqrt(2) * 0.66。
    const primaryScale = math.sqrt2 * 0.66 * 0.5;
    final primaryBoxW = math.min(900.0, size.width * 0.75);
    const primaryBoxH = 640.0;
    _drawEllipticalPool(
      canvas,
      cx: size.width + 120.0 - primaryBoxW * 0.5,
      cy: -260.0 + primaryBoxH * 0.5,
      rx: primaryBoxW * primaryScale,
      ry: primaryBoxH * primaryScale,
      color: primaryColor,
      alpha: primaryAlpha,
    );

    // 左下暖平衡光池：`width: min(760px, 60vw); height: 560px; left: -200px; bottom: -280px`
    // CSS `radial-gradient(ellipse, var(--warm), transparent 68%)` 归零半轴 = 半宽高 * sqrt(2) * 0.68。
    const counterScale = math.sqrt2 * 0.68 * 0.5;
    final counterBoxW = math.min(760.0, size.width * 0.60);
    const counterBoxH = 560.0;
    _drawEllipticalPool(
      canvas,
      cx: -200.0 + counterBoxW * 0.5,
      cy: size.height + 280.0 - counterBoxH * 0.5,
      rx: counterBoxW * counterScale,
      ry: counterBoxH * counterScale,
      color: warmColor,
      alpha: counterAlpha,
    );
  }

  static void _drawEllipticalPool(
    Canvas canvas, {
    required double cx,
    required double cy,
    required double rx,
    required double ry,
    required Color color,
    required double alpha,
  }) {
    if (rx <= 1.0 || ry <= 1.0 || alpha <= 0.001) {
      return;
    }
    final colors = <Color>[
      color.withValues(alpha: alpha),
      color.withValues(alpha: alpha * 0.72),
      color.withValues(alpha: alpha * 0.42),
      color.withValues(alpha: alpha * 0.16),
      color.withValues(alpha: 0),
    ];
    const stops = <double>[0.0, 0.28, 0.56, 0.80, 1.0];
    final paint =
        Paint()
          ..shader = ui.Gradient.radial(
            Offset.zero,
            rx,
            colors,
            stops,
            TileMode.clamp,
          );
    canvas.save();
    canvas.translate(cx, cy);
    canvas.scale(1.0, ry / rx);
    canvas.drawCircle(Offset.zero, rx * 1.02, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _QuietAmbientPainter oldDelegate) {
    return primaryColor != oldDelegate.primaryColor ||
        (primaryAlpha - oldDelegate.primaryAlpha).abs() > 0.0005 ||
        warmColor != oldDelegate.warmColor ||
        (counterAlpha - oldDelegate.counterAlpha).abs() > 0.0005;
  }
}

/// 桌面工作区路由容器壳层。
///
/// 工作区各模块与详情页的交叉淡入淡出已统一由 `router.dart` 中的
/// `_desktopWorkspaceTransitionPage` 与 `_DesktopBranchTransitionContainer`
/// 在 `Navigator` 层同步驱动进场与退场，避免在此处再叠加一层 `Opacity(0→1)`
/// 把退场旧页和进场新页一起闪黑。
class _RouteEnter extends StatelessWidget {
  const _RouteEnter({
    required this.path,
    required this.child,
    this.suppressEnter = false,
  });

  final String path;
  final Widget child;
  final bool suppressEnter;

  @override
  Widget build(BuildContext context) {
    return DesktopRouteContainer(
      path: path,
      child: DesktopRouteEpochScope(
        epoch: 0,
        child: RepaintBoundary(child: child),
      ),
    );
  }
}

/// 只上桌面设计语言、不上工作区 chrome 的作用域。
///
/// 登录 / 首启 / 公开分享页自带构图，但必须与已登录界面同一套色板与
/// 字体，否则登出瞬间会看到两种产品。未认证时壳层不构造，由它接管材质。

/// 工作区三姿态装配：桌面壳 Body、路径 Scope 与内容槽。
/// 方案 A 之后路由分层在 router 侧完成，这里只管壳内布局。
class _DesktopShellBody extends ConsumerStatefulWidget {
  const _DesktopShellBody({
    required this.path,
    required this.scaffoldBackgroundColor,
    required this.bodyTextStyle,
    required this.workspaceManagedByRouter,
    required this.child,
  });

  final String path;
  final Color scaffoldBackgroundColor;
  final TextStyle bodyTextStyle;
  final bool workspaceManagedByRouter;
  final Widget child;

  @override
  ConsumerState<_DesktopShellBody> createState() => _DesktopShellBodyState();
}

class _DesktopShellBodyState extends ConsumerState<_DesktopShellBody> {
  Timer? _immersiveExitTimer;
  bool _holdingImmersiveExit = false;
  bool _suppressNextRouteEnter = false;
  String? _cachedMirrorPath;
  WidgetBuilder? _cachedMirrorBuilder;

  WidgetBuilder? _resolveMirrorBuilder({
    required bool enabled,
    required String path,
  }) {
    if (!enabled) {
      _cachedMirrorPath = null;
      _cachedMirrorBuilder = null;
      return null;
    }
    if (_cachedMirrorPath == path && _cachedMirrorBuilder != null) {
      return _cachedMirrorBuilder;
    }
    _cachedMirrorPath = path;
    _cachedMirrorBuilder =
        (BuildContext _) => DesktopBackdropMirror(path: path);
    return _cachedMirrorBuilder;
  }

  static String _extractRoutePath(String location) =>
      Uri.tryParse(location)?.path ?? location.split('?').first;

  @override
  void didUpdateWidget(covariant _DesktopShellBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.workspaceManagedByRouter) {
      if (_holdingImmersiveExit || _suppressNextRouteEnter) {
        _immersiveExitTimer?.cancel();
        _immersiveExitTimer = null;
        _holdingImmersiveExit = false;
        _suppressNextRouteEnter = false;
      }
      return;
    }
    if (oldWidget.path == widget.path) {
      return;
    }
    final prevMode = desktopShellModeForPath(_extractRoutePath(oldWidget.path));
    final nextMode = desktopShellModeForPath(_extractRoutePath(widget.path));
    if (prevMode == DesktopShellMode.immersive &&
        nextMode == DesktopShellMode.chrome) {
      // 从沉浸页返回工作区：抑制 `_RouteEnter` 180ms 淡入避免与退场动画对冲，
      // 并在 320ms 退场过渡期间保持满屏画布，防止退场中的沉浸页被硬塞进缩窄工作区重排。
      _immersiveExitTimer?.cancel();
      _suppressNextRouteEnter = true;
      final disableAnimations =
          MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (disableAnimations) {
        _holdingImmersiveExit = false;
      } else {
        _holdingImmersiveExit = true;
        _immersiveExitTimer = Timer(DesktopMotion.immersiveViewerEnter, () {
          _immersiveExitTimer = null;
          if (!mounted) {
            return;
          }
          setState(() => _holdingImmersiveExit = false);
        });
      }
    } else if (nextMode != DesktopShellMode.chrome) {
      _immersiveExitTimer?.cancel();
      _immersiveExitTimer = null;
      _holdingImmersiveExit = false;
      _suppressNextRouteEnter = false;
    } else if (!_holdingImmersiveExit) {
      _suppressNextRouteEnter = false;
    }
  }

  @override
  void dispose() {
    _immersiveExitTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final routePath = _extractRoutePath(widget.path);
    final rawMode = desktopShellModeForPath(routePath);
    final mode =
        !widget.workspaceManagedByRouter &&
                rawMode == DesktopShellMode.chrome &&
                _holdingImmersiveExit
            ? DesktopShellMode.immersive
            : rawMode;
    final backdropConfigured = ref.watch(
      appBackdropControllerProvider.select(
        (async) => async.asData?.value.hasActiveBackdrop ?? false,
      ),
    );
    final webVideoBackdrop =
        isWebPlatform &&
        ref.watch(
          appBackdropControllerProvider.select(
            (async) => async.asData?.value.selectedBackdrop?.isVideo ?? false,
          ),
        );
    final backdropScope = ref.watch(desktopBackdropScopeProvider);
    final backdropActive =
        backdropConfigured &&
        desktopBackdropAppliesToRoute(backdropScope, routePath);
    final mirrorBuilder = _resolveMirrorBuilder(
      enabled: backdropActive && !webVideoBackdrop,
      path: widget.path,
    );
    final backdropTone =
        backdropActive
            ? (ref.watch(appBackdropToneProvider).asData?.value ??
                BackdropVisualTone.darkDefault)
            : BackdropVisualTone.darkDefault;
    final forceLightBackdropInk = switch (ref.watch(
      desktopBackdropInkProvider,
    )) {
      DesktopBackdropInk.auto => null,
      DesktopBackdropInk.light => true,
      DesktopBackdropInk.dark => false,
    };

    final skin = DesktopSkin.of(context);
    final hostedOrImmersive =
        mode == DesktopShellMode.chrome || mode == DesktopShellMode.immersive;
    final routerManaged = widget.workspaceManagedByRouter;
    final isTranslucentPhotoViewer = RegExp(
      r'^(?:/photos|/library/photo)/[^/]+$',
    ).hasMatch(routePath);

    return DesktopShellScope(
      // 双层 Navigator 模式下工作区壳层由 `DesktopWorkspaceShell` 自行声明
      // `hosted: true`，外层保持 `hosted: false` 供根 Navigator 沉浸路由继承，
      // 推入沉浸页时不会翻转底层工作区的 hosted 标记。
      hosted: !routerManaged && mode == DesktopShellMode.chrome,
      backdropActive: backdropActive,
      backdropTone: backdropTone,
      forceLightBackdropInk: forceLightBackdropInk,
      // 壳层与沉浸页都是自绘表面，没有 Scaffold/Card：Material 控件
      // （TextField、Chip、Checkbox…）要求最近的 Material 祖先，缺了
      // 会抛 “No Material widget found.”。这里补一层透明 Material，
      // 并显式透传 DefaultTextStyle，避免 Material 自带 bodyMedium
      // 改掉未指定 style 的文字尺寸。
      child: Material(
        type: MaterialType.transparency,
        textStyle: widget.bodyTextStyle,
        child: BackdropGroup(
          child: Overlay.wrap(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Overlay.wrap(
                  child: DesktopModalOverlayScope(
                    child:
                        hostedOrImmersive
                            // 将 DesktopWindowFrame / _AmbientLayer 稳定挂载在
                            // chrome 与 immersive 共享底层，避免进出沉浸页时环境光双缓冲销毁重建。
                            ? DesktopWindowFrame(
                              // 始终保留不透明 skin.bg 垫底：壁纸层挂在其上，视频首帧初始化
                              // 或窗口尺寸变化出现单帧空洞时绝不露出透明底层黑洞。
                              child: DesktopBackdropMirrorHost(
                                mirrorBuilder: mirrorBuilder,
                                child: ColoredBox(
                                  color: skin.bg,
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      Offstage(
                                        offstage: backdropActive,
                                        child: TickerMode(
                                          enabled: !backdropActive,
                                          child: _AmbientLayer(
                                            key: const ValueKey(
                                              'desktop-shared-ambient',
                                            ),
                                            path: widget.path,
                                          ),
                                        ),
                                      ),
                                      if (routerManaged ||
                                          backdropActive ||
                                          mode == DesktopShellMode.chrome)
                                        DesktopBackdropLayer(
                                          path: widget.path,
                                          suppressed:
                                              mode ==
                                                  DesktopShellMode.immersive &&
                                              !isTranslucentPhotoViewer,
                                          pauseOnly: isTranslucentPhotoViewer,
                                        ),
                                      if (routerManaged)
                                        widget.child
                                      else if (mode == DesktopShellMode.chrome)
                                        _Workspace(
                                          path: widget.path,
                                          suppressRouteEnter:
                                              _suppressNextRouteEnter,
                                          child: widget.child,
                                        )
                                      else
                                        _DesktopImmersiveCanvas(
                                          path: widget.path,
                                          child: widget.child,
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            )
                            : DesktopWindowChrome(
                              child: ColoredBox(
                                color: widget.scaffoldBackgroundColor,
                                child: widget.child,
                              ),
                            ),
                  ),
                ),
                const DesktopToasts(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 将工作区专属路径通知器下传给 `ShellRoute` 内的 [DesktopWorkspaceShell]。
class _DesktopWorkspacePathScope extends InheritedWidget {
  const _DesktopWorkspacePathScope({
    required this.notifier,
    required super.child,
  });

  final ValueListenable<String> notifier;

  static ValueListenable<String>? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_DesktopWorkspacePathScope>()
        ?.notifier;
  }

  @override
  bool updateShouldNotify(_DesktopWorkspacePathScope oldWidget) =>
      oldWidget.notifier != notifier;
}

/// 桌面工作区路由壳层：挂载于 `router.dart` 的桌面工作区 `ShellRoute` 内。
///
/// 沉浸式全窗路由通过 `parentNavigatorKey: rootNavigatorKey` 推入根 `Navigator`
/// 覆盖在本层之上，因此进出沉浸页时底层工作区（顶栏、侧栏、详情页、详情坞、
/// 播放条）完全不卸载、尺寸零变化、零重排；退出沉浸页时工作区路径保持不变，
/// 不会触发 `_RouteEnter` 180ms 反向淡入对冲。
class DesktopWorkspaceShell extends StatelessWidget {
  const DesktopWorkspaceShell({
    required this.path,
    required this.child,
    this.keepAliveModules = const <String, DesktopKeepAliveBuilder>{},
    super.key,
  });

  final String path;
  final Widget child;
  final Map<String, DesktopKeepAliveBuilder> keepAliveModules;

  @override
  Widget build(BuildContext context) {
    // 仅在外层 `DesktopShellHost` 已就绪（提供 DesktopRouterScope 与 DesktopSkin）
    // 时渲染工作区 chrome；登出过渡帧或无桌面壳宿主测试直接透传 child。
    final hasDesktopHost =
        context.dependOnInheritedWidgetOfExactType<DesktopRouterScope>() !=
            null &&
        Theme.of(context).extension<DesktopSkin>() != null;
    if (!hasDesktopHost) {
      return child;
    }
    final workspacePathNotifier = _DesktopWorkspacePathScope.maybeOf(context);
    if (workspacePathNotifier != null) {
      return ValueListenableBuilder<String>(
        valueListenable: workspacePathNotifier,
        child: child,
        builder:
            (context, workspacePath, child) => _DesktopWorkspaceContent(
              path: workspacePath,
              keepAliveModules: keepAliveModules,
              child: child!,
            ),
      );
    }
    return _DesktopWorkspaceContent(
      path: path,
      keepAliveModules: keepAliveModules,
      child: child,
    );
  }
}

class _DesktopWorkspaceContent extends ConsumerStatefulWidget {
  const _DesktopWorkspaceContent({
    required this.path,
    required this.keepAliveModules,
    required this.child,
  });

  final String path;
  final Map<String, DesktopKeepAliveBuilder> keepAliveModules;
  final Widget child;

  @override
  ConsumerState<_DesktopWorkspaceContent> createState() =>
      _DesktopWorkspaceContentState();
}

class _DesktopWorkspaceContentState
    extends ConsumerState<_DesktopWorkspaceContent> {
  PageStorageBucket _storageBucket = PageStorageBucket();
  int? _sessionEpoch;

  @override
  Widget build(BuildContext context) {
    final epoch = ref.watch(sessionEpochProvider);
    if (_sessionEpoch != null && _sessionEpoch != epoch) {
      // 切换账号或登出重登时重置工作区滚动与分页缓存，避免跨账号残留视图位置。
      _storageBucket = PageStorageBucket();
    }
    _sessionEpoch = epoch;
    final routePath =
        Uri.tryParse(widget.path)?.path ?? widget.path.split('?').first;
    final backdropConfigured = ref.watch(
      appBackdropControllerProvider.select(
        (async) => async.asData?.value.hasActiveBackdrop ?? false,
      ),
    );
    final backdropScope = ref.watch(desktopBackdropScopeProvider);
    final backdropActive =
        backdropConfigured &&
        desktopBackdropAppliesToRoute(backdropScope, routePath);
    final backdropTone =
        backdropActive
            ? (ref.watch(appBackdropToneProvider).asData?.value ??
                BackdropVisualTone.darkDefault)
            : BackdropVisualTone.darkDefault;
    final forceLightBackdropInk = switch (ref.watch(
      desktopBackdropInkProvider,
    )) {
      DesktopBackdropInk.auto => null,
      DesktopBackdropInk.light => true,
      DesktopBackdropInk.dark => false,
    };

    final workspace = _Workspace(
      path: widget.path,
      sessionEpoch: epoch,
      keepAliveModules: widget.keepAliveModules,
      child: widget.child,
    );

    return DesktopShellScope(
      hosted: true,
      backdropActive: backdropActive,
      backdropTone: backdropTone,
      forceLightBackdropInk: forceLightBackdropInk,
      child: PageStorage(
        bucket: _storageBucket,
        child: ValueListenableBuilder<bool>(
          valueListenable:
              DesktopPhotoTransitionRegistry
                  .instance
                  .opaqueViewerSettledListenable,
          child: workspace,
          // 全屏照片查看器落地后黑幕 100% 不透明，通过零合成层的 _DesktopPaintGate
          // 跳过底层工作区整树绘制（避免在 BackdropGroup 外挂 Opacity 触发 Windows Impeller
          // 驱动异常），同时保持布局与锚点坐标鲜活以便退场首帧无缝缩回。
          builder:
              (context, occluded, staticWorkspace) => IgnorePointer(
                ignoring: occluded,
                child: _DesktopPaintGate(
                  skipPaint: occluded,
                  child: staticWorkspace!,
                ),
              ),
        ),
      ),
    );
  }
}

class _Workspace extends ConsumerWidget {
  const _Workspace({
    required this.path,
    required this.child,
    this.sessionEpoch = 0,
    this.keepAliveModules = const <String, DesktopKeepAliveBuilder>{},
    this.suppressRouteEnter = false,
  });

  final String path;
  final Widget child;
  final int sessionEpoch;
  final Map<String, DesktopKeepAliveBuilder> keepAliveModules;
  final bool suppressRouteEnter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    // 细粒度订阅：仅关注工作区自身渲染的命令面板与快捷键表开关，
    // 侧栏折叠、详情坞开关、右键菜单与顶栏浮层变化均不再触发工作区整树重建。
    final commandPaletteOpen = ref.watch(
      desktopShellProvider.select((s) => s.commandPaletteOpen),
    );
    final shortcutsOpen = ref.watch(
      desktopShellProvider.select((s) => s.shortcutsOpen),
    );
    final offline = ref.watch(
      appOnlineStatusProvider.select((async) => async.asData?.value == false),
    );
    return DesktopPanelAnchorHost(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Column(
            children: [
              RepaintBoundary(child: DesktopTitleBar(path: path)),
              if (offline)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Color.lerp(skin.bg, skin.warm, 0.22),
                    border: Border(
                      bottom: BorderSide(
                        color: skin.warm.withValues(alpha: 0.40),
                      ),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(DesktopIcons.wifi, size: 14, color: skin.text),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          l10n.desktopOfflineBar,
                          style: DesktopType.secondary(skin.text),
                        ),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    RepaintBoundary(child: DesktopSidebar(path: path)),
                    // 主舞台独立 BackdropGroup：将页面吸顶栏与底部播放岛的磨砂采样
                    // 与外层静态顶栏/侧栏解耦，滚动主区时不再触发全窗级 BackdropGroup 重绘。
                    Expanded(
                      child: BackdropGroup(
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            _DesktopPageWidthBridge(
                              child: _RouteEnter(
                                path: path,
                                suppressEnter: suppressRouteEnter,
                                child: DesktopWorkspaceKeepAliveHost(
                                  path: path,
                                  sessionEpoch: sessionEpoch,
                                  builders: keepAliveModules,
                                  child: child,
                                ),
                              ),
                            ),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: DesktopMetrics.playerBarBottomFor(
                                MediaQuery.sizeOf(context).width,
                              ),
                              child: const RepaintBoundary(
                                child: DesktopPlayerBar(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const DesktopDock(),
                  ],
                ),
              ),
            ],
          ),
          const DesktopPanelLayer(),
          const DesktopContextMenu(),
          // 保持 DesktopPresence 常驻，关闭时按 motion.css:71 走 pop-out（-6px scale .95）。
          Positioned.fill(
            child: DesktopPresence(
              show: commandPaletteOpen,
              pop: true,
              alignment: Alignment.topCenter,
              child: const Stack(children: [DesktopCommandPalette()]),
            ),
          ),
          Positioned.fill(
            child: DesktopPresence(
              show: shortcutsOpen,
              pop: true,
              child: const Stack(children: [DesktopShortcutsSheet()]),
            ),
          ),
        ],
      ),
    );
  }
}

/// 独立细粒度桥接：仅订阅侧栏展开态并注入 [DesktopPageWidthScope]，
/// 避免侧栏收放触发外层 `_Workspace` 重建。
class _DesktopPageWidthBridge extends ConsumerWidget {
  const _DesktopPageWidthBridge({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sidebarSlim = ref.watch(
      desktopShellProvider.select((s) => !s.sidebarExpanded),
    );
    final compactDensity = ref.watch(
      desktopAppearanceProvider.select((a) => a.compact),
    );
    return DesktopPageWidthScope(
      sidebarSlim: sidebarSlim,
      compactDensity: compactDensity,
      child: child,
    );
  }
}

/// 零离屏合成层的绘制门控：当全屏不透明查看器稳态覆盖窗口时跳过底层工作区绘制，
/// 但保持布局、滚动偏移与锚点坐标实时更新，且不在 `BackdropGroup` 外挂载 `OpacityLayer`。
class _DesktopPaintGate extends SingleChildRenderObjectWidget {
  const _DesktopPaintGate({required this.skipPaint, required super.child});

  final bool skipPaint;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderDesktopPaintGate(skipPaint: skipPaint);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderDesktopPaintGate renderObject,
  ) {
    renderObject.skipPaint = skipPaint;
  }
}

class _RenderDesktopPaintGate extends RenderProxyBox {
  _RenderDesktopPaintGate({required bool skipPaint}) : _skipPaint = skipPaint;

  bool _skipPaint;

  set skipPaint(bool value) {
    if (_skipPaint == value) return;
    _skipPaint = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_skipPaint) {
      return;
    }
    super.paint(context, offset);
  }
}

/// 沉浸路由仍属于桌面窗口画布；壁纸层放在页面内容下方，范围切换与常规工作区一致。
