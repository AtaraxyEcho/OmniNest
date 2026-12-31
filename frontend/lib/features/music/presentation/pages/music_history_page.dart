import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/music_backdrop_theme.dart';
import 'package:omninest/app/theme/feature/music_chrome_colors.dart';
import 'package:omninest/app/theme/feature/music_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/errors/user_facing_error_l10n.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/env_empty_state.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/core/widgets/tablet_topbar.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/application/music_history_controller.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/features/music/domain/music_playable_item.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_hosted_track_sheet.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_primitives.dart';
import 'package:omninest/features/music/presentation/widgets/music_playing_bars.dart';

enum _HistorySourceFilter { all, local, online }

/// 音乐播放历史页面：按日期卡片分组展示封面、专辑、来源、红心收藏与播放时刻，支持来源筛选、检索与触底加载。
class MusicHistoryPage extends ConsumerStatefulWidget {
  const MusicHistoryPage({super.key});

  @override
  ConsumerState<MusicHistoryPage> createState() => _MusicHistoryPageState();
}

class _MusicHistoryPageState extends ConsumerState<MusicHistoryPage> {
  final TextEditingController _searchController = TextEditingController();
  _HistorySourceFilter _sourceFilter = _HistorySourceFilter.all;
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      unawaited(ref.read(musicHistoryControllerProvider.notifier).refresh());
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _confirmClearHistory(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final confirmed = await showMobileConfirmSheet(
      context,
      title: isZh ? '清空听歌历史' : 'Clear listening history',
      message:
          isZh
              ? '清空当前显示的播放记录？可随时撤销或重新刷新。'
              : 'Clear displayed listening history? You can undo right away.',
      confirmLabel: l10n.coreClear,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    final snapshot =
        ref
            .read(musicHistoryControllerProvider.notifier)
            .clearDisplayedHistory();
    if (!context.mounted) return;
    showOmniFeedback(
      context,
      isZh ? '已清空听歌历史' : 'Listening history cleared',
      actionLabel: snapshot == null ? null : l10n.desktopUndo,
      onAction:
          snapshot == null
              ? null
              : () => ref
                  .read(musicHistoryControllerProvider.notifier)
                  .restoreHistorySnapshot(snapshot),
    );
  }

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(musicHistoryControllerProvider);
    final l10n = AppLocalizations.of(context);
    if (MobileShellScope.isHosted(context)) {
      return _buildHostedPage(context, history: history, l10n: l10n);
    }
    return Theme(
      data: MusicBackdropTheme.withNeutralTextButtons(Theme.of(context)),
      child: Scaffold(
        backgroundColor: context.musicColors.surface,
        body: history.when(
          loading: () => const AppLoading(),
          error:
              (error, stackTrace) => _HistoryFailure(
                message: userFacingErrorText(error, l10n: l10n),
              ),
          data: (state) {
            if (state.errorMessage != null) {
              return _HistoryFailure(
                message: l10n.localizeStoredError(state.errorMessage!),
              );
            }
            return Column(
              children: [
                _HistoryHeader(
                  title: l10n.musicHistoryTitle,
                  onBack: () => Navigator.of(context).maybePop(),
                ),
                Expanded(
                  child:
                      state.groups.isEmpty
                          ? Center(
                            child: Text(
                              l10n.musicHistoryEmpty,
                              style: TextStyle(
                                color: context.musicColors.onSurfaceVariant,
                              ),
                            ),
                          )
                          : _DesktopHistoryList(state: state),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildHostedPage(
    BuildContext context, {
    required AsyncValue<MusicHistoryState> history,
    required AppLocalizations l10n,
  }) {
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    final dataState = history.asData?.value;
    final totalCount = dataState == null ? 0 : _historyEntryCount(dataState);
    final dayCount = dataState?.groups.length ?? 0;
    final subtitle =
        dataState == null
            ? null
            : totalCount == 0
            ? (isZh ? '暂无播放记录' : 'No playback history')
            : (isZh
                ? '共 $totalCount 条记录 · $dayCount 天'
                : '$totalCount plays · $dayCount ${dayCount == 1 ? 'day' : 'days'}');

    Widget actionButton({
      required String tooltip,
      required OmniIconsData icon,
      required VoidCallback onPressed,
    }) {
      if (isTablet) {
        return TabletTopbarActionButton(
          tooltip: tooltip,
          icon: icon,
          onTap: onPressed,
        );
      }
      return MobileGlassIconButton(
        tooltip: tooltip,
        vector: icon,
        onPressed: onPressed,
      );
    }

    final actions = <Widget>[
      actionButton(
        tooltip: isZh ? '刷新' : 'Refresh',
        icon: OmniIcons.refresh,
        onPressed: () {
          OmniHaptic.tap();
          unawaited(
            ref.read(musicHistoryControllerProvider.notifier).refresh(),
          );
        },
      ),
      if (dataState != null && dataState.groups.isNotEmpty)
        actionButton(
          tooltip: isZh ? '清空听歌历史' : 'Clear listening history',
          icon: OmniIcons.trash,
          onPressed: () => unawaited(_confirmClearHistory(context)),
        ),
    ];

    if (isTablet) {
      final gutter = TabletV2Tokens.gutterFor(MediaQuery.sizeOf(context).width);
      final topbarHeight = TabletTopbar.estimatedHeight(
        context,
        hasSubtitle: subtitle != null && subtitle.isNotEmpty,
      );
      return MobilePageSurface(
        exposeBackdrop: true,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: TabletFloatingTopbarViewport(
            horizontalPadding: gutter,
            hasSubtitle: subtitle != null && subtitle.isNotEmpty,
            topbar: TabletTopbar(
              title: l10n.musicHistoryTitle,
              subtitle: subtitle,
              onBack: () => Navigator.of(context).maybePop(),
              actions: actions,
            ),
            child: MobileConstrainedContent(
              maxWidth: 1120,
              child: history.when(
                loading: () => _buildLoadingSkeleton(topbarHeight, true),
                error:
                    (error, _) => _hostedHistoryFailure(
                      context,
                      userFacingErrorText(error, l10n: l10n),
                      l10n,
                      topInset: topbarHeight,
                    ),
                data: (state) {
                  if (state.errorMessage != null) {
                    return _hostedHistoryFailure(
                      context,
                      l10n.localizeStoredError(state.errorMessage!),
                      l10n,
                      topInset: topbarHeight,
                    );
                  }
                  if (state.groups.isEmpty) {
                    return ListView(
                      padding: EdgeInsets.fromLTRB(
                        gutter,
                        topbarHeight + 24,
                        gutter,
                        32,
                      ),
                      children: [
                        EnvEmptyState(
                          icon: OmniIcons.clock,
                          title: l10n.musicHistoryEmpty,
                        ),
                      ],
                    );
                  }
                  return _HostedHistoryBody(
                    state: state,
                    topPadding: topbarHeight,
                    isTablet: true,
                    sourceFilter: _sourceFilter,
                    query: _query,
                    searchController: _searchController,
                    onFilterChanged:
                        (next) => setState(() => _sourceFilter = next),
                    onQueryChanged: (next) => setState(() => _query = next),
                  );
                },
              ),
            ),
          ),
        ),
      );
    }

    final pageBody = MobileOverlayScaffold(
      title: l10n.musicHistoryTitle,
      subtitle: subtitle ?? '',
      onBack: () => Navigator.of(context).maybePop(),
      actions: actions,
      bodyBuilder: (context, topInset) {
        return MobileConstrainedContent(
          maxWidth: 1120,
          child: history.when(
            loading: () => _buildLoadingSkeleton(topInset, isTablet),
            error:
                (error, _) => _hostedHistoryFailure(
                  context,
                  userFacingErrorText(error, l10n: l10n),
                  l10n,
                  topInset: topInset,
                ),
            data: (state) {
              if (state.errorMessage != null) {
                return _hostedHistoryFailure(
                  context,
                  l10n.localizeStoredError(state.errorMessage!),
                  l10n,
                  topInset: topInset,
                );
              }
              if (state.groups.isEmpty) {
                return ListView(
                  padding: EdgeInsets.fromLTRB(
                    isTablet ? 28 : 16,
                    topInset + 24,
                    isTablet ? 28 : 16,
                    32,
                  ),
                  children: [
                    EnvEmptyState(
                      icon: OmniIcons.clock,
                      title: l10n.musicHistoryEmpty,
                    ),
                  ],
                );
              }
              return _HostedHistoryBody(
                state: state,
                topPadding: topInset,
                isTablet: isTablet,
                sourceFilter: _sourceFilter,
                query: _query,
                searchController: _searchController,
                onFilterChanged: (next) => setState(() => _sourceFilter = next),
                onQueryChanged: (next) => setState(() => _query = next),
              );
            },
          ),
        );
      },
    );

    return MobilePageSurface(
      backdropOpacity: 0.92,
      child: Material(type: MaterialType.transparency, child: pageBody),
    );
  }

  Widget _buildLoadingSkeleton(double topInset, bool isTablet) {
    final hPad = isTablet ? 28.0 : 16.0;
    return ListView(
      padding: EdgeInsets.fromLTRB(hPad, topInset + 10, hPad, 24),
      children: const [
        MobileSkeletonBlock(height: 44),
        SizedBox(height: 16),
        MobileSkeletonBlock(height: 180),
        SizedBox(height: 14),
        MobileSkeletonBlock(height: 180),
      ],
    );
  }

  int _historyEntryCount(MusicHistoryState state) {
    return state.groups.fold<int>(
      0,
      (total, group) => total + group.entries.length,
    );
  }

  Widget _hostedHistoryFailure(
    BuildContext context,
    String message,
    AppLocalizations l10n, {
    required double topInset,
  }) {
    return ListView(
      padding: EdgeInsets.only(top: topInset + 24),
      children: [
        EnvEmptyState(
          icon: OmniIcons.clock,
          title: l10n.musicHistoryTitle,
          message: message,
          actionLabel: l10n.coreRetry,
          onAction:
              () => unawaited(
                ref.read(musicHistoryControllerProvider.notifier).refresh(),
              ),
        ),
      ],
    );
  }
}

class _HostedHistoryBody extends ConsumerStatefulWidget {
  const _HostedHistoryBody({
    required this.state,
    required this.topPadding,
    required this.isTablet,
    required this.sourceFilter,
    required this.query,
    required this.searchController,
    required this.onFilterChanged,
    required this.onQueryChanged,
  });

  final MusicHistoryState state;
  final double topPadding;
  final bool isTablet;
  final _HistorySourceFilter sourceFilter;
  final String query;
  final TextEditingController searchController;
  final ValueChanged<_HistorySourceFilter> onFilterChanged;
  final ValueChanged<String> onQueryChanged;

  @override
  ConsumerState<_HostedHistoryBody> createState() => _HostedHistoryBodyState();
}

class _HostedHistoryBodyState extends ConsumerState<_HostedHistoryBody> {
  final ScrollController _scrollController = ScrollController();
  int? _lastFillLoadedCount;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    _scheduleMaybeFill();
  }

  @override
  void didUpdateWidget(covariant _HostedHistoryBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state.loadedCount != widget.state.loadedCount ||
        oldWidget.state.hasMore != widget.state.hasMore) {
      _scheduleMaybeFill();
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.maxScrollExtent - position.pixels <= 480) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(musicHistoryControllerProvider.notifier).loadMore();
      });
    }
  }

  void _scheduleMaybeFill() {
    final state = widget.state;
    if (!state.hasMore || state.loadingMore) return;
    if (_lastFillLoadedCount == state.loadedCount) return;
    _lastFillLoadedCount = state.loadedCount;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final position = _scrollController.position;
      if (position.maxScrollExtent < position.viewportDimension) {
        ref.read(musicHistoryControllerProvider.notifier).loadMore();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final l10n = AppLocalizations.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final tb = TabletV2Tokens.of(context);
    final env = context.env;
    final center = ref.watch(musicCenterControllerProvider).asData?.value;
    final favoriteTracks =
        ref.watch(musicFavoriteTracksProvider).asData?.value ??
        const <MusicTrack>[];

    final localTrackMap = <String, MusicTrack>{
      if (center != null)
        for (final t in center.tracks) t.id: t,
      for (final t in favoriteTracks) t.id: t,
    };
    final favoriteIds = <String>{
      for (final t in favoriteTracks)
        if (t.favorite) t.id,
      if (center != null)
        for (final t in center.tracks)
          if (t.favorite) t.id,
    };
    final currentPlayableKey = center?.currentItem?.playableKey;
    final isPlaying = center?.isPlaying ?? false;

    var allCount = 0;
    var localCount = 0;
    var onlineCount = 0;
    for (final group in state.groups) {
      for (final entry in group.entries) {
        allCount++;
        if (entry.playableKey.startsWith('local:')) {
          localCount++;
        } else {
          onlineCount++;
        }
      }
    }

    final q = widget.query.trim().toLowerCase();
    final filteredGroups = <MusicHistoryDayGroup>[];
    final flatFilteredEntries = <MusicPlayHistoryEntry>[];
    for (final group in state.groups) {
      final matched = group.entries
          .where((entry) {
            final isLocal = entry.playableKey.startsWith('local:');
            final sourceOk = switch (widget.sourceFilter) {
              _HistorySourceFilter.all => true,
              _HistorySourceFilter.local => isLocal,
              _HistorySourceFilter.online => !isLocal,
            };
            if (!sourceOk) return false;
            if (q.isEmpty) return true;
            return entry.title.toLowerCase().contains(q) ||
                entry.artistName.toLowerCase().contains(q) ||
                (entry.albumTitle?.toLowerCase().contains(q) ?? false);
          })
          .toList(growable: false);
      if (matched.isNotEmpty) {
        filteredGroups.add(
          MusicHistoryDayGroup(
            dayKey: group.dayKey,
            label: group.label,
            entries: matched,
          ),
        );
        flatFilteredEntries.addAll(matched);
      }
    }

    final hPad = widget.isTablet ? 28.0 : 16.0;
    final bottomPad = 36.0 + MediaQuery.paddingOf(context).bottom;

    return RefreshIndicator(
      onRefresh:
          () => ref.read(musicHistoryControllerProvider.notifier).refresh(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 720;
          final filterBar = _HistorySlidingFilterBar(
            selectedIndex: _HistorySourceFilter.values.indexOf(
              widget.sourceFilter,
            ),
            onSelected:
                (i) => widget.onFilterChanged(_HistorySourceFilter.values[i]),
            items: [
              (label: l10n.desktopFilterAll, count: allCount),
              (label: isZh ? '本地' : 'Local', count: localCount),
              (label: isZh ? '在线' : 'Online', count: onlineCount),
            ],
          );

          final searchBox = _HistorySearchField(
            controller: widget.searchController,
            hintText: isZh ? '搜索曲目、艺术家或专辑' : 'Search tracks, artists or albums',
            onChanged: widget.onQueryChanged,
          );

          final playAllBtn = MobilePressable(
            semanticLabel: l10n.musicPlay,
            onTap:
                flatFilteredEntries.isEmpty
                    ? null
                    : () {
                      OmniHaptic.tap();
                      unawaited(
                        _playEntries(
                          context,
                          flatFilteredEntries,
                          startIndex: 0,
                          localTrackMap: localTrackMap,
                        ),
                      );
                    },
            child: Opacity(
              opacity: flatFilteredEntries.isEmpty ? 0.45 : 1.0,
              alwaysIncludeSemantics: true,
              child: Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: widget.isTablet ? tb.btnAccent : env.accent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OmniIcon(
                      icon: OmniIcons.play,
                      size: 13,
                      filled: true,
                      color:
                          widget.isTablet ? tb.btnAccentInk : env.onAccentDeep,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isZh ? '播放全部' : 'Play all',
                      style: TextStyle(
                        color:
                            widget.isTablet
                                ? tb.btnAccentInk
                                : env.onAccentDeep,
                        fontSize: AppTypography.bodySmall,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );

          final toolbar =
              wide
                  ? Row(
                    children: [
                      filterBar,
                      const Spacer(),
                      SizedBox(width: 248, child: searchBox),
                      const SizedBox(width: 10),
                      playAllBtn,
                    ],
                  )
                  : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(child: filterBar),
                          const SizedBox(width: 10),
                          playAllBtn,
                        ],
                      ),
                      const SizedBox(height: 10),
                      searchBox,
                    ],
                  );

          final hasFooter = state.loadingMore || state.hasMore;

          return ListView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              hPad,
              widget.topPadding + 8,
              hPad,
              bottomPad,
            ),
            children: [
              toolbar,
              const SizedBox(height: 16),
              if (filteredGroups.isEmpty)
                _HistoryPanelCard(
                  isTablet: widget.isTablet,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 36,
                    ),
                    child: EnvEmptyState(
                      icon: OmniIcons.search,
                      title: isZh ? '未找到匹配的播放记录' : 'No matching history',
                    ),
                  ),
                )
              else
                for (var g = 0; g < filteredGroups.length; g++) ...[
                  if (g > 0) const SizedBox(height: 16),
                  _buildDayGroupCard(
                    context,
                    group: filteredGroups[g],
                    wide: wide,
                    isZh: isZh,
                    tb: tb,
                    env: env,
                    l10n: l10n,
                    localTrackMap: localTrackMap,
                    favoriteIds: favoriteIds,
                    currentPlayableKey: currentPlayableKey,
                    isPlaying: isPlaying,
                  ),
                ],
              if (hasFooter) ...[
                const SizedBox(height: 18),
                Center(
                  child:
                      state.loadingMore
                          ? const AppLoading()
                          : MobilePressable(
                            onTap:
                                () =>
                                    ref
                                        .read(
                                          musicHistoryControllerProvider
                                              .notifier,
                                        )
                                        .loadMore(),
                            child: Container(
                              height: 38,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    widget.isTablet
                                        ? tb.panelColor
                                        : env.surfaceTint,
                                gradient:
                                    widget.isTablet ? tb.panelGradient : null,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: widget.isTablet ? tb.line : env.line09,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                l10n.musicHistoryLoadMore,
                                style: TextStyle(
                                  color:
                                      widget.isTablet
                                          ? tb.panelInk2
                                          : env.inkMuted,
                                  fontSize: AppTypography.bodySmall,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildDayGroupCard(
    BuildContext context, {
    required MusicHistoryDayGroup group,
    required bool wide,
    required bool isZh,
    required TabletV2Tokens tb,
    required MobileEnvPalette env,
    required AppLocalizations l10n,
    required Map<String, MusicTrack> localTrackMap,
    required Set<String> favoriteIds,
    required String? currentPlayableKey,
    required bool isPlaying,
  }) {
    final dividerColor = widget.isTablet ? tb.line : env.line07;
    final dayTitle = _dayLabel(context, group, isZh: isZh);
    final countText =
        isZh
            ? '${group.entries.length} 首'
            : '${group.entries.length} ${group.entries.length == 1 ? 'track' : 'tracks'}';

    return _HistoryPanelCard(
      isTablet: widget.isTablet,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              widget.isTablet ? 20 : 14,
              widget.isTablet ? 15 : 13,
              widget.isTablet ? 16 : 12,
              widget.isTablet ? 13 : 11,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          dayTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: AppTypography.serifFamily,
                            fontFamilyFallback:
                                AppTypography.serifFamilyFallback,
                            color: widget.isTablet ? tb.panelInk : env.ink,
                            fontSize: AppTypography.titleLarge,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: widget.isTablet ? tb.selFill : env.surfaceTint,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          countText,
                          maxLines: 1,
                          style: TextStyle(
                            color:
                                widget.isTablet ? tb.panelMuted : env.inkMuted,
                            fontSize: AppTypography.labelNano,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                MobilePressable(
                  onTap: () {
                    OmniHaptic.tap();
                    unawaited(
                      _playEntries(
                        context,
                        group.entries,
                        startIndex: 0,
                        localTrackMap: localTrackMap,
                      ),
                    );
                  },
                  child: Container(
                    height: 30,
                    padding: const EdgeInsets.symmetric(horizontal: 11),
                    decoration: BoxDecoration(
                      color: widget.isTablet ? tb.selFill : env.surfaceTint,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: widget.isTablet ? tb.line : env.line09,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        OmniIcon(
                          icon: OmniIcons.play,
                          size: 11,
                          filled: true,
                          color: widget.isTablet ? tb.panelInk : env.ink,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          isZh ? '播放当日' : 'Play day',
                          style: TextStyle(
                            color: widget.isTablet ? tb.panelInk : env.ink,
                            fontSize: AppTypography.labelMicro,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: dividerColor),
          for (var i = 0; i < group.entries.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 1,
                indent: widget.isTablet ? 76 : 68,
                color: dividerColor,
              ),
            _buildHistoryEntryRow(
              context,
              entry: group.entries[i],
              groupEntries: group.entries,
              index: i,
              wide: wide,
              isZh: isZh,
              tb: tb,
              env: env,
              l10n: l10n,
              localTrackMap: localTrackMap,
              favoriteIds: favoriteIds,
              currentPlayableKey: currentPlayableKey,
              isPlaying: isPlaying,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHistoryEntryRow(
    BuildContext context, {
    required MusicPlayHistoryEntry entry,
    required List<MusicPlayHistoryEntry> groupEntries,
    required int index,
    required bool wide,
    required bool isZh,
    required TabletV2Tokens tb,
    required MobileEnvPalette env,
    required AppLocalizations l10n,
    required Map<String, MusicTrack> localTrackMap,
    required Set<String> favoriteIds,
    required String? currentPlayableKey,
    required bool isPlaying,
  }) {
    final isLocal = entry.playableKey.startsWith('local:');
    final localTrackId =
        isLocal ? entry.playableKey.substring('local:'.length) : null;
    final localTrack =
        localTrackId == null ? null : localTrackMap[localTrackId];
    final favorited =
        localTrackId != null && favoriteIds.contains(localTrackId);
    final selected = entry.playableKey == currentPlayableKey;
    final albumText = (entry.albumTitle ?? '').trim();
    final time = _historyEntryTime(entry);
    final coverUrl =
        entry.listCoverUrl ??
        localTrack?.listCoverUrl ??
        localTrack?.coverUrl ??
        entry.coverUrl;

    final titleColor =
        selected
            ? (widget.isTablet ? tb.accText : env.accentInk)
            : (widget.isTablet ? tb.panelInk : env.ink);
    final mutedColor = widget.isTablet ? tb.panelMuted : env.inkMuted;

    final sourceLabel =
        isLocal
            ? (isZh ? '本地' : 'Local')
            : (entry.platform == 'netease'
                ? (isZh ? '网易云' : 'NetEase')
                : (entry.platform?.toUpperCase() ?? (isZh ? '在线' : 'Online')));

    return Material(
      color:
          selected
              ? (widget.isTablet
                  ? tb.selFill
                  : env.accent.withValues(alpha: 0.12))
              : Colors.transparent,
      child: InkWell(
        hoverColor:
            widget.isTablet
                ? tb.selFill.withValues(alpha: 0.5)
                : env.surfaceTint,
        splashColor: widget.isTablet ? tb.selFill : env.surfaceTint,
        onTap:
            () => unawaited(
              _playEntries(
                context,
                groupEntries,
                startIndex: index,
                localTrackMap: localTrackMap,
              ),
            ),
        child: SizedBox(
          height: widget.isTablet ? 64 : 62,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: widget.isTablet ? 20 : 14,
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color:
                          selected
                              ? (widget.isTablet
                                  ? tb.progAccent.withValues(alpha: 0.55)
                                  : env.accent)
                              : (widget.isTablet ? tb.line : env.line09),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      MusicDeckArtwork(
                        title: entry.title,
                        imageUrl: coverUrl,
                        borderRadius: 10,
                      ),
                      if (selected)
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.48),
                          ),
                          child: Center(
                            child: MusicPlayingBars(
                              color:
                                  widget.isTablet ? tb.progAccent : env.accent,
                              size: 15,
                              active: isPlaying,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 12,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: titleColor,
                          fontSize: AppTypography.bodyMedium,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        !wide && albumText.isNotEmpty
                            ? '${entry.artistName} · $albumText'
                            : entry.artistName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: mutedColor,
                          fontSize: AppTypography.labelSmall,
                        ),
                      ),
                    ],
                  ),
                ),
                if (wide) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 7,
                    child: Text(
                      albumText.isEmpty ? '—' : albumText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: mutedColor,
                        fontSize: AppTypography.bodySmall,
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2.5,
                  ),
                  decoration: BoxDecoration(
                    color:
                        isLocal
                            ? (widget.isTablet ? tb.selFill : env.surfaceTint)
                            : env.statusDanger.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(6),
                    border:
                        isLocal
                            ? Border.all(
                              color: widget.isTablet ? tb.line : env.line09,
                            )
                            : null,
                  ),
                  child: Text(
                    sourceLabel,
                    style: TextStyle(
                      color: isLocal ? mutedColor : env.statusDanger,
                      fontSize: AppTypography.labelNano,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 44,
                  child: Text(
                    time,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: mutedColor,
                      fontSize: AppTypography.labelSmall,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                SizedBox.square(
                  dimension: 36,
                  child:
                      isLocal
                          ? IconButton(
                            tooltip:
                                favorited
                                    ? l10n.musicUnfavorite
                                    : l10n.musicFavorite,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(
                              width: 36,
                              height: 36,
                            ),
                            onPressed: () {
                              OmniHaptic.tap();
                              unawaited(
                                _toggleHistoryFavorite(
                                  context,
                                  localTrackId!,
                                  localTrack,
                                ),
                              );
                            },
                            icon: OmniIcon(
                              icon: OmniIcons.heart,
                              size: 16,
                              filled: favorited,
                              color:
                                  favorited
                                      ? MusicChromeColors.favoriteHeart
                                      : mutedColor,
                            ),
                          )
                          : const SizedBox.shrink(),
                ),
                SizedBox.square(
                  dimension: 34,
                  child: IconButton(
                    tooltip: l10n.coreMore,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 34,
                      height: 34,
                    ),
                    onPressed: () => unawaited(_openHostedEntryActions(entry)),
                    icon: OmniIcon(
                      icon: OmniIcons.more,
                      size: 16,
                      color: mutedColor,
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

  String _dayLabel(
    BuildContext context,
    MusicHistoryDayGroup group, {
    required bool isZh,
  }) {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(
      group.dayKey.year,
      group.dayKey.month,
      group.dayKey.day,
    );
    final diffDays = today.difference(day).inDays;
    if (diffDays == 0) return l10n.musicHistoryToday;
    if (diffDays == 1) return l10n.musicHistoryYesterday;
    if (isZh) {
      return '${group.dayKey.year}年${group.dayKey.month}月${group.dayKey.day}日';
    }
    return '${group.dayKey.year}-${group.dayKey.month.toString().padLeft(2, '0')}-${group.dayKey.day.toString().padLeft(2, '0')}';
  }

  Future<void> _toggleHistoryFavorite(
    BuildContext context,
    String trackId,
    MusicTrack? cachedTrack,
  ) async {
    final l10n = AppLocalizations.of(context);
    var track = cachedTrack;
    if (track == null) {
      try {
        track = await ref
            .read(musicHistoryControllerProvider.notifier)
            .trackDetail(trackId);
      } on Exception catch (error) {
        if (!context.mounted) return;
        showOmniFeedback(
          context,
          failureToast(l10n, l10n.musicFavorite, error),
          severity: OmniFeedbackSeverity.error,
        );
        return;
      }
    }
    if (!context.mounted || track == null) return;
    try {
      await ref
          .read(musicCenterControllerProvider.notifier)
          .toggleFavorite(track);
      if (!context.mounted) return;
      ref.invalidate(musicFavoriteTracksProvider);
    } on Exception catch (error) {
      if (!context.mounted) return;
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.musicFavorite, error),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  Future<void> _playEntries(
    BuildContext context,
    List<MusicPlayHistoryEntry> entries, {
    required int startIndex,
    required Map<String, MusicTrack> localTrackMap,
  }) async {
    if (entries.isEmpty) return;
    final target = entries[startIndex.clamp(0, entries.length - 1)];
    final playableItems = <MusicPlayableItem>[];
    var mappedStartIndex = -1;
    for (var i = 0; i < entries.length; i++) {
      final entry = entries[i];
      final key = entry.playableKey;
      MusicPlayableItem? item;
      if (key.startsWith('local:')) {
        final trackId = key.substring('local:'.length);
        final cached = localTrackMap[trackId];
        if (cached != null) {
          item = MusicPlayableItem.local(cached);
        }
      } else {
        final segments = key.split(':');
        if (segments.length == 3) {
          item = MusicPlayableItem.online(
            OnlineTrack(
              platform: segments[1],
              songId: segments[2],
              title: entry.title,
              artistName: entry.artistName,
              albumTitle: entry.albumTitle ?? '',
              coverUrl: entry.coverUrl ?? '',
            ),
          );
        }
      }
      if (item != null) {
        if (i == startIndex) {
          mappedStartIndex = playableItems.length;
        }
        playableItems.add(item);
      }
    }
    if (playableItems.isNotEmpty && mappedStartIndex >= 0) {
      unawaited(
        ref
            .read(musicCenterControllerProvider.notifier)
            .playItems(playableItems, startIndex: mappedStartIndex),
      );
      if (context.mounted && MobileShellScope.isHosted(context)) {
        unawaited(context.push('/music/now-playing'));
      }
      return;
    }
    await _playSingleEntry(context, target, localTrackMap);
  }

  Future<void> _playSingleEntry(
    BuildContext context,
    MusicPlayHistoryEntry entry,
    Map<String, MusicTrack> localTrackMap,
  ) async {
    final l10n = AppLocalizations.of(context);
    final key = entry.playableKey;
    if (key.startsWith('local:')) {
      final trackId = key.substring('local:'.length);
      var track = localTrackMap[trackId];
      track ??= await ref
          .read(musicHistoryControllerProvider.notifier)
          .trackDetail(trackId);
      if (!context.mounted) return;
      if (track == null) {
        showOmniFeedback(context, l10n.musicHistoryTrackUnavailable);
        return;
      }
      ref.read(musicCenterControllerProvider.notifier).playTrack(track);
      if (MobileShellScope.isHosted(context)) {
        unawaited(context.push('/music/now-playing'));
      }
      return;
    }
    final segments = key.split(':');
    if (segments.length == 3) {
      final online = OnlineTrack(
        platform: segments[1],
        songId: segments[2],
        title: entry.title,
        artistName: entry.artistName,
        albumTitle: entry.albumTitle ?? '',
        coverUrl: entry.coverUrl ?? '',
      );
      ref.read(musicCenterControllerProvider.notifier).playOnlineTrack(online);
      if (context.mounted && MobileShellScope.isHosted(context)) {
        unawaited(context.push('/music/now-playing'));
      }
    }
  }

  Future<void> _openHostedEntryActions(MusicPlayHistoryEntry entry) async {
    final l10n = AppLocalizations.of(context);
    final key = entry.playableKey;
    MusicPlayableItem? item;
    if (key.startsWith('local:')) {
      final trackId = key.substring('local:'.length);
      final center = ref.read(musicCenterControllerProvider).asData?.value;
      var track = center?.tracks.where((t) => t.id == trackId).firstOrNull;
      if (track == null) {
        try {
          track = await ref
              .read(musicHistoryControllerProvider.notifier)
              .trackDetail(trackId);
        } on Exception catch (error) {
          if (!mounted) return;
          showOmniFeedback(
            context,
            failureToast(l10n, l10n.musicHistoryTitle, error),
            severity: OmniFeedbackSeverity.error,
          );
          return;
        }
      }
      if (track != null) {
        item = MusicPlayableItem.local(track);
      }
    } else {
      final segments = key.split(':');
      if (segments.length == 3) {
        item = MusicPlayableItem.online(
          OnlineTrack(
            platform: segments[1],
            songId: segments[2],
            title: entry.title,
            artistName: entry.artistName,
            albumTitle: entry.albumTitle ?? '',
            coverUrl: entry.coverUrl ?? '',
          ),
        );
      }
    }
    if (!mounted) return;
    if (item == null) {
      showOmniFeedback(context, l10n.musicHistoryTrackUnavailable);
      return;
    }
    await showMusicHostedTrackActionsSheet(
      context,
      ref,
      item: item,
      center: ref.read(musicCenterControllerProvider).asData?.value,
    );
  }
}

/// 播放历史面板卡片（Tablet v2 20px 圆角卡片 / 手机 18px 玻璃卡片）。
class _HistoryPanelCard extends StatelessWidget {
  const _HistoryPanelCard({required this.isTablet, required this.child});

  final bool isTablet;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tb = TabletV2Tokens.of(context);
    final env = context.env;
    final radius = BorderRadius.circular(isTablet ? 20 : 18);
    final borderColor =
        isTablet
            ? (tb.isLight && !tb.isSolid ? tb.line : tb.panelBorder)
            : env.line09;
    final decoration =
        isTablet
            ? BoxDecoration(
              color: tb.panelColor,
              gradient: tb.panelGradient,
              borderRadius: radius,
              border: Border.all(color: borderColor),
              boxShadow: tb.panelShadows,
            )
            : BoxDecoration(
              color:
                  LowPerfScope.isSolidSurface(context) ||
                          env.brightness == Brightness.light
                      ? env.surfaceGlass
                      : env.surfaceTint,
              borderRadius: radius,
              border: Border.all(color: env.line09),
            );
    return DecoratedBox(
      decoration: decoration,
      child: ClipRRect(borderRadius: radius, child: child),
    );
  }
}

/// 播放历史统一轻筛选行（复用 [TabletFilterChipRow]）。
class _HistorySlidingFilterBar extends StatelessWidget {
  const _HistorySlidingFilterBar({
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<({String label, int count})> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return TabletFilterChipRow(
      selectedIndex: selectedIndex,
      onSelected: onSelected,
      items: [
        for (final item in items)
          TabletTabItem(label: item.label, count: item.count),
      ],
    );
  }
}

/// 播放历史紧凑搜索输入框。
class _HistorySearchField extends StatelessWidget {
  const _HistorySearchField({
    required this.controller,
    required this.hintText,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final tb = TabletV2Tokens.of(context);
    final env = context.env;
    final hasText = controller.text.isNotEmpty;
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: tb.panelColor,
        gradient: tb.panelGradient,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: tb.line),
      ),
      alignment: Alignment.center,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        textAlignVertical: TextAlignVertical.center,
        style: TextStyle(color: tb.panelInk, fontSize: AppTypography.bodySmall),
        decoration: InputDecoration(
          isDense: true,
          filled: false,
          fillColor: Colors.transparent,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
          hintText: hintText,
          hintStyle: TextStyle(
            color: tb.panelMuted,
            fontSize: AppTypography.labelSmall,
          ),
          prefixIcon: Padding(
            padding: const EdgeInsets.only(left: 12, right: 6),
            child: OmniIcon(
              icon: OmniIcons.search,
              size: 15,
              color: tb.panelMuted,
            ),
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 32,
            minHeight: 32,
          ),
          suffixIcon:
              hasText
                  ? MobilePressable(
                    onTap: () {
                      controller.clear();
                      onChanged('');
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: OmniIcon(
                        icon: OmniIcons.close,
                        size: 14,
                        color: env.inkMuted,
                      ),
                    ),
                  )
                  : null,
          suffixIconConstraints: const BoxConstraints(
            minWidth: 32,
            minHeight: 32,
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 9,
          ),
        ),
      ),
    );
  }
}

/// 桌面非托管态历史列表（保持既有桌面路由行为与分页）。
class _DesktopHistoryList extends ConsumerStatefulWidget {
  const _DesktopHistoryList({required this.state});

  final MusicHistoryState state;

  @override
  ConsumerState<_DesktopHistoryList> createState() =>
      _DesktopHistoryListState();
}

class _DesktopHistoryListState extends ConsumerState<_DesktopHistoryList> {
  final ScrollController _scrollController = ScrollController();
  int? _lastFillLoadedCount;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    _scheduleMaybeFill();
  }

  @override
  void didUpdateWidget(covariant _DesktopHistoryList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state.loadedCount != widget.state.loadedCount ||
        oldWidget.state.hasMore != widget.state.hasMore) {
      _scheduleMaybeFill();
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.maxScrollExtent - position.pixels <= 480) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(musicHistoryControllerProvider.notifier).loadMore();
      });
    }
  }

  void _scheduleMaybeFill() {
    final state = widget.state;
    if (!state.hasMore || state.loadingMore) return;
    if (_lastFillLoadedCount == state.loadedCount) return;
    _lastFillLoadedCount = state.loadedCount;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final position = _scrollController.position;
      if (position.maxScrollExtent < position.viewportDimension) {
        ref.read(musicHistoryControllerProvider.notifier).loadMore();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final l10n = AppLocalizations.of(context);
    final flatItems = <Object>[
      for (final group in state.groups) ...[group, ...group.entries],
    ];
    final hasFooter = state.loadingMore || state.hasMore;
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.only(bottom: 48),
      itemCount: flatItems.length + (hasFooter ? 1 : 0),
      itemBuilder: (context, index) {
        if (hasFooter && index == flatItems.length) {
          if (state.loadingMore) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: AppLoading(),
            );
          }
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Center(
              child: TextButton(
                onPressed:
                    () =>
                        ref
                            .read(musicHistoryControllerProvider.notifier)
                            .loadMore(),
                child: Text(l10n.musicHistoryLoadMore),
              ),
            ),
          );
        }
        final item = flatItems[index];
        if (item is MusicHistoryDayGroup) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 6),
            child: Text(
              _desktopDayLabel(context, item),
              style: TextStyle(
                color: context.musicColors.onSurface,
                fontSize: AppTypography.titleMedium,
                fontWeight: FontWeight.w700,
              ),
            ),
          );
        }
        final entry = item as MusicPlayHistoryEntry;
        return _HistoryRow(
          entry: entry,
          onPlay: () => _playDesktopEntry(context, entry),
        );
      },
    );
  }

  String _desktopDayLabel(BuildContext context, MusicHistoryDayGroup group) {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(
      group.dayKey.year,
      group.dayKey.month,
      group.dayKey.day,
    );
    final diffDays = today.difference(day).inDays;
    if (diffDays == 0) return l10n.musicHistoryToday;
    if (diffDays == 1) return l10n.musicHistoryYesterday;
    return '${group.dayKey.year}-${group.dayKey.month.toString().padLeft(2, '0')}-${group.dayKey.day.toString().padLeft(2, '0')}';
  }

  void _playDesktopEntry(BuildContext context, MusicPlayHistoryEntry entry) {
    final key = entry.playableKey;
    if (key.startsWith('local:')) {
      final trackId = key.substring('local:'.length);
      final center = ref.read(musicCenterControllerProvider).asData?.value;
      final track = center?.tracks.where((t) => t.id == trackId).firstOrNull;
      if (track != null) {
        ref.read(musicCenterControllerProvider.notifier).playTrack(track);
        return;
      }
      unawaited(() async {
        final l10n = AppLocalizations.of(context);
        final detail = await ref
            .read(musicHistoryControllerProvider.notifier)
            .trackDetail(trackId);
        if (!context.mounted) return;
        if (detail == null) {
          showOmniFeedback(context, l10n.musicHistoryTrackUnavailable);
          return;
        }
        ref.read(musicCenterControllerProvider.notifier).playTrack(detail);
      }());
      return;
    }
    final segments = key.split(':');
    if (segments.length == 3) {
      ref
          .read(musicCenterControllerProvider.notifier)
          .playOnlineTrack(
            OnlineTrack(
              platform: segments[1],
              songId: segments[2],
              title: entry.title,
              artistName: entry.artistName,
              albumTitle: entry.albumTitle ?? '',
              coverUrl: entry.coverUrl ?? '',
            ),
          );
    }
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.entry, required this.onPlay});

  final MusicPlayHistoryEntry entry;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final colors = context.musicColors;
    final time = _historyEntryTime(entry);
    final isLocal = entry.playableKey.startsWith('local:');
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
      leading: SizedBox.square(
        dimension: 44,
        child: MusicDeckArtwork(
          title: entry.title,
          imageUrl: entry.listCoverUrl,
        ),
      ),
      title: Text(
        entry.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: colors.onSurface),
      ),
      subtitle: Text(
        entry.artistName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: colors.onSurfaceVariant),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isLocal ||
              MusicPlatform.values.any(
                (platform) => platform.apiValue == entry.platform,
              ))
            MusicDeckSourceBadge(
              platform:
                  isLocal
                      ? MusicPlatform.local
                      : MusicPlatform.fromApiValue(entry.platform ?? ''),
            ),
          const SizedBox(width: 12),
          Text(
            time,
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: AppTypography.labelSmall,
            ),
          ),
        ],
      ),
      onTap: onPlay,
    );
  }
}

class _HistoryHeader extends StatelessWidget {
  const _HistoryHeader({required this.title, required this.onBack});

  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 24, 16, 8),
      child: Row(
        children: [
          IconButton(
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: onBack,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryFailure extends StatelessWidget {
  const _HistoryFailure({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.musicColors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// 播放时刻的 24 小时短标签（托管行与工位行同源）。
String _historyEntryTime(MusicPlayHistoryEntry entry) {
  final hour = entry.playedAt.hour.toString().padLeft(2, '0');
  final minute = entry.playedAt.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}
