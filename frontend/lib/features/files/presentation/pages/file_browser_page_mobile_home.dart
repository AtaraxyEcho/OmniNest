part of 'file_browser_page.dart';

/// 文件空间首页：存储条 + 空间切换 + 分区页签 + 内联列表（原型 Files）。
///
/// 页签在「我的文件 / 共享」两个空间根之间原地切换；工具栏含视图
/// 切换、新建与更多分区；内联列表直接操作当前空间根（目录原地展开，
/// 点文件开预览），进入目录后收起首页卡片仅留工具栏与返回上级栏，
/// 超过预览条数经「查看全部」进入完整工作区（仅根态提供）。
class _FileMobileHome extends ConsumerStatefulWidget {
  const _FileMobileHome({
    required this.state,
    required this.onOpenSection,
    required this.onSelectSection,
    required this.onEnterWorkspace,
  });

  final FileBrowserState state;

  /// 打开分区：进入列表态。
  final ValueChanged<FileManagerSection> onOpenSection;

  /// 首页页签：保留首页结构，只切换当前列表数据。
  final ValueChanged<FileManagerSection> onSelectSection;

  /// 从内联列表进入工作区（不重载分区）。
  final VoidCallback onEnterWorkspace;

  @override
  ConsumerState<_FileMobileHome> createState() => _FileMobileHomeState();
}

class _FileMobileHomeState extends ConsumerState<_FileMobileHome> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void didUpdateWidget(covariant _FileMobileHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 对齐原型 Files.tsx:66：切换分区、空间或目录层级时清空搜索词，避免残留旧筛选结果。
    if (oldWidget.state.section != widget.state.section ||
        oldWidget.state.spaceType != widget.state.spaceType ||
        oldWidget.state.parentId != widget.state.parentId) {
      if (_searchQuery.isNotEmpty || _searchController.text.isNotEmpty) {
        _searchController.clear();
        _searchQuery = '';
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final onOpenSection = widget.onOpenSection;
    final onSelectSection = widget.onSelectSection;
    final onEnterWorkspace = widget.onEnterWorkspace;
    final controller = ref.read(fileBrowserControllerProvider.notifier);
    final inFolder =
        (state.section == FileManagerSection.allFiles ||
            state.section == FileManagerSection.sharedSpace) &&
        state.breadcrumbs.isNotEmpty;
    final shellInsets = MobileShellScope.overlayInsetsOf(context);
    final double baseBottom =
        shellInsets.bottom > 0
            ? shellInsets.bottom
            : MediaQuery.paddingOf(context).bottom;
    final double bottomReserve =
        state.hasSelection
            ? baseBottom +
                (MediaQuery.sizeOf(context).width < 430 ? 116.0 : 84.0)
            : baseBottom + 24.0;
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.depth != 0 ||
            notification.metrics.axis != Axis.vertical ||
            notification.metrics.extentAfter >= 420 ||
            state.isBusy) {
          return false;
        }
        final VoidCallback? loadMore = switch (state.section) {
          FileManagerSection.allFiles || FileManagerSection.sharedSpace
              when state.filePage + 1 < state.fileTotalPages =>
            () => unawaited(controller.loadMoreFiles()),
          FileManagerSection.recent when state.recentMeta.hasMore =>
            () => unawaited(controller.loadMoreRecentFiles()),
          FileManagerSection.favorites when state.favoritesMeta.hasMore =>
            () => unawaited(controller.loadMoreFavoriteFiles()),
          FileManagerSection.recycleBin when state.recycleMeta.hasMore =>
            () => unawaited(controller.loadMoreRecycleBin()),
          _ => null,
        };
        if (loadMore == null) {
          return false;
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          loadMore();
        });
        return false;
      },
      child: Stack(
        children: [
          MobileContentTopFade(
            enabled: shellInsets.top > 0,
            child: RefreshIndicator(
              edgeOffset: shellInsets.top > 0 ? shellInsets.top : 0,
              onRefresh:
                  () => _runFileAction(
                    context,
                    () =>
                        controller.loadSection(state.section, background: true),
                  ),
              child: CustomScrollView(
                scrollCacheExtent: const ScrollCacheExtent.pixels(700),
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  SliverLayoutBuilder(
                    builder: (context, sliverConstraints) {
                      final size = MediaQuery.sizeOf(context);
                      final isTablet = ResponsiveBreakpoints.isTabletViewport(
                        size,
                      );
                      // sliverConstraints.crossAxisExtent 已是扣除侧轨后的真实内容区宽，直接居中 1120dp 避免重复扣轨。
                      final paneWidth = sliverConstraints.crossAxisExtent;
                      final colPad = (size.width * 0.04).clamp(28.0, 44.0);
                      final hPad =
                          isTablet
                              ? ((paneWidth - 1120.0) / 2.0).clamp(
                                    0.0,
                                    double.infinity,
                                  ) +
                                  colPad
                              : 20.0;
                      final topPad =
                          shellInsets.top > 0
                              ? MobileContentTopFade.scrollTopPadding(
                                context,
                                isHome: false,
                              )
                              : 12.0;
                      return SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          hPad,
                          topPad,
                          hPad,
                          bottomReserve,
                        ),
                        sliver: SliverMainAxisGroup(
                          slivers: [
                            SliverToBoxAdapter(
                              child: MobilePageScrollHead(
                                title:
                                    AppLocalizations.of(context).mobileNavFiles,
                                subtitle:
                                    AppLocalizations.of(
                                      context,
                                    ).mobileSpaceFilesSubtitle,
                              ),
                            ),
                            SliverToBoxAdapter(
                              child: _HomeStorageStrip(
                                stats: state.storageStats,
                                onTap:
                                    () => onOpenSection(
                                      FileManagerSection.storageStats,
                                    ),
                              ),
                            ),
                            const SliverToBoxAdapter(
                              child: SizedBox(height: 16),
                            ),
                            SliverToBoxAdapter(
                              child: _HomeToolbar(
                                state: state,
                                controller: controller,
                                searchController: _searchController,
                                searchQuery: _searchQuery,
                                onSearchChanged: (value) {
                                  setState(() => _searchQuery = value);
                                },
                                onOpenSection: onOpenSection,
                                onSelectSection: onSelectSection,
                                onEnterWorkspace: onEnterWorkspace,
                              ),
                            ),
                            if (inFolder) ...[
                              const SliverToBoxAdapter(
                                child: SizedBox(height: 6),
                              ),
                              SliverToBoxAdapter(
                                child: _InlineGoUpBar(
                                  state: state,
                                  controller: controller,
                                ),
                              ),
                            ],
                            const SliverToBoxAdapter(
                              child: SizedBox(height: 8),
                            ),
                            ..._HomeInlineList(
                              state: state,
                              controller: controller,
                              ref: ref,
                              searchQuery: _searchQuery,
                              onEnterWorkspace: onEnterWorkspace,
                              onOpenSection: onOpenSection,
                            ).slivers(context),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          if (state.hasSelection)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _MobileStickyBatchBar(state: state),
            ),
        ],
      ),
    );
  }
}

/// 文件工具栏：个人/共享空间切换、个人分区页签与 `.mf-tools`（搜索+视图切换+新建目录+上传+更多分区）。
class _HomeToolbar extends ConsumerWidget {
  const _HomeToolbar({
    required this.state,
    required this.controller,
    required this.searchController,
    required this.searchQuery,
    required this.onSearchChanged,
    required this.onOpenSection,
    required this.onSelectSection,
    required this.onEnterWorkspace,
  });

  final FileBrowserState state;
  final FileBrowserController controller;
  final TextEditingController searchController;
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<FileManagerSection> onOpenSection;
  final ValueChanged<FileManagerSection> onSelectSection;
  final VoidCallback onEnterWorkspace;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final shared = state.spaceType == 'SHARED';
    final isGrid = state.viewMode == FileBrowserViewMode.grid;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: env.line07)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 对齐原型 `.mf-switch.ink`：18/14 圆角、40dp 高度、滑动柔和玻璃选块 + 强调色图标。
          Builder(
            builder: (context) {
              final solidSurface = LowPerfScope.isSolidSurface(context);
              final isLight = env.brightness == Brightness.light;
              final backdropVisual = BackdropVisualScope.of(context);
              final crystal = backdropVisual.isLightGlassOverDarkWallpaper(
                env,
                solidSurface: solidSurface,
              );
              final trackBg = backdropVisual.switchTrackFill(
                env,
                solidSurface: solidSurface,
              );
              final thumbBg =
                  solidSurface
                      ? (isLight
                          ? MobileSurfaceTokens.segSelectedLightSolid
                          : MobileSurfaceTokens.segSelectedDarkSolid)
                      : (crystal
                          ? MobileSurfaceTokens.segSelectedDarkGlass
                          : (isLight
                              ? env.sheetSolid
                              : env.ink.withValues(alpha: 0.13)));
              return Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: trackBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color:
                        solidSurface
                            ? env.line12
                            : (crystal
                                ? MobileSurfaceTokens.crystalGlassBorder
                                : env.line09),
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: IgnorePointer(
                        child: ExcludeSemantics(
                          child: AnimatedAlign(
                            duration: MotionToken.reduced(
                              context,
                              MobileLayoutTokens.stateDuration,
                            ),
                            curve: MobileLayoutTokens.motionCurve,
                            alignment:
                                shared
                                    ? Alignment.centerRight
                                    : Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: 0.5,
                              heightFactor: 1,
                              child: Padding(
                                padding: EdgeInsets.only(
                                  left: shared ? 2 : 0,
                                  right: shared ? 0 : 2,
                                ),
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: thumbBg,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: env.line10),
                                    boxShadow:
                                        solidSurface
                                            ? null
                                            : [
                                              BoxShadow(
                                                color: env.elevShadow
                                                    .withValues(alpha: 0.22),
                                                offset: const Offset(0, 1),
                                                blurRadius: 6,
                                              ),
                                            ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: _SpaceSwitchItem(
                            icon: OmniIcons.user,
                            label: l10n.readerGroupPersonal,
                            selected: !shared,
                            onTap: () => _switchSpace(context, 'PERSONAL'),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: _SpaceSwitchItem(
                            icon: OmniIcons.users,
                            label: l10n.filesSharedSpace,
                            selected: shared,
                            onTap: () => _switchSpace(context, 'SHARED'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
          if (!shared)
            _PersonalFileSectionTabs(
              selected: state.section,
              recycleCount: state.recycleBin.length,
              onSelected: onSelectSection,
            )
          else ...[
            const SizedBox(height: 12),
            _HomeSharedSpaceHeader(state: state),
          ],
          const SizedBox(height: 10),
          // 对齐原型 `.mf-tools`：[内联搜索输入] [列表/网格单钮切换] [新建文件夹(仅个人文件)] [酸绿上传(仅个人/共享文件)]。
          Builder(
            builder: (toolsContext) {
              final toolsBackdrop = BackdropVisualScope.of(toolsContext);
              final toolsSolid = LowPerfScope.isSolidSurface(toolsContext);
              final toolsInk = toolsBackdrop.l1CardInk(
                env,
                solidSurface: toolsSolid,
              );
              final toolsMuted = toolsBackdrop.l1CardMutedInk(
                env,
                solidSurface: toolsSolid,
              );
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 40,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: toolsBackdrop.toolControlFill(
                            env,
                            solidSurface: toolsSolid,
                          ),
                          borderRadius: BorderRadius.circular(13),
                          border:
                              (toolsSolid || toolsBackdrop.active)
                                  ? Border.all(
                                    color:
                                        toolsBackdrop.workspaceSurfaceBorder(
                                          env,
                                          solidSurface: toolsSolid,
                                        ) ??
                                        env.line10,
                                  )
                                  : null,
                        ),
                        child: Row(
                          children: [
                            OmniIcon(
                              icon: OmniIcons.search,
                              size: 16,
                              color: toolsMuted,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: searchController,
                                onChanged: onSearchChanged,
                                textAlignVertical: TextAlignVertical.center,
                                style: TextStyle(
                                  color: toolsInk,
                                  fontSize: AppTypography.bodyLarge,
                                ),
                                decoration: InputDecoration(
                                  isCollapsed: true,
                                  isDense: true,
                                  constraints: const BoxConstraints(),
                                  contentPadding: EdgeInsets.zero,
                                  filled: false,
                                  fillColor: Colors.transparent,
                                  hoverColor: Colors.transparent,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  hintText: l10n.filesSearchFiles,
                                  hintStyle: TextStyle(
                                    color: toolsMuted,
                                    fontSize: AppTypography.bodyLarge,
                                  ),
                                ),
                              ),
                            ),
                            if (searchQuery.isNotEmpty)
                              GestureDetector(
                                onTap: () {
                                  searchController.clear();
                                  onSearchChanged('');
                                },
                                child: Padding(
                                  padding: const EdgeInsets.only(left: 4),
                                  child: OmniIcon(
                                    icon: OmniIcons.close,
                                    size: 15,
                                    color: toolsMuted,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _FilesToolSquareButton(
                      tooltip: isGrid ? l10n.filesViewList : l10n.filesViewGrid,
                      onTap:
                          () => controller.setViewMode(
                            isGrid
                                ? FileBrowserViewMode.list
                                : FileBrowserViewMode.grid,
                          ),
                      child: OmniIcon(
                        icon: isGrid ? OmniIcons.list : OmniIcons.grid,
                        size: 17,
                        color: toolsInk,
                      ),
                    ),
                    if (shared ||
                        state.section == FileManagerSection.allFiles) ...[
                      const SizedBox(width: 6),
                      _FilesToolSquareButton(
                        tooltip: l10n.filesNewFolder,
                        onTap:
                            () => unawaited(
                              showNewFolderNameDialog(
                                context,
                                controller,
                                state,
                              ),
                            ),
                        child: OmniIcon(
                          icon: OmniIcons.folder,
                          size: 18,
                          color: toolsInk,
                        ),
                      ),
                    ],
                    if (shared ||
                        state.section == FileManagerSection.allFiles) ...[
                      const SizedBox(width: 6),
                      _FilesToolSquareButton(
                        tooltip: l10n.filesUploadFile,
                        onTap:
                            () => unawaited(
                              _showFileCreateActions(
                                context,
                                state,
                                controller,
                              ),
                            ),
                        child: OmniIcon(
                          icon: OmniIcons.upload,
                          size: 17,
                          color: toolsInk,
                        ),
                      ),
                    ],
                    const SizedBox(width: 6),
                    _FilesToolSquareButton(
                      tooltip: l10n.filesMoreSections,
                      onTap:
                          () => showFileMoreSectionsSheet(
                            context,
                            ref,
                            onOpenSection,
                          ),
                      child: OmniIcon(
                        icon: OmniIcons.more,
                        size: 17,
                        color: toolsInk,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  void _switchSpace(BuildContext context, String spaceType) {
    if (spaceType == state.spaceType) {
      return;
    }
    // 空间原地切换：内联列表内容随之更换，不离开首页 chrome。
    unawaited(_runFileAction(context, () => controller.switchSpace(spaceType)));
  }
}

/// 个人空间的常驻分区页签（对齐原型 `.mf-segs.ink` + `kit.tsx:useInk`）：
/// 独立 999px 圆角胶囊 + 滑动酸绿选块，点选溢出项时自动平滑居中滚动。
class _PersonalFileSectionTabs extends StatefulWidget {
  const _PersonalFileSectionTabs({
    required this.selected,
    required this.onSelected,
    this.recycleCount = 0,
  });

  final FileManagerSection selected;
  final ValueChanged<FileManagerSection> onSelected;
  final int recycleCount;

  static const _sections = <FileManagerSection>[
    FileManagerSection.allFiles,
    FileManagerSection.recent,
    FileManagerSection.favorites,
    FileManagerSection.myShares,
    FileManagerSection.sharedWithMe,
    FileManagerSection.recycleBin,
  ];

  @override
  State<_PersonalFileSectionTabs> createState() =>
      _PersonalFileSectionTabsState();
}

class _PersonalFileSectionTabsState extends State<_PersonalFileSectionTabs> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollActiveIntoCenter(animate: false);
    });
  }

  @override
  void didUpdateWidget(covariant _PersonalFileSectionTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollActiveIntoCenter(animate: true);
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  List<String> _labels(AppLocalizations l10n) => [
    for (final section in _PersonalFileSectionTabs._sections)
      section == FileManagerSection.allFiles
          ? l10n.filesHomeTabMyFiles
          : (section == FileManagerSection.recycleBin &&
              widget.recycleCount > 0)
          ? '${section.labelOf(l10n)} ${widget.recycleCount}'
          : section.labelOf(l10n),
  ];

  void _scrollActiveIntoCenter({required bool animate}) {
    if (!mounted || !_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.maxScrollExtent <= 1.0) return;
    final selectedIndex = _PersonalFileSectionTabs._sections.indexOf(
      widget.selected,
    );
    if (selectedIndex < 0) return;
    final labels = _labels(AppLocalizations.of(context));
    final centerX = MobileSlidingSegmentRow.segmentCenterOffset(
      context: context,
      labels: labels,
      selectedIndex: selectedIndex,
      gap: 6,
      containerPadding: 0,
      minimumSegmentWidth: 0,
      labelPadding: 14,
      labelSize: AppTypography.bodySmall,
    );
    final target = (centerX - position.viewportDimension / 2).clamp(
      0.0,
      position.maxScrollExtent,
    );
    if ((target - position.pixels).abs() < 1.0) return;
    final duration = MotionToken.reduced(context, MotionToken.pageSwitch);
    if (!animate || duration == Duration.zero) {
      _scrollController.jumpTo(target);
    } else {
      _scrollController.animateTo(
        target,
        duration: duration,
        curve: MobileLayoutTokens.motionCurve,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final isLight = env.brightness == Brightness.light;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final visual = BackdropVisualScope.of(context);
    final crystal = visual.isLightGlassOverDarkWallpaper(
      env,
      solidSurface: solidSurface,
    );
    final labels = _labels(l10n);
    final selectedIndex = _PersonalFileSectionTabs._sections.indexOf(
      widget.selected,
    );
    // 对齐原型 `files.css:2`、`glass.css:377-391` & `surface.css:330-343`：
    // 浅色玻璃+暗壁纸切透明水晶胶囊+白字，实底切不透明卡片，避免白卡黑字突兀漂浮。
    final idleChipDecoration = BoxDecoration(
      color:
          solidSurface
              ? env.surfaceGlass
              : (crystal
                  ? MobileSurfaceTokens.crystalGlassFill
                  : (isLight
                      ? env.sheetSolid.withValues(alpha: 0.86)
                      : env.surfaceTint)),
      borderRadius: BorderRadius.circular(999),
      border:
          (isLight || solidSurface || crystal)
              ? Border.all(
                color:
                    solidSurface
                        ? env.line12
                        : (crystal
                            ? MobileSurfaceTokens.crystalGlassBorder
                            : env.line09),
              )
              : null,
    );
    final activePillBg = crystal ? MobileEnvPalette.dark.ink : env.ink;
    final activePillInk =
        crystal ? MobileEnvPalette.dark.stageSolid : env.stageSolid;
    final idlePillInk =
        crystal ? MobileSurfaceTokens.crystalGlassMuted : env.inkMuted;

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: SizedBox(
        height: 36,
        child: SingleChildScrollView(
          controller: _scrollController,
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: MobileSlidingSegmentRow(
            labels: labels,
            selectedIndex: selectedIndex < 0 ? 0 : selectedIndex,
            onTap:
                (index) => widget.onSelected(
                  _PersonalFileSectionTabs._sections[index],
                ),
            activeInk: activePillInk,
            idleInk: idlePillInk,
            gap: 6,
            containerPadding: 0,
            segmentHeight: 36,
            minimumSegmentWidth: 0,
            labelPadding: 14,
            labelSize: AppTypography.bodySmall,
            cornerRadius: 999,
            idleItemDecoration: idleChipDecoration,
            pill: BoxDecoration(
              color: activePillBg,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
      ),
    );
  }
}

/// 共享空间快捷筛选：直接复用应用层既有查询动作，不复制请求参数。
/// 内联根列表：按当前视图模式渲染前若干条；进文件夹入工作区、点文件预览。
///
/// 产出 sliver 而非整块 Widget：原地展开态不截断条数，一次性构建会把整个目录
/// 的行全部实例化（实测 300 项建 300 行），交给视口决定建多少。
class _HomeInlineList {
  const _HomeInlineList({
    required this.state,
    required this.controller,
    required this.ref,
    required this.searchQuery,
    required this.onEnterWorkspace,
    required this.onOpenSection,
  });

  final FileBrowserState state;
  final FileBrowserController controller;
  final WidgetRef ref;
  final String searchQuery;
  final VoidCallback onEnterWorkspace;
  final ValueChanged<FileManagerSection> onOpenSection;

  List<Widget> slivers(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (state.section == FileManagerSection.myShares ||
        state.section == FileManagerSection.shareManagement) {
      return _shareLinkSlivers(context);
    }
    if (state.section == FileManagerSection.sharedWithMe) {
      return _sharedWithMeSlivers(context);
    }
    final rawFiles = switch (state.section) {
      FileManagerSection.allFiles ||
      FileManagerSection.sharedSpace => state.files,
      FileManagerSection.recent => state.recentFiles,
      FileManagerSection.favorites => state.favoriteFiles,
      FileManagerSection.recycleBin => state.recycleBin,
      _ => const <FileNode>[],
    };
    final needle = searchQuery.trim().toLowerCase();
    final files =
        needle.isEmpty
            ? rawFiles
            : rawFiles
                .where((f) => f.name.toLowerCase().contains(needle))
                .toList(growable: false);
    if (files.isEmpty) {
      final env = context.env;
      final backdropVisual = BackdropVisualScope.of(context);
      final emptyColor = backdropVisual.floatingMutedInk(env);
      final emptyShadows = backdropVisual.floatingShadows(env);
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OmniIcon(icon: OmniIcons.folder, size: 22, color: emptyColor),
                const SizedBox(width: 10),
                Text(
                  l10n.filesEmpty,
                  style: TextStyle(
                    color: emptyColor,
                    fontSize: AppTypography.bodyMedium,
                    shadows: emptyShadows,
                  ),
                ),
              ],
            ),
          ),
        ),
      ];
    }
    final visible = files;
    final slivers = <Widget>[];
    if (state.section == FileManagerSection.recycleBin && visible.isNotEmpty) {
      final isZh = Localizations.localeOf(context).languageCode == 'zh';
      final env = context.env;
      final allIds = visible.map((f) => f.id).toList(growable: false);
      slivers.add(
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: env.surfaceTint,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: env.line09),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      isZh
                          ? '回收站共 ${visible.length} 项'
                          : '${visible.length} items in recycle bin',
                      style: TextStyle(
                        fontSize: AppTypography.labelSmall,
                        color: env.inkMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed:
                        state.isBusy
                            ? null
                            : () => unawaited(
                              _runFileAction(
                                context,
                                () => controller.undoDelete(allIds),
                              ),
                            ),
                    style: TextButton.styleFrom(
                      foregroundColor: env.accentInk,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(0, 34),
                    ),
                    child: Text(isZh ? '全部恢复' : 'Restore all'),
                  ),
                  TextButton(
                    onPressed:
                        state.isBusy
                            ? null
                            : () => unawaited(
                              _confirmTypedAndRun(
                                context,
                                title: l10n.filesBatchPurgeTitle,
                                message: l10n.filesBatchPurgeMessage(
                                  allIds.length,
                                ),
                                confirmPhrase: '${allIds.length}',
                                confirmLabel: l10n.filesPurge,
                                action:
                                    () => controller.batchPurgeFiles(
                                      fileIds: allIds,
                                    ),
                              ),
                            ),
                    style: TextButton.styleFrom(
                      foregroundColor: env.statusDanger,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(0, 34),
                    ),
                    child: Text(isZh ? '清空' : 'Empty'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    if (state.viewMode == FileBrowserViewMode.grid) {
      final textScaler = MediaQuery.textScalerOf(context);
      final gridTileExtent = 76.0 + textScaler.scale(42.0);
      slivers.add(
        SliverGrid(
          gridDelegate:
              isTablet
                  ? SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 230,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    mainAxisExtent: gridTileExtent,
                  )
                  : SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    mainAxisExtent: gridTileExtent,
                  ),
          delegate: SliverChildBuilderDelegate((context, index) {
            final file = visible[index];
            return FileEnvTile(
              file: file,
              selected: state.selectedFileIds.contains(file.id),
              favorite: state.favoriteIdSet.contains(file.id),
              onLongPress:
                  !state.isBusy
                      ? () => controller.toggleSelection(file.id)
                      : null,
              onTap: () => _activate(context, file),
              onMore:
                  !state.hasSelection
                      ? () => unawaited(
                        _showMobileFileActions(
                          context,
                          ref: ref,
                          file: file,
                          controller: controller,
                          state: state,
                        ),
                      )
                      : null,
            );
          }, childCount: visible.length),
        ),
      );
    } else if (isTablet) {
      // 对齐原型 tablet.css:201-208：平板列表态采用 2 列圆角卡片网格。
      final textScaler = MediaQuery.textScalerOf(context);
      final rowExtent = (26.0 + textScaler.scale(44.0)).clamp(
        74.0,
        double.infinity,
      );
      slivers.add(
        SliverGrid(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 12,
            mainAxisExtent: rowExtent,
          ),
          delegate: SliverChildBuilderDelegate((context, index) {
            final file = visible[index];
            final selected = state.selectedFileIds.contains(file.id);
            final env = context.env;
            final solid = LowPerfScope.isSolidSurface(context);
            final bv = BackdropVisualScope.of(context);
            final crystal = bv.isLightGlassOverDarkWallpaper(
              env,
              solidSurface: solid,
            );
            // 平板文件双列卡片位于虚拟化滚动网格内，移除逐项 BackdropFilter 以避免一屏 16+ 次离屏模糊回读。
            return ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: DecoratedBox(
                decoration:
                    crystal && !selected
                        ? bv.l1CardDecoration(
                          env,
                          solidSurface: solid,
                          borderRadius: BorderRadius.circular(20),
                        )
                        : BoxDecoration(
                          color:
                              selected
                                  ? (crystal
                                      ? MobileSurfaceTokens.crystalGlassFill
                                      : env.line12)
                                  : env.surfaceGlass,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color:
                                selected
                                    ? (crystal
                                        ? MobileSurfaceTokens.crystalGlassBorder
                                        : env.line15)
                                    : env.line09,
                            width: selected ? 1.5 : 1,
                          ),
                        ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: FileEnvRow(
                    file: file,
                    selected: selected,
                    favorite: state.favoriteIdSet.contains(file.id),
                    showBottomBorder: false,
                    showSelectionFill: false,
                    onLongPress:
                        !state.isBusy
                            ? () => controller.toggleSelection(file.id)
                            : null,
                    onMore:
                        (!state.isBusy && !state.hasSelection)
                            ? () => unawaited(
                              _showMobileFileActions(
                                context,
                                ref: ref,
                                file: file,
                                controller: controller,
                                state: state,
                              ),
                            )
                            : null,
                    onTap: () => _activate(context, file),
                  ),
                ),
              ),
            );
          }, childCount: visible.length),
        ),
      );
    } else {
      final env = context.env;
      final solidSurface = LowPerfScope.isSolidSurface(context);
      final backdropVisual = BackdropVisualScope.of(context);
      final panelFill = backdropVisual.workspaceSurfaceFill(
        env,
        solidSurface: solidSurface,
      );
      final panelBorder = backdropVisual.workspaceSurfaceBorder(
        env,
        solidSurface: solidSurface,
      );
      final listSliver = SliverList(
        delegate: SliverChildBuilderDelegate((context, index) {
          final file = visible[index];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FileEnvRow(
                file: file,
                selected: state.selectedFileIds.contains(file.id),
                favorite: state.favoriteIdSet.contains(file.id),
                showBottomBorder: index + 1 < visible.length,
                onLongPress:
                    !state.isBusy
                        ? () => controller.toggleSelection(file.id)
                        : null,
                onMore:
                    (!state.isBusy && !state.hasSelection)
                        ? () => unawaited(
                          _showMobileFileActions(
                            context,
                            ref: ref,
                            file: file,
                            controller: controller,
                            state: state,
                          ),
                        )
                        : null,
                onTap: () => _activate(context, file),
              ),
            ],
          );
        }, childCount: visible.length),
      );
      // 仅在壁纸实际可见时为文件列表补一层轻磨砂背板，纯色模式或「仅首页」下保持无框扁平列表。
      if (panelFill != null) {
        slivers.add(
          DecoratedSliver(
            decoration: BoxDecoration(
              color: panelFill,
              borderRadius: BorderRadius.circular(20),
              border:
                  panelBorder != null ? Border.all(color: panelBorder) : null,
            ),
            sliver: SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              sliver: listSliver,
            ),
          ),
        );
      } else {
        slivers.add(listSliver);
      }
    }
    return slivers;
  }

  List<Widget> _shareLinkSlivers(BuildContext context) {
    final raw = state.shareScopeAll ? state.shareLinks : state.myShares;
    final query = searchQuery.trim().toLowerCase();
    final visible =
        query.isEmpty
            ? raw
            : raw
                .where(
                  (link) => link.resourceName.toLowerCase().contains(query),
                )
                .toList(growable: false);
    if (visible.isEmpty) {
      return _emptySliver(context);
    }
    return [
      SliverList(
        delegate: SliverChildBuilderDelegate((context, index) {
          final link = visible[index];
          final date = link.createdAt;
          return _HomeToolShortcutRow(
            icon: OmniIcons.share,
            hairline: true,
            title: link.resourceName,
            detail:
                date == null
                    ? AppLocalizations.of(context).filesMySharesDesc
                    : DateFormat.MMMd(
                      Localizations.localeOf(context).toString(),
                    ).format(date.toLocal()),
            onTap: () => onOpenSection(FileManagerSection.myShares),
          );
        }, childCount: visible.length),
      ),
      if (query.isEmpty && state.sharesMeta.totalElements > visible.length)
        _viewAllSliver(context, FileManagerSection.myShares),
    ];
  }

  List<Widget> _sharedWithMeSlivers(BuildContext context) {
    final query = searchQuery.trim().toLowerCase();
    final visible =
        query.isEmpty
            ? state.sharedWithMe
            : state.sharedWithMe
                .where((item) => item.file.name.toLowerCase().contains(query))
                .toList(growable: false);
    if (visible.isEmpty) {
      return _emptySliver(context);
    }
    return [
      SliverList(
        delegate: SliverChildBuilderDelegate((context, index) {
          final item = visible[index];
          final sharedAt = item.sharedAt;
          return _HomeToolShortcutRow(
            icon: item.file.isFolder ? OmniIcons.folder : OmniIcons.share,
            hairline: true,
            title: item.file.name,
            detail:
                sharedAt == null
                    ? formatFileSize(item.file.sizeBytes)
                    : DateFormat.MMMd(
                      Localizations.localeOf(context).toString(),
                    ).format(sharedAt.toLocal()),
            onTap: () => onOpenSection(FileManagerSection.sharedWithMe),
          );
        }, childCount: visible.length),
      ),
      if (query.isEmpty &&
          state.sharedWithMeMeta.totalElements > visible.length)
        _viewAllSliver(context, FileManagerSection.sharedWithMe),
    ];
  }

  List<Widget> _emptySliver(BuildContext context) {
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: 24),
          child: Center(
            child: Text(
              AppLocalizations.of(context).filesEmpty,
              style: TextStyle(
                color: context.env.inkMuted,
                fontSize: AppTypography.bodyMedium,
              ),
            ),
          ),
        ),
      ),
    ];
  }

  SliverToBoxAdapter _viewAllSliver(
    BuildContext context,
    FileManagerSection section,
  ) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: TextButton(
          onPressed: () => onOpenSection(section),
          style: TextButton.styleFrom(
            foregroundColor: context.env.white70,
            minimumSize: const Size(48, 44),
          ),
          child: Text(AppLocalizations.of(context).portalMobileViewAll),
        ),
      ),
    );
  }

  void _activate(BuildContext context, FileNode file) {
    if (state.hasSelection) {
      controller.toggleSelection(file.id);
      return;
    }
    // 回收站已删除条目不得尝试打开目录或预览，改为弹出恢复/彻底删除操作抽屉。
    if (state.section == FileManagerSection.recycleBin) {
      unawaited(
        _showMobileFileActions(
          context,
          ref: ref,
          file: file,
          controller: controller,
          state: state,
        ),
      );
      return;
    }
    if (file.isFolder) {
      unawaited(_runFileAction(context, () => controller.openFolder(file)));
      return;
    }
    _openFilePreview(context, file);
  }
}

/// 存储条：配额用量 + 3px 进度，点击进入存储统计分区。
class _HomeStorageStrip extends StatelessWidget {
  const _HomeStorageStrip({required this.stats, required this.onTap});

  final FileStorageStats? stats;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final value = stats;
    // 配额哨兵值 quotaBytes < 0 表示不限额，必须走专用文案：存储统计页早就
    // 有这个分支，首页卡片漏了，于是把 -1 直接格式化成「共 -1 B」给用户看。
    final line = switch (value) {
      null => l10n.filesWaitingStats,
      _ when value.isQuotaUnlimited =>
        '${formatFileSize(value.usedBytes)} · ${l10n.filesStorageQuotaUnlimited}',
      _ => l10n.filesStorageQuotaLine(
        formatFileSize(value.usedBytes),
        formatFileSize(value.quotaBytes),
      ),
    };
    final env = context.env;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropVisual = BackdropVisualScope.of(context);
    final crystal = backdropVisual.isLightGlassOverDarkWallpaper(
      env,
      solidSurface: solidSurface,
    );
    final panelFill = backdropVisual.workspaceSurfaceFill(
      env,
      solidSurface: solidSurface,
    );
    final panelBorder = backdropVisual.workspaceSurfaceBorder(
      env,
      solidSurface: solidSurface,
    );
    final titleInk = backdropVisual.l1CardInk(env, solidSurface: solidSurface);
    final detailInk = backdropVisual.l1CardMutedInk(
      env,
      solidSurface: solidSurface,
    );
    final progressTrack = crystal ? MobileEnvPalette.dark.line12 : env.line10;
    final cloudBg =
        crystal
            ? MobileEnvPalette.dark.storageCloudBg
            : context.env.storageCloudBg;
    final cloudInk =
        crystal ? MobileEnvPalette.dark.storageCloud : context.env.storageCloud;
    // 对齐原型 `.storage-strip`：纯色模式无外框仅留底边发丝线；壁纸生效时浮出轻磨砂卡片保底对比度。
    return InkWell(
      onTap: onTap,
      borderRadius: panelFill != null ? BorderRadius.circular(18) : null,
      child: Container(
        padding:
            panelFill != null
                ? const EdgeInsets.symmetric(horizontal: 14, vertical: 12)
                : const EdgeInsets.only(bottom: 14),
        decoration:
            panelFill != null
                ? BoxDecoration(
                  color: panelFill,
                  borderRadius: BorderRadius.circular(18),
                  border:
                      panelBorder != null
                          ? Border.all(color: panelBorder)
                          : null,
                )
                : BoxDecoration(
                  border: Border(bottom: BorderSide(color: env.line07)),
                ),
        child: Row(
          children: [
            Container(
              width: 43,
              height: 43,
              decoration: BoxDecoration(
                color: cloudBg,
                borderRadius: BorderRadius.circular(13),
              ),
              alignment: Alignment.center,
              child: OmniIcon(icon: OmniIcons.cloud, size: 21, color: cloudInk),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        l10n.filesStorageUsage,
                        style: TextStyle(
                          color: titleInk,
                          fontSize: AppTypography.bodyLarge,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          line,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            color: detailInk,
                            fontSize: AppTypography.labelSmall,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: value == null ? 0 : value.usageRatio.clamp(0, 1),
                      minHeight: 3,
                      color: context.env.storageProgressFill,
                      backgroundColor: progressTrack,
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
}

/// 移动端行/卡片「更多」：统一动作抽屉。
///
/// 动作集与可见性规则完全来自 [buildFileNodeMenuDescriptors]（桌面右键菜单
/// 同一个来源），抽屉只负责呈现与派发，避免"手机少了几项"这类漂移。
/// 末尾追加「详情」进入 Inspector，保留原有的检视能力。
Future<void> _showMobileFileActions(
  BuildContext context, {
  required WidgetRef ref,
  required FileNode file,
  required FileBrowserController controller,
  required FileBrowserState state,
}) async {
  final l10n = AppLocalizations.of(context);
  final recycle = state.section == FileManagerSection.recycleBin;
  final favorites = state.section == FileManagerSection.favorites;
  final actions = _buildFileNodeActions(
    context,
    ref,
    controller,
    recycle: recycle,
    favorites: favorites,
  );
  final descriptors = buildFileNodeMenuDescriptors(
    context,
    file: file,
    actions: actions,
    showingRecycleBin: recycle,
    showingFavorites: favorites,
    favorited: state.favoriteIdSet.contains(file.id),
  );
  final items = <MobileActionItem>[
    if (!recycle)
      MobileActionItem(
        label: l10n.filesInspectorTitle,
        icon: Icons.info_outline_rounded,
        onTap: () => controller.inspectNode(file.id),
      ),
    if (!recycle)
      MobileActionItem(
        label: l10n.searchFooterSelect,
        icon: Icons.check_circle_outline_rounded,
        onTap: () => controller.toggleSelection(file.id),
      ),
    for (final descriptor in descriptors)
      MobileActionItem(
        label: descriptor.label,
        icon: descriptor.icon,
        destructive: descriptor.destructive,
        onTap:
            () => dispatchFileNodeMenuAction(descriptor.action, file, actions),
      ),
  ];
  if (items.isEmpty) {
    return;
  }
  await showMobileActionSheet(
    context,
    title: file.name,
    subtitle: file.isFolder ? l10n.filesFolder : l10n.desktopNavFiles,
    actions: items,
  );
}

/// 共享空间头卡（原型 `.mf-space-card`）：accent 9% 洗底 + 22% 描边，
/// 图标舱 + Household space + 用量/条目说明。
class _HomeSharedSpaceHeader extends StatelessWidget {
  const _HomeSharedSpaceHeader({required this.state});

  final FileBrowserState state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final usage = state.sharedSpaceUsage;
    final capacity =
        usage == null || usage.isUnlimited
            ? l10n.filesSharedSpaceUnlimited
            : formatFileSize(usage.maxBytes);
    final subtitle =
        usage == null
            ? l10n.filesSharedSpaceDesc
            : l10n.filesSharedSpaceInfo(
              formatFileSize(usage.usedBytes),
              capacity,
              usage.fileCount,
            );
    final env = context.env;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropVisual = BackdropVisualScope.of(context);
    final crystal = backdropVisual.isLightGlassOverDarkWallpaper(
      env,
      solidSurface: solidSurface,
    );
    final titleInk = backdropVisual.l1CardInk(env, solidSurface: solidSurface);
    final subInk = backdropVisual.l1CardMutedInk(
      env,
      solidSurface: solidSurface,
    );
    final accentIcon = crystal ? MobileEnvPalette.dark.accent : env.accentInk;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DecoratedBox(
        decoration:
            crystal
                ? backdropVisual.l1CardDecoration(
                  env,
                  solidSurface: solidSurface,
                  borderRadius: BorderRadius.circular(18),
                )
                : BoxDecoration(
                  color: env.accent.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: env.accent.withValues(alpha: 0.22)),
                ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color:
                      crystal ? MobileEnvPalette.dark.line15 : env.surfaceTint,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Center(
                  child: OmniIcon(
                    icon: OmniIcons.users,
                    size: 20,
                    color: accentIcon,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.filesSharedSpaceInfoTitle,
                      style: TextStyle(
                        color: titleInk,
                        fontSize: AppTypography.bodyMedium,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: subInk,
                        fontSize: AppTypography.labelSmall,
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

/// 分区卡图标映射：与设计原型一致的描边图标集。
/// 其余分区（共享/传输/存储）底部面板；超管分区按权限过滤。
void showFileMoreSectionsSheet(
  BuildContext context,
  WidgetRef ref,
  ValueChanged<FileManagerSection> onOpen,
) {
  final l10n = AppLocalizations.of(context);
  final user = ref.read(authSessionProvider).value?.user;
  final canManageSystemConfig =
      user?.permissions.contains('system:config:manage') ?? false;
  const primarySections = <FileManagerSection>[
    FileManagerSection.allFiles,
    FileManagerSection.recent,
    FileManagerSection.favorites,
    FileManagerSection.myShares,
    FileManagerSection.sharedWithMe,
    FileManagerSection.recycleBin,
  ];
  final groups = <_FileMoreSectionGroup, List<FileManagerSection>>{
    for (final entry in _fileMoreSectionGroups.entries)
      entry.key: [
        for (final item in entry.value)
          if (!primarySections.contains(item) &&
              (canManageSystemConfig ||
                  !_superAdminOnlySections.contains(item)))
            item,
      ],
  }..removeWhere((_, value) => value.isEmpty);

  final ambience = MobileSheetAmbience.capture(context);
  showMobileModalSheet<void>(
    context: context,
    showDragHandle: true,
    useRootNavigator: true,
    isScrollControlled: true,
    presentation: MobileSheetPresentation.bottomSheet,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.85,
    ),
    backgroundColor: context.env.sheetSolid,
    builder:
        (sheetContext) => MobileSheetSemantics(
          child: ambience.wrap(
            SafeArea(
              top: false,
              // 小屏/大字号下分组列表可能超出 sheet 可用高，滚动兜底。
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final entry in groups.entries) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 2),
                        child: Text(
                          entry.key.labelOf(l10n),
                          style: TextStyle(
                            fontSize: AppTypography.labelSmall,
                            height: 1.45,
                            letterSpacing: 1.5,
                            fontWeight: FontWeight.w700,
                            color: context.env.groupLabelInk,
                          ),
                        ),
                      ),
                      for (final item in entry.value)
                        _MoreSheetRow(
                          icon: item.icon,
                          label: item.labelOf(l10n),
                          onTap: () {
                            Navigator.of(sheetContext).pop();
                            onOpen(item);
                          },
                        ),
                      const SizedBox(height: 8),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
  );
}
