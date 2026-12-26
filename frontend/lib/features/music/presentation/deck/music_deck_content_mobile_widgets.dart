part of 'music_deck_content.dart';

/// 原型 `.mx-sect-head`：10px 眉标 + 24px 衬线标题 + 右端弱动作。
class _MusicSectionHeader extends StatelessWidget {
  const _MusicSectionHeader({
    required this.eyebrow,
    required this.title,
    this.action,
  });

  final String eyebrow;
  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    final tb = isTablet ? TabletV2Tokens.of(context) : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 对齐原型 tablet-v2.css:1544：平板 v2 隐藏区段眉标并放大主标题至 26px。
        if (!isTablet) ...[
          Text(
            eyebrow.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: context.env.groupLabelInk,
              fontSize: AppTypography.labelMicro,
              height: 1.45,
              letterSpacing: 1.4,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
        ],
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: AppTypography.serifFamily,
                  fontFamilyFallback: AppTypography.serifFamilyFallback,
                  color: tb?.canvasInk ?? context.env.ink,
                  // ignore: font_size_whitelist
                  fontSize: isTablet ? 26 : AppTypography.headlineSmall,
                  height: 1.1,
                  shadows: tb?.canvasShadows,
                ),
              ),
            ),
            if (action != null) ...[const SizedBox(width: 8), action!],
          ],
        ),
      ],
    );
  }
}

class _MusicSectionAction extends StatelessWidget {
  const _MusicSectionAction({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    if (isTablet) {
      // 对齐原型 tablet-v2.css:1544-1560：平板区段右端「查看全部」采用无背景裸文本按钮。
      final tb = TabletV2Tokens.of(context);
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: tb.canvasInk2,
                  fontSize: AppTypography.bodySmall,
                  fontWeight: FontWeight.w500,
                  shadows: tb.canvasShadows,
                ),
              ),
              const SizedBox(width: 2),
              OmniIcon(icon: OmniIcons.chevron, size: 14, color: tb.canvasInk2),
            ],
          ),
        ),
      );
    }
    return Material(
      color: env.line07,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: env.ink,
                  fontSize: AppTypography.labelSmall,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 2),
              OmniIcon(icon: OmniIcons.chevron, size: 14, color: env.ink),
            ],
          ),
        ),
      ),
    );
  }
}

/// 原型 `.mu-album.mu-new`：虚线框 + 加号 + New playlist / 说明。
class _MusicNewPlaylistCard extends StatelessWidget {
  const _MusicNewPlaylistCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    final tb = isTablet ? TabletV2Tokens.of(context) : null;
    final noBlur =
        tb == null || tb.isSolid || LowPerfScope.disablesBlur(context);
    final dim = isTablet ? 164.0 : 132.0;
    final radius = isTablet ? 14.0 : 16.0;
    final tileBody = CustomPaint(
      painter: _MusicDashedRRectPainter(
        color: tb?.line2 ?? env.line25,
        radius: radius,
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          color: tb != null ? tb.panelColor : env.surfaceTint,
          gradient: tb?.panelGradient,
        ),
        alignment: Alignment.center,
        child: OmniIcon(
          icon: OmniIcons.plus,
          size: 26,
          color: tb?.panelInk2 ?? env.inkMuted,
        ),
      ),
    );
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: dim,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox.square(
              dimension: dim,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(radius),
                child:
                    noBlur
                        ? tileBody
                        : MobileEnvBlur(
                          sigma: tb.blurSigma,
                          saturation: tb.blurSaturation,
                          child: tileBody,
                        ),
              ),
            ),
            const SizedBox(height: 9),
            Builder(
              builder: (context) {
                final isTablet = ResponsiveBreakpoints.isTabletViewport(
                  MediaQuery.sizeOf(context),
                );
                final tb = isTablet ? TabletV2Tokens.of(context) : null;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.musicCreatePlaylist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: tb?.canvasInk ?? env.ink,
                        fontSize: AppTypography.bodySmall,
                        fontWeight: FontWeight.w600,
                        shadows: tb?.canvasShadows,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.musicNewPlaylistHint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: tb?.canvasMuted ?? env.inkMuted,
                        fontSize: AppTypography.labelFloor,
                        shadows: tb?.canvasShadows,
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// 原型 `.mu-album`：140×140 r16 方封面 + 12px 标题 / 10px 副题。
class _MusicAlbumRailCard extends StatelessWidget {
  const _MusicAlbumRailCard({
    super.key,
    required this.imageUrl,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final String? imageUrl;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    final dim = isTablet ? 164.0 : 132.0;
    final radius = isTablet ? 14.0 : 16.0;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: dim,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox.square(
              dimension: dim,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(radius),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    MusicDeckArtwork(
                      title: title,
                      imageUrl: imageUrl,
                      borderRadius: 0,
                    ),
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.24),
                            ],
                            stops: const [0.45, 1],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 9),
            Builder(
              builder: (context) {
                final isTablet = ResponsiveBreakpoints.isTabletViewport(
                  MediaQuery.sizeOf(context),
                );
                final tb = isTablet ? TabletV2Tokens.of(context) : null;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: tb?.canvasInk ?? context.env.ink,
                        fontSize: AppTypography.bodyMedium,
                        fontWeight: FontWeight.w600,
                        shadows: tb?.canvasShadows,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: tb?.canvasMuted ?? context.env.inkMuted,
                        fontSize: AppTypography.labelSmall,
                        shadows: tb?.canvasShadows,
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// 原型 `.mu-row`：50×50 r12 封面（当前曲目叠均衡器）+ 13/11 文案 + 红心收藏 + 时长 + 更多。
class _MusicUpNextRow extends StatelessWidget {
  const _MusicUpNextRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.duration,
    required this.isCurrent,
    required this.isPlaying,
    required this.onTap,
    required this.onMore,
    this.favorite = false,
    this.onToggleFavorite,
  });

  final String title;
  final String subtitle;
  final String? imageUrl;
  final String duration;
  final bool isCurrent;
  final bool isPlaying;
  final VoidCallback onTap;
  final VoidCallback onMore;
  final bool favorite;
  final VoidCallback? onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    final tb = isTablet ? TabletV2Tokens.of(context) : null;
    final artSize = isTablet ? 56.0 : 50.0;
    final artRadius = isTablet ? 14.0 : 12.0;
    final titleColor =
        isCurrent
            ? (tb?.accText ??
                (env.brightness == Brightness.light
                    ? env.accentInk
                    : env.accent))
            : (tb?.panelInk ?? env.ink);
    final mutedColor = tb?.panelMuted ?? env.inkMuted;
    return DecoratedBox(
      decoration: BoxDecoration(
        color:
            isCurrent ? (tb?.selFill ?? env.surfaceTint) : Colors.transparent,
        borderRadius: BorderRadius.circular(isTablet ? 12 : 16),
        border:
            isTablet && !isCurrent
                ? Border(bottom: BorderSide(color: tb!.line))
                : null,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(isTablet ? 12 : 16),
        hoverColor: tb?.selFill ?? env.surfaceTint,
        highlightColor: tb?.selFill ?? env.surfaceTint,
        splashColor: tb?.selFill ?? env.surfaceTint,
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            8,
            isTablet ? 8 : 6,
            4,
            isTablet ? 8 : 6,
          ),
          child: Row(
            children: [
              SizedBox.square(
                dimension: artSize,
                child: Stack(
                  children: [
                    MusicDeckArtwork(
                      title: title,
                      imageUrl: imageUrl,
                      borderRadius: artRadius,
                    ),
                    if (isCurrent)
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.all(
                              Radius.circular(artRadius),
                            ),
                          ),
                          child: Center(
                            child: MusicPlayingBars(
                              size: 16,
                              barWidth: 3,
                              color: tb?.progAccent ?? env.accent,
                              active: isPlaying,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: titleColor,
                        fontSize:
                            isTablet
                                ? AppTypography.titleSmall
                                : AppTypography.bodyMedium,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: mutedColor,
                        fontSize:
                            isTablet
                                ? AppTypography.bodySmall
                                : AppTypography.labelSmall,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (onToggleFavorite != null) ...[
                SizedBox.square(
                  dimension: 36,
                  child: IconButton(
                    tooltip:
                        favorite
                            ? AppLocalizations.of(context).musicUnfavorite
                            : AppLocalizations.of(context).musicFavorite,
                    onPressed: () {
                      OmniHaptic.tap();
                      onToggleFavorite!();
                    },
                    padding: EdgeInsets.zero,
                    splashRadius: 18,
                    constraints: const BoxConstraints.tightFor(
                      width: 36,
                      height: 36,
                    ),
                    icon: OmniIcon(
                      icon: OmniIcons.heart,
                      size: 16,
                      filled: favorite,
                      color:
                          favorite
                              ? MusicChromeColors.favoriteHeart
                              : mutedColor,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
              ],
              Text(
                duration,
                style: TextStyle(
                  color: mutedColor,
                  fontSize:
                      isTablet
                          ? AppTypography.bodySmall
                          : AppTypography.labelSmall,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 4),
              SizedBox.square(
                dimension: 36,
                child: IconButton(
                  tooltip: AppLocalizations.of(context).coreMore,
                  onPressed: onMore,
                  padding: EdgeInsets.zero,
                  splashRadius: 18,
                  constraints: const BoxConstraints.tightFor(
                    width: 36,
                    height: 36,
                  ),
                  icon: OmniIcon(
                    icon: OmniIcons.more,
                    size: 18,
                    color: mutedColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 平板专辑详情页底部「更多专辑」4 列方砖项（对齐原型 `.tb-mu-sq`）。
class _TabletMoreAlbumTile extends StatelessWidget {
  const _TabletMoreAlbumTile({required this.album, required this.onTap});

  final MusicAlbum album;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tb = TabletV2Tokens.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: tb.line),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: MusicDeckArtwork(
                  title: album.title,
                  imageUrl: album.listCoverUrl ?? album.coverUrl,
                  borderRadius: 0,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            album.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: tb.canvasInk,
              fontSize: AppTypography.bodyMedium,
              fontWeight: FontWeight.w600,
              shadows: tb.canvasShadows,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            album.artistName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: tb.canvasMuted,
              fontSize: AppTypography.labelMicro,
              shadows: tb.canvasShadows,
            ),
          ),
        ],
      ),
    );
  }
}

enum _FavoritesSourceFilter { all, local, online }

/// 托管「我喜欢」完整分区：
/// 平板端采用全宽 22px 玻璃编辑感 Hero 卡（左 168×168 四宫格收藏封面拼贴 + 红心角标 + 玫瑰红氛围辉光；
/// 右衬线标题 + 总时长与来源统计 + 播放/随机/加入队列按钮 + 原位滑动来源筛选与检索），下接同宽桌面化曲目表。
class _HostedFavoritesSection extends ConsumerStatefulWidget {
  const _HostedFavoritesSection({
    required this.items,
    required this.center,
    required this.onSectionChanged,
    required this.onOpenCollection,
  });

  final List<MusicPlayableItem> items;
  final MusicCenterState center;
  final ValueChanged<MusicDeckSection> onSectionChanged;
  final ValueChanged<MusicDeckCollectionSelection> onOpenCollection;

  @override
  ConsumerState<_HostedFavoritesSection> createState() =>
      _HostedFavoritesSectionState();
}

class _HostedFavoritesSectionState
    extends ConsumerState<_HostedFavoritesSection> {
  final TextEditingController _searchController = TextEditingController();
  _FavoritesSourceFilter _sourceFilter = _FavoritesSourceFilter.all;
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<String> _collectCollageCovers(List<MusicPlayableItem> items) {
    final covers = <String>[];
    final seen = <String>{};
    for (final item in items) {
      final url = (item.track.listCoverUrl ?? item.track.coverUrl ?? '').trim();
      if (url.isEmpty || !seen.add(url)) continue;
      covers.add(url);
      if (covers.length >= 4) break;
    }
    return covers;
  }

  String _formatTotalDuration(List<MusicPlayableItem> items, bool isZh) {
    final totalSeconds = items.fold<int>(
      0,
      (sum, item) => sum + (item.track.durationSeconds ?? 0),
    );
    if (totalSeconds <= 0) return '';
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    if (hours > 0) {
      return isZh ? '$hours 小时 $minutes 分钟' : '${hours}h ${minutes}m';
    }
    return isZh ? '$minutes 分钟' : '$minutes min';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    final accent =
        isTablet
            ? ref.watch(
              desktopAppearanceProvider.select((value) => value.accent),
            )
            : null;
    final tb = isTablet ? TabletV2Tokens.of(context, accent: accent!) : null;

    final allItems = widget.items;
    final localCount = allItems.where((e) => e.ref is LocalMusicRef).length;
    final onlineCount = allItems.length - localCount;
    final q = _query.trim().toLowerCase();
    final visible = allItems
        .where((item) {
          final isLocal = item.ref is LocalMusicRef;
          final sourceOk = switch (_sourceFilter) {
            _FavoritesSourceFilter.all => true,
            _FavoritesSourceFilter.local => isLocal,
            _FavoritesSourceFilter.online => !isLocal,
          };
          if (!sourceOk) return false;
          if (q.isEmpty) return true;
          return item.track.title.toLowerCase().contains(q) ||
              item.track.artistName.toLowerCase().contains(q) ||
              item.track.albumTitle.toLowerCase().contains(q);
        })
        .toList(growable: false);

    void playAll({bool shuffle = false}) {
      if (visible.isEmpty) return;
      OmniHaptic.tap();
      final list = List<MusicPlayableItem>.of(visible);
      if (shuffle) {
        list.shuffle();
      }
      ref
          .read(musicCenterControllerProvider.notifier)
          .playItems(list, startIndex: 0);
      context.push('/music/now-playing');
    }

    void enqueueAll() {
      if (visible.isEmpty) return;
      OmniHaptic.tap();
      final notifier = ref.read(musicCenterControllerProvider.notifier);
      for (final item in visible) {
        notifier.enqueue(item);
      }
      showOmniFeedback(
        context,
        isZh
            ? '已将 ${visible.length} 首收藏歌曲加入播放队列'
            : 'Added ${visible.length} liked tracks to queue',
        severity: OmniFeedbackSeverity.success,
      );
    }

    final heroWidget =
        tb != null
            ? _buildTabletHero(
              context,
              tb: tb,
              l10n: l10n,
              isZh: isZh,
              allItems: allItems,
              visible: visible,
              localCount: localCount,
              onlineCount: onlineCount,
              onPlayAll: visible.isEmpty ? null : () => playAll(shuffle: false),
              onShuffle: visible.isEmpty ? null : () => playAll(shuffle: true),
              onEnqueue: visible.isEmpty ? null : enqueueAll,
            )
            : _buildPhoneHero(
              context,
              env: env,
              l10n: l10n,
              isZh: isZh,
              allItems: allItems,
              visible: visible,
              localCount: localCount,
              onlineCount: onlineCount,
              onPlayAll: visible.isEmpty ? null : () => playAll(shuffle: false),
              onShuffle: visible.isEmpty ? null : () => playAll(shuffle: true),
            );

    return MusicDeckTrackList(
      items: visible,
      scrollable: true,
      currentPlayableKey: widget.center.currentItem?.playableKey,
      isPlaying: widget.center.isPlaying,
      headerSlivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: heroWidget,
          ),
        ),
      ],
      onPlay: (index) {
        ref
            .read(musicCenterControllerProvider.notifier)
            .playItems(visible, startIndex: index);
        context.push('/music/now-playing');
      },
      onMore:
          (item) => unawaited(
            showMusicHostedTrackActionsSheet(
              context,
              ref,
              item: item,
              center: widget.center,
              onSectionChanged: widget.onSectionChanged,
              onOpenCollection: widget.onOpenCollection,
            ),
          ),
      onToggleFavorite: _favoriteHandler(context, ref),
      onDelete: _deleteTrackHandler(context, ref),
      onEnqueue: _enqueueTrackHandler(context, ref),
      onAddToPlaylist: _addToPlaylistHandler(context, ref),
    );
  }

  Widget _buildCollageArtwork(
    List<String> covers, {
    required double size,
    required double radius,
    required Color borderColor,
  }) {
    final Widget artworkBody;
    if (covers.length >= 4) {
      artworkBody = Column(
        children: [
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: MusicDeckArtwork(
                    title: '',
                    imageUrl: covers[0],
                    borderRadius: 0,
                  ),
                ),
                const SizedBox(width: 2),
                Expanded(
                  child: MusicDeckArtwork(
                    title: '',
                    imageUrl: covers[1],
                    borderRadius: 0,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: MusicDeckArtwork(
                    title: '',
                    imageUrl: covers[2],
                    borderRadius: 0,
                  ),
                ),
                const SizedBox(width: 2),
                Expanded(
                  child: MusicDeckArtwork(
                    title: '',
                    imageUrl: covers[3],
                    borderRadius: 0,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    } else if (covers.isNotEmpty) {
      artworkBody = MusicDeckArtwork(
        title: '',
        imageUrl: covers.first,
        borderRadius: 0,
      );
    } else {
      artworkBody = const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              MusicChromeColors.favoriteBadgeStart,
              MusicChromeColors.favoriteBadgeEnd,
            ],
          ),
        ),
        child: Center(
          child: OmniIcon(
            icon: OmniIcons.heart,
            size: 54,
            filled: true,
            color: TabletV2Tokens.photoWindowInk,
          ),
        ),
      );
    }

    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(color: borderColor),
            ),
            clipBehavior: Clip.antiAlias,
            child: artworkBody,
          ),
          if (covers.isNotEmpty)
            Positioned(
              right: 8,
              bottom: 8,
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: MusicChromeColors.favoriteHeart,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: TabletV2Tokens.photoWindowInk.withValues(
                      alpha: 0.72,
                    ),
                    width: 1.5,
                  ),
                ),
                alignment: Alignment.center,
                child: const OmniIcon(
                  icon: OmniIcons.heart,
                  size: 16,
                  filled: true,
                  color: TabletV2Tokens.photoWindowInk,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTabletHero(
    BuildContext context, {
    required TabletV2Tokens tb,
    required AppLocalizations l10n,
    required bool isZh,
    required List<MusicPlayableItem> allItems,
    required List<MusicPlayableItem> visible,
    required int localCount,
    required int onlineCount,
    required VoidCallback? onPlayAll,
    required VoidCallback? onShuffle,
    required VoidCallback? onEnqueue,
  }) {
    final covers = _collectCollageCovers(allItems);
    final durationText = _formatTotalDuration(allItems, isZh);
    final statsParts = <String>[
      l10n.musicDeckTrackCount(allItems.length),
      if (durationText.isNotEmpty) durationText,
      if (localCount > 0) (isZh ? '本地 $localCount 首' : '$localCount local'),
      if (onlineCount > 0) (isZh ? '在线 $onlineCount 首' : '$onlineCount online'),
    ];
    final noBlur = tb.isSolid || LowPerfScope.disablesBlur(context);

    final surface = tb.controlSurface(context);
    final filterBar = TabletFilterChipRow(
      selectedIndex: _FavoritesSourceFilter.values.indexOf(_sourceFilter),
      onSelected:
          (i) =>
              setState(() => _sourceFilter = _FavoritesSourceFilter.values[i]),
      items: [
        TabletTabItem(label: l10n.desktopFilterAll, count: allItems.length),
        TabletTabItem(label: isZh ? '本地' : 'Local', count: localCount),
        TabletTabItem(label: isZh ? '在线' : 'Online', count: onlineCount),
      ],
    );

    const searchRadius = BorderRadius.all(Radius.circular(11));
    final searchFieldInner = Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(
        color: surface.trackFill,
        borderRadius: searchRadius,
        border: Border.all(color: surface.trackBorder),
      ),
      child: Row(
        children: [
          OmniIcon(icon: OmniIcons.search, size: 14, color: surface.idleInk),
          const SizedBox(width: 7),
          Expanded(
            child: TextField(
              controller: _searchController,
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
                hintText: isZh ? '筛选收藏歌曲' : 'Filter liked songs',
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
                _searchController.clear();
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
      borderRadius: searchRadius,
      child:
          surface.useBlur
              ? MobileEnvBlur(
                sigma: tb.blurSigma,
                saturation: tb.blurSaturation,
                child: searchFieldInner,
              )
              : searchFieldInner,
    );

    const cardRadius = BorderRadius.all(Radius.circular(20));
    final heroCard = Container(
      decoration: tb.panelDecoration(
        borderRadius: cardRadius,
        dense: tb.isLight && !tb.isSolid,
      ),
      child: Stack(
        children: [
          if (!tb.isSolid)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(-0.85, -0.3),
                      radius: 1.15,
                      colors: [
                        MusicChromeColors.favoriteHeart.withValues(
                          alpha: tb.isLight ? 0.14 : 0.20,
                        ),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (!tb.isSolid && covers.isNotEmpty)
            Positioned.fill(
              child: IgnorePointer(
                child: Opacity(
                  opacity: tb.isLight ? 0.10 : 0.15,
                  alwaysIncludeSemantics: true,
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 48, sigmaY: 48),
                    child: MusicDeckArtwork(
                      title: '',
                      imageUrl: covers.first,
                      borderRadius: 0,
                    ),
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _buildCollageArtwork(
                  covers,
                  size: 136,
                  radius: 16,
                  borderColor: tb.line,
                ),
                const SizedBox(width: 22),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.musicFavoritesHeadTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppTypography.serifFamily,
                          fontFamilyFallback: AppTypography.serifFamilyFallback,
                          color: tb.panelInk,
                          fontSize: AppTypography.displayMedium,
                          height: 1.02,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        statsParts.join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tb.panelMuted,
                          fontSize: AppTypography.bodySmall,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Semantics(
                            button: true,
                            enabled: onPlayAll != null,
                            child: Material(
                              color:
                                  onPlayAll != null ? tb.btnAccent : tb.selFill,
                              borderRadius: BorderRadius.circular(11),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(11),
                                onTap: onPlayAll,
                                child: SizedBox(
                                  height: 38,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 18,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        OmniIcon(
                                          icon: OmniIcons.play,
                                          size: 13,
                                          filled: true,
                                          color:
                                              onPlayAll != null
                                                  ? tb.btnAccentInk
                                                  : tb.panelMuted,
                                        ),
                                        const SizedBox(width: 7),
                                        Text(
                                          isZh ? '播放全部' : l10n.musicPlay,
                                          style: TextStyle(
                                            color:
                                                onPlayAll != null
                                                    ? tb.btnAccentInk
                                                    : tb.panelMuted,
                                            fontSize: AppTypography.bodySmall,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Semantics(
                            button: true,
                            enabled: onShuffle != null,
                            child: Material(
                              color: tb.selFill,
                              borderRadius: BorderRadius.circular(11),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(11),
                                onTap: onShuffle,
                                child: Container(
                                  height: 38,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 15,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(11),
                                    border: Border.all(color: tb.line),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      OmniIcon(
                                        icon: OmniIcons.shuffle,
                                        size: 14,
                                        color: tb.panelInk,
                                      ),
                                      const SizedBox(width: 7),
                                      Text(
                                        l10n.musicShuffle,
                                        style: TextStyle(
                                          color: tb.panelInk,
                                          fontSize: AppTypography.bodySmall,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Tooltip(
                            message: l10n.musicAddToQueue,
                            child: Material(
                              color: tb.selFill,
                              borderRadius: BorderRadius.circular(11),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(11),
                                onTap: onEnqueue,
                                child: Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(11),
                                    border: Border.all(color: tb.line),
                                  ),
                                  alignment: Alignment.center,
                                  child: OmniIcon(
                                    icon: OmniIcons.queue,
                                    size: 15,
                                    color: tb.panelInk,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final heroSurface = ClipRRect(
      borderRadius: cardRadius,
      child:
          noBlur
              ? heroCard
              : MobileEnvBlur(
                sigma: tb.blurSigma,
                saturation: tb.blurSaturation,
                child: heroCard,
              ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heroSurface,
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 600) {
              return Row(
                children: [
                  Expanded(child: filterBar),
                  const SizedBox(width: 12),
                  SizedBox(width: 220, child: searchPill),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [filterBar, const SizedBox(height: 10), searchPill],
            );
          },
        ),
      ],
    );
  }

  Widget _buildPhoneHero(
    BuildContext context, {
    required MobileEnvPalette env,
    required AppLocalizations l10n,
    required bool isZh,
    required List<MusicPlayableItem> allItems,
    required List<MusicPlayableItem> visible,
    required int localCount,
    required int onlineCount,
    required VoidCallback? onPlayAll,
    required VoidCallback? onShuffle,
  }) {
    final covers = _collectCollageCovers(allItems);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            MusicChromeColors.favoriteHeart.withValues(alpha: 0.16),
            env.surfaceTint,
          ],
        ),
        border: Border.all(color: env.line09),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _buildCollageArtwork(
                covers,
                size: 72,
                radius: 16,
                borderColor: env.line09,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.musicFavoritesHeadTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: env.ink,
                        fontFamily: AppTypography.serifFamily,
                        fontFamilyFallback: AppTypography.serifFamilyFallback,
                        fontSize: AppTypography.headlineSmall,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.musicDeckTrackCount(allItems.length),
                      style: TextStyle(
                        color: env.inkMuted,
                        fontSize: AppTypography.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              MobilePressable(
                onTap: onPlayAll,
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: onPlayAll != null ? env.accent : env.surfaceRaised,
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
                            onPlayAll != null ? env.onAccentDeep : env.inkMuted,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        l10n.musicPlay,
                        style: TextStyle(
                          color:
                              onPlayAll != null
                                  ? env.onAccentDeep
                                  : env.inkMuted,
                          fontSize: AppTypography.bodySmall,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          MusicSlidingPillTrack(
            selectedIndex: _FavoritesSourceFilter.values.indexOf(_sourceFilter),
            onSelected:
                (i) => setState(
                  () => _sourceFilter = _FavoritesSourceFilter.values[i],
                ),
            items: [
              (label: l10n.desktopFilterAll, count: allItems.length),
              (label: isZh ? '本地' : 'Local', count: localCount),
              (label: isZh ? '在线' : 'Online', count: onlineCount),
            ],
          ),
        ],
      ),
    );
  }
}

/// 托管「播放历史」分区头卡：统一 Tablet v2 玻璃面板语言，提供「播放全部」与「完整历史」直达入口。
class _HostedRecentBanner extends ConsumerWidget {
  const _HostedRecentBanner({
    required this.title,
    required this.countLabel,
    required this.playLabel,
    required this.viewAllLabel,
    required this.onPlay,
    required this.onViewAll,
  });

  final String title;
  final String countLabel;
  final String playLabel;
  final String viewAllLabel;
  final VoidCallback? onPlay;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final env = context.env;
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    final accent =
        isTablet
            ? ref.watch(
              desktopAppearanceProvider.select((value) => value.accent),
            )
            : null;
    final tb = isTablet ? TabletV2Tokens.of(context, accent: accent!) : null;
    final banner = Container(
      padding: const EdgeInsets.all(14),
      decoration:
          tb != null
              ? tb.panelDecoration(
                borderRadius: BorderRadius.circular(24),
                dense: true,
              )
              : BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                color: env.surfaceTint,
                border: Border.all(color: env.line09),
              ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color:
                  tb != null
                      ? tb.progAccent.withValues(alpha: 0.14)
                      : env.accent.withValues(alpha: 0.14),
            ),
            alignment: Alignment.center,
            child: OmniIcon(
              icon: OmniIcons.clock,
              size: 22,
              color: tb?.accText ?? env.accentInk,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tb?.panelInk ?? env.ink,
                    fontFamily: AppTypography.serifFamily,
                    fontFamilyFallback: AppTypography.serifFamilyFallback,
                    fontSize: AppTypography.headlineSmall,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  countLabel,
                  style: TextStyle(
                    color: tb?.panelMuted ?? env.inkMuted,
                    fontSize: AppTypography.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Semantics(
            button: true,
            label: viewAllLabel,
            child: Material(
              color: tb?.selFill ?? env.surfaceRaised,
              borderRadius: BorderRadius.circular(999),
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () {
                  OmniHaptic.tap();
                  onViewAll();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 9,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        viewAllLabel,
                        style: TextStyle(
                          color: tb?.panelInk ?? env.ink,
                          fontSize: AppTypography.bodySmall,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 4),
                      OmniIcon(
                        icon: OmniIcons.chevron,
                        size: 12,
                        color: tb?.panelMuted ?? env.inkMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            button: true,
            enabled: onPlay != null,
            label: playLabel,
            child: Material(
              color:
                  onPlay != null
                      ? (tb?.btnAccent ?? env.accent)
                      : (tb?.selFill ?? env.surfaceRaised),
              borderRadius: BorderRadius.circular(999),
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap:
                    onPlay == null
                        ? null
                        : () {
                          OmniHaptic.tap();
                          onPlay!();
                        },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      OmniIcon(
                        icon: OmniIcons.play,
                        size: 13,
                        filled: true,
                        color:
                            onPlay != null
                                ? (tb?.btnAccentInk ?? env.onAccentDeep)
                                : (tb?.panelMuted ?? env.inkMuted),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        playLabel,
                        style: TextStyle(
                          color:
                              onPlay != null
                                  ? (tb?.btnAccentInk ?? env.onAccentDeep)
                                  : (tb?.panelMuted ?? env.inkMuted),
                          fontSize: AppTypography.bodySmall,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child:
            tb != null && !tb.isSolid && !LowPerfScope.disablesBlur(context)
                ? ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: MobileEnvBlur(
                    sigma: tb.blurSigma,
                    saturation: tb.blurSaturation,
                    child: banner,
                  ),
                )
                : banner,
      ),
    );
  }
}

class _MusicDashedRRectPainter extends CustomPainter {
  const _MusicDashedRRectPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4;
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final next = (distance + 5.5).clamp(0.0, metric.length).toDouble();
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += 10;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MusicDashedRRectPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
