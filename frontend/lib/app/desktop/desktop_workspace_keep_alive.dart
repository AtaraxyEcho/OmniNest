import 'package:material_ui/material_ui.dart';

/// 桌面工作区保活模块构造器。
///
/// [uri] 为最近一次导航到该模块时的完整路由地址；
/// [sectionToken] 仅在携带显式 `?section=` 查询参数切入时递增，
/// 便于已保活页面区分「显式切分区」与「普通返回恢复现场」。
typedef DesktopKeepAliveBuilder =
    Widget Function(BuildContext context, Uri uri, int sectionToken);

/// 标识当前子树是否处于桌面工作区前台活跃态。
///
/// 保活但处于 `Offstage` 的页面仍挂载在树中；全局硬件键盘监听器可通过
/// [isActive]（使用非订阅式查找，可在事件回调中安全调用）避免拦截快捷键。
class DesktopWorkspaceActiveScope extends InheritedWidget {
  const DesktopWorkspaceActiveScope({
    required this.active,
    required super.child,
    super.key,
  });

  final bool active;

  /// 事件回调中安全读取当前子树是否活跃；无宿主作用域时默认视为活跃。
  static bool isActive(BuildContext context) {
    final scope =
        context.getInheritedWidgetOfExactType<DesktopWorkspaceActiveScope>();
    return scope?.active ?? true;
  }

  @override
  bool updateShouldNotify(DesktopWorkspaceActiveScope oldWidget) =>
      oldWidget.active != active;
}

/// 声明当前桌面工作区已接管哪些一级路由的保活槽位。
class DesktopWorkspaceKeepAliveScope extends InheritedWidget {
  const DesktopWorkspaceKeepAliveScope({
    required this.hostedPaths,
    required super.child,
    super.key,
  });

  final Set<String> hostedPaths;

  static bool isHosted(BuildContext context, String routePath) {
    final scope =
        context
            .dependOnInheritedWidgetOfExactType<
              DesktopWorkspaceKeepAliveScope
            >();
    return scope?.hostedPaths.contains(routePath) ?? false;
  }

  @override
  bool updateShouldNotify(DesktopWorkspaceKeepAliveScope oldWidget) =>
      oldWidget.hostedPaths.length != hostedPaths.length ||
      !oldWidget.hostedPaths.containsAll(hostedPaths);
}

/// 路由表内供桌面保活模块使用的轻量占位锚点。
///
/// 当外层存在接管该路径的 [DesktopWorkspaceKeepAliveHost] 时渲染零尺寸占位，
/// 由宿主槽位承载真实页面实例；在无桌面工作区壳层（例如单测或窄屏降级）下
/// 自动回退为 [fallback]，确保页面始终可独立渲染。
class DesktopWorkspaceKeepAliveAnchor extends StatelessWidget {
  const DesktopWorkspaceKeepAliveAnchor({
    required this.routePath,
    required this.fallback,
    super.key,
  });

  final String routePath;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    if (DesktopWorkspaceKeepAliveScope.isHosted(context, routePath)) {
      return const SizedBox.shrink();
    }
    return fallback;
  }
}

/// 桌面工作区独立模块（`/music`、`/photos`）懒挂载保活宿主。
///
/// 移动端需要 `context.push('/music')` / `context.push('/photos')`，因此两页无法
/// 直接迁入 `StatefulShellRoute`（否则会触发 GoRouter 重复页面键断言）。
/// 桌面端通过侧栏与门户使用 `go` 切页，在此宿主内以恒定树深
/// (`IgnorePointer -> ExcludeSemantics -> Offstage -> TickerMode -> RepaintBoundary`)
/// 懒挂载并保活访问过的模块，实现二次切回零冷重建、零滚动/标签态丢失，
/// 同时在休眠态暂停全部 Ticker、屏蔽语义与硬件快捷键，并在账号切换时彻底重置。
class DesktopWorkspaceKeepAliveHost extends StatefulWidget {
  const DesktopWorkspaceKeepAliveHost({
    required this.path,
    required this.sessionEpoch,
    required this.builders,
    required this.child,
    super.key,
  });

  final String path;
  final int sessionEpoch;
  final Map<String, DesktopKeepAliveBuilder> builders;
  final Widget child;

  @override
  State<DesktopWorkspaceKeepAliveHost> createState() =>
      _DesktopWorkspaceKeepAliveHostState();
}

class _DesktopWorkspaceKeepAliveHostState
    extends State<DesktopWorkspaceKeepAliveHost> {
  final Set<String> _mountedPaths = <String>{};
  final Map<String, Uri> _slotUris = <String, Uri>{};
  final Map<String, int> _slotTokens = <String, int>{};
  int _sessionVersion = 0;
  String? _lastHandledLocation;

  @override
  void initState() {
    super.initState();
    _syncActiveLocation(widget.path);
  }

  @override
  void didUpdateWidget(covariant DesktopWorkspaceKeepAliveHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.sessionEpoch != oldWidget.sessionEpoch) {
      _mountedPaths.clear();
      _slotUris.clear();
      _slotTokens.clear();
      _lastHandledLocation = null;
      _sessionVersion++;
    }
    if (widget.builders != oldWidget.builders) {
      _mountedPaths.removeWhere((path) => !widget.builders.containsKey(path));
    }
    _syncActiveLocation(widget.path);
  }

  void _syncActiveLocation(String location) {
    if (_lastHandledLocation == location) {
      return;
    }
    _lastHandledLocation = location;
    final uri = Uri.tryParse(location) ?? Uri(path: location.split('?').first);
    final routePath = uri.path;
    if (!widget.builders.containsKey(routePath)) {
      return;
    }
    final alreadyMounted = _mountedPaths.contains(routePath);
    _mountedPaths.add(routePath);
    _slotUris[routePath] = uri;
    final section = uri.queryParameters['section'];
    if (alreadyMounted && section != null && section.isNotEmpty) {
      _slotTokens[routePath] = (_slotTokens[routePath] ?? 0) + 1;
    } else {
      _slotTokens.putIfAbsent(routePath, () => 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.builders.isEmpty) {
      return widget.child;
    }
    final uri =
        Uri.tryParse(widget.path) ?? Uri(path: widget.path.split('?').first);
    final activeKeepAlivePath =
        widget.builders.containsKey(uri.path) ? uri.path : null;
    final navigatorActive = activeKeepAlivePath == null;

    return DesktopWorkspaceKeepAliveScope(
      hostedPaths: widget.builders.keys.toSet(),
      child: Semantics(
        explicitChildNodes: true,
        child: Stack(
          fit: StackFit.expand,
          children: [
            IgnorePointer(
              ignoring: !navigatorActive,
              child: ExcludeSemantics(
                excluding: !navigatorActive,
                child: Offstage(
                  offstage: !navigatorActive,
                  child: TickerMode(
                    enabled: navigatorActive,
                    child: DesktopWorkspaceActiveScope(
                      active: navigatorActive,
                      child: widget.child,
                    ),
                  ),
                ),
              ),
            ),
            for (final entry in widget.builders.entries)
              if (_mountedPaths.contains(entry.key))
                _DesktopKeepAliveSlot(
                  key: ValueKey<String>(
                    'desktop-keepalive:$_sessionVersion:${entry.key}',
                  ),
                  active: activeKeepAlivePath == entry.key,
                  child: entry.value(
                    context,
                    _slotUris[entry.key] ?? Uri(path: entry.key),
                    _slotTokens[entry.key] ?? 0,
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _DesktopKeepAliveSlot extends StatelessWidget {
  const _DesktopKeepAliveSlot({
    required this.active,
    required this.child,
    super.key,
  });

  final bool active;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !active,
      child: ExcludeSemantics(
        excluding: !active,
        child: Offstage(
          offstage: !active,
          child: TickerMode(
            enabled: active,
            child: DesktopWorkspaceActiveScope(
              active: active,
              child: RepaintBoundary(child: child),
            ),
          ),
        ),
      ),
    );
  }
}
