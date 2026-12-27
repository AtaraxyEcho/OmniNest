import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:omninest/core/search/scoped_search_source.dart';

export 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';

/// 顶栏前进/后退的历史栈。
///
/// go_router 只暴露 pop，没有「前进」；样例的顶栏两个方向都要能用，
/// 因此壳层自己记一条路径栈：外部导航追加，按钮导航只移动游标，
/// 用 [_programmatic] 抑制回写，避免 go 触发的路由回调再追加一次。
@immutable
class DesktopHistory {
  const DesktopHistory({this.entries = const <String>[], this.cursor = -1});

  final List<String> entries;
  final int cursor;

  bool get canGoBack => cursor > 0;
  bool get canGoForward => cursor >= 0 && cursor < entries.length - 1;
}

final desktopHistoryProvider =
    NotifierProvider<DesktopHistoryController, DesktopHistory>(
      DesktopHistoryController.new,
    );

class DesktopHistoryController extends Notifier<DesktopHistory> {
  static const int _maxEntries = 100;
  bool _programmatic = false;

  @override
  DesktopHistory build() => const DesktopHistory();

  void record(String path) {
    if (_programmatic) {
      _programmatic = false;
      return;
    }
    final current = state;
    if (current.cursor >= 0 && current.entries[current.cursor] == path) {
      return;
    }
    var kept = current.entries.take(current.cursor + 1).toList()..add(path);
    if (kept.length > _maxEntries) {
      kept = kept.sublist(kept.length - _maxEntries);
    }
    state = DesktopHistory(entries: kept, cursor: kept.length - 1);
  }

  String? back() {
    if (!state.canGoBack) {
      return null;
    }
    final next = state.cursor - 1;
    _programmatic = true;
    state = DesktopHistory(entries: state.entries, cursor: next);
    return state.entries[next];
  }

  String? forward() {
    if (!state.canGoForward) {
      return null;
    }
    final next = state.cursor + 1;
    _programmatic = true;
    state = DesktopHistory(entries: state.entries, cursor: next);
    return state.entries[next];
  }
}

/// 详情坞的动作：由推入详情的模块提供，坞负责渲染并传入当前活跃的 context 与 ref。
@immutable
class DesktopDetailAction {
  const DesktopDetailAction({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.danger = false,
  });

  final String label;
  final IconData icon;
  final void Function(BuildContext context, WidgetRef ref) onPressed;
  final bool danger;
}

/// 详情坞的内容契约。
///
/// 坞不认识影视/音乐/图书/文件的领域类型：模块把自己的对象翻译成这份
/// 视图模型再推入，壳层因此不需要跨模块 import，也不会随领域模型演进碎裂。
@immutable
class DesktopDetailData {
  const DesktopDetailData({
    required this.kind,
    required this.title,
    this.id,
    this.subtitle,
    this.imageUrl,
    this.thumbnailUrl,
    this.thumbnailHeaders,
    this.isFolder = false,
    this.fallbackIcon,
    this.badge,
    this.about,
    this.facts = const <MapEntry<String, String>>[],
    this.factsLabel,
    this.chips = const <String>[],
    this.chipsLabel,
    this.progress,
    this.primary,
    this.secondary,
    this.extraActions = const <DesktopDetailAction>[],
    this.squareArt = false,
    this.paperCover,
    this.customPreview,
    this.extraSection,
  });

  final String kind;
  final String title;
  final String? id;
  final String? subtitle;
  final String? imageUrl;
  final String? thumbnailUrl;
  final Map<String, String>? thumbnailHeaders;
  final bool isFolder;
  final IconData? fallbackIcon;
  final String? badge;
  final String? about;
  final List<MapEntry<String, String>> facts;
  final String? factsLabel;
  final List<String> chips;
  final String? chipsLabel;
  final double? progress;
  final DesktopDetailAction? primary;
  final DesktopDetailAction? secondary;
  final List<DesktopDetailAction> extraActions;

  /// 方形封面（音轨/图书）与 16:10 横图（影视）的分叉。
  final bool squareArt;

  /// 无封面图书的纸封底色与文字色。
  final ({Color tone, Color ink})? paperCover;

  /// 可选的自定义预览组件（例如带鉴权或本地类型图标的文件缩略图）。
  final Widget? customPreview;

  /// 可选的扩展区块（例如文件共享状态与历史版本、照片标签等）。
  final Widget? extraSection;

  String get effectiveId => id ?? '$kind:$title';

  String? get effectivePreviewUrl {
    final thumb = thumbnailUrl?.trim();
    if (thumb != null && thumb.isNotEmpty) {
      return thumb;
    }
    final image = imageUrl?.trim();
    if (image != null && image.isNotEmpty) {
      return image;
    }
    return null;
  }
}

/// 右键菜单项。
@immutable
class DesktopMenuItem {
  const DesktopMenuItem({
    this.label,
    this.icon,
    this.shortcut,
    this.onPressed,
    this.danger = false,
    this.disabled = false,
    this.separator = false,
  });

  const DesktopMenuItem.separator()
    : label = null,
      icon = null,
      shortcut = null,
      onPressed = null,
      danger = false,
      disabled = false,
      separator = true;

  final String? label;
  final IconData? icon;
  final String? shortcut;
  final VoidCallback? onPressed;
  final bool danger;
  final bool disabled;
  final bool separator;
}

@immutable
class DesktopMenuRequest {
  const DesktopMenuRequest({required this.position, required this.items});

  final Offset position;
  final List<DesktopMenuItem> items;
}

enum DesktopDockTab { details, queue }

/// 顶栏浮层的互斥槽位：样例里三个面板任意时刻只开一个。
enum DesktopPanel { none, account, notifications, tasks }

@immutable
class DesktopShellState {
  const DesktopShellState({
    this.sidebarExpanded = true,
    this.dockOpen = false,
    this.dockTab = DesktopDockTab.details,
    this.detail,
    this.panel = DesktopPanel.none,
    this.commandPaletteOpen = false,
    this.commandPaletteScope,
    this.shortcutsOpen = false,
    this.menu,
  });

  final bool sidebarExpanded;
  final bool dockOpen;
  final DesktopDockTab dockTab;
  final DesktopDetailData? detail;
  final DesktopPanel panel;
  final bool commandPaletteOpen;
  final ScopedSearchId? commandPaletteScope;
  final bool shortcutsOpen;
  final DesktopMenuRequest? menu;

  DesktopShellState copyWith({
    bool? sidebarExpanded,
    bool? dockOpen,
    DesktopDockTab? dockTab,
    Object? detail = _sentinel,
    DesktopPanel? panel,
    bool? commandPaletteOpen,
    Object? commandPaletteScope = _sentinel,
    bool? shortcutsOpen,
    Object? menu = _sentinel,
  }) {
    return DesktopShellState(
      sidebarExpanded: sidebarExpanded ?? this.sidebarExpanded,
      dockOpen: dockOpen ?? this.dockOpen,
      dockTab: dockTab ?? this.dockTab,
      detail:
          identical(detail, _sentinel)
              ? this.detail
              : detail as DesktopDetailData?,
      panel: panel ?? this.panel,
      commandPaletteOpen: commandPaletteOpen ?? this.commandPaletteOpen,
      commandPaletteScope:
          identical(commandPaletteScope, _sentinel)
              ? this.commandPaletteScope
              : commandPaletteScope as ScopedSearchId?,
      shortcutsOpen: shortcutsOpen ?? this.shortcutsOpen,
      menu:
          identical(menu, _sentinel) ? this.menu : menu as DesktopMenuRequest?,
    );
  }

  static const Object _sentinel = Object();
}

final desktopShellProvider =
    NotifierProvider<DesktopShellController, DesktopShellState>(
      DesktopShellController.new,
    );

class DesktopShellController extends Notifier<DesktopShellState> {
  @override
  DesktopShellState build() => const DesktopShellState();

  void toggleSidebar() =>
      state = state.copyWith(sidebarExpanded: !state.sidebarExpanded);

  void setSidebarExpanded(bool expanded) {
    if (state.sidebarExpanded == expanded) {
      return;
    }
    state = state.copyWith(sidebarExpanded: expanded);
  }

  void toggleDock() =>
      state = state.copyWith(
        dockOpen: !state.dockOpen,
        panel: DesktopPanel.none,
      );

  void setDock(bool open) => state = state.copyWith(dockOpen: open);

  void setDockTab(DesktopDockTab tab) =>
      state = state.copyWith(dockTab: tab, dockOpen: true);

  void showDetail(DesktopDetailData detail) =>
      state = state.copyWith(
        detail: detail,
        dockOpen: true,
        dockTab: DesktopDockTab.details,
        panel: DesktopPanel.none,
      );

  /// 仅更新当前详情数据，不强弹 Dock；当 Dock 已展开时可实时联动刷新。
  void selectDetail(DesktopDetailData? detail) =>
      state = state.copyWith(detail: detail);

  /// 清空当前详情数据（切主路由时调用，防止跨模块残留）。
  void clearDetail() => state = state.copyWith(detail: null);

  void togglePanel(DesktopPanel panel) =>
      state = state.copyWith(
        panel: state.panel == panel ? DesktopPanel.none : panel,
      );

  void setPanel(DesktopPanel panel) => state = state.copyWith(panel: panel);

  void toggleCommandPalette() {
    final nextOpen = !state.commandPaletteOpen;
    state = state.copyWith(
      commandPaletteOpen: nextOpen,
      commandPaletteScope: null,
      shortcutsOpen: nextOpen ? false : state.shortcutsOpen,
      panel: DesktopPanel.none,
      menu: null,
    );
  }

  void setCommandPalette(bool open, {ScopedSearchId? initialScope}) =>
      state = state.copyWith(
        commandPaletteOpen: open,
        commandPaletteScope: open ? initialScope : null,
        shortcutsOpen: open ? false : state.shortcutsOpen,
      );

  void setShortcuts(bool open) =>
      state = state.copyWith(
        shortcutsOpen: open,
        commandPaletteOpen: open ? false : state.commandPaletteOpen,
      );

  void openMenu(Offset position, List<DesktopMenuItem> items) =>
      state = state.copyWith(
        menu: DesktopMenuRequest(position: position, items: items),
        panel: DesktopPanel.none,
      );

  void closeMenu() => state = state.copyWith(menu: null);

  /// Esc 的逐层收束（严格匹配视觉层叠顺序）：菜单 → 快捷键 → 命令面板 → 顶栏浮层 → 详情坞。
  bool dismissTopLayer() {
    if (state.menu != null) {
      closeMenu();
      return true;
    }
    if (state.shortcutsOpen) {
      setShortcuts(false);
      return true;
    }
    if (state.commandPaletteOpen) {
      setCommandPalette(false);
      return true;
    }
    if (state.panel != DesktopPanel.none) {
      setPanel(DesktopPanel.none);
      return true;
    }
    if (state.dockOpen) {
      setDock(false);
      return true;
    }
    return false;
  }
}
