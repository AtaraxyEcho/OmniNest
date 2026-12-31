import 'package:omninest/core/widgets/workstation_pagination_bar.dart';
import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/features/music/music_portal.dart'
    show musicCenterControllerProvider;
import 'package:omninest/features/photos/photo_dashboard.dart'
    show photoDashboardProvider;
import 'package:omninest/features/reader/application/reader_controller.dart'
    show readerCenterControllerProvider;
import 'package:intl/intl.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/environment_providers.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/control_tokens.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/app_slider.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/core/widgets/app_error_view.dart';
import 'package:omninest/core/widgets/workstation_controls.dart';
import 'package:omninest/core/widgets/workstation_dialog.dart';
import 'package:omninest/app/theme/feature/admin_colors.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/utils/file_size_formatter.dart';
import 'package:omninest/features/admin/application/admin_operations_controller.dart';
import 'package:omninest/features/admin/application/admin_console_controller.dart';
import 'package:omninest/features/admin/domain/admin_console_summary.dart';
import 'package:omninest/features/admin/domain/admin_section.dart';
import 'package:omninest/features/admin/domain/admin_operations.dart';
import 'package:omninest/features/admin/domain/admin_ops_view.dart';
import 'package:omninest/features/admin/domain/admin_paging.dart';
import 'package:omninest/features/admin/domain/admin_user.dart';
import 'package:omninest/features/admin/presentation/widgets/admin_common_widgets.dart';
import 'package:omninest/features/admin/presentation/widgets/admin_permission_tree.dart';
import 'package:omninest/features/admin/presentation/widgets/admin_reader_tts_section.dart';
import 'package:omninest/features/admin/presentation/widgets/admin_redesign_components.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_glass.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop/widgets/desktop_option_cards.dart';
import 'package:omninest/features/admin/presentation/pages/admin_operations_system_logs.dart';
import 'package:omninest/app/desktop/widgets/desktop_error_view.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
import 'package:omninest/app/desktop/widgets/desktop_select.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/desktop/widgets/desktop_skeleton.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/admin/presentation/widgets/admin_desktop_kit.dart';
import 'package:omninest/features/admin/presentation/widgets/admin_external_storage_account_dialog.dart';
import 'package:omninest/features/admin/presentation/widgets/admin_s3_location_settings_editor.dart';
import 'package:omninest/features/admin/presentation/widgets/admin_workstation_storage_location_dialog.dart';

import 'package:omninest/features/video/application/movie_controller.dart';
import 'package:omninest/features/video/domain/movie_management_models.dart';
import 'package:omninest/core/utils/status_labels.dart';
import 'package:omninest/features/video/presentation/widgets/movie_management.dart';
import 'package:omninest/features/admin/presentation/widgets/admin_list_components.dart';
import 'package:omninest/features/admin/application/admin_log_csv.dart';
import 'package:omninest/features/admin/application/admin_csv_saver.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
part 'admin_operations_logs_tasks.dart';
part 'admin_operations_logs_center.dart';
part 'admin_operations_roles.dart';
part 'admin_operations_roles_desktop.dart';
part 'admin_operations_sessions_desktop.dart';
part 'admin_operations_tasks_desktop.dart';
part 'admin_operations_logs_desktop.dart';
part 'admin_operations_config_dialogs.dart';
part 'admin_operations_config_desktop.dart';
part 'admin_operations_storage.dart';
part 'admin_operations_storage_desktop.dart';
part 'admin_operations_external_storage.dart';
part 'admin_operations_library.dart';
part 'admin_operations_library_desktop.dart';
part 'admin_operations_sessions.dart';
part 'admin_maintenance_page.dart';
part 'admin_maintenance_desktop.dart';
part 'admin_shared_space_matrix.dart';
part 'admin_operations_library_cards.dart';

/// 样例 Admin 第六分区 Media library（`LibraryManager.tsx`）：
/// 库源发现、最近一次扫描摘要与媒体库整理入口。
class AdminMediaLibraryPage extends ConsumerWidget {
  const AdminMediaLibraryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (DesktopShellScope.isHosted(context)) {
      return const _DesktopMediaLibraryPanel();
    }
    final l10n = AppLocalizations.of(context);
    final permissions =
        ref.watch(authSessionProvider).value?.user?.permissions ??
        const <String>{};
    final canManage = permissions.contains('media:library:manage');
    return _PageEntrance(
      children: [
        AdminPageHeader(
          title: l10n.adminMediaLibraryTitle,
          subtitle: l10n.adminMediaLibrarySubtitle,
        ),
        const SizedBox(height: 24),
        _LibrarySourcesSection(canManage: canManage),
      ],
    );
  }
}

// ── 详情弹窗共享组件 ──────────────────────────────────────────────────

/// 页面入场动画包装器 — 给定 children 列表，自动施加交错 fade+slide 入场。
/// 角色管理与存储分区页面共用。
class _PageEntrance extends StatefulWidget {
  const _PageEntrance({required this.children});

  final List<Widget> children;

  @override
  State<_PageEntrance> createState() => _PageEntranceState();
}

class _PageEntranceState extends State<_PageEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(duration: MotionToken.normal, vsync: this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 与 AdminSectionEntrance 同一口径：减少动效时直接落到终态，
    // 只跳过动画会让入场后的透明度停在起点。
    if (MotionToken.prefersReduced(context)) {
      _ctrl.value = 1.0;
      return;
    }
    if (!_ctrl.isCompleted && !_ctrl.isAnimating) {
      _ctrl.forward();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < widget.children.length; i++)
          _buildAnimated(i, widget.children[i]),
      ],
    );
  }

  Widget _buildAnimated(int index, Widget child) {
    final total = widget.children.length;
    final start = (index / total).clamp(0.0, 0.8);
    final end = (start + 0.5).clamp(0.0, 1.0);
    final curve = CurvedAnimation(
      parent: _ctrl,
      curve: Interval(start, end, curve: MotionToken.curve),
    );
    return FadeTransition(
      opacity: curve,
      alwaysIncludeSemantics: true,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: MotionToken.slideDesktop,
          end: Offset.zero,
        ).animate(curve),
        child: child,
      ),
    );
  }
}

/// 筛选栏等宽小标前缀：置于筛选下拉之前的 mono 标签，对齐样板中
/// “操作类型: / 留存周期:” 的行内标签形态。
class _FilterPrefixLabel extends StatelessWidget {
  const _FilterPrefixLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Text(
      '$label:',
      style: TextStyle(
        fontFamily: AppTypography.monoFamily,
        fontFamilyFallback: AppTypography.monoFamilyFallback,
        fontSize: AppTypography.labelSmall,
        height: 14 / 11,
        color: scheme.onSurfaceVariant,
      ),
    );
  }
}

/// 等宽代码徽标：细线描边小底色容器 + mono 编码（角色编码、模块编码、
/// Provider 编码等技术标识），对齐样板中的 code 徽标形态。
class _MonoCodeBadge extends StatelessWidget {
  const _MonoCodeBadge(this.code);

  final String code;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Text(
        code,
        style: TextStyle(
          fontFamily: AppTypography.monoFamily,
          fontFamilyFallback: AppTypography.monoFamilyFallback,
          fontSize: AppTypography.labelSmall,
          height: 14 / 11,
          letterSpacing: 0.8,
          fontWeight: FontWeight.w500,
          color: scheme.onSurface,
        ),
      ),
    );
  }
}

/// 列表页批量操作条：已选数量、取消选择与主操作按钮。
/// 任务队列与活跃会话两页共用；可选次操作按钮（如任务批量取消）。
class _AdminBatchBar extends StatelessWidget {
  const _AdminBatchBar({
    required this.count,
    required this.actionLabel,
    required this.actionIcon,
    required this.onAction,
    required this.onClear,
    this.secondaryActionLabel,
    this.secondaryActionIcon,
    this.onSecondaryAction,
  });

  final int count;
  final String actionLabel;
  final IconData actionIcon;
  final VoidCallback onAction;
  final VoidCallback onClear;

  /// 次操作：与主操作并存（如“批量取消”与“批量重试”），为空时不渲染。
  final String? secondaryActionLabel;
  final IconData? secondaryActionIcon;
  final VoidCallback? onSecondaryAction;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // 窄屏（360-390）两操作并存时单行 Row 会溢出，操作簇改用 Wrap 换行；
    // 已选数量始终保持在首列。
    return Row(
      children: [
        Text(
          l10n.adminListSelectedCount(count),
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton(
                onPressed: onClear,
                child: Text(l10n.adminBatchClearSelection),
              ),
              if (secondaryActionLabel != null && onSecondaryAction != null)
                FilledButton.tonalIcon(
                  onPressed: onSecondaryAction,
                  icon: Icon(
                    secondaryActionIcon ?? Icons.close_rounded,
                    size: 18,
                  ),
                  label: Text(secondaryActionLabel!),
                ),
              FilledButton.icon(
                onPressed: onAction,
                icon: Icon(actionIcon, size: 18),
                label: Text(actionLabel),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 弹窗键值行：左侧固定宽度标签 + 右侧自适应值（可选等宽字体或自绘控件）。
class _DetailKeyValueRow extends StatelessWidget {
  const _DetailKeyValueRow({
    required this.label,
    this.value,
    this.child,
    this.mono = false,
  });

  final String label;

  /// 纯文本值；传入 [child] 时忽略。
  final String? value;

  /// 自定义值控件（状态标签、警示块等）。
  final Widget? child;

  /// 值是否使用等宽字体（ID、队列名、时间戳等技术值）。
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.maybeOf(context);
    final scheme = Theme.of(context).colorScheme;
    final labelStyle =
        skin != null
            ? DesktopType.caption(skin.text3)
            : Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant);
    final valueStyle =
        skin != null
            ? (mono ? DesktopType.mono(skin.text) : DesktopType.body(skin.text))
            : (mono
                ? TextStyle(
                  fontFamily: AppTypography.monoFamily,
                  fontFamilyFallback: AppTypography.monoFamilyFallback,
                  fontSize: AppTypography.bodySmall,
                  height: 16 / 12,
                  color: scheme.onSurface,
                )
                : Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: scheme.onSurface));
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 120, child: Text(label, style: labelStyle)),
          const SizedBox(width: 12),
          Expanded(child: child ?? Text(value ?? '-', style: valueStyle)),
        ],
      ),
    );
  }
}

/// 变更快照色块语义：旧值绯红、新值翠绿。
enum _SnapshotTone { oldValue, newValue }

/// 变更快照值块：语义色细线框 + 等宽内容，用于审计详情的旧值/新值比对。
class _SnapshotValueBlock extends StatelessWidget {
  const _SnapshotValueBlock({
    required this.label,
    required this.text,
    required this.tone,
  });

  final String label;
  final String text;
  final _SnapshotTone tone;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.maybeOf(context);
    if (skin != null) {
      final color = tone == _SnapshotTone.oldValue ? skin.bad : skin.ok;
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(DesktopMetrics.radius),
          border: Border.all(color: color.withValues(alpha: 0.38)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase(), style: DesktopType.eyebrow(color)),
            const SizedBox(height: 8),
            SelectableText(
              text.isEmpty ? '-' : text,
              style: DesktopType.mono(skin.text),
            ),
          ],
        ),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    final color =
        tone == _SnapshotTone.oldValue
            ? scheme.error
            : context.adminColors.success;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: AppTypography.monoFamily,
              fontFamilyFallback: AppTypography.monoFamilyFallback,
              fontSize: AppTypography.labelSmall,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            text.isEmpty ? '-' : text,
            style: TextStyle(
              fontFamily: AppTypography.monoFamily,
              fontFamilyFallback: AppTypography.monoFamilyFallback,
              fontSize: AppTypography.bodySmall,
              height: 16 / 12,
              color: scheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

/// 负载值展示：null 显示 '-'，字符串原样，其余结构 JSON 缩进序列化，
/// 失败回退 toString。
String _formatPayloadValue(Object? value) {
  if (value == null) {
    return '-';
  }
  if (value is String) {
    return value;
  }
  try {
    return const JsonEncoder.withIndent('  ').convert(value);
  } on Object {
    return value.toString();
  }
}

/// 键排序后的缩进 JSON，用于审计详情的原始负载块。
String _prettyPayloadJson(Map<String, Object> payload) {
  final sorted = Map<String, Object>.fromEntries(
    payload.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
  );
  try {
    return const JsonEncoder.withIndent('  ').convert(sorted);
  } on Object {
    return payload.toString();
  }
}

/// 清理确认弹窗：目标类型 + 保留期 + 异步预估条数（loading 转圈、失败
/// 显示 '-' 且不阻塞清理）+ 物理删除红色警示 + 可选补充说明。
/// 预估 Provider 为 autoDispose family，弹窗关闭即释放。
class _CleanupConfirmDialog extends ConsumerWidget {
  const _CleanupConfirmDialog({
    required this.targetLabel,
    required this.retentionDays,
    required this.kind,
    this.hintText,
    this.showExportHint = false,
  });

  final String targetLabel;
  final int retentionDays;
  final AdminCleanupPreviewKind kind;

  /// 补充说明（如“在线会话不受影响”）。
  final String? hintText;

  /// 是否展示“建议先导出 CSV”提示。
  final bool showExportHint;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.maybeOf(context);
    final preview = ref.watch(
      adminCleanupPreviewProvider((kind: kind, retentionDays: retentionDays)),
    );
    if (skin != null) {
      final Widget desktopPreviewValue =
          preview.isLoading
              ? SizedBox.square(
                dimension: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 1.5,
                  color: skin.accent,
                ),
              )
              : Text(
                preview.hasError ? '-' : '${preview.value}',
                style: DesktopType.mono(skin.text),
              );
      return DesktopDialog(
        title: l10n.adminCleanupConfirmTitle,
        width: 480,
        actions: [
          DesktopButton(
            label: l10n.coreCancel,
            variant: DesktopButtonVariant.ghost,
            onPressed: () => closeDesktopModal(context, false),
          ),
          DesktopButton(
            label: l10n.adminCleanup,
            variant: DesktopButtonVariant.danger,
            onPressed: () => closeDesktopModal(context, true),
          ),
        ],
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DetailKeyValueRow(
              label: l10n.adminCleanupTarget,
              value: targetLabel,
            ),
            _DetailKeyValueRow(
              label: l10n.adminCleanupRetention,
              value: l10n.adminRetentionDays('$retentionDays'),
            ),
            _DetailKeyValueRow(
              label: l10n.adminCleanupPreviewCount,
              child: desktopPreviewValue,
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(DesktopIcons.warning, size: 15, color: skin.bad),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.adminCleanupPhysicalWarning,
                    style: DesktopType.caption(skin.bad),
                  ),
                ),
              ],
            ),
            if (showExportHint) ...[
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(DesktopIcons.download, size: 15, color: skin.text3),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.adminCleanupExportHint,
                      style: DesktopType.caption(skin.text3),
                    ),
                  ),
                ],
              ),
            ],
            if (hintText != null) ...[
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(DesktopIcons.info, size: 15, color: skin.text3),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      hintText!,
                      style: DesktopType.caption(skin.text3),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    final Widget previewValue;
    if (preview.isLoading) {
      previewValue = const SizedBox.square(
        dimension: 14,
        child: CircularProgressIndicator(strokeWidth: 1.5),
      );
    } else {
      previewValue = Text(
        preview.hasError ? '-' : '${preview.value}',
        style: TextStyle(
          fontFamily: AppTypography.monoFamily,
          fontFamilyFallback: AppTypography.monoFamilyFallback,
          fontSize: AppTypography.bodyMedium,
          color: scheme.onSurface,
        ),
      );
    }
    return WorkstationDialogFrame(
      title: l10n.adminCleanupConfirmTitle,
      destructive: true,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _DetailKeyValueRow(
            label: l10n.adminCleanupTarget,
            value: targetLabel,
          ),
          _DetailKeyValueRow(
            label: l10n.adminCleanupRetention,
            value: l10n.adminRetentionDays('$retentionDays'),
          ),
          _DetailKeyValueRow(
            label: l10n.adminCleanupPreviewCount,
            child: previewValue,
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.warning_amber_rounded, size: 16, color: scheme.error),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.adminCleanupPhysicalWarning,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: scheme.error),
                ),
              ),
            ],
          ),
          if (showExportHint) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.file_download_outlined,
                  size: 16,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.adminCleanupExportHint,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (hintText != null) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    hintText!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.coreCancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: scheme.error,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.adminCleanup),
        ),
      ],
    );
  }
}

/// 管理台运维族桌面排版共用的小件（胶囊、字母头像、短时间、进度条）。

/// 行内状态/平台胶囊：文字可截断。`DesktopChip` 的 Row 不接受超宽标签，
/// 会话状态里有「Force-signed out」这类长文案，必须自带省略号。
class _DesktopPill extends StatelessWidget {
  const _DesktopPill({required this.label, required this.tone});

  final String label;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
          color: tone.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(DesktopMetrics.radiusPill),
          border: Border.all(color: tone.withValues(alpha: 0.3)),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: DesktopType.chip(tone),
        ),
      ),
    );
  }
}

class _DesktopLetterAvatar extends StatelessWidget {
  const _DesktopLetterAvatar({required this.text, this.dim = false});

  final String text;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final initial =
        text.trim().isEmpty ? '?' : text.trim().characters.first.toUpperCase();
    return Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: dim ? skin.raise3 : skin.accentWash(0.18),
        shape: BoxShape.circle,
      ),
      child: Text(
        initial,
        style: DesktopType.caption(
          dim ? skin.text3 : skin.accent,
        ).copyWith(fontWeight: FontWeight.w600),
      ),
    );
  }
}

String _shortDateTime(String? value) {
  if (value == null || value.isEmpty) {
    return '—';
  }
  final parsed = DateTime.tryParse(value)?.toLocal();
  if (parsed == null) {
    return value;
  }
  String two(int part) => part.toString().padLeft(2, '0');
  return '${parsed.year}-${two(parsed.month)}-${two(parsed.day)} '
      '${two(parsed.hour)}:${two(parsed.minute)}';
}

class _DesktopProgress extends StatelessWidget {
  const _DesktopProgress({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        height: 4,
        child: Stack(
          children: [
            Positioned.fill(child: ColoredBox(color: skin.raise3)),
            Positioned.fill(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: value.clamp(0.0, 1.0),
                  child: ColoredBox(color: skin.accent),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
