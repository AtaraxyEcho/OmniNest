import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:omninest/app/appearance/application/appearance_controller.dart';
import 'package:omninest/app/desktop/desktop_brand.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_glass.dart';
import 'package:omninest/app/desktop/widgets/desktop_popovers.dart';
import 'package:omninest/app/desktop/widgets/desktop_presence.dart';
import 'package:omninest/app/desktop/widgets/desktop_window_controls.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/core/window/window_chrome_controller.dart';
import 'package:omninest/features/notifications/application/notification_controller.dart';
import 'package:omninest/features/files/application/media_import_queue_controller.dart';
import 'package:omninest/features/tasks/application/task_controller.dart';

/// 样例 `.avatar` 的第二停色：`color-mix(in oklab, accent 45%, #6b4a8a)` 的基色。
const Color _avatarSecond = Color(0xFF6B4A8A);

/// 桌面标题栏（样例 `.titlebar`）：46px 高，三栏网格
/// 「品牌与导航 / 搜索胶囊 / 状态与账户」。
class DesktopTitleBar extends ConsumerWidget {
  const DesktopTitleBar({required this.path, super.key});

  final String path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final activePanel = ref.watch(desktopShellProvider.select((s) => s.panel));
    final isFullscreen = ref.watch(
      windowChromeControllerProvider.select((s) => s.isFullscreen),
    );
    final isMacOS = defaultTargetPlatform == TargetPlatform.macOS;
    final history = ref.watch(desktopHistoryProvider);
    final shellController = ref.read(desktopShellProvider.notifier);
    final historyController = ref.read(desktopHistoryProvider.notifier);
    final unread = ref.watch(unreadCountProvider);
    final tasks = ref.watch(activeTaskSummaryProvider).asData?.value;
    final mediaImports = ref.watch(mediaImportQueueProvider);
    final running =
        (tasks?.activeCount ?? 0) +
        mediaImports.where((task) => task.isActive).length;
    final themeMode = ref.watch(appearanceControllerProvider);
    final isDark =
        themeMode == ThemeMode.dark ||
        (themeMode == ThemeMode.system &&
            MediaQuery.platformBrightnessOf(context) == Brightness.dark);

    final viewportWidth = MediaQuery.sizeOf(context).width;
    final veryNarrow = viewportWidth <= 700;
    final mediumNarrow = viewportWidth <= 950;
    final barHeight = DesktopMetrics.titleBarHeightFor(viewportWidth);
    final leftPad =
        isMacOS ? (isFullscreen ? 16.0 : 76.0) : (veryNarrow ? 16.0 : 26.0);

    final backdropActive = DesktopShellScope.isBackdropActive(context);
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final chrome = DesktopChromeGlassStyle.resolve(
      context,
      solidSurface: solidSurface,
      backdropActive: backdropActive,
    );
    final searchMinWidth =
        viewportWidth >= DesktopMetrics.tier4kBreakpoint
            ? 360.0
            : viewportWidth >= DesktopMetrics.tier2kBreakpoint
            ? 320.0
            : 240.0;
    final searchMaxWidth =
        viewportWidth >= DesktopMetrics.tier4kBreakpoint
            ? 580.0
            : viewportWidth >= DesktopMetrics.tier2kBreakpoint
            ? 520.0
            : 420.0;
    final searchHeight =
        viewportWidth >= DesktopMetrics.tier4kBreakpoint
            ? 38.0
            : viewportWidth >= DesktopMetrics.tier2kBreakpoint
            ? 36.0
            : 33.0;
    final bar = Container(
      height: barHeight,
      decoration: BoxDecoration(
        color: chrome.solidColor,
        gradient: chrome.gradient,
        border: Border(bottom: BorderSide(color: chrome.edgeLine)),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 独立底层拖拽区：空白区支持拖拽移动与双击最大化，兄弟层按钮不再参与双击竞争。
          const DesktopWindowDragRegion(
            behavior: HitTestBehavior.translucent,
            child: SizedBox.expand(),
          ),
          Padding(
            padding: EdgeInsets.only(left: leftPad),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact =
                    constraints.maxWidth <=
                    DesktopMetrics.titleBarCompactBreakpoint;
                final left = _TitleBarLeft(
                  l10n: l10n,
                  history: history,
                  compactBrand: veryNarrow,
                  compactMargin: compact,
                  hideNavButtons: mediumNarrow,
                  chrome: chrome,
                  onToggleSidebar: shellController.toggleSidebar,
                  onBack: () {
                    final target = historyController.back();
                    if (target != null && context.mounted) {
                      desktopGo(context, target);
                    }
                  },
                  onForward: () {
                    final target = historyController.forward();
                    if (target != null && context.mounted) {
                      desktopGo(context, target);
                    }
                  },
                );
                final search = _SearchPill(
                  key: const ValueKey<String>('desktop-titlebar-search'),
                  label: l10n.desktopSearchPill,
                  hideKbd: veryNarrow,
                  height: searchHeight,
                  chrome: chrome,
                  onTap: shellController.toggleCommandPalette,
                );
                final right = _TitleBarRight(
                  l10n: l10n,
                  barHeight: barHeight,
                  activePanel: activePanel,
                  isDark: isDark,
                  running: running,
                  unread: unread,
                  hideTasks: mediumNarrow,
                  hideSecondaryButtons: veryNarrow,
                  chrome: chrome,
                  onToggleTheme:
                      () => ref
                          .read(appearanceControllerProvider.notifier)
                          .setThemeMode(
                            isDark ? ThemeMode.light : ThemeMode.dark,
                          ),
                  onToggleTasks:
                      () => shellController.togglePanel(DesktopPanel.tasks),
                  onToggleNotifications:
                      () => shellController.togglePanel(
                        DesktopPanel.notifications,
                      ),
                  onToggleAccount:
                      () => shellController.togglePanel(DesktopPanel.account),
                );

                // 样例 `quiet.css:18, 98, 266, 284`：1fr / minmax(240, 420) / 1fr (gap 18)；
                // 2K 扩至 320–520、4K 扩至 360–580；<=1180px 切换为 auto / minmax(160, 1fr) / auto。
                final gap = veryNarrow ? 10.0 : (compact ? 15.0 : 18.0);
                return compact
                    ? Row(
                      children: [
                        left,
                        SizedBox(width: gap),
                        Expanded(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minWidth: 160),
                            child: search,
                          ),
                        ),
                        SizedBox(width: gap),
                        right,
                      ],
                    )
                    : Row(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: left,
                          ),
                        ),
                        SizedBox(width: gap),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            minWidth: searchMinWidth,
                            maxWidth: searchMaxWidth,
                          ),
                          child: search,
                        ),
                        SizedBox(width: gap),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: right,
                          ),
                        ),
                      ],
                    );
              },
            ),
          ),
        ],
      ),
    );

    final themedBar = DesktopSurfaceContext(
      onCardSurface: !chrome.lightInkOnDarkBackdrop,
      child: bar,
    );

    return !chrome.useGlass
        ? themedBar
        : DesktopGlassSurface(
          borderRadius: BorderRadius.zero,
          blur: chrome.blur,
          saturation: chrome.saturation,
          child: themedBar,
        );
  }
}

class _TitleBarLeft extends StatelessWidget {
  const _TitleBarLeft({
    required this.l10n,
    required this.history,
    required this.compactBrand,
    required this.compactMargin,
    required this.hideNavButtons,
    required this.chrome,
    required this.onToggleSidebar,
    required this.onBack,
    required this.onForward,
  });

  final AppLocalizations l10n;
  final DesktopHistory history;
  final bool compactBrand;
  final bool compactMargin;
  final bool hideNavButtons;
  final DesktopChromeGlassStyle chrome;
  final VoidCallback onToggleSidebar;
  final VoidCallback onBack;
  final VoidCallback onForward;

  @override
  Widget build(BuildContext context) {
    final btnColor = chrome.useGlass ? chrome.text2 : null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: EdgeInsets.only(right: compactMargin ? 10 : 28),
          child: DesktopBrandLockup(
            compact: compactBrand,
            color: chrome.useGlass ? chrome.text : null,
            markColor: chrome.useGlass ? chrome.accent : null,
          ),
        ),
        if (!hideNavButtons) ...[
          DesktopIconButton(
            icon: DesktopIcons.sidebar,
            size: 25,
            iconSize: 17,
            color: btnColor,
            tooltip: '${l10n.desktopToggleSidebar} (Ctrl+B)',
            onPressed: onToggleSidebar,
          ),
          const SizedBox(width: 3),
          DesktopIconButton(
            icon: DesktopIcons.left,
            size: 25,
            iconSize: 17,
            color: btnColor,
            tooltip: '${l10n.desktopBack} (Alt+←)',
            onPressed: history.canGoBack ? onBack : null,
          ),
          const SizedBox(width: 3),
          DesktopIconButton(
            icon: DesktopIcons.chevron,
            size: 25,
            iconSize: 17,
            color: btnColor,
            tooltip: '${l10n.desktopForward} (Alt+→)',
            onPressed: history.canGoForward ? onForward : null,
          ),
        ],
      ],
    );
  }
}

class _TitleBarRight extends StatelessWidget {
  const _TitleBarRight({
    required this.l10n,
    required this.barHeight,
    required this.activePanel,
    required this.isDark,
    required this.running,
    required this.unread,
    required this.hideTasks,
    required this.hideSecondaryButtons,
    required this.chrome,
    required this.onToggleTheme,
    required this.onToggleTasks,
    required this.onToggleNotifications,
    required this.onToggleAccount,
  });

  final AppLocalizations l10n;
  final double barHeight;
  final DesktopPanel activePanel;
  final bool isDark;
  final int running;
  final int unread;
  final bool hideTasks;
  final bool hideSecondaryButtons;
  final DesktopChromeGlassStyle chrome;
  final VoidCallback onToggleTheme;
  final VoidCallback onToggleTasks;
  final VoidCallback onToggleNotifications;
  final VoidCallback onToggleAccount;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final anchors = DesktopPanelAnchorScope.maybeOf(context);
    final showWinControls =
        isDesktopPlatform && defaultTargetPlatform != TargetPlatform.macOS;
    final gap = hideSecondaryButtons ? 0.0 : 7.0;
    final btnColor = chrome.useGlass ? chrome.text2 : null;
    return Padding(
      padding: EdgeInsets.only(
        right: showWinControls ? 0 : (hideSecondaryButtons ? 8 : 22),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          DesktopIconButton(
            icon: DesktopIcons.moon,
            iconSize: 17,
            color: btnColor,
            glyph: _ThemeGlyph(isDark: isDark, color: btnColor),
            tooltip: l10n.desktopToggleTheme,
            onPressed: onToggleTheme,
          ),
          if (!hideSecondaryButtons) ...[
            if (!hideTasks) ...[
              SizedBox(width: gap),
              KeyedSubtree(
                key: anchors?.keyFor(DesktopPanel.tasks),
                child: DesktopIconButton(
                  icon: DesktopIcons.tasks,
                  iconSize: 17,
                  color:
                      activePanel == DesktopPanel.tasks
                          ? chrome.accent
                          : btnColor,
                  tooltip: l10n.desktopBackgroundTasks,
                  active: activePanel == DesktopPanel.tasks,
                  badge: running,
                  badgeColor: running > 0 ? skin.warm : null,
                  onPressed: onToggleTasks,
                ),
              ),
            ],
            SizedBox(width: gap),
            KeyedSubtree(
              key: anchors?.keyFor(DesktopPanel.notifications),
              child: DesktopIconButton(
                icon: DesktopIcons.bell,
                iconSize: 17,
                color:
                    activePanel == DesktopPanel.notifications
                        ? chrome.accent
                        : btnColor,
                tooltip: l10n.desktopNotifications,
                active: activePanel == DesktopPanel.notifications,
                badge: unread,
                onPressed: onToggleNotifications,
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: KeyedSubtree(
              key: anchors?.keyFor(DesktopPanel.account),
              child: _AvatarButton(
                key: const ValueKey<String>('desktop-account-button'),
                active: activePanel == DesktopPanel.account,
                onTap: onToggleAccount,
              ),
            ),
          ),
          if (showWinControls) ...[
            const SizedBox(width: 4),
            DesktopWindowControls(
              height: barHeight,
              iconColor: btnColor,
              hoverColor: chrome.useGlass ? chrome.raise2 : null,
            ),
          ],
        ],
      ),
    );
  }
}

/// 主题图标交接（样例 `.theme-ico`）：日月同栈，一个转 90° 缩到 0.3 退场，
/// 另一个从反方向转回来，600ms 弹簧 + 350ms 透明过渡。
class _ThemeGlyph extends StatelessWidget {
  const _ThemeGlyph({required this.isDark, this.color});

  final bool isDark;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final spinDuration = DesktopMotion.of(context, DesktopMotion.themeGlyph);
    final fadeDuration = DesktopMotion.of(
      context,
      DesktopMotion.themeGlyphOpacity,
    );
    Widget layer(IconData icon, bool visible, double hiddenTurns) {
      return AnimatedOpacity(
        duration: fadeDuration,
        opacity: visible ? 1 : 0,
        alwaysIncludeSemantics: true,
        child: AnimatedRotation(
          duration: spinDuration,
          curve: DesktopMotion.spring,
          turns: visible ? 0 : hiddenTurns,
          child: AnimatedScale(
            duration: spinDuration,
            curve: DesktopMotion.spring,
            scale: visible ? 1 : 0.3,
            child: Icon(
              icon,
              size: 17,
              color: color ?? IconTheme.of(context).color ?? skin.text2,
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: 17,
      height: 17,
      child: Stack(
        fit: StackFit.expand,
        children: [
          layer(DesktopIcons.moon, isDark, 0.25),
          layer(DesktopIcons.sun, !isDark, -0.25),
        ],
      ),
    );
  }
}

class _SearchPill extends StatelessWidget {
  const _SearchPill({
    required this.label,
    required this.onTap,
    required this.chrome,
    this.height = 33,
    this.hideKbd = false,
    super.key,
  });

  final String label;
  final VoidCallback onTap;
  final DesktopChromeGlassStyle chrome;
  final double height;
  final bool hideKbd;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(DesktopMetrics.radiusSearchPill);
    return DesktopHover(
      builder:
          (context, hovered) => GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: DesktopOutsetShadow(
              borderRadius: radius,
              shadows:
                  hovered
                      ? [
                        BoxShadow(
                          color: chrome.raise,
                          blurRadius: 0,
                          spreadRadius: 4,
                        ),
                      ]
                      : const <BoxShadow>[],
              child: AnimatedContainer(
                duration: MotionToken.reduced(context, MotionToken.fast),
                curve: MotionToken.curve,
                height: height,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: hovered ? chrome.raise2 : chrome.searchBg,
                  borderRadius: radius,
                  border: Border.all(
                    color: hovered ? chrome.line2 : chrome.searchBorder,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      DesktopIcons.search,
                      size: DesktopMetrics.iconSmall,
                      color: hovered ? chrome.text2 : chrome.searchText,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.searchPill(
                          hovered ? chrome.text2 : chrome.searchText,
                        ),
                      ),
                    ),
                    if (!hideKbd) ...[
                      const SizedBox(width: 8),
                      DesktopKbd(
                        'Ctrl',
                        textColor: chrome.useGlass ? chrome.text3 : null,
                        backgroundColor: chrome.useGlass ? chrome.raise : null,
                        borderColor: chrome.useGlass ? chrome.line2 : null,
                      ),
                      const SizedBox(width: 3),
                      DesktopKbd(
                        'K',
                        textColor: chrome.useGlass ? chrome.text3 : null,
                        backgroundColor: chrome.useGlass ? chrome.raise : null,
                        borderColor: chrome.useGlass ? chrome.line2 : null,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
    );
  }
}

class _AvatarButton extends ConsumerWidget {
  const _AvatarButton({required this.active, required this.onTap, super.key});

  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final user = ref.watch(authSessionProvider).asData?.value.user;
    final name =
        (user?.displayName?.trim().isNotEmpty ?? false)
            ? user!.displayName!.trim()
            : (user?.username ?? '');
    final initial = name.isEmpty ? '·' : name.characters.first.toUpperCase();
    final avatar = user?.avatarUrl;

    return Semantics(
      button: true,
      label: l10n.desktopAccount,
      child: DesktopHover(
        builder:
            (context, hovered) => GestureDetector(
              onTap: onTap,
              behavior: HitTestBehavior.opaque,
              child: AnimatedScale(
                duration: MotionToken.reduced(context, MotionToken.fast),
                curve: MotionToken.curve,
                scale: hovered ? 1.08 : 1,
                child: Container(
                  width: 30,
                  height: 30,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        skin.accent,
                        // 样例 `.avatar`：`color-mix(in oklab, accent 45%, #6b4a8a)`。
                        // 该停色只用于头像渐变，保持与参考样例一致的局部表现。
                        Color.lerp(_avatarSecond, skin.accent, 0.45)!,
                      ],
                    ),
                    border:
                        active
                            ? Border.all(color: skin.accent, width: 2)
                            : null,
                  ),
                  alignment: Alignment.center,
                  child:
                      avatar == null || avatar.isEmpty
                          ? Text(
                            initial,
                            style: DesktopType.denseStrong(skin.accentInk),
                          )
                          : Image.network(
                            avatar,
                            fit: BoxFit.cover,
                            width: 30,
                            height: 30,
                            cacheWidth: 96,
                            errorBuilder:
                                (context, error, stack) => Text(
                                  initial,
                                  style: DesktopType.denseStrong(
                                    skin.accentInk,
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
