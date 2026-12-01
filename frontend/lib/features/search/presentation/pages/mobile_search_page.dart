import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/session/session_epoch.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/search/scoped_search_registry.dart';
import 'package:omninest/core/search/scoped_search_source.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/env_empty_state.dart';
import 'package:omninest/core/widgets/infinite_scroll.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/top_bar_search_focus.dart';
import 'package:omninest/features/search/application/scoped_search_controller.dart';
import 'package:omninest/features/search/application/search_controller.dart';

part 'mobile_search_page_widgets.dart';

/// 全局搜索的移动端全屏覆盖层（样例 search-overlay 逐值复刻）。
///
/// 头部 48 高 r16 输入胶囊；空态 = SEARCH ACROSS OMNINEST 眉标 + 3 列
/// 范围格 + 最近搜索行；结果行 42 r13 强调色图标盒。
class MobileSearchPage extends ConsumerStatefulWidget {
  const MobileSearchPage({this.initialScope, super.key});

  /// 进入时预选的内容档；为空即「全部」。由路由的 `scope` 查询参数传入。
  final ScopedSearchId? initialScope;

  @override
  ConsumerState<MobileSearchPage> createState() => _MobileSearchPageState();
}

/// 本次会话内的最近搜索（与桌面命令面板同策略，不做持久化）。
class _RecentSearchQueriesNotifier extends Notifier<List<String>> {
  @override
  List<String> build() {
    ref.watch(sessionEpochProvider);
    return [];
  }

  void commit(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return;
    }
    state =
        <String>[
          trimmed,
          ...state.where((item) => item != trimmed),
        ].take(8).toList();
  }

  void clear() {
    state = const [];
  }
}

final _recentSearchQueriesProvider =
    NotifierProvider<_RecentSearchQueriesNotifier, List<String>>(
      _RecentSearchQueriesNotifier.new,
    );

class _MobileSearchPageState extends ConsumerState<MobileSearchPage>
    with RouteTopAware {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  TopBarSearchFocusHandle? _searchFocusHandle;

  @override
  void initState() {
    super.initState();
    final initialScope = widget.initialScope;
    if (initialScope != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(scopedSearchSelectionProvider.notifier).select(initialScope);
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
    ref.read(_recentSearchQueriesProvider.notifier).commit(query);
  }

  /// 壳层顶级分支：重复 push 会在 StatefulShellBranch 上叠出同名 page，
  /// 破坏底部导航的栈状态；分支内导航一律 go，详情子路由使用 pushReplacement 避免闪烁。
  static const Set<String> _shellBranchRoutes = {
    '/portal',
    '/library',
    '/reader',
    '/files',
  };

  void _openRoute(String route) {
    _commitRecent(_controller.text);
    if (!mounted) {
      return;
    }
    if (_shellBranchRoutes.contains(route)) {
      context.go(route);
      return;
    }
    GoRouter.of(context).pushReplacement(route);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final query = ref.watch(searchQueryProvider);
    final results = ref.watch(scopedSearchProvider);
    final selectedScope = ref.watch(scopedSearchSelectionProvider)?.scope;
    final hasQuery = query.trim().isNotEmpty;
    return Scaffold(
      backgroundColor: context.env.searchOverlayBg,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        bottom: false,
        child: MobileConstrainedContent(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SearchHeader(
                controller: _controller,
                focusNode: _focusNode,
                onClose: () => context.pop(),
                onChanged:
                    (value) => ref
                        .read(searchQueryProvider.notifier)
                        .updateQuery(value),
                onSubmitted: (_) => _commitRecent(_controller.text),
                onCleared: () {
                  _controller.clear();
                  ref.read(searchQueryProvider.notifier).clear();
                },
              ),
              if (hasQuery)
                _ScopePillBar(
                  selected: selectedScope,
                  onScopeSelected: (scope) {
                    ref
                        .read(scopedSearchSelectionProvider.notifier)
                        .select(scope);
                  },
                ),
              Expanded(
                child:
                    hasQuery ? _buildResults(l10n, results) : _buildIdle(l10n),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildIdle(AppLocalizations l10n) {
    final recent = ref.watch(_recentSearchQueriesProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      children: [
        _Eyebrow(l10n.searchScopesTitle.toUpperCase()),
        const SizedBox(height: 13),
        _ScopeGrid(
          selected: ref.watch(scopedSearchSelectionProvider)?.scope,
          onScopeSelected: (scope) {
            ref.read(scopedSearchSelectionProvider.notifier).select(scope);
            _focusNode.requestFocus();
          },
        ),
        if (recent.isNotEmpty) ...[
          const SizedBox(height: 28),
          Row(
            children: [
              Expanded(child: _Eyebrow(l10n.searchRecentQueries.toUpperCase())),
              TextButton(
                onPressed:
                    () =>
                        ref.read(_recentSearchQueriesProvider.notifier).clear(),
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
          for (final item in recent)
            _RecentRow(
              item: item,
              onTap: () {
                _controller.text = item;
                ref.read(searchQueryProvider.notifier).updateQuery(item);
              },
            ),
        ],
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
    final commandRows = _commandsSection(l10n, query);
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
        final unavailable = batch.groups.where((group) => group.unavailable);
        return InfiniteScrollTrigger(
          enabled: batch.hasMore,
          onLoadMore: () => ref.read(scopedSearchProvider.notifier).loadMore(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              _Eyebrow(
                l10n.searchResultCount(items.length + commandRows.length),
              ),
              if (commandRows.isNotEmpty) ...[
                const SizedBox(height: 8),
                ...commandRows,
                const SizedBox(height: 8),
              ] else
                const SizedBox(height: 13),
              if (items.isEmpty && commandRows.isEmpty && unavailable.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 48),
                  child: EnvEmptyState(
                    icon: OmniIcons.search,
                    title: l10n.searchEmptyTitle,
                    message: l10n.searchEmptyMessage,
                  ),
                ),
              for (final item in items)
                _SearchResultRow(
                  result: item,
                  onTap: () => _openRoute(item.detailRoute),
                ),
              for (final group in unavailable)
                _UnavailableScopeRow(
                  label: _scopeLabelOf(l10n, group.scope),
                  message: l10n.searchLoadFailed,
                ),
            ],
          ),
        );
      },
    );
  }
}
