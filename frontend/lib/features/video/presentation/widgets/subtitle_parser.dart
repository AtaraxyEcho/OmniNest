// 字幕解析工具 — 支持 WebVTT / SRT / ASS 格式

import 'package:flutter/foundation.dart';

/// 超过该字符数的字幕放到后台 isolate 解析。
///
/// ASS 整集按行展开后有上万条 cue，主线程一次跑完会吃掉整帧预算，
/// 表现为导入字幕时画面卡一下；小字幕同步解析，省掉 isolate 启动开销。
const int subtitleBackgroundParseThreshold = 64 * 1024;

class SubtitleCue {
  const SubtitleCue({
    required this.startMs,
    required this.endMs,
    required this.text,
  });

  final int startMs;
  final int endMs;
  final String text;
}

/// 解析字幕内容，自动识别 WebVTT / SRT / ASS 格式
List<SubtitleCue> parseSubtitleContent(String content) {
  final trimmed = content.trim();
  if (trimmed.isEmpty) return [];
  // ASS/SSA 格式：[Script Info] / [V4+ Styles] / [Events] 段标识
  if (trimmed.contains('[Script Info]') ||
      trimmed.contains('[V4+ Styles]') ||
      trimmed.contains('[Events]')) {
    return parseASS(trimmed);
  }
  // SRT 格式：纯数字序号开头 + 逗号分隔的时间码
  // WebVTT 格式：WEBVTT 开头 或 --> 分隔的时间码
  return parseWebVTTOrSRT(trimmed);
}

/// 按体积选择解析线程：大字幕走 [compute]，小字幕留在当前线程。
///
/// 返回的 [SubtitleCue] 只含值字段，可跨 isolate 传递。
Future<List<SubtitleCue>> parseSubtitleContentAsync(String content) async {
  final trimmed = content.trim();
  if (trimmed.isEmpty) {
    return const [];
  }
  if (trimmed.length <= subtitleBackgroundParseThreshold) {
    return parseSubtitleContent(trimmed);
  }
  return compute(parseSubtitleContent, trimmed);
}

/// 解析 WebVTT / SRT 格式（两者结构几乎一致，仅时间码分隔符不同）
List<SubtitleCue> parseWebVTTOrSRT(String content) {
  final cues = <SubtitleCue>[];
  final blocks = content.split(RegExp(r'\r?\n[ \t]*\r?\n'));
  for (final block in blocks) {
    final lines = block.trim().split(RegExp(r'\r?\n'));
    if (lines.length < 2) continue;
    // 查找时间码行（包含 "-->" 的行）
    int timeLineIndex = -1;
    for (int i = 0; i < lines.length; i++) {
      if (lines[i].contains('-->')) {
        timeLineIndex = i;
        break;
      }
    }
    if (timeLineIndex < 0) continue;
    final timeParts = lines[timeLineIndex].split('-->');
    if (timeParts.length != 2) continue;
    final startToken = timeParts[0].trim().split(RegExp(r'\s+')).first;
    // WebVTT 允许结束时间后附带 align/line/position 等定位设置，需剥离后再解析时间码。
    final endToken = timeParts[1].trim().split(RegExp(r'\s+')).first;
    final startMs = parseSubtitleTime(startToken);
    final endMs = parseSubtitleTime(endToken);
    if (startMs < 0 || endMs < 0 || endMs < startMs) continue;
    // 文本行：跳过时间码之后的内容，去除 HTML/VTT/SRT 标签并还原常见实体
    final textLines = lines.sublist(timeLineIndex + 1);
    final text = textLines
        .map(
          (l) =>
              _unescapeSubtitleEntities(
                l
                    .replaceAll(RegExp(r'<[^>]+>'), '')
                    .replaceAll(RegExp(r'\{\\[^}]*\}'), ''),
              ).trim(),
        )
        .where((l) => l.isNotEmpty)
        .join('\n');
    if (text.isNotEmpty) {
      cues.add(SubtitleCue(startMs: startMs, endMs: endMs, text: text));
    }
  }
  cues.sort((a, b) => a.startMs.compareTo(b.startMs));
  return cues;
}

/// 解析 ASS/SSA 格式字幕
List<SubtitleCue> parseASS(String content) {
  final cues = <SubtitleCue>[];
  final lines = content.split(RegExp(r'\r?\n'));
  // 找到 [Events] 段并只读取该段内的 Format 与 Dialogue，避免被后续段（如 [Fonts]）干扰。
  int eventsStart = -1;
  int eventsEnd = lines.length;
  String format = 'Start,End,Style,Name,MarginL,MarginR,MarginV,Effect,Text';
  for (int i = 0; i < lines.length; i++) {
    final trimmed = lines[i].trim();
    if (trimmed.equalsIgnoreAsciiCase('[Events]')) {
      eventsStart = i;
      continue;
    }
    if (eventsStart >= 0) {
      if (trimmed.startsWith('[') && trimmed.endsWith(']')) {
        eventsEnd = i;
        break;
      }
      if (trimmed.startsWith('Format:')) {
        format = trimmed.substring(7).trim();
      }
    }
  }
  if (eventsStart < 0) return cues;
  final formatFields =
      format.split(',').map((f) => f.trim().toLowerCase()).toList();
  final startIndex = formatFields.indexOf('start');
  final endIndex = formatFields.indexOf('end');
  final textIndex = formatFields.indexOf('text');
  if (startIndex < 0 || endIndex < 0 || textIndex < 0) return cues;
  for (int i = eventsStart + 1; i < eventsEnd; i++) {
    final line = lines[i].trim();
    if (!line.startsWith('Dialogue:')) continue;
    // "Dialogue:" 长度为 9，兼容无空格的 "Dialogue:0,..." 写法。
    final data = line.substring(9).trim();
    // 严格按 textIndex 次逗号切分，Text 字段内部任意逗号/括号均原样保留。
    final parts = <String>[];
    int lastSplit = 0;
    for (int j = 0; j < data.length && parts.length < textIndex; j++) {
      if (data[j] == ',') {
        parts.add(data.substring(lastSplit, j));
        lastSplit = j + 1;
      }
    }
    parts.add(data.substring(lastSplit));
    if (parts.length <= textIndex) continue;
    final startMs = parseASSTime(parts[startIndex].trim());
    final endMs = parseASSTime(parts[endIndex].trim());
    if (startMs < 0 || endMs < 0 || endMs < startMs) continue;
    final rawText = parts[textIndex].trim();
    // 跳过 ASS 矢量绘图命令（如 {\p1}m 0 0 l ...），防止原始路径坐标当台词显示。
    if (RegExp(r'\{[^}]*\\p[1-9]').hasMatch(rawText)) {
      continue;
    }
    final text =
        rawText
            .replaceAll(RegExp(r'\{[^}]*\}'), '')
            .replaceAll('\\N', '\n')
            .replaceAll('\\n', '\n')
            .replaceAll('\\h', ' ')
            .trim();
    if (text.isNotEmpty) {
      cues.add(SubtitleCue(startMs: startMs, endMs: endMs, text: text));
    }
  }
  // ASS 经常按样式/图层分组而非时间顺序排列，排序后才能配合二分查找定位。
  cues.sort((a, b) => a.startMs.compareTo(b.startMs));
  return cues;
}

String _unescapeSubtitleEntities(String input) {
  if (!input.contains('&')) {
    return input;
  }
  return input
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&apos;', "'")
      .replaceAll('&amp;', '&');
}

extension on String {
  bool equalsIgnoreAsciiCase(String other) =>
      toLowerCase() == other.toLowerCase();
}

/// 解析字幕时间码，支持 WebVTT 点分隔（HH:MM:SS.mmm）和 SRT 逗号分隔（HH:MM:SS,mmm）
int parseSubtitleTime(String time) {
  final normalized = time.replaceAll(',', '.');
  final parts = normalized.split(':');
  if (parts.length < 2 || parts.length > 3) return -1;
  try {
    if (parts.length == 3) {
      final h = int.parse(parts[0]);
      final m = int.parse(parts[1]);
      final seconds = double.parse(parts[2]);
      if (h < 0 ||
          m < 0 ||
          seconds < 0 ||
          seconds.isNaN ||
          seconds.isInfinite) {
        return -1;
      }
      return ((h * 3600 + m * 60) * 1000 + (seconds * 1000)).round();
    } else {
      final m = int.parse(parts[0]);
      final seconds = double.parse(parts[1]);
      if (m < 0 || seconds < 0 || seconds.isNaN || seconds.isInfinite) {
        return -1;
      }
      return (m * 60 * 1000 + (seconds * 1000)).round();
    }
  } catch (_) {
    return -1;
  }
}

/// 解析 ASS 时间码（H:MM:SS.cc，兼容 1~3 位小数精度）
int parseASSTime(String time) {
  final parts = time.split(':');
  if (parts.length != 3) return -1;
  try {
    final h = int.parse(parts[0]);
    final m = int.parse(parts[1]);
    final secParts = parts[2].split('.');
    final s = int.parse(secParts[0]);
    if (h < 0 || m < 0 || s < 0) return -1;
    var ms = 0;
    if (secParts.length > 1 && secParts[1].isNotEmpty) {
      final frac = secParts[1].padRight(3, '0').substring(0, 3);
      ms = int.parse(frac);
    }
    return (h * 3600 + m * 60 + s) * 1000 + ms;
  } catch (_) {
    return -1;
  }
}
