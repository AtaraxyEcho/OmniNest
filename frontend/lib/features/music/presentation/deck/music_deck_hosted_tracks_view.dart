import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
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

/// 托管移动端曲库 → 歌曲视图（对齐原型 `Music.tsx:135-144, 165`）：
/// 顶部原位搜索输入 + 4 枚带计数来源/筛选芯片 + 结果数与排序菜单。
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
    this.onReachEnd,
    this.footer,
    super.key,
  });

  final Widget header;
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

    final chips = <(_TrackSourceFilter, String, int)>[
      (_TrackSourceFilter.all, l10n.desktopFilterAll, all.length),
      (_TrackSourceFilter.favorites, l10n.musicNavFavorites, favCount),
      (_TrackSourceFilter.local, isZh ? '本地' : 'Local', localCount),
      (_TrackSourceFilter.netease, isZh ? '网易云' : 'NetEase', onlineCount),
    ];

    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    final tb = isTablet ? TabletV2Tokens.of(context) : null;
    final noBlur =
        tb == null || tb.isSolid || LowPerfScope.disablesBlur(context);
    final searchDecoration =
        tb != null
            ? tb.panelDecoration(borderRadius: BorderRadius.circular(14))
            : BoxDecoration(
              color:
                  env.brightness == Brightness.light
                      ? env.sheetSolid
                      : env.surfaceTint,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: env.line10),
            );
    final searchField = Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: searchDecoration,
      child: Row(
        children: [
          OmniIcon(
            icon: OmniIcons.search,
            size: 17,
            color: tb?.panelMuted ?? env.inkMuted,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _queryController,
              onChanged: (v) => setState(() => _query = v),
              textAlignVertical: TextAlignVertical.center,
              style: TextStyle(
                color: tb?.panelInk ?? env.ink,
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
                hintText:
                    isZh ? '筛选歌曲、艺术家或专辑…' : 'Filter tracks, artists…',
                hintStyle: TextStyle(
                  color: tb?.panelMuted ?? env.inkMuted,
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
                  color: tb?.panelMuted ?? env.inkMuted,
                ),
              ),
            ),
        ],
      ),
    );

    // 使用 MusicDeckTrackList 原生 Sliver 虚拟化与分页回调，避免外层非虚拟化 ListView 破坏分页。
    return MusicDeckTrackList(
      items: visible,
      scrollable: true,
      currentPlayableKey: widget.center.currentItem?.playableKey,
      isPlaying: widget.center.isPlaying,
      onReachEnd: widget.onReachEnd,
      footer: widget.footer,
      headerSlivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              widget.header,
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: ConstrainedBox(
                  // 对齐原型 tablet.css:186：平板曲库搜索框限宽 560px，不横向拉满整行。
                  constraints: BoxConstraints(
                    maxWidth: isTablet ? 560 : double.infinity,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child:
                        noBlur
                            ? searchField
                            : MobileEnvBlur(
                              sigma: tb.blurSigma,
                              saturation: tb.blurSaturation,
                              child: searchField,
                            ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: isTablet ? 40 : 36),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (var index = 0; index < chips.length; index++) ...[
                        if (index > 0) const SizedBox(width: 8),
                        Builder(
                          builder: (context) {
                            final (filter, label, count) = chips[index];
                            final active = _filter == filter;
                            final Color chipFg;
                            final BoxDecoration chipDeco;
                            if (tb != null) {
                              if (active) {
                                chipFg = tb.tabActiveInk;
                                chipDeco = BoxDecoration(
                                  color: tb.tabActiveBg,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: tb.tabActiveBg),
                                );
                              } else {
                                chipFg = tb.panelInk;
                                chipDeco = tb.panelDecoration(
                                  borderRadius: BorderRadius.circular(999),
                                  showShadow: false,
                                );
                              }
                            } else {
                              chipFg = active ? env.onAccent : env.inkMuted;
                              chipDeco = BoxDecoration(
                                color: active ? env.accent : env.surfaceTint,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: active ? env.accent : env.line09,
                                ),
                              );
                            }
                            final pill = Container(
                              constraints: BoxConstraints(
                                minHeight: isTablet ? 40 : 36,
                              ),
                              padding: EdgeInsets.symmetric(
                                horizontal: isTablet ? 16 : 12,
                                vertical: 6,
                              ),
                              alignment: Alignment.center,
                              decoration: chipDeco,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    label,
                                    style: TextStyle(
                                      color: chipFg,
                                      fontSize:
                                          isTablet
                                              ? AppTypography.bodyMedium
                                              : AppTypography.labelSmall,
                                      fontWeight:
                                          active
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    '$count',
                                    style: TextStyle(
                                      color:
                                          tb != null && !active
                                              ? tb.panelMuted
                                              : chipFg.withValues(alpha: 0.72),
                                      fontSize: AppTypography.labelSmall,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                            return MobilePressable(
                              semanticLabel: '$label $count',
                              onTap: () => setState(() => _filter = filter),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child:
                                    noBlur || active
                                        ? pill
                                        : MobileEnvBlur(
                                          sigma: tb.blurSigma,
                                          saturation: tb.blurSaturation,
                                          child: pill,
                                        ),
                              ),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 6,
                      ),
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
          ),
        ),
      ],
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
        // 音乐模块页在主壳层之外（无底部迷你播放器），点歌后直接拉起全屏播放页（对齐 Music.tsx:161-162）。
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
}
