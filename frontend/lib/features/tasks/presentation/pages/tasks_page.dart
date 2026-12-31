import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/app/theme/severity_colors.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/env_empty_state.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/core/widgets/tablet_topbar.dart';
import 'package:omninest/features/admin/application/admin_console_access_provider.dart';
import 'package:omninest/features/admin/application/admin_console_controller.dart';
import 'package:omninest/features/admin/application/admin_operations_controller.dart';
import 'package:omninest/features/admin/domain/admin_operations.dart';
import 'package:omninest/features/files/application/file_browser_controller.dart';
import 'package:omninest/features/files/application/media_import_queue_controller.dart';
import 'package:omninest/features/tasks/application/task_controller.dart';
import 'package:omninest/features/tasks/domain/task_record.dart';

enum _TaskFilter { all, active, failed, completed }

enum _TaskScope { mine, system }

/// 移动与平板端统一后台任务中心（Tablet v2 14D 风格）。
///
/// - 所有用户均可查看本人后台任务、本机上传队列与媒体导入进度；
/// - 管理员额外自动展示「我的任务 / 全站任务」平滑滑动视角切换，
///   统一收口原管理台重复的任务列表，避免三端职责割裂与视觉冗余。
class MobileTasksPage extends ConsumerStatefulWidget {
  const MobileTasksPage({this.initialScope, this.initialFilter, super.key});

  /// 深链预设视角：`all` / `system` 进入全站视角（需管理员权限），默认 `mine`。
  final String? initialScope;

  /// 深链预设状态过滤：`active` / `failed` / `completed` / `all`。
  final String? initialFilter;

  @override
  ConsumerState<MobileTasksPage> createState() => _MobileTasksPageState();
}

class _MobileTasksPageState extends ConsumerState<MobileTasksPage> {
  final TextEditingController _searchController = TextEditingController();
  bool _loading = true;
  Object? _loadError;
  late _TaskFilter _filter;
  late _TaskScope _scope;
  String _query = '';
  final Set<String> _dismissedTaskIds = <String>{};
  final Set<String> _dismissedImportIds = <String>{};

  static _TaskFilter _parseFilter(String? raw) => switch (raw?.toLowerCase()) {
    'active' || 'running' => _TaskFilter.active,
    'failed' || 'error' => _TaskFilter.failed,
    'completed' || 'done' || 'history' => _TaskFilter.completed,
    _ => _TaskFilter.all,
  };

  static _TaskScope _parseScope(String? raw) => switch (raw?.toLowerCase()) {
    'all' || 'system' || 'admin' => _TaskScope.system,
    _ => _TaskScope.mine,
  };

  @override
  void initState() {
    super.initState();
    _filter = _parseFilter(widget.initialFilter);
    _scope = _parseScope(widget.initialScope);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_load(refreshSummary: false));
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _onBodyScrollNotification(ScrollNotification notification) {
    if (_scope == _TaskScope.mine &&
        notification.metrics.axis == Axis.vertical &&
        notification.metrics.extentAfter < 240) {
      unawaited(_loadMore());
    }
    return false;
  }

  Future<void> _load({bool refreshSummary = true}) async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final canAdmin = ref.read(canAccessAdminConsoleProvider);
      if (ref.read(userCapabilitiesProvider).canViewOwnTasks) {
        if (refreshSummary) {
          ref.invalidate(activeTaskSummaryProvider);
        }
        await ref.read(taskListProvider.notifier).load();
        if (!mounted) return;
      }
      if (canAdmin && _scope == _TaskScope.system) {
        ref.invalidate(adminTasksProvider);
        await ref.read(adminTasksProvider.future);
      }
    } on Object catch (error) {
      _loadError = error;
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _loadMore() async {
    if (_loading ||
        _loadError != null ||
        !ref.read(userCapabilitiesProvider).canViewOwnTasks) {
      return;
    }
    try {
      await ref.read(taskListProvider.notifier).loadMore();
    } on Object catch (error) {
      if (mounted) {
        _showError(error);
      }
    }
  }

  void _showError(Object error) {
    final message =
        describeUserFacingError(
          error,
          l10n: AppLocalizations.of(context),
        ).message;
    showOmniFeedback(context, message, severity: OmniFeedbackSeverity.error);
  }

  Future<void> _retryOwnTask(String id) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref.read(taskListProvider.notifier).retry(id);
      if (mounted) {
        OmniHaptic.success();
        showOmniFeedback(
          context,
          l10n.coreRetry,
          severity: OmniFeedbackSeverity.success,
        );
      }
    } on Object catch (error) {
      if (mounted) {
        _showError(error);
      }
    }
  }

  Future<void> _cancelOwnTask(String id) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showMobileConfirmSheet(
      context,
      title: l10n.adminTaskCancelConfirmTitle,
      message: l10n.adminTaskCancelConfirmMessage,
      confirmLabel: l10n.adminTaskCancel,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await ref.read(taskListProvider.notifier).cancelTask(id);
      if (!mounted) return;
      OmniHaptic.success();
      showOmniFeedback(
        context,
        l10n.tasksCancelledToast,
        severity: OmniFeedbackSeverity.success,
      );
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.tasksCancelFailed, error),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  Future<void> _retryAdminTask(AdminTaskRecord task) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref.read(adminOperationsActionsProvider).retryTask(task.id);
      if (!mounted) return;
      ref.invalidate(adminTasksProvider);
      ref.invalidate(adminConsoleControllerProvider);
      OmniHaptic.success();
      showOmniFeedback(
        context,
        l10n.coreRetry,
        severity: OmniFeedbackSeverity.success,
      );
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.coreRetry, error),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  Future<void> _cancelAdminTask(AdminTaskRecord task, String title) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showMobileConfirmSheet(
      context,
      title: l10n.adminTaskCancelConfirmTitle,
      message: '$title\n${l10n.adminTaskCancelConfirmMessage}',
      confirmLabel: l10n.adminTaskCancel,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await ref.read(adminOperationsActionsProvider).cancelTask(task.id);
      if (!mounted) return;
      ref.invalidate(adminTasksProvider);
      ref.invalidate(adminConsoleControllerProvider);
      OmniHaptic.success();
      showOmniFeedback(
        context,
        l10n.adminTaskCancel,
        severity: OmniFeedbackSeverity.success,
      );
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.adminTaskCancel, error),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  static bool _isAdminFailed(String status) =>
      status == 'FAILED' || status == 'DEAD_LETTER' || status == 'RETRY_WAIT';

  static bool _isAdminActive(String status) =>
      status == 'RUNNING' || status == 'QUEUED' || status == 'PENDING';

  static bool _isAdminCompleted(String status) =>
      status == 'COMPLETED' ||
      status == 'SUCCEEDED' ||
      status == 'CANCELLED' ||
      status == 'DISCARDED';

  bool _matchesOwnTask(TaskRecord task, String query, bool isZh) {
    final statusOk = switch (_filter) {
      _TaskFilter.all => true,
      _TaskFilter.active =>
        task.isRunning ||
            task.isQueued ||
            (task.isPending && task.status != 'RETRY_WAIT'),
      _TaskFilter.failed => task.isFailed || task.status == 'RETRY_WAIT',
      _TaskFilter.completed => task.isCompleted || task.isCancelled,
    };
    if (!statusOk) return false;
    if (query.isEmpty) return true;
    final title = _humanizeTaskTitle(
      task.taskType,
      task.phase ?? '',
      isZh: isZh,
    );
    return title.toLowerCase().contains(query) ||
        task.taskType.toLowerCase().contains(query) ||
        (task.errorMessage?.toLowerCase().contains(query) ?? false);
  }

  bool _matchesAdminTask(AdminTaskRecord task, String query, bool isZh) {
    final s = task.status.toUpperCase();
    final statusOk = switch (_filter) {
      _TaskFilter.all => true,
      _TaskFilter.active => _isAdminActive(s),
      _TaskFilter.failed => _isAdminFailed(s),
      _TaskFilter.completed => _isAdminCompleted(s),
    };
    if (!statusOk) return false;
    if (query.isEmpty) return true;
    final title = _humanizeTaskTitle(
      task.taskType,
      task.description,
      isZh: isZh,
    );
    return title.toLowerCase().contains(query) ||
        task.taskType.toLowerCase().contains(query) ||
        (task.ownerLabel?.toLowerCase().contains(query) ?? false) ||
        (task.errorSummary?.toLowerCase().contains(query) ?? false);
  }

  bool _matchesImport(MediaImportQueueTask task) => switch (_filter) {
    _TaskFilter.all => true,
    _TaskFilter.active => task.isActive,
    _TaskFilter.failed => task.isFailed,
    _TaskFilter.completed => task.status == MediaImportQueueStatus.completed,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final canAdmin = ref.watch(canAccessAdminConsoleProvider);
    final effectiveScope = canAdmin ? _scope : _TaskScope.mine;
    final tasks = ref.watch(taskListProvider);
    final summary = ref.watch(activeTaskSummaryProvider).asData?.value;
    final imports = ref.watch(mediaImportQueueProvider).reversed.toList();
    final files = ref.watch(fileBrowserControllerProvider).asData?.value;
    final localUploadCount = files?.inlineUploadTasks.length ?? 0;
    final serverUploadCount = files?.uploadQueue.length ?? 0;
    final uploads = files?.uploadQueueBadgeCount ?? 0;
    final adminTasksAsync =
        canAdmin && effectiveScope == _TaskScope.system
            ? ref.watch(adminTasksProvider)
            : null;

    final visibleOwnTasks =
        tasks.where((t) => !_dismissedTaskIds.contains(t.id)).toList();
    final visibleImports =
        imports.where((t) => !_dismissedImportIds.contains(t.id)).toList();

    final ownActiveCount =
        (summary?.activeCount ??
            visibleOwnTasks
                .where((t) => t.isRunning || t.isQueued || t.isPending)
                .length) +
        visibleImports.where((t) => t.isActive).length +
        uploads;
    final ownFailedCount =
        (summary?.failedCount ??
            visibleOwnTasks
                .where((t) => t.isFailed || t.status == 'RETRY_WAIT')
                .length) +
        visibleImports.where((t) => t.isFailed).length;
    final ownCompletedCount =
        visibleOwnTasks.where((t) => t.isCompleted || t.isCancelled).length +
        visibleImports
            .where((t) => t.status == MediaImportQueueStatus.completed)
            .length;

    final adminItems =
        adminTasksAsync?.asData?.value.items ?? const <AdminTaskRecord>[];
    final adminActiveCount =
        adminItems.where((t) => _isAdminActive(t.status.toUpperCase())).length;
    final adminFailedCount =
        adminItems.where((t) => _isAdminFailed(t.status.toUpperCase())).length;
    final adminCompletedCount =
        adminItems
            .where((t) => _isAdminCompleted(t.status.toUpperCase()))
            .length;

    final kpiActive =
        effectiveScope == _TaskScope.system ? adminActiveCount : ownActiveCount;
    final kpiFailed =
        effectiveScope == _TaskScope.system ? adminFailedCount : ownFailedCount;
    final kpiCompleted =
        effectiveScope == _TaskScope.system
            ? adminCompletedCount
            : ownCompletedCount;
    final kpiTotal =
        effectiveScope == _TaskScope.system
            ? adminItems.length
            : (visibleOwnTasks.length + visibleImports.length);
    final localQueueTotal =
        localUploadCount + serverUploadCount + visibleImports.length;

    final hasFinished =
        effectiveScope == _TaskScope.mine &&
        (visibleOwnTasks.any((t) => t.isCompleted || t.isCancelled) ||
            visibleImports.any(
              (t) => t.status == MediaImportQueueStatus.completed,
            ));

    final viewportWidth = MediaQuery.sizeOf(context).width;
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    final tb = TabletV2Tokens.of(context);
    final horizontalPad =
        isTablet ? (viewportWidth * 0.04).clamp(28.0, 52.0) : 16.0;
    final headerHorizontalPad =
        isTablet
            ? (((viewportWidth - 1120.0) / 2.0).clamp(0.0, double.infinity) +
                horizontalPad)
            : 14.0;

    void clearFinished() {
      OmniHaptic.tap();
      setState(() {
        for (final t in tasks) {
          if (t.isCompleted || t.isCancelled) {
            _dismissedTaskIds.add(t.id);
          }
        }
        for (final item in imports) {
          if (item.status == MediaImportQueueStatus.completed) {
            _dismissedImportIds.add(item.id);
          }
        }
      });
      showOmniFeedback(
        context,
        isZh ? '已清理完成的任务' : 'Cleared finished tasks',
        severity: OmniFeedbackSeverity.success,
      );
    }

    final pageScaffold = Scaffold(
      backgroundColor: isTablet ? tb.pageBg : Colors.transparent,
      body: MobileOverlayScaffold(
        title: l10n.desktopBackgroundTasks,
        subtitle: l10n.desktopTasksSummary(kpiActive, kpiFailed),
        headerHorizontalPadding: headerHorizontalPad,
        backTooltip: MaterialLocalizations.of(context).backButtonTooltip,
        onBack: () {
          if (Navigator.of(context).canPop()) {
            Navigator.of(context).pop();
          } else {
            context.go('/portal');
          }
        },
        scrollResetKey: (effectiveScope, _filter),
        actions: [
          if (hasFinished)
            if (isTablet)
              TabletTopbarActionButton(
                tooltip: isZh ? '清理已完成' : 'Clear finished',
                icon: OmniIcons.check,
                diameter: 40,
                flat: true,
                onTap: clearFinished,
              )
            else
              MobileGlassIconButton(
                tooltip: isZh ? '清理已完成' : 'Clear finished',
                vector: OmniIcons.check,
                onPressed: clearFinished,
              ),
          if (isTablet)
            TabletTopbarActionButton(
              tooltip: l10n.videoRefreshTooltip,
              icon: OmniIcons.refresh,
              diameter: 40,
              flat: true,
              onTap: () {
                OmniHaptic.tap();
                if (!_loading) unawaited(_load());
              },
            )
          else
            MobileGlassIconButton(
              tooltip: l10n.videoRefreshTooltip,
              vector: OmniIcons.refresh,
              onPressed: () {
                OmniHaptic.tap();
                if (!_loading) unawaited(_load());
              },
            ),
        ],
        bodyBuilder: (context, topInset) {
          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: isTablet ? 1120 : 650),
              child: RefreshIndicator(
                onRefresh: _load,
                child: NotificationListener<ScrollNotification>(
                  onNotification: _onBodyScrollNotification,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      horizontalPad,
                      topInset + (isTablet ? 14 : 8),
                      horizontalPad,
                      MediaQuery.paddingOf(context).bottom + 32,
                    ),
                    children: [
                      _buildKpiStrip(
                        context,
                        isTablet: isTablet,
                        isZh: isZh,
                        activeCount: kpiActive,
                        failedCount: kpiFailed,
                        completedCount: kpiCompleted,
                        localQueueCount: localQueueTotal,
                      ),
                      const SizedBox(height: 16),
                      _buildToolbar(
                        context,
                        canAdmin: canAdmin,
                        effectiveScope: effectiveScope,
                        isTablet: isTablet,
                        isZh: isZh,
                        l10n: l10n,
                        totalCount: kpiTotal,
                        activeCount: kpiActive,
                        failedCount: kpiFailed,
                        completedCount: kpiCompleted,
                      ),
                      if (_loadError != null &&
                          effectiveScope == _TaskScope.mine) ...[
                        const SizedBox(height: 12),
                        _buildErrorBanner(context, _loadError!),
                      ],
                      const SizedBox(height: 14),
                      if (effectiveScope == _TaskScope.system)
                        _buildSystemTasksSection(
                          context,
                          adminTasksAsync: adminTasksAsync!,
                          isTablet: isTablet,
                          isZh: isZh,
                          l10n: l10n,
                        )
                      else
                        _buildOwnTasksSection(
                          context,
                          tasks: visibleOwnTasks,
                          imports: visibleImports,
                          localUploadCount: localUploadCount,
                          serverUploadCount: serverUploadCount,
                          isTablet: isTablet,
                          isZh: isZh,
                          l10n: l10n,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );

    return isTablet
        ? BackdropVisualScope(
          data: BackdropVisualData.inactive,
          child: pageScaffold,
        )
        : MobilePageSurface(backdropOpacity: 0.92, child: pageScaffold);
  }

  Widget _buildKpiStrip(
    BuildContext context, {
    required bool isTablet,
    required bool isZh,
    required int activeCount,
    required int failedCount,
    required int completedCount,
    required int localQueueCount,
  }) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final cards = <Widget>[
      _TaskKpiCard(
        label: l10n.adminTasksActive,
        value: '$activeCount',
        footnote:
            activeCount > 0
                ? (isZh ? '正在执行中' : 'Running now')
                : (isZh ? '当前空闲' : 'Idle'),
        icon: OmniIcons.clock,
        accent: activeCount > 0 ? TabletV2Tokens.of(context).progAccent : null,
        selected: _filter == _TaskFilter.active,
        onTap: () {
          OmniHaptic.tap();
          setState(
            () =>
                _filter =
                    _filter == _TaskFilter.active
                        ? _TaskFilter.all
                        : _TaskFilter.active,
          );
        },
      ),
      _TaskKpiCard(
        label: l10n.adminTasksFailed,
        value: '$failedCount',
        footnote:
            failedCount > 0
                ? (isZh ? '需要重试或排查' : 'Needs attention')
                : (isZh ? '无异常任务' : 'All healthy'),
        icon: OmniIcons.info,
        accent: failedCount > 0 ? env.statusDanger : SeverityColors.good,
        selected: _filter == _TaskFilter.failed,
        onTap: () {
          OmniHaptic.tap();
          setState(
            () =>
                _filter =
                    _filter == _TaskFilter.failed
                        ? _TaskFilter.all
                        : _TaskFilter.failed,
          );
        },
      ),
      _TaskKpiCard(
        label: l10n.desktopDone,
        value: '$completedCount',
        footnote: isZh ? '近期已结束记录' : 'Finished records',
        icon: OmniIcons.check,
        accent: SeverityColors.good,
        selected: _filter == _TaskFilter.completed,
        onTap: () {
          OmniHaptic.tap();
          setState(
            () =>
                _filter =
                    _filter == _TaskFilter.completed
                        ? _TaskFilter.all
                        : _TaskFilter.completed,
          );
        },
      ),
      _TaskKpiCard(
        label: isZh ? '本机队列' : 'Local Queue',
        value: '$localQueueCount',
        footnote:
            localQueueCount > 0
                ? (isZh ? '上传与导入队列' : 'Uploads & imports')
                : (isZh ? '无待传文件' : 'No pending uploads'),
        icon: OmniIcons.upload,
        accent: localQueueCount > 0 ? env.accentInk : null,
        selected: false,
        onTap: () {
          OmniHaptic.tap();
          context.go('/files?section=uploadQueue');
        },
      ),
    ];

    if (isTablet) {
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(child: cards[i]),
            ],
          ],
        ),
      );
    }
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: cards[0]),
            const SizedBox(width: 10),
            Expanded(child: cards[1]),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: cards[2]),
            const SizedBox(width: 10),
            Expanded(child: cards[3]),
          ],
        ),
      ],
    );
  }

  Widget _buildToolbar(
    BuildContext context, {
    required bool canAdmin,
    required _TaskScope effectiveScope,
    required bool isTablet,
    required bool isZh,
    required AppLocalizations l10n,
    required int totalCount,
    required int activeCount,
    required int failedCount,
    required int completedCount,
  }) {
    final tb = TabletV2Tokens.of(context);
    final env = context.env;
    final scopeBar =
        canAdmin
            ? _TasksSlidingPillBar(
              selectedIndex: effectiveScope == _TaskScope.system ? 1 : 0,
              onSelected: (i) {
                final next = i == 1 ? _TaskScope.system : _TaskScope.mine;
                if (next == _scope) return;
                setState(() => _scope = next);
                if (next == _TaskScope.system) {
                  ref.invalidate(adminTasksProvider);
                }
              },
              items: [
                _TasksPillItem(label: isZh ? '我的任务' : 'My Tasks'),
                _TasksPillItem(label: isZh ? '全站任务' : 'All System'),
              ],
            )
            : null;

    final filterBar = _TasksSlidingPillBar(
      selectedIndex: _TaskFilter.values.indexOf(_filter),
      onSelected: (i) => setState(() => _filter = _TaskFilter.values[i]),
      items: [
        _TasksPillItem(label: l10n.desktopFilterAll, count: totalCount),
        _TasksPillItem(label: l10n.adminTasksActive, count: activeCount),
        _TasksPillItem(
          label: l10n.adminTasksFailed,
          count: failedCount,
          danger: true,
        ),
        _TasksPillItem(label: l10n.desktopDone, count: completedCount),
      ],
    );

    final searchBox = Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 13),
      decoration: BoxDecoration(
        color:
            isTablet
                ? (tb.isSolid ? tb.selFill : tb.panelColor)
                : env.surfaceTint,
        gradient: isTablet && !tb.isSolid ? tb.panelGradient : null,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: isTablet ? tb.line : env.line09),
      ),
      child: Row(
        children: [
          OmniIcon(
            icon: OmniIcons.search,
            size: 15,
            color: isTablet ? tb.panelMuted : env.inkMuted,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _searchController,
              onChanged: (v) => setState(() => _query = v),
              textAlignVertical: TextAlignVertical.center,
              style: TextStyle(
                color: isTablet ? tb.panelInk : env.ink,
                fontSize: AppTypography.bodySmall,
              ),
              decoration: InputDecoration(
                isCollapsed: true,
                isDense: true,
                constraints: const BoxConstraints(),
                filled: false,
                fillColor: Colors.transparent,
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                hintText: l10n.adminTaskSearchHint,
                hintStyle: TextStyle(
                  color: isTablet ? tb.panelMuted : env.inkMuted,
                  fontSize: AppTypography.labelSmall,
                ),
              ),
            ),
          ),
          if (_query.isNotEmpty)
            GestureDetector(
              onTap: () {
                _searchController.clear();
                setState(() => _query = '');
              },
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: OmniIcon(
                  icon: OmniIcons.close,
                  size: 13,
                  color: isTablet ? tb.panelMuted : env.inkMuted,
                ),
              ),
            ),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (isTablet && constraints.maxWidth >= 900) {
          return Row(
            children: [
              if (scopeBar != null) ...[
                scopeBar,
                Container(
                  width: 1,
                  height: 22,
                  margin: const EdgeInsets.symmetric(horizontal: 10),
                  color: tb.line,
                ),
              ],
              Flexible(child: filterBar),
              const SizedBox(width: 12),
              SizedBox(width: 240, child: searchBox),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (scopeBar != null) ...[
              Row(
                children: [
                  scopeBar,
                  const SizedBox(width: 10),
                  Expanded(child: searchBox),
                ],
              ),
              const SizedBox(height: 10),
              filterBar,
            ] else ...[
              filterBar,
              const SizedBox(height: 10),
              searchBox,
            ],
          ],
        );
      },
    );
  }

  Widget _buildOwnTasksSection(
    BuildContext context, {
    required List<TaskRecord> tasks,
    required List<MediaImportQueueTask> imports,
    required int localUploadCount,
    required int serverUploadCount,
    required bool isTablet,
    required bool isZh,
    required AppLocalizations l10n,
  }) {
    if (_loading && tasks.isEmpty && imports.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 64),
        child: AppLoading(),
      );
    }

    final q = _query.trim().toLowerCase();
    final showUploadCard =
        (localUploadCount > 0 || serverUploadCount > 0) &&
        (_filter == _TaskFilter.all || _filter == _TaskFilter.active);
    final filteredImports = imports
        .where((t) => _matchesImport(t))
        .toList(growable: false);
    final filteredTasks = tasks
        .where((t) => _matchesOwnTask(t, q, isZh))
        .toList(growable: false);

    if (!showUploadCard && filteredImports.isEmpty && filteredTasks.isEmpty) {
      return _TaskPanelCard(
        isTablet: isTablet,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 44),
        child: EnvEmptyState(
          icon: OmniIcons.check,
          title:
              _filter == _TaskFilter.failed || _filter == _TaskFilter.completed
                  ? l10n.adminListEmpty
                  : l10n.desktopNothingRunning,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showUploadCard || filteredImports.isNotEmpty) ...[
          _TaskPanelCard(
            isTablet: isTablet,
            title: isZh ? '本机传输与媒体导入' : 'Local Uploads & Imports',
            subtitle:
                isZh
                    ? '${localUploadCount + serverUploadCount + filteredImports.length} 项活动队列'
                    : '${localUploadCount + serverUploadCount + filteredImports.length} queued items',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showUploadCard)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: _buildUploadQueueCard(
                      context,
                      localCount: localUploadCount,
                      serverCount: serverUploadCount,
                    ),
                  ),
                for (final item in filteredImports)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: MobileMediaImportTaskRow(
                      task: item,
                      onRetry:
                          () => ref
                              .read(mediaImportQueueProvider.notifier)
                              .retry(item.id),
                      onCancel:
                          () => ref
                              .read(mediaImportQueueProvider.notifier)
                              .cancel(item.id),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (filteredTasks.isNotEmpty)
          _TaskPanelCard(
            isTablet: isTablet,
            title: isZh ? '任务列表' : 'Tasks',
            subtitle:
                isZh
                    ? '${filteredTasks.length} 条记录'
                    : '${filteredTasks.length} items',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < filteredTasks.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      thickness: 1,
                      color:
                          isTablet
                              ? TabletV2Tokens.of(context).line
                              : context.env.line07,
                    ),
                  _buildUnifiedTaskRow(
                    context,
                    isTablet: isTablet,
                    isZh: isZh,
                    l10n: l10n,
                    title: _humanizeTaskTitle(
                      filteredTasks[i].taskType,
                      filteredTasks[i].phase ?? '',
                      isZh: isZh,
                    ),
                    taskType: filteredTasks[i].taskType,
                    ownerLabel: null,
                    timeText: _formatDateTime(filteredTasks[i].createdAt),
                    errorText: filteredTasks[i].errorMessage,
                    progress: filteredTasks[i].progress,
                    isActive:
                        filteredTasks[i].isRunning ||
                        filteredTasks[i].isQueued ||
                        filteredTasks[i].isPending,
                    isFailed:
                        filteredTasks[i].isFailed ||
                        filteredTasks[i].status == 'RETRY_WAIT',
                    isCompleted: filteredTasks[i].isCompleted,
                    statusLabel: _ownStatusLabel(l10n, filteredTasks[i]),
                    onTap: () => _showTaskDetails(context, filteredTasks[i]),
                    onRetry:
                        filteredTasks[i].isFailed ||
                                filteredTasks[i].status == 'RETRY_WAIT'
                            ? () =>
                                unawaited(_retryOwnTask(filteredTasks[i].id))
                            : null,
                    onCancel:
                        filteredTasks[i].canCancel
                            ? () =>
                                unawaited(_cancelOwnTask(filteredTasks[i].id))
                            : null,
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildSystemTasksSection(
    BuildContext context, {
    required AsyncValue<AdminTaskManagementView> adminTasksAsync,
    required bool isTablet,
    required bool isZh,
    required AppLocalizations l10n,
  }) {
    final q = _query.trim().toLowerCase();
    return adminTasksAsync.when(
      loading:
          () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 64),
            child: AppLoading(),
          ),
      error:
          (error, _) => _TaskPanelCard(
            isTablet: isTablet,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
            child: EnvEmptyState(
              icon: OmniIcons.clock,
              title: l10n.errorOperationFailed,
              message: describeUserFacingError(error, l10n: l10n).message,
              actionLabel: l10n.coreRetry,
              onAction: () => ref.invalidate(adminTasksProvider),
            ),
          ),
      data: (view) {
        final filtered = view.items
            .where((t) => _matchesAdminTask(t, q, isZh))
            .toList(growable: false);
        if (filtered.isEmpty) {
          return _TaskPanelCard(
            isTablet: isTablet,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 44),
            child: EnvEmptyState(
              icon: OmniIcons.check,
              title: l10n.adminListEmpty,
            ),
          );
        }
        return _TaskPanelCard(
          isTablet: isTablet,
          title: isZh ? '全站运维任务' : 'System Tasks',
          subtitle:
              isZh ? '${filtered.length} 条记录' : '${filtered.length} items',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < filtered.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 1,
                    color:
                        isTablet
                            ? TabletV2Tokens.of(context).line
                            : context.env.line07,
                  ),
                Builder(
                  builder: (context) {
                    final task = filtered[i];
                    final status = task.status.toUpperCase();
                    final active = _isAdminActive(status);
                    final failed = _isAdminFailed(status);
                    final completed = _isAdminCompleted(status);
                    final title = _humanizeTaskTitle(
                      task.taskType,
                      task.description,
                      isZh: isZh,
                    );
                    final statusLabel =
                        failed
                            ? l10n.desktopTaskStatusFailed
                            : active
                            ? l10n.adminTasksActive
                            : l10n.desktopTaskStatusCompleted;
                    return _buildUnifiedTaskRow(
                      context,
                      isTablet: isTablet,
                      isZh: isZh,
                      l10n: l10n,
                      title: title,
                      taskType: task.taskType,
                      ownerLabel: task.ownerLabel,
                      timeText: _formatIsoTime(task.createdAt),
                      errorText: task.errorSummary,
                      progress: completed ? 100 : (active ? 50 : 0),
                      isActive: active,
                      isFailed: failed,
                      isCompleted: completed,
                      statusLabel: statusLabel,
                      onTap:
                          () => unawaited(
                            _openAdminTaskDetail(
                              context,
                              task: task,
                              title: title,
                              statusLabel: statusLabel,
                              isFailed: failed,
                              isActive: active,
                            ),
                          ),
                      onRetry:
                          failed
                              ? () => unawaited(_retryAdminTask(task))
                              : null,
                      onCancel:
                          active
                              ? () => unawaited(_cancelAdminTask(task, title))
                              : null,
                    );
                  },
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildUnifiedTaskRow(
    BuildContext context, {
    required bool isTablet,
    required bool isZh,
    required AppLocalizations l10n,
    required String title,
    required String taskType,
    required String? ownerLabel,
    required String timeText,
    required String? errorText,
    required int progress,
    required bool isActive,
    required bool isFailed,
    required bool isCompleted,
    required String statusLabel,
    required VoidCallback onTap,
    required VoidCallback? onRetry,
    required VoidCallback? onCancel,
  }) {
    final tb = TabletV2Tokens.of(context);
    final env = context.env;
    final Color tone =
        isFailed
            ? env.statusDanger
            : isActive
            ? tb.progAccent
            : SeverityColors.good;
    final OmniIconsData icon =
        isFailed
            ? OmniIcons.info
            : isActive
            ? OmniIcons.clock
            : OmniIcons.check;

    final metaParts = <String>[
      taskType,
      if (ownerLabel != null && ownerLabel.trim().isNotEmpty) ownerLabel.trim(),
      if (timeText.isNotEmpty) timeText,
    ];

    return Material(
      color: Colors.transparent,
      child: InkWell(
        hoverColor: tb.selFill.withValues(alpha: 0.45),
        splashColor: tb.selFill,
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isTablet ? 20 : 14,
            vertical: isTablet ? 14 : 12,
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: tone.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: OmniIcon(icon: icon, size: 17, color: tone),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isTablet ? tb.panelInk : env.ink,
                        fontSize: AppTypography.bodyMedium,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      metaParts.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isTablet ? tb.panelMuted : env.inkMuted,
                        fontSize: AppTypography.labelSmall,
                      ),
                    ),
                    if (isFailed &&
                        errorText != null &&
                        errorText.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        userFacingErrorText(errorText.trim(), l10n: l10n),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: env.statusDanger,
                          fontSize: AppTypography.labelMicro,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (isTablet && (isActive || isCompleted)) ...[
                const SizedBox(width: 16),
                SizedBox(
                  width: 96,
                  height: 6,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ColoredBox(color: tb.selFill),
                        FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: (progress.clamp(0, 100)) / 100.0,
                          child: ColoredBox(color: tb.progAccent),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 38,
                  child: Text(
                    '${progress.clamp(0, 100)}%',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: tb.panelMuted,
                      fontSize: AppTypography.labelSmall,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 3.5,
                ),
                decoration: BoxDecoration(
                  color: tone.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: tone.withValues(alpha: 0.28)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: tone,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      statusLabel,
                      style: TextStyle(
                        color: tone,
                        fontSize: AppTypography.labelNano,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              if (onRetry != null) ...[
                const SizedBox(width: 8),
                MobilePressable(
                  onTap: onRetry,
                  child: Container(
                    height: 30,
                    padding: const EdgeInsets.symmetric(horizontal: 11),
                    decoration: BoxDecoration(
                      color: tb.selFill,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: tb.line),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      l10n.coreRetry,
                      style: TextStyle(
                        color: isTablet ? tb.panelInk : env.ink,
                        fontSize: AppTypography.labelMicro,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ] else if (onCancel != null) ...[
                const SizedBox(width: 8),
                MobilePressable(
                  onTap: onCancel,
                  child: Container(
                    height: 30,
                    padding: const EdgeInsets.symmetric(horizontal: 11),
                    decoration: BoxDecoration(
                      color: env.statusDanger.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: env.statusDanger.withValues(alpha: 0.30),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      l10n.adminTaskCancel,
                      style: TextStyle(
                        color: env.statusDanger,
                        fontSize: AppTypography.labelMicro,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openAdminTaskDetail(
    BuildContext context, {
    required AdminTaskRecord task,
    required String title,
    required String statusLabel,
    required bool isFailed,
    required bool isActive,
  }) async {
    final l10n = AppLocalizations.of(context);
    final ambience = MobileSheetAmbience.capture(context);
    await showMobileModalSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      presentation: MobileSheetPresentation.sideDrawer,
      sheetSize: MobileSheetSize.standard,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final isTablet = isMobileTabletModal(sheetContext);
        return BackdropVisualScope(
          data: BackdropVisualData.inactive,
          child: ambience.wrap(
            MobileSheetSemantics(
              child: MobileModalGlassShell(
                child: SafeArea(
                  top: false,
                  bottom: !isTablet,
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      22,
                      isTablet ? 20 : 12,
                      22,
                      24,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!isTablet)
                          const MobileSheetDragHandle(
                            topMargin: 0,
                            bottomMargin: 12,
                          ),
                        MobileSheetTitleBar(
                          title: title,
                          padding: const EdgeInsets.fromLTRB(0, 0, 0, 14),
                          onClose: () => Navigator.of(sheetContext).pop(),
                        ),
                        _TaskDetailField(
                          label: l10n.adminTaskIdColumn,
                          value: task.id,
                        ),
                        _TaskDetailField(
                          label: l10n.adminTaskFieldHandler,
                          value: task.taskType,
                        ),
                        if (task.ownerLabel?.trim().isNotEmpty == true)
                          _TaskDetailField(
                            label: l10n.adminTaskOwner,
                            value: task.ownerLabel!.trim(),
                          ),
                        if (task.routingKey?.trim().isNotEmpty == true)
                          _TaskDetailField(
                            label: l10n.adminTaskFieldQueue,
                            value: task.routingKey!.trim(),
                          ),
                        _TaskDetailField(
                          label: l10n.adminTaskRetryCount,
                          value: '${task.retryCount}',
                        ),
                        if (task.createdAt.isNotEmpty)
                          _TaskDetailField(
                            label: l10n.adminTaskCreatedAt,
                            value: _formatIsoTime(task.createdAt),
                          ),
                        if (task.errorSummary?.trim().isNotEmpty == true)
                          _TaskDetailField(
                            label: l10n.adminTaskErrorSummary,
                            value: task.errorSummary!.trim(),
                          ),
                        if (isFailed || isActive) ...[
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              if (isFailed)
                                FilledButton(
                                  onPressed: () {
                                    Navigator.of(sheetContext).pop();
                                    unawaited(_retryAdminTask(task));
                                  },
                                  child: Text(l10n.coreRetry),
                                ),
                              if (isActive)
                                OutlinedButton(
                                  onPressed: () {
                                    Navigator.of(sheetContext).pop();
                                    unawaited(_cancelAdminTask(task, title));
                                  },
                                  child: Text(l10n.adminTaskCancel),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildErrorBanner(BuildContext context, Object error) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: env.statusDanger.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: env.statusDanger.withValues(alpha: 0.30)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, size: 18, color: env.statusDanger),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              describeUserFacingError(error, l10n: l10n).message,
              style: TextStyle(
                color: env.ink,
                fontSize: AppTypography.bodySmall,
              ),
            ),
          ),
          TextButton(
            onPressed: () => unawaited(_load()),
            style: TextButton.styleFrom(foregroundColor: env.statusDanger),
            child: Text(l10n.coreRetry),
          ),
        ],
      ),
    );
  }

  Widget _buildUploadQueueCard(
    BuildContext context, {
    required int localCount,
    required int serverCount,
  }) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    return MobilePressable(
      semanticLabel: l10n.filesUploadQueue,
      onTap: () => context.go('/files?section=uploadQueue'),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: env.accentInk.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: env.line12),
        ),
        child: Row(
          children: [
            OmniIcon(icon: OmniIcons.upload, color: env.accentInk, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.filesUploadQueue,
                    style: TextStyle(
                      color: env.ink,
                      fontSize: AppTypography.bodyMedium,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '${l10n.filesUploadOriginLocal}: $localCount · '
                    '${l10n.filesUploadOriginServer}: $serverCount',
                    style: TextStyle(
                      color: env.inkMuted,
                      fontSize: AppTypography.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
            OmniIcon(icon: OmniIcons.chevron, size: 16, color: env.inkMuted),
          ],
        ),
      ),
    );
  }

  String _ownStatusLabel(AppLocalizations l10n, TaskRecord task) {
    if (task.isFailed || task.status == 'RETRY_WAIT') {
      return l10n.desktopTaskStatusFailed;
    }
    if (task.isRunning || task.isQueued || task.isPending) {
      return l10n.adminTasksActive;
    }
    return l10n.desktopTaskStatusCompleted;
  }

  String _formatDateTime(DateTime dt) {
    final local = dt.toLocal();
    final mm = local.month.toString().padLeft(2, '0');
    final dd = local.day.toString().padLeft(2, '0');
    final hh = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return '$mm/$dd $hh:$min';
  }

  String _formatIsoTime(String raw) {
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return raw;
    return _formatDateTime(parsed);
  }

  String _humanizeTaskTitle(
    String taskType,
    String rawDesc, {
    required bool isZh,
  }) {
    final normalized = taskType.trim().toUpperCase();
    final trimmed = rawDesc.trim();
    final isRaw =
        trimmed.isEmpty ||
        trimmed.startsWith('处理消息任务 ') ||
        trimmed.startsWith('{') ||
        trimmed.startsWith('[') ||
        RegExp(r'^[A-Z0-9_]+$').hasMatch(trimmed);
    if (!isRaw) return trimmed;
    return switch (normalized) {
      'PHOTO_AI_ANALYSIS' => isZh ? '照片 AI 分析' : 'Photo AI Analysis',
      'THUMBNAIL' => isZh ? '生成文件缩略图' : 'Thumbnail Generation',
      'MEDIA_AUTO_IMPORT' => isZh ? '媒体自动导入' : 'Media Auto Import',
      'FILE_SECURITY_SCAN' => isZh ? '扫描文件安全威胁' : 'File Security Scan',
      'COMIC_PARSE' => isZh ? '漫画解析' : 'Comic Parse',
      'MUSIC_SCAN' => isZh ? '音乐库扫描' : 'Music Library Scan',
      'VIDEO_SCAN' => isZh ? '影视库扫描' : 'Video Library Scan',
      'VIDEO_TRANSCODE' => isZh ? '视频转码' : 'Video Transcode',
      'BOOK_PARSE' => isZh ? '电子书解析' : 'Book Parse',
      'STORAGE_RECALCULATE' => isZh ? '存储用量重算' : 'Storage Recalculation',
      _ when trimmed.isNotEmpty => trimmed,
      _ => isZh ? '后台任务' : 'Background Task',
    };
  }
}

/// 任务中心 KPI 卡片（对齐管理台 20px 圆角卡片语言）。
class _TaskKpiCard extends StatelessWidget {
  const _TaskKpiCard({
    required this.label,
    required this.value,
    required this.footnote,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.accent,
  });

  final String label;
  final String value;
  final String footnote;
  final OmniIconsData icon;
  final Color? accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tb = TabletV2Tokens.of(context);
    final env = context.env;
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    final radius = BorderRadius.circular(isTablet ? 20 : 18);
    final borderColor =
        selected
            ? (accent ?? tb.progAccent)
            : (isTablet
                ? (tb.isLight && !tb.isSolid ? tb.line : tb.panelBorder)
                : env.line09);

    return MobilePressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: MotionToken.reduced(
          context,
          MobileLayoutTokens.stateDuration,
        ),
        curve: MobileLayoutTokens.motionCurve,
        padding: EdgeInsets.all(isTablet ? 18 : 14),
        decoration: BoxDecoration(
          color:
              isTablet
                  ? tb.panelColor
                  : (LowPerfScope.isSolidSurface(context) ||
                          env.brightness == Brightness.light
                      ? env.surfaceGlass
                      : env.surfaceTint),
          gradient: isTablet ? tb.panelGradient : null,
          borderRadius: radius,
          border: Border.all(color: borderColor, width: selected ? 1.5 : 1.0),
          boxShadow: isTablet ? tb.panelShadows : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isTablet ? tb.panelMuted : env.inkMuted,
                      fontSize: AppTypography.labelSmall,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: (accent ?? tb.progAccent).withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: OmniIcon(
                    icon: icon,
                    size: 15,
                    color: accent ?? tb.panelInk2,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              value,
              style: TextStyle(
                fontFamily: AppTypography.serifFamily,
                fontFamilyFallback: AppTypography.serifFamilyFallback,
                color: accent ?? (isTablet ? tb.panelInk : env.ink),
                fontSize: AppTypography.displayMedium,
                height: 1.0,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              footnote,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isTablet ? tb.panelMuted : env.inkMuted,
                fontSize: AppTypography.labelMicro,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 任务中心面板卡片容器。
class _TaskPanelCard extends StatelessWidget {
  const _TaskPanelCard({
    required this.isTablet,
    required this.child,
    this.title,
    this.subtitle,
    this.padding,
  });

  final bool isTablet;
  final Widget child;
  final String? title;
  final String? subtitle;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final tb = TabletV2Tokens.of(context);
    final env = context.env;
    final radius = BorderRadius.circular(isTablet ? 20 : 18);
    final borderColor =
        isTablet
            ? (tb.isLight && !tb.isSolid ? tb.line : tb.panelBorder)
            : env.line09;
    final dividerColor = isTablet ? tb.line : env.line07;
    return DecoratedBox(
      decoration: BoxDecoration(
        color:
            isTablet
                ? tb.panelColor
                : (LowPerfScope.isSolidSurface(context) ||
                        env.brightness == Brightness.light
                    ? env.surfaceGlass
                    : env.surfaceTint),
        gradient: isTablet ? tb.panelGradient : null,
        borderRadius: radius,
        border: Border.all(color: borderColor),
        boxShadow: isTablet ? tb.panelShadows : null,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null) ...[
              Padding(
                padding: EdgeInsets.fromLTRB(
                  isTablet ? 20 : 14,
                  isTablet ? 15 : 13,
                  isTablet ? 16 : 14,
                  isTablet ? 13 : 11,
                ),
                child: Row(
                  children: [
                    Text(
                      title!,
                      style: TextStyle(
                        color: isTablet ? tb.panelInk : env.ink,
                        fontSize: AppTypography.titleSmall,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: tb.selFill,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          subtitle!,
                          style: TextStyle(
                            color: tb.panelMuted,
                            fontSize: AppTypography.labelNano,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Divider(height: 1, thickness: 1, color: dividerColor),
            ],
            if (padding != null)
              Padding(padding: padding!, child: child)
            else
              child,
          ],
        ),
      ),
    );
  }
}

class _TasksPillItem {
  const _TasksPillItem({required this.label, this.count, this.danger = false});

  final String label;
  final int? count;
  final bool danger;
}

/// 任务中心统一五态材质分页/筛选条（复用 [TabletSegmentedTabs]）。
class _TasksSlidingPillBar extends StatelessWidget {
  const _TasksSlidingPillBar({
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<_TasksPillItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return TabletSegmentedTabs(
      items: [
        for (final item in items)
          TabletTabItem(
            label: item.label,
            count: item.count,
            danger: item.danger,
          ),
      ],
      selectedIndex: selectedIndex,
      onSelected: onSelected,
    );
  }
}

Future<void> _showTaskDetails(BuildContext context, TaskRecord task) {
  final ambience = MobileSheetAmbience.capture(context);
  return showMobileModalSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    presentation: MobileSheetPresentation.sideDrawer,
    sheetSize: MobileSheetSize.standard,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      final isTablet = isMobileTabletModal(sheetContext);
      return BackdropVisualScope(
        data: BackdropVisualData.inactive,
        child: ambience.wrap(
          MobileSheetSemantics(
            child: MobileModalGlassShell(
              child: SafeArea(
                top: false,
                bottom: !isTablet,
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(22, isTablet ? 20 : 10, 22, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!isTablet)
                        const MobileSheetDragHandle(
                          topMargin: 0,
                          bottomMargin: 12,
                        ),
                      MobileSheetTitleBar(
                        title:
                            AppLocalizations.of(
                              sheetContext,
                            ).adminTaskDetailTitle,
                        padding: const EdgeInsets.fromLTRB(0, 0, 0, 14),
                        onClose: () => Navigator.of(sheetContext).pop(),
                      ),
                      _TaskDetailField(
                        label:
                            AppLocalizations.of(sheetContext).adminTaskIdColumn,
                        value: task.id,
                      ),
                      _TaskDetailField(
                        label:
                            AppLocalizations.of(
                              sheetContext,
                            ).adminFilterTaskType,
                        value: MobileTaskRow._formatTaskTitle(
                          task,
                          Localizations.localeOf(sheetContext).languageCode ==
                              'zh',
                        ),
                      ),
                      _TaskDetailField(
                        label:
                            AppLocalizations.of(
                              sheetContext,
                            ).adminTaskCreatedAt,
                        value: MaterialLocalizations.of(
                          sheetContext,
                        ).formatMediumDate(task.createdAt),
                      ),
                      if (task.phase?.isNotEmpty == true)
                        _TaskDetailField(
                          label:
                              AppLocalizations.of(
                                sheetContext,
                              ).videoTaskProgressDialog,
                          value: '${task.phase} · ${task.progress}%',
                        ),
                      if (task.result?.trim().isNotEmpty == true)
                        _TaskDetailField(
                          label:
                              AppLocalizations.of(
                                sheetContext,
                              ).desktopTaskStatusCompleted,
                          value: task.result!,
                        ),
                      if (task.errorMessage?.trim().isNotEmpty == true)
                        _TaskDetailField(
                          label:
                              AppLocalizations.of(
                                sheetContext,
                              ).desktopTaskStatusFailed,
                          value: userFacingErrorText(
                            task.errorMessage!,
                            l10n: AppLocalizations.of(sheetContext),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _TaskDetailField extends StatelessWidget {
  const _TaskDetailField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: AppTypography.labelSmall,
              color: context.env.inkMuted,
            ),
          ),
          const SizedBox(height: 3),
          SelectableText(
            value,
            style: TextStyle(
              fontSize: AppTypography.bodyMedium,
              color: context.env.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class MobileTaskRow extends StatelessWidget {
  const MobileTaskRow({
    required this.task,
    required this.onRetry,
    this.onCancel,
    this.onDismiss,
    this.grouped = false,
    this.showBottomDivider = false,
    super.key,
  });

  final TaskRecord task;
  final VoidCallback onRetry;
  final VoidCallback? onCancel;
  final VoidCallback? onDismiss;

  /// 是否位于原型 `.mt-list` 分组卡片内；为 true 时不自绘外框，只渲染内部发丝底线。
  final bool grouped;
  final bool showBottomDivider;

  static String _formatTaskTitle(TaskRecord task, bool isZh) {
    final type = task.taskType.trim().toUpperCase();
    final localized = switch (type) {
      'PHOTO_AI_ANALYSIS' => isZh ? '照片 AI 分析' : 'Photo AI Analysis',
      'THUMBNAIL' => isZh ? '缩略图生成' : 'Thumbnail Generation',
      'MEDIA_AUTO_IMPORT' => isZh ? '媒体自动导入' : 'Media Auto Import',
      'FILE_SECURITY_SCAN' => isZh ? '文件安全扫描' : 'File Security Scan',
      'BACKDROP_SECURITY_SCAN' => isZh ? '背景安全扫描' : 'Backdrop Security Scan',
      'COMIC_PARSE' => isZh ? '漫画解析' : 'Comic Parse',
      'MUSIC_SCAN' => isZh ? '音乐库扫描' : 'Music Library Scan',
      'VIDEO_SCAN' => isZh ? '影视库扫描' : 'Video Library Scan',
      'VIDEO_TRANSCODE' => isZh ? '视频转码' : 'Video Transcode',
      'BOOK_PARSE' => isZh ? '电子书解析' : 'Book Parse',
      'STORAGE_RECALCULATE' => isZh ? '存储用量重算' : 'Storage Recalculation',
      _ =>
        type.isEmpty
            ? (isZh ? '后台任务' : 'Background Task')
            : type
                .toLowerCase()
                .split('_')
                .where((s) => s.isNotEmpty)
                .map((s) => '${s[0].toUpperCase()}${s.substring(1)}')
                .join(' '),
    };
    final raw = task.result?.trim() ?? '';
    // 后端任务结果常为 JSON 负载，绝不把原始 JSON 串直接当作任务标题展示。
    if (raw.isNotEmpty && !raw.startsWith('{') && !raw.startsWith('[')) {
      return raw;
    }
    return localized;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final isRetryWaiting = task.status == 'RETRY_WAIT';
    final tone =
        task.isFailed
            ? env.statusDanger
            : isRetryWaiting
            ? env.statusWarning
            : task.isCompleted
            ? env.accentInk
            : task.isRunning
            ? env.accentInk
            : env.inkMuted;
    final status =
        task.isFailed
            ? l10n.desktopTaskStatusFailed
            : task.isCompleted
            ? l10n.desktopTaskStatusCompleted
            : task.isRunning
            ? l10n.desktopTaskStatusRunning
            : isRetryWaiting
            ? l10n.adminTaskStatusRetryWait
            : task.isCancelled
            ? l10n.desktopTaskStatusCancelled
            : l10n.desktopTaskStatusQueued;
    final title = _formatTaskTitle(task, isZh);
    final createdLabel = MaterialLocalizations.of(
      context,
    ).formatShortDate(task.createdAt);
    final subtitleText =
        task.errorMessage?.trim().isNotEmpty == true
            ? userFacingErrorText(task.errorMessage!, l10n: l10n)
            : task.isRunning && task.progress > 0
            ? '${task.progress}% · $createdLabel'
            : createdLabel;
    final isTablet = MediaQuery.sizeOf(context).shortestSide >= 700;
    final tb = TabletV2Tokens.of(context);
    final content = Container(
      padding: EdgeInsets.symmetric(
        horizontal: grouped && isTablet ? 0 : 14,
        vertical: 13,
      ),
      decoration:
          grouped
              ? BoxDecoration(
                border:
                    showBottomDivider
                        ? Border(bottom: BorderSide(color: env.line09))
                        : null,
              )
              : BoxDecoration(
                color: env.surfaceTint,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: env.line09),
              ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: OmniIcon(
                icon:
                    task.isRunning
                        ? OmniIcons.refresh
                        : task.isCompleted
                        ? OmniIcons.check
                        : task.isFailed
                        ? OmniIcons.info
                        : OmniIcons.clock,
                size: 17,
                color: tone,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.bodyMedium,
                    fontWeight: FontWeight.w600,
                    color: env.ink,
                  ),
                ),
                const SizedBox(height: 3),
                // 对齐原型 Tasks.tsx:22-27：状态胶囊下放至次行，避免窄屏大字号下与重试/关闭钮争抢标题宽度。
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: tone.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        status,
                        style: TextStyle(
                          fontSize: AppTypography.labelNano,
                          fontWeight: FontWeight.w700,
                          color: tone,
                        ),
                      ),
                    ),
                    Text(
                      subtitleText,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppTypography.labelSmall,
                        color:
                            task.errorMessage?.trim().isNotEmpty == true
                                ? env.statusDanger
                                : env.inkMuted,
                      ),
                    ),
                  ],
                ),
                if (task.isRunning) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: (task.progress / 100).clamp(0.0, 1.0),
                            minHeight: 3,
                            color: env.accent,
                            backgroundColor: env.line12,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${task.progress.clamp(0, 100)}%',
                        style: TextStyle(
                          fontSize: AppTypography.labelNano,
                          fontWeight: FontWeight.w700,
                          color: env.accentInk,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (task.canRetry) ...[
            const SizedBox(width: 6),
            MobilePressable(
              semanticLabel: l10n.desktopRetry,
              onTap: onRetry,
              child: Container(
                constraints: const BoxConstraints(minHeight: 36),
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 6,
                ),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isTablet ? tb.btnAccent : env.accent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  l10n.desktopRetry,
                  style: TextStyle(
                    fontSize: AppTypography.labelSmall,
                    fontWeight: FontWeight.w700,
                    color: isTablet ? tb.btnAccentInk : env.onAccent,
                  ),
                ),
              ),
            ),
          ],
          if (task.canCancel && onCancel != null) ...[
            const SizedBox(width: 6),
            MobilePressable(
              semanticLabel: l10n.adminTaskCancel,
              onTap: onCancel,
              child: Container(
                constraints: const BoxConstraints(minHeight: 36),
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 6,
                ),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: TabletV2Tokens.of(context).line,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: TabletV2Tokens.of(context).line2),
                ),
                child: Text(
                  l10n.adminTaskCancel,
                  style: TextStyle(
                    fontSize: AppTypography.labelSmall,
                    fontWeight: FontWeight.w700,
                    color: TabletV2Tokens.of(context).panelInk,
                  ),
                ),
              ),
            ),
          ],
          if (onDismiss != null) ...[
            const SizedBox(width: 6),
            MobilePressable(
              semanticLabel:
                  Localizations.localeOf(context).languageCode == 'zh'
                      ? '忽略'
                      : 'Dismiss',
              onTap: onDismiss,
              child: Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: env.line09,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: OmniIcon(
                  icon: OmniIcons.close,
                  size: 14,
                  color: env.inkMuted,
                ),
              ),
            ),
          ],
        ],
      ),
    );
    final pressable = MobilePressable(
      semanticLabel: title,
      onTap: () => unawaited(_showTaskDetails(context, task)),
      child: content,
    );
    if (grouped) {
      return pressable;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: pressable,
    );
  }
}

class MobileMediaImportTaskRow extends StatelessWidget {
  const MobileMediaImportTaskRow({
    required this.task,
    required this.onRetry,
    required this.onCancel,
    super.key,
  });

  final MediaImportQueueTask task;
  final VoidCallback onRetry;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final status = switch (task.status) {
      MediaImportQueueStatus.queued => l10n.desktopTaskStatusQueued,
      MediaImportQueueStatus.uploading ||
      MediaImportQueueStatus.processing => l10n.desktopTaskStatusRunning,
      MediaImportQueueStatus.completed => l10n.desktopTaskStatusCompleted,
      MediaImportQueueStatus.failed => l10n.desktopTaskStatusFailed,
      MediaImportQueueStatus.cancelled => l10n.desktopTaskStatusCancelled,
    };
    final tone =
        task.isFailed
            ? env.statusDanger
            : task.status == MediaImportQueueStatus.completed
            ? env.accentInk
            : task.isActive
            ? env.accentInk
            : env.inkMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: env.line07)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: OmniIcon(
                icon:
                    task.status == MediaImportQueueStatus.completed
                        ? OmniIcons.check
                        : task.isFailed
                        ? OmniIcons.info
                        : OmniIcons.upload,
                size: 17,
                color: tone,
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.bodyMedium,
                    fontWeight: FontWeight.w600,
                    color: env.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  status,
                  style: TextStyle(
                    fontSize: AppTypography.labelSmall,
                    color: tone,
                  ),
                ),
                if (task.isActive) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: task.progress,
                      minHeight: 4,
                      color: env.accent,
                      backgroundColor: env.line12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (task.canRetry)
            TextButton(onPressed: onRetry, child: Text(l10n.desktopRetry))
          else if (task.isActive)
            IconButton(
              tooltip: l10n.desktopCancel,
              onPressed: onCancel,
              icon: OmniIcon(
                icon: OmniIcons.close,
                size: 18,
                color: env.inkMuted,
              ),
            ),
        ],
      ),
    );
  }
}
