import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/core/media/omni_media_session.dart';
import 'package:omninest/features/music/application/music_media_session.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/features/reader/application/reader_tts_media_session.dart';

const MusicTrack _sampleTrack = MusicTrack(
  id: 'track-100',
  fileNodeId: 'file-100',
  title: 'Night Drive',
  artistName: 'Synth Artist',
  albumTitle: 'Neon Tape',
  format: 'flac',
  favorite: false,
  durationSeconds: 210,
);

void main() {
  tearDown(OmniMediaKeyBridge.resetForTesting);

  test('音乐播放中启动阅读器 TTS：自动暂停音乐、推送书籍锁屏卡片并响应切句与停止', () async {
    final coordinator = OmniMediaSessionCoordinator();
    var musicPaused = 0;
    var ttsPlay = 0;
    var ttsPause = 0;
    var ttsStop = 0;
    var ttsNext = 0;
    var ttsPrev = 0;

    late MusicMediaSessionHandler musicHandler;
    musicHandler = MusicMediaSessionHandler(
      coordinator: coordinator,
      callbacks: MusicMediaCommandCallbacks(
        onPlay: () async {},
        onPause: () async {
          musicPaused++;
          // 模拟音乐暂停后立即同步一次 paused 状态，不得覆盖即将上屏的 TTS 卡片。
          await musicHandler.updateNowPlaying(
            track: _sampleTrack,
            playing: false,
            position: const Duration(seconds: 12),
            duration: const Duration(seconds: 210),
          );
        },
        onNext: () async {},
        onPrevious: () async {},
        onPlayPauseToggle: () async {},
        onSeek: (_) async {},
      ),
    );
    MusicMediaKeyBridge.register(
      MusicMediaCommandCallbacks(
        onPlay: () async {},
        onPause: () async {},
        onNext: () async {},
        onPrevious: () async {},
        onPlayPauseToggle: () async {},
        onSeek: (_) async {},
      ),
    );

    // 1. 音乐先播放。
    await musicHandler.updateNowPlaying(
      track: _sampleTrack,
      playing: true,
      position: const Duration(seconds: 12),
      duration: const Duration(seconds: 210),
    );
    expect(coordinator.activeOwner, OmniAudioSessionOwner.music);
    expect(coordinator.mediaItem.value?.title, 'Night Drive');

    // 2. 启动阅读器 TTS（带异步封面落盘）。
    final artCompleter = Completer<Uri?>();
    final ttsClient = ReaderTtsMediaSessionClient(
      coordinator: coordinator,
      artResolver: (_) => artCompleter.future,
    );
    final ttsCallbacks = ReaderTtsMediaCallbacks(
      onPlay: () async => ttsPlay++,
      onPause: () async => ttsPause++,
      onStop: () async => ttsStop++,
      onNextSentence: () async => ttsNext++,
      onPreviousSentence: () async => ttsPrev++,
      onPlayPauseToggle: () async => ttsPause++,
    );

    final emittedItems = <MediaItem?>[];
    final sub = coordinator.mediaItem.listen(emittedItems.add);
    addTearDown(sub.cancel);

    await ttsClient.syncSession(
      metadata: const ReaderTtsMediaMetadata(
        itemId: 'book-42',
        bookTitle: '三体',
        chapterTitle: '第 1 章 科学边界',
        authorName: '刘慈欣',
      ),
      playing: true,
      speed: 1.25,
      sentenceIndex: 0,
      totalSentences: 20,
      callbacks: ttsCallbacks,
      claimFocus: true,
    );

    expect(musicPaused, 1);
    expect(coordinator.activeOwner, OmniAudioSessionOwner.readerTts);
    expect(coordinator.mediaItem.value?.id, 'reader_tts:book-42');
    expect(coordinator.mediaItem.value?.title, '第 1 章 科学边界');
    expect(coordinator.mediaItem.value?.album, '三体');
    expect(coordinator.mediaItem.value?.artist, '刘慈欣');
    expect(coordinator.mediaItem.value?.artUri, isNull);

    final state = coordinator.playbackState.value;
    expect(state.playing, isTrue);
    expect(state.speed, 1.25);
    expect(state.controls, [
      MediaControl.skipToPrevious,
      MediaControl.pause,
      MediaControl.skipToNext,
      MediaControl.stop,
    ]);
    expect(state.androidCompactActionIndices, [0, 1, 2]);

    // 3. 切句仅刷新 playbackState，不重复投递 MediaItem（避免通知栏闪烁）。
    await pumpEventQueue();
    final emittedBeforeStep = emittedItems.length;
    ttsClient.syncPlaybackState(
      playing: true,
      speed: 1.5,
      sentenceIndex: 3,
      totalSentences: 20,
    );
    await pumpEventQueue();
    expect(emittedItems.length, emittedBeforeStep);
    expect(coordinator.playbackState.value.speed, 1.5);
    expect(coordinator.playbackState.value.queueIndex, 3);

    // 4. 封面异步落盘完成后自动补投 file:// URI。
    artCompleter.complete(Uri.file('/tmp/book-42.img'));
    await pumpEventQueue();
    expect(coordinator.mediaItem.value?.artUri, Uri.file('/tmp/book-42.img'));

    // 5. 自动续读下一章时刷新章节名。
    await ttsClient.syncSession(
      metadata: const ReaderTtsMediaMetadata(
        itemId: 'book-42',
        bookTitle: '三体',
        chapterTitle: '第 2 章 台球',
        authorName: '刘慈欣',
      ),
      playing: true,
      speed: 1.5,
      sentenceIndex: 0,
      totalSentences: 18,
      callbacks: ttsCallbacks,
    );
    expect(coordinator.mediaItem.value?.title, '第 2 章 台球');
    expect(coordinator.mediaItem.value?.artUri, Uri.file('/tmp/book-42.img'));

    // 6. 锁屏/耳机命令派发到 TTS。
    await coordinator.skipToNext();
    await coordinator.skipToPrevious();
    await coordinator.pause();
    await coordinator.play();
    expect(ttsNext, 1);
    expect(ttsPrev, 1);
    expect(ttsPause, 1);
    expect(ttsPlay, 1);

    // 7. 桌面媒体键当前指向 TTS。
    expect(OmniMediaKeyBridge.activeOwner, OmniAudioSessionOwner.readerTts);

    // 8. 锁屏停止：触发 onStop 并撤下通知栏，桌面媒体键回退给音乐。
    await coordinator.stop();
    await ttsClient.deactivate();
    expect(ttsStop, 1);
    expect(coordinator.activeOwner, OmniAudioSessionOwner.none);
    expect(coordinator.mediaItem.value, isNull);
    expect(OmniMediaKeyBridge.activeOwner, OmniAudioSessionOwner.music);
  });

  test('TTS 朗读期间重新播放音乐：自动暂停 TTS 并无缝交还锁屏卡片', () async {
    final coordinator = OmniMediaSessionCoordinator();
    var ttsPaused = 0;

    final musicHandler = MusicMediaSessionHandler(
      coordinator: coordinator,
      callbacks: MusicMediaCommandCallbacks(
        onPlay: () async {},
        onPause: () async {},
        onNext: () async {},
        onPrevious: () async {},
        onPlayPauseToggle: () async {},
        onSeek: (_) async {},
      ),
    );
    final ttsClient = ReaderTtsMediaSessionClient(
      coordinator: coordinator,
      registerDesktopMediaKeys: false,
    );

    await ttsClient.syncSession(
      metadata: const ReaderTtsMediaMetadata(
        itemId: 'book-9',
        bookTitle: '故事新编',
        chapterTitle: '补天',
      ),
      playing: true,
      speed: 1.0,
      sentenceIndex: 0,
      totalSentences: 10,
      callbacks: ReaderTtsMediaCallbacks(
        onPlay: () async {},
        onPause: () async {
          ttsPaused++;
          // TTS 被迫让出焦点后推送 paused 状态不得覆写音乐卡片。
          ttsClient.syncPlaybackState(
            playing: false,
            speed: 1.0,
            sentenceIndex: 0,
            totalSentences: 10,
          );
        },
        onStop: () async {},
        onNextSentence: () async {},
        onPreviousSentence: () async {},
        onPlayPauseToggle: () async {},
      ),
      claimFocus: true,
    );
    expect(coordinator.activeOwner, OmniAudioSessionOwner.readerTts);

    await musicHandler.updateNowPlaying(
      track: _sampleTrack,
      playing: true,
      position: Duration.zero,
      duration: const Duration(seconds: 210),
    );

    expect(ttsPaused, 1);
    expect(coordinator.activeOwner, OmniAudioSessionOwner.music);
    expect(coordinator.mediaItem.value?.title, 'Night Drive');
    expect(coordinator.playbackState.value.playing, isTrue);

    await ttsClient.dispose();
    // TTS 销毁时不得误清已经切回音乐的活跃会话。
    expect(coordinator.activeOwner, OmniAudioSessionOwner.music);
    expect(coordinator.mediaItem.value?.title, 'Night Drive');
  });

  test('音乐 -> TTS -> 同一首歌 与 TTS -> 音乐 -> 同一章 往返切换后锁屏卡片均强制刷新', () async {
    final coordinator = OmniMediaSessionCoordinator();
    final musicHandler = MusicMediaSessionHandler(
      coordinator: coordinator,
      callbacks: MusicMediaCommandCallbacks(
        onPlay: () async {},
        onPause: () async {},
        onNext: () async {},
        onPrevious: () async {},
        onPlayPauseToggle: () async {},
        onSeek: (_) async {},
      ),
    );
    final ttsClient = ReaderTtsMediaSessionClient(
      coordinator: coordinator,
      registerDesktopMediaKeys: false,
    );
    final ttsCallbacks = ReaderTtsMediaCallbacks(
      onPlay: () async {},
      onPause: () async {},
      onStop: () async {},
      onNextSentence: () async {},
      onPreviousSentence: () async {},
      onPlayPauseToggle: () async {},
    );
    const meta = ReaderTtsMediaMetadata(
      itemId: 'book-roundtrip',
      bookTitle: '红楼梦',
      chapterTitle: '第一回',
    );

    // 1. 播同一首歌
    await musicHandler.updateNowPlaying(
      track: _sampleTrack,
      playing: true,
      position: Duration.zero,
      duration: const Duration(seconds: 210),
    );
    expect(coordinator.mediaItem.value?.title, 'Night Drive');

    // 2. 切到 TTS
    await ttsClient.syncSession(
      metadata: meta,
      playing: true,
      speed: 1.2,
      sentenceIndex: 4,
      totalSentences: 10,
      callbacks: ttsCallbacks,
      claimFocus: true,
    );
    expect(coordinator.mediaItem.value?.title, '第一回');
    expect(coordinator.playbackState.value.queueIndex, 4);

    // 3. 切回同一首歌：必须重投歌曲卡片且不继承 TTS 的 queueIndex
    await musicHandler.updateNowPlaying(
      track: _sampleTrack,
      playing: true,
      position: const Duration(seconds: 15),
      duration: const Duration(seconds: 210),
    );
    expect(coordinator.mediaItem.value?.title, 'Night Drive');
    expect(coordinator.playbackState.value.queueIndex, isNull);

    // 4. 再次切回同一章 TTS：必须重投书籍卡片
    await ttsClient.syncSession(
      metadata: meta,
      playing: true,
      speed: 1.2,
      sentenceIndex: 4,
      totalSentences: 10,
      callbacks: ttsCallbacks,
      claimFocus: true,
    );
    expect(coordinator.mediaItem.value?.title, '第一回');

    // 5. 会话重置清空锁屏通知
    await coordinator.resetForSessionChange();
    expect(coordinator.activeOwner, OmniAudioSessionOwner.none);
    expect(coordinator.mediaItem.value, isNull);
  });
}
