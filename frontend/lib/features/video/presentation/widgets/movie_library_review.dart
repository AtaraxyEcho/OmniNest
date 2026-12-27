part of 'movie_management.dart';

/// 媒体库审阅工作区：展示扫描 run 概览与媒体树，支持勾选候选并入库。
///
/// 媒体树为父子嵌套列表：文件夹节点原地展开并懒加载子节点，叶子节点
/// 直接勾选；不再使用右侧详情面板与面包屑钻取。[treeHeight] 为媒体树
/// 可视区高度，调用方按宿主窗口高度调整；默认值适配电影模块管理面板。
enum _ReviewScope {
  pending('PENDING'),
  imported('IMPORTED'),
  issues('ISSUES');

  const _ReviewScope(this.apiValue);
  final String apiValue;
}

class MediaLibraryReviewWorkspace extends ConsumerStatefulWidget {
  const MediaLibraryReviewWorkspace({
    required this.source,
    this.treeHeight = 460,
    super.key,
  });

  final VideoLibrarySource source;

  /// 媒体树可视区高度；媒体树在该固定高度内滚动。
  final double treeHeight;

  @override
  ConsumerState<MediaLibraryReviewWorkspace> createState() =>
      MediaLibraryReviewWorkspaceState();
}

class MediaLibraryReviewWorkspaceState
    extends ConsumerState<MediaLibraryReviewWorkspace> {
  String? _runId;
  int? _selectionRevision;
  int _page = 0;
  _ReviewScope _scope = _ReviewScope.pending;
  bool _mutating = false;

  @override
  void didUpdateWidget(covariant MediaLibraryReviewWorkspace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.source.id != widget.source.id) {
      _runId = null;
      _selectionRevision = null;
      _page = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final runProvider = latestMediaScanRunProvider(widget.source.id);
    ref.listen(runProvider, (previous, next) {
      final nextRun = next.asData?.value;
      if (nextRun != null && nextRun.id != _runId && mounted) {
        setState(() {
          _runId = nextRun.id;
          _selectionRevision = nextRun.selectionRevision;
          _page = 0;
        });
      } else if (nextRun != null &&
          !_mutating &&
          nextRun.selectionRevision != _selectionRevision &&
          mounted) {
        setState(() => _selectionRevision = nextRun.selectionRevision);
      }
    });
    final runState = ref.watch(runProvider);
    return runState.when(
      loading: () => const _MediaLibraryLoadingSkeleton(),
      error:
          (error, _) => MovieNoticePanel(
            icon: Icons.error_outline_rounded,
            title: l10n.videoLoadTreeFailed,
            message: movieErrorMessage(error, AppLocalizations.of(context)),
          ),
      data: (run) => _buildRun(context, l10n, run),
    );
  }

  Widget _buildRun(
    BuildContext context,
    AppLocalizations l10n,
    MediaScanRun? run,
  ) {
    if (run == null) {
      return MovieNoticePanel(
        icon: Icons.manage_search_rounded,
        title: l10n.videoDiscoveryTitle,
        message: l10n.videoDiscoveryEmpty,
      );
    }
    if (run.active) {
      return _MediaLibraryTaskProgress(
        run: run,
        mutating: _mutating,
        onPause: run.status == 'APPLYING' ? () => _pause(run) : null,
        onCancel: () => _cancel(run),
      );
    }
    if (run.status == 'FAILED') {
      return MovieNoticePanel(
        icon: Icons.error_outline_rounded,
        title: l10n.videoDiscoveryTitle,
        message: l10n.videoDiscoveryFailed,
      );
    }
    if (run.status == 'CANCELLED') {
      return MovieNoticePanel(
        icon: Icons.cancel_outlined,
        title: l10n.videoDiscoveryTitle,
        message: l10n.videoDiscoveryCancelled,
      );
    }

    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final tree = ref.watch(
      mediaScanTreeProvider((
        runId: run.id,
        parentNodeId: null,
        page: _page,
        scope: _scope.apiValue,
      )),
    );
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ReviewSummaryBar(
          run: run,
          mutating: _mutating,
          onSelectAll: run.reviewable ? () => _toggle(run, 'ROOT', true) : null,
          onClear: run.reviewable ? () => _toggle(run, 'ROOT', false) : null,
          onApply:
              run.reviewable && run.selectedCount > 0
                  ? () => _apply(run)
                  : null,
        ),
        const SizedBox(height: 12),
        DesktopSeg<_ReviewScope>(
          small: true,
          options: _ReviewScope.values,
          value: _scope,
          labelOf:
              (scope) => switch (scope) {
                _ReviewScope.pending => isZh ? '待入库' : 'Pending',
                _ReviewScope.imported => isZh ? '已入库' : 'Imported',
                _ReviewScope.issues => isZh ? '需处理' : 'Issues',
              },
          onChanged: (next) {
            if (next != _scope) {
              setState(() {
                _scope = next;
                _page = 0;
              });
            }
          },
        ),
        const SizedBox(height: 12),
        tree.when(
          loading: () => const LinearProgressIndicator(),
          error:
              (error, _) => MovieNoticePanel(
                icon: Icons.error_outline_rounded,
                title: l10n.videoLoadTreeFailed,
                message: movieErrorMessage(error, AppLocalizations.of(context)),
              ),
          data: (page) => _buildTree(context, l10n, run, page),
        ),
      ],
    );
    return LayoutBuilder(
      builder:
          (context, constraints) =>
              constraints.hasBoundedHeight
                  ? SingleChildScrollView(child: content)
                  : content,
    );
  }

  /// 媒体树容器：固定高度内滚动的父子嵌套列表，根层分页条置于容器下方。
  Widget _buildTree(
    BuildContext context,
    AppLocalizations l10n,
    MediaScanRun run,
    MediaPage<MediaScanTreeNode> page,
  ) {
    final canSelect = run.reviewable && !_mutating;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: widget.treeHeight,
          decoration: BoxDecoration(
            color: context.videoColors.surfaceContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          clipBehavior: Clip.antiAlias,
          child:
              page.items.isEmpty
                  ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        l10n.videoNoCandidates,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: context.videoColors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  )
                  : ListView(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    children: [
                      for (final node in page.items)
                        _MediaTreeNodeTile(
                          run: run,
                          node: node,
                          level: 0,
                          scope: _scope.apiValue,
                          canSelect: canSelect,
                          onToggle:
                              (node, selected) =>
                                  _toggle(run, node.nodeId, selected),
                        ),
                    ],
                  ),
        ),
        if (page.totalPages > 1)
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              IconButton(
                onPressed:
                    page.page > 0 ? () => setState(() => _page = 0) : null,
                tooltip: MaterialLocalizations.of(context).firstPageTooltip,
                icon: const Icon(Icons.first_page_rounded, size: 20),
              ),
              IconButton(
                onPressed: page.page > 0 ? () => setState(() => _page--) : null,
                tooltip: MaterialLocalizations.of(context).previousPageTooltip,
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Text(
                l10n.adminListRangeLabel(
                  page.page * (page.size > 0 ? page.size : 1) + 1,
                  ((page.page + 1) * (page.size > 0 ? page.size : 1)).clamp(
                    0,
                    page.totalElements,
                  ),
                  page.totalElements,
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              IconButton(
                onPressed:
                    page.page + 1 < page.totalPages
                        ? () => setState(() => _page++)
                        : null,
                tooltip: MaterialLocalizations.of(context).nextPageTooltip,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
              IconButton(
                onPressed:
                    page.page + 1 < page.totalPages
                        ? () => setState(() => _page = page.totalPages - 1)
                        : null,
                tooltip: MaterialLocalizations.of(context).lastPageTooltip,
                icon: const Icon(Icons.last_page_rounded, size: 20),
              ),
            ],
          ),
      ],
    );
  }

  Future<void> _toggle(MediaScanRun run, String nodeId, bool selected) async {
    setState(() => _mutating = true);
    try {
      final summary = await ref
          .read(videoLibrarySourceActionsProvider)
          .updateSelection(
            run: run,
            nodeId: nodeId,
            selected: selected,
            expectedRevision: _selectionRevision,
          );
      if (!mounted) {
        return;
      }
      setState(() {
        _selectionRevision = summary.revision;
      });
      // 勾选会影响任意已展开层级的聚合状态，整体失效以刷新嵌套树。
      ref.invalidate(mediaScanTreeProvider);
    } on Exception catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          movieErrorMessage(error, AppLocalizations.of(context)),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _mutating = false);
      }
    }
  }

  Future<void> _apply(MediaScanRun run) async {
    setState(() => _mutating = true);
    try {
      final task = await ref
          .read(videoLibrarySourceActionsProvider)
          .apply(run, expectedRevision: _selectionRevision);
      if (mounted) {
        showMovieFeedback(context, task.message);
      }
    } on Exception catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          movieErrorMessage(error, AppLocalizations.of(context)),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _mutating = false);
      }
    }
  }

  Future<void> _pause(MediaScanRun run) async {
    setState(() => _mutating = true);
    try {
      await ref.read(videoLibrarySourceActionsProvider).pause(run);
    } on Exception catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          movieErrorMessage(error, AppLocalizations.of(context)),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _mutating = false);
      }
    }
  }

  Future<void> _cancel(MediaScanRun run) async {
    setState(() => _mutating = true);
    try {
      await ref.read(videoLibrarySourceActionsProvider).cancel(run);
    } on Exception catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          movieErrorMessage(error, AppLocalizations.of(context)),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _mutating = false);
      }
    }
  }
}

class _ReviewSummaryBar extends StatelessWidget {
  const _ReviewSummaryBar({
    required this.run,
    required this.mutating,
    required this.onSelectAll,
    required this.onClear,
    required this.onApply,
  });

  final MediaScanRun run;
  final bool mutating;
  final VoidCallback? onSelectAll;
  final VoidCallback? onClear;
  final VoidCallback? onApply;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final applyButton = FilledButton.icon(
      onPressed: mutating ? null : onApply,
      icon:
          mutating
              ? const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
              : const Icon(Icons.library_add_outlined),
      label: Text(l10n.videoAddSelectedToLibrary),
    );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.videoColors.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final title = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.videoDiscoveryTitle,
                    style: TextStyle(
                      color: context.videoColors.onSurface,
                      fontSize: AppTypography.titleMedium,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    l10n.videoReviewSelectionHint,
                    style: TextStyle(
                      color: context.videoColors.onSurfaceVariant,
                      fontSize: AppTypography.bodySmall,
                    ),
                  ),
                ],
              );
              if (constraints.maxWidth < 560) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [title, const SizedBox(height: 12), applyButton],
                );
              }
              return Row(
                children: [
                  Expanded(child: title),
                  const SizedBox(width: 16),
                  applyButton,
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              _ReviewMetric(
                icon: Icons.inventory_2_outlined,
                label: l10n.videoDiscoveryCandidates(run.candidateCount),
              ),
              _ReviewMetric(
                icon: Icons.check_circle_outline_rounded,
                label: l10n.videoDiscoverySelected(run.selectedCount),
                emphasized: run.selectedCount > 0,
              ),
              _ReviewMetric(
                icon: Icons.report_problem_outlined,
                label: l10n.videoDiscoveryIssues(
                  run.conflictCount + run.unmatchedCount,
                ),
                issue: run.conflictCount + run.unmatchedCount > 0,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              DesktopButton(
                label: l10n.videoSelectAllCandidates,
                icon: DesktopIcons.tasks,
                variant: DesktopButtonVariant.soft,
                onPressed: mutating ? null : onSelectAll,
              ),
              DesktopButton(
                label: l10n.videoClearCandidateSelection,
                icon: DesktopIcons.close,
                variant: DesktopButtonVariant.ghost,
                onPressed: mutating ? null : onClear,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReviewMetric extends StatelessWidget {
  const _ReviewMetric({
    required this.icon,
    required this.label,
    this.emphasized = false,
    this.issue = false,
  });

  final IconData icon;
  final String label;
  final bool emphasized;
  final bool issue;

  @override
  Widget build(BuildContext context) {
    final color =
        issue
            ? Theme.of(context).colorScheme.error
            : emphasized
            ? context.videoColors.primary
            : context.videoColors.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: AppTypography.bodySmall,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

/// 媒体树父子嵌套节点：文件夹节点原地展开并按页懒加载子节点，勾选走
/// 后端聚合选择接口；叶子节点展示匹配状态徽标。缩进在五层后封顶。
class _MediaTreeNodeTile extends ConsumerStatefulWidget {
  const _MediaTreeNodeTile({
    required this.run,
    required this.node,
    required this.level,
    required this.scope,
    required this.canSelect,
    required this.onToggle,
  });

  final MediaScanRun run;
  final MediaScanTreeNode node;
  final int level;
  final String scope;
  final bool canSelect;
  final void Function(MediaScanTreeNode node, bool selected) onToggle;

  @override
  ConsumerState<_MediaTreeNodeTile> createState() => _MediaTreeNodeTileState();
}

class _MediaTreeNodeTileState extends ConsumerState<_MediaTreeNodeTile> {
  static const _indentStep = 18.0;
  static const _maxIndent = 90.0;

  bool _expanded = false;
  int _childPage = 0;

  double get _indent {
    final raw = widget.level * _indentStep;
    return raw > _maxIndent ? _maxIndent : raw;
  }

  void _toggleExpanded() {
    setState(() {
      _expanded = !_expanded;
      _childPage = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.videoColors;
    final node = widget.node;
    final selected = node.selectionState == 'ALL';
    final partial = node.selectionState == 'PARTIAL';
    final childAsync =
        _expanded
            ? ref.watch(
              mediaScanTreeProvider((
                runId: widget.run.id,
                parentNodeId: node.nodeId,
                page: _childPage,
                scope: widget.scope,
              )),
            )
            : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: node.hasChildren ? _toggleExpanded : null,
          child: Container(
            padding: EdgeInsetsDirectional.fromSTEB(_indent + 8, 4, 10, 4),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: colors.outlineVariant.withValues(alpha: 0.2),
                ),
              ),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 24,
                  child:
                      node.hasChildren
                          ? AnimatedRotation(
                            turns: _expanded ? 0.25 : 0,
                            duration: MotionToken.reduced(
                              context,
                              const Duration(milliseconds: 150),
                            ),
                            child: Icon(
                              Icons.chevron_right_rounded,
                              size: 20,
                              color: colors.onSurfaceVariant,
                            ),
                          )
                          : null,
                ),
                Checkbox(
                  tristate: true,
                  value: partial ? null : selected,
                  onChanged:
                      widget.canSelect
                          ? (value) => widget.onToggle(node, value ?? !selected)
                          : null,
                ),
                const SizedBox(width: 4),
                Icon(
                  _mediaTreeNodeIcon(node.nodeType),
                  size: 18,
                  color: colors.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    node.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                if (node.hasChildren) ...[
                  const SizedBox(width: 8),
                  Text(
                    l10n.videoDiscoveryCandidates(node.candidateCount),
                    style: TextStyle(
                      color: colors.onSurfaceVariant,
                      fontSize: AppTypography.labelSmall,
                    ),
                  ),
                ],
                if (!node.hasChildren || node.issueCount > 0) ...[
                  const SizedBox(width: 8),
                  _CandidateStatusBadge(status: node.matchStatus),
                ],
              ],
            ),
          ),
        ),
        if (_expanded)
          childAsync!.when(
            loading:
                () => Padding(
                  padding: EdgeInsetsDirectional.fromSTEB(
                    _indent + 40,
                    10,
                    16,
                    10,
                  ),
                  child: const LinearProgressIndicator(minHeight: 2),
                ),
            error:
                (error, _) => Padding(
                  padding: EdgeInsetsDirectional.fromSTEB(
                    _indent + 40,
                    8,
                    16,
                    8,
                  ),
                  child: Text(
                    l10n.videoLoadTreeFailed,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: AppTypography.bodySmall,
                    ),
                  ),
                ),
            data:
                (page) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final child in page.items)
                      _MediaTreeNodeTile(
                        run: widget.run,
                        node: child,
                        level: widget.level + 1,
                        scope: widget.scope,
                        canSelect: widget.canSelect,
                        onToggle: widget.onToggle,
                      ),
                    if (page.totalPages > 1)
                      Padding(
                        padding: EdgeInsetsDirectional.fromSTEB(
                          _indent + 40,
                          2,
                          12,
                          2,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            IconButton(
                              onPressed:
                                  page.page > 0
                                      ? () => setState(() => _childPage--)
                                      : null,
                              tooltip:
                                  MaterialLocalizations.of(
                                    context,
                                  ).previousPageTooltip,
                              iconSize: 18,
                              icon: const Icon(Icons.chevron_left_rounded),
                            ),
                            Text(
                              l10n.adminListRangeLabel(
                                page.page * (page.size > 0 ? page.size : 1) + 1,
                                ((page.page + 1) * page.size).clamp(
                                  0,
                                  page.totalElements,
                                ),
                                page.totalElements,
                              ),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            IconButton(
                              onPressed:
                                  page.page + 1 < page.totalPages
                                      ? () => setState(() => _childPage++)
                                      : null,
                              tooltip:
                                  MaterialLocalizations.of(
                                    context,
                                  ).nextPageTooltip,
                              iconSize: 18,
                              icon: const Icon(Icons.chevron_right_rounded),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
          ),
      ],
    );
  }
}

class MediaLibraryAccessPanel extends ConsumerWidget {
  const MediaLibraryAccessPanel({required this.source, super.key});

  final VideoLibrarySource source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final access = ref.watch(mediaLibraryAccessProvider(source.id));
    return access.when(
      loading:
          () => const Padding(padding: EdgeInsets.all(32), child: AppLoading()),
      error:
          (error, _) => SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: MovieNoticePanel(
              icon: Icons.error_outline_rounded,
              title: l10n.videoLibraryAccessLoadFailed,
              message: movieErrorMessage(error, AppLocalizations.of(context)),
            ),
          ),
      data:
          (settings) => _MediaLibraryAccessForm(
            key: ValueKey('${source.id}:${settings.version}'),
            source: source,
            settings: settings,
          ),
    );
  }
}

class _MediaLibraryAccessForm extends ConsumerStatefulWidget {
  const _MediaLibraryAccessForm({
    required this.source,
    required this.settings,
    super.key,
  });

  final VideoLibrarySource source;
  final MediaLibraryAccessSettings settings;

  @override
  ConsumerState<_MediaLibraryAccessForm> createState() =>
      _MediaLibraryAccessFormState();
}

class _MediaLibraryAccessFormState
    extends ConsumerState<_MediaLibraryAccessForm> {
  late MediaLibraryVisibility _visibility;
  late Set<String> _selectedUserIds;
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  int _page = 0;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _visibility = widget.settings.visibility;
    _selectedUserIds = {...widget.settings.selectedUserIds};
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final users = ref.watch(
      mediaLibraryAccessUsersProvider((query: _query, page: _page)),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RadioGroup<MediaLibraryVisibility>(
                groupValue: _visibility,
                onChanged: (value) {
                  if (_saving || value == null) {
                    return;
                  }
                  setState(() => _visibility = value);
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children:
                      MediaLibraryVisibility.values
                          .map(
                            (
                              visibility,
                            ) => RadioListTile<MediaLibraryVisibility>(
                              contentPadding: EdgeInsets.zero,
                              value: visibility,
                              enabled: !_saving,
                              title: Text(_visibilityLabel(l10n, visibility)),
                              subtitle: Text(_visibilityHint(l10n, visibility)),
                            ),
                          )
                          .toList(),
                ),
              ),
              if (_visibility == MediaLibraryVisibility.selectedUsers) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _searchController,
                  enabled: !_saving,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    labelText: l10n.videoLibraryAccessSearch,
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: IconButton(
                      tooltip: l10n.videoLibraryAccessSearch,
                      onPressed:
                          _saving
                              ? null
                              : () => setState(() {
                                _query = _searchController.text.trim();
                                _page = 0;
                              }),
                      icon: const Icon(Icons.arrow_forward_rounded),
                    ),
                  ),
                  onSubmitted:
                      (value) => setState(() {
                        _query = value.trim();
                        _page = 0;
                      }),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.videoLibraryAccessSelectedCount(_selectedUserIds.length),
                  style: TextStyle(
                    color: context.videoColors.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
              ],
            ],
          ),
        ),
        if (_visibility == MediaLibraryVisibility.selectedUsers)
          ...users.when<List<Widget>>(
            loading: () => const [LinearProgressIndicator()],
            error:
                (error, _) => [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: MovieNoticePanel(
                      icon: Icons.error_outline_rounded,
                      title: l10n.videoLibraryAccessUsersFailed,
                      message: movieErrorMessage(
                        error,
                        AppLocalizations.of(context),
                      ),
                    ),
                  ),
                ],
            data: (page) => _userWidgets(page, l10n),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 4, 4),
          child: Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon:
                  _saving
                      ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                      : const Icon(Icons.save_outlined),
              label: Text(l10n.videoLibraryAccessSave),
            ),
          ),
        ),
      ],
    );
  }

  /// 用户候选列表交给外层 DesktopDrawerFrame / WorkstationDialogFrame 统一滚动。
  List<Widget> _userWidgets(
    MediaPage<MediaLibraryUserCandidate> page,
    AppLocalizations l10n,
  ) {
    if (page.items.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 20),
          child: Text(
            l10n.videoLibraryAccessNoUsers,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.videoColors.onSurfaceVariant),
          ),
        ),
      ];
    }
    final hasPages = page.totalPages > 1;
    return [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final user in page.items)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _selectedUserIds.contains(user.id),
                onChanged:
                    _saving
                        ? null
                        : (value) => setState(() {
                          final next = {..._selectedUserIds};
                          if (value == true) {
                            next.add(user.id);
                          } else {
                            next.remove(user.id);
                          }
                          _selectedUserIds = next;
                        }),
                title: Text(
                  user.displayName.isEmpty ? user.username : user.displayName,
                ),
                subtitle: Text('@${user.username}'),
              ),
            if (hasPages)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: l10n.corePrevious,
                    onPressed:
                        _saving || page.page <= 0
                            ? null
                            : () => setState(() => _page--),
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Text('${page.page + 1} / ${page.totalPages}'),
                  IconButton(
                    tooltip: l10n.coreNext,
                    onPressed:
                        _saving || page.page + 1 >= page.totalPages
                            ? null
                            : () => setState(() => _page++),
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
          ],
        ),
      ),
    ];
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(videoLibrarySourceActionsProvider)
          .updateAccess(
            sourceId: widget.source.id,
            visibility: _visibility,
            userIds:
                _visibility == MediaLibraryVisibility.selectedUsers
                    ? _selectedUserIds
                    : const <String>{},
            expectedVersion: widget.settings.version,
          );
      if (!mounted) {
        return;
      }
      showMovieFeedback(context, l10n.videoLibraryAccessSaved);
    } on Exception catch (error) {
      if (!mounted) {
        return;
      }
      showMovieFeedback(
        context,
        movieErrorMessage(error, AppLocalizations.of(context)),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }
}

String _visibilityLabel(
  AppLocalizations l10n,
  MediaLibraryVisibility visibility,
) {
  return switch (visibility) {
    MediaLibraryVisibility.private => l10n.videoLibraryVisibilityPrivate,
    MediaLibraryVisibility.selectedUsers => l10n.videoLibraryVisibilitySelected,
    MediaLibraryVisibility.allMembers => l10n.videoLibraryVisibilityMembers,
  };
}

String _visibilityHint(
  AppLocalizations l10n,
  MediaLibraryVisibility visibility,
) {
  return switch (visibility) {
    MediaLibraryVisibility.private => l10n.videoLibraryVisibilityPrivateHint,
    MediaLibraryVisibility.selectedUsers =>
      l10n.videoLibraryVisibilitySelectedHint,
    MediaLibraryVisibility.allMembers => l10n.videoLibraryVisibilityMembersHint,
  };
}
