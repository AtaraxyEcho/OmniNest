part of 'desktop_files_page.dart';

/// 左侧分区轨：顶部固定空间切换 + 中部独立滚动导航与虚拟化目录树 + 底部固定存储卡。
class _FilesRail extends StatefulWidget {
  const _FilesRail({
    required this.state,
    required this.section,
    required this.stats,
    required this.onSection,
    required this.onSharedRoot,
    required this.onSharedRecent,
    required this.onSharedUploadedByMe,
    required this.onSpaceChanged,
    required this.onOpenFolder,
    required this.onMoveFiles,
    this.onNewFolder,
  });

  final FileBrowserState? state;
  final FileManagerSection section;
  final FileStorageStats? stats;
  final ValueChanged<FileManagerSection> onSection;
  final VoidCallback onSharedRoot;
  final VoidCallback onSharedRecent;
  final VoidCallback onSharedUploadedByMe;
  final VoidCallback? onNewFolder;
  final ValueChanged<String> onSpaceChanged;
  final void Function(FileNode folder, List<FileNode> breadcrumbs) onOpenFolder;

  /// 目录树/根条目接收拖放：ids 落到 targetParentId（空串表示根）。
  final Future<void> Function(List<String> ids, String targetParentId)
  onMoveFiles;

  @override
  State<_FilesRail> createState() => _FilesRailState();
}

class _FilesRailState extends State<_FilesRail> {
  final GlobalKey<_FolderTreeState> _folderTreeKey =
      GlobalKey<_FolderTreeState>();

  Future<void> _moveFiles(List<String> ids, String targetParentId) async {
    try {
      await widget.onMoveFiles(ids, targetParentId);
    } on Object catch (error) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        showDesktopToast(
          context,
          errorReason(error, l10n),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.close,
        );
      }
    } finally {
      if (mounted) {
        _folderTreeKey.currentState?.refreshAfterMove();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final state = widget.state;
    final shared = state?.spaceType == 'SHARED';
    final sharedQuickRecent =
        shared &&
        widget.section == FileManagerSection.allFiles &&
        state?.sharedSort == 'updatedAt,desc';
    final sharedQuickUploaded =
        shared &&
        widget.section == FileManagerSection.allFiles &&
        (state?.sharedUploadedByMe ?? false);
    final currentId =
        state != null && state.section == FileManagerSection.allFiles
            ? (shared
                ? state.sharedSpaceBreadcrumbs.isEmpty
                    ? null
                    : state.sharedSpaceBreadcrumbs.last.id
                : state.breadcrumbs.isEmpty
                ? null
                : state.breadcrumbs.last.id)
            : null;
    final canDrop = widget.section == FileManagerSection.allFiles;

    final List<Widget> leadingItems;
    final List<Widget> trailingItems;
    if (!shared) {
      leadingItems = <Widget>[
        _RailGroupLabel(l10n.desktopFilesGroupLibrary),
        _RailItem(
          label: l10n.desktopFilesAll,
          icon: DesktopIcons.folderFilled,
          active:
              widget.section == FileManagerSection.allFiles &&
              currentId == null,
          onTap: () => widget.onSection(FileManagerSection.allFiles),
          onDropFiles: canDrop ? (ids) => _moveFiles(ids, '') : null,
        ),
      ];
      trailingItems = <Widget>[
        _RailItem(
          label: l10n.filesRecent,
          icon: DesktopIcons.clock,
          active: widget.section == FileManagerSection.recent,
          onTap: () => widget.onSection(FileManagerSection.recent),
        ),
        _RailItem(
          label: l10n.filesFavorites,
          icon: DesktopIcons.star,
          count: state?.favoriteFiles.length,
          active: widget.section == FileManagerSection.favorites,
          onTap: () => widget.onSection(FileManagerSection.favorites),
        ),
        _RailGroupLabel(l10n.desktopFilesGroupSharing, gap: true),
        _RailItem(
          label: l10n.desktopFilesSharedByMe,
          icon: DesktopIcons.link,
          count: state?.myShares.length,
          active:
              widget.section == FileManagerSection.myShares ||
              widget.section == FileManagerSection.shareManagement,
          onTap: () => widget.onSection(FileManagerSection.myShares),
        ),
        _RailItem(
          label: l10n.filesSharedWithMe,
          icon: DesktopIcons.user,
          count: state?.sharedWithMe.length,
          active: widget.section == FileManagerSection.sharedWithMe,
          onTap: () => widget.onSection(FileManagerSection.sharedWithMe),
        ),
        _RailGroupLabel(l10n.desktopFilesGroupSources, gap: true),
        _RailItem(
          label: l10n.filesExternalStorage,
          icon: DesktopIcons.server,
          count: state?.externalAccounts.length,
          active: widget.section == FileManagerSection.externalStorage,
          onTap: () => widget.onSection(FileManagerSection.externalStorage),
        ),
        _RailItem(
          label: l10n.filesUploadQueue,
          icon: DesktopIcons.upload,
          count: state?.uploadQueue.length,
          active: widget.section == FileManagerSection.uploadQueue,
          onTap: () => widget.onSection(FileManagerSection.uploadQueue),
        ),
        _RailItem(
          label: l10n.filesImportTasks,
          icon: DesktopIcons.download,
          count: state?.importTasks.length,
          active: widget.section == FileManagerSection.importTasks,
          onTap: () => widget.onSection(FileManagerSection.importTasks),
        ),
        _RailItem(
          label: l10n.filesRecycleBin,
          icon: DesktopIcons.trash,
          count: state?.recycleBin.length,
          active: widget.section == FileManagerSection.recycleBin,
          onTap: () => widget.onSection(FileManagerSection.recycleBin),
        ),
      ];
    } else {
      leadingItems = <Widget>[
        _RailGroupLabel(l10n.desktopFilesSharedFolders),
        _RailItem(
          label: l10n.desktopFilesAllShared,
          icon: DesktopIcons.users,
          active:
              widget.section == FileManagerSection.allFiles &&
              currentId == null &&
              !sharedQuickRecent &&
              !sharedQuickUploaded,
          onTap: widget.onSharedRoot,
          onDropFiles: canDrop ? (ids) => _moveFiles(ids, '') : null,
        ),
      ];
      trailingItems = <Widget>[
        _RailGroupLabel(l10n.desktopFilesQuickViews, gap: true),
        _RailItem(
          label: l10n.desktopFilesRecentlyUpdated,
          icon: DesktopIcons.clock,
          active: sharedQuickRecent,
          onTap: widget.onSharedRecent,
        ),
        _RailItem(
          label: l10n.desktopFilesUploadedByMe,
          icon: DesktopIcons.upload,
          active: sharedQuickUploaded,
          onTap: widget.onSharedUploadedByMe,
        ),
        _RailGroupLabel(l10n.desktopFilesCollaboration, gap: true),
        _RailItem(
          label: l10n.filesSharedWithMe,
          icon: DesktopIcons.user,
          count: state?.sharedWithMe.length,
          active: widget.section == FileManagerSection.sharedWithMe,
          onTap: () => widget.onSection(FileManagerSection.sharedWithMe),
        ),
        _RailItem(
          label: l10n.desktopFilesSharedByMe,
          icon: DesktopIcons.link,
          count: state?.myShares.length,
          active:
              widget.section == FileManagerSection.myShares ||
              widget.section == FileManagerSection.shareManagement,
          onTap: () => widget.onSection(FileManagerSection.myShares),
        ),
        _RailGroupLabel(l10n.desktopFilesManage, gap: true),
        _RailItem(
          label: l10n.filesRecycleBin,
          icon: DesktopIcons.trash,
          count: state?.recycleBin.length,
          active: widget.section == FileManagerSection.recycleBin,
          onTap: () => widget.onSection(FileManagerSection.recycleBin),
        ),
      ];
    }

    final backdropActive = DesktopShellScope.isBackdropActive(context);
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final radius = BorderRadius.circular(_FilesRailGeometry.radius);
    final panel = Container(
      padding: _FilesRailGeometry.padding,
      decoration: skin.cardDecorationFor(
        solid: solidSurface,
        backdropActive: backdropActive,
        borderRadius: radius,
      ),
      child: DesktopSurfaceContext(
        onCardSurface: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _RailSpaceSwitch(shared: shared, onChanged: widget.onSpaceChanged),
            const SizedBox(height: 10),
            Expanded(
              child: _FolderTree(
                key: _folderTreeKey,
                state: state,
                currentId: currentId,
                onOpen: widget.onOpenFolder,
                // 共享空间中的树节点已经处于 allFiles；点击节点只打开它，
                // 不先回根目录，否则两次异步导航会互相覆盖面包屑。
                onSection:
                    shared
                        ? () {}
                        : () => widget.onSection(FileManagerSection.allFiles),
                onMoveFiles: _moveFiles,
                onNewFolder: shared ? widget.onNewFolder : null,
                leadingItems: leadingItems,
                trailingItems: trailingItems,
              ),
            ),
            if (shared && state?.sharedSpaceUsage != null)
              _RailSharedStorageCard(usage: state!.sharedSpaceUsage!)
            else if (widget.stats != null)
              _RailStorageCard(
                stats: widget.stats!,
                onTap: () => widget.onSection(FileManagerSection.storageStats),
              )
            else if (state == null)
              const _RailStorageSkeleton(),
          ],
        ),
      ),
    );
    return backdropActive && !solidSurface
        ? DesktopGlassSurface(
          borderRadius: radius,
          blur: _FilesRailGeometry.blur,
          saturation: _FilesRailGeometry.saturation,
          child: panel,
        )
        : panel;
  }
}

/// 侧栏与主视图之间的可拖拽分隔条（200px–380px，双击重置 244px）。
class _RailResizeHandle extends StatefulWidget {
  const _RailResizeHandle({
    required this.width,
    required this.onChanged,
    required this.onReset,
    this.maxWidth = defaultMaxWidth,
  });

  static const double minWidth = 200.0;
  static const double defaultMaxWidth = 380.0;

  final double width;
  final double maxWidth;
  final ValueChanged<double> onChanged;
  final VoidCallback onReset;

  @override
  State<_RailResizeHandle> createState() => _RailResizeHandleState();
}

class _RailResizeHandleState extends State<_RailResizeHandle> {
  bool _hovered = false;
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final active = _hovered || _dragging;
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onDoubleTap: widget.onReset,
        onHorizontalDragStart: (_) => setState(() => _dragging = true),
        onHorizontalDragEnd: (_) => setState(() => _dragging = false),
        onHorizontalDragCancel: () => setState(() => _dragging = false),
        onHorizontalDragUpdate: (details) {
          final upper = math.max(_RailResizeHandle.minWidth, widget.maxWidth);
          final next = (widget.width + details.delta.dx).clamp(
            _RailResizeHandle.minWidth,
            upper,
          );
          if (next != widget.width) {
            widget.onChanged(next);
          }
        },
        child: SizedBox(
          width: 22,
          child: Center(
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              width: active ? 3 : 1,
              height: active ? 56 : 28,
              decoration: BoxDecoration(
                color:
                    _dragging
                        ? skin.accent
                        : _hovered
                        ? skin.text3.withValues(alpha: 0.55)
                        : Colors.transparent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 轨道几何：逐值取 `desktop.css:446` 与 `polish.css:245`。
abstract final class _FilesRailGeometry {
  static const double radius = DesktopMetrics.radiusCard;
  static const double blur = 20;
  static const double saturation = 1.3;
  static const EdgeInsets padding = EdgeInsets.fromLTRB(10, 14, 10, 14);
  // 最终 polish.css 覆盖：顶层 tree-item 为 38px，tree-row 内节点为 34px。
  static const double navHeight = 38;
  static const double nodeHeight = 34;
  static const double folderIconSize = 15;
}

class _RailGroupLabel extends StatelessWidget {
  const _RailGroupLabel(this.label, {this.gap = false});

  final String label;

  /// 样例 `.fx-tree .eyebrow.gap`：上分隔线 + 14/12 的额外间距。
  final bool gap;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final text = Padding(
      padding: const EdgeInsets.fromLTRB(10, 2, 10, 8),
      child: Text(label.toUpperCase(), style: DesktopType.eyebrow(skin.text3)),
    );
    if (!gap) {
      return text;
    }
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Container(
        padding: const EdgeInsets.only(top: 12),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: skin.line)),
        ),
        child: text,
      ),
    );
  }
}

/// 原型 `.space-switch`：空间切换是文件树的上下文，而不是普通分区。
/// 选中态保留面板底和阴影，避免切换时侧栏整体跳动。
class _RailSpaceSwitch extends StatelessWidget {
  const _RailSpaceSwitch({required this.shared, required this.onChanged});

  final bool shared;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: skin.raise,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: skin.line),
      ),
      child: Row(
        children: [
          Expanded(
            child: _RailSpaceButton(
              label: l10n.importToPersonalSpace,
              icon: DesktopIcons.user,
              selected: !shared,
              onTap: () => onChanged('PERSONAL'),
            ),
          ),
          const SizedBox(width: 3),
          Expanded(
            child: _RailSpaceButton(
              label: l10n.importToSharedSpace,
              icon: DesktopIcons.users,
              selected: shared,
              onTap: () => onChanged('SHARED'),
            ),
          ),
        ],
      ),
    );
  }
}

class _RailSpaceButton extends StatelessWidget {
  const _RailSpaceButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Tooltip(
      message: label,
      child: DesktopHover(
        builder:
            (context, hovered) => GestureDetector(
              onTap: onTap,
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: DesktopMotion.of(context, DesktopMotion.fast),
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color:
                      selected
                          ? (skin.isDark
                              ? DesktopPalette.darkSolidSegThumb
                              : DesktopPalette.lightMatteSegThumb)
                          : hovered
                          ? skin.raise2
                          : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                  border:
                      selected
                          ? Border.all(
                            color:
                                skin.isDark
                                    ? DesktopPalette.darkMatteSegThumbBorder
                                    : DesktopPalette.lightMatteSegThumbBorder,
                          )
                          : null,
                  boxShadow:
                      selected
                          ? [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: skin.isDark ? 0.24 : 0.10,
                              ),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                          ]
                          : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      icon,
                      size: 14,
                      color: selected ? skin.accent : skin.text2,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.caption(
                          selected ? skin.text : skin.text2,
                        ).copyWith(
                          fontWeight: selected ? FontWeight.w600 : null,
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

/// 分区导航行（样例 `.tree-item` 34px，圆角 9，hover `--raise`）。
class _RailItem extends StatefulWidget {
  const _RailItem({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
    this.count,
    this.onDropFiles,
  });

  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;
  final int? count;
  final Future<void> Function(List<String> ids)? onDropFiles;

  @override
  State<_RailItem> createState() => _RailItemState();
}

class _RailItemState extends State<_RailItem> {
  bool _dropping = false;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    Widget row(bool hovered) {
      return GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: DesktopMotion.of(context, DesktopMotion.fast),
          height: _FilesRailGeometry.navHeight,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color:
                _dropping
                    ? skin.accentWash(0.22)
                    : widget.active
                    ? skin.raise2
                    : hovered
                    ? skin.raise
                    : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            border:
                _dropping
                    ? Border.all(
                      color: skin.accent,
                      width: DesktopMetrics.hairlineStrong,
                    )
                    : null,
          ),
          child: Row(
            children: [
              Icon(
                widget.icon,
                size: _FilesRailGeometry.folderIconSize,
                color: widget.active ? skin.accent : skin.text2,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DesktopType.dense(
                    widget.active
                        ? (skin.isDark ? skin.text : skin.accent)
                        : skin.text2,
                  ),
                ),
              ),
              if (widget.count != null && widget.count! > 0)
                Text('${widget.count}', style: DesktopType.numeric(skin.text3)),
            ],
          ),
        ),
      );
    }

    Widget content = DesktopHover(
      builder:
          (context, hovered) => Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: row(hovered),
          ),
    );
    final onDropFiles = widget.onDropFiles;
    if (onDropFiles == null) {
      return content;
    }
    return DragTarget<List<String>>(
      onWillAcceptWithDetails: (details) => details.data.isNotEmpty,
      onAcceptWithDetails: (details) async {
        setState(() => _dropping = false);
        try {
          await onDropFiles(details.data);
        } on Object catch (error) {
          if (!context.mounted) {
            return;
          }
          final l10n = AppLocalizations.of(context);
          showDesktopToast(
            context,
            failureToast(l10n, l10n.filesOpMove, error),
            kind: DesktopToastKind.error,
            icon: DesktopIcons.info,
          );
        }
      },
      onMove: (_) {
        if (!_dropping) {
          setState(() => _dropping = true);
        }
      },
      onLeave: (_) {
        if (_dropping) {
          setState(() => _dropping = false);
        }
      },
      builder: (context, candidate, rejected) => content,
    );
  }
}

/// 展平后的可见树节点，供 `SliverFixedExtentList.builder` 虚拟化渲染。
class _VisibleTreeNode {
  const _VisibleTreeNode({
    required this.folder,
    required this.depth,
    required this.path,
  });

  final FileNode folder;
  final int depth;
  final List<FileNode> path;
}

bool _matchesFileCategory(FileNode node, FileBrowserFileCategory category) {
  if (category == FileBrowserFileCategory.all) return true;
  if (category == FileBrowserFileCategory.folders) return node.isFolder;
  if (node.isFolder) return false;
  final mime = (node.mimeType ?? '').toLowerCase();
  final name = node.name.toLowerCase();
  final dot = name.lastIndexOf('.');
  final ext = dot >= 0 && dot < name.length - 1 ? name.substring(dot + 1) : '';
  bool isImage() =>
      mime.startsWith('image/') ||
      const {
        'jpg',
        'jpeg',
        'png',
        'gif',
        'webp',
        'heic',
        'bmp',
        'svg',
        'avif',
      }.contains(ext);
  bool isVideo() =>
      mime.startsWith('video/') ||
      const {
        'mp4',
        'mkv',
        'mov',
        'avi',
        'webm',
        'flv',
        'm4v',
        'ts',
      }.contains(ext);
  bool isAudio() =>
      mime.startsWith('audio/') ||
      const {
        'mp3',
        'flac',
        'wav',
        'aac',
        'ogg',
        'm4a',
        'opus',
        'ape',
      }.contains(ext);
  bool isNovel() => const {'epub', 'mobi', 'azw3', 'txt', 'fb2'}.contains(ext);
  bool isComic() => const {'cbz', 'cbr', 'cb7'}.contains(ext);
  bool isArchive() =>
      mime.contains('zip') ||
      mime.contains('tar') ||
      mime.contains('compressed') ||
      const {'zip', 'rar', '7z', 'tar', 'gz', 'bz2', 'xz'}.contains(ext);
  bool isDoc() =>
      mime.startsWith('text/') ||
      mime.contains('pdf') ||
      mime.contains('document') ||
      mime.contains('spreadsheet') ||
      mime.contains('presentation') ||
      const {
        'pdf',
        'doc',
        'docx',
        'xls',
        'xlsx',
        'ppt',
        'pptx',
        'md',
        'csv',
      }.contains(ext);
  return switch (category) {
    FileBrowserFileCategory.all => true,
    FileBrowserFileCategory.folders => node.isFolder,
    FileBrowserFileCategory.image => isImage(),
    FileBrowserFileCategory.video => isVideo(),
    FileBrowserFileCategory.audio => isAudio(),
    FileBrowserFileCategory.document => isDoc(),
    FileBrowserFileCategory.novel => isNovel(),
    FileBrowserFileCategory.comic => isComic(),
    FileBrowserFileCategory.archive => isArchive(),
    FileBrowserFileCategory.other =>
      !isImage() &&
          !isVideo() &&
          !isAudio() &&
          !isDoc() &&
          !isNovel() &&
          !isComic() &&
          !isArchive(),
  };
}

/// 文件夹树：根级一次拉取，展开时才拉子级；展平后虚拟化渲染并内置树顶工具条。
class _FolderTree extends ConsumerStatefulWidget {
  const _FolderTree({
    super.key,
    required this.state,
    required this.currentId,
    required this.onOpen,
    required this.onSection,
    required this.onMoveFiles,
    this.onNewFolder,
    this.leadingItems = const <Widget>[],
    this.trailingItems = const <Widget>[],
  });

  final FileBrowserState? state;
  final String? currentId;
  final void Function(FileNode folder, List<FileNode> breadcrumbs) onOpen;
  final VoidCallback onSection;
  final Future<void> Function(List<String> ids, String targetParentId)
  onMoveFiles;
  final VoidCallback? onNewFolder;
  final List<Widget> leadingItems;
  final List<Widget> trailingItems;

  @override
  ConsumerState<_FolderTree> createState() => _FolderTreeState();
}

class _FolderTreeState extends ConsumerState<_FolderTree> {
  static const double _maxIndent = 72.0;

  final ScrollController _scrollController = ScrollController();
  final TextEditingController _filterController = TextEditingController();
  final Map<String, List<FileNode>> _children = <String, List<FileNode>>{};
  final Set<String> _open = <String>{};
  final Map<String, FocusNode> _focusNodes = <String, FocusNode>{};
  final Map<String, String> _parentSignatures = <String, String>{};
  final Map<String, int> _fetchGenerations = <String, int>{};
  bool _loadedRoot = false;
  final String _filterQuery = '';
  String? _lastParentKey;
  String? _lastSpaceType;

  /// 内部拖拽悬停 650ms 后展开目标目录（样例 `expandOnHover`）。
  Timer? _hoverTimer;
  String? _hoverFolderId;

  @override
  void initState() {
    super.initState();
    if (widget.state != null) {
      _syncWithState();
    }
  }

  @override
  void didUpdateWidget(covariant _FolderTree oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.state != null && !identical(oldWidget.state, widget.state)) {
      _syncWithState();
    }
  }

  @override
  void dispose() {
    _hoverTimer?.cancel();
    _scrollController.dispose();
    _filterController.dispose();
    _disposeAllFocusNodes();
    super.dispose();
  }

  FocusNode _focusNode(String id) => _focusNodes.putIfAbsent(
    id,
    () => FocusNode(debugLabel: 'files-tree-$id'),
  );

  void _disposeAllFocusNodes() {
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    _focusNodes.clear();
  }

  void _pruneFocusNodes(Set<String> keepIds) {
    final staleIds =
        _focusNodes.keys.where((id) => !keepIds.contains(id)).toList();
    for (final id in staleIds) {
      _focusNodes.remove(id)?.dispose();
    }
  }

  Future<void> _load(String? parentId) async {
    if (widget.state == null) {
      return;
    }
    final key = parentId ?? '';
    if (_children.containsKey(key)) {
      return;
    }
    await _fetch(key);
  }

  /// 绕过缓存重取一层；目录改动后调用。
  Future<void> _reload(String key) async {
    if (!mounted || widget.state == null) {
      return;
    }
    await _fetch(key);
  }

  Future<void> _fetch(String key) async {
    final generation = (_fetchGenerations[key] ?? 0) + 1;
    _fetchGenerations[key] = generation;
    try {
      final controller = ref.read(fileBrowserControllerProvider.notifier);
      final nodes = await controller.listFolderOptions(
        key.isEmpty ? null : key,
        shared: widget.state?.spaceType == 'SHARED',
        onlyFolders: true,
      );
      if (!mounted || _fetchGenerations[key] != generation) {
        return;
      }
      final nextFolders = _sortedFolders(nodes);
      final nextSig = _signatureOf(nextFolders);
      final prevFolders = _children[key];
      final prevSig = prevFolders == null ? null : _signatureOf(prevFolders);
      if (prevSig == nextSig && _loadedRoot) {
        return;
      }
      setState(() {
        _children[key] = nextFolders;
        _loadedRoot = true;
      });
    } on Object {
      if (mounted && _fetchGenerations[key] == generation && !_loadedRoot) {
        setState(() => _loadedRoot = true);
      }
    }
  }

  static List<FileNode> _sortedFolders(List<FileNode> nodes) {
    final folders = nodes.where((node) => node.isFolder).toList();
    folders.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return List<FileNode>.unmodifiable(folders);
  }

  static String _signatureOf(List<FileNode> nodes) {
    final folders =
        nodes.where((node) => node.isFolder).toList()
          ..sort((a, b) => a.id.compareTo(b.id));
    return folders.map((node) => '${node.id}:${node.name}').join('|');
  }

  /// 阶梯收敛缩进：前 5 层每层 12px，第 6 层起每层 4px，总缩进钳制在 72px。
  static double _indentForDepth(int depth) {
    final level = math.max(0, depth - 1);
    final stepped = math.min(level, 5) * 12.0 + math.max(0, level - 5) * 4.0;
    return math.min(stepped, _maxIndent);
  }

  void _syncWithState() {
    final state = widget.state;
    if (state == null) {
      return;
    }

    if (_lastSpaceType == null) {
      _lastSpaceType = state.spaceType;
      if (state.section == FileManagerSection.allFiles) {
        final parentKey = state.parentId ?? '';
        final signature = _signatureOf(state.files);
        _lastParentKey = parentKey;
        _parentSignatures[parentKey] = signature;
        if (parentKey.isEmpty) {
          _children[''] = _sortedFolders(state.files);
          _loadedRoot = true;
          if (state.fileTotalElements > state.files.length) {
            _scheduleReload('');
          }
          return;
        }
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_load(null));
      });
      return;
    }

    if (state.section != FileManagerSection.allFiles) {
      if (!_loadedRoot) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_load(null));
        });
      }
      return;
    }

    if (_lastSpaceType != state.spaceType) {
      _lastSpaceType = state.spaceType;
      _children.clear();
      _parentSignatures.clear();
      _open.clear();
      _disposeAllFocusNodes();
      _lastParentKey = state.parentId ?? '';
      final parentKey = state.parentId ?? '';
      if (parentKey.isEmpty) {
        final signature = _signatureOf(state.files);
        _parentSignatures[''] = signature;
        _children[''] = _sortedFolders(state.files);
        _loadedRoot = true;
        if (state.fileTotalElements > state.files.length) {
          _scheduleReload('');
        }
      } else {
        _loadedRoot = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_load(null));
        });
      }
      return;
    }

    final parentKey = state.parentId ?? '';
    final signature = _signatureOf(state.files);
    final known = _parentSignatures[parentKey];
    final parentChanged = _lastParentKey != parentKey;
    _lastParentKey = parentKey;
    if (known == signature && !parentChanged) {
      return;
    }
    _parentSignatures[parentKey] = signature;
    if (known == null) {
      if (_children.containsKey(parentKey)) {
        _scheduleReload(parentKey);
      }
      return;
    }
    if (known != signature) {
      _scheduleReloadVisibleLayers();
    } else if (parentChanged && _children.containsKey(parentKey)) {
      _scheduleReload(parentKey);
    }
  }

  void _scheduleReloadVisibleLayers() {
    final visibleKeys = <String>{'', ..._open};
    for (final key in visibleKeys) {
      _scheduleReload(key);
    }
  }

  void refreshAfterMove() => _scheduleReloadVisibleLayers();

  void _scheduleReload(String key) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_reload(key));
      }
    });
  }

  void _toggle(FileNode folder) {
    setState(() {
      if (_open.contains(folder.id)) {
        _open.remove(folder.id);
        final keepIds =
            _flattenVisibleNodes().map((node) => node.folder.id).toSet();
        _pruneFocusNodes(keepIds);
      } else {
        _open.add(folder.id);
        unawaited(_reload(folder.id));
      }
    });
  }

  void _scheduleHoverExpand(FileNode folder) {
    if (_hoverFolderId == folder.id) {
      return;
    }
    _hoverTimer?.cancel();
    setState(() => _hoverFolderId = folder.id);
    _hoverTimer = Timer(const Duration(milliseconds: 650), () {
      if (!mounted || _hoverFolderId != folder.id) {
        return;
      }
      setState(() {
        _hoverFolderId = null;
        _open.add(folder.id);
      });
      unawaited(_reload(folder.id));
    });
  }

  void _cancelHoverExpand() {
    _hoverTimer?.cancel();
    _hoverTimer = null;
    if (mounted && _hoverFolderId != null) {
      setState(() => _hoverFolderId = null);
    }
  }

  /// 将可见树节点展平为线性列表，支持目录快速过滤。
  List<_VisibleTreeNode> _flattenVisibleNodes() {
    final root = _children[''] ?? const <FileNode>[];
    final query = _filterQuery.trim().toLowerCase();
    final result = <_VisibleTreeNode>[];

    bool collect(FileNode folder, int depth, List<FileNode> path) {
      final children = _children[folder.id] ?? const <FileNode>[];
      if (query.isEmpty) {
        result.add(_VisibleTreeNode(folder: folder, depth: depth, path: path));
        if (_open.contains(folder.id)) {
          final nextPath = [...path, folder];
          for (final child in children) {
            collect(child, depth + 1, nextPath);
          }
        }
        return true;
      }
      final selfMatches = folder.name.toLowerCase().contains(query);
      final childStart = result.length;
      final nextPath = [...path, folder];
      var descendantMatches = false;
      for (final child in children) {
        if (collect(child, depth + 1, nextPath)) {
          descendantMatches = true;
        }
      }
      if (selfMatches || descendantMatches) {
        result.insert(
          childStart,
          _VisibleTreeNode(folder: folder, depth: depth, path: path),
        );
        return true;
      }
      return false;
    }

    for (final folder in root) {
      collect(folder, 1, const <FileNode>[]);
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final root = _children[''] ?? const <FileNode>[];
    final visibleNodes =
        _loadedRoot ? _flattenVisibleNodes() : const <_VisibleTreeNode>[];
    final shared = widget.state?.spaceType == 'SHARED';

    return CustomScrollView(
      controller: _scrollController,
      slivers: [
        if (widget.leadingItems.isNotEmpty)
          SliverList(delegate: SliverChildListDelegate(widget.leadingItems)),
        if (!_loadedRoot)
          const SliverToBoxAdapter(child: SizedBox(height: 4))
        else if (root.isEmpty)
          SliverToBoxAdapter(
            child:
                shared
                    ? _buildSharedEmptyGuide(context)
                    : const SizedBox.shrink(),
          )
        else if (visibleNodes.isEmpty)
          SliverToBoxAdapter(child: _buildFilterEmptyHint(context))
        else
          SliverFixedExtentList.builder(
            itemExtent: _FilesRailGeometry.nodeHeight,
            itemCount: visibleNodes.length,
            itemBuilder:
                (context, index) => _buildVisibleRow(visibleNodes[index]),
          ),
        if (widget.trailingItems.isNotEmpty)
          SliverList(delegate: SliverChildListDelegate(widget.trailingItems)),
      ],
    );
  }

  Widget _buildSharedEmptyGuide(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: skin.raise,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: skin.line),
        ),
        child: Row(
          children: [
            Icon(DesktopIcons.folder, size: 14, color: skin.text3),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n.desktopFilesNoSubfolders,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DesktopType.caption(skin.text3),
              ),
            ),
            if (widget.onNewFolder != null)
              DesktopHover(
                builder:
                    (context, hovered) => GestureDetector(
                      onTap: widget.onNewFolder,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color:
                              hovered
                                  ? skin.accentWash(0.18)
                                  : skin.accentWash(0.10),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          l10n.filesNewFolder,
                          style: DesktopType.nano(skin.accent),
                        ),
                      ),
                    ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterEmptyHint(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Text(
        l10n.desktopFilesNoMatchingFolders,
        style: DesktopType.caption(skin.text3),
      ),
    );
  }

  Widget _buildVisibleRow(_VisibleTreeNode item) {
    final skin = DesktopSkin.of(context);
    final folder = item.folder;
    final depth = item.depth;
    final path = item.path;
    final open = _open.contains(folder.id);
    final active = widget.currentId == folder.id;
    final dropping = _hoverFolderId == folder.id;
    final indent = _indentForDepth(depth);
    final guideOffsets = <double>[
      for (var d = 1; d < depth; d++) 4 + _indentForDepth(d) + 10,
    ];

    Widget row({required bool hovered, required bool dropActive}) {
      return GestureDetector(
        onTap: () {
          _focusNode(folder.id).requestFocus();
          if (widget.state?.section != FileManagerSection.allFiles) {
            widget.onSection();
          }
          widget.onOpen(folder, [...path, folder]);
        },
        onDoubleTap: () => _toggle(folder),
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: DesktopMotion.of(context, DesktopMotion.fast),
          height: _FilesRailGeometry.nodeHeight,
          decoration: BoxDecoration(
            color:
                dropActive
                    ? skin.accentWash(0.22)
                    : active
                    ? skin.raise2
                    : hovered
                    ? skin.raise
                    : skin.raise.withValues(alpha: 0),
            borderRadius: BorderRadius.circular(9),
            border:
                dropActive
                    ? Border.all(
                      color: skin.accent,
                      width: DesktopMetrics.hairlineStrong,
                    )
                    : null,
          ),
          child: Stack(
            children: [
              for (final x in guideOffsets.toSet())
                Positioned(
                  left: x,
                  top: 3,
                  bottom: 3,
                  width: 1,
                  child: ColoredBox(color: skin.line.withValues(alpha: 0.7)),
                ),
              Padding(
                padding: EdgeInsets.only(left: 4 + indent, right: 6),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => _toggle(folder),
                      behavior: HitTestBehavior.opaque,
                      child: SizedBox(
                        key: ValueKey<String>(
                          'desktop-files-tree-chevron-${folder.id}',
                        ),
                        width: 20,
                        height: 28,
                        child: Center(
                          child: AnimatedRotation(
                            turns: open ? 0.25 : 0,
                            duration: DesktopMotion.of(
                              context,
                              DesktopMotion.fast,
                            ),
                            curve: DesktopMotion.ease,
                            child: Icon(
                              DesktopIcons.chevron,
                              size: 12,
                              color: skin.text3,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Icon(
                      DesktopIcons.folder,
                      size: _FilesRailGeometry.folderIconSize,
                      color: active ? skin.accent : skin.text3,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Tooltip(
                        message: folder.name,
                        waitDuration: const Duration(milliseconds: 500),
                        child: Text(
                          folder.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.navSub(
                            active ? skin.text : skin.text2,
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
      );
    }

    Widget buildRow({required bool dropActive}) => DesktopHover(
      builder:
          (context, hovered) => row(hovered: hovered, dropActive: dropActive),
    );

    Widget rowWithHover = DragTarget<List<String>>(
      onWillAcceptWithDetails:
          (details) =>
              details.data.isNotEmpty && !details.data.contains(folder.id),
      onMove: (_) => _scheduleHoverExpand(folder),
      onLeave: (_) => _cancelHoverExpand(),
      onAcceptWithDetails: (details) async {
        _cancelHoverExpand();
        await widget.onMoveFiles(details.data, folder.id);
      },
      builder:
          (context, candidate, rejected) =>
              buildRow(dropActive: candidate.isNotEmpty || dropping),
    );

    rowWithHover = Focus(
      focusNode: _focusNode(folder.id),
      onKeyEvent: (node, event) {
        if (event is! KeyDownEvent) {
          return KeyEventResult.ignored;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowRight && !open) {
          _toggle(folder);
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowLeft && open) {
          _toggle(folder);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: rowWithHover,
    );

    return KeyedSubtree(
      key: ValueKey<String>('files-tree-node-${folder.id}'),
      child: _AdaptiveFileDraggable(
        data: <String>[folder.id],
        feedback: _RowDragGhost(node: folder, count: 1),
        childWhenDragging: Opacity(
          opacity: 0.45,
          alwaysIncludeSemantics: true,
          child: rowWithHover,
        ),
        child: rowWithHover,
      ),
    );
  }
}

/// 轨道底部存储分布条 + 图例（个人空间与共享空间共用）。
class _StorageDistributionBody extends StatelessWidget {
  const _StorageDistributionBody({
    required this.typeDistribution,
    required this.fallbackRatio,
    required this.footerText,
    required this.footerColor,
  });

  final List<FileTypeStats> typeDistribution;
  final double fallbackRatio;
  final String footerText;
  final Color footerColor;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final types = typeDistribution.take(3).toList(growable: false);
    final remainingBytes = typeDistribution
        .skip(3)
        .fold<int>(0, (sum, entry) => sum + entry.sizeBytes);
    final segments = <({String label, int bytes, Color color})>[
      for (var index = 0; index < types.length; index++)
        (
          label: _categoryLabel(l10n, types[index].category),
          bytes: types[index].sizeBytes,
          color: switch (index) {
            0 => skin.accent,
            1 => skin.info,
            _ => skin.warn,
          },
        ),
      if (remainingBytes > 0)
        (
          label: l10n.filesCategoryOther,
          bytes: remainingBytes,
          color: skin.text3,
        ),
    ];
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 4),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: skin.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.desktopFilesGroupStorage.toUpperCase(),
            style: DesktopType.eyebrow(skin.text3),
          ),
          const SizedBox(height: 10),
          if (segments.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                height: 8,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var index = 0; index < segments.length; index++) ...[
                      if (index > 0) const SizedBox(width: 2),
                      Expanded(
                        flex: segments[index].bytes.clamp(1, 0x7fffffff),
                        child: ColoredBox(color: segments[index].color),
                      ),
                    ],
                  ],
                ),
              ),
            )
          else
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                height: 8,
                child: Stack(
                  children: [
                    Positioned.fill(child: ColoredBox(color: skin.raise2)),
                    FractionallySizedBox(
                      widthFactor: fallbackRatio,
                      child: ColoredBox(color: skin.accent),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 10),
          for (final segment in segments)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: segment.color,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      segment.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.nano(skin.text2),
                    ),
                  ),
                  Text(
                    formatFileSize(segment.bytes),
                    style: DesktopType.nano(skin.text3),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 3),
          Text(footerText, style: DesktopType.caption(footerColor)),
        ],
      ),
    );
  }

  String _categoryLabel(AppLocalizations l10n, String category) {
    final trimmed = category.trim();
    return switch (trimmed.toUpperCase()) {
      'FOLDER' || '文件夹' => l10n.filesCategoryFolder,
      'IMAGE' || 'PHOTO' || '图片' => l10n.filesCategoryImage,
      'VIDEO' || '视频' => l10n.filesCategoryVideo,
      'AUDIO' || '音频' => l10n.filesCategoryAudio,
      'DOCUMENT' || 'PDF' || 'TEXT' || '文档' => l10n.filesCategoryDocument,
      'NOVEL' || '小说' => l10n.filesCategoryNovel,
      'COMIC' || '漫画' => l10n.filesCategoryComic,
      'ARCHIVE' || '压缩包' => l10n.filesCategoryArchive,
      'OTHER' || '其他' || '' => l10n.filesCategoryOther,
      _ => trimmed,
    };
  }
}

class _RailStorageCard extends StatelessWidget {
  const _RailStorageCard({required this.stats, this.onTap});

  final FileStorageStats stats;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final body = _StorageDistributionBody(
      typeDistribution: stats.typeDistribution,
      fallbackRatio: stats.usageRatio,
      footerText: l10n.desktopFilesStorageUsed(
        formatFileSize(stats.usedBytes),
        stats.isQuotaUnlimited
            ? l10n.filesUnlimited
            : formatFileSize(stats.quotaBytes),
      ),
      footerColor: skin.text3,
    );
    if (onTap == null) return body;
    return DesktopHover(
      builder:
          (context, hovered) => GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              decoration: BoxDecoration(
                color: hovered ? skin.raise : Colors.transparent,
                borderRadius: BorderRadius.circular(DesktopMetrics.radiusSmall),
              ),
              child: body,
            ),
          ),
    );
  }
}

class _RailSharedStorageCard extends StatelessWidget {
  const _RailSharedStorageCard({required this.usage});

  final SharedSpaceUsage usage;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final capacity =
        usage.isUnlimited
            ? l10n.filesSharedSpaceUnlimited
            : formatFileSize(usage.maxBytes);
    return _StorageDistributionBody(
      typeDistribution: usage.typeDistribution,
      fallbackRatio: usage.usageRatio,
      footerText: l10n.filesSharedSpaceInfo(
        formatFileSize(usage.usedBytes),
        capacity,
        usage.fileCount,
      ),
      footerColor: skin.text2,
    );
  }
}

/// 冷启动存储统计尚未就绪时的等高轻骨架占位，防止底部存储卡晚到引起侧栏跳动。
class _RailStorageSkeleton extends StatelessWidget {
  const _RailStorageSkeleton();

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return ExcludeSemantics(
      child: Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.fromLTRB(10, 12, 10, 4),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: skin.line)),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: DesktopSkeletonBox(width: 68, height: 10, radius: 4),
            ),
            SizedBox(height: 10),
            DesktopSkeletonBox(width: double.infinity, height: 8, radius: 8),
            SizedBox(height: 10),
            Row(
              children: [
                DesktopSkeletonBox(width: 8, height: 8, radius: 3),
                SizedBox(width: 8),
                Expanded(
                  child: DesktopSkeletonBox(
                    width: double.infinity,
                    height: 10,
                    radius: 4,
                  ),
                ),
                SizedBox(width: 12),
                DesktopSkeletonBox(width: 38, height: 10, radius: 4),
              ],
            ),
            SizedBox(height: 7),
            Row(
              children: [
                DesktopSkeletonBox(width: 8, height: 8, radius: 3),
                SizedBox(width: 8),
                Expanded(
                  child: DesktopSkeletonBox(
                    width: double.infinity,
                    height: 10,
                    radius: 4,
                  ),
                ),
                SizedBox(width: 12),
                DesktopSkeletonBox(width: 34, height: 10, radius: 4),
              ],
            ),
            SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: DesktopSkeletonBox(width: 112, height: 11, radius: 4),
            ),
          ],
        ),
      ),
    );
  }
}
