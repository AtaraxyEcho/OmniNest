part of 'admin_operations_pages.dart';

class _DesktopLibrarySourceCard extends ConsumerWidget {
  const _DesktopLibrarySourceCard({
    required this.source,
    required this.locationName,
    required this.canManage,
    required this.onScan,
    required this.onPause,
    required this.onCancel,
    required this.onReview,
    required this.onAccess,
    required this.onEdit,
    required this.onToggleEnabled,
    required this.onDelete,
    required this.onPolicyChanged,
    required this.policyBusy,
  });

  final VideoLibrarySource source;
  final String locationName;
  final bool canManage;
  final Future<void> Function(VideoLibrarySource source) onScan;
  final Future<void> Function(MediaScanRun run) onPause;
  final Future<void> Function(MediaScanRun run) onCancel;
  final VoidCallback onReview;
  final VoidCallback onAccess;
  final VoidCallback onEdit;
  final VoidCallback onToggleEnabled;
  final VoidCallback onDelete;
  final Future<void> Function(VideoLibrarySource source, String importPolicy)
  onPolicyChanged;
  final bool policyBusy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final run = ref.watch(latestMediaScanRunProvider(source.id)).asData?.value;
    final active = run?.active == true;
    final reviewable = run?.reviewable == true || source.scanStatus == 'READY';
    final indexed = NumberFormat.decimalPattern(
      l10n.localeName,
    ).format(source.indexedItemCount);
    final status = active ? run!.status : source.scanStatus;
    return DesktopHover(
      builder:
          (context, hovered) => AnimatedContainer(
            duration: DesktopMotion.of(context, DesktopMotion.fast),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: hovered ? skin.raise2 : skin.raise,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: hovered ? skin.line2 : skin.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                // 对齐样例 `.src-top`：图标 + 名称/路径/内联标签 + 右侧主操作与更多菜单一行排布。
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Opacity(
                      opacity: source.enabled ? 1.0 : 0.55,
                      alwaysIncludeSemantics: true,
                      child: Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: skin.raise2,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          _libraryTypeIcon(source.libraryType),
                          size: 18,
                          color: skin.accent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Opacity(
                        opacity: source.enabled ? 1.0 : 0.55,
                        alwaysIncludeSemantics: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              source.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DesktopType.rowTitle(skin.text),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$locationName/${source.relativeRoot}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DesktopType.mono(skin.text3),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                _DesktopLibraryPill(
                                  label: _libraryTypeLabel(
                                    l10n,
                                    source.libraryType,
                                  ),
                                ),
                                _DesktopLibraryPill(
                                  label: _libraryHealthLabel(
                                    l10n,
                                    source.healthStatus,
                                  ),
                                ),
                                _DesktopLibraryPill(
                                  label: _libraryVisibilityLabel(
                                    l10n,
                                    source.visibility,
                                  ),
                                ),
                                _DesktopLibraryPill(
                                  key: ValueKey<String>(
                                    'admin-library-policy-${source.id}',
                                  ),
                                  label: _desktopImportPolicyLabel(
                                    l10n,
                                    source.importPolicy,
                                  ),
                                ),
                                _DesktopLibraryPill(
                                  label:
                                      '$indexed ${l10n.adminLibraryIndexedUnit}',
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (reviewable)
                          DesktopButton(
                            label: l10n.adminLibraryReviewCandidates,
                            variant: DesktopButtonVariant.primary,
                            onPressed: canManage ? onReview : null,
                          )
                        else if (active && run != null) ...[
                          if (run.status == 'APPLYING')
                            DesktopButton(
                              label: l10n.adminLibraryPauseScan,
                              variant: DesktopButtonVariant.soft,
                              onPressed: canManage ? () => onPause(run) : null,
                            ),
                          DesktopButton(
                            label: l10n.adminLibraryCancelScan,
                            variant: DesktopButtonVariant.ghost,
                            onPressed: canManage ? () => onCancel(run) : null,
                          ),
                        ] else
                          DesktopButton(
                            label: l10n.adminLibraryDiscoverUpdates,
                            variant: DesktopButtonVariant.soft,
                            onPressed:
                                canManage && source.enabled
                                    ? () => onScan(source)
                                    : null,
                          ),
                        if (canManage)
                          Builder(
                            builder: (btnContext) {
                              return DesktopIconButton(
                                icon: DesktopIcons.more,
                                size: 32,
                                iconSize: 16,
                                tooltip: l10n.desktopMoreActions,
                                onPressed: () {
                                  final box =
                                      btnContext.findRenderObject()
                                          as RenderBox?;
                                  final pos =
                                      box == null
                                          ? Offset.zero
                                          : box.localToGlobal(
                                            Offset(0, box.size.height + 4),
                                          );
                                  _showDesktopAnchoredMenu(
                                    context: btnContext,
                                    position: pos,
                                    items: [
                                      DesktopMenuItem(
                                        label: l10n.videoEditLibrarySource,
                                        icon: DesktopIcons.edit,
                                        onPressed: onEdit,
                                      ),
                                      if (run != null)
                                        DesktopMenuItem(
                                          label: l10n.adminLibraryViewLastScan,
                                          icon: DesktopIcons.history,
                                          onPressed: onReview,
                                        ),
                                      DesktopMenuItem(
                                        label:
                                            l10n.adminLibraryAdjustReviewMode,
                                        icon: DesktopIcons.settings,
                                        onPressed: () {
                                          _showLibrarySourcePolicyDialog(
                                            context: context,
                                            l10n: l10n,
                                            source: source,
                                            onPolicyChanged: onPolicyChanged,
                                          ).ignore();
                                        },
                                      ),
                                      DesktopMenuItem(
                                        label: l10n.adminLibraryAccessTitle,
                                        icon: DesktopIcons.users,
                                        onPressed: onAccess,
                                      ),
                                      DesktopMenuItem(
                                        label:
                                            source.enabled
                                                ? l10n.adminLibraryDisableSource
                                                : l10n.adminLibraryEnableSource,
                                        icon:
                                            source.enabled
                                                ? DesktopIcons.pause
                                                : DesktopIcons.play,
                                        onPressed: onToggleEnabled,
                                      ),
                                      const DesktopMenuItem.separator(),
                                      DesktopMenuItem(
                                        label:
                                            l10n.adminLibraryDeleteSourceTitle,
                                        icon: DesktopIcons.trash,
                                        danger: true,
                                        onPressed: onDelete,
                                      ),
                                    ],
                                  );
                                },
                              );
                            },
                          ),
                      ],
                    ),
                  ],
                ),
                _DesktopLibrarySourceFlow(
                  source: source,
                  run: run,
                  status: status,
                ),
              ],
            ),
          ),
    );
  }
}

class _DesktopScanProgress extends StatelessWidget {
  const _DesktopScanProgress({required this.run});

  final MediaScanRun run;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final total = run.discoveredCount > 0 ? run.discoveredCount : 1;
    final done = run.candidateCount + run.existingCount + run.unmatchedCount;
    final progress = (done / total).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.adminLibraryScanProgress(
                  _scanPhaseLabel(l10n, run.phase),
                  run.discoveredCount,
                ),
                style: DesktopType.caption(skin.text2),
              ),
            ),
            Text(
              '${(progress * 100).round()}%',
              style: DesktopType.caption(skin.text3),
            ),
          ],
        ),
        const SizedBox(height: 7),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 4,
            color: skin.accent,
            backgroundColor: skin.raise3,
          ),
        ),
      ],
    );
  }
}

/// 样例 `.src-flow`：来源卡底部同时展示发现/审阅/导入阶段、当前状态与
/// 最近扫描信息。它是来源卡的一部分，不再把运行中的进度孤零零地放在
/// 操作按钮上方，避免状态切换时卡片高度和信息顺序跳变。
class _DesktopLibrarySourceFlow extends StatelessWidget {
  const _DesktopLibrarySourceFlow({
    required this.source,
    required this.run,
    required this.status,
  });

  final VideoLibrarySource source;
  final MediaScanRun? run;
  final String status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final step = switch (status) {
      'QUEUED' || 'DISCOVERING' || 'SCANNING' => 0,
      'READY' => 1,
      'APPLYING' => 2,
      'COMPLETED' || 'PARTIAL' => 3,
      _ => -1,
    };
    final labels = <String>[
      l10n.statusPhaseDiscovery,
      l10n.statusPhaseReview,
      l10n.statusPhaseApply,
    ];
    final lastScan =
        source.lastScannedAt == null
            ? l10n.adminLibraryScanNever
            : '${l10n.adminLibraryColumnLastScan}: ${DateFormat.yMMMd(l10n.localeName).add_jm().format(source.lastScannedAt!)} · ${_lastScanSummary(l10n, source)}';
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.only(top: 14),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: skin.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (var index = 0; index < labels.length; index++)
                      _DesktopLibraryStep(
                        label: labels[index],
                        index: index,
                        currentStep: step,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Align(
                  alignment: Alignment.topRight,
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      _DesktopLibraryStatusPill(
                        label: _scanStatusLabel(l10n, status),
                        tone: _scanStatusTone(status),
                      ),
                      Text(
                        run == null
                            ? lastScan
                            : l10n.adminLibraryScanProgress(
                              _scanPhaseLabel(l10n, run!.phase),
                              run!.discoveredCount,
                            ),
                        style: DesktopType.caption(skin.text3),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (run != null && run!.active) ...[
            const SizedBox(height: 10),
            _DesktopScanProgress(run: run!),
          ],
        ],
      ),
    );
  }
}

class _DesktopLibraryStep extends StatelessWidget {
  const _DesktopLibraryStep({
    required this.label,
    required this.index,
    required this.currentStep,
  });

  final String label;
  final int index;
  final int currentStep;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final done = currentStep > index;
    final active = currentStep == index;
    final tone = done || active ? skin.accent : skin.text3;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: 18,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: done ? skin.accent : Colors.transparent,
            border: Border.all(
              color: active || done ? skin.accent : skin.line2,
              width: 1.5,
            ),
          ),
          child:
              done
                  ? Icon(DesktopIcons.check, size: 10, color: skin.accentInk)
                  : Text(
                    '${index + 1}',
                    style: DesktopType.nano(
                      tone,
                    ).copyWith(fontWeight: FontWeight.w600),
                  ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: DesktopType.caption(active || done ? skin.text2 : skin.text3),
        ),
      ],
    );
  }
}

class _DesktopLibraryPill extends StatelessWidget {
  const _DesktopLibraryPill({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: skin.raise3,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: skin.line),
      ),
      child: Text(label, style: DesktopType.caption(skin.text3)),
    );
  }
}

class _DesktopLibraryStatusPill extends StatelessWidget {
  const _DesktopLibraryStatusPill({required this.label, required this.tone});

  final String label;
  final AdminTagTone tone;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final color = switch (tone) {
      AdminTagTone.success => skin.ok,
      AdminTagTone.warning => skin.warn,
      AdminTagTone.error => skin.bad,
      AdminTagTone.info => skin.accent,
      AdminTagTone.neutral => skin.text3,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Text(label, style: DesktopType.caption(color)),
    );
  }
}

Future<void> _showLibrarySourcePolicyDialog({
  required BuildContext context,
  required AppLocalizations l10n,
  required VideoLibrarySource source,
  required void Function(VideoLibrarySource source, String importPolicy)
  onPolicyChanged,
}) async {
  var selected = source.importPolicy;
  final items = [
    for (final policy in _desktopImportPolicies)
      DesktopOptionCardItem<String>(
        value: policy,
        title: _desktopPolicyOptionTitle(l10n, policy),
        hint: _desktopPolicyOptionHint(l10n, policy),
      ),
  ];
  final confirmed = await showDesktopDialog<String>(
    context,
    builder:
        (dialogContext) => StatefulBuilder(
          builder:
              (modalContext, setState) => DesktopDialog(
                eyebrow: l10n.adminLibrarySourcesSection,
                title: l10n.adminLibraryAdjustReviewMode,
                content: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: DesktopOptionCardList<String>(
                    items: items,
                    value: selected,
                    onChanged: (value) => setState(() => selected = value),
                  ),
                ),
                actions: [
                  DesktopButton(
                    label: l10n.filesCancel,
                    onPressed: () => closeDesktopModal(dialogContext),
                  ),
                  DesktopButton(
                    label: l10n.adminSave,
                    variant: DesktopButtonVariant.primary,
                    onPressed: () => closeDesktopModal(dialogContext, selected),
                  ),
                ],
              ),
        ),
  );
  if (confirmed != null && confirmed != source.importPolicy) {
    onPolicyChanged(source, confirmed);
  }
}

String _desktopPolicyOptionTitle(AppLocalizations l10n, String policy) {
  return switch (policy) {
    'AUTO_ADD_CONFIDENT' => l10n.adminLibraryReviewAutoTitle,
    'AUTO_ADD_ALL_MATCHED' => l10n.adminLibraryReviewMetadataOnlyTitle,
    _ => l10n.adminLibraryReviewManualTitle,
  };
}

String _desktopPolicyOptionHint(AppLocalizations l10n, String policy) {
  return switch (policy) {
    'AUTO_ADD_CONFIDENT' => l10n.adminLibraryReviewAutoHint,
    'AUTO_ADD_ALL_MATCHED' => l10n.adminLibraryReviewMetadataOnlyHint,
    _ => l10n.adminLibraryReviewManualHint,
  };
}

class _DesktopLibrarySourcesSkeleton extends StatelessWidget {
  const _DesktopLibrarySourcesSkeleton();

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var index = 0; index < 3; index++) ...[
        if (index > 0) const SizedBox(height: 12),
        const DesktopSkeletonBox(height: 174, radius: 16),
      ],
    ],
  );
}

class _DesktopLibraryLoadFailure extends StatelessWidget {
  const _DesktopLibraryLoadFailure({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(message, style: DesktopType.caption(skin.bad)),
        const SizedBox(height: 10),
        DesktopButton(
          label: AppLocalizations.of(context).coreRetry,
          icon: DesktopIcons.retry,
          onPressed: onRetry,
        ),
      ],
    );
  }
}

class _DesktopLibraryEmpty extends StatelessWidget {
  const _DesktopLibraryEmpty({
    required this.message,
    this.availableMounts = const <VideoTrustedMount>[],
    this.selectedMountKey,
    this.busy = false,
    this.onMountChanged,
    this.onInitialize,
    this.explainMissingMount = false,
  });

  final String message;
  final List<VideoTrustedMount> availableMounts;
  final String? selectedMountKey;
  final bool busy;
  final ValueChanged<String>? onMountChanged;
  final VoidCallback? onInitialize;
  final bool explainMissingMount;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
      child: Column(
        children: [
          Icon(DesktopIcons.library, size: 30, color: skin.text3),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: DesktopType.caption(skin.text3),
          ),
          if (availableMounts.isNotEmpty &&
              selectedMountKey != null &&
              onMountChanged != null &&
              onInitialize != null) ...[
            const SizedBox(height: 14),
            DesktopSelect<String>(
              value: selectedMountKey!,
              width: 280,
              variant: DesktopSelectVariant.small,
              options: [
                for (final mount in availableMounts)
                  DesktopSelectOption<String>(
                    value: mount.mountKey,
                    label:
                        mount.displayName.trim().isEmpty
                            ? mount.mountKey
                            : mount.displayName,
                  ),
              ],
              onChanged: onMountChanged!,
            ),
            const SizedBox(height: 10),
            DesktopButton(
              label: AppLocalizations.of(context).adminLibrarySetupDefault,
              icon: DesktopIcons.plus,
              variant: DesktopButtonVariant.primary,
              busy: busy,
              onPressed: onInitialize,
            ),
          ] else if (explainMissingMount) ...[
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Text(
                AppLocalizations.of(
                  context,
                ).adminLibraryDefaultMountUnavailable,
                textAlign: TextAlign.center,
                style: DesktopType.caption(skin.text3),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 其他媒体库：Music / Photos / Books & Comics 三行真实状态；
/// Music 与 Photos 直连后端既有扫描接口（`/api/v1/admin/music/scan`、
/// `/api/v1/admin/photos/scan`），Reader 展示真实书库统计并提供跳转入口。

void _showDesktopAnchoredMenu({
  required BuildContext context,
  required Offset position,
  required List<DesktopMenuItem> items,
}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  final skin = DesktopSkin.of(context);
  final solid = LowPerfScope.isSolidSurface(context);
  final size = MediaQuery.sizeOf(context);
  const menuWidth = 224.0;
  final left = (position.dx - menuWidth + 32).clamp(
    12.0,
    (size.width - menuWidth - 12).clamp(12.0, double.infinity),
  );
  final top = position.dy.clamp(
    12.0,
    (size.height - 260).clamp(12.0, double.infinity),
  );
  late final OverlayEntry entry;
  void dismiss() {
    if (entry.mounted) entry.remove();
  }

  entry = OverlayEntry(
    builder:
        (overlayContext) => Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: dismiss,
                onSecondaryTap: dismiss,
              ),
            ),
            Positioned(
              left: left,
              top: top,
              child: Material(
                color: Colors.transparent,
                child: DesktopSurfaceContext(
                  onCardSurface: true,
                  child: Container(
                    width: menuWidth,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color: solid ? skin.panelSolid : skin.pop,
                      borderRadius: BorderRadius.circular(
                        DesktopMetrics.radiusContextMenu,
                      ),
                      border: Border.all(color: skin.line2),
                      boxShadow: skin.shadow,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final item in items)
                          if (item.separator)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Divider(height: 1, color: skin.line),
                            )
                          else
                            DesktopHover(
                              builder:
                                  (context, hovered) => GestureDetector(
                                    onTap:
                                        item.disabled
                                            ? null
                                            : () {
                                              dismiss();
                                              item.onPressed?.call();
                                            },
                                    behavior: HitTestBehavior.opaque,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 8,
                                      ),
                                      color:
                                          hovered && !item.disabled
                                              ? skin.raise2
                                              : Colors.transparent,
                                      child: Row(
                                        children: [
                                          if (item.icon != null) ...[
                                            Icon(
                                              item.icon,
                                              size: 14,
                                              color:
                                                  item.danger
                                                      ? skin.bad
                                                      : skin.text2,
                                            ),
                                            const SizedBox(width: 8),
                                          ],
                                          Expanded(
                                            child: Text(
                                              item.label ?? '',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: DesktopType.dense(
                                                item.danger
                                                    ? skin.bad
                                                    : skin.text,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                            ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
  );
  overlay.insert(entry);
}
