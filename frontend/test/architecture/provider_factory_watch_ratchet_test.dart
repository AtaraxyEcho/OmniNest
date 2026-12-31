import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 顶层同步 Provider 工厂不得使用 `ref.read(...)` 捕获会话或 API/存储依赖。
///
/// 同步 Provider 在构建时若用 `ref.read` 捕获 `readerApiProvider`、`readerLocalStorageProvider`
/// 等上游 Provider，在切换账号或更新服务器配置导致上游重建时不会跟着重建，会造成跨账号
/// 数据串号（曾引发阅读器换号后继续读取旧账号加密密文/API 实例）。
void main() {
  final providerDecl = RegExp(
    r'final\s+\w+Provider\s*=\s*Provider(?:\.autoDispose)?<[^>]+>\(\s*\(ref\)\s*\{',
  );
  final staleReadPattern = RegExp(
    r'\bref\.read\(\s*(?:\w*(?:Api|Storage|Database|Repository|Client|Session|Cipher)Provider|sessionEpochProvider)\s*\)',
  );

  // 仅允许通过 ref.listen 持续追踪会话的协调器在初始化阶段读取一次初值。
  const allowedListenerSeedFiles = <String>{
    'lib/app/session/session_reset_coordinator.dart',
  };

  test('顶层同步 Provider 工厂必须用 ref.watch 订阅 API/存储/会话依赖', () {
    final violations = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) {
        continue;
      }
      final path = entity.path.replaceAll('\\', '/');
      if (path.contains('/app/l10n/') ||
          allowedListenerSeedFiles.contains(path)) {
        continue;
      }
      final source = entity.readAsStringSync();
      for (final match in providerDecl.allMatches(source)) {
        final bodyStart = match.end - 1;
        final bodyEnd = _matchingBrace(source, bodyStart);
        if (bodyEnd <= bodyStart) continue;
        final body = source.substring(bodyStart, bodyEnd + 1);
        for (final readMatch in staleReadPattern.allMatches(body)) {
          final absoluteOffset = bodyStart + readMatch.start;
          // 排除块闭包（ref.onDispose/ref.listen）及箭头函数回调（() => ref.read(...)）内的延迟读取。
          final prefix = body.substring(0, readMatch.start);
          if (_insideNestedCallback(prefix)) {
            continue;
          }
          final line = source.substring(0, absoluteOffset).split('\n').length;
          violations.add('$path:$line -> ${readMatch.group(0)}');
        }
      }
    }

    expect(
      violations,
      isEmpty,
      reason:
          '顶层同步 Provider 工厂中捕获会话/API/存储依赖必须使用 ref.watch，'
          '否则换号或重配服务器后仍持有过期实例：\n${violations.join('\n')}',
    );
  });
}

int _matchingBrace(String source, int openIndex) {
  var depth = 0;
  for (var i = openIndex; i < source.length; i++) {
    final ch = source[i];
    if (ch == '{') {
      depth++;
    } else if (ch == '}') {
      depth--;
      if (depth == 0) return i;
    }
  }
  return -1;
}

bool _insideNestedCallback(String prefix) {
  var depth = 0;
  for (var i = 0; i < prefix.length; i++) {
    if (prefix[i] == '{') {
      depth++;
    } else if (prefix[i] == '}') {
      depth--;
    }
  }
  if (depth > 1) {
    return true;
  }
  // 检测同一语句内的箭头闭包（如 `() => ref.read(...)` 或 `Set<String> readPermissions() => ref.read(...)`）。
  final lastStatementStart = prefix.lastIndexOf(';');
  final currentStatement =
      lastStatementStart >= 0
          ? prefix.substring(lastStatementStart + 1)
          : prefix;
  return currentStatement.contains('=>');
}
