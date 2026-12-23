import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/env_empty_state.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/files/application/file_browser_controller.dart';
import 'package:omninest/features/files/application/media_import_queue_controller.dart';
import 'package:omninest/features/tasks/application/task_controller.dart';
import 'package:omninest/features/tasks/domain/task_record.dart';

part 'tasks_page_rows.dart';

enum _TaskFilter { all, active, failed, completed }

class MobileTasksPage extends ConsumerStatefulWidget {
  const MobileTasksPage({super.key});

  @override
  ConsumerState<MobileTasksPage> createState() => _MobileTasksPageState();
}

class _MobileTasksPageState extends ConsumerState<MobileTasksPage> {
  bool _loading = true;
  Object? _loadError;
  _TaskFilter _filter = _TaskFilter.all;
  final Set<String> _dismissedTaskIds = <String>{};
  final Set<String> _dismissedImportIds = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_load());
      }
    });
  }

  bool _onBodyScrollNotification(ScrollNotification notification) {
    if (notification.metrics.axis == Axis.vertical &&
        notification.metrics.extentAfter < 240) {
      unawaited(_loadMore());
    }
    return false;
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      if (ref.read(userCapabilitiesProvider).canViewOwnTasks) {
        await ref.read(taskListProvider.notifier).load();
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

  Future<void> _retryTask(String id) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref.read(taskListProvider.notifier).retry(id);
      if (mounted) {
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

  Future<void> _cancelTask(String id) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showMobileConfirmSheet(
      context,
      title: l10n.adminTaskCancelConfirmTitle,
      message: l10n.adminTaskCancelConfirmMessage,
      confirmLabel: l10n.adminTaskCancel,
      destructive: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    try {
      await ref.read(taskListProvider.notifier).cancelTask(id);
      if (!mounted) {
        return;
      }
      showOmniFeedback(
        context,
        l10n.tasksCancelledToast,
        severity: OmniFeedbackSeverity.success,
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.tasksCancelFailed, error),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  bool _matchesTask(TaskRecord task) {
    return switch (_filter) {
      _TaskFilter.all => true,
      _TaskFilter.active =>
        task.isRunning ||
            task.isQueued ||
            (task.isPending && task.status != 'RETRY_WAIT'),
      _TaskFilter.failed => task.isFailed || task.status == 'RETRY_WAIT',
      _TaskFilter.completed => task.isCompleted || task.isCancelled,
    };
  }

  bool _matchesImport(MediaImportQueueTask task) {
    return switch (_filter) {
      _TaskFilter.all => true,
      _TaskFilter.active => task.isActive,
      _TaskFilter.failed => task.isFailed,
      _TaskFilter.completed => task.status == MediaImportQueueStatus.completed,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tasks = ref.watch(taskListProvider);
    final summary = ref.watch(activeTaskSummaryProvider).asData?.value;
    final imports = ref.watch(mediaImportQueueProvider).reversed.toList();
    final files = ref.watch(fileBrowserControllerProvider).asData?.value;
    final uploads = files?.uploadQueueBadgeCount ?? 0;
    final loadedActive =
        tasks
            .where((task) => task.isRunning || task.isQueued || task.isPending)
            .length;
    final loadedFailed = tasks.where((task) => task.isFailed).length;
    final active =
        (summary?.activeCount ?? loadedActive) +
        imports.where((task) => task.isActive).length +
        uploads;
    final failed =
        (summary?.failedCount ?? loadedFailed) +
        imports.where((task) => task.isFailed).length;
    final isEmpty =
        tasks.isEmpty &&
        imports.isEmpty &&
        (files?.uploadQueueBadgeCount ?? 0) == 0;

    final hasFinished =
        tasks.any(
          (t) =>
              (t.isCompleted || t.isCancelled) &&
              !_dismissedTaskIds.contains(t.id),
        ) ||
        imports.any(
          (t) =>
              t.status == MediaImportQueueStatus.completed &&
              !_dismissedImportIds.contains(t.id),
        );
    final isZh = Localizations.localeOf(context).languageCode == 'zh';

    final viewportWidth = MediaQuery.sizeOf(context).width;
    final isTablet = MediaQuery.sizeOf(context).shortestSide >= 700;
    final horizontalPad =
        isTablet ? (viewportWidth * 0.04).clamp(28.0, 56.0) : 20.0;
    final headerHorizontalPad =
        isTablet
            ? (((viewportWidth - 1120.0) / 2.0).clamp(0.0, double.infinity) +
                horizontalPad)
            : 14.0;

    return MobilePageSurface(
      backdropOpacity: 0.92,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: MobileOverlayScaffold(
          title: l10n.desktopBackgroundTasks,
          subtitle: l10n.desktopTasksSummary(active, failed),
          headerHorizontalPadding: headerHorizontalPad,
          backTooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onBack: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              context.go('/portal');
            }
          },
          scrollResetKey: _filter,
          actions: [
            if (hasFinished)
              MobileGlassIconButton(
                tooltip: isZh ? '清理已完成' : 'Clear finished',
                vector: OmniIcons.check,
                onPressed: () {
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
                },
              ),
            MobileGlassIconButton(
              tooltip: l10n.videoRefreshTooltip,
              vector: OmniIcons.refresh,
              onPressed: () {
                if (!_loading) {
                  unawaited(_load());
                }
              },
            ),
          ],
          bodyBuilder:
              (context, topInset) => Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  // 对齐原型 tablet.css:221-240：顶栏通栏铺满，正文区在平板使用 1120px 宽舞台。
                  constraints: BoxConstraints(maxWidth: isTablet ? 1120 : 650),
                  child: NestedScrollView(
                    headerSliverBuilder:
                        (context, _) => [
                          SliverToBoxAdapter(child: SizedBox(height: topInset)),
                          SliverToBoxAdapter(
                            child: _buildFilterBar(
                              context,
                              isTablet: isTablet,
                              horizontalPad: horizontalPad,
                            ),
                          ),
                          if (_loadError != null)
                            SliverToBoxAdapter(
                              child: _buildErrorBanner(context, _loadError!),
                            ),
                        ],
                    body: _buildBody(
                      context: context,
                      tasks: tasks,
                      imports: imports,
                      files: files,
                      isEmpty: isEmpty,
                      isTablet: isTablet,
                      horizontalPad: horizontalPad,
                    ),
                  ),
                ),
              ),
        ),
      ),
    );
  }

  Widget _buildFilterBar(
    BuildContext context, {
    required bool isTablet,
    required double horizontalPad,
  }) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final items = <(_TaskFilter, String)>[
      (_TaskFilter.all, l10n.desktopFilterAll),
      (_TaskFilter.active, l10n.adminTasksActive),
      (_TaskFilter.failed, l10n.adminTasksFailed),
      (_TaskFilter.completed, l10n.desktopDone),
    ];
    final activeIndex = items.indexWhere((e) => e.$1 == _filter).clamp(0, 3);
    final isLight = env.brightness == Brightness.light;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final trackBg =
        solidSurface
            ? env.segmentBg
            : (isLight
                ? env.ink.withValues(alpha: 0.06)
                : env.ink.withValues(alpha: 0.07));
    final thumbBg =
        solidSurface
            ? (isLight
                ? MobileSurfaceTokens.segSelectedLightSolid
                : MobileSurfaceTokens.segSelectedDarkSolid)
            : (isLight
                ? MobileSurfaceTokens.segSelectedLightGlass
                : MobileSurfaceTokens.segSelectedDarkGlass);
    return Padding(
      padding: EdgeInsets.fromLTRB(horizontalPad, 6, horizontalPad, 14),
      child: Align(
        alignment: isTablet ? Alignment.centerLeft : Alignment.center,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: isTablet ? 420 : double.infinity,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: trackBg,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Padding(
              padding: const EdgeInsets.all(3),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: AnimatedAlign(
                      duration: MotionToken.reduced(
                        context,
                        MotionToken.pageSwitch,
                      ),
                      curve: MobileLayoutTokens.motionCurve,
                      alignment: Alignment(
                        items.length <= 1
                            ? 0
                            : -1.0 + 2.0 * (activeIndex / (items.length - 1)),
                        0,
                      ),
                      child: FractionallySizedBox(
                        widthFactor: 1 / items.length,
                        heightFactor: 1,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: thumbBg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (final (filter, label) in items)
                        Expanded(
                          child: Semantics(
                            button: true,
                            selected: _filter == filter,
                            label: label,
                            child: InkWell(
                              onTap: () => setState(() => _filter = filter),
                              borderRadius: BorderRadius.circular(10),
                              child: SizedBox(
                                height: 44,
                                child: Center(
                                  child: Text(
                                    label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color:
                                          _filter == filter
                                              ? env.ink
                                              : env.inkMuted,
                                      fontSize: AppTypography.labelMedium,
                                      fontWeight:
                                          _filter == filter
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorBanner(BuildContext context, Object error) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: env.statusDanger.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: env.statusDanger.withValues(alpha: 0.30)),
        ),
        child: Row(
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 18,
              color: env.statusDanger,
            ),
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
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required List<TaskRecord> tasks,
    required List<MediaImportQueueTask> imports,
    required FileBrowserState? files,
    required bool isEmpty,
    required bool isTablet,
    required double horizontalPad,
  }) {
    if (_loading) {
      return const Center(child: AppLoading());
    }
    if (_loadError != null && isEmpty) {
      return EnvEmptyState(
        icon: OmniIcons.clock,
        title: AppLocalizations.of(context).errorOperationFailed,
        message:
            describeUserFacingError(
              _loadError!,
              l10n: AppLocalizations.of(context),
            ).message,
        actionLabel: AppLocalizations.of(context).coreRetry,
        onAction: () => unawaited(_load()),
      );
    }
    if (isEmpty) {
      return EnvEmptyState(
        icon: OmniIcons.check,
        title: AppLocalizations.of(context).desktopNothingRunning,
      );
    }
    final localUploadCount = files?.inlineUploadTasks.length ?? 0;
    final serverUploadCount = files?.uploadQueue.length ?? 0;
    final showUploadQueue = localUploadCount > 0 || serverUploadCount > 0;
    final filteredImports =
        imports
            .where(
              (t) => !_dismissedImportIds.contains(t.id) && _matchesImport(t),
            )
            .toList();
    final filteredTasks =
        tasks
            .where((t) => !_dismissedTaskIds.contains(t.id) && _matchesTask(t))
            .toList();
    final showUploadCard =
        showUploadQueue &&
        (_filter == _TaskFilter.all || _filter == _TaskFilter.active);
    final totalCount =
        filteredImports.length +
        filteredTasks.length +
        (showUploadCard ? 1 : 0);

    if (totalCount == 0) {
      return EnvEmptyState(
        icon: OmniIcons.check,
        title: AppLocalizations.of(context).desktopNothingRunning,
      );
    }
    final env = context.env;
    final isLight = env.brightness == Brightness.light;
    return RefreshIndicator(
      onRefresh: _load,
      child: NotificationListener<ScrollNotification>(
        onNotification: _onBodyScrollNotification,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final innerWidth = (constraints.maxWidth - horizontalPad * 2).clamp(
              320.0,
              double.infinity,
            );
            final useGrid = isTablet && innerWidth >= 896;
            final cardWidth = useGrid ? (innerWidth - 16) / 2 : innerWidth;
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                horizontalPad,
                8,
                horizontalPad,
                MediaQuery.paddingOf(context).bottom + 24,
              ),
              children: [
                if (showUploadCard)
                  _buildUploadQueueCard(
                    context,
                    localCount: localUploadCount,
                    serverCount: serverUploadCount,
                  ),
                for (final task in filteredImports)
                  MobileMediaImportTaskRow(
                    task: task,
                    onRetry:
                        () => ref
                            .read(mediaImportQueueProvider.notifier)
                            .retry(task.id),
                    onCancel:
                        () => ref
                            .read(mediaImportQueueProvider.notifier)
                            .cancel(task.id),
                  ),
                if (filteredTasks.isNotEmpty && isTablet)
                  // 对齐原型 tablet.css:221-240：平板使用 2 列独立圆角玻璃卡，不再合箱发丝线。
                  Wrap(
                    spacing: 16,
                    runSpacing: 12,
                    children: [
                      for (final task in filteredTasks)
                        SizedBox(
                          width: cardWidth,
                          child: Container(
                            decoration: BoxDecoration(
                              color:
                                  LowPerfScope.isSolidSurface(context) ||
                                          isLight
                                      ? env.surfaceGlass
                                      : env.surfaceTint,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: env.line09),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: MobileTaskRow(
                              task: task,
                              // 外层 Container 已承担卡片底色、圆角与描边；传入 grouped: true
                              // 避免 MobileTaskRow 再套一层内框与底边距造成双层套娃。
                              grouped: true,
                              showBottomDivider: false,
                              onRetry: () => unawaited(_retryTask(task.id)),
                              onCancel:
                                  task.canCancel
                                      ? () => unawaited(_cancelTask(task.id))
                                      : null,
                              onDismiss:
                                  (task.isCompleted ||
                                          task.isCancelled ||
                                          task.isFailed)
                                      ? () => setState(
                                        () => _dismissedTaskIds.add(task.id),
                                      )
                                      : null,
                            ),
                          ),
                        ),
                    ],
                  )
                else if (filteredTasks.isNotEmpty)
                  Container(
                    decoration: BoxDecoration(
                      color:
                          LowPerfScope.isSolidSurface(context) || isLight
                              ? env.surfaceGlass
                              : env.surfaceTint,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: env.line09),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < filteredTasks.length; i++)
                          MobileTaskRow(
                            task: filteredTasks[i],
                            grouped: true,
                            showBottomDivider: i + 1 < filteredTasks.length,
                            onRetry:
                                () =>
                                    unawaited(_retryTask(filteredTasks[i].id)),
                            onCancel:
                                filteredTasks[i].canCancel
                                    ? () => unawaited(
                                      _cancelTask(filteredTasks[i].id),
                                    )
                                    : null,
                            onDismiss:
                                (filteredTasks[i].isCompleted ||
                                        filteredTasks[i].isCancelled ||
                                        filteredTasks[i].isFailed)
                                    ? () => setState(
                                      () => _dismissedTaskIds.add(
                                        filteredTasks[i].id,
                                      ),
                                    )
                                    : null,
                          ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildUploadQueueCard(
    BuildContext context, {
    required int localCount,
    required int serverCount,
  }) {
    final l10n = AppLocalizations.of(context);
    return MobilePressable(
      semanticLabel: l10n.filesUploadQueue,
      onTap: () => context.go('/files?section=uploadQueue'),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.env.accentInk.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.env.line13),
        ),
        child: Row(
          children: [
            OmniIcon(
              icon: OmniIcons.upload,
              color: context.env.accentInk,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.filesUploadQueue,
                    style: TextStyle(
                      color: context.env.ink,
                      fontSize: AppTypography.bodyMedium,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '${l10n.filesUploadOriginLocal}: $localCount · '
                    '${l10n.filesUploadOriginServer}: $serverCount',
                    style: TextStyle(
                      color: context.env.inkMuted,
                      fontSize: AppTypography.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
            OmniIcon(
              icon: OmniIcons.chevron,
              size: 16,
              color: context.env.inkMuted,
            ),
          ],
        ),
      ),
    );
  }
}
