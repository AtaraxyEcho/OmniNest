part of 'desktop_files_page.dart';

class _FileRow extends StatelessWidget {
  const _FileRow({
    required this.node,
    required this.selected,
    required this.recycle,
    required this.onTap,
    required this.onOpen,
    required this.onMenu,
    this.onToggleSelect,
    this.onFavorite,
    this.onShare,
    this.dragIds = const <String>[],
    this.onDropFiles,
    this.hoveredAsDropTarget = false,
    this.selectedPrev = false,
    this.selectedNext = false,
    this.renaming = false,
    this.onCommitRename,
    this.onCancelRename,
    super.key,
  });

  final FileNode node;
  final bool selected;
  final bool recycle;
  final VoidCallback onTap;
  final VoidCallback? onToggleSelect;
  final VoidCallback onOpen;
  final ValueChanged<Offset> onMenu;

  /// 行内星标与分享（样例 `.ra` 的 star/share 两个按钮）；回收站等只读分区为空。
  final VoidCallback? onFavorite;
  final VoidCallback? onShare;

  /// 拖动本行时携带的 id 集：选中态拖整组，否则只拖这一行。
  /// 空集表示本行不可拖（回收站等只读分区）。
  final List<String> dragIds;

  /// 落到本行时接收 id 集；只有文件夹行给值（样例 `.f-row` 的 dropProps 同此）。
  final ValueChanged<List<String>>? onDropFiles;

  /// 外部（系统文件）拖入时指针停在本行上；内部拖拽由 `DragTarget` 自己给。
  final bool hoveredAsDropTarget;

  /// 相邻选中行融合圆角（`.sel-p / .sel-n`）。
  final bool selectedPrev;
  final bool selectedNext;
  final bool renaming;
  final ValueChanged<String>? onCommitRename;
  final VoidCallback? onCancelRename;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final secondaryTextColor = skin.isDark ? skin.text3 : skin.text2;
    const corner = Radius.circular(DesktopMetrics.radius);
    final rowRadius =
        selected
            ? BorderRadius.only(
              topLeft: selectedPrev ? Radius.zero : corner,
              topRight: selectedPrev ? Radius.zero : corner,
              bottomLeft: selectedNext ? Radius.zero : corner,
              bottomRight: selectedNext ? Radius.zero : corner,
            )
            : BorderRadius.circular(DesktopMetrics.radius);

    /// [highlighted] 来自外层 `DragTarget`：拖拽悬停在本行时按 `.f-row.drop`
    /// 换成 accent 24% 底 + 2px 实描边。描边走 `foregroundDecoration`，
    /// 免得 2px 边宽把固定 58 高的内容挤掉一截。
    Widget buildRow({required bool highlighted}) => AnimatedScale(
      // 样例 `.f-row.drop{transform:scale(1.01)}`：落点行轻微放大。
      scale: highlighted ? 1.01 : 1,
      duration: DesktopMotion.of(context, DesktopMotion.fast),
      curve: DesktopMotion.ease,
      child: DesktopHover(
        builder:
            (context, hovered) => GestureDetector(
              onTap: onTap,
              onDoubleTap: onOpen,
              onSecondaryTapDown: (details) => onMenu(details.globalPosition),
              behavior: HitTestBehavior.opaque,
              child: Stack(
                children: [
                  AnimatedContainer(
                    duration: DesktopMotion.of(context, DesktopMotion.fast),
                    height: 58,
                    // 描边占 1px，内距用 11 补回，内容起点与表头的 12 对齐。
                    padding: const EdgeInsets.symmetric(horizontal: 11),
                    foregroundDecoration:
                        highlighted
                            ? BoxDecoration(
                              borderRadius: BorderRadius.circular(
                                DesktopMetrics.radius,
                              ),
                              border: Border.all(color: skin.accent, width: 2),
                            )
                            : null,
                    decoration: BoxDecoration(
                      // 保持圆角恒定且非选中态始终为四边等宽 Border.all，
                      // 避免在 Border(bottom) 与 Border.all 间插值引发悬停闪烁。
                      color:
                          highlighted
                              ? skin.accentWash(0.24)
                              : selected
                              ? skin.accentWash(0.13)
                              : hovered
                              ? skin.raise
                              : skin.raise.withValues(alpha: 0),
                      borderRadius: rowRadius,
                      border:
                          selected
                              ? Border(
                                top:
                                    selectedPrev
                                        ? BorderSide.none
                                        : BorderSide(
                                          color: skin.accentWash(0.42),
                                        ),
                                bottom:
                                    selectedNext
                                        ? BorderSide.none
                                        : BorderSide(
                                          color: skin.accentWash(0.42),
                                        ),
                                left: BorderSide(color: skin.accentWash(0.42)),
                                right: BorderSide(color: skin.accentWash(0.42)),
                              )
                              : Border.all(
                                color:
                                    hovered
                                        ? skin.line
                                        : skin.line.withValues(alpha: 0),
                              ),
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final w = constraints.maxWidth;
                        final showAccess = _FileColumns.showAccess(w);
                        final showModified = _FileColumns.showModified(w);
                        final showSize = _FileColumns.showSize(w);
                        final actionsW = _FileColumns.actionsWidth(w);
                        return Row(
                          children: [
                            SizedBox(
                              width: _FileColumns.tick,
                              child: GestureDetector(
                                onTap: onToggleSelect ?? onTap,
                                behavior: HitTestBehavior.opaque,
                                child: Center(
                                  child: _SelectionTick(selected: selected),
                                ),
                              ),
                            ),
                            const SizedBox(width: _FileColumns.gap),
                            SizedBox(
                              width: _FileColumns.icon,
                              child: Center(child: _FileIconPlate(node: node)),
                            ),
                            const SizedBox(width: _FileColumns.gap),
                            Expanded(
                              flex: 5,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      if (renaming &&
                                          onCommitRename != null &&
                                          onCancelRename != null)
                                        Expanded(
                                          child: _InlineFileNameEditor(
                                            initialName: node.name,
                                            isFolder: node.isFolder,
                                            onCommit: onCommitRename!,
                                            onCancel: onCancelRename!,
                                          ),
                                        )
                                      else
                                        Flexible(
                                          child: Text(
                                            node.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: DesktopType.rowTitle(
                                              skin.text,
                                            ),
                                          ),
                                        ),
                                      if (!renaming && node.favorited) ...[
                                        const SizedBox(width: 6),
                                        Icon(
                                          DesktopIcons.starFilled,
                                          size: 11,
                                          color: skin.warm,
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _fileSubtitle(l10n, node),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: DesktopType.caption(
                                      secondaryTextColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (showModified) ...[
                              const SizedBox(width: _FileColumns.gap),
                              SizedBox(
                                width: _FileColumns.modified,
                                child: Text(
                                  _formatModified(context, node.updatedAt),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: DesktopType.secondary(skin.text3),
                                ),
                              ),
                            ],
                            if (showSize) ...[
                              const SizedBox(width: _FileColumns.gap),
                              SizedBox(
                                width: _FileColumns.size,
                                child: Text(
                                  node.isFolder
                                      ? '—'
                                      : formatFileSize(node.sizeBytes),
                                  textAlign: TextAlign.right,
                                  style: DesktopType.secondary(skin.text3),
                                ),
                              ),
                            ],
                            if (showAccess) ...[
                              const SizedBox(width: _FileColumns.gap),
                              SizedBox(
                                width: _FileColumns.access,
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: _AccessTag(
                                    label:
                                        recycle
                                            ? l10n.desktopFilesRecycle
                                            : node.spaceType == SpaceType.shared
                                            ? node.uploaderName
                                                        ?.trim()
                                                        .isNotEmpty ==
                                                    true
                                                ? node.uploaderName!.trim()
                                                : l10n.desktopFilesSharedBadge
                                            : l10n.desktopFilesPrivate,
                                    // 共享空间的 Access 列对应原型中的成员标签；共享链接
                                    // 仍由后端的共享信息使用强调色，这里不把空间位置误当链接。
                                    accent: false,
                                  ),
                                ),
                              ),
                            ],
                            SizedBox(
                              width: actionsW,
                              // 样例 `.ra{opacity:0}`：行内动作平时不显示，悬停或选中
                              // 才浮现；未显影时屏蔽指针，防止透明误触。
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: IgnorePointer(
                                  ignoring: !(hovered || selected),
                                  child: AnimatedOpacity(
                                    duration: DesktopMotion.of(
                                      context,
                                      DesktopMotion.fast,
                                    ),
                                    opacity: hovered || selected ? 1 : 0,
                                    alwaysIncludeSemantics: true,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (onFavorite != null)
                                          DesktopIconButton(
                                            icon:
                                                node.favorited
                                                    ? DesktopIcons.starFilled
                                                    : DesktopIcons.star,
                                            size: 24,
                                            iconSize: 14,
                                            color:
                                                node.favorited
                                                    ? skin.warm
                                                    : skin.text2,
                                            tooltip:
                                                node.favorited
                                                    ? l10n.filesRemoveFavorite
                                                    : l10n.filesAddFavorite,
                                            onPressed: onFavorite,
                                          ),
                                        if (onShare != null)
                                          DesktopIconButton(
                                            icon: DesktopIcons.share,
                                            size: 24,
                                            iconSize: 14,
                                            tooltip: l10n.filesShare,
                                            onPressed: onShare,
                                          ),
                                        Builder(
                                          builder:
                                              (
                                                buttonContext,
                                              ) => DesktopIconButton(
                                                icon: DesktopIcons.more,
                                                size: 26,
                                                iconSize: 14,
                                                tooltip: l10n.filesOpenFileMenu,
                                                onPressed: () {
                                                  final box =
                                                      buttonContext
                                                              .findRenderObject()
                                                          as RenderBox?;
                                                  final origin =
                                                      box == null
                                                          ? Offset.zero
                                                          : box.localToGlobal(
                                                            Offset(
                                                              0,
                                                              box.size.height,
                                                            ),
                                                          );
                                                  onMenu(origin);
                                                },
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  if (!skin.isDark)
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 0,
                      height: 1,
                      child: IgnorePointer(
                        child: AnimatedOpacity(
                          duration: DesktopMotion.of(
                            context,
                            DesktopMotion.fast,
                          ),
                          opacity:
                              !selected && !hovered && !highlighted ? 1.0 : 0.0,
                          alwaysIncludeSemantics: true,
                          child: ColoredBox(color: skin.line),
                        ),
                      ),
                    ),
                ],
              ),
            ),
      ),
    );

    // 样例 `.drop-veil` 之外的两件事：被拖的行半透明（`.f-row.dragging`），
    // 悬停可接收的文件夹行高亮（`.f-row.drop`）。
    var row =
        onDropFiles == null
            ? buildRow(highlighted: hoveredAsDropTarget)
            : DragTarget<List<String>>(
              onWillAcceptWithDetails:
                  (details) =>
                      details.data.isNotEmpty &&
                      !details.data.contains(node.id),
              onAcceptWithDetails: (details) => onDropFiles!(details.data),
              builder:
                  (context, candidate, rejected) => buildRow(
                    highlighted: candidate.isNotEmpty || hoveredAsDropTarget,
                  ),
            );
    if (dragIds.isEmpty) {
      return row;
    }
    return _AdaptiveFileDraggable(
      data: dragIds,
      feedback: _RowDragGhost(node: node, count: dragIds.length),
      childWhenDragging: Opacity(
        opacity: 0.45,
        alwaysIncludeSemantics: true,
        child: row,
      ),
      child: row,
    );
  }
}

class _FileInspectorPreview extends ConsumerWidget {
  const _FileInspectorPreview({required this.node});

  final FileNode node;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = DesktopSkin.of(context);
    final icon = _fileIcon(node);
    final fallback = ColoredBox(
      color: skin.raise2,
      child: Center(child: Icon(icon, size: 46, color: skin.accent)),
    );
    if (node.isFolder) {
      return fallback;
    }
    final coverFileId = node.coverFileId;
    final isImage = node.mimeType?.toLowerCase().startsWith('image/') == true;
    final targetId =
        coverFileId != null && coverFileId.isNotEmpty
            ? coverFileId
            : (isImage ? node.id : null);
    if (targetId == null) {
      return fallback;
    }
    final url = ref.watch(fileDownloadUrlProvider(targetId)).asData?.value;
    if (url == null || url.isEmpty) {
      return fallback;
    }
    return DesktopCover(
      url: url,
      kind: DesktopCoverKind.network,
      fallback: fallback,
      fallbackIcon: icon,
      cacheKey: 'desktop-file-inspector-$targetId',
      iconSize: 46,
    );
  }
}

/// 文件检查器底部扩展区：展示共享状态入口并收编历史版本记录（原 `_DetailsDialog` 能力）。
class _FileInspectorExtraSection extends StatefulWidget {
  const _FileInspectorExtraSection({
    super.key,
    required this.node,
    required this.controller,
    required this.sharedSpace,
  });

  final FileNode node;
  final FileBrowserController controller;
  final bool sharedSpace;

  @override
  State<_FileInspectorExtraSection> createState() =>
      _FileInspectorExtraSectionState();
}

class _FileInspectorExtraSectionState
    extends State<_FileInspectorExtraSection> {
  List<FileVersion>? _versions;
  bool _loadingVersions = false;
  Object? _versionsError;

  @override
  void initState() {
    super.initState();
    if (!widget.node.isFolder && !widget.sharedSpace) {
      _loadingVersions = true;
      unawaited(_loadVersions());
    }
  }

  @override
  void didUpdateWidget(covariant _FileInspectorExtraSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.node.id != widget.node.id ||
        oldWidget.sharedSpace != widget.sharedSpace) {
      _versions = null;
      _versionsError = null;
      if (!widget.node.isFolder && !widget.sharedSpace) {
        _loadingVersions = true;
        unawaited(_loadVersions());
      } else {
        _loadingVersions = false;
      }
    }
  }

  Future<void> _loadVersions() async {
    final requestedId = widget.node.id;
    try {
      final versions = await widget.controller.listFileVersions(requestedId);
      if (!mounted || widget.node.id != requestedId) return;
      setState(() {
        _versions = versions;
        _loadingVersions = false;
      });
    } on Object catch (error) {
      if (!mounted || widget.node.id != requestedId) return;
      setState(() {
        _versionsError = error;
        _loadingVersions = false;
      });
    }
  }

  Future<void> _restore(FileVersion version) async {
    final l10n = AppLocalizations.of(context);
    try {
      await widget.controller.restoreFileVersion(widget.node, version.id);
      if (!mounted) return;
      showDesktopToast(context, l10n.filesRestore, icon: DesktopIcons.undo);
      setState(() {
        _loadingVersions = true;
        _versionsError = null;
      });
      unawaited(_loadVersions());
    } on Object catch (error) {
      if (!mounted) return;
      showDesktopToast(
        context,
        failureToast(l10n, l10n.filesRestore, error),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.sharedSpace) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: skin.raise,
              borderRadius: BorderRadius.circular(DesktopMetrics.radiusSmall),
              border: Border.all(color: skin.line),
            ),
            child: Row(
              children: [
                Icon(DesktopIcons.share, size: 15, color: skin.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.desktopFilesLinkSharingHint,
                    style: DesktopType.caption(skin.text2),
                  ),
                ),
                DesktopLink(
                  label: l10n.filesShare,
                  onPressed:
                      () => _showShareDialog(
                        context,
                        widget.controller,
                        widget.node,
                      ),
                ),
              ],
            ),
          ),
        ],
        if (!widget.node.isFolder && !widget.sharedSpace) ...[
          const SizedBox(height: 14),
          DesktopEyebrow(l10n.desktopFilesVersions),
          const SizedBox(height: 8),
          if (_loadingVersions)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: DesktopSkeletonBox(
                width: double.infinity,
                height: 28,
                radius: 8,
              ),
            )
          else if (_versionsError != null)
            Text(
              failureToast(l10n, l10n.desktopFilesVersions, _versionsError!),
              style: DesktopType.caption(DesktopPalette.bad),
            )
          else if (_versions == null || _versions!.isEmpty)
            Text(
              l10n.desktopFilesNoVersionHistory,
              style: DesktopType.caption(skin.text3),
            )
          else
            for (final version in _versions!)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color:
                            version.isCurrent
                                ? skin.accentWash(0.14)
                                : skin.raise,
                        borderRadius: BorderRadius.circular(
                          DesktopMetrics.radiusPill,
                        ),
                      ),
                      child: Text(
                        'v${version.versionNo}',
                        style: DesktopType.nano(
                          version.isCurrent ? skin.accent : skin.text3,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${formatFileSize(version.sizeBytes)} · ${_formatDate(version.createdAt)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.caption(skin.text2),
                      ),
                    ),
                    if (!version.isCurrent)
                      DesktopLink(
                        label: l10n.filesRestore,
                        trailing: false,
                        onPressed: () => unawaited(_restore(version)),
                      ),
                  ],
                ),
              ),
        ],
      ],
    );
  }
}

class _InlineFileNameEditor extends StatefulWidget {
  const _InlineFileNameEditor({
    required this.initialName,
    required this.isFolder,
    required this.onCommit,
    required this.onCancel,
  });

  final String initialName;
  final bool isFolder;
  final ValueChanged<String> onCommit;
  final VoidCallback onCancel;

  @override
  State<_InlineFileNameEditor> createState() => _InlineFileNameEditorState();
}

class _InlineFileNameEditorState extends State<_InlineFileNameEditor> {
  late final TextEditingController _controller;
  final FocusNode _focus = FocusNode();
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
    final dot = widget.isFolder ? -1 : widget.initialName.lastIndexOf('.');
    _controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: dot > 0 ? dot : widget.initialName.length,
    );
    _focus.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (!_focus.hasFocus && !_finished) {
      _finished = true;
      widget.onCommit(_controller.text);
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocusChange);
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Focus(
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          _finished = true;
          widget.onCancel();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: SizedBox(
        height: 28,
        child: TextField(
          controller: _controller,
          focusNode: _focus,
          autofocus: true,
          style: DesktopType.rowTitle(skin.text),
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 5,
            ),
            filled: true,
            fillColor: skin.panelSolid,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(DesktopMetrics.radiusSmall),
              borderSide: BorderSide(color: skin.accent),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(DesktopMetrics.radiusSmall),
              borderSide: BorderSide(color: skin.accent, width: 1.5),
            ),
          ),
          onSubmitted: (value) {
            if (_finished) return;
            _finished = true;
            widget.onCommit(value);
          },
        ),
      ),
    );
  }
}

/// 鼠标即时拖拽、触控长按拖拽的稳定单一 `Draggable`：
/// 在单一手势识别器内按指针设备类型分流，避免悬停时切换 `LongPressDraggable` 与 `Draggable`
/// 导致整行子树卸载重建闪烁，同时确保触控纵向拖动优先滚动列表而非误触发文件拖拽。
class _AdaptiveFileDraggable extends Draggable<List<String>> {
  const _AdaptiveFileDraggable({
    required super.data,
    required super.feedback,
    required super.childWhenDragging,
    required super.child,
  }) : super(feedbackOffset: const Offset(10, 10));

  @override
  MultiDragGestureRecognizer createRecognizer(
    GestureMultiDragStartCallback onStart,
  ) {
    return _AdaptivePointerMultiDragRecognizer(
      delay: DesktopMotion.longPressDrag,
      debugOwner: this,
      allowedButtonsFilter: allowedButtonsFilter,
    )..onStart = onStart;
  }
}

class _AdaptivePointerMultiDragRecognizer
    extends DelayedMultiDragGestureRecognizer {
  _AdaptivePointerMultiDragRecognizer({
    required super.delay,
    super.debugOwner,
    super.allowedButtonsFilter,
  });

  @override
  MultiDragPointerState createNewPointerState(PointerDownEvent event) {
    if (event.kind == PointerDeviceKind.mouse) {
      return _ImmediateMouseDragPointerState(
        event.position,
        event.kind,
        gestureSettings,
      );
    }
    return super.createNewPointerState(event);
  }
}

class _ImmediateMouseDragPointerState extends MultiDragPointerState {
  _ImmediateMouseDragPointerState(
    super.initialPosition,
    super.kind,
    super.deviceGestureSettings,
  );

  @override
  void checkForResolutionAfterMove() {
    final delta = pendingDelta;
    if (delta != null &&
        delta.distance > computeHitSlop(kind, gestureSettings)) {
      resolve(GestureDisposition.accepted);
    }
  }

  @override
  void accepted(GestureMultiDragStartCallback starter) {
    starter(initialPosition);
  }
}

/// 拖拽幽灵：跟随指针的一枚小卡片，说明正在搬什么、搬几个。
class _RowDragGhost extends StatelessWidget {
  const _RowDragGhost({required this.node, required this.count});

  final FileNode node;
  final int count;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Material(
      type: MaterialType.transparency,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 260),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: skin.panelSolid,
          borderRadius: BorderRadius.circular(DesktopMetrics.radiusSmall),
          border: Border.all(color: skin.line2),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF000000).withValues(alpha: 0.35),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              node.isFolder ? DesktopIcons.folder : DesktopIcons.list2,
              size: 14,
              color: skin.accent,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                node.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DesktopType.dense(skin.text),
              ),
            ),
            if (count > 1) ...[
              const SizedBox(width: 6),
              Text('+${count - 1}', style: DesktopType.micro(skin.text3)),
            ],
          ],
        ),
      ),
    );
  }
}

/// 行首的方图舱（样例 `.fi`）：文件夹用强调色软底，其余按类型取中性底。
class _FileIconPlate extends StatelessWidget {
  const _FileIconPlate({required this.node});

  final FileNode node;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final tone = _fileTone(node, skin);
    final hasThumb = _hasFileThumbnail(node);
    return Container(
      // 样例 `extra.css:75`：38×38、圆角 11；补充细描边与明暗分区色值保证玻璃底清晰可读。
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color:
            hasThumb
                ? Colors.transparent
                : tone.withValues(alpha: skin.isDark ? 0.18 : 0.14),
        borderRadius: BorderRadius.circular(11),
        border:
            hasThumb
                ? null
                : Border.all(
                  color: tone.withValues(alpha: skin.isDark ? 0.30 : 0.24),
                ),
      ),
      alignment: Alignment.center,
      child:
          hasThumb
              ? FileThumbnail(
                file: node,
                size: 38,
                borderRadius: BorderRadius.circular(11),
              )
              : Icon(_fileIcon(node), size: 19, color: tone),
    );
  }
}

class _SelectionTick extends StatelessWidget {
  const _SelectionTick({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    // 样例 `extra.css:77`：18×18 复选块、圆角 6、1.5 描边，`role=checkbox`。
    return Semantics(
      checked: selected,
      label: AppLocalizations.of(context).desktopFilesSelectRow,
      child: AnimatedContainer(
        duration: DesktopMotion.of(context, DesktopMotion.fast),
        width: 18,
        height: 18,
        decoration: BoxDecoration(
          color: selected ? skin.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: selected ? skin.accent : skin.line2,
            width: 1.5,
          ),
        ),
        child:
            selected
                ? Icon(DesktopIcons.check, size: 11, color: skin.accentInk)
                : null,
      ),
    );
  }
}

class _AccessTag extends StatelessWidget {
  const _AccessTag({required this.label, required this.accent});

  final String label;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Container(
      // 样例 `extra.css:37`：内距 2/9，带一圈发丝描边。
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
      decoration: BoxDecoration(
        // 样例 `.tag.acc` 有底色；`.tag.dim`（Private）是透明底 + 发丝描边。
        color: accent ? skin.accentWash(0.16) : Colors.transparent,
        borderRadius: BorderRadius.circular(DesktopMetrics.radiusPill),
        border: Border.all(color: accent ? skin.accentWash(0.30) : skin.line),
      ),
      child: Text(
        label,
        style: DesktopType.caption(
          accent ? skin.accent : skin.text3,
        ).copyWith(fontWeight: FontWeight.w500),
      ),
    );
  }
}

class _FilesEmpty extends StatelessWidget {
  const _FilesEmpty({
    required this.section,
    required this.shared,
    required this.filtered,
    required this.onClear,
  });

  final FileManagerSection section;
  final bool shared;
  final bool filtered;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 54),
      child: DesktopEmpty(
        icon:
            section == FileManagerSection.recycleBin
                ? DesktopIcons.trash
                : filtered
                ? DesktopIcons.search
                : DesktopIcons.folder,
        message:
            filtered
                ? l10n.desktopFilesEmptyFilter
                : shared
                ? l10n.filesSharedSpaceEmpty
                : l10n.desktopFilesEmptyFolder,
        actionLabel: filtered ? l10n.desktopFilesClearFilters : null,
        onAction: filtered ? onClear : null,
      ),
    );
  }
}

/// 原型 `newFolder()` 的就地重命名态：创建请求在提交时才发送，Enter/失焦提交，
/// Escape 取消，避免弹窗把新目录从当前列表上下文中拆出去。
class _DesktopDraftFolderRow extends StatelessWidget {
  const _DesktopDraftFolderRow({
    required this.defaultName,
    required this.onSubmit,
    required this.onCancel,
  });

  final String defaultName;
  final ValueChanged<String> onSubmit;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) => _DesktopDraftFolderEditor(
    defaultName: defaultName,
    onSubmit: onSubmit,
    onCancel: onCancel,
    compact: true,
  );
}

class _DesktopDraftFolderEditor extends StatefulWidget {
  const _DesktopDraftFolderEditor({
    required this.defaultName,
    required this.onSubmit,
    required this.onCancel,
    required this.compact,
  });

  final String defaultName;
  final ValueChanged<String> onSubmit;
  final VoidCallback onCancel;
  final bool compact;

  @override
  State<_DesktopDraftFolderEditor> createState() =>
      _DesktopDraftFolderEditorState();
}

class _DesktopDraftFolderEditorState extends State<_DesktopDraftFolderEditor> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;
  bool _settled = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.defaultName)
      ..selection = TextSelection(
        baseOffset: 0,
        extentOffset: widget.defaultName.length,
      );
    _focusNode = FocusNode(
      debugLabel: 'desktop-draft-folder',
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          _cancel();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (_settled) return;
    _settled = true;
    widget.onSubmit(_controller.text);
  }

  void _cancel() {
    if (_settled) return;
    _settled = true;
    widget.onCancel();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final editorBox = Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: skin.panel,
        borderRadius: BorderRadius.circular(DesktopMetrics.radiusSmall),
        border: Border.all(color: skin.accent.withValues(alpha: 0.65)),
      ),
      alignment: Alignment.centerLeft,
      child: TextField(
        controller: _controller,
        focusNode: _focusNode,
        autofocus: true,
        maxLines: 1,
        textAlignVertical: TextAlignVertical.center,
        style: DesktopType.rowTitle(skin.text),
        cursorColor: skin.accent,
        decoration: const InputDecoration(
          isCollapsed: true,
          isDense: true,
          constraints: BoxConstraints(),
          filled: false,
          fillColor: Colors.transparent,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: EdgeInsets.zero,
        ),
        onSubmitted: (_) => _submit(),
      ),
    );
    final confirmBtn = DesktopIconButton(
      icon: DesktopIcons.check,
      size: 30,
      iconSize: 15,
      color: skin.accent,
      tooltip: l10n.filesConfirm,
      onPressed: _submit,
    );
    final cancelBtn = DesktopIconButton(
      icon: DesktopIcons.close,
      size: 30,
      iconSize: 15,
      color: skin.text3,
      tooltip: l10n.filesCancel,
      onPressed: _cancel,
    );
    final content =
        widget.compact
            ? Row(
              children: [
                const SizedBox(width: _FileColumns.tick + _FileColumns.gap),
                SizedBox(
                  width: _FileColumns.icon,
                  child: Center(
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: DesktopPalette.kindFolder.withValues(
                          alpha: 0.15,
                        ),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        DesktopIcons.folder,
                        size: 17,
                        color: DesktopPalette.kindFolder,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: _FileColumns.gap),
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: editorBox,
                  ),
                ),
                const SizedBox(width: 8),
                confirmBtn,
                const SizedBox(width: 2),
                cancelBtn,
              ],
            )
            : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  DesktopIcons.folder,
                  size: 34,
                  color: DesktopPalette.kindFolder,
                ),
                const SizedBox(height: 10),
                editorBox,
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [confirmBtn, const SizedBox(width: 4), cancelBtn],
                ),
              ],
            );
    return Container(
      constraints: BoxConstraints(minHeight: widget.compact ? 58 : 176),
      margin: widget.compact ? const EdgeInsets.only(bottom: 4) : null,
      padding:
          widget.compact
              ? const EdgeInsets.symmetric(horizontal: 11, vertical: 6)
              : const EdgeInsets.fromLTRB(12, 14, 12, 12),
      decoration: BoxDecoration(
        color: skin.accentWash(0.08),
        borderRadius: BorderRadius.circular(DesktopMetrics.radius),
        border: Border.all(color: skin.accentWash(0.32)),
      ),
      child: content,
    );
  }
}

class _DesktopDraftFolderTile extends StatelessWidget {
  const _DesktopDraftFolderTile({
    required this.defaultName,
    required this.onSubmit,
    required this.onCancel,
  });

  final String defaultName;
  final ValueChanged<String> onSubmit;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) => _DesktopDraftFolderEditor(
    defaultName: defaultName,
    onSubmit: onSubmit,
    onCancel: onCancel,
    compact: false,
  );
}

// ── 共用小工具 ────────────────────────────────────────────────────────

IconData _fileIcon(FileNode node) {
  if (node.isFolder) {
    return DesktopIcons.folderFilled;
  }
  final type = node.nodeType.toUpperCase();
  final mime = (node.mimeType ?? '').toLowerCase();
  if (type == 'IMAGE' || mime.startsWith('image/')) {
    return DesktopIcons.image;
  }
  if (type == 'VIDEO' || mime.startsWith('video/')) {
    return DesktopIcons.film;
  }
  if (type == 'AUDIO' || mime.startsWith('audio/')) {
    return DesktopIcons.music;
  }
  if (type == 'DOCUMENT' || mime.contains('pdf')) {
    return DesktopIcons.book;
  }
  if (type == 'ARCHIVE' || mime.contains('zip') || mime.contains('tar')) {
    return DesktopIcons.folder;
  }
  return DesktopIcons.file;
}

bool _hasFileThumbnail(FileNode node) {
  if (node.isFolder) {
    return false;
  }
  final mime = node.mimeType?.toLowerCase() ?? '';
  return (node.coverFileId?.isNotEmpty ?? false) || mime.startsWith('image/');
}

Color _fileTone(FileNode node, DesktopSkin skin) {
  final dark = skin.isDark;
  if (node.isFolder) {
    return dark ? DesktopPalette.kindFolder : DesktopPalette.kindFolderLight;
  }
  final type = node.nodeType.toUpperCase();
  final mime = (node.mimeType ?? '').toLowerCase();
  if (type == 'IMAGE' || mime.startsWith('image/')) {
    return dark ? DesktopPalette.kindImage : DesktopPalette.kindImageLight;
  }
  if (type == 'VIDEO' || mime.startsWith('video/')) {
    return dark ? DesktopPalette.kindVideo : DesktopPalette.kindVideoLight;
  }
  if (type == 'AUDIO' || mime.startsWith('audio/')) {
    return dark ? DesktopPalette.kindAudio : DesktopPalette.kindAudioLight;
  }
  if (mime.contains('pdf') || type == 'DOCUMENT') {
    return dark
        ? DesktopPalette.kindDocument
        : DesktopPalette.kindDocumentLight;
  }
  if (type == 'ARCHIVE' || mime.contains('zip') || mime.contains('tar')) {
    return dark ? DesktopPalette.kindArchive : DesktopPalette.kindArchiveLight;
  }
  if (mime.startsWith('text/') || type == 'TEXT') {
    return dark ? DesktopPalette.kindText : DesktopPalette.kindTextLight;
  }
  return skin.text2;
}

/// 行副标题：目录显示直接子项数（样例 `Files.tsx` 的 `childCount`），
/// 文件显示类型标签。
String _fileSubtitle(AppLocalizations l10n, FileNode node) {
  if (node.isFolder) {
    return l10n.desktopFilesItemCount(node.childCount);
  }
  final kind = _fileKindLabel(l10n, node);
  final uploader = node.uploaderName?.trim();
  if (node.spaceType == SpaceType.shared &&
      uploader != null &&
      uploader.isNotEmpty) {
    return '$kind · ${l10n.desktopFilesAddedBy(uploader)}';
  }
  if (node.spaceType == SpaceType.shared) {
    return '$kind · ${l10n.desktopFilesAddedBy(l10n.filesSharedSpaceMember)}';
  }
  return kind;
}

String _fileKindLabel(AppLocalizations l10n, FileNode node) {
  if (node.isFolder) {
    return l10n.desktopFilesKindFolder;
  }
  final type = node.nodeType.toUpperCase();
  final mime = node.mimeType ?? '';
  if (type == 'IMAGE' || mime.startsWith('image/')) {
    return l10n.desktopFilesKindImage;
  }
  if (type == 'VIDEO' || mime.startsWith('video/')) {
    return l10n.desktopFilesKindVideo;
  }
  if (type == 'AUDIO' || mime.startsWith('audio/')) {
    return l10n.desktopFilesKindAudio;
  }
  if (type == 'DOCUMENT') {
    return mime.contains('pdf')
        ? 'PDF · ${l10n.desktopFilesKindDocument}'
        : l10n.desktopFilesKindDocument;
  }
  if (mime.contains('zip') || mime.contains('tar') || type == 'ARCHIVE') {
    return l10n.desktopFilesKindArchive;
  }
  if (mime.startsWith('text/')) {
    return l10n.desktopFilesKindText;
  }
  return l10n.desktopFilesKindOther;
}

/// 列表"更新时间"列：样例用 Today / Yesterday / 短月日，不写完整年-月-日。
String _formatModified(BuildContext context, DateTime? value) {
  if (value == null) {
    return '—';
  }
  final local = value.toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final that = DateTime(local.year, local.month, local.day);
  final diff = today.difference(that).inDays;
  final l10n = AppLocalizations.of(context);
  if (diff <= 0) {
    return l10n.desktopFilesDateToday;
  }
  if (diff == 1) {
    return l10n.desktopFilesDateYesterday;
  }
  return MaterialLocalizations.of(context).formatShortMonthDay(local);
}

String _formatDate(DateTime? value) {
  if (value == null) {
    return '—';
  }
  final local = value.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  return '${local.year}-$month-$day';
}

String _sectionTitle(AppLocalizations l10n, FileManagerSection section) =>
    switch (section) {
      FileManagerSection.recent => l10n.filesRecent,
      FileManagerSection.favorites => l10n.filesFavorites,
      FileManagerSection.recycleBin => l10n.filesRecycleBin,
      FileManagerSection.sharedSpace => l10n.filesSharedSpace,
      FileManagerSection.sharedWithMe => l10n.filesSharedWithMe,
      FileManagerSection.myShares => l10n.desktopFilesSharedByMe,
      FileManagerSection.shareManagement => l10n.filesShareManagement,
      FileManagerSection.externalStorage => l10n.filesExternalStorage,
      FileManagerSection.importTasks => l10n.filesImportTasks,
      FileManagerSection.uploadQueue => l10n.filesUploadQueue,
      FileManagerSection.storageStats => l10n.filesStorageStats,
      FileManagerSection.allFiles => l10n.desktopFilesAll,
    };

/// 样例 `.drop-veil`：70% 底色 + σ14 背景模糊 + 虚线呼吸框。
///
/// `position:absolute; inset:0; z-index:95; background:bg 70%;
/// backdrop-filter:blur(14px); transition:opacity .3s`，内部框
/// `padding 70/110; border:2px dashed accent; radius:30`，整体 2s 呼吸到 1.03。
/// 外层 `pointer-events: none`，拖放事件仍归 `DropTarget`。
class _DropVeil extends StatefulWidget {
  const _DropVeil({required this.target});

  final String target;

  @override
  State<_DropVeil> createState() => _DropVeilState();
}

class _DropVeilState extends State<_DropVeil>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breathe = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _breathe.stop();
      return;
    }
    if (!_breathe.isAnimating) {
      _breathe.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _breathe.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    // 样例是 `border: 2px dashed var(--accent)`，Flutter 没有内置虚线描边，
    // 用路径测长后逐段抽出来画。
    final box = CustomPaint(
      foregroundPainter: _DashedRoundedBorder(
        color: skin.accent,
        radius: 30,
        strokeWidth: 2,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 110, vertical: 70),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(30)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(DesktopIcons.upload, size: 34, color: skin.accent),
            const SizedBox(height: 10),
            Text(
              l10n.desktopFilesDropToUpload,
              style: DesktopType.displaySm(skin.accent),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.desktopFilesDropTarget(widget.target),
              style: DesktopType.caption(skin.text2),
            ),
          ],
        ),
      ),
    );
    final solid = LowPerfScope.disablesBlur(context);
    final overlayBody = ColoredBox(
      color: skin.bg.withValues(alpha: solid ? 0.94 : 0.7),
      child: Center(
        child:
            reduce
                ? box
                : AnimatedBuilder(
                  animation: _breathe,
                  builder:
                      (context, child) => Transform.scale(
                        // 50% 处 scale 1.03（`@keyframes breathe`）。
                        scale:
                            1 +
                            0.03 * Curves.easeInOut.transform(_breathe.value),
                        child: child,
                      ),
                  child: box,
                ),
      ),
    );
    return IgnorePointer(
      child:
          solid
              ? overlayBody
              : ClipRect(
                child: BackdropFilter.grouped(
                  filterConfig: ImageFilterConfig(
                    desktopGlassFilter(blur: 14, saturation: 1),
                  ),
                  child: overlayBody,
                ),
              ),
    );
  }
}

/// 圆角虚线描边：按路径长度切段，段间留空。
///
/// 样例 `.drop-veil > div` 用的是 `border: 2px dashed`，Flutter 只有实线，
/// 只能自己画。
class _DashedRoundedBorder extends CustomPainter {
  const _DashedRoundedBorder({
    required this.color,
    required this.radius,
    this.strokeWidth = 2,
  });

  final Color color;
  final double radius;
  final double strokeWidth;

  /// 虚线段长与间隔（CSS `dashed` 在 2px 边宽下约 3:1）。
  static const double _dashLength = 9;
  static const double _gapLength = 7;

  @override
  void paint(Canvas canvas, Size size) {
    final outline =
        Path()..addRRect(
          RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
        );
    final paint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..color = color;
    for (final metric in outline.computeMetrics()) {
      var start = 0.0;
      while (start < metric.length) {
        final end = math.min(start + _dashLength, metric.length);
        canvas.drawPath(metric.extractPath(start, end), paint);
        start = end + _gapLength;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRoundedBorder oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.radius != radius ||
      oldDelegate.strokeWidth != strokeWidth;
}
