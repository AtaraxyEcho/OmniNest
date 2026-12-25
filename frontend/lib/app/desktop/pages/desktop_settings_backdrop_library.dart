part of 'desktop_settings_page.dart';

/// 设置页「Backdrop library」卡与素材瓦片。
///
/// 与取景框、展示方式卡分文件，是为了把「素材集合 → 网格」的重建粒度
/// 单独拎出来：拖动暗化/模糊滑杆只改 settings，这里的 Record 比对相等，
/// 整片网格（含每张瓦片里的预览图）因此不会被拖进每帧重建。
enum _BackdropFilterKind { all, still, motion, mine }

class _BackdropLibraryCard extends ConsumerStatefulWidget {
  const _BackdropLibraryCard();

  @override
  ConsumerState<_BackdropLibraryCard> createState() =>
      _BackdropLibraryCardState();
}

class _BackdropLibraryCardState extends ConsumerState<_BackdropLibraryCard> {
  _BackdropFilterKind _filter = _BackdropFilterKind.all;

  static const double _quotaBytes = 1024 * 1024 * 1024;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final notifier = ref.read(appBackdropControllerProvider.notifier);
    // `AppBackdropState` 没有重写 `operator ==`，直接 `.select` 整个 state
    // 等于没有隔离；改用逐字段结构相等的 Dart Record，只挑影响网格的字段。
    final library = ref.watch(
      appBackdropControllerProvider.select((async) {
        final value = async.value;
        return (
          backdrops: value?.backdrops,
          selectedId: value?.selectedBackdropId,
          uploading: value?.uploading ?? false,
        );
      }),
    );
    final assets = library.backdrops;
    if (assets == null) {
      return const SizedBox.shrink();
    }

    bool isMine(AppBackdropAsset asset) =>
        asset.sourceType != AppBackdropSourceType.bundled;
    bool isStill(AppBackdropAsset asset) =>
        asset.mediaType == AppBackdropMediaType.image;

    final items = assets
        .where((asset) {
          return switch (_filter) {
            _BackdropFilterKind.all => true,
            _BackdropFilterKind.still => isStill(asset),
            _BackdropFilterKind.motion => !isStill(asset),
            _BackdropFilterKind.mine => isMine(asset),
          };
        })
        .toList(growable: false);
    final mine = assets.where(isMine).toList(growable: false);
    final used = assets.fold<int>(0, (sum, asset) => sum + asset.fileSize);
    final pct = used <= 0 ? 0.0 : (used / _quotaBytes).clamp(0.0, 1.0);

    return DesktopCard(
      title: l10n.desktopBackdropLibrary,
      action: DesktopButton(
        label: l10n.portalLocalBackdropAddFiles,
        icon: DesktopIcons.upload,
        variant: DesktopButtonVariant.primary,
        busy: library.uploading,
        onPressed: () => unawaited(notifier.addBackdropFiles()),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              l10n.desktopBackdropLibraryDesc,
              style: DesktopType.caption(skin.text3),
            ),
          ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              DesktopSeg<_BackdropFilterKind>(
                options: _BackdropFilterKind.values,
                value: _filter,
                small: true,
                labelOf:
                    (value) => switch (value) {
                      _BackdropFilterKind.all =>
                        l10n.portalLocalBackdropFilterAll,
                      _BackdropFilterKind.still =>
                        l10n.desktopBackdropFilterStatic,
                      _BackdropFilterKind.motion =>
                        l10n.desktopBackdropFilterMotion,
                      _BackdropFilterKind.mine =>
                        l10n.desktopBackdropFilterMine,
                    },
                onChanged: (value) => setState(() => _filter = value),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(width: 120, child: DesktopProgress(fraction: pct)),
                  const SizedBox(width: 10),
                  Text(
                    l10n.desktopBackdropQuotaUsed(formatFileSize(used), '1 GB'),
                    style: DesktopType.caption(skin.text3),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          _BackdropGridDropZone(
            busy: library.uploading,
            onFilesDropped: notifier.addDroppedBackdropFiles,
            child: LayoutBuilder(
              builder: (context, constraints) {
                const gap = 12.0;
                final columns = ((constraints.maxWidth + gap) / (150 + gap))
                    .floor()
                    .clamp(1, 6);
                final tileWidth =
                    (constraints.maxWidth - gap * (columns - 1)) / columns;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    SizedBox(
                      width: tileWidth,
                      child: _BackdropAddTile(
                        label: l10n.portalLocalBackdropDropHint,
                        busy: library.uploading,
                        onTap: () => unawaited(notifier.addBackdropFiles()),
                        onFilesDropped: notifier.addDroppedBackdropFiles,
                      ),
                    ),
                    for (final asset in items)
                      SizedBox(
                        width: tileWidth,
                        child: _BackdropTile(
                          asset: asset,
                          selected: library.selectedId == asset.id,
                          removable: isMine(asset),
                          onSelect:
                              () =>
                                  unawaited(notifier.selectBackdrop(asset.id)),
                          onPreview:
                              () => _openPreview(
                                context,
                                asset,
                                selected: library.selectedId == asset.id,
                                onUse:
                                    () => unawaited(
                                      notifier.selectBackdrop(asset.id),
                                    ),
                              ),
                          onRemove: () => _confirmRemove(context, asset.id),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Text(
                _filter == _BackdropFilterKind.mine
                    ? l10n.desktopBackdropNoUploads
                    : l10n.portalLocalBackdropFilterEmpty,
                style: DesktopType.caption(skin.text3),
              ),
            ),
          if (mine.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Row(
                children: [
                  Text(
                    l10n.portalLocalBackdropCount(mine.length),
                    style: DesktopType.caption(skin.text3),
                  ),
                  const Spacer(),
                  DesktopButton(
                    label: l10n.desktopBackdropClearUploads,
                    onPressed: () => _confirmClear(context, ref, mine.length),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _openPreview(
    BuildContext context,
    AppBackdropAsset asset, {
    required bool selected,
    required VoidCallback onUse,
  }) async {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final meta = [
      _kindLabel(l10n, asset),
      if (asset.sourceType == AppBackdropSourceType.bundled)
        l10n.desktopBackdropBuiltin
      else if (asset.fileSize > 0)
        formatFileSize(asset.fileSize),
    ].join(' · ');
    await showDesktopDialog<void>(
      context,
      builder:
          (dialogContext) => DesktopDialog(
            width: 740,
            eyebrow: meta,
            title: asset.title,
            content: ClipRRect(
              borderRadius: BorderRadius.circular(DesktopMetrics.radiusPop),
              child: AspectRatio(
                aspectRatio: 16 / 10,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: skin.bg,
                    border: Border.all(color: skin.line2),
                  ),
                  child: BackdropTilePreview(
                    backdrop: asset,
                    maxDecodeWidth: 1920,
                  ),
                ),
              ),
            ),
            actions: [
              DesktopButton(
                label: l10n.coreClose,
                variant: DesktopButtonVariant.ghost,
                onPressed: () => closeDesktopModal(dialogContext),
              ),
              if (!selected)
                DesktopButton(
                  label: l10n.desktopBackdropUseAsBackdrop,
                  icon: DesktopIcons.check,
                  variant: DesktopButtonVariant.primary,
                  onPressed: () {
                    onUse();
                    closeDesktopModal(dialogContext);
                  },
                ),
            ],
          ),
    );
  }

  Future<void> _confirmRemove(BuildContext context, String assetId) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDesktopConfirm(
      context,
      title: l10n.portalLocalBackdropRemoveConfirmTitle,
      message: l10n.portalLocalBackdropRemoveConfirmMessage,
      confirmLabel: l10n.portalLocalBackdropRemove,
      cancelLabel: l10n.desktopCancel,
      destructive: true,
    );
    if (!mounted || confirmed != true) {
      return;
    }
    await ref
        .read(appBackdropControllerProvider.notifier)
        .removeBackdrop(assetId);
  }

  Future<void> _confirmClear(
    BuildContext context,
    WidgetRef ref,
    int count,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDesktopDialog<bool>(
      context,
      builder:
          (dialogContext) => DesktopDialog(
            title: l10n.desktopBackdropClearUploads,
            content: Text(
              l10n.desktopBackdropClearUploadsBody(count),
              style: DesktopType.body(DesktopSkin.of(dialogContext).text2),
            ),
            actions: [
              DesktopButton(
                label: l10n.desktopCancel,
                onPressed: () => closeDesktopModal(dialogContext, false),
              ),
              DesktopButton(
                label: l10n.desktopBackdropClearUploads,
                variant: DesktopButtonVariant.danger,
                onPressed: () => closeDesktopModal(dialogContext, true),
              ),
            ],
          ),
    );
    if (!context.mounted || confirmed != true) {
      return;
    }
    await ref.read(appBackdropControllerProvider.notifier).clearBackdrops();
  }
}

class _BackdropAddTile extends StatefulWidget {
  const _BackdropAddTile({
    required this.label,
    required this.busy,
    required this.onTap,
    required this.onFilesDropped,
  });

  final String label;
  final bool busy;
  final VoidCallback onTap;
  final Future<void> Function(List<XFile> files) onFilesDropped;

  @override
  State<_BackdropAddTile> createState() => _BackdropAddTileState();
}

class _BackdropAddTileState extends State<_BackdropAddTile> {
  bool _dragging = false;

  void _setDragging(bool value) {
    if (!mounted || _dragging == value) {
      return;
    }
    setState(() => _dragging = value);
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final content = AspectRatio(
      aspectRatio: 16 / 10,
      child: DesktopHover(
        builder: (context, hovered) {
          final active = hovered || _dragging;
          return GestureDetector(
            onTap: widget.busy ? null : widget.onTap,
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(DesktopMetrics.radius),
                border: Border.all(
                  color: active ? skin.accent : skin.line2,
                  width: 1.5,
                ),
                color: active ? skin.raise : Colors.transparent,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    DesktopIcons.plus,
                    size: 22,
                    color: active ? skin.accent : skin.text3,
                  ),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      widget.label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.micro(
                        active ? skin.accent : skin.text3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (isWebPlatform) {
      return BrowserFileDropTarget(
        enabled: !widget.busy,
        onFilesDropped: widget.onFilesDropped,
        onDragChanged: _setDragging,
        child: content,
      );
    }
    return DropTarget(
      enable: !widget.busy,
      onDragEntered: (_) => _setDragging(true),
      onDragExited: (_) => _setDragging(false),
      onDragDone: (details) {
        _setDragging(false);
        final files = details.files
            .whereType<DropItemFile>()
            .cast<XFile>()
            .toList(growable: false);
        if (files.isNotEmpty) {
          unawaited(widget.onFilesDropped(files));
        }
      },
      child: content,
    );
  }
}

class _BackdropGridDropZone extends StatefulWidget {
  const _BackdropGridDropZone({
    required this.busy,
    required this.onFilesDropped,
    required this.child,
  });

  final bool busy;
  final Future<void> Function(List<XFile> files) onFilesDropped;
  final Widget child;

  @override
  State<_BackdropGridDropZone> createState() => _BackdropGridDropZoneState();
}

class _BackdropGridDropZoneState extends State<_BackdropGridDropZone> {
  bool _dragging = false;

  void _setDragging(bool value) {
    if (!mounted || _dragging == value) return;
    setState(() => _dragging = value);
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final framed = AnimatedContainer(
      duration: DesktopMotion.of(context, DesktopMotion.fast),
      padding: _dragging ? const EdgeInsets.all(6) : EdgeInsets.zero,
      decoration:
          _dragging
              ? BoxDecoration(
                borderRadius: BorderRadius.circular(DesktopMetrics.radiusCard),
                border: Border.all(color: skin.accent, width: 1.5),
                color: skin.accentWash(0.08),
              )
              : null,
      child: widget.child,
    );
    if (isWebPlatform) {
      return BrowserFileDropTarget(
        enabled: !widget.busy,
        onFilesDropped: widget.onFilesDropped,
        onDragChanged: _setDragging,
        child: framed,
      );
    }
    return DropTarget(
      enable: !widget.busy,
      onDragEntered: (_) => _setDragging(true),
      onDragExited: (_) => _setDragging(false),
      onDragDone: (details) {
        _setDragging(false);
        final files = details.files
            .whereType<DropItemFile>()
            .cast<XFile>()
            .toList(growable: false);
        if (files.isNotEmpty) {
          unawaited(widget.onFilesDropped(files));
        }
      },
      child: framed,
    );
  }
}

class _BackdropTile extends StatelessWidget {
  const _BackdropTile({
    required this.asset,
    required this.selected,
    required this.removable,
    required this.onSelect,
    required this.onPreview,
    required this.onRemove,
  });

  final AppBackdropAsset asset;
  final bool selected;
  final bool removable;
  final VoidCallback onSelect;
  final VoidCallback onPreview;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final isMotion = asset.mediaType != AppBackdropMediaType.image;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 16 / 10,
          child: DesktopHover(
            builder:
                (context, hovered) => GestureDetector(
                  onTap: onSelect,
                  onDoubleTap: onPreview,
                  behavior: HitTestBehavior.opaque,
                  child: AnimatedContainer(
                    duration: DesktopMotion.of(context, DesktopMotion.fast),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(
                        DesktopMetrics.radius,
                      ),
                      border: Border.all(
                        color: selected ? skin.accent : Colors.transparent,
                        width: 2,
                      ),
                      boxShadow:
                          selected
                              ? [
                                BoxShadow(
                                  color: skin.accent.withValues(alpha: 0.22),
                                  blurRadius: 0,
                                  spreadRadius: 3,
                                ),
                              ]
                              : null,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(
                        DesktopMetrics.radius - 2,
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          BackdropTilePreview(backdrop: asset),
                          // 类型角标（样例 `.bd-kind`）：动态壁纸带播放图标。
                          Positioned(
                            left: 6,
                            top: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(
                                  DesktopMetrics.radiusPill,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (isMotion) ...[
                                    const Icon(
                                      DesktopIcons.play,
                                      size: 11,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(width: 2),
                                  ],
                                  Text(
                                    _kindLabel(l10n, asset),
                                    style: DesktopType.micro(Colors.white),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (selected)
                            Positioned(
                              right: 6,
                              bottom: 6,
                              child: Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  color: skin.accent,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  DesktopIcons.check,
                                  size: 13,
                                  color: skin.accentInk,
                                ),
                              ),
                            ),
                          Positioned(
                            right: 6,
                            top: 6,
                            child: IgnorePointer(
                              ignoring: !hovered && !removable,
                              child: AnimatedOpacity(
                                duration: DesktopMotion.of(
                                  context,
                                  DesktopMotion.fast,
                                ),
                                alwaysIncludeSemantics: true,
                                opacity:
                                    hovered
                                        ? 1.0
                                        : removable
                                        ? 0.72
                                        : 0.0,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _BackdropOverlayIcon(
                                      icon: DesktopIcons.eye,
                                      tooltip: l10n.desktopBackdropPreview,
                                      onPressed: onPreview,
                                    ),
                                    if (removable) ...[
                                      const SizedBox(width: 4),
                                      _BackdropOverlayIcon(
                                        icon: DesktopIcons.trash,
                                        tooltip: l10n.portalLocalBackdropRemove,
                                        onPressed: onRemove,
                                      ),
                                    ],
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
        ),
        const SizedBox(height: 6),
        Text(
          asset.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: DesktopType.caption(skin.text2),
        ),
      ],
    );
  }
}

class _BackdropOverlayIcon extends StatelessWidget {
  const _BackdropOverlayIcon({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.62),
        shape: BoxShape.circle,
      ),
      child: DesktopIconButton(
        icon: icon,
        size: 24,
        iconSize: 13,
        color: Colors.white,
        tooltip: tooltip,
        onPressed: onPressed,
      ),
    );
  }
}
