import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/mobile_action_sheet.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/application/music_selection_controller.dart';
import 'package:omninest/features/music/domain/music_playable_item.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_hosted_track_sheet.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_models.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_track_list.dart';

enum _TrackSourceFilter { all, favorites, local, netease }

enum _TrackSortOrder { defaultOrder, title, artist, album, duration }

/// 托管移动端/平板曲库 → 歌曲视图：
/// 平板端整合「歌曲/专辑滑动切换 + 来源滑动筛选 + 胶囊检索 + 排序 + 一键播放全部」于同一玻璃工具条，
/// 彻底消除多层零散控件堆叠；手机端保持紧凑两行排布。
class MusicHostedLibraryTracksView extends ConsumerStatefulWidget {
  const MusicHostedLibraryTracksView({
    required this.header,
    required this.allItems,
    required this.favoriteItems,
    required this.center,
    required this.selection,
    required this.sources,
    required this.onOpenCollection,
    required this.onToggleFavorite,
    required this.onDelete,
    required this.onEnqueue,
    required this.onAddToPlaylist,
    this.view = MusicDeckLibraryView.tracks,
    this.onViewChanged,
    this.onReachEnd,
    this.footer,
    super.key,
  });

  final Widget header;
  final MusicDeckLibraryView view;
  final ValueChanged<MusicDeckLibraryView>? onViewChanged;
  final List<MusicPlayableItem> allItems;
  final List<MusicPlayableItem> favoriteItems;
  final MusicCenterState center;
  final MusicSelectionState selection;
  final Set<MusicPlatform> sources;
  final ValueChanged<MusicDeckCollectionSelection> onOpenCollection;
  final ValueChanged<MusicPlayableItem>? onToggleFavorite;
  final ValueChanged<MusicPlayableItem>? onDelete;
  final ValueChanged<MusicPlayableItem>? onEnqueue;
  final ValueChanged<MusicPlayableItem>? onAddToPlaylist;
  final VoidCallback? onReachEnd;
  final Widget? footer;

  @override
  ConsumerState<MusicHostedLibraryTracksView> createState() =>
      _MusicHostedLibraryTracksViewState();
}

class _MusicHostedLibraryTracksViewState
    extends ConsumerState<MusicHostedLibraryTracksView> {
  final TextEditingController _queryController = TextEditingController();
  String _query = '';
  _TrackSourceFilter _filter = _TrackSourceFilter.all;
  _TrackSortOrder _sort = _TrackSortOrder.defaultOrder;

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  List<MusicPlayableItem> _filteredAndSorted() {
    final q = _query.trim().toLowerCase();
    final sourceItems =
        _filter == _TrackSourceFilter.favorites
            ? widget.favoriteItems
            : widget.allItems;
    final filtered =
        sourceItems.where((item) {
          final matchesFilter = switch (_filter) {
            _TrackSourceFilter.all => true,
            _TrackSourceFilter.favorites => true,
            _TrackSourceFilter.local => item.ref is LocalMusicRef,
            _TrackSourceFilter.netease => item.ref is! LocalMusicRef,
          };
          if (!matchesFilter) return false;
          if (q.isEmpty) return true;
          return item.track.title.toLowerCase().contains(q) ||
              item.track.artistName.toLowerCase().contains(q) ||
              item.track.albumTitle.toLowerCase().contains(q);
        }).toList();
    switch (_sort) {
      case _TrackSortOrder.defaultOrder:
        break;
      case _TrackSortOrder.title:
        filtered.sort(
          (a, b) => a.track.title.toLowerCase().compareTo(
            b.track.title.toLowerCase(),
          ),
        );
      case _TrackSortOrder.artist:
        filtered.sort(
          (a, b) => a.track.artistName.toLowerCase().compareTo(
            b.track.artistName.toLowerCase(),
          ),
        );
      case _TrackSortOrder.album:
        filtered.sort(
          (a, b) => a.track.albumTitle.toLowerCase().compareTo(
            b.track.albumTitle.toLowerCase(),
          ),
        );
      case _TrackSortOrder.duration:
        filtered.sort(
          (a, b) => (a.track.durationSeconds ?? 0).compareTo(
            b.track.durationSeconds ?? 0,
          ),
        );
    }
    return filtered;
  }

  String _sortLabel(bool isZh) => switch (_sort) {
    _TrackSortOrder.defaultOrder => isZh ? '默认排序' : 'Default',
    _TrackSortOrder.title => isZh ? '按标题' : 'Title',
    _TrackSortOrder.artist => isZh ? '按艺术家' : 'Artist',
    _TrackSortOrder.album => isZh ? '按专辑' : 'Album',
    _TrackSortOrder.duration => isZh ? '按时长' : 'Duration',
  };

  Future<void> _openSortSheet(BuildContext context, bool isZh) async {
    await showMobileActionSheet(
      context,
      eyebrow: isZh ? '排序方式' : 'SORT',
      title: isZh ? '曲目排序' : 'Sort tracks',
      actions: [
        for (final order in _TrackSortOrder.values)
          MobileActionItem(
            label: switch (order) {
              _TrackSortOrder.defaultOrder => isZh ? '默认排序' : 'Default',
              _TrackSortOrder.title => isZh ? '标题 A–Z' : 'Title A–Z',
              _TrackSortOrder.artist => isZh ? '艺术家' : 'Artist',
              _TrackSortOrder.album => isZh ? '专辑' : 'Album',
              _TrackSortOrder.duration => isZh ? '时长最短' : 'Duration',
            },
            active: _sort == order,
            onTap: () => setState(() => _sort = order),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final all = widget.allItems;
    final favCount = widget.favoriteItems.length;
    final localCount = all.where((e) => e.ref is LocalMusicRef).length;
    final onlineCount = all.length - localCount;
    final visible = _filteredAndSorted();

    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    final tb = isTablet ? TabletV2Tokens.of(context) : null;
    final noBlur =
        tb == null || tb.isSolid || LowPerfScope.disablesBlur(context);

    final Widget headerContent;
    if (isTablet && !widget.selection.selectionMode && tb != null) {
      headerContent = _buildTabletCommandHeader(
        context,
        tb: tb,
        l10n: l10n,
        isZh: isZh,
        noBlur: noBlur,
        allCount: all.length,
        favCount: favCount,
        localCount: localCount,
        onlineCount: onlineCount,
        visible: visible,
      );
    } else {
      headerContent = _buildCompactHeader(
        context,
        env: env,
        tb: tb,
        l10n: l10n,
        isZh: isZh,
        noBlur: noBlur,
        allCount: all.length,
        favCount: favCount,
        localCount: localCount,
        onlineCount: onlineCount,
        visible: visible,
      );
    }

    return MusicDeckTrackList(
      items: visible,
      scrollable: true,
      currentPlayableKey: widget.center.currentItem?.playableKey,
      isPlaying: widget.center.isPlaying,
      onReachEnd: widget.onReachEnd,
      footer: widget.footer,
      headerSlivers: [SliverToBoxAdapter(child: headerContent)],
      selectedIds:
          widget.selection.selectionMode ? widget.selection.selectedIds : null,
      onLongPress:
          widget.selection.selectionMode
              ? null
              : (item) => ref
                  .read(musicSelectionControllerProvider.notifier)
                  .enterSelectionMode(item.track.id),
      onPlay: (index) {
        if (widget.selection.selectionMode) {
          ref
              .read(musicSelectionControllerProvider.notifier)
              .toggle(visible[index].track.id);
          return;
        }
        ref
            .read(musicCenterControllerProvider.notifier)
            .playItems(
              visible,
              startIndex: index,
              source: MusicQueueSource(
                kind: MusicQueueSourceKind.library,
                platforms: widget.sources.map((item) => item.apiValue).toList(),
              ),
            );
        context.push('/music/now-playing');
      },
      onToggleFavorite: widget.onToggleFavorite,
      onDelete: widget.onDelete,
      onEnqueue: widget.onEnqueue,
      onAddToPlaylist: widget.onAddToPlaylist,
      onMore:
          (item) => unawaited(
            showMusicHostedTrackActionsSheet(
              context,
              ref,
              item: item,
              center: widget.center,
              onOpenCollection: widget.onOpenCollection,
              onDelete:
                  item.ref is LocalMusicRef && widget.onDelete != null
                      ? () => widget.onDelete!(item)
                      : null,
            ),
          ),
    );
  }

  /// 平板端轻量化画布工具行（对标桌面端，彻底取消“r=20 玻璃大卡内套两排圆角滑块槽”的套娃）：
  /// 左侧紧凑分段（歌曲/专辑/艺人）+ 柔和强调色轻筛选 Chips，右侧紧凑过滤输入框 + 排序 Chip + 播放全部。
  Widget _buildTabletCommandHeader(
    BuildContext context, {
    required TabletV2Tokens tb,
    required AppLocalizations l10n,
    required bool isZh,
    required bool noBlur,
    required int allCount,
    required int favCount,
    required int localCount,
    required int onlineCount,
    required List<MusicPlayableItem> visible,
  }) {
    final surface = tb.controlSurface(context);
    const tabletViews = <MusicDeckLibraryView>[
      MusicDeckLibraryView.tracks,
      MusicDeckLibraryView.albums,
      MusicDeckLibraryView.artists,
    ];
    final activeViewIdx = tabletViews.indexOf(widget.view);
    final viewSwitcher =
        widget.onViewChanged == null
            ? null
            : TabletSegmentedTabs(
              compact: true,
              selectedIndex: activeViewIdx < 0 ? 0 : activeViewIdx,
              onSelected: (i) => widget.onViewChanged!(tabletViews[i]),
              items: [
                TabletTabItem(label: l10n.musicNavSongs),
                TabletTabItem(label: l10n.musicNavAlbums),
                TabletTabItem(label: l10n.musicNavArtists),
              ],
            );

    final filterBar = TabletFilterChipRow(
      selectedIndex: _TrackSourceFilter.values.indexOf(_filter),
      onSelected: (i) => setState(() => _filter = _TrackSourceFilter.values[i]),
      items: [
        TabletTabItem(label: l10n.desktopFilterAll, count: allCount),
        TabletTabItem(label: l10n.musicNavFavorites, count: favCount),
        TabletTabItem(label: isZh ? '本地' : 'Local', count: localCount),
        TabletTabItem(label: isZh ? '网易云' : 'NetEase', count: onlineCount),
      ],
    );

    const fieldRadius = BorderRadius.all(Radius.circular(11));
    final searchFieldInner = Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(
        color: surface.trackFill,
        borderRadius: fieldRadius,
        border: Border.all(color: surface.trackBorder),
      ),
      child: Row(
        children: [
          OmniIcon(icon: OmniIcons.search, size: 14, color: surface.idleInk),
          const SizedBox(width: 7),
          Expanded(
            child: TextField(
              controller: _queryController,
              onChanged: (v) => setState(() => _query = v),
              textAlignVertical: TextAlignVertical.center,
              style: TextStyle(
                color: surface.activeInk,
                fontSize: AppTypography.bodySmall,
              ),
              decoration: InputDecoration(
                isCollapsed: true,
                isDense: true,
                constraints: const BoxConstraints(),
                filled: false,
                fillColor: Colors.transparent,
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                hintText: isZh ? '筛选曲目或艺人' : 'Filter tracks…',
                hintStyle: TextStyle(
                  color: surface.idleInk,
                  fontSize: AppTypography.labelSmall,
                ),
              ),
            ),
          ),
          if (_query.isNotEmpty)
            GestureDetector(
              onTap: () {
                _queryController.clear();
                setState(() => _query = '');
              },
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: OmniIcon(
                  icon: OmniIcons.close,
                  size: 12,
                  color: surface.idleInk,
                ),
              ),
            ),
        ],
      ),
    );
    final searchPill = ClipRRect(
      borderRadius: fieldRadius,
      child:
          surface.useBlur
              ? MobileEnvBlur(
                sigma: tb.blurSigma,
                saturation: tb.blurSaturation,
                child: searchFieldInner,
              )
              : searchFieldInner,
    );

    final sortPill = TabletFilterChip(
      label: _sortLabel(isZh),
      selected: _sort != _TrackSortOrder.defaultOrder,
      icon: const OmniIcon(icon: OmniIcons.list, size: 13),
      onTap: () {
        OmniHaptic.tap();
        unawaited(_openSortSheet(context, isZh));
      },
    );

    final playAllPill = MobilePressable(
      semanticLabel: l10n.musicPlay,
      onTap:
          visible.isEmpty
              ? null
              : () {
                OmniHaptic.tap();
                ref
                    .read(musicCenterControllerProvider.notifier)
                    .playItems(
                      visible,
                      startIndex: 0,
                      source: MusicQueueSource(
                        kind: MusicQueueSourceKind.library,
                        platforms:
                            widget.sources
                                .map((item) => item.apiValue)
                                .toList(),
                      ),
                    );
                context.push('/music/now-playing');
              },
      child: Opacity(
        opacity: visible.isEmpty ? 0.45 : 1.0,
        alwaysIncludeSemantics: true,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 15),
          decoration: BoxDecoration(
            color: tb.btnAccent,
            borderRadius: fieldRadius,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              OmniIcon(
                icon: OmniIcons.play,
                size: 12,
                filled: true,
                color: tb.btnAccentInk,
              ),
              const SizedBox(width: 6),
              Text(
                isZh ? '播放全部' : 'Play all',
                style: TextStyle(
                  color: tb.btnAccentInk,
                  fontSize: AppTypography.labelSmall,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final singleLine = constraints.maxWidth >= 1060;
          if (singleLine) {
            return Row(
              children: [
                if (viewSwitcher != null) ...[
                  viewSwitcher,
                  Container(
                    width: 1,
                    height: 20,
                    margin: const EdgeInsets.symmetric(horizontal: 12),
                    color: tb.canvasLine,
                  ),
                ],
                Expanded(child: filterBar),
                const SizedBox(width: 12),
                SizedBox(width: 200, child: searchPill),
                const SizedBox(width: 8),
                sortPill,
                const SizedBox(width: 8),
                playAllPill,
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (viewSwitcher != null) ...[
                    viewSwitcher,
                    const SizedBox(width: 12),
                  ],
                  Expanded(child: filterBar),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: searchPill),
                  const SizedBox(width: 8),
                  sortPill,
                  const SizedBox(width: 8),
                  playAllPill,
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  /// 手机端或批量选择态沿用紧凑纵向排布。
  Widget _buildCompactHeader(
    BuildContext context, {
    required MobileEnvPalette env,
    required TabletV2Tokens? tb,
    required AppLocalizations l10n,
    required bool isZh,
    required bool noBlur,
    required int allCount,
    required int favCount,
    required int localCount,
    required int onlineCount,
    required List<MusicPlayableItem> visible,
  }) {
    final searchField = Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color:
            env.brightness == Brightness.light
                ? env.sheetSolid
                : env.surfaceTint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: env.line10),
      ),
      child: Row(
        children: [
          OmniIcon(icon: OmniIcons.search, size: 16, color: env.inkMuted),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _queryController,
              onChanged: (v) => setState(() => _query = v),
              textAlignVertical: TextAlignVertical.center,
              style: TextStyle(
                color: env.ink,
                fontSize: AppTypography.bodyMedium,
              ),
              decoration: InputDecoration(
                isCollapsed: true,
                isDense: true,
                constraints: const BoxConstraints(),
                filled: false,
                fillColor: Colors.transparent,
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                hintText: isZh ? '筛选歌曲、艺术家或专辑…' : 'Filter tracks, artists…',
                hintStyle: TextStyle(
                  color: env.inkMuted,
                  fontSize: AppTypography.bodySmall,
                ),
              ),
            ),
          ),
          if (_query.isNotEmpty)
            GestureDetector(
              onTap: () {
                _queryController.clear();
                setState(() => _query = '');
              },
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: OmniIcon(
                  icon: OmniIcons.close,
                  size: 14,
                  color: env.inkMuted,
                ),
              ),
            ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        widget.header,
        const SizedBox(height: 10),
        searchField,
        const SizedBox(height: 10),
        MusicSlidingPillTrack(
          selectedIndex: _TrackSourceFilter.values.indexOf(_filter),
          onSelected:
              (i) => setState(() => _filter = _TrackSourceFilter.values[i]),
          items: [
            (label: l10n.desktopFilterAll, count: allCount),
            (label: l10n.musicNavFavorites, count: favCount),
            (label: isZh ? '本地' : 'Local', count: localCount),
            (label: isZh ? '网易云' : 'NetEase', count: onlineCount),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Text(
              l10n.musicDeckTrackCount(visible.length),
              style: TextStyle(
                color: tb?.canvasMuted ?? env.inkMuted,
                fontSize: AppTypography.labelSmall,
                fontWeight: FontWeight.w600,
                shadows: tb?.canvasShadows,
              ),
            ),
            const Spacer(),
            MobilePressable(
              semanticLabel: _sortLabel(isZh),
              onTap: () => unawaited(_openSortSheet(context, isZh)),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OmniIcon(
                      icon: OmniIcons.list,
                      size: 14,
                      color: tb?.canvasInk ?? env.ink,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      _sortLabel(isZh),
                      style: TextStyle(
                        color: tb?.canvasInk ?? env.ink,
                        fontSize: AppTypography.labelSmall,
                        fontWeight: FontWeight.w600,
                        shadows: tb?.canvasShadows,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// 音乐曲库/收藏复用轻筛选行（统一委托 [TabletFilterChipRow]，支持五态材质与强调色体系）。
class MusicSlidingPillTrack extends StatelessWidget {
  const MusicSlidingPillTrack({
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    super.key,
  });

  final List<({String label, int? count})> items;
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
