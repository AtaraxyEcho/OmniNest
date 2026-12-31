part of 'desktop_movies_page.dart';

class _CinemaSkeleton extends StatelessWidget {
  const _CinemaSkeleton();

  @override
  Widget build(BuildContext context) {
    final height = (MediaQuery.sizeOf(context).height * 0.52).clamp(
      380.0,
      560.0,
    );
    return Container(
      height: height,
      margin: const EdgeInsets.only(bottom: 30),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(DesktopMetrics.radiusHero),
      ),
      child: DesktopSkeletonBox(
        height: height,
        radius: DesktopMetrics.radiusHero,
      ),
    );
  }
}

/// 空片库仍保留影院横幅的版位，避免加载完成后标题与内容整体上移。
class _CinemaPlaceholder extends StatelessWidget {
  const _CinemaPlaceholder();

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final height = (MediaQuery.sizeOf(context).height * 0.52).clamp(
      380.0,
      560.0,
    );
    return Container(
      height: height,
      margin: const EdgeInsets.only(bottom: 30),
      decoration: BoxDecoration(
        color: DesktopPalette.stageBlack,
        borderRadius: BorderRadius.circular(DesktopMetrics.radiusHero),
        border: Border.all(color: skin.line2),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(DesktopMetrics.radiusHero),
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    Colors.black.withValues(alpha: 0.62),
                    Colors.black.withValues(alpha: 0.24),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: (MediaQuery.sizeOf(context).width * 0.04).clamp(28.0, 64.0),
            right: (MediaQuery.sizeOf(context).width * 0.04).clamp(28.0, 64.0),
            bottom: (MediaQuery.sizeOf(context).height * 0.06).clamp(
              34.0,
              66.0,
            ),
            child: Align(
              alignment: Alignment.bottomLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      DesktopIcons.film,
                      size: 24,
                      color: Colors.white.withValues(alpha: 0.72),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      l10n.videoSeriesFeatured.toUpperCase(),
                      style: DesktopType.eyebrow(
                        Colors.white.withValues(alpha: 0.72),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.desktopMoviesEmptyLibraryTitle,
                      style: DesktopType.display(Colors.white),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n.desktopMoviesEmptyLibraryBody,
                      style: DesktopType.body(
                        Colors.white.withValues(alpha: 0.82),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Cinema extends ConsumerStatefulWidget {
  const _Cinema({required this.items, required this.continueWatching});

  final List<MovieVideoItem> items;
  final List<MovieContinueWatching> continueWatching;

  @override
  ConsumerState<_Cinema> createState() => _CinemaState();
}

class _CinemaState extends ConsumerState<_Cinema> {
  int _index = 0;
  bool _paused = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _restart();
    _scheduleSyncMoviesAmbientCover();
  }

  @override
  void didUpdateWidget(_Cinema oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items.length != widget.items.length) {
      _index = 0;
      _restart();
      _scheduleSyncMoviesAmbientCover();
    } else if (widget.items.isNotEmpty &&
        oldWidget.items.isNotEmpty &&
        _cinemaItemKey(
              oldWidget.items[_index.clamp(0, oldWidget.items.length - 1)],
              _index,
            ) !=
            _cinemaItemKey(
              widget.items[_index.clamp(0, widget.items.length - 1)],
              _index,
            )) {
      _scheduleSyncMoviesAmbientCover();
    }
  }

  static String _cinemaItemKey(MovieVideoItem item, int index) {
    if (item.id.isNotEmpty) return item.id;
    final seriesId = item.seriesId;
    if (seriesId != null && seriesId.isNotEmpty) return 'series-$seriesId';
    return 'slide-$index';
  }

  void _scheduleSyncMoviesAmbientCover() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncMoviesAmbientCover();
    });
  }

  void _syncMoviesAmbientCover() {
    if (widget.items.isEmpty) {
      ref.read(desktopAmbientHintProvider.notifier).setMoviesCover(null);
      return;
    }
    final active = widget.items[_index.clamp(0, widget.items.length - 1)];
    final url =
        active.backdropImageUrl ??
        active.posterImageUrl ??
        active.backdropUrl ??
        active.posterUrl;
    ref.read(desktopAmbientHintProvider.notifier).setMoviesCover(url);
  }

  void _setIndex(int next) {
    if (widget.items.isEmpty) return;
    final clamped = next % widget.items.length;
    if (clamped == _index) return;
    setState(() => _index = clamped);
    _syncMoviesAmbientCover();
  }

  void _restart() {
    _timer?.cancel();
    if (widget.items.length < 2) {
      return;
    }
    _timer = Timer.periodic(const Duration(seconds: 7), (_) {
      if (!mounted || _paused) {
        return;
      }
      // 被详情页/播放页遮挡或窗口暂停动画时停止轮播，避免后台空转重绘。
      if (!TickerMode.valuesOf(context).enabled ||
          !(ModalRoute.of(context)?.isCurrent ?? true)) {
        return;
      }
      _setIndex((_index + 1) % widget.items.length);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final size = MediaQuery.sizeOf(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final height = (size.height * 0.52).clamp(380.0, 560.0);
    // 桌面 Hero 宽度可达 1600-2200px，叠加 1.14x Ken Burns 放大；按物理像素给足解码宽度，
    // 避免低清位图二次拉伸产生亚像素锯齿与抖动。
    final heroCacheWidth = (size.width * dpr * 1.15).round().clamp(1600, 2880);
    final active = widget.items[_index];
    final radius = BorderRadius.circular(DesktopMetrics.radiusHero);
    return MouseRegion(
      onEnter: (_) => _paused = true,
      onExit: (_) => _paused = false,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 30),
        child: DesktopOutsetShadow(
          borderRadius: radius,
          shadows: skin.shadow,
          child: Container(
            foregroundDecoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: skin.line2),
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: RepaintBoundary(
                child: SizedBox(
                  height: height,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const Positioned(
                        left: -2,
                        top: -2,
                        right: -2,
                        bottom: -2,
                        child: ColoredBox(color: DesktopPalette.stageBlack),
                      ),
                      for (var i = 0; i < widget.items.length; i++)
                        // 四边 2px 过出血：避免非整数 DPI 下 Ken Burns 缩放/平移在
                        // ClipRRect 左边界暴露 0.5px 抗锯齿亮边或底色渗漏。
                        Positioned(
                          left: -2,
                          top: -2,
                          right: -2,
                          bottom: -2,
                          child: AnimatedOpacity(
                            duration: DesktopMotion.of(
                              context,
                              const Duration(milliseconds: 1200),
                            ),
                            opacity: i == _index ? 1 : 0,
                            alwaysIncludeSemantics: true,
                            // 所有 slide 都常驻：切换时只淡入淡出，不再把上一张的
                            // 子树整块换成 SizedBox.shrink() 造成海报瞬间跳位。
                            child: _KenBurns(
                              active: i == _index,
                              child: DesktopCover(
                                url:
                                    widget.items[i].backdropImageUrl ??
                                    widget.items[i].posterImageUrl ??
                                    widget.items[i].backdropUrl ??
                                    widget.items[i].posterUrl,
                                kind: DesktopCoverKind.network,
                                fallbackIcon: DesktopIcons.film,
                                fallback: const ColoredBox(
                                  color: DesktopPalette.stageBlack,
                                ),
                                cacheKey:
                                    'desktop-cinema-${_cinemaItemKey(widget.items[i], i)}',
                                cacheWidth: heroCacheWidth,
                              ),
                            ),
                          ),
                        ),
                      const Positioned(
                        left: -2,
                        top: -2,
                        right: -2,
                        bottom: -2,
                        child: _CinemaShade(),
                      ),
                      Positioned(
                        left: (size.width * 0.04).clamp(28.0, 64.0),
                        right: (size.width * 0.04).clamp(28.0, 64.0),
                        bottom: (size.height * 0.06).clamp(34.0, 66.0),
                        child: Align(
                          alignment: Alignment.bottomLeft,
                          child: _CinemaCopy(
                            key: ValueKey(_cinemaItemKey(active, _index)),
                            item: active,
                            progress: _progressFor(active),
                          ),
                        ),
                      ),
                      if (widget.items.length > 1)
                        Positioned(
                          right: 28,
                          bottom: 28,
                          child: Row(
                            children: [
                              for (var i = 0; i < widget.items.length; i++)
                                GestureDetector(
                                  onTap: () => _setIndex(i),
                                  behavior: HitTestBehavior.opaque,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 8,
                                    ),
                                    child: AnimatedContainer(
                                      duration: DesktopMotion.of(
                                        context,
                                        const Duration(milliseconds: 500),
                                      ),
                                      curve: DesktopMotion.ease,
                                      width: i == _index ? 40 : 22,
                                      height: 3,
                                      decoration: BoxDecoration(
                                        color:
                                            i == _index
                                                ? Colors.white
                                                : Colors.white.withValues(
                                                  alpha: 0.30,
                                                ),
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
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
    );
  }

  MovieContinueWatching? _progressFor(MovieVideoItem item) {
    for (final entry in widget.continueWatching) {
      if (entry.id == item.id) {
        return entry;
      }
    }
    return null;
  }
}

class _CinemaShade extends StatelessWidget {
  const _CinemaShade();

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    Color(0xF2040709),
                    Color(0x66040709),
                    Color(0x00040709),
                  ],
                  stops: [0.0, 0.52, 1.0],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [Color(0xB3040709), Color(0x00040709)],
                  stops: [0.0, 0.45],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CinemaCopy extends ConsumerWidget {
  const _CinemaCopy({required this.item, this.progress, super.key});

  final MovieVideoItem item;
  final MovieContinueWatching? progress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final meta = _metaLine(context, item);
    final progressItem = progress;
    final progressLabel =
        progressItem == null
            ? l10n.videoSeriesFeatured.toUpperCase()
            : '${l10n.videoSectionContinueWatching.toUpperCase()} · '
                '${progressItem.progressPercent.round()}% · '
                '${l10n.videoHeroMinutesLeft(((progressItem.durationSeconds - progressItem.positionSeconds).clamp(0, progressItem.durationSeconds) / 60).round())}';
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 600),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          DesktopRise(
            duration: DesktopMotion.slow,
            child: Row(
              children: [
                DesktopChip(
                  _resolutionLabel(item),
                  solid: true,
                  tone: DesktopSkin.of(context).accent,
                ),
                const SizedBox(width: 8),
                DesktopChip(
                  item.mediaType == 'EPISODE'
                      ? l10n.videoSectionSeries
                      : l10n.videoHeroMovie,
                  tone: Colors.white,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          DesktopRise(
            delay: const Duration(milliseconds: 100),
            duration: DesktopMotion.slow,
            child: Text(
              progressLabel,
              style: DesktopType.eyebrow(Colors.white.withValues(alpha: 0.70)),
            ),
          ),
          const SizedBox(height: 6),
          DesktopRise(
            delay: const Duration(milliseconds: 200),
            duration: DesktopMotion.slow,
            child: Text(
              item.title,
              style: DesktopType.displayXl(
                Colors.white,
                MediaQuery.sizeOf(context).width,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (meta.isNotEmpty) ...[
            const SizedBox(height: 10),
            DesktopRise(
              delay: const Duration(milliseconds: 300),
              duration: DesktopMotion.slow,
              child: Text(
                meta,
                style: DesktopType.body(Colors.white.withValues(alpha: 0.80)),
              ),
            ),
          ],
          if ((item.overview ?? '').isNotEmpty) ...[
            const SizedBox(height: 12),
            DesktopRise(
              delay: const Duration(milliseconds: 400),
              duration: DesktopMotion.slow,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Text(
                  item.overview!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: DesktopType.body(
                    Colors.white.withValues(alpha: 0.72),
                  ).copyWith(height: 1.6),
                ),
              ),
            ),
          ],
          const SizedBox(height: 24),
          DesktopRise(
            delay: const Duration(milliseconds: 500),
            duration: DesktopMotion.slow,
            child: Row(
              children: [
                DesktopButton(
                  label:
                      progressItem == null
                          ? l10n.videoPlay
                          : l10n.videoHeroResume,
                  icon: DesktopIcons.play,
                  variant: DesktopButtonVariant.primary,
                  large: true,
                  onPressed: () => unawaited(_playHeroItem(context, ref, item)),
                ),
                const SizedBox(width: 10),
                DesktopButton(
                  label: l10n.desktopOpenDetails,
                  icon: DesktopIcons.info,
                  variant: DesktopButtonVariant.glass,
                  large: true,
                  onPressed: () => desktopPush(context, movieDetailRoute(item)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _metaLine(BuildContext context, MovieVideoItem item) {
  final preferZh = Localizations.localeOf(
    context,
  ).languageCode.toLowerCase().startsWith('zh');
  final parts = <String>[];
  if (item.rating != null) {
    parts.add('★ ${item.rating!.toStringAsFixed(1)}');
  }
  if (item.releaseDate != null) {
    parts.add('${item.releaseDate!.year}');
  }
  if (item.runtimeSeconds != null) {
    parts.add(_runtime(item.runtimeSeconds!));
  }
  parts.addAll(normalizeVideoGenres(item.genres, preferZh: preferZh).take(3));
  return parts.join(' · ');
}

DateTime _updatedAt(MovieVideoItem item) {
  return item.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
}

String _runtime(int seconds) {
  final hours = seconds ~/ 3600;
  final minutes = (seconds % 3600) ~/ 60;
  if (hours <= 0) {
    return '${minutes}m';
  }
  return '${hours}h ${minutes.toString().padLeft(2, '0')}m';
}

String _resolutionLabel(MovieVideoItem item) {
  final width = item.resolutionWidth ?? 0;
  if (width >= 3800) {
    return '4K · HDR';
  }
  if (width >= 1900) {
    return '1080p';
  }
  return item.videoCodec?.toUpperCase() ?? 'HD';
}

Future<void> _playHeroItem(
  BuildContext context,
  WidgetRef ref,
  MovieVideoItem item,
) async {
  if (item.id.isNotEmpty) {
    desktopPush(context, DesktopRoutes.moviePlay(item.id));
    return;
  }
  final seriesId = item.seriesId;
  if (seriesId == null || seriesId.isEmpty) {
    return;
  }
  try {
    final episodes = await ref.read(
      movieSeriesEpisodesProvider(seriesId).future,
    );
    if (!context.mounted) return;
    if (episodes.isNotEmpty) {
      final first = episodes.firstWhere(
        (ep) => ep.available,
        orElse: () => episodes.first,
      );
      desktopPush(context, DesktopRoutes.moviePlay(first.id));
      return;
    }
  } on Exception {
    if (!context.mounted) return;
  }
  desktopPush(context, movieSeriesDetailRoute(seriesId));
}

/// 样例 `desktop.css:310`：`.cin-slide.on .kb` 从 `scale(1.02)` 推到
/// `scale(1.14) translate(-1.5%, -1%)`，14s ease-out forwards。
///
/// 合并为单一 `Transform(filterQuality: FilterQuality.medium)` 并将
/// `RepaintBoundary` 置于最外层，消除双层嵌套变换与低清缓存拉伸造成的
/// 亚像素台阶抖动；退场时暂停并等 1250ms 淡出完成后再 `reset()`。
class _KenBurns extends StatefulWidget {
  const _KenBurns({required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  State<_KenBurns> createState() => _KenBurnsState();
}

class _KenBurnsState extends State<_KenBurns>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: DesktopMotion.kenBurns,
  );

  bool _started = false;
  Timer? _resetTimer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) {
      return;
    }
    _started = true;
    if (widget.active &&
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(covariant _KenBurns oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active == widget.active) {
      return;
    }
    if (widget.active) {
      _resetTimer?.cancel();
      _resetTimer = null;
      if (!(MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
        _controller.forward(from: 0);
      }
    } else {
      // 外层 AnimatedOpacity 淡出耗时 1200ms：先停在当前位置，等完全淡出后再复位，
      // 避免退场过程中突然弹回 scale(1.02) 造成视觉跳位。
      _controller.stop();
      _resetTimer?.cancel();
      _resetTimer = Timer(const Duration(milliseconds: 1250), () {
        if (mounted && !widget.active) {
          _controller.reset();
        }
      });
    }
  }

  @override
  void dispose() {
    _resetTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final height = constraints.maxHeight;
          return AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              final t = DesktopMotion.easeOut.transform(_controller.value);
              final scale = 1.02 + 0.12 * t;
              final dx = -0.015 * t * width;
              final dy = -0.01 * t * height;
              final matrix = Matrix4.diagonal3Values(scale, scale, 1.0)
                ..multiply(Matrix4.translationValues(dx, dy, 0.0));
              return Transform(
                alignment: Alignment.center,
                filterQuality: FilterQuality.medium,
                transform: matrix,
                child: child,
              );
            },
            child: widget.child,
          );
        },
      ),
    );
  }
}
