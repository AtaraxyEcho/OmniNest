import 'dart:async' show Timer, unawaited;
import 'dart:math' as math;

import 'package:audio_service/audio_service.dart' show AudioProcessingState;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kDebugMode, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/widgets/app_slider.dart';
import 'package:omninest/features/reader/application/reader_tts_media_session.dart';
import 'package:omninest/features/reader/application/reader_tts_speed_controller.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_snack_bar.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';
import 'package:omninest/features/reader/reader_debug_log.dart';

/// 单条可朗读语句切片：保留在章节纯文本内的字符起止偏移，规避 Android 4000 字上限与 Web 15s 截断。
class TtsSentenceChunk {
  const TtsSentenceChunk({
    required this.text,
    required this.startOffset,
    required this.endOffset,
  });

  final String text;
  final int startOffset;
  final int endOffset;
}

/// 定时停止档位。
enum TtsSleepTimerMode { off, minutes15, minutes30, endOfChapter }

final RegExp _sentenceTerminatorPattern = RegExp(
  r'(?:[。！？!?;；\n]+|\.(?=\s|$))',
);
final RegExp _softSplitPattern = RegExp(r'[，,、：\s]+');

/// 将整章纯文本按句切分为长度受控的朗读队列（单条不超过 [maxChunkChars] 字符）。
List<TtsSentenceChunk> splitTtsSentences(
  String text, {
  int maxChunkChars = 480,
}) {
  if (text.trim().isEmpty) {
    return const <TtsSentenceChunk>[];
  }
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
      chunks.add(
        TtsSentenceChunk(
          text: text.substring(s, e),
          startOffset: s,
          endOffset: e,
        ),
      );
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

/// 阅读器分句式 TTS 语音朗读控制栏。
///
/// 支持按句切分防截断、上一句/下一句跳转、实时变速即时重播当前句、
/// 定时停止（15/30 分钟或本章末）与章末自动续读下一章。
class ReaderTtsControls extends ConsumerStatefulWidget {
  const ReaderTtsControls({
    required this.text,
    this.itemId,
    this.bookTitle,
    this.chapterTitle,
    this.authorName,
    this.chapterLoading = false,
    this.settings,
    this.onChapterComplete,
    this.onPlaybackActiveChanged,
    this.onClose,
    this.mediaSessionClient,
    super.key,
  });

  final String text;
  final String? itemId;
  final String? bookTitle;
  final String? chapterTitle;
  final String? authorName;

  /// 章节正文正在异步加载时为 true：保持朗读组件与系统前台服务存活，等待新章正文就绪后无缝续读。
  final bool chapterLoading;
  final ReaderViewSettings? settings;

  /// 当前章全部语句朗读完成且未设置「本章末停止」时触发；返回 true 表示已发起下一章切换，false 表示已到末章。
  final bool Function()? onChapterComplete;

  /// 播放状态变化回调（true = 正在发声）：Android 据此释放音量键翻页拦截以调节朗读音量。
  final ValueChanged<bool>? onPlaybackActiveChanged;

  /// 收起朗读条回调。
  final VoidCallback? onClose;

  /// 可选外部注入的系统媒体会话客户端（用于测试隔离）。
  final ReaderTtsMediaSessionClient? mediaSessionClient;

  @override
  ConsumerState<ReaderTtsControls> createState() => _ReaderTtsControlsState();
}

class _ReaderTtsControlsState extends ConsumerState<ReaderTtsControls> {
  final FlutterTts _tts = FlutterTts();
  late final ReaderTtsMediaSessionClient _mediaSessionClient;
  late final bool _ownsMediaSessionClient;
  TtsState _state = TtsState.stopped;
  late List<TtsSentenceChunk> _chunks = splitTtsSentences(widget.text);
  int _chunkIndex = 0;

  /// 单调递增语音会话代次：防止切句/变速/切章/异步重入时旧引擎回调错把新句推进两格。
  int _speakEpoch = 0;

  /// 当前正在由底层 TTS 引擎播报的语句代次，完成回调仅匹配最新代次才允许推进。
  int _activeUtteranceEpoch = -1;
  bool _waitingNextChapter = false;
  bool _iosSharedSessionConfigured = false;
  Timer? _speedDebounce;
  Timer? _sleepTicker;
  TtsSleepTimerMode _sleepMode = TtsSleepTimerMode.off;
  DateTime? _sleepDeadline;

  @override
  void initState() {
    super.initState();
    _ownsMediaSessionClient = widget.mediaSessionClient == null;
    _mediaSessionClient =
        widget.mediaSessionClient ??
        ReaderTtsMediaSessionClient(
          artResolver: ref.read(readerTtsCoverArtResolverProvider),
        );
    _tts.setCompletionHandler(_handleChunkCompleted);
    _tts.setPauseHandler(() {
      if (!mounted) return;
      _setStateAndNotify(TtsState.paused);
      _syncMediaPlaybackState();
    });
    _tts.setContinueHandler(() {
      if (!mounted) return;
      _setStateAndNotify(TtsState.playing);
      _syncMediaPlaybackState();
    });
  }

  ReaderTtsMediaMetadata _currentMetadata() => ReaderTtsMediaMetadata(
    itemId: widget.itemId ?? '',
    bookTitle: widget.bookTitle ?? '',
    chapterTitle: widget.chapterTitle,
    authorName: widget.authorName,
  );

  ReaderTtsMediaCallbacks _mediaCallbacks() => ReaderTtsMediaCallbacks(
    onPlay: _play,
    onPause: _pause,
    onStop: _stop,
    onNextSentence: () => _stepSentence(1),
    onPreviousSentence: () => _stepSentence(-1),
    onPlayPauseToggle: _toggle,
  );

  double _currentDisplaySpeed() =>
      ref.read(readerTtsSpeedControllerProvider).value ??
      ReaderTtsSpeedController.defaultSpeed;

  Future<void> _syncMediaSession({
    required bool playing,
    bool claimFocus = false,
  }) async {
    await _mediaSessionClient.syncSession(
      metadata: _currentMetadata(),
      playing: playing,
      speed: _currentDisplaySpeed(),
      sentenceIndex: _chunkIndex,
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
      speed: explicitSpeed ?? _currentDisplaySpeed(),
      sentenceIndex: _chunkIndex,
      totalSentences: _chunks.length,
      processingState: processingState,
    );
  }

  void _setStateAndNotify(TtsState next) {
    final wasPlaying = _state == TtsState.playing;
    final isPlaying = next == TtsState.playing;
    if (mounted) {
      setState(() => _state = next);
    } else {
      _state = next;
    }
    if (wasPlaying != isPlaying) {
      widget.onPlaybackActiveChanged?.call(isPlaying);
    }
  }

  @override
  void didUpdateWidget(covariant ReaderTtsControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.chapterLoading) {
      // 下一章正文仍在异步加载：维持缓冲态与前台服务不断开，等正文就绪再重启朗读。
      return;
    }
    final textChanged = widget.text != oldWidget.text;
    final finishedLoadingForAutoResume =
        oldWidget.chapterLoading && _waitingNextChapter;
    final metaChanged =
        widget.itemId != oldWidget.itemId ||
        widget.bookTitle != oldWidget.bookTitle ||
        widget.chapterTitle != oldWidget.chapterTitle ||
        widget.authorName != oldWidget.authorName;
    if (textChanged || finishedLoadingForAutoResume) {
      _chunks = splitTtsSentences(widget.text);
      _chunkIndex = 0;
      if (_state != TtsState.stopped || _waitingNextChapter) {
        _waitingNextChapter = false;
        unawaited(_restartForNewText());
      }
    } else if (metaChanged && _state != TtsState.stopped) {
      unawaited(_syncMediaSession(playing: _state == TtsState.playing));
    }
  }

  void _handleChunkCompleted() {
    if (!mounted ||
        _state != TtsState.playing ||
        _activeUtteranceEpoch != _speakEpoch) {
      return;
    }
    if (_sleepDeadline != null && !DateTime.now().isBefore(_sleepDeadline!)) {
      _clearSleepTimer();
      unawaited(_stop());
      return;
    }
    if (_chunkIndex + 1 < _chunks.length) {
      setState(() => _chunkIndex++);
      _syncMediaPlaybackState();
      unawaited(_speakCurrentChunk());
      return;
    }
    // 本章所有语句播完：若设定「本章末停止」则停住，否则回调自动切至下一章续读。
    if (_sleepMode == TtsSleepTimerMode.endOfChapter) {
      _clearSleepTimer();
      _setStateAndNotify(TtsState.stopped);
      unawaited(_mediaSessionClient.deactivate());
      return;
    }
    final advanced = widget.onChapterComplete?.call() ?? false;
    if (advanced) {
      // 章间过渡保持 playing=true + buffering，避免 Android 12+ 息屏下撤掉前台服务后无法重启。
      _waitingNextChapter = true;
      _activeUtteranceEpoch = -1;
      _syncMediaPlaybackState(processingState: AudioProcessingState.buffering);
      return;
    }
    _waitingNextChapter = false;
    _chunkIndex = 0;
    _setStateAndNotify(TtsState.stopped);
    unawaited(_mediaSessionClient.deactivate());
  }

  Future<void> _restartForNewText() async {
    final epoch = ++_speakEpoch;
    _activeUtteranceEpoch = -1;
    try {
      await _tts.stop();
      if (!mounted || epoch != _speakEpoch) return;
      if (_chunks.isEmpty) {
        _waitingNextChapter = false;
        _setStateAndNotify(TtsState.stopped);
        await _mediaSessionClient.deactivate();
        return;
      }
      _chunkIndex = 0;
      await _applyEngineConfig();
      if (!mounted || epoch != _speakEpoch) return;
      _setStateAndNotify(TtsState.playing);
      await _syncMediaSession(playing: true, claimFocus: true);
      if (!mounted || epoch != _speakEpoch) return;
      await _speakCurrentChunk(expectedEpoch: epoch);
    } on Exception catch (e) {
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
        await _tts.setSharedInstance(true);
      } on Object catch (error) {
        if (kDebugMode) {
          readerDebugLog('TTS: iOS shared session setup failed: $error');
        }
      }
      if (!mounted) return;
    }
    final displayRate =
        explicitDisplayRate ??
        ref.read(readerTtsSpeedControllerProvider).value ??
        ReaderTtsSpeedController.defaultSpeed;
    await _tts.setSpeechRate(normalizeTtsSpeechRate(displayRate));
    if (!mounted) return;
    await _tts.setLanguage(_detectLanguage(widget.text));
  }

  Future<void> _speakCurrentChunk({int? expectedEpoch}) async {
    if (_chunks.isEmpty) return;
    final index = _chunkIndex.clamp(0, _chunks.length - 1);
    _chunkIndex = index;
    final epoch = expectedEpoch ?? ++_speakEpoch;
    _activeUtteranceEpoch = epoch;
    try {
      final chunk = _chunks[index];
      await _tts.speak(chunk.text);
      if (!mounted || epoch != _speakEpoch) return;
    } on Exception catch (e) {
      if (kDebugMode) readerDebugLog('TTS: speak chunk failed: $e');
      if (epoch == _speakEpoch) {
        _reportUnavailable();
      }
    }
  }

  /// 根据文本内容自动检测语言，中文返回 zh-CN，日文返回 ja-JP，其他返回 en-US。
  String _detectLanguage(String text) {
    if (RegExp(r'[\u3040-\u30FF]').hasMatch(text)) return 'ja-JP';
    if (RegExp(r'[\u4E00-\u9FFF]').hasMatch(text)) return 'zh-CN';
    return 'en-US';
  }

  Future<void> _play() async {
    if (!mounted || _chunks.isEmpty || _state == TtsState.playing) return;
    final epoch = ++_speakEpoch;
    _waitingNextChapter = false;
    try {
      _setStateAndNotify(TtsState.playing);
      await _syncMediaSession(playing: true, claimFocus: true);
      if (!mounted || epoch != _speakEpoch) return;
      await _applyEngineConfig();
      if (!mounted || epoch != _speakEpoch) return;
      _syncMediaPlaybackState();
      await _speakCurrentChunk(expectedEpoch: epoch);
    } on Exception catch (e) {
      if (kDebugMode) readerDebugLog('TTS: play failed: $e');
      if (epoch == _speakEpoch) {
        _reportUnavailable();
      }
    }
  }

  Future<void> _pause() async {
    _speakEpoch++;
    _activeUtteranceEpoch = -1;
    _waitingNextChapter = false;
    if (!mounted || _state != TtsState.playing) return;
    try {
      await _tts.stop();
      if (mounted) {
        _setStateAndNotify(TtsState.paused);
        _syncMediaPlaybackState();
      }
    } on Exception catch (e) {
      if (kDebugMode) readerDebugLog('TTS: pause failed: $e');
      _reportUnavailable();
    }
  }

  Future<void> _toggle() async {
    if (!mounted || _chunks.isEmpty) return;
    if (_state == TtsState.playing) {
      await _pause();
    } else {
      await _play();
    }
  }

  Future<void> _stepSentence(int delta) async {
    if (!mounted || _chunks.isEmpty) return;
    final next = (_chunkIndex + delta).clamp(0, _chunks.length - 1);
    if (next == _chunkIndex && _state != TtsState.playing) return;
    setState(() => _chunkIndex = next);
    _syncMediaPlaybackState();
    if (_state == TtsState.playing) {
      final epoch = ++_speakEpoch;
      _activeUtteranceEpoch = -1;
      try {
        await _tts.stop();
        if (!mounted || epoch != _speakEpoch) return;
        await _speakCurrentChunk(expectedEpoch: epoch);
      } on Exception catch (e) {
        if (kDebugMode) readerDebugLog('TTS: step sentence failed: $e');
        if (epoch == _speakEpoch) {
          _reportUnavailable();
        }
      }
    }
  }

  void _cycleSleepTimer() {
    final modes = TtsSleepTimerMode.values;
    final next = modes[(modes.indexOf(_sleepMode) + 1) % modes.length];
    _sleepTicker?.cancel();
    _sleepTicker = null;
    setState(() {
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
    });
    if (_sleepDeadline != null) {
      _sleepTicker = Timer.periodic(const Duration(seconds: 20), (_) {
        if (!mounted) return;
        if (_sleepDeadline != null &&
            !DateTime.now().isBefore(_sleepDeadline!)) {
          _clearSleepTimer();
          unawaited(_stop());
        } else {
          setState(() {});
        }
      });
    }
  }

  void _clearSleepTimer() {
    _sleepTicker?.cancel();
    _sleepTicker = null;
    _sleepDeadline = null;
    if (mounted) {
      setState(() => _sleepMode = TtsSleepTimerMode.off);
    } else {
      _sleepMode = TtsSleepTimerMode.off;
    }
  }

  String _sleepLabel(bool isZh) {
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

  /// TTS 不可用时恢复按钮态并给出可理解提示（禁止透出原始异常）。
  void _reportUnavailable() {
    if (!mounted) {
      return;
    }
    if (_state != TtsState.stopped) {
      _setStateAndNotify(TtsState.stopped);
    }
    unawaited(_mediaSessionClient.deactivate());
    showReaderSnackBar(
      context,
      AppLocalizations.of(context).readerTtsUnavailable,
    );
  }

  Future<void> _stop() async {
    _speakEpoch++;
    _waitingNextChapter = false;
    try {
      await _tts.stop();
      if (mounted) {
        _chunkIndex = 0;
        _setStateAndNotify(TtsState.stopped);
      }
    } on Exception catch (e) {
      if (kDebugMode) readerDebugLog('TTS: stop failed: $e');
    } finally {
      await _mediaSessionClient.deactivate();
    }
  }

  Future<void> _onSpeedChanged(double v) async {
    if (!mounted) return;
    await ref.read(readerTtsSpeedControllerProvider.notifier).setSpeed(v);
    if (!mounted) return;
    _syncMediaPlaybackState(explicitSpeed: v);
    if (_state == TtsState.playing) {
      // 防抖后重启当前句，让新倍速在 Android/Windows/Web 均即时生效而非等到下一章。
      _speedDebounce?.cancel();
      _speedDebounce = Timer(const Duration(milliseconds: 180), () {
        if (!mounted || _state != TtsState.playing) return;
        unawaited(() async {
          final epoch = ++_speakEpoch;
          _activeUtteranceEpoch = -1;
          try {
            await _tts.stop();
            if (!mounted || epoch != _speakEpoch) return;
            await _applyEngineConfig(v);
            if (!mounted || epoch != _speakEpoch) return;
            await _speakCurrentChunk(expectedEpoch: epoch);
          } on Exception catch (e) {
            if (kDebugMode) readerDebugLog('TTS: speed restart failed: $e');
          }
        }());
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final settings = widget.settings;
    final scheme = Theme.of(context).colorScheme;
    final surface =
        settings?.controlSurfaceColor ??
        scheme.surfaceContainerHighest.withValues(alpha: 0.94);
    final fg = settings?.onSurfaceColor ?? scheme.onSurface;
    final muted = settings?.onSurfaceVariantColor ?? scheme.onSurfaceVariant;
    final accent = settings?.accentColor ?? scheme.primary;
    final line =
        settings?.lineColor ?? scheme.outlineVariant.withValues(alpha: 0.25);

    final speed =
        ref.watch(readerTtsSpeedControllerProvider).value ??
        ReaderTtsSpeedController.defaultSpeed;
    final hasChunks = _chunks.isNotEmpty;
    final displayIndex =
        hasChunks ? (_chunkIndex.clamp(0, _chunks.length - 1) + 1) : 0;

    return Material(
      color: surface,
      elevation: 6,
      child: DecoratedBox(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: line))),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.skip_previous_rounded, size: 20, color: fg),
                tooltip: l10n.readerPreviousPage,
                onPressed:
                    hasChunks && _chunkIndex > 0
                        ? () => unawaited(_stepSentence(-1))
                        : null,
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  _state == TtsState.playing
                      ? Icons.pause_circle_filled_rounded
                      : Icons.play_circle_filled_rounded,
                  size: 28,
                  color: hasChunks ? accent : muted,
                ),
                tooltip:
                    _state == TtsState.playing
                        ? l10n.readerTtsPause
                        : l10n.readerTtsPlay,
                onPressed: hasChunks ? _toggle : null,
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.skip_next_rounded, size: 20, color: fg),
                tooltip: l10n.readerNextPage,
                onPressed:
                    hasChunks && _chunkIndex + 1 < _chunks.length
                        ? () => unawaited(_stepSentence(1))
                        : null,
              ),
              if (_state != TtsState.stopped)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.stop_rounded, size: 20, color: muted),
                  tooltip: l10n.readerTtsStop,
                  onPressed: _stop,
                ),
              const SizedBox(width: 4),
              if (hasChunks)
                Text(
                  '$displayIndex/${_chunks.length}',
                  style: TextStyle(
                    color: muted,
                    fontSize: AppTypography.labelMicro,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              const SizedBox(width: 6),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: accent,
                    inactiveTrackColor: fg.withValues(alpha: 0.16),
                    thumbColor: accent,
                    overlayColor: accent.withValues(alpha: 0.14),
                    trackHeight: 3,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 6,
                    ),
                  ),
                  child: AppSlider(
                    value: speed,
                    min: 0.5,
                    max: 2.0,
                    divisions: 6,
                    label: '${speed.toStringAsFixed(1)}x',
                    onChanged: _onSpeedChanged,
                  ),
                ),
              ),
              Text(
                '${speed.toStringAsFixed(1)}x',
                style: TextStyle(
                  color: fg,
                  fontSize: AppTypography.labelSmall,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: _cycleSleepTimer,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color:
                        _sleepMode == TtsSleepTimerMode.off
                            ? Colors.transparent
                            : accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color:
                          _sleepMode == TtsSleepTimerMode.off
                              ? line
                              : accent.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.timer_outlined,
                        size: 13,
                        color:
                            _sleepMode == TtsSleepTimerMode.off
                                ? muted
                                : accent,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        _sleepLabel(isZh),
                        style: TextStyle(
                          color:
                              _sleepMode == TtsSleepTimerMode.off
                                  ? muted
                                  : accent,
                          fontSize: AppTypography.labelMicro,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (widget.onClose != null) ...[
                const SizedBox(width: 2),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.close_rounded, size: 18, color: muted),
                  tooltip: l10n.coreClose,
                  onPressed: () {
                    unawaited(_stop());
                    widget.onClose!.call();
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _speedDebounce?.cancel();
    _sleepTicker?.cancel();
    if (_state == TtsState.playing) {
      widget.onPlaybackActiveChanged?.call(false);
    }
    _tts.setCompletionHandler(() {});
    _tts.setPauseHandler(() {});
    _tts.setContinueHandler(() {});
    unawaited(_tts.stop());
    if (_ownsMediaSessionClient) {
      unawaited(_mediaSessionClient.dispose());
    } else {
      unawaited(_mediaSessionClient.deactivate());
    }
    super.dispose();
  }
}

enum TtsState { playing, paused, stopped }
