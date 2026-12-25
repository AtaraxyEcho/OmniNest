part of 'desktop_files_page.dart';

/// 分享链接列表（我的分享 / 链接管理共用一份）。
class _SharesSection extends StatelessWidget {
  const _SharesSection({
    required this.state,
    required this.controller,
    required this.onCopy,
  });

  final FileBrowserState? state;
  final FileBrowserController controller;
  final ValueChanged<FileShareLink> onCopy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final links = <FileShareLink>[];
    final seen = <String>{};
    for (final link in [...?state?.myShares, ...?state?.shareLinks]) {
      if (seen.add(link.id)) {
        links.add(link);
      }
    }
    if (links.isEmpty) {
      return SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: DesktopEmpty(
            icon: DesktopIcons.link,
            message: l10n.filesSharesEmptyMessage,
            actionLabel: null,
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final showMetaCols = constraints.maxWidth >= 720;
        final compactActions = constraints.maxWidth < 580;
        return ListView.builder(
          itemCount: links.length,
          itemBuilder: (context, i) {
            final link = links[i];
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: skin.raise,
                borderRadius: BorderRadius.circular(DesktopMetrics.radiusSmall),
                border: Border.all(color: skin.line),
              ),
              child: Row(
                children: [
                  Icon(DesktopIcons.link, size: 15, color: skin.accent),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 4,
                    child: Text(
                      link.resourceName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.rowTitle(skin.text),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      link.shareCode.isEmpty ? '—' : link.shareCode,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.mono(skin.text3),
                    ),
                  ),
                  if (showMetaCols) ...[
                    SizedBox(
                      width: 96,
                      child: Text(
                        l10n.desktopFilesShareVisits(link.accessCount),
                        style: DesktopType.caption(skin.text3),
                      ),
                    ),
                    SizedBox(
                      width: 104,
                      child: Text(
                        _formatDate(link.expiresAt),
                        style: DesktopType.numeric(skin.text3),
                      ),
                    ),
                  ],
                  if (compactActions) ...[
                    DesktopIconButton(
                      icon: DesktopIcons.copy,
                      size: 28,
                      iconSize: 14,
                      tooltip: l10n.filesCopyLink,
                      onPressed:
                          link.shareCode.isEmpty ? null : () => onCopy(link),
                    ),
                    const SizedBox(width: 4),
                    DesktopIconButton(
                      icon: DesktopIcons.close,
                      size: 28,
                      iconSize: 14,
                      tooltip: l10n.desktopFilesRevoke,
                      onPressed: () => unawaited(controller.revokeShare(link)),
                    ),
                  ] else ...[
                    DesktopButton(
                      label: l10n.filesCopyLink,
                      icon: DesktopIcons.copy,
                      variant: DesktopButtonVariant.ghost,
                      onPressed:
                          link.shareCode.isEmpty ? null : () => onCopy(link),
                    ),
                    const SizedBox(width: 6),
                    DesktopButton(
                      label: l10n.desktopFilesRevoke,
                      icon: DesktopIcons.close,
                      variant: DesktopButtonVariant.ghost,
                      onPressed: () => unawaited(controller.revokeShare(link)),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// 别人分享给我的文件（支持选择、单条/批量转存、预览与下载）。
class _WithMeSection extends ConsumerStatefulWidget {
  const _WithMeSection({
    required this.state,
    required this.controller,
    required this.onDownload,
  });

  final FileBrowserState? state;
  final FileBrowserController controller;
  final ValueChanged<FileNode> onDownload;

  @override
  ConsumerState<_WithMeSection> createState() => _WithMeSectionState();
}

class _WithMeSectionState extends ConsumerState<_WithMeSection> {
  final Set<String> _selectedShareIds = <String>{};

  List<SharedFileItem> get _items =>
      widget.state?.sharedWithMe ?? const <SharedFileItem>[];

  void _openMenu(BuildContext context, SharedFileItem item, Offset position) {
    final l10n = AppLocalizations.of(context);
    ref.read(desktopShellProvider.notifier).openMenu(position, [
      DesktopMenuItem(
        label: l10n.desktopFilesOpen,
        icon: DesktopIcons.eye,
        onPressed:
            () => desktopPush(context, DesktopRoutes.filePreview(item.file.id)),
      ),
      if (!item.file.isFolder)
        DesktopMenuItem(
          label: l10n.filesDownload,
          icon: DesktopIcons.download,
          onPressed: () => widget.onDownload(item.file),
        ),
      if (item.canTransfer)
        DesktopMenuItem(
          label: l10n.filesSaveToMyFiles,
          icon: DesktopIcons.copy,
          onPressed:
              () => unawaited(
                _saveSharedItemToMyFiles(context, widget.controller, item),
              ),
        ),
    ]);
  }

  Future<void> _saveSelectedItems() async {
    final items = _items
        .where(
          (item) =>
              item.canTransfer && _selectedShareIds.contains(item.shareId),
        )
        .toList(growable: false);
    if (items.isEmpty) {
      return;
    }
    await _saveSharedItemsToMyFiles(context, widget.controller, items);
    if (!mounted) {
      return;
    }
    setState(_selectedShareIds.clear);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final items = _items;
    final transferableItems = items
        .where((item) => item.canTransfer)
        .toList(growable: false);
    final selectedItems = transferableItems
        .where((item) => _selectedShareIds.contains(item.shareId))
        .toList(growable: false);
    if (items.isEmpty) {
      return SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: DesktopEmpty(
            icon: DesktopIcons.user,
            message: l10n.filesSharedWithMeEmptyMessage,
            actionLabel: null,
          ),
        ),
      );
    }
    final hasMore = widget.state?.sharedWithMeMeta.hasMore ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (transferableItems.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                _DesktopShareCheckbox(
                  checked: transferableItems.every(
                    (item) => _selectedShareIds.contains(item.shareId),
                  ),
                  onChanged:
                      (checked) => setState(() {
                        _selectedShareIds.clear();
                        if (checked) {
                          _selectedShareIds.addAll(
                            transferableItems.map((item) => item.shareId),
                          );
                        }
                      }),
                ),
                const SizedBox(width: 8),
                Text(
                  l10n.filesSelectAll,
                  style: DesktopType.caption(skin.text2),
                ),
                const SizedBox(width: 12),
                Text(
                  l10n.filesSelectedCount(selectedItems.length),
                  style: DesktopType.caption(skin.text3),
                ),
                const Spacer(),
                DesktopButton(
                  label: l10n.filesSaveToMyFiles,
                  icon: DesktopIcons.copy,
                  variant: DesktopButtonVariant.soft,
                  busy: widget.state?.isBusy ?? false,
                  onPressed:
                      selectedItems.isEmpty
                          ? null
                          : () => unawaited(_saveSelectedItems()),
                ),
              ],
            ),
          ),
        Expanded(
          child: ListView.builder(
            itemCount: items.length + (hasMore ? 1 : 0),
            itemBuilder: (context, i) {
              if (i == items.length) {
                return Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: DesktopButton(
                      label: l10n.desktopFilesLoadMore(
                        items.length,
                        widget.state!.sharedWithMeMeta.totalElements,
                      ),
                      variant: DesktopButtonVariant.ghost,
                      onPressed:
                          () => unawaited(
                            widget.controller.loadMoreSharedWithMe(),
                          ),
                    ),
                  ),
                );
              }
              final item = items[i];
              return DesktopHover(
                builder:
                    (context, hovered) => GestureDetector(
                      onTap:
                          () => desktopPush(
                            context,
                            DesktopRoutes.filePreview(item.file.id),
                          ),
                      onSecondaryTapDown:
                          (details) =>
                              _openMenu(context, item, details.globalPosition),
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        height: 46,
                        margin: const EdgeInsets.only(bottom: 2),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: hovered ? skin.raise : Colors.transparent,
                          borderRadius: BorderRadius.circular(
                            DesktopMetrics.radiusSmall,
                          ),
                        ),
                        child: Row(
                          children: [
                            _DesktopShareCheckbox(
                              checked:
                                  item.canTransfer &&
                                  _selectedShareIds.contains(item.shareId),
                              onChanged:
                                  item.canTransfer
                                      ? (checked) => setState(() {
                                        if (checked) {
                                          _selectedShareIds.add(item.shareId);
                                        } else {
                                          _selectedShareIds.remove(
                                            item.shareId,
                                          );
                                        }
                                      })
                                      : null,
                            ),
                            const SizedBox(width: 10),
                            Icon(
                              _fileIcon(item.file),
                              size: 16,
                              color: skin.text3,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 4,
                              child: Text(
                                item.file.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: DesktopType.rowTitle(skin.text),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(
                                l10n.desktopFilesOwner(item.ownerUserId),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: DesktopType.caption(skin.text3),
                              ),
                            ),
                            SizedBox(
                              width: 104,
                              child: Text(
                                item.file.isFolder
                                    ? '—'
                                    : formatFileSize(item.file.sizeBytes),
                                textAlign: TextAlign.right,
                                style: DesktopType.numeric(skin.text3),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 32,
                              child:
                                  !item.file.isFolder
                                      ? IgnorePointer(
                                        ignoring: !hovered,
                                        child: AnimatedOpacity(
                                          duration: DesktopMotion.of(
                                            context,
                                            DesktopMotion.fast,
                                          ),
                                          opacity: hovered ? 1 : 0,
                                          alwaysIncludeSemantics: true,
                                          child: DesktopIconButton(
                                            icon: DesktopIcons.download,
                                            size: 26,
                                            iconSize: 14,
                                            tooltip: l10n.filesDownload,
                                            onPressed:
                                                () => widget.onDownload(
                                                  item.file,
                                                ),
                                          ),
                                        ),
                                      )
                                      : null,
                            ),
                          ],
                        ),
                      ),
                    ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// 上传队列（服务端会话）：续传入口仍在移动页，这里给进度与清理。
class _UploadQueueSection extends StatelessWidget {
  const _UploadQueueSection({required this.state, required this.controller});

  final FileBrowserState? state;
  final FileBrowserController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final items = state?.uploadQueue ?? const <FileUploadQueueItem>[];
    if (items.isEmpty) {
      return SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: DesktopEmpty(
            icon: DesktopIcons.upload,
            message: l10n.filesUploadQueueEmptyMessage,
            actionLabel: null,
          ),
        ),
      );
    }
    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (context, i) {
        final item = items[i];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              SizedBox(
                width: 260,
                child: Text(
                  item.fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DesktopType.rowTitle(skin.text),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DesktopProgress(
                  fraction:
                      item.totalParts <= 0
                          ? 0
                          : item.uploadedParts / item.totalParts,
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 120,
                child: Text(item.status, style: DesktopType.nano(skin.text3)),
              ),
              DesktopButton(
                label: l10n.filesDelete,
                icon: DesktopIcons.trash,
                variant: DesktopButtonVariant.ghost,
                onPressed:
                    () => unawaited(controller.deleteServerUploadSession(item)),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ImportTasksSection extends StatelessWidget {
  const _ImportTasksSection({required this.state});

  final FileBrowserState? state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final tasks = state?.importTasks ?? const <ImportTask>[];
    if (tasks.isEmpty) {
      return SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: DesktopEmpty(
            icon: DesktopIcons.download,
            message: l10n.filesImportEmptyMessage,
            actionLabel: null,
          ),
        ),
      );
    }
    return ListView.builder(
      itemCount: tasks.length,
      itemBuilder: (context, i) {
        final task = tasks[i];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              Icon(DesktopIcons.download, size: 15, color: skin.text3),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  task.fileName ?? task.sourcePath,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DesktopType.rowTitle(skin.text),
                ),
              ),
              SizedBox(
                width: 120,
                child: Text(task.status, style: DesktopType.nano(skin.text3)),
              ),
              SizedBox(
                width: 96,
                child: Text(
                  formatFileSize(task.transferredBytes),
                  textAlign: TextAlign.right,
                  style: DesktopType.numeric(skin.text3),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 存储统计：总量 + 类型分布。
class _StorageSection extends StatelessWidget {
  const _StorageSection({required this.stats});

  final FileStorageStats? stats;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final value = stats;
    if (value == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: DesktopEmpty(
          icon: DesktopIcons.panel,
          message: l10n.filesStorageEmptyMessage,
          actionLabel: null,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _StorageStat(
                label: l10n.filesCurrentViewTotal,
                value: '${value.totalFiles}',
              ),
            ),
            Expanded(
              child: _StorageStat(
                label: l10n.filesStorageSummaryFolders,
                value: '${value.totalFolders}',
              ),
            ),
            Expanded(
              child: _StorageStat(
                label: l10n.desktopFilesGroupStorage,
                value: formatFileSize(value.usedBytes),
              ),
            ),
            Expanded(
              child: _StorageStat(
                label: l10n.desktopFilesSize,
                value:
                    value.isQuotaUnlimited
                        ? l10n.desktopStorageNoQuota
                        : formatFileSize(value.quotaBytes),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        DesktopProgress(
          fraction:
              value.isQuotaUnlimited || value.quotaBytes <= 0
                  ? 0
                  : (value.usedBytes / value.quotaBytes).clamp(0.0, 1.0),
          label:
              value.isQuotaUnlimited
                  ? '${formatFileSize(value.usedBytes)} · ${l10n.desktopStorageNoQuota}'
                  : l10n.desktopFilesStorageUsed(
                    formatFileSize(value.usedBytes),
                    formatFileSize(value.quotaBytes),
                  ),
          large: true,
        ),
        if (value.typeDistribution.isNotEmpty) ...[
          const SizedBox(height: 18),
          for (final entry in value.typeDistribution)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 120,
                    child: Text(
                      entry.category,
                      style: DesktopType.caption(skin.text2),
                    ),
                  ),
                  Expanded(
                    child: DesktopProgress(
                      fraction:
                          value.usedBytes <= 0
                              ? 0
                              : (entry.sizeBytes / value.usedBytes).clamp(
                                0.0,
                                1.0,
                              ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 90,
                    child: Text(
                      formatFileSize(entry.sizeBytes),
                      textAlign: TextAlign.right,
                      style: DesktopType.numeric(skin.text3),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

class _StorageStat extends StatelessWidget {
  const _StorageStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: DesktopType.caption(skin.text3)),
        const SizedBox(height: 4),
        Text(value, style: DesktopType.statValue(skin.text)),
      ],
    );
  }
}

/// 传输浮层（样例 `.xfers`）：贴在右下角，只列在途任务。
class _TransfersCard extends StatelessWidget {
  const _TransfersCard({required this.state, required this.controller});

  final FileBrowserState state;
  final FileBrowserController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final tasks = state.inlineUploadTasks;
    return SizedBox(
      width: 320,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: skin.pop,
          borderRadius: BorderRadius.circular(DesktopMetrics.radiusLarge),
          border: Border.all(color: skin.line),
          boxShadow: skin.shadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Text(
                  l10n.desktopFilesTransfers,
                  style: DesktopType.bodyStrong(skin.text),
                ),
                const Spacer(),
                Text(
                  l10n.desktopFilesActiveTransfers(
                    tasks.where((task) => task.progress < 1).length,
                  ),
                  style: DesktopType.nano(skin.text3),
                ),
              ],
            ),
            const SizedBox(height: 6),
            for (final task in tasks.take(4))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Icon(DesktopIcons.upload, size: 13, color: skin.text3),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            task.fileName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DesktopType.caption(skin.text2),
                          ),
                          const SizedBox(height: 4),
                          DesktopProgress(fraction: task.progress),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${(task.progress * 100).round()}%',
                      style: DesktopType.nano(skin.text3),
                    ),
                    DesktopIconButton(
                      icon:
                          task.status.toUpperCase() == 'PAUSED'
                              ? DesktopIcons.play
                              : DesktopIcons.pause,
                      size: 24,
                      iconSize: 12,
                      onPressed: () {
                        if (task.status.toUpperCase() == 'PAUSED') {
                          unawaited(controller.resumeLocalUploadTask(task.id));
                        } else {
                          controller.pauseLocalUploadTask(task.id);
                        }
                      },
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DesktopShareCheckbox extends StatelessWidget {
  const _DesktopShareCheckbox({required this.checked, required this.onChanged});

  final bool checked;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final enabled = onChanged != null;
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: enabled ? () => onChanged!(!checked) : null,
        behavior: HitTestBehavior.opaque,
        child: Opacity(
          opacity: enabled ? 1 : 0.4,
          alwaysIncludeSemantics: true,
          child: AnimatedContainer(
            duration: DesktopMotion.of(context, DesktopMotion.fast),
            width: 17,
            height: 17,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: checked ? skin.accent : Colors.transparent,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(
                color: checked ? skin.accent : skin.line2,
                width: 1.4,
              ),
            ),
            child:
                checked
                    ? Icon(DesktopIcons.check, size: 12, color: skin.accentInk)
                    : null,
          ),
        ),
      ),
    );
  }
}
