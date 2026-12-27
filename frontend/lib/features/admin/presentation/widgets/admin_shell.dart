import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
import 'package:omninest/app/desktop/widgets/desktop_focus_outline.dart';
import 'package:omninest/app/desktop/widgets/desktop_glass.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/desktop_chrome_only.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/mobile_shell/mobile_environment_scope.dart';
import 'package:omninest/app/realtime_providers.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/control_tokens.dart';
import 'package:omninest/app/theme/feature/admin_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/core/realtime/realtime_models.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/utils/file_size_formatter.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/core/widgets/animated_switcher_semantics.dart';
import 'package:omninest/core/widgets/top_bar_search_focus.dart';
import 'package:omninest/core/widgets/workbench_top_bar.dart';
import 'package:omninest/core/widgets/workstation_controls.dart';
import 'package:omninest/core/widgets/workstation_dialog.dart';
import 'package:omninest/core/widgets/workstation_mobile_sheet.dart';
import 'package:omninest/core/widgets/workstation_portal_link.dart';
import 'package:omninest/core/widgets/font_scale_control.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/features/notifications/notification_ui.dart';
import 'package:omninest/core/widgets/app_form_factor.dart';
import 'package:omninest/core/widgets/user_avatar_menu.dart';
import 'package:omninest/features/admin/application/admin_console_controller.dart';
import 'package:omninest/features/admin/application/admin_operations_controller.dart';
import 'package:omninest/features/admin/domain/admin_section.dart';
import 'package:omninest/features/admin/domain/admin_user.dart';
import 'package:omninest/features/admin/presentation/pages/admin_users_page.dart'
    show adminRoleDisplayName;
import 'package:omninest/features/admin/presentation/theme/admin_workstation_theme.dart';
import 'package:omninest/features/admin/presentation/widgets/admin_status_dot.dart';
import 'package:omninest/core/widgets/brand_logo.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';

/// 分区切换的平滑过渡时长；系统要求减少动态效果时由 `MotionToken.reduced` 归零。
const Duration _sectionFadeDuration = MotionToken.pageSwitch;

/// 管理控制台工位外壳。
///
/// 外层以 [AdminWorkstationScope] 注入建筑极简主义工位皮肤
/// （Zinc 调色、全直角、1px 细线、零阴影），内部结构：
/// 56px 顶栏 + 256px 侧栏（宽屏）/ 底部导航（窄屏）+ 内容区。
class AdminShell extends ConsumerWidget {
  const AdminShell({
    required this.section,
    required this.onSectionChanged,
    required this.child,
    super.key,
  });

  final AdminSection section;
  final ValueChanged<AdminSection> onSectionChanged;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AdminWorkstationScope(
      child: LayoutBuilder(
        builder: (context, constraints) {
          // 桌面统一壳已提供标题栏与侧栏：托管时只画页面级导航，
          // 否则同一屏会出现两条顶栏与两条竖轨。
          if (DesktopShellScope.isHosted(context)) {
            return _DesktopAdminShell(
              section: section,
              onSectionChanged: onSectionChanged,
              child: child,
            );
          }
          final isTablet =
              constraints.maxWidth >= ResponsiveBreakpoints.mobile &&
              constraints.maxWidth < ResponsiveBreakpoints.workbenchRail;
          // 根路由没有桌面壳作用域，平板不能直接继承固定轨或六格底栏：
          // 独立触控轨保留全部分区，同时给内容留出连续工作区。
          if (isTablet) {
            return _TabletAdminShell(
              section: section,
              onSectionChanged: onSectionChanged,
              child: child,
            );
          }
          final isWide =
              omniCanvasFormOf(context, constraints) ==
              OmniCanvasForm.desktopRail;
          final isUltraWide = constraints.maxWidth >= 1920;
          final l10n = AppLocalizations.of(context);
          final scheme = Theme.of(context).colorScheme;
          final permissions =
              ref.watch(authSessionProvider).value?.user?.permissions ??
              const <String>{};
          final dockSections =
              AdminSection.visiblePrimary(permissions).take(5).toList();
          final selectedDockIndex = dockSections.indexWhere(
            (item) => item.group == section.group,
          );
          final hasSelectedDock = selectedDockIndex >= 0;
          final content = Column(
            children: [
              _AdminTopBar(section: section, isWide: isWide),
              Expanded(
                child: Row(
                  children: [
                    if (isWide)
                      AdminSidebar(
                        selectedSection: section,
                        closeOnSelect: false,
                        onSectionChanged: onSectionChanged,
                      ),
                    Expanded(
                      child: _AdminShellBody(
                        section: section,
                        isWide: isWide,
                        isUltraWide: isUltraWide,
                        child: child,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
          Widget? buildBottomNav() {
            if (isWide || dockSections.length < 2) {
              return null;
            }
            final navBar = NavigationBar(
              height: 64,
              elevation: 0,
              backgroundColor: context.env.navGlass,
              indicatorColor:
                  hasSelectedDock
                      ? context.env.surfaceTint
                      : Colors.transparent,
              surfaceTintColor: Colors.transparent,
              selectedIndex: hasSelectedDock ? selectedDockIndex : 0,
              onDestinationSelected: (i) {
                final target = dockSections[i];
                if (target != section) {
                  onSectionChanged(target);
                }
              },
              destinations: [
                for (final item in dockSections)
                  NavigationDestination(
                    icon: Icon(_iconFor(item)),
                    selectedIcon: Icon(_iconFor(item)),
                    label: _sectionGroupLabel(l10n, item.group),
                  ),
              ],
            );
            if (hasSelectedDock) {
              return navBar;
            }
            return NavigationBarTheme(
              data: NavigationBarThemeData(
                iconTheme: WidgetStatePropertyAll(
                  IconThemeData(color: context.env.inkMuted),
                ),
                labelTextStyle: WidgetStatePropertyAll(
                  TextStyle(
                    color: context.env.inkMuted,
                    fontSize: AppTypography.labelSmall,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              child: navBar,
            );
          }

          return PopScope(
            canPop: true,
            child: Scaffold(
              backgroundColor: isWide ? Colors.transparent : scheme.surface,
              extendBody: true,
              bottomNavigationBar: buildBottomNav(),
              body:
                  isWide
                      ? Stack(children: [const _AdminBackdrop(), content])
                      : MobilePageSurface(child: content),
            ),
          );
        },
      ),
    );
  }
}

/// 返回 Portal：优先 pop（保留 Portal shell 状态），无栈可弹时兜底 go。
void _backToPortal(BuildContext context) {
  exitDetailRoute(context, fallbackRoute: '/portal');
}

/// 桌面工位侧栏：256px、根画板底色、右侧 1px 细线。
///
/// 结构自上而下：品牌卡（状态点 + 等宽副标）→ 分组导航
/// （上方 flex 滚动）→ 底部固定存储微卡（shrink-0）。
class AdminSidebar extends ConsumerWidget {
  const AdminSidebar({
    required this.selectedSection,
    required this.closeOnSelect,
    required this.onSectionChanged,
    super.key,
  });

  final AdminSection selectedSection;
  final bool closeOnSelect;
  final ValueChanged<AdminSection> onSectionChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final permissions =
        ref.watch(authSessionProvider).value?.user?.permissions ??
        const <String>{};
    return Container(
      width: AppControlTokens.sidebarWidth,
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(right: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _AdminSideHeader(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              children: [
                // 5 分区与样例 `.set-nav` 一致；原 10 个页面退到容器内页签。
                _SidebarGroupLabel(label: l10n.adminConsole, code: 'CONSOLE'),
                const SizedBox(height: 6),
                for (final section in AdminSection.visiblePrimary(permissions))
                  _AdminNavItem(
                    section: section,
                    label: _sectionGroupLabel(l10n, section.group),
                    selected: selectedSection.group == section.group,
                    closeOnSelect: closeOnSelect,
                    onSectionChanged: onSectionChanged,
                  ),
              ],
            ),
          ),
          const _SidebarStorageStatus(),
        ],
      ),
    );
  }
}

/// 侧栏品牌卡：状态点 + 等宽副标，底部 1px 分割线。
class _AdminSideHeader extends ConsumerWidget {
  const _AdminSideHeader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final phase = ref.watch(realtimePhaseProvider).asData?.value;
    final (dotColor, pulsing) = switch (phase) {
      RealtimePhase.healthy ||
      RealtimePhase.subscribed ||
      RealtimePhase.catchingUp => (AdminColors.of(context).success, true),
      RealtimePhase.connecting ||
      RealtimePhase.reconnecting => (AdminColors.of(context).warning, false),
      RealtimePhase.degraded => (scheme.error, false),
      RealtimePhase.signedOut || null => (scheme.onSurfaceVariant, false),
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Row(
        children: [
          const BrandLogo.sidebar(),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        AppLocalizations.of(context).adminShellTitle,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    AdminStatusDot(color: dotColor, pulsing: pulsing),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'ADMIN CONSOLE',
                  style: TextStyle(
                    fontFamily: AppTypography.monoFamily,
                    fontFamilyFallback: AppTypography.monoFamilyFallback,
                    fontSize: AppTypography.labelMicro,
                    letterSpacing: 2,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 分组标题：本地化组名 + 等宽英文代码，10px mono 小标。
class _SidebarGroupLabel extends StatelessWidget {
  const _SidebarGroupLabel({required this.label, required this.code});

  final String label;
  final String code;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Text(
        '$label ($code)',
        style: TextStyle(
          fontFamily: AppTypography.monoFamily,
          fontFamilyFallback: AppTypography.monoFamilyFallback,
          fontSize: AppTypography.labelSmall,
          letterSpacing: 1.2,
          color: scheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _AdminBackdrop extends StatelessWidget {
  const _AdminBackdrop();

  @override
  Widget build(BuildContext context) {
    return const SizedBox.expand();
  }
}

/// 56px 工位顶栏：PORTAL 入口、面包屑标题、在线徽章、32px 搜索槽
/// 与系统级辅助控件（Aa / 通知 / 头像）。
///
/// 页面级控件一律下沉各分区工作区，严禁出现在全局顶栏。
class _AdminTopBar extends ConsumerWidget {
  const _AdminTopBar({required this.section, required this.isWide});

  final AdminSection section;
  final bool isWide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return WorkbenchTopBar(
      surfaceColor: scheme.surface,
      borderColor: scheme.outlineVariant,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: isWide ? 20 : 8),
        child: Row(
          children: [
            if (isWide) ...[
              DesktopChromeOnly(
                child: WorkstationPortalLink(
                  onTap: () => _backToPortal(context),
                ),
              ),
              const SizedBox(width: 12),
              Container(width: 1, height: 16, color: scheme.outlineVariant),
              const SizedBox(width: 12),
            ] else
              IconButton(
                onPressed: () => _backToPortal(context),
                icon: const Icon(Icons.arrow_back_rounded),
                tooltip: l10n.profileBackTooltip,
              ),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      isWide
                          ? 'OmniNest Admin / ${_sectionTitle(l10n, section)}'
                          : _sectionTitle(l10n, section),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppTypography.titleSmall,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.3,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  if (isWide) ...[
                    const SizedBox(width: 10),
                    const _AdminOnlineBadge(),
                  ],
                ],
              ),
            ),
            if (isWide) ...[
              const _AdminSearchSlot(),
              const SizedBox(width: 10),
              DesktopChromeOnly(child: const FontScaleControl(size: 20)),
              const SizedBox(width: 8),
              DesktopChromeOnly(child: const NotificationIcon(size: 20)),
              const SizedBox(width: 8),
              DesktopChromeOnly(child: const UserAvatarMenu()),
            ] else ...[
              // 窄屏顶栏保留逃生级入口：通知中心与账号菜单（切号/登出）
              // 不能只存在于宽屏，否则手机上管理员无从读取通知与登出。
              DesktopChromeOnly(child: const NotificationIcon(size: 20)),
              const SizedBox(width: 4),
              DesktopChromeOnly(child: const UserAvatarMenu()),
              const SizedBox(width: 4),
              IconButton(
                onPressed: () => _showMobileSearch(context, ref),
                icon: const Icon(Icons.search_rounded),
                tooltip: l10n.adminSearchHint,
              ),
              IconButton(
                onPressed: () => _showMobileSections(context),
                icon: const Icon(Icons.menu_rounded),
                tooltip: l10n.adminOpenMenu,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _showMobileSearch(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    await showWorkstationDialog<void>(
      context: context,
      builder: (dialogContext) {
        final frame = WorkstationDialogFrame(
          title: l10n.adminSearchHint,
          width: 460,
          body: const _AdminSearchField(autofocus: true),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(l10n.coreCancel),
            ),
          ],
        );
        // 共享移动面板形态已按 viewInsets 抬升并封顶高度；管理台路由不在
        // 移动壳层分支内，居中弹窗需自行给软键盘让位。
        if (WorkstationSheetAmbient.isActive(dialogContext)) {
          return frame;
        }
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(dialogContext).bottom,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.85,
            ),
            child: frame,
          ),
        );
      },
    );
  }

  Future<void> _showMobileSections(BuildContext context) {
    return showMobileModalSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder:
          (context) => MobileSheetSemantics(
            child: MobileEnvironmentScope(
              child: _MobileAdminSectionSheet(selected: section),
            ),
          ),
    );
  }
}

/// 在线状态徽章：surface-2 底 + 1px 细线 + 实时相位驱动的状态点。
class _AdminOnlineBadge extends ConsumerWidget {
  const _AdminOnlineBadge();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final phase = ref.watch(realtimePhaseProvider).asData?.value;
    final (dotColor, pulsing) = switch (phase) {
      RealtimePhase.healthy ||
      RealtimePhase.subscribed ||
      RealtimePhase.catchingUp => (AdminColors.of(context).success, true),
      RealtimePhase.connecting ||
      RealtimePhase.reconnecting => (AdminColors.of(context).warning, false),
      RealtimePhase.degraded => (scheme.error, false),
      RealtimePhase.signedOut || null => (scheme.onSurfaceVariant, false),
    };
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AdminStatusDot(color: dotColor, pulsing: pulsing),
          const SizedBox(width: 6),
          Text(
            phase == null || phase == RealtimePhase.signedOut
                ? 'OFFLINE'
                : 'ONLINE',
            style: TextStyle(
              fontFamily: AppTypography.monoFamily,
              fontFamilyFallback: AppTypography.monoFamilyFallback,
              fontSize: AppTypography.labelMicro,
              letterSpacing: 1.5,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// 顶栏 32px 搜索槽：凹入槽体，Ctrl/Cmd+F 快捷键帽以 suffixIcon 呈现在
/// 框内（等宽 mono、点击聚焦输入框），不再悬挂在框外破坏 32px 高度。
class _AdminSearchSlot extends StatelessWidget {
  const _AdminSearchSlot();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 288,
      height: 32,
      child: _AdminSearchField(desktop: true),
    );
  }
}

/// 自持 Consumer 的搜索框：移动端会被放进独立对话框路由子树，
/// 不复用顶栏 WidgetRef，避免跨子树 ref 生命周期违规。
class _AdminSearchField extends ConsumerStatefulWidget {
  const _AdminSearchField({this.autofocus = false, this.desktop = false});

  final bool autofocus;
  final bool desktop;

  @override
  ConsumerState<_AdminSearchField> createState() => _AdminSearchFieldState();
}

class _AdminSearchFieldState extends ConsumerState<_AdminSearchField>
    with RouteTopAware {
  final FocusNode _focusNode = FocusNode();
  late final TextEditingController _controller;
  late final TopBarSearchFocusHandle _searchFocusHandle;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: ref.read(adminSearchProvider));
    _searchFocusHandle = TopBarSearchFocusRegistry.instance.register(
      TopBarSearchFocusEntry(
        focus: _focusNode.requestFocus,
        isActive: () => isRouteTop,
      ),
    );
  }

  @override
  void dispose() {
    _searchFocusHandle.dispose();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    ref.listen<String>(adminSearchProvider, (_, query) {
      if (!_focusNode.hasFocus && _controller.text != query) {
        _controller.value = TextEditingValue(
          text: query,
          selection: TextSelection.collapsed(offset: query.length),
        );
      }
    });
    if (widget.desktop) {
      return DesktopTextField(
        controller: _controller,
        focusNode: _focusNode,
        autofocus: widget.autofocus,
        height: 32,
        hint: l10n.adminSearchHint,
        prefixIcon: DesktopIcons.search,
        keyboardType: TextInputType.webSearch,
        textInputAction: TextInputAction.search,
        onChanged:
            (query) =>
                ref.read(adminSearchProvider.notifier).updateQuery(query),
        trailing: Tooltip(
          message: l10n.adminSearchHint,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _focusNode.requestFocus(),
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  topBarSearchKeycapLabel,
                  style: DesktopType.nano(DesktopSkin.of(context).text3),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return TextField(
      controller: _controller,
      autofocus: widget.autofocus,
      focusNode: _focusNode,
      keyboardType: TextInputType.webSearch,
      textInputAction: TextInputAction.search,
      onChanged:
          (query) => ref.read(adminSearchProvider.notifier).updateQuery(query),
      decoration: workstationInputDecoration(
        context,
        hintText: l10n.adminSearchHint,
      ),
    );
  }
}

/// 移动端分区抽屉：直角纯平列表，按权限过滤分组。
class _MobileAdminSectionSheet extends ConsumerWidget {
  const _MobileAdminSectionSheet({required this.selected});

  final AdminSection selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final env = MobileEnvPalette.of(context);
    final permissions =
        ref.watch(authSessionProvider).value?.user?.permissions ??
        const <String>{};
    return MobileModalGlassShell(
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.78,
          ),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              for (final item in AdminSection.visiblePrimary(permissions))
                ListTile(
                  minTileHeight: 48,
                  leading: Icon(
                    _iconFor(item),
                    color:
                        item.group == selected.group
                            ? env.accentInk
                            : env.inkMuted,
                  ),
                  title: Text(
                    _sectionGroupLabel(l10n, item.group),
                    style: TextStyle(
                      color: env.ink,
                      fontWeight:
                          item.group == selected.group
                              ? FontWeight.w700
                              : FontWeight.w500,
                    ),
                  ),
                  selected: item.group == selected.group,
                  selectedTileColor: env.surfaceTint,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      AppControlTokens.controlRadius,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    // 分区深链：/admin/:section，由 AdminDashboardPage 解析。
                    context.go(item.group.location);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 管理台内容区滚动与过渡容器。
///
/// 托管模式下允许叠加额外的右侧留白进入滚动视图内边距，保证卡片边缘空白也能响应滚轮，
/// 且不改动原有内容宽度。
class _AdminShellBody extends StatelessWidget {
  const _AdminShellBody({
    required this.section,
    required this.isWide,
    required this.isUltraWide,
    this.desktopEmbedded = false,
    this.extraRightPadding = 0,
    this.bottomClearance = 92,
    required this.child,
  });

  final AdminSection section;
  final bool isWide;
  final bool isUltraWide;

  /// 桌面统一壳内嵌态：外层已完成居中限宽与左侧边距，此处顶部归零与左侧导航卡齐平，
  /// 并把居中产生的右侧留白并入滚动视图内边距，使鼠标在最右缘滚轮滚动依然生效。
  final bool desktopEmbedded;
  final double extraRightPadding;
  final double bottomClearance;
  final Widget child;

  /// 需要填满剩余空间的页面（如带 TabBarView 的日志中心）。
  static const Set<AdminSection> _fillSections = {
    AdminSection.logs,
    AdminSection.tasks,
    AdminSection.config,
  };

  @override
  Widget build(BuildContext context) {
    final baseHorizontal = desktopEmbedded ? 0.0 : (isWide ? 40.0 : 18.0);
    final topPadding = desktopEmbedded ? 0.0 : 32.0;
    final resolvedBottom =
        desktopEmbedded
            ? bottomClearance
            : (isWide
                ? DesktopMetrics.playerBarClearance
                : bottomClearance + MediaQuery.paddingOf(context).bottom);
    final padding = EdgeInsets.fromLTRB(
      baseHorizontal,
      topPadding,
      baseHorizontal + extraRightPadding,
      resolvedBottom,
    );
    final reduced = MotionToken.prefersReduced(context);
    final sectionKey = ValueKey<AdminSection>(section);
    // 分区切换联动主区：淡入交叉过渡叠加 6px 柔滑落位（减少动态效果时归零）。
    final content = AnimatedSwitcher(
      duration: MotionToken.reduced(context, _sectionFadeDuration),
      reverseDuration: MotionToken.reduced(context, MotionToken.fast),
      switchInCurve: MotionToken.curve,
      switchOutCurve: MotionToken.curveIn,
      // 分区切换会整棵替换内容，退场子树保持语义隔离且不销毁重构 Element。
      layoutBuilder: excludeExitingSemanticsStack,
      transitionBuilder: (child, animation) {
        final isEntering = child.key == sectionKey;
        return FadeTransition(
          opacity: animation,
          alwaysIncludeSemantics: true,
          child:
              reduced || !isEntering
                  ? child
                  : AnimatedBuilder(
                    animation: animation,
                    builder:
                        (context, inner) => Transform.translate(
                          offset: Offset(
                            0,
                            (1 - animation.value.clamp(0.0, 1.0)) * 6.0,
                          ),
                          child: inner,
                        ),
                    child: child,
                  ),
        );
      },
      child: Align(
        key: sectionKey,
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth:
                desktopEmbedded
                    ? double.infinity
                    : (isUltraWide ? double.infinity : 1920),
          ),
          child: child,
        ),
      ),
    );
    // 桌面统一壳下，配置管理使用视口内独立滚动区 + 固定悬浮保存栏（避免长参数列表
    // 把底部未保存操作条挤出视野）；仅在存在有限高度约束时启用 fill，兼容外层
    // 嵌套滚动容器的布局测试。
    final boundedFill =
        _fillSections.contains(section) &&
        (!DesktopShellScope.isHosted(context) ||
            section == AdminSection.config);
    if (boundedFill) {
      final fillPadding =
          DesktopShellScope.isHosted(context) && section == AdminSection.config
              ? EdgeInsets.fromLTRB(
                baseHorizontal,
                topPadding,
                baseHorizontal + extraRightPadding,
                0,
              )
              : padding;
      return LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.hasBoundedHeight) {
            return Padding(padding: fillPadding, child: content);
          }
          return SingleChildScrollView(padding: padding, child: content);
        },
      );
    }
    return SingleChildScrollView(padding: padding, child: content);
  }
}

/// 侧栏导航项：纯平直角，激活态靠背景与 1px 边框表达，禁左侧线段。
/// 悬停档必须与侧栏 surface 同向递进且弱于选中档；浅色工位的
/// surfaceContainer 是纯白容器色，取作悬停底会比侧栏底更亮，方向与选中档相反。
class _AdminNavItem extends StatefulWidget {
  const _AdminNavItem({
    required this.section,
    required this.label,
    required this.selected,
    required this.closeOnSelect,
    required this.onSectionChanged,
  });

  final AdminSection section;
  final String label;
  final bool selected;
  final bool closeOnSelect;
  final ValueChanged<AdminSection> onSectionChanged;

  @override
  State<_AdminNavItem> createState() => _AdminNavItemState();
}

class _AdminNavItemState extends State<_AdminNavItem> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selected = widget.selected;
    final hoverColor =
        scheme.brightness == Brightness.dark
            ? scheme.surfaceContainer
            : scheme.surfaceContainerLow;
    final foreground =
        selected || _hovering ? scheme.onSurface : scheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovering = true),
        onExit: (_) => setState(() => _hovering = false),
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: () {
            if (widget.closeOnSelect) {
              Navigator.of(context).pop();
            }
            if (!widget.selected) {
              widget.onSectionChanged(widget.section);
            }
          },
          child: AnimatedContainer(
            duration: MotionToken.reduced(
              context,
              const Duration(milliseconds: 120),
            ),
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color:
                  selected
                      ? scheme.surfaceContainerHighest
                      : _hovering
                      ? hoverColor
                      : Colors.transparent,
              border: Border.all(
                color: selected ? scheme.outlineVariant : Colors.transparent,
              ),
            ),
            child: Row(
              children: [
                Icon(_iconFor(widget.section), size: 16, color: foreground),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppTypography.bodyMedium,
                      height: 18 / AppTypography.bodyMedium,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: foreground,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 底部固定存储微卡：严格吸附侧栏最底部（shrink-0），
/// 标题 + 已用数值 + 文件数说明，1px 上边线，纯平直角。
class _SidebarStorageStatus extends ConsumerWidget {
  const _SidebarStorageStatus();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    // 与概览页共用同一 summary provider，避免重复请求。
    final storage =
        ref.watch(adminConsoleControllerProvider).asData?.value.storage;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.adminStorageOverview,
                style: TextStyle(
                  fontFamily: AppTypography.monoFamily,
                  fontFamilyFallback: AppTypography.monoFamilyFallback,
                  fontSize: AppTypography.labelSmall,
                  letterSpacing: 1.2,
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                storage == null ? '—' : formatFileSize(storage.usedBytes),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontFamily: AppTypography.monoFamily,
                  fontFamilyFallback: AppTypography.monoFamilyFallback,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            storage == null
                ? '—'
                : l10n.adminStorageFileCount(storage.fileCount),
            style: TextStyle(
              fontFamily: AppTypography.monoFamily,
              fontFamilyFallback: AppTypography.monoFamilyFallback,
              fontSize: AppTypography.labelMicro,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

IconData _iconFor(AdminSection section) {
  return switch (section) {
    AdminSection.overview => Icons.dashboard_customize_outlined,
    AdminSection.logs => Icons.receipt_long_outlined,
    AdminSection.tasks => Icons.task_alt_outlined,
    AdminSection.sessions => Icons.devices_rounded,
    AdminSection.maintenance => Icons.build_outlined,
    AdminSection.users => Icons.badge_outlined,
    AdminSection.roles => Icons.verified_user_outlined,
    AdminSection.mediaLibrary => Icons.video_library_outlined,
    AdminSection.config => Icons.tune_outlined,
    AdminSection.storage => Icons.dns_outlined,
    AdminSection.externalStorage => Icons.cloud_sync_outlined,
  };
}

String _sectionTitle(AppLocalizations l10n, AdminSection section) {
  return switch (section) {
    AdminSection.overview => l10n.adminOverviewTitle,
    AdminSection.logs => l10n.adminLogsTitle,
    AdminSection.tasks => l10n.adminTasksTitle,
    AdminSection.sessions => l10n.adminSessionsTitle,
    AdminSection.maintenance => l10n.adminMaintenanceTitle,
    AdminSection.users => l10n.adminUsersTitle,
    AdminSection.roles => l10n.adminRolesTitle,
    AdminSection.mediaLibrary => l10n.adminMediaLibraryTitle,
    AdminSection.config => l10n.adminConfigTitle,
    AdminSection.storage => l10n.adminStorageTitle,
    AdminSection.externalStorage => l10n.adminExternalStorageTitle,
  };
}

String _sectionGroupLabel(AppLocalizations l10n, AdminSectionGroup group) {
  return switch (group) {
    AdminSectionGroup.overview => l10n.adminGroupOverview,
    AdminSectionGroup.operations => l10n.adminGroupOperations,
    AdminSectionGroup.identity => l10n.adminGroupIdentity,
    AdminSectionGroup.library => l10n.adminGroupLibrary,
    AdminSectionGroup.configuration => l10n.adminGroupConfiguration,
    AdminSectionGroup.storage => l10n.adminGroupStorage,
  };
}

/// 桌面统一壳承载下的管理台：页头 + 分区竖轨 + 分区内容。
///
/// 样例 `Admin.tsx` 用 `set-layout`（页头 + 左侧 `set-nav` + 右侧 `set-body`），
/// 与移动/工位外壳的「56px 顶栏 + 256px 侧栏」不是一套。托管时有桌面
/// 标题栏与侧栏，再画一层就是双顶栏双竖轨；因此这里只保留页面级导航，
/// 顶部品牌/搜索/通知/账户全部交给桌面壳。
class _DesktopAdminShell extends ConsumerWidget {
  const _DesktopAdminShell({
    required this.section,
    required this.onSectionChanged,
    required this.child,
  });

  final AdminSection section;
  final ValueChanged<AdminSection> onSectionChanged;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final permissions =
        ref.watch(authSessionProvider).value?.user?.permissions ??
        const <String>{};
    final user = ref.watch(authSessionProvider).value?.user;
    final width = MediaQuery.sizeOf(context).width;
    final horizontal = (width * 0.03).clamp(
      DesktopMetrics.pageHorizontalMin,
      DesktopMetrics.pageHorizontalMax,
    );
    // 样例 `.set-nav` 是 5 个分区按钮，不再按组展开成 10 行。
    final primary = AdminSection.visiblePrimary(permissions);
    final summary = ref.watch(adminConsoleControllerProvider).asData?.value;
    final operationsIssueCount =
        summary == null ? 0 : summary.tasks.failed + summary.tasks.dlq;
    final skin = DesktopSkin.of(context);
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    final navRadius = BorderRadius.circular(DesktopMetrics.radiusCard);
    Widget wrapNavSurface(
      Widget navChild, {
      EdgeInsetsGeometry padding = const EdgeInsets.all(8),
    }) {
      final box = Container(
        padding: padding,
        decoration: skin.cardDecorationFor(
          solid: solidSurface,
          backdropActive: backdropActive,
          borderRadius: navRadius,
        ),
        child: DesktopSurfaceContext(onCardSurface: true, child: navChild),
      );
      if (backdropActive && !solidSurface) {
        return DesktopGlassSurface(
          borderRadius: navRadius,
          blur: 22,
          saturation: skin.isDark ? 1.3 : 1.36,
          child: box,
        );
      }
      return box;
    }

    final bottomClearance = DesktopMetrics.playerBarClearanceFor(width);
    final maxWidth = DesktopMetrics.adminMaxWidthFor(width);
    // 居中自适应限宽（1320 / 2K 1420 / 4K 1520），避免放大或超宽屏铺满整屏拉坏比例；
    // 右侧居中留白并入 _AdminShellBody 的滚动视图内边距，保证在最右缘滚轮滚动同样生效。
    return MetaData(
      behavior: HitTestBehavior.opaque,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final extraSide =
              constraints.maxWidth > maxWidth
                  ? (constraints.maxWidth - maxWidth) / 2
                  : 0.0;
          final sidePad = horizontal + extraSide;
          return Padding(
            padding: EdgeInsets.fromLTRB(
              sidePad,
              DesktopMetrics.pageTopPaddingCompact,
              0,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.only(right: sidePad),
                  child: DesktopPageHead(
                    eyebrow:
                        '${(user?.displayName ?? user?.username ?? '').toUpperCase()}'
                        ' · ${adminRoleDisplayName(l10n, user?.role ?? AdminRoles.superAdmin).toUpperCase()}',
                    title: l10n.adminConsole,
                    subtitle: l10n.adminConsoleSubtitle,
                  ),
                ),
                Expanded(
                  child:
                      width <= 1180
                          // 对齐原型 desktop.css:493：视口 <= 1180px 折叠为顶部横排导航 + 单列内容。
                          ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                padding: EdgeInsets.fromLTRB(0, 0, sidePad, 12),
                                child: wrapNavSurface(
                                  Wrap(
                                    spacing: 4,
                                    runSpacing: 4,
                                    children: [
                                      for (final item in primary)
                                        ConstrainedBox(
                                          constraints: const BoxConstraints(
                                            minWidth: 108,
                                          ),
                                          child: _DesktopAdminNavItem(
                                            section: item,
                                            label: _sectionGroupLabel(
                                              l10n,
                                              item.group,
                                            ),
                                            selected:
                                                item.group == section.group,
                                            compactPill: true,
                                            badgeCount:
                                                item.group ==
                                                        AdminSectionGroup
                                                            .operations
                                                    ? operationsIssueCount
                                                    : 0,
                                            onTap: () => onSectionChanged(item),
                                          ),
                                        ),
                                    ],
                                  ),
                                  padding: const EdgeInsets.all(6),
                                ),
                              ),
                              Expanded(
                                child: _AdminShellBody(
                                  section: section,
                                  isWide: false,
                                  isUltraWide: false,
                                  desktopEmbedded: true,
                                  extraRightPadding: sidePad,
                                  bottomClearance: bottomClearance,
                                  child: child,
                                ),
                              ),
                            ],
                          )
                          : Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 224,
                                child: SingleChildScrollView(
                                  padding: EdgeInsets.only(
                                    bottom: bottomClearance,
                                  ),
                                  child: wrapNavSurface(
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        for (final item in primary)
                                          _DesktopAdminNavItem(
                                            section: item,
                                            label: _sectionGroupLabel(
                                              l10n,
                                              item.group,
                                            ),
                                            selected:
                                                item.group == section.group,
                                            badgeCount:
                                                item.group ==
                                                        AdminSectionGroup
                                                            .operations
                                                    ? operationsIssueCount
                                                    : 0,
                                            onTap: () => onSectionChanged(item),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 24),
                              Expanded(
                                child: _AdminShellBody(
                                  section: section,
                                  isWide: true,
                                  isUltraWide: false,
                                  desktopEmbedded: true,
                                  extraRightPadding: sidePad,
                                  bottomClearance: bottomClearance,
                                  child: child,
                                ),
                              ),
                            ],
                          ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DesktopAdminNavItem extends StatelessWidget {
  const _DesktopAdminNavItem({
    required this.section,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badgeCount = 0,
    this.compactPill = false,
  });

  final AdminSection section;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;
  final bool compactPill;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final activeBg = skin.accentWash(skin.isDark ? 0.16 : 0.12);
    final activeBorder = skin.accentWash(skin.isDark ? 0.30 : 0.24);
    final navIconColor = selected ? skin.accent : skin.text2;
    final navTextColor = selected ? skin.text : skin.text2;
    return Padding(
      padding: EdgeInsets.only(bottom: compactPill ? 0 : 2),
      child: DesktopFocusOutline(
        radius: DesktopMetrics.radiusButton,
        onActivate: onTap,
        child: DesktopHover(
          builder:
              (context, hovered) => GestureDetector(
                onTap: onTap,
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: DesktopMotion.of(context, DesktopMotion.fast),
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  decoration: BoxDecoration(
                    color:
                        selected
                            ? activeBg
                            : hovered
                            ? skin.raise
                            : Colors.transparent,
                    borderRadius: BorderRadius.circular(
                      DesktopMetrics.radiusButton,
                    ),
                    border: Border.all(
                      color: selected ? activeBorder : Colors.transparent,
                    ),
                  ),
                  child: Row(
                    mainAxisSize:
                        compactPill ? MainAxisSize.min : MainAxisSize.max,
                    children: [
                      Icon(_iconFor(section), size: 16, color: navIconColor),
                      const SizedBox(width: 10),
                      if (compactPill)
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DesktopType.dense(navTextColor).copyWith(
                              fontWeight:
                                  selected ? FontWeight.w600 : FontWeight.w500,
                            ),
                          ),
                        )
                      else
                        Expanded(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DesktopType.dense(navTextColor).copyWith(
                              fontWeight:
                                  selected ? FontWeight.w600 : FontWeight.w500,
                            ),
                          ),
                        ),
                      if (badgeCount > 0) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: skin.bad.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(
                              DesktopMetrics.radiusPill,
                            ),
                            border: Border.all(
                              color: skin.bad.withValues(alpha: 0.36),
                            ),
                          ),
                          child: Text(
                            '$badgeCount',
                            style: DesktopType.caption(
                              skin.bad,
                            ).copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
        ),
      ),
    );
  }
}

/// 根路由平板外壳：触控分组轨 + 连续内容区，不复用桌面悬停轨或六格底栏。
class _TabletAdminShell extends ConsumerWidget {
  const _TabletAdminShell({
    required this.section,
    required this.onSectionChanged,
    required this.child,
  });

  final AdminSection section;
  final ValueChanged<AdminSection> onSectionChanged;
  final Widget child;

  static const _railWidth = 208.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final permissions =
        ref.watch(authSessionProvider).value?.user?.permissions ??
        const <String>{};
    final primary = AdminSection.visiblePrimary(permissions);
    return MobileEnvironmentScope(
      child: Builder(
        builder: (envContext) {
          final env = envContext.env;
          return Scaffold(
            backgroundColor: env.stageSolid,
            body: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SafeArea(
                  right: false,
                  child: SizedBox(
                    key: const ValueKey<String>('admin-tablet-navigation'),
                    width: _railWidth,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: env.navGlass,
                        border: Border(right: BorderSide(color: env.line13)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const _TabletRailHeader(),
                          Expanded(
                            child: ListView(
                              padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    10,
                                    8,
                                    10,
                                    12,
                                  ),
                                  child: Text(
                                    AppLocalizations.of(
                                      envContext,
                                    ).adminConsole,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: env.groupLabelInk,
                                      fontSize: AppTypography.labelSmall,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                for (final item in primary)
                                  _TabletGroupItem(
                                    section: item,
                                    selected: item.group == section.group,
                                    onTap: () => onSectionChanged(item),
                                  ),
                              ],
                            ),
                          ),
                          const _TabletStorageStatus(),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _TabletAdminTopBar(section: section),
                      Expanded(
                        child: SafeArea(
                          top: false,
                          child: MobileConstrainedContent(
                            child: _AdminShellBody(
                              section: section,
                              isWide: false,
                              isUltraWide: false,
                              bottomClearance: 24,
                              child: child,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TabletRailHeader extends StatelessWidget {
  const _TabletRailHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.env.line07)),
      ),
      child: Row(
        children: [
          const BrandLogo.sidebar(),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              AppLocalizations.of(context).adminShellTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.env.ink,
                fontSize: AppTypography.titleSmall,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabletStorageStatus extends ConsumerWidget {
  const _TabletStorageStatus();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final storage =
        ref.watch(adminConsoleControllerProvider).asData?.value.storage;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: env.line07)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.adminStorageOverview,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: env.groupLabelInk,
              fontSize: AppTypography.labelSmall,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            storage == null ? '—' : formatFileSize(storage.usedBytes),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: env.ink,
              fontSize: AppTypography.titleSmall,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            storage == null
                ? '—'
                : l10n.adminStorageFileCount(storage.fileCount),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: env.inkMuted,
              fontSize: AppTypography.labelMicro,
            ),
          ),
        ],
      ),
    );
  }
}

class _TabletGroupItem extends StatelessWidget {
  const _TabletGroupItem({
    required this.section,
    required this.selected,
    required this.onTap,
  });

  final AdminSection section;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Semantics(
        key: ValueKey<String>('admin-tablet-group-${section.group.name}'),
        button: true,
        selected: selected,
        child: Material(
          color: selected ? env.surfaceTint : Colors.transparent,
          borderRadius: BorderRadius.circular(MobileLayoutTokens.radius),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(MobileLayoutTokens.radius),
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(MobileLayoutTokens.radius),
                border: Border.all(
                  color:
                      selected
                          ? env.accentInk.withValues(alpha: 0.24)
                          : Colors.transparent,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _iconFor(section),
                    size: 22,
                    color: selected ? env.accentInk : env.inkMuted,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _sectionGroupLabel(
                        AppLocalizations.of(context),
                        section.group,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected ? env.ink : env.inkMuted,
                        fontSize: AppTypography.bodyMedium,
                        height: 1.25,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabletAdminTopBar extends ConsumerWidget {
  const _TabletAdminTopBar({required this.section});

  final AdminSection section;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return WorkbenchTopBar(
      surfaceColor: context.env.navGlass,
      borderColor: context.env.line13,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          key: const ValueKey<String>('admin-tablet-top-bar'),
          children: [
            IconButton(
              onPressed: () => _backToPortal(context),
              icon: const Icon(Icons.arrow_back_rounded),
              tooltip: l10n.profileBackTooltip,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                _sectionTitle(l10n, section),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.env.ink,
                  fontSize: AppTypography.titleSmall,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            DesktopChromeOnly(child: NotificationIcon(size: 20)),
            DesktopChromeOnly(child: UserAvatarMenu()),
            IconButton(
              onPressed: () => _showTabletSearch(context),
              icon: const Icon(Icons.search_rounded),
              tooltip: l10n.adminSearchHint,
            ),
            IconButton(
              onPressed: () => _showTabletSections(context),
              icon: const Icon(Icons.menu_rounded),
              tooltip: l10n.adminOpenMenu,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showTabletSearch(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final ambience = MobileSheetAmbience.capture(context);
    await showMobileModalSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: context.env.modalScrim,
      builder:
          (sheetContext) => MobileSheetSemantics(
            child: ambience.wrap(
              Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
                ),
                child: Builder(
                  builder: (innerContext) {
                    final env = innerContext.env;
                    return ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: 520,
                        maxHeight:
                            MediaQuery.sizeOf(sheetContext).height * 0.72,
                      ),
                      child: MobileModalGlassShell(
                        child: SafeArea(
                          top: false,
                          bottom: !isMobileTabletModal(innerContext),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  8,
                                  12,
                                  8,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        l10n.adminSearchHint,
                                        style: TextStyle(
                                          color: env.ink,
                                          fontSize: AppTypography.titleMedium,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: l10n.coreClose,
                                      onPressed:
                                          () =>
                                              Navigator.of(sheetContext).pop(),
                                      icon: const Icon(Icons.close_rounded),
                                    ),
                                  ],
                                ),
                              ),
                              Divider(height: 1, color: env.line07),
                              const Padding(
                                padding: EdgeInsets.all(16),
                                child: _AdminSearchField(autofocus: true),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
    );
  }

  Future<void> _showTabletSections(BuildContext context) {
    final ambience = MobileSheetAmbience.capture(context);
    return showMobileModalSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: context.env.modalScrim,
      builder:
          (sheetContext) => MobileSheetSemantics(
            child: ambience.wrap(_MobileAdminSectionSheet(selected: section)),
          ),
    );
  }
}
