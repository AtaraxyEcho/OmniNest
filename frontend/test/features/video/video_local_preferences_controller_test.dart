import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/features/video/application/video_local_preferences_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('音频缓存提示状态通过应用控制器持久化', () async {
    final container = ProviderContainer.test();
    addTearDown(container.dispose);

    expect(
      await container.read(videoLocalPreferencesControllerProvider.future),
      isFalse,
    );

    await container
        .read(videoLocalPreferencesControllerProvider.notifier)
        .markAudioCacheNoticeShown();

    final preferences = await SharedPreferences.getInstance();
    expect(
      container.read(videoLocalPreferencesControllerProvider).value,
      isTrue,
    );
    expect(preferences.getBool('audio_cache_notice_shown'), isTrue);
  });

  test('播放器音量、静音与倍速偏好通过应用控制器持久化并钳制合法范围', () async {
    final container = ProviderContainer.test();
    addTearDown(container.dispose);

    final initial = await container.read(
      videoPlaybackPreferencesProvider.future,
    );
    expect(initial.volume, 100.0);
    expect(initial.muted, isFalse);
    expect(initial.playbackSpeed, 1.0);

    final notifier = container.read(videoPlaybackPreferencesProvider.notifier);
    await notifier.setVolume(65.0);
    await notifier.setMuted(true);
    await notifier.setPlaybackSpeed(1.75);

    final updated = container.read(videoPlaybackPreferencesProvider).value!;
    expect(updated.volume, 65.0);
    expect(updated.muted, isTrue);
    expect(updated.playbackSpeed, 1.75);

    // 越界值会被安全钳制到 [0, 100] 与 [0.5, 2.0]。
    await notifier.setVolume(250.0);
    await notifier.setPlaybackSpeed(5.0);
    final clamped = container.read(videoPlaybackPreferencesProvider).value!;
    expect(clamped.volume, 100.0);
    expect(clamped.playbackSpeed, 2.0);

    final reloaded = ProviderContainer.test();
    addTearDown(reloaded.dispose);
    final persisted = await reloaded.read(
      videoPlaybackPreferencesProvider.future,
    );
    expect(persisted.volume, 100.0);
    expect(persisted.muted, isTrue);
    expect(persisted.playbackSpeed, 2.0);
    expect(persisted.subtitleColor, 'white');
    expect(persisted.subtitleBgOpacity, 0.6);
    expect(persisted.autoplayNextEpisode, isTrue);

    final reloadedNotifier = reloaded.read(
      videoPlaybackPreferencesProvider.notifier,
    );
    await reloadedNotifier.setSubtitleColor('yellow');
    await reloadedNotifier.setSubtitleBgOpacity(0.9);
    await reloadedNotifier.setAutoplayNextEpisode(false);

    final reloadedAgain = ProviderContainer.test();
    addTearDown(reloadedAgain.dispose);
    final updatedStyle = await reloadedAgain.read(
      videoPlaybackPreferencesProvider.future,
    );
    expect(updatedStyle.subtitleColor, 'yellow');
    expect(updatedStyle.subtitleBgOpacity, 0.9);
    expect(updatedStyle.autoplayNextEpisode, isFalse);
  });
}
