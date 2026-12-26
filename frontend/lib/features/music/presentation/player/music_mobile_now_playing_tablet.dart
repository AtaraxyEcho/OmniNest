part of 'music_mobile_now_playing.dart';

/// 平板播放详情页的共享歌词/队列面板：
/// 横屏用于右栏通高展示，竖屏用于下半区全宽展示；
/// 分段栏右侧内联「译」与歌词样式入口，消除底部控制栏对歌词区的侵占。
class _TabletLyricsQueuePane extends StatelessWidget {
  const _TabletLyricsQueuePane({
    required this.showQueue,
    required this.onSelectQueue,
    required this.queueItems,
    required this.currentKey,
    required this.onPickQueueIndex,
    required this.lyricsPage,
    required this.hasLyrics,
    required this.hasTranslation,
    required this.translationEnabled,
    required this.onToggleTranslation,
    required this.onOpenLyricStyle,
  });

  final bool showQueue;
  final ValueChanged<bool> onSelectQueue;
  final List<MusicPlayableItem> queueItems;
  final String? currentKey;
  final ValueChanged<int> onPickQueueIndex;
  final Widget lyricsPage;
  final bool hasLyrics;
  final bool hasTranslation;
  final bool translationEnabled;
  final VoidCallback onToggleTranslation;
  final VoidCallback onOpenLyricStyle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
          child: Row(
            children: [
              MobileSegmentedControl<bool>(
                values: const <bool>[false, true],
                selected: showQueue,
                tabletFloatingPills: true,
                onDarkStage: true,
                labelBuilder:
                    (isQueue) =>
                        isQueue
                            ? l10n.musicQueueTitle
                            : l10n.musicNowPlayingLyrics,
                onSelected: onSelectQueue,
              ),
              const Spacer(),
              if (showQueue && queueItems.isNotEmpty)
                Text(
                  l10n.musicDeckTrackCount(queueItems.length),
                  style: TextStyle(
                    color: env.inkMuted,
                    fontSize: AppTypography.labelSmall,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              if (!showQueue) ...[
                if (hasTranslation || hasLyrics) ...[
                  _MobileTranslationChip(
                    active: hasTranslation && translationEnabled,
                    enabled: hasTranslation,
                    onTap: hasTranslation ? onToggleTranslation : null,
                  ),
                  const SizedBox(width: 8),
                ],
                _MobileLyricStyleButton(onPressed: onOpenLyricStyle),
              ],
            ],
          ),
        ),
        Expanded(
          child:
              showQueue
                  ? (queueItems.isEmpty
                      ? Center(
                        child: Text(
                          l10n.musicQueueEmpty,
                          style: TextStyle(
                            color: env.inkMuted,
                            fontSize: AppTypography.bodyMedium,
                          ),
                        ),
                      )
                      : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                        itemCount: queueItems.length,
                        itemBuilder: (ctx, idx) {
                          final qItem = queueItems[idx];
                          final isCur = qItem.playableKey == currentKey;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Material(
                              color:
                                  isCur
                                      ? env.ink.withValues(alpha: 0.12)
                                      : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                splashFactory: NoSplash.splashFactory,
                                hoverColor: env.ink.withValues(alpha: 0.06),
                                onTap: () {
                                  OmniHaptic.tap();
                                  onPickQueueIndex(idx);
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 24,
                                        child: Center(
                                          child:
                                              isCur
                                                  ? MusicPlayingBars(
                                                    color: env.accent,
                                                    size: 13,
                                                    active: true,
                                                  )
                                                  : Text(
                                                    '${idx + 1}',
                                                    style: TextStyle(
                                                      color: env.inkMuted,
                                                      fontSize:
                                                          AppTypography
                                                              .labelSmall,
                                                      fontFeatures: const [
                                                        FontFeature.tabularFigures(),
                                                      ],
                                                    ),
                                                  ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      SizedBox.square(
                                        dimension: 40,
                                        child: MusicDeckArtwork(
                                          title: qItem.track.title,
                                          imageUrl:
                                              qItem.track.listCoverUrl ??
                                              qItem.track.coverUrl,
                                          borderRadius: 8,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              qItem.track.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color:
                                                    isCur
                                                        ? env.accent
                                                        : env.ink,
                                                fontSize:
                                                    AppTypography.bodyMedium,
                                                fontWeight:
                                                    isCur
                                                        ? FontWeight.w700
                                                        : FontWeight.w500,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              qItem.track.artistName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: env.inkMuted,
                                                fontSize:
                                                    AppTypography.labelSmall,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        qItem.track.durationText,
                                        style: TextStyle(
                                          color: env.inkMuted,
                                          fontSize: AppTypography.labelSmall,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ))
                  : lyricsPage,
        ),
      ],
    );
  }
}

/// 平板竖屏沉浸舞台：上半区左封面 + 右播控，下半区常驻全宽歌词/队列，
/// 免去手机式的水平翻页，避免平板竖屏退化成四周留白的放大手机页。
class _TabletPortraitImmersiveStage extends StatelessWidget {
  const _TabletPortraitImmersiveStage({
    required this.pullController,
    required this.item,
    required this.track,
    required this.player,
    required this.enabled,
    required this.isPlaying,
    required this.playMode,
    required this.onToggleFavorite,
    required this.onRequestPlayMode,
    required this.onSeek,
    required this.onPrevious,
    required this.onNext,
    required this.onTogglePlayback,
    required this.onOpenSettings,
    required this.onOpenQueue,
    required this.bottomPane,
  });

  final MusicMobileNowPlayingPullController pullController;
  final MusicPlayableItem? item;
  final MusicTrack? track;
  final MusicAudioPlayback player;
  final bool enabled;
  final bool isPlaying;
  final MusicPlayMode playMode;
  final VoidCallback? onToggleFavorite;
  final void Function(MusicPlayMode mode) onRequestPlayMode;
  final Future<void> Function(Duration position) onSeek;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onTogglePlayback;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenQueue;
  final Widget bottomPane;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final vp = MediaQuery.sizeOf(context);
    final coverSize = (vp.width * 0.28).clamp(180.0, 236.0);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MusicMobileNowPlayingPullDetector(
              pullController: pullController,
              allowDrag: true,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(26, 10, 26, 18),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _MobileArtwork(
                      track: track,
                      coverSize: coverSize,
                      isPlaying: isPlaying,
                      onShowLyrics: null,
                    ),
                    const SizedBox(width: 26),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _MobileTrackHeader(
                            item: item,
                            track: track,
                            onToggleFavorite: onToggleFavorite,
                            compact: false,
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
                            showQueueButton: false,
                            trailingActionIcon: OmniIcons.clock,
                            trailingActionTooltip: l10n.musicPlaybackSettings,
                            onTrailingAction: onOpenSettings,
                            primaryDiameter: 56.0,
                            sideDiameterOverride: 44.0,
                            sideIconSize: 22.0,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 26),
              child: Container(height: 1, color: env.line09),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: bottomPane,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 手机顶栏居中页面切换胶囊（封面 / 歌词）：兼作页面位置指示与一键直达入口。
class _MobileTopPageToggle extends StatelessWidget {
  const _MobileTopPageToggle({
    required this.selected,
    required this.onSelected,
  });

  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: MobileEnvBlur(
        sigma: 14,
        child: Container(
          height: 36,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: env.ink.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: env.line10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _MobileTopPageTab(
                key: const ValueKey('mobile-np-tab-cover'),
                label: l10n.musicNowPlayingArtwork,
                active: selected == _musicCoverPage,
                onTap: () => onSelected(_musicCoverPage),
              ),
              _MobileTopPageTab(
                key: const ValueKey('mobile-np-tab-lyrics'),
                label: l10n.musicNowPlayingLyrics,
                active: selected == _musicLyricPage,
                onTap: () => onSelected(_musicLyricPage),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MobileTopPageTab extends StatelessWidget {
  const _MobileTopPageTab({
    required this.label,
    required this.active,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Semantics(
      button: true,
      selected: active,
      label: label,
      child: GestureDetector(
        onTap: () {
          OmniHaptic.tap();
          onTap();
        },
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: MotionToken.reduced(context, MotionToken.fast),
          curve: MotionToken.easeOutMobile,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color:
                active ? env.ink.withValues(alpha: 0.18) : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: active ? env.ink : env.inkMuted,
              fontSize: AppTypography.labelSmall,
              fontWeight: active ? FontWeight.w600 : FontWeight.w500,
              height: 1.0,
            ),
          ),
        ),
      ),
    );
  }
}

/// 移动/平板歌词页「译」开关胶囊：补齐已接线但未渲染的译文切换入口。
class _MobileTranslationChip extends StatelessWidget {
  const _MobileTranslationChip({
    required this.active,
    required this.onTap,
    this.enabled = true,
  });

  final bool active;
  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final badge = l10n.desktopNpTranslationBadge;
    final tooltip =
        active ? l10n.desktopNpHideTranslation : l10n.desktopNpShowTranslation;
    return Semantics(
      button: true,
      enabled: enabled,
      toggled: active,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: GestureDetector(
          key: const ValueKey('mobile-np-translation'),
          onTap:
              enabled && onTap != null
                  ? () {
                    OmniHaptic.tap();
                    onTap!();
                  }
                  : null,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: MotionToken.reduced(context, MotionToken.fast),
            curve: MotionToken.easeOutMobile,
            height: 34,
            constraints: const BoxConstraints(minWidth: 36),
            padding: const EdgeInsets.symmetric(horizontal: 11),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color:
                  !enabled
                      ? env.ink.withValues(alpha: 0.04)
                      : active
                      ? env.accent.withValues(alpha: 0.18)
                      : env.ink.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color:
                    !enabled
                        ? env.line09
                        : active
                        ? env.accent.withValues(alpha: 0.60)
                        : env.line10,
              ),
            ),
            child: Text(
              badge,
              style: TextStyle(
                color:
                    !enabled
                        ? env.inkFaint
                        : active
                        ? env.accentInk
                        : env.inkMuted,
                fontSize: AppTypography.labelSmall,
                fontWeight: FontWeight.w600,
                height: 1.0,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 歌词专属样式/字号快速入口（Aa 排版胶囊）：直达外观抽屉的歌词标签。
class _MobileLyricStyleButton extends StatelessWidget {
  const _MobileLyricStyleButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    return Tooltip(
      message: l10n.musicNpActionAppearance,
      child: Semantics(
        button: true,
        label: l10n.musicNpActionAppearance,
        child: GestureDetector(
          key: const ValueKey('mobile-np-lyric-style'),
          onTap: () {
            OmniHaptic.tap();
            onPressed();
          },
          behavior: HitTestBehavior.opaque,
          child: Container(
            height: 34,
            constraints: const BoxConstraints(minWidth: 36),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: env.ink.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: env.line10),
            ),
            child: Text(
              'Aa',
              style: TextStyle(
                color: env.inkMuted,
                fontFamily: AppTypography.serifFamily,
                fontFamilyFallback: AppTypography.serifFamilyFallback,
                fontSize: AppTypography.labelMedium,
                fontWeight: FontWeight.w600,
                height: 1.0,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
