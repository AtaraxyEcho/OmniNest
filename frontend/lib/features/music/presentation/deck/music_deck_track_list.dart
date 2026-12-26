import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/music_chrome_colors.dart';
import 'package:omninest/app/theme/feature/music_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/mobile_action_sheet.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_swipe_row.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/features/music/domain/music_playable_item.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_hosted_track_sheet.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_primitives.dart';
import 'package:omninest/features/music/presentation/widgets/music_playing_bars.dart';

/// 支持来源标识、键盘激活和局部悬停反馈的歌曲列表。
class MusicDeckTrackList extends StatefulWidget {
  const MusicDeckTrackList({
    required this.items,
    required this.onPlay,
    this.currentPlayableKey,
    this.onToggleFavorite,
    this.onDelete,
    this.onEnqueue,
    this.onAddToPlaylist,
    this.onMore,
    this.emptyTitle,
    this.emptyMessage,
    this.scrollable = true,
    this.onReachEnd,
    this.footer,
    this.onLongPress,
    this.selectedIds,
    this.isPlaying = true,
    this.allowMultiColumn = true,
    this.headerSlivers = const <Widget>[],
    this.footerSlivers = const <Widget>[],
    super.key,
  });

  final List<MusicPlayableItem> items;
  final String? currentPlayableKey;
  final ValueChanged<int> onPlay;
  final ValueChanged<MusicPlayableItem>? onToggleFavorite;
  final ValueChanged<MusicPlayableItem>? onDelete;
  final ValueChanged<MusicPlayableItem>? onEnqueue;
  final ValueChanged<MusicPlayableItem>? onAddToPlaylist;
  final ValueChanged<MusicPlayableItem>? onMore;
  final String? emptyTitle;
  final String? emptyMessage;
  final bool scrollable;
  final VoidCallback? onReachEnd;
  final Widget? footer;
  final ValueChanged<MusicPlayableItem>? onLongPress;
  final Set<String>? selectedIds;
  final bool isPlaying;
  final bool allowMultiColumn;

  /// 当外层包含页眉/筛选区/底部按钮时通过 Sliver 注入，避免套在非虚拟化 `ListView`
  /// 内导致 `scrollable: false` 退化为全量 `Column` 且吞掉 `onReachEnd` 分页。
  final List<Widget> headerSlivers;
  final List<Widget> footerSlivers;

  @override
  State<MusicDeckTrackList> createState() => _MusicDeckTrackListState();
}

class _MusicDeckTrackListState extends State<MusicDeckTrackList> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _handleScroll() {
    final onReachEnd = widget.onReachEnd;
    if (onReachEnd == null || !_scrollController.hasClients) {
      return;
    }
    final position = _scrollController.position;
    if (position.maxScrollExtent - position.pixels <= 480) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        onReachEnd();
      });
    }
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    final onReachEnd = widget.onReachEnd;
    if (onReachEnd == null ||
        notification.depth != 0 ||
        notification.metrics.axis != Axis.vertical ||
        notification.metrics.extentAfter > 480) {
      return false;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      onReachEnd();
    });
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final hasExtraSlivers =
        widget.headerSlivers.isNotEmpty || widget.footerSlivers.isNotEmpty;
    if (widget.items.isEmpty && !hasExtraSlivers) {
      final l10n = AppLocalizations.of(context);
      return _MusicDeckEmptyState(
        title: widget.emptyTitle ?? l10n.musicNoTracks,
        message: widget.emptyMessage ?? l10n.musicTracksHint,
      );
    }
    final size = MediaQuery.sizeOf(context);
    final hosted = MobileShellScope.isHosted(context);
    final isTablet = ResponsiveBreakpoints.isTabletViewport(size);
    // 平板托管态统一升级为原型 `.tb-tracks` 5 列表格（# | 标题 | 艺术家 | ♡ | 时长），
    // 不再沿用双列手机卡或 56px 封面行。
    final tabletTable = hosted && isTablet;
    final rowExtent = MobileLayoutTokens.scaleHeight(
      context,
      tabletTable ? 52.0 : 68.0,
    );
    if (!widget.scrollable) {
      if (tabletTable) {
        return _TabletTrackTableContainer(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _TabletTrackTableHeader(
                showMoreColumn:
                    widget.onMore != null ||
                    widget.onEnqueue != null ||
                    widget.onAddToPlaylist != null ||
                    widget.onDelete != null,
              ),
              for (var index = 0; index < widget.items.length; index++)
                _buildTabletTrackRow(index),
            ],
          ),
        );
      }
      return Column(
        children: [
          for (var index = 0; index < widget.items.length; index++)
            SizedBox(height: rowExtent, child: _buildTrackRow(index)),
        ],
      );
    }
    final footer = widget.footer;
    if (tabletTable || hasExtraSlivers) {
      final l10n = AppLocalizations.of(context);
      final bottomPad = hosted || size.width < 760 ? 108.0 : 24.0;
      final showMoreColumn =
          widget.onMore != null ||
          widget.onEnqueue != null ||
          widget.onAddToPlaylist != null ||
          widget.onDelete != null;
      // 托管于 MusicDeckShell 的 NestedScrollView 内时，不挂载独立 controller，
      // 交由 PrimaryScrollController 参与内外联动滚动，并用 NotificationListener 触发分页加载。
      final scroll = CustomScrollView(
        controller: hosted ? null : _scrollController,
        primary: hosted ? null : false,
        scrollCacheExtent: const ScrollCacheExtent.pixels(600),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          ...widget.headerSlivers,
          if (widget.items.isEmpty)
            SliverToBoxAdapter(
              child: _MusicDeckEmptyState(
                title: widget.emptyTitle ?? l10n.musicNoTracks,
                message: widget.emptyMessage ?? l10n.musicTracksHint,
              ),
            )
          else if (tabletTable)
            _TabletTrackTableSliverGroup(
              header: _TabletTrackTableHeader(showMoreColumn: showMoreColumn),
              itemExtent: rowExtent,
              itemCount: widget.items.length,
              itemBuilder: (context, index) => _buildTabletTrackRow(index),
            )
          else
            SliverFixedExtentList(
              itemExtent: rowExtent,
              delegate: SliverChildBuilderDelegate(
                (context, index) => _buildTrackRow(index),
                childCount: widget.items.length,
              ),
            ),
          if (footer != null)
            SliverToBoxAdapter(
              child: SizedBox(height: 66, child: Center(child: footer)),
            ),
          ...widget.footerSlivers,
          SliverToBoxAdapter(child: SizedBox(height: bottomPad)),
        ],
      );
      if (hosted) {
        return NotificationListener<ScrollNotification>(
          onNotification: _handleScrollNotification,
          child: scroll,
        );
      }
      return Scrollbar(
        controller: _scrollController,
        interactive: true,
        child: scroll,
      );
    }
    final list = ListView.builder(
      controller: hosted ? null : _scrollController,
      primary: hosted ? null : false,
      scrollCacheExtent: const ScrollCacheExtent.pixels(600),
      // 桌面态卡片已带 80px 播放条避让（_playerOverlayInset），
      // 这里仅保留小余量；紧凑态播放条在布局流内，保留完整避让。
      padding: EdgeInsets.only(bottom: hosted || size.width < 760 ? 108 : 24),
      itemCount: widget.items.length + (footer == null ? 0 : 1),
      itemExtent: 66,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemBuilder: (context, index) {
        if (footer != null && index == widget.items.length) {
          return SizedBox(height: 66, child: Center(child: footer));
        }
        return _buildTrackRow(index);
      },
    );
    if (hosted) {
      return NotificationListener<ScrollNotification>(
        onNotification: _handleScrollNotification,
        child: list,
      );
    }
    return Scrollbar(
      controller: _scrollController,
      interactive: true,
      child: list,
    );
  }

  Widget _buildTabletTrackRow(int index) {
    final item = widget.items[index];
    return _TabletTrackTableRow(
      item: item,
      index: index,
      selected: widget.currentPlayableKey == item.playableKey,
      isPlaying: widget.isPlaying,
      checked: widget.selectedIds?.contains(item.track.id),
      onTap: () => widget.onPlay(index),
      onLongPress:
          widget.onLongPress == null ? null : () => widget.onLongPress!(item),
      onToggleFavorite:
          widget.onToggleFavorite == null || item.ref is! LocalMusicRef
              ? null
              : () => widget.onToggleFavorite!(item),
      onEnqueue:
          widget.onEnqueue == null ? null : () => widget.onEnqueue!(item),
      onAddToPlaylist:
          widget.onAddToPlaylist == null || item.ref is! LocalMusicRef
              ? null
              : () => widget.onAddToPlaylist!(item),
      onDelete:
          widget.onDelete == null || item.ref is! LocalMusicRef
              ? null
              : () => widget.onDelete!(item),
      onMore: widget.onMore == null ? null : () => widget.onMore!(item),
    );
  }

  Widget _buildTrackRow(int index) {
    final item = widget.items[index];
    return _MusicDeckTrackRow(
      item: item,
      index: index,
      selected: widget.currentPlayableKey == item.playableKey,
      onTap: () => widget.onPlay(index),
      onToggleFavorite:
          widget.onToggleFavorite == null || item.ref is! LocalMusicRef
              ? null
              : () => widget.onToggleFavorite!(item),
      onDelete:
          widget.onDelete == null || item.ref is! LocalMusicRef
              ? null
              : () => widget.onDelete!(item),
      onEnqueue:
          widget.onEnqueue == null ? null : () => widget.onEnqueue!(item),
      onAddToPlaylist:
          widget.onAddToPlaylist == null || item.ref is! LocalMusicRef
              ? null
              : () => widget.onAddToPlaylist!(item),
      onMore: widget.onMore == null ? null : () => widget.onMore!(item),
      onLongPress:
          widget.onLongPress == null ? null : () => widget.onLongPress!(item),
      checked: widget.selectedIds?.contains(item.track.id),
      isPlaying: widget.isPlaying,
    );
  }
}

class _MusicDeckTrackRow extends StatefulWidget {
  const _MusicDeckTrackRow({
    required this.item,
    required this.index,
    required this.selected,
    required this.onTap,
    this.onToggleFavorite,
    this.onDelete,
    this.onEnqueue,
    this.onAddToPlaylist,
    this.onMore,
    this.onLongPress,
    this.checked,
    this.isPlaying = true,
  });

  final MusicPlayableItem item;
  final int index;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onToggleFavorite;
  final VoidCallback? onDelete;
  final VoidCallback? onEnqueue;
  final VoidCallback? onAddToPlaylist;
  final VoidCallback? onMore;
  final VoidCallback? onLongPress;
  final bool? checked;
  final bool isPlaying;

  @override
  State<_MusicDeckTrackRow> createState() => _MusicDeckTrackRowState();
}

class _MusicDeckTrackRowState extends State<_MusicDeckTrackRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.musicColors;
    final track = widget.item.track;
    final platform = switch (widget.item.ref) {
      LocalMusicRef() => MusicPlatform.local,
      OnlineMusicRef(:final platform) => platform,
    };
    final mobile = MediaQuery.sizeOf(context).width < 600;
    final hosted = MobileShellScope.isHosted(context);
    final foreground = widget.selected ? colors.primary : colors.onSurface;
    final Widget rowBody =
        hosted
            ? _buildHostedRow(context)
            : Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Semantics(
                button: true,
                selected: widget.selected,
                label: '${track.title}, ${track.artistName}',
                child: Material(
                  // 播放中不使用背景条：靠动态竖条 + 主色标题表达「正在播放」；
                  // 悬停仅保留瞬态弱 tint，权重低于播放指示。
                  color: _hovered ? colors.hoverBg : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onHover: (value) => setState(() => _hovered = value),
                    onTap: widget.onTap,
                    onLongPress: widget.onLongPress,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        children: [
                          if (widget.checked != null)
                            Checkbox(
                              value: widget.checked,
                              onChanged: (_) => widget.onTap(),
                            )
                          else
                            SizedBox.square(
                              dimension: 40,
                              child: MusicDeckArtwork(
                                title: track.title,
                                imageUrl: track.listCoverUrl,
                                borderRadius: 5,
                              ),
                            ),
                          const SizedBox(width: 10),
                          // 固定槽位避免播放指示出现时标题横移。
                          SizedBox(
                            width: 18,
                            child:
                                widget.selected
                                    ? MusicPlayingBars(
                                      color: colors.primary,
                                      size: 16,
                                      active: true,
                                    )
                                    : null,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            flex: 5,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  track.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: foreground,
                                    fontSize: AppTypography.bodyLarge,
                                    fontWeight:
                                        widget.selected
                                            ? FontWeight.w700
                                            : FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  track.artistName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: colors.onSurfaceVariant,
                                    fontSize: AppTypography.bodySmall,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (MediaQuery.sizeOf(context).width >= 900) ...[
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 3,
                              child: Text(
                                track.albumTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: colors.onSurfaceVariant,
                                  fontSize: AppTypography.bodySmall,
                                ),
                              ),
                            ),
                          ],
                          if (!mobile) ...[
                            const SizedBox(width: 12),
                            MusicDeckSourceBadge(platform: platform),
                            const SizedBox(width: 12),
                            SizedBox(
                              width: 42,
                              child: Text(
                                track.durationText,
                                textAlign: TextAlign.end,
                                style: TextStyle(
                                  color: colors.onSurfaceVariant,
                                  fontSize: AppTypography.labelSmall,
                                ),
                              ),
                            ),
                          ],
                          if (widget.onToggleFavorite != null) ...[
                            const SizedBox(width: 4),
                            IconButton(
                              tooltip:
                                  track.favorite
                                      ? AppLocalizations.of(
                                        context,
                                      ).musicUnfavorite
                                      : AppLocalizations.of(
                                        context,
                                      ).musicFavorite,
                              onPressed: widget.onToggleFavorite,
                              icon: Icon(
                                track.favorite
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_border_rounded,
                                size: 18,
                                color:
                                    track.favorite
                                        ? MusicChromeColors.redSoftAlt
                                        : colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                          if (widget.onEnqueue != null ||
                              widget.onAddToPlaylist != null ||
                              widget.onDelete != null)
                            PopupMenuButton<String>(
                              tooltip: AppLocalizations.of(context).coreMore,
                              icon: Icon(
                                Icons.more_vert_rounded,
                                size: 18,
                                color: colors.onSurfaceVariant,
                              ),
                              onSelected: (value) {
                                if (value == 'enqueue') {
                                  widget.onEnqueue?.call();
                                } else if (value == 'addToPlaylist') {
                                  widget.onAddToPlaylist?.call();
                                } else if (value == 'delete') {
                                  widget.onDelete?.call();
                                }
                              },
                              itemBuilder:
                                  (context) => [
                                    if (widget.onEnqueue != null)
                                      PopupMenuItem(
                                        value: 'enqueue',
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.queue_music_rounded,
                                              size: 20,
                                              color: colors.onSurfaceVariant,
                                            ),
                                            const SizedBox(width: 10),
                                            Text(
                                              AppLocalizations.of(
                                                context,
                                              ).musicPlayNext,
                                            ),
                                          ],
                                        ),
                                      ),
                                    if (widget.onAddToPlaylist != null)
                                      PopupMenuItem(
                                        value: 'addToPlaylist',
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.playlist_add_rounded,
                                              size: 20,
                                              color: colors.onSurfaceVariant,
                                            ),
                                            const SizedBox(width: 10),
                                            Text(
                                              AppLocalizations.of(
                                                context,
                                              ).musicAddToPlaylist,
                                            ),
                                          ],
                                        ),
                                      ),
                                    if (widget.onDelete != null)
                                      PopupMenuItem(
                                        value: 'delete',
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.delete_outline_rounded,
                                              color:
                                                  Theme.of(
                                                    context,
                                                  ).colorScheme.error,
                                            ),
                                            const SizedBox(width: 10),
                                            Text(
                                              AppLocalizations.of(
                                                context,
                                              ).musicDeleteLocalTrack,
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
    if (!hosted) {
      return rowBody;
    }
    final l10n = AppLocalizations.of(context);
    final swipeActions = <MobileSwipeAction>[
      if (widget.onToggleFavorite != null)
        MobileSwipeAction(
          label: track.favorite ? l10n.musicUnfavorite : l10n.musicFavorite,
          onPressed: () {
            OmniHaptic.tap();
            widget.onToggleFavorite?.call();
          },
        ),
      if (widget.onEnqueue != null)
        MobileSwipeAction(
          label: l10n.musicPlayNext,
          onPressed: () {
            OmniHaptic.tap();
            widget.onEnqueue?.call();
          },
        ),
    ];
    if (swipeActions.isEmpty) {
      return rowBody;
    }
    return MobileSwipeRow(actions: swipeActions, child: rowBody);
  }

  /// 托管曲目行（对齐原型 `.mu-row`）：50×50 r12 封面 + 播放中叠层均衡器 + 底部动作抽屉。
  Widget _buildHostedRow(BuildContext context) {
    final track = widget.item.track;
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final hasMenuActions =
        widget.onEnqueue != null ||
        widget.onAddToPlaylist != null ||
        widget.onDelete != null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Semantics(
        button: true,
        selected: widget.selected,
        label: '${track.title}, ${track.artistName}',
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient:
                widget.selected
                    ? LinearGradient(
                      colors: [
                        env.accent.withValues(alpha: 0.14),
                        env.surfaceTint,
                      ],
                    )
                    : null,
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: widget.onTap,
              onLongPress: widget.onLongPress,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                child: Row(
                  children: [
                    if (widget.checked != null)
                      Checkbox(
                        value: widget.checked,
                        onChanged: (_) => widget.onTap(),
                      )
                    else
                      Builder(
                        builder: (context) {
                          final artSize =
                              ResponsiveBreakpoints.isTabletViewport(
                                    MediaQuery.sizeOf(context),
                                  )
                                  ? 56.0
                                  : 50.0;
                          return Container(
                            width: artSize,
                            height: artSize,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(13),
                              border:
                                  widget.selected
                                      ? Border.all(
                                        color: env.accent,
                                        width: 1.5,
                                      )
                                      : null,
                            ),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                MusicDeckArtwork(
                                  title: track.title,
                                  imageUrl: track.listCoverUrl,
                                  borderRadius: 12,
                                ),
                                if (widget.selected)
                                  DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(
                                        alpha: 0.48,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Center(
                                      child: MusicPlayingBars(
                                        color: env.accent,
                                        size: 16,
                                        active: widget.isPlaying,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: widget.selected ? env.accentInk : env.ink,
                              fontSize: AppTypography.bodyMedium,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  track.albumTitle.trim().isEmpty
                                      ? track.artistName
                                      : '${track.artistName} · ${track.albumTitle}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: env.inkMuted,
                                    fontSize: AppTypography.labelSmall,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              MusicSourceTag(item: widget.item),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      track.durationText,
                      style: TextStyle(
                        color: env.inkMuted,
                        fontSize: AppTypography.labelSmall,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (hasMenuActions || widget.onMore != null)
                      IconButton(
                        tooltip: l10n.coreMore,
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          if (widget.onMore != null) {
                            widget.onMore!();
                            return;
                          }
                          showMobileActionSheet(
                            context,
                            title: track.title,
                            subtitle: track.artistName,
                            actions: [
                              if (widget.onEnqueue != null)
                                MobileActionItem(
                                  label: l10n.musicPlayNext,
                                  vector: OmniIcons.queue,
                                  onTap: () => widget.onEnqueue?.call(),
                                ),
                              if (widget.onAddToPlaylist != null)
                                MobileActionItem(
                                  label: l10n.musicAddToPlaylist,
                                  vector: OmniIcons.plus,
                                  onTap: () => widget.onAddToPlaylist?.call(),
                                ),
                              MobileActionItem(
                                label:
                                    Localizations.localeOf(
                                              context,
                                            ).languageCode ==
                                            'zh'
                                        ? '曲目详情'
                                        : 'Track info',
                                vector: OmniIcons.info,
                                onTap:
                                    () => showMusicTrackInfoSheet(
                                      context,
                                      item: widget.item,
                                    ),
                              ),
                              if (widget.onDelete != null)
                                MobileActionItem(
                                  label: l10n.musicDeleteLocalTrack,
                                  vector: OmniIcons.trash,
                                  destructive: true,
                                  onTap: () => widget.onDelete?.call(),
                                ),
                            ],
                          );
                        },
                        icon: OmniIcon(
                          icon: OmniIcons.more,
                          size: 18,
                          color: env.inkFaint,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 平板非滚动曲目表容器：Light Glass 下浮起为透亮日光晶体卡片（对齐 `.tb-tracks`）。
class _TabletTrackTableContainer extends ConsumerWidget {
  const _TabletTrackTableContainer({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = ref.watch(
      desktopAppearanceProvider.select((value) => value.accent),
    );
    final tb = TabletV2Tokens.of(context, accent: accent);
    final hasCustomBackdrop = BackdropVisualScope.of(context).isCustomBackdrop;
    final wrapCrystal = tb.isLight && (!tb.isSolid || hasCustomBackdrop);
    if (!wrapCrystal) {
      return child;
    }
    const radius = BorderRadius.all(Radius.circular(20));
    final card = Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: tb.panelDecoration(borderRadius: radius, dense: true),
      child: child,
    );
    if (LowPerfScope.disablesBlur(context)) {
      return ClipRRect(borderRadius: radius, child: card);
    }
    return ClipRRect(
      borderRadius: radius,
      child: MobileEnvBlur(
        sigma: tb.blurSigma,
        saturation: tb.blurSaturation,
        child: card,
      ),
    );
  }
}

/// 平板虚拟化曲目表 Sliver 组：在保持 `SliverFixedExtentList` 惰性构建的前提下，
/// 为 Light Glass 叠加原型 `.tb-tracks` 日光晶体卡片背景。
class _TabletTrackTableSliverGroup extends ConsumerWidget {
  const _TabletTrackTableSliverGroup({
    required this.header,
    required this.itemExtent,
    required this.itemCount,
    required this.itemBuilder,
  });

  final Widget header;
  final double itemExtent;
  final int itemCount;
  final NullableIndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = ref.watch(
      desktopAppearanceProvider.select((value) => value.accent),
    );
    final tb = TabletV2Tokens.of(context, accent: accent);
    final hasCustomBackdrop = BackdropVisualScope.of(context).isCustomBackdrop;
    final wrapCrystal = tb.isLight && (!tb.isSolid || hasCustomBackdrop);
    final group = SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(child: header),
        SliverFixedExtentList(
          itemExtent: itemExtent,
          delegate: SliverChildBuilderDelegate(
            itemBuilder,
            childCount: itemCount,
          ),
        ),
      ],
    );
    if (!wrapCrystal) {
      return group;
    }
    return DecoratedSliver(
      decoration: tb.panelDecoration(
        borderRadius: const BorderRadius.all(Radius.circular(20)),
        dense: true,
      ),
      sliver: SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        sliver: group,
      ),
    );
  }
}

/// 平板 5 列曲目表头（对齐原型 `.tb-tr.head`：`# | TITLE | ARTIST | ♡ | TIME`）。
class _TabletTrackTableHeader extends ConsumerWidget {
  const _TabletTrackTableHeader({required this.showMoreColumn});

  final bool showMoreColumn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = ref.watch(
      desktopAppearanceProvider.select((value) => value.accent),
    );
    final tb = TabletV2Tokens.of(context, accent: accent);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final style = TextStyle(
      color: tb.panelMuted,
      fontSize: AppTypography.labelMicro,
      letterSpacing: 1.2,
      fontWeight: FontWeight.w600,
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: tb.line)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Text('#', textAlign: TextAlign.center, style: style),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 12,
            child: Text((isZh ? '标题' : 'TITLE').toUpperCase(), style: style),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 10,
            child: Text((isZh ? '艺术家' : 'ARTIST').toUpperCase(), style: style),
          ),
          const SizedBox(width: 10),
          const SizedBox(width: 44),
          const SizedBox(width: 10),
          SizedBox(
            width: 54,
            child: Text(
              (isZh ? '时长' : 'TIME').toUpperCase(),
              textAlign: TextAlign.right,
              style: style,
            ),
          ),
          if (showMoreColumn) const SizedBox(width: 32),
        ],
      ),
    );
  }
}

/// 平板 5 列曲目行（对齐原型 `.tb-tr`）：
/// 播放中行带 `r=12` 选中底、左侧 3px 强调竖条与 `#` 列动态均衡器，未选中行保持 1px 细底线。
class _TabletTrackTableRow extends ConsumerWidget {
  const _TabletTrackTableRow({
    required this.item,
    required this.index,
    required this.selected,
    required this.isPlaying,
    required this.onTap,
    this.checked,
    this.onLongPress,
    this.onToggleFavorite,
    this.onEnqueue,
    this.onAddToPlaylist,
    this.onDelete,
    this.onMore,
  });

  final MusicPlayableItem item;
  final int index;
  final bool selected;
  final bool isPlaying;
  final bool? checked;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onToggleFavorite;
  final VoidCallback? onEnqueue;
  final VoidCallback? onAddToPlaylist;
  final VoidCallback? onDelete;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = ref.watch(
      desktopAppearanceProvider.select((value) => value.accent),
    );
    final tb = TabletV2Tokens.of(context, accent: accent);
    final track = item.track;
    final l10n = AppLocalizations.of(context);
    final hasMenuActions =
        onMore != null ||
        onEnqueue != null ||
        onAddToPlaylist != null ||
        onDelete != null;

    return Semantics(
      button: true,
      selected: selected,
      label: '${track.title}, ${track.artistName}',
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: selected ? tb.selFill : Colors.transparent,
              borderRadius: selected ? BorderRadius.circular(12) : null,
              border:
                  selected
                      ? Border.all(color: tb.progAccent.withValues(alpha: 0.28))
                      : Border(bottom: BorderSide(color: tb.line)),
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: selected ? BorderRadius.circular(12) : null,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                onLongPress: onLongPress,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 34,
                        child: Center(
                          child:
                              checked != null
                                  ? Checkbox(
                                    value: checked,
                                    onChanged: (_) => onTap(),
                                  )
                                  : selected
                                  ? MusicPlayingBars(
                                    color: tb.accText,
                                    size: 14,
                                    active: isPlaying,
                                  )
                                  : Text(
                                    '${index + 1}',
                                    style: TextStyle(
                                      color: tb.panelMuted,
                                      fontSize: AppTypography.bodySmall,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 12,
                        child: Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: selected ? tb.accText : tb.panelInk,
                            fontSize: AppTypography.bodyMedium,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 10,
                        child: Text(
                          track.artistName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: tb.panelMuted,
                            fontSize: AppTypography.bodyMedium,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 44,
                        child: Center(
                          child:
                              onToggleFavorite != null
                                  ? IconButton(
                                    tooltip:
                                        track.favorite
                                            ? l10n.musicUnfavorite
                                            : l10n.musicFavorite,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints.tightFor(
                                      width: 36,
                                      height: 36,
                                    ),
                                    onPressed: () {
                                      OmniHaptic.tap();
                                      onToggleFavorite!();
                                    },
                                    icon: OmniIcon(
                                      icon: OmniIcons.heart,
                                      size: 16,
                                      filled: track.favorite,
                                      color:
                                          track.favorite
                                              ? tb.panelInk
                                              : tb.panelMuted,
                                    ),
                                  )
                                  : const SizedBox.shrink(),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 54,
                        child: Text(
                          track.durationText,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            color: tb.panelMuted,
                            fontSize: AppTypography.bodySmall,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      if (hasMenuActions)
                        SizedBox(
                          width: 32,
                          child: IconButton(
                            tooltip: l10n.coreMore,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(
                              width: 32,
                              height: 32,
                            ),
                            onPressed: () {
                              if (onMore != null) {
                                onMore!();
                                return;
                              }
                              showMobileActionSheet(
                                context,
                                title: track.title,
                                subtitle: track.artistName,
                                actions: [
                                  if (onEnqueue != null)
                                    MobileActionItem(
                                      label: l10n.musicPlayNext,
                                      vector: OmniIcons.queue,
                                      onTap: () => onEnqueue?.call(),
                                    ),
                                  if (onAddToPlaylist != null)
                                    MobileActionItem(
                                      label: l10n.musicAddToPlaylist,
                                      vector: OmniIcons.plus,
                                      onTap: () => onAddToPlaylist?.call(),
                                    ),
                                  MobileActionItem(
                                    label:
                                        Localizations.localeOf(
                                                  context,
                                                ).languageCode ==
                                                'zh'
                                            ? '曲目详情'
                                            : 'Track info',
                                    vector: OmniIcons.info,
                                    onTap:
                                        () => showMusicTrackInfoSheet(
                                          context,
                                          item: item,
                                        ),
                                  ),
                                  if (onDelete != null)
                                    MobileActionItem(
                                      label: l10n.musicDeleteLocalTrack,
                                      vector: OmniIcons.trash,
                                      destructive: true,
                                      onTap: () => onDelete?.call(),
                                    ),
                                ],
                              );
                            },
                            icon: OmniIcon(
                              icon: OmniIcons.more,
                              size: 16,
                              color: tb.panelMuted,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (selected)
            Positioned(
              left: 3,
              top: 10,
              bottom: 10,
              width: 3,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: tb.progAccent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MusicDeckEmptyState extends StatelessWidget {
  const _MusicDeckEmptyState({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.musicColors;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.library_music_outlined,
              size: 42,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.onSurface,
                fontSize: AppTypography.titleLarge,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.onSurfaceVariant,
                fontSize: AppTypography.bodyMedium,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
