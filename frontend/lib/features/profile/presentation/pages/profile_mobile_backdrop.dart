part of 'profile_page.dart';

enum _BackdropCategoryFilter { all, staticImage, motion, mine }

/// 背景：使用 `.select` 隔离素材列表与滑杆 `settings`，避免拖滑杆每帧重建缩略图。
class _PmBackdropSection extends ConsumerWidget {
  const _PmBackdropSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final isLoading = ref.watch(
      appBackdropControllerProvider.select(
        (value) => value.isLoading && !value.hasValue,
      ),
    );
    final hasError = ref.watch(
      appBackdropControllerProvider.select(
        (value) => value.hasError && !value.hasValue,
      ),
    );
    if (isLoading) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          _PmGroupLabel(l10n.desktopBackdropLibrary),
          const MobileSkeletonBlock(height: 180),
        ],
      );
    }
    if (hasError) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          _PmGroupLabel(l10n.desktopBackdropLibrary),
          Text(
            l10n.portalLocalBackdropLoadFailed,
            style: TextStyle(
              fontSize: AppTypography.labelSmall,
              color: context.env.statusDanger,
            ),
          ),
          const SizedBox(height: 12),
          _PmSecondaryButton(
            label: l10n.coreRetry,
            onPressed: () => ref.invalidate(appBackdropControllerProvider),
          ),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: const [
        _PmBackdropLibraryPane(),
        SizedBox(height: 18),
        MobileBackdropControls(),
      ],
    );
  }
}

/// 独立订阅素材列表与当前选中 ID（不订阅暗化/模糊滑杆 settings）。
class _PmBackdropLibraryPane extends ConsumerStatefulWidget {
  const _PmBackdropLibraryPane();

  @override
  ConsumerState<_PmBackdropLibraryPane> createState() =>
      _PmBackdropLibraryPaneState();
}

class _PmBackdropLibraryPaneState
    extends ConsumerState<_PmBackdropLibraryPane> {
  _BackdropCategoryFilter _filter = _BackdropCategoryFilter.all;

  List<AppBackdropAsset> _applyFilter(List<AppBackdropAsset> backdrops) {
    return switch (_filter) {
      _BackdropCategoryFilter.all => backdrops,
      _BackdropCategoryFilter.staticImage => backdrops
          .where((asset) => asset.mediaType == AppBackdropMediaType.image)
          .toList(growable: false),
      _BackdropCategoryFilter.motion => backdrops
          .where(
            (asset) =>
                asset.mediaType == AppBackdropMediaType.video ||
                asset.mediaType == AppBackdropMediaType.gif,
          )
          .toList(growable: false),
      _BackdropCategoryFilter.mine => backdrops
          .where((asset) => asset.sourceType == AppBackdropSourceType.server)
          .toList(growable: false),
    };
  }

  Future<void> _confirmDelete(AppBackdropAsset asset) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showMobileConfirmSheet(
      context,
      title: l10n.portalLocalBackdropRemoveConfirmTitle,
      message: l10n.portalLocalBackdropRemoveConfirmMessage,
      confirmLabel: l10n.portalLocalBackdropRemove,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await ref
          .read(appBackdropControllerProvider.notifier)
          .removeBackdrop(asset.id);
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.portalLocalBackdropDeleteFailed, error),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  Future<void> _confirmClearAll(int uploadedCount) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showMobileConfirmSheet(
      context,
      title: l10n.portalLocalBackdropClearAllTitle,
      message: l10n.desktopBackdropClearUploadsBody(uploadedCount),
      confirmLabel: l10n.portalLocalBackdropClearAllConfirm,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await ref.read(appBackdropControllerProvider.notifier).clearBackdrops();
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.portalLocalBackdropClearAll, error),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final backdrops = ref.watch(
      appBackdropControllerProvider.select(
        (value) => value.asData?.value.backdrops ?? const <AppBackdropAsset>[],
      ),
    );
    final selectedBackdropId = ref.watch(
      appBackdropControllerProvider.select(
        (value) => value.asData?.value.selectedBackdropId,
      ),
    );
    final uploading = ref.watch(
      appBackdropControllerProvider.select(
        (value) => value.asData?.value.uploading ?? false,
      ),
    );
    final message = ref.watch(
      appBackdropControllerProvider.select(
        (value) => value.asData?.value.message,
      ),
    );
    final failedUploads = ref.watch(
      appBackdropControllerProvider.select(
        (value) =>
            value.asData?.value.failedUploads ??
            const <BackdropUploadFailure>[],
      ),
    );

    final uploaded = backdrops
        .where((asset) => asset.sourceType == AppBackdropSourceType.server)
        .toList(growable: false);
    final uploadedBytes = uploaded.fold<int>(
      0,
      (sum, asset) => sum + asset.fileSize,
    );
    final filtered = _applyFilter(backdrops);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: _PmGroupLabel(l10n.desktopBackdropLibrary)),
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                uploadedBytes > 0
                    ? '${l10n.portalLocalBackdropCount('${backdrops.length}')} · ${formatFileSize(uploadedBytes)}'
                    : l10n.portalLocalBackdropCount('${backdrops.length}'),
                style: TextStyle(
                  fontSize: AppTypography.labelNano,
                  color: env.inkMuted,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        MobileSegmentedControl<_BackdropCategoryFilter>(
          values: _BackdropCategoryFilter.values,
          selected: _filter,
          labelBuilder:
              (filter) => switch (filter) {
                _BackdropCategoryFilter.all =>
                  l10n.portalLocalBackdropFilterAll,
                _BackdropCategoryFilter.staticImage =>
                  l10n.desktopBackdropFilterStatic,
                _BackdropCategoryFilter.motion =>
                  l10n.desktopBackdropFilterMotion,
                _BackdropCategoryFilter.mine => l10n.desktopBackdropFilterMine,
              },
          onSelected: (value) => setState(() => _filter = value),
        ),
        const SizedBox(height: 12),
        if (message != null) ...[
          Text(
            switch (message) {
              AppBackdropMessage.emptyScan => l10n.portalLocalBackdropEmptyScan,
              AppBackdropMessage.scanFailed =>
                l10n.portalLocalBackdropScanFailed,
              AppBackdropMessage.deleteFailed =>
                l10n.portalLocalBackdropDeleteFailed,
            },
            style: TextStyle(
              fontSize: AppTypography.labelMicro,
              color: env.statusDanger,
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (failedUploads.isNotEmpty) ...[
          Text(
            l10n.portalLocalBackdropUploadFailedNames(
              failedUploads.map((item) => item.title).join(', '),
            ),
            style: TextStyle(
              fontSize: AppTypography.labelMicro,
              color: env.statusDanger,
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (backdrops.isEmpty)
          Text(
            l10n.envSheetEmpty,
            style: TextStyle(
              fontSize: AppTypography.labelSmall,
              color: env.inkMuted,
            ),
          )
        else if (filtered.isEmpty)
          Text(
            l10n.portalLocalBackdropFilterEmpty,
            style: TextStyle(
              fontSize: AppTypography.labelSmall,
              color: env.inkMuted,
            ),
          )
        else
          SizedBox(
            height: 126,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final asset = filtered[index];
                final selected = asset.id == selectedBackdropId;
                return _PmBackdropThumbCard(
                  asset: asset,
                  selected: selected,
                  onSelect:
                      asset.isSelectable
                          ? () => ref
                              .read(appBackdropControllerProvider.notifier)
                              .selectBackdrop(asset.id)
                          : null,
                  onDelete:
                      asset.sourceType == AppBackdropSourceType.server
                          ? () => unawaited(_confirmDelete(asset))
                          : null,
                );
              },
            ),
          ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _PmSecondaryButton(
                label:
                    uploading
                        ? l10n.portalLocalBackdropUploading
                        : l10n.portalLocalBackdropAddFiles,
                onPressed:
                    uploading
                        ? null
                        : () =>
                            ref
                                .read(appBackdropControllerProvider.notifier)
                                .addBackdropFiles(),
              ),
            ),
            if (uploaded.isNotEmpty) ...[
              const SizedBox(width: 10),
              Expanded(
                child: TextButton(
                  onPressed: () => unawaited(_confirmClearAll(uploaded.length)),
                  style: TextButton.styleFrom(
                    foregroundColor: env.statusDanger,
                    minimumSize: const Size.fromHeight(44),
                    side: BorderSide(
                      color: env.statusDanger.withValues(alpha: 0.28),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  child: Text(
                    l10n.portalLocalBackdropClearAll,
                    style: const TextStyle(
                      fontSize: AppTypography.labelSmall,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _PmBackdropThumbCard extends StatelessWidget {
  const _PmBackdropThumbCard({
    required this.asset,
    required this.selected,
    required this.onSelect,
    this.onDelete,
  });

  final AppBackdropAsset asset;
  final bool selected;
  final VoidCallback? onSelect;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    return Semantics(
      button: true,
      selected: selected,
      label: asset.title,
      child: InkWell(
        onTap: onSelect,
        child: Container(
          width: 150,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? env.accentInk : env.line09,
              width: selected ? 2 : 1,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (asset.sourceType == AppBackdropSourceType.bundled)
                  const BundledWallpaperPoster()
                else
                  AppBackdropImage(
                    url:
                        asset.thumbnailPath?.isNotEmpty == true
                            ? asset.thumbnailPath!
                            : asset.path,
                    cacheKey: 'profile-backdrop:${asset.id}',
                    fit: BoxFit.cover,
                    maxDecodeWidth: 480,
                  ),
                if (selected)
                  Align(
                    alignment: Alignment.topLeft,
                    child: Padding(
                      padding: const EdgeInsets.all(7),
                      child: Icon(
                        Icons.check_circle_rounded,
                        color: env.accent,
                        size: 20,
                      ),
                    ),
                  ),
                if (onDelete != null)
                  Align(
                    alignment: Alignment.topRight,
                    child: IconButton(
                      tooltip: l10n.portalLocalBackdropRemove,
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: Colors.white,
                      ),
                      style: IconButton.styleFrom(
                        backgroundColor: Theme.of(
                          context,
                        ).colorScheme.scrim.withValues(alpha: 0.55),
                        minimumSize: const Size(32, 32),
                        padding: EdgeInsets.zero,
                      ),
                      onPressed: onDelete,
                    ),
                  ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    width: double.infinity,
                    color: Theme.of(
                      context,
                    ).colorScheme.scrim.withValues(alpha: 0.5),
                    padding: const EdgeInsets.all(7),
                    child: Text(
                      asset.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: AppTypography.labelNano,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
