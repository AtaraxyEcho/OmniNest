import 'dart:async';
import 'dart:collection';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show VoidCallback, kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/session/session_epoch.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/application/reader_tts_clip_player.dart';
import 'package:omninest/features/reader/application/reader_tts_playback_controller.dart';
import 'package:omninest/features/reader/data/reader_api.dart';
import 'package:omninest/features/reader/domain/reader_tts_config.dart';
import 'package:omninest/features/reader/reader_debug_log.dart';

/// 阅读器多源神经语音应用层服务：隔离展示层与 Data 层 `ReaderApi`，提供合成、试听与配置管理能力。
class ReaderTtsService {
  const ReaderTtsService(this._api);

  final ReaderApi _api;

  Future<ReaderTtsConfigStatus> loadConfig() => _api.ttsConfig();

  Future<ReaderTtsAudioClip> synthesize({
    required String text,
    required double speed,
    String? provider,
    String? voice,
    CancelToken? cancelToken,
  }) => _api.synthesizeTts(
    text: text,
    speed: speed,
    provider: provider,
    voice: voice,
    cancelToken: cancelToken,
  );

  Future<ReaderTtsAudioClip> testAudition({
    String? provider,
    String? baseUrl,
    String? azureRegion,
    String? apiKey,
    String? model,
    String? voice,
    double speed = 1.0,
    String? text,
  }) => _api.testTts(
    provider: provider,
    baseUrl: baseUrl,
    azureRegion: azureRegion,
    apiKey: apiKey,
    model: model,
    voice: voice,
    speed: speed,
    text: text,
  );

  Future<ReaderTtsAdminConfig> loadAdminConfig() => _api.getTtsAdminConfig();

  Future<void> saveAdminConfig({
    required String defaultProvider,
    required bool sidecarEnabled,
    required String sidecarVoice,
    required bool azureEnabled,
    required String azureRegion,
    required String azureVoice,
    String? azureApiKey,
    bool clearAzureApiKey = false,
    required bool openAiEnabled,
    required String openAiBaseUrl,
    required String openAiModel,
    required String openAiVoice,
    String? openAiApiKey,
    bool clearOpenAiApiKey = false,
  }) => _api.saveTtsAdminConfig(
    defaultProvider: defaultProvider,
    sidecarEnabled: sidecarEnabled,
    sidecarVoice: sidecarVoice,
    azureEnabled: azureEnabled,
    azureRegion: azureRegion,
    azureVoice: azureVoice,
    azureApiKey: azureApiKey,
    clearAzureApiKey: clearAzureApiKey,
    openAiEnabled: openAiEnabled,
    openAiBaseUrl: openAiBaseUrl,
    openAiModel: openAiModel,
    openAiVoice: openAiVoice,
    openAiApiKey: openAiApiKey,
    clearOpenAiApiKey: clearOpenAiApiKey,
  );
}

final readerTtsServiceProvider = Provider<ReaderTtsService>(
  (ref) => ReaderTtsService(ref.watch(readerApiProvider)),
);

/// 阅读器服务端神经语音配置状态 Provider（随会话切换自动刷新）。
final readerTtsConfigStatusProvider = FutureProvider<ReaderTtsConfigStatus>((
  ref,
) async {
  ref.watch(sessionEpochProvider);
  final service = ref.watch(readerTtsServiceProvider);
  try {
    return await service.loadConfig();
  } on Object {
    return const ReaderTtsConfigStatus();
  }
});

typedef ReaderTtsSynthesizeFn =
    Future<ReaderTtsAudioClip> Function({
      required String text,
      required double speed,
      String? provider,
      String? voice,
      CancelToken? cancelToken,
    });

typedef ReaderTtsStatusLoader = Future<ReaderTtsConfigStatus> Function();

typedef ReaderTtsProviderPreferenceLoader = Future<String?> Function();

typedef ReaderTtsVoicePreferenceLoader =
    Future<String?> Function(String provider);

/// 混合式多渠道神经语音朗读引擎：支持在管理员已开放的多个渠道（本地 AI 侧车 / 微软 Azure / OpenAI 兼容）
/// 与设备系统语音间自由切换，提供热点句缓存、单槽串行预取与异常无感回退。
class HybridReaderTtsEngine implements ReaderTtsEngine {
  HybridReaderTtsEngine({
    required ReaderTtsSynthesizeFn synthesize,
    required ReaderTtsStatusLoader loadStatus,
    ReaderTtsAudioClipPlayer? clipPlayer,
    ReaderTtsEngine? fallbackEngine,
    this.loadSavedProvider,
    this.loadSavedNeuralVoice,
    this.onFallbackToSystem,
    this.onStatusChanged,
  }) : _synthesize = synthesize,
       _loadStatus = loadStatus,
       _clipPlayer = clipPlayer ?? createReaderTtsAudioClipPlayer(),
       _fallbackEngine = fallbackEngine ?? FlutterTtsEngine();

  static const int _maxCachedClips = 16;
  static const int _maxPrefetchAhead = 3;
  static const Duration _configFailureRetryDelay = Duration(seconds: 15);
  static const Duration _fallbackCooldown = Duration(seconds: 45);

  final ReaderTtsSynthesizeFn _synthesize;
  final ReaderTtsStatusLoader _loadStatus;
  final ReaderTtsAudioClipPlayer _clipPlayer;
  final ReaderTtsEngine _fallbackEngine;
  final ReaderTtsProviderPreferenceLoader? loadSavedProvider;
  final ReaderTtsVoicePreferenceLoader? loadSavedNeuralVoice;

  /// 当服务端神经语音合成失败并自动回退系统语音时回调（每次会话仅提示一次）。
  VoidCallback? onFallbackToSystem;

  /// 神经/系统模式或音色状态变化时通知外层刷新指示标签。
  VoidCallback? onStatusChanged;

  VoidCallback? _completionHandler;

  ReaderTtsConfigStatus? _configStatus;
  Future<ReaderTtsConfigStatus>? _configLoading;
  DateTime? _configRetryAfter;
  DateTime? _fallbackUntil;
  List<String> _pendingPrefetchTexts = const <String>[];
  List<String> _serialPrefetchQueue = const <String>[];
  bool _serialPrefetchRunning = false;
  bool _speakingFetchActive = false;
  int _prefetchEpoch = 0;
  String? _preferredProviderOverride;
  String? _neuralVoiceOverride;
  double _displaySpeed = 1.0;
  String _language = 'zh-CN';
  bool _sharedInstance = false;
  bool _fallbackActive = false;
  bool _fallbackNotified = false;
  bool _disposed = false;
  int _speakEpoch = 0;

  final LinkedHashMap<String, ReaderTtsAudioClip> _cache =
      LinkedHashMap<String, ReaderTtsAudioClip>();
  final Map<String, Future<ReaderTtsAudioClip>> _inflight =
      <String, Future<ReaderTtsAudioClip>>{};
  final Map<String, CancelToken> _inflightTokens = <String, CancelToken>{};

  String _resolveEffectiveProvider(ReaderTtsConfigStatus? status) {
    if (status == null) return 'system';
    final override = _preferredProviderOverride;
    if (override == 'system') {
      return 'system';
    }
    if (override != null && status.providerById(override) != null) {
      return override;
    }
    if (status.provider != 'system' &&
        status.providerById(status.provider) != null) {
      return status.provider;
    }
    return 'system';
  }

  @override
  bool get isNeuralActive {
    if (_isFallbackInCooldown()) return false;
    return _resolveEffectiveProvider(_configStatus) != 'system';
  }

  @override
  String get activeProvider =>
      isNeuralActive ? _resolveEffectiveProvider(_configStatus) : 'system';

  @override
  String? get activeVoiceLabel {
    if (!isNeuralActive) {
      return _fallbackEngine.activeVoiceLabel;
    }
    final providerId = activeProvider;
    final effectiveId = _resolveEffectiveNeuralVoice(_configStatus, providerId);
    if (effectiveId == null || effectiveId.isEmpty) return null;
    for (final option in availableNeuralVoices) {
      if (option.id == effectiveId) {
        return option.label;
      }
    }
    return effectiveId;
  }

  /// 当前生效的神经音色 ID（若为 null 表示使用对应渠道默认音色）。
  @override
  String? get neuralVoiceOverride => _neuralVoiceOverride;

  @override
  List<ReaderTtsProviderOption> get availableProviders =>
      _configStatus?.effectiveProviders ?? const <ReaderTtsProviderOption>[];

  @override
  List<ReaderTtsVoiceOption> get availableNeuralVoices {
    if (!isNeuralActive) return const <ReaderTtsVoiceOption>[];
    final info = _configStatus?.providerById(activeProvider);
    return info?.voices ??
        _configStatus?.voices ??
        const <ReaderTtsVoiceOption>[];
  }

  bool _isFallbackInCooldown() {
    if (!_fallbackActive) return false;
    final until = _fallbackUntil;
    if (until != null && !DateTime.now().isBefore(until)) {
      _fallbackActive = false;
      _fallbackUntil = null;
      return false;
    }
    return true;
  }

  /// 预热服务端神经语音配置状态（可在打开朗读条时提前触发，消除首句判定等待）。
  Future<ReaderTtsConfigStatus> warmUpConfig() => _ensureConfig();

  /// 刷新服务端配置状态（例如管理员刚修改完 TTS 配置后生效）。
  @override
  Future<void> refreshConfig() async {
    if (_disposed) return;
    _configStatus = null;
    _configLoading = null;
    _configRetryAfter = null;
    _neuralVoiceOverride = null;
    _fallbackActive = false;
    _fallbackUntil = null;
    _fallbackNotified = false;
    _cancelInflightPrefetches();
    _clearCache();
    await _ensureConfig();
    onStatusChanged?.call();
  }

  Future<ReaderTtsConfigStatus> _ensureConfig() {
    final cached = _configStatus;
    if (cached != null) {
      final retryAfter = _configRetryAfter;
      if (retryAfter == null || DateTime.now().isBefore(retryAfter)) {
        return Future<ReaderTtsConfigStatus>.value(cached);
      }
      _configStatus = null;
      _configRetryAfter = null;
    }
    final loading = _configLoading;
    if (loading != null) return loading;
    final previousProvider = _resolveEffectiveProvider(_configStatus);
    final future = () async {
      try {
        final status = await _loadStatus();
        String? savedProvider = _preferredProviderOverride;
        if (savedProvider == null && loadSavedProvider != null) {
          try {
            savedProvider = await loadSavedProvider!();
          } on Object {
            savedProvider = null;
          }
        }
        // 校验读者偏好渠道是否仍在管理员当前开放清单内；若已被管理员下线则自动回退。
        if (savedProvider != null &&
            savedProvider != 'system' &&
            status.providerById(savedProvider) == null) {
          savedProvider = null;
        }
        final resolvedProvider =
            savedProvider == 'system'
                ? 'system'
                : (savedProvider ??
                    (status.provider != 'system' &&
                            status.providerById(status.provider) != null
                        ? status.provider
                        : 'system'));
        String? savedVoice;
        if (resolvedProvider != 'system' && loadSavedNeuralVoice != null) {
          try {
            savedVoice = await loadSavedNeuralVoice!(resolvedProvider);
          } on Object {
            savedVoice = null;
          }
        }
        if (!_disposed) {
          _configStatus = status;
          _configRetryAfter = null;
          _preferredProviderOverride = savedProvider;
          if (resolvedProvider == 'system') {
            _neuralVoiceOverride = null;
          } else if (loadSavedNeuralVoice != null) {
            final normalized = savedVoice?.trim() ?? '';
            _neuralVoiceOverride = normalized.isEmpty ? null : normalized;
          } else if (previousProvider != resolvedProvider) {
            _neuralVoiceOverride = null;
          }
          onStatusChanged?.call();
        }
        return status;
      } on Object catch (error) {
        if (kDebugMode) {
          readerDebugLog('NeuralTTS: load config failed, fallback: $error');
        }
        const fallback = ReaderTtsConfigStatus();
        if (!_disposed) {
          // 瞬时网络波动不永久锁死，15 秒后允许重新探测配置。
          _configStatus = fallback;
          _configRetryAfter = DateTime.now().add(_configFailureRetryDelay);
          onStatusChanged?.call();
        }
        return fallback;
      } finally {
        _configLoading = null;
      }
    }();
    _configLoading = future;
    return future;
  }

  String? _resolveEffectiveNeuralVoice(
    ReaderTtsConfigStatus? status,
    String providerId,
  ) {
    final override = _neuralVoiceOverride?.trim();
    if (override != null && override.isNotEmpty) {
      return override;
    }
    final providerInfo = status?.providerById(providerId);
    final fallback =
        (providerInfo?.defaultVoice.trim().isNotEmpty == true)
            ? providerInfo!.defaultVoice.trim()
            : status?.defaultVoice.trim();
    return (fallback == null || fallback.isEmpty) ? null : fallback;
  }

  @override
  Future<void> setPreferredVoice(
    String? voiceId, {
    String? provider,
    String? locale,
    bool? forNeural,
  }) async {
    final normalizedProvider = provider?.trim().toLowerCase();
    if (normalizedProvider == 'system') {
      _preferredProviderOverride = 'system';
      _neuralVoiceOverride = null;
      _cancelInflightPrefetches();
      await _fallbackEngine.setPreferredVoice(
        voiceId,
        locale: locale,
        forNeural: false,
      );
      onStatusChanged?.call();
      return;
    }
    if (normalizedProvider != null && normalizedProvider.isNotEmpty) {
      // 用户显式切到某个已开放神经语音渠道：清掉先前其他渠道的回退冷却并加载该渠道音色。
      _preferredProviderOverride = normalizedProvider;
      _fallbackActive = false;
      _fallbackUntil = null;
      _fallbackNotified = false;
      final trimmed = voiceId?.trim() ?? '';
      _neuralVoiceOverride = trimmed.isEmpty ? null : trimmed;
      _cancelInflightPrefetches();
      onStatusChanged?.call();
      return;
    }
    final targetNeural = forNeural ?? isNeuralActive;
    if (targetNeural) {
      final trimmed = voiceId?.trim() ?? '';
      _neuralVoiceOverride = trimmed.isEmpty ? null : trimmed;
      _cancelInflightPrefetches();
      onStatusChanged?.call();
      return;
    }
    await _fallbackEngine.setPreferredVoice(
      voiceId,
      locale: locale,
      forNeural: false,
    );
    onStatusChanged?.call();
  }

  @override
  Future<List<ReaderSystemVoiceOption>> listSystemVoices() =>
      _fallbackEngine.listSystemVoices();

  @override
  void setCompletionHandler(VoidCallback handler) {
    _completionHandler = handler;
    _fallbackEngine.setCompletionHandler(handler);
  }

  @override
  void setPauseHandler(VoidCallback handler) {
    _fallbackEngine.setPauseHandler(handler);
  }

  @override
  void setContinueHandler(VoidCallback handler) {
    _fallbackEngine.setContinueHandler(handler);
  }

  @override
  void setProgressHandler(
    void Function(String text, int start, int end, String word) handler,
  ) {
    _fallbackEngine.setProgressHandler(handler);
  }

  @override
  Future<void> setSharedInstance(bool shared) async {
    _sharedInstance = shared;
    await _fallbackEngine.setSharedInstance(shared);
  }

  @override
  Future<void> setSpeechRate(double displayRate) async {
    final normalized = displayRate.clamp(0.5, 2.0);
    if ((_displaySpeed - normalized).abs() > 0.005) {
      _displaySpeed = normalized;
      _cancelInflightPrefetches();
    }
    await _fallbackEngine.setSpeechRate(normalized);
  }

  @override
  Future<void> setLanguage(String language) async {
    _language = language;
    await _fallbackEngine.setLanguage(language);
  }

  @override
  void prefetchUpcoming(List<String> upcomingTexts) {
    if (_disposed || upcomingTexts.isEmpty) return;
    final status = _configStatus;
    if (status == null) {
      _pendingPrefetchTexts = List<String>.unmodifiable(upcomingTexts);
      return;
    }
    final providerId = _resolveEffectiveProvider(status);
    if (providerId == 'system' || _isFallbackInCooldown()) return;
    _pendingPrefetchTexts = const <String>[];
    final voice = _resolveEffectiveNeuralVoice(status, providerId);
    final limit =
        upcomingTexts.length > _maxPrefetchAhead
            ? _maxPrefetchAhead
            : upcomingTexts.length;
    final candidates = <String>[
      for (var i = 0; i < limit; i++)
        if (upcomingTexts[i].trim().isNotEmpty) upcomingTexts[i].trim(),
    ];
    if (candidates.isEmpty) return;

    // 本地 AI 侧车为单槽推理：必须按 N+1 -> N+2 -> N+3 严格串行预取，且在当前句 N 合成完毕后再发，
    // 避免并发预取撞死单槽触发 503 或阻塞正在等待起播的当前句。
    if (providerId == 'sidecar') {
      _serialPrefetchQueue = candidates;
      if (!_speakingFetchActive && !_serialPrefetchRunning) {
        unawaited(_drainSerialPrefetch(providerId, voice));
      }
      return;
    }

    for (final text in candidates) {
      final key = _cacheKey(providerId, text, _displaySpeed, voice);
      if (_cache.containsKey(key) || _inflight.containsKey(key)) continue;
      unawaited(
        _fetchOrGetClip(
          providerId: providerId,
          text: text,
          speed: _displaySpeed,
          voice: voice,
        ).then<void>((_) {}, onError: (_) {}),
      );
    }
  }

  Future<void> _drainSerialPrefetch(String providerId, String? voice) async {
    if (_serialPrefetchRunning || _disposed) return;
    _serialPrefetchRunning = true;
    final epoch = _prefetchEpoch;
    try {
      while (!_disposed &&
          epoch == _prefetchEpoch &&
          !_speakingFetchActive &&
          _serialPrefetchQueue.isNotEmpty) {
        final nextText = _serialPrefetchQueue.first;
        _serialPrefetchQueue = _serialPrefetchQueue.sublist(1);
        final key = _cacheKey(providerId, nextText, _displaySpeed, voice);
        if (_cache.containsKey(key) || _inflight.containsKey(key)) {
          continue;
        }
        try {
          await _fetchOrGetClip(
            providerId: providerId,
            text: nextText,
            speed: _displaySpeed,
            voice: voice,
          );
        } on Object {
          // 预取单句失败静默跳过，不干扰当前播放，待真正轮到该句时再按需兜底。
        }
      }
    } finally {
      _serialPrefetchRunning = false;
    }
  }

  @override
  Future<void> speak(String text) async {
    if (_disposed) return;
    final epoch = ++_speakEpoch;
    // 在首个 await 前就同步置位，阻断紧随其后的 prefetchUpcoming() 与当前句争抢单槽。
    _speakingFetchActive = true;
    late final ReaderTtsConfigStatus status;
    try {
      status = await _ensureConfig();
      if (_disposed || epoch != _speakEpoch) return;

      final providerId = _resolveEffectiveProvider(status);
      if (providerId == 'system' || _isFallbackInCooldown()) {
        _speakingFetchActive = false;
        await _fallbackEngine.speak(text);
        return;
      }

      final voice = _resolveEffectiveNeuralVoice(status, providerId);
      final isSidecar = providerId == 'sidecar';
      if (!isSidecar && _pendingPrefetchTexts.isNotEmpty) {
        final queued = _pendingPrefetchTexts;
        _pendingPrefetchTexts = const <String>[];
        prefetchUpcoming(queued);
      }

      ReaderTtsAudioClip clip;
      try {
        clip = await _fetchOrGetClip(
          providerId: providerId,
          text: text,
          speed: _displaySpeed,
          voice: voice,
        );
      } on DioException catch (error) {
        _speakingFetchActive = false;
        if (CancelToken.isCancel(error) || _disposed || epoch != _speakEpoch) {
          return;
        }
        await _fallbackSpeak(text, epoch: epoch, error: error);
        return;
      } on Object catch (error) {
        _speakingFetchActive = false;
        if (_disposed || epoch != _speakEpoch) return;
        await _fallbackSpeak(text, epoch: epoch, error: error);
        return;
      }
      _speakingFetchActive = false;
      if (_disposed || epoch != _speakEpoch) return;

      try {
        if (clip.bytes.isEmpty) {
          throw StateError('empty synthesized audio');
        }
        // 侧车单槽模式：当前句 N 拿到音频后立刻启动播放，同时在后台串行预取 N+1 -> N+2 -> N+3。
        if (isSidecar) {
          if (_pendingPrefetchTexts.isNotEmpty) {
            final queued = _pendingPrefetchTexts;
            _pendingPrefetchTexts = const <String>[];
            prefetchUpcoming(queued);
          } else if (_serialPrefetchQueue.isNotEmpty &&
              !_serialPrefetchRunning) {
            unawaited(_drainSerialPrefetch(providerId, voice));
          }
        }
        await _clipPlayer.playBytes(
          clip.bytes,
          contentType: clip.contentType,
          onCompleted: () {
            if (_disposed || epoch != _speakEpoch) return;
            _completionHandler?.call();
          },
          onError: (error) {
            if (_disposed || epoch != _speakEpoch) return;
            unawaited(_fallbackSpeak(text, epoch: epoch, error: error));
          },
        );
      } on DioException catch (error) {
        if (CancelToken.isCancel(error) || _disposed || epoch != _speakEpoch) {
          return;
        }
        await _fallbackSpeak(text, epoch: epoch, error: error);
      } on Object catch (error) {
        if (_disposed || epoch != _speakEpoch) return;
        await _fallbackSpeak(text, epoch: epoch, error: error);
      }
    } finally {
      if (epoch == _speakEpoch) {
        _speakingFetchActive = false;
      }
    }
  }

  Future<void> _fallbackSpeak(
    String text, {
    required int epoch,
    required Object error,
  }) async {
    if (kDebugMode) {
      readerDebugLog('NeuralTTS: synthesis failed, falling back: $error');
    }
    _fallbackActive = true;
    _fallbackUntil = DateTime.now().add(_fallbackCooldown);
    onStatusChanged?.call();
    if (!_fallbackNotified) {
      _fallbackNotified = true;
      onFallbackToSystem?.call();
    }
    if (_disposed || epoch != _speakEpoch) return;
    if (_sharedInstance) {
      await _fallbackEngine.setSharedInstance(true);
    }
    await _fallbackEngine.setSpeechRate(_displaySpeed);
    await _fallbackEngine.setLanguage(_language);
    if (_disposed || epoch != _speakEpoch) return;
    await _fallbackEngine.speak(text);
  }

  Future<ReaderTtsAudioClip> _fetchOrGetClip({
    required String providerId,
    required String text,
    required double speed,
    required String? voice,
  }) {
    final key = _cacheKey(providerId, text, speed, voice);
    final hit = _cache.remove(key);
    if (hit != null) {
      _cache[key] = hit;
      return Future<ReaderTtsAudioClip>.value(hit);
    }
    final existing = _inflight[key];
    if (existing != null) {
      return existing;
    }
    final token = CancelToken();
    _inflightTokens[key] = token;
    late final Future<ReaderTtsAudioClip> future;
    future = () async {
      try {
        final clip = await _synthesize(
          text: text,
          speed: speed,
          provider: providerId,
          voice: voice,
          cancelToken: token,
        );
        if (!_disposed && clip.bytes.isNotEmpty) {
          _putCache(key, clip);
        }
        return clip;
      } finally {
        if (identical(_inflight[key], future)) {
          _inflight.remove(key);
        }
        if (identical(_inflightTokens[key], token)) {
          _inflightTokens.remove(key);
        }
      }
    }();
    _inflight[key] = future;
    return future;
  }

  @override
  Future<void> stop() async {
    _speakEpoch++;
    _pendingPrefetchTexts = const <String>[];
    _cancelInflightPrefetches();
    await _clipPlayer.stop();
    await _fallbackEngine.stop();
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _speakEpoch++;
    _cancelInflightPrefetches();
    _clearCache();
    _completionHandler = null;
    await _clipPlayer.dispose();
    await _fallbackEngine.dispose();
  }

  String _cacheKey(
    String providerId,
    String text,
    double speed,
    String? voice,
  ) => '$providerId|${speed.toStringAsFixed(2)}|${voice ?? ''}|$text';

  void _putCache(String key, ReaderTtsAudioClip clip) {
    _cache.remove(key);
    _cache[key] = clip;
    while (_cache.length > _maxCachedClips) {
      _cache.remove(_cache.keys.first);
    }
  }

  void _clearCache() {
    _cache.clear();
  }

  void _cancelInflightPrefetches() {
    _prefetchEpoch++;
    _serialPrefetchQueue = const <String>[];
    final tokens = _inflightTokens.values.toList(growable: false);
    _inflightTokens.clear();
    _inflight.clear();
    for (final token in tokens) {
      if (!token.isCancelled) {
        token.cancel('tts prefetch superseded');
      }
    }
  }
}
