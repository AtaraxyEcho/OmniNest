import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/search/scoped_search_registry.dart';
import 'package:omninest/core/search/scoped_search_source.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/env_empty_state.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/core/widgets/infinite_scroll.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/core/widgets/top_bar_search_focus.dart';
import 'package:omninest/features/search/application/recent_search_queries_provider.dart';
import 'package:omninest/features/search/application/scoped_search_controller.dart';
import 'package:omninest/features/search/application/search_controller.dart';

part 'mobile_search_page_widgets.dart';

/// 全局搜索的移动端全屏覆盖层（样例 search-overlay 逐值复刻）。
///
/// 头部 48 高 r16 输入胶囊；空态 = SEARCH ACROSS OMNINEST 眉标 + 3 列
/// 范围格 + 最近搜索行；结果行 42 r13 强调色图标盒。
class MobileSearchPage extends ConsumerStatefulWidget {
  const MobileSearchPage({this.initialScope, this.initialQuery, super.key});

  /// 进入时预选的内容档；为空即「全部」。由路由的 `scope` 查询参数传入。
  final ScopedSearchId? initialScope;

  /// 进入时预填的搜索关键词；由路由 `q` 查询参数传入（如影视内联搜索回车跳转）。
  final String? initialQuery;

  @override
  ConsumerState<MobileSearchPage> createState() => _MobileSearchPageState();
}

class _MobileSearchPageState extends ConsumerState<MobileSearchPage>
    with RouteTopAware {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  TopBarSearchFocusHandle? _searchFocusHandle;
  bool _showCommands = false;

  @override
  void initState() {
    super.initState();
    final initialScope = widget.initialScope;
    final initialQuery = widget.initialQuery?.trim();
    if (initialQuery != null && initialQuery.isNotEmpty) {
      _controller.text = initialQuery;
    }
    if (initialScope != null ||
        (initialQuery != null && initialQuery.isNotEmpty)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (initialScope != null) {
          ref.read(scopedSearchSelectionProvider.notifier).select(initialScope);
        }
        if (initialQuery != null && initialQuery.isNotEmpty) {
          ref.read(searchQueryProvider.notifier).updateQuery(initialQuery);
        }
      });
    }
    _searchFocusHandle = TopBarSearchFocusRegistry.instance.register(
      TopBarSearchFocusEntry(
        focus: _focusNode.requestFocus,
        isActive: () => mounted && isRouteTop,
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _focusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _searchFocusHandle?.dispose();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _commitRecent(String query) {
    ref.read(recentSearchQueriesProvider.notifier).commit(query);
  }

  /// 壳层顶级分支：重复 push 会在 StatefulShellBranch 上叠出同名 page，
  /// 破坏底部导航的栈状态；分支内导航一律 go，详情子路由使用 pushReplacement 避免闪烁。
  static const Set<String> _shellBranchRoutes = {
    '/portal',
    '/library',
    '/reader',
    '/files',
    '/tablet/movies',
    '/tablet/music',
    '/tablet/photos',
  };

  void _openRoute(String route) {
    _commitRecent(_controller.text);
    if (!mounted) {
      return;
    }
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    final effectiveRoute =
        isTablet
            ? switch (route) {
              '/video' => '/tablet/movies',
              '/music' => '/tablet/music',
              '/photos' => '/tablet/photos',
              _ => route,
            }
            : route;
    if (_shellBranchRoutes.contains(effectiveRoute)) {
      context.go(effectiveRoute);
      return;
    }
    GoRouter.of(context).pushReplacement(effectiveRoute);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final query = ref.watch(searchQueryProvider);
    final results = ref.watch(scopedSearchProvider);
    final selectedScope = ref.watch(scopedSearchSelectionProvider)?.scope;
    final hasQuery = query.trim().isNotEmpty;
    final env = context.env;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final disableBlur = LowPerfScope.disablesBlur(context);
    final isLight = env.brightness == Brightness.light;
    final overlayColor =
        solidSurface
            ? env.stageSolid
            : (disableBlur
                ? env.stageSolid
                : (isLight
                    ? MobileSurfaceTokens.gOverlayLight
                    : MobileSurfaceTokens.gOverlayDark));
    return Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: true,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 将全屏 sigma=34 背景模糊独立置于底层 RepaintBoundary，避免输入框光标闪烁、
          // 键盘高度变化与结果列表滚动每帧触发全屏重糊（对齐 MobilePageSurface）。
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: MobileEnvBlur(
                  sigma: 34,
                  saturation: 1.65,
                  child: ColoredBox(color: overlayColor),
                ),
              ),
            ),
          ),
          BackdropVisualScope(
            data: BackdropVisualData.inactive,
            child: SafeArea(
              bottom: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SearchHeader(
                    controller: _controller,
                    focusNode: _focusNode,
                    onClose: () => context.pop(),
                    onChanged: (value) {
                      if (_showCommands && value.isNotEmpty) {
                        setState(() => _showCommands = false);
                      }
                      ref.read(searchQueryProvider.notifier).updateQuery(value);
                    },
                    onSubmitted: (_) => _commitRecent(_controller.text),
                    onCleared: () {
                      _controller.clear();
                      ref.read(searchQueryProvider.notifier).clear();
                    },
                  ),
                  Expanded(
                    child: MobileConstrainedContent(
                      maxWidth:
                          ResponsiveBreakpoints.isTabletViewport(
                                MediaQuery.sizeOf(context),
                              )
                              ? 760.0
                              : ResponsiveBreakpoints.moduleMainMaxWidth,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (hasQuery)
                            _ScopePillBar(
                              selected: selectedScope,
                              onScopeSelected: (scope) {
                                ref
                                    .read(
                                      scopedSearchSelectionProvider.notifier,
                                    )
                                    .select(scope);
                              },
                            ),
                          Expanded(
                            child:
                                hasQuery
                                    ? _buildResults(l10n, results)
                                    : _buildIdle(l10n),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIdle(AppLocalizations l10n) {
    final recent = ref.watch(recentSearchQueriesProvider);
    final commandRows =
        _showCommands ? _commandsSection(l10n, '') : const <Widget>[];
    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    return ListView(
      padding: EdgeInsets.fromLTRB(20, 24, 20, 24 + bottomSafe),
      children: [
        _Eyebrow(l10n.searchScopesTitle.toUpperCase()),
        const SizedBox(height: 13),
        _ScopeGrid(
          selected: ref.watch(scopedSearchSelectionProvider)?.scope,
          commandsSelected: _showCommands,
          onScopeSelected: (scope) {
            final current = ref.read(scopedSearchSelectionProvider)?.scope;
            setState(() => _showCommands = false);
            ref
                .read(scopedSearchSelectionProvider.notifier)
                .select(scope == current ? null : scope);
            _focusNode.requestFocus();
          },
          onCommandsTap: () {
            final next = !_showCommands;
            setState(() => _showCommands = next);
            if (next) {
              ref.read(scopedSearchSelectionProvider.notifier).select(null);
            }
            _focusNode.requestFocus();
          },
        ),
        if (_showCommands && commandRows.isNotEmpty) ...[
          const SizedBox(height: 24),
          _Eyebrow(l10n.searchGroupCommand.toUpperCase()),
          const SizedBox(height: 8),
          ...commandRows,
        ],
        const SizedBox(height: 28),
        Row(
          children: [
            Expanded(child: _Eyebrow(l10n.searchRecentQueries.toUpperCase())),
            if (recent.isNotEmpty)
              TextButton(
                onPressed:
                    () =>
                        ref.read(recentSearchQueriesProvider.notifier).clear(),
                style: TextButton.styleFrom(
                  foregroundColor: context.env.inkMuted,
                  minimumSize: const Size(44, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: Text(
                  l10n.coreClear,
                  style: TextStyle(
                    color: context.env.inkMuted,
                    // ignore: font_size_whitelist
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 5),
        if (recent.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              Localizations.localeOf(context).languageCode == 'zh'
                  ? '暂无最近搜索记录'
                  : 'No recent searches yet',
              style: TextStyle(
                color: context.env.inkMuted,
                fontSize: AppTypography.bodySmall,
              ),
            ),
          )
        else
          for (final item in recent)
            _RecentRow(
              item: item,
              onTap: () {
                _controller.text = item;
                ref.read(searchQueryProvider.notifier).updateQuery(item);
              },
            ),
      ],
    );
  }

  List<Widget> _commandsSection(AppLocalizations l10n, String query) {
    final commands = <(OmniIconsData, String, VoidCallback)>[
      (OmniIcons.home, l10n.searchCommandHome, () => _openRoute('/portal')),
      (
        OmniIcons.library,
        l10n.searchCommandLibrary,
        () => _openRoute('/library'),
      ),
      (OmniIcons.book, l10n.searchCommandReader, () => _openRoute('/reader')),
      (OmniIcons.folder, l10n.searchCommandFiles, () => _openRoute('/files')),
      (OmniIcons.image, l10n.searchCommandPhotos, () => _openRoute('/photos')),
      (OmniIcons.film, l10n.searchCommandMovies, () => _openRoute('/video')),
      (OmniIcons.music, l10n.searchCommandMusic, () => _openRoute('/music')),
      (OmniIcons.settings, l10n.profileTitle, () => _openRoute('/profile')),
      (
        OmniIcons.bell,
        l10n.notificationTitle,
        () => _openRoute('/notifications'),
      ),
      (
        OmniIcons.clock,
        l10n.desktopBackgroundTasks,
        () => _openRoute('/tasks'),
      ),
    ];
    final lower = query.toLowerCase();
    final filtered =
        commands
            .where((command) => command.$2.toLowerCase().contains(lower))
            .toList();
    return [
      for (final command in filtered)
        _CommandRow(icon: command.$1, label: command.$2, onTap: command.$3),
    ];
  }

  Widget _buildResults(
    AppLocalizations l10n,
    AsyncValue<ScopedSearchBatch> results,
  ) {
    final query = ref.watch(searchQueryProvider);
    final selectedScope = ref.watch(scopedSearchSelectionProvider)?.scope;
    final commandRows =
        selectedScope == null
            ? _commandsSection(l10n, query)
            : const <Widget>[];
    return results.when(
      loading:
          () => ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: const [
              _SkeletonRow(),
              SizedBox(height: 8),
              _SkeletonRow(),
              SizedBox(height: 8),
              _SkeletonRow(),
            ],
          ),
      error:
          (_, _) => Center(
            child: EnvEmptyState(
              icon: OmniIcons.search,
              title: l10n.searchLoadFailed,
              message: l10n.searchEmptyMessage,
              actionLabel: l10n.coreRetry,
              onAction: () => ref.invalidate(scopedSearchProvider),
            ),
          ),
      data: (batch) {
        final items = batch.results;
        final unavailable = batch.groups
            .where((group) => group.unavailable)
            .toList(growable: false);
        final isEmpty =
            items.isEmpty && commandRows.isEmpty && unavailable.isEmpty;
        final headerCount = 1 + commandRows.length + (isEmpty ? 1 : 0);
        final totalCount = headerCount + items.length + unavailable.length;
        return InfiniteScrollTrigger(
          enabled: batch.hasMore,
          onLoadMore: () => ref.read(scopedSearchProvider.notifier).loadMore(),
          // 改用 ListView.builder 虚拟化搜索结果，避免分页追加全量重建。
          child: ListView.builder(
            padding: EdgeInsets.fromLTRB(
              20,
              8,
              20,
              24 + MediaQuery.paddingOf(context).bottom,
            ),
            itemCount: totalCount,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: commandRows.isNotEmpty ? 8 : 13,
                  ),
                  child: _Eyebrow(
                    l10n.searchResultCount(items.length + commandRows.length),
                  ),
                );
              }
              var cursor = index - 1;
              if (cursor < commandRows.length) {
                final row = commandRows[cursor];
                if (cursor == commandRows.length - 1) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: row,
                  );
                }
                return row;
              }
              cursor -= commandRows.length;
              if (isEmpty && cursor == 0) {
                return Padding(
                  padding: const EdgeInsets.only(top: 48),
                  child: EnvEmptyState(
                    icon: OmniIcons.search,
                    title: l10n.searchEmptyTitle,
                    message: l10n.searchEmptyMessage,
                  ),
                );
              }
              if (isEmpty) {
                cursor -= 1;
              }
              if (cursor < items.length) {
                final item = items[cursor];
                return _SearchResultRow(
                  result: item,
                  onTap: () => _openRoute(item.detailRoute),
                );
              }
              final group = unavailable[cursor - items.length];
              return _UnavailableScopeRow(
                label: _scopeLabelOf(l10n, group.scope),
                message: l10n.searchLoadFailed,
              );
            },
          ),
        );
      },
    );
  }
}
