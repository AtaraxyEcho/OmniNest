import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/features/reader/application/reader_bookshelf_view_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SessionNotifier extends AuthSessionNotifier {
  _SessionNotifier(this.userId);

  String userId;

  @override
  Future<AuthSessionState> build() async => _stateFor(userId);

  void switchUser(String value) {
    userId = value;
    state = AsyncData(_stateFor(value));
  }

  AuthSessionState _stateFor(String value) => AuthSessionState(
    user: UserProfile(
      id: value,
      username: value,
      role: 'MEMBER',
      permissions: const {},
    ),
  );
}

void main() {
  test('书架搜索偏好按账号隔离且重启后仍使用稳定用户键', () async {
    SharedPreferences.setMockInitialValues({});
    final session = _SessionNotifier('account-a');
    final container = ProviderContainer.test(
      overrides: [authSessionProvider.overrideWith(() => session)],
    );
    addTearDown(container.dispose);

    await container.read(authSessionProvider.future);
    await container.read(readerBookshelfViewProvider.future);
    await container
        .read(readerBookshelfViewProvider.notifier)
        .setSearch('account-a-query');

    session.switchUser('account-b');
    final next = await container.read(readerBookshelfViewProvider.future);

    expect(next.search, isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString('reader.bookshelf.account-a.search'),
      'account-a-query',
    );
    expect(prefs.getString('reader.bookshelf.account-b.search'), isNull);
  });
}
