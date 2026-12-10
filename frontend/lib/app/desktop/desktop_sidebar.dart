import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
import 'package:omninest/features/backdrop/backdrop_ui.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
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

/// 判断某条路由是否属于该导航项：模块的二级页仍高亮所属空间。
bool desktopNavIsActive(String path, String route) {
  if (route == '/portal') {
    return path == '/' || path == '/portal';
  }
  return path == route || path.startsWith('$route/');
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
    with SingleTickerProviderStateMixin {
  /// 展开：160ms 延迟 + 220ms 淡入；收起：140ms 立即淡出（`quiet.css:228-235`）。
  late final AnimationController _labelController = AnimationController(
    vsync: this,
    duration: DesktopMotion.sidebarLabelDelay + DesktopMotion.sidebarLabelIn,
    reverseDuration: DesktopMotion.sidebarLabelOut,
    value: ref.read(desktopShellProvider).sidebarExpanded ? 1 : 0,
  );
  late final Animation<double> _labelOpacity = CurvedAnimation(
    parent: _labelController,
    curve: const Interval(160 / 380, 1.0, curve: Curves.ease),
    reverseCurve: Curves.ease,
  );
  bool? _lastExpanded;

  @override
  void dispose() {
    _labelController.dispose();
    super.dispose();
  }

  void _syncLabelAnimation(BuildContext context, bool expanded) {
    if (_lastExpanded == expanded) {
      return;
    }
    _lastExpanded = expanded;
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations) {
      _labelController.value = expanded ? 1 : 0;
    } else if (expanded) {
      _labelController.forward();
    } else {
      _labelController.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final veryNarrow = viewportWidth <= 700;
    final mediumWidth = viewportWidth <= 1180;
    final rawExpanded = ref.watch(
      desktopShellProvider.select((s) => s.sidebarExpanded),
    );
    final expanded = !veryNarrow && rawExpanded;
    if (_lastExpanded != expanded) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _syncLabelAnimation(context, expanded);
        }
      });
    }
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
    final expandedWidth =
        mediumWidth
            ? DesktopMetrics.sidebarMediumWidth
            : compact
            ? DesktopMetrics.sidebarMediumWidth
            : DesktopMetrics.sidebarWidth;
    final targetWidth =
        veryNarrow
            ? DesktopMetrics.sidebarNarrowWidth
            : expanded
            ? expandedWidth
            : DesktopMetrics.sidebarSlimWidth;
    final horizontalPad = veryNarrow ? 10.0 : 14.0;
    final innerWidth = expandedWidth - 28.0;
    final itemHeight =
        compact
            ? DesktopMetrics.navItemHeightCompact
            : DesktopMetrics.navItemHeight;
    final subItemHeight =
        compact
            ? DesktopMetrics.navItemSubHeightCompact
            : DesktopMetrics.navItemSubHeight;
    final groupGap = compact ? 3.0 : 7.0;
    final pinnedTopGap = compact ? 24.0 : 40.0;
    final densityDuration = DesktopMotion.of(context, DesktopMotion.soft);

    final backdropActive = ref.watch(
      appBackdropControllerProvider.select(
        (async) => async.asData?.value.hasActiveBackdrop ?? false,
      ),
    );
    final solidSurface = LowPerfScope.isSolidSurface(context);
    // 宽度单独做 AnimatedContainer；背景色/描边由内层 Container 直读
    // AnimatedTheme 的 skin，消除深浅切换时侧栏滞后 1s+ 发黑/发白的撕裂感。
    final rail = AnimatedContainer(
      duration: DesktopMotion.of(context, DesktopMotion.sidebar),
      curve: DesktopMotion.ease,
      width: targetWidth,
      child: ClipRect(
        child: Container(
          decoration: BoxDecoration(
            color: skin.shellChromeSurfaceFor(
              solid: solidSurface,
              backdropActive: backdropActive,
            ),
            border: Border(right: BorderSide(color: skin.line)),
          ),
          child: OverflowBox(
            alignment: Alignment.centerLeft,
            minWidth: innerWidth + horizontalPad * 2,
            maxWidth: innerWidth + horizontalPad * 2,
            child: RepaintBoundary(
              child: AnimatedContainer(
                duration: DesktopMotion.of(context, DesktopMotion.sidebar),
                curve: DesktopMotion.ease,
                width: innerWidth + horizontalPad * 2,
                child: Padding(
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
                            if (!veryNarrow)
                              _SidebarSectionLabel(
                                label: l10n.desktopSidebarWorkspace,
                                expanded: expanded,
                                labelOpacity: _labelOpacity,
                                topPadding: 0,
                                bottomPadding: 13,
                              ),
                            for (final item in desktopNavItems(l10n))
                              AnimatedPadding(
                                duration: densityDuration,
                                curve: DesktopMotion.ease,
                                padding: EdgeInsets.only(bottom: groupGap),
                                child: _SidebarItem(
                                  icon: item.icon,
                                  label: item.label,
                                  shortcut: 'Alt ${item.shortcut}',
                                  active: desktopNavIsActive(
                                    widget.path,
                                    item.route,
                                  ),
                                  expanded: expanded,
                                  labelOpacity: _labelOpacity,
                                  height: itemHeight,
                                  onTap: () => desktopGo(context, item.route),
                                ),
                              ),
                            if (!veryNarrow) ...[
                              _SidebarSectionLabel(
                                label: l10n.desktopPinned,
                                expanded: expanded,
                                labelOpacity: _labelOpacity,
                                topPadding: pinnedTopGap - groupGap,
                                bottomPadding: 7,
                              ),
                              _SidebarItem(
                                icon: DesktopIcons.music,
                                label: l10n.desktopMusicTracks,
                                count: musicTracksCount,
                                active: false,
                                expanded: expanded,
                                labelOpacity: _labelOpacity,
                                height: subItemHeight,
                                dense: true,
                                onTap:
                                    () =>
                                        desktopGo(context, DesktopRoutes.music),
                              ),
                              const SizedBox(height: 1),
                              _SidebarItem(
                                icon: DesktopIcons.heart,
                                label: l10n.photosTabFavorites,
                                count: photoFavCount,
                                active:
                                    widget.path ==
                                    '${DesktopRoutes.photos}?section=favorites',
                                expanded: expanded,
                                labelOpacity: _labelOpacity,
                                height: subItemHeight,
                                dense: true,
                                onTap:
                                    () => desktopGo(
                                      context,
                                      '${DesktopRoutes.photos}?section=favorites',
                                    ),
                              ),
                              const SizedBox(height: 1),
                              _SidebarItem(
                                icon: DesktopIcons.film,
                                label: l10n.desktopContinueWatching,
                                count: continueCount,
                                active:
                                    widget.path ==
                                    '${DesktopRoutes.movies}?section=history',
                                expanded: expanded,
                                labelOpacity: _labelOpacity,
                                height: subItemHeight,
                                dense: true,
                                onTap:
                                    () => desktopGo(
                                      context,
                                      '${DesktopRoutes.movies}?section=history',
                                    ),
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
                                height: itemHeight,
                                onTap:
                                    () =>
                                        desktopGo(context, DesktopRoutes.admin),
                              ),
                              const SizedBox(height: 6),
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
                              height: itemHeight,
                              onTap:
                                  () => desktopGo(
                                    context,
                                    DesktopRoutes.settings,
                                  ),
                            ),
                            if (!veryNarrow) ...[
                              const SizedBox(height: 8),
                              _StorageCard(
                                expanded: expanded,
                                labelOpacity: _labelOpacity,
                                stats: storage,
                              ),
                            ],
                            const SizedBox(height: 100),
                          ],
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
    );
    return (solidSurface || !backdropActive)
        ? rail
        : DesktopGlassSurface(
          borderRadius: BorderRadius.zero,
          blur: 26,
          saturation: 1.4,
          child: rail,
        );
  }
}

class _SidebarSectionLabel extends StatelessWidget {
  const _SidebarSectionLabel({
    required this.label,
    required this.expanded,
    required this.labelOpacity,
    required this.topPadding,
    required this.bottomPadding,
  });

  final String label;
  final bool expanded;
  final Animation<double> labelOpacity;
  final double topPadding;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return ExcludeSemantics(
      excluding: !expanded,
      child: FadeTransition(
        opacity: labelOpacity,
        alwaysIncludeSemantics: true,
        child: AnimatedPadding(
          duration: DesktopMotion.of(context, DesktopMotion.soft),
          curve: DesktopMotion.ease,
          padding: EdgeInsets.fromLTRB(12, topPadding, 0, bottomPadding),
          child: Text(
            label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.clip,
            softWrap: false,
            style: DesktopType.sidebarEyebrow(skin.text3),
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
    required this.height,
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
  final double height;
  final VoidCallback onTap;
  final String? shortcut;
  final int? count;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final tooltipMessage =
        shortcut != null
            ? '$label ($shortcut)'
            : count != null
            ? '$label ($count)'
            : label;
    final showShortcut =
        shortcut != null && MediaQuery.textScalerOf(context).scale(1) <= 1.3;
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
                      final bgColor =
                          active
                              ? skin.raise2
                              : Color.lerp(
                                Colors.transparent,
                                skin.raise,
                                hoverT,
                              )!;
                      final iconColor =
                          active
                              ? skin.accent
                              : Color.lerp(skin.text2, skin.text, hoverT)!;
                      return AnimatedContainer(
                        duration: DesktopMotion.of(context, DesktopMotion.soft),
                        curve: DesktopMotion.ease,
                        height: height,
                        // 样例 `quiet.css:225-226`：展开与折叠采用完全相同的左内边距，确保图标纹丝不动。
                        padding: EdgeInsets.fromLTRB(dense ? 12 : 11, 0, 11, 0),
                        decoration: BoxDecoration(
                          color: bgColor,
                          borderRadius: BorderRadius.circular(
                            DesktopMetrics.radiusNav,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              icon,
                              size: dense ? 16 : DesktopMetrics.iconMedium,
                              color: iconColor,
                            ),
                            Expanded(
                              child: FadeTransition(
                                opacity: labelOpacity,
                                alwaysIncludeSemantics: true,
                                child: Padding(
                                  padding: const EdgeInsets.only(left: 12),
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
                                                    active
                                                        ? skin.accent
                                                        : hovered
                                                        ? skin.text
                                                        : skin.text2,
                                                  )
                                                  : DesktopType.navItem(
                                                    active
                                                        ? skin.accent
                                                        : hovered
                                                        ? skin.text
                                                        : skin.text2,
                                                  ),
                                        ),
                                      ),
                                      if (showShortcut) ...[
                                        const SizedBox(width: 8),
                                        Opacity(
                                          opacity: hovered ? 0.8 : 0,
                                          alwaysIncludeSemantics: true,
                                          child: DesktopKbd(shortcut!),
                                        ),
                                      ],
                                      if (count != null) ...[
                                        const SizedBox(width: 8),
                                        Text(
                                          '$count',
                                          style: DesktopType.micro(skin.text3),
                                        ),
                                      ],
                                    ],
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
    required this.stats,
  });

  final bool expanded;
  final Animation<double> labelOpacity;
  final FileStorageStats? stats;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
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

    final card = Semantics(
      button: true,
      label: tip,
      excludeSemantics: true,
      child: DesktopHover(
        builder:
            (context, hovered) => GestureDetector(
              onTap: () => desktopGo(context, DesktopRoutes.settingsStorage),
              behavior: HitTestBehavior.opaque,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
                decoration: BoxDecoration(
                  color: hovered ? skin.raise2 : Colors.transparent,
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
                                track: skin.raise3,
                                value: skin.accent,
                              ),
                              child: child,
                            ),
                        child: Center(
                          child: Text(
                            percentText,
                            style: DesktopType.quietMicro(skin.text).copyWith(
                              fontWeight: FontWeight.w600,
                              height: 1.0,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: FadeTransition(
                        opacity: labelOpacity,
                        alwaysIncludeSemantics: true,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'OmniCloud',
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.fade,
                                style: DesktopType.quietCaption(skin.text),
                              ),
                              Text(
                                caption,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.fade,
                                style: DesktopType.quietMicro(skin.text3),
                              ),
                            ],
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
