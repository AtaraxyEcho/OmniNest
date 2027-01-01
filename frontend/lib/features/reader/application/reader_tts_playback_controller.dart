import 'dart:async' show Timer, unawaited;
import 'dart:math' as math;

import 'package:audio_service/audio_service.dart' show AudioProcessingState;
import 'package:flutter/foundation.dart'
    show
        ChangeNotifier,
        TargetPlatform,
        ValueChanged,
        ValueListenable,
        ValueNotifier,
        VoidCallback,
        defaultTargetPlatform,
        kDebugMode,
        kIsWeb;
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:omninest/features/reader/application/reader_tts_media_session.dart';
import 'package:omninest/features/reader/application/reader_tts_speed_controller.dart';
import 'package:omninest/features/reader/domain/reader_tts_config.dart';
import 'package:omninest/features/reader/reader_debug_log.dart';

/// TTS 播放状态。
enum TtsState { playing, paused, stopped }

/// 定时停止档位。
enum TtsSleepTimerMode { off, minutes15, minutes30, endOfChapter }

/// 单条可朗读语句切片：保留在章节源字符域（`charOffset`）内的起止偏移与逐字映射表，
/// 既规避 Android 4000 字上限与 Web 15s 截断，又保证正文高亮、分页定位与逐词进度精准对齐。
class TtsSentenceChunk {
  const TtsSentenceChunk({
    required this.text,
    required this.startOffset,
    required this.endOffset,
    this.sourceOffsets,
  });

  final String text;
  final int startOffset;
  final int endOffset;

  /// 与 [text] 逐码元对齐的章节块源字符域偏移；缺省时按 `[startOffset, endOffset)` 线性映射。
  final List<int>? sourceOffsets;

  /// 将底层 TTS `onProgress` 回调给出的句内 `[localStart, localEnd)` 换算为章节源字符域区间。
  ({int start, int end})? resolveWordSourceRange(int localStart, int localEnd) {
    if (text.isEmpty) return null;
    final s = localStart.clamp(0, text.length);
    final e = localEnd.clamp(0, text.length);
    if (e <= s) return null;
    final map = sourceOffsets;
    if (map != null && map.length == text.length) {
      final srcStart = map[s];
      final srcEnd = map[e - 1] + 1;
      if (srcEnd > srcStart) {
        return (start: srcStart, end: srcEnd);
      }
      return null;
    }
    return (start: startOffset + s, end: startOffset + e);
  }
}

/// 当前朗读句与逐词高亮快照（走独立 `ValueNotifier` 直推段落 Canvas 层，零 Widget 树重建）。
class ReaderTtsHighlightState {
  const ReaderTtsHighlightState({
    required this.chapterId,
    required this.sentenceIndex,
    required this.sentenceStart,
    required this.sentenceEnd,
    required this.isPlaying,
    this.wordStart,
    this.wordEnd,
    this.localWordStart,
    this.localWordEnd,
  });

  final String chapterId;
  final int sentenceIndex;
  final int sentenceStart;
  final int sentenceEnd;
  final bool isPlaying;

  /// 章节源字符域内的当前词区间（仅在底层平台真实触发 `onProgress` 时非空）。
  final int? wordStart;
  final int? wordEnd;

  /// 当前句文本内的局部 `[start, end)`（供沉浸听书视图高亮当前词）。
  final int? localWordStart;
  final int? localWordEnd;

  bool get hasWordRange =>
      wordStart != null && wordEnd != null && wordEnd! > wordStart!;

  ReaderTtsHighlightState copyWith({
    bool? isPlaying,
    int? wordStart,
    int? wordEnd,
    int? localWordStart,
    int? localWordEnd,
    bool clearWord = false,
  }) {
    return ReaderTtsHighlightState(
      chapterId: chapterId,
      sentenceIndex: sentenceIndex,
      sentenceStart: sentenceStart,
      sentenceEnd: sentenceEnd,
      isPlaying: isPlaying ?? this.isPlaying,
      wordStart: clearWord ? null : (wordStart ?? this.wordStart),
      wordEnd: clearWord ? null : (wordEnd ?? this.wordEnd),
      localWordStart:
          clearWord ? null : (localWordStart ?? this.localWordStart),
      localWordEnd: clearWord ? null : (localWordEnd ?? this.localWordEnd),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ReaderTtsHighlightState &&
            other.chapterId == chapterId &&
            other.sentenceIndex == sentenceIndex &&
            other.sentenceStart == sentenceStart &&
            other.sentenceEnd == sentenceEnd &&
            other.isPlaying == isPlaying &&
            other.wordStart == wordStart &&
            other.wordEnd == wordEnd &&
            other.localWordStart == localWordStart &&
            other.localWordEnd == localWordEnd);
  }

  @override
  int get hashCode => Object.hash(
    chapterId,
    sentenceIndex,
    sentenceStart,
    sentenceEnd,
    isPlaying,
    wordStart,
    wordEnd,
    localWordStart,
    localWordEnd,
  );
}

final RegExp _sentenceTerminatorPattern = RegExp(
  r'(?:[。！？!?;；]+|\.(?=\s|$)|\n+)[”’」』》）\)\]]*',
);
final RegExp _softSplitPattern = RegExp(r'[，,、：\s]+');
final RegExp _punctuationOnlyPattern = RegExp(
  r'^[\s\p{P}\p{S}]+$',
  unicode: true,
);

/// 将整章纯文本按句切分为长度受控的朗读队列（单条不超过 [maxChunkChars] 字符）。
///
/// 当提供与 [text] 逐码元对齐的 [sourceCharOffsets]（来自 `ChapterSearchCorpus.charOffsets`）时，
/// 每条切片的 [TtsSentenceChunk.startOffset]/[TtsSentenceChunk.endOffset] 与逐字表均直接落入
/// 章节块源字符域，确保与正文 Canvas 高亮、翻页定位和滚动高度表 100% 同源。
List<TtsSentenceChunk> splitTtsSentences(
  String text, {
  int maxChunkChars = 480,
  List<int>? sourceCharOffsets,
}) {
  if (text.trim().isEmpty) {
    return const <TtsSentenceChunk>[];
  }
  final hasSourceMap =
      sourceCharOffsets != null && sourceCharOffsets.length == text.length;
  final chunks = <TtsSentenceChunk>[];
  var cursor = 0;

  void emitSlice(int rawStart, int rawEnd) {
    var s = rawStart;
    var e = rawEnd;
    while (s < e && text[s].trim().isEmpty) {
      s++;
    }
    while (e > s && text[e - 1].trim().isEmpty) {
      e--;
    }
    if (s >= e) return;
    if (e - s <= maxChunkChars) {
      final sliceText = text.substring(s, e);
      // 孤立闭合引号/纯标点（如换行前的裸 ”）不再单独占一条语句或空念。
      if (_punctuationOnlyPattern.hasMatch(sliceText)) {
        if (chunks.isNotEmpty) {
          final prev = chunks.last;
          final mergedText = '${prev.text}$sliceText';
          final mergedOffsets =
              (prev.sourceOffsets != null && hasSourceMap)
                  ? <int>[
                    ...prev.sourceOffsets!,
                    ...sourceCharOffsets.sublist(s, e),
                  ]
                  : null;
          final mergedEnd =
              hasSourceMap
                  ? math.max(prev.endOffset, sourceCharOffsets[e - 1] + 1)
                  : math.max(prev.endOffset, e);
          chunks[chunks.length - 1] = TtsSentenceChunk(
            text: mergedText,
            startOffset: prev.startOffset,
            endOffset: mergedEnd,
            sourceOffsets: mergedOffsets,
          );
        }
        return;
      }
      if (hasSourceMap) {
        final sliceOffsets = sourceCharOffsets.sublist(s, e);
        final srcStart = sliceOffsets.first;
        final srcEnd = math.max(srcStart + 1, sliceOffsets.last + 1);
        chunks.add(
          TtsSentenceChunk(
            text: sliceText,
            startOffset: srcStart,
            endOffset: srcEnd,
            sourceOffsets: sliceOffsets,
          ),
        );
      } else {
        chunks.add(
          TtsSentenceChunk(text: sliceText, startOffset: s, endOffset: e),
        );
      }
      return;
    }
    // 超长无句号段落：按逗号/空白或硬切上限拆段，避免单次 speak 超长被底层引擎静默截断。
    var subStart = s;
    while (subStart < e) {
      final limit = math.min(subStart + maxChunkChars, e);
      if (limit >= e) {
        emitSlice(subStart, e);
        break;
      }
      final window = text.substring(subStart, limit);
      final matches = _softSplitPattern.allMatches(window).toList();
      final splitAt =
          matches.isNotEmpty && matches.last.end >= (maxChunkChars ~/ 3)
              ? subStart + matches.last.end
              : limit;
      emitSlice(subStart, splitAt);
      subStart = splitAt;
    }
  }

  for (final match in _sentenceTerminatorPattern.allMatches(text)) {
    emitSlice(cursor, match.end);
    cursor = match.end;
  }
  if (cursor < text.length) {
    emitSlice(cursor, text.length);
  }
  return chunks;
}

/// 在有序句队列中二分查找包含或紧邻 [charOffset] 的语句下标。
int findSentenceIndexForCharOffset(
  List<TtsSentenceChunk> chunks,
  int charOffset,
) {
  if (chunks.isEmpty || charOffset <= chunks.first.startOffset) {
    return 0;
  }
  if (charOffset >= chunks.last.endOffset) {
    return chunks.length - 1;
  }
  var lo = 0;
  var hi = chunks.length - 1;
  while (lo <= hi) {
    final mid = lo + ((hi - lo) >> 1);
    final chunk = chunks[mid];
    if (charOffset < chunk.startOffset) {
      hi = mid - 1;
    } else if (charOffset >= chunk.endOffset) {
      lo = mid + 1;
    } else {
      return mid;
    }
  }
  return lo.clamp(0, chunks.length - 1);
}

/// 将阅读器 0.5x–2.0x 展示倍速归一化到各平台 `flutter_tts` 的底层语速口径。
///
/// Android / iOS 的 `flutter_tts` 以 `0.5` 为 1.0x 基准、上限 `1.0`；
/// Windows / Web / Linux / macOS 直接采用 `1.0` 为 1.0x 基准。
double normalizeTtsSpeechRate(
  double displayRate, {
  TargetPlatform? platform,
  bool? isWebOverride,
}) {
  final clamped = displayRate.clamp(0.5, 2.0);
  final web = isWebOverride ?? kIsWeb;
  if (web) {
    return clamped;
  }
  final resolved = platform ?? defaultTargetPlatform;
  if (resolved == TargetPlatform.android || resolved == TargetPlatform.iOS) {
    return (clamped * 0.5).clamp(0.25, 1.0);
  }
  return clamped;
}

/// 底层语音合成引擎抽象端口（同时兼容系统 `flutter_tts` 与后端代理神经语音预缓冲引擎）。
abstract interface class ReaderTtsEngine {
  void setCompletionHandler(VoidCallback handler);
  void setPauseHandler(VoidCallback handler);
  void setContinueHandler(VoidCallback handler);
  void setProgressHandler(
    void Function(String text, int start, int end, String word) handler,
  );
  Future<void> setSharedInstance(bool shared);

  /// 设置展示倍速（0.5 - 2.0）；各引擎内部自行换算平台原生语速口径。
  Future<void> setSpeechRate(double displayRate);
  Future<void> setLanguage(String language);
  Future<void> speak(String text);
  Future<void> stop();

  /// 预取接下来即将朗读的语句（神经语音引擎据此在后台静默预合成，实现句间零停顿）。
  void prefetchUpcoming(List<String> upcomingTexts) {}

  /// 刷新服务端神经语音配置状态（管理员切换开关或修改音色后热生效）。
  Future<void> refreshConfig() async {}

  /// 是否正在使用神经语音（UI 可据此展示清晰音色标识）。
  bool get isNeuralActive => false;

  /// 当前激活的提供方标识（`sidecar` / `azure` / `openai` / `system`）。
  String get activeProvider => 'system';

  /// 当前激活的语音标签（如 `zf_xiaoxiao`），系统语音返回 null。
  String? get activeVoiceLabel => null;

  /// 当前读者的神经语音覆盖 ID（null 表示跟随对应渠道默认音色）。
  String? get neuralVoiceOverride => null;

  /// 当前服务端已开放的全部神经语音渠道清单（可同时存在多个，供读者自由切换）。
  List<ReaderTtsProviderOption> get availableProviders =>
      const <ReaderTtsProviderOption>[];

  /// 当前服务端提供方支持的可选神经音色列表。
  List<ReaderTtsVoiceOption> get availableNeuralVoices =>
      const <ReaderTtsVoiceOption>[];

  /// 设置当前读者的个人渠道与音色偏好（传 null 恢复默认）。
  ///
  /// - [provider] 指定目标渠道（`sidecar` / `azure` / `openai` / `system`；留空保持当前渠道）；
  /// - [forNeural] 可由 UI 显式声明目标模式，避免面板打开期间发生主备切换导致跨模式串味。
  Future<void> setPreferredVoice(
    String? voiceId, {
    String? provider,
    String? locale,
    bool? forNeural,
  }) async {}

  /// 枚举当前设备系统 TTS 已安装的可用音色（Windows / Android / iOS / Web）。
  Future<List<ReaderSystemVoiceOption>> listSystemVoices() async =>
      const <ReaderSystemVoiceOption>[];

  /// 释放引擎持有的底层资源（如内存音频句柄与在途合成请求）。
  Future<void> dispose() async {}
}

/// 基于 `flutter_tts` 的默认系统离线语音引擎实现。
class FlutterTtsEngine implements ReaderTtsEngine {
  FlutterTtsEngine([FlutterTts? tts]) : _tts = tts ?? FlutterTts();

  final FlutterTts _tts;
  String? _selectedVoiceName;
  String? _selectedVoiceLocale;
  String? _lastLanguage;

  @override
  bool get isNeuralActive => false;

  @override
  String get activeProvider => 'system';

  @override
  String? get activeVoiceLabel => _selectedVoiceName;

  @override
  String? get neuralVoiceOverride => null;

  @override
  List<ReaderTtsProviderOption> get availableProviders =>
      const <ReaderTtsProviderOption>[];

  @override
  List<ReaderTtsVoiceOption> get availableNeuralVoices =>
      const <ReaderTtsVoiceOption>[];

  @override
  void setCompletionHandler(VoidCallback handler) {
    _tts.setCompletionHandler(handler);
  }

  @override
  void setPauseHandler(VoidCallback handler) {
    _tts.setPauseHandler(handler);
  }

  @override
  void setContinueHandler(VoidCallback handler) {
    _tts.setContinueHandler(handler);
  }

  @override
  void setProgressHandler(
    void Function(String text, int start, int end, String word) handler,
  ) {
    _tts.setProgressHandler(handler);
  }

  @override
  Future<void> setSharedInstance(bool shared) async {
    await _tts.setSharedInstance(shared);
  }

  @override
  Future<void> setSpeechRate(double displayRate) async {
    await _tts.setSpeechRate(normalizeTtsSpeechRate(displayRate));
  }

  @override
  Future<void> setLanguage(String language) async {
    _lastLanguage = language;
    await _tts.setLanguage(language);
    if (_selectedVoiceName != null && _selectedVoiceName!.isNotEmpty) {
      try {
        await _tts.setVoice(<String, String>{
          'name': _selectedVoiceName!,
          if (_selectedVoiceLocale != null && _selectedVoiceLocale!.isNotEmpty)
            'locale': _selectedVoiceLocale!,
        });
      } on Object catch (error) {
        if (kDebugMode) {
          readerDebugLog('TTS: reapply system voice ignored: $error');
        }
      }
    }
  }

  @override
  Future<void> setPreferredVoice(
    String? voiceId, {
    String? provider,
    String? locale,
    bool? forNeural,
  }) async {
    if (forNeural == true || (provider != null && provider != 'system')) return;
    final trimmed = voiceId?.trim() ?? '';
    if (trimmed.isEmpty) {
      _selectedVoiceName = null;
      _selectedVoiceLocale = null;
      final lang = _lastLanguage;
      if (lang != null && lang.isNotEmpty) {
        try {
          await _tts.setLanguage(lang);
        } on Object catch (error) {
          if (kDebugMode) {
            readerDebugLog('TTS: reset system default voice failed: $error');
          }
        }
      }
      return;
    }
    _selectedVoiceName = trimmed;
    _selectedVoiceLocale = locale?.trim();
    try {
      await _tts.setVoice(<String, String>{
        'name': trimmed,
        if (_selectedVoiceLocale != null && _selectedVoiceLocale!.isNotEmpty)
          'locale': _selectedVoiceLocale!,
      });
    } on Object catch (error) {
      if (kDebugMode) {
        readerDebugLog('TTS: set system voice failed: $error');
      }
    }
  }

  @override
  Future<List<ReaderSystemVoiceOption>> listSystemVoices() async {
    try {
      final raw = await _tts.getVoices;
      if (raw is! List) return const <ReaderSystemVoiceOption>[];
      final seen = <String>{};
      final options = <ReaderSystemVoiceOption>[];
      for (final item in raw) {
        if (item is! Map) continue;
        final name = item['name']?.toString().trim() ?? '';
        final locale = item['locale']?.toString().trim() ?? '';
        if (name.isEmpty) continue;
        final key = '$name|$locale';
        if (!seen.add(key)) continue;
        options.add(ReaderSystemVoiceOption(name: name, locale: locale));
      }
      int rank(ReaderSystemVoiceOption v) {
        final loc = v.locale.toLowerCase();
        final lowerName = v.name.toLowerCase();
        final isZh = loc.startsWith('zh');
        final isNatural =
            lowerName.contains('natural') ||
            lowerName.contains('neural') ||
            lowerName.contains('xiaoxiao') ||
            lowerName.contains('yunxi');
        if (isZh && isNatural) return 0;
        if (isZh) return 1;
        if (loc.startsWith('en') && isNatural) return 2;
        if (loc.startsWith('en')) return 3;
        return 4;
      }

      options.sort((a, b) {
        final r = rank(a).compareTo(rank(b));
        return r != 0 ? r : a.name.compareTo(b.name);
      });
      return List<ReaderSystemVoiceOption>.unmodifiable(options);
    } on Object catch (error) {
      if (kDebugMode) {
        readerDebugLog('TTS: getVoices failed: $error');
      }
      return const <ReaderSystemVoiceOption>[];
    }
  }

  @override
  Future<void> speak(String text) async {
    await _tts.speak(text);
  }

  @override
  Future<void> stop() async {
    await _tts.stop();
  }

  @override
  void prefetchUpcoming(List<String> upcomingTexts) {}

  @override
  Future<void> refreshConfig() async {}

  @override
  Future<void> dispose() async {}
}

/// 双模式共享的阅读器 TTS 播控引擎。
///
/// 独立持有语音引擎、分句队列、逐词进度监听、锁屏/蓝牙媒体会话、倍速防抖与睡眠定时，
/// 使模式 A（阅读内跟随高亮）与模式 B（歌词式沉浸听书）无缝切换且零中断音频。
class ReaderTtsPlaybackController extends ChangeNotifier {
  ReaderTtsPlaybackController({
    required ReaderTtsMediaSessionClient mediaSessionClient,
    bool ownsMediaSessionClient = false,
    ReaderTtsEngine? engine,
    double initialSpeed = ReaderTtsSpeedController.defaultSpeed,
    this.onChapterComplete,
    this.onPlaybackActiveChanged,
    this.onSentenceChanged,
    this.onSpeedPersist,
    this.onUnavailable,
  }) : _mediaSessionClient = mediaSessionClient,
       _ownsMediaSessionClient = ownsMediaSessionClient,
       _engine = engine ?? FlutterTtsEngine(),
       _displaySpeed = initialSpeed.clamp(0.5, 2.0) {
    _engine.setCompletionHandler(_handleChunkCompleted);
    _engine.setPauseHandler(_handleEnginePaused);
    _engine.setContinueHandler(_handleEngineContinued);
    _engine.setProgressHandler(_handleWordProgress);
  }

  final ReaderTtsMediaSessionClient _mediaSessionClient;
  final bool _ownsMediaSessionClient;
  final ReaderTtsEngine _engine;

  /// 当前章全部语句播完且未设定「本章末停止」时触发；返回 true 表示已发起下一章切换。
  bool Function()? onChapterComplete;

  /// 播放发声状态变化回调（true = 正在发声）：Android 据此释放音量键翻页拦截。
  ValueChanged<bool>? onPlaybackActiveChanged;

  /// 活跃朗读句切换回调（携带当前句下标）：供模式 A 触发死区跟随滚动或自动翻页。
  ValueChanged<int>? onSentenceChanged;

  /// 倍速变更持久化回调（由外层接驳 `readerTtsSpeedControllerProvider`）。
  Future<void> Function(double speed)? onSpeedPersist;

  /// TTS 底层引擎不可用时的用户提示回调。
  VoidCallback? onUnavailable;

  final ValueNotifier<ReaderTtsHighlightState?> _highlightNotifier =
      ValueNotifier<ReaderTtsHighlightState?>(null);

  /// 精细高亮信号源：句/词变化仅触发目标段落局部重绘，不触发整页 rebuild。
  ValueListenable<ReaderTtsHighlightState?> get highlightListenable =>
      _highlightNotifier;

  ReaderTtsHighlightState? get highlightState => _highlightNotifier.value;

  String _chapterId = '';
  String _rawText = '';
  ReaderTtsMediaMetadata _metadata = const ReaderTtsMediaMetadata(
    itemId: '',
    bookTitle: '',
  );
  bool _chapterLoading = false;
  List<TtsSentenceChunk> _chunks = const <TtsSentenceChunk>[];
  TtsState _state = TtsState.stopped;
  int _chunkIndex = 0;
  double _displaySpeed;
  int _speakEpoch = 0;
  int _activeUtteranceEpoch = -1;
  bool _waitingNextChapter = false;
  bool _iosSharedSessionConfigured = false;
  bool _disposed = false;
  Timer? _speedDebounce;
  Timer? _sleepTicker;
  TtsSleepTimerMode _sleepMode = TtsSleepTimerMode.off;
  DateTime? _sleepDeadline;

  String get chapterId => _chapterId;
  ReaderTtsMediaMetadata get metadata => _metadata;
  bool get chapterLoading => _chapterLoading;
  List<TtsSentenceChunk> get chunks => _chunks;
  bool get hasChunks => _chunks.isNotEmpty;
  TtsState get state => _state;
  bool get isPlaying => _state == TtsState.playing;
  bool get isPaused => _state == TtsState.paused;
  bool get isStopped => _state == TtsState.stopped;
  bool get isActive => _state != TtsState.stopped;
  int get chunkIndex =>
      _chunks.isEmpty ? 0 : _chunkIndex.clamp(0, _chunks.length - 1);
  TtsSentenceChunk? get currentChunk =>
      _chunks.isEmpty ? null : _chunks[chunkIndex];
  double get displaySpeed => _displaySpeed;
  TtsSleepTimerMode get sleepMode => _sleepMode;
  DateTime? get sleepDeadline => _sleepDeadline;
  bool get isUsingNeuralVoice => _engine.isNeuralActive;
  String get activeProvider => _engine.activeProvider;
  String? get activeVoiceLabel => _engine.activeVoiceLabel;
  String? get neuralVoiceOverride => _engine.neuralVoiceOverride;
  List<ReaderTtsProviderOption> get availableProviders =>
      _engine.availableProviders;
  List<ReaderTtsVoiceOption> get availableNeuralVoices =>
      _engine.availableNeuralVoices;

  /// 当底层引擎模式或回退状态变化时主动刷新界面监听者。
  void notifyEngineStatusChanged() => _notifySafe();

  /// 热刷新底层语音引擎配置（管理员修改神经语音配置后立即生效）。
  Future<void> refreshEngineConfig() => _engine.refreshConfig();

  /// 获取当前设备已安装的系统 TTS 音色列表。
  Future<List<ReaderSystemVoiceOption>> listSystemVoices() =>
      _engine.listSystemVoices();

  /// 切换当前读者的个人朗读渠道与音色（播放中立即平滑重播当前句，未播放则记住供下次起播）。
  Future<void> setPreferredVoice(
    String? voiceId, {
    String? provider,
    String? locale,
    bool? forNeural,
  }) async {
    if (_disposed) return;
    await _engine.setPreferredVoice(
      voiceId,
      provider: provider,
      locale: locale,
      forNeural: forNeural,
    );
    if (_disposed) return;
    _notifySafe();
    if (_state == TtsState.playing &&
        _chunks.isNotEmpty &&
        !_waitingNextChapter &&
        !_chapterLoading) {
      final epoch = ++_speakEpoch;
      _activeUtteranceEpoch = -1;
      try {
        await _engine.stop();
        if (_disposed || epoch != _speakEpoch) return;
        if (voiceId == null && !_engine.isNeuralActive) {
          await _applyEngineConfig();
          if (_disposed || epoch != _speakEpoch) return;
        }
        _publishHighlight(clearWord: true);
        await _speakCurrentChunk(expectedEpoch: epoch);
      } on Object catch (e) {
        if (kDebugMode) readerDebugLog('TTS: voice restart failed: $e');
      }
    }
  }

  /// 外部同步持久化的倍速值（例如 Provider 异步加载完成时回灌）。
  void syncExternalSpeed(double speed) {
    final normalized = speed.clamp(0.5, 2.0);
    if ((_displaySpeed - normalized).abs() < 0.001) return;
    _displaySpeed = normalized;
    // build() 阶段同步通知 ListenableBuilder 会触发 setState-during-build 断言，
    // 若处于帧构建回调期则延后至帧末通知。
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => _notifySafe());
      return;
    }
    _notifySafe();
  }

  /// 同步章节正文与元数据；未播放时自动对齐到 [preferredStartCharOffset] 所在句。
  void updateChapter({
    required String chapterId,
    required String rawText,
    required ReaderTtsMediaMetadata metadata,
    required bool chapterLoading,
    List<int>? sourceCharOffsets,
    int? preferredStartCharOffset,
  }) {
    if (_disposed) return;
    final wasLoading = _chapterLoading;
    _chapterLoading = chapterLoading;
    if (chapterLoading) {
      // 下一章正文仍在异步加载：维持缓冲态与系统前台服务存活，等待正文就绪。
      return;
    }

    final chapterChanged = chapterId != _chapterId;
    final textChanged = rawText != _rawText || chapterChanged;
    final metaChanged =
        metadata.itemId != _metadata.itemId ||
        metadata.bookTitle != _metadata.bookTitle ||
        metadata.chapterTitle != _metadata.chapterTitle ||
        metadata.authorName != _metadata.authorName;
    final finishedLoadingForAutoResume = wasLoading && _waitingNextChapter;

    _chapterId = chapterId;
    _rawText = rawText;
    _metadata = metadata;

    if (textChanged || finishedLoadingForAutoResume) {
      _chunks = splitTtsSentences(
        rawText,
        sourceCharOffsets: sourceCharOffsets,
      );
      if (_state == TtsState.playing || _waitingNextChapter) {
        _chunkIndex = 0;
        _waitingNextChapter = false;
        unawaited(_restartForNewText());
      } else if (_state == TtsState.paused) {
        // 暂停态翻章时只停止底层引擎并重置到新章起始句，绝不自动恢复发声。
        _speakEpoch++;
        _activeUtteranceEpoch = -1;
        _waitingNextChapter = false;
        _chunkIndex =
            preferredStartCharOffset != null
                ? findSentenceIndexForCharOffset(
                  _chunks,
                  preferredStartCharOffset,
                )
                : 0;
        _clearHighlight();
        _setStateAndNotify(TtsState.stopped);
        unawaited(_engine.stop());
        unawaited(_mediaSessionClient.deactivate());
      } else {
        _chunkIndex =
            preferredStartCharOffset != null
                ? findSentenceIndexForCharOffset(
                  _chunks,
                  preferredStartCharOffset,
                )
                : 0;
        _clearHighlight();
        _notifySafe();
      }
      return;
    }

    if (metaChanged && _state != TtsState.stopped) {
      unawaited(_syncMediaSession(playing: _state == TtsState.playing));
    }
    if (metaChanged) {
      _notifySafe();
    }
  }

  /// 将停止态游标对齐到当前视口字符偏移（不立即发声，便于打开栏后精准从当前页起读）。
  void alignCursorToCharOffset(int charOffset) {
    if (_disposed || _chunks.isEmpty || _state != TtsState.stopped) return;
    final next = findSentenceIndexForCharOffset(_chunks, charOffset);
    if (next == _chunkIndex) return;
    _chunkIndex = next;
    _notifySafe();
  }

  /// 从指定源字符偏移所在句立即起播（用于「从此处朗读」或打开即从当前页起读）。
  Future<void> startFromCharOffset(int charOffset) async {
    if (_disposed || _chunks.isEmpty) return;
    final target = findSentenceIndexForCharOffset(_chunks, charOffset);
    await seekToSentence(target, autoPlay: true);
  }

  Future<void> play({int? startCharOffset}) async {
    if (_disposed || _chunks.isEmpty || _state == TtsState.playing) return;
    if (_state == TtsState.stopped && startCharOffset != null) {
      _chunkIndex = findSentenceIndexForCharOffset(_chunks, startCharOffset);
    }
    final epoch = ++_speakEpoch;
    _waitingNextChapter = false;
    try {
      _setStateAndNotify(TtsState.playing);
      _publishHighlight(clearWord: true);
      onSentenceChanged?.call(chunkIndex);
      await _syncMediaSession(playing: true, claimFocus: true);
      if (_disposed || epoch != _speakEpoch) return;
      await _applyEngineConfig();
      if (_disposed || epoch != _speakEpoch) return;
      _syncMediaPlaybackState();
      await _speakCurrentChunk(expectedEpoch: epoch);
    } on Object catch (e) {
      if (kDebugMode) readerDebugLog('TTS: play failed: $e');
      if (epoch == _speakEpoch) {
        _reportUnavailable();
      }
    }
  }

  Future<void> pause() async {
    _speakEpoch++;
    _activeUtteranceEpoch = -1;
    _waitingNextChapter = false;
    if (_disposed || _state != TtsState.playing) return;
    try {
      await _engine.stop();
      if (!_disposed) {
        _setStateAndNotify(TtsState.paused);
        _publishHighlight(clearWord: true);
        _syncMediaPlaybackState();
      }
    } on Object catch (e) {
      if (kDebugMode) readerDebugLog('TTS: pause failed: $e');
      _reportUnavailable();
    }
  }

  Future<void> toggle({int? startCharOffset}) async {
    if (_disposed || _chunks.isEmpty) return;
    if (_state == TtsState.playing) {
      await pause();
    } else {
      await play(startCharOffset: startCharOffset);
    }
  }

  Future<void> stop() async {
    _speedDebounce?.cancel();
    _speedDebounce = null;
    _speakEpoch++;
    _activeUtteranceEpoch = -1;
    _waitingNextChapter = false;
    try {
      await _engine.stop();
      if (!_disposed) {
        _clearHighlight();
        _setStateAndNotify(TtsState.stopped);
      }
    } on Object catch (e) {
      if (kDebugMode) readerDebugLog('TTS: stop failed: $e');
    } finally {
      await _mediaSessionClient.deactivate();
    }
  }

  /// 跳转到指定句下标；[autoPlay] 为 true 时直接起播，否则维持当前播放/暂停态。
  Future<void> seekToSentence(int index, {bool autoPlay = true}) async {
    if (_disposed || _chunks.isEmpty) return;
    final clamped = index.clamp(0, _chunks.length - 1);
    final shouldSpeak = autoPlay || _state == TtsState.playing;
    _chunkIndex = clamped;
    _waitingNextChapter = false;

    if (!shouldSpeak) {
      if (_state == TtsState.paused) {
        _publishHighlight(clearWord: true);
        _syncMediaPlaybackState();
      }
      onSentenceChanged?.call(clamped);
      _notifySafe();
      return;
    }

    final epoch = ++_speakEpoch;
    _activeUtteranceEpoch = -1;
    try {
      final wasPlaying = _state == TtsState.playing;
      final hadPendingSpeed = _speedDebounce?.isActive ?? false;
      _speedDebounce?.cancel();
      _speedDebounce = null;
      await _engine.stop();
      if (_disposed || epoch != _speakEpoch) return;
      _setStateAndNotify(TtsState.playing);
      _publishHighlight(clearWord: true);
      onSentenceChanged?.call(clamped);
      if (!wasPlaying) {
        await _syncMediaSession(playing: true, claimFocus: true);
        if (_disposed || epoch != _speakEpoch) return;
        await _applyEngineConfig();
        if (_disposed || epoch != _speakEpoch) return;
      } else if (hadPendingSpeed) {
        await _applyEngineConfig(_displaySpeed);
        if (_disposed || epoch != _speakEpoch) return;
      }
      _syncMediaPlaybackState();
      await _speakCurrentChunk(expectedEpoch: epoch);
    } on Object catch (e) {
      if (kDebugMode) readerDebugLog('TTS: seek sentence failed: $e');
      if (epoch == _speakEpoch) {
        _reportUnavailable();
      }
    }
  }

  Future<void> stepSentence(int delta) async {
    if (_disposed || _chunks.isEmpty) return;
    final next = (_chunkIndex + delta).clamp(0, _chunks.length - 1);
    if (next == _chunkIndex && _state != TtsState.playing) return;
    await seekToSentence(next, autoPlay: _state == TtsState.playing);
  }

  Future<void> setSpeed(double value) async {
    if (_disposed) return;
    final clamped = value.clamp(0.5, 2.0);
    _displaySpeed = clamped;
    _notifySafe();
    if (onSpeedPersist != null) {
      await onSpeedPersist!(clamped);
    }
    if (_disposed) return;
    _syncMediaPlaybackState(explicitSpeed: clamped);
    if (_state == TtsState.playing) {
      // 防抖后重启当前句，让新倍速在 Android/Windows/Web 均即时生效而非等到下一章。
      _speedDebounce?.cancel();
      _speedDebounce = Timer(const Duration(milliseconds: 180), () {
        if (_disposed || _state != TtsState.playing) return;
        unawaited(() async {
          final epoch = ++_speakEpoch;
          _activeUtteranceEpoch = -1;
          try {
            await _engine.stop();
            if (_disposed || epoch != _speakEpoch) return;
            await _applyEngineConfig(clamped);
            if (_disposed || epoch != _speakEpoch) return;
            _publishHighlight(clearWord: true);
            await _speakCurrentChunk(expectedEpoch: epoch);
          } on Object catch (e) {
            if (kDebugMode) readerDebugLog('TTS: speed restart failed: $e');
          }
        }());
      });
    }
  }

  void cycleSleepTimer() {
    if (_disposed) return;
    final modes = TtsSleepTimerMode.values;
    final next = modes[(modes.indexOf(_sleepMode) + 1) % modes.length];
    _sleepTicker?.cancel();
    _sleepTicker = null;
    _sleepMode = next;
    _sleepDeadline = switch (next) {
      TtsSleepTimerMode.minutes15 => DateTime.now().add(
        const Duration(minutes: 15),
      ),
      TtsSleepTimerMode.minutes30 => DateTime.now().add(
        const Duration(minutes: 30),
      ),
      _ => null,
    };
    if (_sleepDeadline != null) {
      _sleepTicker = Timer.periodic(const Duration(seconds: 20), (_) {
        if (_disposed) return;
        if (_sleepDeadline != null &&
            !DateTime.now().isBefore(_sleepDeadline!)) {
          _clearSleepTimer();
          unawaited(stop());
        } else {
          _notifySafe();
        }
      });
    }
    _notifySafe();
  }

  String sleepLabel({required bool isZh}) {
    final deadline = _sleepDeadline;
    if (deadline != null) {
      final mins = math.max(
        1,
        deadline.difference(DateTime.now()).inMinutes + 1,
      );
      return '${mins}m';
    }
    return switch (_sleepMode) {
      TtsSleepTimerMode.off => isZh ? '定时' : 'Timer',
      TtsSleepTimerMode.endOfChapter => isZh ? '本章末' : 'Ch end',
      TtsSleepTimerMode.minutes15 => '15m',
      TtsSleepTimerMode.minutes30 => '30m',
    };
  }

  // ── 内部回调与状态流转 ──

  void _handleEnginePaused() {
    if (_disposed) return;
    _setStateAndNotify(TtsState.paused);
    _publishHighlight(clearWord: true);
    _syncMediaPlaybackState();
  }

  void _handleEngineContinued() {
    if (_disposed) return;
    _setStateAndNotify(TtsState.playing);
    _publishHighlight(clearWord: true);
    _syncMediaPlaybackState();
  }

  void _handleWordProgress(String text, int start, int end, String word) {
    if (_disposed ||
        _state != TtsState.playing ||
        _activeUtteranceEpoch != _speakEpoch ||
        _chunks.isEmpty) {
      return;
    }
    final chunk = currentChunk;
    if (chunk == null) return;
    final resolved = chunk.resolveWordSourceRange(start, end);
    if (resolved == null) return;
    final localStart = start.clamp(0, chunk.text.length);
    final localEnd = end.clamp(0, chunk.text.length);
    if (localEnd <= localStart) return;
    // 仅更新专用 highlightNotifier，避免逐词回调触发全树 ChangeNotifier 重建。
    _highlightNotifier.value = ReaderTtsHighlightState(
      chapterId: _chapterId,
      sentenceIndex: chunkIndex,
      sentenceStart: chunk.startOffset,
      sentenceEnd: chunk.endOffset,
      isPlaying: true,
      wordStart: resolved.start,
      wordEnd: resolved.end,
      localWordStart: localStart,
      localWordEnd: localEnd,
    );
  }

  void _handleChunkCompleted() {
    if (_disposed ||
        _state != TtsState.playing ||
        _activeUtteranceEpoch != _speakEpoch) {
      return;
    }
    if (_sleepDeadline != null && !DateTime.now().isBefore(_sleepDeadline!)) {
      _clearSleepTimer();
      unawaited(stop());
      return;
    }
    if (_chunkIndex + 1 < _chunks.length) {
      _chunkIndex++;
      _publishHighlight(clearWord: true);
      _syncMediaPlaybackState();
      onSentenceChanged?.call(_chunkIndex);
      _notifySafe();
      unawaited(_speakCurrentChunk());
      return;
    }
    // 本章所有语句播完：若设定「本章末停止」则停住，否则回调自动切至下一章续读。
    if (_sleepMode == TtsSleepTimerMode.endOfChapter) {
      _clearSleepTimer();
      _clearHighlight();
      _setStateAndNotify(TtsState.stopped);
      unawaited(_mediaSessionClient.deactivate());
      return;
    }
    final advanced = onChapterComplete?.call() ?? false;
    if (advanced) {
      // 章间过渡保持 playing=true + buffering，避免 Android 12+ 息屏下撤掉前台服务后无法重启。
      _waitingNextChapter = true;
      _activeUtteranceEpoch = -1;
      _syncMediaPlaybackState(processingState: AudioProcessingState.buffering);
      _notifySafe();
      return;
    }
    _waitingNextChapter = false;
    _chunkIndex = 0;
    _clearHighlight();
    _setStateAndNotify(TtsState.stopped);
    unawaited(_mediaSessionClient.deactivate());
  }

  Future<void> _restartForNewText() async {
    final epoch = ++_speakEpoch;
    _activeUtteranceEpoch = -1;
    try {
      await _engine.stop();
      if (_disposed || epoch != _speakEpoch) return;
      if (_chunks.isEmpty) {
        _waitingNextChapter = false;
        _clearHighlight();
        _setStateAndNotify(TtsState.stopped);
        await _mediaSessionClient.deactivate();
        return;
      }
      _chunkIndex = 0;
      await _applyEngineConfig();
      if (_disposed || epoch != _speakEpoch) return;
      _setStateAndNotify(TtsState.playing);
      _publishHighlight(clearWord: true);
      onSentenceChanged?.call(0);
      await _syncMediaSession(playing: true, claimFocus: true);
      if (_disposed || epoch != _speakEpoch) return;
      await _speakCurrentChunk(expectedEpoch: epoch);
    } on Object catch (e) {
      if (kDebugMode) readerDebugLog('TTS: restart failed: $e');
      if (epoch == _speakEpoch) {
        _reportUnavailable();
      }
    }
  }

  Future<void> _applyEngineConfig([double? explicitDisplayRate]) async {
    if (!_iosSharedSessionConfigured &&
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.iOS) {
      _iosSharedSessionConfigured = true;
      try {
        await _engine.setSharedInstance(true);
      } on Object catch (error) {
        if (kDebugMode) {
          readerDebugLog('TTS: iOS shared session setup failed: $error');
        }
      }
      if (_disposed) return;
    }
    final displayRate = explicitDisplayRate ?? _displaySpeed;
    await _engine.setSpeechRate(displayRate);
    if (_disposed) return;
    await _engine.setLanguage(_detectLanguage(_rawText));
  }

  Future<void> _speakCurrentChunk({int? expectedEpoch}) async {
    if (_chunks.isEmpty || _disposed) return;
    final index = _chunkIndex.clamp(0, _chunks.length - 1);
    _chunkIndex = index;
    final epoch = expectedEpoch ?? ++_speakEpoch;
    _activeUtteranceEpoch = epoch;
    // 先触发当前句合成（同步置位 _speakingFetchActive），再排队预合成接下来 2 句，
    // 防止单槽本地 TTS 侧车在当前句发出前被预合成请求抢占导致 503 降级冷却。
    final upcoming = <String>[
      if (index + 1 < _chunks.length) _chunks[index + 1].text,
      if (index + 2 < _chunks.length) _chunks[index + 2].text,
    ];
    try {
      final speakFuture = _engine.speak(_chunks[index].text);
      if (upcoming.isNotEmpty) {
        _engine.prefetchUpcoming(upcoming);
      }
      await speakFuture;
    } on Object catch (e) {
      if (kDebugMode) readerDebugLog('TTS: speak chunk failed: $e');
      if (epoch == _speakEpoch) {
        _reportUnavailable();
      }
    }
  }

  String _detectLanguage(String text) {
    if (RegExp(r'[\u3040-\u30FF]').hasMatch(text)) return 'ja-JP';
    if (RegExp(r'[\u4E00-\u9FFF]').hasMatch(text)) return 'zh-CN';
    return 'en-US';
  }

  ReaderTtsMediaCallbacks _mediaCallbacks() => ReaderTtsMediaCallbacks(
    onPlay: play,
    onPause: pause,
    onStop: stop,
    onNextSentence: () => stepSentence(1),
    onPreviousSentence: () => stepSentence(-1),
    onPlayPauseToggle: toggle,
  );

  Future<void> _syncMediaSession({
    required bool playing,
    bool claimFocus = false,
  }) async {
    await _mediaSessionClient.syncSession(
      metadata: _metadata,
      playing: playing,
      speed: _displaySpeed,
      sentenceIndex: chunkIndex,
      totalSentences: _chunks.length,
      callbacks: _mediaCallbacks(),
      claimFocus: claimFocus,
    );
  }

  void _syncMediaPlaybackState({
    double? explicitSpeed,
    AudioProcessingState processingState = AudioProcessingState.ready,
  }) {
    _mediaSessionClient.syncPlaybackState(
      playing: _state == TtsState.playing || _waitingNextChapter,
      speed: explicitSpeed ?? _displaySpeed,
      sentenceIndex: chunkIndex,
      totalSentences: _chunks.length,
      processingState: processingState,
    );
  }

  void _publishHighlight({bool clearWord = false}) {
    final chunk = currentChunk;
    if (chunk == null || _state == TtsState.stopped) {
      _highlightNotifier.value = null;
      return;
    }
    final prev = _highlightNotifier.value;
    _highlightNotifier.value = ReaderTtsHighlightState(
      chapterId: _chapterId,
      sentenceIndex: chunkIndex,
      sentenceStart: chunk.startOffset,
      sentenceEnd: chunk.endOffset,
      isPlaying: _state == TtsState.playing,
      wordStart: clearWord ? null : prev?.wordStart,
      wordEnd: clearWord ? null : prev?.wordEnd,
      localWordStart: clearWord ? null : prev?.localWordStart,
      localWordEnd: clearWord ? null : prev?.localWordEnd,
    );
  }

  void _clearHighlight() {
    if (_highlightNotifier.value != null) {
      _highlightNotifier.value = null;
    }
  }

  void _setStateAndNotify(TtsState next) {
    final wasPlaying = _state == TtsState.playing;
    final isNowPlaying = next == TtsState.playing;
    _state = next;
    _notifySafe();
    if (wasPlaying != isNowPlaying) {
      onPlaybackActiveChanged?.call(isNowPlaying);
    }
  }

  void _clearSleepTimer() {
    _sleepTicker?.cancel();
    _sleepTicker = null;
    _sleepDeadline = null;
    _sleepMode = TtsSleepTimerMode.off;
    _notifySafe();
  }

  void _reportUnavailable() {
    if (_disposed) return;
    _clearHighlight();
    if (_state != TtsState.stopped) {
      _setStateAndNotify(TtsState.stopped);
    }
    unawaited(_mediaSessionClient.deactivate());
    onUnavailable?.call();
  }

  void _notifySafe() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _speedDebounce?.cancel();
    _sleepTicker?.cancel();
    if (_state == TtsState.playing) {
      onPlaybackActiveChanged?.call(false);
    }
    _engine.setCompletionHandler(() {});
    _engine.setPauseHandler(() {});
    _engine.setContinueHandler(() {});
    _engine.setProgressHandler((_, _, _, _) {});
    unawaited(_engine.stop());
    unawaited(_engine.dispose());
    _highlightNotifier.dispose();
    if (_ownsMediaSessionClient) {
      unawaited(_mediaSessionClient.dispose());
    } else {
      unawaited(_mediaSessionClient.deactivate());
    }
    super.dispose();
  }
}
