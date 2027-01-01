import 'dart:async';
import 'dart:collection';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show VoidCallback, visibleForTesting;
import 'package:omninest/features/photos/data/photo_grid_thumbnail_fetcher.dart';

/// 供共享元素飞行过渡读取已解码位图与窗口矩形的轻量接口。
abstract interface class PhotoDecodedImageHost {
  ui.Image? get decodedImage;
}

class _CachedGridImage {
  _CachedGridImage({
    required this.photoId,
    required this.image,
    required this.byteSize,
  });

  final String? photoId;
  final ui.Image image;
  final int byteSize;
}

class _QueuedLoad {
  _QueuedLoad({
    required this.cacheKey,
    required this.diskKey,
    required this.photoId,
    required this.fallbackUrl,
    required this.targetMaxDimension,
    required this.onReady,
    required this.onFailed,
  });

  final String cacheKey;
  final String diskKey;
  final String? photoId;
  final String? fallbackUrl;
  final int? targetMaxDimension;
  final void Function(ui.Image clonedImage) onReady;
  final VoidCallback onFailed;
  bool cancelled = false;
}

/// 同一 `cacheKey` 在飞请求的共享组：统一持有唯一 [CancelToken]，
/// 仅当组内全部监听者均已取消且尚未取消过时才触发单次 `cancel()`，
/// 彻底杜绝同一 CancelToken 被多处重复取消或误杀仍在屏上的共享卡片。
class _InFlightGroup {
  _InFlightGroup(_QueuedLoad primary)
    : cancelToken = CancelToken(),
      listeners = <_QueuedLoad>[primary];

  final CancelToken cancelToken;
  final List<_QueuedLoad> listeners;

  void cancelOnce(String reason) {
    if (!cancelToken.isCancelled) {
      cancelToken.cancel(reason);
    }
  }
}

/// 可取消的照片网格加载句柄：卡片滚出视口时在 `dispose` 立即取消排队/下载。
class PhotoGridLoadHandle {
  PhotoGridLoadHandle._(this._task, this._pipeline);

  final _QueuedLoad _task;
  final PhotoGridImagePipeline _pipeline;

  void cancel() {
    if (_task.cancelled) return;
    _task.cancelled = true;
    _pipeline._cancelTask(_task);
  }
}

typedef PhotoGridBytesFetcher =
    Future<Uint8List?> Function({
      required String diskKey,
      required String? photoId,
      required String? fallbackUrl,
      required CancelToken cancelToken,
    });

typedef PhotoGridBytesDecoder =
    Future<ui.Image?> Function(
      Uint8List bytes, {
      required int? targetMaxDimension,
    });

/// 照片墙专用内存 LRU + 有界并发（≤3）LIFO 可取消解码管线。
///
/// 对标 Ente Photos / Immich Flutter 照片墙架构：
/// 1. 命中内存 `ui.Image` LRU 时 0ms 同步克隆返回（共享底层 GPU 纹理零拷贝）；
/// 2. 未命中时进入 LIFO 后进先出队列，滚出视口的旧行立即取消，最多 3 路并发解码，
///    防止办公模式核显与低频 CPU 被快速滚动产生的数十路并发解码/上传打满；
/// 3. 解码前经 `ImageDescriptor.encoded` 仅解析图像头尺寸，已 ≤ 目标边长的
///    360px 网格图直通 1:1 硬件解码，绝不对竖图或小图做额外放大重采样。
class PhotoGridImagePipeline {
  PhotoGridImagePipeline._({
    int maxMemoryEntries = _defaultMaxMemoryEntries,
    int maxMemoryBytes = _defaultMaxMemoryBytes,
    int maxConcurrentWorkers = _defaultMaxConcurrentWorkers,
    PhotoGridBytesFetcher? bytesFetcher,
    PhotoGridBytesDecoder? bytesDecoder,
  }) : _maxMemoryEntries = maxMemoryEntries,
       _maxMemoryBytes = maxMemoryBytes,
       _maxConcurrentWorkers = maxConcurrentWorkers,
       _bytesFetcher = bytesFetcher ?? PhotoGridThumbnailFetcher.fetchBytes,
       _bytesDecoder = bytesDecoder ?? _defaultDecodeBytes;

  @visibleForTesting
  factory PhotoGridImagePipeline.forTest({
    int maxMemoryEntries = _defaultMaxMemoryEntries,
    int maxMemoryBytes = _defaultMaxMemoryBytes,
    int maxConcurrentWorkers = _defaultMaxConcurrentWorkers,
    required PhotoGridBytesFetcher bytesFetcher,
    required PhotoGridBytesDecoder bytesDecoder,
  }) {
    return PhotoGridImagePipeline._(
      maxMemoryEntries: maxMemoryEntries,
      maxMemoryBytes: maxMemoryBytes,
      maxConcurrentWorkers: maxConcurrentWorkers,
      bytesFetcher: bytesFetcher,
      bytesDecoder: bytesDecoder,
    );
  }

  static final PhotoGridImagePipeline instance = PhotoGridImagePipeline._();

  static const int _defaultMaxMemoryEntries = 300;
  static const int _defaultMaxMemoryBytes = 96 * 1024 * 1024;
  static const int _defaultMaxConcurrentWorkers = 3;

  final int _maxMemoryEntries;
  final int _maxMemoryBytes;
  final int _maxConcurrentWorkers;
  final PhotoGridBytesFetcher _bytesFetcher;
  final PhotoGridBytesDecoder _bytesDecoder;

  final LinkedHashMap<String, _CachedGridImage> _memoryCache =
      LinkedHashMap<String, _CachedGridImage>();
  final Map<String, String> _latestKeyByPhotoId = <String, String>{};
  int _memoryBytes = 0;

  final List<_QueuedLoad> _lifoQueue = <_QueuedLoad>[];
  final Map<String, _InFlightGroup> _inFlightByKey = <String, _InFlightGroup>{};
  int _activeWorkers = 0;

  /// 是否已注入后端 Dio 客户端（单测环境未注入时由组件自动回退至 DesktopCover）。
  bool get isBackendConfigured => PhotoGridThumbnailFetcher.isConfigured;

  @visibleForTesting
  int get memoryEntryCount => _memoryCache.length;

  @visibleForTesting
  int get queuedCount => _lifoQueue.length;

  @visibleForTesting
  int get activeWorkerCount => _activeWorkers;

  /// 同步查询内存 LRU 缓存；命中返回独立 `ui.Image.clone()`，调用方负责 `dispose()`。
  ui.Image? getSync(String cacheKey) {
    final entry = _memoryCache.remove(cacheKey);
    if (entry == null) {
      return null;
    }
    _memoryCache[cacheKey] = entry;
    return entry.image.clone();
  }

  /// 按 `photoId` 同步取最近缓存的网格位图，供查看器共享元素起飞首帧零等待承接。
  ui.Image? getSyncForPhoto(String photoId) {
    final latestKey = _latestKeyByPhotoId[photoId];
    if (latestKey == null) {
      return null;
    }
    final hit = getSync(latestKey);
    if (hit == null) {
      _latestKeyByPhotoId.remove(photoId);
    }
    return hit;
  }

  /// 入队异步加载与解码；返回可取消句柄。
  PhotoGridLoadHandle enqueue({
    required String cacheKey,
    required String diskKey,
    required String? photoId,
    required String? fallbackUrl,
    required int? targetMaxDimension,
    required void Function(ui.Image clonedImage) onReady,
    required VoidCallback onFailed,
  }) {
    final task = _QueuedLoad(
      cacheKey: cacheKey,
      diskKey: diskKey,
      photoId: photoId,
      fallbackUrl: fallbackUrl,
      targetMaxDimension: targetMaxDimension,
      onReady: onReady,
      onFailed: onFailed,
    );
    final handle = PhotoGridLoadHandle._(task, this);

    final inFlight = _inFlightByKey[cacheKey];
    if (inFlight != null) {
      inFlight.listeners.add(task);
      return handle;
    }

    _lifoQueue.add(task);
    _pump();
    return handle;
  }

  void _cancelTask(_QueuedLoad task) {
    _lifoQueue.remove(task);
    final group = _inFlightByKey[task.cacheKey];
    if (group != null) {
      group.listeners.remove(task);
      if (group.listeners.isEmpty) {
        group.cancelOnce('scrolled-out');
      }
    }
  }

  void _pump() {
    while (_activeWorkers < _maxConcurrentWorkers && _lifoQueue.isNotEmpty) {
      // LIFO：优先解码当前最新滚入视口的照片，跳过已滑走的历史行。
      final task = _lifoQueue.removeLast();
      if (task.cancelled) {
        continue;
      }
      final syncHit = getSync(task.cacheKey);
      if (syncHit != null) {
        task.onReady(syncHit);
        continue;
      }
      final existing = _inFlightByKey[task.cacheKey];
      if (existing != null) {
        existing.listeners.add(task);
        continue;
      }
      final group = _InFlightGroup(task);
      _inFlightByKey[task.cacheKey] = group;
      _activeWorkers++;
      unawaited(_runWorker(task, group));
    }
  }

  Future<void> _runWorker(_QueuedLoad primary, _InFlightGroup group) async {
    final epoch = _cacheEpoch;
    try {
      final bytes = await _bytesFetcher(
        diskKey: primary.diskKey,
        photoId: primary.photoId,
        fallbackUrl: primary.fallbackUrl,
        cancelToken: group.cancelToken,
      );
      if (bytes == null ||
          bytes.isEmpty ||
          epoch != _cacheEpoch ||
          group.cancelToken.isCancelled ||
          group.listeners.every((t) => t.cancelled)) {
        _notifyFailed(group.listeners);
        return;
      }
      final image = await _bytesDecoder(
        bytes,
        targetMaxDimension: primary.targetMaxDimension,
      );
      if (image == null) {
        _notifyFailed(group.listeners);
        return;
      }
      // 解码期间若已登出清缓存或取消，立即释放位图避免把前账号缩略图回填进内存缓存。
      if (epoch != _cacheEpoch ||
          group.cancelToken.isCancelled ||
          group.listeners.every((t) => t.cancelled)) {
        image.dispose();
        _notifyFailed(group.listeners);
        return;
      }
      _putMemory(primary.cacheKey, primary.photoId, image);
      for (final listener in List<_QueuedLoad>.of(group.listeners)) {
        if (!listener.cancelled) {
          listener.onReady(image.clone());
        }
      }
    } on Object {
      _notifyFailed(group.listeners);
    } finally {
      if (identical(_inFlightByKey[primary.cacheKey], group)) {
        _inFlightByKey.remove(primary.cacheKey);
      }
      _activeWorkers--;
      _pump();
    }
  }

  void _notifyFailed(List<_QueuedLoad> listeners) {
    for (final listener in List<_QueuedLoad>.of(listeners)) {
      if (!listener.cancelled) {
        listener.onFailed();
      }
    }
  }

  static Future<ui.Image?> _defaultDecodeBytes(
    Uint8List bytes, {
    required int? targetMaxDimension,
  }) async {
    ui.ImmutableBuffer? buffer;
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    try {
      buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      final maxDim = targetMaxDimension;
      int? targetWidth;
      int? targetHeight;
      if (maxDim != null &&
          maxDim > 0 &&
          (descriptor.width > maxDim || descriptor.height > maxDim)) {
        if (descriptor.width >= descriptor.height) {
          targetWidth = maxDim;
        } else {
          targetHeight = maxDim;
        }
      }
      codec = await descriptor.instantiateCodec(
        targetWidth: targetWidth,
        targetHeight: targetHeight,
      );
      final frame = await codec.getNextFrame();
      return frame.image;
    } on Object {
      return null;
    } finally {
      codec?.dispose();
      descriptor?.dispose();
      buffer?.dispose();
    }
  }

  void _putMemory(String key, String? photoId, ui.Image image) {
    final existing = _memoryCache.remove(key);
    if (existing != null) {
      _memoryBytes -= existing.byteSize;
      existing.image.dispose();
    }
    final byteSize = image.width * image.height * 4;
    _memoryCache[key] = _CachedGridImage(
      photoId: photoId,
      image: image,
      byteSize: byteSize,
    );
    if (photoId != null && photoId.isNotEmpty) {
      _latestKeyByPhotoId[photoId] = key;
    }
    _memoryBytes += byteSize;
    while (_memoryCache.length > _maxMemoryEntries ||
        (_memoryBytes > _maxMemoryBytes && _memoryCache.length > 16)) {
      final oldestKey = _memoryCache.keys.first;
      final evicted = _memoryCache.remove(oldestKey)!;
      _memoryBytes -= evicted.byteSize;
      if (evicted.photoId != null &&
          _latestKeyByPhotoId[evicted.photoId!] == oldestKey) {
        _latestKeyByPhotoId.remove(evicted.photoId!);
      }
      evicted.image.dispose();
    }
  }

  int _cacheEpoch = 0;

  /// 登出或切换账号时清空内存位图缓存，避免跨账号残留。
  void clearMemoryCache() {
    _cacheEpoch++;
    for (final task in _lifoQueue) {
      task.cancelled = true;
    }
    _lifoQueue.clear();
    for (final group in _inFlightByKey.values) {
      for (final task in group.listeners) {
        task.cancelled = true;
      }
      group.cancelOnce('session-cleared');
    }
    _inFlightByKey.clear();
    for (final entry in _memoryCache.values) {
      entry.image.dispose();
    }
    _memoryCache.clear();
    _latestKeyByPhotoId.clear();
    _memoryBytes = 0;
  }

  /// 会话切换或登出时同时清空内存 LRU 与扁平磁盘缓存，避免共享设备残留前用户缩略图。
  Future<void> clearAllCaches() async {
    clearMemoryCache();
    await PhotoGridThumbnailFetcher.clearDiskCache();
  }
}
