import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/session/session_epoch.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/features/backdrop/application/app_backdrop_controller.dart';
import 'package:omninest/features/backdrop/domain/app_backdrop.dart';

/// 从 RGBA8888 像素缓冲计算壁纸顶部 40% 与全图感知亮度（Rec.709）。
///
/// 纯函数实现，便于单测验证纯暗、纯亮、上暗下亮等典型壁纸场景。
BackdropVisualTone sampleRgbaLuminance(Uint8List rgba, int width, int height) {
  if (width <= 0 || height <= 0 || rgba.length < width * height * 4) {
    return BackdropVisualTone.darkDefault;
  }
  final topEndRow = (height * 0.40).ceil().clamp(1, height);
  final bottomStartRow = (height * 0.72).floor().clamp(0, height - 1);
  var topSum = 0.0;
  var topCount = 0;
  var bottomSum = 0.0;
  var bottomCount = 0;
  var totalSum = 0.0;
  var totalCount = 0;

  for (var y = 0; y < height; y++) {
    final rowOffset = y * width * 4;
    for (var x = 0; x < width; x++) {
      final index = rowOffset + x * 4;
      final a = rgba[index + 3] / 255.0;
      if (a <= 0.01) {
        continue;
      }
      final r = _linearizeSrgb(rgba[index] / 255.0);
      final g = _linearizeSrgb(rgba[index + 1] / 255.0);
      final b = _linearizeSrgb(rgba[index + 2] / 255.0);
      final luma = 0.2126 * r + 0.7152 * g + 0.0722 * b;
      totalSum += luma;
      totalCount++;
      if (y < topEndRow) {
        topSum += luma;
        topCount++;
      }
      if (y >= bottomStartRow) {
        bottomSum += luma;
        bottomCount++;
      }
    }
  }
  if (totalCount == 0) {
    return BackdropVisualTone.darkDefault;
  }
  final overall = (totalSum / totalCount).clamp(0.0, 1.0);
  final top = topCount > 0 ? (topSum / topCount).clamp(0.0, 1.0) : overall;
  final bottom =
      bottomCount > 0 ? (bottomSum / bottomCount).clamp(0.0, 1.0) : overall;
  return BackdropVisualTone(
    topLuminance: top,
    overallLuminance: overall,
    bottomLuminance: bottom,
  );
}

double _linearizeSrgb(double channel) {
  return channel <= 0.03928
      ? channel / 12.92
      : math.pow((channel + 0.055) / 1.055, 2.4).toDouble();
}

/// 解析低分辨率缩略图（32×48）完成一次性明暗采样，视频壁纸仅采封面图不逐帧抖动。
///
/// 通过可选 [cancelSignal] 与 Riverpod `ref.onDispose` 联动：宿主卸载时立即注销图像监听，
/// 避免遗留悬空异步回调。
Future<BackdropVisualTone> sampleBackdropImageProvider(
  ImageProvider provider, {
  Future<void>? cancelSignal,
}) async {
  return await _sampleBackdropImageProviderOrNull(
        provider,
        cancelSignal: cancelSignal,
      ) ??
      BackdropVisualTone.darkDefault;
}

Future<BackdropVisualTone?> _sampleBackdropImageProviderOrNull(
  ImageProvider provider, {
  Future<void>? cancelSignal,
}) async {
  final resized = ResizeImage(provider, width: 32, height: 48);
  final stream = resized.resolve(ImageConfiguration.empty);
  final completer = Completer<ui.Image?>();
  late final ImageStreamListener listener;
  listener = ImageStreamListener(
    (ImageInfo info, bool _) {
      if (!completer.isCompleted) {
        completer.complete(info.image.clone());
      }
    },
    onError: (Object _, StackTrace? _) {
      if (!completer.isCompleted) {
        completer.complete(null);
      }
    },
  );
  stream.addListener(listener);
  if (cancelSignal != null) {
    unawaited(
      cancelSignal.then((_) {
        if (!completer.isCompleted) {
          completer.complete(null);
        }
      }),
    );
  }
  ui.Image? image;
  try {
    image = await completer.future;
    if (image == null) {
      return null;
    }
    final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (byteData == null) {
      return null;
    }
    return sampleRgbaLuminance(
      byteData.buffer.asUint8List(),
      image.width,
      image.height,
    );
  } on Object {
    return null;
  } finally {
    stream.removeListener(listener);
    image?.dispose();
  }
}

/// 进程内壁纸明暗采样缓存：同一会话与同一素材（按 ID 与采样来源键）只采样一次。
final Map<String, BackdropVisualTone> _backdropToneCache =
    <String, BackdropVisualTone>{};
int? _backdropToneCacheEpoch;

/// 为当前选中壁纸提供一次性明暗采样结果。
///
/// - 实时极光直接返回暗默认基线；
/// - 内置壁纸采样随包静态图；
/// - 服务端静态图或视频素材复用 `CachedNetworkImageProvider` 缩略图缓存，不额外触发主视频解码。
final appBackdropToneProvider = FutureProvider<BackdropVisualTone>((ref) async {
  final epoch = ref.watch(sessionEpochProvider);
  if (_backdropToneCacheEpoch != epoch) {
    _backdropToneCache.clear();
    _backdropToneCacheEpoch = epoch;
  }
  final asset = ref.watch(
    appBackdropControllerProvider.select(
      (value) => value.asData?.value.selectedBackdrop,
    ),
  );
  if (asset == null ||
      asset.id == bundledAuroraWallpaperId ||
      asset.mediaType == AppBackdropMediaType.live) {
    return BackdropVisualTone.darkDefault;
  }

  final String cacheKey;
  final ImageProvider? provider;
  if (asset.isBundled) {
    cacheKey = 'bundled:${asset.id}';
    provider = const AssetImage(bundledDefaultWallpaperPosterAssetPath);
  } else {
    final thumbUrl = asset.thumbnailPath?.trim();
    final sampleUrl =
        (thumbUrl != null && thumbUrl.isNotEmpty)
            ? thumbUrl
            : (!asset.isVideo && asset.path.trim().isNotEmpty
                ? asset.path.trim()
                : null);
    if (sampleUrl == null) {
      return BackdropVisualTone.darkDefault;
    }
    // 统一复用瓦片预览缓存键 `backdrop-preview:{id}`，避免明暗采样与壁纸库缩略图
    // 各自下载两遍，并减少首次切换亮壁纸时的极性跳闪窗口。
    final netCacheKey =
        (thumbUrl != null && thumbUrl.isNotEmpty)
            ? 'backdrop-preview:${asset.id}'
            : 'backdrop:${asset.id}';
    cacheKey = 'server:${asset.id}:$netCacheKey';
    provider = CachedNetworkImageProvider(sampleUrl, cacheKey: netCacheKey);
  }

  final cached = _backdropToneCache[cacheKey];
  if (cached != null) {
    return cached;
  }
  final cancelCompleter = Completer<void>();
  ref.onDispose(() {
    if (!cancelCompleter.isCompleted) {
      cancelCompleter.complete();
    }
  });
  final sampled = await _sampleBackdropImageProviderOrNull(
    provider,
    cancelSignal: cancelCompleter.future,
  );
  // 仅缓存成功采样的结果，避免瞬时网络失败把暗色兜底永久写进缓存。
  if (sampled != null &&
      !cancelCompleter.isCompleted &&
      _backdropToneCacheEpoch == epoch) {
    _backdropToneCache[cacheKey] = sampled;
  }
  return sampled ?? BackdropVisualTone.darkDefault;
});
