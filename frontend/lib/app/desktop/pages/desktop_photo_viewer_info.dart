part of 'desktop_photo_viewer_page.dart';

/// 右侧信息面板：独立成 part，避免查看器主文件继续膨胀。
class _InfoPanel extends StatelessWidget {
  const _InfoPanel({
    required this.open,
    required this.photo,
    required this.scale,
    required this.onClose,
    required this.onDismissed,
    required this.onZoom,
  });

  final bool open;
  final PhotoItem photo;
  final double scale;
  final VoidCallback onClose;
  final VoidCallback onDismissed;
  final ValueChanged<double> onZoom;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final exposure = [
      if (photo.aperture != null) photo.aperture!,
      if (photo.shutterSpeed != null) photo.shutterSpeed!,
      if (photo.iso != null) 'ISO ${photo.iso}',
      if (photo.focalLength != null) photo.focalLength!,
    ].join(' · ');
    final camera = [
      photo.cameraMake,
      photo.cameraModel,
    ].whereType<String>().where((part) => part.isNotEmpty).join(' ');
    final dimensions =
        photo.width != null && photo.height != null
            ? '${photo.width} × ${photo.height}'
            : '—';
    // 样例 `.vw-info`：浮在舞台上的圆角暗色毛玻璃卡，顶栏之下（top 76）、胶片条之上
    // （bottom 96），宽 min(330, 100% - 32)，不挤压画面。
    final panelWidth = math.min(330.0, MediaQuery.sizeOf(context).width - 32);
    final radius = BorderRadius.circular(DesktopMetrics.radiusLarge);
    final panel = IgnorePointer(
      ignoring: !open,
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            width: panelWidth,
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 18),
            decoration: BoxDecoration(
              color: const Color(0xD10E1216),
              borderRadius: radius,
              border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
              boxShadow: skin.shadow,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.desktopPhotosInfo.toUpperCase(),
                          style: DesktopType.eyebrow(skin.text3),
                        ),
                      ),
                      DesktopIconButton(
                        icon: DesktopIcons.close,
                        size: 28,
                        iconSize: 14,
                        onPressed: onClose,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(photo.title, style: DesktopType.displaySm(skin.text)),
                  const SizedBox(height: 16),
                  DesktopKeyValues(
                    entries: [
                      if (photo.dateTaken != null)
                        MapEntry(
                          l10n.desktopPhotosTaken,
                          _formatDateTime(photo.dateTaken!),
                        ),
                      if (_placeLabel(photo) != null)
                        MapEntry(
                          l10n.desktopPhotosLocation,
                          _placeLabel(photo)!,
                        ),
                      if (camera.isNotEmpty)
                        MapEntry(l10n.desktopPhotosCamera, camera),
                      if (exposure.isNotEmpty)
                        MapEntry(l10n.desktopPhotosExposure, exposure),
                      MapEntry(
                        l10n.desktopPhotosDimensions,
                        '$dimensions · ${formatFileSize(photo.fileSize)}',
                      ),
                    ],
                  ),
                  if (photo.contentAnalysis?.labels.isNotEmpty == true) ...[
                    const SizedBox(height: 18),
                    Text(
                      l10n.photosAIRecognition.toUpperCase(),
                      style: DesktopType.eyebrow(skin.text3),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final labelText in {
                          for (final label in photo.contentAnalysis!.labels)
                            _localizedDesktopPhotoLabel(l10n, label.code),
                        })
                          DesktopChip(labelText),
                      ],
                    ),
                  ],
                  if (photo.contentAnalysis?.hasOcrText == true) ...[
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.photosOcrText.toUpperCase(),
                            style: DesktopType.eyebrow(skin.text3),
                          ),
                        ),
                        DesktopIconButton(
                          icon: DesktopIcons.copy,
                          size: 26,
                          iconSize: 14,
                          tooltip: l10n.photosCopyOcrText,
                          onPressed: () {
                            unawaited(
                              Clipboard.setData(
                                ClipboardData(
                                  text: photo.contentAnalysis!.ocrText!,
                                ),
                              ),
                            );
                            showDesktopToast(
                              context,
                              l10n.photosOcrTextCopied,
                              icon: DesktopIcons.check,
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: skin.raise,
                        borderRadius: BorderRadius.circular(
                          DesktopMetrics.radiusSm,
                        ),
                        border: Border.all(color: skin.line),
                      ),
                      child: SelectableText(
                        photo.contentAnalysis!.ocrText!,
                        style: DesktopType.caption(skin.text2),
                      ),
                    ),
                  ],
                  if (photo.tags.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Text(
                      l10n.desktopPhotosTags.toUpperCase(),
                      style: DesktopType.eyebrow(skin.text3),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final tag in photo.tags) DesktopChip(tag),
                      ],
                    ),
                  ],
                  const SizedBox(height: 18),
                  Text(
                    l10n.desktopPhotosZoom.toUpperCase(),
                    style: DesktopType.eyebrow(skin.text3),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      DesktopIconButton(
                        icon: DesktopIcons.zoomOut,
                        size: 28,
                        iconSize: 14,
                        onPressed: () => onZoom(scale - 0.5),
                      ),
                      Expanded(
                        child: DesktopSlider(
                          value: scale.clamp(1, 5),
                          min: 1,
                          max: 5,
                          onChanged: onZoom,
                        ),
                      ),
                      DesktopIconButton(
                        icon: DesktopIcons.zoomIn,
                        size: 28,
                        iconSize: 14,
                        onPressed: () => onZoom(scale + 0.5),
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
    return Positioned(
      top: 76,
      bottom: 96,
      right: 16,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: open ? 1.0 : 0.0, end: open ? 0.0 : 1.0),
        duration: DesktopMotion.of(context, DesktopMotion.pane),
        curve: DesktopMotion.ease,
        onEnd: () {
          if (!open) onDismissed();
        },
        builder:
            (context, slide, child) => Transform.translate(
              offset: Offset(slide * (panelWidth + 32), 0),
              child: child,
            ),
        child: panel,
      ),
    );
  }
}

/// `gpsLocation` 是后端原样下发的地址字段集合，取第一个可读值。
String? _placeLabel(PhotoItem photo) {
  final location = photo.gpsLocation;
  if (location == null || location.isEmpty) return null;
  for (final key in const ['name', 'displayName', 'locality', 'city']) {
    final value = location[key];
    if (value is String && value.isNotEmpty) return value;
  }
  return null;
}

String _formatDateTime(DateTime value) {
  final l = value.toLocal();
  String p(int v) => v.toString().padLeft(2, '0');
  return '${l.year}-${p(l.month)}-${p(l.day)} ${p(l.hour)}:${p(l.minute)}';
}

String _localizedDesktopPhotoLabel(AppLocalizations l10n, String code) {
  return switch (code) {
    'person' => l10n.photosAiCategoryPerson,
    'cat' => l10n.photosAiCategoryCat,
    'dog' => l10n.photosAiCategoryDog,
    'bird' ||
    'horse' ||
    'sheep' ||
    'cow' ||
    'elephant' ||
    'bear' ||
    'zebra' ||
    'giraffe' => l10n.photosAiCategoryAnimal,
    'nature' ||
    'beach' ||
    'mountain' ||
    'forest' ||
    'lake' ||
    'ocean' ||
    'river' => l10n.photosAiCategoryNature,
    'architecture' => l10n.photosAiCategoryArchitecture,
    'indoor' ||
    'office' ||
    'restaurant' ||
    'kitchen' ||
    'bedroom' ||
    'classroom' => l10n.photosAiCategoryIndoor,
    'vehicle' => l10n.photosAiCategoryVehicle,
    'food' => l10n.photosAiCategoryFood,
    'plant' => l10n.photosAiCategoryPlant,
    'sport' => l10n.photosAiCategorySport,
    'night' => l10n.photosAiCategoryNight,
    'document' || 'screenshot' => l10n.photosAiCategoryDocument,
    'illustration' || 'anime' || 'artwork' => l10n.photosAiCategoryArt,
    _ => code,
  };
}

class _ViewerStage extends StatelessWidget {
  const _ViewerStage({
    required this.stageKey,
    required this.imageKey,
    required this.photo,
    required this.zoom,
    required this.rotation,
    required this.slideshow,
    required this.slideshowActive,
    required this.kenBurnsDuration,
    required this.crossfadeDuration,
    required this.infoOpen,
    required this.onDismissInfo,
    required this.onDoubleTapDown,
    required this.onDoubleTap,
    required this.onWheel,
    required this.onImageError,
    required this.videoUrl,
    required this.motionUrl,
    required this.motionPlaying,
    required this.onToggleMotion,
    required this.onVideoError,
    required this.onMotionError,
  });

  final GlobalKey stageKey;
  final GlobalKey imageKey;
  final PhotoItem photo;
  final TransformationController zoom;
  final double rotation;
  final bool slideshow;
  final bool slideshowActive;
  final Duration kenBurnsDuration;
  final Duration crossfadeDuration;
  final bool infoOpen;
  final VoidCallback onDismissInfo;
  final ValueChanged<Offset> onDoubleTapDown;
  final VoidCallback onDoubleTap;
  final ValueChanged<PointerSignalEvent> onWheel;
  final ValueChanged<String> onImageError;
  final String? videoUrl;
  final String? motionUrl;
  final bool motionPlaying;
  final VoidCallback onToggleMotion;
  final VoidCallback onVideoError;
  final VoidCallback onMotionError;

  Widget _buildPhotoImage(BuildContext context, PhotoItem target) {
    final skin = DesktopSkin.of(context);
    final source = target.coverUrl;
    // 与飞行落点圆角保持一致（样例 Photos.tsx:286 round 4px），消除落地交接瞬间的圆角跳变。
    final radius = BorderRadius.circular(4);
    final hideForFlight =
        DesktopPhotoTransitionFlightScope.shouldHideStageImage(context);
    final warmTileCacheWidth =
        DesktopPhotoTransitionFlightScope.warmTileCacheWidthFor(
          context,
          target.id,
        );
    final iconFallback = ColoredBox(
      color: skin.raise2,
      child: Center(
        child: Icon(DesktopIcons.image, size: 28, color: skin.text3),
      ),
    );
    // 飞行期间暂缓舞台高清图解码，把 GPU/解码带宽全部让给 520ms 共享元素飞行；
    // 落地瞬间以相册网格已在内存中的 warmTileCacheWidth 位图做零闪烁兜底，高清图就绪后无缝覆盖。
    Widget content;
    if (hideForFlight) {
      content = const SizedBox.expand();
    } else if (source != null && source.isNotEmpty) {
      final warmFallback =
          warmTileCacheWidth != null
              ? DesktopCover(
                url: source,
                kind: DesktopCoverKind.network,
                fit: BoxFit.contain,
                cacheKey: 'desktop-photo-${target.id}',
                cacheWidth: warmTileCacheWidth,
                fallback: iconFallback,
              )
              : iconFallback;
      content = DesktopCover(
        url: source,
        kind: DesktopCoverKind.network,
        fit: BoxFit.contain,
        cacheKey: 'desktop-photo-${target.id}',
        // 与飞行卡共用同一量化解码宽度：落地命中的是已经在飞行中解码好的
        // 那份位图，不再出现「飞行模糊、落地忽然变清晰」的换图感。
        cacheWidth: DesktopPhotoTransitionFlightScope.stageCacheWidthFor(
          context,
          target.id,
        ),
        fallback: warmFallback,
      );
    } else {
      content = iconFallback;
    }
    final width = target.width;
    final height = target.height;
    // 飞行落点比例来自卡片上已解码的位图（等价样例的 naturalWidth/Height），
    // 比元数据更可信：元数据可能缺失，也可能没按 EXIF 交换宽高。
    // 只有直达深链（没有飞行）时才退回元数据比例。
    final aspectRatio =
        DesktopPhotoTransitionFlightScope.landingAspectOf(context, target.id) ??
        (width != null && height != null && width > 0 && height > 0
            ? width / height
            : null);
    final framed = ClipRRect(borderRadius: radius, child: content);
    final sized =
        aspectRatio != null && aspectRatio.isFinite && aspectRatio > 0
            ? AspectRatio(aspectRatio: aspectRatio, child: framed)
            : framed;
    return Opacity(
      key: imageKey,
      opacity: hideForFlight ? 0.0 : 1.0,
      alwaysIncludeSemantics: true,
      child: sized,
    );
  }

  Widget _buildSlideBody(
    BuildContext context,
    PhotoItem target,
    Duration effectiveKenBurns,
    bool animateKenBurns,
  ) {
    Widget photoContent = Center(
      child: AnimatedRotation(
        turns: motionPlaying ? 0 : rotation / 360,
        duration: DesktopMotion.of(context, DesktopMotion.fast),
        curve: DesktopMotion.ease,
        child: _buildPhotoImage(context, target),
      ),
    );
    if (target.isMotionReady) {
      photoContent = Stack(
        fit: StackFit.expand,
        children: [
          photoContent,
          if (motionPlaying && motionUrl != null)
            Positioned.fill(
              child: PhotoMotionPlayer(
                key: ValueKey<String>('desktop-motion-${target.id}'),
                url: motionUrl!,
                onError: onMotionError,
              ),
            ),
          Positioned(
            left: 12,
            bottom: 12,
            child: DesktopButton(
              label: AppLocalizations.of(context).photosLiveBadge,
              icon: motionPlaying ? DesktopIcons.pause : DesktopIcons.play,
              variant: DesktopButtonVariant.glass,
              active: motionPlaying,
              tooltip: AppLocalizations.of(context).photosLiveBadgeTooltip,
              onPressed: onToggleMotion,
            ),
          ),
        ],
      );
    }
    if (!slideshow) {
      return photoContent;
    }
    // 电影级匀速推镜：7.2s、1.00 → 1.055、纯中心推镜（Offset.zero）、Curves.linear，
    // 单 Transform(filterQuality: FilterQuality.medium) + RepaintBoundary 消除抖动与重绘扩散。
    return TweenAnimationBuilder<double>(
      key: ValueKey<String>('kb-${target.id}-$slideshow'),
      tween: Tween<double>(begin: 0, end: animateKenBurns ? 1 : 0),
      duration: effectiveKenBurns,
      curve: Curves.linear,
      builder: (context, progress, child) {
        final scale = 1.0 + 0.055 * progress;
        return Transform(
          alignment: Alignment.center,
          filterQuality: FilterQuality.medium,
          transform: Matrix4.identity()..scaleByDouble(scale, scale, 1.0, 1.0),
          child: child,
        );
      },
      child: RepaintBoundary(child: photoContent),
    );
  }

  @override
  Widget build(BuildContext context) {
    final effectiveKenBurns = DesktopMotion.of(context, kenBurnsDuration);
    final animateKenBurns = slideshow && effectiveKenBurns != Duration.zero;
    final effectiveCrossfade = DesktopMotion.of(context, crossfadeDuration);
    final compact = MediaQuery.sizeOf(context).width <= 760;
    final basePadding =
        compact
            ? const EdgeInsets.fromLTRB(12, 68, 12, 84)
            : const EdgeInsets.fromLTRB(92, 72, 92, 92);
    final effectivePadding =
        infoOpen && !compact
            ? EdgeInsets.fromLTRB(
              basePadding.left,
              basePadding.top,
              350,
              basePadding.bottom,
            )
            : basePadding;

    final slideChild = _buildSlideBody(
      context,
      photo,
      effectiveKenBurns,
      animateKenBurns,
    );
    final Widget stageContent;
    if (photo.isVideo) {
      final resolvedVideoUrl = videoUrl;
      stageContent = SizedBox.expand(
        child:
            resolvedVideoUrl == null
                ? DesktopEmpty(
                  icon: DesktopIcons.film,
                  message: AppLocalizations.of(context).filesCannotLoadVideo,
                )
                : PhotoVideoPlayer(
                  key: ValueKey<String>('desktop-photo-video-${photo.id}'),
                  url: resolvedVideoUrl,
                  onError: onVideoError,
                ),
      );
    } else {
      stageContent = GestureDetector(
        behavior: HitTestBehavior.translucent,
        // 信息面板展开时轻点关闭面板；幻灯片激活（含暂停态）时轻点切换暂停/继续。
        onTap: (infoOpen || slideshowActive) ? onDismissInfo : null,
        onDoubleTapDown: (details) => onDoubleTapDown(details.localPosition),
        onDoubleTap: onDoubleTap,
        child: InteractiveViewer(
          transformationController: zoom,
          minScale: 1,
          maxScale: 5,
          child:
              slideshow
                  ? AnimatedSwitcher(
                    duration: effectiveCrossfade,
                    switchInCurve: Curves.easeInOutCubic,
                    switchOutCurve: Curves.easeInOutCubic,
                    transitionBuilder: semanticsSafeFadeTransition,
                    layoutBuilder:
                        (currentChild, previousChildren) =>
                            excludeExitingSemanticsStack(
                              currentChild,
                              previousChildren,
                              alignment: Alignment.center,
                              fit: StackFit.expand,
                            ),
                    child: KeyedSubtree(
                      key: ValueKey<String>('viewer-slide-${photo.id}'),
                      child: slideChild,
                    ),
                  )
                  : slideChild,
        ),
      );
    }

    return Positioned.fill(
      child: AnimatedPadding(
        duration: MotionToken.reduced(context, DesktopMotion.viewerStage),
        curve: DesktopMotion.ease,
        padding: effectivePadding,
        child: Listener(
          key: stageKey,
          onPointerSignal: photo.isVideo ? null : onWheel,
          child: stageContent,
        ),
      ),
    );
  }
}

class _ViewerPanels extends StatelessWidget {
  const _ViewerPanels({
    required this.infoOpen,
    required this.infoMounted,
    required this.photo,
    required this.scale,
    required this.onCloseInfo,
    required this.onInfoDismissed,
    required this.onZoom,
    required this.shareOpen,
    required this.shareScrimMounted,
    required this.onCloseShare,
    required this.onShareScrimDismissed,
    required this.onShareDone,
  });

  final bool infoOpen;
  final bool infoMounted;
  final PhotoItem photo;
  final double scale;
  final VoidCallback onCloseInfo;
  final VoidCallback onInfoDismissed;
  final ValueChanged<double> onZoom;
  final bool shareOpen;
  final bool shareScrimMounted;
  final VoidCallback onCloseShare;
  final VoidCallback onShareScrimDismissed;
  final VoidCallback onShareDone;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // 信息面板关闭时彻底卸载其 BackdropFilter(24)，消除常驻离屏模糊开销。
        if (infoOpen || infoMounted)
          _InfoPanel(
            open: infoOpen,
            photo: photo,
            scale: scale,
            onClose: onCloseInfo,
            onDismissed: onInfoDismissed,
            onZoom: onZoom,
          ),
        // 分享遮罩仅在打开及退场动画期间挂载，不可见时彻底卸载全屏 BackdropFilter。
        if (shareOpen || shareScrimMounted)
          Positioned.fill(
            child: IgnorePointer(
              ignoring: !shareOpen,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(
                  begin: shareOpen ? 0.0 : 1.0,
                  end: shareOpen ? 1.0 : 0.0,
                ),
                duration: DesktopMotion.of(
                  context,
                  shareOpen
                      ? DesktopMotion.drawerScrim
                      : DesktopMotion.drawerOut,
                ),
                curve: shareOpen ? DesktopMotion.ease : DesktopMotion.exitCurve,
                onEnd: () {
                  if (!shareOpen && shareScrimMounted) onShareScrimDismissed();
                },
                builder: (context, t, _) {
                  final progress = t.clamp(0.0, 1.0);
                  if (progress <= 0.001) return const SizedBox.shrink();
                  final sigma = 4.0 * progress;
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onCloseShare,
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                      child: ColoredBox(
                        color: DesktopPalette.scrim.withValues(
                          alpha: DesktopPalette.scrim.a * progress,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        PhotoSharePanel(
          visible: shareOpen,
          photo: photo,
          desktopStyle: true,
          onDone: onShareDone,
        ),
      ],
    );
  }
}
