import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/env_empty_state.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/files/application/file_browser_controller.dart';
import 'package:omninest/features/files/application/media_import_queue_controller.dart';
import 'package:omninest/features/tasks/application/task_controller.dart';
import 'package:omninest/features/tasks/domain/task_record.dart';

part 'tasks_page_rows.dart';

class MobileTasksPage extends ConsumerStatefulWidget {
  const MobileTasksPage({super.key});

  @override
  ConsumerState<MobileTasksPage> createState() => _MobileTasksPageState();
}

class _MobileTasksPageState extends ConsumerState<MobileTasksPage> {
  final _scrollController = ScrollController();
  bool _loading = true;
  Object? _loadError;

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
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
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
        body: SafeArea(
          bottom: false,
          child: MobileConstrainedContent(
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
    return Column(
      children: [
        if (_loadError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: MaterialBanner(
              content: Text(
                describeUserFacingError(
                  _loadError!,
                  l10n: AppLocalizations.of(context),
                ).message,
              ),
              actions: [
                TextButton(
                  onPressed: () => unawaited(_load()),
                  child: Text(AppLocalizations.of(context).coreRetry),
                ),
              ],
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView.builder(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
              itemCount: imports.length + tasks.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  final l10n = AppLocalizations.of(context);
                  return MobilePressable(
                    semanticLabel:
                        AppLocalizations.of(context).filesUploadQueue,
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
                                  AppLocalizations.of(context).filesUploadQueue,
                                  style: TextStyle(
                                    color: context.env.ink,
                                    fontSize: AppTypography.bodyMedium,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '${l10n.filesUploadOriginLocal}: '
                                  '${files?.inlineUploadTasks.length ?? 0} · '
                                  '${l10n.filesUploadOriginServer}: '
                                  '${files?.uploadQueue.length ?? 0}',
                                  style: TextStyle(
                                    color: context.env.inkMuted,
                                    fontSize: AppTypography.bodySmall,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: context.env.inkMuted,
                          ),
                        ],
                      ),
                    ),
                  );
                }
                final adjustedIndex = index - 1;
                if (adjustedIndex < imports.length) {
                  final task = imports[adjustedIndex];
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
                final task = tasks[adjustedIndex - imports.length];
                return MobileTaskRow(
                  task: task,
                  onRetry: () => unawaited(_retryTask(task.id)),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
