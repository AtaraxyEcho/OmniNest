import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/core/media/omni_media_session.dart';
import 'package:omninest/features/reader/application/reader_image_provider.dart';
import 'package:omninest/features/reader/application/reader_tts_artwork_io.dart'
    if (dart.library.js_interop) 'package:omninest/features/reader/application/reader_tts_artwork_stub.dart';
import 'package:omninest/features/reader/reader_debug_log.dart';

export 'package:omninest/features/reader/application/reader_tts_artwork_io.dart'
    if (dart.library.js_interop) 'package:omninest/features/reader/application/reader_tts_artwork_stub.dart'
    show clearStagedReaderTtsCoverFiles;

/// 阅读器听书系统媒体卡片元数据快照。
class ReaderTtsMediaMetadata {
  const ReaderTtsMediaMetadata({
    required this.itemId,
    required this.bookTitle,
    this.chapterTitle,
    this.authorName,
  });

  final String itemId;
  final String bookTitle;
  final String? chapterTitle;
  final String? authorName;

  /// 系统媒体卡片主标题：优先展示当前章节名，缺失时回退书名。
  String get displayTitle {
    final chapter = chapterTitle?.trim();
    if (chapter != null && chapter.isNotEmpty) {
      return chapter;
    }
    final book = bookTitle.trim();
    return book.isNotEmpty ? book : 'OmniNest Reader';
  }

  /// 系统媒体卡片副标题/专辑行：展示书名。
  String? get displayAlbum {
    final book = bookTitle.trim();
    return book.isNotEmpty ? book : null;
  }

  /// 系统媒体卡片作者行。
  String? get displayAuthor {
    final author = authorName?.trim();
    return author != null && author.isNotEmpty ? author : null;
  }
}

/// 阅读器听书响应系统锁屏/蓝牙耳机/桌面媒体键的控制回调。
class ReaderTtsMediaCallbacks {
  const ReaderTtsMediaCallbacks({
    required this.onPlay,
    required this.onPause,
    required this.onStop,
    required this.onNextSentence,
    required this.onPreviousSentence,
    required this.onPlayPauseToggle,
  });

  final Future<void> Function() onPlay;
  final Future<void> Function() onPause;
  final Future<void> Function() onStop;
  final Future<void> Function() onNextSentence;
  final Future<void> Function() onPreviousSentence;
  final Future<void> Function() onPlayPauseToggle;

  OmniMediaSessionCallbacks toOmniCallbacks({
    Future<void> Function()? onFocusYielded,
  }) => OmniMediaSessionCallbacks(
    onPlay: onPlay,
    onPause: onPause,
    onStop: onStop,
    onNext: onNextSentence,
    onPrevious: onPreviousSentence,
    onPlayPauseToggle: onPlayPauseToggle,
    onFocusYielded: onFocusYielded ?? onPause,
  );
}

typedef ReaderTtsArtResolver = Future<Uri?> Function(String itemId);

/// 为阅读器听书提供已鉴权落盘的本地封面 URI 解析器，避免展示层直连网络或存储。
final readerTtsCoverArtResolverProvider = Provider<ReaderTtsArtResolver>((ref) {
  return (String itemId) {
    return stageReaderTtsCoverFileUri(
      itemId: itemId,
      loadCoverBytes: () => ref.read(coverBytesProvider(itemId).future),
    );
  };
});

/// 阅读器 TTS 跨平台系统媒体会话客户端。
///
/// 复用共享 [OmniMediaSessionCoordinator]（Android / iOS 锁屏与通知栏控制、蓝牙线控、
/// 音频焦点打断与自动暂停），并在桌面/Web 端挂接 [OmniMediaKeyBridge] 实现硬件媒体键路由与跨模块互斥。
class ReaderTtsMediaSessionClient {
  ReaderTtsMediaSessionClient({
    OmniMediaSessionCoordinator? coordinator,
    ReaderTtsArtResolver? artResolver,
    this.registerDesktopMediaKeys = true,
  }) : _coordinator = coordinator,
       _artResolver = artResolver;

  OmniMediaSessionCoordinator? _coordinator;
  final ReaderTtsArtResolver? _artResolver;
  final bool registerDesktopMediaKeys;

  OmniMediaSessionCallbacks? _activeCallbacks;
  ReaderTtsMediaMetadata? _lastMetadata;
  String? _lastEmittedSignature;
  final Map<String, Uri?> _resolvedArtUris = <String, Uri?>{};
  final Set<String> _artInFlight = <String>{};
  bool _disposed = false;

  /// 启动或刷新听书媒体会话：按需激活 [OmniAudioSessionOwner.readerTts]，推送元数据与状态。
  Future<void> syncSession({
    required ReaderTtsMediaMetadata metadata,
    required bool playing,
    required double speed,
    required int sentenceIndex,
    required int totalSentences,
    required ReaderTtsMediaCallbacks callbacks,
    bool claimFocus = false,
    AudioProcessingState processingState = AudioProcessingState.ready,
  }) async {
    if (_disposed) {
      return;
    }
    _lastMetadata = metadata;
    final omniCallbacks = callbacks.toOmniCallbacks(
      onFocusYielded: () async {
        // 让出焦点给音乐后清空已发签名，确保切回听书同一章时强制重建书籍锁屏卡片。
        _lastEmittedSignature = null;
        await callbacks.onPause();
      },
    );
    _activeCallbacks = omniCallbacks;

    final coordinator = await _resolveCoordinator();
    if (_disposed) {
      return;
    }

    if (registerDesktopMediaKeys) {
      if (playing || claimFocus) {
        // 仅在无原生 Coordinator 托管的平台（桌面/Web）由 KeyBridge 负责触发旧域互斥暂停，
        // 移动端由下方 coordinator.activateOwner 统一触发一次，避免双倍回调。
        await OmniMediaKeyBridge.activateOwner(
          OmniAudioSessionOwner.readerTts,
          omniCallbacks,
          yieldPrevious: coordinator == null,
        );
      } else {
        // 原地覆盖已注册回调而不先 unregister，防止暂停态刷新元数据时丢失媒体键归属。
        OmniMediaKeyBridge.register(
          OmniAudioSessionOwner.readerTts,
          omniCallbacks,
          makeActive: false,
        );
      }
    }

    if (coordinator == null || _disposed) {
      return;
    }

    final wasActive = coordinator.isOwnerActive(
      OmniAudioSessionOwner.readerTts,
    );
    if (playing || claimFocus) {
      if (!wasActive) {
        await coordinator.activateOwner(
          OmniAudioSessionOwner.readerTts,
          omniCallbacks,
          requestFocus: playing,
        );
      } else {
        coordinator.registerOwner(
          OmniAudioSessionOwner.readerTts,
          omniCallbacks,
        );
        if (playing && coordinator.needsPlatformFocus) {
          await coordinator.ensurePlatformFocus(
            OmniAudioSessionOwner.readerTts,
          );
        }
      }
    } else {
      coordinator.registerOwner(OmniAudioSessionOwner.readerTts, omniCallbacks);
    }

    if (_disposed ||
        !coordinator.isOwnerActive(OmniAudioSessionOwner.readerTts)) {
      return;
    }

    if (!wasActive) {
      _lastEmittedSignature = null;
    }

    _emitMediaItemIfChanged(coordinator, metadata);
    _emitPlaybackState(
      coordinator,
      playing: playing,
      speed: speed,
      sentenceIndex: sentenceIndex,
      totalSentences: totalSentences,
      processingState: processingState,
    );
  }

  /// 仅更新播放态、缓冲态与倍速（切句、暂停、变速、章间过渡），避免频繁重建系统通知卡片。
  void syncPlaybackState({
    required bool playing,
    required double speed,
    required int sentenceIndex,
    required int totalSentences,
    AudioProcessingState processingState = AudioProcessingState.ready,
  }) {
    if (_disposed) {
      return;
    }
    final coordinator = _coordinator;
    if (coordinator == null ||
        !coordinator.isOwnerActive(OmniAudioSessionOwner.readerTts)) {
      return;
    }
    _emitPlaybackState(
      coordinator,
      playing: playing,
      speed: speed,
      sentenceIndex: sentenceIndex,
      totalSentences: totalSentences,
      processingState: processingState,
    );
  }

  /// 停止听书并释放系统媒体会话（若音乐已接管则不会误伤音乐卡片）。
  Future<void> deactivate({bool clearNotification = true}) async {
    final callbacks = _activeCallbacks;
    if (registerDesktopMediaKeys && callbacks != null) {
      OmniMediaKeyBridge.unregister(OmniAudioSessionOwner.readerTts, callbacks);
    }
    final coordinator = _coordinator;
    if (coordinator != null) {
      await coordinator.deactivateOwner(
        OmniAudioSessionOwner.readerTts,
        clearNotification: clearNotification,
      );
    }
    _lastEmittedSignature = null;
  }

  /// 组件销毁时解绑并撤下听书通知栏。
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    final callbacks = _activeCallbacks;
    _activeCallbacks = null;
    if (registerDesktopMediaKeys && callbacks != null) {
      OmniMediaKeyBridge.unregister(OmniAudioSessionOwner.readerTts, callbacks);
    }
    final coordinator = _coordinator;
    if (coordinator != null) {
      if (callbacks != null) {
        await coordinator.unregisterOwner(
          OmniAudioSessionOwner.readerTts,
          callbacks,
          clearNotification: true,
        );
      } else {
        await coordinator.deactivateOwner(
          OmniAudioSessionOwner.readerTts,
          clearNotification: true,
        );
      }
    }
  }

  Future<OmniMediaSessionCoordinator?> _resolveCoordinator() async {
    final existing = _coordinator;
    if (existing != null) {
      return existing;
    }
    if (!omniMediaSessionSupported) {
      return null;
    }
    try {
      final shared = await OmniMediaSessionCoordinator.ensureInitialized();
      if (!_disposed) {
        _coordinator = shared;
      }
      return shared;
    } on Object catch (error) {
      if (kDebugMode) {
        readerDebugLog('TTS: media session init failed: $error');
      }
      return null;
    }
  }

  void _emitMediaItemIfChanged(
    OmniMediaSessionCoordinator coordinator,
    ReaderTtsMediaMetadata metadata,
  ) {
    final artUri = _artUriFor(metadata.itemId);
    final expectedId = 'reader_tts:${metadata.itemId}';
    final signature =
        '${metadata.itemId}|${metadata.displayTitle}|'
        '${metadata.displayAlbum ?? ''}|${metadata.displayAuthor ?? ''}|'
        '${artUri?.toString() ?? ''}';
    if (_lastEmittedSignature == signature &&
        coordinator.mediaItem.value?.id == expectedId) {
      return;
    }
    _lastEmittedSignature = signature;
    coordinator.updateMediaItemForOwner(
      OmniAudioSessionOwner.readerTts,
      MediaItem(
        id: expectedId,
        title: metadata.displayTitle,
        album: metadata.displayAlbum,
        artist: metadata.displayAuthor,
        artUri: artUri,
      ),
    );
  }

  void _emitPlaybackState(
    OmniMediaSessionCoordinator coordinator, {
    required bool playing,
    required double speed,
    required int sentenceIndex,
    required int totalSentences,
    required AudioProcessingState processingState,
  }) {
    coordinator.updatePlaybackStateForOwner(
      OmniAudioSessionOwner.readerTts,
      PlaybackState(
        controls: <MediaControl>[
          MediaControl.skipToPrevious,
          playing ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.stop,
        ],
        androidCompactActionIndices: const <int>[0, 1, 2],
        systemActions: const <MediaAction>{
          MediaAction.play,
          MediaAction.pause,
          MediaAction.playPause,
          MediaAction.skipToPrevious,
          MediaAction.skipToNext,
          MediaAction.stop,
        },
        processingState: processingState,
        playing: playing,
        speed: speed.clamp(0.5, 2.0),
        queueIndex: sentenceIndex,
        updatePosition: Duration.zero,
      ),
    );
  }

  Uri? _artUriFor(String itemId) {
    final trimmed = itemId.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    if (_resolvedArtUris.containsKey(trimmed)) {
      return _resolvedArtUris[trimmed];
    }
    final resolver = _artResolver;
    if (resolver != null && !_artInFlight.contains(trimmed)) {
      _artInFlight.add(trimmed);
      unawaited(_resolveArt(trimmed, resolver));
    }
    return null;
  }

  Future<void> _resolveArt(String itemId, ReaderTtsArtResolver resolver) async {
    try {
      final uri = await resolver(itemId);
      if (_disposed) {
        return;
      }
      _resolvedArtUris[itemId] = uri;
      final metadata = _lastMetadata;
      final coordinator = _coordinator;
      if (uri != null &&
          metadata != null &&
          metadata.itemId.trim() == itemId &&
          coordinator != null &&
          coordinator.isOwnerActive(OmniAudioSessionOwner.readerTts)) {
        _emitMediaItemIfChanged(coordinator, metadata);
      }
    } on Object catch (error) {
      if (kDebugMode) {
        readerDebugLog('TTS: resolve cover art failed: ${error.runtimeType}');
      }
    } finally {
      _artInFlight.remove(itemId);
    }
  }
}
