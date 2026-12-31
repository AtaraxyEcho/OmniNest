import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/core/media/omni_media_session.dart';

void main() {
  tearDown(OmniMediaKeyBridge.resetForTesting);

  test('所有权交接先切换归属再通知旧域暂停，防止旧域回写覆盖新卡片', () async {
    final coordinator = OmniMediaSessionCoordinator();
    var musicYieldCalls = 0;
    var ttsPauseCalls = 0;

    late OmniMediaSessionCallbacks musicCallbacks;
    musicCallbacks = OmniMediaSessionCallbacks(
      onPlay: () async {},
      onPause: () async {
        musicYieldCalls++;
        // 模拟旧域在 onPause 回调内重入推送暂停态，必须被协调器拦截。
        coordinator.updateMediaItemForOwner(
          OmniAudioSessionOwner.music,
          const MediaItem(id: 'music:stale', title: 'Stale Music'),
        );
        coordinator.updatePlaybackStateForOwner(
          OmniAudioSessionOwner.music,
          PlaybackState(
            processingState: AudioProcessingState.ready,
            playing: false,
          ),
        );
      },
      onNext: () async {},
      onPrevious: () async {},
    );

    final ttsCallbacks = OmniMediaSessionCallbacks(
      onPlay: () async {},
      onPause: () async => ttsPauseCalls++,
      onNext: () async {},
      onPrevious: () async {},
    );

    await coordinator.activateOwner(
      OmniAudioSessionOwner.music,
      musicCallbacks,
    );
    coordinator.updateMediaItemForOwner(
      OmniAudioSessionOwner.music,
      const MediaItem(id: 'music:1', title: 'Song One'),
    );
    expect(coordinator.mediaItem.value?.id, 'music:1');

    // 切到 TTS：音乐应被平滑暂停，且其重入状态不得覆盖后续 TTS 卡片。
    await coordinator.activateOwner(
      OmniAudioSessionOwner.readerTts,
      ttsCallbacks,
    );
    expect(musicYieldCalls, 1);
    expect(coordinator.activeOwner, OmniAudioSessionOwner.readerTts);

    coordinator.updateMediaItemForOwner(
      OmniAudioSessionOwner.readerTts,
      const MediaItem(id: 'reader_tts:book-1', title: '第一章'),
    );
    expect(coordinator.mediaItem.value?.id, 'reader_tts:book-1');

    // 反向交回音乐：TTS 被平滑暂停。
    await coordinator.activateOwner(
      OmniAudioSessionOwner.music,
      musicCallbacks,
    );
    expect(ttsPauseCalls, 1);
    expect(coordinator.activeOwner, OmniAudioSessionOwner.music);
  });

  test('系统媒体按键仅派发给当前活跃域，过期域释放不得误清活跃卡片', () async {
    final coordinator = OmniMediaSessionCoordinator();
    var musicNext = 0;
    var ttsNext = 0;
    var ttsPrev = 0;
    var ttsStop = 0;

    final musicCallbacks = OmniMediaSessionCallbacks(
      onPlay: () async {},
      onPause: () async {},
      onNext: () async => musicNext++,
      onPrevious: () async {},
    );
    final ttsCallbacks = OmniMediaSessionCallbacks(
      onPlay: () async {},
      onPause: () async {},
      onStop: () async => ttsStop++,
      onNext: () async => ttsNext++,
      onPrevious: () async => ttsPrev++,
    );

    await coordinator.activateOwner(
      OmniAudioSessionOwner.music,
      musicCallbacks,
    );
    await coordinator.activateOwner(
      OmniAudioSessionOwner.readerTts,
      ttsCallbacks,
    );
    coordinator.updateMediaItemForOwner(
      OmniAudioSessionOwner.readerTts,
      const MediaItem(id: 'reader_tts:b1', title: '第 2 章'),
    );

    // 音乐域过期释放不得清除 TTS 卡片。
    await coordinator.deactivateOwner(OmniAudioSessionOwner.music);
    expect(coordinator.activeOwner, OmniAudioSessionOwner.readerTts);
    expect(coordinator.mediaItem.value?.id, 'reader_tts:b1');

    await coordinator.skipToNext();
    await coordinator.skipToPrevious();
    expect(musicNext, 0);
    expect(ttsNext, 1);
    expect(ttsPrev, 1);

    await coordinator.stop();
    expect(ttsStop, 1);
    expect(coordinator.activeOwner, OmniAudioSessionOwner.none);
    expect(coordinator.mediaItem.value, isNull);
    expect(
      coordinator.playbackState.value.processingState,
      AudioProcessingState.idle,
    );
  });

  test('音频焦点打断自动暂停与按原域恢复，拔耳机事件强制暂停不自动续播', () async {
    final coordinator = OmniMediaSessionCoordinator();
    var playCalls = 0;
    var pauseCalls = 0;
    final duckEvents = <bool>[];

    final ttsCallbacks = OmniMediaSessionCallbacks(
      onPlay: () async {
        playCalls++;
        coordinator.updatePlaybackStateForOwner(
          OmniAudioSessionOwner.readerTts,
          PlaybackState(
            processingState: AudioProcessingState.ready,
            playing: true,
          ),
        );
      },
      onPause: () async {
        pauseCalls++;
        coordinator.updatePlaybackStateForOwner(
          OmniAudioSessionOwner.readerTts,
          PlaybackState(
            processingState: AudioProcessingState.ready,
            playing: false,
          ),
        );
      },
      onNext: () async {},
      onPrevious: () async {},
      onAudioDuck: (ducked) async => duckEvents.add(ducked),
    );

    await coordinator.activateOwner(
      OmniAudioSessionOwner.readerTts,
      ttsCallbacks,
    );
    coordinator.updatePlaybackStateForOwner(
      OmniAudioSessionOwner.readerTts,
      PlaybackState(processingState: AudioProcessingState.ready, playing: true),
    );

    // 模拟来电打断开始与结束。
    await coordinator.handleAudioInterruption(
      AudioInterruptionEvent(true, AudioInterruptionType.pause),
    );
    expect(pauseCalls, 1);
    await coordinator.handleAudioInterruption(
      AudioInterruptionEvent(false, AudioInterruptionType.pause),
    );
    expect(playCalls, 1);

    // 模拟导航 duck 压低与恢复。
    await coordinator.handleAudioInterruption(
      AudioInterruptionEvent(true, AudioInterruptionType.duck),
    );
    await coordinator.handleAudioInterruption(
      AudioInterruptionEvent(false, AudioInterruptionType.duck),
    );
    expect(duckEvents, [true, false]);

    // 永久焦点击退（AudioInterruptionType.unknown）：只暂停不自动续播。
    await coordinator.handleAudioInterruption(
      AudioInterruptionEvent(true, AudioInterruptionType.unknown),
    );
    await coordinator.handleAudioInterruption(
      AudioInterruptionEvent(false, AudioInterruptionType.unknown),
    );
    expect(playCalls, 1);

    // 拔耳机（becomingNoisy）：立即暂停且取消打断恢复意图。
    await coordinator.handleAudioInterruption(
      AudioInterruptionEvent(true, AudioInterruptionType.pause),
    );
    await coordinator.handleBecomingNoisy();
    await coordinator.handleAudioInterruption(
      AudioInterruptionEvent(false, AudioInterruptionType.pause),
    );
    expect(playCalls, 1);
  });

  test('OmniMediaKeyBridge 在 TTS 活跃时优先路由 TTS，注销后回退音乐并支持全局暂停', () async {
    var musicToggle = 0;
    var musicPause = 0;
    var ttsToggle = 0;
    var ttsNext = 0;
    var ttsPause = 0;

    final musicCallbacks = OmniMediaSessionCallbacks(
      onPlay: () async {},
      onPause: () async => musicPause++,
      onNext: () async {},
      onPrevious: () async {},
      onPlayPauseToggle: () async => musicToggle++,
    );
    final ttsCallbacks = OmniMediaSessionCallbacks(
      onPlay: () async {},
      onPause: () async => ttsPause++,
      onNext: () async => ttsNext++,
      onPrevious: () async {},
      onPlayPauseToggle: () async => ttsToggle++,
    );

    OmniMediaKeyBridge.register(OmniAudioSessionOwner.music, musicCallbacks);
    await OmniMediaKeyBridge.dispatchPlayPauseToggle();
    expect(musicToggle, 1);

    OmniMediaKeyBridge.register(
      OmniAudioSessionOwner.readerTts,
      ttsCallbacks,
      makeActive: true,
    );
    await OmniMediaKeyBridge.dispatchPlayPauseToggle();
    await OmniMediaKeyBridge.dispatch(play: false, next: true);
    expect(ttsToggle, 1);
    expect(ttsNext, 1);
    expect(musicToggle, 1);

    await OmniMediaKeyBridge.pauseAll();
    expect(musicPause, 1);
    expect(ttsPause, 1);

    // 注销 TTS 后自动回退到音乐域。
    OmniMediaKeyBridge.unregister(
      OmniAudioSessionOwner.readerTts,
      ttsCallbacks,
    );
    expect(OmniMediaKeyBridge.activeOwner, OmniAudioSessionOwner.music);
    await OmniMediaKeyBridge.dispatchPlayPauseToggle();
    expect(musicToggle, 2);
  });
}
