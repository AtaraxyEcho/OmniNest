import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/core/utils/image_decode_width.dart';
import 'package:omninest/features/music/music_portal.dart';

/// Portal 通用媒体缩略图。
///
/// 非音乐封面走纯 `StatelessWidget` 快路径，避免照片墙每张卡片额外挂载
/// `ConsumerStatefulElement` 与 Riverpod 订阅簿记。
class PortalMediaThumbnail extends StatelessWidget {
  const PortalMediaThumbnail({
    required this.imageUrl,
    required this.fallback,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.borderRadius,
    this.cacheWidth,
    this.cacheHeight,
    this.cacheKey,
    this.onLoadError,
    super.key,
  });

  final String? imageUrl;
  final Widget fallback;
  final BoxFit fit;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final int? cacheWidth;
  final int? cacheHeight;

  /// 稳定缓存键（内容标识构造），与签名 URL 解耦，避免 URL 重签后重复下载。
  final String? cacheKey;

  /// 加载失败回调；调用方据此触发对应数据分区重签刷新。
  final VoidCallback? onLoadError;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim();
    if (url != null && url.isNotEmpty && isMusicCoverApiPath(url)) {
      return _MusicCoverMediaThumbnail(
        url: url,
        fallback: fallback,
        fit: fit,
        width: width,
        height: height,
        borderRadius: borderRadius,
        cacheWidth: cacheWidth,
        cacheHeight: cacheHeight,
        cacheKey: cacheKey,
        onLoadError: onLoadError,
      );
    }
    return _buildThumbnail(context, url: url, manager: null);
  }

  Widget _buildThumbnail(
    BuildContext context, {
    required String? url,
    required CacheManager? manager,
  }) {
    Widget buildWithDecodeWidth(int? resolvedCacheWidth) {
      Widget child;
      if (url == null || url.isEmpty) {
        child = fallback;
      } else {
        // 已按显示像素做精确量化解码（memCacheWidth）时使用双线性采样，
        // 避免高速滚动照片墙时为每张新入屏缩略图现算 GPU mipmap 造成掉帧。
        final quality =
            resolvedCacheWidth != null
                ? FilterQuality.low
                : FilterQuality.medium;
        child = CachedNetworkImage(
          imageUrl: url,
          cacheKey: cacheKey,
          cacheManager: manager,
          // Web 端默认 HtmlImage 会绕过管理器直连页面 origin 且不带 Bearer。
          imageRenderMethodForWeb: musicCoverRenderMethodForWeb(manager),
          fit: fit,
          width: width,
          height: height,
          memCacheWidth: resolvedCacheWidth,
          memCacheHeight: cacheHeight,
          filterQuality: quality,
          // 签名地址刷新或卡片尺寸变化时沿用上一帧，直到新提供器就绪；
          // 原型的 `<img>` 也不会先退回一张深色占位卡。
          imageBuilder:
              (context, imageProvider) => Image(
                image: imageProvider,
                fit: fit,
                width: width,
                height: height,
                gaplessPlayback: true,
                filterQuality: quality,
              ),
          // 原型直接使用 `<img>`，图片可见后没有额外的淡入遮罩；
          // 占位仍由调用方决定，但不会再叠一段旧版淡入动画。
          fadeInDuration: Duration.zero,
          fadeOutDuration: Duration.zero,
          placeholderFadeInDuration: Duration.zero,
          errorListener: (_) {
            // post-frame 通知上层，避免在图片流回调（可发生于 build 期）
            // 中直接触发状态改写。
            final callback = onLoadError;
            if (callback != null) {
              WidgetsBinding.instance.addPostFrameCallback((_) => callback());
            }
          },
          placeholder: (context, url) => fallback,
          errorWidget: (context, url, error) => fallback,
        );
      }
      if (borderRadius == null) {
        return child;
      }
      return ClipRRect(borderRadius: borderRadius!, child: child);
    }

    // 显式指定解码尺寸或固定宽度时跳过 LayoutBuilder，降低高频列表/照片墙滚动时的布局开销。
    if (cacheWidth != null || cacheHeight != null) {
      return buildWithDecodeWidth(cacheWidth);
    }
    if (width != null && width!.isFinite && width! > 0) {
      return buildWithDecodeWidth(
        quantizedDecodeWidth(
          logicalWidth: width!,
          devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
          step: 128,
          min: 128,
          max: 1024,
          scale: 1,
        ),
      );
    }
    return LayoutBuilder(
      builder:
          (context, constraints) =>
              buildWithDecodeWidth(_resolveCacheWidth(context, constraints)),
    );
  }

  /// 未显式给解码尺寸时，按实际显示宽度做量化解码。
  int? _resolveCacheWidth(BuildContext context, BoxConstraints constraints) {
    if (cacheWidth != null || cacheHeight != null) {
      return cacheWidth;
    }
    final logicalWidth =
        constraints.hasBoundedWidth && constraints.maxWidth > 0
            ? constraints.maxWidth
            : (width ?? MediaQuery.sizeOf(context).width);
    return quantizedDecodeWidth(
      logicalWidth: logicalWidth,
      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      step: 128,
      min: 128,
      max: 1024,
      scale: 1,
    );
  }
}

class _MusicCoverMediaThumbnail extends ConsumerWidget {
  const _MusicCoverMediaThumbnail({
    required this.url,
    required this.fallback,
    required this.fit,
    required this.width,
    required this.height,
    required this.borderRadius,
    required this.cacheWidth,
    required this.cacheHeight,
    required this.cacheKey,
    required this.onLoadError,
  });

  final String url;
  final Widget fallback;
  final BoxFit fit;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final int? cacheWidth;
  final int? cacheHeight;
  final String? cacheKey;
  final VoidCallback? onLoadError;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final manager = ref.watch(musicCoverCacheManagerProvider);
    return PortalMediaThumbnail(
      imageUrl: url,
      fallback: fallback,
      fit: fit,
      width: width,
      height: height,
      borderRadius: borderRadius,
      cacheWidth: cacheWidth,
      cacheHeight: cacheHeight,
      cacheKey: cacheKey,
      onLoadError: onLoadError,
    )._buildThumbnail(context, url: url, manager: manager);
  }
}
