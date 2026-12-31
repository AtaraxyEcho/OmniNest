import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart' show PipelineOwner;
import 'package:material_ui/material_ui.dart';
import 'package:omninest/features/photos/application/photo_grid_image_pipeline.dart';

/// 零拷贝承接 `PhotoGridImagePipeline` 内存已解码纹理的轻量占位组件。
///
/// 供照片墙 → 查看器共享元素飞行卡与查看器舞台底层共同复用：
/// 首帧同步克隆已在屏幕上的 360px GPU 纹理直接绘制，并在生命周期结束时释放句柄；
/// 未命中内存 LRU 时无缝回退至 [fallback]。
class WarmPhotoGridSnapshot extends StatefulWidget {
  const WarmPhotoGridSnapshot({
    required this.photoId,
    required this.fallback,
    this.fit = BoxFit.cover,
    this.filterQuality = FilterQuality.medium,
    super.key,
  });

  final String photoId;
  final Widget fallback;
  final BoxFit fit;
  final FilterQuality filterQuality;

  @override
  State<WarmPhotoGridSnapshot> createState() => _WarmPhotoGridSnapshotState();
}

class _WarmPhotoGridSnapshotState extends State<WarmPhotoGridSnapshot> {
  ui.Image? _warmImage;

  @override
  void initState() {
    super.initState();
    _warmImage = PhotoGridImagePipeline.instance.getSyncForPhoto(
      widget.photoId,
    );
  }

  @override
  void didUpdateWidget(covariant WarmPhotoGridSnapshot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photoId != widget.photoId) {
      _warmImage?.dispose();
      _warmImage = PhotoGridImagePipeline.instance.getSyncForPhoto(
        widget.photoId,
      );
    }
  }

  @override
  void dispose() {
    _warmImage?.dispose();
    _warmImage = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final warmImage = _warmImage;
    if (warmImage != null) {
      return RawImage(
        image: warmImage,
        fit: widget.fit,
        filterQuality: widget.filterQuality,
      );
    }
    return widget.fallback;
  }
}

/// 照片墙单 Draw-Call 圆角缩略图组件：
///
/// - 命中内存 LRU 时 0ms 同步渲染；
/// - 异步解码完成后经 `ValueNotifier<ui.Image?>` 直刷 `_RenderRoundedPhoto.markNeedsPaint()`，
///   滚动期间零 `setState`、零 Element 重建、零布局脏标；
/// - 使用 `Canvas.drawRRect` + `ImageShader` 直接绘制抗锯齿圆角位图，
///   消除每张照片外层 `ClipRRect` 的 GPU 模板裁切通道；
/// - 高速滚轮滑行期间延后未命中内存缓存的新卡片解码，落稳后按 LIFO 优先补齐。
class PhotoGridImage extends StatefulWidget {
  const PhotoGridImage({
    required this.photoId,
    required this.fallbackUrl,
    required this.borderRadius,
    required this.placeholderColor,
    required this.fallbackBuilder,
    this.contentVersion,
    this.cacheWidth,
    this.pipeline,
    this.scrollVelocityOf,
    this.scrollActiveListenable,
    this.deferVelocityThresholdPxPerSec = 2400.0,
    super.key,
  });

  final String photoId;
  final String? fallbackUrl;
  final double borderRadius;
  final Color placeholderColor;
  final WidgetBuilder fallbackBuilder;

  /// 稳定的内容版本指纹（如 `fileNodeId:edited:fileSize`），避免照片编辑或替换后展示陈旧磁盘缓存。
  final String? contentVersion;
  final int? cacheWidth;
  final PhotoGridImagePipeline? pipeline;
  final double Function()? scrollVelocityOf;
  final ValueListenable<bool>? scrollActiveListenable;
  final double deferVelocityThresholdPxPerSec;

  @override
  State<PhotoGridImage> createState() => _PhotoGridImageState();
}

class _PhotoGridImageState extends State<PhotoGridImage> {
  final ValueNotifier<ui.Image?> _imageNotifier = ValueNotifier<ui.Image?>(
    null,
  );
  PhotoGridLoadHandle? _handle;
  bool _waitingForScrollSettle = false;
  bool _failed = false;

  PhotoGridImagePipeline get _pipeline =>
      widget.pipeline ?? PhotoGridImagePipeline.instance;

  int get _effectiveMaxDimension {
    final requested = widget.cacheWidth;
    if (requested == null || requested <= 0) {
      return 360;
    }
    return math.min(requested, 360);
  }

  String get _versionSuffix {
    final version = widget.contentVersion;
    return (version == null || version.isEmpty) ? '' : ':$version';
  }

  String get _cacheKey =>
      'photo-grid:${widget.photoId}$_versionSuffix:$_effectiveMaxDimension';
  String get _diskKey => 'photo-grid-360:${widget.photoId}$_versionSuffix';

  @override
  void initState() {
    super.initState();
    _startLoad(clearPrevious: false);
  }

  @override
  void didUpdateWidget(covariant PhotoGridImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollActiveListenable != widget.scrollActiveListenable) {
      oldWidget.scrollActiveListenable?.removeListener(_onScrollStateChanged);
      if (_waitingForScrollSettle) {
        widget.scrollActiveListenable?.addListener(_onScrollStateChanged);
      }
    }
    if (oldWidget.photoId != widget.photoId ||
        oldWidget.contentVersion != widget.contentVersion ||
        oldWidget.fallbackUrl != widget.fallbackUrl ||
        oldWidget.cacheWidth != widget.cacheWidth ||
        oldWidget.pipeline != widget.pipeline) {
      _cancelPending();
      _startLoad(
        clearPrevious:
            oldWidget.photoId != widget.photoId ||
            oldWidget.contentVersion != widget.contentVersion,
      );
    }
  }

  void _startLoad({required bool clearPrevious}) {
    _failed = false;
    final syncHit = _pipeline.getSync(_cacheKey);
    if (syncHit != null) {
      _replaceImage(syncHit);
      return;
    }
    if (clearPrevious) {
      _replaceImage(null);
    }
    if (widget.pipeline == null && !_pipeline.isBackendConfigured) {
      _failed = true;
      return;
    }
    final velocity = widget.scrollVelocityOf?.call() ?? 0.0;
    if (velocity > widget.deferVelocityThresholdPxPerSec &&
        widget.scrollActiveListenable != null) {
      if (!_waitingForScrollSettle) {
        _waitingForScrollSettle = true;
        widget.scrollActiveListenable!.addListener(_onScrollStateChanged);
      }
      return;
    }
    _enqueueNow();
  }

  void _onScrollStateChanged() {
    if (!mounted || !_waitingForScrollSettle) return;
    final scrolling = widget.scrollActiveListenable?.value ?? false;
    final velocity = widget.scrollVelocityOf?.call() ?? 0.0;
    if (!scrolling || velocity <= widget.deferVelocityThresholdPxPerSec) {
      _waitingForScrollSettle = false;
      widget.scrollActiveListenable?.removeListener(_onScrollStateChanged);
      _enqueueNow();
    }
  }

  void _enqueueNow() {
    _handle?.cancel();
    _handle = _pipeline.enqueue(
      cacheKey: _cacheKey,
      diskKey: _diskKey,
      photoId: widget.photoId,
      fallbackUrl: widget.fallbackUrl,
      targetMaxDimension: _effectiveMaxDimension,
      onReady: (cloned) {
        if (!mounted) {
          cloned.dispose();
          return;
        }
        _handle = null;
        if (_failed) {
          setState(() {
            _failed = false;
            _replaceImage(cloned);
          });
          return;
        }
        // 正常路径仅通知 RenderObject 重绘，跳过 Widget rebuild 与布局脏标。
        _replaceImage(cloned);
      },
      onFailed: () {
        if (!mounted) return;
        _handle = null;
        if (_imageNotifier.value == null && !_failed) {
          setState(() => _failed = true);
        }
      },
    );
  }

  void _replaceImage(ui.Image? next) {
    final prev = _imageNotifier.value;
    if (identical(prev, next)) {
      return;
    }
    _imageNotifier.value = next;
    prev?.dispose();
  }

  void _cancelPending() {
    _handle?.cancel();
    _handle = null;
    if (_waitingForScrollSettle) {
      _waitingForScrollSettle = false;
      widget.scrollActiveListenable?.removeListener(_onScrollStateChanged);
    }
  }

  @override
  void dispose() {
    _cancelPending();
    _replaceImage(null);
    _imageNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed && _imageNotifier.value == null) {
      return widget.fallbackBuilder(context);
    }
    return _RoundedPhotoLeaf(
      imageListenable: _imageNotifier,
      borderRadius: widget.borderRadius,
      placeholderColor: widget.placeholderColor,
    );
  }
}

class _RoundedPhotoLeaf extends LeafRenderObjectWidget {
  const _RoundedPhotoLeaf({
    required this.imageListenable,
    required this.borderRadius,
    required this.placeholderColor,
  });

  final ValueListenable<ui.Image?> imageListenable;
  final double borderRadius;
  final Color placeholderColor;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderRoundedPhoto(
      imageListenable: imageListenable,
      borderRadius: borderRadius,
      placeholderColor: placeholderColor,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderRoundedPhoto renderObject,
  ) {
    renderObject
      ..imageListenable = imageListenable
      ..borderRadius = borderRadius
      ..placeholderColor = placeholderColor;
  }
}

class _RenderRoundedPhoto extends RenderBox implements PhotoDecodedImageHost {
  _RenderRoundedPhoto({
    required ValueListenable<ui.Image?> imageListenable,
    required double borderRadius,
    required Color placeholderColor,
  }) : _imageListenable = imageListenable,
       _borderRadius = borderRadius,
       _placeholderColor = placeholderColor;

  ValueListenable<ui.Image?> _imageListenable;
  double _borderRadius;
  Color _placeholderColor;
  ui.ImageShader? _cachedShader;
  ui.Image? _cachedShaderImage;
  Size? _cachedShaderSize;

  @override
  ui.Image? get decodedImage => _imageListenable.value;

  set imageListenable(ValueListenable<ui.Image?> value) {
    if (identical(_imageListenable, value)) return;
    if (attached) {
      _imageListenable.removeListener(_handleImageChanged);
    }
    _imageListenable = value;
    if (attached) {
      _imageListenable.addListener(_handleImageChanged);
    }
    _disposeCachedShader();
    markNeedsPaint();
  }

  set borderRadius(double value) {
    if (_borderRadius == value) return;
    _borderRadius = value;
    markNeedsPaint();
  }

  set placeholderColor(Color value) {
    if (_placeholderColor == value) return;
    _placeholderColor = value;
    markNeedsPaint();
  }

  void _handleImageChanged() {
    _disposeCachedShader();
    markNeedsPaint();
  }

  void _disposeCachedShader() {
    _cachedShader?.dispose();
    _cachedShader = null;
    _cachedShaderImage = null;
    _cachedShaderSize = null;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _imageListenable.addListener(_handleImageChanged);
  }

  @override
  void detach() {
    _imageListenable.removeListener(_handleImageChanged);
    super.detach();
  }

  @override
  void dispose() {
    _disposeCachedShader();
    super.dispose();
  }

  @override
  bool get sizedByParent => true;

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  ui.ImageShader _resolveShader(ui.Image img, Size targetSize) {
    if (_cachedShader != null &&
        identical(_cachedShaderImage, img) &&
        _cachedShaderSize == targetSize) {
      return _cachedShader!;
    }
    _disposeCachedShader();
    final srcW = img.width.toDouble();
    final srcH = img.height.toDouble();
    final scale = math.max(
      targetSize.width / math.max(1.0, srcW),
      targetSize.height / math.max(1.0, srcH),
    );
    final dx = (targetSize.width - srcW * scale) * 0.5;
    final dy = (targetSize.height - srcH * scale) * 0.5;
    final matrix = Float64List.fromList(<double>[
      scale,
      0,
      0,
      0,
      0,
      scale,
      0,
      0,
      0,
      0,
      1,
      0,
      dx,
      dy,
      0,
      1,
    ]);
    final shader = ui.ImageShader(
      img,
      TileMode.clamp,
      TileMode.clamp,
      matrix,
      filterQuality: FilterQuality.low,
    );
    _cachedShader = shader;
    _cachedShaderImage = img;
    _cachedShaderSize = targetSize;
    return shader;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (size.isEmpty) return;
    final canvas = context.canvas;
    final rect = offset & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(_borderRadius));
    final img = _imageListenable.value;
    if (img == null || img.width <= 0 || img.height <= 0) {
      canvas.drawRRect(rrect, Paint()..color = _placeholderColor);
      return;
    }
    if (offset == Offset.zero) {
      canvas.drawRRect(
        rrect,
        Paint()
          ..shader = _resolveShader(img, size)
          ..isAntiAlias = true,
      );
      return;
    }
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Offset.zero & size,
        Radius.circular(_borderRadius),
      ),
      Paint()
        ..shader = _resolveShader(img, size)
        ..isAntiAlias = true,
    );
    canvas.restore();
  }
}
