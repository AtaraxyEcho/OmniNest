part of 'file_browser_page.dart';

enum _TabletFileKindFilter { all, images, videos, audio, docs, folders }

/// 平板 Visual System v2 文件三栏主从工作台（严格对齐原型 `tablet-v2.css` 第 10 节 `.tb-files-grid`）。
///
/// - Dark Glass / Solid：通栏全高统一三栏网格（`border-top` + `1px` 竖向细分隔线，无三张独立圆角浮卡与外缝）；
/// - Light Glass：单个 `r=20` 透亮日光晶体大容器浮于动态壁纸上，内部三栏采用 0.60 / 0.74 / 0.66 三级白玻璃阶梯；
/// - `> 1020dp`：左 `196px`（位置 + 带彩色圆点与计数的类型 + 底部存储）| 中 `1fr`（面包屑 + 内联工具钮 + 5 列表格/卡片网格）| 右 `292px`（4:3 预览 + 24px 衬线文件名 + 无框细线 KV + 38px 药丸动作行）；
/// - `<= 1020dp`：双栏（`184px` | `1fr`），点选文件时右侧滑出预览抽屉（带 34px 圆形关闭钮）。
class _FileTabletV2Workbench extends ConsumerStatefulWidget {
  const _FileTabletV2Workbench({
    required this.state,
    required this.onOpenSection,
  });

  final FileBrowserState state;
  final ValueChanged<FileManagerSection> onOpenSection;

  @override
  ConsumerState<_FileTabletV2Workbench> createState() =>
      _FileTabletV2WorkbenchState();
}

class _FileTabletV2WorkbenchState
    extends ConsumerState<_FileTabletV2Workbench> {
  String _searchQuery = '';
  _TabletFileKindFilter _kindFilter = _TabletFileKindFilter.all;
  bool _gridView = false;

  @override
  void didUpdateWidget(covariant _FileTabletV2Workbench oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 切换分区、空间或目录时自动清空陈旧搜索词与类型筛选，避免新目录呈现假空状态。
    if (oldWidget.state.section != widget.state.section ||
        oldWidget.state.spaceType != widget.state.spaceType ||
        oldWidget.state.parentId != widget.state.parentId) {
      _searchQuery = '';
      _kindFilter = _TabletFileKindFilter.all;
    }
  }

  static bool _isImageNode(FileNode node) {
    if (node.isFolder) return false;
    final mime = (node.mimeType ?? '').toLowerCase();
    final name = node.name.toLowerCase();
    return mime.startsWith('image/') ||
        name.endsWith('.jpg') ||
        name.endsWith('.jpeg') ||
        name.endsWith('.png') ||
        name.endsWith('.webp') ||
        name.endsWith('.heic') ||
        name.endsWith('.gif');
  }

  static bool _isVideoNode(FileNode node) {
    if (node.isFolder) return false;
    final mime = (node.mimeType ?? '').toLowerCase();
    final name = node.name.toLowerCase();
    return mime.startsWith('video/') ||
        name.endsWith('.mp4') ||
        name.endsWith('.mkv') ||
        name.endsWith('.mov') ||
        name.endsWith('.webm');
  }

  static bool _isAudioNode(FileNode node) {
    if (node.isFolder) return false;
    final mime = (node.mimeType ?? '').toLowerCase();
    final name = node.name.toLowerCase();
    return mime.startsWith('audio/') ||
        name.endsWith('.mp3') ||
        name.endsWith('.flac') ||
        name.endsWith('.wav') ||
        name.endsWith('.m4a') ||
        name.endsWith('.ogg');
  }

  static bool _isDocNode(FileNode node) {
    if (node.isFolder) return false;
    final mime = (node.mimeType ?? '').toLowerCase();
    final name = node.name.toLowerCase();
    return mime.contains('pdf') ||
        mime.startsWith('text/') ||
        name.endsWith('.pdf') ||
        name.endsWith('.epub') ||
        name.endsWith('.md') ||
        name.endsWith('.txt') ||
        name.endsWith('.docx') ||
        name.endsWith('.xlsx') ||
        name.endsWith('.pptx');
  }

  bool _matchesKind(FileNode node, _TabletFileKindFilter filter) {
    return switch (filter) {
      _TabletFileKindFilter.all => true,
      _TabletFileKindFilter.images => _isImageNode(node),
      _TabletFileKindFilter.videos => _isVideoNode(node),
      _TabletFileKindFilter.audio => _isAudioNode(node),
      _TabletFileKindFilter.docs => _isDocNode(node),
      _TabletFileKindFilter.folders => node.isFolder,
    };
  }

  int _countForKind(List<FileNode> source, _TabletFileKindFilter filter) {
    if (filter == _TabletFileKindFilter.all) return source.length;
    var count = 0;
    for (final node in source) {
      if (_matchesKind(node, filter)) count++;
    }
    return count;
  }

  List<FileNode> _filteredNodes(List<FileNode> source) {
    final query = _searchQuery.trim().toLowerCase();
    return source
        .where((node) {
          if (query.isNotEmpty && !node.name.toLowerCase().contains(query)) {
            return false;
          }
          return _matchesKind(node, _kindFilter);
        })
        .toList(growable: false);
  }

  String _kindLabel(BuildContext context, FileNode node) {
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    if (node.isFolder) return isZh ? '文件夹' : 'Folder';
    if (_isImageNode(node)) return isZh ? '图片' : 'Image';
    if (_isVideoNode(node)) return isZh ? '视频' : 'Video';
    if (_isAudioNode(node)) return isZh ? '音频' : 'Audio';
    final name = node.name.toLowerCase();
    if ((node.mimeType ?? '').toLowerCase().contains('pdf') ||
        name.endsWith('.pdf')) {
      return 'PDF';
    }
    if (_isDocNode(node)) return isZh ? '文档' : 'Document';
    final dot = node.name.lastIndexOf('.');
    if (dot > 0 && dot + 1 < node.name.length) {
      final ext = node.name.substring(dot + 1).toUpperCase();
      if (ext.length <= 5) return ext;
    }
    return isZh ? '文件' : 'File';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = widget.state;
    final controller = ref.read(fileBrowserControllerProvider.notifier);
    final accent = ref.watch(
      desktopAppearanceProvider.select((value) => value.accent),
    );
    final tb = TabletV2Tokens.of(context, accent: accent);
    final mediaSize = MediaQuery.sizeOf(context);
    final gutter = TabletV2Tokens.gutterFor(mediaSize.width);
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    // 10–11 寸常见横屏平板（1024–1239dp）减去 72px 全局轨与 184px 文件侧栏后，
    // 默认收起 292px 右侧检查器以保障中间文件列表宽敞不截断，点选文件时再平滑滑出。
    final showRightInspector = mediaSize.width >= 1240;
    final sidebarWidth = showRightInspector ? 196.0 : 184.0;
    final visibleNodes = _filteredNodes(state.visibleNodes);
    final inspected = state.inspectedNode;
    final isLightGlass =
        tb.isLight &&
        (!tb.isSolid || BackdropVisualScope.of(context).isCustomBackdrop);
    final noBlur = tb.isSolid || LowPerfScope.disablesBlur(context);

    final capabilities = ref.watch(userCapabilitiesProvider);
    final canWrite =
        capabilities.canContributeContent &&
        (state.section == FileManagerSection.allFiles ||
            state.section == FileManagerSection.sharedSpace);
    final canUpload = canWrite;
    final spaceSubtitle =
        state.section == FileManagerSection.sharedSpace
            ? 'OmniCloud · ${l10n.filesSharedSpace}'
            : 'OmniCloud · ${l10n.filesHomeTabMyFiles}';

    // 三个窗格各自底色：Light Glass 按原型 0.60/0.74/0.66 三级阶梯；
    // Light Solid（无壁纸）/ Dark Glass / Dark Solid 保持通透画布配合 1px 竖线分隔。
    final sideBg =
        isLightGlass ? TabletV2Tokens.lightFilesSideBg : Colors.transparent;
    final centerBg =
        isLightGlass ? TabletV2Tokens.lightFilesCenterBg : Colors.transparent;
    final previewBg =
        isLightGlass ? TabletV2Tokens.lightFilesPreviewBg : Colors.transparent;

    Widget wrapPaneSurface(Color bg, Widget child) {
      if (!isLightGlass || noBlur) {
        return ColoredBox(color: bg, child: child);
      }
      return MobileEnvBlur(
        sigma: 28,
        saturation: 1.85,
        child: ColoredBox(color: bg, child: child),
      );
    }

    final Widget threePaneRow = Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. 左侧来源/类型/存储栏
        SizedBox(
          width: sidebarWidth,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(right: BorderSide(color: tb.line)),
            ),
            child: wrapPaneSurface(
              sideBg,
              _buildSidebar(
                context,
                l10n: l10n,
                tokens: tb,
                state: state,
                controller: controller,
                leftPad: isLightGlass ? 12.0 : gutter,
              ),
            ),
          ),
        ),
        // 2. 中间面包屑与列表/网格主区
        Expanded(
          child: wrapPaneSurface(
            centerBg,
            _buildCenterPane(
              context,
              l10n: l10n,
              tokens: tb,
              state: state,
              controller: controller,
              visibleNodes: visibleNodes,
              showRightInspector: showRightInspector,
              canWrite: canWrite,
              canUpload: canUpload,
              narrowTable: !showRightInspector,
            ),
          ),
        ),
        // 3. 右侧 292px 常驻预览/检查栏（>1020dp 显示）
        if (showRightInspector)
          SizedBox(
            width: 292,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(left: BorderSide(color: tb.line)),
              ),
              child: wrapPaneSurface(
                previewBg,
                _buildInspectorPane(
                  context,
                  l10n: l10n,
                  tokens: tb,
                  state: state,
                  controller: controller,
                  inspected: inspected,
                  rightPad: isLightGlass ? 20.0 : gutter,
                  showCloseButton: false,
                ),
              ),
            ),
          ),
      ],
    );

    final drawerWidth = (mediaSize.width * 0.82).clamp(280.0, 320.0);
    final showPortraitDrawer = !showRightInspector && inspected != null;
    final Widget workspaceStack = Stack(
      fit: StackFit.expand,
      children: [
        threePaneRow,
        // 竖屏 / 窄平板（<=1020dp）：点击模糊遮罩关闭右侧滑出预览抽屉（对齐 tablet-v2.css:2182-2204）
        if (showPortraitDrawer)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => controller.inspectNode(null),
              child:
                  LowPerfScope.isLowPerf(context)
                      ? ColoredBox(
                        color: Colors.black.withValues(
                          alpha: tb.isLight ? 0.24 : 0.44,
                        ),
                      )
                      : ClipRect(
                        child: BackdropFilter(
                          filter: ui.ImageFilter.blur(
                            sigmaX: 12,
                            sigmaY: 12,
                            tileMode: TileMode.clamp,
                          ),
                          child: ColoredBox(
                            color: Colors.black.withValues(
                              alpha: tb.isLight ? 0.20 : 0.38,
                            ),
                          ),
                        ),
                      ),
            ),
          ),
        if (!showRightInspector)
          AnimatedPositioned(
            duration: MotionToken.reduced(context, MotionToken.sheetEnter),
            curve: MotionToken.easeOutMobile,
            top: 0,
            bottom: 0,
            right: showPortraitDrawer ? 0 : -drawerWidth - 16,
            width: drawerWidth,
            child: IgnorePointer(
              ignoring: !showPortraitDrawer,
              child: ClipRect(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color:
                        isLightGlass
                            ? TabletV2Tokens.photoWindowInk.withValues(
                              alpha: 0.90,
                            )
                            : (!tb.isSolid && !noBlur
                                ? (tb.panelDenseColor ?? tb.pageBg)
                                : tb.pageBg),
                    border: Border(left: BorderSide(color: tb.line2)),
                    boxShadow: tb.panelShadows,
                  ),
                  child:
                      inspected == null
                          ? const SizedBox.shrink()
                          : ((!tb.isSolid && !noBlur)
                              ? MobileEnvBlur(
                                sigma: tb.blurSigma,
                                saturation: tb.blurSaturation,
                                child: _buildInspectorPane(
                                  context,
                                  l10n: l10n,
                                  tokens: tb,
                                  state: state,
                                  controller: controller,
                                  inspected: inspected,
                                  rightPad: 20,
                                  showCloseButton: true,
                                ),
                              )
                              : _buildInspectorPane(
                                context,
                                l10n: l10n,
                                tokens: tb,
                                state: state,
                                controller: controller,
                                inspected: inspected,
                                rightPad: 20,
                                showCloseButton: true,
                              )),
                ),
              ),
            ),
          ),
        if (state.hasSelection)
          Positioned(
            left: sidebarWidth + 14,
            right: showRightInspector ? 306 : 16,
            bottom: 12,
            child: _MobileStickyBatchBar(state: state),
          ),
      ],
    );

    final Widget gridContainer =
        isLightGlass
            ? Padding(
              padding: EdgeInsets.fromLTRB(
                gutter,
                0,
                gutter,
                safeBottom > 20 ? safeBottom : 20,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: tb.panelBorder),
                  boxShadow: tb.panelShadows,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: workspaceStack,
                ),
              ),
            )
            : DecoratedBox(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: tb.line)),
              ),
              child: workspaceStack,
            );

    return Column(
      key: const ValueKey<String>('omninest.tablet.files-workbench'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          child: TabletTopbar(
            title: l10n.mobileNavFiles,
            subtitle: spaceSubtitle,
            searchPlaceholder: l10n.filesSearch,
            searchValue: _searchQuery,
            onSearchChanged: (value) => setState(() => _searchQuery = value),
          ),
        ),
        Expanded(child: gridContainer),
      ],
    );
  }

  Widget _buildSidebar(
    BuildContext context, {
    required AppLocalizations l10n,
    required TabletV2Tokens tokens,
    required FileBrowserState state,
    required FileBrowserController controller,
    required double leftPad,
  }) {
    final user = ref.watch(authSessionProvider).value?.user;
    final canManageSystemConfig =
        user?.permissions.contains('system:config:manage') ?? false;
    final sources =
        <({FileManagerSection section, String label, OmniIconsData icon})>[
          (
            section: FileManagerSection.allFiles,
            label: l10n.filesHomeTabMyFiles,
            icon: OmniIcons.folder,
          ),
          (
            section: FileManagerSection.sharedSpace,
            label: l10n.filesSharedSpace,
            icon: OmniIcons.users,
          ),
          (
            section: FileManagerSection.recent,
            label: l10n.filesRecent,
            icon: OmniIcons.clock,
          ),
          (
            section: FileManagerSection.favorites,
            label: l10n.filesFavorites,
            icon: OmniIcons.heart,
          ),
          (
            section: FileManagerSection.myShares,
            label: l10n.filesMyShares,
            icon: OmniIcons.share,
          ),
          (
            section: FileManagerSection.sharedWithMe,
            label: l10n.filesSharedWithMe,
            icon: OmniIcons.users,
          ),
          if (canManageSystemConfig) ...[
            (
              section: FileManagerSection.externalStorage,
              label: l10n.filesExternalStorage,
              icon: OmniIcons.cloud,
            ),
            (
              section: FileManagerSection.importTasks,
              label: l10n.filesImportTasks,
              icon: OmniIcons.download,
            ),
          ],
          (
            section: FileManagerSection.uploadQueue,
            label: l10n.filesUploadQueue,
            icon: OmniIcons.upload,
          ),
          (
            section: FileManagerSection.recycleBin,
            label: l10n.filesRecycleBin,
            icon: OmniIcons.trash,
          ),
        ];

    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final kinds =
        <({_TabletFileKindFilter kind, String label, Color dotColor})>[
          (
            kind: _TabletFileKindFilter.all,
            label: isZh ? '全部类型' : 'All kinds',
            dotColor: tokens.panelMuted,
          ),
          (
            kind: _TabletFileKindFilter.images,
            label: l10n.modulePhotosTitle,
            dotColor: TabletV2Tokens.kindDotImage,
          ),
          (
            kind: _TabletFileKindFilter.videos,
            label: l10n.moduleMoviesTitle,
            dotColor: TabletV2Tokens.kindDotVideo,
          ),
          (
            kind: _TabletFileKindFilter.audio,
            label: l10n.moduleMusicTitle,
            dotColor: TabletV2Tokens.kindDotAudio,
          ),
          (
            kind: _TabletFileKindFilter.docs,
            label: isZh ? '文档' : 'Docs',
            dotColor: TabletV2Tokens.kindDotDocument,
          ),
          (
            kind: _TabletFileKindFilter.folders,
            label: isZh ? '文件夹' : 'Folders',
            dotColor: TabletV2Tokens.kindDotFolder,
          ),
        ];

    final stats = state.storageStats;
    final usedText = stats == null ? '—' : formatFileSize(stats.usedBytes);
    final hasQuota = stats != null && stats.quotaBytes > 0;
    final quotaText =
        hasQuota
            ? ' / ${formatFileSize(stats.quotaBytes)}'
            : ' · ${l10n.filesStorageQuotaUnlimited}';
    final ratio = hasQuota ? stats.usageRatio.clamp(0.0, 1.0) : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(leftPad, 14, 12, 10),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
                child: Text(
                  (isZh ? '位置' : 'LOCATIONS').toUpperCase(),
                  style: TextStyle(
                    color: tokens.panelMuted,
                    fontSize: AppTypography.labelMicro,
                    letterSpacing: 1.3,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              for (final src in sources)
                _SidebarNavTile(
                  label: src.label,
                  icon: src.icon,
                  selected: state.section == src.section,
                  tokens: tokens,
                  onTap: () {
                    setState(() => _kindFilter = _TabletFileKindFilter.all);
                    unawaited(
                      _runFileAction(
                        context,
                        () => controller.loadSection(src.section),
                      ),
                    );
                  },
                ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
                child: Text(
                  (isZh ? '类型' : 'KINDS').toUpperCase(),
                  style: TextStyle(
                    color: tokens.panelMuted,
                    fontSize: AppTypography.labelMicro,
                    letterSpacing: 1.3,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              for (final k in kinds)
                _SidebarKindTile(
                  label: k.label,
                  dotColor: k.dotColor,
                  count: _countForKind(state.visibleNodes, k.kind),
                  selected: _kindFilter == k.kind,
                  tokens: tokens,
                  onTap: () {
                    final nextKind =
                        _kindFilter == k.kind
                            ? _TabletFileKindFilter.all
                            : k.kind;
                    setState(() => _kindFilter = nextKind);
                    // 个人空间主列表下同步调用服务端分类过滤，避免仅过滤已加载首屏 10 条。
                    if (state.section == FileManagerSection.allFiles &&
                        state.spaceType != 'SHARED') {
                      final serverCategory = switch (nextKind) {
                        _TabletFileKindFilter.all =>
                          FileBrowserFileCategory.all,
                        _TabletFileKindFilter.images =>
                          FileBrowserFileCategory.image,
                        _TabletFileKindFilter.videos =>
                          FileBrowserFileCategory.video,
                        _TabletFileKindFilter.audio =>
                          FileBrowserFileCategory.audio,
                        _TabletFileKindFilter.docs =>
                          FileBrowserFileCategory.document,
                        _TabletFileKindFilter.folders =>
                          FileBrowserFileCategory.folders,
                      };
                      unawaited(
                        _runFileAction(
                          context,
                          () => controller.setFileCategory(serverCategory),
                        ),
                      );
                    }
                  },
                ),
            ],
          ),
        ),
        Divider(height: 1, color: tokens.line),
        InkWell(
          onTap: () {
            setState(() => _kindFilter = _TabletFileKindFilter.all);
            unawaited(
              _runFileAction(
                context,
                () => controller.loadSection(FileManagerSection.storageStats),
              ),
            );
          },
          child: Container(
            color:
                state.section == FileManagerSection.storageStats
                    ? tokens.selFill
                    : Colors.transparent,
            padding: EdgeInsets.fromLTRB(leftPad + 6, 12, 14, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.desktopStorage,
                  style: TextStyle(
                    color: tokens.panelInk,
                    fontSize: AppTypography.labelSmall,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (hasQuota) ...[
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 3,
                      backgroundColor: tokens.line2,
                      color: tokens.progAccent,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  '$usedText$quotaText',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tokens.panelMuted,
                    fontSize: AppTypography.labelMicro,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCenterPane(
    BuildContext context, {
    required AppLocalizations l10n,
    required TabletV2Tokens tokens,
    required FileBrowserState state,
    required FileBrowserController controller,
    required List<FileNode> visibleNodes,
    required bool showRightInspector,
    required bool canWrite,
    required bool canUpload,
    required bool narrowTable,
  }) {
    // 存储统计虽被旧桌面检视器归入 sectionHasFileList，但在平板 v2 工作台中栏
    // 需渲染 _HostedStorageStatsPage 而非文件表格。
    final hasFileList =
        state.section != FileManagerSection.storageStats &&
        FilesInspectorAdaptive.sectionHasFileList(state.section);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 顶部面包屑 + 32×32 内联动作钮（对齐原型 .tb-ftab-bar / .tb-ftab-acts）
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 10),
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _BreadcrumbPill(
                        label: _sectionTitle(l10n, state.section),
                        active: state.breadcrumbs.isEmpty,
                        tokens: tokens,
                        onTap:
                            state.breadcrumbs.isEmpty
                                ? null
                                : () => unawaited(
                                  _runFileAction(context, controller.goToRoot),
                                ),
                      ),
                      for (var i = 0; i < state.breadcrumbs.length; i++) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: OmniIcon(
                            icon: OmniIcons.chevron,
                            size: 13,
                            color: tokens.panelMuted,
                          ),
                        ),
                        _BreadcrumbPill(
                          label: state.breadcrumbs[i].name,
                          active: i == state.breadcrumbs.length - 1,
                          tokens: tokens,
                          onTap:
                              i == state.breadcrumbs.length - 1
                                  ? null
                                  : () => unawaited(
                                    _runFileAction(
                                      context,
                                      () => controller.goToBreadcrumb(i),
                                    ),
                                  ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (hasFileList) ...[
                const SizedBox(width: 12),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (canWrite) ...[
                      _ToolbarSquareButton(
                        tooltip: l10n.filesNewFolder,
                        icon: OmniIcons.folder,
                        tokens: tokens,
                        onTap:
                            () => unawaited(
                              showNewFolderNameDialog(
                                context,
                                controller,
                                state,
                              ),
                            ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    if (canUpload) ...[
                      _ToolbarSquareButton(
                        tooltip: l10n.filesUploadFile,
                        icon: OmniIcons.upload,
                        tokens: tokens,
                        onTap:
                            () => unawaited(
                              _pickAndUploadFiles(context, controller),
                            ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    if (state.uploadQueueBadgeCount > 0) ...[
                      MobilePressable(
                        semanticLabel: l10n.filesUploadQueue,
                        onTap:
                            () => unawaited(
                              _runFileAction(
                                context,
                                () => controller.loadSection(
                                  FileManagerSection.uploadQueue,
                                ),
                              ),
                            ),
                        child: Container(
                          height: 32,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: tokens.selFill,
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(color: tokens.line2),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              OmniIcon(
                                icon: OmniIcons.upload,
                                size: 14,
                                color: tokens.accText,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                '${state.uploadQueueBadgeCount}',
                                style: TextStyle(
                                  color: tokens.accText,
                                  fontSize: AppTypography.labelSmall,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    _ToolbarSquareButton(
                      tooltip: l10n.filesViewList,
                      icon: OmniIcons.list,
                      tokens: tokens,
                      active: !_gridView,
                      onTap: () => setState(() => _gridView = false),
                    ),
                    const SizedBox(width: 6),
                    _ToolbarSquareButton(
                      tooltip: l10n.filesViewGrid,
                      icon: OmniIcons.grid,
                      tokens: tokens,
                      active: _gridView,
                      onTap: () => setState(() => _gridView = true),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child:
              !hasFileList
                  ? _buildSpecialSection(context, state, controller)
                  : state.isBusy && visibleNodes.isEmpty
                  ? const Center(child: AppLoading())
                  : visibleNodes.isEmpty
                  ? Center(
                    child: EnvEmptyState(
                      icon: OmniIcons.folder,
                      title: l10n.filesEmpty,
                      message: l10n.filesFolderEmpty,
                    ),
                  )
                  : RefreshIndicator(
                    color: tokens.progAccent,
                    onRefresh:
                        () => _runFileAction(
                          context,
                          () => controller.loadSection(
                            state.section,
                            background: true,
                          ),
                        ),
                    child: NotificationListener<ScrollNotification>(
                      onNotification: (notification) {
                        if (notification.depth != 0 ||
                            notification.metrics.axis != Axis.vertical ||
                            notification is! ScrollUpdateNotification) {
                          return false;
                        }
                        if (notification.metrics.extentAfter < 240 &&
                            !state.isBusy) {
                          _triggerLoadMoreForSection(
                            context,
                            state,
                            controller,
                          );
                        }
                        return false;
                      },
                      child:
                          _gridView
                              ? _buildGridBody(
                                context,
                                tokens: tokens,
                                state: state,
                                controller: controller,
                                nodes: visibleNodes,
                                showRightInspector: showRightInspector,
                              )
                              : _buildTableBody(
                                context,
                                l10n: l10n,
                                tokens: tokens,
                                state: state,
                                controller: controller,
                                nodes: visibleNodes,
                                showRightInspector: showRightInspector,
                                narrowTable: narrowTable,
                              ),
                    ),
                  ),
        ),
      ],
    );
  }

  Widget _buildSpecialSection(
    BuildContext context,
    FileBrowserState state,
    FileBrowserController controller,
  ) {
    // 特殊分区（与他人共享 / 我的分享 / 上传队列 / 存储统计）位于浅色晶体白纸上，
    // 强制关闭开放壁纸文字极性，杜绝浅色玻璃+暗壁纸下出现白底白字。
    final child = _FileSectionBody(state: state);
    if (TabletV2Tokens.of(context).isLight) {
      return BackdropVisualScope(
        data: BackdropVisualData.inactive,
        child: child,
      );
    }
    return child;
  }

  void _triggerLoadMoreForSection(
    BuildContext context,
    FileBrowserState state,
    FileBrowserController controller,
  ) {
    switch (state.section) {
      case FileManagerSection.allFiles:
      case FileManagerSection.sharedSpace:
        unawaited(_runFileAction(context, controller.loadMoreFiles));
      case FileManagerSection.recent:
        unawaited(_runFileAction(context, controller.loadMoreRecentFiles));
      case FileManagerSection.favorites:
        unawaited(_runFileAction(context, controller.loadMoreFavoriteFiles));
      case FileManagerSection.recycleBin:
        unawaited(_runFileAction(context, controller.loadMoreRecycleBin));
      default:
        break;
    }
  }

  void _handleNodeTap(
    BuildContext context, {
    required FileBrowserState state,
    required FileBrowserController controller,
    required FileNode node,
    required bool showRightInspector,
  }) {
    if (state.hasSelection) {
      controller.toggleSelection(node.id);
      return;
    }
    // 回收站节点已软删除：仅在右侧检视器选中供还原/永久删除，不允许进入目录或打开预览。
    if (state.section == FileManagerSection.recycleBin) {
      controller.inspectNode(node.id);
      return;
    }
    // 原型 Files.tsx：单击文件夹先在右栏选中检查属性，再次点击进入目录。
    if (node.isFolder) {
      if (state.inspectedFileId == node.id) {
        unawaited(_runFileAction(context, () => controller.openFolder(node)));
      } else {
        controller.inspectNode(node.id);
      }
      return;
    }
    if (state.inspectedFileId == node.id) {
      _openFilePreview(context, node);
    } else {
      controller.inspectNode(node.id);
    }
  }

  Widget _buildTableBody(
    BuildContext context, {
    required AppLocalizations l10n,
    required TabletV2Tokens tokens,
    required FileBrowserState state,
    required FileBrowserController controller,
    required List<FileNode> nodes,
    required bool showRightInspector,
    required bool narrowTable,
  }) {
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final dateFormat = DateFormat.MMMd(
      Localizations.localeOf(context).toLanguageTag(),
    );
    final headerStyle = TextStyle(
      color: tokens.panelMuted,
      fontSize: AppTypography.labelMicro,
      letterSpacing: 1.2,
      fontWeight: FontWeight.w600,
    );
    final forceOnPaper = tokens.isLight;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: tokens.line)),
            ),
            child: Row(
              children: [
                const SizedBox(width: 32),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    (isZh ? '名称' : 'NAME').toUpperCase(),
                    style: headerStyle,
                  ),
                ),
                if (!narrowTable) ...[
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 76,
                    child: Text(
                      (isZh ? '类型' : 'KIND').toUpperCase(),
                      style: headerStyle,
                    ),
                  ),
                ],
                const SizedBox(width: 12),
                SizedBox(
                  width: 74,
                  child: Text(
                    (isZh ? '大小' : 'SIZE').toUpperCase(),
                    textAlign: TextAlign.right,
                    style: headerStyle,
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 86,
                  child: Text(
                    (isZh ? '修改日期' : 'MODIFIED').toUpperCase(),
                    textAlign: TextAlign.right,
                    style: headerStyle,
                  ),
                ),
                const SizedBox(width: 32),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 72),
              itemCount: nodes.length,
              itemBuilder: (context, index) {
                final node = nodes[index];
                final inspected = state.inspectedFileId == node.id;
                final selected = state.selectedFileIds.contains(node.id);
                final highlighted = inspected || selected;
                final modified =
                    node.updatedAt != null
                        ? dateFormat.format(node.updatedAt!.toLocal())
                        : '—';
                final kindText = _kindLabel(context, node);
                return DecoratedBox(
                  decoration: BoxDecoration(
                    color: highlighted ? tokens.selFill : Colors.transparent,
                    borderRadius:
                        highlighted ? BorderRadius.circular(12) : null,
                    border:
                        highlighted
                            ? null
                            : Border(bottom: BorderSide(color: tokens.line)),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius:
                        highlighted ? BorderRadius.circular(12) : null,
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap:
                          () => _handleNodeTap(
                            context,
                            state: state,
                            controller: controller,
                            node: node,
                            showRightInspector: showRightInspector,
                          ),
                      onDoubleTap:
                          (node.isFolder ||
                                  state.section ==
                                      FileManagerSection.recycleBin)
                              ? null
                              : () => _openFilePreview(context, node),
                      onLongPress: () => controller.toggleSelection(node.id),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 9,
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 32,
                              height: 32,
                              child: FittedBox(
                                child: FileEnvGlyph(
                                  file: node,
                                  selected: selected,
                                  forceOnPaper: forceOnPaper,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                node.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: tokens.panelInk,
                                  fontSize: AppTypography.bodyMedium,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (!narrowTable) ...[
                              const SizedBox(width: 12),
                              SizedBox(
                                width: 76,
                                child: Text(
                                  kindText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: tokens.panelMuted,
                                    fontSize: AppTypography.labelSmall,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(width: 12),
                            SizedBox(
                              width: 74,
                              child: Text(
                                node.isFolder
                                    ? '—'
                                    : formatFileSize(node.sizeBytes),
                                textAlign: TextAlign.right,
                                maxLines: 1,
                                style: TextStyle(
                                  color: tokens.panelMuted,
                                  fontSize: AppTypography.labelSmall,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            SizedBox(
                              width: 86,
                              child: Text(
                                modified,
                                textAlign: TextAlign.right,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: tokens.panelMuted,
                                  fontSize: AppTypography.labelSmall,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 32,
                              height: 32,
                              child: IconButton(
                                padding: EdgeInsets.zero,
                                visualDensity: VisualDensity.compact,
                                tooltip: l10n.filesMoreActions,
                                onPressed:
                                    () => unawaited(
                                      _showMobileFileActions(
                                        context,
                                        ref: ref,
                                        file: node,
                                        controller: controller,
                                        state: state,
                                      ),
                                    ),
                                icon: OmniIcon(
                                  icon: OmniIcons.more,
                                  size: 16,
                                  color: tokens.panelMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGridBody(
    BuildContext context, {
    required TabletV2Tokens tokens,
    required FileBrowserState state,
    required FileBrowserController controller,
    required List<FileNode> nodes,
    required bool showRightInspector,
  }) {
    final textScale = MediaQuery.textScalerOf(
      context,
    ).scale(1.0).clamp(1.0, 1.5);
    final forceOnPaper = tokens.isLight;
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(22, 6, 22, 72),
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 176,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        mainAxisExtent: (136.0 + 38.0 * textScale).ceilToDouble(),
      ),
      itemCount: nodes.length,
      itemBuilder: (context, index) {
        final node = nodes[index];
        final highlighted =
            state.inspectedFileId == node.id ||
            state.selectedFileIds.contains(node.id);
        final hasVisualThumb =
            !node.isFolder &&
            ((node.coverFileId?.isNotEmpty ?? false) || _isImageNode(node));
        return Container(
          decoration: BoxDecoration(
            color:
                highlighted
                    ? tokens.selFill
                    : (tokens.panelColor ??
                        tokens.panelInk.withValues(
                          alpha: tokens.isLight ? 0.04 : 0.06,
                        )),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: highlighted ? tokens.progAccent : tokens.line,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap:
                  () => _handleNodeTap(
                    context,
                    state: state,
                    controller: controller,
                    node: node,
                    showRightInspector: showRightInspector,
                  ),
              onDoubleTap:
                  (node.isFolder ||
                          state.section == FileManagerSection.recycleBin)
                      ? null
                      : () => _openFilePreview(context, node),
              onLongPress: () => controller.toggleSelection(node.id),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Center(
                        child:
                            hasVisualThumb
                                ? ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: FileThumbnail(
                                    file: node,
                                    size: 84,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                )
                                : FileEnvGlyph(
                                  file: node,
                                  selected: state.selectedFileIds.contains(
                                    node.id,
                                  ),
                                  forceOnPaper: forceOnPaper,
                                ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      node.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: tokens.panelInk,
                        fontSize: AppTypography.bodyMedium,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      node.isFolder
                          ? _kindLabel(context, node)
                          : '${_kindLabel(context, node)} · ${formatFileSize(node.sizeBytes)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: tokens.panelMuted,
                        fontSize: AppTypography.labelMicro,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// 右侧 292px 常驻预览检查栏（严格对齐原型 `tablet-v2.css:2070-2177` `.tb-fprev`）：
  /// 4:3 真实缩略图/图标预览 -> 24px 衬线文件名 -> Kind · Size 副题 ->
  /// 开放式 1px 顶细线 KV 行 -> 38px 粉彩 Open + 描边 Share + 圆形 Favorite / More。
  Widget _buildInspectorPane(
    BuildContext context, {
    required AppLocalizations l10n,
    required TabletV2Tokens tokens,
    required FileBrowserState state,
    required FileBrowserController controller,
    required FileNode? inspected,
    required double rightPad,
    required bool showCloseButton,
  }) {
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    if (inspected == null) {
      return Center(
        child: Padding(
          padding: EdgeInsets.fromLTRB(22, 24, rightPad, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: tokens.line,
                  borderRadius: BorderRadius.circular(16),
                ),
                alignment: Alignment.center,
                child: OmniIcon(
                  icon: OmniIcons.info,
                  size: 22,
                  color: tokens.panelMuted,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                isZh ? '选择文件查看详情' : 'Select a file to inspect',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: tokens.panelInk,
                  fontSize: AppTypography.bodyMedium,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                isZh
                    ? '单击任意文件预览属性，再次点击或双击直接打开。'
                    : 'Tap any file to inspect metadata, or double-tap to open.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: tokens.panelMuted,
                  fontSize: AppTypography.labelSmall,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final actions = _buildFileNodeActions(
      context,
      ref,
      controller,
      recycle: state.section == FileManagerSection.recycleBin,
      favorites: state.section == FileManagerSection.favorites,
    );
    final dateFormat = DateFormat.yMMMd(
      Localizations.localeOf(context).toLanguageTag(),
    );
    final modified =
        inspected.updatedAt != null
            ? dateFormat.format(inspected.updatedAt!.toLocal())
            : '—';
    final kindText = _kindLabel(context, inspected);
    final subtitleText =
        inspected.isFolder
            ? (inspected.childCount > 0
                ? '$kindText · ${inspected.childCount}'
                : kindText)
            : '$kindText · ${formatFileSize(inspected.sizeBytes)}';
    final hasVisualThumb =
        !inspected.isFolder &&
        ((inspected.coverFileId?.isNotEmpty ?? false) ||
            _isImageNode(inspected));
    final isFav =
        inspected.favorited || state.section == FileManagerSection.favorites;

    final kvRows = <(String, String)>[
      (isZh ? '修改日期' : 'Modified', modified),
      (
        isZh ? '位置' : 'Location',
        inspected.normalizedPath.isEmpty ? '/' : inspected.normalizedPath,
      ),
      if ((inspected.mimeType ?? '').trim().isNotEmpty)
        (isZh ? '格式' : 'MIME', inspected.mimeType!),
      if ((inspected.uploaderName ?? '').trim().isNotEmpty)
        (isZh ? '上传者' : 'Uploader', inspected.uploaderName!),
      (
        isZh ? '空间' : 'Space',
        inspected.spaceType == SpaceType.shared
            ? l10n.filesSharedSpace
            : l10n.filesHomeTabMyFiles,
      ),
    ];

    return ListView(
      padding: EdgeInsets.fromLTRB(22, 16, rightPad, 20),
      children: [
        if (showCloseButton)
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _InspectorCircularButton(
                tooltip: l10n.coreClose,
                icon: OmniIcons.close,
                tokens: tokens,
                size: 34,
                onTap: controller.clearInspection,
              ),
            ),
          ),
        // 1. 4:3 视觉预览窗（.tb-fprev-vis）
        AspectRatio(
          aspectRatio: 4 / 3,
          child: Container(
            decoration: BoxDecoration(
              color:
                  tokens.panelColor ??
                  tokens.panelInk.withValues(
                    alpha: tokens.isLight ? 0.05 : 0.07,
                  ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: tokens.line),
            ),
            clipBehavior: Clip.antiAlias,
            child:
                hasVisualThumb
                    ? LayoutBuilder(
                      builder:
                          (context, constraints) => FittedBox(
                            fit: BoxFit.cover,
                            clipBehavior: Clip.hardEdge,
                            child: FileThumbnail(
                              file: inspected,
                              size: constraints.maxWidth.clamp(160.0, 320.0),
                              borderRadius: BorderRadius.zero,
                            ),
                          ),
                    )
                    : Center(
                      child: Transform.scale(
                        scale: 1.45,
                        child: FileEnvGlyph(
                          file: inspected,
                          forceOnPaper: tokens.isLight,
                        ),
                      ),
                    ),
          ),
        ),
        const SizedBox(height: 14),
        // 2. 24px 衬线文件名（.tb-fprev h3）
        Text(
          inspected.name,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: AppTypography.serifFamily,
            fontFamilyFallback: AppTypography.serifFamilyFallback,
            color: tokens.panelInk,
            fontSize: AppTypography.headlineSmall,
            height: 1.12,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitleText,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: tokens.panelMuted,
            fontSize: AppTypography.labelSmall,
          ),
        ),
        const SizedBox(height: 14),
        // 3. 开放式 1px 顶细线 KV 行（.tb-fkv）
        for (final row in kvRows)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: tokens.line)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.$1,
                  style: TextStyle(
                    color: tokens.panelMuted,
                    fontSize: AppTypography.labelSmall,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    row.$2,
                    textAlign: TextAlign.right,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.panelInk,
                      fontSize: AppTypography.labelSmall,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 16),
        // 4. 38px 单行药丸操作行（.tb-facts）：回收站展示「恢复 / 彻底删除」替代失效预览。
        if (state.section == FileManagerSection.recycleBin)
          Row(
            children: [
              if (actions.onRestore != null)
                Expanded(
                  child: Semantics(
                    button: true,
                    child: Material(
                      color: tokens.btnAccent,
                      borderRadius: BorderRadius.circular(19),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(19),
                        onTap: () => actions.onRestore!(inspected),
                        child: SizedBox(
                          height: 38,
                          child: Center(
                            child: Text(
                              l10n.filesRestore,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: tokens.btnAccentInk,
                                fontSize: AppTypography.bodySmall,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              if (actions.onRestore != null && actions.onPurge != null)
                const SizedBox(width: 8),
              if (actions.onPurge != null)
                Expanded(
                  child: Semantics(
                    button: true,
                    child: Material(
                      color: context.env.statusDanger.withValues(alpha: 0.12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(19),
                        side: BorderSide(
                          color: context.env.statusDanger.withValues(
                            alpha: 0.34,
                          ),
                        ),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(19),
                        onTap: () => actions.onPurge!(inspected),
                        child: SizedBox(
                          height: 38,
                          child: Center(
                            child: Text(
                              l10n.filesPurge,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.env.statusDanger,
                                fontSize: AppTypography.bodySmall,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          )
        else
          Row(
            children: [
              Expanded(
                child: Semantics(
                  button: true,
                  child: Material(
                    color: tokens.btnAccent,
                    borderRadius: BorderRadius.circular(19),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(19),
                      onTap: () {
                        if (inspected.isFolder) {
                          unawaited(
                            _runFileAction(
                              context,
                              () => controller.openFolder(inspected),
                            ),
                          );
                        } else {
                          _openFilePreview(context, inspected);
                        }
                      },
                      child: SizedBox(
                        height: 38,
                        child: Center(
                          child: Text(
                            inspected.isFolder
                                ? (isZh ? '打开' : 'Open')
                                : l10n.filesPreview,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: tokens.btnAccentInk,
                              fontSize: AppTypography.bodySmall,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (actions.onShare != null || actions.onDownload != null) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: Semantics(
                    button: true,
                    child: Material(
                      color: Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(19),
                        side: BorderSide(color: tokens.line2),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(19),
                        onTap: () {
                          if (actions.onShare != null) {
                            actions.onShare!(inspected);
                          } else {
                            actions.onDownload?.call(inspected);
                          }
                        },
                        child: SizedBox(
                          height: 38,
                          child: Center(
                            child: Text(
                              actions.onShare != null
                                  ? l10n.filesShare
                                  : l10n.filesDownload,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: tokens.panelInk,
                                fontSize: AppTypography.bodySmall,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              if (!inspected.isFolder && actions.onToggleFavorite != null) ...[
                const SizedBox(width: 8),
                _InspectorCircularButton(
                  tooltip:
                      isFav ? l10n.filesRemoveFavorite : l10n.filesAddFavorite,
                  icon: OmniIcons.heart,
                  filled: isFav,
                  iconColor: isFav ? context.env.statusDanger : tokens.panelInk,
                  tokens: tokens,
                  onTap: () => actions.onToggleFavorite!(inspected),
                ),
              ],
              const SizedBox(width: 8),
              _InspectorCircularButton(
                tooltip: l10n.filesMoreActions,
                icon: OmniIcons.more,
                tokens: tokens,
                onTap:
                    () => unawaited(
                      _showMobileFileActions(
                        context,
                        ref: ref,
                        file: inspected,
                        controller: controller,
                        state: state,
                      ),
                    ),
              ),
            ],
          ),
      ],
    );
  }

  String _sectionTitle(AppLocalizations l10n, FileManagerSection section) {
    return switch (section) {
      FileManagerSection.allFiles => l10n.filesHomeTabMyFiles,
      FileManagerSection.sharedSpace => l10n.filesSharedSpace,
      FileManagerSection.recent => l10n.filesRecent,
      FileManagerSection.favorites => l10n.filesFavorites,
      FileManagerSection.myShares => l10n.filesMyShares,
      FileManagerSection.sharedWithMe => l10n.filesSharedWithMe,
      FileManagerSection.recycleBin => l10n.filesRecycleBin,
      FileManagerSection.uploadQueue => l10n.filesUploadQueue,
      FileManagerSection.storageStats => l10n.desktopStorage,
      _ => l10n.mobileNavFiles,
    };
  }
}

class _ToolbarSquareButton extends StatelessWidget {
  const _ToolbarSquareButton({
    required this.tooltip,
    required this.icon,
    required this.tokens,
    required this.onTap,
    this.active = false,
  });

  final String tooltip;
  final OmniIconsData icon;
  final TabletV2Tokens tokens;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color:
            active
                ? tokens.selFill
                : (tokens.panelColor ??
                    tokens.panelInk.withValues(
                      alpha: tokens.isLight ? 0.05 : 0.07,
                    )),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(9),
          side: BorderSide(color: active ? tokens.line2 : tokens.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 32,
            height: 32,
            child: Center(
              child: OmniIcon(
                icon: icon,
                size: 16,
                color: active ? tokens.panelInk : tokens.panelInk2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InspectorCircularButton extends StatelessWidget {
  const _InspectorCircularButton({
    required this.tooltip,
    required this.icon,
    required this.tokens,
    required this.onTap,
    this.size = 38,
    this.filled = false,
    this.iconColor,
  });

  final String tooltip;
  final OmniIconsData icon;
  final TabletV2Tokens tokens;
  final VoidCallback onTap;
  final double size;
  final bool filled;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        shape: CircleBorder(side: BorderSide(color: tokens.line2)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Center(
              child: OmniIcon(
                icon: icon,
                size: 16,
                filled: filled,
                color: iconColor ?? tokens.panelInk,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SidebarNavTile extends StatelessWidget {
  const _SidebarNavTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.tokens,
    required this.onTap,
  });

  final String label;
  final OmniIconsData icon;
  final bool selected;
  final TabletV2Tokens tokens;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: selected ? tokens.selFill : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 36,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  OmniIcon(
                    icon: icon,
                    size: 16,
                    color: selected ? tokens.accText : tokens.panelMuted,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected ? tokens.panelInk : tokens.panelInk2,
                        fontSize: AppTypography.bodyMedium,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SidebarKindTile extends StatelessWidget {
  const _SidebarKindTile({
    required this.label,
    required this.dotColor,
    required this.count,
    required this.selected,
    required this.tokens,
    required this.onTap,
  });

  final String label;
  final Color dotColor;
  final int count;
  final bool selected;
  final TabletV2Tokens tokens;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: selected ? tokens.selFill : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 36,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected ? tokens.panelInk : tokens.panelInk2,
                        fontSize: AppTypography.bodyMedium,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '$count',
                    style: TextStyle(
                      color: tokens.panelMuted,
                      fontSize: AppTypography.labelMicro,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BreadcrumbPill extends StatelessWidget {
  const _BreadcrumbPill({
    required this.label,
    required this.active,
    required this.tokens,
    this.onTap,
  });

  final String label;
  final bool active;
  final TabletV2Tokens tokens;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Text(
          label,
          style: TextStyle(
            color: active ? tokens.panelInk : tokens.panelMuted,
            fontSize: AppTypography.bodySmall,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
