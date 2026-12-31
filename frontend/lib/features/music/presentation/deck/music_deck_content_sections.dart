part of 'music_deck_content.dart';

class _TrackSection extends ConsumerWidget {
  const _TrackSection({
    required this.title,
    required this.subtitle,
    required this.items,
    required this.center,
    required this.onSectionChanged,
    required this.onOpenCollection,
    this.isRecentSection = false,
    this.favoritesBanner = false,
    super.key,
  });

  final String title;
  final String subtitle;
  final List<MusicPlayableItem> items;
  final MusicCenterState center;
  final ValueChanged<MusicDeckSection> onSectionChanged;
  final ValueChanged<MusicDeckCollectionSelection> onOpenCollection;
  final bool isRecentSection;
  final bool favoritesBanner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final hosted = MobileShellScope.isHosted(context);
    if (favoritesBanner && hosted) {
      return _HostedFavoritesSection(
        items: items,
        center: center,
        onSectionChanged: onSectionChanged,
        onOpenCollection: onOpenCollection,
      );
    }
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final header =
        (isRecentSection && hosted)
            ? _HostedRecentBanner(
              title: l10n.musicHistoryTitle,
              countLabel: l10n.musicDeckTrackCount(items.length),
              playLabel: l10n.musicPlay,
              viewAllLabel: isZh ? '完整历史' : l10n.musicHistoryViewAll,
              onPlay:
                  items.isEmpty
                      ? null
                      : () {
                        ref
                            .read(musicCenterControllerProvider.notifier)
                            .playItems(items, startIndex: 0);
                        context.push('/music/now-playing');
                      },
              onViewAll: () => context.push('/music/history'),
            )
            : _ContentHeader(
              title: title,
              subtitle: subtitle,
              trailing:
                  isRecentSection
                      ? TextButton(
                        onPressed: () => context.push('/music/history'),
                        child: Text(l10n.musicHistoryViewAll),
                      )
                      : null,
            );
    final trackList = MusicDeckTrackList(
      items: items,
      scrollable: true,
      currentPlayableKey: center.currentItem?.playableKey,
      isPlaying: center.isPlaying,
      headerSlivers:
          hosted
              ? [
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [header, const SizedBox(height: 12)],
                  ),
                ),
              ]
              : const <Widget>[],
      onPlay: (index) {
        ref
            .read(musicCenterControllerProvider.notifier)
            .playItems(items, startIndex: index);
        if (hosted) {
          context.push('/music/now-playing');
        }
      },
      onMore:
          hosted
              ? (item) => unawaited(
                showMusicHostedTrackActionsSheet(
                  context,
                  ref,
                  item: item,
                  center: center,
                  onSectionChanged: onSectionChanged,
                  onOpenCollection: onOpenCollection,
                ),
              )
              : null,
      onToggleFavorite: _favoriteHandler(context, ref),
      onDelete: _deleteTrackHandler(context, ref),
      onEnqueue: _enqueueTrackHandler(context, ref),
      onAddToPlaylist: _addToPlaylistHandler(context, ref),
    );
    // 托管移动端直接复用 MusicDeckTrackList 的 Sliver 虚拟化滚动，消除单层 ListView 全量构造。
    if (hosted) {
      return trackList;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        header,
        const SizedBox(height: 12),
        Expanded(child: trackList),
      ],
    );
  }
}

class _CollectionDetailHeader extends ConsumerWidget {
  const _CollectionDetailHeader({
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.source,
    required this.onBack,
    required this.onPlay,
    this.eyebrow,
    this.detailSubtitle,
    this.onShuffle,
    this.onEnqueue,
    this.onEdit,
    this.onDelete,
  });

  final String title;
  final String subtitle;
  final String? imageUrl;
  final MusicPlatform source;
  final VoidCallback onBack;
  final VoidCallback? onPlay;
  final VoidCallback? onShuffle;
  final VoidCallback? onEnqueue;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  /// 原型详情页的 PLAYLIST / ALBUM 眉标与「N tracks · 时长」副行。
  final String? eyebrow;
  final String? detailSubtitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (MobileShellScope.isHosted(context)) {
      return _buildHostedHeader(context, ref);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 520;
        final hosted = MobileShellScope.isHosted(context);
        final identity = Row(
          children: [
            if (!hosted) ...[
              IconButton(
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              SizedBox(width: compact ? 4 : 8),
            ],
            SizedBox.square(
              dimension: compact ? 56 : 72,
              child: MusicDeckArtwork(title: title, imageUrl: imageUrl),
            ),
            SizedBox(width: compact ? 10 : 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: compact ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.musicColors.onSurface,
                      fontSize: compact ? 18 : 21,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      MusicDeckSourceBadge(platform: source),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.musicColors.onSurfaceVariant,
                            fontSize: AppTypography.bodySmall,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
        final shuffleButton = IconButton(
          tooltip: AppLocalizations.of(context).musicShuffle,
          onPressed: onShuffle,
          icon:
              hosted
                  ? const OmniIcon(icon: OmniIcons.shuffle, size: 20)
                  : const Icon(Icons.shuffle_rounded),
          color:
              hosted
                  ? context.env.inkMuted
                  : context.musicColors.onSurfaceVariant,
        );
        final queueButton = IconButton(
          tooltip: AppLocalizations.of(context).musicAddToQueue,
          onPressed: onEnqueue,
          icon:
              hosted
                  ? const OmniIcon(icon: OmniIcons.queue, size: 20)
                  : const Icon(Icons.queue_music_rounded),
          color:
              hosted
                  ? context.env.inkMuted
                  : context.musicColors.onSurfaceVariant,
        );
        final playButton = MusicPlaybackButton(
          onPressed: onPlay,
          isPlaying: false,
          tooltip: AppLocalizations.of(context).musicPlay,
          buttonSize:
              compact
                  ? MusicPlaybackButtonSize.compact
                  : MusicPlaybackButtonSize.regular,
        );
        if (compact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              identity,
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [shuffleButton, queueButton, playButton],
                ),
              ),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: identity),
            const SizedBox(width: 8),
            shuffleButton,
            queueButton,
            const SizedBox(width: 6),
            playButton,
          ],
        );
      },
    );
  }

  Widget _buildHostedHeader(BuildContext context, WidgetRef ref) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    if (isTablet) {
      final accent = ref.watch(
        desktopAppearanceProvider.select((value) => value.accent),
      );
      final tb = TabletV2Tokens.of(context, accent: accent);
      final noBlur = tb.isSolid || LowPerfScope.disablesBlur(context);
      final coverDim = (MediaQuery.sizeOf(context).width * 0.19).clamp(
        160.0,
        220.0,
      );
      final tabletArtwork = Container(
        width: coverDim,
        height: coverDim,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: tb.line),
          boxShadow:
              tb.isSolid
                  ? const <BoxShadow>[]
                  : const <BoxShadow>[
                    BoxShadow(
                      color: TabletV2Tokens.coverDropShadow,
                      blurRadius: 40,
                      spreadRadius: -18,
                      offset: Offset(0, 18),
                    ),
                  ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: MusicDeckArtwork(
            title: title,
            imageUrl: imageUrl,
            borderRadius: 0,
          ),
        ),
      );

      Widget glassControl({
        required BorderRadius radius,
        required Widget child,
      }) {
        final box = DecoratedBox(
          decoration: tb.panelDecoration(
            borderRadius: radius,
            showShadow: false,
          ),
          child: child,
        );
        return ClipRRect(
          borderRadius: radius,
          child:
              noBlur
                  ? box
                  : MobileEnvBlur(
                    sigma: tb.blurSigma,
                    saturation: tb.blurSaturation,
                    child: box,
                  ),
        );
      }

      // 原型 Section 14F.3（tablet-v2.css:4135-4193）：20px 圆角玻璃卡 + 52σ 封面氛围光晕 +
      // 232px 封面 + 清晰面板墨色（panelInk/panelMuted/accText）。
      const cardRadius = BorderRadius.all(Radius.circular(20));
      final cardInner = Container(
        decoration: tb.panelDecoration(
          borderRadius: cardRadius,
          dense: tb.isLight && !tb.isSolid,
        ),
        child: Stack(
          children: [
            // 用轻开销径向氛围辉光替代嵌套在 MobileEnvBlur 内的 52σ 实时封面模糊，消除双层模糊卡顿。
            if (!tb.isSolid)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(-0.82, -0.35),
                        radius: 1.2,
                        colors: [
                          tb.progAccent.withValues(
                            alpha: tb.isLight ? 0.14 : 0.22,
                          ),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  tabletArtwork,
                  const SizedBox(width: 28),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (eyebrow ?? l10n.musicCollectionEyebrowPlaylist)
                              .toUpperCase(),
                          style: TextStyle(
                            color: tb.accText,
                            fontSize: AppTypography.labelMicro,
                            letterSpacing: 1.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: AppTypography.serifFamily,
                            fontFamilyFallback:
                                AppTypography.serifFamilyFallback,
                            color: tb.panelInk,
                            fontSize: AppTypography.displayLarge,
                            height: 0.98,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          detailSubtitle ?? subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: tb.panelMuted,
                            fontSize: AppTypography.bodyMedium,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Semantics(
                              button: true,
                              enabled: onPlay != null,
                              child: Material(
                                color:
                                    onPlay != null ? tb.btnAccent : tb.selFill,
                                borderRadius: BorderRadius.circular(11),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(11),
                                  onTap: onPlay,
                                  child: SizedBox(
                                    height: 40,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 20,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          OmniIcon(
                                            icon: OmniIcons.play,
                                            size: 14,
                                            filled: true,
                                            color:
                                                onPlay != null
                                                    ? tb.btnAccentInk
                                                    : tb.panelMuted,
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            l10n.musicPlay,
                                            style: TextStyle(
                                              color:
                                                  onPlay != null
                                                      ? tb.btnAccentInk
                                                      : tb.panelMuted,
                                              fontSize:
                                                  AppTypography.bodyMedium,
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
                              child: glassControl(
                                radius: BorderRadius.circular(11),
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: onShuffle,
                                    child: SizedBox(
                                      height: 40,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 18,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            OmniIcon(
                                              icon: OmniIcons.shuffle,
                                              size: 15,
                                              color: tb.panelInk,
                                            ),
                                            const SizedBox(width: 7),
                                            Text(
                                              l10n.musicShuffle,
                                              style: TextStyle(
                                                color: tb.panelInk,
                                                fontSize:
                                                    AppTypography.bodyMedium,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (onEnqueue != null)
                              Tooltip(
                                message: l10n.musicAddToQueue,
                                child: glassControl(
                                  radius: BorderRadius.circular(11),
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      onTap: onEnqueue,
                                      child: SizedBox(
                                        width: 40,
                                        height: 40,
                                        child: Center(
                                          child: OmniIcon(
                                            icon: OmniIcons.queue,
                                            size: 17,
                                            color: tb.panelInk2,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            if (onEdit != null || onDelete != null)
                              Tooltip(
                                message: l10n.coreMore,
                                child: glassControl(
                                  radius: BorderRadius.circular(11),
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      onTap: () {
                                        unawaited(
                                          showMobileActionSheet(
                                            context,
                                            title: title,
                                            actions: [
                                              if (onEdit != null)
                                                MobileActionItem(
                                                  label: l10n.musicEditPlaylist,
                                                  vector: OmniIcons.edit,
                                                  onTap: onEdit!,
                                                ),
                                              if (onDelete != null)
                                                MobileActionItem(
                                                  label:
                                                      l10n.musicDeletePlaylist,
                                                  vector: OmniIcons.trash,
                                                  destructive: true,
                                                  onTap: onDelete!,
                                                ),
                                            ],
                                          ),
                                        );
                                      },
                                      child: SizedBox(
                                        width: 40,
                                        height: 40,
                                        child: Center(
                                          child: OmniIcon(
                                            icon: OmniIcons.more,
                                            size: 17,
                                            color: tb.panelInk2,
                                          ),
                                        ),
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
      return Padding(
        padding: const EdgeInsets.fromLTRB(0, 4, 0, 24),
        child: ClipRRect(
          borderRadius: cardRadius,
          child:
              noBlur
                  ? cardInner
                  : MobileEnvBlur(
                    sigma: tb.blurSigma,
                    saturation: tb.blurSaturation,
                    child: cardInner,
                  ),
        ),
      );
    }

    const artSize = 182.0;
    final artwork = Container(
      width: artSize,
      height: artSize,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 36,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: MusicDeckArtwork(
          title: title,
          imageUrl: imageUrl,
          borderRadius: 0,
        ),
      ),
    );
    final actions = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          enabled: onPlay != null,
          child: Material(
            color: onPlay != null ? env.accent : env.surfaceRaised,
            borderRadius: BorderRadius.circular(22),
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: onPlay,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 11,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OmniIcon(
                      icon: OmniIcons.play,
                      size: 15,
                      filled: true,
                      color: onPlay != null ? env.onAccentDeep : env.inkMuted,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      l10n.musicPlay,
                      style: TextStyle(
                        color: onPlay != null ? env.onAccentDeep : env.inkMuted,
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
        const SizedBox(width: 10),
        Semantics(
          button: true,
          enabled: onShuffle != null,
          child: Material(
            color: env.surfaceTint,
            borderRadius: BorderRadius.circular(22),
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: onShuffle,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 11,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OmniIcon(icon: OmniIcons.shuffle, size: 16, color: env.ink),
                    const SizedBox(width: 7),
                    Text(
                      l10n.musicShuffle,
                      style: TextStyle(
                        color: env.ink,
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
      ],
    );
    final metaColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          (eyebrow ?? l10n.musicCollectionEyebrowPlaylist).toUpperCase(),
          style: TextStyle(
            color:
                env.brightness == Brightness.light ? env.accentInk : env.accent,
            fontSize: AppTypography.labelMicro,
            letterSpacing: 1.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          title,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: AppTypography.serifFamily,
            fontFamilyFallback: AppTypography.serifFamilyFallback,
            color: env.ink,
            fontSize: AppTypography.headlineLarge,
            height: 1.04,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          detailSubtitle ?? subtitle,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: env.inkMuted,
            fontSize: AppTypography.bodySmall,
          ),
        ),
        const SizedBox(height: 16),
        actions,
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: Column(
        children: [artwork, const SizedBox(height: 18), metaColumn],
      ),
    );
  }
}

class _CollectionDetail extends ConsumerWidget {
  const _CollectionDetail({
    required this.selection,
    required this.center,
    required this.platform,
    required this.onBack,
    required this.onOpenCollection,
    super.key,
  });

  final MusicDeckCollectionSelection selection;
  final MusicCenterState center;
  final MusicPlatformLibraryState platform;
  final VoidCallback onBack;

  /// 从歌手详情点专辑时要切换外层集合视图，光改中心状态界面仍停在原地。
  final ValueChanged<MusicDeckCollectionSelection> onOpenCollection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (
      title,
      subtitle,
      imageUrl,
      source,
      items,
      loading,
    ) = switch (selection) {
      LocalMusicDeckCollection(:final playlist) => (
        playlist.name,
        playlist.description ??
            AppLocalizations.of(context).musicDeckLocalPlaylist,
        playlist.listCoverUrl,
        MusicPlatform.local,
        center.selectedPlaylist?.id == playlist.id
            ? center.selectedPlaylistTracks
                .map(MusicPlayableItem.local)
                .toList(growable: false)
            : const <MusicPlayableItem>[],
        center.selectedPlaylist?.id != playlist.id,
      ),
      OnlineMusicDeckCollection(:final playlist) => (
        playlist.name,
        playlist.ownerName,
        platform.coverUrlForPlaylist(playlist),
        MusicPlatform.fromApiValue(playlist.platform),
        (platform
                    .playlistTracks['${playlist.platform}:${playlist.playlistId}']
                    ?.items ??
                const <OnlineTrack>[])
            .map(MusicPlayableItem.online)
            .toList(growable: false),
        platform.loadingPlaylistKeys.contains(
          '${playlist.platform}:${playlist.playlistId}',
        ),
      ),
      DailyRecommendationMusicDeckCollection(:final recommendation) => (
        AppLocalizations.of(context).musicDailyRecommendationTitle,
        AppLocalizations.of(
          context,
        ).musicDailyRecommendationTrackCount(recommendation.tracks.length),
        recommendation.listCoverUrl,
        MusicPlatform.fromApiValue(recommendation.platform),
        recommendation.tracks
            .map(MusicPlayableItem.online)
            .toList(growable: false),
        false,
      ),
      AlbumMusicDeckCollection(:final album) => (
        album.title,
        album.artistName,
        album.listCoverUrl,
        MusicPlatform.local,
        center.selectedAlbum?.id == album.id
            ? center.selectedAlbumTracks
                .map(MusicPlayableItem.local)
                .toList(growable: false)
            : const <MusicPlayableItem>[],
        center.selectedAlbum?.id != album.id,
      ),
      ArtistMusicDeckCollection(:final artist) => (
        artist.name,
        AppLocalizations.of(context).musicDeckTrackCount(artist.trackCount),
        artist.listCoverUrl,
        MusicPlatform.local,
        center.selectedArtist?.id == artist.id
            ? center.selectedArtistTracks
                .map(MusicPlayableItem.local)
                .toList(growable: false)
            : const <MusicPlayableItem>[],
        center.selectedArtist?.id != artist.id,
      ),
      OnlineAlbumMusicDeckCollection(
        :final platform,
        :final title,
        :final artistName,
        :final coverUrl,
        :final tracks,
      ) =>
        (
          title,
          artistName,
          coverUrl,
          platform,
          tracks.map(MusicPlayableItem.online).toList(growable: false),
          false,
        ),
      OnlineArtistMusicDeckCollection(
        :final platform,
        :final name,
        :final coverUrl,
        :final tracks,
      ) =>
        (
          name,
          AppLocalizations.of(context).musicDeckTrackCount(tracks.length),
          coverUrl,
          platform,
          tracks.map(MusicPlayableItem.online).toList(growable: false),
          false,
        ),
    };
    final queueSource = switch (selection) {
      LocalMusicDeckCollection(:final playlist) => MusicQueueSource(
        kind: MusicQueueSourceKind.playlist,
        id: playlist.id,
        title: playlist.name,
      ),
      AlbumMusicDeckCollection(:final album) => MusicQueueSource(
        kind: MusicQueueSourceKind.album,
        id: album.id,
        title: album.title,
      ),
      ArtistMusicDeckCollection(:final artist) => MusicQueueSource(
        kind: MusicQueueSourceKind.artist,
        id: artist.id,
        title: artist.name,
      ),
      _ => const MusicQueueSource(),
    };
    // 在线歌单只展示已加载页：入队前由播放命令补齐整表。
    final platformPlaylist = switch (selection) {
      OnlineMusicDeckCollection(:final playlist) => playlist,
      _ => null,
    };
    final playlistKey =
        platformPlaylist == null
            ? null
            : '${platformPlaylist.platform}:${platformPlaylist.playlistId}';
    final canLoadMorePlaylistTracks =
        playlistKey != null &&
        (platform.playlistTracks[playlistKey]?.hasMore ?? false);
    final playlistTracksLoadingMore =
        playlistKey != null &&
        platform.appendingPlaylistKeys.contains(playlistKey);
    void playAt(int index) {
      final centerNotifier = ref.read(musicCenterControllerProvider.notifier);
      if (platformPlaylist != null) {
        unawaited(
          centerNotifier.playPlatformPlaylist(
            platformPlaylist,
            startItem: items[index],
            source: queueSource,
          ),
        );
        if (MobileShellScope.isHosted(context)) {
          context.push('/music/now-playing');
        }
        return;
      }
      if (center.detailPaging.hasMore) {
        // 播放队列按来源全量重建：本地详情滚动窗口未满时先补齐全量再入队。
        unawaited(() async {
          final List<MusicTrack> complete = await switch (selection) {
            LocalMusicDeckCollection() =>
              centerNotifier.ensureCompletePlaylistTracks(),
            AlbumMusicDeckCollection() =>
              centerNotifier.ensureCompleteAlbumTracks(),
            ArtistMusicDeckCollection() =>
              centerNotifier.ensureCompleteArtistTracks(),
            _ => Future.value(const <MusicTrack>[]),
          };
          final target = items[index];
          final completeItems = complete
              .map<MusicPlayableItem>(MusicPlayableItem.local)
              .toList(growable: false);
          final startIndex = completeItems.indexWhere(
            (candidate) => candidate.playableKey == target.playableKey,
          );
          await centerNotifier.playItems(
            completeItems,
            startIndex: startIndex < 0 ? 0 : startIndex,
            source: queueSource,
          );
        }());
        if (MobileShellScope.isHosted(context)) {
          context.push('/music/now-playing');
        }
        return;
      }
      unawaited(
        centerNotifier.playItems(items, startIndex: index, source: queueSource),
      );
      if (MobileShellScope.isHosted(context)) {
        context.push('/music/now-playing');
      }
    }

    final hosted = MobileShellScope.isHosted(context);
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    final currentSelection = selection;
    final localPlaylist =
        currentSelection is LocalMusicDeckCollection
            ? currentSelection.playlist
            : null;
    final l10n = AppLocalizations.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    Future<void> handleDeleteLocalPlaylist() async {
      final playlist = localPlaylist;
      if (playlist == null) return;
      final confirmed = await showMobileConfirmSheet(
        context,
        title: isZh ? '删除歌单' : 'Delete playlist',
        message:
            isZh
                ? '确认删除歌单「${playlist.name}」？歌单内曲目文件不会被删除。'
                : 'Delete playlist "${playlist.name}"? Track files will remain in your library.',
        confirmLabel: l10n.coreDelete,
        destructive: true,
      );
      if (!confirmed || !context.mounted) return;
      try {
        await ref
            .read(musicCenterControllerProvider.notifier)
            .deletePlaylist(playlist);
        if (context.mounted) {
          onBack();
        }
      } on Exception catch (error) {
        if (context.mounted) {
          showOmniFeedback(
            context,
            failureToast(
              l10n,
              isZh ? '删除歌单失败' : 'Failed to delete playlist',
              error,
            ),
            severity: OmniFeedbackSeverity.error,
          );
        }
      }
    }

    final header = _CollectionDetailHeader(
      title: title,
      subtitle: subtitle,
      eyebrow: switch (selection) {
        AlbumMusicDeckCollection() || OnlineAlbumMusicDeckCollection() =>
          AppLocalizations.of(context).musicCollectionEyebrowAlbum,
        ArtistMusicDeckCollection() || OnlineArtistMusicDeckCollection() =>
          AppLocalizations.of(context).musicNavArtists,
        _ => AppLocalizations.of(context).musicCollectionEyebrowPlaylist,
      },
      detailSubtitle: () {
        final declaredCount = switch (selection) {
          OnlineMusicDeckCollection(:final playlist) => playlist.trackCount,
          LocalMusicDeckCollection(:final playlist) => playlist.trackCount,
          AlbumMusicDeckCollection(:final album) => album.trackCount,
          ArtistMusicDeckCollection(:final artist) => artist.trackCount,
          _ => 0,
        };
        final safeDeclared = declaredCount ?? 0;
        final displayCount =
            safeDeclared > items.length
                ? safeDeclared
                : (items.isNotEmpty ? items.length : safeDeclared);
        final countLabel = AppLocalizations.of(
          context,
        ).musicDeckTrackCount(displayCount);
        if (items.isEmpty) {
          return countLabel;
        }
        final totalDuration = Duration(
          seconds: items.fold<int>(
            0,
            (sum, item) => sum + (item.track.durationSeconds ?? 0),
          ),
        );
        return '$countLabel · ${_formatShortDuration(totalDuration)}';
      }(),
      imageUrl: imageUrl,
      source: source,
      onBack: onBack,
      onEdit:
          hosted && isTablet && localPlaylist != null
              ? () => unawaited(
                _showEditPlaylistDialog(context, ref, localPlaylist),
              )
              : null,
      onDelete:
          hosted && isTablet && localPlaylist != null
              ? () => unawaited(handleDeleteLocalPlaylist())
              : null,
      onPlay: items.isEmpty ? null : () => playAt(0),
      onShuffle:
          items.isEmpty
              ? null
              : () {
                final centerNotifier = ref.read(
                  musicCenterControllerProvider.notifier,
                );
                if (platformPlaylist != null) {
                  unawaited(() async {
                    final libraryNotifier = ref.read(
                      musicPlatformLibraryProvider.notifier,
                    );
                    final key =
                        '${platformPlaylist.platform}:${platformPlaylist.playlistId}';
                    while (ref
                            .read(musicPlatformLibraryProvider)
                            .asData
                            ?.value
                            .playlistTracks[key]
                            ?.hasMore ??
                        false) {
                      final before =
                          ref
                              .read(musicPlatformLibraryProvider)
                              .asData
                              ?.value
                              .playlistTracks[key]
                              ?.items
                              .length ??
                          0;
                      await libraryNotifier.loadMorePlaylistTracks(
                        platformPlaylist,
                      );
                      final after =
                          ref
                              .read(musicPlatformLibraryProvider)
                              .asData
                              ?.value
                              .playlistTracks[key]
                              ?.items
                              .length ??
                          0;
                      if (after <= before) {
                        break;
                      }
                    }
                    final loaded =
                        ref
                            .read(musicPlatformLibraryProvider)
                            .asData
                            ?.value
                            .playlistTracks[key]
                            ?.items;
                    final fullItems =
                        loaded != null && loaded.isNotEmpty
                            ? loaded
                                .map<MusicPlayableItem>(
                                  MusicPlayableItem.online,
                                )
                                .toList()
                            : List<MusicPlayableItem>.of(items);
                    fullItems.shuffle();
                    await centerNotifier.playItems(
                      fullItems,
                      startIndex: 0,
                      source: queueSource,
                    );
                  }());
                  if (hosted) {
                    context.push('/music/now-playing');
                  }
                  return;
                }
                if (center.detailPaging.hasMore) {
                  unawaited(() async {
                    final List<MusicTrack> complete = await switch (selection) {
                      LocalMusicDeckCollection() =>
                        centerNotifier.ensureCompletePlaylistTracks(),
                      AlbumMusicDeckCollection() =>
                        centerNotifier.ensureCompleteAlbumTracks(),
                      ArtistMusicDeckCollection() =>
                        centerNotifier.ensureCompleteArtistTracks(),
                      _ => Future.value(const <MusicTrack>[]),
                    };
                    final shuffled =
                        complete.isNotEmpty
                            ? complete
                                .map<MusicPlayableItem>(MusicPlayableItem.local)
                                .toList()
                            : List<MusicPlayableItem>.of(items);
                    shuffled.shuffle();
                    await centerNotifier.playItems(
                      shuffled,
                      startIndex: 0,
                      source: queueSource,
                    );
                  }());
                  if (hosted) {
                    context.push('/music/now-playing');
                  }
                  return;
                }
                final shuffled = List<MusicPlayableItem>.of(items)..shuffle();
                unawaited(
                  centerNotifier.playItems(
                    shuffled,
                    startIndex: 0,
                    source: queueSource,
                  ),
                );
                if (hosted) {
                  context.push('/music/now-playing');
                }
              },
      onEnqueue:
          items.isEmpty
              ? null
              : () {
                OmniHaptic.tap();
                final notifier = ref.read(
                  musicCenterControllerProvider.notifier,
                );
                for (final item in items) {
                  notifier.enqueue(item);
                }
                final zh = Localizations.localeOf(context).languageCode == 'zh';
                showOmniFeedback(
                  context,
                  zh
                      ? '已将 ${items.length} 首歌曲加入播放队列'
                      : 'Added ${items.length} tracks to queue',
                  severity: OmniFeedbackSeverity.success,
                );
              },
    );
    // 平板端已把「编辑/删除歌单」收进头卡 `···` 菜单，不再在宽屏底部拉出 1000px 通栏红框条。
    final deletePlaylistSliver =
        hosted && !isTablet && localPlaylist != null
            ? SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                child: OutlinedButton.icon(
                  onPressed: handleDeleteLocalPlaylist,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.env.statusDanger,
                    side: BorderSide(
                      color: context.env.statusDanger.withValues(alpha: 0.35),
                    ),
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: OmniIcon(
                    icon: OmniIcons.trash,
                    size: 16,
                    color: context.env.statusDanger,
                  ),
                  label: Text(isZh ? '删除歌单' : 'Delete playlist'),
                ),
              ),
            )
            : null;
    final moreAlbums =
        hosted && isTablet && currentSelection is AlbumMusicDeckCollection
            ? center.albums
                .where((a) => a.id != currentSelection.album.id)
                .take(4)
                .toList(growable: false)
            : const <MusicAlbum>[];
    final moreAlbumsSliver =
        moreAlbums.isNotEmpty
            ? SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _MusicSectionHeader(
                      eyebrow: isZh ? '曲库更多' : 'FROM YOUR LIBRARY',
                      title: isZh ? '更多专辑' : 'More albums',
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < 4; i++) ...[
                          if (i > 0) const SizedBox(width: 16),
                          Expanded(
                            child:
                                i < moreAlbums.length
                                    ? _TabletMoreAlbumTile(
                                      album: moreAlbums[i],
                                      onTap:
                                          () => onOpenCollection(
                                            AlbumMusicDeckCollection(
                                              moreAlbums[i],
                                            ),
                                          ),
                                    )
                                    : const SizedBox.shrink(),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            )
            : null;
    final hostedHeaderSlivers =
        hosted
            ? <Widget>[
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    header,
                    const SizedBox(height: 16),
                    if (selection case ArtistMusicDeckCollection(:final artist))
                      _ArtistAlbumsShelf(
                        artistId: artist.id,
                        onOpenAlbum:
                            (album) => onOpenCollection(
                              AlbumMusicDeckCollection(album),
                            ),
                      ),
                  ],
                ),
              ),
            ]
            : const <Widget>[];
    final trackList =
        loading && items.isEmpty
            ? (hosted
                ? CustomScrollView(
                  slivers: [
                    ...hostedHeaderSlivers,
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    ),
                    if (deletePlaylistSliver != null) deletePlaylistSliver,
                  ],
                )
                : const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: CircularProgressIndicator()),
                ))
            : (hosted && platformPlaylist != null && items.isEmpty)
            ? CustomScrollView(
              slivers: [
                ...hostedHeaderSlivers,
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 36),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        OmniIcon(
                          icon: OmniIcons.music,
                          size: 36,
                          color: context.env.inkMuted,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          l10n.musicNoTracks,
                          style: TextStyle(
                            color: context.env.ink,
                            fontSize: AppTypography.titleSmall,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isZh
                              ? '未能获取该在线歌单曲目，请检查平台登录状态或点击重试。'
                              : 'Unable to load tracks for this online playlist. Check your platform connection or retry.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: context.env.inkMuted,
                            fontSize: AppTypography.bodySmall,
                          ),
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed:
                              () => unawaited(
                                ref
                                    .read(musicPlatformLibraryProvider.notifier)
                                    .loadPlaylistTracks(
                                      platformPlaylist,
                                      forceRefresh: true,
                                    ),
                              ),
                          style: FilledButton.styleFrom(
                            backgroundColor: context.env.accent,
                            foregroundColor: context.env.onAccentDeep,
                          ),
                          child: Text(l10n.desktopRetry),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            )
            : MusicDeckTrackList(
              items: items,
              scrollable: true,
              allowMultiColumn: false,
              currentPlayableKey: center.currentItem?.playableKey,
              isPlaying: center.isPlaying,
              headerSlivers: hostedHeaderSlivers,
              footerSlivers: [
                if (moreAlbumsSliver != null) moreAlbumsSliver,
                if (deletePlaylistSliver != null) deletePlaylistSliver,
              ],
              onPlay: playAt,
              onReorder:
                  selection is LocalMusicDeckCollection
                      ? (oldIndex, newIndex) {
                        unawaited(() async {
                          try {
                            await ref
                                .read(musicCenterControllerProvider.notifier)
                                .reorderSelectedPlaylistTracks(
                                  oldIndex,
                                  newIndex,
                                );
                          } on Exception catch (error) {
                            if (!context.mounted) return;
                            showOmniFeedback(
                              context,
                              failureToast(
                                l10n,
                                l10n.musicDeckPlaylists,
                                error,
                              ),
                              severity: OmniFeedbackSeverity.error,
                            );
                          }
                        }());
                      }
                      : null,
              onMore:
                  hosted
                      ? (item) => unawaited(
                        showMusicHostedTrackActionsSheet(
                          context,
                          ref,
                          item: item,
                          center: center,
                          onSectionChanged: (_) {},
                          onOpenCollection: onOpenCollection,
                        ),
                      )
                      : null,
              onReachEnd: () {
                if (platformPlaylist != null) {
                  if (canLoadMorePlaylistTracks) {
                    unawaited(
                      ref
                          .read(musicPlatformLibraryProvider.notifier)
                          .loadMorePlaylistTracks(platformPlaylist),
                    );
                  }
                  return;
                }
                if (center.detailPaging.hasMore &&
                    !center.detailPaging.loadingMore) {
                  final notifier = ref.read(
                    musicCenterControllerProvider.notifier,
                  );
                  unawaited(switch (selection) {
                    LocalMusicDeckCollection() =>
                      notifier.loadMorePlaylistTracks(),
                    AlbumMusicDeckCollection() =>
                      notifier.loadMoreAlbumTracks(),
                    ArtistMusicDeckCollection() =>
                      notifier.loadMoreArtistTracks(),
                    _ => Future.value(),
                  });
                }
              },
              footer:
                  (playlistTracksLoadingMore || center.detailPaging.loadingMore)
                      ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                      : null,
              onToggleFavorite: _favoriteHandler(context, ref),
              onDelete:
                  selection is LocalMusicDeckCollection
                      ? _removeFromPlaylistHandler(context, ref)
                      : _deleteTrackHandler(context, ref),
              onEnqueue: _enqueueTrackHandler(context, ref),
              onAddToPlaylist: _addToPlaylistHandler(context, ref),
            );
    // 托管移动端复用 MusicDeckTrackList 的 Sliver 虚拟化与分页回调，消除 ListView 退化与分页断链。
    if (hosted) {
      return trackList;
    }
    return Column(
      children: [
        header,
        const SizedBox(height: 18),
        if (selection case ArtistMusicDeckCollection(:final artist))
          _ArtistAlbumsShelf(
            artistId: artist.id,
            onOpenAlbum:
                (album) => onOpenCollection(AlbumMusicDeckCollection(album)),
          ),
        Expanded(child: trackList),
      ],
    );
  }
}

Future<void> _confirmStartScan(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final confirmed =
      MobileShellScope.isHosted(context)
          ? await showMobileConfirmSheet(
            context,
            title: l10n.musicStartScan,
            message: l10n.musicScanConfirmMessage,
            confirmLabel: l10n.musicStartScan,
            cancelLabel: l10n.musicCancel,
          )
          : await showWorkstationDialog<bool>(
            context: context,
            builder:
                (dialogContext) => AlertDialog(
                  title: Text(l10n.musicStartScan),
                  content: Text(l10n.musicScanConfirmMessage),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                      child: Text(l10n.musicCancel),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.of(dialogContext).pop(true),
                      child: Text(l10n.musicStartScan),
                    ),
                  ],
                ),
          );
  if (confirmed != true || !context.mounted) {
    return;
  }
  await ref.read(musicScanJobControllerProvider.notifier).startScan();
}

Future<void> _confirmScrapeLibrary(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final confirmed =
      MobileShellScope.isHosted(context)
          ? await showMobileConfirmSheet(
            context,
            title: l10n.musicScrapeLibraryConfirmTitle,
            message: l10n.musicScrapeLibraryConfirmIncremental,
            confirmLabel: l10n.musicScrapeLibrary,
            cancelLabel: l10n.musicCancel,
          )
          : await showWorkstationDialog<bool>(
            context: context,
            builder:
                (dialogContext) => AlertDialog(
                  title: Text(l10n.musicScrapeLibraryConfirmTitle),
                  content: Text(l10n.musicScrapeLibraryConfirmIncremental),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                      child: Text(l10n.musicCancel),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.of(dialogContext).pop(true),
                      child: Text(l10n.musicScrapeLibrary),
                    ),
                  ],
                ),
          );
  if (confirmed != true || !context.mounted) {
    return;
  }
  try {
    await ref
        .read(musicCenterControllerProvider.notifier)
        .scrapeLibrary(force: false);
  } on Exception {
    // 命令层已把失败写入中心状态 errorMessage，由页面统一展示。
  }
}

/// 托管 Home（样例 MusicModule Home 段）：NOW PLAYING 卡 + 每日/收藏
/// 专辑轨 + 编号衬线续听行。
Widget _hostedHomeBody(
  BuildContext context,
  WidgetRef ref, {
  required AppLocalizations l10n,
  required MusicCenterState center,
  required List<MusicDeckCoverItem> covers,
  required List<MusicPlayableItem> recent,
  required Set<MusicPlatform> sources,
  required bool dailyVisible,
  required ValueChanged<MusicDeckSection> onSectionChanged,
  required ValueChanged<MusicDeckCollectionSelection> onOpenCollection,
  required ValueChanged<MusicDeckLibraryView> onLibraryViewChanged,
}) {
  final track = center.activeTrack;
  final player = ref.watch(musicAudioPlaybackProvider);
  final duration =
      track == null
          ? Duration.zero
          : Duration(seconds: track.durationSeconds ?? 0);
  final controller = ref.read(musicCenterControllerProvider.notifier);
  final vp = MediaQuery.sizeOf(context);
  final isTablet = ResponsiveBreakpoints.isTabletViewport(vp);
  final useBentoTop = isTablet && vp.width >= 960;
  final isZh = Localizations.localeOf(context).languageCode == 'zh';

  final queue = center.playbackItems;
  final currentKey = center.currentItem?.playableKey;
  final currentIdx =
      currentKey == null
          ? -1
          : queue.indexWhere((e) => e.playableKey == currentKey);
  final upcomingFromQueue =
      currentIdx >= 0 && currentIdx + 1 < queue.length
          ? queue.sublist(currentIdx + 1)
          : (currentIdx < 0 ? queue : const <MusicPlayableItem>[]);
  final upNextList = upcomingFromQueue.take(6).toList();

  Widget buildHeroWidget() {
    if (track == null && !isTablet) {
      return const SizedBox.shrink();
    }
    if (track == null) {
      return _HostedMusicNowHero(
        eyebrow: l10n.musicDeckLibraryReady,
        title: l10n.musicNotPlaying,
        subtitle: l10n.musicDeckLibrarySummary(
          center.tracks.length,
          center.albums.length,
        ),
        imageUrl: null,
        isPlaying: false,
        progress: 0,
        playTooltip: l10n.musicPlay,
        onTap: () => onSectionChanged(MusicDeckSection.library),
        onTogglePlay:
            center.tracks.isEmpty
                ? () => onSectionChanged(MusicDeckSection.library)
                : () {
                  OmniHaptic.tap();
                  unawaited(
                    controller.playItems(
                      center.tracks
                          .map(MusicPlayableItem.local)
                          .toList(growable: false),
                      startIndex: 0,
                    ),
                  );
                },
      );
    }
    return MusicThrottledPositionBuilder(
      player: player,
      builder:
          (context, position) => _HostedMusicNowHero(
            eyebrow:
                center.isPlaying
                    ? l10n.musicDeckNowPlaying
                    : (isZh ? '已暂停' : 'PAUSED'),
            title: track.title,
            subtitle:
                track.albumTitle.trim().isEmpty
                    ? track.artistName
                    : '${track.artistName} · ${track.albumTitle}',
            imageUrl: track.coverUrl,
            isPlaying: center.isPlaying,
            progress:
                duration.inMilliseconds > 0
                    ? (position.inMilliseconds / duration.inMilliseconds).clamp(
                      0.0,
                      1.0,
                    )
                    : 0,
            playTooltip: center.isPlaying ? l10n.musicPause : l10n.musicPlay,
            onTap: () => context.push('/music/now-playing'),
            onTogglePlay: () {
              OmniHaptic.tap();
              unawaited(controller.togglePlayback());
            },
            onPrevious:
                isTablet
                    ? () {
                      OmniHaptic.tap();
                      unawaited(controller.previousTrack());
                    }
                    : null,
            onNext:
                isTablet
                    ? () {
                      OmniHaptic.tap();
                      unawaited(controller.nextTrack());
                    }
                    : null,
          ),
    );
  }

  Widget? bentoUpNextPanel;
  if (useBentoTop) {
    final accent = ref.watch(
      desktopAppearanceProvider.select((value) => value.accent),
    );
    final tb = TabletV2Tokens.of(context, accent: accent);
    final sideItems =
        upNextList.isNotEmpty
            ? upNextList.take(3).toList()
            : recent.take(3).toList();
    final sideIsQueue = upNextList.isNotEmpty;
    const panelRadius = BorderRadius.all(Radius.circular(20));
    final panelBody = Container(
      height: (vp.width * 0.24).clamp(210.0, 256.0),
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 12),
      decoration: tb.panelDecoration(borderRadius: panelRadius, dense: true),
      child: TabletSurfaceContext(
        onCardSurface: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    sideIsQueue ? l10n.musicHomeUpNext : l10n.musicHistoryTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tb.panelInk,
                      fontSize: AppTypography.titleSmall,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap:
                      sideIsQueue
                          ? () => unawaited(showMusicDeckQueue(context))
                          : () => unawaited(context.push('/music/history')),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    child: Text(
                      sideIsQueue
                          ? l10n.musicQueueTitle
                          : l10n.musicViewAllSimple,
                      style: TextStyle(
                        color: tb.accText,
                        fontSize: AppTypography.labelSmall,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child:
                  sideItems.isEmpty
                      ? Center(
                        child: Text(
                          l10n.musicDeckRecentEmpty,
                          style: TextStyle(
                            color: tb.panelMuted,
                            fontSize: AppTypography.bodySmall,
                          ),
                        ),
                      )
                      : ListView.separated(
                        padding: EdgeInsets.zero,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: sideItems.length,
                        separatorBuilder:
                            (_, _) => Divider(height: 1, color: tb.line),
                        itemBuilder: (ctx, i) {
                          final item = sideItems[i];
                          return InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () {
                              if (sideIsQueue) {
                                final qIdx = queue.indexWhere(
                                  (e) => e.playableKey == item.playableKey,
                                );
                                if (qIdx >= 0) {
                                  controller.playQueueIndex(qIdx);
                                  unawaited(context.push('/music/now-playing'));
                                  return;
                                }
                              }
                              controller.playItems(sideItems, startIndex: i);
                              unawaited(context.push('/music/now-playing'));
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 7,
                                horizontal: 4,
                              ),
                              child: Row(
                                children: [
                                  SizedBox.square(
                                    dimension: 40,
                                    child: MusicDeckArtwork(
                                      title: item.track.title,
                                      imageUrl:
                                          item.track.listCoverUrl ??
                                          item.track.coverUrl,
                                      borderRadius: 9,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          item.track.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: tb.panelInk,
                                            fontSize: AppTypography.bodySmall,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          item.track.artistName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: tb.panelMuted,
                                            fontSize: AppTypography.labelMicro,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _formatShortDuration(
                                      Duration(
                                        seconds:
                                            item.track.durationSeconds ?? 0,
                                      ),
                                    ),
                                    style: TextStyle(
                                      color: tb.panelMuted,
                                      fontSize: AppTypography.labelMicro,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
            ),
          ],
        ),
      ),
    );
    bentoUpNextPanel = ClipRRect(
      borderRadius: panelRadius,
      child:
          tb.isSolid || LowPerfScope.disablesBlur(context)
              ? panelBody
              : MobileEnvBlur(
                sigma: tb.blurSigma,
                saturation: tb.blurSaturation,
                child: panelBody,
              ),
    );
  }

  return SingleChildScrollView(
    padding: const EdgeInsets.only(bottom: 96),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (useBentoTop && bentoUpNextPanel != null)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 13, child: buildHeroWidget()),
              const SizedBox(width: 16),
              Expanded(flex: 9, child: bentoUpNextPanel),
            ],
          )
        else
          buildHeroWidget(),
        if (dailyVisible) ...[
          const SizedBox(height: 24),
          // 每日推荐用在线平台的推荐结果；没有推荐时才整栏隐藏。
          _DailyRecommendationSection(
            recommendation: ref.watch(musicDailyRecommendationProvider),
            onOpenCollection: onOpenCollection,
          ),
        ],
        const SizedBox(height: 24),
        _MusicSectionHeader(
          eyebrow: l10n.musicDeckYourCollections,
          title: l10n.musicNavPlaylists,
          action: _MusicSectionAction(
            label: l10n.musicViewAllSimple,
            onTap: () => onSectionChanged(MusicDeckSection.playlists),
          ),
        ),
        const SizedBox(height: 12),
        SampleRail(
          height: isTablet ? 224.0 : 196.0,
          children: [
            _MusicNewPlaylistCard(
              onTap: () => _showCreatePlaylistDialog(context, ref),
            ),
            for (final cover in covers)
              _MusicAlbumRailCard(
                key: ValueKey<String>('home-playlist-${cover.id}'),
                imageUrl: cover.imageUrl,
                title: cover.title,
                subtitle: cover.subtitle,
                onTap: cover.onTap,
              ),
          ],
        ),
        const SizedBox(height: 24),
        _MusicSectionHeader(
          eyebrow: l10n.musicHomeMadeForThisMoment,
          title: l10n.musicNavAlbums,
          action: _MusicSectionAction(
            label: l10n.musicViewAllSimple,
            onTap: () {
              onLibraryViewChanged(MusicDeckLibraryView.albums);
              onSectionChanged(MusicDeckSection.library);
            },
          ),
        ),
        const SizedBox(height: 12),
        if (center.albums.isEmpty)
          _InlineEmpty(message: l10n.musicNoAlbums)
        else
          SampleRail(
            height: isTablet ? 224.0 : 196.0,
            children: [
              for (final album in center.albums.take(8))
                _MusicAlbumRailCard(
                  key: ValueKey<String>('home-album-${album.id}'),
                  imageUrl: album.listCoverUrl ?? album.coverUrl,
                  title: album.title,
                  subtitle: '${album.artistName} · ${album.trackCount}',
                  onTap:
                      () => onOpenCollection(AlbumMusicDeckCollection(album)),
                ),
            ],
          ),
        const SizedBox(height: 26),
        Builder(
          builder: (context) {
            final queue = center.playbackItems;
            final currentKey = center.currentItem?.playableKey;
            final currentIdx =
                currentKey == null
                    ? -1
                    : queue.indexWhere((e) => e.playableKey == currentKey);
            final upcomingFromQueue =
                currentIdx >= 0 && currentIdx + 1 < queue.length
                    ? queue.sublist(currentIdx + 1)
                    : (currentIdx < 0 ? queue : const <MusicPlayableItem>[]);
            final useQueue = upcomingFromQueue.isNotEmpty;
            final upNextList =
                useQueue
                    ? upcomingFromQueue.take(6).toList()
                    : const <MusicPlayableItem>[];
            final vp = MediaQuery.sizeOf(context);
            final isTablet = ResponsiveBreakpoints.isTabletViewport(vp);
            final isLandscapeTablet = isTablet && vp.width > vp.height;
            final accent = ref.watch(
              desktopAppearanceProvider.select((value) => value.accent),
            );
            final tb =
                isTablet ? TabletV2Tokens.of(context, accent: accent) : null;
            final isZh = Localizations.localeOf(context).languageCode == 'zh';

            Widget buildTrackCard(
              List<MusicPlayableItem> list, {
              required bool fromQueue,
            }) {
              final rows = <Widget>[
                for (final (index, item) in list.indexed)
                  _MusicUpNextRow(
                    key: ValueKey<String>(
                      '${fromQueue ? 'up-next' : 'recent-home'}-${item.playableKey}-$index',
                    ),
                    title: item.track.title,
                    subtitle:
                        item.track.albumTitle.trim().isEmpty
                            ? item.track.artistName
                            : '${item.track.artistName} · ${item.track.albumTitle}',
                    imageUrl: item.track.listCoverUrl ?? item.track.coverUrl,
                    duration: _formatShortDuration(
                      Duration(seconds: item.track.durationSeconds ?? 0),
                    ),
                    isCurrent:
                        item.playableKey == center.currentItem?.playableKey,
                    isPlaying: center.isPlaying,
                    favorite: item.track.favorite,
                    onToggleFavorite:
                        item.ref is LocalMusicRef
                            ? () =>
                                unawaited(controller.toggleFavorite(item.track))
                            : null,
                    onTap: () {
                      if (fromQueue) {
                        final targetQueueIndex = queue.indexWhere(
                          (e) => e.playableKey == item.playableKey,
                        );
                        if (targetQueueIndex >= 0) {
                          controller.playQueueIndex(targetQueueIndex);
                          unawaited(context.push('/music/now-playing'));
                          return;
                        }
                      }
                      controller.playItems(list, startIndex: index);
                      unawaited(context.push('/music/now-playing'));
                    },
                    onMore:
                        () => unawaited(
                          showMusicHostedTrackActionsSheet(
                            context,
                            ref,
                            item: item,
                            center: center,
                            onSectionChanged: onSectionChanged,
                            onOpenCollection: onOpenCollection,
                          ),
                        ),
                  ),
              ];
              final Widget rowsBody;
              if (isLandscapeTablet && rows.length > 1) {
                rowsBody = Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < rows.length; i += 2)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: rows[i]),
                          const SizedBox(width: 24),
                          Expanded(
                            child:
                                i + 1 < rows.length
                                    ? rows[i + 1]
                                    : const SizedBox.shrink(),
                          ),
                        ],
                      ),
                  ],
                );
              } else {
                rowsBody = Column(
                  mainAxisSize: MainAxisSize.min,
                  children: rows,
                );
              }
              if (tb != null) {
                const radius = BorderRadius.all(Radius.circular(20));
                final card = Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: tb.panelDecoration(
                    borderRadius: radius,
                    dense: true,
                  ),
                  child: rowsBody,
                );
                return ClipRRect(
                  borderRadius: radius,
                  child:
                      tb.isSolid || LowPerfScope.disablesBlur(context)
                          ? card
                          : MobileEnvBlur(
                            sigma: tb.blurSigma,
                            saturation: tb.blurSaturation,
                            child: card,
                          ),
                );
              }
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: context.env.surfaceTint,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: context.env.line09),
                ),
                child: rowsBody,
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (upNextList.isNotEmpty && !useBentoTop) ...[
                  _MusicSectionHeader(
                    eyebrow: l10n.musicHomeFromYourQueue,
                    title: l10n.musicHomeUpNext,
                    action: _MusicSectionAction(
                      label: l10n.musicQueueTitle,
                      onTap: () => unawaited(showMusicDeckQueue(context)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  buildTrackCard(upNextList, fromQueue: true),
                  const SizedBox(height: 26),
                ],
                _MusicSectionHeader(
                  eyebrow: isZh ? '最近听过' : 'RECENTLY PLAYED',
                  title: l10n.musicHistoryTitle,
                  action: _MusicSectionAction(
                    label: isZh ? '全部历史' : l10n.musicHistoryViewAll,
                    onTap: () => unawaited(context.push('/music/history')),
                  ),
                ),
                const SizedBox(height: 10),
                if (recent.isEmpty)
                  _InlineEmpty(message: l10n.musicHistoryEmpty)
                else
                  buildTrackCard(recent.take(6).toList(), fromQueue: false),
              ],
            );
          },
        ),
      ],
    ),
  );
}

/// 对齐原型 `music.css:20` `saturate(1.3)` 的 Rec.709 色彩饱和度矩阵。
const List<double> _hostedNowHeroSaturateMatrix = <double>[
  1.23622,
  -0.21456,
  -0.02166,
  0,
  0,
  -0.06378,
  1.08544,
  -0.02166,
  0,
  0,
  -0.06378,
  -0.21456,
  1.27834,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
];

/// 托管音乐主页顶部「正在播放」模糊专辑 hero 卡（对齐原型 `.mu-now`）。
class _HostedMusicNowHero extends ConsumerWidget {
  const _HostedMusicNowHero({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.isPlaying,
    required this.progress,
    required this.playTooltip,
    required this.onTap,
    required this.onTogglePlay,
    this.onPrevious,
    this.onNext,
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final String? imageUrl;
  final bool isPlaying;
  final double progress;
  final String playTooltip;
  final VoidCallback onTap;
  final VoidCallback onTogglePlay;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final env = context.env;
    final appearanceAccent = ref.watch(
      desktopAppearanceProvider.select((value) => value.accent),
    );
    final photo = applyMobileEnvAccent(MobileEnvPalette.dark, appearanceAccent);
    final isLight = env.brightness == Brightness.light;
    final vp = MediaQuery.sizeOf(context);
    final isTablet = ResponsiveBreakpoints.isTabletViewport(vp);
    final tb =
        isTablet ? TabletV2Tokens.of(context, accent: appearanceAccent) : null;
    final cardRadius = isTablet ? 20.0 : 26.0;
    // 平板对齐原型 tablet-v2.css:1607 `clamp(210px, 24vw, 256px)`；手机收紧至 132dp。
    final cardHeight = isTablet ? (vp.width * 0.24).clamp(210.0, 256.0) : 132.0;
    final artDim = isTablet ? (vp.width * 0.15).clamp(120.0, 160.0) : 76.0;
    final artRadius = isTablet ? 14.0 : 18.0;
    final sidePad = isTablet ? (vp.width * 0.034).clamp(26.0, 44.0) : 16.0;
    final bottomPad = isTablet ? (vp.width * 0.03).clamp(24.0, 36.0) : 0.0;
    final contentGap = isTablet ? (vp.width * 0.03).clamp(20.0, 32.0) : 14.0;
    final heroTitleSize =
        isTablet ? (vp.width * 0.036).clamp(30.0, 44.0) : 26.0;
    final playDim = isTablet ? 56.0 : 52.0;
    final stageBtnBg =
        tb?.isSolid == true
            ? TabletV2Tokens.stageSolidGlassFill
            : TabletV2Tokens.stageGlassBtnBg;
    final stageBtnBorder =
        tb?.isSolid == true
            ? TabletV2Tokens.stageSolidGlassBorder
            : TabletV2Tokens.stageGlassBtnBorder;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(cardRadius),
        boxShadow: [
          BoxShadow(
            color:
                isLight ? env.heroGlow : Colors.black.withValues(alpha: 0.30),
            blurRadius: isLight ? 40 : 44,
            spreadRadius: isLight ? -20 : 0,
            offset: const Offset(0, 20),
          ),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(cardRadius),
        border: Border.all(
          color:
              tb?.isSolid == true
                  ? TabletV2Tokens.stageSolidGlassBorder
                  : TabletV2Tokens.stageChipBorder,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(cardRadius),
        child: Material(
          color: photo.stage,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: cardHeight,
              child: Stack(
                children: [
                  // 对齐原型 `music.css:20` `.mu-now-bg`：四边溢出 20dp 防止 blur 边角衰暗，
                  // 叠加 1.3x 饱和度保留封面色温氛围。
                  if (imageUrl != null && imageUrl!.isNotEmpty)
                    Positioned(
                      left: -20,
                      right: -20,
                      top: -20,
                      bottom: -20,
                      child: ImageFiltered(
                        imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                        child: ColorFiltered(
                          colorFilter: const ColorFilter.matrix(
                            _hostedNowHeroSaturateMatrix,
                          ),
                          child: MusicDeckArtwork(
                            title: title,
                            imageUrl: imageUrl,
                            borderRadius: 0,
                            darkFallback: true,
                          ),
                        ),
                      ),
                    ),
                  // 对齐原型 `media.css:5` / `light.css:63` `.mx-scrim.strong`：
                  // 下重上透四段纵向压暗，保证上方模糊色彩透出、下方文字清晰。
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          stops:
                              isLight
                                  ? const [0.0, 0.45, 0.78, 1.0]
                                  : const [0.0, 0.42, 0.78, 1.0],
                          colors:
                              isLight
                                  ? [
                                    photo.stage.withValues(alpha: 0.80),
                                    photo.stage.withValues(alpha: 0.35),
                                    photo.stage.withValues(alpha: 0.0),
                                    photo.stage.withValues(alpha: 0.0),
                                  ]
                                  : [
                                    photo.stage.withValues(alpha: 0.94),
                                    photo.stage.withValues(alpha: 0.55),
                                    photo.stage.withValues(alpha: 0.08),
                                    photo.stage.withValues(alpha: 0.28),
                                  ],
                        ),
                      ),
                    ),
                  ),
                  // 手机端垂直居中、平板锚定底部留出封面氛围呼吸区（对齐 tablet.css:164-170）。
                  Positioned(
                    left: sidePad,
                    right: sidePad,
                    top: isTablet ? null : 0,
                    bottom: bottomPad,
                    child: Align(
                      alignment: Alignment.center,
                      child: Row(
                        children: [
                          DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(artRadius),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.40),
                                  blurRadius: 24,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: SizedBox.square(
                              dimension: artDim,
                              child: MusicDeckArtwork(
                                title: title,
                                imageUrl: imageUrl,
                                borderRadius: artRadius,
                                darkFallback: true,
                              ),
                            ),
                          ),
                          SizedBox(width: contentGap),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  eyebrow.toUpperCase(),
                                  style: TextStyle(
                                    color: tb?.btnAccent ?? photo.accent,
                                    fontSize: AppTypography.labelMicro,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.4,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: photo.ink,
                                    fontFamily: AppTypography.serifFamily,
                                    fontFamilyFallback:
                                        AppTypography.serifFamilyFallback,
                                    fontSize: heroTitleSize,
                                    height: 1.02,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: photo.inkMuted,
                                    fontSize:
                                        isTablet
                                            ? AppTypography.titleSmall
                                            : AppTypography.bodySmall,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (onPrevious != null) ...[
                                GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: onPrevious,
                                  child: Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: stageBtnBg,
                                      shape: BoxShape.circle,
                                      border: Border.all(color: stageBtnBorder),
                                    ),
                                    alignment: Alignment.center,
                                    child: Icon(
                                      Icons.skip_previous_rounded,
                                      size: 20,
                                      color: TabletV2Tokens.stageSolidGlassInk,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              Tooltip(
                                message: playTooltip,
                                child: Semantics(
                                  button: true,
                                  label: playTooltip,
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: onTogglePlay,
                                    child: Container(
                                      width: playDim,
                                      height: playDim,
                                      decoration: BoxDecoration(
                                        color:
                                            tb?.btnAccent ??
                                            MusicChromeColors.nowHeroButtonFill,
                                        shape: BoxShape.circle,
                                      ),
                                      alignment: Alignment.center,
                                      child: OmniIcon(
                                        icon:
                                            isPlaying
                                                ? OmniIcons.pause
                                                : OmniIcons.play,
                                        size: isTablet ? 22 : 22,
                                        filled: true,
                                        color:
                                            tb?.btnAccentInk ??
                                            MusicChromeColors.nowHeroButtonInk,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (onNext != null) ...[
                                const SizedBox(width: 8),
                                GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: onNext,
                                  child: Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: stageBtnBg,
                                      shape: BoxShape.circle,
                                      border: Border.all(color: stageBtnBorder),
                                    ),
                                    alignment: Alignment.center,
                                    child: Icon(
                                      Icons.skip_next_rounded,
                                      size: 20,
                                      color: TabletV2Tokens.stageSolidGlassInk,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 3,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        // polarity-stable
                        color: Colors.white.withValues(alpha: 0.26),
                      ),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: progress.clamp(0.0, 1.0),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: tb?.progAccent ?? photo.accent,
                            ),
                          ),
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

String _formatShortDuration(Duration d) {
  final m = d.inMinutes;
  final sec = d.inSeconds % 60;
  return '$m:${sec.toString().padLeft(2, '0')}';
}
