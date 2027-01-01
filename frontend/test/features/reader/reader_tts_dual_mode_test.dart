import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/core/media/omni_media_session.dart';
import 'package:omninest/features/reader/application/reader_neural_tts_engine.dart';
import 'package:omninest/features/reader/application/reader_tts_clip_player.dart';
import 'package:omninest/features/reader/application/reader_tts_media_session.dart';
import 'package:omninest/features/reader/domain/reader_tts_config.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_inline_highlight_layer.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_tts_controls.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_tts_immersive_view.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';

class _FakeTtsEngine implements ReaderTtsEngine {
  VoidCallback? _onComplete;
  VoidCallback? _onPause;
  VoidCallback? _onContinue;
  void Function(String text, int start, int end, String word)? _onProgress;

  final List<String> spoken = <String>[];
  final List<List<String>> prefetched = <List<String>>[];
  int stopCalls = 0;
  double? lastSpeechRate;
  String? lastLanguage;

  @override
  bool get isNeuralActive => false;

  @override
  String get activeProvider => 'system';

  @override
  String? get activeVoiceLabel => null;

  @override
  String? get neuralVoiceOverride => null;

  @override
  List<ReaderTtsProviderOption> get availableProviders =>
      const <ReaderTtsProviderOption>[];

  @override
  List<ReaderTtsVoiceOption> get availableNeuralVoices =>
      const <ReaderTtsVoiceOption>[];

  @override
  Future<void> setPreferredVoice(
    String? voiceId, {
    String? provider,
    String? locale,
    bool? forNeural,
  }) async {}

  @override
  Future<List<ReaderSystemVoiceOption>> listSystemVoices() async =>
      const <ReaderSystemVoiceOption>[];

  @override
  void setCompletionHandler(VoidCallback handler) => _onComplete = handler;

  @override
  void setPauseHandler(VoidCallback handler) => _onPause = handler;

  @override
  void setContinueHandler(VoidCallback handler) => _onContinue = handler;

  @override
  void setProgressHandler(
    void Function(String text, int start, int end, String word) handler,
  ) => _onProgress = handler;

  @override
  Future<void> setSharedInstance(bool shared) async {}

  @override
  Future<void> setSpeechRate(double rate) async {
    lastSpeechRate = rate;
  }

  @override
  Future<void> setLanguage(String language) async {
    lastLanguage = language;
  }

  @override
  Future<void> speak(String text) async {
    spoken.add(text);
  }

  @override
  Future<void> stop() async {
    stopCalls++;
  }

  @override
  void prefetchUpcoming(List<String> upcomingTexts) {
    prefetched.add(List<String>.of(upcomingTexts));
  }

  @override
  Future<void> refreshConfig() async {}

  @override
  Future<void> dispose() async {}

  void emitProgress(String text, int start, int end, String word) {
    _onProgress?.call(text, start, end, word);
  }

  void emitComplete() => _onComplete?.call();

  void emitPause() => _onPause?.call();

  void emitContinue() => _onContinue?.call();
}

Widget _wrapTestApp(Widget child, {Size surfaceSize = const Size(1024, 720)}) {
  return ProviderScope(
    child: MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: kOmniNestLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: MediaQuery(
        data: MediaQueryData(size: surfaceSize),
        child: Scaffold(body: child),
      ),
    ),
  );
}

void main() {
  tearDown(OmniMediaKeyBridge.resetForTesting);

  group('ReaderTtsPlaybackController', () {
    test('中文对话分句保持闭合引号与句末标点同句，不产生裸引号孤立切片', () {
      const dialogue = '“等等！”史强厉声说，“给他地址和电话。”\n“我下午很忙。”\n“这我们清楚。”';
      final chunks = splitTtsSentences(dialogue);
      expect(chunks.map((c) => c.text).toList(), [
        '“等等！”',
        '史强厉声说，“给他地址和电话。”',
        '“我下午很忙。”',
        '“这我们清楚。”',
      ]);
    });

    test('支持按源字符偏移表精确切句、从可见位置起读与逐词进度隔离推送', () async {
      final engine = _FakeTtsEngine();
      final coordinator = OmniMediaSessionCoordinator();
      final mediaClient = ReaderTtsMediaSessionClient(
        coordinator: coordinator,
        registerDesktopMediaKeys: false,
      );
      final controller = ReaderTtsPlaybackController(
        mediaSessionClient: mediaClient,
        ownsMediaSessionClient: true,
        engine: engine,
      );
      addTearDown(controller.dispose);

      const rawText = '第一句测试。第二句更长一些。第三句结尾。';
      // 模拟块源字符域存在 +10 偏移（例如前面跳过标题/缩进字符）
      final sourceOffsets = List<int>.generate(rawText.length, (i) => i + 10);

      controller.updateChapter(
        chapterId: 'ch-1',
        rawText: rawText,
        sourceCharOffsets: sourceOffsets,
        metadata: const ReaderTtsMediaMetadata(
          itemId: 'book-1',
          bookTitle: '测试书',
          chapterTitle: '第一章',
        ),
        chapterLoading: false,
      );

      expect(controller.chunks.length, 3);
      expect(controller.chunks[0].startOffset, 10);
      expect(controller.chunks[1].text, '第二句更长一些。');
      expect(
        findSentenceIndexForCharOffset(
          controller.chunks,
          controller.chunks[1].startOffset + 2,
        ),
        1,
      );

      // 从第二句的源偏移处直接起播
      await controller.play(
        startCharOffset: controller.chunks[1].startOffset + 2,
      );
      expect(controller.isPlaying, isTrue);
      expect(controller.chunkIndex, 1);
      expect(engine.spoken.last, '第二句更长一些。');
      expect(controller.highlightState?.sentenceIndex, 1);
      expect(
        controller.highlightState?.sentenceStart,
        controller.chunks[1].startOffset,
      );
      expect(controller.highlightState?.hasWordRange, isFalse);

      // 逐词进度仅刷新 highlightListenable，不触发整控制器 notifyListeners
      var controllerNotifies = 0;
      var highlightNotifies = 0;
      controller.addListener(() => controllerNotifies++);
      controller.highlightListenable.addListener(() => highlightNotifies++);

      engine.emitProgress('第二句更长一些。', 3, 5, '更长');
      expect(controllerNotifies, 0);
      expect(highlightNotifies, 1);
      expect(controller.highlightState?.hasWordRange, isTrue);
      expect(
        controller.highlightState?.wordStart,
        controller.chunks[1].startOffset + 3,
      );
      expect(
        controller.highlightState?.wordEnd,
        controller.chunks[1].startOffset + 5,
      );

      // 暂停保留当前句高亮但清除逐词胶囊
      await controller.pause();
      expect(controller.isPaused, isTrue);
      expect(controller.highlightState?.isPlaying, isFalse);
      expect(controller.highlightState?.hasWordRange, isFalse);

      // 停止彻底清除高亮
      await controller.stop();
      expect(controller.isStopped, isTrue);
      expect(controller.highlightState, isNull);
    });

    test('播完自动切下一句并在章间加载期间无缝续读下一章', () async {
      final engine = _FakeTtsEngine();
      final coordinator = OmniMediaSessionCoordinator();
      final mediaClient = ReaderTtsMediaSessionClient(
        coordinator: coordinator,
        registerDesktopMediaKeys: false,
      );
      var chapterCompletedCalls = 0;
      final sentenceEvents = <int>[];
      final controller = ReaderTtsPlaybackController(
        mediaSessionClient: mediaClient,
        ownsMediaSessionClient: true,
        engine: engine,
        onChapterComplete: () {
          chapterCompletedCalls++;
          return true;
        },
        onSentenceChanged: sentenceEvents.add,
      );
      addTearDown(controller.dispose);

      controller.updateChapter(
        chapterId: 'ch-1',
        rawText: '甲句。乙句。',
        metadata: const ReaderTtsMediaMetadata(
          itemId: 'book-2',
          bookTitle: '测试书',
          chapterTitle: '第一章',
        ),
        chapterLoading: false,
      );

      await controller.play();
      expect(engine.spoken, ['甲句。']);
      engine.emitComplete();
      await pumpEventQueue();
      expect(controller.chunkIndex, 1);
      expect(engine.spoken, ['甲句。', '乙句。']);
      expect(sentenceEvents, [0, 1]);

      // 末句播完触发自动切章并进入章间缓冲
      engine.emitComplete();
      await pumpEventQueue();
      expect(chapterCompletedCalls, 1);

      // 新章正在异步加载
      controller.updateChapter(
        chapterId: 'ch-2',
        rawText: '',
        metadata: const ReaderTtsMediaMetadata(
          itemId: 'book-2',
          bookTitle: '测试书',
          chapterTitle: '第二章',
        ),
        chapterLoading: true,
      );
      expect(controller.isPlaying, isTrue);

      // 新章到达后自动从第 0 句续读
      controller.updateChapter(
        chapterId: 'ch-2',
        rawText: '新章首句。',
        metadata: const ReaderTtsMediaMetadata(
          itemId: 'book-2',
          bookTitle: '测试书',
          chapterTitle: '第二章',
        ),
        chapterLoading: false,
      );
      await pumpEventQueue();
      expect(controller.chapterId, 'ch-2');
      expect(controller.chunkIndex, 0);
      expect(engine.spoken.last, '新章首句。');
    });
  });

  group('Mode A: Canvas 零重排高亮与底部控制栏', () {
    testWidgets('ReaderTtsHighlightScope 驱动段落零重排句/词高亮绘制不抛错', (tester) async {
      final highlight = ValueNotifier<ReaderTtsHighlightState?>(null);
      addTearDown(highlight.dispose);
      const sentence = '春风吹过湖面，泛起层层涟漪。';

      await tester.pumpWidget(
        _wrapTestApp(
          ReaderTtsHighlightScope(
            highlightListenable: highlight,
            accentColor: const Color(0xFF246D62),
            child: Center(
              child: SizedBox(
                width: 320,
                child: ReaderInlineHighlightLayer(
                  fontSize: 18,
                  isDark: false,
                  chapterId: 'ch-1',
                  sourceSpans: const [
                    ReaderTextSourceSpan(
                      utf16Start: 0,
                      utf16End: sentence.length,
                      sourceStart: 0,
                      sourceEnd: sentence.length,
                    ),
                  ],
                  highlightRanges: const [],
                  child: const Text(sentence),
                ),
              ),
            ),
          ),
        ),
      );

      highlight.value = const ReaderTtsHighlightState(
        chapterId: 'ch-1',
        sentenceIndex: 0,
        sentenceStart: 0,
        sentenceEnd: sentence.length,
        isPlaying: true,
        wordStart: 0,
        wordEnd: 2,
        localWordStart: 0,
        localWordEnd: 2,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 180));

      highlight.value = const ReaderTtsHighlightState(
        chapterId: 'ch-1',
        sentenceIndex: 0,
        sentenceStart: 0,
        sentenceEnd: sentence.length,
        isPlaying: true,
        wordStart: 4,
        wordEnd: 6,
        localWordStart: 4,
        localWordEnd: 6,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 180));
      expect(tester.takeException(), isNull);
    });

    testWidgets('ReaderTtsControls 桌面宽屏与手机窄屏均无溢出且支持进入沉浸听书', (tester) async {
      final engine = _FakeTtsEngine();
      final coordinator = OmniMediaSessionCoordinator();
      final mediaClient = ReaderTtsMediaSessionClient(
        coordinator: coordinator,
        registerDesktopMediaKeys: false,
      );
      final controller = ReaderTtsPlaybackController(
        mediaSessionClient: mediaClient,
        ownsMediaSessionClient: true,
        engine: engine,
      );
      addTearDown(controller.dispose);
      controller.updateChapter(
        chapterId: 'ch-1',
        rawText: '第一句内容。第二句内容。第三句内容。',
        metadata: const ReaderTtsMediaMetadata(
          itemId: 'book-1',
          bookTitle: '测试书',
          chapterTitle: '第一章',
        ),
        chapterLoading: false,
      );

      var openImmersiveCount = 0;
      var requestedStartOffset = false;

      // 宽屏模式
      await tester.pumpWidget(
        _wrapTestApp(
          Align(
            alignment: Alignment.bottomCenter,
            child: ReaderTtsControls(
              controller: controller,
              settings: ReaderViewSettings(paletteId: 'eyeCare'),
              onRequestStartCharOffset: () {
                requestedStartOffset = true;
                return controller.chunks[1].startOffset;
              },
              onOpenImmersive: () => openImmersiveCount++,
              onClose: () {},
            ),
          ),
          surfaceSize: const Size(1024, 720),
        ),
      );
      await tester.pump();
      expect(
        find.byKey(const ValueKey('readerTtsImmersiveButton')),
        findsOneWidget,
      );
      expect(find.text('沉浸听书'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('readerTtsPlayToggle')));
      await tester.pump();
      expect(requestedStartOffset, isTrue);
      expect(controller.chunkIndex, 1);

      await tester.tap(find.byKey(const ValueKey('readerTtsImmersiveButton')));
      await tester.pump();
      expect(openImmersiveCount, 1);

      // 360px 窄屏手机模式无溢出
      await tester.binding.setSurfaceSize(const Size(360, 760));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        _wrapTestApp(
          Align(
            alignment: Alignment.bottomCenter,
            child: ReaderTtsControls(
              controller: controller,
              settings: ReaderViewSettings(paletteId: 'dark'),
              onOpenImmersive: () => openImmersiveCount++,
              onClose: () {},
            ),
          ),
          surfaceSize: const Size(360, 760),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('Mode B: 歌词式句子级沉浸听书视图', () {
    testWidgets('拖动句子列表仅预览并升起「跳到这里播放」，确认才跳转，放弃后自动滑回', (tester) async {
      final engine = _FakeTtsEngine();
      final coordinator = OmniMediaSessionCoordinator();
      final mediaClient = ReaderTtsMediaSessionClient(
        coordinator: coordinator,
        registerDesktopMediaKeys: false,
      );
      final controller = ReaderTtsPlaybackController(
        mediaSessionClient: mediaClient,
        ownsMediaSessionClient: true,
        engine: engine,
      );
      addTearDown(controller.dispose);

      final sentences =
          List<String>.generate(
            20,
            (i) => '这是第 ${i + 1} 句完整的中文测试朗读内容，用于验证句子级沉浸听书滚动寻址与回弹交互。',
          ).join();
      controller.updateChapter(
        chapterId: 'ch-1',
        rawText: sentences,
        metadata: const ReaderTtsMediaMetadata(
          itemId: 'book-1',
          bookTitle: '故事新编',
          chapterTitle: '第一章 补天',
        ),
        chapterLoading: false,
      );
      await controller.play();
      expect(controller.chunkIndex, 0);

      var backToTextCount = 0;
      await tester.pumpWidget(
        _wrapTestApp(
          ReaderTtsImmersiveView(
            controller: controller,
            settings: ReaderViewSettings(paletteId: 'dark'),
            bookTitle: '故事新编',
            chapterTitle: '第一章 补天',
            scrubSnapBackDelay: const Duration(milliseconds: 500),
            onBackToText: () => backToTextCount++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. 拖动列表向上滚动：不得立即跳转音频，但须显现「跳到这里播放」
      await tester.drag(
        find.byKey(const ValueKey('readerTtsImmersiveSentenceList')),
        const Offset(0, -320),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      expect(controller.chunkIndex, 0);
      expect(
        find.byKey(const ValueKey('readerTtsJumpHereButton')),
        findsOneWidget,
      );

      // 2. 放弃拖动等待超时：自动滑回当前句且不跳转音频
      await tester.pump(const Duration(milliseconds: 650));
      await tester.pumpAndSettle();
      expect(controller.chunkIndex, 0);

      // 3. 再次拖动并点击「跳到这里播放」：明确 seek 到预览句
      await tester.drag(
        find.byKey(const ValueKey('readerTtsImmersiveSentenceList')),
        const Offset(0, -400),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(controller.chunkIndex, 0);

      await tester.tap(find.byKey(const ValueKey('readerTtsJumpHereButton')));
      await tester.pumpAndSettle();
      expect(controller.chunkIndex, greaterThan(0));
      expect(controller.isPlaying, isTrue);

      // 4. 点击「返回原文」：触发回调且音频不断
      await tester.tap(
        find.byKey(const ValueKey('readerTtsImmersiveBackToText')),
      );
      await tester.pump();
      expect(backToTextCount, 1);
      expect(controller.isPlaying, isTrue);

      // 5. 320px 超窄屏手机下底部听书控制台零溢出
      await tester.binding.setSurfaceSize(const Size(320, 680));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        _wrapTestApp(
          ReaderTtsImmersiveView(
            controller: controller,
            settings: ReaderViewSettings(paletteId: 'dark'),
            bookTitle: '故事新编',
            chapterTitle: '第一章 补天',
            onBackToText: () {},
          ),
          surfaceSize: const Size(320, 680),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('HybridReaderTtsEngine: 神经语音预缓冲与无感回退', () {
    test('开启神经语音时预合成 N+1/N+2 句并零重复请求播放，上游故障自动回退系统语音', () async {
      final synthesizedCalls = <String>[];
      var shouldFailUpstream = false;
      final fakeClipPlayer = _FakeAudioClipPlayer();
      final fallbackEngine = _FakeTtsEngine();
      var fallbackNotified = 0;

      final hybrid = HybridReaderTtsEngine(
        synthesize: ({
          required text,
          required speed,
          provider,
          voice,
          cancelToken,
        }) async {
          synthesizedCalls.add('$text@${speed.toStringAsFixed(2)}:$voice');
          if (shouldFailUpstream) {
            throw Exception('upstream offline');
          }
          return ReaderTtsAudioClip(
            bytes: Uint8List.fromList(<int>[1, 2, 3, 4]),
            contentType: 'audio/mpeg',
          );
        },
        loadStatus:
            () async => const ReaderTtsConfigStatus(
              neuralEnabled: true,
              provider: 'openai-compatible',
              model: 'kokoro',
              defaultVoice: 'zf_xiaoxiao',
            ),
        clipPlayer: fakeClipPlayer,
        fallbackEngine: fallbackEngine,
        onFallbackToSystem: () => fallbackNotified++,
      );

      final coordinator = OmniMediaSessionCoordinator();
      final mediaClient = ReaderTtsMediaSessionClient(
        coordinator: coordinator,
        registerDesktopMediaKeys: false,
      );
      final controller = ReaderTtsPlaybackController(
        mediaSessionClient: mediaClient,
        ownsMediaSessionClient: true,
        engine: hybrid,
      );
      addTearDown(controller.dispose);

      await hybrid.warmUpConfig();
      expect(hybrid.isNeuralActive, isTrue);
      expect(hybrid.activeVoiceLabel, 'zf_xiaoxiao');

      controller.updateChapter(
        chapterId: 'ch-n1',
        rawText: '第一句。第二句。第三句。第四句。',
        metadata: const ReaderTtsMediaMetadata(
          itemId: 'book-n1',
          bookTitle: '测试书',
          chapterTitle: '第一章',
        ),
        chapterLoading: false,
      );

      // 播第 1 句同时后台预合成第 2、3 句
      await controller.play();
      await pumpEventQueue();
      expect(fakeClipPlayer.playedCount, 1);
      expect(synthesizedCalls, [
        '第二句。@1.00:zf_xiaoxiao',
        '第三句。@1.00:zf_xiaoxiao',
        '第一句。@1.00:zf_xiaoxiao',
      ]);

      // 第 1 句播完推进第 2 句：直接命中预缓冲缓存，仅预合成第 4 句，不重复请求第 2、3 句
      fakeClipPlayer.finishCurrent();
      await pumpEventQueue();
      expect(controller.chunkIndex, 1);
      expect(fakeClipPlayer.playedCount, 2);
      expect(synthesizedCalls.where((c) => c.startsWith('第二句。')).length, 1);
      expect(synthesizedCalls.where((c) => c.startsWith('第四句。')).length, 1);

      // 上游故障且未命中缓存的新倍速句子：自动无感回退系统语音，且只提示一次
      shouldFailUpstream = true;
      await controller.setSpeed(1.5);
      await controller.seekToSentence(2, autoPlay: true);
      await pumpEventQueue();
      expect(hybrid.isNeuralActive, isFalse);
      expect(fallbackNotified, 1);
      expect(fallbackEngine.spoken.last, '第三句。');
    });

    test('冷启动未预热直接 play 仍会补发 N+1/N+2 句预合成', () async {
      final synthesizedCalls = <String>[];
      final fakeClipPlayer = _FakeAudioClipPlayer();
      final hybrid = HybridReaderTtsEngine(
        synthesize: ({
          required text,
          required speed,
          provider,
          voice,
          cancelToken,
        }) async {
          synthesizedCalls.add(text);
          return ReaderTtsAudioClip(
            bytes: Uint8List.fromList(<int>[1, 2, 3, 4]),
            contentType: 'audio/mpeg',
          );
        },
        loadStatus:
            () async => const ReaderTtsConfigStatus(
              neuralEnabled: true,
              provider: 'openai-compatible',
              model: 'kokoro',
              defaultVoice: 'zf_xiaoxiao',
            ),
        clipPlayer: fakeClipPlayer,
        fallbackEngine: _FakeTtsEngine(),
      );

      final coordinator = OmniMediaSessionCoordinator();
      final mediaClient = ReaderTtsMediaSessionClient(
        coordinator: coordinator,
        registerDesktopMediaKeys: false,
      );
      final controller = ReaderTtsPlaybackController(
        mediaSessionClient: mediaClient,
        ownsMediaSessionClient: true,
        engine: hybrid,
      );
      addTearDown(controller.dispose);

      controller.updateChapter(
        chapterId: 'ch-cold',
        rawText: '冷启第一句。冷启第二句。冷启第三句。',
        metadata: const ReaderTtsMediaMetadata(
          itemId: 'book-cold',
          bookTitle: '冷启测试',
          chapterTitle: '第一章',
        ),
        chapterLoading: false,
      );

      await controller.play();
      await pumpEventQueue();
      expect(fakeClipPlayer.playedCount, 1);
      expect(synthesizedCalls, containsAll(['冷启第一句。', '冷启第二句。', '冷启第三句。']));
    });

    test('阅读器内切换个人神经音色会即时以新音色重播当前句并更新展示标签', () async {
      final usedVoices = <String?>[];
      final fakeClipPlayer = _FakeAudioClipPlayer();
      final hybrid = HybridReaderTtsEngine(
        synthesize: ({
          required text,
          required speed,
          provider,
          voice,
          cancelToken,
        }) async {
          usedVoices.add(voice);
          return ReaderTtsAudioClip(
            bytes: Uint8List.fromList(<int>[1, 2, 3, 4]),
            contentType: 'audio/wav',
          );
        },
        loadStatus:
            () async => const ReaderTtsConfigStatus(
              neuralEnabled: true,
              provider: 'sidecar',
              model: 'kokoro-int8',
              defaultVoice: 'zf_xiaoxiao',
              voices: <ReaderTtsVoiceOption>[
                ReaderTtsVoiceOption(
                  id: 'zf_xiaoxiao',
                  label: '晓晓',
                  language: 'zh-CN',
                  style: '温和叙事 · 女声',
                ),
                ReaderTtsVoiceOption(
                  id: 'zm_yunxi',
                  label: '云希',
                  language: 'zh-CN',
                  style: '自然清朗 · 男声',
                ),
              ],
            ),
        clipPlayer: fakeClipPlayer,
        fallbackEngine: _FakeTtsEngine(),
      );

      final coordinator = OmniMediaSessionCoordinator();
      final mediaClient = ReaderTtsMediaSessionClient(
        coordinator: coordinator,
        registerDesktopMediaKeys: false,
      );
      final controller = ReaderTtsPlaybackController(
        mediaSessionClient: mediaClient,
        ownsMediaSessionClient: true,
        engine: hybrid,
      );
      addTearDown(controller.dispose);

      await hybrid.warmUpConfig();
      expect(controller.activeVoiceLabel, '晓晓');
      controller.updateChapter(
        chapterId: 'ch-v',
        rawText: '第一句。第二句。',
        metadata: const ReaderTtsMediaMetadata(
          itemId: 'book-v',
          bookTitle: '音色测试',
          chapterTitle: '第一章',
        ),
        chapterLoading: false,
      );

      await controller.play();
      await pumpEventQueue();
      expect(usedVoices, contains('zf_xiaoxiao'));

      await controller.setPreferredVoice('zm_yunxi');
      await pumpEventQueue();
      expect(controller.activeVoiceLabel, '云希');
      expect(controller.neuralVoiceOverride, 'zm_yunxi');
      expect(usedVoices.last, 'zm_yunxi');

      // 切换服务端提供方并 refreshConfig 后，旧提供方的音色覆盖必须清空，不得串发到新提供方
      var currentStatus = const ReaderTtsConfigStatus(
        neuralEnabled: true,
        provider: 'azure',
        model: 'azure-neural',
        defaultVoice: 'zh-CN-XiaoxiaoNeural',
        voices: <ReaderTtsVoiceOption>[
          ReaderTtsVoiceOption(
            id: 'zh-CN-XiaoxiaoNeural',
            label: '晓晓',
            language: 'zh-CN',
          ),
        ],
      );
      final switchHybrid = HybridReaderTtsEngine(
        synthesize: ({
          required text,
          required speed,
          String? provider,
          String? voice,
          cancelToken,
        }) async {
          usedVoices.add(voice ?? '');
          return ReaderTtsAudioClip(
            bytes: Uint8List.fromList(<int>[0xFF, 0xFB, 0x90, 0x00]),
            contentType: 'audio/mpeg',
          );
        },
        loadStatus: () async => currentStatus,
        loadSavedNeuralVoice: (_) async => null,
        fallbackEngine: _FakeTtsEngine(),
        clipPlayer: _FakeAudioClipPlayer(),
      );
      addTearDown(switchHybrid.dispose);
      await switchHybrid.warmUpConfig();
      await switchHybrid.setPreferredVoice(
        'zh-CN-YunxiNeural',
        forNeural: true,
      );
      expect(switchHybrid.neuralVoiceOverride, 'zh-CN-YunxiNeural');

      currentStatus = const ReaderTtsConfigStatus(
        neuralEnabled: true,
        provider: 'sidecar',
        model: 'matcha-zh-en',
        defaultVoice: 'matcha_zh_en',
      );
      await switchHybrid.refreshConfig();
      expect(switchHybrid.neuralVoiceOverride, isNull);
    });

    test('本地 AI 侧车模式严格串行预取（最大并发=1），不与当前句争抢单槽', () async {
      var activeInflight = 0;
      var maxObservedInflight = 0;
      final order = <String>[];
      final fakeClipPlayer = _FakeAudioClipPlayer();

      final sidecarHybrid = HybridReaderTtsEngine(
        synthesize: ({
          required text,
          required speed,
          String? provider,
          String? voice,
          cancelToken,
        }) async {
          activeInflight++;
          if (activeInflight > maxObservedInflight) {
            maxObservedInflight = activeInflight;
          }
          order.add(text);
          await Future<void>.delayed(const Duration(milliseconds: 10));
          activeInflight--;
          return ReaderTtsAudioClip(
            bytes: Uint8List.fromList(<int>[0x52, 0x49, 0x46, 0x46]),
            contentType: 'audio/wav',
          );
        },
        loadStatus:
            () async => const ReaderTtsConfigStatus(
              neuralEnabled: true,
              provider: 'sidecar',
              model: 'matcha-zh-en',
              defaultVoice: 'matcha_zh_en',
            ),
        fallbackEngine: _FakeTtsEngine(),
        clipPlayer: fakeClipPlayer,
      );
      addTearDown(sidecarHybrid.dispose);

      await sidecarHybrid.warmUpConfig();
      final speakFuture = sidecarHybrid.speak('第一句。');
      sidecarHybrid.prefetchUpcoming(<String>['第二句。', '第三句。', '第四句。']);
      await speakFuture;
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(maxObservedInflight, 1);
      expect(order, <String>['第一句。', '第二句。', '第三句。', '第四句。']);
    });

    test('管理员并行开放多渠道时，读者可自由切换渠道与设备系统语音并携带目标 provider 合成', () async {
      final usedProviders = <String>[];
      final usedVoices = <String>[];
      final fallbackEngine = _FakeTtsEngine();
      final fakeClipPlayer = _FakeAudioClipPlayer();

      final multiHybrid = HybridReaderTtsEngine(
        synthesize: ({
          required text,
          required speed,
          String? provider,
          String? voice,
          cancelToken,
        }) async {
          usedProviders.add(provider ?? '');
          usedVoices.add(voice ?? '');
          return ReaderTtsAudioClip(
            bytes: Uint8List.fromList(<int>[0xFF, 0xFB, 0x90, 0x00]),
            contentType: 'audio/mpeg',
          );
        },
        loadStatus:
            () async => const ReaderTtsConfigStatus(
              neuralEnabled: true,
              provider: 'sidecar',
              model: 'matcha-zh-en',
              defaultVoice: 'matcha_zh_en',
              providers: <ReaderTtsProviderOption>[
                ReaderTtsProviderOption(
                  id: 'sidecar',
                  label: '本地离线',
                  model: 'matcha-zh-en',
                  defaultVoice: 'matcha_zh_en',
                  voices: <ReaderTtsVoiceOption>[
                    ReaderTtsVoiceOption(
                      id: 'matcha_zh_en',
                      label: '极速中英 · Matcha',
                    ),
                  ],
                ),
                ReaderTtsProviderOption(
                  id: 'azure',
                  label: '微软 Azure',
                  model: 'azure-neural',
                  defaultVoice: 'zh-CN-XiaoxiaoNeural',
                  voices: <ReaderTtsVoiceOption>[
                    ReaderTtsVoiceOption(
                      id: 'zh-CN-YunxiNeural',
                      label: '云希 Neural',
                    ),
                  ],
                ),
              ],
            ),
        fallbackEngine: fallbackEngine,
        clipPlayer: fakeClipPlayer,
      );
      addTearDown(multiHybrid.dispose);

      await multiHybrid.warmUpConfig();
      expect(multiHybrid.availableProviders.length, 2);
      expect(multiHybrid.activeProvider, 'sidecar');

      // 读者主动切换到同时开放的微软 Azure 渠道并指定云希音色
      await multiHybrid.setPreferredVoice(
        'zh-CN-YunxiNeural',
        provider: 'azure',
        forNeural: true,
      );
      expect(multiHybrid.activeProvider, 'azure');
      expect(multiHybrid.activeVoiceLabel, '云希 Neural');
      await multiHybrid.speak('并行渠道自由切换。');
      expect(usedProviders.last, 'azure');
      expect(usedVoices.last, 'zh-CN-YunxiNeural');

      // 读者也可主动切回设备系统语音，即便服务端多个渠道仍处于开启状态
      await multiHybrid.setPreferredVoice(
        null,
        provider: 'system',
        forNeural: false,
      );
      expect(multiHybrid.activeProvider, 'system');
      expect(multiHybrid.isNeuralActive, isFalse);
      await multiHybrid.speak('切回设备系统语音。');
      expect(fallbackEngine.spoken, contains('切回设备系统语音。'));
    });
  });
}

class _FakeAudioClipPlayer implements ReaderTtsAudioClipPlayer {
  int playedCount = 0;
  VoidCallback? _currentOnCompleted;

  @override
  Future<void> playBytes(
    Uint8List bytes, {
    required String contentType,
    required VoidCallback onCompleted,
    void Function(Object error)? onError,
  }) async {
    playedCount++;
    _currentOnCompleted = onCompleted;
  }

  void finishCurrent() {
    final cb = _currentOnCompleted;
    _currentOnCompleted = null;
    cb?.call();
  }

  @override
  Future<void> stop() async {
    _currentOnCompleted = null;
  }

  @override
  Future<void> dispose() async {
    _currentOnCompleted = null;
  }
}
