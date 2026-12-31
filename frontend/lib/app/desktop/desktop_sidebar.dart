import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_focus_outline.dart';
import 'package:omninest/app/desktop/widgets/desktop_glass.dart';
import 'package:omninest/app/desktop/widgets/desktop_presence.dart';
import 'package:omninest/app/desktop/widgets/desktop_press.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/core/utils/file_size_formatter.dart';
import 'package:omninest/features/admin/application/admin_console_access_provider.dart';
import 'package:omninest/features/files/file_dashboard.dart';
import 'package:omninest/features/music/music_portal.dart';
import 'package:omninest/features/photos/photo_dashboard.dart';
import 'package:omninest/features/video/video_dashboard.dart';

/// 一级导航条目：路由、图标、快捷键序号。
@immutable
class DesktopNavItem {
  const DesktopNavItem({
    required this.route,
    required this.icon,
    required this.label,
    required this.shortcut,
  });

  final String route;
  final IconData icon;
  final String label;
  final String shortcut;
}

/// 桌面一级导航（样例 `Shell.tsx` 的 `NAV`）。
List<DesktopNavItem> desktopNavItems(AppLocalizations l10n) => [
  DesktopNavItem(
    route: DesktopRoutes.home,
    icon: DesktopIcons.home,
    label: l10n.desktopNavHome,
    shortcut: '1',
  ),
  DesktopNavItem(
    route: DesktopRoutes.movies,
    icon: DesktopIcons.film,
    label: l10n.desktopNavMovies,
    shortcut: '2',
  ),
  DesktopNavItem(
    route: DesktopRoutes.photos,
    icon: DesktopIcons.image,
    label: l10n.desktopNavPhotos,
    shortcut: '3',
  ),
  DesktopNavItem(
    route: DesktopRoutes.music,
    icon: DesktopIcons.music,
    label: l10n.desktopNavMusic,
    shortcut: '4',
  ),
  DesktopNavItem(
    route: DesktopRoutes.reader,
    icon: DesktopIcons.book,
    label: l10n.desktopNavReader,
    shortcut: '5',
  ),
  DesktopNavItem(
    route: DesktopRoutes.files,
    icon: DesktopIcons.folder,
    label: l10n.desktopNavFiles,
    shortcut: '6',
  ),
];

/// 判断某条路由是否属于该导航项：模块的二级页及带查询参数页仍高亮所属空间。
bool desktopNavIsActive(String path, String route) {
  final cleanPath = Uri.tryParse(path)?.path ?? path;
  if (route == '/portal') {
    return cleanPath == '/' || cleanPath == '/portal';
  }
  if (route == DesktopRoutes.movies && cleanPath == '/tablet/movies') {
    return true;
  }
  return cleanPath == route || cleanPath.startsWith('$route/');
}

/// 静谧侧边栏（样例 `quiet.css:25-37, 144-145, 223-243`）：
/// 收放期间图标横坐标完全固定，仅变化容器宽度与文字透明延迟。
class DesktopSidebar extends ConsumerStatefulWidget {
  const DesktopSidebar({required this.path, super.key});

  final String path;

  @override
  ConsumerState<DesktopSidebar> createState() => _DesktopSidebarState();
}

class _DesktopSidebarState extends ConsumerState<DesktopSidebar>
    with TickerProviderStateMixin {
  static const _pinnedOrderPrefsKey = 'desktop.sidebar.pinnedOrder';
  static const _defaultPinnedOrder = <String>['music', 'favorites', 'continue'];

  /// 侧栏 Pinned 条目顺序（支持按住拖拽重排并持久化，对齐原型 `Shell.tsx:178-228`）。
  final List<String> _pinnedOrder = List<String>.from(_defaultPinnedOrder);

  @override
  void initState() {
    super.initState();
    unawaited(_restorePinnedOrder());
  }

  Future<void> _restorePinnedOrder() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_pinnedOrderPrefsKey);
      if (!mounted || saved == null || saved.isEmpty) return;
      final valid = [
        for (final key in saved)
          if (_defaultPinnedOrder.contains(key)) key,
        for (final key in _defaultPinnedOrder)
          if (!saved.contains(key)) key,
      ];
      setState(() {
        _pinnedOrder
          ..clear()
          ..addAll(valid);
      });
    } on Object {
      // 测试或存储插件未就绪时保留默认顺序。
    }
  }

  Future<void> _persistPinnedOrder() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_pinnedOrderPrefsKey, _pinnedOrder);
    } on Object {
      // 忽略持久化失败，不影响当前会话排序。
    }
  }

  /// 侧栏宽度同步控制器（500ms `cubic-bezier(.22,.8,.24,1)`，
  /// 展开与收缩均使用同一缓出曲线，与文字透明控制器同帧起跑）。
  late final AnimationController _widthController = AnimationController(
    vsync: this,
    duration: DesktopMotion.sidebar,
    value: ref.read(desktopShellProvider).sidebarExpanded ? 1 : 0,
  );
  late final Animation<double> _widthAnim = CurvedAnimation(
    parent: _widthController,
    curve: DesktopMotion.ease,
    reverseCurve: DesktopMotion.ease.flipped,
  );

  /// 展开：160ms 延迟 + 220ms 淡入；收起：0ms 延迟 + 140ms 立即淡出（`quiet.css:228-235`）。
  late final AnimationController _labelController = AnimationController(
    vsync: this,
    duration: DesktopMotion.sidebarLabelDelay + DesktopMotion.sidebarLabelIn,
    reverseDuration: DesktopMotion.sidebarLabelOut,
    value: ref.read(desktopShellProvider).sidebarExpanded ? 1 : 0,
  );
  late final Animation<double> _labelOpacity = CurvedAnimation(
    parent: _labelController,
    curve: const Interval(160 / 380, 1.0, curve: Curves.ease),
    reverseCurve: Curves.ease.flipped,
  );
  late bool _lastExpanded = ref.read(desktopShellProvider).sidebarExpanded;

  @override
  void dispose() {
    _widthController.dispose();
    _labelController.dispose();
    super.dispose();
  }

  void _syncSidebarAnimations(BuildContext context, bool expanded) {
    if (_lastExpanded == expanded) {
      return;
    }
    _lastExpanded = expanded;
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations) {
      _widthController.value = expanded ? 1 : 0;
      _labelController.value = expanded ? 1 : 0;
    } else if (expanded) {
      _widthController.forward();
      _labelController.forward();
    } else {
      _widthController.reverse();
      // 若展开尚未度过 160ms 延迟区，文字当前透明度仍为 0，直接归零避免反转曲线瞬间闪现。
      if (_labelController.value <= 160 / 380) {
        _labelController.value = 0;
      } else {
        _labelController.reverse();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final veryNarrow = viewportWidth <= 700;
    final rawExpanded = ref.watch(
      desktopShellProvider.select((s) => s.sidebarExpanded),
    );
    final expanded = !veryNarrow && rawExpanded;
    // 在同一帧同步驱动宽度与文字透明动画，消除 post-frame 晚一拍的脱节感。
    _syncSidebarAnimations(context, expanded);
    final compact = ref.watch(
      desktopAppearanceProvider.select((appearance) => appearance.compact),
    );
    final canAdmin = ref.watch(canAccessAdminConsoleProvider);
    final storage = ref.watch(fileStorageStatsProvider).asData?.value;
    final musicTracksCount = ref.watch(
      musicCenterControllerProvider.select(
        (async) => async.asData?.value.tracks.length,
      ),
    );
    final photoFavCount = ref.watch(
      photoDashboardProvider.select(
        (async) => async.asData?.value.totalFavorites,
      ),
    );
    final continueCount = ref.watch(
      movieDashboardProvider.select(
        (async) => async.asData?.value.continueWatching.length,
      ),
    );
    final expandedWidth = DesktopMetrics.sidebarExpandedWidthFor(viewportWidth);
    // 侧栏收起态固定为 68px（右描边 1px + 两侧 14px 内边距 = 39px 净宽），
    // 与 `_SidebarItem`（11+18+10）及 `_SidebarStorageFooter`（2.5+34+2.5）严丝合缝，
    // 在 2K / 4K 屏及 125%/150% Windows DPI 缩放下同样零溢出且图标横坐标纹丝不动。
    final horizontalPad = veryNarrow ? 10.0 : 14.0;
    final expandedInnerWidth = expandedWidth - horizontalPad * 2;
    final itemHeight =
        compact
            ? DesktopMetrics.navItemHeightCompact
            : viewportWidth >= DesktopMetrics.tier4kBreakpoint
            ? 44.0
            : viewportWidth >= DesktopMetrics.tier2kBreakpoint
            ? 42.0
            : DesktopMetrics.navItemHeight;
    final subItemHeight =
        compact
            ? DesktopMetrics.navItemSubHeightCompact
            : viewportWidth >= DesktopMetrics.tier4kBreakpoint
            ? 38.0
            : viewportWidth >= DesktopMetrics.tier2kBreakpoint
            ? 37.0
            : DesktopMetrics.navItemSubHeight;
    final groupGap = compact ? 3.0 : 7.0;
    final pinnedTopGap = compact ? 24.0 : 40.0;
    final densityDuration = DesktopMotion.of(context, DesktopMotion.soft);

    final backdropActive = DesktopShellScope.isBackdropActive(context);
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final chrome = DesktopChromeGlassStyle.resolve(
      context,
      solidSurface: solidSurface,
      backdropActive: backdropActive,
    );
    // 严格对齐原型 quiet.css:223-243：侧栏自身按 204↔68px 真实收缩，内层 padding 保持
    // 14px，使每个 nav-item 选中/悬停胶囊从 176px 平滑收缩为居中 40×39px 圆角方框
    // （11 + 18 + 11 = 40px），图标位置纹丝不动且右圆角/右边距绝不被裁切。
    final scrollContent = Padding(
      padding: EdgeInsets.fromLTRB(
        horizontalPad,
        veryNarrow ? 27 : 36,
        horizontalPad,
        0,
      ),
      child: CustomScrollView(
        primary: false,
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final item in desktopNavItems(l10n))
                  AnimatedPadding(
                    duration: densityDuration,
                    curve: DesktopMotion.ease,
                    padding: EdgeInsets.only(bottom: groupGap),
                    child: _SidebarItem(
                      icon: item.icon,
                      label: item.label,
                      shortcut: 'Alt ${item.shortcut}',
                      active: desktopNavIsActive(widget.path, item.route),
                      expanded: expanded,
                      labelOpacity: _labelOpacity,
                      expandedInnerWidth: expandedInnerWidth,
                      height: itemHeight,
                      chrome: chrome,
                      onTap: () => desktopGo(context, item.route),
                    ),
                  ),
                if (!veryNarrow) ...[
                  _SidebarSectionLabel(
                    label: l10n.desktopPinned,
                    expanded: expanded,
                    labelOpacity: _labelOpacity,
                    expandedInnerWidth: expandedInnerWidth,
                    topPadding: pinnedTopGap - groupGap,
                    bottomPadding: 13,
                    chrome: chrome,
                  ),
                  for (var index = 0; index < _pinnedOrder.length; index++)
                    Builder(
                      builder: (context) {
                        final keyId = _pinnedOrder[index];
                        final (
                          icon,
                          label,
                          count,
                          route,
                          active,
                        ) = switch (keyId) {
                          'music' => (
                            DesktopIcons.music,
                            l10n.desktopMusicTracks,
                            musicTracksCount,
                            DesktopRoutes.music,
                            false,
                          ),
                          'favorites' => (
                            DesktopIcons.heart,
                            l10n.photosTabFavorites,
                            photoFavCount,
                            '${DesktopRoutes.photos}?section=favorites',
                            widget.path ==
                                '${DesktopRoutes.photos}?section=favorites',
                          ),
                          _ => (
                            DesktopIcons.film,
                            l10n.desktopContinueWatching,
                            continueCount,
                            '${DesktopRoutes.movies}?section=history',
                            widget.path ==
                                '${DesktopRoutes.movies}?section=history',
                          ),
                        };
                        final item = _SidebarItem(
                          icon: icon,
                          label: label,
                          count: count,
                          active: active,
                          expanded: expanded,
                          labelOpacity: _labelOpacity,
                          expandedInnerWidth: expandedInnerWidth,
                          height: subItemHeight,
                          dense: true,
                          chrome: chrome,
                          onTap: () => desktopGo(context, route),
                        );
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 1),
                          child: DragTarget<String>(
                            onWillAcceptWithDetails:
                                (details) => details.data != keyId,
                            onAcceptWithDetails: (details) {
                              final from = _pinnedOrder.indexOf(details.data);
                              final to = _pinnedOrder.indexOf(keyId);
                              if (from < 0 || to < 0 || from == to) {
                                return;
                              }
                              setState(() {
                                final moved = _pinnedOrder.removeAt(from);
                                _pinnedOrder.insert(to, moved);
                              });
                              unawaited(_persistPinnedOrder());
                            },
                            builder:
                                (
                                  context,
                                  candidate,
                                  _,
                                ) => LongPressDraggable<String>(
                                  data: keyId,
                                  feedback: Builder(
                                    builder: (feedbackContext) {
                                      final skin = DesktopSkin.of(
                                        feedbackContext,
                                      );
                                      final solidChrome =
                                          DesktopChromeGlassStyle.resolve(
                                            feedbackContext,
                                            solidSurface: true,
                                            backdropActive: false,
                                          );
                                      return Material(
                                        type: MaterialType.transparency,
                                        child: Container(
                                          width: expandedInnerWidth,
                                          decoration: BoxDecoration(
                                            color: skin.pop,
                                            borderRadius: BorderRadius.circular(
                                              DesktopMetrics.radiusButton,
                                            ),
                                            border: Border.all(
                                              color: skin.line2,
                                            ),
                                            boxShadow: skin.shadow,
                                          ),
                                          child: DesktopSurfaceContext(
                                            onCardSurface: true,
                                            child: _SidebarItem(
                                              icon: icon,
                                              label: label,
                                              count: count,
                                              active: active,
                                              expanded: expanded,
                                              labelOpacity: _labelOpacity,
                                              expandedInnerWidth:
                                                  expandedInnerWidth,
                                              height: subItemHeight,
                                              dense: true,
                                              chrome: solidChrome,
                                              onTap: () {},
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                  childWhenDragging: Opacity(
                                    opacity: 0.35,
                                    alwaysIncludeSemantics: true,
                                    child: item,
                                  ),
                                  child: item,
                                ),
                          ),
                        );
                      },
                    ),
                ],
                const Spacer(),
                if (canAdmin) ...[
                  _SidebarItem(
                    icon: DesktopIcons.server,
                    label: l10n.desktopNavAdmin,
                    active: desktopNavIsActive(
                      widget.path,
                      DesktopRoutes.admin,
                    ),
                    expanded: expanded,
                    labelOpacity: _labelOpacity,
                    expandedInnerWidth: expandedInnerWidth,
                    height: itemHeight,
                    chrome: chrome,
                    onTap: () => desktopGo(context, DesktopRoutes.admin),
                  ),
                  const SizedBox(height: 8),
                ],
                _SidebarItem(
                  icon: DesktopIcons.settings,
                  label: l10n.desktopNavSettings,
                  shortcut: 'Ctrl ,',
                  active: desktopNavIsActive(
                    widget.path,
                    DesktopRoutes.settings,
                  ),
                  expanded: expanded,
                  labelOpacity: _labelOpacity,
                  expandedInnerWidth: expandedInnerWidth,
                  height: itemHeight,
                  chrome: chrome,
                  onTap: () => desktopGo(context, DesktopRoutes.settings),
                ),
                if (!veryNarrow) ...[
                  const SizedBox(height: 16),
                  _StorageCard(
                    expanded: expanded,
                    labelOpacity: _labelOpacity,
                    expandedInnerWidth: expandedInnerWidth,
                    stats: storage,
                    chrome: chrome,
                  ),
                ],
                const SizedBox(height: 100),
              ],
            ),
          ),
        ],
      ),
    );
    final rail = AnimatedBuilder(
      animation: _widthAnim,
      child: RepaintBoundary(child: scrollContent),
      builder: (context, child) {
        final currentWidth =
            veryNarrow
                ? DesktopMetrics.sidebarNarrowWidth
                : ui.lerpDouble(
                  DesktopMetrics.sidebarSlimWidth,
                  expandedWidth,
                  _widthAnim.value,
                )!;
        return SizedBox(
          width: currentWidth,
          child: ClipRect(
            child: Container(
              decoration: BoxDecoration(
                color: chrome.solidColor,
                gradient: chrome.gradient,
                border: Border(right: BorderSide(color: chrome.edgeLine)),
              ),
              child: child,
            ),
          ),
        );
      },
    );
    return !chrome.useGlass
        ? rail
        : DesktopGlassSurface(
          borderRadius: BorderRadius.zero,
          blur: chrome.blur,
          saturation: chrome.saturation,
          child: rail,
        );
  }
}

class _SidebarSectionLabel extends StatelessWidget {
  const _SidebarSectionLabel({
    required this.label,
    required this.expanded,
    required this.labelOpacity,
    required this.expandedInnerWidth,
    required this.topPadding,
    required this.bottomPadding,
    required this.chrome,
  });

  final String label;
  final bool expanded;
  final Animation<double> labelOpacity;
  final double expandedInnerWidth;
  final double topPadding;
  final double bottomPadding;
  final DesktopChromeGlassStyle chrome;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      excluding: !expanded,
      child: AnimatedPadding(
        duration: DesktopMotion.of(context, DesktopMotion.soft),
        curve: DesktopMotion.ease,
        padding: EdgeInsets.fromLTRB(12, topPadding, 0, bottomPadding),
        child: ClipRect(
          child: Align(
            alignment: Alignment.centerLeft,
            heightFactor: 1,
            child: OverflowBox(
              alignment: Alignment.centerLeft,
              fit: OverflowBoxFit.deferToChild,
              minWidth: 0,
              maxWidth: expandedInnerWidth,
              child: FadeTransition(
                opacity: labelOpacity,
                alwaysIncludeSemantics: true,
                child: Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  softWrap: false,
                  style: DesktopType.sidebarEyebrow(chrome.text3),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.expanded,
    required this.labelOpacity,
    required this.expandedInnerWidth,
    required this.height,
    required this.chrome,
    required this.onTap,
    this.shortcut,
    this.count,
    this.dense = false,
  });

  final IconData icon;
  final String label;
  final bool active;
  final bool expanded;
  final Animation<double> labelOpacity;
  final double expandedInnerWidth;
  final double height;
  final DesktopChromeGlassStyle chrome;
  final VoidCallback onTap;
  final String? shortcut;
  final int? count;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final tooltipMessage =
        shortcut != null
            ? '$label ($shortcut)'
            : count != null
            ? '$label ($count)'
            : label;
    final showShortcut =
        shortcut != null && MediaQuery.textScalerOf(context).scale(1) <= 1.3;
    final veryNarrow = MediaQuery.sizeOf(context).width <= 700;
    final leftPad = veryNarrow ? 12.0 : (dense ? 12.0 : 11.0);
    final rightPad = veryNarrow ? 11.0 : (dense ? 11.0 : 10.0);
    final iconSize = dense ? 16.0 : DesktopMetrics.iconMedium;
    final trailingWidth = math.max(
      0.0,
      expandedInnerWidth - 1.0 - leftPad - iconSize,
    );
    final item = Semantics(
      button: true,
      selected: active,
      label: count == null ? label : '$label · $count',
      excludeSemantics: true,
      child: DesktopFocusOutline(
        radius: DesktopMetrics.radiusNav,
        onActivate: onTap,
        child: DesktopPressScale(
          enabled: true,
          scale: 0.975,
          duration: DesktopMotion.fast,
          curve: DesktopMotion.ease,
          child: DesktopHover(
            builder:
                (context, hovered) => GestureDetector(
                  onTap: onTap,
                  behavior: HitTestBehavior.opaque,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(end: hovered ? 1.0 : 0.0),
                    duration: DesktopMotion.of(context, DesktopMotion.fast),
                    curve: DesktopMotion.ease,
                    builder: (context, hoverT, _) {
                      final useLens =
                          active && chrome.activeItemGradient != null;
                      final hasBorder =
                          useLens && chrome.activeItemBorder != null;
                      final bgColor =
                          useLens
                              ? null
                              : active
                              ? chrome.raise2
                              : Color.lerp(
                                chrome.raise.withValues(alpha: 0),
                                chrome.raise,
                                hoverT,
                              )!;
                      final fgColor =
                          active
                              ? chrome.activeItemForeground
                              : Color.lerp(chrome.text2, chrome.text, hoverT)!;
                      final borderWidth = hasBorder ? 1.0 : 0.0;
                      return Container(
                        height: height,
                        // 仅在左侧留白并扣减描边宽度，右侧留白放进 OverflowBox 内部；
                        // 折叠态图标居中且保留 ~9px 裕度，彻底消除高分屏与非整数 DPI 缩放下的 RenderFlex 溢出，
                        // 同时避免引入 LayoutBuilder 触发 SliverFillRemaining 的固有尺寸断言。
                        padding: EdgeInsets.fromLTRB(
                          math.max(0.0, leftPad - borderWidth),
                          0,
                          0,
                          0,
                        ),
                        decoration: BoxDecoration(
                          color: bgColor,
                          gradient: useLens ? chrome.activeItemGradient : null,
                          border:
                              hasBorder
                                  ? Border.all(color: chrome.activeItemBorder!)
                                  : null,
                          borderRadius: BorderRadius.circular(
                            DesktopMetrics.radiusNav,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(icon, size: iconSize, color: fgColor),
                            Expanded(
                              child: ClipRect(
                                child: OverflowBox(
                                  alignment: Alignment.centerLeft,
                                  fit: OverflowBoxFit.deferToChild,
                                  minWidth: 0,
                                  maxWidth: trailingWidth,
                                  child: SizedBox(
                                    width: trailingWidth,
                                    child: FadeTransition(
                                      opacity: labelOpacity,
                                      alwaysIncludeSemantics: true,
                                      child: Padding(
                                        padding: EdgeInsets.fromLTRB(
                                          12,
                                          0,
                                          rightPad,
                                          0,
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                label,
                                                maxLines: 1,
                                                softWrap: false,
                                                overflow: TextOverflow.fade,
                                                style:
                                                    dense
                                                        ? DesktopType.navSub(
                                                          fgColor,
                                                        )
                                                        : DesktopType.navItem(
                                                          fgColor,
                                                        ),
                                              ),
                                            ),
                                            if (showShortcut) ...[
                                              const SizedBox(width: 8),
                                              Opacity(
                                                opacity: 0.8 * hoverT,
                                                alwaysIncludeSemantics: true,
                                                child: DesktopKbd(
                                                  shortcut!,
                                                  compact: true,
                                                  textColor:
                                                      chrome.useGlass
                                                          ? chrome.text3
                                                          : null,
                                                  backgroundColor:
                                                      chrome.useGlass
                                                          ? chrome.raise
                                                          : null,
                                                  borderColor:
                                                      chrome.useGlass
                                                          ? chrome.line2
                                                          : null,
                                                ),
                                              ),
                                            ],
                                            if (count != null) ...[
                                              const SizedBox(width: 8),
                                              Text(
                                                '$count',
                                                style: DesktopType.micro(
                                                  chrome.text3,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
          ),
        ),
      ),
    );
    return Tooltip(
      message: expanded ? '' : tooltipMessage,
      waitDuration: const Duration(milliseconds: 300),
      child: item,
    );
  }
}

/// 静谧存储环（`quiet.css:35-37, 236-238` + `Shell.tsx:184`）：
/// 透明无描边容器，固定 34×34 环形进度，点击进入设置 → 存储页。
class _StorageCard extends StatelessWidget {
  const _StorageCard({
    required this.expanded,
    required this.labelOpacity,
    required this.expandedInnerWidth,
    required this.stats,
    required this.chrome,
  });

  final bool expanded;
  final Animation<double> labelOpacity;
  final double expandedInnerWidth;
  final FileStorageStats? stats;
  final DesktopChromeGlassStyle chrome;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final used = stats == null ? '—' : formatFileSize(stats!.usedBytes);
    final unlimited = stats?.isQuotaUnlimited ?? true;
    final total =
        stats == null || unlimited ? null : formatFileSize(stats!.quotaBytes);
    final ratio = stats == null || unlimited ? 0.0 : stats!.usageRatio;
    final caption =
        stats == null
            ? '—'
            : unlimited
            ? l10n.desktopStorageUnlimited(used)
            : l10n.desktopStorageUsage(used, total!);
    final tip = 'OmniCloud · $caption';
    final percentText = unlimited ? '∞' : '${(ratio * 100).round()}%';
    final trailingWidth = math.max(0.0, expandedInnerWidth - 1.0 - 39.0);

    final card = Semantics(
      button: true,
      label: tip,
      excludeSemantics: true,
      child: DesktopHover(
        builder:
            (context, hovered) => GestureDetector(
              onTap: () => desktopGo(context, DesktopRoutes.settingsStorage),
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: DesktopMotion.of(context, DesktopMotion.fast),
                curve: DesktopMotion.ease,
                // 仅左侧留白 2.5px（2.5 + 34 = 36.5px < 39px），保留 2.5px 右侧裕度防止亚像素溢出，
                // 且不使用 LayoutBuilder 避免触发 SliverFillRemaining 固有尺寸断言。
                padding: const EdgeInsets.fromLTRB(2.5, 8, 0, 8),
                decoration: BoxDecoration(
                  color: hovered ? chrome.raise2 : Colors.transparent,
                  borderRadius: BorderRadius.circular(
                    DesktopMetrics.radiusSearchPill,
                  ),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 34,
                      height: 34,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0, end: ratio),
                        duration: DesktopMotion.of(
                          context,
                          DesktopMotion.ambientFade,
                        ),
                        curve: DesktopMotion.ease,
                        builder:
                            (context, animatedFraction, child) => CustomPaint(
                              painter: _RingPainter(
                                fraction: animatedFraction,
                                track: chrome.line2,
                                value: chrome.accent,
                              ),
                              child: child,
                            ),
                        child: Center(
                          child: Text(
                            percentText,
                            style: DesktopType.quietMicro(chrome.text).copyWith(
                              fontWeight: FontWeight.w600,
                              height: 1.0,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: ClipRect(
                        child: OverflowBox(
                          alignment: Alignment.centerLeft,
                          fit: OverflowBoxFit.deferToChild,
                          minWidth: 0,
                          maxWidth: trailingWidth,
                          child: SizedBox(
                            width: trailingWidth,
                            child: FadeTransition(
                              opacity: labelOpacity,
                              alwaysIncludeSemantics: true,
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  12,
                                  0,
                                  2.5,
                                  0,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'OmniCloud',
                                      maxLines: 1,
                                      softWrap: false,
                                      overflow: TextOverflow.fade,
                                      style: DesktopType.quietCaption(
                                        chrome.text,
                                      ),
                                    ),
                                    Text(
                                      caption,
                                      maxLines: 1,
                                      softWrap: false,
                                      overflow: TextOverflow.fade,
                                      style: DesktopType.quietMicro(
                                        chrome.text3,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ),
    );
    return Tooltip(
      message: expanded ? '' : tip,
      waitDuration: const Duration(milliseconds: 300),
      child: card,
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.fraction,
    required this.track,
    required this.value,
  });

  final double fraction;
  final Color track;
  final Color value;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) / 2 - 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final base =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..color = track;
    canvas.drawArc(rect, 0, math.pi * 2, false, base);
    if (fraction <= 0) {
      return;
    }
    final progress =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round
          ..color = value;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * fraction.clamp(0.0, 1.0),
      false,
      progress,
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.fraction != fraction ||
      oldDelegate.track != track ||
      oldDelegate.value != value;
}
