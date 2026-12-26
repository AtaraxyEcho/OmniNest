import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/severity_colors.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/utils/file_size_formatter.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/mobile_segment_pager.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_sliding_segment_row.dart';
import 'package:omninest/core/widgets/mobile_state_view.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/features/admin/application/admin_console_controller.dart';
import 'package:omninest/features/admin/application/admin_operations_controller.dart';
import 'package:omninest/features/admin/domain/admin_console_summary.dart';
import 'package:omninest/features/admin/domain/admin_operations.dart';

enum _AdminLiteTab { overview, tasks, security, config }

/// 移动端轻量管理台（对齐原型 AdminLite：概览 / 任务 / 安全 / 配置）。
///
/// 仅开放高频安全运维动作（存储重算、任务重试/取消、会话吊销、布尔配置开关）；
/// 复杂表单与危险批量操作保留在桌面端完整管理台。
class AdminMobileLitePage extends ConsumerStatefulWidget {
  const AdminMobileLitePage({super.key});

  @override
  ConsumerState<AdminMobileLitePage> createState() =>
      _AdminMobileLitePageState();
}

class _AdminMobileLitePageState extends ConsumerState<AdminMobileLitePage> {
  _AdminLiteTab _tab = _AdminLiteTab.overview;
  _AdminTaskFilter _taskFilter = _AdminTaskFilter.all;
  bool _recalculating = false;

  void _openFailedTasks() {
    setState(() {
      _taskFilter = _AdminTaskFilter.failed;
      _tab = _AdminLiteTab.tasks;
    });
  }

  void _refreshActive() {
    OmniHaptic.tap();
    switch (_tab) {
      case _AdminLiteTab.overview:
        ref.invalidate(adminConsoleControllerProvider);
        ref.invalidate(adminAnalyticsProvider(14));
      case _AdminLiteTab.tasks:
        ref.invalidate(adminTasksProvider);
      case _AdminLiteTab.security:
        ref.invalidate(adminSessionsProvider);
        ref.invalidate(adminLoginAuditProvider);
      case _AdminLiteTab.config:
        ref.invalidate(adminConfigsProvider);
    }
  }

  Future<void> _recalculateStorage() async {
    if (_recalculating) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _recalculating = true);
    try {
      await ref.read(adminOperationsActionsProvider).recalculateStorage();
      if (!mounted) return;
      OmniHaptic.success();
      ref.invalidate(adminConsoleControllerProvider);
      showOmniFeedback(
        context,
        l10n.adminRecalculateStorageTitle,
        severity: OmniFeedbackSeverity.success,
      );
    } on Object catch (error) {
      if (!mounted) return;
      OmniHaptic.warn();
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.adminRecalculateStorageTitle, error),
        severity: OmniFeedbackSeverity.error,
      );
    } finally {
      if (mounted) {
        setState(() => _recalculating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final viewport = MediaQuery.sizeOf(context);
    final isTablet = viewport.shortestSide >= 700;
    final tabletHeaderPad =
        isTablet
            ? ((viewport.width - 1120.0) / 2.0 + 20.0).clamp(20.0, 400.0)
            : null;
    return MobilePageSurface(
      backdropOpacity: 0.92,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: MobileOverlayScaffold(
          title: l10n.desktopNavAdmin,
          subtitle: l10n.profileRoleAdmin,
          headerHorizontalPadding: tabletHeaderPad,
          onBack: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              context.go('/portal');
            }
          },
          scrollResetKey: _tab,
          actions: [
            MobileGlassIconButton(
              tooltip: l10n.videoRefreshTooltip,
              icon: Icons.refresh_rounded,
              onPressed: _refreshActive,
            ),
          ],
          bodyBuilder:
              (context, topInset) => Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: isTablet ? 1120 : 650),
                  child: NestedScrollView(
                    headerSliverBuilder:
                        (context, _) => [
                          SliverToBoxAdapter(child: SizedBox(height: topInset)),
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                              child: Align(
                                alignment:
                                    isTablet
                                        ? Alignment.centerLeft
                                        : Alignment.center,
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth: isTablet ? 520 : double.infinity,
                                  ),
                                  child: _AdminNeutralSeg<_AdminLiteTab>(
                                    values: _AdminLiteTab.values,
                                    selected: _tab,
                                    labelBuilder:
                                        (tab) => switch (tab) {
                                          _AdminLiteTab.overview =>
                                            l10n.filesInspectorTabOverview,
                                          _AdminLiteTab.tasks =>
                                            l10n.adminModuleTask,
                                          _AdminLiteTab.security =>
                                            l10n.profileGroupSecurity,
                                          _AdminLiteTab.config =>
                                            l10n.adminConfigCenter,
                                        },
                                    onSelected: (next) {
                                      OmniHaptic.tap();
                                      setState(() => _tab = next);
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (_tab != _AdminLiteTab.tasks)
                            SliverToBoxAdapter(
                              child: _AdminFailedTasksBanner(
                                onOpenFailedTasks: _openFailedTasks,
                              ),
                            ),
                        ],
                    body: MobileSegmentPager<_AdminLiteTab>(
                      sections: _AdminLiteTab.values,
                      current: _tab,
                      onChanged: (next) => setState(() => _tab = next),
                      pageBuilder:
                          (context, tab) => switch (tab) {
                            _AdminLiteTab.overview => _AdminLiteOverviewTab(
                              recalculating: _recalculating,
                              onRecalculate: _recalculateStorage,
                              onOpenFailedTasks: _openFailedTasks,
                            ),
                            _AdminLiteTab.tasks => _AdminLiteTasksTab(
                              filter: _taskFilter,
                              onFilterChanged:
                                  (next) => setState(() => _taskFilter = next),
                            ),
                            _AdminLiteTab.security =>
                              const _AdminLiteSecurityTab(),
                            _AdminLiteTab.config => const _AdminLiteConfigTab(),
                          },
                    ),
                  ),
                ),
              ),
        ),
      ),
    );
  }
}

class _AdminFailedTasksBanner extends ConsumerWidget {
  const _AdminFailedTasksBanner({required this.onOpenFailedTasks});

  final VoidCallback onOpenFailedTasks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final failedCount =
        ref.watch(adminConsoleControllerProvider).asData?.value.tasks.failed ??
        0;
    if (failedCount <= 0) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: MobilePressable(
        onTap: onOpenFailedTasks,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: env.statusWarning.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: env.statusWarning.withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                size: 18,
                color: env.statusWarning,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.adminFailedTasksBanner(failedCount),
                  style: TextStyle(
                    color: env.ink,
                    fontSize: AppTypography.labelSmall,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              OmniIcon(icon: OmniIcons.chevron, size: 14, color: env.inkMuted),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminLiteOverviewTab extends ConsumerWidget {
  const _AdminLiteOverviewTab({
    required this.recalculating,
    required this.onRecalculate,
    required this.onOpenFailedTasks,
  });

  final bool recalculating;
  final Future<void> Function() onRecalculate;
  final VoidCallback onOpenFailedTasks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final summaryAsync = ref.watch(adminConsoleControllerProvider);
    return summaryAsync.when(
      loading:
          () => ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: const [
              MobileSkeletonBlock(height: 92),
              SizedBox(height: 12),
              MobileSkeletonBlock(height: 120),
            ],
          ),
      error:
          (error, _) => MobileErrorState(
            title: l10n.errorOperationFailed,
            body: describeUserFacingError(error, l10n: l10n).message,
            retryLabel: l10n.coreRetry,
            onRetry: () => ref.invalidate(adminConsoleControllerProvider),
          ),
      data: (summary) {
        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(adminConsoleControllerProvider);
            await ref.read(adminConsoleControllerProvider.future);
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              20,
              8,
              20,
              28 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              _AdminStatGrid(summary: summary),
              const SizedBox(height: 18),
              MobileSettingsGroupCard(
                title: l10n.adminHealthStatus,
                padding: const EdgeInsets.all(14),
                showDividers: false,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final item in summary.health)
                        _AdminHealthPill(item: item),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 18),
              _AdminActivityChartCard(summary: summary),
              const SizedBox(height: 18),
              // 平板端将底部主 CTA 限宽左对齐，手机端维持全宽（对齐原型 .m-btn.primary）。
              Align(
                alignment: Alignment.centerLeft,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth:
                        ResponsiveBreakpoints.isTabletViewport(
                              MediaQuery.sizeOf(context),
                            )
                            ? 300
                            : double.infinity,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton.icon(
                      onPressed:
                          recalculating
                              ? null
                              : () => unawaited(onRecalculate()),
                      style: FilledButton.styleFrom(
                        backgroundColor: context.env.accent,
                        foregroundColor: context.env.onAccent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      icon:
                          recalculating
                              ? SizedBox.square(
                                dimension: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: context.env.onAccent,
                                ),
                              )
                              : OmniIcon(
                                icon: OmniIcons.refresh,
                                size: 18,
                                color: context.env.onAccent,
                              ),
                      label: Text(
                        l10n.adminRecalculateStorageTitle,
                        style: const TextStyle(
                          fontSize: AppTypography.bodyMedium,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AdminStatGrid extends StatelessWidget {
  const _AdminStatGrid({required this.summary});

  final AdminConsoleSummary summary;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final cards = <(String, String, String)>[
      (
        l10n.adminUserColumn,
        '${summary.users.total}',
        '${summary.users.active} ${l10n.adminUserStatusActive}',
      ),
      (
        l10n.desktopStorage,
        formatFileSize(summary.storage.usedBytes),
        '${summary.storage.fileCount} ${l10n.desktopNavFiles}',
      ),
      (
        l10n.adminTaskList,
        '${summary.tasks.running + summary.tasks.queued}',
        '${summary.tasks.failed} ${l10n.desktopTaskStatusFailed}',
      ),
      (
        l10n.adminConfigCenter,
        '${summary.configs.total}',
        '${summary.configs.hot} ${l10n.adminHotConfig}',
      ),
    ];
    final viewportSize = MediaQuery.sizeOf(context);
    // 4 项 KPI 仅在 >820dp 排 4 列，其余一律 2×2，避免 700–820dp 出现 3+1 孤儿卡片。
    final statColumns = viewportSize.width > 820 ? 4 : 2;
    final textScale = MediaQuery.textScalerOf(
      context,
    ).scale(1.0).clamp(1.0, 1.6);
    final statExtent = (108.0 * textScale).ceilToDouble();
    return GridView.builder(
      padding: EdgeInsets.zero,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: cards.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: statColumns,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        mainAxisExtent: statExtent,
      ),
      itemBuilder: (context, index) {
        final (title, value, sub) = cards[index];
        final solidSurface = LowPerfScope.isSolidSurface(context);
        return DecoratedBox(
          decoration: BoxDecoration(
            color:
                solidSurface
                    ? env.surfaceGlass
                    : (env.brightness == Brightness.light
                        ? env.surfaceGlass
                        : env.surfaceTint),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: env.line09),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: env.inkMuted,
                    fontSize: AppTypography.labelFloor,
                    letterSpacing: 0.8,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTypography.serifFamily,
                    color: env.ink,
                    // ignore: font_size_whitelist
                    fontSize: 28,
                    fontWeight: FontWeight.w400,
                    height: 1.05,
                  ),
                ),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: env.inkMuted,
                    fontSize: AppTypography.labelSmall,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 原型 `.m-seg` 中性分段条（无亮酸绿高亮，选中项为柔和玻璃滑块）。
class _AdminNeutralSeg<T> extends StatelessWidget {
  const _AdminNeutralSeg({
    required this.values,
    required this.selected,
    required this.labelBuilder,
    required this.onSelected,
  });

  final List<T> values;
  final T selected;
  final String Function(T value) labelBuilder;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final isLight = env.brightness == Brightness.light;
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: isTablet ? 480 : double.infinity),
        child: Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color:
                solidSurface
                    ? env.segmentBg
                    : (isLight
                        ? env.ink.withValues(alpha: 0.06)
                        : env.surfaceTint),
            borderRadius: BorderRadius.circular(13),
            border: solidSurface ? Border.all(color: env.line12) : null,
          ),
          child: Row(
            children: [
              for (var i = 0; i < values.length; i++) ...[
                if (i > 0) const SizedBox(width: 2),
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final value = values[i];
                      final on = value == selected;
                      return MobilePressable(
                        onTap: () => onSelected(value),
                        child: AnimatedContainer(
                          duration: MotionToken.reduced(
                            context,
                            MobileLayoutTokens.stateDuration,
                          ),
                          curve: MobileLayoutTokens.motionCurve,
                          constraints: const BoxConstraints(minHeight: 38),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color:
                                on
                                    ? (solidSurface
                                        ? (isLight
                                            ? MobileSurfaceTokens
                                                .segSelectedLightSolid
                                            : MobileSurfaceTokens
                                                .segSelectedDarkSolid)
                                        : (isLight
                                            ? MobileSurfaceTokens
                                                .segSelectedLightGlass
                                            : env.line15))
                                    : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            border:
                                on && !solidSurface
                                    ? Border.all(color: env.line10)
                                    : null,
                            boxShadow:
                                on && solidSurface
                                    ? [
                                      BoxShadow(
                                        color: env.elevShadow,
                                        offset: const Offset(0, 1),
                                        blurRadius: 3,
                                      ),
                                    ]
                                    : null,
                          ),
                          child: Text(
                            labelBuilder(value),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: on ? env.ink : env.inkMuted,
                              fontSize: AppTypography.labelSmall,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 原型 `.ma-pills` 健康状态胶囊（`.mt-tag`）。
class _AdminHealthPill extends StatelessWidget {
  const _AdminHealthPill({required this.item});

  final AdminHealthItem item;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final upper = item.status.toUpperCase();
    final ok = upper == 'UP' || upper == 'OK' || upper == 'HEALTHY';
    final warn = upper == 'WARN' || upper == 'WARNING' || upper == 'DEGRADED';
    final dotColor =
        ok
            ? SeverityColors.good
            : (warn ? env.statusWarning : env.statusDanger);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: env.surfaceTint,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: env.line09),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(shape: BoxShape.circle, color: dotColor),
          ),
          const SizedBox(width: 6),
          Text(
            '${item.name} · ${item.status}',
            style: TextStyle(
              color: env.ink,
              fontSize: AppTypography.labelFloor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// 原型 `.ma-bars` 近 14 天真实活动柱状图卡（直接消费 `adminAnalyticsProvider(14)`）。
class _AdminActivityChartCard extends ConsumerWidget {
  const _AdminActivityChartCard({required this.summary});

  final AdminConsoleSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final analytics = ref.watch(adminAnalyticsProvider(14)).asData?.value;
    final rawCounts = <int>[];
    if (analytics != null && analytics.taskThroughput.isNotEmpty) {
      for (final m in analytics.taskThroughput.take(14)) {
        rawCounts.add(m.completed + m.failed + m.running);
      }
    } else if (analytics != null && analytics.dailyUploads.isNotEmpty) {
      for (final m in analytics.dailyUploads.take(14)) {
        rawCounts.add(m.value);
      }
    }
    while (rawCounts.length < 14) {
      rawCounts.insert(0, 0);
    }
    final maxVal = rawCounts.fold<int>(0, (a, b) => a > b ? a : b);
    final bars = <double>[
      for (final count in rawCounts)
        maxVal > 0 ? (count / maxVal).clamp(0.08, 1.0) : 0.08,
    ];
    return MobileSettingsGroupCard(
      title: '${l10n.adminModuleActivity} · ${l10n.readerStatsLast14}',
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      showDividers: false,
      children: [
        SizedBox(
          height: 110,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < bars.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: FractionallySizedBox(
                    heightFactor: bars[i],
                    alignment: Alignment.bottomCenter,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: rawCounts[i] > 0 ? null : env.line12,
                        gradient:
                            rawCounts[i] > 0
                                ? LinearGradient(
                                  begin: Alignment.bottomCenter,
                                  end: Alignment.topCenter,
                                  colors: [
                                    env.accent.withValues(alpha: 0.36),
                                    env.accent,
                                  ],
                                )
                                : null,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

enum _AdminTaskFilter { all, active, failed, history }

class _AdminLiteTasksTab extends ConsumerWidget {
  const _AdminLiteTasksTab({
    required this.filter,
    required this.onFilterChanged,
  });

  final _AdminTaskFilter filter;
  final ValueChanged<_AdminTaskFilter> onFilterChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final tasksAsync = ref.watch(adminTasksProvider);
    return tasksAsync.when(
      loading:
          () => ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: const [
              MobileSkeletonBlock(height: 64),
              SizedBox(height: 10),
              MobileSkeletonBlock(height: 64),
            ],
          ),
      error:
          (error, _) => MobileErrorState(
            title: l10n.errorOperationFailed,
            body: describeUserFacingError(error, l10n: l10n).message,
            retryLabel: l10n.coreRetry,
            onRetry: () => ref.invalidate(adminTasksProvider),
          ),
      data: (view) {
        final filtered = view.items
            .where((task) {
              final status = task.status.toUpperCase();
              return switch (filter) {
                _AdminTaskFilter.all => true,
                _AdminTaskFilter.active =>
                  status == 'RUNNING' ||
                      status == 'QUEUED' ||
                      status == 'PENDING',
                _AdminTaskFilter.failed =>
                  status == 'FAILED' ||
                      status == 'DEAD_LETTER' ||
                      status == 'RETRY_WAIT',
                _AdminTaskFilter.history =>
                  status == 'COMPLETED' ||
                      status == 'SUCCEEDED' ||
                      status == 'CANCELLED' ||
                      status == 'DISCARDED',
              };
            })
            .toList(growable: false);
        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(adminTasksProvider);
            await ref.read(adminTasksProvider.future);
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              20,
              8,
              20,
              28 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              _AdminNeutralSeg<_AdminTaskFilter>(
                values: _AdminTaskFilter.values,
                selected: filter,
                labelBuilder:
                    (item) => switch (item) {
                      _AdminTaskFilter.all => l10n.desktopFilterAll,
                      _AdminTaskFilter.active => l10n.adminTasksActive,
                      _AdminTaskFilter.failed => l10n.adminTasksFailed,
                      _AdminTaskFilter.history => l10n.adminTasksHistory,
                    },
                onSelected: (next) {
                  OmniHaptic.tap();
                  onFilterChanged(next);
                },
              ),
              const SizedBox(height: 12),
              if (filtered.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 32),
                  child: MobileStateView(
                    icon: OmniIcons.check,
                    title: l10n.desktopNothingRunning,
                  ),
                )
              else
                MobileSettingsGroupCard(
                  children: [
                    for (final task in filtered)
                      Builder(
                        builder: (context) {
                          final status = task.status.toUpperCase();
                          final failed =
                              status == 'FAILED' ||
                              status == 'DEAD_LETTER' ||
                              status == 'RETRY_WAIT';
                          final active =
                              status == 'RUNNING' ||
                              status == 'QUEUED' ||
                              status == 'PENDING';
                          final done =
                              status == 'COMPLETED' || status == 'SUCCEEDED';
                          final isZh =
                              Localizations.localeOf(context).languageCode ==
                              'zh';
                          final statusLabel = switch (status) {
                            'RUNNING' => l10n.desktopTaskStatusRunning,
                            'QUEUED' => l10n.desktopTaskStatusQueued,
                            'PENDING' => l10n.desktopTaskStatusPending,
                            'RETRY_WAIT' => l10n.adminTaskStatusRetryWait,
                            'FAILED' ||
                            'DEAD_LETTER' => l10n.desktopTaskStatusFailed,
                            'COMPLETED' ||
                            'SUCCEEDED' => l10n.desktopTaskStatusCompleted,
                            'CANCELLED' ||
                            'DISCARDED' => l10n.desktopTaskStatusCancelled,
                            _ => l10n.desktopTaskStatusCancelled,
                          };
                          final taskTitle = _formatAdminTaskTitle(
                            task.taskType,
                            task.description,
                            isZh: isZh,
                          );
                          final tagColor =
                              failed
                                  ? env.statusDanger
                                  : done
                                  ? SeverityColors.good
                                  : active
                                  ? env.accentInk
                                  : env.inkMuted;
                          return Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        taskTitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: env.ink,
                                          fontSize: AppTypography.bodyMedium,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: tagColor.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: Text(
                                        statusLabel,
                                        style: TextStyle(
                                          color: tagColor,
                                          fontSize: AppTypography.labelFloor,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (active || task.progress > 0) ...[
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                          child: LinearProgressIndicator(
                                            value: (task.progress / 100).clamp(
                                              0.0,
                                              1.0,
                                            ),
                                            minHeight: 4,
                                            backgroundColor: env.line10,
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                                  failed
                                                      ? env.statusDanger
                                                      : env.accent,
                                                ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        '${task.progress}%',
                                        style: TextStyle(
                                          color: env.inkMuted,
                                          fontSize: AppTypography.labelFloor,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                                if (failed || active) ...[
                                  const SizedBox(height: 8),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      if (failed)
                                        MobilePressable(
                                          onTap: () async {
                                            try {
                                              await ref
                                                  .read(
                                                    adminOperationsActionsProvider,
                                                  )
                                                  .retryTask(task.id);
                                              if (!context.mounted) return;
                                              ref.invalidate(
                                                adminTasksProvider,
                                              );
                                              OmniHaptic.success();
                                              showOmniFeedback(
                                                context,
                                                l10n.coreRetry,
                                                severity:
                                                    OmniFeedbackSeverity
                                                        .success,
                                              );
                                            } on Object catch (error) {
                                              if (!context.mounted) return;
                                              showOmniFeedback(
                                                context,
                                                failureToast(
                                                  l10n,
                                                  l10n.coreRetry,
                                                  error,
                                                ),
                                                severity:
                                                    OmniFeedbackSeverity.error,
                                              );
                                            }
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: env.surfaceTint,
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              border: Border.all(
                                                color: env.line12,
                                              ),
                                            ),
                                            child: Text(
                                              l10n.coreRetry,
                                              style: TextStyle(
                                                color: env.ink,
                                                fontSize:
                                                    AppTypography.labelSmall,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        )
                                      else if (active)
                                        MobilePressable(
                                          onTap: () async {
                                            final confirmed =
                                                await showMobileConfirmSheet(
                                                  context,
                                                  title: l10n.adminTaskCancel,
                                                  message: taskTitle,
                                                  confirmLabel:
                                                      l10n.adminTaskCancel,
                                                  destructive: true,
                                                );
                                            if (!confirmed ||
                                                !context.mounted) {
                                              return;
                                            }
                                            try {
                                              await ref
                                                  .read(
                                                    adminOperationsActionsProvider,
                                                  )
                                                  .cancelTask(task.id);
                                              if (!context.mounted) return;
                                              ref.invalidate(
                                                adminTasksProvider,
                                              );
                                              OmniHaptic.success();
                                              showOmniFeedback(
                                                context,
                                                l10n.adminTaskCancel,
                                                severity:
                                                    OmniFeedbackSeverity
                                                        .success,
                                              );
                                            } on Object catch (error) {
                                              if (!context.mounted) return;
                                              showOmniFeedback(
                                                context,
                                                failureToast(
                                                  l10n,
                                                  l10n.adminTaskCancel,
                                                  error,
                                                ),
                                                severity:
                                                    OmniFeedbackSeverity.error,
                                              );
                                            }
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: env.statusDanger
                                                  .withValues(alpha: 0.12),
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              border: Border.all(
                                                color: env.statusDanger
                                                    .withValues(alpha: 0.3),
                                              ),
                                            ),
                                            child: Text(
                                              l10n.adminTaskCancel,
                                              style: TextStyle(
                                                color: env.statusDanger,
                                                fontSize:
                                                    AppTypography.labelSmall,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}

enum _AdminAuditFilter { all, failed }

class _AdminLiteSecurityTab extends ConsumerStatefulWidget {
  const _AdminLiteSecurityTab();

  @override
  ConsumerState<_AdminLiteSecurityTab> createState() =>
      _AdminLiteSecurityTabState();
}

class _AdminLiteSecurityTabState extends ConsumerState<_AdminLiteSecurityTab> {
  _AdminAuditFilter _auditFilter = _AdminAuditFilter.all;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final sessionsAsync = ref.watch(adminSessionsProvider);
    final auditAsync = ref.watch(adminLoginAuditProvider);
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(adminSessionsProvider);
        ref.invalidate(adminLoginAuditProvider);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          28 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          sessionsAsync.when(
            loading: () => const MobileSkeletonBlock(height: 64),
            error:
                (error, _) => MobileErrorState(
                  title: l10n.errorOperationFailed,
                  body: describeUserFacingError(error, l10n: l10n).message,
                  retryLabel: l10n.coreRetry,
                  onRetry: () => ref.invalidate(adminSessionsProvider),
                ),
            data: (view) {
              final activeSessions = view.items
                  .where((s) => s.revokedAt == null)
                  .toList(growable: false);
              if (view.items.isEmpty) {
                return MobileSettingsGroupCard(
                  title: l10n.profileRowSessions,
                  padding: const EdgeInsets.all(16),
                  showDividers: false,
                  children: [
                    Text(
                      l10n.profileSessionsEmpty,
                      style: TextStyle(
                        color: env.inkMuted,
                        fontSize: AppTypography.labelSmall,
                      ),
                    ),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MobileSettingsGroupCard(
                    title: l10n.profileRowSessions,
                    children: [
                      for (var i = 0; i < view.items.take(12).length; i++)
                        Builder(
                          builder: (context) {
                            final session = view.items[i];
                            final name =
                                session.username?.isNotEmpty == true
                                    ? session.username!
                                    : session.userId;
                            final initial =
                                name.trim().isNotEmpty
                                    ? name.trim()[0].toUpperCase()
                                    : '?';
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: env.line10,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Text(
                                      initial,
                                      style: TextStyle(
                                        color: env.ink,
                                        fontSize: AppTypography.bodySmall,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: env.ink,
                                                  fontSize:
                                                      AppTypography.bodyMedium,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                            if (session.current &&
                                                session.revokedAt == null) ...[
                                              const SizedBox(width: 8),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 7,
                                                      vertical: 2,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: env.accent,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        999,
                                                      ),
                                                ),
                                                child: Text(
                                                  l10n.profileSessionsCurrent,
                                                  style: TextStyle(
                                                    color: env.onAccent,
                                                    fontSize:
                                                        AppTypography.labelNano,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${session.deviceName ?? session.clientPlatform} · ${session.ipAddress}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: env.inkMuted,
                                            fontSize: AppTypography.labelSmall,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (session.revokedAt == null &&
                                      !session.current) ...[
                                    const SizedBox(width: 8),
                                    MobilePressable(
                                      onTap: () async {
                                        final confirmed =
                                            await showMobileConfirmSheet(
                                              context,
                                              title:
                                                  l10n.profileRevokeSessionConfirm,
                                              message:
                                                  l10n.profileRevokeSessionMessage,
                                              confirmLabel:
                                                  l10n.profileSessionsRevoke,
                                              destructive: true,
                                            );
                                        if (!confirmed || !context.mounted) {
                                          return;
                                        }
                                        try {
                                          await ref
                                              .read(
                                                adminOperationsActionsProvider,
                                              )
                                              .revokeSession(session.id);
                                          if (!context.mounted) return;
                                          ref.invalidate(adminSessionsProvider);
                                          OmniHaptic.success();
                                          showOmniFeedback(
                                            context,
                                            l10n.profileSessionsRevoke,
                                            severity:
                                                OmniFeedbackSeverity.success,
                                          );
                                        } on Object catch (error) {
                                          if (!context.mounted) return;
                                          OmniHaptic.warn();
                                          showOmniFeedback(
                                            context,
                                            failureToast(
                                              l10n,
                                              l10n.profileSessionsRevoke,
                                              error,
                                            ),
                                            severity:
                                                OmniFeedbackSeverity.error,
                                          );
                                        }
                                      },
                                      child: Container(
                                        constraints: const BoxConstraints(
                                          minHeight: 36,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: env.surfaceTint,
                                          borderRadius: BorderRadius.circular(
                                            11,
                                          ),
                                          border: Border.all(color: env.line09),
                                        ),
                                        child: Text(
                                          l10n.profileSessionsRevoke,
                                          style: TextStyle(
                                            color: env.ink,
                                            fontSize: AppTypography.labelSmall,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                  if (activeSessions.any((s) => !s.current) &&
                      activeSessions.any((s) => s.current)) ...[
                    const SizedBox(height: 12),
                    MobilePressable(
                      onTap: () async {
                        final others = activeSessions
                            .where((s) => !s.current)
                            .toList(growable: false);
                        final confirmed = await showMobileConfirmSheet(
                          context,
                          title: l10n.adminRevokeOtherSessions,
                          message: l10n.profileRevokeSessionMessage,
                          confirmLabel: l10n.profileSessionsRevoke,
                          destructive: true,
                        );
                        if (!confirmed || !context.mounted) return;
                        try {
                          final actions = ref.read(
                            adminOperationsActionsProvider,
                          );
                          await actions.batchRevokeSessions(
                            others.map((s) => s.id),
                          );
                          if (!context.mounted) return;
                          ref.invalidate(adminSessionsProvider);
                          OmniHaptic.success();
                          showOmniFeedback(
                            context,
                            l10n.adminRevokeOtherSessions,
                            severity: OmniFeedbackSeverity.success,
                          );
                        } on Object catch (error) {
                          if (!context.mounted) return;
                          OmniHaptic.warn();
                          showOmniFeedback(
                            context,
                            failureToast(
                              l10n,
                              l10n.adminRevokeOtherSessions,
                              error,
                            ),
                            severity: OmniFeedbackSeverity.error,
                          );
                        }
                      },
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 46),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: env.statusDanger.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: env.statusDanger.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          l10n.adminRevokeOtherSessions,
                          style: TextStyle(
                            color: env.statusDanger,
                            fontSize: AppTypography.bodySmall,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 22),
          _AdminNeutralSeg<_AdminAuditFilter>(
            values: _AdminAuditFilter.values,
            selected: _auditFilter,
            labelBuilder:
                (f) =>
                    f == _AdminAuditFilter.all
                        ? l10n.readerSegmentAll
                        : l10n.adminTasksFailed,
            onSelected: (next) {
              OmniHaptic.tap();
              setState(() => _auditFilter = next);
            },
          ),
          const SizedBox(height: 12),
          auditAsync.when(
            loading: () => const MobileSkeletonBlock(height: 64),
            error:
                (error, _) => MobileErrorState(
                  title: l10n.errorOperationFailed,
                  body: describeUserFacingError(error, l10n: l10n).message,
                  retryLabel: l10n.coreRetry,
                  onRetry: () => ref.invalidate(adminLoginAuditProvider),
                ),
            data: (view) {
              final items =
                  _auditFilter == _AdminAuditFilter.failed
                      ? view.items
                          .where(
                            (e) => e.loginResult.toUpperCase() != 'SUCCESS',
                          )
                          .take(15)
                          .toList(growable: false)
                      : view.items.take(15).toList(growable: false);
              if (items.isEmpty) {
                return MobileSettingsGroupCard(
                  title: l10n.adminLogCenter,
                  padding: const EdgeInsets.all(16),
                  showDividers: false,
                  children: [
                    Text(
                      l10n.adminNoLoginLogs,
                      style: TextStyle(
                        color: env.inkMuted,
                        fontSize: AppTypography.labelSmall,
                      ),
                    ),
                  ],
                );
              }
              return MobileSettingsGroupCard(
                title: l10n.adminLogCenter,
                children: [
                  for (final entry in items)
                    Builder(
                      builder: (context) {
                        final isZh =
                            Localizations.localeOf(context).languageCode ==
                            'zh';
                        final ok = entry.loginResult.toUpperCase() == 'SUCCESS';
                        final tone = ok ? env.accentInk : env.statusDanger;
                        final parsedTime = DateTime.tryParse(entry.createdAt);
                        final timeText =
                            parsedTime != null
                                ? '${parsedTime.toLocal().month.toString().padLeft(2, '0')}/${parsedTime.toLocal().day.toString().padLeft(2, '0')} '
                                    '${parsedTime.toLocal().hour.toString().padLeft(2, '0')}:${parsedTime.toLocal().minute.toString().padLeft(2, '0')}'
                                : entry.createdAt;
                        final metaParts = <String>[
                          if (entry.clientPlatform.trim().isNotEmpty)
                            entry.clientPlatform.trim(),
                          if (entry.ipAddress.trim().isNotEmpty)
                            entry.ipAddress.trim(),
                          if (timeText.isNotEmpty) timeText,
                        ];
                        final resultLabel = switch (entry.loginResult
                            .toUpperCase()) {
                          'SUCCESS' => isZh ? '成功' : 'Success',
                          'FAILED' || 'FAILURE' => isZh ? '失败' : 'Failed',
                          'LOCKED' => isZh ? '已锁定' : 'Locked',
                          'MFA_REQUIRED' => isZh ? '需二次验证' : '2FA Required',
                          _ => entry.loginResult,
                        };
                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: tone.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Icon(
                                  ok
                                      ? Icons.check_rounded
                                      : Icons.error_outline_rounded,
                                  size: 16,
                                  color: tone,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      entry.username,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: env.ink,
                                        fontSize: AppTypography.bodySmall,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      metaParts.join(' · '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: env.inkMuted,
                                        fontSize: AppTypography.labelNano,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                resultLabel,
                                style: TextStyle(
                                  color: tone,
                                  fontSize: AppTypography.labelNano,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _AdminLiteConfigTab extends ConsumerStatefulWidget {
  const _AdminLiteConfigTab();

  @override
  ConsumerState<_AdminLiteConfigTab> createState() =>
      _AdminLiteConfigTabState();
}

class _AdminLiteConfigTabState extends ConsumerState<_AdminLiteConfigTab> {
  String? _selectedGroup;
  bool _hideSensitive = true;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final configsAsync = ref.watch(adminConfigsProvider);
    return configsAsync.when(
      loading:
          () => ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: const [
              MobileSkeletonBlock(height: 56),
              SizedBox(height: 10),
              MobileSkeletonBlock(height: 56),
            ],
          ),
      error:
          (error, _) => MobileErrorState(
            title: l10n.errorOperationFailed,
            body: describeUserFacingError(error, l10n: l10n).message,
            retryLabel: l10n.coreRetry,
            onRetry: () => ref.invalidate(adminConfigsProvider),
          ),
      data: (view) {
        final groups =
            {
                for (final item in view.items)
                  if (item.category.trim().isNotEmpty) item.category.trim(),
              }.toList()
              ..sort();
        final filtered = view.items
            .where((item) {
              if (_hideSensitive && item.sensitive) return false;
              if (_selectedGroup != null &&
                  item.category.trim() != _selectedGroup) {
                return false;
              }
              return true;
            })
            .toList(growable: false);
        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(adminConfigsProvider);
            await ref.read(adminConfigsProvider.future);
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              20,
              8,
              20,
              28 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              _AdminConfigCategoryBar(
                categories: [
                  l10n.readerSegmentAll,
                  for (final group in groups)
                    _localizeConfigCategory(
                      group,
                      isZh:
                          Localizations.localeOf(context).languageCode == 'zh',
                    ),
                ],
                selectedIndex:
                    _selectedGroup == null
                        ? 0
                        : (groups.indexOf(_selectedGroup!) + 1),
                onSelected: (index) {
                  OmniHaptic.tap();
                  setState(
                    () =>
                        _selectedGroup = index == 0 ? null : groups[index - 1],
                  );
                },
              ),
              const SizedBox(height: 12),
              MobileSettingsGroupCard(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.adminHideSensitive,
                            style: TextStyle(
                              color: env.ink,
                              fontSize: AppTypography.bodyMedium,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        MobileEnvSwitch(
                          value: _hideSensitive,
                          onChanged:
                              (next) => setState(() => _hideSensitive = next),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (filtered.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: MobileStateView(
                    icon: OmniIcons.settings,
                    title: l10n.adminNoMatch,
                  ),
                )
              else
                MobileSettingsGroupCard(
                  children: [
                    for (final item in filtered)
                      Builder(
                        builder: (context) {
                          final isBool =
                              item.valueType.toUpperCase() == 'BOOLEAN' &&
                              item.editable &&
                              !item.sensitive;
                          final canEditText =
                              item.editable && !isBool && !item.sensitive;
                          final boolVal = item.value.toLowerCase() == 'true';
                          final rowContent = Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.key,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: env.ink,
                                          fontFamily: AppTypography.monoFamily,
                                          fontFamilyFallback:
                                              AppTypography.monoFamilyFallback,
                                          fontSize: AppTypography.bodySmall,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      if (item.description.isNotEmpty) ...[
                                        const SizedBox(height: 3),
                                        Text(
                                          item.description,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: env.inkMuted,
                                            fontSize: AppTypography.labelSmall,
                                            height: 1.4,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                if (isBool)
                                  MobileEnvSwitch(
                                    value: boolVal,
                                    onChanged: (next) async {
                                      try {
                                        await ref
                                            .read(
                                              adminOperationsActionsProvider,
                                            )
                                            .updateConfig(
                                              item.key,
                                              next.toString(),
                                            );
                                        if (!context.mounted) return;
                                        ref.invalidate(adminConfigsProvider);
                                        final isZh =
                                            Localizations.localeOf(
                                              context,
                                            ).languageCode ==
                                            'zh';
                                        showOmniFeedback(
                                          context,
                                          isZh
                                              ? '已更新 ${item.key}'
                                              : 'Updated ${item.key}',
                                          severity:
                                              OmniFeedbackSeverity.success,
                                        );
                                      } on Object catch (error) {
                                        if (!context.mounted) return;
                                        showOmniFeedback(
                                          context,
                                          failureToast(l10n, item.key, error),
                                          severity: OmniFeedbackSeverity.error,
                                        );
                                      }
                                    },
                                  )
                                else
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      ConstrainedBox(
                                        constraints: BoxConstraints(
                                          maxWidth:
                                              ResponsiveBreakpoints.isTabletViewport(
                                                    MediaQuery.sizeOf(context),
                                                  )
                                                  ? 280
                                                  : 128,
                                        ),
                                        child: Text(
                                          item.sensitive
                                              ? '••••••'
                                              : item.value,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.end,
                                          style: TextStyle(
                                            color:
                                                canEditText
                                                    ? env.ink
                                                    : env.inkMuted,
                                            fontSize: AppTypography.labelSmall,
                                          ),
                                        ),
                                      ),
                                      if (canEditText) ...[
                                        const SizedBox(width: 6),
                                        OmniIcon(
                                          icon: OmniIcons.chevron,
                                          size: 13,
                                          color: env.inkMuted,
                                        ),
                                      ],
                                    ],
                                  ),
                              ],
                            ),
                          );
                          if (!canEditText) {
                            return rowContent;
                          }
                          return MobilePressable(
                            semanticLabel: item.key,
                            onTap:
                                () => _openAdminConfigEditor(
                                  context,
                                  ref,
                                  item: item,
                                ),
                            child: rowContent,
                          );
                        },
                      ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}

/// 配置中心分类栏（对齐原型 `.mf-segs`）：点击任意分类自动平滑向左/右居中滚动。
class _AdminConfigCategoryBar extends StatefulWidget {
  const _AdminConfigCategoryBar({
    required this.categories,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<String> categories;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  State<_AdminConfigCategoryBar> createState() =>
      _AdminConfigCategoryBarState();
}

class _AdminConfigCategoryBarState extends State<_AdminConfigCategoryBar> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollActiveIntoCenter(animate: false);
    });
  }

  @override
  void didUpdateWidget(covariant _AdminConfigCategoryBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex ||
        oldWidget.categories.length != widget.categories.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollActiveIntoCenter(animate: true);
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollActiveIntoCenter({required bool animate}) {
    if (!mounted || !_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.maxScrollExtent <= 1.0) return;
    final index = widget.selectedIndex.clamp(0, widget.categories.length - 1);
    final centerX = MobileSlidingSegmentRow.segmentCenterOffset(
      context: context,
      labels: widget.categories,
      selectedIndex: index,
      gap: 6,
      containerPadding: 0,
      minimumSegmentWidth: 0,
      labelPadding: 14,
      labelSize: AppTypography.labelSmall,
    );
    final target = (centerX - position.viewportDimension / 2).clamp(
      0.0,
      position.maxScrollExtent,
    );
    if ((target - position.pixels).abs() < 1.0) return;
    final duration = MotionToken.reduced(context, MotionToken.pageSwitch);
    if (!animate || duration == Duration.zero) {
      _scrollController.jumpTo(target);
    } else {
      _scrollController.animateTo(
        target,
        duration: duration,
        curve: MobileLayoutTokens.motionCurve,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final isLight = env.brightness == Brightness.light;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final idleDecoration = BoxDecoration(
      color:
          solidSurface
              ? env.sheetSolid
              : (isLight
                  ? env.sheetSolid.withValues(alpha: 0.86)
                  : env.surfaceTint),
      borderRadius: BorderRadius.circular(999),
      border:
          (isLight || solidSurface)
              ? Border.all(color: solidSurface ? env.line12 : env.line09)
              : null,
    );
    return SizedBox(
      height: 36,
      child: SingleChildScrollView(
        controller: _scrollController,
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: MobileSlidingSegmentRow(
          labels: widget.categories,
          selectedIndex: widget.selectedIndex.clamp(
            0,
            widget.categories.length - 1,
          ),
          onTap: widget.onSelected,
          activeInk: env.stageSolid,
          idleInk: env.inkMuted,
          gap: 6,
          containerPadding: 0,
          segmentHeight: 36,
          minimumSegmentWidth: 0,
          labelPadding: 14,
          labelSize: AppTypography.labelSmall,
          pill: BoxDecoration(
            color: env.ink,
            borderRadius: BorderRadius.circular(999),
          ),
          idleItemDecoration: idleDecoration,
        ),
      ),
    );
  }
}

/// 将后台任务类型与原始队列消息（如 `处理消息任务 photo.ai`）转换为可读标题。
String _formatAdminTaskTitle(
  String taskType,
  String description, {
  required bool isZh,
}) {
  final normalizedType = taskType.trim().toUpperCase();
  final trimmedDesc = description.trim();
  final isRawQueueDesc =
      trimmedDesc.isEmpty ||
      trimmedDesc.startsWith('处理消息任务 ') ||
      trimmedDesc.startsWith('{') ||
      trimmedDesc.startsWith('[');
  if (!isRawQueueDesc) {
    return trimmedDesc;
  }
  return switch (normalizedType) {
    'PHOTO_AI_ANALYSIS' => isZh ? '照片 AI 分析' : 'Photo AI Analysis',
    'THUMBNAIL' => isZh ? '缩略图生成' : 'Thumbnail Generation',
    'MEDIA_AUTO_IMPORT' => isZh ? '媒体自动导入' : 'Media Auto Import',
    'FILE_SECURITY_SCAN' => isZh ? '文件安全扫描' : 'File Security Scan',
    'COMIC_PARSE' => isZh ? '漫画解析' : 'Comic Parse',
    'MUSIC_SCAN' => isZh ? '音乐库扫描' : 'Music Library Scan',
    'VIDEO_SCAN' => isZh ? '影视库扫描' : 'Video Library Scan',
    'VIDEO_TRANSCODE' => isZh ? '视频转码' : 'Video Transcode',
    'BOOK_PARSE' => isZh ? '电子书解析' : 'Book Parse',
    'STORAGE_RECALCULATE' => isZh ? '存储用量重算' : 'Storage Recalculation',
    _ when trimmedDesc.isNotEmpty => trimmedDesc,
    _ => isZh ? '后台任务' : 'Background Task',
  };
}

/// 将配置中心英文分组键本地化为移动端胶囊展示名称。
String _localizeConfigCategory(String raw, {required bool isZh}) {
  final key = raw.trim().toLowerCase();
  if (isZh) {
    return switch (key) {
      'backdrop' => '背景库',
      'general' => '常规',
      'media' => '媒体',
      'music' => '音乐',
      'photo' || 'photos' => '照片',
      'video' || 'movies' => '影视',
      'reader' => '阅读',
      'files' || 'storage' => '存储',
      'security' || 'auth' => '安全',
      'system' => '系统',
      'weather' => '天气',
      'notification' || 'notifications' => '通知',
      'sync' => '同步',
      'ai' => 'AI',
      _ => raw,
    };
  }
  if (key.isEmpty) return raw;
  return '${key[0].toUpperCase()}${key.substring(1)}';
}

Future<void> _openAdminConfigEditor(
  BuildContext context,
  WidgetRef ref, {
  required AdminConfigEntry item,
}) async {
  final l10n = AppLocalizations.of(context);
  final ambience = MobileSheetAmbience.capture(context);
  // 预先捕获浅/深色 MobileEnvPalette，避免 useRootNavigator 下 sheetContext.env 回退暗色。
  final env = context.env;
  final submitted = await showMobileModalSheet<String>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: false,
    backgroundColor: Colors.transparent,
    builder:
        (sheetContext) => MobileSheetSemantics(
          child: ClipRRect(
            borderRadius: mobileSheetBorderRadius(sheetContext),
            child: ColoredBox(
              color: env.sheetSolid,
              child: BackdropVisualScope(
                data: BackdropVisualData.inactive,
                child: ambience.wrap(
                  _AdminConfigEditorSheet(item: item, env: env, l10n: l10n),
                ),
              ),
            ),
          ),
        ),
  );
  if (submitted == null || submitted == item.value || !context.mounted) return;
  try {
    await ref
        .read(adminOperationsActionsProvider)
        .updateConfig(item.key, submitted);
    if (!context.mounted) return;
    ref.invalidate(adminConfigsProvider);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    showOmniFeedback(
      context,
      isZh ? '已更新 ${item.key}' : 'Updated ${item.key}',
      severity: OmniFeedbackSeverity.success,
    );
  } on Object catch (error) {
    if (!context.mounted) return;
    showOmniFeedback(
      context,
      failureToast(l10n, item.key, error),
      severity: OmniFeedbackSeverity.error,
    );
  }
}

/// 独立持有 [TextEditingController] 的配置编辑底部抽屉，确保控制器在退场动画结束后再释放。
class _AdminConfigEditorSheet extends StatefulWidget {
  const _AdminConfigEditorSheet({
    required this.item,
    required this.env,
    required this.l10n,
  });

  final AdminConfigEntry item;
  final MobileEnvPalette env;
  final AppLocalizations l10n;

  @override
  State<_AdminConfigEditorSheet> createState() =>
      _AdminConfigEditorSheetState();
}

class _AdminConfigEditorSheetState extends State<_AdminConfigEditorSheet> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.item.value);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final env = widget.env;
    final l10n = widget.l10n;
    final insetBottom = MediaQuery.viewInsetsOf(context).bottom;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 16, 20, insetBottom + safeBottom + 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.key,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: env.ink,
                      fontFamily: AppTypography.monoFamily,
                      fontFamilyFallback: AppTypography.monoFamilyFallback,
                      fontSize: AppTypography.bodyMedium,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                MobileGlassIconButton(
                  vector: OmniIcons.close,
                  tooltip: l10n.coreClose,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ],
            ),
            if (item.description.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                item.description,
                style: TextStyle(
                  color: env.inkMuted,
                  fontSize: AppTypography.labelSmall,
                  height: 1.4,
                ),
              ),
            ],
            const SizedBox(height: 14),
            TextField(
              controller: _controller,
              autofocus: true,
              keyboardType:
                  item.valueType.toUpperCase() == 'INTEGER' ||
                          item.valueType.toUpperCase() == 'NUMBER'
                      ? TextInputType.number
                      : TextInputType.text,
              style: TextStyle(
                color: env.ink,
                fontFamily: AppTypography.monoFamily,
                fontFamilyFallback: AppTypography.monoFamilyFallback,
                fontSize: AppTypography.bodyMedium,
              ),
              decoration: InputDecoration(
                filled: true,
                fillColor: env.surfaceTint,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: env.line12),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: env.accentInk),
                ),
              ),
              onSubmitted: (value) => Navigator.of(context).pop(value),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: MobilePressable(
                    semanticLabel: l10n.coreCancel,
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: env.line09,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        l10n.coreCancel,
                        style: TextStyle(
                          color: env.ink,
                          fontSize: AppTypography.bodyMedium,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: MobilePressable(
                    semanticLabel: l10n.coreSave,
                    onTap: () => Navigator.of(context).pop(_controller.text),
                    child: Container(
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: env.accent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        l10n.coreSave,
                        style: TextStyle(
                          color: env.onAccent,
                          fontSize: AppTypography.bodyMedium,
                          fontWeight: FontWeight.w700,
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
    );
  }
}
