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

/// 眉标（10px / 1.65 / 58% 墨色）。
class _Eyebrow extends StatelessWidget {
  const _Eyebrow(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: context.env.eyebrowInk,
        fontSize: AppTypography.labelFloor,
        letterSpacing: 1.65,
        height: 1.45,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

/// 结果页顶部常驻 Scope 横向胶囊筛选条。
class _ScopePillBar extends StatelessWidget {
  const _ScopePillBar({required this.selected, required this.onScopeSelected});

  final ScopedSearchId? selected;
  final ValueChanged<ScopedSearchId?> onScopeSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final scopes = <(ScopedSearchId?, String)>[
      (null, l10n.videoRedesignFilterAll),
      for (final entry in <(ScopedSearchId, String)>[
        (ScopedSearchId.video, l10n.portalDockMovies),
        (ScopedSearchId.photo, l10n.portalDockPhotos),
        (ScopedSearchId.music, l10n.mobileNavMusic),
        (ScopedSearchId.file, l10n.searchGroupFile),
        (ScopedSearchId.book, l10n.searchGroupBook),
      ])
        if (ScopedSearchRegistry.lookup(entry.$1) != null) entry,
    ];
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 2, 20, 8),
        itemCount: scopes.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final (scope, label) = scopes[index];
          final active = scope == selected;
          return Semantics(
            button: true,
            selected: active,
            label: label,
            child: InkWell(
              onTap: () => onScopeSelected(scope),
              borderRadius: BorderRadius.circular(999),
              child: AnimatedContainer(
                duration: MotionToken.reduced(context, MotionToken.fast),
                curve: MotionToken.curve,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color:
                      active
                          ? env.accentInk.withValues(alpha: 0.14)
                          : env.surfaceTint,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color:
                        active
                            ? env.accentInk.withValues(alpha: 0.42)
                            : env.line09,
                  ),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    color: active ? env.accentInk : env.inkMuted,
                    // ignore: font_size_whitelist
                    fontSize: 12,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 头部：返回钮 + 48 高 r16 输入胶囊。
class _SearchHeader extends StatelessWidget {
  const _SearchHeader({
    required this.controller,
    required this.focusNode,
    required this.onClose,
    required this.onChanged,
    required this.onSubmitted,
    required this.onCleared,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onClose;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onCleared;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final size = MediaQuery.sizeOf(context);
    final shortLandscape = size.height <= 480 && size.width > size.height;
    final isTablet = ResponsiveBreakpoints.isTabletViewport(size);
    final headerMaxWidth =
        isTablet
            ? 760.0
            : (size.width >= ResponsiveBreakpoints.tabletRailStart
                ? ResponsiveBreakpoints.moduleMainMaxWidth
                : double.infinity);
    final hPad = isTablet ? 20.0 : 14.0;
    return SizedBox(
      height: shortLandscape ? 60 : 90,
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: headerMaxWidth),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              hPad,
              shortLandscape ? 6 : 18,
              hPad,
              shortLandscape ? 6 : 7,
            ),
            child: Center(
              child: Row(
                children: [
                  MobileGlassIconButton(
                    tooltip:
                        MaterialLocalizations.of(context).backButtonTooltip,
                    vector: OmniIcons.arrow,
                    size: isTablet ? 40 : null,
                    iconSize: isTablet ? 19 : 21,
                    compact: shortLandscape,
                    onPressed: onClose,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AnimatedBuilder(
                      animation: Listenable.merge(<Listenable>[
                        focusNode,
                        controller,
                      ]),
                      builder: (context, child) {
                        final focused = focusNode.hasFocus;
                        final isLight =
                            context.env.brightness == Brightness.light;
                        final solidSurface = LowPerfScope.isSolidSurface(
                          context,
                        );
                        final viewport = MediaQuery.sizeOf(context);
                        final isTablet = ResponsiveBreakpoints.isTabletViewport(
                          viewport,
                        );
                        final hideShortcutHint =
                            viewport.width < 720 ||
                            (!isTablet &&
                                (defaultTargetPlatform ==
                                        TargetPlatform.android ||
                                    defaultTargetPlatform ==
                                        TargetPlatform.iOS));
                        final focusHaloColor =
                            isLight
                                ? context.env.accentInk
                                : context.env.accent;
                        final fieldFill =
                            solidSurface
                                ? context.env.surfaceGlass
                                : (isLight
                                    ? (focused
                                        ? TabletV2Tokens.photoWindowInk
                                        : TabletV2Tokens.photoWindowInk
                                            .withValues(alpha: 0.90))
                                    : context.env.line07);
                        // 用外层描边环模拟 CSS `box-shadow: 0 0 0 3px ...`，避免 Flutter
                        // `BoxShadow(spreadRadius: 3)` 穿透半透明内底造成整块灰绿实心发白。
                        return AnimatedContainer(
                          duration: MotionToken.reduced(
                            context,
                            MotionToken.fast,
                          ),
                          curve: MotionToken.curve,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18.5),
                            border: Border.all(
                              width: 2.5,
                              color:
                                  focused
                                      ? focusHaloColor.withValues(
                                        alpha: isLight ? 0.16 : 0.24,
                                      )
                                      : Colors.transparent,
                            ),
                          ),
                          child: AnimatedContainer(
                            duration: MotionToken.reduced(
                              context,
                              MotionToken.fast,
                            ),
                            curve: MotionToken.curve,
                            height: shortLandscape ? 42 : 48,
                            padding: const EdgeInsets.symmetric(horizontal: 13),
                            decoration: BoxDecoration(
                              color: fieldFill,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color:
                                    focused
                                        ? focusHaloColor.withValues(
                                          alpha: isLight ? 1.0 : 0.72,
                                        )
                                        : context.env.line10,
                              ),
                            ),
                            child: Row(
                              children: [
                                OmniIcon(
                                  icon: OmniIcons.search,
                                  size: 19,
                                  color:
                                      focused
                                          ? context.env.accentInk
                                          : context.env.inkMuted,
                                ),
                                const SizedBox(width: 10),
                                Expanded(child: child!),
                                if (controller.text.isEmpty &&
                                    !hideShortcutHint)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: context.env.surfaceTint,
                                      borderRadius: BorderRadius.circular(7),
                                      border: Border.all(
                                        color: context.env.line09,
                                      ),
                                    ),
                                    child: Text(
                                      '⌘K',
                                      style: TextStyle(
                                        color: context.env.inkMuted,
                                        fontSize: AppTypography.labelMicro,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  )
                                else if (controller.text.isNotEmpty)
                                  IconButton(
                                    tooltip: l10n.coreClear,
                                    onPressed: onCleared,
                                    icon: OmniIcon(
                                      icon: OmniIcons.close,
                                      size: 18,
                                      color: context.env.inkMuted,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                      child: TextField(
                        controller: controller,
                        focusNode: focusNode,
                        keyboardType: TextInputType.webSearch,
                        textInputAction: TextInputAction.search,
                        textAlignVertical: TextAlignVertical.center,
                        inputFormatters: <TextInputFormatter>[
                          LengthLimitingTextInputFormatter(
                            ScopedSearchLimits.maxQueryLength,
                          ),
                        ],
                        style: TextStyle(
                          color: context.env.ink,
                          // 移动端输入框保持 16px，避免 iOS 自动缩放且匹配原型聚焦交互。
                          fontSize: AppTypography.titleMedium,
                        ),
                        onChanged: onChanged,
                        onSubmitted: onSubmitted,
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
                          hintStyle: TextStyle(
                            color: context.env.ink40,
                            fontSize: AppTypography.titleMedium,
                          ),
                          hintText: l10n.searchMobilePlaceholder,
                        ),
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

/// 最近搜索行（51 高 / 发丝线 / 右上箭头）。
class _RecentRow extends StatelessWidget {
  const _RecentRow({required this.item, required this.onTap});

  final String item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 51),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: context.env.line07)),
        ),
        child: Row(
          children: [
            OmniIcon(
              icon: OmniIcons.search,
              size: 18,
              color: context.env.inkMuted,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                item,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.env.ink,
                  fontSize:
                      ResponsiveBreakpoints.isTabletViewport(
                            MediaQuery.sizeOf(context),
                          )
                          ? AppTypography.bodyLarge
                          : AppTypography.bodySmall,
                ),
              ),
            ),
            Transform.rotate(
              angle: math.pi / 4,
              child: OmniIcon(
                icon: OmniIcons.arrow,
                size: 17,
                color: context.env.inkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 命令行：36 r11 图标盒 + 标题 + chevron。
class _CommandRow extends StatelessWidget {
  const _CommandRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final OmniIconsData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 52,
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: context.env.accentInk.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Center(
                child: OmniIcon(
                  icon: icon,
                  size: 18,
                  color: context.env.accentInk,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.env.ink,
                  fontSize:
                      ResponsiveBreakpoints.isTabletViewport(
                            MediaQuery.sizeOf(context),
                          )
                          ? AppTypography.bodyLarge
                          : AppTypography.bodySmall,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            OmniIcon(
              icon: OmniIcons.chevron,
              size: 17,
              color: context.env.inkMuted,
            ),
          ],
        ),
      ),
    );
  }
}

/// 结果行（69 高 / 42 r13 图标盒 / 发丝线）。
class _SearchResultRow extends StatelessWidget {
  const _SearchResultRow({required this.result, required this.onTap});

  final ScopedSearchResult result;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final OmniIconsData icon = switch (result.scope) {
      ScopedSearchId.video => OmniIcons.film,
      ScopedSearchId.music => OmniIcons.music,
      ScopedSearchId.book => OmniIcons.book,
      ScopedSearchId.photo => OmniIcons.image,
      ScopedSearchId.file => OmniIcons.folder,
    };
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 69),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: context.env.line13)),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: context.env.accentInk.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Center(
                child: OmniIcon(
                  icon: icon,
                  size: 19,
                  color: context.env.accentInk,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    result.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.env.ink,
                      // 样例结果标题固定 15px 半粗（与 14px 正文区分层次）。
                      // ignore: font_size_whitelist
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (result.subtitle?.isNotEmpty ?? false)
                    Text(
                      result.subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.env.inkMuted,
                        fontSize: AppTypography.bodySmall,
                      ),
                    ),
                ],
              ),
            ),
            OmniIcon(
              icon: OmniIcons.chevron,
              size: 18,
              color: context.env.inkMuted,
            ),
          ],
        ),
      ),
    );
  }
}

/// 档位标签：与范围格共用同一批既有文案，不新增 ARB 键。
String _scopeLabelOf(AppLocalizations l10n, ScopedSearchId scope) {
  return switch (scope) {
    ScopedSearchId.video => l10n.portalDockMovies,
    ScopedSearchId.photo => l10n.portalDockPhotos,
    ScopedSearchId.music => l10n.mobileNavMusic,
    ScopedSearchId.book => l10n.searchGroupBook,
    ScopedSearchId.file => l10n.searchGroupFile,
  };
}

/// 单档未能返回的行内提示：只降级该档，其它档结果照常显示。
class _UnavailableScopeRow extends StatelessWidget {
  const _UnavailableScopeRow({required this.label, required this.message});

  final String label;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          OmniIcon(
            icon: OmniIcons.cloud,
            size: 16,
            color: context.env.inkMuted,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              '$label · $message',
              style: TextStyle(
                color: context.env.inkMuted,
                // ignore: font_size_whitelist
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 范围九宫格（3 列 / 84 高 / 17 圆角）；第 6 格为「命令」，带交错入场动画。
class _ScopeGrid extends StatefulWidget {
  const _ScopeGrid({
    required this.selected,
    required this.commandsSelected,
    required this.onScopeSelected,
    required this.onCommandsTap,
  });

  final ScopedSearchId? selected;
  final bool commandsSelected;
  final ValueChanged<ScopedSearchId?> onScopeSelected;
  final VoidCallback onCommandsTap;

  @override
  State<_ScopeGrid> createState() => _ScopeGridState();
}

class _ScopeGridState extends State<_ScopeGrid>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: MotionToken.pageSwitch,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MotionToken.prefersReduced(context)) {
      _entrance.value = 1;
    } else if (_entrance.status == AnimationStatus.dismissed) {
      _entrance.forward();
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cells = <(ScopedSearchId?, String, OmniIconsData, bool)>[
      for (final entry in <(ScopedSearchId, String, OmniIconsData)>[
        (ScopedSearchId.photo, l10n.portalDockPhotos, OmniIcons.image),
        (ScopedSearchId.video, l10n.portalDockMovies, OmniIcons.film),
        (ScopedSearchId.music, l10n.mobileNavMusic, OmniIcons.music),
        (ScopedSearchId.book, l10n.searchGroupBook, OmniIcons.book),
        (ScopedSearchId.file, l10n.searchGroupFile, OmniIcons.folder),
      ])
        if (ScopedSearchRegistry.lookup(entry.$1) != null)
          (entry.$1, entry.$2, entry.$3, false),
      (null, l10n.searchGroupCommand, OmniIcons.sparkle, true),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        // 原型 index.css:275：分类格恒定 3 列 × 2 行，不在宽屏压成扁平 6 列。
        const columns = 3;
        final viewportWidth = MediaQuery.sizeOf(context).width;
        final baseTileHeight =
            viewportWidth <= 360 ? 72.0 : (viewportWidth >= 720 ? 92.0 : 84.0);
        final tileHeight = MobileLayoutTokens.scaleHeight(
          context,
          baseTileHeight,
        );
        final rows = (cells.length / columns).ceil();
        final height = rows * tileHeight + (rows - 1) * 9.0;
        return SizedBox(
          height: height,
          child: GridView.builder(
            itemCount: cells.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: 9,
              crossAxisSpacing: 9,
              mainAxisExtent: tileHeight,
            ),
            physics: const NeverScrollableScrollPhysics(),
            itemBuilder:
                (context, i) => _buildTile(context, cells[i], i, cells.length),
          ),
        );
      },
    );
  }

  Widget _buildTile(
    BuildContext context,
    (ScopedSearchId?, String, OmniIconsData, bool) cell,
    int index,
    int total,
  ) {
    final (scope, label, icon, isCommand) = cell;
    final active =
        isCommand
            ? widget.commandsSelected
            : (!widget.commandsSelected && scope == widget.selected);
    final isLight = context.env.brightness == Brightness.light;
    final start = (index / math.max(1, total)) * 0.45;
    final interval = Interval(
      start,
      math.min(1.0, start + 0.55),
      curve: Curves.easeOut,
    );
    return AnimatedBuilder(
      animation: _entrance,
      builder: (context, child) {
        final t = interval.transform(_entrance.value);
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          alwaysIncludeSemantics: true,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 8),
            child: child,
          ),
        );
      },
      child: MobilePressable(
        semanticLabel: label,
        pressedScale: 0.96,
        onTap:
            isCommand
                ? widget.onCommandsTap
                : () => widget.onScopeSelected(scope),
        child: Builder(
          builder: (context) {
            final solidSurface = LowPerfScope.isSolidSurface(context);
            return Container(
              decoration: BoxDecoration(
                color:
                    active
                        ? context.env.accentInk.withValues(alpha: 0.12)
                        : (solidSurface || isLight
                            ? context.env.surfaceGlass
                            : context.env.surfaceTint),
                borderRadius: BorderRadius.circular(17),
                border: Border.all(
                  color:
                      active
                          ? context.env.accentInk.withValues(alpha: 0.45)
                          : (isLight ? context.env.line07 : context.env.line09),
                ),
                boxShadow:
                    !solidSurface && isLight && !active
                        ? [
                          BoxShadow(
                            color: context.env.cardGlow,
                            blurRadius: 20,
                            spreadRadius: -14,
                            offset: const Offset(0, 8),
                          ),
                          BoxShadow(
                            color: context.env.line07,
                            blurRadius: 2,
                            offset: const Offset(0, 1),
                          ),
                        ]
                        : null,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OmniIcon(icon: icon, size: 22, color: context.env.accentInk),
                  const SizedBox(height: 7),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: active ? context.env.ink : context.env.inkMuted,
                        fontSize: AppTypography.labelSmall,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      decoration: BoxDecoration(
        color: context.env.surfaceTint,
        borderRadius: BorderRadius.circular(14),
      ),
    );
  }
}
