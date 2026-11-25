import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:omninest/app/l10n/app_localizations_en.dart';
import 'package:omninest/app/l10n/app_localizations_zh.dart';
import 'package:omninest/core/errors/app_exception.dart';
import 'package:omninest/core/errors/error_codes.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/features/admin/application/admin_user_controller.dart';
import 'package:omninest/features/admin/data/admin_user_api.dart';
import 'package:omninest/features/admin/domain/admin_user.dart';

class _MockAdminUserApi extends Mock implements AdminUserApi {}

void main() {
  const user = AdminUser(
    id: 'user-1',
    username: 'member-1',
    status: 'ACTIVE',
    role: 'MEMBER',
    roles: {'MEMBER'},
    permissions: {'file:read'},
    quotaBytes: 1024,
    usedBytes: 512,
  );

  late _MockAdminUserApi api;

  setUp(() {
    api = _MockAdminUserApi();
    when(
      () => api.listUsers(
        page: any(named: 'page'),
        size: any(named: 'size'),
        query: any(named: 'query'),
        role: any(named: 'role'),
        sort: any(named: 'sort'),
        dir: any(named: 'dir'),
      ),
    ).thenAnswer((_) async => (items: <AdminUser>[user], total: 1));
  });

  ProviderContainer buildContainer({String? currentUserId}) {
    final container = ProviderContainer.test(
      overrides: [
        adminUserApiProvider.overrideWithValue(api),
        adminCurrentUserIdProvider.overrideWithValue(currentUserId),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('自重置在应用层抛出 FORBIDDEN，API 与列表刷新均为零调用', () async {
    final container = buildContainer(currentUserId: 'admin-1');
    final controller = container.read(adminUserControllerProvider.notifier);
    await container.read(adminUserControllerProvider.future);

    await expectLater(
      controller.resetUserPassword(
        userId: 'admin-1',
        newPassword: 'test-new-password-value',
        requirePasswordChange: true,
      ),
      throwsA(
        isA<AppException>()
            .having((error) => error.code, 'code', AppErrorCodes.forbidden)
            .having(
              (error) => errorReason(error, AppLocalizationsZh()),
              'zhMessage',
              '没有权限执行该操作',
            )
            .having(
              (error) => errorReason(error, AppLocalizationsEn()),
              'enMessage',
              'Not allowed to perform this action',
            ),
      ),
    );

    verifyNever(
      () => api.resetUserPassword(
        userId: any(named: 'userId'),
        newPassword: any(named: 'newPassword'),
        requirePasswordChange: any(named: 'requirePasswordChange'),
      ),
    );
    verify(
      () => api.listUsers(
        page: 0,
        size: AdminUserState.defaultPageSize,
        query: '',
        role: 'ALL',
        sort: 'username',
        dir: 'asc',
      ),
    ).called(1);
  });

  test('重置其他用户透传参数并在成功后刷新当前页', () async {
    when(
      () => api.resetUserPassword(
        userId: 'user-2',
        newPassword: 'test-new-password-value',
        requirePasswordChange: false,
      ),
    ).thenAnswer((_) async {});
    final container = buildContainer(currentUserId: 'admin-1');
    final controller = container.read(adminUserControllerProvider.notifier);
    await container.read(adminUserControllerProvider.future);

    await controller.resetUserPassword(
      userId: 'user-2',
      newPassword: 'test-new-password-value',
      requirePasswordChange: false,
    );

    verify(
      () => api.resetUserPassword(
        userId: 'user-2',
        newPassword: 'test-new-password-value',
        requirePasswordChange: false,
      ),
    ).called(1);
    verify(
      () => api.listUsers(
        page: 0,
        size: AdminUserState.defaultPageSize,
        query: '',
        role: 'ALL',
        sort: 'username',
        dir: 'asc',
      ),
    ).called(2);
  });
}
