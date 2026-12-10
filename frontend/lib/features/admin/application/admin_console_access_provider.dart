import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/features/admin/domain/admin_console_access.dart';

/// 当前会话是否可进入系统管理台。
///
/// 移动端由 `AdminMobileLitePage` 承接精简管理台（Overview / Tasks / Security / Config），
/// 宽屏与桌面端承接完整管理台，两者统一由角色与权限判定准入。
final canAccessAdminConsoleProvider = Provider<bool>((ref) {
  final session = ref.watch(authSessionProvider).value;
  return canAccessAdminConsoleUser(session?.user);
});
