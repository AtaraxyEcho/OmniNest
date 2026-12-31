part of 'desktop_music_page.dart';

/// 当前播放主视觉（样例 `.focus`）：模糊封面打底、唱片随播放转、右侧频谱。
class _FocusHero extends StatelessWidget {
  const _FocusHero({
    required this.state,
    required this.onTogglePlayback,
    this.compact = false,
  });

  final MusicCenterState? state;
  final VoidCallback onTogglePlayback;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final item = state?.currentItem;
    final track = item?.track;
    final playing = state?.isPlaying ?? false;
    // Hero 使用列表封面地址优先：本地封面会走鉴权缩略图，平台封面会走平台
    // 提供的方形缩放图。这样大图不会在固定唱片容器里被按矩形拉伸。
    final cover = _firstMusicCover(track?.listCoverUrl, track?.coverUrl);
    // 样例 `.focus::before` 的 `color-mix(--hue 30%, rgba(5,8,10,.55))`：
    // 曲目色相混进深色底，切曲时按 1s 补间，不是硬切。
    final tint =
        Color.lerp(
          desktopTrackHue(track?.hue, skin.accent),
          const Color(0xFF05080A),
          0.70,
        )!;

    return Container(
      constraints: BoxConstraints(minHeight: compact ? 292 : 316),
      // 样例 `.focus` 是 `border-radius:26 + overflow:hidden + border + shadow`。
      // 边框必须走 foregroundDecoration：写在 decoration 里会被紧随其后的
      // 模糊封面层整片盖住，圆角处只剩抗锯齿的半像素，看起来像缺了一圈。
      decoration: BoxDecoration(
        color: skin.raise,
        borderRadius: BorderRadius.circular(DesktopMetrics.radiusHero),
        boxShadow: skin.shadow,
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(DesktopMetrics.radiusHero),
        border: Border.all(color: skin.line2),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(
            child: ExcludeSemantics(
              child: RepaintBoundary(
                child: AnimatedSwitcher(
                  duration: DesktopMotion.of(context, DesktopMotion.routeFade),
                  switchInCurve: DesktopMotion.ease,
                  switchOutCurve: DesktopMotion.easeOutExit,
                  layoutBuilder: excludeExitingSemanticsStack,
                  child:
                      cover == null
                          ? const SizedBox.shrink(
                            key: ValueKey<String>('hero-bg-empty'),
                          )
                          : ImageFiltered(
                            key: ValueKey<String>(
                              'hero-bg-${track?.id ?? cover}',
                            ),
                            // 单 Pass blur(16) + 192px 缩略图输入：模糊后观感一致，进一步降低 GPU 填充开销。
                            imageFilter: desktopGlassFilter(blur: 16),
                            child: Transform.scale(
                              scale: 1.04,
                              child: DesktopCover(
                                url: cover,
                                kind: DesktopCoverKind.music,
                                cacheKey:
                                    'desktop-music-focus-background-${track?.id ?? 'empty'}',
                                cacheWidth: 192,
                                cacheHeight: 192,
                                fallback: const SizedBox.shrink(),
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.colorFade),
              curve: DesktopMotion.ease,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    tint.withValues(alpha: 0.78),
                    const Color(0xFF05080A).withValues(alpha: 0.62),
                    const Color(0xFF05080A).withValues(alpha: 0.84),
                  ],
                ),
              ),
            ),
          ),
          // 仅在播放中挂载 60fps 频谱组件，暂停态零 Ticker 消耗，并以淡出避免突兀消失。
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 82,
            child: ExcludeSemantics(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: AnimatedOpacity(
                    duration: DesktopMotion.of(context, DesktopMotion.fast),
                    curve: DesktopMotion.ease,
                    opacity: playing ? 0.50 : 0.0,
                    alwaysIncludeSemantics: true,
                    child:
                        playing
                            ? const DesktopVisualizer(
                              playing: true,
                              color: Colors.white,
                              bars: 48,
                              seed: 3,
                            )
                            : const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              compact ? 28 : 36,
              compact ? 26 : 30,
              compact ? 28 : 36,
              compact ? 26 : 30,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final narrow = constraints.maxWidth < 560;
                final coverSize =
                    narrow
                        ? 156.0
                        : compact
                        ? 212.0
                        : 244.0;
                final gap =
                    narrow
                        ? 20.0
                        : compact
                        ? 28.0
                        : 36.0;
                return Row(
                  children: [
                    if (cover != null)
                      RepaintBoundary(
                        child: _SpinningCover(
                          url: cover,
                          playing: playing,
                          size: coverSize,
                          cacheKey: 'desktop-music-focus-${track?.id ?? cover}',
                          onTap:
                              () => desktopPush(
                                context,
                                DesktopRoutes.nowPlaying,
                              ),
                        ),
                      ),
                    if (cover != null) SizedBox(width: gap),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AnimatedSwitcher(
                            duration: DesktopMotion.of(
                              context,
                              DesktopMotion.fast,
                            ),
                            switchInCurve: DesktopMotion.riseCurve,
                            switchOutCurve: DesktopMotion.easeOutExit,
                            layoutBuilder:
                                (currentChild, previousChildren) =>
                                    excludeExitingSemanticsStack(
                                      currentChild,
                                      previousChildren,
                                      alignment: Alignment.centerLeft,
                                    ),
                            transitionBuilder: (child, animation) {
                              final offset = Tween<Offset>(
                                begin: const Offset(0, 0.06),
                                end: Offset.zero,
                              ).animate(animation);
                              return FadeTransition(
                                opacity: animation,
                                alwaysIncludeSemantics: true,
                                child: SlideTransition(
                                  position: offset,
                                  child: child,
                                ),
                              );
                            },
                            child: Column(
                              key: ValueKey<String>(
                                'hero-copy-${track?.id ?? 'empty'}-$playing',
                              ),
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _heroEyebrow(l10n, playing, track),
                                  style: DesktopType.eyebrow(
                                    Colors.white.withValues(alpha: 0.72),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  track?.title ?? l10n.desktopNothingPlaying,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: DesktopType.displayXl(
                                    Colors.white,
                                    MediaQuery.sizeOf(context).width,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  track == null
                                      ? l10n.desktopNothingPlayingHint
                                      : '${track.artistName} · ${track.albumTitle}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: DesktopType.medium(
                                    Colors.white.withValues(alpha: 0.78),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 22),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              DesktopButton(
                                label:
                                    playing
                                        ? l10n.desktopPause
                                        : l10n.desktopPlay,
                                icon:
                                    playing
                                        ? DesktopIcons.pause
                                        : DesktopIcons.play,
                                variant: DesktopButtonVariant.primary,
                                large: true,
                                onPressed:
                                    track == null ? null : onTogglePlayback,
                              ),
                              DesktopButton(
                                label: l10n.desktopOpenNowPlaying,
                                icon: DesktopIcons.expand,
                                variant: DesktopButtonVariant.glass,
                                large: true,
                                onPressed:
                                    () => desktopPush(
                                      context,
                                      DesktopRoutes.nowPlaying,
                                    ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// 封面字段在在线曲目里可能以空字符串表示缺失，不能只用 `??` 判断。
/// Hero 与唱片封面必须共享同一回退顺序，避免背景有图而前景落占位图。
String? _firstMusicCover(String? primary, String? fallback) {
  final primaryValue = primary?.trim() ?? '';
  if (primaryValue.isNotEmpty) {
    return primaryValue;
  }
  final fallbackValue = fallback?.trim() ?? '';
  return fallbackValue.isEmpty ? null : fallbackValue;
}

/// 样例 `.f-copy .eyebrow`：Playing from {album} / Paused · {album}。
String _heroEyebrow(AppLocalizations l10n, bool playing, MusicTrack? track) {
  final label =
      playing ? l10n.desktopMusicPlayingFrom : l10n.desktopMusicPaused;
  final album = track?.albumTitle.trim() ?? '';
  if (album.isEmpty) {
    return label.toUpperCase();
  }
  return (playing ? '$label $album' : '$label · $album').toUpperCase();
}

/// 专辑缺少独立封面时回落至所属曲目列表第一首可见歌曲的封面。
String? _resolveAlbumCoverUrl(MusicAlbum album, Iterable<MusicTrack> tracks) {
  final direct = _firstMusicCover(album.listCoverUrl, album.coverUrl);
  if (direct != null) {
    return direct;
  }
  final targetTitle = album.title.trim().toLowerCase();
  if (targetTitle.isEmpty) {
    return null;
  }
  final targetArtist = album.artistName.trim().toLowerCase();
  for (final track in tracks) {
    if (track.albumTitle.trim().toLowerCase() != targetTitle) {
      continue;
    }
    if (targetArtist.isNotEmpty &&
        track.artistName.trim().toLowerCase() != targetArtist) {
      continue;
    }
    final candidate = _firstMusicCover(track.listCoverUrl, track.coverUrl);
    if (candidate != null) {
      return candidate;
    }
  }
  for (final track in tracks) {
    if (track.albumTitle.trim().toLowerCase() != targetTitle) {
      continue;
    }
    final candidate = _firstMusicCover(track.listCoverUrl, track.coverUrl);
    if (candidate != null) {
      return candidate;
    }
  }
  return null;
}

class _SpinningCover extends StatefulWidget {
  const _SpinningCover({
    required this.url,
    required this.playing,
    required this.onTap,
    required this.cacheKey,
    this.size = 280,
  });

  final String url;
  final bool playing;
  final VoidCallback onTap;
  final String cacheKey;
  final double size;

  @override
  State<_SpinningCover> createState() => _SpinningCoverState();
}

class _SpinningCoverState extends State<_SpinningCover>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: DesktopMotion.vinylSpinFull,
  );

  bool _started = false;

  // MediaQuery 在 initState 阶段还不可依赖。
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) {
      return;
    }
    _started = true;
    _sync();
  }

  @override
  void didUpdateWidget(_SpinningCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final animate =
        widget.playing &&
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    if (animate) {
      if (!_spin.isAnimating) {
        _spin.repeat();
      }
    } else {
      _spin.stop();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 样例 `.f-art`：始终为圆形唱片、常驻 36px 中心轴孔与 5px 外环，悬停微放大 1.03×。
    final radius = widget.size / 2;
    return DesktopHover(
      cursor: SystemMouseCursors.click,
      builder:
          (context, hovered) => GestureDetector(
            onTap: widget.onTap,
            child: AnimatedScale(
              scale: hovered ? 1.03 : 1.0,
              duration: DesktopMotion.of(context, DesktopMotion.soft),
              curve: DesktopMotion.ease,
              child: Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.45),
                      blurRadius: 40,
                      offset: const Offset(0, 18),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    RotationTransition(
                      turns: _spin,
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(radius),
                          child: DesktopCover(
                            url: widget.url,
                            kind: DesktopCoverKind.music,
                            fallbackIcon: DesktopIcons.music,
                            cacheKey: widget.cacheKey,
                            fit: BoxFit.cover,
                            cacheWidth: (widget.size * 2).round(),
                            cacheHeight: (widget.size * 2).round(),
                            iconSize: 32,
                          ),
                        ),
                      ),
                    ),
                    Center(
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: const Color(0xFF0C0F12),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.22),
                          ),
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
}

/// 桌面横向轨通用增强容器：边缘柔和羽化 + 悬停浮现左右磨砂玻璃翻页圆钮，
/// 让纯鼠标用户也能顺畅翻阅超过首屏的专辑与歌单。
class _DesktopScrollRail extends StatefulWidget {
  const _DesktopScrollRail({
    required this.height,
    required this.itemCount,
    required this.separatorWidth,
    required this.itemBuilder,
  });

  final double height;
  final int itemCount;
  final double separatorWidth;
  final IndexedWidgetBuilder itemBuilder;

  @override
  State<_DesktopScrollRail> createState() => _DesktopScrollRailState();
}

class _DesktopScrollRailState extends State<_DesktopScrollRail> {
  final ScrollController _controller = ScrollController();
  bool _hovered = false;
  bool _canScrollLeft = false;
  bool _canScrollRight = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_syncEdges);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncEdges());
  }

  @override
  void didUpdateWidget(covariant _DesktopScrollRail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemCount != widget.itemCount) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncEdges());
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_syncEdges);
    _controller.dispose();
    super.dispose();
  }

  void _syncEdges() {
    if (!mounted || !_controller.hasClients) return;
    final pos = _controller.position;
    final left = pos.pixels > 6;
    final right = pos.maxScrollExtent - pos.pixels > 6;
    if (left != _canScrollLeft || right != _canScrollRight) {
      setState(() {
        _canScrollLeft = left;
        _canScrollRight = right;
      });
    }
  }

  void _pageBy(double factor) {
    if (!_controller.hasClients) return;
    final pos = _controller.position;
    final step = (pos.viewportDimension * 0.78).clamp(240.0, 960.0);
    final target = (pos.pixels + step * factor).clamp(0.0, pos.maxScrollExtent);
    _controller.animateTo(
      target,
      duration: DesktopMotion.of(context, DesktopMotion.cardSlide),
      curve: DesktopMotion.ease,
    );
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final list = ListView.separated(
      controller: _controller,
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      itemCount: widget.itemCount,
      separatorBuilder: (_, _) => SizedBox(width: widget.separatorWidth),
      itemBuilder: widget.itemBuilder,
    );
    final faded =
        _canScrollLeft || _canScrollRight
            ? ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback:
                  (bounds) => LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    stops: [
                      0.0,
                      _canScrollLeft ? 0.035 : 0.0,
                      _canScrollRight ? 0.945 : 1.0,
                      1.0,
                    ],
                    colors: [
                      _canScrollLeft ? Colors.transparent : Colors.white,
                      Colors.white,
                      Colors.white,
                      _canScrollRight ? Colors.transparent : Colors.white,
                    ],
                  ).createShader(bounds),
              child: list,
            )
            : list;

    Widget arrowButton({required bool left, required bool visible}) {
      return Positioned(
        left: left ? 6 : null,
        right: left ? null : 6,
        top: (widget.height - 66) / 2 - 18,
        child: AnimatedOpacity(
          duration: DesktopMotion.of(context, DesktopMotion.fast),
          opacity: visible ? 1.0 : 0.0,
          alwaysIncludeSemantics: true,
          child: AnimatedScale(
            duration: DesktopMotion.of(context, DesktopMotion.springHover),
            curve: DesktopMotion.spring,
            scale: visible ? 1.0 : 0.85,
            child: IgnorePointer(
              ignoring: !visible,
              child: DesktopPressScale(
                enabled: visible,
                scale: 0.90,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _pageBy(left ? -1 : 1),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color:
                          skin.isDark
                              ? DesktopPalette.panelSolidDark.withValues(
                                alpha: 0.86,
                              )
                              : Colors.white.withValues(alpha: 0.92),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color:
                            skin.isDark
                                ? Colors.white.withValues(alpha: 0.16)
                                : skin.line2,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x47000000),
                          blurRadius: 14,
                          offset: Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Icon(
                      left ? DesktopIcons.left : DesktopIcons.chevron,
                      size: 18,
                      color: skin.text,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: DesktopHorizontalDragScope(
        child: SizedBox(
          height: widget.height,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(child: faded),
              arrowButton(left: true, visible: _hovered && _canScrollLeft),
              arrowButton(left: false, visible: _hovered && _canScrollRight),
            ],
          ),
        ),
      ),
    );
  }
}

/// 歌单封面叠层卡背（Stacked Deck）：顶部露出一对柔和半透明卡背，
/// 悬停时轻微上抬展开，与「专辑（黑胶滑出）」形成直观品类区分。
class _PlaylistStackedCover extends StatelessWidget {
  const _PlaylistStackedCover({
    required this.hovered,
    required this.child,
    this.playOverlay,
  });

  final bool hovered;
  final Widget child;
  final Widget? playOverlay;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final backColor =
        skin.isDark
            ? Colors.white.withValues(alpha: hovered ? 0.14 : 0.09)
            : Colors.black.withValues(alpha: hovered ? 0.10 : 0.06);
    final midColor =
        skin.isDark
            ? Colors.white.withValues(alpha: hovered ? 0.22 : 0.14)
            : Colors.black.withValues(alpha: hovered ? 0.16 : 0.10);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 16,
            right: 16,
            top: 0,
            child: IgnorePointer(
              child: AnimatedContainer(
                duration: DesktopMotion.of(context, DesktopMotion.springHover),
                curve: DesktopMotion.spring,
                height: 12,
                transform: Matrix4.translationValues(0, hovered ? -9 : -6, 0),
                decoration: BoxDecoration(
                  color: backColor,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(10),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 8,
            right: 8,
            top: 0,
            child: IgnorePointer(
              child: AnimatedContainer(
                duration: DesktopMotion.of(context, DesktopMotion.springHover),
                curve: DesktopMotion.spring,
                height: 12,
                transform: Matrix4.translationValues(0, hovered ? -5 : -3, 0),
                decoration: BoxDecoration(
                  color: midColor,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(12),
                  ),
                ),
              ),
            ),
          ),
          AnimatedContainer(
            duration: DesktopMotion.of(context, DesktopMotion.fast),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color:
                    hovered
                        ? Colors.white.withValues(alpha: 0.22)
                        : Colors.white.withValues(alpha: 0.08),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: hovered ? 0.50 : 0.38),
                  blurRadius: hovered ? 24 : 18,
                  offset: Offset(0, hovered ? 12 : 10),
                  spreadRadius: -8,
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: AspectRatio(
              aspectRatio: 1,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: child,
              ),
            ),
          ),
          if (playOverlay != null) playOverlay!,
        ],
      ),
    );
  }
}

class _AlbumRail extends StatelessWidget {
  const _AlbumRail({
    required this.albums,
    required this.onlineAlbums,
    required this.currentId,
    required this.playing,
    required this.onOpen,
    required this.onOpenOnline,
    required this.onPlayOnline,
  });

  final List<MusicAlbum> albums;
  final List<List<OnlineTrack>> onlineAlbums;
  final String? currentId;
  final bool playing;
  final ValueChanged<MusicAlbum> onOpen;
  final ValueChanged<List<OnlineTrack>> onOpenOnline;
  final ValueChanged<List<OnlineTrack>> onPlayOnline;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (albums.isEmpty && onlineAlbums.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: DesktopEmpty(
          small: true,
          icon: DesktopIcons.album,
          message: l10n.desktopMusicEmptyAlbums,
          description: l10n.desktopMusicEmptyAlbumsHint,
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth * 0.145).clamp(182.0, 226.0);
        return _DesktopScrollRail(
          height: width + 66,
          itemCount: albums.length + onlineAlbums.length,
          separatorWidth: 24,
          itemBuilder: (context, index) {
            if (index < albums.length) {
              final album = albums[index];
              return SizedBox(
                width: width,
                child: _AlbumCard(album: album, onTap: () => onOpen(album)),
              );
            }
            final onlineAlbum = onlineAlbums[index - albums.length];
            return SizedBox(
              width: width,
              child: _DesktopOnlineAlbumCard(
                tracks: onlineAlbum,
                currentId: currentId,
                playing: playing,
                onOpen: () => onOpenOnline(onlineAlbum),
                onPlay: () => onPlayOnline(onlineAlbum),
              ),
            );
          },
        );
      },
    );
  }
}

class _PlaylistCard extends ConsumerWidget {
  const _PlaylistCard({
    required this.playlist,
    required this.onOpen,
    this.onPlay,
    this.onEdit,
    this.onDelete,
  });

  final MusicPlaylist playlist;
  final VoidCallback onOpen;
  final VoidCallback? onPlay;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  List<String> _resolveCollageUrls(List<MusicTrack>? tracks) {
    if (tracks == null || tracks.isEmpty) {
      return const <String>[];
    }
    final seen = <String>{};
    final urls = <String>[];
    for (final track in tracks) {
      final trimmed =
          (_firstMusicCover(track.listCoverUrl, track.coverUrl) ?? '').trim();
      if (trimmed.isNotEmpty && seen.add(trimmed)) {
        urls.add(trimmed);
        if (urls.length >= 4) return urls;
      }
    }
    return urls;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final selectedTracks = ref.watch(
      musicCenterControllerProvider.select((async) {
        final state = async.asData?.value;
        if (state == null || state.selectedPlaylist?.id != playlist.id) {
          return null;
        }
        return state.selectedPlaylistTracks;
      }),
    );
    final covers = _resolveCollageUrls(selectedTracks);
    final useCollage = covers.length >= 2;
    return RepaintBoundary(
      child: DesktopHover(
        builder:
            (context, hovered) => GestureDetector(
              onTap: onOpen,
              onSecondaryTapDown:
                  (onPlay != null || onEdit != null || onDelete != null)
                      ? (details) {
                        ref.read(desktopShellProvider.notifier).openMenu(
                          details.globalPosition,
                          [
                            DesktopMenuItem(
                              label: l10n.desktopPlay,
                              icon: DesktopIcons.play,
                              onPressed: onPlay ?? onOpen,
                            ),
                            if (onEdit != null)
                              DesktopMenuItem(
                                label: l10n.musicEditPlaylist,
                                icon: DesktopIcons.edit,
                                onPressed: onEdit!,
                              ),
                            if (onDelete != null) ...[
                              const DesktopMenuItem.separator(),
                              DesktopMenuItem(
                                label: l10n.musicDeletePlaylist,
                                icon: DesktopIcons.trash,
                                danger: true,
                                onPressed: onDelete!,
                              ),
                            ],
                          ],
                        );
                      }
                      : null,
              behavior: HitTestBehavior.opaque,
              child: DesktopPressScale(
                enabled: true,
                scale: 0.985,
                child: AnimatedContainer(
                  duration: DesktopMotion.of(
                    context,
                    DesktopMotion.springHover,
                  ),
                  curve: DesktopMotion.spring,
                  transform: Matrix4.translationValues(0, hovered ? -4 : 0, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _PlaylistStackedCover(
                        hovered: hovered,
                        playOverlay: Positioned(
                          right: 10,
                          bottom: 10,
                          child: AnimatedOpacity(
                            duration: DesktopMotion.of(
                              context,
                              DesktopMotion.fast,
                            ),
                            opacity: hovered ? 1.0 : 0.0,
                            alwaysIncludeSemantics: true,
                            child: AnimatedScale(
                              duration: DesktopMotion.of(
                                context,
                                DesktopMotion.springHover,
                              ),
                              curve: DesktopMotion.spring,
                              scale: hovered ? 1.0 : 0.84,
                              child: IgnorePointer(
                                ignoring: !hovered,
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: onPlay ?? onOpen,
                                  child: Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: skin.accent,
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: 0.45,
                                          ),
                                          blurRadius: 16,
                                          offset: const Offset(0, 6),
                                        ),
                                      ],
                                    ),
                                    child: Icon(
                                      DesktopIcons.play,
                                      size: 17,
                                      color: skin.accentInk,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        child:
                            useCollage
                                ? _PlaylistCollageCover(
                                  playlistId: playlist.id,
                                  urls: covers,
                                )
                                : DesktopCover(
                                  url: playlist.listCoverUrl,
                                  kind: DesktopCoverKind.music,
                                  fallbackIcon: DesktopIcons.queue,
                                  cacheKey: 'desktop-playlist-${playlist.id}',
                                  cacheWidth: 420,
                                  cacheHeight: 420,
                                  iconSize: 28,
                                ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        playlist.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.bodyStrong(
                          tone.text,
                        ).copyWith(shadows: tone.textShadows),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.musicDeckTrackCount(playlist.trackCount),
                        style: DesktopType.caption(
                          tone.text3,
                        ).copyWith(shadows: tone.textShadows),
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

/// 歌单 2×2 四宫格拼贴封面。
class _PlaylistCollageCover extends StatelessWidget {
  const _PlaylistCollageCover({required this.playlistId, required this.urls});

  final String playlistId;
  final List<String> urls;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    Widget tile(int index) {
      final url = urls[index % urls.length];
      return Expanded(
        child: DesktopCover(
          url: url,
          kind: DesktopCoverKind.music,
          fallbackIcon: DesktopIcons.music,
          cacheKey: 'desktop-playlist-$playlistId-q$index',
          cacheWidth: 220,
          cacheHeight: 220,
          fit: BoxFit.cover,
          iconSize: 16,
        ),
      );
    }

    return ColoredBox(
      color: skin.raise,
      child: Column(
        children: [
          Expanded(
            child: Row(children: [tile(0), const SizedBox(width: 1), tile(1)]),
          ),
          const SizedBox(height: 1),
          Expanded(
            child: Row(children: [tile(2), const SizedBox(width: 1), tile(3)]),
          ),
        ],
      ),
    );
  }
}

class _NewPlaylistCard extends StatelessWidget {
  const _NewPlaylistCard({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    return DesktopHoverLift(
      onTap: onCreate,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: tone.onDarkBackdrop ? tone.hoverFill : skin.raise,
                borderRadius: BorderRadius.circular(DesktopMetrics.radiusCard),
                border: Border.all(
                  color: tone.onDarkBackdrop ? tone.hairline : skin.line2,
                ),
              ),
              child: Center(
                child: Icon(DesktopIcons.plus, size: 28, color: tone.accent),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            l10n.musicCreatePlaylist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DesktopType.bodyStrong(
              tone.text,
            ).copyWith(shadows: tone.textShadows),
          ),
        ],
      ),
    );
  }
}

List<Widget> _buildPlaylistDetailSlivers({
  required BuildContext context,
  required MusicPlaylist playlist,
  required List<MusicTrack> tracks,
  required bool loadingMore,
  required String? currentId,
  required bool playing,
  required VoidCallback onBack,
  required VoidCallback onPlay,
  required VoidCallback onShuffle,
  required VoidCallback onAddToQueue,
  required VoidCallback onEdit,
  required VoidCallback onDelete,
  required ValueChanged<MusicTrack> onTrackPlay,
  ValueChanged<MusicTrack>? onRemoveTrack,
  void Function(int oldIndex, int newIndex)? onReorderTracks,
  VoidCallback? onBrowseTracks,
  ValueChanged<MusicPlayableItem>? onViewAlbum,
}) {
  final l10n = AppLocalizations.of(context);
  final skin = DesktopSkin.of(context);
  final seen = <String>{};
  final collage = <String>[];
  for (final track in tracks) {
    final url = _firstMusicCover(track.listCoverUrl, track.coverUrl)?.trim();
    if (url != null && url.isNotEmpty && seen.add(url)) {
      collage.add(url);
      if (collage.length >= 4) break;
    }
  }
  final runtime = tracks.fold<int>(
    0,
    (sum, track) => sum + (track.durationSeconds ?? 0),
  );
  final tint = desktopTrackHue(tracks.firstOrNull?.hue, skin.accent);
  final heroBackdropCover =
      collage.isNotEmpty
          ? collage.first
          : _firstMusicCover(playlist.listCoverUrl, playlist.coverUrl);
  final summaryRows = <(String, String)>[
    (l10n.desktopMusicTracks, l10n.musicDeckTrackCount(playlist.trackCount)),
    if (runtime > 0)
      (l10n.musicFieldDuration, formatDesktopClock(Duration(seconds: runtime))),
    (l10n.musicDeckSources, l10n.musicDeckSourceLocal),
  ];
  return <Widget>[
    SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DesktopDetailBackBar(label: l10n.musicDeckPlaylists, onBack: onBack),
          DesktopDetailHeroSurface(
            tintColor: tint,
            backdropCoverUrl: heroBackdropCover,
            backdropCacheKey: 'desktop-playlist-bg-${playlist.id}',
            padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 30),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final stacked = constraints.maxWidth < 700;
                final showSummary = constraints.maxWidth >= 980;
                final coverSize = stacked ? 168.0 : 196.0;
                final cover = Container(
                  width: coverSize,
                  height: coverSize,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(
                      DesktopMetrics.radiusCard,
                    ),
                    border: Border.all(color: skin.line2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.30),
                        blurRadius: 28,
                        offset: const Offset(0, 14),
                        spreadRadius: -8,
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(
                      DesktopMetrics.radiusCard,
                    ),
                    child:
                        collage.length >= 2
                            ? _PlaylistCollageCover(
                              playlistId: playlist.id,
                              urls: collage,
                            )
                            : DesktopCover(
                              url: playlist.listCoverUrl,
                              kind: DesktopCoverKind.music,
                              fallbackIcon: DesktopIcons.queue,
                              cacheKey:
                                  'desktop-playlist-detail-${playlist.id}',
                              cacheWidth: 420,
                              cacheHeight: 420,
                              iconSize: 36,
                            ),
                  ),
                );
                final info = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DesktopChip(l10n.musicDeckPlaylists, solid: true),
                    const SizedBox(height: 12),
                    Text(
                      playlist.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.displayXl(
                        skin.text,
                        MediaQuery.sizeOf(context).width,
                      ),
                    ),
                    if ((playlist.description ?? '').trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        playlist.description!.trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.dense(skin.text2),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      [
                        l10n.musicDeckTrackCount(playlist.trackCount),
                        if (runtime > 0)
                          formatDesktopClock(Duration(seconds: runtime)),
                      ].join(' · '),
                      style: DesktopType.body(skin.text2),
                    ),
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        DesktopButton(
                          label: l10n.musicPlay,
                          icon: DesktopIcons.play,
                          variant: DesktopButtonVariant.primary,
                          large: true,
                          onPressed: tracks.isEmpty ? null : onPlay,
                        ),
                        DesktopButton(
                          label: l10n.musicShuffle,
                          icon: DesktopIcons.shuffle,
                          variant: DesktopButtonVariant.soft,
                          large: true,
                          onPressed: tracks.isEmpty ? null : onShuffle,
                        ),
                        DesktopButton(
                          label: l10n.musicAddToQueue,
                          icon: DesktopIcons.queue,
                          variant: DesktopButtonVariant.soft,
                          large: true,
                          onPressed: tracks.isEmpty ? null : onAddToQueue,
                        ),
                        DesktopButton(
                          label: l10n.musicEditPlaylist,
                          icon: DesktopIcons.edit,
                          variant: DesktopButtonVariant.soft,
                          large: true,
                          onPressed: onEdit,
                        ),
                        DesktopButton(
                          label: l10n.musicDeletePlaylist,
                          icon: DesktopIcons.trash,
                          variant: DesktopButtonVariant.dangerGhost,
                          large: true,
                          onPressed: onDelete,
                        ),
                      ],
                    ),
                  ],
                );
                if (stacked) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [cover, const SizedBox(height: 22), info],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    cover,
                    const SizedBox(width: 30),
                    Expanded(child: info),
                    if (showSummary) ...[
                      const SizedBox(width: 24),
                      _DetailHeroSummaryColumn(rows: summaryRows),
                    ],
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    ),
    if (tracks.isEmpty)
      SliverToBoxAdapter(
        child: DesktopDetailPanel(
          padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 24),
          child: DesktopEmpty(
            icon: DesktopIcons.music,
            message: l10n.musicPlaylistEmptyHint,
            actionLabel:
                onBrowseTracks != null ? l10n.desktopMusicTracks : null,
            onAction: onBrowseTracks,
            large: true,
          ),
        ),
      )
    else
      ..._buildTrackSlivers(
        context: context,
        tracks: tracks,
        currentId: currentId,
        playing: playing,
        onPlay: onTrackPlay,
        onRemoveFromPlaylist: onRemoveTrack,
        onReorder: onReorderTracks,
        onViewAlbum: onViewAlbum,
        showSectionHeader: true,
      ),
    if (loadingMore)
      const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 22),
          child: Center(child: DesktopSpinner(size: 18)),
        ),
      ),
  ];
}

class _PlaylistEditor extends StatefulWidget {
  const _PlaylistEditor({required this.playlist, required this.takenNames});

  final MusicPlaylist? playlist;
  final Set<String> takenNames;

  @override
  State<_PlaylistEditor> createState() => _PlaylistEditorState();
}

class _PlaylistEditorState extends State<_PlaylistEditor> {
  late final TextEditingController _name = TextEditingController(
    text: widget.playlist?.name ?? '',
  );
  late final TextEditingController _description = TextEditingController(
    text: widget.playlist?.description ?? '',
  );

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final name = _name.text.trim();
    final duplicate =
        name.isNotEmpty && widget.takenNames.contains(name.toLowerCase());
    final canSave = name.isNotEmpty && !duplicate;
    return DesktopDrawerFrame(
      eyebrow: l10n.musicDeckPlaylists,
      title:
          widget.playlist == null
              ? l10n.musicCreatePlaylist
              : l10n.musicEditPlaylist,
      footer: Wrap(
        spacing: 8,
        children: [
          DesktopButton(
            label: l10n.filesCancel,
            onPressed: () => closeDesktopModal(context),
          ),
          DesktopButton(
            label: widget.playlist == null ? l10n.musicCreate : l10n.musicSave,
            variant: DesktopButtonVariant.primary,
            onPressed:
                canSave
                    ? () => closeDesktopModal(context, (
                      name,
                      _description.text.trim(),
                    ))
                    : null,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DesktopTextField(
            keyName: 'desktop-playlist-name',
            controller: _name,
            label: l10n.musicPlaylistName,
            hint: l10n.musicPlaylistName,
            required: true,
            maxLength: 48,
            autofocus: true,
            error: duplicate ? l10n.musicPlaylistNameDuplicate : null,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 18),
          DesktopTextField(
            keyName: 'desktop-playlist-description',
            controller: _description,
            label: l10n.musicPlaylistDescription,
            hint: l10n.musicPlaylistDescription,
            maxLength: 160,
            maxLines: 3,
            height: 96,
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
    );
  }
}

List<Widget> _buildAlbumGridSlivers({
  required BuildContext context,
  required List<MusicAlbum> albums,
  required String emptyLabel,
  required ValueChanged<MusicAlbum> onOpen,
  List<OnlineTrack> onlineTracks = const <OnlineTrack>[],
  String? currentId,
  bool playing = false,
  ValueChanged<List<OnlineTrack>>? onOpenOnline,
  ValueChanged<List<OnlineTrack>>? onPlayOnline,
}) {
  final onlineAlbums =
      onPlayOnline == null && onOpenOnline == null
          ? const <List<OnlineTrack>>[]
          : _onlineAlbumGroups(onlineTracks);
  if (albums.isEmpty && onlineAlbums.isEmpty) {
    return <Widget>[
      SliverToBoxAdapter(
        child: DesktopEmpty(
          large: true,
          icon: DesktopIcons.album,
          message: emptyLabel,
          description: AppLocalizations.of(context).desktopMusicEmptyAlbumsHint,
        ),
      ),
    ];
  }
  final totalCount = albums.length + onlineAlbums.length;
  return <Widget>[
    SliverLayoutBuilder(
      builder: (context, constraints) {
        final columns = (constraints.crossAxisExtent / 224).floor().clamp(2, 7);
        final width =
            (constraints.crossAxisExtent - (columns - 1) * 24) / columns;
        return SliverGrid.builder(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 24,
            mainAxisSpacing: 28,
            mainAxisExtent: (width - 16).clamp(120.0, 420.0) + 64,
          ),
          itemCount: totalCount,
          itemBuilder: (context, index) {
            if (index < albums.length) {
              return _AlbumCard(
                album: albums[index],
                onTap: () => onOpen(albums[index]),
              );
            }
            final onlineAlbum = onlineAlbums[index - albums.length];
            return _DesktopOnlineAlbumCard(
              tracks: onlineAlbum,
              currentId: currentId,
              playing: playing,
              onOpen: () => (onOpenOnline ?? onPlayOnline)?.call(onlineAlbum),
              onPlay: () => (onPlayOnline ?? onOpenOnline)?.call(onlineAlbum),
            );
          },
        );
      },
    ),
  ];
}

class _AlbumCard extends ConsumerWidget {
  const _AlbumCard({required this.album, required this.onTap});

  final MusicAlbum album;
  final VoidCallback onTap;

  Future<void> _playAlbum(BuildContext context, WidgetRef ref) async {
    final controller = ref.read(musicCenterControllerProvider.notifier);
    final tracks = await controller.fetchAlbumTracks(album);
    if (!context.mounted) return;
    if (tracks.isNotEmpty) {
      await controller.playItems(
        tracks.map(MusicPlayableItem.local).toList(growable: false),
        source: MusicQueueSource(
          kind: MusicQueueSourceKind.album,
          id: album.id,
          title: album.title,
        ),
      );
      return;
    }
    onTap();
  }

  Future<void> _enqueueAlbum(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final controller = ref.read(musicCenterControllerProvider.notifier);
    final tracks = await controller.fetchAlbumTracks(album);
    if (!context.mounted) return;
    if (tracks.isNotEmpty) {
      controller.enqueueItems(
        tracks.map(MusicPlayableItem.local),
        playNext: false,
      );
      showDesktopToast(context, l10n.musicAddToQueue, icon: DesktopIcons.queue);
      return;
    }
    onTap();
  }

  void _openContextMenu(BuildContext context, WidgetRef ref, Offset position) {
    final l10n = AppLocalizations.of(context);
    ref.read(desktopShellProvider.notifier).openMenu(position, [
      DesktopMenuItem(
        label: l10n.musicPlay,
        icon: DesktopIcons.play,
        onPressed: () => unawaited(_playAlbum(context, ref)),
      ),
      DesktopMenuItem(
        label: l10n.musicAddToQueue,
        icon: DesktopIcons.queue,
        onPressed: () => unawaited(_enqueueAlbum(context, ref)),
      ),
      const DesktopMenuItem.separator(),
      DesktopMenuItem(
        label: l10n.desktopOpenDetails,
        icon: DesktopIcons.info,
        onPressed: onTap,
      ),
    ]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = DesktopSkin.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final l10n = AppLocalizations.of(context);
    final resolvedCoverUrl =
        _firstMusicCover(album.listCoverUrl, album.coverUrl) ??
        ref.watch(
          musicCenterControllerProvider.select(
            (async) => _resolveAlbumCoverUrl(
              album,
              async.asData?.value.tracks ?? const <MusicTrack>[],
            ),
          ),
        );
    final subtitle =
        album.trackCount > 0
            ? '${album.artistName} · ${l10n.musicDeckTrackCount(album.trackCount)}'
            : album.artistName;
    return DesktopHover(
      builder:
          (context, hovered) => GestureDetector(
            key: ValueKey<String>('desktop-music-album-${album.id}'),
            onTap: onTap,
            onSecondaryTapDown:
                (details) =>
                    _openContextMenu(context, ref, details.globalPosition),
            behavior: HitTestBehavior.opaque,
            child: DesktopPressScale(
              enabled: true,
              scale: 0.985,
              child: AnimatedContainer(
                duration: DesktopMotion.of(context, DesktopMotion.springHover),
                curve: DesktopMotion.spring,
                transform: Matrix4.translationValues(0, hovered ? -4 : 0, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _AlbumCoverWithVinyl(
                      hovered: hovered,
                      coverUrl: resolvedCoverUrl,
                      cacheKey: 'desktop-album-${album.id}',
                      accent: skin.accent,
                      accentInk: skin.accentInk,
                      playTooltip: l10n.musicPlay,
                      onPlay: () => unawaited(_playAlbum(context, ref)),
                    ),
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.only(right: 16),
                      child: Text(
                        album.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.bodyStrong(
                          tone.text,
                        ).copyWith(shadows: tone.textShadows),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Padding(
                      padding: const EdgeInsets.only(right: 16),
                      child: Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.caption(
                          tone.text3,
                        ).copyWith(shadows: tone.textShadows),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
    );
  }
}

/// 统一专辑封面 + 右侧悬停黑胶滑出舞台（本地与在线专辑共用）。
///
/// 在组件自身内部预留 16px 右侧伸展空间，保证悬停滑出的黑胶盘永不越界遮挡相邻专辑卡，
/// 同时以柔和旋转 + 逼真纹路高光呈现唱片从封套抽出的仪式感。
class _AlbumCoverWithVinyl extends StatelessWidget {
  const _AlbumCoverWithVinyl({
    required this.hovered,
    required this.coverUrl,
    required this.cacheKey,
    required this.accent,
    required this.accentInk,
    required this.onPlay,
    this.playTooltip,
    this.playing = false,
  });

  final bool hovered;
  final String? coverUrl;
  final String cacheKey;
  final Color accent;
  final Color accentInk;
  final VoidCallback onPlay;
  final String? playTooltip;
  final bool playing;

  @override
  Widget build(BuildContext context) {
    final showPlay = hovered || playing;
    return Padding(
      padding: const EdgeInsets.only(right: 16),
      child: AspectRatio(
        aspectRatio: 1,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final discSize = constraints.maxWidth * 0.88;
            final slideOffset = hovered ? 20.0 : 0.0;
            final playButton = GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onPlay,
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.45),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Icon(
                  playing ? DesktopIcons.pause : DesktopIcons.play,
                  size: 17,
                  color: accentInk,
                ),
              ),
            );
            return Stack(
              clipBehavior: Clip.none,
              children: [
                // 悬停从封套右侧平滑滑出并轻微旋转的黑胶盘。
                Positioned.fill(
                  child: IgnorePointer(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: AnimatedContainer(
                        duration: DesktopMotion.of(
                          context,
                          const Duration(milliseconds: 340),
                        ),
                        curve: DesktopMotion.spring,
                        transform: Matrix4.translationValues(slideOffset, 0, 0),
                        child: AnimatedRotation(
                          turns: hovered ? 0.08 : 0.0,
                          duration: DesktopMotion.of(
                            context,
                            const Duration(milliseconds: 420),
                          ),
                          curve: DesktopMotion.ease,
                          child: AnimatedOpacity(
                            duration: DesktopMotion.of(
                              context,
                              DesktopMotion.fast,
                            ),
                            opacity: hovered ? 1.0 : 0.0,
                            alwaysIncludeSemantics: true,
                            child: _AlbumSlideVinyl(
                              size: discSize,
                              accent: accent,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // 专辑封面主体。
                Positioned.fill(
                  child: AnimatedContainer(
                    duration: DesktopMotion.of(context, DesktopMotion.fast),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color:
                            hovered
                                ? Colors.white.withValues(alpha: 0.24)
                                : Colors.white.withValues(alpha: 0.08),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: hovered ? 0.52 : 0.36,
                          ),
                          blurRadius: hovered ? 28 : 20,
                          offset: Offset(0, hovered ? 14 : 10),
                          spreadRadius: -10,
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: DesktopCover(
                        url: coverUrl,
                        kind: DesktopCoverKind.music,
                        fallbackIcon: DesktopIcons.music,
                        cacheKey: cacheKey,
                        cacheWidth: 420,
                        cacheHeight: 420,
                        iconSize: 28,
                      ),
                    ),
                  ),
                ),
                // 右下悬停播放钮。
                Positioned(
                  right: 10,
                  bottom: 10,
                  child: AnimatedOpacity(
                    duration: DesktopMotion.of(
                      context,
                      const Duration(milliseconds: 220),
                    ),
                    opacity: showPlay ? 1.0 : 0.0,
                    alwaysIncludeSemantics: true,
                    child: AnimatedScale(
                      duration: DesktopMotion.of(
                        context,
                        const Duration(milliseconds: 260),
                      ),
                      curve: DesktopMotion.spring,
                      scale: showPlay ? 1.0 : 0.86,
                      child: IgnorePointer(
                        ignoring: !showPlay,
                        child:
                            playTooltip == null
                                ? playButton
                                : Tooltip(
                                  message: playTooltip!,
                                  child: playButton,
                                ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 专辑卡悬停时从右侧滑出的装饰黑胶盘（含同心音轨微光与中心盘标）。
class _AlbumSlideVinyl extends StatelessWidget {
  const _AlbumSlideVinyl({required this.size, required this.accent});

  final double size;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(
          colors: [
            Color(0xFF1F2124),
            Color(0xFF0A0B0D),
            Color(0xFF1C1E22),
            Color(0xFF0C0D0F),
            Color(0xFF1A1C1F),
            Color(0xFF0A0A0C),
          ],
          stops: [0.0, 0.34, 0.50, 0.66, 0.82, 1.0],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.14),
          width: 0.9,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.48),
            blurRadius: 16,
            offset: const Offset(4, 6),
          ),
        ],
      ),
      child: Center(
        child: Container(
          width: size * 0.32,
          height: size * 0.32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: accent.withValues(alpha: 0.88),
            border: Border.all(color: const Color(0xFF0A0B0D), width: 2),
          ),
          child: Center(
            child: Container(
              width: size * 0.06,
              height: size * 0.06,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFF0A0A0B),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _UnifiedTrackEntry {
  const _UnifiedTrackEntry.local(this.local) : online = null;
  const _UnifiedTrackEntry.online(this.online) : local = null;

  final MusicTrack? local;
  final OnlineTrack? online;

  String get title => local?.title ?? online?.title ?? '';
  String get artist => local?.artistName ?? online?.artistName ?? '';
  String get album => local?.albumTitle ?? online?.albumTitle ?? '';
  int? get discNumber => local?.discNumber;
  int? get trackNumber => local?.trackNumber;
  int? get durationSeconds {
    if (local != null) return local!.durationSeconds;
    final direct = online?.durationSeconds;
    if (direct != null && direct > 0) return direct;
    final text = online?.durationText ?? '';
    final parts = text.split(':');
    if (parts.length == 2) {
      return (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0);
    }
    return null;
  }

  bool get isFavorite => local?.favorite ?? true;
}

/// 曲目页 Sliver 虚拟化构建：筛选/排序栏单盒 + 可点击表头 + `SliverFixedExtentList.builder(58)` O(1) 定高滚动。
List<Widget> _buildTracksViewSlivers({
  required BuildContext context,
  required List<MusicTrack> tracks,
  required List<OnlineTrack> onlineTracks,
  required bool showSourceBadges,
  bool hasActiveSourceFilter = false,
  required TextEditingController search,
  FocusNode? searchFocusNode,
  required bool favoritesOnly,
  required MusicTrackSortSpec sort,
  required VoidCallback onSearchChanged,
  required ValueChanged<bool> onFavoritesOnlyChanged,
  required ValueChanged<MusicTrackSortField> onSortFieldSelected,
  required ValueChanged<MusicTrackSortField> onSortColumnTapped,
  required VoidCallback onToggleSortDirection,
  required VoidCallback onClearFilters,
  required ValueChanged<MusicTrack> onPlay,
  required ValueChanged<OnlineTrack>? onPlayOnline,
  required bool loadingMore,
  required String? currentId,
  required bool playing,
  ValueChanged<MusicPlayableItem>? onViewAlbum,
}) {
  final l10n = AppLocalizations.of(context);
  final tone = DesktopCanvasTextTone.of(context);
  final allEntries = <_UnifiedTrackEntry>[
    for (final track in tracks) _UnifiedTrackEntry.local(track),
    for (final track in onlineTracks) _UnifiedTrackEntry.online(track),
  ];
  final query = search.text.trim().toLowerCase();
  final matched = allEntries.where((entry) {
    if (favoritesOnly && !entry.isFavorite) {
      return false;
    }
    if (query.isEmpty) {
      return true;
    }
    return '${entry.title} ${entry.artist} ${entry.album}'
        .toLowerCase()
        .contains(query);
  });
  final filtered = sortMusicEntries<_UnifiedTrackEntry>(
    matched,
    spec: sort,
    titleOf: (entry) => entry.title,
    artistOf: (entry) => entry.artist,
    albumOf: (entry) => entry.album,
    durationSecondsOf: (entry) => entry.durationSeconds,
    discNumberOf: (entry) => entry.discNumber,
    trackNumberOf: (entry) => entry.trackNumber,
  );
  final favoritesCount = allEntries.where((entry) => entry.isFavorite).length;

  return <Widget>[
    SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 18,
            runSpacing: 12,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: [
                  SizedBox(
                    width: 300,
                    child: DesktopTextField(
                      key: const ValueKey<String>('desktop-music-search'),
                      controller: search,
                      focusNode: searchFocusNode,
                      onChanged: (_) => onSearchChanged(),
                      hint: l10n.desktopMusicSearchHint,
                      prefixIcon: DesktopIcons.search,
                      clearable: true,
                      height: 36,
                    ),
                  ),
                  DesktopChipButton(
                    key: const ValueKey<String>(
                      'desktop-music-favorites-toggle',
                    ),
                    soft: true,
                    label: l10n.desktopPinnedFavorites,
                    selected: favoritesOnly,
                    count: favoritesCount,
                    onTap: () => onFavoritesOnlyChanged(!favoritesOnly),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.desktopReaderSortLabel,
                    style: DesktopType.caption(
                      tone.text3,
                    ).copyWith(shadows: tone.textShadows),
                  ),
                  const SizedBox(width: 8),
                  DesktopSelect<MusicTrackSortField>(
                    key: const ValueKey<String>('desktop-music-sort-select'),
                    value: sort.field,
                    variant: DesktopSelectVariant.small,
                    width: 156,
                    height: 36,
                    options: [
                      DesktopSelectOption(
                        value: MusicTrackSortField.added,
                        label: l10n.desktopSortAdded,
                      ),
                      DesktopSelectOption(
                        value: MusicTrackSortField.title,
                        label: l10n.musicFieldTitle,
                      ),
                      DesktopSelectOption(
                        value: MusicTrackSortField.artist,
                        label: l10n.musicFieldArtist,
                      ),
                      DesktopSelectOption(
                        value: MusicTrackSortField.album,
                        label: l10n.musicFieldAlbum,
                      ),
                      DesktopSelectOption(
                        value: MusicTrackSortField.duration,
                        label: l10n.musicFieldDuration,
                      ),
                    ],
                    onChanged: onSortFieldSelected,
                  ),
                  const SizedBox(width: 6),
                  DesktopButton.iconOnly(
                    key: const ValueKey<String>('desktop-music-sort-direction'),
                    icon:
                        sort.ascending
                            ? DesktopIcons.chevUp
                            : DesktopIcons.chevDown,
                    tooltip:
                        sort.ascending
                            ? l10n.adminListSortAsc
                            : l10n.adminListSortDesc,
                    variant: DesktopButtonVariant.soft,
                    subtle: true,
                    onPressed: onToggleSortDirection,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
    if (filtered.isEmpty)
      SliverToBoxAdapter(
        child: DesktopDetailPanel(
          padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
          child: Row(
            children: [
              Text(
                l10n.desktopMusicNoTracks,
                style: DesktopType.dense(DesktopSkin.of(context).text3),
              ),
              if (search.text.isNotEmpty ||
                  favoritesOnly ||
                  hasActiveSourceFilter) ...[
                const SizedBox(width: 12),
                DesktopButton(
                  label: l10n.desktopReaderClearFilters,
                  variant: DesktopButtonVariant.ghost,
                  onPressed: onClearFilters,
                ),
              ],
            ],
          ),
        ),
      )
    else
      DesktopDetailSliverPanel(
        slivers: [
          SliverToBoxAdapter(
            child: _TrackHead(sortSpec: sort, onSortColumn: onSortColumnTapped),
          ),
          SliverFixedExtentList.builder(
            itemExtent: 58.0,
            itemCount: filtered.length,
            itemBuilder: (context, i) {
              final entry = filtered[i];
              if (entry.local case final local?) {
                return _TrackRow(
                  index: i,
                  track: local,
                  current:
                      'local:${local.id}' == currentId || local.id == currentId,
                  playing: playing,
                  onPlay: onPlay,
                  sourceBadge:
                      showSourceBadges ? l10n.musicDeckSourceLocal : null,
                  onViewAlbum: onViewAlbum,
                );
              }
              final online = entry.online!;
              return _DesktopMusicTrackRow(
                index: i,
                item: _safeOnlinePlayableItem(online),
                current: _onlineTrackKey(online) == currentId,
                playing: playing,
                onPlay: () => onPlayOnline?.call(online),
                sourceBadge:
                    showSourceBadges
                        ? _musicPlatformBadgeLabel(l10n, online.platform)
                        : null,
                onViewAlbum: onViewAlbum,
              );
            },
          ),
        ],
      ),
    if (loadingMore)
      const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 20),
          child: Center(child: DesktopSpinner(size: 20)),
        ),
      ),
  ];
}
