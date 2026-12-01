part of 'photo_detail_page.dart';

extension _PhotoDetailStage on _PhotoDetailBodyState {
  Widget _buildPhotoStage(
    BuildContext context,
    PhotoItem photo,
    int index,
    int total, {
    required EdgeInsets stagePadding,
    required double badgeBottom,
    required double imageRadius,
    required bool hosted,
    required bool compact,
  }) {
    final imageUrl = photo.sourceUrl ?? photo.coverUrl;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final viewBackground =
        hosted
            ? photoViewerHostedStageColor
            : isDark
            ? FramePalette.viewerBg
            : context.photosColors.surfaceContainerLow;
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;
    final turns = index == _currentPage ? _quarterTurns : 0;
    final stageContent = Padding(
      // 舞台留白由调用方按形态给定：工位四周 40/56/40/24，
      // 托管按样例 photo-stage 窄留白并避开横幅与动作行。
      padding: stagePadding,
      child: Center(
        child: AnimatedScale(
          scale: _motionHoldPlaying ? 1.02 : 1.0,
          duration: MotionToken.reduced(context, MotionToken.pageSwitch),
          curve: MotionToken.curve,
          child:
              hasImage
                  ? photo.isVideo
                      ? ClipRRect(
                        borderRadius: BorderRadius.circular(imageRadius),
                        child: PhotoVideoPlayer(
                          key: ValueKey('photo-video-${photo.id}'),
                          url: resolveServerApiUrl(
                            ref.read(appEnvironmentProvider)?.apiBaseUrl ?? '',
                            imageUrl,
                          ),
                          onError: _handlePhotoVideoPlayError,
                        ),
                      )
                      : Hero(
                        tag: 'photo-cover-${photo.id}',
                        // Default Material flight + InteractiveViewer
                        // Transform can leave a diagonal white seam.
                        // Fly the destination child without extra chrome.
                        flightShuttleBuilder:
                            (
                              flightContext,
                              animation,
                              flightDirection,
                              fromHeroContext,
                              toHeroContext,
                            ) => (toHeroContext.widget as Hero).child,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(imageRadius),
                          clipBehavior: Clip.hardEdge,
                          child: SizedBox.expand(
                            child: RotatedBox(
                              quarterTurns: turns,
                              child: _ProgressivePhotoImage(photo: photo),
                            ),
                          ),
                        ),
                      )
                  : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.photo_outlined,
                        color: context.photosColors.onSurfaceVariant.withValues(
                          alpha: 0.4,
                        ),
                        size: 64,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        photo.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: context.photosColors.onSurfaceVariant,
                          fontSize: AppTypography.titleMedium,
                        ),
                      ),
                    ],
                  ),
        ),
      ),
    );

    return Stack(
      children: [
        Positioned.fill(
          child: PhotoDetailGestureStage(
            key: ValueKey('photo-stage-${photo.id}'),
            backgroundColor: viewBackground,
            zoomEnabled: hasImage && !photo.isVideo,
            quarterTurns: turns,
            onTapStage: _toggleChrome,
            onDismiss: _closeViewer,
            onZoomChanged: _setZoomed,
            onLongPressStart:
                photo.isMotionReady ? (_) => _setMotionHold(true) : null,
            onLongPressEnd:
                photo.isMotionReady ? (_) => _setMotionHold(false) : null,
            onLongPressCancel:
                photo.isMotionReady ? () => _setMotionHold(false) : null,
            child: stageContent,
          ),
        ),
        // 动态照片：运动视频播放层（长按或点按徽标触发），盖在照片上方、箭头之下。
        if (photo.isMotionReady && (_motionHoldPlaying || _motionPinnedPlaying))
          Positioned.fill(
            child: GestureDetector(
              onTap: () => _setMotionPinned(false),
              child: PhotoMotionPlayer(
                key: ValueKey('motion-${photo.id}'),
                url: photo.motionVideoUrl!,
                onError: _handleMotionPlayError,
              ),
            ),
          ),
        // LIVE 徽标：常驻播放开关。
        if (photo.isMotionReady)
          Positioned(
            left: hosted ? 16 : 24,
            bottom: badgeBottom,
            child: _MotionBadge(
              active: _motionPinnedPlaying,
              label: AppLocalizations.of(context).photosLiveBadge,
              tooltip: AppLocalizations.of(context).photosLiveBadgeTooltip,
              onTap: () => _setMotionPinned(!_motionPinnedPlaying),
            ),
          ),
        // 圆形翻页钮：移动端隐藏常驻左右箭头，桌面宽屏随顶底栏显隐。
        if (!hosted && !compact && _chromeVisible && index > 0)
          PhotoViewerArrowButton(
            icon: Icons.chevron_left_rounded,
            tooltip: AppLocalizations.of(context).photosPrevPhoto,
            alignRight: false,
            onTap: () => _goToPage(index - 1),
          ),
        if (!hosted && !compact && _chromeVisible && index < total - 1)
          PhotoViewerArrowButton(
            icon: Icons.chevron_right_rounded,
            tooltip: AppLocalizations.of(context).photosNextPhoto,
            alignRight: true,
            onTap: () => _goToPage(index + 1),
          ),
      ],
    );
  }

  /// 底部胶片条与动作行：统一复用托管/工位动作回调，精简主页面体积。
  Widget _buildViewerBottomChrome(
    BuildContext context, {
    required PhotoItem photo,
    required bool hosted,
    required bool actionsVisible,
    required double safeBottom,
  }) {
    void onToggleFavorite() => unawaited(_toggleViewerFavorite(photo));
    void onDownload() => unawaited(_downloadPhoto());
    void onEdit() => context.push('/photos/${photo.id}/edit');
    void onAddToAlbum() => _showAddToAlbumDialog(context, ref);
    void onToggleInfo() =>
        ref.read(photoInfoPanelVisibleProvider.notifier).toggle();

    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: IgnorePointer(
        ignoring: !_chromeVisible,
        child: AnimatedOpacity(
          opacity: _chromeVisible ? 1 : 0,
          duration: MotionToken.reduced(context, MotionToken.fast),
          alwaysIncludeSemantics: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_pages.length > 1)
                Padding(
                  padding: EdgeInsets.only(
                    bottom: actionsVisible ? 4 : safeBottom + 8,
                  ),
                  child: PhotoDetailFilmstrip(
                    photos: _pages,
                    currentIndex: _currentPage,
                    onSelect: (target) => _goToPage(target),
                  ),
                ),
              if (actionsVisible)
                hosted
                    ? PhotoViewerHostedActions(
                      photo: photo,
                      onToggleFavorite: onToggleFavorite,
                      onShare: _openSharePanel,
                      onDownload: onDownload,
                      onEdit: onEdit,
                      onRotate: _rotateCurrentPhoto,
                      onAddToAlbum: onAddToAlbum,
                      onToggleInfo: onToggleInfo,
                      onDelete: _confirmDelete,
                      showInfo: _showInfo,
                    )
                    : PhotoViewerBottomActions(
                      photo: photo,
                      onToggleFavorite: onToggleFavorite,
                      onShare: _openSharePanel,
                      onDownload: onDownload,
                      onEdit: onEdit,
                      onRotate: _rotateCurrentPhoto,
                      onAddToAlbum: onAddToAlbum,
                      onToggleInfo: onToggleInfo,
                      onDelete: _confirmDelete,
                      showInfo: _showInfo,
                    ),
            ],
          ),
        ),
      ),
    );
  }
}
