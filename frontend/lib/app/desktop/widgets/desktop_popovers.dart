import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/desktop/desktop_panels.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_glass.dart';
import 'package:omninest/app/desktop/widgets/desktop_presence.dart';
import 'package:omninest/app/environment_providers.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/locale/application/locale_controller.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/admin/application/admin_console_access_provider.dart';

/// 顶栏浮层的共同外壳（样例 `.pop`）：不透明玻璃 + 描边 + 投影。
/// 打开时采用临界阻尼缓出曲线（-4px、0.97 缩放、200ms ease），避免 spring
/// 过冲回弹在玻璃滤镜与文字亚像素采样上产生展开抖动。
class DesktopPopover extends StatefulWidget {
  const DesktopPopover({
    required this.width,
    required this.child,
    this.maxHeight,
    this.padding = const EdgeInsets.all(14),
    this.borderRadius = DesktopMetrics.radiusPop,
    this.alignment = Alignment.topRight,
    this.duration = DesktopMotion.fast,
    this.curve = DesktopMotion.ease,
    this.translateY = -4.0,
    this.initialScale = 0.97,
    super.key,
  });

  final double width;
  final Widget child;
  final double? maxHeight;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Alignment alignment;
  final Duration duration;
  final Curve curve;
  final double translateY;
  final double initialScale;

  @override
  State<DesktopPopover> createState() => _DesktopPopoverState();
}

class _DesktopPopoverState extends State<DesktopPopover>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
    value: 1,
  );
  bool _played = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_played) {
      return;
    }
    _played = true;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final radius = BorderRadius.circular(widget.borderRadius);
    final solidSurface = LowPerfScope.isSolidSurface(context);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = widget.curve.transform(_controller.value);
        return Opacity(
          opacity: _controller.value.clamp(0.0, 1.0),
          alwaysIncludeSemantics: true,
          child: Transform.translate(
            offset: Offset(0, widget.translateY * (1 - t)),
            child: Transform.scale(
              scale: widget.initialScale + (1 - widget.initialScale) * t,
              alignment: widget.alignment,
              child: child,
            ),
          ),
        );
      },
      child: RepaintBoundary(
        child: Material(
          color: Colors.transparent,
          child: DesktopOutsetShadow(
            borderRadius: radius,
            shadows: skin.shadow,
            child: DesktopGlassSurface(
              borderRadius: radius,
              blur: 30,
              saturation: 1.5,
              child: Container(
                width: widget.width,
                constraints: BoxConstraints(
                  maxHeight:
                      widget.maxHeight ??
                      MediaQuery.sizeOf(context).height * 0.78,
                ),
                padding: widget.padding,
                decoration: BoxDecoration(
                  color: solidSurface ? skin.panelSolid : skin.pop,
                  borderRadius: radius,
                  border: Border.all(color: skin.line2),
                ),
                child: DesktopSurfaceContext(
                  onCardSurface: true,
                  child: widget.child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 为顶栏浮层（任务、通知、账户）提供按实例隔离的按钮锚点，避免硬编码右偏移。
class DesktopPanelAnchorHost extends StatefulWidget {
  const DesktopPanelAnchorHost({required this.child, super.key});

  final Widget child;

  @override
  State<DesktopPanelAnchorHost> createState() => _DesktopPanelAnchorHostState();
}

class _DesktopPanelAnchorHostState extends State<DesktopPanelAnchorHost> {
  final Map<DesktopPanel, GlobalKey> _anchors = <DesktopPanel, GlobalKey>{
    DesktopPanel.tasks: GlobalKey(debugLabel: 'desktop-panel-anchor-tasks'),
    DesktopPanel.notifications: GlobalKey(
      debugLabel: 'desktop-panel-anchor-notifications',
    ),
    DesktopPanel.account: GlobalKey(debugLabel: 'desktop-panel-anchor-account'),
  };

  @override
  Widget build(BuildContext context) {
    return DesktopPanelAnchorScope(anchors: _anchors, child: widget.child);
  }
}

class DesktopPanelAnchorScope extends InheritedWidget {
  const DesktopPanelAnchorScope({
    required this.anchors,
    required super.child,
    super.key,
  });

  final Map<DesktopPanel, GlobalKey> anchors;

  static DesktopPanelAnchorScope? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<DesktopPanelAnchorScope>();
  }

  GlobalKey? keyFor(DesktopPanel panel) => anchors[panel];

  /// 测量目标触发按钮右缘距窗口右边界的距离；若按钮隐藏或尚未布局则返回 null。
  static double? rightInsetFor(
    BuildContext context,
    DesktopPanel panel, {
    required double screenWidth,
  }) {
    final key = maybeOf(context)?.anchors[panel];
    final render = key?.currentContext?.findRenderObject();
    if (render is! RenderBox || !render.hasSize || !render.attached) {
      return null;
    }
    final rightEdge = render.localToGlobal(Offset(render.size.width, 0)).dx;
    if (!rightEdge.isFinite) {
      return null;
    }
    return screenWidth - rightEdge;
  }

  @override
  bool updateShouldNotify(DesktopPanelAnchorScope oldWidget) =>
      !identical(oldWidget.anchors, anchors);
}

/// 浮层的定位容器：贴顶栏下沿、按锚点右对齐，支持退场动效与窄窗收边。
class DesktopPanelLayer extends ConsumerWidget {
  const DesktopPanelLayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final panel = ref.watch(desktopShellProvider.select((s) => s.panel));
    final controller = ref.read(desktopShellProvider.notifier);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final compact = screenWidth <= DesktopMetrics.titleBarCompactBreakpoint;
    final anchoredRight =
        panel == DesktopPanel.none
            ? null
            : DesktopPanelAnchorScope.rightInsetFor(
              context,
              panel,
              screenWidth: screenWidth,
            );
    final rightInset =
        anchoredRight ??
        (compact
            ? 20.0
            : switch (panel) {
              DesktopPanel.account => 150.0,
              DesktopPanel.notifications => 150.0,
              DesktopPanel.tasks => 190.0,
              DesktopPanel.none => 20.0,
            });
    final width = switch (panel) {
      DesktopPanel.account => 270.0,
      DesktopPanel.notifications => 400.0,
      DesktopPanel.tasks => 420.0,
      DesktopPanel.none => 270.0,
    };
    final topOffset = DesktopMetrics.titleBarHeightFor(screenWidth) + 2;
    return DesktopPresence(
      show: panel != DesktopPanel.none,
      pop: true,
      alignment: Alignment.topRight,
      child: Stack(
        children: [
          // 从标题栏下沿起铺设点击关闭层，确保点击顶栏其他浮层按钮时单次即可直切（样例 Shell.tsx:65-68）。
          Positioned(
            top: topOffset - 2,
            left: 0,
            right: 0,
            bottom: 0,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => controller.setPanel(DesktopPanel.none),
            ),
          ),
          Positioned(
            top: topOffset,
            right: rightInset.clamp(
              16.0,
              (screenWidth - width - 16).clamp(16.0, double.infinity),
            ),
            child: switch (panel) {
              DesktopPanel.account => DesktopPopover(
                key: const ValueKey<DesktopPanel>(DesktopPanel.account),
                width: width,
                padding: const EdgeInsets.all(6),
                child: const _AccountMenu(),
              ),
              DesktopPanel.notifications => DesktopPopover(
                key: const ValueKey<DesktopPanel>(DesktopPanel.notifications),
                width: width,
                child: const NotificationsPanel(),
              ),
              DesktopPanel.tasks => DesktopPopover(
                key: const ValueKey<DesktopPanel>(DesktopPanel.tasks),
                width: width,
                child: const TasksPanel(),
              ),
              DesktopPanel.none => const SizedBox.shrink(),
            },
          ),
        ],
      ),
    );
  }
}

class _AccountMenu extends ConsumerWidget {
  const _AccountMenu();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final shell = ref.read(desktopShellProvider.notifier);
    final user = ref.watch(authSessionProvider).asData?.value.user;
    final canAdmin = ref.watch(canAccessAdminConsoleProvider);
    final name =
        (user?.displayName?.trim().isNotEmpty ?? false)
            ? user!.displayName!.trim()
            : (user?.username ?? '');
    final roles = {...?user?.roles, if (user != null) user.role};
    final roleLabel =
        roles.contains('SUPER_ADMIN')
            ? l10n.desktopRoleOwner
            : roles.contains('ADMIN')
            ? l10n.desktopRoleAdmin
            : l10n.desktopRoleMember;

    void run(VoidCallback action) {
      shell.setPanel(DesktopPanel.none);
      action();
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      skin.accent,
                      Color.lerp(const Color(0xFF6B4A8A), skin.accent, 0.45)!,
                    ],
                  ),
                ),
                alignment: Alignment.center,
                child:
                    user?.avatarUrl != null && user!.avatarUrl!.isNotEmpty
                        ? Image.network(
                          user.avatarUrl!,
                          fit: BoxFit.cover,
                          width: 40,
                          height: 40,
                          cacheWidth: 120,
                          errorBuilder:
                              (_, _, _) => Text(
                                name.isEmpty
                                    ? '·'
                                    : name.characters.first.toUpperCase(),
                                style: DesktopType.bodyStrong(skin.accentInk),
                              ),
                        )
                        : Text(
                          name.isEmpty
                              ? '·'
                              : name.characters.first.toUpperCase(),
                          style: DesktopType.bodyStrong(skin.accentInk),
                        ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.bodyStrong(skin.text),
                    ),
                    Text(
                      () {
                        final host =
                            Uri.tryParse(
                              ref.watch(appEnvironmentProvider)?.apiBaseUrl ??
                                  '',
                            )?.host;
                        if (host != null && host.isNotEmpty) {
                          return '$roleLabel · $host';
                        }
                        return roleLabel;
                      }(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.caption(skin.text3),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        _MenuDivider(),
        DesktopMenuTile(
          enterIndex: 0,
          icon: DesktopIcons.settings,
          label: l10n.desktopNavSettings,
          shortcut: 'Ctrl ,',
          onTap: () => run(() => desktopGo(context, DesktopRoutes.settings)),
        ),
        DesktopMenuTile(
          enterIndex: 1,
          icon: DesktopIcons.wallpaper,
          label: l10n.desktopBackdropLibrary,
          onTap:
              () =>
                  run(() => desktopGo(context, DesktopRoutes.settingsBackdrop)),
        ),
        DesktopMenuTile(
          enterIndex: 3,
          icon: DesktopIcons.bell,
          label: l10n.desktopNotifications,
          onTap: () => shell.setPanel(DesktopPanel.notifications),
        ),
        DesktopMenuTile(
          enterIndex: 4,
          icon: DesktopIcons.tasks,
          label: l10n.desktopBackgroundTasks,
          onTap: () => shell.setPanel(DesktopPanel.tasks),
        ),
        DesktopMenuTile(
          enterIndex: 5,
          icon: DesktopIcons.command,
          label: l10n.desktopKeyboardShortcuts,
          shortcut: '?',
          onTap: () => run(() => shell.setShortcuts(true)),
        ),
        DesktopMenuTile(
          enterIndex: 6,
          icon: DesktopIcons.shield,
          label: l10n.desktopSecuritySessions,
          onTap:
              () =>
                  run(() => desktopGo(context, DesktopRoutes.settingsSecurity)),
        ),
        if (canAdmin)
          DesktopMenuTile(
            enterIndex: 7,
            icon: DesktopIcons.server,
            label: l10n.desktopAdminConsole,
            onTap: () => run(() => desktopGo(context, DesktopRoutes.admin)),
          ),
        _MenuDivider(),
        _AccountSegRow<String>(
          icon: DesktopIcons.language,
          label: l10n.desktopLanguage,
          value: ref.watch(localeControllerProvider) == 'en' ? 'en' : 'zh',
          options: const ['zh', 'en'],
          labelOf:
              (code) =>
                  code == 'zh'
                      ? l10n.settingsLanguageChinese
                      : l10n.settingsLanguageEnglish,
          onChanged:
              (code) =>
                  ref.read(localeControllerProvider.notifier).setLanguage(code),
        ),
        _AccountSegRow<bool>(
          icon: DesktopIcons.wallpaper,
          label: l10n.mobileChromeSurfaceLabel,
          value: ref.watch(desktopAppearanceProvider).mobileChromeSolid,
          options: const [false, true],
          labelOf:
              (solid) =>
                  solid
                      ? l10n.mobileChromeSurfaceSolid
                      : l10n.mobileChromeSurfaceGlass,
          onChanged:
              (solid) => ref
                  .read(desktopAppearanceProvider.notifier)
                  .setMobileChromeSolid(solid),
        ),
        _MenuDivider(),
        DesktopMenuTile(
          enterIndex: 8,
          icon: DesktopIcons.signOut,
          label: l10n.desktopSignOut,
          onTap:
              () => run(
                () => ref.read(authSessionProvider.notifier).clearSession(),
              ),
        ),
      ],
    );
  }
}

/// 账户菜单内联分段行（样例 `Shell.tsx:98-101` + `desktop.css:503-506`）。
class _AccountSegRow<T> extends StatelessWidget {
  const _AccountSegRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.options,
    required this.labelOf,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final T value;
  final List<T> options;
  final String Function(T) labelOf;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        children: [
          SizedBox(width: 16, child: Icon(icon, size: 16, color: skin.text)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DesktopType.dense(skin.text),
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: skin.raise2,
              borderRadius: BorderRadius.circular(DesktopMetrics.radiusButton),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < options.length; i++) ...[
                  if (i > 0) const SizedBox(width: 2),
                  _AccountSegChip(
                    label: labelOf(options[i]),
                    selected: options[i] == value,
                    onTap: () => onChanged(options[i]),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountSegChip extends StatelessWidget {
  const _AccountSegChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: DesktopMotion.of(context, DesktopMotion.fast),
          curve: DesktopMotion.ease,
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          decoration: BoxDecoration(
            color: selected ? skin.accent : skin.accent.withValues(alpha: 0),
            borderRadius: BorderRadius.circular(DesktopMetrics.radiusNav),
          ),
          child: Text(
            label,
            style: DesktopType.caption(selected ? skin.accentInk : skin.text3),
          ),
        ),
      ),
    );
  }
}

class _MenuDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Container(
      height: 1,
      margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      color: skin.line,
    );
  }
}

/// 菜单项（样例 `.mi`），详情坞与右键菜单共用。
class DesktopMenuTile extends StatelessWidget {
  const DesktopMenuTile({
    required this.label,
    this.icon,
    this.shortcut,
    this.onTap,
    this.danger = false,
    this.disabled = false,
    this.enterIndex,
    super.key,
  });

  final String label;
  final IconData? icon;
  final String? shortcut;
  final VoidCallback? onTap;
  final bool danger;
  final bool disabled;

  /// 菜单内序号：按样例 `animation-delay: calc(var(--i) * 14ms)` 逐项错开。
  final int? enterIndex;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final foreground =
        disabled
            ? skin.text3
            : danger
            ? skin.bad
            : skin.text;
    final tile = Opacity(
      opacity: disabled ? 0.4 : 1,
      alwaysIncludeSemantics: true,
      child: DesktopHover(
        enabled: !disabled && onTap != null,
        builder:
            (context, hovered) => GestureDetector(
              onTap: disabled ? null : onTap,
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: DesktopMotion.of(context, DesktopMotion.fast),
                curve: DesktopMotion.ease,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color:
                      hovered ? skin.raise2 : skin.raise2.withValues(alpha: 0),
                  borderRadius: BorderRadius.circular(
                    DesktopMetrics.radiusSmall,
                  ),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 16,
                      child:
                          icon == null
                              ? null
                              : Icon(icon, size: 16, color: foreground),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.dense(foreground),
                      ),
                    ),
                    if (shortcut != null) ...[
                      const SizedBox(width: 8),
                      DesktopKbdRow(shortcut!, gap: 3),
                    ],
                  ],
                ),
              ),
            ),
      ),
    );
    // 不再对菜单行叠加横向位移交错动画：外层 DesktopPopover 已整体平滑展开，
    // 内层逐行横移会在展开首帧造成视觉抖动。
    return tile;
  }
}
