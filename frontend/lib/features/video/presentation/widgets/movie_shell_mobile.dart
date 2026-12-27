part of 'movie_shell.dart';

class _MovieMobileShell extends ConsumerStatefulWidget {
  const _MovieMobileShell({
    required this.section,
    required this.childFor,
    required this.canManage,
    required this.childOwnsScroll,
    this.counts = const {},
    this.onSectionSelected,
    this.onRefresh,
  });

  final MovieSection section;

  /// 按分区构建内容：跟手横滑要能提前画出邻位，内容不能只按当前分区算一次。
  final Widget Function(MovieSection section) childFor;
  final bool canManage;
  final Map<MovieSection, int> counts;
  final bool childOwnsScroll;
  final ValueChanged<MovieSection>? onSectionSelected;
  final Future<void> Function()? onRefresh;

  /// 托管七段次序（对齐原型：For you / Films / Series / Anime / Favorites / Watchlist / History）。
  static const List<MovieSection> hostedSections = [
    MovieSection.continueWatching,
    MovieSection.movies,
    MovieSection.tvShows,
    MovieSection.anime,
    MovieSection.favorites,
    MovieSection.watchlist,
    MovieSection.history,
  ];

  @override
  ConsumerState<_MovieMobileShell> createState() => _MovieMobileShellState();
}

class _MovieMobileShellState extends ConsumerState<_MovieMobileShell> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  bool _searchOpen = false;

  bool get _isMainSection =>
      _MovieMobileShell.hostedSections.contains(widget.section);

  @override
  void initState() {
    super.initState();
    _searchFocusNode.addListener(_onSearchFocusChanged);
  }

  void _onSearchFocusChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode
      ..removeListener(_onSearchFocusChanged)
      ..dispose();
    super.dispose();
  }

  /// 原位折叠搜索栏（对齐原型 `Movies.tsx` 头部搜索交互）；同时保留「全库搜索」入口跳转 `/search?scope=video`。
  void _toggleInlineSearch() {
    setState(() {
      _searchOpen = !_searchOpen;
    });
    if (_searchOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocusNode.requestFocus();
      });
    } else {
      _searchController.clear();
      ref.read(movieCenterControllerProvider.notifier).setSearchQuery('');
    }
  }

  void _openGlobalSearch() {
    final q = _searchController.text.trim();
    final suffix = q.isEmpty ? '' : '&q=${Uri.encodeQueryComponent(q)}';
    unawaited(context.push('/search?scope=video$suffix'));
  }

  /// 托管态左上角返回直接离开模块；离开时同步清空影视内联搜索，防止重进后残留隐形过滤态。
  void _handleBack(BuildContext context) {
    if (_searchController.text.isNotEmpty || _searchOpen) {
      _searchController.clear();
      ref.read(movieCenterControllerProvider.notifier).setSearchQuery('');
    }
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      context.go('/library');
    }
  }

  Future<void> _refreshImportedMovies() async {
    await ref.read(movieCenterControllerProvider.notifier).refresh();
    if (!mounted) return;
    ref.invalidate(movieDashboardProvider);
  }

  Future<MediaImportCompletionState?> _importExistingMovieFiles(
    List<String> fileNodeIds, {
    required bool matchMetadata,
  }) async {
    final tasks = await ref
        .read(fileBrowserControllerProvider.notifier)
        .requestMediaImports(fileNodeIds: fileNodeIds, mediaType: 'VIDEO');
    if (!mounted) return null;
    final waiter = ref.read(mediaImportTaskWaiterProvider);
    for (final task in tasks) {
      await waiter.waitForTerminal(task.taskId);
      if (!mounted) return null;
      if (matchMetadata) {
        await ref
            .read(movieCenterControllerProvider.notifier)
            .createScrapeTaskForFileNodeId(task.fileNodeId);
      }
    }
    if (!mounted) return null;
    await _refreshImportedMovies();
    return MediaImportCompletionState.completed;
  }

  @override
  Widget build(BuildContext context) {
    Widget pageContentFor(MovieSection section) {
      if (widget.childOwnsScroll) {
        return Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                color: context.env.ink,
                onRefresh: widget.onRefresh ?? () async {},
                child: widget.childFor(section),
              ),
            ),
          ],
        );
      }
      return RefreshIndicator(
        displacement: 40,
        edgeOffset: 0,
        strokeWidth: 2.5,
        color: context.env.ink,
        onRefresh: () async {
          await (widget.onRefresh ?? () async {})();
          await Future<void>.delayed(const Duration(milliseconds: 200));
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
              sliver: SliverToBoxAdapter(child: widget.childFor(section)),
            ),
          ],
        ),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleBack(context);
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Builder(
          builder: (context) {
            final l10n = AppLocalizations.of(context);
            final mediaSize = MediaQuery.sizeOf(context);
            final isTablet = ResponsiveBreakpoints.isTabletViewport(mediaSize);
            final tabletEmbedded = MobileShellScope.isTabletEmbedded(context);
            final movieHorizPad =
                isTablet ? TabletV2Tokens.gutterFor(mediaSize.width) : 20.0;
            final titleText =
                _isMainSection
                    ? l10n.moduleMoviesTitle
                    : widget.section.labelOf(l10n);
            final subtitleText = l10n.moviesModuleSubtitle(
              (widget.counts[MovieSection.movies] ?? 0) +
                  (widget.counts[MovieSection.tvShows] ?? 0) +
                  (widget.counts[MovieSection.anime] ?? 0),
              widget.counts[MovieSection.continueWatching] ?? 0,
            );
            Widget buildImportButton({required bool tabletV2}) {
              return MediaImportButton(
                subsystemDirectory: 'Media',
                sheetTitle: l10n.desktopMediaImportMoviesTitle,
                allowSharedSpace: true,
                showMetadataMatching: true,
                acceptedExtensions: const <String>[
                  'mkv',
                  'mp4',
                  'm4v',
                  'mov',
                  'avi',
                  'wmv',
                  'flv',
                  'webm',
                  'ts',
                  'm2ts',
                  'mpg',
                  'mpeg',
                  'rmvb',
                ],
                onImportComplete: _refreshImportedMovies,
                onImportCompleteWithOptions: (
                  result, {
                  required matchMetadata,
                }) async {
                  final waiter = ref.read(mediaImportTaskWaiterProvider);
                  for (final imported in result.imported) {
                    final taskId = imported.mediaAutoImportTaskId;
                    if (taskId != null) {
                      await waiter.waitForTerminal(taskId);
                    }
                    if (!mounted) return null;
                    if (matchMetadata) {
                      await ref
                          .read(movieCenterControllerProvider.notifier)
                          .createScrapeTaskForFileNodeId(imported.fileNodeId);
                    }
                  }
                  if (!mounted) return null;
                  await _refreshImportedMovies();
                  return null;
                },
                onExistingFilesPicked:
                    ({
                      required fileNodeIds,
                      required spaceType,
                      required matchMetadata,
                    }) => _importExistingMovieFiles(
                      fileNodeIds,
                      matchMetadata: matchMetadata,
                    ),
                style: ImportButtonStyle.iconButton,
                buttonBuilder:
                    (buttonContext, {required onPressed, required busy}) =>
                        tabletV2
                            ? TabletTopbarActionButton(
                              tooltip: l10n.filesImport,
                              icon: OmniIcons.plus,
                              onTap: busy ? () {} : () => onPressed?.call(),
                            )
                            : MobileGlassIconButton(
                              tooltip: l10n.filesImport,
                              vector: OmniIcons.plus,
                              onPressed: busy ? () {} : () => onPressed?.call(),
                            ),
              );
            }

            if (tabletEmbedded) {
              final topbarHeight = TabletTopbar.estimatedHeight(
                context,
                hasSubtitle: subtitleText.isNotEmpty,
              );
              const subheaderHeight = 46.0;
              return MobilePageSurface(
                exposeBackdrop: true,
                child: TabletFloatingTopbarViewport(
                  horizontalPadding: movieHorizPad,
                  scrollResetKey: _isMainSection ? null : titleText,
                  pinnedSubheaderHeight: _isMainSection ? subheaderHeight : 0.0,
                  pinnedSubheader:
                      _isMainSection
                          ? _MovieMobileSectionBar(
                            section: widget.section,
                            onSectionSelected: widget.onSectionSelected,
                            compactVerticalPad: true,
                            horizontalPaddingOverride: 0.0,
                          )
                          : null,
                  topbar: TabletTopbar(
                    title: titleText,
                    subtitle: subtitleText,
                    onBack: _isMainSection ? null : () => _handleBack(context),
                    searchPlaceholder: l10n.videoSearch,
                    searchValue: _searchController.text,
                    onSearchChanged:
                        _isMainSection
                            ? (value) {
                              if (_searchController.text != value) {
                                _searchController.text = value;
                              }
                              ref
                                  .read(movieCenterControllerProvider.notifier)
                                  .setSearchQuery(value);
                              setState(() {});
                            }
                            : null,
                    actions: [
                      if (_isMainSection && widget.canManage)
                        buildImportButton(tabletV2: true),
                    ],
                  ),
                  child: NestedScrollView(
                    headerSliverBuilder:
                        (context, _) => [
                          SliverToBoxAdapter(
                            child: SizedBox(
                              height:
                                  topbarHeight +
                                  (_isMainSection
                                      ? subheaderHeight + 14.0
                                      : 12.0),
                            ),
                          ),
                        ],
                    body:
                        _isMainSection
                            ? MobileSegmentPager<MovieSection>(
                              sections: _MovieMobileShell.hostedSections,
                              current: widget.section,
                              onChanged:
                                  (section) =>
                                      widget.onSectionSelected?.call(section),
                              pageBuilder:
                                  (context, section) => pageContentFor(section),
                            )
                            : pageContentFor(widget.section),
                  ),
                ),
              );
            }

            final content = MobileOverlayScaffold(
              title: titleText,
              subtitle: subtitleText,
              headerHorizontalPadding: isTablet ? movieHorizPad : 14.0,
              onBack: () => _handleBack(context),
              scrollResetKey: widget.section,
              actions: [
                if (_isMainSection && widget.canManage)
                  buildImportButton(tabletV2: false),
                if (_isMainSection)
                  MobileGlassIconButton(
                    tooltip: l10n.videoSearch,
                    vector: OmniIcons.search,
                    onPressed: _toggleInlineSearch,
                  ),
              ],
              bodyBuilder:
                  (context, topInset) => NestedScrollView(
                    headerSliverBuilder:
                        (context, _) => [
                          SliverToBoxAdapter(child: SizedBox(height: topInset)),
                          if (_isMainSection)
                            SliverToBoxAdapter(
                              child: AnimatedSize(
                                duration: MotionToken.reduced(
                                  context,
                                  MotionToken.pageSwitch,
                                ),
                                curve: MotionToken.easeOutMobile,
                                alignment: Alignment.topCenter,
                                child:
                                    _searchOpen
                                        ? Padding(
                                          padding: EdgeInsets.fromLTRB(
                                            movieHorizPad,
                                            4,
                                            movieHorizPad,
                                            6,
                                          ),
                                          child: Align(
                                            alignment: Alignment.centerLeft,
                                            child: ConstrainedBox(
                                              // 对齐原型 tablet.css:15：平板影视搜索栏限宽 520px。
                                              constraints: BoxConstraints(
                                                maxWidth:
                                                    MediaQuery.sizeOf(
                                                              context,
                                                            ).shortestSide >=
                                                            700
                                                        ? 520
                                                        : double.infinity,
                                              ),
                                              child: Container(
                                                height: 44,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 14,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color:
                                                      context.env.surfaceTint,
                                                  borderRadius:
                                                      BorderRadius.circular(14),
                                                  border: Border.all(
                                                    color:
                                                        _searchFocusNode
                                                                .hasFocus
                                                            ? context.env.accent
                                                            : context
                                                                .env
                                                                .line12,
                                                  ),
                                                ),
                                                child: Row(
                                                  children: [
                                                    Expanded(
                                                      child: TextField(
                                                        controller:
                                                            _searchController,
                                                        focusNode:
                                                            _searchFocusNode,
                                                        textAlignVertical:
                                                            TextAlignVertical
                                                                .center,
                                                        style: TextStyle(
                                                          color:
                                                              context.env.ink,
                                                          fontSize:
                                                              AppTypography
                                                                  .bodyMedium,
                                                        ),
                                                        decoration: InputDecoration(
                                                          isCollapsed: true,
                                                          isDense: true,
                                                          constraints:
                                                              const BoxConstraints(),
                                                          filled: false,
                                                          fillColor:
                                                              Colors
                                                                  .transparent,
                                                          contentPadding:
                                                              EdgeInsets.zero,
                                                          border:
                                                              InputBorder.none,
                                                          enabledBorder:
                                                              InputBorder.none,
                                                          focusedBorder:
                                                              InputBorder.none,
                                                          hintText:
                                                              l10n.videoSearch,
                                                          hintStyle: TextStyle(
                                                            color:
                                                                context
                                                                    .env
                                                                    .inkMuted,
                                                            fontSize:
                                                                AppTypography
                                                                    .bodyMedium,
                                                          ),
                                                        ),
                                                        onChanged: (value) {
                                                          ref
                                                              .read(
                                                                movieCenterControllerProvider
                                                                    .notifier,
                                                              )
                                                              .setSearchQuery(
                                                                value,
                                                              );
                                                          setState(() {});
                                                        },
                                                        onSubmitted:
                                                            (_) =>
                                                                _openGlobalSearch(),
                                                      ),
                                                    ),
                                                    if (_searchController
                                                        .text
                                                        .isNotEmpty)
                                                      GestureDetector(
                                                        onTap: () {
                                                          _searchController
                                                              .clear();
                                                          ref
                                                              .read(
                                                                movieCenterControllerProvider
                                                                    .notifier,
                                                              )
                                                              .setSearchQuery(
                                                                '',
                                                              );
                                                          setState(() {});
                                                        },
                                                        child: Padding(
                                                          padding:
                                                              const EdgeInsets.all(
                                                                6,
                                                              ),
                                                          child: OmniIcon(
                                                            icon:
                                                                OmniIcons.close,
                                                            size: 14,
                                                            color:
                                                                context
                                                                    .env
                                                                    .inkMuted,
                                                          ),
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        )
                                        : const SizedBox.shrink(),
                              ),
                            ),
                          if (_isMainSection)
                            TabletFloatingTabBarSliver(
                              height: 60,
                              child: _MovieMobileSectionBar(
                                section: widget.section,
                                onSectionSelected: widget.onSectionSelected,
                                compactVerticalPad: true,
                              ),
                            ),
                        ],
                    body:
                        _isMainSection
                            ? MobileSegmentPager<MovieSection>(
                              sections: _MovieMobileShell.hostedSections,
                              current: widget.section,
                              onChanged:
                                  (section) =>
                                      widget.onSectionSelected?.call(section),
                              pageBuilder:
                                  (context, section) => pageContentFor(section),
                            )
                            : pageContentFor(widget.section),
                  ),
            );
            // 对齐原型 tablet.css:6-8：顶栏毛玻璃通栏铺满，主体按设备档位放宽。
            return MobilePageSurface(
              exposeBackdrop: true,
              backdropOpacity: 0.92,
              child: content,
            );
          },
        ),
      ),
    );
  }
}

class _MovieMobileSectionBar extends StatelessWidget {
  const _MovieMobileSectionBar({
    required this.section,
    required this.onSectionSelected,
    this.compactVerticalPad = false,
    this.horizontalPaddingOverride,
  });

  final MovieSection section;
  final ValueChanged<MovieSection>? onSectionSelected;
  final bool compactVerticalPad;
  final double? horizontalPaddingOverride;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    String labelOf(MovieSection value) => switch (value) {
      MovieSection.continueWatching => l10n.videoSectionForYou,
      MovieSection.movies => l10n.videoSectionFilms,
      MovieSection.tvShows => l10n.videoSectionSeries,
      _ => value.labelOf(l10n),
    };
    final effective =
        _MovieMobileShell.hostedSections.contains(section)
            ? section
            : _MovieMobileShell.hostedSections.first;
    final mediaSize = MediaQuery.sizeOf(context);
    final isTablet = ResponsiveBreakpoints.isTabletViewport(mediaSize);
    final horizPad =
        horizontalPaddingOverride ??
        (isTablet ? TabletV2Tokens.gutterFor(mediaSize.width) : 20.0);
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          horizPad,
          compactVerticalPad ? 0 : (isTablet ? 0 : 8),
          horizPad,
          compactVerticalPad ? 0 : (isTablet ? 16 : 14),
        ),
        child: MobileSegmentedControl<MovieSection>(
          values: _MovieMobileShell.hostedSections,
          selected: effective,
          labelBuilder: labelOf,
          onSelected: (value) => onSectionSelected?.call(value),
        ),
      ),
    );
  }
}
