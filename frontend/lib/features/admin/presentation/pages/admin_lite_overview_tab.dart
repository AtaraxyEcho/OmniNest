part of 'admin_mobile_lite_page.dart';

class _AdminLiteOverviewTab extends ConsumerWidget {
  const _AdminLiteOverviewTab({
    required this.horizontalPad,
    required this.recalculating,
    required this.canRecalculate,
    required this.onRecalculate,
    required this.onOpenFailedTasks,
  });

  final double horizontalPad;
  final bool recalculating;
  final bool canRecalculate;
  final Future<void> Function() onRecalculate;
  final VoidCallback onOpenFailedTasks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final summaryAsync = ref.watch(adminConsoleControllerProvider);
    final bottomPad = 28 + MediaQuery.paddingOf(context).bottom;
    return summaryAsync.when(
      loading:
          () => ListView(
            padding: EdgeInsets.fromLTRB(horizontalPad, 4, horizontalPad, 24),
            children: const [
              MobileSkeletonBlock(height: 112),
              SizedBox(height: 14),
              MobileSkeletonBlock(height: 220),
              SizedBox(height: 14),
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
            ref.invalidate(adminAnalyticsProvider(14));
            await ref.read(adminConsoleControllerProvider.future);
          },
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wideBento = constraints.maxWidth >= 820;
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  horizontalPad,
                  4,
                  horizontalPad,
                  bottomPad,
                ),
                children: [
                  _AdminOverviewKpiGrid(
                    summary: summary,
                    availableWidth: constraints.maxWidth - horizontalPad * 2,
                    onOpenFailedTasks: onOpenFailedTasks,
                  ),
                  const SizedBox(height: 16),
                  if (wideBento)
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            flex: 7,
                            child: _AdminActivityChartCard(summary: summary),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            flex: 5,
                            child: _AdminHealthCard(items: summary.health),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    _AdminActivityChartCard(summary: summary),
                    const SizedBox(height: 14),
                    _AdminHealthCard(items: summary.health),
                  ],
                  const SizedBox(height: 16),
                  if (wideBento)
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _AdminRolesAndConfigCard(summary: summary),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _AdminStorageActionCard(
                              storage: summary.storage,
                              recalculating: recalculating,
                              canRecalculate: canRecalculate,
                              onRecalculate: onRecalculate,
                            ),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    _AdminRolesAndConfigCard(summary: summary),
                    const SizedBox(height: 14),
                    _AdminStorageActionCard(
                      storage: summary.storage,
                      recalculating: recalculating,
                      canRecalculate: canRecalculate,
                      onRecalculate: onRecalculate,
                    ),
                  ],
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _AdminOverviewKpiGrid extends StatelessWidget {
  const _AdminOverviewKpiGrid({
    required this.summary,
    required this.availableWidth,
    required this.onOpenFailedTasks,
  });

  final AdminConsoleSummary summary;
  final double availableWidth;
  final VoidCallback onOpenFailedTasks;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tb = TabletV2Tokens.of(context);
    final env = context.env;
    final healthyCount =
        summary.health.where((item) => _isHealthOk(item.status)).length;
    final totalHealth = summary.health.length;
    final activeTasks = summary.tasks.running + summary.tasks.queued;
    final failedTasks = summary.tasks.failed;
    final columns = availableWidth >= 740 ? 4 : 2;
    final textScale = MediaQuery.textScalerOf(
      context,
    ).scale(1.0).clamp(1.0, 1.5);
    final tileHeight = (122.0 * textScale).ceilToDouble();

    final tiles = <Widget>[
      _AdminKpiTile(
        icon: OmniIcons.users,
        label: l10n.adminUserColumn,
        value: '${summary.users.total}',
        footnote:
            '${summary.users.active} ${l10n.adminUserStatusActive} · '
            '${summary.roles.length} ${l10n.adminRoles}',
      ),
      _AdminKpiTile(
        icon: OmniIcons.folder,
        label: l10n.desktopStorage,
        value: formatFileSize(summary.storage.usedBytes),
        footnote:
            '${l10n.adminStorageFileCount(summary.storage.fileCount)} · '
            '${l10n.adminStorageFolderCount(summary.storage.folderCount)}',
      ),
      _AdminKpiTile(
        icon: OmniIcons.clock,
        label: l10n.adminTasks,
        value: '$activeTasks',
        footnote:
            failedTasks > 0
                ? '$failedTasks ${l10n.desktopTaskStatusFailed}'
                : '${summary.tasks.completed} ${l10n.desktopTaskStatusCompleted}',
        footnoteTone: failedTasks > 0 ? env.statusDanger : null,
        onTap: failedTasks > 0 ? onOpenFailedTasks : null,
      ),
      _AdminKpiTile(
        icon: OmniIcons.shield,
        label: l10n.adminHealthStatus,
        value: totalHealth > 0 ? '$healthyCount/$totalHealth' : '—',
        footnote:
            '${summary.configs.total} ${l10n.adminConfigItems} · '
            '${summary.configs.hot} ${l10n.adminHotConfig}',
        footnoteTone:
            totalHealth > 0 && healthyCount == totalHealth
                ? SeverityColors.good
                : (totalHealth > 0 ? env.statusWarning : tb.panelMuted),
      ),
    ];

    return GridView.builder(
      padding: EdgeInsets.zero,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: tiles.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        mainAxisExtent: tileHeight,
      ),
      itemBuilder: (context, index) => tiles[index],
    );
  }
}

class _AdminKpiTile extends StatelessWidget {
  const _AdminKpiTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.footnote,
    this.footnoteTone,
    this.onTap,
  });

  final OmniIconsData icon;
  final String label;
  final String value;
  final String footnote;
  final Color? footnoteTone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tb = TabletV2Tokens.of(context);
    final env = context.env;
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    final borderColor =
        isTablet
            ? (tb.isLight && !tb.isSolid ? tb.line : tb.panelBorder)
            : env.line09;
    final content = DecoratedBox(
      decoration: BoxDecoration(
        color:
            isTablet
                ? tb.panelColor
                : (LowPerfScope.isSolidSurface(context) ||
                        env.brightness == Brightness.light
                    ? env.surfaceGlass
                    : env.surfaceTint),
        gradient: isTablet ? tb.panelGradient : null,
        borderRadius: BorderRadius.circular(isTablet ? 20 : 18),
        border: Border.all(color: borderColor),
        boxShadow: isTablet ? tb.panelShadows : const <BoxShadow>[],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isTablet ? tb.panelMuted : env.inkMuted,
                      fontSize: AppTypography.labelNano,
                      letterSpacing: 0.9,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: tb.selFill,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: OmniIcon(icon: icon, size: 14, color: tb.accText),
                ),
              ],
            ),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppTypography.serifFamily,
                fontFamilyFallback: AppTypography.serifFamilyFallback,
                color: isTablet ? tb.panelInk : env.ink,
                fontSize: AppTypography.headlineLarge,
                fontWeight: FontWeight.w400,
                height: 1.05,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    footnote,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color:
                          footnoteTone ??
                          (isTablet ? tb.panelMuted : env.inkMuted),
                      fontSize: AppTypography.labelSmall,
                      fontWeight:
                          footnoteTone != null
                              ? FontWeight.w600
                              : FontWeight.w400,
                    ),
                  ),
                ),
                if (onTap != null)
                  OmniIcon(
                    icon: OmniIcons.chevron,
                    size: 12,
                    color: footnoteTone ?? tb.panelMuted,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
    if (onTap == null) return content;
    return MobilePressable(onTap: onTap, child: content);
  }
}

/// 近 14 天任务/上传活动柱状图卡（支持点击柱体查看单日明细）。
class _AdminActivityChartCard extends ConsumerStatefulWidget {
  const _AdminActivityChartCard({required this.summary});

  final AdminConsoleSummary summary;

  @override
  ConsumerState<_AdminActivityChartCard> createState() =>
      _AdminActivityChartCardState();
}

class _AdminActivityChartCardState
    extends ConsumerState<_AdminActivityChartCard> {
  int? _selectedIndex;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tb = TabletV2Tokens.of(context);
    final analytics = ref.watch(adminAnalyticsProvider(14)).asData?.value;

    final entries =
        <({String date, int total, int completed, int failed, int running})>[];
    if (analytics != null && analytics.taskThroughput.isNotEmpty) {
      for (final m in analytics.taskThroughput.take(14)) {
        entries.add((
          date: m.date,
          total: m.completed + m.failed + m.running,
          completed: m.completed,
          failed: m.failed,
          running: m.running,
        ));
      }
    } else if (analytics != null && analytics.dailyUploads.isNotEmpty) {
      for (final m in analytics.dailyUploads.take(14)) {
        entries.add((
          date: m.date,
          total: m.value,
          completed: m.value,
          failed: 0,
          running: 0,
        ));
      }
    }
    while (entries.length < 14) {
      entries.insert(0, (
        date: '',
        total: 0,
        completed: 0,
        failed: 0,
        running: 0,
      ));
    }

    final total14d = entries.fold<int>(0, (sum, e) => sum + e.total);
    final maxVal = entries.fold<int>(
      0,
      (peak, e) => e.total > peak ? e.total : peak,
    );
    final activeIdx =
        _selectedIndex != null && _selectedIndex! < entries.length
            ? _selectedIndex
            : null;
    final activeEntry = activeIdx != null ? entries[activeIdx] : null;

    String shortDate(String raw) {
      final trimmed = raw.trim();
      if (trimmed.length >= 10) {
        return trimmed.substring(5, 10).replaceAll('-', '/');
      }
      return trimmed;
    }

    final firstDate = shortDate(entries.first.date);
    final midDate = shortDate(entries[entries.length ~/ 2].date);
    final lastDate = shortDate(entries.last.date);

    return _AdminPanelCard(
      title: l10n.adminModuleActivity,
      subtitle: l10n.readerStatsLast14,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: tb.selFill,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              l10n.adminOverviewTasksTotal(total14d),
              style: TextStyle(
                color: tb.accText,
                fontSize: AppTypography.labelNano,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      showDividers: false,
      children: [
        if (activeEntry != null && activeEntry.date.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Text(
                  shortDate(activeEntry.date),
                  style: TextStyle(
                    color: tb.panelInk,
                    fontSize: AppTypography.labelSmall,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${l10n.adminChartTipCompleted(activeEntry.completed)} · '
                  '${l10n.adminChartTipFailed(activeEntry.failed)} · '
                  '${l10n.adminChartTipRunning(activeEntry.running)}',
                  style: TextStyle(
                    color: tb.panelMuted,
                    fontSize: AppTypography.labelSmall,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        SizedBox(
          height: 132,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < entries.length; i++) ...[
                if (i > 0) const SizedBox(width: 7),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      OmniHaptic.tap();
                      setState(() {
                        _selectedIndex = _selectedIndex == i ? null : i;
                      });
                    },
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: FractionallySizedBox(
                        heightFactor:
                            maxVal > 0 && entries[i].total > 0
                                ? (entries[i].total / maxVal).clamp(0.10, 1.0)
                                : 0.08,
                        alignment: Alignment.bottomCenter,
                        child: AnimatedContainer(
                          duration: MotionToken.reduced(
                            context,
                            MobileLayoutTokens.stateDuration,
                          ),
                          decoration: BoxDecoration(
                            color:
                                entries[i].total > 0
                                    ? (activeIdx == i
                                        ? tb.progAccent
                                        : tb.progAccent.withValues(alpha: 0.78))
                                    : tb.line2,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(6),
                              bottom: Radius.circular(3),
                            ),
                            border:
                                activeIdx == i
                                    ? Border.all(color: tb.panelInk, width: 1.5)
                                    : null,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              firstDate.isEmpty ? '-14d' : firstDate,
              style: TextStyle(
                color: tb.panelMuted,
                fontSize: AppTypography.labelNano,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (midDate.isNotEmpty)
              Text(
                midDate,
                style: TextStyle(
                  color: tb.panelMuted,
                  fontSize: AppTypography.labelNano,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            Text(
              lastDate.isEmpty ? 'Today' : lastDate,
              style: TextStyle(
                color: tb.panelMuted,
                fontSize: AppTypography.labelNano,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _AdminHealthCard extends StatelessWidget {
  const _AdminHealthCard({required this.items});

  final List<AdminHealthItem> items;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tb = TabletV2Tokens.of(context);
    final env = context.env;
    final healthyCount = items.where((item) => _isHealthOk(item.status)).length;
    final allOk = items.isNotEmpty && healthyCount == items.length;
    return _AdminPanelCard(
      title: l10n.adminHealthStatus,
      trailing:
          items.isEmpty
              ? null
              : _AdminStatusBadge(
                label: '$healthyCount / ${items.length}',
                tone: allOk ? SeverityColors.good : env.statusWarning,
              ),
      children:
          items.isEmpty
              ? [
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Text(
                    l10n.adminNoComponentHealth,
                    style: TextStyle(
                      color: tb.panelMuted,
                      fontSize: AppTypography.labelSmall,
                    ),
                  ),
                ),
              ]
              : [
                for (final item in items)
                  Builder(
                    builder: (context) {
                      final ok = _isHealthOk(item.status);
                      final warn = _isHealthWarn(item.status);
                      final tone =
                          ok
                              ? SeverityColors.good
                              : (warn ? env.statusWarning : env.statusDanger);
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: tone,
                              ),
                            ),
                            const SizedBox(width: 11),
                            Text(
                              item.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: tb.panelInk,
                                fontSize: AppTypography.bodyMedium,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (item.detail.trim().isNotEmpty) ...[
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  item.detail.trim(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.end,
                                  style: TextStyle(
                                    color: tb.panelMuted,
                                    fontFamily: AppTypography.monoFamily,
                                    fontFamilyFallback:
                                        AppTypography.monoFamilyFallback,
                                    fontSize: AppTypography.labelNano,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ] else
                              const Spacer(),
                            const SizedBox(width: 10),
                            _AdminStatusBadge(
                              label: _localizeHealthStatus(
                                context,
                                l10n,
                                item.status,
                              ),
                              tone: tone,
                              showDot: false,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
              ],
    );
  }
}

class _AdminRolesAndConfigCard extends StatelessWidget {
  const _AdminRolesAndConfigCard({required this.summary});

  final AdminConsoleSummary summary;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tb = TabletV2Tokens.of(context);
    return _AdminPanelCard(
      title: l10n.adminRoles,
      subtitle:
          '${summary.configs.total} ${l10n.adminConfigItems} · '
          '${summary.configs.hot} ${l10n.adminHotConfig} · '
          '${summary.configs.restartRequired} ${l10n.adminRestartItems}',
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      showDividers: false,
      children: [
        if (summary.roles.isEmpty)
          Text(
            l10n.adminNoMatch,
            style: TextStyle(
              color: tb.panelMuted,
              fontSize: AppTypography.labelSmall,
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final role in summary.roles)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: tb.selFill,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: tb.line),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        role.name.isNotEmpty ? role.name : role.code,
                        style: TextStyle(
                          color: tb.panelInk,
                          fontSize: AppTypography.labelSmall,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${role.permissionCount}',
                        style: TextStyle(
                          color: tb.accText,
                          fontSize: AppTypography.labelNano,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _AdminStorageActionCard extends StatelessWidget {
  const _AdminStorageActionCard({
    required this.storage,
    required this.recalculating,
    required this.canRecalculate,
    required this.onRecalculate,
  });

  final AdminStorageStats storage;
  final bool recalculating;
  final bool canRecalculate;
  final Future<void> Function() onRecalculate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tb = TabletV2Tokens.of(context);
    return _AdminPanelCard(
      title: l10n.adminRecalculateStorageTitle,
      subtitle: l10n.adminRecalculateStorageSubtitle,
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      showDividers: false,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${l10n.adminStorageObjectCount(storage.objectCount)} · '
                '${formatFileSize(storage.usedBytes)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: tb.panelMuted,
                  fontSize: AppTypography.labelSmall,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (canRecalculate) ...[
              const SizedBox(width: 12),
              _AdminPillButton(
                label: l10n.adminRecalculate,
                icon: OmniIcons.refresh,
                tone: _AdminPillButtonTone.primary,
                loading: recalculating,
                compact: false,
                onTap: () => unawaited(onRecalculate()),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
