part of 'mobile_media_import_sheet.dart';

extension _MobileMediaImportSheetSections on _MobileMediaImportSheetState {
  Widget _buildBreadcrumbs(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    return SizedBox(
      height: MobileLayoutTokens.secondaryTargetHeight,
      child: ListView(
        padding: EdgeInsets.symmetric(
          horizontal: MobileLayoutTokens.sheetHorizontalPadding,
        ),
        scrollDirection: Axis.horizontal,
        children: [
          TextButton(
            onPressed: () => _goToBreadcrumb(-1),
            child: Text(l10n.filesRootDirectory),
          ),
          for (var i = 0; i < _breadcrumbs.length; i++) ...[
            Icon(
              Icons.chevron_right_rounded,
              color: env.inkMuted,
              size: AppControlTokens.buttonIconSize,
            ),
            TextButton(
              onPressed: () => _goToBreadcrumb(i),
              child: Text(
                _breadcrumbs[i].name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSelectionTools(BuildContext context, List<FileNode> entries) {
    final l10n = AppLocalizations.of(context);
    final selectable = entries.where(_isImportable).toList();
    final allSelected =
        selectable.isNotEmpty &&
        selectable.every((node) => _selectedFileIds.contains(node.id));
    final hiddenCount =
        _entries.where((node) => !node.isFolder && !_isImportable(node)).length;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        MobileLayoutTokens.horizontalPadding,
        0,
        MobileLayoutTokens.horizontalPadding,
        AppControlTokens.gapXs,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              l10n.desktopMediaImportSupportedWithHidden(
                widget.acceptedExtensions
                    .take(5)
                    .map((extension) => extension.toUpperCase())
                    .join(', '),
                hiddenCount,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
          if (selectable.isNotEmpty)
            TextButton(
              onPressed: _toggleAll,
              child: Text(
                allSelected
                    ? l10n.desktopMediaImportClearSelection
                    : l10n.desktopMediaImportSelectAll,
              ),
            ),
          if (hiddenCount > 0)
            TextButton(
              onPressed:
                  () => updateViewState(
                    () => _showUnsupported = !_showUnsupported,
                  ),
              child: Text(
                _showUnsupported
                    ? l10n.desktopMediaImportImportableOnly
                    : l10n.desktopMediaImportShowAll,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFilesList(BuildContext context, List<FileNode> entries) {
    final l10n = AppLocalizations.of(context);
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_loadError != null && _entries.isEmpty) {
      return Center(
        child: TextButton.icon(
          onPressed: () => _loadFiles(reset: true),
          icon: const Icon(Icons.refresh_rounded),
          label: Text(l10n.coreRetry),
        ),
      );
    }
    if (entries.isEmpty) {
      final env = context.env;
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            decoration: BoxDecoration(
              color: env.surfaceTint,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: env.line09),
            ),
            child: Text(
              _filter.isEmpty
                  ? l10n.desktopMediaImportNoCompatibleFiles
                  : l10n.desktopMediaImportNoMatches,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: AppTypography.bodySmall,
                color: env.inkMuted,
              ),
            ),
          ),
        ),
      );
    }
    final env = context.env;
    return ListView.separated(
      controller: _listController,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      itemCount: entries.length + (_loadingMore ? 1 : 0),
      separatorBuilder:
          (_, _) => Divider(height: 1, indent: 50, color: env.line07),
      itemBuilder: (context, index) {
        if (index >= entries.length) {
          return const Padding(
            padding: EdgeInsets.all(MobileLayoutTokens.sheetHorizontalPadding),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final node = entries[index];
        if (node.isFolder) {
          return InkWell(
            onTap: () => _enterFolder(node),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 11),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: env.folderGlyphBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: OmniIcon(
                      icon: OmniIcons.folder,
                      size: 17,
                      color: env.folderGlyph,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      node.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppTypography.bodyMedium,
                        fontWeight: FontWeight.w500,
                        color: env.ink,
                      ),
                    ),
                  ),
                  OmniIcon(
                    icon: OmniIcons.chevron,
                    size: 15,
                    color: env.inkFaint,
                  ),
                ],
              ),
            ),
          );
        }
        final importable = _isImportable(node);
        final selected = importable && _selectedFileIds.contains(node.id);
        return InkWell(
          onTap:
              !importable
                  ? null
                  : () => updateViewState(() {
                    if (selected) {
                      _selectedFileIds.remove(node.id);
                    } else {
                      _selectedFileIds.add(node.id);
                    }
                  }),
          borderRadius: BorderRadius.circular(12),
          child: Opacity(
            opacity: importable ? 1.0 : 0.48,
            alwaysIncludeSemantics: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: env.surfaceTint,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.insert_drive_file_outlined,
                      size: 16,
                      color: importable ? env.ink : env.inkMuted,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          node.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: AppTypography.bodySmall,
                            fontWeight: FontWeight.w500,
                            color: env.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          importable
                              ? _formatSize(node.sizeBytes)
                              : node.sizeBytes == 0
                              ? l10n.desktopMediaImportEmptyFile
                              : l10n.desktopMediaImportUnsupported,
                          style: TextStyle(
                            fontSize: AppTypography.labelMicro,
                            color: env.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  _ImportCircleCheck(selected: selected),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDeviceTools(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        MobileLayoutTokens.horizontalPadding,
        MobileLayoutTokens.itemGap,
        MobileLayoutTokens.horizontalPadding,
        AppControlTokens.gapXs,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _deviceFiles.isEmpty
                  ? l10n.desktopMediaImportNoFiles
                  : '${_selectedDeviceKeys.length} ${l10n.importFiles}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          TextButton(
            onPressed: _choosingDeviceFiles ? null : _chooseDeviceFiles,
            child: Text(l10n.desktopMediaImportChooseFiles),
          ),
        ],
      ),
    );
  }

  Widget _buildDeviceList(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    if (_choosingDeviceFiles && _deviceFiles.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_deviceFiles.isEmpty) {
      // 原型 Import.tsx `.imp-drop`：可点虚线感上传卡片。
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: InkWell(
            onTap: _choosingDeviceFiles ? null : _chooseDeviceFiles,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
              decoration: BoxDecoration(
                color: env.surfaceTint,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: env.line25, width: 1.2),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: env.accent.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: OmniIcon(
                      icon: OmniIcons.upload,
                      size: 22,
                      color: env.accentInk,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.desktopMediaImportChooseFiles,
                    style: TextStyle(
                      fontSize: AppTypography.bodyMedium,
                      fontWeight: FontWeight.w600,
                      color: env.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.desktopMediaImportNoFiles,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: AppTypography.labelSmall,
                      color: env.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final allSelected = _selectedDeviceKeys.length == _deviceFiles.length;
    return Column(
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: _toggleAll,
            child: Text(
              allSelected
                  ? l10n.desktopMediaImportClearSelection
                  : l10n.desktopMediaImportSelectAll,
            ),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            itemCount: _deviceFiles.length,
            separatorBuilder:
                (_, _) => Divider(height: 1, indent: 50, color: env.line07),
            itemBuilder: (context, index) {
              final file = _deviceFiles[index];
              final key = _deviceKey(file);
              final selected = _selectedDeviceKeys.contains(key);
              return InkWell(
                onTap:
                    () => updateViewState(() {
                      if (selected) {
                        _selectedDeviceKeys.remove(key);
                      } else {
                        _selectedDeviceKeys.add(key);
                      }
                    }),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 11,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: env.surfaceTint,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.insert_drive_file_outlined,
                          size: 16,
                          color: env.ink,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          file.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: AppTypography.bodySmall,
                            fontWeight: FontWeight.w500,
                            color: env.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      _ImportCircleCheck(selected: selected),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class _ImportCircleCheck extends StatelessWidget {
  const _ImportCircleCheck({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return AnimatedContainer(
      duration: MotionToken.reduced(context, MotionToken.fast),
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? env.accent : Colors.transparent,
        border: Border.all(
          color: selected ? env.accent : env.line25,
          width: 1.5,
        ),
      ),
      alignment: Alignment.center,
      child:
          selected
              ? OmniIcon(icon: OmniIcons.check, size: 13, color: env.onAccent)
              : null,
    );
  }
}
