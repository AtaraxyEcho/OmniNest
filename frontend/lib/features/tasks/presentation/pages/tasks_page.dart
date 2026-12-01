import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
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
  final _scrollController = ScrollController();
  bool _loading = true;
  Object? _loadError;
  _TaskFilter _filter = _TaskFilter.all;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_load());
      }
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.hasClients &&
        _scrollController.position.extentAfter < 240) {
      unawaited(_loadMore());
    }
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
    try {
      await ref.read(taskListProvider.notifier).retry(id);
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
      _TaskFilter.active => task.isRunning || task.isPending,
      _TaskFilter.failed => task.isFailed,
      _TaskFilter.completed => task.isCompleted,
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

    return MobilePageSurface(
      backdropOpacity: 0.92,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: MobileConstrainedContent(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MobileModuleHeader(
                title: l10n.desktopBackgroundTasks,
                subtitle: l10n.desktopTasksSummary(active, failed),
                backTooltip:
                    MaterialLocalizations.of(context).backButtonTooltip,
                onBack: () => Navigator.of(context).maybePop(),
                actions: [
                  MobileGlassIconButton(
                    tooltip: l10n.videoRefreshTooltip,
                    icon: Icons.refresh_rounded,
                    onPressed: () {
                      if (!_loading) {
                        unawaited(_load());
                      }
                    },
                  ),
                ],
              ),
              Expanded(
                child: _buildBody(
                  context: context,
                  tasks: tasks,
                  imports: imports,
                  files: files,
                  isEmpty: isEmpty,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterBar(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final items = <(_TaskFilter, String)>[
      (_TaskFilter.all, l10n.videoRedesignFilterAll),
      (_TaskFilter.active, l10n.desktopTaskStatusRunning),
      (_TaskFilter.failed, l10n.desktopTaskStatusFailed),
      (_TaskFilter.completed, l10n.desktopTaskStatusCompleted),
    ];
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 2, 20, 8),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final (filter, label) = items[index];
          final selected = _filter == filter;
          return Semantics(
            button: true,
            selected: selected,
            label: label,
            child: InkWell(
              onTap: () => setState(() => _filter = filter),
              borderRadius: BorderRadius.circular(999),
              child: AnimatedContainer(
                duration: MotionToken.reduced(context, MotionToken.fast),
                curve: MotionToken.curve,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color:
                      selected
                          ? env.accentInk.withValues(alpha: 0.14)
                          : env.surfaceTint,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color:
                        selected
                            ? env.accentInk.withValues(alpha: 0.42)
                            : env.line09,
                  ),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    color: selected ? env.accentInk : env.inkMuted,
                    fontSize: AppTypography.labelMedium,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ),
          );
        },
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
    final filteredImports = imports.where(_matchesImport).toList();
    final filteredTasks = tasks.where(_matchesTask).toList();
    final showUploadCard =
        showUploadQueue &&
        (_filter == _TaskFilter.all || _filter == _TaskFilter.active);
    final totalCount =
        filteredImports.length +
        filteredTasks.length +
        (showUploadCard ? 1 : 0);

    return Column(
      children: [
        _buildFilterBar(context),
        if (_loadError != null) _buildErrorBanner(context, _loadError!),
        Expanded(
          child:
              totalCount == 0
                  ? EnvEmptyState(
                    icon: OmniIcons.check,
                    title: AppLocalizations.of(context).desktopNothingRunning,
                  )
                  : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView.builder(
                      controller: _scrollController,
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        20,
                        8,
                        20,
                        MediaQuery.paddingOf(context).bottom + 24,
                      ),
                      itemCount: totalCount,
                      itemBuilder: (context, index) {
                        if (showUploadCard && index == 0) {
                          return _buildUploadQueueCard(
                            context,
                            localCount: localUploadCount,
                            serverCount: serverUploadCount,
                          );
                        }
                        final adjustedIndex =
                            showUploadCard ? index - 1 : index;
                        if (adjustedIndex < filteredImports.length) {
                          final task = filteredImports[adjustedIndex];
                          return MobileMediaImportTaskRow(
                            task: task,
                            onRetry:
                                () => ref
                                    .read(mediaImportQueueProvider.notifier)
                                    .retry(task.id),
                            onCancel:
                                () => ref
                                    .read(mediaImportQueueProvider.notifier)
                                    .cancel(task.id),
                          );
                        }
                        final task =
                            filteredTasks[adjustedIndex -
                                filteredImports.length];
                        return MobileTaskRow(
                          task: task,
                          onRetry: () => unawaited(_retryTask(task.id)),
                          onCancel:
                              task.canCancel
                                  ? () => unawaited(_cancelTask(task.id))
                                  : null,
                        );
                      },
                    ),
                  ),
        ),
      ],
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
            Icon(
              Icons.upload_file_outlined,
              color: context.env.accentInk,
              size: 22,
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
            Icon(Icons.chevron_right_rounded, color: context.env.inkMuted),
          ],
        ),
      ),
    );
  }
}
