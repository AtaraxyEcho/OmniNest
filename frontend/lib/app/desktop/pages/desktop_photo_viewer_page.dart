import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:omninest/app/desktop/desktop_ambient_hints.dart';
import 'package:omninest/app/desktop_smooth_scroll.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_keyboard_scope.dart';
import 'package:omninest/app/desktop/desktop_photo_transition.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/desktop/widgets/desktop_error_view.dart';
import 'package:omninest/app/desktop/widgets/desktop_presence.dart';
import 'package:omninest/app/desktop/widgets/desktop_press.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/desktop/widgets/desktop_window_controls.dart';
import 'package:omninest/app/environment_providers.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/network/api_url_resolver.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/core/utils/file_size_formatter.dart';
import 'package:omninest/core/widgets/animated_switcher_semantics.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/photos/photo_dashboard.dart';
import 'package:omninest/features/photos/application/photo_display_order_controller.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_motion_player.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_share_panel.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_video_player.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_slideshow_overlays.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_viewer_stage_layout.dart';
part 'desktop_photo_viewer_info.dart';

/// 桌面照片查看器（样例 `PhotoViewer`）：柔和模糊背景 + 上下暗纱渐变 + 顶栏 +
/// 左右翻页 + 缩放/旋转舞台 + 底部胶片条/幻灯片分段进度 + 右侧信息面板。
///
/// 与移动 `PhotoDetailPage` 分开：移动版是"页面 + 底部操作"，样例是满铺
/// 覆盖层，两套几何无法共用；数据仍走同一组 provider，动作落在
/// `photoCenterControllerProvider`，不另建取数链路。
class DesktopPhotoViewerPage extends ConsumerStatefulWidget {
  const DesktopPhotoViewerPage({required this.photoId, super.key});

  final String photoId;

  @override
  ConsumerState<DesktopPhotoViewerPage> createState() =>
      _DesktopPhotoViewerPageState();
}

class _DesktopPhotoViewerPageState extends ConsumerState<DesktopPhotoViewerPage>
    with SingleTickerProviderStateMixin {
  /// 样例 `Photos.tsx` 幻灯片节奏：默认 5s（支持 3/5/8/12s 切换）+ 慢推 Ken Burns + 900ms 交叉淡入。
  static const List<int> _slideshowIntervalOptions = <int>[3, 5, 8, 12];
  static const Duration _slideshowCrossfade = Duration(milliseconds: 900);

  final TransformationController _zoom = TransformationController();
  final FocusNode _focus = FocusNode(debugLabel: 'desktop-photo-viewer');
  final GlobalKey _stageKey = GlobalKey(
    debugLabel: 'desktop-photo-viewer-stage',
  );
  final GlobalKey _stageImageKey = GlobalKey(
    debugLabel: 'desktop-photo-viewer-image',
  );
  late final AnimationController _slideProgress = AnimationController(
    vsync: this,
    duration: Duration(seconds: _slideshowIntervalSeconds),
  );
  Offset? _lastDoubleTapLocal;

  late String _currentId = widget.photoId;
  double _rotation = 0;
  double _scale = 1;
  bool _info = false;
  bool _infoMounted = false;
  bool _flightSettled = false;
  bool _slideshow = false;
  bool _slideshowPaused = false;
  int _slideshowIntervalSeconds = 5;
  bool _slideshowIdle = false;
  Timer? _slideshowIdleTimer;
  bool _thumbnailsVisible = true;
  bool _pointerInsideViewer = false;
  bool _shareOpen = false;
  bool _shareScrimMounted = false;
  bool _motionPlaying = false;
  bool _loadingMoreBrowsePhotos = false;
  final Set<String> _deletingIds = <String>{};
  final Set<String> _favoriteInFlightIds = <String>{};

  Duration get _kenBurnsDuration =>
      Duration(milliseconds: _slideshowIntervalSeconds * 1000 + 1600);

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
    _zoom.addListener(_syncScale);
    _slideProgress.addStatusListener(_onSlideProgressStatus);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _rememberCurrentPhotoAmbient();
    });
  }

  bool _handleHardwareKey(KeyEvent event) {
    if (!mounted || !isDesktopImmersiveKeyboardReady(context)) return false;
    return _onKey(event) == KeyEventResult.handled;
  }

  @override
  void didUpdateWidget(covariant DesktopPhotoViewerPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photoId != widget.photoId) {
      _currentId = widget.photoId;
      _rotation = 0;
      _scale = 1;
      _zoom.value = Matrix4.identity();
      _info = false;
      _infoMounted = false;
      _shareOpen = false;
      _shareScrimMounted = false;
      _motionPlaying = false;
      if (_slideshow) _slideProgress.forward(from: 0);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _rememberCurrentPhotoAmbient();
      });
    }
  }

  void _rememberCurrentPhotoAmbient() {
    final photo = _currentPhoto();
    if (photo == null) return;
    final notifier = ref.read(desktopAmbientHintProvider.notifier);
    notifier.rememberPhotoId(photo.id);
    notifier.rememberPhotoViewed(photo.coverUrl ?? photo.sourceUrl);
  }

  void _onPhotoImageError(String url) {
    if (!mounted || url.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(desktopAmbientHintProvider.notifier)
          .clearPhotoViewedIfMatches(url);
    });
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    _slideshowIdleTimer?.cancel();
    DesktopPhotoTransitionRegistry.instance.clearViewerStage(this);
    _slideProgress
      ..removeStatusListener(_onSlideProgressStatus)
      ..dispose();
    _zoom
      ..removeListener(_syncScale)
      ..dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onSlideProgressStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !_slideshow || !mounted) return;
    final previousId = _currentId;
    _step(1);
    if (_slideshow && _currentId == previousId) _slideProgress.forward(from: 0);
  }

  void _setInfoOpen(bool open) {
    if (_info == open && (!open || _infoMounted)) return;
    setState(() {
      _info = open;
      if (open) _infoMounted = true;
    });
  }

  void _syncScale() {
    final value = _zoom.value.getMaxScaleOnAxis();
    if ((value - _scale).abs() > 0.01) setState(() => _scale = value);
  }

  void _setPointerInsideViewer(bool value) {
    if (_pointerInsideViewer != value) {
      setState(() => _pointerInsideViewer = value);
    }
    if (value) {
      _bumpSlideshowIdle();
    }
  }

  void _bumpSlideshowIdle() {
    if (!_slideshow) {
      _slideshowIdleTimer?.cancel();
      _slideshowIdleTimer = null;
      if (_slideshowIdle) setState(() => _slideshowIdle = false);
      return;
    }
    if (_slideshowIdle) {
      setState(() => _slideshowIdle = false);
    }
    _slideshowIdleTimer?.cancel();
    _slideshowIdleTimer = Timer(DesktopMotion.slideshowIdle, () {
      if (mounted && _slideshow) {
        setState(() => _slideshowIdle = true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final outerTheme = Theme.of(context);
    final accent = ref.watch(
      desktopAppearanceProvider.select((appearance) => appearance.accent),
    );
    final skin = DesktopSkin.resolve(isDark: true, accent: accent);
    final mergedExtensions = outerTheme.extensions.values
      .where((ext) => ext is! DesktopSkin)
      .toList(growable: true)..add(skin);
    final browseScope = ref.watch(photoBrowseScopeProvider);
    final libraryPhotos =
        ref.watch(photoListProvider).asData?.value.items ?? const <PhotoItem>[];
    final list =
        browseScope.contains(_currentId) ? browseScope.photos : libraryPhotos;
    final browseSource =
        browseScope.contains(_currentId)
            ? browseScope.source
            : PhotoBrowseSource.library;
    final canLoadNextPage = switch (browseSource) {
      PhotoBrowseSource.library =>
        ref.watch(photoListProvider).asData?.value.hasMore ?? false,
      PhotoBrowseSource.favorites =>
        ref.watch(photoFavoritesProvider).asData?.value.hasMore ?? false,
      _ => false,
    };
    final index = list.indexWhere((photo) => photo.id == _currentId);
    final fallback = index >= 0 ? list[index] : null;
    final detailAsync = ref.watch(photoDetailProvider(_currentId));
    final photo = detailAsync.asData?.value ?? fallback;
    final apiBaseUrl = ref.watch(appEnvironmentProvider)?.apiBaseUrl ?? '';
    final sourceUrl = photo?.sourceUrl?.trim() ?? '';
    final motionUrl =
        photo?.isMotionReady == true
            ? resolveServerApiUrl(apiBaseUrl, photo!.motionVideoUrl!)
            : null;
    final videoUrl =
        photo?.isVideo == true && sourceUrl.isNotEmpty
            ? resolveServerApiUrl(apiBaseUrl, sourceUrl)
            : null;
    _syncTransitionStage(photo);
    final chromeVisible =
        !_slideshow || (_pointerInsideViewer && !_slideshowIdle);
    final isInFlight = DesktopPhotoTransitionFlightScope.isInFlightOf(context);
    if (!isInFlight && !_flightSettled) {
      // 落地那一帧只做「飞行卡 → 舞台图」的几何交接；环境光网格与胶片缩略图
      // 各自要解码/建层，若同帧挂载会把这一帧顶掉。挪到下一帧再挂，观感上
      // 只差 16ms，却不会在收尾处掉帧。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_flightSettled) {
          setState(() => _flightSettled = true);
        }
      });
    }
    final backdropOpacity = DesktopPhotoTransitionFlightScope.backdropOpacityOf(
      context,
    );
    final chromeOpacity = DesktopPhotoTransitionFlightScope.chromeOpacityOf(
      context,
    );

    return Theme(
      data: outerTheme.copyWith(
        brightness: Brightness.dark,
        extensions: mergedExtensions,
      ),
      // 沉浸查看器恒为纯黑舞台与暗色信息面板，显式锁定 onCardSurface 防止
      // 全局亮壁纸极性穿透并把顶栏/左右切换/芯片反转成黑底黑字。
      child: DesktopSurfaceContext(
        onCardSurface: true,
        child: Focus(
          focusNode: _focus,
          autofocus: true,
          child: MouseRegion(
            cursor:
                _slideshow && _slideshowIdle
                    ? SystemMouseCursors.none
                    : SystemMouseCursors.basic,
            onEnter: (_) => _setPointerInsideViewer(true),
            onHover: (_) => _bumpSlideshowIdle(),
            onExit: (_) => _setPointerInsideViewer(false),
            child: Stack(
              children: [
                // 底层纯黑幕布仅做色值透明插值，彻底避免全屏 Opacity saveLayer 离屏合成开销。
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: AnimatedBuilder(
                      animation: backdropOpacity,
                      builder:
                          (context, _) => ColoredBox(
                            color: DesktopPalette.stageBlack.withValues(
                              alpha: backdropOpacity.value.clamp(0.0, 1.0),
                            ),
                          ),
                    ),
                  ),
                ),
                // 柔和模糊色网延后至进场飞行落地后再采样淡入，避免首帧触发 GPU→CPU
                // 像素回读（toByteData）卡顿；退场时随 chromeOpacity 在 300ms 内同步散去。
                if (_flightSettled)
                  Positioned.fill(
                    child: ExcludeSemantics(
                      child: IgnorePointer(
                        child: FadeTransition(
                          opacity: chromeOpacity,
                          alwaysIncludeSemantics: true,
                          child: AnimatedSwitcher(
                            duration: DesktopMotion.of(
                              context,
                              _slideshow
                                  ? _slideshowCrossfade
                                  : const Duration(milliseconds: 450),
                            ),
                            switchInCurve: Curves.easeInOutCubic,
                            switchOutCurve: Curves.easeInOutCubic,
                            transitionBuilder: semanticsSafeFadeTransition,
                            layoutBuilder:
                                (currentChild, previousChildren) =>
                                    excludeExitingSemanticsStack(
                                      currentChild,
                                      previousChildren,
                                      fit: StackFit.expand,
                                    ),
                            child:
                                photo == null
                                    ? const ColoredBox(
                                      key: ValueKey<String>('viewer-bg-empty'),
                                      color: DesktopPalette.stageBlack,
                                    )
                                    : SlideshowBlurredCover(
                                      key: ValueKey<String>(
                                        'viewer-bg-${photo.id}',
                                      ),
                                      photo: photo,
                                    ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (photo == null) ...[
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: 64,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        const DesktopWindowDragRegion(child: SizedBox.expand()),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: DesktopIconButton(
                              icon: DesktopIcons.left,
                              size: 36,
                              iconSize: 18,
                              tooltip: l10n.photosClose,
                              onPressed: _close,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Center(
                    child:
                        detailAsync.isLoading && !detailAsync.hasError
                            ? SizedBox(
                              width: 32,
                              height: 32,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: skin.accent,
                              ),
                            )
                            : DesktopErrorView(
                              message:
                                  detailAsync.hasError
                                      ? errorReason(detailAsync.error!, l10n)
                                      : l10n.photosNoPhotos,
                              onBack: _close,
                              onRetry:
                                  () => ref.invalidate(
                                    photoDetailProvider(_currentId),
                                  ),
                              minHeightFactor: 0,
                            ),
                  ),
                ] else ...[
                  _ViewerStage(
                    stageKey: _stageKey,
                    imageKey: _stageImageKey,
                    photo: photo,
                    zoom: _zoom,
                    rotation: _rotation,
                    slideshow: _slideshow && !_slideshowPaused,
                    slideshowActive: _slideshow,
                    chromeVisible: chromeVisible,
                    hasFilmstrip:
                        !_slideshow && _thumbnailsVisible && list.length > 1,
                    kenBurnsDuration: _kenBurnsDuration,
                    crossfadeDuration: _slideshowCrossfade,
                    infoOpen: _info,
                    onDismissInfo:
                        _slideshow
                            ? _toggleSlideshowPause
                            : () => _setInfoOpen(false),
                    onDoubleTapDown: (pos) => _lastDoubleTapLocal = pos,
                    onDoubleTap: _toggleZoom,
                    onWheel: _onWheel,
                    onImageError: _onPhotoImageError,
                    videoUrl: videoUrl,
                    motionUrl: motionUrl,
                    motionPlaying: _motionPlaying && motionUrl != null,
                    onToggleMotion: _toggleMotion,
                    onVideoError: _handleVideoPlayError,
                    onMotionError: _handleMotionPlayError,
                  ),
                  Positioned.fill(
                    child: FadeTransition(
                      opacity: chromeOpacity,
                      alwaysIncludeSemantics: true,
                      child: Stack(
                        children: [
                          // 样例只给顶栏与胶片条各自的条带加渐变（`.vw-top` /
                          // `.vw-filmstrip`），舞台本身不做任何蒙版：全屏暗纱会
                          // 把照片下半部压暗，落地第一帧看起来就不是原图了。
                          if (_slideshow)
                            _SlideshowEditorialOverlay(
                              photo: photo,
                              index: math.max(index, 0),
                              total: list.length,
                              paused: _slideshowPaused,
                              slideProgress: _slideProgress,
                            ),
                          _TopBar(
                            photo: photo,
                            index: index,
                            total: list.length,
                            info: _info,
                            slideshow: _slideshow,
                            slideshowPaused: _slideshowPaused,
                            slideshowIntervalSeconds: _slideshowIntervalSeconds,
                            visible: chromeVisible,
                            favorite: photo.favorite,
                            onClose: _close,
                            onToggleInfo: () => _setInfoOpen(!_info),
                            onToggleSlideshow: _toggleSlideshow,
                            onToggleSlideshowPause: _toggleSlideshowPause,
                            onCycleSlideshowInterval: _cycleSlideshowInterval,
                            onRotate: () => setState(() => _rotation += 90),
                            onToggleFavorite: () => _toggleFavorite(photo),
                            onEdit:
                                () => desktopPush(
                                  context,
                                  '/photos/${photo.id}/edit',
                                ),
                            onShare: () {
                              if (_slideshow && !_slideshowPaused) {
                                _toggleSlideshowPause();
                              }
                              setState(() {
                                _info = false;
                                _shareOpen = _shareScrimMounted = true;
                              });
                            },
                            onDelete: () => unawaited(_moveToTrash(photo)),
                          ),
                          _NavButton(
                            alignment: Alignment.centerLeft,
                            icon: DesktopIcons.left,
                            tooltip: l10n.desktopPhotosPrevious,
                            visible: chromeVisible,
                            onPressed: list.length > 1 ? () => _step(-1) : null,
                          ),
                          _NavButton(
                            alignment: Alignment.centerRight,
                            icon: DesktopIcons.chevron,
                            tooltip: l10n.desktopPhotosNext,
                            visible: chromeVisible,
                            horizontalInset: _info ? 366 : 20,
                            onPressed:
                                list.length > 1 || canLoadNextPage
                                    ? () => _step(1)
                                    : null,
                          ),
                          if (!_slideshow)
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: IgnorePointer(
                                ignoring: !chromeVisible,
                                child: AnimatedOpacity(
                                  opacity: chromeVisible ? 1 : 0,
                                  duration: DesktopMotion.of(
                                    context,
                                    DesktopMotion.viewerChrome,
                                  ),
                                  alwaysIncludeSemantics: true,
                                  child: _Filmstrip(
                                    photos: list,
                                    currentPhoto: photo,
                                    currentIndex: math.max(index, 0),
                                    slideshow: _slideshow,
                                    thumbnailsVisible: _thumbnailsVisible,
                                    deferThumbnails: !_flightSettled,
                                    slideProgress: _slideProgress,
                                    onPick: _select,
                                    onToggleSlideshow: _toggleSlideshow,
                                    onToggleThumbnails:
                                        () => setState(
                                          () =>
                                              _thumbnailsVisible =
                                                  !_thumbnailsVisible,
                                        ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  _ViewerPanels(
                    infoOpen: _info,
                    infoMounted: _infoMounted,
                    photo: photo,
                    scale: _scale,
                    onCloseInfo: () => _setInfoOpen(false),
                    onInfoDismissed: () {
                      if (!_info && _infoMounted && mounted) {
                        setState(() => _infoMounted = false);
                      }
                    },
                    onZoom: _setScale,
                    shareOpen: _shareOpen,
                    shareScrimMounted: _shareScrimMounted,
                    onCloseShare: () => setState(() => _shareOpen = false),
                    onShareScrimDismissed: () {
                      if (!_shareOpen && _shareScrimMounted && mounted) {
                        setState(() => _shareScrimMounted = false);
                      }
                    },
                    onShareDone: () => setState(() => _shareOpen = false),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _step(int delta) {
    final browseScope = ref.read(photoBrowseScopeProvider);
    final libraryPhotos =
        ref.read(photoListProvider).asData?.value.items ?? const <PhotoItem>[];
    final list =
        browseScope.contains(_currentId) ? browseScope.photos : libraryPhotos;
    if (list.isEmpty) return;
    final index = list.indexWhere((photo) => photo.id == _currentId);
    final source =
        browseScope.contains(_currentId)
            ? browseScope.source
            : PhotoBrowseSource.library;
    if (delta > 0 && index == list.length - 1) {
      final hasMore = switch (source) {
        PhotoBrowseSource.library =>
          ref.read(photoListProvider).asData?.value.hasMore ?? false,
        PhotoBrowseSource.favorites =>
          ref.read(photoFavoritesProvider).asData?.value.hasMore ?? false,
        _ => false,
      };
      if (hasMore) {
        unawaited(
          _loadMoreBrowsePhotos(source: source, previousLength: list.length),
        );
        return;
      }
    }
    _select(_nextBrowsePhoto(list, index, delta).id);
  }

  Future<void> _loadMoreBrowsePhotos({
    required PhotoBrowseSource source,
    required int previousLength,
  }) async {
    if (_loadingMoreBrowsePhotos) return;
    setState(() => _loadingMoreBrowsePhotos = true);
    final l10n = AppLocalizations.of(context);
    try {
      switch (source) {
        case PhotoBrowseSource.library:
          await ref.read(photoListProvider.notifier).loadMore();
        case PhotoBrowseSource.favorites:
          await ref.read(photoFavoritesProvider.notifier).loadMore();
        case PhotoBrowseSource.album ||
            PhotoBrowseSource.timeline ||
            PhotoBrowseSource.locations ||
            PhotoBrowseSource.tag:
          return;
      }
      if (!mounted) return;
      final orders = ref.read(photoDisplayOrderProvider);
      final updatedPhotos = switch (source) {
        PhotoBrowseSource.library => applyPhotoLibraryDisplayOrder(
          ref.read(photoListProvider).asData?.value.items ?? const [],
          orders,
        ),
        PhotoBrowseSource.favorites => applyPhotoDisplayOrder(
          ref.read(photoFavoritesProvider).asData?.value.items ?? const [],
          orders['favorites'],
        ),
        _ => const <PhotoItem>[],
      };
      if (updatedPhotos.length <= previousLength) return;
      ref.read(photoBrowseScopeProvider.notifier).set(updatedPhotos, source);
      _step(1);
    } on Object catch (error) {
      if (!mounted) return;
      showDesktopToast(
        context,
        failureToast(l10n, l10n.modulePhotosTitle, error),
        kind: DesktopToastKind.error,
      );
    } finally {
      if (mounted) setState(() => _loadingMoreBrowsePhotos = false);
    }
  }

  void _select(String id) {
    setState(() {
      _currentId = id;
      _rotation = 0;
      _scale = 1;
      _motionPlaying = false;
      _zoom.value = Matrix4.identity();
    });
    _rememberCurrentPhotoAmbient();
    if (_slideshow) _slideProgress.forward(from: 0);
  }

  void _close() {
    _slideProgress.stop();
    // 覆盖层只 push 不 go：直接 go 会把来路换成照片页，系统返回即退出应用。
    exitDetailRoute(context, fallbackRoute: '/photos');
  }

  void _toggleZoom() {
    if (_scale > 1.05) {
      _zoom.value = Matrix4.identity();
      return;
    }
    final stageBox = _stageKey.currentContext?.findRenderObject();
    final imageBox = _stageImageKey.currentContext?.findRenderObject();
    final double targetScale;
    if (stageBox is RenderBox &&
        stageBox.hasSize &&
        imageBox is RenderBox &&
        imageBox.hasSize) {
      targetScale = resolvePhotoDoubleTapScale(
        stageSize: stageBox.size,
        imageSize: imageBox.size,
      );
    } else {
      targetScale = 2.4;
    }
    _setScale(targetScale, focalPoint: _lastDoubleTapLocal);
  }

  void _setScale(double value, {Offset? focalPoint}) {
    final nextScale = value.clamp(1.0, 5.0);
    if (nextScale <= 1.001) {
      _zoom.value = Matrix4.identity();
      return;
    }
    final box = _stageKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize || box.size.isEmpty) {
      _zoom.value = Matrix4.diagonal3Values(nextScale, nextScale, 1);
      return;
    }
    final size = box.size;
    final current = _zoom.value;
    final oldScale = current.getMaxScaleOnAxis().clamp(1.0, 5.0);
    final oldTx = current.storage[12];
    final oldTy = current.storage[13];
    final focal = focalPoint ?? Offset(size.width / 2, size.height / 2);
    final sceneX = (focal.dx - oldTx) / oldScale;
    final sceneY = (focal.dy - oldTy) / oldScale;
    final minTx = size.width * (1.0 - nextScale);
    final minTy = size.height * (1.0 - nextScale);
    final nextTx = (focal.dx - sceneX * nextScale).clamp(minTx, 0.0);
    final nextTy = (focal.dy - sceneY * nextScale).clamp(minTy, 0.0);
    _zoom.value =
        Matrix4.identity()
          ..translateByDouble(nextTx, nextTy, 0.0, 1.0)
          ..scaleByDouble(nextScale, nextScale, 1.0, 1.0);
  }

  void _onWheel(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    _setScale(_scale - event.scrollDelta.dy * 0.002);
  }

  void _toggleSlideshow() {
    final start = !_slideshow;
    setState(() {
      _slideshow = start;
      _slideshowPaused = false;
      _slideshowIdle = false;
      if (start) {
        _info = false;
        _motionPlaying = false;
        _scale = 1;
        _zoom.value = Matrix4.identity();
      }
    });
    if (start) {
      _slideProgress
        ..duration = Duration(seconds: _slideshowIntervalSeconds)
        ..forward(from: 0);
      _bumpSlideshowIdle();
      showDesktopToast(
        context,
        AppLocalizations.of(context).desktopSlideshowStarted,
        icon: DesktopIcons.play,
      );
    } else {
      _slideshowIdleTimer?.cancel();
      _slideshowIdleTimer = null;
      _slideProgress
        ..stop()
        ..reset();
    }
  }

  void _toggleSlideshowPause() {
    if (!_slideshow) return;
    setState(() => _slideshowPaused = !_slideshowPaused);
    if (_slideshowPaused) {
      _slideProgress.stop();
    } else {
      _slideProgress.forward();
    }
    _bumpSlideshowIdle();
  }

  void _cycleSlideshowInterval() {
    final idx = _slideshowIntervalOptions.indexOf(_slideshowIntervalSeconds);
    final next =
        _slideshowIntervalOptions[(idx + 1) % _slideshowIntervalOptions.length];
    setState(() => _slideshowIntervalSeconds = next);
    _slideProgress.duration = Duration(seconds: next);
    if (_slideshow && !_slideshowPaused) _slideProgress.forward(from: 0);
    _bumpSlideshowIdle();
    showDesktopToast(context, '${next}s', icon: DesktopIcons.clock);
  }

  void _toggleMotion() {
    final photo = _currentPhoto();
    if (photo?.isMotionReady != true) return;
    final play = !_motionPlaying;
    setState(() {
      _motionPlaying = play;
      if (play) {
        _slideshow = false;
        _slideshowPaused = false;
        _slideshowIdle = false;
        _info = false;
        _rotation = 0;
        _scale = 1;
        _zoom.value = Matrix4.identity();
      }
    });
    if (play) {
      _slideshowIdleTimer?.cancel();
      _slideshowIdleTimer = null;
      _slideProgress
        ..stop()
        ..reset();
    }
  }

  void _handleVideoPlayError() {
    if (!mounted) return;
    showDesktopToast(
      context,
      AppLocalizations.of(context).filesCannotLoadVideo,
      kind: DesktopToastKind.error,
      icon: DesktopIcons.info,
    );
  }

  void _handleMotionPlayError() {
    if (!mounted) return;
    setState(() => _motionPlaying = false);
    showDesktopToast(
      context,
      AppLocalizations.of(context).photosMotionPlayFailed,
      kind: DesktopToastKind.error,
      icon: DesktopIcons.info,
    );
  }

  Future<void> _toggleFavorite(PhotoItem photo) async {
    if (!_favoriteInFlightIds.add(photo.id)) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(photoCenterControllerProvider.notifier)
          .toggleFavorite(photo.id, currentFavorite: photo.favorite);
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      showDesktopToast(
        context,
        failureToast(l10n, l10n.photosFavorite, error),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    } finally {
      _favoriteInFlightIds.remove(photo.id);
    }
  }

  Future<void> _moveToTrash(PhotoItem photo) async {
    if (!_deletingIds.add(photo.id)) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    try {
      final container = ProviderScope.containerOf(context, listen: false);
      await ref
          .read(photoCenterControllerProvider.notifier)
          .movePhotoToTrash(photo.id);
      if (!mounted) {
        return;
      }
      ref.read(photoBrowseScopeProvider.notifier).removePhoto(photo.id);
      showDesktopToast(
        context,
        l10n.desktopPhotosMovedToTrash(1),
        icon: DesktopIcons.trash,
        actionLabel: l10n.desktopUndo,
        onAction: () => unawaited(_restoreFromTrash(container, photo.id, l10n)),
      );
      final browseScope = ref.read(photoBrowseScopeProvider);
      final libraryPhotos =
          ref.read(photoListProvider).asData?.value.items ??
          const <PhotoItem>[];
      final sourceList =
          browseScope.photos.isNotEmpty ? browseScope.photos : libraryPhotos;
      final remaining = sourceList.where((p) => p.id != photo.id).toList();
      if (remaining.isEmpty) {
        _close();
      } else {
        _select(remaining.first.id);
      }
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      showDesktopToast(
        context,
        failureToast(l10n, l10n.photosDelete, error),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    } finally {
      _deletingIds.remove(photo.id);
    }
  }

  Future<void> _restoreFromTrash(
    ProviderContainer container,
    String photoId,
    AppLocalizations l10n,
  ) async {
    try {
      await container
          .read(photoCenterControllerProvider.notifier)
          .restorePhotoFromTrash(photoId);
      container
          .read(desktopToastProvider.notifier)
          .show(l10n.photosTrashRestored, icon: DesktopIcons.check);
    } on Object catch (error) {
      container
          .read(desktopToastProvider.notifier)
          .show(
            failureToast(l10n, l10n.photosRestore, error),
            kind: DesktopToastKind.error,
            icon: DesktopIcons.info,
          );
    }
  }

  KeyEventResult _onKey(KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (isDesktopTextInputFocused() || hasDesktopControlModifier()) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final photo = _currentPhoto();
    final isVideo = photo?.isVideo == true;
    final canEdit = !isVideo && !_shareOpen && !_slideshow;
    if (key == LogicalKeyboardKey.escape) {
      if (_shareOpen) {
        setState(() => _shareOpen = false);
      } else if (_slideshow) {
        _toggleSlideshow();
      } else {
        _info ? _setInfoOpen(false) : _close();
      }
    } else if (key == LogicalKeyboardKey.arrowRight) {
      _step(1);
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      _step(-1);
    } else if (key == LogicalKeyboardKey.delete && !_shareOpen && !_slideshow) {
      if (photo != null) unawaited(_moveToTrash(photo));
    } else if (key == LogicalKeyboardKey.keyI && !_slideshow) {
      _setInfoOpen(!_info);
    } else if (canEdit && key == LogicalKeyboardKey.keyR) {
      setState(() => _rotation += 90);
    } else if (!isVideo &&
        (key == LogicalKeyboardKey.equal || key == LogicalKeyboardKey.add)) {
      _setScale(_scale + 0.5);
    } else if (!isVideo && key == LogicalKeyboardKey.minus) {
      _setScale(_scale - 0.5);
    } else if (key == LogicalKeyboardKey.space) {
      _slideshow ? _toggleSlideshowPause() : _toggleSlideshow();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }
}

PhotoItem _nextBrowsePhoto(
  List<PhotoItem> photos,
  int currentIndex,
  int delta,
) {
  final index = currentIndex < 0 ? 0 : currentIndex;
  return photos[(index + delta + photos.length) % photos.length];
}

/// 当前照片解析：详情缓存 → 浏览作用域 → 列表页。
///
/// 抽到 part 里只为把页面文件留在源码行数棘轮内：它只读 provider，
/// 不触碰页面状态，语义上仍属于查看器。
extension _ViewerCurrentPhoto on _DesktopPhotoViewerPageState {
  PhotoItem? _currentPhoto() {
    final detail = ref.read(photoDetailProvider(_currentId)).asData?.value;
    if (detail != null) return detail;
    final browseScope = ref.read(photoBrowseScopeProvider);
    if (browseScope.contains(_currentId)) {
      for (final item in browseScope.photos) {
        if (item.id == _currentId) return item;
      }
    }
    final items = ref.read(photoListProvider).asData?.value.items;
    if (items == null) return null;
    for (final item in items) {
      if (item.id == _currentId) return item;
    }
    return null;
  }
}

/// 底部胶片条与幻灯片底部栏融合组件：
/// - 72×48 缩略图（圆角 4px、当前项 100% + 2px 白色高亮框、非当前项 45%）
/// - `ScrollController` 自动居中当前项
/// - 内置「隐藏/显示」折叠切换（`AnimatedSize`）与左下精简元信息
/// - 幻灯片态展示大号轻字重标题、地点/日期元信息、播放/暂停与分段进度条
class _Filmstrip extends StatefulWidget {
  const _Filmstrip({
    required this.photos,
    required this.currentPhoto,
    required this.currentIndex,
    required this.slideshow,
    required this.thumbnailsVisible,
    required this.slideProgress,
    required this.onPick,
    required this.onToggleSlideshow,
    required this.onToggleThumbnails,
    this.deferThumbnails = false,
  });

  final List<PhotoItem> photos;
  final PhotoItem currentPhoto;
  final int currentIndex;
  final bool slideshow;
  final bool thumbnailsVisible;
  final bool deferThumbnails;
  final ValueListenable<double> slideProgress;
  final ValueChanged<String> onPick;
  final VoidCallback onToggleSlideshow;
  final VoidCallback onToggleThumbnails;

  @override
  State<_Filmstrip> createState() => _FilmstripState();
}

class _FilmstripState extends State<_Filmstrip> {
  static const double _thumbWidth = 56;
  static const double _thumbHeight = 44;
  static const double _thumbGap = 8;
  static const double _itemExtent = _thumbWidth + _thumbGap;

  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _centerCurrent(animate: false);
    });
  }

  @override
  void didUpdateWidget(covariant _Filmstrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    final currentChanged =
        oldWidget.currentIndex != widget.currentIndex ||
        oldWidget.currentPhoto.id != widget.currentPhoto.id;
    final reopened = !oldWidget.thumbnailsVisible && widget.thumbnailsVisible;
    final thumbnailsReady =
        oldWidget.deferThumbnails && !widget.deferThumbnails;
    if (currentChanged || reopened || thumbnailsReady) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _centerCurrent(animate: !reopened && !thumbnailsReady);
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _centerCurrent({required bool animate}) {
    if (!mounted || !_scrollController.hasClients || widget.photos.isEmpty) {
      return;
    }
    final position = _scrollController.position;
    if (!position.hasViewportDimension || position.maxScrollExtent <= 0) {
      return;
    }
    final clampedIndex = widget.currentIndex.clamp(0, widget.photos.length - 1);
    final itemCenter = clampedIndex * _itemExtent + _thumbWidth / 2;
    final target = (itemCenter - position.viewportDimension / 2).clamp(
      0.0,
      position.maxScrollExtent,
    );
    if ((position.pixels - target).abs() < 1) {
      return;
    }
    if (!animate) {
      _scrollController.jumpTo(target);
      return;
    }
    final duration = DesktopMotion.of(context, DesktopMotion.soft);
    if (duration == Duration.zero) {
      _scrollController.jumpTo(target);
      return;
    }
    unawaited(
      _scrollController.animateTo(
        target,
        duration: duration,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  String _metaLine(PhotoItem photo, bool preferZh) {
    final location =
        photo.locationDisplay(preferZh: preferZh) ?? _placeLabel(photo);
    final date = photo.dateTaken ?? photo.createdAt;
    final dateText =
        date == null
            ? null
            : '${date.year}-${date.month.toString().padLeft(2, '0')}-'
                '${date.day.toString().padLeft(2, '0')}';
    return [
      location,
      dateText,
    ].whereType<String>().where((part) => part.isNotEmpty).join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final preferZh = Localizations.localeOf(context).languageCode == 'zh';
    final meta = _metaLine(widget.currentPhoto, preferZh);
    final hasMultiple = widget.photos.length > 1;
    final toggleButton =
        hasMultiple
            ? TextButton(
              onPressed: widget.onToggleThumbnails,
              child: Text(
                widget.thumbnailsVisible
                    ? l10n.photosStripHide
                    : l10n.photosStripShow,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.55),
                  fontSize: AppTypography.labelSmall,
                  letterSpacing: 0.08,
                ),
              ),
            )
            : const SizedBox.shrink();

    // 样例 `.vw-filmstrip { background: linear-gradient(transparent,
    // rgba(0,0,0,.6)) }`：暗纱只在胶片条这一条，照片本身不受影响。
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00000000), Color(0x99000000)],
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          0,
          24,
          20 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.slideshow) ...[
              Text(
                widget.currentPhoto.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: AppTypography.headlineSmall,
                  fontWeight: FontWeight.w300,
                  letterSpacing: -0.01,
                ),
              ),
              if (meta.isNotEmpty)
                Text(
                  meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.45),
                    fontSize: AppTypography.bodySmall,
                    letterSpacing: 0.06,
                    fontWeight: FontWeight.w300,
                  ),
                ),
              const SizedBox(height: 16),
              Row(
                children: [
                  IconButton(
                    tooltip: l10n.photosPause,
                    onPressed: widget.onToggleSlideshow,
                    icon: Icon(
                      DesktopIcons.pause,
                      color: Colors.white.withValues(alpha: 0.85),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SlideshowSegments(
                      count: widget.photos.length,
                      current: widget.currentIndex,
                      isPlaying: widget.slideshow,
                      progress: widget.slideProgress,
                      onTap: (index) {
                        if (index >= 0 && index < widget.photos.length) {
                          widget.onPick(widget.photos[index].id);
                        }
                      },
                    ),
                  ),
                  if (hasMultiple) ...[const SizedBox(width: 12), toggleButton],
                ],
              ),
            ] else ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.currentPhoto.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.90),
                            fontSize: AppTypography.bodyMedium,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                        if (meta.isNotEmpty)
                          Text(
                            meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.48),
                              fontSize: AppTypography.bodySmall,
                              letterSpacing: 0.04,
                              fontWeight: FontWeight.w300,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (hasMultiple) ...[const SizedBox(width: 12), toggleButton],
                ],
              ),
            ],
            if (hasMultiple && !widget.slideshow)
              AnimatedSize(
                duration: DesktopMotion.of(
                  context,
                  const Duration(milliseconds: 320),
                ),
                curve: Curves.easeOutCubic,
                alignment: Alignment.bottomCenter,
                child:
                    widget.thumbnailsVisible
                        ? Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: DesktopHorizontalDragScope(
                            child: SizedBox(
                              height: _thumbHeight + 12,
                              child:
                                  widget.deferThumbnails
                                      ? const SizedBox.shrink()
                                      : ListView.separated(
                                        controller: _scrollController,
                                        scrollDirection: Axis.horizontal,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 6,
                                        ),
                                        itemCount: widget.photos.length,
                                        separatorBuilder:
                                            (_, _) => const SizedBox(
                                              width: _thumbGap,
                                            ),
                                        itemBuilder: (context, i) {
                                          final item = widget.photos[i];
                                          final active =
                                              item.id == widget.currentPhoto.id;
                                          final accent =
                                              DesktopSkin.of(context).accent;
                                          // 用前景暗纱替代逐项 Opacity，避免胶片条 15+ 缩略图各自分配离屏 saveLayer。
                                          return MouseRegion(
                                            cursor: SystemMouseCursors.click,
                                            child: GestureDetector(
                                              key: ValueKey<String>(
                                                'viewer-thumb-${item.id}',
                                              ),
                                              behavior: HitTestBehavior.opaque,
                                              onTap:
                                                  () => widget.onPick(item.id),
                                              child: AnimatedContainer(
                                                duration: DesktopMotion.of(
                                                  context,
                                                  DesktopMotion.fast,
                                                ),
                                                curve: DesktopMotion.spring,
                                                transform:
                                                    Matrix4.translationValues(
                                                      0,
                                                      active ? -4 : 0,
                                                      0,
                                                    ),
                                                child: AnimatedScale(
                                                  scale: active ? 1.1 : 1.0,
                                                  duration: DesktopMotion.of(
                                                    context,
                                                    DesktopMotion.fast,
                                                  ),
                                                  curve: DesktopMotion.spring,
                                                  child: Container(
                                                    width: _thumbWidth,
                                                    height: _thumbHeight,
                                                    decoration: BoxDecoration(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            8,
                                                          ),
                                                      border: Border.all(
                                                        color:
                                                            active
                                                                ? accent
                                                                : Colors
                                                                    .transparent,
                                                        width: 2,
                                                      ),
                                                    ),
                                                    child: Stack(
                                                      fit: StackFit.expand,
                                                      children: [
                                                        PhotoGridImage(
                                                          photoId: item.id,
                                                          contentVersion:
                                                              '${item.fileNodeId}:${item.edited ? 1 : 0}:${item.fileSize}',
                                                          fallbackUrl:
                                                              item.coverUrl,
                                                          borderRadius: 6,
                                                          placeholderColor:
                                                              DesktopSkin.of(
                                                                context,
                                                              ).raise2,
                                                          cacheWidth: 256,
                                                          fallbackBuilder:
                                                              (
                                                                context,
                                                              ) => ClipRRect(
                                                                borderRadius:
                                                                    BorderRadius.circular(
                                                                      6,
                                                                    ),
                                                                child: DesktopCover(
                                                                  url:
                                                                      item.coverUrl,
                                                                  kind:
                                                                      DesktopCoverKind
                                                                          .network,
                                                                  cacheKey:
                                                                      'desktop-photo-${item.id}',
                                                                  cacheWidth:
                                                                      256,
                                                                  fallbackIcon:
                                                                      DesktopIcons
                                                                          .image,
                                                                ),
                                                              ),
                                                        ),
                                                        if (!active)
                                                          const DecoratedBox(
                                                            decoration: BoxDecoration(
                                                              color: Color(
                                                                0x85000000,
                                                              ),
                                                              borderRadius:
                                                                  BorderRadius.all(
                                                                    Radius.circular(
                                                                      6,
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
                                        },
                                      ),
                            ),
                          ),
                        )
                        : const SizedBox.shrink(),
              ),
          ],
        ),
      ),
    );
  }
}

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
            // 对齐原型 desktop.css:350 `.vw-nav`：52×52 圆形半透底、静息半透、悬停 1.1× 放大。
            // 直接用背景与图标色值透明度替代静息态 AnimatedOpacity(0.5)，消除每帧 2 次离屏 saveLayer。
            child: DesktopHover(
              cursor: SystemMouseCursors.click,
              builder:
                  (context, hovered) => AnimatedScale(
                    scale: hovered ? 1.1 : 1.0,
                    duration: DesktopMotion.of(context, DesktopMotion.fast),
                    curve: DesktopMotion.ease,
                    child: ClipOval(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(
                            alpha: hovered ? 0.22 : 0.08,
                          ),
                          border: Border.all(
                            color: Colors.white.withValues(
                              alpha: hovered ? 0.24 : 0.11,
                            ),
                          ),
                        ),
                        child: DesktopIconButton(
                          icon: icon,
                          size: 52,
                          iconSize: 26,
                          color: Colors.white.withValues(
                            alpha: hovered ? 1.0 : 0.55,
                          ),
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
    required this.onToggleSlideshowPause,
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
  final VoidCallback onToggleSlideshowPause;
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
    final preferZh = Localizations.localeOf(
      context,
    ).languageCode.toLowerCase().startsWith('zh');
    final topTitle =
        photo.locationDisplay(preferZh: preferZh) ??
        _placeLabel(photo) ??
        photo.title;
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
                                topTitle,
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
                        onPressed:
                            slideshow
                                ? onToggleSlideshowPause
                                : onToggleSlideshow,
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
