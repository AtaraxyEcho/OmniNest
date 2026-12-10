import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:omninest/app/appearance/domain/appearance_accent.dart';
import 'package:omninest/app/providers.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/preferences/preference_sync_service.dart';

export 'package:omninest/app/appearance/domain/appearance_accent.dart';

const desktopAppearancePreferenceScope = 'desktop_appearance';

/// 跨端外观扩展偏好（强调色、环境光强度、移动端表面样式、减少动效、紧凑度、动态背景与温标）。
@immutable
class DesktopAppearance {
  const DesktopAppearance({
    this.accent = DesktopAccent.sage,
    this.ambient = 70,
    this.reduceMotion = false,
    this.compact = false,
    this.mobileChromeSolid = false,
    this.dynamicBg = true,
    this.weatherFahrenheit = false,
  });

  final DesktopAccent accent;

  /// 环境光强度 0-100，对应样例 `--amb-op` 前的 opacity 系数。
  final double ambient;
  final bool reduceMotion;
  final bool compact;

  /// 移动端底栏与迷你播放器是否使用不透明实底。
  final bool mobileChromeSolid;

  /// 随封面变色的动态背景开关（关闭时全站切至纯净 Plain 背景）。
  final bool dynamicBg;

  /// 天气温标偏好：false 为摄氏（°C / km/h），true 为华氏（°F / mph）。
  final bool weatherFahrenheit;

  DesktopAppearance copyWith({
    DesktopAccent? accent,
    double? ambient,
    bool? reduceMotion,
    bool? compact,
    bool? mobileChromeSolid,
    bool? dynamicBg,
    bool? weatherFahrenheit,
  }) {
    return DesktopAppearance(
      accent: accent ?? this.accent,
      ambient: ambient ?? this.ambient,
      reduceMotion: reduceMotion ?? this.reduceMotion,
      compact: compact ?? this.compact,
      mobileChromeSolid: mobileChromeSolid ?? this.mobileChromeSolid,
      dynamicBg: dynamicBg ?? this.dynamicBg,
      weatherFahrenheit: weatherFahrenheit ?? this.weatherFahrenheit,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'schemaVersion': 1,
    'accent': accent.name,
    'ambient': ambient,
    'reduceMotion': reduceMotion,
    'compact': compact,
    'surface': mobileChromeSolid ? 'solid' : 'glass',
    'dynamicBg': dynamicBg,
    'weatherFahrenheit': weatherFahrenheit,
  };

  factory DesktopAppearance.fromPreferences(
    Map<String, dynamic> json, {
    DesktopAppearance fallback = const DesktopAppearance(),
  }) {
    final accentRaw = json['accent']?.toString();
    final ambientRaw = (json['ambient'] as num?)?.toDouble();
    final reduceRaw = json['reduceMotion'];
    final compactRaw = json['compact'];
    final surfaceRaw = json['surface']?.toString();
    final dynamicBgRaw = json['dynamicBg'];
    final weatherFahrenheitRaw = json['weatherFahrenheit'];
    return DesktopAppearance(
      accent:
          (accentRaw != null && accentRaw.isNotEmpty)
              ? DesktopAccent.fromName(accentRaw)
              : fallback.accent,
      ambient: (ambientRaw ?? fallback.ambient).clamp(0, 100),
      reduceMotion: reduceRaw is bool ? reduceRaw : fallback.reduceMotion,
      compact: compactRaw is bool ? compactRaw : fallback.compact,
      mobileChromeSolid:
          surfaceRaw == 'solid'
              ? true
              : surfaceRaw == 'glass'
              ? false
              : fallback.mobileChromeSolid,
      dynamicBg: dynamicBgRaw is bool ? dynamicBgRaw : fallback.dynamicBg,
      weatherFahrenheit:
          weatherFahrenheitRaw is bool
              ? weatherFahrenheitRaw
              : fallback.weatherFahrenheit,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DesktopAppearance &&
          accent == other.accent &&
          ambient == other.ambient &&
          reduceMotion == other.reduceMotion &&
          compact == other.compact &&
          mobileChromeSolid == other.mobileChromeSolid &&
          dynamicBg == other.dynamicBg &&
          weatherFahrenheit == other.weatherFahrenheit;

  @override
  int get hashCode => Object.hash(
    accent,
    ambient,
    reduceMotion,
    compact,
    mobileChromeSolid,
    dynamicBg,
    weatherFahrenheit,
  );
}

final desktopAppearanceProvider =
    NotifierProvider<DesktopAppearanceController, DesktopAppearance>(
      DesktopAppearanceController.new,
    );

/// 共享外观偏好控制器：本地 SharedPreferences 快速加载，已认证时异步拉取
/// 服务端 `desktop_appearance` 偏好合并，变更时防抖异步推送服务端。
class DesktopAppearanceController extends Notifier<DesktopAppearance> {
  static const _accentKey = 'omninest.desktop.accent';
  static const _ambientKey = 'omninest.desktop.ambient';
  static const _reduceKey = 'omninest.desktop.reduceMotion';
  static const _compactKey = 'omninest.desktop.compact';
  static const _mobileChromeSolidKey = 'omninest.desktop.mobileChromeSolid';
  static const _dynamicBgKey = 'omninest.desktop.dynamicBg';
  static const _weatherFahrenheitKey = 'omninest.desktop.weatherFahrenheit';
  static const _syncDebounce = Duration(milliseconds: 250);

  bool _loaded = false;
  bool _localModified = false;
  Future<void>? _loadFuture;
  String? _activeUserId;
  String? _lastBoundUserId;
  int _loadGeneration = 0;
  Timer? _syncDebounceTimer;
  final Map<String, dynamic> _pendingRemoteChanges = <String, dynamic>{};

  @override
  DesktopAppearance build() {
    ref.onDispose(() {
      _syncDebounceTimer?.cancel();
      _syncDebounceTimer = null;
      _pendingRemoteChanges.clear();
    });
    try {
      ref.listen(authSessionProvider, (_, next) {
        final userId = next.value?.user?.id;
        unawaited(_bindUser(userId));
      }, fireImmediately: true);
    } on Object {
      // 测试或离线环境未注入认证会话时静默回退本地偏好。
    }
    return const DesktopAppearance();
  }

  Future<void> load() {
    if (_loaded) {
      return Future<void>.value();
    }
    return _loadFuture ??= _loadInternal();
  }

  Future<void> _loadInternal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!ref.mounted) {
        return;
      }
      _loaded = true;
      if (_localModified) {
        return;
      }
      state = DesktopAppearance(
        accent: DesktopAccent.fromName(prefs.getString(_accentKey)),
        ambient: (prefs.getDouble(_ambientKey) ?? 70).clamp(0, 100),
        reduceMotion: prefs.getBool(_reduceKey) ?? false,
        compact: prefs.getBool(_compactKey) ?? false,
        mobileChromeSolid: prefs.getBool(_mobileChromeSolidKey) ?? false,
        dynamicBg: prefs.getBool(_dynamicBgKey) ?? true,
        weatherFahrenheit: prefs.getBool(_weatherFahrenheitKey) ?? false,
      );
    } on Object {
      // 离线或无本地存储环境静默保留默认外观。
    } finally {
      _loadFuture = null;
    }
  }

  Future<void> setAccent(DesktopAccent accent) async {
    _localModified = true;
    state = state.copyWith(accent: accent);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_accentKey, accent.name);
    if (!ref.mounted) return;
    _scheduleRemotePatch(<String, dynamic>{'accent': accent.name});
  }

  Future<void> setAmbient(double value) async {
    final clamped = value.clamp(0, 100).toDouble();
    _localModified = true;
    state = state.copyWith(ambient: clamped);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_ambientKey, clamped);
    if (!ref.mounted) return;
    _scheduleRemotePatch(<String, dynamic>{'ambient': clamped});
  }

  Future<void> setReduceMotion(bool value) async {
    _localModified = true;
    state = state.copyWith(reduceMotion: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_reduceKey, value);
    if (!ref.mounted) return;
    _scheduleRemotePatch(<String, dynamic>{'reduceMotion': value});
  }

  Future<void> setCompact(bool value) async {
    _localModified = true;
    state = state.copyWith(compact: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_compactKey, value);
    if (!ref.mounted) return;
    _scheduleRemotePatch(<String, dynamic>{'compact': value});
  }

  Future<void> setMobileChromeSolid(bool value) async {
    _localModified = true;
    state = state.copyWith(mobileChromeSolid: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_mobileChromeSolidKey, value);
    if (!ref.mounted) return;
    _scheduleRemotePatch(<String, dynamic>{
      'surface': value ? 'solid' : 'glass',
    });
  }

  Future<void> setDynamicBg(bool value) async {
    _localModified = true;
    state = state.copyWith(dynamicBg: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_dynamicBgKey, value);
    if (!ref.mounted) return;
    _scheduleRemotePatch(<String, dynamic>{'dynamicBg': value});
  }

  Future<void> setWeatherFahrenheit(bool value) async {
    _localModified = true;
    state = state.copyWith(weatherFahrenheit: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_weatherFahrenheitKey, value);
    if (!ref.mounted) return;
    _scheduleRemotePatch(<String, dynamic>{'weatherFahrenheit': value});
  }

  /// 从远端重新同步外观偏好，并保留本地待提交变更。
  Future<void> refreshFromRemote() async {
    if (!ref.mounted) return;
    final userId = _activeUserId;
    final service = _tryReadSyncService();
    if (userId == null || service == null) return;
    try {
      final snapshot = await service.synchronize(
        userId: userId,
        scope: desktopAppearancePreferenceScope,
      );
      if (!ref.mounted ||
          _activeUserId != userId ||
          snapshot.preferences.isEmpty) {
        return;
      }
      final resolved = DesktopAppearance.fromPreferences(
        snapshot.preferences,
        fallback: state,
      );
      state = resolved;
      await _writeLocal(resolved);
    } on Object {
      // 网络断开或远端同步异常时静默保留本地偏好。
    }
  }

  Future<void> _bindUser(String? userId) async {
    final previousUserId = _lastBoundUserId;
    _activeUserId = userId;
    final generation = ++_loadGeneration;
    await load();
    if (!ref.mounted ||
        generation != _loadGeneration ||
        _activeUserId != userId) {
      return;
    }
    if (userId == null) {
      _syncDebounceTimer?.cancel();
      _pendingRemoteChanges.clear();
      return;
    }

    final service = _tryReadSyncService();
    if (service == null) {
      return;
    }
    try {
      final snapshot = await service.load(
        userId: userId,
        scope: desktopAppearancePreferenceScope,
      );
      if (!ref.mounted ||
          generation != _loadGeneration ||
          _activeUserId != userId) {
        return;
      }
      if (snapshot.preferences.isEmpty) {
        final switchedAccount =
            previousUserId != null && previousUserId != userId;
        _lastBoundUserId = userId;
        if (switchedAccount) {
          return;
        }
        await service.patch(
          userId: userId,
          scope: desktopAppearancePreferenceScope,
          changes: state.toJson(),
        );
        return;
      }
      _lastBoundUserId = userId;
      final resolved = DesktopAppearance.fromPreferences(
        snapshot.preferences,
        fallback: state,
      );
      state = resolved;
      await _writeLocal(resolved);
    } on Object {
      // 离线或无同步依赖注入时静默保留本地偏好。
    }
  }

  void _scheduleRemotePatch(Map<String, dynamic> changes) {
    if (!ref.mounted) return;
    final userId = _activeUserId;
    if (userId == null) {
      return;
    }
    _pendingRemoteChanges.addAll(changes);
    _syncDebounceTimer?.cancel();
    _syncDebounceTimer = Timer(_syncDebounce, () {
      if (!ref.mounted) return;
      unawaited(_flushRemotePatch(userId));
    });
  }

  Future<void> _flushRemotePatch(String userId) async {
    if (!ref.mounted ||
        _activeUserId != userId ||
        _pendingRemoteChanges.isEmpty) {
      return;
    }
    final service = _tryReadSyncService();
    if (service == null) {
      _pendingRemoteChanges.clear();
      return;
    }
    final payload = <String, dynamic>{
      'schemaVersion': 1,
      ..._pendingRemoteChanges,
    };
    _pendingRemoteChanges.clear();
    try {
      await service.patch(
        userId: userId,
        scope: desktopAppearancePreferenceScope,
        changes: payload,
      );
    } on Object {
      // 离线或远端失败时静默保留本地配置，由 pending 与下次同步收敛。
    }
  }

  PreferenceSyncService? _tryReadSyncService() {
    if (!ref.mounted) {
      return null;
    }
    try {
      return ref.read(preferenceSyncServiceProvider);
    } on Object {
      return null;
    }
  }

  Future<void> _writeLocal(DesktopAppearance appearance) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_accentKey, appearance.accent.name);
    await prefs.setDouble(_ambientKey, appearance.ambient);
    await prefs.setBool(_reduceKey, appearance.reduceMotion);
    await prefs.setBool(_compactKey, appearance.compact);
    await prefs.setBool(_mobileChromeSolidKey, appearance.mobileChromeSolid);
    await prefs.setBool(_dynamicBgKey, appearance.dynamicBg);
    await prefs.setBool(_weatherFahrenheitKey, appearance.weatherFahrenheit);
  }
}
