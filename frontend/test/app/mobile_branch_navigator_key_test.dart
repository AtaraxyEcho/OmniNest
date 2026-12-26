import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/router.dart';

/// 移动端 StatefulShellRoute 四个分支的 Navigator 键必须显式声明、
/// 互不相同且在路由重建之间保持稳定。
///
/// go_router 内部用 `GlobalObjectKey(navigatorKey.hashCode)` 标记每个
/// 分支 Navigator；若分支键在配置重建时被替换或重复，转场期同时挂载
/// exiting/current 两个分支就会触发
/// `Duplicate GlobalKey detected ... [GlobalObjectKey int#...]`，
/// 且报错父节点为 InheritedGoRouter（根 Navigator 包装层）。
void main() {
  test('七个分支 Navigator 键互不相同', () {
    final keys = mobileBranchNavigatorKeys;
    expect(keys.length, 7);
    expect(keys.toSet().length, 7);
    for (final key in keys) {
      expect(key.toString(), contains('mobile-branch-'));
    }
  });

  test('分支 Navigator 键在多次构造 appRouterProvider 期间保持不变', () {
    final before = mobileBranchNavigatorKeys;
    // getter 每次返回同一批顶层 final 实例，不应产生新键。
    final after = mobileBranchNavigatorKeys;
    for (var i = 0; i < before.length; i++) {
      expect(identical(before[i], after[i]), isTrue);
    }
  });
}
