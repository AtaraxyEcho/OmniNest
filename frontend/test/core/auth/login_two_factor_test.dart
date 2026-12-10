import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/core/auth/auth_client.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/core/auth/auth_session_store_base.dart';
import 'package:omninest/core/auth/login_page.dart';
import 'package:omninest/core/widgets/mobile_login_brand_mark.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

/// 登录页两步验证流测试：
/// - 密码登录返回挑战时切换到验证码面板且不落会话；
/// - 提交验证码后调用 verifyTwoFactor 并跳转门户。
class _FakeAuthClient extends AuthClient {
  _FakeAuthClient() : super(Dio(BaseOptions(validateStatus: (status) => true)));

  String? lastChallengeToken;
  String? lastCode;

  @override
  Future<AuthLoginResult> login({
    required String username,
    required String password,
  }) async {
    return AuthLoginResult(challenge: _verifyChallenge('challenge-token'));
  }

  @override
  Future<AuthTokenResponse> verifyTwoFactor({
    required String challengeToken,
    required String code,
  }) async {
    lastChallengeToken = challengeToken;
    lastCode = code;
    return AuthTokenResponse.fromJson(const {
      'tokenType': 'Bearer',
      'accessToken': 'access',
      'expiresAt': '2999-01-01T00:00:00Z',
      'refreshToken': 'refresh',
      'refreshExpiresAt': '2999-01-01T00:00:00Z',
      'user': {
        'id': 'u-1',
        'username': 'admin',
        'role': 'ADMIN',
        'roles': ['ADMIN'],
        'permissions': <String>[],
      },
    });
  }
}

AuthChallenge _verifyChallenge(String token) {
  return AuthChallenge.fromJson({
    'twoFactorRequired': true,
    'challengeToken': token,
    'challengeType': 'verify',
  });
}

/// 密码登录固定抛出指定异常的假客户端，用于错误文案映射测试。
class _ErrorAuthClient extends AuthClient {
  _ErrorAuthClient(this.error)
    : super(Dio(BaseOptions(validateStatus: (status) => true)));

  final DioException error;

  @override
  Future<AuthLoginResult> login({
    required String username,
    required String password,
  }) async {
    throw error;
  }
}

void main() {
  testWidgets('密码登录返回挑战时展示验证码面板且不再显示登录表单', (tester) async {
    final fake = _FakeAuthClient();
    await tester.pumpWidget(_host(fake));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'admin@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.tap(find.byType(FilledButton).first);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('twoFactorCodeField')), findsOneWidget);
    expect(find.byType(TextFormField), findsOneWidget);
    expect(fake.lastChallengeToken, isNull);
  });

  testWidgets('手机两步验证使用新版品牌卡并且六格验证码等宽', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final fake = _FakeAuthClient();
    await tester.pumpWidget(_host(fake));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), 'admin');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.tap(find.byType(FilledButton).first);
    await tester.pumpAndSettle();

    expect(find.byType(MobileLoginBrandMark), findsOneWidget);
    final cellWidths = [
      for (var i = 0; i < 6; i++)
        tester
            .getSize(find.byKey(ValueKey<String>('twoFactorCodeCell-$i')))
            .width,
    ];
    expect(cellWidths.toSet(), hasLength(1));
    expect(find.byKey(const Key('twoFactorCodeField')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('连接失败时登录页映射为连接错误文案', (tester) async {
    final fake = _ErrorAuthClient(
      DioException(
        requestOptions: RequestOptions(path: '/api/v1/auth/login'),
        type: DioExceptionType.connectionError,
      ),
    );
    await tester.pumpWidget(_host(fake));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'admin@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.tap(find.byType(FilledButton).first);
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Cannot connect to backend, please confirm the service is running',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('twoFactorCodeField')), findsNothing);
  });

  testWidgets('服务端返回 message 时登录页直接展示该文案', (tester) async {
    final fake = _ErrorAuthClient(
      DioException.badResponse(
        statusCode: 401,
        requestOptions: RequestOptions(path: '/api/v1/auth/login'),
        response: Response<dynamic>(
          requestOptions: RequestOptions(path: '/api/v1/auth/login'),
          data: {'message': '用户名或密码错误'},
        ),
      ),
    );
    await tester.pumpWidget(_host(fake));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'admin@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.tap(find.byType(FilledButton).first);
    await tester.pumpAndSettle();

    expect(find.text('用户名或密码错误'), findsOneWidget);
  });

  testWidgets('提交验证码后调用两步验证登录并跳转门户', (tester) async {
    final fake = _FakeAuthClient();
    await tester.pumpWidget(_host(fake));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'admin@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.tap(find.byType(FilledButton).first);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('twoFactorCodeField')),
      '123456',
    );
    await tester.pumpAndSettle();

    expect(fake.lastChallengeToken, 'challenge-token');
    expect(fake.lastCode, '123456');
    expect(find.byKey(const Key('portal-landing')), findsOneWidget);
  });
}

Widget _host(AuthClient client) {
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (_, _) => const LoginPage()),
      GoRoute(
        path: '/portal',
        builder:
            (_, _) => const Scaffold(
              key: Key('portal-landing'),
              body: SizedBox.expand(),
            ),
      ),
    ],
  );
  return ProviderScope(
    overrides: [
      authClientProvider.overrideWithValue(client),
      authSessionStoreProvider.overrideWithValue(MemoryAuthSessionStore()),
    ],
    child: MaterialApp.router(
      routerConfig: router,
      localizationsDelegates: kOmniNestLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    ),
  );
}
