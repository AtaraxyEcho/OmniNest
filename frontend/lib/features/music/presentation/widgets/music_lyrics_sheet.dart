import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/platform/file_pick.dart';

/// LRC 行首时间标签：`[00:12.34]`、`[01:02:03]` 或连续多枚（翻译行常见）。
final RegExp _lrcTimestamp = RegExp(r'^\s*\[[^\]]*\]');

/// 单个歌词文件允许的最大字节数，与元数据编辑抽屉同一上限。
const int _maxLyricsBytes = 2 * 1024 * 1024;

/// 把 .lrc/.txt 正文切成歌词行：反复剥掉行首时间标签、去空白、丢空行。
///
/// 与原型 `NowPlaying.tsx:11` 的 `stripLrc` 同语义；抽成纯函数便于回归
/// 测试覆盖「连续时间标签」「CRLF」「纯时间轴空文件」这些边界。
List<String> stripLrcTimestamps(String body) {
  final lines = <String>[];
  for (final raw in body.split(RegExp(r'\r?\n'))) {
    var line = raw;
    while (_lrcTimestamp.hasMatch(line)) {
      line = line.replaceFirst(_lrcTimestamp, '');
    }
    final trimmed = line.trim();
    if (trimmed.isNotEmpty) {
      lines.add(trimmed);
    }
  }
  return lines;
}

/// 原型 `NowPlaying.tsx:14-37` 的 LyricsSheet：只上传文件、不做自由文本编辑。
///
/// 结构：拖拽式上传按钮 → 「预览 · N 行」+ 移除歌词 → 逐行编号列表 →
/// 取消/保存双钮。保存只在「换过文件或清空过歌词」后可用，避免把用户
/// 没动过的歌词原样回写一次。
Future<bool> showMusicLyricsSheet(
  BuildContext context, {
  required MusicTrack track,
}) async {
  final ambience = MobileSheetAmbience.capture(context);
  final saved = await showMobileModalSheet<bool>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    backgroundColor: context.env.sheetSolid,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder:
        (sheetContext) => MobileSheetSemantics(
          child: ambience.wrap(MusicLyricsSheet(track: track)),
        ),
  );
  return saved == true;
}

/// 歌词编辑面板主体；单独暴露便于 widget 测试直接挂载。
class MusicLyricsSheet extends ConsumerStatefulWidget {
  const MusicLyricsSheet({required this.track, super.key});

  final MusicTrack track;

  @override
  ConsumerState<MusicLyricsSheet> createState() => _MusicLyricsSheetState();
}

class _MusicLyricsSheetState extends ConsumerState<MusicLyricsSheet> {
  late List<String> _lines;

  /// 保留上传的原始带时间戳 LRC/YRC/ELRC 文本，避免保存时剥离时间戳导致同步歌词失效。
  late String _rawBody;
  String? _fileName;
  bool _changed = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _rawBody = widget.track.lyricsRaw ?? '';
    _lines = stripLrcTimestamps(_rawBody);
  }

  Future<void> _pickFile() async {
    final l10n = AppLocalizations.of(context);
    try {
      final picked = await FilePick.pickFiles(
        allowedExtensions: const ['lrc', 'txt'],
      );
      if (!mounted || picked.isEmpty) {
        return;
      }
      final file = picked.first;
      final bytes = await file.readBytes();
      if (!mounted) {
        return;
      }
      if (bytes.length > _maxLyricsBytes) {
        showOmniFeedback(
          context,
          l10n.musicLyricsTooLarge,
          severity: OmniFeedbackSeverity.warning,
        );
        return;
      }
      final body = utf8.decode(bytes, allowMalformed: true);
      final lines = stripLrcTimestamps(body);
      if (lines.isEmpty) {
        showOmniFeedback(
          context,
          l10n.musicLyricsNoLinesFound,
          severity: OmniFeedbackSeverity.warning,
        );
        return;
      }
      setState(() {
        _rawBody = body;
        _lines = lines;
        _fileName = file.name;
        _changed = true;
      });
    } on Object catch (error) {
      if (!mounted) return;
      // 绑定异常并接上可映射的原因，避免把内部类型原文抛给用户界面。
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.musicLyricsReadFailed, error),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  void _removeLyrics() {
    setState(() {
      _rawBody = '';
      _lines = <String>[];
      _fileName = null;
      _changed = true;
    });
  }

  Future<void> _save() async {
    if (!_changed || _saving) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() => _saving = true);
    try {
      await ref
          .read(musicCenterControllerProvider.notifier)
          .updateTrackMetadata(
            // title 是必填项：沿用当前曲名，避免编辑歌词时把它清空。
            trackId: widget.track.id,
            title: widget.track.title,
            lyricsRaw: _lines.isEmpty ? '' : _rawBody,
          );
      if (!mounted) return;
      showOmniFeedback(
        context,
        _lines.isEmpty ? l10n.musicLyricsRemoved : l10n.musicLyricsSaved,
        severity: OmniFeedbackSeverity.success,
      );
      Navigator.of(context).pop(true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.musicLyricsSheetTitle, error),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.85,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const MobileSheetDragHandle(topMargin: 10, bottomMargin: 4),
              MobileSheetTitleBar(
                eyebrow:
                    widget.track.artistName.isNotEmpty
                        ? widget.track.artistName
                        : l10n.moduleMusicTitle,
                title: l10n.musicLyricsSheetTitle,
                subtitle: widget.track.title,
                padding: const EdgeInsets.fromLTRB(20, 2, 14, 10),
              ),
              Divider(height: 1, color: env.line07),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: _LyricsDropTarget(
                  lines: _lines,
                  fileName: _fileName,
                  onTap: _pickFile,
                ),
              ),
              if (_lines.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 12, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${l10n.musicLyricsPreview} · '
                          '${l10n.musicLyricsLineCount(_lines.length)}',
                          style: TextStyle(
                            color: env.inkMuted,
                            fontSize: AppTypography.labelSmall,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _removeLyrics,
                        child: Text(
                          l10n.musicLyricsClear,
                          style: TextStyle(
                            fontSize: AppTypography.labelSmall,
                            color: env.statusDanger,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    itemCount: _lines.length,
                    itemBuilder:
                        (context, index) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 28,
                                child: Text(
                                  '${index + 1}',
                                  style: TextStyle(
                                    color: env.inkMuted,
                                    fontSize: AppTypography.labelMicro,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  _lines[index],
                                  style: TextStyle(
                                    fontFamily: AppTypography.serifFamily,
                                    fontFamilyFallback:
                                        AppTypography.serifFamilyFallback,
                                    color: env.ink,
                                    fontSize: AppTypography.bodyMedium,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                  ),
                ),
              ] else
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  child: Text(
                    l10n.musicNoLyrics,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: env.inkMuted,
                      fontSize: AppTypography.bodySmall,
                    ),
                  ),
                ),
              Divider(height: 1, color: env.line07),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: MobilePressable(
                        semanticLabel: l10n.musicCancel,
                        onTap: () => Navigator.of(context).pop(false),
                        child: Container(
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: env.surfaceTint,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            l10n.musicCancel,
                            style: TextStyle(
                              color: env.ink,
                              fontSize: AppTypography.bodySmall,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: MobilePressable(
                        semanticLabel: l10n.filesSave,
                        onTap: (_changed && !_saving) ? _save : null,
                        child: Opacity(
                          opacity: (_changed && !_saving) ? 1 : 0.4,
                          alwaysIncludeSemantics: true,
                          child: Container(
                            height: 44,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: env.accent,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              l10n.filesSave,
                              style: TextStyle(
                                color: env.onAccent,
                                fontSize: AppTypography.bodySmall,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 原型 `.lyr-drop`：加号图标舱 + 标题 + 文件名/格式提示。
class _LyricsDropTarget extends StatelessWidget {
  const _LyricsDropTarget({
    required this.lines,
    required this.fileName,
    required this.onTap,
  });

  final List<String> lines;
  final String? fileName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    return CustomPaint(
      foregroundPainter: _DashedRRectBorderPainter(
        color: env.line25,
        radius: 16,
      ),
      child: Material(
        color: env.surfaceTint,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: env.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Center(
                    child: OmniIcon(
                      icon: OmniIcons.plus,
                      size: 20,
                      color: env.accentInk,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        lines.isEmpty
                            ? l10n.musicLyricsUpload
                            : l10n.musicLyricsReplace,
                        style: TextStyle(
                          color: env.ink,
                          fontSize: AppTypography.bodySmall,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        fileName ?? l10n.musicLyricsSupportHint,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: env.inkMuted,
                          fontSize: AppTypography.labelMicro,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedRRectBorderPainter extends CustomPainter {
  const _DashedRRectBorderPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    final paint =
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2;
    const dashLen = 6.0;
    const gapLen = 4.0;
    for (final metric in path.computeMetrics()) {
      var dist = 0.0;
      while (dist < metric.length) {
        final next = (dist + dashLen).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(dist, next), paint);
        dist += dashLen + gapLen;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRectBorderPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
