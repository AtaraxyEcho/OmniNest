import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/features/reader/application/reader_comic_image_provider.dart';
import 'package:omninest/features/reader/domain/comic_models.dart';

/// 漫画图片在阅读器中的布局类型。
enum ComicPageImageLayout { paged, continuous }

/// 按需加载并展示单页漫画图片。
class ComicPageImage extends ConsumerStatefulWidget {
  const ComicPageImage({
    required this.page,
    required this.itemId,
    required this.surfaceColor,
    required this.layout,
    this.fit,
    this.alignment = Alignment.center,
    this.quarterTurns = 0,
    this.onLayout,
    this.onFirstFramePainted,
    this.onIntrinsicSizeResolved,
    super.key,
  });

  /// 返回与 [ComicPageImage] 渲染完全一致的 [ImageProvider] 缓存键，
  /// 供离屏预热（`precacheImage`）与渲染命中同一份解码缓存。
  static ImageProvider resolveProvider(Uint8List bytes, int? cacheWidth) {
    return ResizeImage.resizeIfNeeded(cacheWidth, null, MemoryImage(bytes));
  }

  final ComicPage page;
  final String itemId;
  final Color surfaceColor;
  final ComicPageImageLayout layout;

  /// 图片填充模式（翻页模式透传 `contain` / `fitWidth` / `fitHeight`）。
  final BoxFit? fit;

  /// 图片在容器内的对齐方式（双页无缝拼合时左页靠右、右页靠左）。
  final AlignmentGeometry alignment;

  /// 单页 90° 旋转步数（0 / 1 / 2 / 3，顺时针）。
  final int quarterTurns;

  /// 页面布局完成回调，参数依次为页码索引和渲染高度。
  final void Function(int index, double height)? onLayout;

  /// 首帧图片绘制就绪回调（每页仅触发一次），供翻页离屏抓图精准等待首帧落盘。
  final VoidCallback? onFirstFramePainted;

  /// 首帧解码后上报图片原始像素尺寸（用于客户端实测宽图回填跨页槽位）。
  final void Function(int pageIndex, Size size)? onIntrinsicSizeResolved;

  @override
  ConsumerState<ComicPageImage> createState() => _ComicPageImageState();
}

class _ComicPageImageState extends ConsumerState<ComicPageImage> {
  Uint8List? _imageBytes;
  bool _loading = false;
  String? _error;
  int _loadGeneration = 0;
  bool _firstFrameNotified = false;
  bool _intrinsicSizeNotified = false;

  @override
  void initState() {
    super.initState();
    final cached = _readCachedSync();
    if (cached != null) {
      _imageBytes = cached;
      _loading = false;
      _error = null;
      _reportLayout();
    } else {
      _loadImage();
    }
  }

  @override
  void didUpdateWidget(ComicPageImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page.id != widget.page.id ||
        oldWidget.page.sourcePath != widget.page.sourcePath ||
        oldWidget.itemId != widget.itemId) {
      _firstFrameNotified = false;
      _intrinsicSizeNotified = false;
      final cached = _readCachedSync();
      if (cached != null) {
        _loadGeneration++;
        _imageBytes = cached;
        _loading = false;
        _error = null;
        _reportLayout();
      } else {
        _loadImage();
      }
    }
  }

  Uint8List? _readCachedSync() {
    return ref
        .read(comicImageLoaderProvider)
        .getCachedBytesSync(
          widget.itemId,
          widget.page.id,
          sourcePath: widget.page.sourcePath,
        );
  }

  Future<void> _loadImage() async {
    final generation = ++_loadGeneration;
    _firstFrameNotified = false;
    _intrinsicSizeNotified = false;
    setState(() {
      _loading = true;
      _error = null;
      _imageBytes = null;
    });

    try {
      final loader = ref.read(comicImageLoaderProvider);
      final bytes = await loader.getImage(
        widget.itemId,
        widget.page.sourcePath,
        pageId: widget.page.id,
      );
      if (mounted && generation == _loadGeneration) {
        setState(() {
          _imageBytes = bytes;
          _loading = false;
        });
        _reportLayout();
      }
    } catch (error) {
      if (mounted && generation == _loadGeneration) {
        setState(() {
          _error = errorReason(error, AppLocalizations.of(context));
          _loading = false;
        });
      }
    }
  }

  void _reportLayout() {
    if (widget.onLayout == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final size = context.size;
      if (size != null && size.height > 0) {
        widget.onLayout!(widget.page.pageIndex, size.height);
      }
    });
  }

  void _notifyFirstFramePainted() {
    if (_firstFrameNotified) return;
    _firstFrameNotified = true;
    final cb = widget.onFirstFramePainted;
    if (cb == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      cb();
    });
  }

  void _notifyIntrinsicSizeIfNeeded() {
    if (_intrinsicSizeNotified) return;
    final cb = widget.onIntrinsicSizeResolved;
    final bytes = _imageBytes;
    if (cb == null || bytes == null || bytes.isEmpty) return;
    _intrinsicSizeNotified = true;
    final pageIndex = widget.page.pageIndex;
    final generation = _loadGeneration;
    unawaited(_resolveIntrinsicSize(bytes, pageIndex, generation, cb));
  }

  Future<void> _resolveIntrinsicSize(
    Uint8List bytes,
    int pageIndex,
    int generation,
    void Function(int pageIndex, Size size) callback,
  ) async {
    ui.ImmutableBuffer? buffer;
    ui.ImageDescriptor? descriptor;
    try {
      buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      final width = descriptor.width.toDouble();
      final height = descriptor.height.toDouble();
      if (!mounted || generation != _loadGeneration) return;
      if (width > 0 && height > 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || generation != _loadGeneration) return;
          callback(pageIndex, Size(width, height));
        });
      }
    } on Object {
      // 图片头解析失败时静默降级，不中断页面渲染。
    } finally {
      descriptor?.dispose();
      buffer?.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final logicalWidth =
            constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : MediaQuery.sizeOf(context).width;
        final cacheWidth =
            (logicalWidth * MediaQuery.devicePixelRatioOf(context))
                .round()
                .clamp(1, 2560)
                .toInt();
        final content = _buildContent(cacheWidth);
        if (widget.layout == ComicPageImageLayout.paged) {
          return SizedBox.expand(child: content);
        }
        // 服务端没解析出宽高（WebP 无损/扩展、AVIF、TIFF 都可能）时，字节已经就绪
        // 就不许再锁 3:4：长条漫画会被压成盒子中央的一条细线，上报给高度索引的
        // 也是这一份错的高度，跳页与进度定位跟着偏。
        if (!_hasKnownDimensions && _imageBytes != null && _error == null) {
          return content;
        }
        return AspectRatio(aspectRatio: _pageAspectRatio, child: content);
      },
    );
  }

  bool get _hasKnownDimensions {
    final width = widget.page.width;
    final height = widget.page.height;
    return width != null && height != null && width > 0 && height > 0;
  }

  double get _pageAspectRatio {
    final width = widget.page.width;
    final height = widget.page.height;
    if (width != null && height != null && width > 0 && height > 0) {
      final raw = width / height;
      return (widget.quarterTurns % 4).isOdd ? (1.0 / raw) : raw;
    }
    return (widget.quarterTurns % 4).isOdd ? (4 / 3) : (3 / 4);
  }

  Widget _buildContent(int cacheWidth) {
    if (_loading) {
      return ColoredBox(
        color: widget.surfaceColor,
        child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    if (_error != null || _imageBytes == null) {
      return _ImageFailure(
        surfaceColor: widget.surfaceColor,
        message: AppLocalizations.of(context).readerComicImageLoadFailed,
        onRetry: _loadImage,
      );
    }
    // 连续滚动模式：未知尺寸按 fitWidth 自然撑开，已知尺寸在精确 AspectRatio 盒内用
    // fill 消除亚像素舍入造成的 1px 缝隙；翻页模式按传入 BoxFit（默认 contain）渲染。
    final isContinuous = widget.layout == ComicPageImageLayout.continuous;
    final isContinuousDynamic = isContinuous && !_hasKnownDimensions;
    final effectiveFit =
        isContinuousDynamic
            ? BoxFit.fitWidth
            : (isContinuous ? BoxFit.fill : (widget.fit ?? BoxFit.contain));
    final normalizedTurns = widget.quarterTurns % 4;
    final image = Image.memory(
      _imageBytes!,
      fit: effectiveFit,
      alignment: widget.alignment,
      width: effectiveFit == BoxFit.none ? null : double.infinity,
      height:
          (isContinuousDynamic || effectiveFit == BoxFit.none)
              ? null
              : double.infinity,
      cacheWidth: effectiveFit == BoxFit.none ? null : cacheWidth,
      gaplessPlayback: true,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        // 首帧解码完成才是真实高度与真实像素尺寸的时刻：
        // 尺寸未知的图片在 _loadImage 里上报时盒子还是占位比例，这一份补报会同步高度与宽图判定。
        if (frame != null || wasSynchronouslyLoaded) {
          _reportLayout();
          _notifyFirstFramePainted();
          _notifyIntrinsicSizeIfNeeded();
        }
        return child;
      },
      errorBuilder:
          (context, error, stackTrace) => _ImageFailure(
            surfaceColor: widget.surfaceColor,
            message: AppLocalizations.of(context).readerComicImageDecodeFailed,
          ),
    );
    final oriented =
        normalizedTurns == 0
            ? image
            : RotatedBox(quarterTurns: normalizedTurns, child: image);
    if (widget.layout == ComicPageImageLayout.paged &&
        effectiveFit != BoxFit.contain) {
      return ColoredBox(
        color: widget.surfaceColor,
        child: ClipRect(child: oriented),
      );
    }
    return ColoredBox(color: widget.surfaceColor, child: oriented);
  }
}

class _ImageFailure extends StatelessWidget {
  const _ImageFailure({
    required this.surfaceColor,
    required this.message,
    this.onRetry,
  });

  final Color surfaceColor;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: surfaceColor,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact =
              constraints.maxHeight < 170 || constraints.maxWidth < 140;
          if (compact) {
            return Center(
              child: Icon(
                Icons.broken_image_outlined,
                size: 24,
                color: Colors.grey[500],
              ),
            );
          }
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.broken_image_outlined,
                  size: 42,
                  color: Colors.grey[600],
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  style: TextStyle(
                    color: Colors.grey[400],
                    fontSize: AppTypography.bodyMedium,
                  ),
                ),
                if (onRetry != null) ...[
                  const SizedBox(height: 8),
                  IconButton(
                    tooltip: AppLocalizations.of(context).readerRetry,
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh_rounded),
                    color: Colors.white70,
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
