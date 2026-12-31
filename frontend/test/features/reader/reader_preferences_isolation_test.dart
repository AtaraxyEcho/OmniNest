import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/features/reader/application/reader_preferences_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FixedAuthNotifier extends AuthSessionNotifier {
  _FixedAuthNotifier(this._state);

  final AuthSessionState _state;

  @override
  Future<AuthSessionState> build() async => _state;
}

AuthSessionState _authenticatedAs(String userId) {
  return AuthSessionState(
    user: UserProfile(
      id: userId,
      username: 'user_$userId',
      email: '$userId@example.com',
      displayName: 'User $userId',
      role: 'USER',
    ),
  );
}

void main() {
  test('阅读偏好按账号隔离，旧版共享键仅迁移一次后清除不跨账号泄露', () async {
    SharedPreferences.setMockInitialValues({
      'reader_view_settings': jsonEncode({'fontSize': 22.0, 'theme': 'sepia'}),
    });

    // 账号 A 登录：继承旧键并迁移至专属键，同时清理未分账号旧键。
    final containerA = ProviderContainer(
      overrides: [
        authSessionProvider.overrideWith(
          () => _FixedAuthNotifier(_authenticatedAs('user-a')),
        ),
      ],
    );
    addTearDown(containerA.dispose);
    final prefsA = await containerA.read(readerPreferencesProvider.future);
    expect(prefsA['fontSize'], 22.0);
    expect(prefsA['theme'], 'sepia');

    final store = await SharedPreferences.getInstance();
    expect(store.getString('reader_view_settings'), isNull);
    expect(store.getString('reader_view_settings_user-a'), isNotNull);

    // 账号 A 保存新设置，仅写入账号 A 专属键。
    await containerA.read(readerPreferencesProvider.notifier).save({
      'fontSize': 26.0,
    });
    expect(store.getString('reader_view_settings'), isNull);

    // 账号 B 登录：绝不继承账号 A 的字号与主题。
    final containerB = ProviderContainer(
      overrides: [
        authSessionProvider.overrideWith(
          () => _FixedAuthNotifier(_authenticatedAs('user-b')),
        ),
      ],
    );
    addTearDown(containerB.dispose);
    final prefsB = await containerB.read(readerPreferencesProvider.future);
    expect(prefsB, isEmpty);
  });
}
