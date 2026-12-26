part of 'music_mobile_now_playing.dart';

/// 播放页第一页（样例 `cover-page`）：封面、曲名、进度自上而下流动，
/// 五控制行与底部工具行沉在页尾。歌词预览块与封面投影已按原型删除。
class _MobileCoverPage extends StatelessWidget {
  const _MobileCoverPage({
    required this.item,
    required this.track,
    required this.lyrics,
    required this.player,
    required this.enabled,
    required this.isPlaying,
    required this.playMode,
    required this.onShowLyrics,
    required this.onToggleFavorite,
    required this.onRequestPlayMode,
    required this.onSeek,
    required this.onPrevious,
    required this.onNext,
    required this.onTogglePlayback,
    required this.onOpenSettings,
    required this.onOpenQueue,
    this.isTabletSplitStage = false,
  });

  final MusicPlayableItem? item;
  final MusicTrack? track;
  final List<MusicLyricLine> lyrics;
  final MusicAudioPlayback player;
  final bool enabled;
  final bool isPlaying;
  final MusicPlayMode playMode;
  final bool isTabletSplitStage;
  final VoidCallback onShowLyrics;
  final VoidCallback? onToggleFavorite;
  final void Function(MusicPlayMode mode) onRequestPlayMode;

  /// 进度跳转经播放会话，避免与切歌加载竞争。
  final Future<void> Function(Duration position) onSeek;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onTogglePlayback;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenQueue;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = MediaQuery.sizeOf(context);
        final landscape = constraints.maxWidth > constraints.maxHeight;
        final shortLandscape =
            viewport.height <= ResponsiveBreakpoints.shortLandscapeMaxHeight &&
            landscape;
        // 仅在非外部双栏舞台时启用单页内左右分栏，防止宽横屏平板左栏被二次劈裂成三栏。
        final tabletLandscape =
            !isTabletSplitStage &&
            landscape &&
            ResponsiveBreakpoints.isTabletViewport(viewport);
        if (shortLandscape || tabletLandscape) {
          final coverSize =
              (shortLandscape
                      ? math.min(
                        190.0,
                        math.max(120.0, constraints.maxHeight - 28.0),
                      )
                      : math
                          .min(
                            400.0,
                            math.min(
                              constraints.maxHeight - 96.0,
                              constraints.maxWidth * 0.42,
                            ),
                          )
                          .clamp(180.0, 400.0))
                  .toDouble();
          final splitGap =
              tabletLandscape
                  ? (constraints.maxWidth * 0.045).clamp(24.0, 56.0)
                  : 28.0;
          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: tabletLandscape ? 1040.0 : 720.0,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _MobileArtwork(
                    track: track,
                    coverSize: coverSize,
                    isPlaying: isPlaying,
                    onShowLyrics: onShowLyrics,
                  ),
                  SizedBox(width: splitGap),
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const ClampingScrollPhysics(),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _MobileTrackHeader(
                            item: item,
                            track: track,
                            onToggleFavorite: onToggleFavorite,
                            compact: shortLandscape,
                          ),
                          if (tabletLandscape && !isTabletSplitStage)
                            _MobileLyricPeekPill(
                              lyrics: lyrics,
                              player: player,
                              onTap: onShowLyrics,
                            ),
                          _MobileProgress(
                            player: player,
                            enabled: enabled,
                            onSeek: onSeek,
                          ),
                          _MobileTransportRow(
                            enabled: enabled,
                            isPlaying: isPlaying,
                            playMode: playMode,
                            onRequestPlayMode: onRequestPlayMode,
                            onPrevious: onPrevious,
                            onNext: onNext,
                            onTogglePlayback: onTogglePlayback,
                            onOpenQueue: onOpenQueue,
                            primaryDiameter: tabletLandscape ? 72.0 : 52.0,
                            compactButtons: shortLandscape,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }
        // 原型 .np-cover：封面区 flex:1 居中吃满剩余高度，信息/进度/五键
        // 固定沉底；矮屏 <=640px 启用紧凑尺寸，宽屏竖向按 560/640px 居中限宽。
        final shortPortrait = constraints.maxHeight <= 640;
        final maxColumnWidth =
            ResponsiveBreakpoints.isTabletViewport(viewport) ? 640.0 : 560.0;
        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxColumnWidth),
            child: Column(
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, artConstraints) {
                      // 原型 `.np-stage` 只受容器宽高限制，封面随可用区域自然放大。
                      final side =
                          math
                              .min(
                                artConstraints.maxWidth,
                                artConstraints.maxHeight,
                              )
                              .toDouble();
                      return Center(
                        child: _MobileArtwork(
                          track: track,
                          coverSize: side,
                          isPlaying: isPlaying,
                          onShowLyrics: onShowLyrics,
                        ),
                      );
                    },
                  ),
                ),
                _MobileTrackHeader(
                  item: item,
                  track: track,
                  onToggleFavorite: onToggleFavorite,
                  compact: shortPortrait,
                ),
                if (!isTabletSplitStage)
                  _MobileLyricPeekPill(
                    player: player,
                    lyrics: lyrics,
                    onTap: onShowLyrics,
                  ),
                _MobileProgress(
                  player: player,
                  enabled: enabled,
                  onSeek: onSeek,
                ),
                _MobileTransportRow(
                  enabled: enabled,
                  isPlaying: isPlaying,
                  playMode: playMode,
                  onRequestPlayMode: onRequestPlayMode,
                  onPrevious: onPrevious,
                  onNext: onNext,
                  onTogglePlayback: onTogglePlayback,
                  onOpenQueue: onOpenQueue,
                  primaryDiameter: shortPortrait ? 62.0 : 72.0,
                  compactButtons: shortPortrait,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 播放页第二页（样例 `lyrics-page`）：可点击曲目头（返回封面页）+ 整屏歌词
///（居中/左对齐衬线体、在读行放大读色、上下渐隐）+ 底部控制坞。
class _MobileLyricsPage extends StatelessWidget {
  const _MobileLyricsPage({
    required this.item,
    required this.player,
    required this.track,
    required this.lyrics,
    required this.lyricsLoadFailed,
    required this.lyricSettings,
    required this.scrollMode,
    required this.translationEnabled,
    required this.onBackToCover,
    required this.onToggleFavorite,
    required this.onToggleTranslation,
    required this.onScrollAtTopChanged,
    required this.trackOffsetMs,
    required this.onAdjustLyricOffset,
    required this.onTogglePlayback,
    required this.onPrevious,
    required this.onNext,
    required this.onSeek,
    required this.enabled,
    required this.isPlaying,
    required this.playMode,
    required this.onRequestPlayMode,
    required this.onOpenQueue,
    required this.lyricSpec,
    this.isTabletSplitStage = false,
  });

  final MusicPlayableItem? item;
  final MusicAudioPlayback player;
  final MusicTrack? track;
  final List<MusicLyricLine> lyrics;
  final bool isTabletSplitStage;
  final bool lyricsLoadFailed;

  /// 复刻级歌词参数：注入后启用样例的距离透明度阶梯、景深模糊
  /// `blur(d*0.6px)` 与当前行强调色光晕（spec == null 时这些都关闭）。
  final MusicLyricSpec? lyricSpec;
  final PortalLyricVisualSettings lyricSettings;
  final bool scrollMode;
  final bool translationEnabled;
  final VoidCallback onBackToCover;
  final VoidCallback? onToggleFavorite;
  final VoidCallback onToggleTranslation;
  final ValueChanged<bool> onScrollAtTopChanged;
  final int? trackOffsetMs;
  final void Function(int deltaMs)? onAdjustLyricOffset;
  final VoidCallback onTogglePlayback;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final Future<void> Function(Duration position) onSeek;

  /// 歌词页底部控制坞与封面页共用同一套进度/五键控件，
  /// 样例 `.np-lyr-foot` 两页都有完整进度条 + 时间 + 5 键。
  final bool enabled;
  final bool isPlaying;
  final MusicPlayMode playMode;
  final void Function(MusicPlayMode mode) onRequestPlayMode;

  /// 原型 5 键右端是队列入口，歌词页与封面页共用。
  final VoidCallback onOpenQueue;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = MediaQuery.sizeOf(context);
        final isTablet = ResponsiveBreakpoints.isTabletViewport(viewport);
        final landscape = constraints.maxWidth > constraints.maxHeight;
        // 严格对齐原型 nowplaying.css:115-124 `.np-lyr`：平板竖屏限宽 640px、横屏限宽 720px 居中。
        if (isTablet) {
          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: landscape ? 720 : 640),
              child: _buildNarrow(context),
            ),
          );
        }
        return _buildNarrow(context);
      },
    );
  }

  Widget _buildNarrow(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final track = this.track;
    final env = context.env;
    final viewport = MediaQuery.sizeOf(context);
    final shortLandscape =
        viewport.height <= ResponsiveBreakpoints.shortLandscapeMaxHeight &&
        viewport.width > viewport.height;
    return Padding(
      padding: EdgeInsets.fromLTRB(0, shortLandscape ? 0 : 4, 0, 2),
      child: Column(
        children: [
          if (!shortLandscape && !isTabletSplitStage) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: onBackToCover,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 4,
                        ),
                        child: Row(
                          children: [
                            SizedBox.square(
                              dimension: 52,
                              child: MusicDeckArtwork(
                                title: track?.title ?? '',
                                imageUrl: track?.coverUrl,
                                borderRadius: 13,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    track?.title ?? l10n.musicNotPlaying,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: env.ink,
                                      fontFamily: AppTypography.serifFamily,
                                      fontFamilyFallback:
                                          AppTypography.serifFamilyFallback,
                                      // ignore: font_size_whitelist
                                      fontSize: 22,
                                      fontWeight: FontWeight.w400,
                                      height: 1.1,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    track == null
                                        ? l10n.musicDeckSelectTrack
                                        : track.artistName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: env.inkMuted,
                                      fontSize: AppTypography.bodySmall,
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
                  if (item?.ref is LocalMusicRef) ...[
                    const SizedBox(width: 8),
                    _CoralHeartButton(
                      diameter: 40,
                      iconSize: 19,
                      favorite: track?.favorite == true,
                      tooltip:
                          track?.favorite == true
                              ? l10n.musicUnfavorite
                              : l10n.musicFavorite,
                      onPressed: onToggleFavorite,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          Expanded(
            child: NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (notification.metrics.axis == Axis.vertical) {
                  onScrollAtTopChanged(notification.metrics.pixels <= 0.5);
                }
                return false;
              },
              child: MusicImmersiveLyrics(
                palette: MusicImmersivePalette.digital,
                player: player,
                track: track,
                lyrics: lyrics,
                lyricsLoadFailed: lyricsLoadFailed,
                lyricSpec: lyricSpec,
                scale: 0.86,
                // 对齐原型：移动端整屏歌词左对齐大号衬线体。
                textAlign: TextAlign.start,
                blockAnchor: Alignment.centerLeft,
                lyricSettings: lyricSettings,
                scrollMode: scrollMode,
                // 样例歌词页是衬线体，与封面页的衬线曲名同一身份。
                fontFamily: AppTypography.serifFamily,
                fontFamilyFallback: AppTypography.serifFamilyFallback,
                lineWidthFactor: 0.94,
                trackOffsetMs: trackOffsetMs,
                onAdjustLyricOffset: onAdjustLyricOffset,
                onTogglePlayback: onTogglePlayback,
                onPrevious: onPrevious,
                onNext: onNext,
                onSeek: onSeek,
              ),
            ),
          ),
          // 样例 `.np-lyr-foot`：手机/平板竖屏独立歌词页底部呈现进度条与五键；
          // 平板横屏真双栏舞台左栏已有完整控制区，右栏仅保留纯净全高同步歌词流避免重复控制条。
          if (!isTabletSplitStage) ...[
            _MobileProgress(player: player, enabled: enabled, onSeek: onSeek),
            _MobileTransportRow(
              enabled: enabled,
              isPlaying: isPlaying,
              playMode: playMode,
              onRequestPlayMode: onRequestPlayMode,
              onPrevious: onPrevious,
              onNext: onNext,
              onTogglePlayback: onTogglePlayback,
              onOpenQueue: onOpenQueue,
              primaryDiameter: shortLandscape ? 48.0 : 66.0,
              sideDiameterOverride: shortLandscape ? 42 : 52,
              sideIconSize: shortLandscape ? 22 : 26,
              compactButtons:
                  shortLandscape ||
                  (viewport.width > viewport.height && viewport.width < 760),
            ),
          ],
        ],
      ),
    );
  }
}

/// 用户未改色时跟随当前曲目的封面色相；缺省封面色相回落主题强调色。
///
/// 默认纯白作为跟随标记，和歌词渲染层使用同一判据，保留用户显式设置的颜色。
PortalLyricVisualSettings _mobileLyricSettings(
  PortalLyricVisualSettings settings, {
  required Color followCoverColor,
}) {
  final fallback = PortalLyricVisualSettings.defaults.currentPaint;
  final current = settings.currentPaint;
  final untouched =
      current.mode == fallback.mode &&
      current.primary == fallback.primary &&
      current.secondary == fallback.secondary;
  if (!untouched) {
    return settings;
  }
  return settings.copyWith(
    currentPaint: LyricPaint.solid(followCoverColor.toARGB32()),
  );
}

/// 移动端歌词复刻参数：左侧布局提供距离阶梯/景深/光晕，字号另覆写。
///
/// 两侧布局的基准字号是 44px（桌面宽屏口径），照搬到 320–390 宽会把整句
/// 折成两行、破坏"一行一句"的观感。原型移动端用 `32px × scale(.855) ≈ 27px`，
/// 这里按同一口径传 [activeFontSizePx]，让景深与光晕生效而排版不变形。
MusicLyricSpec _mobileLyricSpec(
  PortalMusicVisualizerSettings visual,
  Color glowColor,
) {
  final lyrics = visual.lyrics;
  // 原型最终级联：所有句都按 30px 基准缩放，当前句再放大 1.06 倍。
  // 外观设置的字号滑杆按各自基准等比参与，不再把用户调节硬编码掉。
  final activePx = (30 * (lyrics.currentFontSizePx / 30)).round().clamp(16, 72);
  final inactivePx = (30 * (lyrics.fontSizePx / 18)).round().clamp(10, 64);
  return resolveMusicLyricSpec(
    PortalMusicLayout.left,
    // 对齐原型 NowPlaying 30px 基准字号，不按 0.86 二次缩成 25.8px。
    1.0,
    activeFontSizePx: activePx,
    inactiveFontSizePx: inactivePx,
    inactiveOpacity: lyrics.inactiveOpacity,
    lineSpacing: lyrics.lineSpacing,
    // 时间标签在移动端全屏歌词里会挤掉正文高度，保持关闭。
    timeTagEnabled: false,
    deckEnabled: false,
    mobilePrototypeStyle: true,
    glowEnabled: lyrics.glowEnabled,
    lyricFade: lyrics.fadePercent / 100,
    activeLineGlowColor: glowColor,
  );
}

/// 封面卡（样例 `player-art`）：圆角方形封面 + LOSSLESS 徽标。
///
/// 原型已删除封面重投影（暗背景下的 `0 25px 65px` 会糊成一条黑带）与
/// 频谱条，只保留徽标；点封面即跳到整屏歌词页，横滑仍可翻页。
class _MobileArtwork extends StatelessWidget {
  const _MobileArtwork({
    required this.track,
    required this.coverSize,
    required this.isPlaying,
    required this.onShowLyrics,
  });

  final MusicTrack? track;
  final double coverSize;
  final bool isPlaying;
  final VoidCallback onShowLyrics;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Semantics(
        button: true,
        label: AppLocalizations.of(context).musicNowPlayingLyrics,
        child: GestureDetector(
          onTap: onShowLyrics,
          child: AnimatedScale(
            scale: isPlaying ? 1.0 : 0.92,
            duration: MotionToken.reduced(context, MotionToken.coverPause),
            curve: MotionToken.easeOutMobile,
            child: AnimatedSwitcher(
              duration: MotionToken.reduced(context, MotionToken.pageSwitch),
              switchInCurve: MotionToken.curve,
              // 退场子树排除语义，避免与入场子树同批更新触发桥失败。
              layoutBuilder: excludeExitingSemanticsStack,
              transitionBuilder: semanticsSafeFadeTransition,
              child: DecoratedBox(
                key: ValueKey<String?>('mobile-cover-${track?.id}'),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      // polarity-stable：压在封面影像上的高光描边，两极性同值。
                      color: Colors.white.withValues(alpha: 0.08),
                      blurRadius: 0,
                      spreadRadius: 1,
                    ),
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.45),
                      blurRadius: 20,
                      spreadRadius: -8,
                      offset: Offset(0, 10),
                    ),
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.6),
                      blurRadius: 56,
                      spreadRadius: -22,
                      offset: Offset(0, 36),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: SizedBox.square(
                    dimension: coverSize,
                    child:
                        track == null
                            ? const MusicDeckArtwork(
                              title: '',
                              imageUrl: null,
                              borderRadius: 0,
                            )
                            : Hero(
                              tag: 'music-now-playing-cover-${track!.id}',
                              child: MusicDeckArtwork(
                                title: track!.title,
                                imageUrl: track!.coverUrl,
                                borderRadius: 0,
                              ),
                            ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 曲目信息行（样例 `track-meta`）：酸绿眉标 + 衬线曲名 + 艺人 · 专辑 + 收藏。
class _MobileTrackHeader extends StatelessWidget {
  const _MobileTrackHeader({
    required this.item,
    required this.track,
    required this.onToggleFavorite,
    this.compact = false,
  });

  final MusicPlayableItem? item;
  final MusicTrack? track;
  final VoidCallback? onToggleFavorite;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding:
          compact
              ? const EdgeInsets.fromLTRB(2, 4, 2, 8)
              : const EdgeInsets.fromLTRB(2, 16, 2, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.musicNowPlayingEyebrow.toUpperCase(),
                  style: TextStyle(
                    color: context.env.accent,
                    fontSize: AppTypography.labelMicro,
                    letterSpacing: 2.0,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  track?.title ?? l10n.musicNotPlaying,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.env.ink,
                    fontFamily: AppTypography.serifFamily,
                    fontFamilyFallback: AppTypography.serifFamilyFallback,
                    // ignore: font_size_whitelist
                    fontSize: compact ? 20 : 38,
                    letterSpacing: -0.3,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  track == null
                      ? l10n.musicDeckSelectTrack
                      : '${track!.artistName} · ${track!.albumTitle}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.env.inkMuted,
                    // ignore: font_size_whitelist
                    fontSize: 13.5,
                  ),
                ),
              ],
            ),
          ),
          if (item?.ref is LocalMusicRef)
            _CoralHeartButton(
              favorite: track?.favorite == true,
              tooltip:
                  track?.favorite == true
                      ? l10n.musicUnfavorite
                      : l10n.musicFavorite,
              onPressed: onToggleFavorite,
            ),
        ],
      ),
    );
  }
}

/// 封面页单行歌词预览胶囊（原型 `.np-peek`）：整宽胶囊，左衬线歌词 + 右尖角图标。
class _MobileLyricPeekPill extends StatelessWidget {
  const _MobileLyricPeekPill({
    required this.player,
    required this.lyrics,
    required this.onTap,
  });

  final MusicAudioPlayback player;
  final List<MusicLyricLine> lyrics;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 原型 `App.tsx`: 无歌词时隐藏封面页歌词预览胶囊（`lines.length > 0` 才渲染）。
    if (lyrics.isEmpty) {
      return const SizedBox.shrink();
    }
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    return MusicThrottledPositionBuilder(
      player: player,
      builder: (context, position) {
        final resolved = _resolveActiveLine(lyrics, position);
        final line = resolved.isEmpty ? lyrics.first.text : resolved;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Semantics(
            button: true,
            label: l10n.musicNowPlayingLyrics,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: MobileEnvBlur(
                sigma: 16,
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: onTap,
                  child: Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.fromLTRB(18, 8, 14, 8),
                    decoration: BoxDecoration(
                      color: env.surfaceTint,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: env.line09),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            line,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              // 原型 .np-peek 用强调色衬线体，而不是中性白。
                              color: env.accentInk,
                              fontFamily: AppTypography.serifFamily,
                              fontFamilyFallback:
                                  AppTypography.serifFamilyFallback,
                              // ignore: font_size_whitelist
                              fontSize: 20,
                              height: 1.2,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        OmniIcon(
                          icon: OmniIcons.chevron,
                          size: 16,
                          color: env.inkMuted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  String _resolveActiveLine(List<MusicLyricLine> lines, Duration position) {
    if (lines.isEmpty) {
      return '';
    }
    var current = lines.first.text.trim();
    for (final line in lines) {
      if (line.position <= position) {
        final text = line.text.trim();
        if (text.isNotEmpty) {
          current = text;
        }
      } else {
        break;
      }
    }
    return current;
  }
}
