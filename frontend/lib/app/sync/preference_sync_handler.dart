import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/appearance/application/appearance_controller.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/appearance/application/font_scale_controller.dart';
import 'package:omninest/app/desktop/desktop_np_style.dart';
import 'package:omninest/app/locale/application/locale_controller.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/realtime/realtime_models.dart';
import 'package:omninest/core/realtime/realtime_scope_handler.dart';
import 'package:omninest/features/backdrop/application/app_backdrop_preferences.dart';
import 'package:omninest/features/music/application/music_visualizer_preset_controller.dart';
import 'package:omninest/features/notifications/application/notification_preferences_controller.dart';
import 'package:omninest/features/portal/application/weather_preferences_controller.dart';
import 'package:omninest/features/reader/application/reader_preferences_controller.dart';

/// 用户偏好作用域实时失效刷新处理器。
///
/// 门户 scope 曾承载沉浸模式偏好并跨端同步，现沉浸已改为本机会话
/// （portalImmersiveSessionProvider），portal scope 不再注册刷新目标。
class PreferenceSyncHandler implements RealtimeScopeHandler {
  PreferenceSyncHandler(this.ref);

  static const _targets = <String>{
    appearancePreferenceScope,
    desktopAppearancePreferenceScope,
    desktopNpStylePreferenceScope,
    localePreferenceScope,
    weatherPreferenceScope,
    readerPreferenceScope,
    notificationPreferenceScope,
    backdropPreferenceScope,
    musicVisualizerPreferenceScope,
    userProfileSyncTarget,
  };

  final Ref ref;
  final Map<String, Set<String>> _completedTargets = <String, Set<String>>{};

  @override
  RealtimeScope get scope => RealtimeScope.preferences;

  @override
  bool appliesTo(RealtimeInvalidation invalidation) => true;

  @override
  Future<bool> refresh(List<RealtimeInvalidation> invalidations) async {
    if (!ref.mounted) {
      return false;
    }
    var allCompleted = true;
    for (final invalidation in invalidations) {
      if (!ref.mounted) {
        return false;
      }
      final requiredTargets =
          invalidation.resourceType == '*'
              ? _targets
              : <String>{
                if (_targets.contains(invalidation.resourceId))
                  invalidation.resourceId!,
              };
      final revisionKey = '${invalidation.key}:${invalidation.revision}';
      final completed = _completedTargets.putIfAbsent(
        revisionKey,
        () => <String>{},
      );
      for (final target in requiredTargets.difference(completed)) {
        if (!ref.mounted) {
          return false;
        }
        if (await _refreshTarget(target)) {
          completed.add(target);
        }
      }
      if (!completed.containsAll(requiredTargets)) {
        allCompleted = false;
      }
    }
    if (allCompleted) {
      for (final invalidation in invalidations) {
        _completedTargets.remove(
          '${invalidation.key}:${invalidation.revision}',
        );
      }
    }
    return allCompleted;
  }

  Future<bool> _refreshTarget(String target) async {
    if (!ref.mounted) {
      return false;
    }
    try {
      switch (target) {
        case appearancePreferenceScope:
          await ref
              .read(appearanceControllerProvider.notifier)
              .refreshFromRemote();
          if (!ref.mounted) return false;
          await ref
              .read(fontScaleControllerProvider.notifier)
              .refreshFromRemote();
          return true;
        case desktopAppearancePreferenceScope:
          if (!ref.exists(desktopAppearanceProvider)) return true;
          await ref
              .read(desktopAppearanceProvider.notifier)
              .refreshFromRemote();
          return true;
        case desktopNpStylePreferenceScope:
          if (!ref.exists(desktopNpStyleProvider)) return true;
          await ref.read(desktopNpStyleProvider.notifier).refreshFromRemote();
          return true;
        case localePreferenceScope:
          await ref.read(localeControllerProvider.notifier).refreshFromRemote();
          return true;
        case backdropPreferenceScope:
          if (!ref.exists(backdropPreferencesProvider)) return true;
          await ref.read(backdropPreferencesProvider.future);
          if (!ref.mounted) return false;
          await ref
              .read(backdropPreferencesProvider.notifier)
              .refreshFromRemote();
          return true;
        // 目标 Provider 未挂载时没有本地状态可刷，按已消费确认：页面首次打开
        // 会自取最新偏好，不能因为那一页从未打开就永久重试（全作用域事件要求
        // 全部目标完成，否则一个未打开页面就能卡住整条失效记录）。
        case weatherPreferenceScope:
          if (!ref.exists(weatherLocationProvider)) return true;
          await ref.read(weatherLocationProvider.future);
          if (!ref.mounted || !ref.exists(weatherLocationProvider)) return true;
          await ref.read(weatherLocationProvider.notifier).refreshFromRemote();
          return true;
        case readerPreferenceScope:
          if (!ref.exists(readerPreferencesProvider)) return true;
          await ref.read(readerPreferencesProvider.future);
          if (!ref.mounted || !ref.exists(readerPreferencesProvider)) {
            return true;
          }
          await ref
              .read(readerPreferencesProvider.notifier)
              .refreshFromRemote();
          return true;
        case notificationPreferenceScope:
          if (!ref.exists(notificationPreferencesProvider)) return true;
          await ref.read(notificationPreferencesProvider.future);
          if (!ref.mounted || !ref.exists(notificationPreferencesProvider)) {
            return true;
          }
          await ref
              .read(notificationPreferencesProvider.notifier)
              .refreshFromRemote();
          return true;
        case musicVisualizerPreferenceScope:
          if (!ref.exists(musicVisualizerPreferencesProvider)) return true;
          await ref.read(musicVisualizerPreferencesProvider.future);
          if (!ref.mounted || !ref.exists(musicVisualizerPreferencesProvider)) {
            return true;
          }
          await ref
              .read(musicVisualizerPreferencesProvider.notifier)
              .refreshFromRemote();
          return true;
        case userProfileSyncTarget:
          await ref.read(authSessionProvider.notifier).reloadProfile();
          return true;
        default:
          return true;
      }
    } on Object {
      // 容器卸载或远端异常时返回 false，避免未捕获异常击穿实时同步流。
      return false;
    }
  }
}
