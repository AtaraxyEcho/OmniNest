part of 'desktop_photo_viewer_page.dart';

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.alignment,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.visible = true,
    this.horizontalInset = 20,
  });

  final Alignment alignment;
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool visible;
  final double horizontalInset;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: IgnorePointer(
        ignoring: !visible,
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: DesktopMotion.of(context, DesktopMotion.viewerChrome),
          alwaysIncludeSemantics: true,
          child: AnimatedPadding(
            duration: DesktopMotion.of(context, DesktopMotion.pane),
            curve: DesktopMotion.ease,
            padding: EdgeInsets.symmetric(horizontal: horizontalInset),
            // 对齐原型 desktop.css:350 `.vw-nav`：52×52 圆形半透毛玻璃底、静息 0.5 透明、悬停 1.1× 放大。
            child: DesktopHover(
              cursor: SystemMouseCursors.click,
              builder:
                  (context, hovered) => AnimatedScale(
                    scale: hovered ? 1.1 : 1.0,
                    duration: DesktopMotion.of(context, DesktopMotion.fast),
                    curve: DesktopMotion.ease,
                    child: AnimatedOpacity(
                      opacity: hovered ? 1.0 : 0.5,
                      duration: DesktopMotion.of(context, DesktopMotion.fast),
                      alwaysIncludeSemantics: true,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(
                            alpha: hovered ? 0.20 : 0.12,
                          ),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.16),
                          ),
                        ),
                        child: DesktopIconButton(
                          icon: icon,
                          size: 52,
                          iconSize: 26,
                          tooltip: tooltip,
                          onPressed: onPressed,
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

/// 将查看器舞台状态同步给跨 Navigator 过渡注册表，用于退出时缩回当前照片卡片。
extension _ViewerTransitionSync on _DesktopPhotoViewerPageState {
  void _syncTransitionStage(PhotoItem? photo) {
    if (photo == null) {
      DesktopPhotoTransitionRegistry.instance.clearViewerStage(this);
      return;
    }
    final width = photo.width;
    final height = photo.height;
    final ratio =
        (width != null && height != null && width > 0 && height > 0)
            ? width / height
            : null;
    DesktopPhotoTransitionRegistry.instance.updateViewerStage(
      this,
      DesktopPhotoViewerStageSnapshot(
        photoId: photo.id,
        coverUrl: photo.coverUrl,
        aspectRatio: ratio,
        infoOpen: _info,
        canFlyBack:
            !photo.isVideo &&
            !_motionPlaying &&
            _scale <= 1.05 &&
            (_rotation % 360 == 0),
        imageKey: _stageImageKey,
        stageHighResReady: _flightSettled,
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.photo,
    required this.index,
    required this.total,
    required this.info,
    required this.slideshow,
    required this.slideshowPaused,
    required this.slideshowIntervalSeconds,
    required this.visible,
    required this.favorite,
    required this.onClose,
    required this.onToggleInfo,
    required this.onToggleSlideshow,
    required this.onCycleSlideshowInterval,
    required this.onRotate,
    required this.onToggleFavorite,
    required this.onEdit,
    required this.onShare,
    required this.onDelete,
  });

  final PhotoItem photo;
  final int index;
  final int total;
  final bool info;
  final bool slideshow;
  final bool slideshowPaused;
  final int slideshowIntervalSeconds;
  final bool visible;
  final bool favorite;
  final VoidCallback onClose;
  final VoidCallback onToggleInfo;
  final VoidCallback onToggleSlideshow;
  final VoidCallback onCycleSlideshowInterval;
  final VoidCallback onRotate;
  final VoidCallback onToggleFavorite;
  final VoidCallback onEdit;
  final VoidCallback onShare;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    return Positioned(
      left: 0,
      right: 0,
      top: 0,
      child: IgnorePointer(
        ignoring: !visible,
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: DesktopMotion.of(context, DesktopMotion.viewerChrome),
          alwaysIncludeSemantics: true,
          child: SizedBox(
            height: 64,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // 样例 `.vw-top { background: linear-gradient(rgba(0,0,0,.6),
                // transparent) }`：暗纱只铺顶栏这一条，不压到照片上。
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x99000000), Color(0x00000000)],
                    ),
                  ),
                ),
                const DesktopWindowDragRegion(child: SizedBox.expand()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const DesktopMacOsTrafficLightGap(),
                      DesktopIconButton(
                        icon: DesktopIcons.left,
                        size: 40,
                        iconSize: 18,
                        tooltip: l10n.photosClose,
                        onPressed: onClose,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: IgnorePointer(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _placeLabel(photo) ?? photo.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: DesktopType.cardTitle(skin.text),
                              ),
                              Text(
                                photo.dateTaken != null
                                    ? '${l10n.desktopPhotosIndex(index + 1, total)} · ${_formatDateTime(photo.dateTaken!)}'
                                    : l10n.desktopPhotosIndex(index + 1, total),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: DesktopType.caption(skin.text3),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (slideshow) ...[
                        _SlideshowIntervalPill(
                          seconds: slideshowIntervalSeconds,
                          onTap: onCycleSlideshowInterval,
                        ),
                        const SizedBox(width: 6),
                      ],
                      DesktopIconButton(
                        icon:
                            slideshow && !slideshowPaused
                                ? DesktopIcons.pause
                                : DesktopIcons.play,
                        size: 36,
                        iconSize: 17,
                        active: slideshow,
                        tooltip: l10n.photosSlideshow,
                        onPressed: onToggleSlideshow,
                      ),
                      if (!photo.isVideo)
                        DesktopIconButton(
                          icon: DesktopIcons.rotate,
                          size: 36,
                          iconSize: 18,
                          tooltip: l10n.photosRotate,
                          onPressed: onRotate,
                        ),
                      DesktopConfirmPop(
                        active: favorite,
                        child: DesktopIconButton(
                          icon:
                              favorite
                                  ? DesktopIcons.heartFilled
                                  : DesktopIcons.heart,
                          size: 36,
                          iconSize: 18,
                          color: favorite ? DesktopPalette.liked : null,
                          tooltip: l10n.photosFavorite,
                          onPressed: onToggleFavorite,
                        ),
                      ),
                      if (!photo.isVideo)
                        DesktopIconButton(
                          icon: DesktopIcons.edit,
                          size: 36,
                          iconSize: 17,
                          tooltip: l10n.photosEdit,
                          onPressed: onEdit,
                        ),
                      DesktopIconButton(
                        icon: DesktopIcons.share,
                        size: 36,
                        iconSize: 17,
                        tooltip: l10n.filesShare,
                        onPressed: onShare,
                      ),
                      DesktopIconButton(
                        icon: DesktopIcons.trash,
                        size: 36,
                        iconSize: 17,
                        tooltip: l10n.photosDelete,
                        onPressed: onDelete,
                      ),
                      DesktopIconButton(
                        icon: DesktopIcons.info,
                        size: 36,
                        iconSize: 18,
                        active: info,
                        tooltip: l10n.desktopPhotosInfo,
                        onPressed: onToggleInfo,
                      ),
                    ],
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

/// 样例 `.ss-interval`：幻灯片切换间隔胶囊（3s / 5s / 8s / 12s）。
class _SlideshowIntervalPill extends StatelessWidget {
  const _SlideshowIntervalPill({required this.seconds, required this.onTap});

  final int seconds;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return DesktopHover(
      cursor: SystemMouseCursors.click,
      builder:
          (context, hovered) => DesktopPressScale(
            enabled: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: AnimatedContainer(
                duration: DesktopMotion.of(context, DesktopMotion.fast),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: hovered ? 0.16 : 0.10),
                  borderRadius: BorderRadius.circular(
                    DesktopMetrics.radiusPill,
                  ),
                  border: Border.all(
                    color: Colors.white.withValues(
                      alpha: hovered ? 0.28 : 0.16,
                    ),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(DesktopIcons.clock, size: 13, color: skin.text2),
                    const SizedBox(width: 5),
                    Text('${seconds}s', style: DesktopType.chip(skin.text)),
                  ],
                ),
              ),
            ),
          ),
    );
  }
}

/// 样例 `.vw-vig` + `.vw-cap` + `.vw-prog`：幻灯片编辑态底纱、左下大号衬线标题与底部 2px 进度线。
class _SlideshowEditorialOverlay extends StatelessWidget {
  const _SlideshowEditorialOverlay({
    required this.photo,
    required this.index,
    required this.total,
    required this.paused,
    required this.slideProgress,
  });

  final PhotoItem photo;
  final int index;
  final int total;
  final bool paused;
  final ValueListenable<double> slideProgress;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final preferZh = Localizations.localeOf(context).languageCode == 'zh';
    final place =
        photo.locationDisplay(preferZh: preferZh) ?? _placeLabel(photo);
    final title = (place != null && place.isNotEmpty) ? place : photo.title;
    final date = photo.dateTaken ?? photo.createdAt;
    final dateText =
        date == null
            ? null
            : '${date.year}-${date.month.toString().padLeft(2, '0')}-'
                '${date.day.toString().padLeft(2, '0')}';
    final counter =
        '${(index + 1).toString().padLeft(2, '0')} — '
        '${math.max(total, 1).toString().padLeft(2, '0')}'
        '${paused ? ' · ${l10n.photosPause}' : ''}';

    return Positioned.fill(
      child: IgnorePointer(
        child: Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.transparent,
                    Color(0xA6000000),
                  ],
                  stops: [0.0, 0.56, 1.0],
                ),
              ),
            ),
            Positioned(
              left: 44,
              right: 44,
              bottom: 36,
              child: AnimatedSwitcher(
                duration: DesktopMotion.of(context, DesktopMotion.pane),
                switchInCurve: DesktopMotion.ease,
                switchOutCurve: DesktopMotion.exitCurve,
                transitionBuilder: semanticsSafeFadeTransition,
                layoutBuilder: excludeExitingSemanticsStack,
                child: Column(
                  key: ValueKey<String>('ss-cap-${photo.id}-$paused'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      counter,
                      style: DesktopType.eyebrow(
                        Colors.white.withValues(alpha: 0.72),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.displayXl(
                        Colors.white,
                        MediaQuery.sizeOf(context).width,
                      ),
                    ),
                    if (dateText != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        dateText,
                        style: DesktopType.dense(
                          Colors.white.withValues(alpha: 0.70),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 2,
              child: ColoredBox(
                color: Colors.white.withValues(alpha: 0.14),
                child: AnimatedBuilder(
                  animation: slideProgress,
                  builder:
                      (context, _) => Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: slideProgress.value.clamp(0.0, 1.0),
                          child: ColoredBox(color: skin.accent),
                        ),
                      ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
