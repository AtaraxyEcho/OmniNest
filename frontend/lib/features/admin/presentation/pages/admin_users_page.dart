import 'dart:math';
import 'package:omninest/core/widgets/workstation_pagination_bar.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/admin_colors.dart';
import 'package:omninest/core/utils/file_size_formatter.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
import 'package:omninest/app/desktop/widgets/desktop_select.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/core/widgets/workstation_dialog.dart';
import 'package:omninest/features/admin/application/admin_console_controller.dart';
import 'package:omninest/features/admin/application/admin_operations_controller.dart';
import 'package:omninest/features/admin/application/admin_user_controller.dart';
import 'package:omninest/features/admin/domain/admin_user.dart';
import 'package:omninest/features/admin/domain/admin_operations.dart';
import 'package:omninest/features/admin/presentation/widgets/admin_common_widgets.dart';
import 'package:omninest/features/admin/presentation/widgets/admin_desktop_kit.dart';
import 'package:omninest/features/admin/presentation/widgets/admin_list_components.dart';
import 'package:omninest/features/admin/presentation/widgets/admin_redesign_components.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';

part 'admin_user_form_dialogs.dart';
part 'admin_users_desktop.dart';

/// 角色编码到本地化名称的映射，未知编码原样返回。
String adminRoleDisplayName(AppLocalizations l10n, String role) {
  return switch (role) {
    AdminRoles.superAdmin => l10n.adminRoleSuperAdmin,
    AdminRoles.admin => l10n.adminRoleAdmin,
    AdminRoles.member => l10n.adminRoleMember,
    AdminRoles.guest => l10n.adminRoleGuest,
    _ => role,
  };
}

/// 用户状态到本地化名称的映射，未知状态原样返回。
String adminUserStatusDisplayName(AppLocalizations l10n, String status) {
  return switch (status) {
    AdminUserStatus.active => l10n.adminUserStatusActive,
    AdminUserStatus.disabled => l10n.adminUserStatusDisabled,
    _ => status,
  };
}

/// 用户行头像：有图片时圆形裁切，加载失败或无图回退显示名首字块。
///
/// 移动表格沿用 26px；桌面用户行用 30px（样例 `.avatar`），只放大尺寸，
/// 配色仍取当前主题，避免把桌面皮肤带进移动布局。
class _UserAvatar extends StatelessWidget {
  const _UserAvatar({
    required this.imageUrl,
    required this.fallbackText,
    this.size = 26,
    this.circle = false,
  });

  final String? imageUrl;
  final String fallbackText;
  final double size;

  /// 样例 `.avatar` 是圆形；移动表格保留原方块底，避免顺带改掉移动视觉。
  final bool circle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final initial =
        fallbackText.trim().isEmpty
            ? '?'
            : fallbackText.trim().characters.first;
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
      ),
      child: Text(
        initial.toUpperCase(),
        style: TextStyle(
          fontSize: circle ? 13 : AppTypography.labelSmall,
          fontWeight: FontWeight.w600,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
    if (imageUrl == null || imageUrl!.isEmpty) {
      return fallback;
    }
    // 头像按实际显示尺寸解码：后端允许上传 5MB 原图，直接解码会在图片缓存里
    // 驻留整张高清位图，翻页浏览用户列表时迅速放大内存占用。
    final cacheSide = (size * MediaQuery.devicePixelRatioOf(context)).round();
    return ClipOval(
      child: Image.network(
        imageUrl!,
        width: size,
        height: size,
        cacheWidth: cacheSide,
        cacheHeight: cacheSide,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}

/// 用户管理页 — 全局口径指标卡 + 服务端分页用户表。
///
/// 指标卡与角色 chips 的计数取控制台 summary（全库口径），不再使用
/// 当前页子集；搜索与角色筛选直传后端分页接口。
class AdminUsersPage extends ConsumerWidget {
  const AdminUsersPage({required this.state, super.key});

  final AdminUserState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // 顶栏全局搜索接入：使用 ref.listen 随 Widget 生命周期自动清理，避免 build 期 listenManual 泄漏。
    ref.listen<String>(adminSearchProvider, (previous, next) {
      ref.read(adminUserControllerProvider.notifier).setSearchTerm(next);
    });
    if (DesktopShellScope.isHosted(context)) {
      // 样例的 Identity 分区没有指标条：卡片自带头部计数，再摆四张
      // 工位指标卡会与概览重复，也把移动口径的组件带进桌面。
      return _DesktopUsersPanel(state: state);
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminPageHeader(
          title: l10n.adminUserManagement,
          subtitle: l10n.adminUserManagementSubtitle,
        ),
        const SizedBox(height: 24),
        const _UserMetricCards(),
        const SizedBox(height: 24),
        _UserManagementPanel(state: state),
      ],
    );
  }
}

/// 全局口径指标卡：用户总数与角色分布取控制台 summary 的 roleCounts。
class _UserMetricCards extends ConsumerWidget {
  const _UserMetricCards();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final adminColors = context.adminColors;
    // 侧栏存储卡与概览共用该 provider，此处 watch 不会产生额外请求。
    final users = ref.watch(adminConsoleControllerProvider).asData?.value.users;
    final roleCount = users?.roleCount ?? (String role) => 0;
    final total = users?.total;
    return AdminResponsiveMetricGrid(
      children: [
        AdminMetricCard(
          title: l10n.adminTotalUsers,
          value: total?.toString() ?? '—',
          detail: l10n.adminDatabaseAccounts,
          icon: Icons.badge_outlined,
          supporting: [
            AdminMetricMiniStat(
              label: l10n.adminActive,
              value: users?.active.toString() ?? '—',
            ),
            AdminMetricMiniStat(
              label: l10n.adminStatusDisabled,
              value: users?.disabled.toString() ?? '—',
            ),
          ],
        ),
        AdminMetricCard(
          title: l10n.adminSuperAdmin,
          value: roleCount(AdminRoles.superAdmin).toString(),
          detail: l10n.adminHighestPrivilege,
          icon: Icons.workspace_premium_outlined,
          supporting: [
            _MetricNoteChip(
              icon: Icons.lock_outline,
              label: l10n.adminSuperAdminDisableNote,
            ),
          ],
        ),
        AdminMetricCard(
          title: l10n.adminRoleAdmin,
          value: roleCount(AdminRoles.admin).toString(),
          detail: l10n.adminSystemMaintenance,
          icon: Icons.admin_panel_settings_outlined,
          supporting: [
            AdminMetricMiniStat(
              label: l10n.adminAssignableRoles,
              value: '${AdminRoles.manageableRoles.length}',
            ),
          ],
        ),
        AdminMetricCard(
          title: l10n.adminMemberGuest,
          value:
              '${roleCount(AdminRoles.member)} / ${roleCount(AdminRoles.guest)}',
          detail: l10n.adminBusinessAccess,
          icon: Icons.groups_2_outlined,
          accent: adminColors.success,
          supporting: [
            AdminMetricMiniStat(
              label: l10n.adminRoleMember,
              value: roleCount(AdminRoles.member).toString(),
            ),
            AdminMetricMiniStat(
              label: l10n.adminRoleGuest,
              value: roleCount(AdminRoles.guest).toString(),
            ),
          ],
        ),
      ],
    );
  }
}

/// 指标卡说明 chip：与 [AdminMetricMiniStat] 同几何的静态说明标签，
/// 用于超管卡“不可禁用”等提示，对应样板中数值下方的着色说明行。
class _MetricNoteChip extends StatelessWidget {
  const _MetricNoteChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final color = context.adminColors.success;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 5),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UserManagementPanel extends ConsumerWidget {
  const _UserManagementPanel({required this.state});

  final AdminUserState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final controller = ref.read(adminUserControllerProvider.notifier);
    final summary = ref.watch(adminConsoleControllerProvider).asData?.value;
    final roleCount = summary?.users.roleCount ?? (String role) => 0;
    return AdminInfoPanel(
      title: l10n.adminAccountList,
      subtitle: l10n.adminAccountListSubtitle,
      trailing: FilledButton.icon(
        onPressed:
            () => showResponsiveDialog(
              context: context,
              builder: (context) => const _CreateUserDialog(),
            ),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: Text(l10n.adminCreateUser),
      ),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilterChip(
              selected: state.roleFilter == 'ALL',
              label: Text('${l10n.adminAll} (${summary?.users.total ?? 0})'),
              onSelected: (_) => controller.setRoleFilter('ALL'),
            ),
            for (final role in AdminRoles.allRoles)
              FilterChip(
                selected: state.roleFilter == role,
                label: Text(
                  '${adminRoleDisplayName(l10n, role)} (${roleCount(role)})',
                ),
                onSelected: (_) => controller.setRoleFilter(role),
              ),
          ],
        ),
        const SizedBox(height: 18),
        if (state.hasSelection) ...[
          _BatchActionBar(
            selectedCount: state.selectedIds.length,
            // 选中集混合两种状态时两个动作并存，各自只作用于对应状态的用户。
            hasActive: state.users
                .where((user) => state.selectedIds.contains(user.id))
                .any((user) => user.isActive),
            hasDisabled: state.users
                .where((user) => state.selectedIds.contains(user.id))
                .any((user) => !user.isActive),
            onBatchDisable:
                () => _batchUpdateUserStatus(
                  context,
                  ref,
                  state.users
                      .where(
                        (user) =>
                            state.selectedIds.contains(user.id) &&
                            user.isActive,
                      )
                      .toList(),
                  disabling: true,
                ),
            onBatchEnable:
                () => _batchUpdateUserStatus(
                  context,
                  ref,
                  state.users
                      .where(
                        (user) =>
                            state.selectedIds.contains(user.id) &&
                            !user.isActive,
                      )
                      .toList(),
                  disabling: false,
                ),
            onClear: controller.clearSelection,
          ),
          const SizedBox(height: 12),
        ],
        AdminDataTable(
          // 可排序列的 key 直接使用后端排序字段（白名单内的实体属性名）。
          columns: [
            AdminListColumn(
              key: 'username',
              label: l10n.adminUserColumn,
              flex: 2,
              sortable: true,
            ),
            AdminListColumn(
              key: 'email',
              label: l10n.adminEmail,
              flex: 2,
              sortable: true,
            ),
            AdminListColumn(key: 'roles', label: l10n.adminRole, flex: 1),
            AdminListColumn(
              key: 'createdAt',
              label: l10n.adminUserCreatedAtColumn,
              minWidth: 150,
              sortable: true,
            ),
            AdminListColumn(
              key: 'twoFactor',
              label: l10n.adminUserTwoFactorColumn,
              minWidth: 88,
            ),
            AdminListColumn(
              key: 'usedBytes',
              label: l10n.adminUserQuotaUsageColumn,
              minWidth: 132,
              numeric: true,
              sortable: true,
            ),
            AdminListColumn(
              key: 'status',
              label: l10n.adminStatusColumn,
              minWidth: 96,
              sortable: true,
            ),
          ],
          minTableWidth: 1240,
          actionColumnWidth: 240,
          showCheckboxes: true,
          isChecked:
              (index) => state.selectedIds.contains(state.users[index].id),
          isCheckDisabled: (index) => state.users[index].isSuperAdmin,
          checkDisabledTooltip:
              (index) =>
                  state.users[index].isSuperAdmin
                      ? l10n.adminUserProtectedTooltip
                      : null,
          onRowCheck:
              (index, value) =>
                  controller.toggleSelection(state.users[index].id),
          sort: AdminListSort(
            columnKey: state.sortField,
            ascending: state.sortAscending,
          ),
          onSort:
              (columnKey, ascending) =>
                  controller.setSort(columnKey, ascending),
          allChecked:
              state.users.any((u) => !u.isSuperAdmin) &&
              state.users
                  .where((u) => !u.isSuperAdmin)
                  .every((u) => state.selectedIds.contains(u.id)),
          someChecked: state.hasSelection,
          onCheckAll: (_) => controller.selectAllVisible(),
          rowCount: state.users.length,
          rowCellsBuilder:
              (context, index) => _buildUserCells(context, state.users[index]),
          actionsBuilder:
              (context, index) =>
                  _buildUserActions(context, ref, state.users[index]),
          emptyState: AdminListEmptyState(
            // 区分“系统内暂无用户”与“当前筛选无匹配”两种空态。
            message:
                state.query.isEmpty && state.roleFilter == 'ALL'
                    ? l10n.adminNoUsers
                    : l10n.adminNoMatch,
            actionLabel:
                state.query.isEmpty && state.roleFilter == 'ALL'
                    ? null
                    : l10n.adminClearFilters,
            onAction: controller.clearFilters,
          ),
        ),
        WorkstationPaginationBar(
          currentPage: state.page,
          totalPages: max(state.totalPages, 1),
          totalElements: state.totalElements,
          rowsPerPage: state.pageSize,
          onPageChanged: controller.setPage,
          onRowsPerPageChanged: controller.setPageSize,
        ),
      ],
    );
  }

  List<Widget> _buildUserCells(BuildContext context, AdminUser user) {
    final l10n = AppLocalizations.of(context);
    final adminColors = context.adminColors;
    final scheme = Theme.of(context).colorScheme;
    return [
      Row(
        children: [
          _UserAvatar(imageUrl: user.avatarUrl, fallbackText: user.title),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AdminCellText(
                  user.title,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                AdminCellText(
                  '@${user.username}',
                  style: TextStyle(
                    fontFamily: AppTypography.monoFamily,
                    fontFamilyFallback: AppTypography.monoFamilyFallback,
                    fontSize: AppTypography.labelSmall,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      AdminCellText(
        user.email ?? l10n.adminNotSetEmail,
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(color: adminColors.onSurfaceVariant),
      ),
      // 多角色只展示首枚徽标 + "+n" 计数（tooltip 罗列全部角色与权限数），
      // 避免 Wrap 换行把行高撑得参差不齐。
      Tooltip(
        message: _rolesTooltipMessage(l10n, user),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (user.roles.isNotEmpty)
              AdminStatusTag(
                label: adminRoleDisplayName(l10n, user.roles.first),
                tone: _roleTone(user.roles.first),
              ),
            if (user.roles.length > 1) ...[
              const SizedBox(width: 4),
              Text(
                '+${user.roles.length - 1}',
                style: TextStyle(
                  fontFamily: AppTypography.monoFamily,
                  fontFamilyFallback: AppTypography.monoFamilyFallback,
                  fontSize: AppTypography.labelSmall,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
      AdminCellText(
        _formatCreatedAt(user.createdAt),
        tooltipMessage: user.createdAt,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          fontFamily: AppTypography.monoFamily,
          fontFamilyFallback: AppTypography.monoFamilyFallback,
          color: scheme.onSurfaceVariant,
        ),
      ),
      AdminStatusTag(
        label:
            user.twoFactorEnabled
                ? l10n.profileTwoFactorEnabled
                : l10n.profileTwoFactorDisabled,
        tone:
            user.twoFactorEnabled ? AdminTagTone.success : AdminTagTone.neutral,
      ),
      _QuotaUsageCell(user: user),
      AdminStatusTag(
        label: adminUserStatusDisplayName(l10n, user.status),
        tone: user.isActive ? AdminTagTone.success : AdminTagTone.error,
      ),
    ];
  }

  /// 创建时间紧凑展示：本地时区 yyyy-MM-dd HH:mm；空值/解析失败回退原文。
  String _formatCreatedAt(String? raw) {
    if (raw == null || raw.isEmpty) {
      return '-';
    }
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) {
      return raw;
    }
    final local = parsed.toLocal();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)}';
  }

  /// 角色列 tooltip：全部角色名 + 权限计数；两者皆空时回退占位符，
  /// 避免空文案触发 Tooltip 断言。
  String _rolesTooltipMessage(AppLocalizations l10n, AdminUser user) {
    final parts = [
      for (final role in user.roles) adminRoleDisplayName(l10n, role),
      if (user.permissions.isNotEmpty)
        l10n.adminUserPermissionsCount(user.permissions.length),
    ];
    return parts.isEmpty ? '-' : parts.join(' · ');
  }

  List<Widget> _buildUserActions(
    BuildContext context,
    WidgetRef ref,
    AdminUser user,
  ) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    if (user.isSuperAdmin) {
      return [
        Tooltip(
          message: l10n.adminUserProtectedTooltip,
          child: Text(
            l10n.adminUserProtected,
            style: TextStyle(
              fontFamily: AppTypography.monoFamily,
              fontFamilyFallback: AppTypography.monoFamilyFallback,
              fontSize: AppTypography.labelSmall,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      ];
    }
    return [
      AdminRowIconAction(
        tooltip: l10n.adminRole,
        icon: Icons.manage_accounts_outlined,
        onTap:
            () => showResponsiveDialog(
              context: context,
              builder: (context) => _EditUserRolesDialog(user: user),
            ),
      ),
      AdminRowIconAction(
        tooltip: l10n.adminQuota,
        icon: Icons.storage_outlined,
        onTap:
            () => showResponsiveDialog(
              context: context,
              builder: (context) => _EditQuotaDialog(user: user),
            ),
      ),
      AdminRowIconAction(
        tooltip: user.isActive ? l10n.adminDisable : l10n.adminEnabled,
        icon: user.isActive ? Icons.block_outlined : Icons.check_circle_outline,
        onTap: () => _confirmToggleStatus(context, ref, user),
      ),
      if (user.twoFactorEnabled)
        AdminRowIconAction(
          tooltip: l10n.adminResetTwoFactor,
          icon: Icons.lock_reset_outlined,
          onTap: () => _confirmResetTwoFactor(context, ref, user),
        ),
      AdminRowIconAction(
        tooltip: l10n.adminDeleteUser,
        icon: Icons.delete_outline,
        color: context.adminColors.error,
        onTap: () => _confirmDeleteUser(context, ref, user),
      ),
    ];
  }

  Future<void> _confirmResetTwoFactor(
    BuildContext context,
    WidgetRef ref,
    AdminUser user,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showWorkstationConfirmDialog(
      context,
      title: l10n.adminResetTwoFactor,
      message: l10n.adminResetTwoFactorConfirmMessage(user.title),
      confirmLabel: l10n.adminResetTwoFactor,
      destructive: true,
    );
    if (!confirmed || !context.mounted) {
      return;
    }
    try {
      await ref
          .read(adminUserControllerProvider.notifier)
          .resetTwoFactor(user.id);
      if (context.mounted) {
        showOmniFeedback(
          context,
          l10n.adminResetTwoFactorSuccess,
          severity: OmniFeedbackSeverity.success,
        );
      }
    } catch (error) {
      if (context.mounted) {
        showOmniFeedback(
          context,
          userFacingErrorText(error, l10n: l10n),
          severity: OmniFeedbackSeverity.error,
        );
      }
    }
  }

  Future<void> _confirmToggleStatus(
    BuildContext context,
    WidgetRef ref,
    AdminUser user,
  ) async {
    final l10n = AppLocalizations.of(context);
    final disabling = user.isActive;
    final confirmed = await showWorkstationConfirmDialog(
      context,
      title:
          disabling
              ? l10n.adminUserDisableConfirmTitle
              : l10n.adminUserEnableConfirmTitle,
      message:
          disabling
              ? l10n.adminUserDisableConfirmMessage(user.title)
              : l10n.adminUserEnableConfirmMessage(user.title),
      confirmLabel: disabling ? l10n.adminDisable : l10n.adminEnabled,
      destructive: disabling,
    );
    if (!confirmed || !context.mounted) {
      return;
    }
    try {
      await ref
          .read(adminUserControllerProvider.notifier)
          .updateUserStatus(
            user.id,
            disabling ? AdminUserStatus.disabled : AdminUserStatus.active,
          );
    } catch (error) {
      if (context.mounted) {
        showOmniFeedback(
          context,
          userFacingErrorText(error, l10n: l10n),
          severity: OmniFeedbackSeverity.error,
        );
      }
    }
  }

  Future<void> _confirmDeleteUser(
    BuildContext context,
    WidgetRef ref,
    AdminUser user,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showWorkstationDestructiveConfirm(
      context,
      title: l10n.adminDeleteUser,
      message: l10n.adminDeleteUserConfirmMessage(user.title),
      confirmPhrase: user.username,
      confirmLabel: l10n.adminDeleteUser,
    );
    if (!confirmed || !context.mounted) {
      return;
    }
    try {
      await ref.read(adminUserControllerProvider.notifier).deleteUser(user.id);
    } catch (error) {
      if (context.mounted) {
        showOmniFeedback(
          context,
          userFacingErrorText(error, l10n: l10n),
          severity: OmniFeedbackSeverity.error,
        );
      }
    }
  }
}

AdminTagTone _roleTone(String role) {
  return switch (role) {
    AdminRoles.superAdmin => AdminTagTone.neutral,
    AdminRoles.admin => AdminTagTone.info,
    AdminRoles.member => AdminTagTone.success,
    _ => AdminTagTone.warning,
  };
}

/// 配额使用单元格：`已用 / 上限` mono 数值 + 底部 2px 使用率线。
/// 语义色仅在线上示警（≥85% 绯红、≥70% 琥珀，其余中性填充）；
/// 超级管理员与无上限账户按设计即为 ∞，只显示 `已用 / ∞` 不画线。
class _QuotaUsageCell extends StatelessWidget {
  const _QuotaUsageCell({required this.user});

  final AdminUser user;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final adminColors = context.adminColors;
    final unlimited = user.isSuperAdmin || user.isQuotaUnlimited;
    final text =
        '${formatFileSize(user.usedBytes)} / ${unlimited ? '∞' : formatFileSize(user.quotaBytes)}';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        AdminCellText(
          text,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontFamily: AppTypography.monoFamily,
            fontFamilyFallback: AppTypography.monoFamilyFallback,
            fontWeight: FontWeight.w600,
            color: unlimited ? adminColors.onSurfaceVariant : null,
          ),
        ),
        if (!unlimited) ...[
          const SizedBox(height: 3),
          Container(
            height: 2,
            width: double.infinity,
            color: scheme.surfaceContainerHighest,
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: user.quotaUsage.clamp(0.0, 1.0),
              child: ColoredBox(color: _usageLineColor(adminColors)),
            ),
          ),
        ],
      ],
    );
  }

  /// 使用率线颜色：接近上限才示警，健康区间保持中性填充。
  Color _usageLineColor(AdminColors adminColors) {
    final usage = user.quotaUsage;
    if (usage >= 0.85) {
      return adminColors.error;
    }
    if (usage >= 0.7) {
      return adminColors.warning;
    }
    return adminColors.onSurfaceVariant;
  }
}

class _BatchActionBar extends StatelessWidget {
  const _BatchActionBar({
    required this.selectedCount,
    required this.hasActive,
    required this.hasDisabled,
    required this.onBatchDisable,
    required this.onBatchEnable,
    required this.onClear,
  });

  final int selectedCount;

  /// 选中集包含活跃用户：显示“批量禁用”。
  final bool hasActive;

  /// 选中集包含已禁用用户：显示“批量启用”。
  final bool hasDisabled;

  final VoidCallback onBatchDisable;
  final VoidCallback onBatchEnable;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        // 左缘 2px 主色锚定线：选中态在页面中的视觉锚点，其余三边细线。
        border: Border(
          left: BorderSide(width: 2, color: scheme.primary),
          top: BorderSide(color: scheme.outlineVariant),
          right: BorderSide(color: scheme.outlineVariant),
          bottom: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Icon(Icons.checklist_rounded, size: 18),
          Text(
            l10n.adminSelectedUsers('$selectedCount'),
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
          ),
          if (hasActive)
            FilledButton.tonalIcon(
              onPressed: onBatchDisable,
              icon: Icon(Icons.block_outlined, size: 16, color: scheme.error),
              label: Text(l10n.adminBatchDisableUsers),
            ),
          if (hasDisabled)
            FilledButton.tonalIcon(
              onPressed: onBatchEnable,
              icon: const Icon(Icons.check_circle_outline_rounded, size: 16),
              label: Text(l10n.adminBatchEnableUsers),
            ),
          FilledButton.tonalIcon(
            onPressed:
                () => showResponsiveDialog(
                  context: context,
                  builder: (context) => const _BatchQuotaDialog(),
                ),
            icon: const Icon(Icons.storage_outlined, size: 16),
            label: Text(l10n.adminBatchQuota),
          ),
          TextButton.icon(
            onPressed: onClear,
            icon: const Icon(Icons.close_rounded, size: 16),
            label: Text(l10n.adminDeselect),
          ),
        ],
      ),
    );
  }
}

/// 批量启用/禁用：确认后走后端逐项端点，失败项不中断其余用户；
/// 完成反馈复用任务批量口径（成功/失败计数），有逐项原因时再展开明细。
Future<void> _batchUpdateUserStatus(
  BuildContext context,
  WidgetRef ref,
  List<AdminUser> targets, {
  required bool disabling,
}) async {
  if (targets.isEmpty) {
    return;
  }
  final l10n = AppLocalizations.of(context);
  final confirmed = await showWorkstationConfirmDialog(
    context,
    title: disabling ? l10n.adminBatchDisableUsers : l10n.adminBatchEnableUsers,
    message:
        disabling
            ? l10n.adminBatchDisableConfirmMessage('${targets.length}')
            : l10n.adminBatchEnableConfirmMessage('${targets.length}'),
    confirmLabel: disabling ? l10n.adminDisable : l10n.adminEnabled,
    destructive: disabling,
  );
  if (!confirmed || !context.mounted) {
    return;
  }
  try {
    final result = await ref
        .read(adminUserControllerProvider.notifier)
        .batchUpdateUserStatus(
          targets.map((user) => user.id).toList(),
          disabling ? AdminUserStatus.disabled : AdminUserStatus.active,
        );
    if (!context.mounted) {
      return;
    }
    showOmniFeedback(
      context,
      l10n.adminBatchCompleted(result.successCount, result.failedIds.length),
      severity:
          result.failedIds.isEmpty
              ? OmniFeedbackSeverity.success
              : OmniFeedbackSeverity.warning,
    );
    if (result.failureReasons.isNotEmpty) {
      await _showBatchFailureReasons(context, targets, result.failureReasons);
    }
  } catch (error) {
    if (context.mounted) {
      showOmniFeedback(
        context,
        userFacingErrorText(error, l10n: l10n),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }
}

/// 展示后端返回的逐项失败原因，避免管理端只看到失败数量。
Future<void> _showBatchFailureReasons(
  BuildContext context,
  List<AdminUser> targets,
  Map<String, String> reasons,
) async {
  final l10n = AppLocalizations.of(context);
  final rows = <Widget>[
    for (final target in targets)
      if (reasons.containsKey(target.id))
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text('${target.title}: ${reasons[target.id]}'),
        ),
  ];
  if (rows.isEmpty) {
    return;
  }
  await showWorkstationDialog<void>(
    context: context,
    builder:
        (dialogContext) => AlertDialog(
          title: Text(l10n.adminTaskErrorSummary),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: rows,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.coreClose),
            ),
          ],
        ),
  );
}

/// 用户编辑抽屉（样例 `AdminIdentity` 的 `Drawer`）：资料、角色、配额与状态同屏，
/// 保存时只提交真正变化的字段。
class _EditUserDrawer extends ConsumerStatefulWidget {
  const _EditUserDrawer({required this.user});

  final AdminUser user;

  @override
  ConsumerState<_EditUserDrawer> createState() => _EditUserDrawerState();
}

class _EditUserDrawerState extends ConsumerState<_EditUserDrawer> {
  late final Set<String> _roles = {...widget.user.roles};
  late final TextEditingController _displayName = TextEditingController(
    text: widget.user.displayName ?? widget.user.username,
  );
  late final TextEditingController _account = TextEditingController(
    text: widget.user.username,
  );
  late final TextEditingController _email = TextEditingController(
    text: widget.user.email ?? '',
  );
  late final TextEditingController _quota = TextEditingController(
    text:
        widget.user.isQuotaUnlimited
            ? ''
            : _gib(widget.user.quotaBytes).toStringAsFixed(1),
  );
  late bool _enabled = widget.user.status == AdminUserStatus.active;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _displayName.dispose();
    _account.dispose();
    _email.dispose();
    _quota.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final rolesAsync = ref.watch(adminRolesProvider);
    final currentUserId = ref.watch(adminCurrentUserIdProvider);
    final labels = <String, String>{
      for (final role in rolesAsync.asData?.value.roles ?? const [])
        role.code: role.name,
    };
    final selectable =
        <String>{
            for (final role in AdminRoles.allRoles)
              if (role != AdminRoles.superAdmin) role,
            ...labels.keys.where((role) => role != AdminRoles.superAdmin),
            ...widget.user.roles.where((role) => role != AdminRoles.superAdmin),
          }.toList()
          ..sort();
    final locked = widget.user.isSuperAdmin;
    final canDelete =
        !locked && (currentUserId == null || currentUserId != widget.user.id);
    return DesktopDrawerFrame(
      eyebrow: l10n.adminEditUser,
      title: widget.user.title,
      subtitle: '@${widget.user.username}',
      footer: Row(
        children: [
          if (canDelete)
            DesktopButton(
              label: l10n.adminDeleteUser,
              icon: DesktopIcons.trash,
              variant: DesktopButtonVariant.danger,
              onPressed:
                  _saving
                      ? null
                      : () async {
                        // 先在抽屉存活上下文内完成二次确认，确认后再关闭编辑抽屉，
                        // 防止先关抽屉导致 context.mounted 变 false 而静默中止删除。
                        final deleted = await _confirmDeleteUser(
                          context,
                          ref,
                          widget.user,
                        );
                        if (deleted && context.mounted) {
                          closeDesktopModal(context);
                        }
                      },
            ),
          const Spacer(),
          DesktopButton(
            label: l10n.adminCancel,
            variant: DesktopButtonVariant.ghost,
            onPressed: _saving ? null : () => closeDesktopModal(context),
          ),
          const SizedBox(width: 8),
          DesktopButton(
            label: l10n.adminSave,
            variant: DesktopButtonVariant.primary,
            busy: _saving,
            onPressed: _saving ? null : _save,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DesktopTextField(
            controller: _displayName,
            label: l10n.adminDisplayName,
            required: true,
            maxLength: 120,
            keyName: 'admin-edit-display-name',
          ),
          const SizedBox(height: 14),
          DesktopTextField(
            controller: _account,
            label: l10n.adminAccount,
            enabled: false,
            keyName: 'admin-edit-account',
          ),
          const SizedBox(height: 14),
          DesktopTextField(
            controller: _email,
            label: l10n.adminEmail,
            keyboardType: TextInputType.emailAddress,
            maxLength: 255,
            keyName: 'admin-edit-email',
          ),
          const SizedBox(height: 22),
          Text(l10n.adminRole, style: DesktopType.bodyStrong(skin.text)),
          const SizedBox(height: 4),
          Text(l10n.adminEditRolesHint, style: DesktopType.caption(skin.text3)),
          const SizedBox(height: 12),
          if (locked)
            DesktopChip(l10n.adminRoleSuperAdminLocked)
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final role in selectable)
                  DesktopChipButton(
                    label: labels[role] ?? adminRoleDisplayName(l10n, role),
                    selected: _roles.contains(role),
                    onTap:
                        () => setState(() {
                          if (_roles.contains(role)) {
                            _roles.remove(role);
                          } else {
                            _roles.add(role);
                          }
                        }),
                  ),
              ],
            ),
          const SizedBox(height: 26),
          Text(
            l10n.adminEditQuota(widget.user.title),
            style: DesktopType.bodyStrong(skin.text),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.adminCurrentUsage(
              '${_gib(widget.user.usedBytes).toStringAsFixed(2)} GiB',
              widget.user.isQuotaUnlimited
                  ? l10n.adminUnlimited
                  : '${_gib(widget.user.quotaBytes).toStringAsFixed(1)} GiB',
            ),
            style: DesktopType.caption(skin.text3),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: DesktopTextField(
              controller: _quota,
              height: 38,
              hint: l10n.adminQuotaHint,
              keyName: 'adminUserQuota',
            ),
          ),
          const SizedBox(height: 6),
          Text(l10n.adminQuotaUnlimited, style: DesktopType.nano(skin.text3)),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: skin.line)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.adminAccountEnabled,
                        style: DesktopType.rowTitle(skin.text),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        l10n.adminDisabledAccountsCannotSignIn,
                        style: DesktopType.caption(skin.text3),
                      ),
                    ],
                  ),
                ),
                Opacity(
                  opacity: locked ? 0.5 : 1.0,
                  alwaysIncludeSemantics: true,
                  child: IgnorePointer(
                    ignoring: locked,
                    child: DesktopToggle(
                      value: _enabled,
                      label: l10n.adminAccountEnabled,
                      onChanged: (value) => setState(() => _enabled = value),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (currentUserId != null && currentUserId != widget.user.id) ...[
            const SizedBox(height: 22),
            Text(
              l10n.adminResetPassword,
              style: DesktopType.bodyStrong(skin.text),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.adminResetPasswordConfirmMessage(widget.user.title),
              style: DesktopType.caption(skin.text3),
            ),
            const SizedBox(height: 10),
            DesktopButton(
              key: const Key('adminResetPasswordAction'),
              label: l10n.adminResetPassword,
              icon: DesktopIcons.key,
              variant: DesktopButtonVariant.soft,
              onPressed:
                  _saving
                      ? null
                      : () => showResponsiveDialog<void>(
                        context: context,
                        builder:
                            (_) => _ResetUserPasswordDialog(user: widget.user),
                      ),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 14),
            Text(_error!, style: DesktopType.caption(skin.bad)),
          ],
        ],
      ),
    );
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    if (_roles.isEmpty) {
      setState(() => _error = l10n.adminSelectAtLeastOneRole);
      return;
    }
    if (_displayName.text.trim().isEmpty) {
      setState(() => _error = l10n.adminEnterDisplayName);
      return;
    }
    final quotaText = _quota.text.trim();
    final quotaGiB = quotaText.isEmpty ? null : double.tryParse(quotaText);
    if (quotaText.isNotEmpty &&
        (quotaGiB == null || quotaGiB < 1 || quotaGiB > 10000)) {
      setState(() => _error = l10n.adminQuotaRangeError);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final controller = ref.read(adminUserControllerProvider.notifier);
    try {
      final nextDisplayName = _displayName.text.trim();
      final nextEmail = _email.text.trim();
      if (nextDisplayName !=
              (widget.user.displayName ?? widget.user.username) ||
          nextEmail != (widget.user.email ?? '')) {
        await controller.updateUserProfile(
          userId: widget.user.id,
          displayName: nextDisplayName,
          email: nextEmail.isEmpty ? null : nextEmail,
        );
      }
      if (!widget.user.isSuperAdmin && !_setEquals(_roles, widget.user.roles)) {
        await controller.updateUserRoles(widget.user.id, _roles);
      }
      final targetBytes =
          quotaGiB == null ? null : (quotaGiB * 1024 * 1024 * 1024).round();
      if (targetBytes != null && targetBytes != widget.user.quotaBytes) {
        await controller.updateUserQuota(widget.user.id, targetBytes);
      }
      final nextStatus =
          _enabled ? AdminUserStatus.active : AdminUserStatus.disabled;
      if (!widget.user.isSuperAdmin && nextStatus != widget.user.status) {
        await controller.updateUserStatus(widget.user.id, nextStatus);
      }
      if (mounted) {
        closeDesktopModal(context, true);
        showOmniFeedback(
          context,
          l10n.adminUserSaved,
          severity: OmniFeedbackSeverity.success,
        );
      }
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = userFacingErrorText(error, l10n: l10n);
        });
      }
    }
  }

  bool _setEquals(Set<String> a, Set<String> b) =>
      a.length == b.length && a.every(b.contains);

  double _gib(int bytes) => bytes / (1024 * 1024 * 1024);
}

Widget _adminQuotaInput(
  BuildContext context, {
  required TextEditingController controller,
  required String label,
  required String hint,
  bool autofocus = false,
}) {
  const keyboardType = TextInputType.numberWithOptions(decimal: true);
  if (Theme.of(context).extension<DesktopSkin>() != null) {
    return DesktopTextField(
      controller: controller,
      label: label,
      hint: hint,
      autofocus: autofocus,
      keyboardType: keyboardType,
      trailing: Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Text(
          'GiB',
          style: DesktopType.caption(DesktopSkin.of(context).text3),
        ),
      ),
    );
  }
  return TextField(
    controller: controller,
    autofocus: autofocus,
    keyboardType: keyboardType,
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      suffixText: 'GiB',
    ),
  );
}

class _CreateUserDrawer extends ConsumerStatefulWidget {
  const _CreateUserDrawer();

  @override
  ConsumerState<_CreateUserDrawer> createState() => _CreateUserDrawerState();
}

class _CreateUserDrawerState extends ConsumerState<_CreateUserDrawer> {
  final _usernameController = TextEditingController();
  final _displayNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _quotaController = TextEditingController();
  final _passwordController = TextEditingController();
  String _role = AdminRoles.member;
  bool _enabled = true;
  bool _requirePasswordChange = true;
  bool _showPassword = false;
  bool _submitting = false;
  bool _quotaInitialized = false;
  String? _errorMessage;

  @override
  void dispose() {
    _usernameController.dispose();
    _displayNameController.dispose();
    _emailController.dispose();
    _quotaController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final configState = ref.watch(adminConfigsProvider);
    if (!_quotaInitialized && configState.asData != null) {
      final defaultValue =
          configState.asData!.value.items
              .where((entry) => entry.key == 'storage.quota.default')
              .firstOrNull
              ?.value;
      final defaultGiB = int.tryParse(defaultValue ?? '10');
      if (defaultGiB != null && defaultGiB >= 1 && defaultGiB <= 10000) {
        _quotaController.text = '$defaultGiB';
      }
      _quotaInitialized = true;
    }
    final rolesAsync = ref.watch(adminRolesProvider);
    final availableRoles =
        rolesAsync.asData?.value.roles
            .where((role) => role.enabled && role.code != AdminRoles.superAdmin)
            .toList() ??
        const <AdminRoleDetail>[];
    final roleCodes =
        availableRoles.isEmpty
            ? AdminRoles.manageableRoles
            : availableRoles.map((role) => role.code).toList();
    if (!roleCodes.contains(_role) && roleCodes.isNotEmpty) {
      _role = roleCodes.first;
    }
    final selectedRole =
        availableRoles.where((role) => role.code == _role).firstOrNull;
    final accountText = _usernameController.text.trim();
    final accountValid = RegExp(
      r'^[a-z][a-z0-9._-]{2,23}$',
    ).hasMatch(accountText.toLowerCase());
    return DesktopDrawerFrame(
      eyebrow: l10n.adminCreateAccountEyebrow,
      title: l10n.adminCreateUser,
      footer: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          DesktopButton(
            label: l10n.coreCancel,
            variant: DesktopButtonVariant.ghost,
            onPressed: _submitting ? null : () => closeDesktopModal(context),
          ),
          const SizedBox(width: 8),
          DesktopButton(
            label: l10n.adminCreateUser,
            icon: DesktopIcons.plus,
            variant: DesktopButtonVariant.primary,
            busy: _submitting,
            onPressed: _submitting ? null : _submit,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DesktopTextField(
            controller: _displayNameController,
            label: l10n.adminDisplayName,
            required: true,
            maxLength: 120,
            keyName: 'admin-create-display-name',
            error:
                _displayNameController.text.trim().isEmpty &&
                        _errorMessage == l10n.adminEnterDisplayName
                    ? l10n.adminEnterDisplayName
                    : null,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 14),
          DesktopTextField(
            controller: _usernameController,
            label: l10n.adminAccount,
            required: true,
            maxLength: 24,
            keyName: 'admin-create-username',
            error:
                _errorMessage == l10n.adminEnterUsername
                    ? l10n.adminEnterUsername
                    : accountText.isNotEmpty && !accountValid
                    ? l10n.adminAccountFormatError
                    : null,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 14),
          DesktopTextField(
            controller: _emailController,
            label: l10n.adminEmail,
            keyboardType: TextInputType.emailAddress,
            maxLength: 255,
            keyName: 'admin-create-email',
          ),
          const SizedBox(height: 14),
          Text(l10n.adminRoleLabel, style: DesktopType.bodyStrong(skin.text)),
          const SizedBox(height: 9),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final role in roleCodes)
                DesktopChipButton(
                  label:
                      availableRoles
                          .where((item) => item.code == role)
                          .firstOrNull
                          ?.name ??
                      adminRoleDisplayName(l10n, role),
                  selected: _role == role,
                  onTap: () => setState(() => _role = role),
                ),
            ],
          ),
          if (selectedRole != null && selectedRole.description.isNotEmpty) ...[
            const SizedBox(height: 7),
            Text(
              selectedRole.description,
              style: DesktopType.caption(skin.text3),
            ),
          ],
          const SizedBox(height: 20),
          DesktopTextField(
            controller: _quotaController,
            label: l10n.adminQuotaGib,
            hint: l10n.adminQuotaHint,
            helper: l10n.adminQuotaDefaultHint,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            keyName: 'admin-create-quota',
            error:
                _errorMessage == l10n.adminQuotaRangeError
                    ? _errorMessage
                    : null,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 20),
          Text(
            l10n.adminInitialPassword,
            style: DesktopType.caption(skin.text),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: DesktopTextField(
                  controller: _passwordController,
                  obscure: !_showPassword,
                  maxLength: 64,
                  keyName: 'admin-create-password',
                  error:
                      _errorMessage == l10n.adminEnterInitialPassword ||
                              _errorMessage == l10n.adminPasswordMinChars ||
                              _errorMessage == l10n.adminPasswordMaxChars
                          ? _errorMessage
                          : null,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 7),
              DesktopButton(
                label:
                    _showPassword
                        ? l10n.adminHidePassword
                        : l10n.adminShowPassword,
                variant: DesktopButtonVariant.soft,
                onPressed: () => setState(() => _showPassword = !_showPassword),
              ),
              const SizedBox(width: 6),
              DesktopButton(
                label: l10n.adminGeneratePassword,
                icon: DesktopIcons.retry,
                variant: DesktopButtonVariant.soft,
                onPressed: _generatePassword,
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            l10n.adminPasswordShareHint,
            style: DesktopType.caption(skin.text3),
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: skin.line)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.adminRequirePasswordChangeLabel,
                        style: DesktopType.rowTitle(skin.text),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        l10n.adminRequirePasswordChangeHint,
                        style: DesktopType.caption(skin.text3),
                      ),
                    ],
                  ),
                ),
                DesktopToggle(
                  value: _requirePasswordChange,
                  label: l10n.adminRequirePasswordChangeLabel,
                  onChanged:
                      (value) => setState(() => _requirePasswordChange = value),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: skin.line)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.adminAccountEnabled,
                        style: DesktopType.rowTitle(skin.text),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        l10n.adminDisabledAccountsCannotSignIn,
                        style: DesktopType.caption(skin.text3),
                      ),
                    ],
                  ),
                ),
                DesktopToggle(
                  value: _enabled,
                  label: l10n.adminAccountEnabled,
                  onChanged: (value) => setState(() => _enabled = value),
                ),
              ],
            ),
          ),
          if (_errorMessage != null &&
              _errorMessage != l10n.adminEnterUsername &&
              _errorMessage != l10n.adminEnterDisplayName &&
              _errorMessage != l10n.adminAccountFormatError &&
              _errorMessage != l10n.adminQuotaRangeError &&
              _errorMessage != l10n.adminEnterInitialPassword &&
              _errorMessage != l10n.adminPasswordMinChars &&
              _errorMessage != l10n.adminPasswordMaxChars) ...[
            const SizedBox(height: 14),
            Text(_errorMessage!, style: DesktopType.caption(skin.bad)),
          ],
        ],
      ),
    );
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final password = _passwordController.text;
    final displayName = _displayNameController.text.trim();
    final account = _usernameController.text.trim().toLowerCase();
    final quotaText = _quotaController.text.trim();
    final quotaGiB = quotaText.isEmpty ? null : double.tryParse(quotaText);
    if (displayName.isEmpty) {
      setState(() => _errorMessage = l10n.adminEnterDisplayName);
      return;
    }
    if (_usernameController.text.trim().isEmpty) {
      setState(() => _errorMessage = l10n.adminEnterUsername);
      return;
    }
    if (!RegExp(r'^[a-z][a-z0-9._-]{2,23}$').hasMatch(account)) {
      setState(() => _errorMessage = l10n.adminAccountFormatError);
      return;
    }
    if (quotaText.isNotEmpty &&
        (quotaGiB == null || quotaGiB < 1 || quotaGiB > 10000)) {
      setState(() => _errorMessage = l10n.adminQuotaRangeError);
      return;
    }
    if (password.isEmpty) {
      setState(() => _errorMessage = l10n.adminEnterInitialPassword);
      return;
    }
    if (password.length < 8) {
      setState(() => _errorMessage = l10n.adminPasswordMinChars);
      return;
    }
    if (password.length > 64) {
      setState(() => _errorMessage = l10n.adminPasswordMaxChars);
      return;
    }
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });
    try {
      await ref
          .read(adminUserControllerProvider.notifier)
          .createUser(
            AdminCreateUserInput(
              username: account,
              displayName: displayName,
              email: _blankToNull(_emailController.text),
              password: _passwordController.text,
              roles: {_role},
              quotaBytes:
                  quotaGiB == null
                      ? null
                      : (quotaGiB * 1024 * 1024 * 1024).round(),
              status:
                  _enabled ? AdminUserStatus.active : AdminUserStatus.disabled,
              requirePasswordChange: _requirePasswordChange,
            ),
          );
      if (mounted) {
        closeDesktopModal(context, true);
        showOmniFeedback(
          context,
          l10n.adminUserCreated,
          severity: OmniFeedbackSeverity.success,
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() => _errorMessage = userFacingErrorText(error, l10n: l10n));
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  void _generatePassword() {
    const alphabet =
        'abcdefghjkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789!@#%';
    final random = Random.secure();
    setState(() {
      _passwordController.text =
          List.generate(
            16,
            (_) => alphabet[random.nextInt(alphabet.length)],
          ).join();
      _showPassword = true;
      _errorMessage = null;
    });
  }

  String? _blankToNull(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
