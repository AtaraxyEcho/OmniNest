import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
import 'package:omninest/app/desktop/widgets/desktop_focus_outline.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/widgets/desktop_chrome_only.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/realtime_providers.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/control_tokens.dart';
import 'package:omninest/app/theme/feature/admin_colors.dart';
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
import 'package:omninest/features/admin/presentation/theme/admin_workstation_theme.dart';
import 'package:omninest/features/admin/presentation/widgets/admin_status_dot.dart';
import 'package:omninest/core/widgets/brand_logo.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';

part 'admin_shell_desktop.dart';
part 'admin_shell_navigation.dart';

/// 分区切换的纯淡入时长；系统要求减少动态效果时由 `MotionToken.reduced` 归零。
const Duration _sectionFadeDuration = Duration(milliseconds: 160);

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
          final isWide =
              omniCanvasFormOf(context, constraints) ==
              OmniCanvasForm.desktopRail;
          final isUltraWide = constraints.maxWidth >= 1920;
          final l10n = AppLocalizations.of(context);
          final scheme = Theme.of(context).colorScheme;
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
          return PopScope(
            canPop: true,
            child: Scaffold(
              backgroundColor: isWide ? Colors.transparent : scheme.surface,
              extendBody: true,
              bottomNavigationBar:
                  isWide
                      ? null
                      : NavigationBar(
                        height: 64,
                        elevation: 0,
                        backgroundColor: scheme.surface,
                        indicatorColor: Colors.transparent,
                        surfaceTintColor: Colors.transparent,
                        selectedIndex: _adminDockIndex(section),
                        onDestinationSelected: (i) {
                          final target = _adminDockSection(i);
                          if (target != null && target != section) {
                            onSectionChanged(target);
                          }
                        },
                        destinations: [
                          NavigationDestination(
                            icon: Icon(Icons.dashboard_customize_outlined),
                            selectedIcon: Icon(Icons.dashboard_customize),
                            label: l10n.adminGroupOverview,
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.badge_outlined),
                            selectedIcon: Icon(Icons.badge),
                            label: l10n.adminGroupIdentity,
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.video_library_outlined),
                            selectedIcon: Icon(Icons.video_library),
                            label: l10n.adminGroupLibrary,
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.task_alt_outlined),
                            selectedIcon: Icon(Icons.task_alt),
                            label: l10n.adminGroupOperations,
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.tune_outlined),
                            selectedIcon: Icon(Icons.tune),
                            label: l10n.adminGroupConfiguration,
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.dns_outlined),
                            selectedIcon: Icon(Icons.dns),
                            label: l10n.adminGroupStorage,
                          ),
                        ],
                      ),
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

class _AdminShellBody extends StatelessWidget {
  const _AdminShellBody({
    required this.section,
    required this.isWide,
    required this.isUltraWide,
    required this.child,
  });

  final AdminSection section;
  final bool isWide;
  final bool isUltraWide;
  final Widget child;

  /// 需要填满剩余空间的页面（如带 TabBarView 的日志中心）。
  static const Set<AdminSection> _fillSections = {
    AdminSection.logs,
    AdminSection.tasks,
  };

  @override
  Widget build(BuildContext context) {
    final padding = EdgeInsets.fromLTRB(
      isWide ? 40 : 18,
      32,
      isWide ? 40 : 18,
      isWide ? DesktopMetrics.playerBarClearance : 92,
    );
    // 规范：侧栏切换联动主区 160ms 纯淡入，不做位移动画。
    final content = AnimatedSwitcher(
      duration: MotionToken.reduced(context, _sectionFadeDuration),
      switchInCurve: MotionToken.curve,
      switchOutCurve: MotionToken.curveIn,
      // 分区切换会整棵替换内容，退场子树排除语义。
      layoutBuilder: excludeExitingSemanticsStack,
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: animation,
          alwaysIncludeSemantics: true,
          child: child,
        );
      },
      child: Align(
        key: ValueKey(section),
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          // 超宽屏（≥1920）解除内容宽度上限，充分利用 4K 全屏空间；
          // 常规宽度仍居中限宽 1920，宽屏下高密表格优先铺满工作区，
          // 避免两侧大块空白（旧 1600 上限与表格 maxTableWidth 双重收窄
          // 曾导致列表居中且两侧留白）。
          constraints: BoxConstraints(
            maxWidth: isUltraWide ? double.infinity : 1920,
          ),
          child: child,
        ),
      ),
    );
    // 桌面统一壳下 6 个分区全部由外层统一滚动，卡片随内容自然自适应高度（对齐样例 Admin.tsx）；
    // 仅移动/独立工位下带 TabBarView 的日志中心与任务队列沿用 fill 模式。
    if (!DesktopShellScope.isHosted(context) &&
        _fillSections.contains(section)) {
      return Padding(padding: padding, child: content);
    }
    return SingleChildScrollView(padding: padding, child: content);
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
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder:
          (context) => MobileSheetSemantics(
            child: _MobileAdminSectionSheet(selected: section),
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
    final scheme = Theme.of(context).colorScheme;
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
      ).copyWith(
        // 快捷键帽移入框内：等宽 mono 徽标，点击聚焦输入框。
        suffixIcon: Tooltip(
          message: AppLocalizations.of(context).adminSearchHint,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _focusNode.requestFocus(),
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  topBarSearchKeycapLabel,
                  style: TextStyle(
                    fontFamily: AppTypography.monoFamily,
                    fontFamilyFallback: AppTypography.monoFamilyFallback,
                    fontSize: AppTypography.labelMicro,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        ),
        // suffix 盒与 32px 槽同高：键帽文字垂直居中的关键
        //（minHeight:0 会让 suffix 内容贴顶，正文随之上浮）。
        suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 32),
        suffixStyle: const TextStyle(),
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
    final scheme = Theme.of(context).colorScheme;
    final permissions =
        ref.watch(authSessionProvider).value?.user?.permissions ??
        const <String>{};
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        border: Border(top: BorderSide(color: scheme.outline)),
      ),
      child: Material(
        type: MaterialType.transparency,
        clipBehavior: Clip.antiAlias,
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
                              ? scheme.onSurface
                              : scheme.onSurfaceVariant,
                    ),
                    title: Text(
                      _sectionGroupLabel(l10n, item.group),
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontWeight:
                            item.group == selected.group
                                ? FontWeight.w700
                                : FontWeight.w500,
                      ),
                    ),
                    selected: item.group == selected.group,
                    selectedTileColor: scheme.surfaceContainerHighest,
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
      ),
    );
  }
}
