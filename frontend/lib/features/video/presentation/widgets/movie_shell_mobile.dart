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

  /// 托管四段次序（For you/Films/Series/Anime），横滑切换依据。
  static const List<MovieSection> hostedSections = [
    MovieSection.continueWatching,
    MovieSection.movies,
    MovieSection.tvShows,
    MovieSection.anime,
  ];

  @override
  ConsumerState<_MovieMobileShell> createState() => _MovieMobileShellState();
}

class _MovieMobileShellState extends ConsumerState<_MovieMobileShell> {
  /// 当前生效分段（不在四段内的管理分区按首段计）。
  MovieSection get effectiveSection =>
      _MovieMobileShell.hostedSections.contains(widget.section)
          ? widget.section
          : _MovieMobileShell.hostedSections.first;

  bool get _isMainSection =>
      _MovieMobileShell.hostedSections.contains(widget.section);

  /// 搜索统一进全局覆盖层并预选影视档：页内不再自建过滤条，
  /// 页内条只能过滤已加载分页，覆盖层走服务端关键词覆盖全库。
  void _openGlobalSearch() {
    unawaited(context.push('/search?scope=video'));
  }

  /// 托管态左上角返回直接离开模块；分区切换不是导航历史，避免返回时
  /// 在来源分区与 For you 之间乒乓。
  void _handleBack(BuildContext context) {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      context.go('/library');
    }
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
            final content = Column(
              children: [
                MobileModuleHeader(
                  title:
                      _isMainSection
                          ? l10n.moduleMoviesTitle
                          : widget.section.labelOf(l10n),
                  subtitle: l10n.moviesModuleSubtitle(
                    widget.counts[MovieSection.movies] ?? 0,
                    widget.counts[MovieSection.continueWatching] ?? 0,
                  ),
                  onBack: () => _handleBack(context),
                  actions: [
                    if (_isMainSection)
                      MobileGlassIconButton(
                        tooltip: l10n.videoCollectionsSubtitle,
                        icon: Icons.bookmarks_outlined,
                        onPressed: () => _openLibraryHubSheet(context),
                      ),
                    MobileGlassIconButton(
                      tooltip: l10n.videoSearch,
                      icon: Icons.search_rounded,
                      onPressed: _openGlobalSearch,
                    ),
                  ],
                ),
                if (_isMainSection)
                  _MovieMobileSectionBar(
                    section: widget.section,
                    onSectionSelected: widget.onSectionSelected,
                  ),
                Expanded(
                  child:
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
                          : MobileSectionSwipe(
                            onSwipe: (toNext) {
                              final target = adjacentSection(
                                _MovieMobileShell.hostedSections,
                                effectiveSection,
                                toNext,
                              );
                              if (target != null) {
                                widget.onSectionSelected?.call(target);
                              }
                            },
                            child: pageContentFor(widget.section),
                          ),
                ),
              ],
            );
            // 样例 module-overlay：深玻璃表面（≈.94 不透明）+ 平板 650/760 限宽居中。
            return MobilePageSurface(
              exposeBackdrop: true,
              backdropOpacity: 0.92,
              child: MobileConstrainedContent(child: content),
            );
          },
        ),
      ),
    );
  }

  /// 托管顶栏「片单/记录」入口：用贴底玻璃面板直达 收藏 / 待看清单 / 合集 / 观看历史。
  Future<void> _openLibraryHubSheet(BuildContext hostContext) async {
    final ambience = MobileSheetAmbience.capture(hostContext);
    final targetSection = await showModalBottomSheet<MovieSection>(
      context: hostContext,
      backgroundColor: Colors.transparent,
      barrierColor: hostContext.env.modalScrim,
      builder:
          (sheetContext) => MobileSheetSemantics(
            child: ambience.wrap(
              _HostedLibraryHubSheet(
                counts: widget.counts,
                canManage: widget.canManage,
                onSelect: (section) => Navigator.of(sheetContext).pop(section),
              ),
            ),
          ),
    );
    if (targetSection == null || !mounted) {
      return;
    }
    unawaited(context.push('/video?section=${targetSection.name}'));
  }
}

class _MovieMobileSectionBar extends StatelessWidget {
  const _MovieMobileSectionBar({
    required this.section,
    required this.onSectionSelected,
  });

  final MovieSection section;
  final ValueChanged<MovieSection>? onSectionSelected;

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
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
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
