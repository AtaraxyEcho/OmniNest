import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/control_tokens.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/files/application/file_browser_controller.dart';
import 'package:omninest/features/files/application/media_import_file_picker.dart';
import 'package:omninest/features/files/domain/file_node.dart';

part 'mobile_media_import_sheet_sections.dart';

class MobileMediaImportSelection {
  const MobileMediaImportSelection({
    this.fileNodeIds = const <String>[],
    this.deviceFiles = const <XFile>[],
    this.spaceType = 'PERSONAL',
    this.matchMetadata = true,
  });

  final List<String> fileNodeIds;
  final List<XFile> deviceFiles;
  final String spaceType;
  final bool matchMetadata;
}

typedef MobileImportDevicePicker = Future<List<XFile>> Function();

Future<MobileMediaImportSelection?> showMobileMediaImportSheet(
  BuildContext context, {
  required String subsystemDirectory,
  String? titleOverride,
  required List<String> acceptedExtensions,
  required bool allowSharedSpace,
  required bool showMetadataMatching,
  required MobileImportDevicePicker onChooseDeviceFiles,
}) {
  final ambience = MobileSheetAmbience.capture(context);
  final env = context.env;
  return showMobileModalSheet<MobileMediaImportSelection>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: false,
    backgroundColor: Colors.transparent,
    builder:
        (sheetContext) => ClipRRect(
          borderRadius: mobileSheetBorderRadius(sheetContext),
          child: ColoredBox(
            color: env.sheetSolid,
            child: BackdropVisualScope(
              data: BackdropVisualData.inactive,
              child: MobileSheetSemantics(
                child: ambience.wrap(
                  _MobileMediaImportSheet(
                    subsystemDirectory: subsystemDirectory,
                    titleOverride: titleOverride,
                    acceptedExtensions: acceptedExtensions,
                    allowSharedSpace: allowSharedSpace,
                    showMetadataMatching: showMetadataMatching,
                    onChooseDeviceFiles: onChooseDeviceFiles,
                  ),
                ),
              ),
            ),
          ),
        ),
  );
}

enum _ImportSource { files, device }

class _MobileMediaImportSheet extends ConsumerStatefulWidget {
  const _MobileMediaImportSheet({
    required this.subsystemDirectory,
    this.titleOverride,
    required this.acceptedExtensions,
    required this.allowSharedSpace,
    required this.showMetadataMatching,
    required this.onChooseDeviceFiles,
  });

  final String subsystemDirectory;
  final String? titleOverride;
  final List<String> acceptedExtensions;
  final bool allowSharedSpace;
  final bool showMetadataMatching;
  final MobileImportDevicePicker onChooseDeviceFiles;

  @override
  ConsumerState<_MobileMediaImportSheet> createState() =>
      _MobileMediaImportSheetState();
}

class _MobileMediaImportSheetState
    extends ConsumerState<_MobileMediaImportSheet> {
  static const int _pageSize = 100;

  final ScrollController _listController = ScrollController();
  final TextEditingController _filterController = TextEditingController();
  final Set<String> _selectedFileIds = <String>{};
  final Set<String> _selectedDeviceKeys = <String>{};
  final List<FileNode> _entries = <FileNode>[];
  final List<FileNode> _breadcrumbs = <FileNode>[];
  final List<XFile> _deviceFiles = <XFile>[];
  final List<String> _deviceRejectedNames = <String>[];
  String? _parentId;
  String? _loadError;
  String _filter = '';
  _ImportSource _source = _ImportSource.files;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  bool _matchingMetadata = true;
  bool _choosingDeviceFiles = false;
  bool _sharedSpace = false;
  int _page = 0;
  int _loadGeneration = 0;
  int _unsupportedCount = 0;
  int _emptyCount = 0;
  int _duplicateCount = 0;
  bool _showUnsupported = false;

  @override
  void initState() {
    super.initState();
    _listController.addListener(_onScroll);
    _loadFiles(reset: true);
  }

  @override
  void dispose() {
    _loadGeneration++;
    _listController.dispose();
    _filterController.dispose();
    super.dispose();
  }

  String get _title {
    if (widget.titleOverride != null) return widget.titleOverride!;
    final l10n = AppLocalizations.of(context);
    return switch (widget.subsystemDirectory.toLowerCase()) {
      'movies' => l10n.desktopMediaImportMoviesTitle,
      'photos' => l10n.desktopMediaImportPhotosTitle,
      'music' => l10n.desktopMediaImportMusicTitle,
      'reader' => l10n.desktopMediaImportBooksTitle,
      _ => l10n.importFiles,
    };
  }

  bool _isImportable(FileNode node) {
    if (node.isFolder || node.sizeBytes <= 0 || _isJunk(node.name)) {
      return false;
    }
    final extension = _extension(node.name);
    if (extension.isNotEmpty) {
      return widget.acceptedExtensions.contains(extension);
    }
    final mimeType =
        (node.mimeType ?? '').split(';').first.trim().toLowerCase();
    if (mimeType.isEmpty) return false;
    return switch (widget.subsystemDirectory.toLowerCase()) {
      'media' || 'movies' => mimeType.startsWith('video/'),
      'photos' =>
        mimeType.startsWith('image/') || mimeType.startsWith('video/'),
      'music' => mimeType.startsWith('audio/'),
      'reader' => const <String>{
        'text/plain',
        'application/epub+zip',
        'application/pdf',
        'application/zip',
        'application/x-cbz',
      }.contains(mimeType),
      _ => false,
    };
  }

  List<FileNode> get _visibleEntries {
    final query = _filter.trim().toLowerCase();
    return _entries
        .where((node) {
          if (query.isNotEmpty && !node.name.toLowerCase().contains(query)) {
            return false;
          }
          return node.isFolder || _isImportable(node) || _showUnsupported;
        })
        .toList(growable: false);
  }

  List<XFile> get _selectedDeviceFiles => _deviceFiles
      .where((file) => _selectedDeviceKeys.contains(_deviceKey(file)))
      .toList(growable: false);

  int get _selectionCount =>
      _source == _ImportSource.files
          ? _selectedFileIds.length
          : _selectedDeviceFiles.length;

  void _onScroll() {
    if (_source == _ImportSource.files &&
        _listController.hasClients &&
        _listController.position.extentAfter < 120) {
      unawaited(_loadFiles());
    }
  }

  Future<void> _loadFiles({bool reset = false}) async {
    if (!reset && (_loading || _loadingMore || !_hasMore)) return;
    final generation = ++_loadGeneration;
    final requestedPage = reset ? 0 : _page + 1;
    final requestedParent = _parentId;
    setState(() {
      _loadError = null;
      if (reset) {
        _entries.clear();
        _page = 0;
        _hasMore = true;
      }
      _loading = reset;
      _loadingMore = !reset;
    });
    try {
      final result = await ref
          .read(fileBrowserControllerProvider.notifier)
          .listFolderOptionsPage(
            requestedParent,
            page: requestedPage,
            size: _pageSize,
          );
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        final knownIds = _entries.map((node) => node.id).toSet();
        _entries.addAll(
          result.items.where((node) => !knownIds.contains(node.id)),
        );
        _page = result.page;
        _hasMore = result.hasNextPage;
        _loading = false;
        _loadingMore = false;
      });
    } on Object catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _loadError = userFacingErrorText(
          error,
          l10n: AppLocalizations.of(context),
        );
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  void _enterFolder(FileNode folder) {
    setState(() {
      _breadcrumbs.add(folder);
      _parentId = folder.id;
      _selectedFileIds.clear();
      if (_listController.hasClients) _listController.jumpTo(0);
    });
    _loadFiles(reset: true);
  }

  void _goToBreadcrumb(int index) {
    setState(() {
      if (index < 0) {
        _breadcrumbs.clear();
        _parentId = null;
      } else {
        _breadcrumbs.removeRange(index + 1, _breadcrumbs.length);
        _parentId = _breadcrumbs[index].id;
      }
      _selectedFileIds.clear();
      if (_listController.hasClients) _listController.jumpTo(0);
    });
    _loadFiles(reset: true);
  }

  Future<void> _chooseDeviceFiles() async {
    if (_choosingDeviceFiles) return;
    setState(() {
      _choosingDeviceFiles = true;
      _loadError = null;
    });
    try {
      final incoming = await widget.onChooseDeviceFiles();
      if (!mounted || incoming.isEmpty) return;
      final candidates = <XFile>[];
      var unsupported = 0;
      var empty = 0;
      var duplicates = 0;
      final known = _deviceFiles.map(_deviceKey).toSet();
      for (final file in incoming) {
        if (_isJunk(file.name)) continue;
        if (!widget.acceptedExtensions.contains(_extension(file.name))) {
          unsupported++;
          _deviceRejectedNames.add(file.name);
          continue;
        }
        final size = await file.length();
        if (!mounted) return;
        if (size == 0) {
          empty++;
          _deviceRejectedNames.add(file.name);
          continue;
        }
        if (!known.add(_deviceKey(file))) {
          duplicates++;
          continue;
        }
        candidates.add(file);
      }
      if (!mounted) return;
      setState(() {
        _unsupportedCount += unsupported;
        _emptyCount += empty;
        _duplicateCount += duplicates;
        for (final file in candidates) {
          _deviceFiles.add(file);
          _selectedDeviceKeys.add(_deviceKey(file));
        }
        _source = _ImportSource.device;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = userFacingErrorText(
          error,
          l10n: AppLocalizations.of(context),
        );
      });
    } finally {
      if (mounted) setState(() => _choosingDeviceFiles = false);
    }
  }

  String _deviceKey(XFile file) => file.path.isEmpty ? file.name : file.path;

  bool _isJunk(String name) {
    final lower = name.toLowerCase();
    return name.startsWith('.') ||
        lower == 'thumbs.db' ||
        lower == 'desktop.ini';
  }

  String _extension(String name) {
    final dot = name.lastIndexOf('.');
    if (dot <= 0 || dot == name.length - 1) return '';
    return name.substring(dot + 1).toLowerCase();
  }

  void _toggleAll() {
    setState(() {
      if (_source == _ImportSource.files) {
        final ids =
            _visibleEntries.where(_isImportable).map((node) => node.id).toSet();
        if (ids.isNotEmpty && _selectedFileIds.containsAll(ids)) {
          _selectedFileIds.removeAll(ids);
        } else {
          _selectedFileIds.addAll(ids);
        }
      } else {
        final keys = _deviceFiles.map(_deviceKey).toSet();
        if (keys.isNotEmpty && _selectedDeviceKeys.containsAll(keys)) {
          _selectedDeviceKeys.removeAll(keys);
        } else {
          _selectedDeviceKeys.addAll(keys);
        }
      }
    });
  }

  void updateViewState(VoidCallback update) => setState(update);

  void _complete() {
    Navigator.of(context).pop(
      MobileMediaImportSelection(
        fileNodeIds:
            _source == _ImportSource.files
                ? _selectedFileIds.toList(growable: false)
                : const <String>[],
        deviceFiles:
            _source == _ImportSource.device
                ? _selectedDeviceFiles
                : const <XFile>[],
        spaceType: _sharedSpace ? 'SHARED' : 'PERSONAL',
        matchMetadata: _matchingMetadata,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final entries = _visibleEntries;
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    final viewportHeight = MediaQuery.sizeOf(context).height;
    // 软键盘弹起时收缩抽屉最大高度并避让底部输入法高度，保证筛选框与底部取消/导入钮不被遮挡。
    final availableHeight = (viewportHeight - viewInsetsBottom - 24.0).clamp(
      240.0,
      viewportHeight,
    );
    final maxHeight =
        (viewportHeight * 0.84).clamp(240.0, availableHeight).toDouble();
    final isDevice = _source == _ImportSource.device;
    return Padding(
      padding: EdgeInsets.only(bottom: viewInsetsBottom),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: isDevice || viewInsetsBottom > 0 ? 0 : maxHeight,
            maxHeight: maxHeight,
          ),
          child: Column(
            mainAxisSize: isDevice ? MainAxisSize.min : MainAxisSize.max,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const MobileSheetDragHandle(
                topMargin: AppControlTokens.gapMd,
                bottomMargin: AppControlTokens.gapMd,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  MobileLayoutTokens.horizontalPadding,
                  0,
                  MobileLayoutTokens.sheetHorizontalPadding,
                  MobileLayoutTokens.itemGap,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.filesImport.toUpperCase(),
                            style: TextStyle(
                              color: env.inkMuted,
                              fontSize: AppTypography.labelNano,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.5,
                            ),
                          ),
                          const SizedBox(height: AppControlTokens.gapXs),
                          Text(
                            _title,
                            style: TextStyle(
                              color: env.ink,
                              fontFamily: AppTypography.serifFamily,
                              fontFamilyFallback:
                                  AppTypography.serifFamilyFallback,
                              fontSize: AppTypography.headlineSmall,
                              height: 1.15,
                            ),
                          ),
                        ],
                      ),
                    ),
                    MobileGlassIconButton(
                      vector: OmniIcons.close,
                      tooltip: l10n.coreClose,
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ],
                ),
              ),
              if (widget.allowSharedSpace)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    MobileLayoutTokens.horizontalPadding,
                    0,
                    MobileLayoutTokens.horizontalPadding,
                    MobileLayoutTokens.itemGap,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.desktopMediaImportImportTo,
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                      const SizedBox(height: AppControlTokens.gapSm),
                      MobileSegmentedControl<bool>(
                        values: const <bool>[false, true],
                        selected: _sharedSpace,
                        expand: true,
                        labelBuilder:
                            (shared) =>
                                shared
                                    ? l10n.importToSharedSpace
                                    : l10n.importToPersonalSpace,
                        onSelected:
                            (value) => setState(() => _sharedSpace = value),
                      ),
                    ],
                  ),
                ),
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: MobileLayoutTokens.horizontalPadding,
                ),
                child: MobileSegmentedControl<_ImportSource>(
                  values: const <_ImportSource>[
                    _ImportSource.files,
                    _ImportSource.device,
                  ],
                  selected: _source,
                  expand: true,
                  labelBuilder:
                      (source) =>
                          source == _ImportSource.files
                              ? l10n.desktopMediaImportFromFiles
                              : l10n.desktopMediaImportFromDevice,
                  onSelected: (value) => setState(() => _source = value),
                ),
              ),
              if (_source == _ImportSource.files) ...[
                _buildBreadcrumbs(context),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    MobileLayoutTokens.horizontalPadding,
                    AppControlTokens.gapXs,
                    MobileLayoutTokens.horizontalPadding,
                    AppControlTokens.gapSm,
                  ),
                  child: TextField(
                    controller: _filterController,
                    onChanged: (value) => setState(() => _filter = value),
                    cursorColor: env.accentInk,
                    style: TextStyle(color: env.ink),
                    decoration: InputDecoration(
                      hintText: l10n.desktopMediaImportFilter,
                      hintStyle: TextStyle(color: env.inkMuted),
                      filled: true,
                      fillColor: env.surfaceTint,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: env.line12),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: env.line12),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: env.accentInk,
                          width: 1.5,
                        ),
                      ),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        color: env.inkMuted,
                      ),
                      suffixIcon:
                          _filter.isEmpty
                              ? null
                              : IconButton(
                                onPressed: () {
                                  _filterController.clear();
                                  setState(() => _filter = '');
                                },
                                icon: Icon(
                                  Icons.close_rounded,
                                  color: env.inkMuted,
                                ),
                              ),
                    ),
                  ),
                ),
                _buildSelectionTools(context, entries),
                Expanded(child: _buildFilesList(context, entries)),
              ] else ...[
                _buildDeviceTools(context),
                Flexible(fit: FlexFit.loose, child: _buildDeviceList(context)),
              ],
              if (widget.showMetadataMatching)
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: MobileLayoutTokens.horizontalPadding,
                    vertical: 8,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: env.surfaceTint,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: env.line09),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.desktopMediaImportMatchMetadata,
                            style: TextStyle(
                              fontSize: AppTypography.bodyMedium,
                              fontWeight: FontWeight.w500,
                              color: env.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        MobileEnvSwitch(
                          value: _matchingMetadata,
                          onChanged:
                              (value) =>
                                  setState(() => _matchingMetadata = value),
                        ),
                      ],
                    ),
                  ),
                ),
              if (_unsupportedCount > 0 ||
                  _emptyCount > 0 ||
                  _duplicateCount > 0)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    MobileLayoutTokens.horizontalPadding,
                    0,
                    MobileLayoutTokens.horizontalPadding,
                    AppControlTokens.gapSm,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_unsupportedCount > 0)
                        Text(
                          l10n.desktopMediaImportFilteredItems(
                            _unsupportedCount,
                          ),
                          style: Theme.of(
                            context,
                          ).textTheme.bodySmall?.copyWith(color: env.inkMuted),
                        ),
                      if (_emptyCount > 0)
                        Text(
                          '${l10n.desktopMediaImportEmptyFile} · $_emptyCount',
                          style: Theme.of(
                            context,
                          ).textTheme.bodySmall?.copyWith(color: env.inkMuted),
                        ),
                      if (_duplicateCount > 0)
                        Text(
                          l10n.desktopMediaImportSkippedDuplicates(
                            _duplicateCount,
                          ),
                          style: Theme.of(
                            context,
                          ).textTheme.bodySmall?.copyWith(color: env.inkMuted),
                        ),
                      if (_deviceRejectedNames.isNotEmpty)
                        Text(
                          _deviceRejectedNames.take(3).join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(
                            context,
                          ).textTheme.bodySmall?.copyWith(color: env.inkMuted),
                        ),
                    ],
                  ),
                ),
              if (_loadError != null)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    MobileLayoutTokens.horizontalPadding,
                    0,
                    MobileLayoutTokens.horizontalPadding,
                    AppControlTokens.gapSm,
                  ),
                  child: Text(
                    _loadError!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  MobileLayoutTokens.horizontalPadding,
                  AppControlTokens.fieldVerticalPadding,
                  MobileLayoutTokens.horizontalPadding,
                  AppControlTokens.gapLg,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: MobilePressable(
                        semanticLabel: l10n.coreCancel,
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          height: 48,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: env.surfaceTint,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: env.line10),
                          ),
                          child: Text(
                            l10n.coreCancel,
                            style: TextStyle(
                              color: env.ink,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: MobilePressable(
                        semanticLabel: '${l10n.importFiles} ($_selectionCount)',
                        onTap: _selectionCount == 0 ? null : _complete,
                        child: Opacity(
                          opacity: _selectionCount == 0 ? 0.45 : 1.0,
                          alwaysIncludeSemantics: true,
                          child: Container(
                            height: 48,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: env.accent,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              '${l10n.importFiles} ($_selectionCount)',
                              style: TextStyle(
                                color: env.onAccent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
