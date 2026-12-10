import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// 照片查看器退出飞行时的起止快照：记录当前页照片、目标瓦片几何与退出起点变换。
@immutable
class PhotoExitSnapshot {
  const PhotoExitSnapshot({
    required this.photoId,
    required this.skipFlight,
    this.destinationRect,
    this.destinationRadius = 0,
    this.startOffset = Offset.zero,
    this.startScale = 1.0,
    this.startBackdropAlpha = 1.0,
  });

  final String photoId;
  final bool skipFlight;
  final Rect? destinationRect;
  final double destinationRadius;
  final Offset startOffset;
  final double startScale;
  final double startBackdropAlpha;
}

/// 当前照片查看器共享元素转场的源图几何与种子位图信息。
@immutable
class PhotoTransitionRequest {
  const PhotoTransitionRequest({
    required this.photoId,
    required this.sourceRect,
    required this.imageUrl,
    required this.cacheKey,
    required this.sourceRadius,
    this.memCacheWidth,
    this.memCacheHeight,
    this.seedProvider,
  });

  final String photoId;
  final Rect sourceRect;
  final String imageUrl;
  final String cacheKey;
  final double sourceRadius;
  final int? memCacheWidth;
  final int? memCacheHeight;

  /// 与来源瓦片缓存键完全一致的 ImageProvider，使舞台第 0 帧即可同步出图。
  final ImageProvider? seedProvider;
}

class _SourceAnchorEntry {
  _SourceAnchorEntry({
    required this.photoId,
    required this.context,
    required this.radius,
  });

  final String photoId;
  final BuildContext context;
  final double radius;
}

/// 在全屏照片查看器路由与来源网格之间协调原地共享元素转场。
///
/// 查看器挂在根 Navigator，来源网格挂在分支 Navigator；两者不再各自使用
/// `Hero`（跨层嵌套 Navigator 中 current 路由的 Hero 仍会配对并与自绘转场冲突），
/// 而是由本注册表统一维护来源瓦片锚点、源图可见性以及退出时的动态落点重定位。
abstract final class PhotoTransitionRegistry {
  static PhotoTransitionRequest? _activeRequest;
  static PhotoExitSnapshot? _exitSnapshot;
  static String? _currentViewerPhotoId;

  static final ValueNotifier<Set<String>> hiddenPhotoIds =
      ValueNotifier<Set<String>>(<String>{});

  static final Map<String, List<_SourceAnchorEntry>> _sourceAnchors =
      <String, List<_SourceAnchorEntry>>{};

  static PhotoTransitionRequest? requestFor(String photoId) {
    final request = _activeRequest;
    return request?.photoId == photoId ? request : null;
  }

  static PhotoExitSnapshot? get exitSnapshot => _exitSnapshot;

  static String? get currentViewerPhotoId => _currentViewerPhotoId;

  static void setCurrentViewerPhotoId(String photoId) {
    _currentViewerPhotoId = photoId;
  }

  static void registerSource({
    required String photoId,
    required BuildContext context,
    double radius = 0,
  }) {
    if (photoId.isEmpty) return;
    final list = _sourceAnchors.putIfAbsent(
      photoId,
      () => <_SourceAnchorEntry>[],
    );
    list.removeWhere((e) => identical(e.context, context));
    list.add(
      _SourceAnchorEntry(photoId: photoId, context: context, radius: radius),
    );
  }

  static void unregisterSource({
    required String photoId,
    required BuildContext context,
  }) {
    final list = _sourceAnchors[photoId];
    if (list == null) return;
    list.removeWhere((e) => identical(e.context, context));
    if (list.isEmpty) {
      _sourceAnchors.remove(photoId);
    }
  }

  /// 构造与来源瓦片缓存键对齐的种子 ImageProvider。
  static ImageProvider? buildSeedProvider({
    required String imageUrl,
    required String cacheKey,
    int? memCacheWidth,
    int? memCacheHeight,
  }) {
    if (imageUrl.isEmpty) return null;
    final base = CachedNetworkImageProvider(imageUrl, cacheKey: cacheKey);
    if (memCacheWidth == null && memCacheHeight == null) {
      return base;
    }
    return ResizeImage(base, width: memCacheWidth, height: memCacheHeight);
  }

  static void capture({
    required BuildContext context,
    required String photoId,
    required String imageUrl,
    required String cacheKey,
    double sourceRadius = 4,
    Rect? sourceRect,
    int? memCacheWidth,
    int? memCacheHeight,
    ImageProvider? seedProvider,
  }) {
    if (imageUrl.isEmpty ||
        !context.mounted ||
        MediaQuery.disableAnimationsOf(context)) {
      return;
    }
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return;
    final origin = renderObject.localToGlobal(Offset.zero);
    final rect = sourceRect ?? (origin & renderObject.size);
    if (rect.isEmpty) return;

    int? resolvedWidth = memCacheWidth;
    if (resolvedWidth == null && memCacheHeight == null) {
      final pixelWidth = rect.width * MediaQuery.devicePixelRatioOf(context);
      resolvedWidth =
          ((pixelWidth / 128).ceil() * 128).clamp(128, 1024).toInt();
    }

    final resolvedSeed =
        seedProvider ??
        buildSeedProvider(
          imageUrl: imageUrl,
          cacheKey: cacheKey,
          memCacheWidth: resolvedWidth,
          memCacheHeight: memCacheHeight,
        );

    _activeRequest = PhotoTransitionRequest(
      photoId: photoId,
      sourceRect: rect,
      imageUrl: imageUrl,
      cacheKey: cacheKey,
      sourceRadius: sourceRadius,
      memCacheWidth: resolvedWidth,
      memCacheHeight: memCacheHeight,
      seedProvider: resolvedSeed,
    );
    _exitSnapshot = null;
    _currentViewerPhotoId = photoId;
    // 原地飞行第 0 帧即由查看器舞台承接绘制，立即隐藏源瓦片避免叠影。
    hiddenPhotoIds.value = <String>{photoId};
  }

  static void setSourceHidden(PhotoTransitionRequest request, bool hidden) {
    if (!identical(_activeRequest, request)) return;
    final targetId = _exitSnapshot?.photoId ?? request.photoId;
    final current = hiddenPhotoIds.value;
    if (hidden) {
      if (current.length == 1 && current.contains(targetId)) return;
      hiddenPhotoIds.value = <String>{targetId};
    } else {
      if (current.isEmpty) return;
      hiddenPhotoIds.value = <String>{};
    }
  }

  /// 退出前定位当前照片对应的来源瓦片；若瓦片滚出视口，先滚动居中再测量。
  static Future<void> prepareExit({
    required String currentPhotoId,
    required bool skipFlight,
    Offset startOffset = Offset.zero,
    double startScale = 1.0,
    double startBackdropAlpha = 1.0,
  }) async {
    final request = _activeRequest;
    if (request == null) return;
    _currentViewerPhotoId = currentPhotoId;

    if (skipFlight) {
      _exitSnapshot = PhotoExitSnapshot(
        photoId: currentPhotoId,
        skipFlight: true,
        startOffset: startOffset,
        startScale: startScale,
        startBackdropAlpha: startBackdropAlpha,
      );
      hiddenPhotoIds.value = <String>{};
      return;
    }

    final anchor = _findActiveAnchor(currentPhotoId);
    if (anchor == null) {
      // 未在网格找到对应瓦片：若仍是进入时那张则退回原矩形，否则降级淡出。
      if (currentPhotoId == request.photoId) {
        _exitSnapshot = PhotoExitSnapshot(
          photoId: currentPhotoId,
          skipFlight: false,
          destinationRect: request.sourceRect,
          destinationRadius: request.sourceRadius,
          startOffset: startOffset,
          startScale: startScale,
          startBackdropAlpha: startBackdropAlpha,
        );
        hiddenPhotoIds.value = <String>{currentPhotoId};
      } else {
        _exitSnapshot = PhotoExitSnapshot(
          photoId: currentPhotoId,
          skipFlight: true,
          startOffset: startOffset,
          startScale: startScale,
          startBackdropAlpha: startBackdropAlpha,
        );
        hiddenPhotoIds.value = <String>{};
      }
      return;
    }

    var rect = _measureAnchorRect(anchor);
    if (rect != null && !_isRectWithinViewport(anchor.context, rect)) {
      try {
        await Scrollable.ensureVisible(
          anchor.context,
          alignment: 0.5,
          duration: Duration.zero,
        );
        await SchedulerBinding.instance.endOfFrame;
      } on Object {
        // 滚动容器已卸载或无 Scrollable 祖先时忽略，直接按现有测量值兜底。
      }
      if (!identical(_activeRequest, request)) return;
      rect = _measureAnchorRect(anchor);
    }

    if (rect == null || rect.isEmpty) {
      _exitSnapshot = PhotoExitSnapshot(
        photoId: currentPhotoId,
        skipFlight: true,
        startOffset: startOffset,
        startScale: startScale,
        startBackdropAlpha: startBackdropAlpha,
      );
      hiddenPhotoIds.value = <String>{};
      return;
    }

    _exitSnapshot = PhotoExitSnapshot(
      photoId: currentPhotoId,
      skipFlight: false,
      destinationRect: rect,
      destinationRadius: anchor.radius,
      startOffset: startOffset,
      startScale: startScale,
      startBackdropAlpha: startBackdropAlpha,
    );
    hiddenPhotoIds.value = <String>{currentPhotoId};
  }

  /// 系统返回键直接触发路由反向时的同步兜底，不做异步滚动。
  static void ensureExitPreparedSync(PhotoTransitionRequest request) {
    if (!identical(_activeRequest, request) || _exitSnapshot != null) return;
    final photoId = _currentViewerPhotoId ?? request.photoId;
    final anchor = _findActiveAnchor(photoId);
    final rect = anchor == null ? null : _measureAnchorRect(anchor);
    if (rect != null && !rect.isEmpty) {
      _exitSnapshot = PhotoExitSnapshot(
        photoId: photoId,
        skipFlight: false,
        destinationRect: rect,
        destinationRadius: anchor!.radius,
      );
      hiddenPhotoIds.value = <String>{photoId};
      return;
    }
    if (photoId == request.photoId) {
      _exitSnapshot = PhotoExitSnapshot(
        photoId: photoId,
        skipFlight: false,
        destinationRect: request.sourceRect,
        destinationRadius: request.sourceRadius,
      );
      hiddenPhotoIds.value = <String>{photoId};
      return;
    }
    _exitSnapshot = PhotoExitSnapshot(photoId: photoId, skipFlight: true);
    hiddenPhotoIds.value = <String>{};
  }

  static _SourceAnchorEntry? _findActiveAnchor(String photoId) {
    final entries = _sourceAnchors[photoId];
    if (entries == null || entries.isEmpty) return null;
    for (var i = entries.length - 1; i >= 0; i--) {
      final entry = entries[i];
      if (!entry.context.mounted) continue;
      final ro = entry.context.findRenderObject();
      if (ro is RenderBox && ro.hasSize && ro.attached) {
        return entry;
      }
    }
    return null;
  }

  static Rect? _measureAnchorRect(_SourceAnchorEntry anchor) {
    if (!anchor.context.mounted) return null;
    final ro = anchor.context.findRenderObject();
    if (ro is! RenderBox || !ro.hasSize || !ro.attached) return null;
    final origin = ro.localToGlobal(Offset.zero);
    final rect = origin & ro.size;
    return rect.isEmpty ? null : rect;
  }

  static bool _isRectWithinViewport(BuildContext context, Rect rect) {
    if (!context.mounted) return true;
    final screen = MediaQuery.maybeSizeOf(context);
    if (screen == null) return true;
    return rect.top >= 0 &&
        rect.bottom <= screen.height &&
        rect.left >= 0 &&
        rect.right <= screen.width;
  }

  static void complete(PhotoTransitionRequest request) {
    if (!identical(_activeRequest, request)) return;
    _activeRequest = null;
    _exitSnapshot = null;
    _currentViewerPhotoId = null;
    // 路由转场的 State 在树锁定的 dispose 阶段结束；延后通知网格，避免
    // ValueListenableBuilder 在卸载过程中被同步标记重建。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_activeRequest != null) return;
      if (hiddenPhotoIds.value.isNotEmpty) {
        hiddenPhotoIds.value = <String>{};
      }
    });
  }
}

/// 让源缩略图在飞行期间消失，并在挂载期间自动登记瓦片锚点供退出重定位使用。
class PhotoTransitionSourceVisibility extends StatefulWidget {
  const PhotoTransitionSourceVisibility({
    required this.photoId,
    required this.child,
    this.sourceRadius = 0,
    super.key,
  });

  final String photoId;
  final double sourceRadius;
  final Widget child;

  @override
  State<PhotoTransitionSourceVisibility> createState() =>
      _PhotoTransitionSourceVisibilityState();
}

class _PhotoTransitionSourceVisibilityState
    extends State<PhotoTransitionSourceVisibility> {
  @override
  void initState() {
    super.initState();
    PhotoTransitionRegistry.registerSource(
      photoId: widget.photoId,
      context: context,
      radius: widget.sourceRadius,
    );
  }

  @override
  void didUpdateWidget(covariant PhotoTransitionSourceVisibility oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photoId != widget.photoId ||
        oldWidget.sourceRadius != widget.sourceRadius) {
      PhotoTransitionRegistry.unregisterSource(
        photoId: oldWidget.photoId,
        context: context,
      );
      PhotoTransitionRegistry.registerSource(
        photoId: widget.photoId,
        context: context,
        radius: widget.sourceRadius,
      );
    }
  }

  @override
  void dispose() {
    PhotoTransitionRegistry.unregisterSource(
      photoId: widget.photoId,
      context: context,
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Set<String>>(
      valueListenable: PhotoTransitionRegistry.hiddenPhotoIds,
      child: widget.child,
      builder:
          (context, hiddenIds, child) => Opacity(
            opacity: hiddenIds.contains(widget.photoId) ? 0 : 1,
            alwaysIncludeSemantics: true,
            child: child,
          ),
    );
  }
}
