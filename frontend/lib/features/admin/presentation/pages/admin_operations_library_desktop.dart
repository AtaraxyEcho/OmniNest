part of 'admin_operations_pages.dart';

/// 桌面端媒体库管理页。
///
/// 原型 `LibraryManager.tsx` 把库源从宽表拆为状态卡：扫描中的来源能就地
/// 暂停/取消，待审阅来源直接进入抽屉。所有数值均来自真实库源或扫描 run，
/// 不以原型示例数字补齐空状态。
class _DesktopMediaLibraryPanel extends ConsumerStatefulWidget {
  const _DesktopMediaLibraryPanel();

  @override
  ConsumerState<_DesktopMediaLibraryPanel> createState() =>
      _DesktopMediaLibraryPanelState();
}

class _DesktopMediaLibraryPanelState
    extends ConsumerState<_DesktopMediaLibraryPanel> {
  bool _scanAllBusy = false;
  bool _defaultLibraryBusy = false;
  String? _policySavingSourceId;
  String? _selectedMountKey;

  bool get _canManage {
    final permissions =
        ref.read(authSessionProvider).value?.user?.permissions ??
        const <String>{};
    return permissions.contains('media:library:manage');
  }

  Future<void> _setupDefaultLibrary(String mountKey) async {
    if (_defaultLibraryBusy) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _defaultLibraryBusy = true);
    try {
      await ref
          .read(videoLibrarySourceActionsProvider)
          .provisionMountLibrary(
            mountKey: mountKey,
            enabled: true,
            autoImport: false,
          );
      if (!mounted) return;
      ref.read(adminOperationsActionsProvider).scheduleStorageRelatedRefresh();
      showOmniFeedback(
        context,
        l10n.adminMountLibraryProvisionSuccess,
        severity: OmniFeedbackSeverity.success,
      );
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        '${l10n.adminMountLibraryProvisionFailed}: '
        '${userFacingErrorText(error, l10n: l10n)}',
        severity: OmniFeedbackSeverity.error,
      );
    } finally {
      if (mounted) setState(() => _defaultLibraryBusy = false);
    }
  }

  Future<void> _scanAll(List<VideoLibrarySource> sources) async {
    if (_scanAllBusy) return;
    final l10n = AppLocalizations.of(context);
    final eligible = sources
        .where(
          (source) =>
              source.enabled &&
              !const <String>{
                'QUEUED',
                'DISCOVERING',
                'APPLYING',
              }.contains(source.scanStatus),
        )
        .map((source) => source.id)
        .toList(growable: false);
    if (eligible.isEmpty) return;
    setState(() => _scanAllBusy = true);
    try {
      final result = await ref
          .read(videoLibrarySourceActionsProvider)
          .scanAll(eligible);
      if (!mounted) return;
      showOmniFeedback(
        context,
        result.failed == 0
            ? l10n.adminMountLibraryScanAllSuccess(result.success)
            : l10n.adminMountLibraryScanAllPartial(
              result.success,
              result.failed,
            ),
        severity:
            result.failed == 0
                ? OmniFeedbackSeverity.success
                : OmniFeedbackSeverity.warning,
      );
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        l10n.adminLoadFailed(userFacingErrorText(error, l10n: l10n)),
        severity: OmniFeedbackSeverity.error,
      );
    } finally {
      if (mounted) setState(() => _scanAllBusy = false);
    }
  }

  Future<void> _scan(VideoLibrarySource source) async {
    final l10n = AppLocalizations.of(context);
    try {
      final task = await ref
          .read(videoLibrarySourceActionsProvider)
          .scan(source.id);
      if (mounted) showOmniFeedback(context, task.message);
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        l10n.adminLoadFailed(userFacingErrorText(error, l10n: l10n)),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  Future<void> _pause(MediaScanRun run) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref.read(videoLibrarySourceActionsProvider).pause(run);
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        l10n.adminLoadFailed(userFacingErrorText(error, l10n: l10n)),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  Future<void> _cancel(MediaScanRun run) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref.read(videoLibrarySourceActionsProvider).cancel(run);
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        l10n.adminLoadFailed(userFacingErrorText(error, l10n: l10n)),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  Future<void> _toggleEnabled(VideoLibrarySource source) async {
    if (!_canManage) return;
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(videoLibrarySourceActionsProvider)
          .update(
            source: source,
            name: source.name,
            relativeRoot: source.relativeRoot,
            libraryType: source.libraryType,
            enabled: !source.enabled,
          );
      if (!mounted) return;
      showOmniFeedback(
        context,
        l10n.adminConfigSaved('1'),
        severity: OmniFeedbackSeverity.success,
      );
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        l10n.adminLoadFailed(userFacingErrorText(error, l10n: l10n)),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  Future<void> _updateImportPolicy(
    VideoLibrarySource source,
    String importPolicy,
  ) async {
    if (!_canManage ||
        _policySavingSourceId != null ||
        importPolicy == source.importPolicy) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() => _policySavingSourceId = source.id);
    try {
      await ref
          .read(videoLibrarySourceActionsProvider)
          .updateImportPolicy(source: source, importPolicy: importPolicy);
      if (!mounted) return;
      showOmniFeedback(
        context,
        l10n.adminConfigSaved('1'),
        severity: OmniFeedbackSeverity.success,
      );
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        l10n.adminLoadFailed(userFacingErrorText(error, l10n: l10n)),
        severity: OmniFeedbackSeverity.error,
      );
    } finally {
      if (mounted) setState(() => _policySavingSourceId = null);
    }
  }

  void _openReview(VideoLibrarySource source, String locationName) {
    final l10n = AppLocalizations.of(context);
    showDesktopDrawer<void>(
      context,
      width: 620,
      builder:
          (_) => DesktopDrawerFrame(
            title: source.name,
            eyebrow: l10n.adminLibraryManageReviewSection,
            subtitle: '$locationName · ${source.relativeRoot}',
            child: MediaLibraryReviewWorkspace(
              source: source,
              treeHeight:
                  (MediaQuery.sizeOf(context).height - 300)
                      .clamp(280, 540)
                      .toDouble(),
            ),
          ),
    );
  }

  void _openAccess(VideoLibrarySource source) {
    final l10n = AppLocalizations.of(context);
    showDesktopDrawer<void>(
      context,
      width: 520,
      builder:
          (_) => DesktopDrawerFrame(
            title: l10n.adminLibraryAccessTitle,
            eyebrow: source.name,
            child: MediaLibraryAccessPanel(source: source),
          ),
    );
  }

  void _edit(VideoLibrarySource? source, List<VideoStorageLocation> locations) {
    showDesktopDrawer<void>(
      context,
      width: 520,
      builder:
          (_) => DesktopVideoLibrarySourceDrawer(
            source: source,
            locations: locations,
          ),
    );
  }

  Future<void> _delete(VideoLibrarySource source) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDesktopConfirm(
      context,
      title: l10n.adminLibraryDeleteSourceTitle,
      message: l10n.adminLibraryDeleteSourceBody(source.name),
      confirmLabel: l10n.adminStorageDeleteAction,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await ref.read(videoLibrarySourceActionsProvider).delete(source.id);
      if (!mounted) return;
      ref.invalidate(adminStorageProvider);
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        l10n.adminLoadFailed(userFacingErrorText(error, l10n: l10n)),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sourcesAsync = ref.watch(videoLibrarySourcesProvider);
    final locationsAsync = ref.watch(videoStorageLocationsProvider);
    final sources = sourcesAsync.asData?.value ?? const <VideoLibrarySource>[];
    final locations =
        locationsAsync.asData?.value ?? const <VideoStorageLocation>[];
    final canAdd = locations.any((location) => location.available);
    final permissions =
        ref.watch(authSessionProvider).value?.user?.permissions ??
        const <String>{};
    final canReadTmdb =
        permissions.contains('system:config:read') ||
        permissions.contains('system:config:manage');
    final tmdbEntry =
        canReadTmdb
            ? ref
                .watch(adminConfigsProvider)
                .asData
                ?.value
                .items
                .where((entry) => entry.key == 'media.tmdb.enabled')
                .firstOrNull
            : null;
    final canProvisionDefault =
        permissions.contains('media:library:manage') &&
        permissions.contains('system:config:manage');
    final mountsAsync =
        canProvisionDefault ? ref.watch(videoTrustedMountsProvider) : null;
    final availableMounts =
        mountsAsync?.asData?.value
            .where((mount) => mount.available)
            .toList(growable: false) ??
        const <VideoTrustedMount>[];
    final selectedMountKey =
        availableMounts
            .where((mount) => mount.mountKey == _selectedMountKey)
            .firstOrNull
            ?.mountKey ??
        availableMounts
            .where((mount) => mount.mountKey == 'library')
            .firstOrNull
            ?.mountKey ??
        availableMounts.firstOrNull?.mountKey;
    final query = ref.watch(adminSearchProvider).trim().toLowerCase();
    final filtered =
        query.isEmpty
            ? sources
            : sources
                .where(
                  (source) =>
                      source.name.toLowerCase().contains(query) ||
                      source.relativeRoot.toLowerCase().contains(query),
                )
                .toList(growable: false);

    String locationName(VideoLibrarySource source) =>
        locations
            .where((location) => location.id == source.storageLocationId)
            .firstOrNull
            ?.name ??
        source.storageLocationId;

    // 桌面壳层已经提供 `.route` 入场；媒体库原型的统计卡和来源卡
    // 只保留各自的静态层级，不能再套管理台旧版整页交错动画。
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (tmdbEntry?.value.trim().toLowerCase() == 'false') ...[
          _DesktopTmdbDisabledBanner(
            onConfigure: () => context.go(AdminSection.config.location),
          ),
          const SizedBox(height: 16),
        ],
        _DesktopLibraryMetrics(sources: sources),
        const SizedBox(height: 16),
        AdminCard(
          title: l10n.adminLibrarySourcesSection,
          count: filtered.length,
          subtitle: l10n.adminLibrarySourcesSubtitle,
          action: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              DesktopButton(
                label: l10n.adminMountLibraryScanAll,
                icon: DesktopIcons.retry,
                variant: DesktopButtonVariant.soft,
                busy: _scanAllBusy,
                tooltip: l10n.adminMountLibraryScanAllHint,
                onPressed:
                    _canManage &&
                            sources.any(
                              (source) =>
                                  source.enabled &&
                                  !const <String>{
                                    'QUEUED',
                                    'DISCOVERING',
                                    'APPLYING',
                                  }.contains(source.scanStatus),
                            )
                        ? () => _scanAll(sources)
                        : null,
              ),
              DesktopButton(
                label: l10n.adminLibrarySourceAdd,
                icon: DesktopIcons.plus,
                variant: DesktopButtonVariant.primary,
                tooltip:
                    canAdd ? null : l10n.videoNoAvailableStorageLocationHint,
                onPressed:
                    _canManage && canAdd ? () => _edit(null, locations) : null,
              ),
            ],
          ),
          child: sourcesAsync.when(
            loading: () => const _DesktopLibrarySourcesSkeleton(),
            error:
                (error, _) => _DesktopLibraryLoadFailure(
                  message: errorReason(error, l10n),
                  onRetry: () => ref.invalidate(videoLibrarySourcesProvider),
                ),
            data:
                (_) =>
                    filtered.isEmpty
                        ? query.isNotEmpty
                            ? _DesktopLibraryEmpty(message: l10n.adminNoMatch)
                            : mountsAsync?.isLoading == true
                            ? const _DesktopLibrarySourcesSkeleton()
                            : _DesktopLibraryEmpty(
                              message: l10n.adminLibrarySourcesEmpty,
                              availableMounts: availableMounts,
                              selectedMountKey: selectedMountKey,
                              busy: _defaultLibraryBusy,
                              onMountChanged:
                                  (key) =>
                                      setState(() => _selectedMountKey = key),
                              onInitialize:
                                  selectedMountKey == null
                                      ? null
                                      : () => _setupDefaultLibrary(
                                        selectedMountKey,
                                      ),
                              explainMissingMount:
                                  canProvisionDefault &&
                                  mountsAsync?.hasValue == true &&
                                  availableMounts.isEmpty,
                            )
                        : Column(
                          children: [
                            for (
                              var index = 0;
                              index < filtered.length;
                              index++
                            )
                              Padding(
                                padding: EdgeInsets.only(
                                  bottom: index == filtered.length - 1 ? 0 : 12,
                                ),
                                child: _DesktopLibrarySourceCard(
                                  source: filtered[index],
                                  locationName: locationName(filtered[index]),
                                  canManage: _canManage,
                                  onScan: _scan,
                                  onPause: _pause,
                                  onCancel: _cancel,
                                  onReview:
                                      () => _openReview(
                                        filtered[index],
                                        locationName(filtered[index]),
                                      ),
                                  onAccess: () => _openAccess(filtered[index]),
                                  onEdit:
                                      () => _edit(filtered[index], locations),
                                  onToggleEnabled:
                                      () => _toggleEnabled(filtered[index]),
                                  onDelete: () => _delete(filtered[index]),
                                  onPolicyChanged: _updateImportPolicy,
                                  policyBusy: _policySavingSourceId != null,
                                ),
                              ),
                          ],
                        ),
          ),
        ),
        const SizedBox(height: 16),
        const _DesktopOtherMediaLibrariesCard(),
      ],
    );
  }
}

class _DesktopLibraryMetrics extends StatelessWidget {
  const _DesktopLibraryMetrics({required this.sources});

  final List<VideoLibrarySource> sources;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final indexed = sources.fold<int>(
      0,
      (total, source) => total + source.indexedItemCount,
    );
    final awaitingReview =
        sources.where((source) => source.scanStatus == 'READY').length;
    final scanning =
        sources
            .where(
              (source) => const <String>{
                'QUEUED',
                'DISCOVERING',
                'APPLYING',
              }.contains(source.scanStatus),
            )
            .length;
    final issues =
        sources
            .where(
              (source) =>
                  source.enabled &&
                  source.healthStatus.toUpperCase() != 'AVAILABLE',
            )
            .length;
    final metrics = [
      (
        l10n.adminLibraryMetricSources,
        sources.length.toString(),
        l10n.adminLibraryMetricSourcesHint,
      ),
      (
        l10n.adminLibraryMetricIndexedTitles,
        indexed.toString(),
        l10n.adminLibraryMetricIndexedTitlesHint,
      ),
      (
        l10n.adminLibraryMetricAwaitingReview,
        awaitingReview.toString(),
        l10n.adminLibraryMetricAwaitingReviewHint,
      ),
      (
        l10n.adminLibraryMetricScansRunning,
        scanning.toString(),
        l10n.adminLibraryMetricScansRunningHint,
      ),
      (
        l10n.adminLibraryMetricStorageIssues,
        issues.toString(),
        l10n.adminLibraryMetricStorageIssuesHint,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns =
            constraints.maxWidth >= 1200
                ? 5
                : constraints.maxWidth >= 850
                ? 3
                : 2;
        final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final metric in metrics)
              SizedBox(
                width: width,
                child: _DesktopLibraryMetricCard(
                  label: metric.$1,
                  value: metric.$2,
                  hint: metric.$3,
                ),
              ),
          ],
        );
      },
    );
  }
}

/// 媒体库统计使用原型的紧凑 `.lib-stats` 几何；管理总览的统计卡
/// 更高更大，直接复用会把媒体库首屏撑得过长。
class _DesktopLibraryMetricCard extends StatelessWidget {
  const _DesktopLibraryMetricCard({
    required this.label,
    required this.value,
    required this.hint,
  });

  final String label;
  final String value;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    return DesktopSurfaceContext(
      onCardSurface: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: skin.cardDecorationFor(
          solid: solidSurface,
          backdropActive: backdropActive,
          borderRadius: BorderRadius.circular(DesktopMetrics.radiusSmall),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase(), style: DesktopType.micro(skin.text3)),
            const SizedBox(height: 4),
            Text(value, style: DesktopType.statValue(skin.text)),
            Text(
              hint,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DesktopType.caption(skin.text3),
            ),
          ],
        ),
      ),
    );
  }
}

const _desktopImportPolicies = [
  'MANUAL_REVIEW',
  'AUTO_ADD_CONFIDENT',
  'AUTO_ADD_ALL_MATCHED',
];

String _desktopImportPolicyLabel(AppLocalizations l10n, String policy) {
  final code = switch (policy) {
    'MANUAL_REVIEW' => 'REVIEW',
    'AUTO_ADD_CONFIDENT' => 'HIGH',
    'AUTO_ADD_ALL_MATCHED' => 'ALL',
    _ => '',
  };
  if (code.isEmpty) return l10n.adminNotConfigured;
  final detail =
      policy == 'MANUAL_REVIEW'
          ? l10n.adminLibraryPolicyManualReview
          : l10n.adminLibraryPolicyAutomaticImport;
  return '$code · $detail';
}

IconData _libraryTypeIcon(VideoLibraryType type) => switch (type) {
  VideoLibraryType.movie => DesktopIcons.film,
  VideoLibraryType.tvSeries => DesktopIcons.captions,
  VideoLibraryType.anime => DesktopIcons.sparkle,
  VideoLibraryType.root => DesktopIcons.folder,
};

/// TMDB 关闭时明确阻断“扫描即可补齐元数据”的预期，并保留配置中心直达入口。
class _DesktopTmdbDisabledBanner extends StatelessWidget {
  const _DesktopTmdbDisabledBanner({required this.onConfigure});

  final VoidCallback onConfigure;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    return DesktopSurfaceContext(
      onCardSurface: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            skin.warn.withValues(alpha: 0.12),
            skin.panelSolid,
          ),
          borderRadius: BorderRadius.circular(DesktopMetrics.radiusButton),
          border: Border.all(color: skin.warn.withValues(alpha: 0.36)),
        ),
        child: Row(
          children: [
            Icon(DesktopIcons.info, size: 18, color: skin.warn),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${l10n.adminConfigTmdbEnabled} · ${l10n.adminDisabled}',
                    style: DesktopType.bodyStrong(skin.warn),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    l10n.adminConfigProviderToggleDescription,
                    style: DesktopType.caption(skin.text2),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            DesktopButton(
              label: l10n.adminConfigCenter,
              icon: DesktopIcons.settings,
              variant: DesktopButtonVariant.soft,
              onPressed: onConfigure,
            ),
          ],
        ),
      ),
    );
  }
}
