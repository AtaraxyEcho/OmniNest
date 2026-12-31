part of 'desktop_photo_viewer_page.dart';

/// 右侧信息面板：独立成 part，避免查看器主文件继续膨胀。
class _InfoPanel extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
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
    final solidSurface =
        LowPerfScope.isSolidSurface(context) ||
        LowPerfScope.disablesBlur(context);
    final panelWidth = math.min(330.0, MediaQuery.sizeOf(context).width - 32);
    final radius = BorderRadius.circular(DesktopMetrics.radiusLarge);
    final panelBox = Container(
      width: panelWidth,
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 18),
      decoration: BoxDecoration(
        color: solidSurface ? const Color(0xFF12171B) : const Color(0xD10E1216),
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
                if ((photo.locationDisplay(
                          preferZh: Localizations.localeOf(
                            context,
                          ).languageCode.toLowerCase().startsWith('zh'),
                        ) ??
                        _placeLabel(photo)) !=
                    null)
                  MapEntry(
                    l10n.desktopPhotosLocation,
                    photo.locationDisplay(
                          preferZh: Localizations.localeOf(
                            context,
                          ).languageCode.toLowerCase().startsWith('zh'),
                        ) ??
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
                          ClipboardData(text: photo.contentAnalysis!.ocrText!),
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
                  borderRadius: BorderRadius.circular(DesktopMetrics.radiusSm),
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
                children: [for (final tag in photo.tags) DesktopChip(tag)],
              ),
            ],
            if (!photo.isVideo) ...[
              const SizedBox(height: 18),
              Row(
                children: [
                  Text(
                    l10n.desktopPhotosZoom.toUpperCase(),
                    style: DesktopType.eyebrow(skin.text3),
                  ),
                  const Spacer(),
                  Text(
                    '${(scale * 100).round()}%',
                    style: DesktopType.numeric(skin.text2),
                  ),
                  if (scale > 1.02) ...[
                    const SizedBox(width: 6),
                    DesktopIconButton(
                      icon: DesktopIcons.undo,
                      size: 24,
                      iconSize: 13,
                      tooltip: l10n.readerPdfResetZoom,
                      onPressed: () => onZoom(1.0),
                    ),
                  ],
                ],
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
                      thumbAlwaysVisible: true,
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
          ],
        ),
      ),
    );
    final panel = IgnorePointer(
      ignoring: !open,
      child: ClipRRect(
        borderRadius: radius,
        child:
            solidSurface
                ? panelBox
                : BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                  child: panelBox,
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
    required this.chromeVisible,
    required this.hasFilmstrip,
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
  final bool chromeVisible;
  final bool hasFilmstrip;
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

  Widget _buildPhotoImage(
    BuildContext context,
    PhotoItem target, {
    required double imageRadius,
  }) {
    final skin = DesktopSkin.of(context);
    final coverSource = target.coverUrl?.trim();
    final fullSource = target.sourceUrl?.trim();
    final hasCover = coverSource != null && coverSource.isNotEmpty;
    final hasFull =
        fullSource != null &&
        fullSource.isNotEmpty &&
        fullSource != coverSource;
    final radius = BorderRadius.circular(imageRadius);
    final hideForFlight =
        DesktopPhotoTransitionFlightScope.shouldHideStageImage(context);
    final warmTileCacheWidth =
        DesktopPhotoTransitionFlightScope.warmTileCacheWidthFor(
          context,
          target.id,
        );
    final stageCacheWidth =
        DesktopPhotoTransitionFlightScope.stageCacheWidthFor(
          context,
          target.id,
        );
    final iconFallback = ColoredBox(
      color: skin.raise2,
      child: Center(
        child: Icon(DesktopIcons.image, size: 28, color: skin.text3),
      ),
    );
    // 恒定 3 层 Stack 拓扑（彻底杜绝落地或详情返回 sourceUrl 时改变树深卸载重建 coverStage）：
    // - 底层：0ms 同步克隆网格 360px GPU 纹理（永不闪出灰底图标）；
    // - 中层：1024px 封面常驻不卸载，飞行期即预挂载共享 ImageCache；
    // - 顶层：落地后按需叠加原图（加载中透明透出中层，就绪后无感覆盖）。
    Widget content;
    if (hasCover || hasFull) {
      final primaryFallbackUrl = hasCover ? coverSource : fullSource!;
      final legacyWarmFallback =
          hasCover && warmTileCacheWidth != null
              ? DesktopCover(
                url: coverSource,
                kind: DesktopCoverKind.network,
                fit: BoxFit.contain,
                cacheKey: 'desktop-photo-${target.id}',
                cacheWidth: warmTileCacheWidth,
                fallback: iconFallback,
              )
              : iconFallback;
      final warmLayer = WarmPhotoGridSnapshot(
        photoId: target.id,
        fit: BoxFit.contain,
        fallback: legacyWarmFallback,
      );
      final coverStage = DesktopCover(
        key: ValueKey<String>('viewer-stage-cover-${target.id}'),
        url: primaryFallbackUrl,
        kind: DesktopCoverKind.network,
        fit: BoxFit.contain,
        cacheKey:
            hasCover
                ? 'desktop-photo-${target.id}'
                : 'desktop-photo-full-${target.id}',
        cacheWidth: stageCacheWidth,
        onLoadError: () => onImageError(target.id),
        fallback: const SizedBox.shrink(),
      );
      content = Stack(
        fit: StackFit.expand,
        children: [
          warmLayer,
          coverStage,
          if (!hideForFlight && hasFull)
            DesktopCover(
              key: ValueKey<String>('viewer-stage-full-${target.id}'),
              url: fullSource,
              kind: DesktopCoverKind.network,
              fit: BoxFit.contain,
              cacheKey: 'desktop-photo-full-${target.id}',
              cacheWidth: stageCacheWidth,
              onLoadError: () => onImageError(target.id),
              fallback: const SizedBox.shrink(),
            ),
        ],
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
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final quarterTurns = ((rotation / 90).round()).abs() % 4;
    // 不在舞台图片外层叠加填充盒底的 BoxShadow：一旦元数据缺少宽高导致容器按整块舞台
    // 撑满，Flutter 的实心盒阴影会直接把照片左右/上下露出的留白涂成大黑边。
    final framed = ClipRRect(borderRadius: radius, child: content);
    final sized = LayoutBuilder(
      builder: (context, constraints) {
        final bounds = constraints.biggest;
        if (bounds.isEmpty ||
            !bounds.width.isFinite ||
            !bounds.height.isFinite) {
          return aspectRatio != null && aspectRatio.isFinite && aspectRatio > 0
              ? AspectRatio(
                key: imageKey,
                aspectRatio: aspectRatio,
                child: framed,
              )
              : KeyedSubtree(key: imageKey, child: framed);
        }
        final rect = resolvePhotoDisplayRect(
          stageBounds: Offset.zero & bounds,
          aspectRatio: aspectRatio,
          naturalWidth: width,
          naturalHeight: height,
          quarterTurns: quarterTurns,
          devicePixelRatio: dpr,
          protectLowResUpscale: true,
        );
        return Center(
          child: SizedBox(
            key: imageKey,
            width: rect.width,
            height: rect.height,
            child: framed,
          ),
        );
      },
    );
    return Opacity(
      opacity: hideForFlight ? 0.0 : 1.0,
      alwaysIncludeSemantics: true,
      child: sized,
    );
  }

  Widget _buildSlideBody(
    BuildContext context,
    PhotoItem target,
    Duration effectiveKenBurns,
    bool animateKenBurns, {
    required double imageRadius,
  }) {
    Widget photoContent = Center(
      child: AnimatedRotation(
        turns: motionPlaying ? 0 : rotation / 360,
        duration: DesktopMotion.of(context, DesktopMotion.fast),
        curve: DesktopMotion.ease,
        child: _buildPhotoImage(context, target, imageRadius: imageRadius),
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
    final stageLayout = PhotoViewerStageLayout.resolve(
      viewportSize: MediaQuery.sizeOf(context),
      safePadding: MediaQuery.paddingOf(context),
      isDesktop: true,
      isTablet: false,
      chromeVisible: chromeVisible,
      slideshowActive: slideshowActive && !chromeVisible,
      hasFilmstrip: hasFilmstrip,
      sidePanelOpen: infoOpen,
      sidePanelWidth: 326.0,
    );
    final effectivePadding = stageLayout.stagePadding;

    final slideChild = _buildSlideBody(
      context,
      photo,
      effectiveKenBurns,
      animateKenBurns,
      imageRadius: stageLayout.imageRadius,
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
                  final solid = LowPerfScope.disablesBlur(context);
                  final scrim = ColoredBox(
                    color: DesktopPalette.scrim.withValues(
                      alpha: DesktopPalette.scrim.a * progress,
                    ),
                  );
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onCloseShare,
                    child:
                        solid
                            ? scrim
                            : BackdropFilter(
                              filter: ImageFilter.blur(
                                sigmaX: sigma,
                                sigmaY: sigma,
                              ),
                              child: scrim,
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
