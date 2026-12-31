part of 'desktop_now_playing_page.dart';

class _SidePanel extends ConsumerWidget {
  const _SidePanel({
    required this.track,
    required this.title,
    required this.artist,
    required this.album,
    this.compactArtUrl,
    this.compactArtSize = 58.0,
    required this.duration,
    required this.format,
    required this.bitrate,
    required this.sampleRate,
    required this.fileSize,
    required this.favorite,
    required this.hasTranslation,
    required this.position,
    required this.positionStream,
    required this.playbackSpeed,
    required this.playing,
    required this.hueColor,
    required this.tab,
    required this.onTab,
    required this.showTranslation,
    required this.onToggleFavorite,
    required this.onToggleTranslation,
    required this.onSeek,
    required this.queue,
    required this.currentKey,
    required this.onPickQueue,
    required this.onBrowseMusic,
    required this.onEdit,
    this.onMatchOnline,
  });

  final MusicTrack track;
  final String title;
  final String artist;
  final String album;
  final String? compactArtUrl;
  final double compactArtSize;
  final Duration duration;
  final String? format;
  final int? bitrate;
  final int? sampleRate;
  final int? fileSize;
  final bool favorite;
  final bool hasTranslation;
  final Duration position;
  final Stream<Duration> positionStream;
  final double playbackSpeed;
  final bool playing;
  final Color hueColor;
  final int tab;
  final ValueChanged<int> onTab;
  final bool showTranslation;
  final VoidCallback onToggleFavorite;
  final VoidCallback onToggleTranslation;
  final ValueChanged<Duration> onSeek;
  final List<MusicPlayableItem> queue;
  final String? currentKey;
  final ValueChanged<int> onPickQueue;
  final VoidCallback onBrowseMusic;
  final VoidCallback onEdit;
  final VoidCallback? onMatchOnline;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final style = ref.watch(desktopNpStyleProvider);
    final timedLyrics = track.lyricLines;
    final plainLyrics =
        timedLyrics.isEmpty
            ? _plainLyricLines(track.lyricsRaw)
            : const <String>[];
    final activeColor = style.effectiveFillPaint(hueColor).primaryColor;
    final metaParts = <String>[
      if (artist.isNotEmpty) artist,
      if (album.isNotEmpty) album,
      if (duration > Duration.zero) formatDesktopClock(duration),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (compactArtUrl != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(
                  compactArtSize >= 76 ? 12 : 10,
                ),
                child: SizedBox(
                  width: compactArtSize,
                  height: compactArtSize,
                  child: DesktopCover(
                    url: compactArtUrl!.isEmpty ? null : compactArtUrl,
                    kind: DesktopCoverKind.music,
                    fallbackIcon: DesktopIcons.music,
                    cacheKey: 'desktop-np-compact-${track.id}',
                    cacheWidth: 168,
                    cacheHeight: 168,
                    iconSize: compactArtSize >= 76 ? 26 : 22,
                  ),
                ),
              ),
              const SizedBox(width: 16),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.npTrackTitle(
                            Colors.white,
                            MediaQuery.sizeOf(context).width,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      DesktopIconButton(
                        key: const ValueKey('desktop-np-favorite'),
                        icon:
                            favorite
                                ? DesktopIcons.heartFilled
                                : DesktopIcons.heart,
                        size: 36,
                        iconSize: 18,
                        color:
                            favorite
                                ? DesktopPalette.likedImmersive
                                : Colors.white.withValues(alpha: 0.72),
                        tooltip: l10n.desktopFavorite,
                        onPressed: onToggleFavorite,
                      ),
                    ],
                  ),
                  if (metaParts.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      metaParts.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.dense(
                        Colors.white.withValues(alpha: 0.68),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        // 分段栏与音质切换徽章同排齐平（12px 独立间隔，避免音质独占一行），
        // 右端就近放置歌词专属控件（译文切换、歌词编辑），切换队列/关于时自动收起。
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 8,
              children: [
                DesktopSeg<int>(
                  options: const [0, 1, 2],
                  value: tab,
                  labelOf:
                      (value) => switch (value) {
                        0 => l10n.musicNowPlayingLyrics,
                        1 => l10n.musicQueueTitle,
                        _ => l10n.musicNowPlayingAbout,
                      },
                  small: true,
                  onChanged: onTab,
                ),
                const DesktopMusicQualityBadge(onStage: true),
              ],
            ),
            if (tab == 0)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasTranslation || timedLyrics.isNotEmpty) ...[
                    _TranslationToggleChip(
                      active: hasTranslation && showTranslation,
                      enabled: hasTranslation,
                      accent: skin.accent,
                      onTap: hasTranslation ? onToggleTranslation : null,
                    ),
                    const SizedBox(width: 6),
                  ],
                  if (onMatchOnline != null) ...[
                    DesktopIconButton(
                      key: const ValueKey('desktop-np-match-online'),
                      icon: DesktopIcons.sparkle,
                      size: 30,
                      iconSize: 15,
                      color: Colors.white.withValues(alpha: 0.72),
                      tooltip: l10n.musicScrapeMatch,
                      onPressed: onMatchOnline,
                    ),
                    const SizedBox(width: 4),
                  ],
                  DesktopIconButton(
                    key: const ValueKey('desktop-np-edit-lyrics'),
                    icon: DesktopIcons.edit,
                    size: 30,
                    iconSize: 15,
                    color: Colors.white.withValues(alpha: 0.72),
                    tooltip: l10n.musicEditDetailsLyrics,
                    onPressed: onEdit,
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 12),
        Expanded(
          child:
              tab == 0
                  ? DesktopNowPlayingLyrics(
                    lines: timedLyrics,
                    plainLines: plainLyrics,
                    position: position,
                    positionStream: positionStream,
                    playbackSpeed: playbackSpeed,
                    duration: duration,
                    playing: playing,
                    style: style,
                    hueColor: hueColor,
                    showTranslation: showTranslation,
                    onSeek: onSeek,
                    onEdit: onEdit,
                  )
                  : tab == 1
                  ? (queue.isEmpty
                      ? Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 320),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                DesktopIcons.queue,
                                size: 32,
                                color: Colors.white.withValues(alpha: 0.35),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                l10n.musicQueueEmpty,
                                textAlign: TextAlign.center,
                                style: DesktopType.medium(
                                  Colors.white.withValues(alpha: 0.78),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                l10n.desktopMusicQueueEmptyHint,
                                textAlign: TextAlign.center,
                                style: DesktopType.dense(
                                  Colors.white.withValues(alpha: 0.5),
                                ),
                              ),
                              const SizedBox(height: 16),
                              DesktopButton(
                                key: const ValueKey('desktop-np-queue-browse'),
                                label: l10n.desktopMusicBrowseMusic,
                                icon: DesktopIcons.music,
                                variant: DesktopButtonVariant.glass,
                                foregroundOverride: Colors.white,
                                onPressed: onBrowseMusic,
                              ),
                            ],
                          ),
                        ),
                      )
                      : _NowPlayingQueueList(
                        queue: queue,
                        currentKey: currentKey,
                        playing: playing,
                        accentColor: skin.accent,
                        onPickQueue: onPickQueue,
                        onReorderQueue:
                            (oldIndex, newIndex) => ref
                                .read(musicCenterControllerProvider.notifier)
                                .reorderQueue(oldIndex, newIndex),
                      ))
                  : _NowPlayingAbout(
                    playing: playing,
                    color: activeColor,
                    artist: artist,
                    album: album,
                    duration: duration,
                    format: format,
                    bitrate: bitrate,
                    sampleRate: sampleRate,
                    fileSize: fileSize,
                    onEdit: onEdit,
                    onMatchOnline: onMatchOnline,
                  ),
        ),
      ],
    );
  }
}

/// 正在播放队列列表：切入时自动滚中当前曲目，左侧展示 1-based 序号与三柱动态均衡器。
class _NowPlayingQueueList extends StatefulWidget {
  const _NowPlayingQueueList({
    required this.queue,
    required this.currentKey,
    required this.playing,
    required this.accentColor,
    required this.onPickQueue,
    required this.onReorderQueue,
  });

  final List<MusicPlayableItem> queue;
  final String? currentKey;
  final bool playing;
  final Color accentColor;
  final ValueChanged<int> onPickQueue;
  final void Function(int oldIndex, int newIndex) onReorderQueue;

  @override
  State<_NowPlayingQueueList> createState() => _NowPlayingQueueListState();
}

class _NowPlayingQueueListState extends State<_NowPlayingQueueList> {
  static const double _itemExtent = 66.0;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToCurrent(animate: false);
    });
  }

  @override
  void didUpdateWidget(_NowPlayingQueueList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentKey != widget.currentKey ||
        oldWidget.queue.length != widget.queue.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToCurrent(animate: true);
      });
    }
  }

  void _scrollToCurrent({required bool animate}) {
    if (!mounted ||
        !_scrollController.hasClients ||
        widget.currentKey == null) {
      return;
    }
    final activeIndex = widget.queue.indexWhere(
      (entry) => entry.playableKey == widget.currentKey,
    );
    if (activeIndex < 0) return;
    final position = _scrollController.position;
    final viewport = position.viewportDimension;
    final rawTarget =
        activeIndex * _itemExtent - (viewport / 2) + (_itemExtent / 2);
    final target = rawTarget.clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!animate || reduceMotion) {
      _scrollController.jumpTo(target);
    } else {
      unawaited(
        _scrollController.animateTo(
          target,
          duration: MotionToken.reduced(context, DesktopMotion.fast),
          curve: DesktopMotion.ease,
        ),
      );
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ReorderableListView.builder(
      scrollController: _scrollController,
      itemExtent: _itemExtent,
      buildDefaultDragHandles: false,
      onReorderItem: (oldIndex, adjustedIndex) {
        final rawNewIndex =
            adjustedIndex > oldIndex ? adjustedIndex + 1 : adjustedIndex;
        widget.onReorderQueue(oldIndex, rawNewIndex);
      },
      proxyDecorator:
          (child, index, animation) => Material(
            type: MaterialType.transparency,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(DesktopMetrics.radiusSmall),
                border: Border.all(
                  color: widget.accentColor.withValues(alpha: 0.45),
                ),
              ),
              child: child,
            ),
          ),
      itemCount: widget.queue.length,
      itemBuilder: (context, index) {
        final item = widget.queue[index];
        final active = item.playableKey == widget.currentKey;
        return GestureDetector(
          key: ValueKey('np-queue-${item.playableKey}-$index'),
          onTap: () => widget.onPickQueue(index),
          behavior: HitTestBehavior.opaque,
          child: Container(
            margin: const EdgeInsets.only(bottom: 4),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              color:
                  active
                      ? Colors.white.withValues(alpha: 0.1)
                      : Colors.transparent,
              borderRadius: BorderRadius.circular(DesktopMetrics.radiusSmall),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 24,
                  child: Center(
                    child:
                        active
                            ? _QueueEqualizer(
                              color: widget.accentColor,
                              playing: widget.playing,
                            )
                            : Text(
                              '${index + 1}',
                              style: DesktopType.numeric(
                                Colors.white.withValues(alpha: 0.62),
                              ),
                            ),
                  ),
                ),
                const SizedBox(width: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(7),
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: DesktopCover(
                      url: item.track.coverUrl,
                      kind: DesktopCoverKind.music,
                      fallbackIcon: DesktopIcons.music,
                      iconSize: 18,
                      borderRadius: BorderRadius.circular(7),
                      cacheWidth: 96,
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
                        item.track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.dense(
                          active
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.88),
                        ),
                      ),
                      Text(
                        item.track.artistName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.micro(
                          Colors.white.withValues(alpha: 0.68),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  _queueDuration(item.track.durationSeconds),
                  style: DesktopType.numeric(
                    Colors.white.withValues(alpha: 0.45),
                  ),
                ),
                const SizedBox(width: 8),
                ReorderableDragStartListener(
                  index: index,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.grab,
                    child: Tooltip(
                      message: l10n.musicQueueReorderHint,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 6,
                        ),
                        child: Icon(
                          DesktopIcons.list,
                          size: 15,
                          color: Colors.white.withValues(alpha: 0.36),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 队列当前曲目的三柱动态均衡器。
class _QueueEqualizer extends StatefulWidget {
  const _QueueEqualizer({required this.color, required this.playing});

  final Color color;
  final bool playing;

  @override
  State<_QueueEqualizer> createState() => _QueueEqualizerState();
}

class _QueueEqualizerState extends State<_QueueEqualizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: MotionToken.resolveForPlatform(DesktopMotion.equalizerPulse),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_QueueEqualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.playing && !reduceMotion) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else if (_controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 14,
      height: 14,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final phase = _controller.value * 2 * math.pi;
          const offsets = [0.0, 2.1, 4.2];
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < 3; i++)
                Container(
                  width: 3,
                  height:
                      widget.playing
                          ? 4.0 +
                              10.0 * (0.5 + 0.5 * math.sin(phase + offsets[i]))
                          : 4.0 + i * 2.0,
                  decoration: BoxDecoration(
                    color: widget.color,
                    borderRadius: BorderRadius.circular(1.5),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _NowPlayingAbout extends StatelessWidget {
  const _NowPlayingAbout({
    required this.playing,
    required this.color,
    required this.artist,
    required this.album,
    required this.duration,
    required this.format,
    required this.bitrate,
    required this.sampleRate,
    required this.fileSize,
    required this.onEdit,
    this.onMatchOnline,
  });

  final bool playing;
  final Color color;
  final String artist;
  final String album;
  final Duration duration;
  final String? format;
  final int? bitrate;
  final int? sampleRate;
  final int? fileSize;
  final VoidCallback onEdit;
  final VoidCallback? onMatchOnline;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rows = <MapEntry<String, String>>[
      MapEntry(l10n.musicFieldArtist, artist),
      MapEntry(l10n.musicFieldAlbum, album),
      MapEntry(l10n.musicFieldDuration, formatDesktopClock(duration)),
      MapEntry(l10n.musicFieldFormat, format?.toUpperCase() ?? '—'),
      MapEntry(l10n.musicFieldBitrate, bitrate == null ? '—' : '$bitrate kbps'),
      MapEntry(
        l10n.musicFieldSampleRate,
        sampleRate == null
            ? '—'
            : '${(sampleRate! / 1000).toStringAsFixed(1)} kHz',
      ),
      MapEntry(
        l10n.musicFieldFileSize,
        fileSize == null ? '—' : formatFileSize(fileSize!),
      ),
    ];
    final skin = DesktopSkin.of(context);
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            if (onMatchOnline != null)
              DesktopButton(
                label: l10n.musicScrapeMatch,
                icon: DesktopIcons.sparkle,
                variant: DesktopButtonVariant.glass,
                foregroundOverride: Colors.white,
                onPressed: onMatchOnline,
              ),
            DesktopButton(
              label: l10n.musicEditDetailsLyrics,
              icon: DesktopIcons.edit,
              variant: DesktopButtonVariant.glass,
              foregroundOverride: Colors.white,
              onPressed: onEdit,
            ),
          ],
        ),
        const SizedBox(height: 18),
        for (var index = 0; index < rows.length; index++) ...[
          if (index > 0)
            Container(height: 1, color: Colors.white.withValues(alpha: 0.10)),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 4,
                  child: Text(
                    rows[index].key,
                    style: DesktopType.caption(
                      Colors.white.withValues(alpha: 0.55),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  flex: 6,
                  child: Text(
                    rows[index].value.isEmpty ? '—' : rows[index].value,
                    textAlign: TextAlign.right,
                    style: DesktopType.dense(skin.onStage),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        SizedBox(
          height: 90,
          child: Opacity(
            opacity: 0.85,
            alwaysIncludeSemantics: true,
            child: DesktopVisualizer(
              playing: playing,
              color: color,
              bars: 64,
              seed: 5,
            ),
          ),
        ),
      ],
    );
  }
}

/// 歌词双语翻译切换胶囊：归位到歌词分段栏右端，无译文时以禁用态占位防止切歌跳动。
class _TranslationToggleChip extends StatelessWidget {
  const _TranslationToggleChip({
    required this.active,
    required this.accent,
    required this.onTap,
    this.enabled = true,
  });

  final bool active;
  final Color accent;
  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final badge = l10n.desktopNpTranslationBadge;
    final singleGlyph = badge.runes.length == 1;
    final tooltip =
        active ? l10n.desktopNpHideTranslation : l10n.desktopNpShowTranslation;
    return Semantics(
      button: true,
      enabled: enabled,
      toggled: active,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: DesktopHover(
          cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
          builder: (context, hovered) {
            final isHovered = enabled && hovered;
            final bgColor =
                !enabled
                    ? Colors.white.withValues(alpha: 0.04)
                    : active
                    ? accent.withValues(alpha: isHovered ? 0.24 : 0.18)
                    : Colors.white.withValues(alpha: isHovered ? 0.14 : 0.08);
            final borderColor =
                !enabled
                    ? Colors.white.withValues(alpha: 0.10)
                    : active
                    ? accent.withValues(alpha: isHovered ? 0.72 : 0.55)
                    : Colors.white.withValues(alpha: isHovered ? 0.28 : 0.18);
            final fgColor =
                !enabled
                    ? Colors.white.withValues(alpha: 0.28)
                    : active
                    ? accent
                    : Colors.white.withValues(alpha: isHovered ? 0.94 : 0.76);
            return GestureDetector(
              key: const ValueKey('desktop-np-translation'),
              onTap: enabled ? onTap : null,
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: DesktopMotion.of(context, DesktopMotion.fast),
                curve: DesktopMotion.ease,
                height: 28,
                padding: EdgeInsets.symmetric(
                  horizontal: singleGlyph ? 10 : 11,
                ),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(
                    DesktopMetrics.radiusPill,
                  ),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      badge,
                      textHeightBehavior: const TextHeightBehavior(
                        applyHeightToFirstAscent: false,
                        applyHeightToLastDescent: false,
                      ),
                      style: DesktopType.kbd(fgColor).copyWith(
                        fontWeight: FontWeight.w600,
                        height: 1.0,
                        letterSpacing: singleGlyph ? 0.0 : 0.4,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
