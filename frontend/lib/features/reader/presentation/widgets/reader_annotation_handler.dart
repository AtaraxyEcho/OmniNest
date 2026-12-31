import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/widgets/workstation_dialog.dart';
import 'package:omninest/features/reader/application/reader_data_manager.dart';
import 'package:omninest/features/reader/domain/reader_highlight_palette.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_annotation_dialog.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_annotation_panel.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_snack_bar.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';
import 'package:omninest/features/reader/reader_debug_log.dart';

/// 计算新增/扩展高亮与已有重叠批注的智能合并区间与摘录文本。
///
/// 仅当新选区与重叠批注同色同样式时自动并集扩展，避免用户划选延伸时
/// 截断原有高亮前后文；换色或换样式则以用户新选区为准覆盖。
({int startOffset, int endOffset, String highlightText})
mergeOverlappingHighlightSpan({
  required String selectedText,
  required int startOffset,
  required int endOffset,
  required String color,
  required String style,
  required Iterable<ReaderAnnotation> overlapping,
}) {
  var mergedStart = startOffset;
  var mergedEnd = endOffset;
  var mergedText = selectedText;
  final normalizedColor = color.trim().toUpperCase();
  final normalizedStyle = ReaderAnnotationStyle.fromWire(style).wireValue;

  for (final existing in overlapping) {
    final sameColor = existing.color.trim().toUpperCase() == normalizedColor;
    final sameStyle = existing.annotationStyle.wireValue == normalizedStyle;
    if (!sameColor || !sameStyle) continue;

    final existingText = existing.highlightText;
    if (existing.startOffset < mergedStart && existingText != null) {
      final prefixLen = mergedStart - existing.startOffset;
      if (prefixLen > 0 && prefixLen <= existingText.length) {
        mergedText = existingText.substring(0, prefixLen) + mergedText;
        mergedStart = existing.startOffset;
      }
    }
    if (existing.endOffset > mergedEnd && existingText != null) {
      final suffixLen = existing.endOffset - mergedEnd;
      if (suffixLen > 0 && suffixLen <= existingText.length) {
        mergedText =
            mergedText +
            existingText.substring(existingText.length - suffixLen);
        mergedEnd = existing.endOffset;
      }
    }
  }
  return (
    startOffset: mergedStart,
    endOffset: mergedEnd,
    highlightText: mergedText,
  );
}

/// 阅读器批注操作辅助类。
///
/// 封装批注的加载、创建、编辑、删除和面板展示逻辑，
/// 从 reader_view_page.dart 中提取以控制文件行数。
/// 所有写操作通过 ReaderDataManager 实现离线优先。
class ReaderAnnotationHandler {
  ReaderAnnotationHandler({
    required this.itemId,
    required this.chapterId,
    required this.dataManager,
    required this.settings,
    required this.onAnnotationsChanged,
    this.onSelectAnnotation,
    this.chapters = const [],
  });

  final String itemId;
  String chapterId;
  final ReaderDataManager dataManager;
  ReaderViewSettings settings;
  final VoidCallback onAnnotationsChanged;

  /// 点按批注卡片时请求跳转到该批注的章节与章内偏移。
  final void Function(String? chapterId, int startOffset)? onSelectAnnotation;

  /// 章节列表，用于在全书批注模式下查找章节标题。
  List<ReaderChapter> chapters;

  List<ReaderAnnotation> _annotations = [];
  final Map<
    String,
    ({
      ReaderAnnotation annotation,
      int index,
      Timer timer,
      BuildContext context,
    })
  >
  _pendingDeletes = {};

  // 章节批注过滤结果缓存：以 _annotations 列表身份 + 章节为键。
  // 批注重载（新列表身份）或切章自然失效，调用方在整页重建时
  // 拿到稳定身份，下游 identical 判定生效、避免全章重投影。
  List<ReaderAnnotation>? _chapterFilterCache;
  List<ReaderAnnotation>? _chapterFilterSource;
  String? _chapterFilterId;

  List<ReaderAnnotation> get annotations => _annotations;

  List<ReaderAnnotation> get chapterAnnotations =>
      annotationsForChapter(chapterId);

  /// 指定章节的批注。
  List<ReaderAnnotation> annotationsForChapter(String id) {
    if (_chapterFilterSource == null ||
        !identical(_chapterFilterSource, _annotations) ||
        _chapterFilterId != id) {
      _chapterFilterSource = _annotations;
      _chapterFilterId = id;
      _chapterFilterCache =
          _annotations.where((a) => a.chapterId == id).toList();
    }
    return _chapterFilterCache!;
  }

  /// 更新当前章节，确保批注读写使用正在显示的章节。
  void updateChapter(String value) {
    chapterId = value;
  }

  /// 更新阅读设置，确保批注面板沿用当前主题。
  void updateSettings(ReaderViewSettings value) {
    settings = value;
  }

  /// 加载所有批注。
  Future<void> load() async {
    try {
      final loaded = await dataManager.loadAnnotations(itemId);
      final pendingIds = _pendingDeletes.keys.toSet();
      _annotations = loaded.where((a) => !pendingIds.contains(a.id)).toList();
      onAnnotationsChanged();
    } on Exception catch (e) {
      if (kDebugMode) {
        readerDebugLog('ReaderAnnotationHandler: annotation load failed: $e');
      }
    }
  }

  /// 查找与指定范围重叠的已有批注（用于替换高亮/批注）。
  ///
  /// chapterId 由调用方在入口原子捕获：await 窗口内连续滚动的锚点
  /// 收养会改写字段，旧章偏移的删除/写入不得漂移到新章。
  List<ReaderAnnotation> _findOverlapping(
    String chapterId,
    int startOffset,
    int endOffset,
  ) {
    return _annotations
        .where(
          (a) =>
              a.chapterId == chapterId &&
              a.startOffset < endOffset &&
              a.endOffset > startOffset,
        )
        .toList();
  }

  /// 合并被覆盖批注的备注，合并高亮时绝不静默抹除用户长笔记。
  String? _mergedNote(
    Iterable<ReaderAnnotation> overlapping, {
    String? primary,
  }) {
    final notes = <String>[
      if (primary != null && primary.trim().isNotEmpty) primary.trim(),
      ...overlapping
          .map((a) => a.note?.trim())
          .whereType<String>()
          .where((note) => note.isNotEmpty),
    ];
    return notes.isEmpty ? null : notes.join('\n\n');
  }

  /// 先建后删：创建失败时旧批注保持原样，成功后才清理被合并的旧记录。
  Future<Set<String>> _deleteAnnotations(
    Iterable<ReaderAnnotation> targets,
  ) async {
    final removed = <String>{};
    for (final annotation in targets) {
      try {
        await dataManager.deleteAnnotation(annotation.id);
        removed.add(annotation.id);
      } on Exception catch (e) {
        if (kDebugMode) {
          readerDebugLog(
            'ReaderAnnotationHandler: overlapping delete failed: $e',
          );
        }
      }
    }
    return removed;
  }

  /// 用内存结果立即驱动 UI；完整远端刷新仍由 load() 在适当入口执行。
  void _publish(List<ReaderAnnotation> annotations) {
    _annotations = annotations;
    onAnnotationsChanged();
  }

  /// 用户最近一次选择的高亮色与标注样式，作为下一次新建标注的默认值。
  String _preferredHighlightColor = ReaderHighlightPalette.defaultColor;
  String _preferredHighlightStyle = ReaderAnnotationStyle.highlight.wireValue;

  String get preferredColor => _preferredHighlightColor;
  String get preferredStyle => _preferredHighlightStyle;

  static const Duration _undoWindow = Duration(seconds: 6);

  /// 创建标注（高亮/直线/波浪线；保留被覆盖批注的已有备注，且先建后删防止异常丢数据）。
  Future<void> highlight(
    String selectedText,
    int startOffset,
    int endOffset,
    BuildContext context, {
    String? color,
    String? style,
  }) async {
    final effectiveColor = color ?? _preferredHighlightColor;
    final effectiveStyle =
        ReaderAnnotationStyle.fromWire(
          style ?? _preferredHighlightStyle,
        ).wireValue;
    if (color != null) {
      _preferredHighlightColor = color;
    }
    if (style != null) {
      _preferredHighlightStyle = effectiveStyle;
    }
    final chapter = chapterId;
    final overlapping = _findOverlapping(chapter, startOffset, endOffset);
    final mergedSpan = mergeOverlappingHighlightSpan(
      selectedText: selectedText,
      startOffset: startOffset,
      endOffset: endOffset,
      color: effectiveColor,
      style: effectiveStyle,
      overlapping: overlapping,
    );
    final preservedNote = _mergedNote(overlapping);
    try {
      final created = await dataManager.createAnnotation(
        itemId: itemId,
        chapterId: chapter,
        startOffset: mergedSpan.startOffset,
        endOffset: mergedSpan.endOffset,
        highlightText: mergedSpan.highlightText,
        note: preservedNote,
        color: effectiveColor,
        style: effectiveStyle,
      );
      final replacedIds = await _deleteAnnotations(overlapping);
      _publish([
        ..._annotations.where(
          (a) => a.id != created.id && !replacedIds.contains(a.id),
        ),
        created,
      ]);
      // 划线本身在正文已有即时的色带视觉反馈，静默生效不弹遮挡正文的 Toast，仅移动端给轻触觉。
      OmniHaptic.tap();
    } on Exception catch (e) {
      // 高亮是用户显式动作，失败必须可感知，否则用户误以为已保存。
      if (kDebugMode) {
        readerDebugLog(
          'ReaderAnnotationHandler: highlight creation failed: $e',
        );
      }
      if (context.mounted) {
        showReaderSnackBar(
          context,
          AppLocalizations.of(context).readerAnnotationSaveFailed,
        );
      }
    }
  }

  /// 将批注颜色字符串解析为 Color，无效值回退为黄色。
  ///
  /// 供 [ReaderViewContent] 等外部组件调用以避免重复实现。
  static Color parseAnnotationColor(String? colorStr) {
    if (colorStr == null || colorStr.isEmpty) return Colors.yellow;
    try {
      final hex = colorStr.replaceFirst('#', '');
      return Color(int.parse('FF$hex', radix: 16));
    } catch (_) {
      return Colors.yellow;
    }
  }

  /// 批注存色可能为空或损坏；合法十六进制一律保留（含历史旧 5 色，编辑备注
  /// 不得静默改色），只有空值与损坏值才回落批注默认色。
  static final RegExp _hexColorPattern = RegExp(r'^#[0-9A-Fa-f]{6}$');

  static String _presetColorOrDefault(String? color) {
    final value = color?.trim();
    if (value == null || !_hexColorPattern.hasMatch(value)) {
      return '#E0E0E0';
    }
    return value.toUpperCase();
  }

  /// 选区浮条内联批注直存接口（不弹模态框，对齐样例 `.sel-pop .note-box`）。
  Future<void> annotateInline({
    required String selectedText,
    required int startOffset,
    required int endOffset,
    required String note,
    required BuildContext context,
    String? color,
    String? style,
  }) async {
    final trimmedNote = note.trim();
    if (trimmedNote.isEmpty) return;
    final chapter = chapterId;
    final effectiveColor = color ?? _preferredHighlightColor;
    final effectiveStyle =
        ReaderAnnotationStyle.fromWire(
          style ?? _preferredHighlightStyle,
        ).wireValue;
    if (color != null) {
      _preferredHighlightColor = color;
    }
    if (style != null) {
      _preferredHighlightStyle = effectiveStyle;
    }
    final overlapping = _findOverlapping(chapter, startOffset, endOffset);
    final mergedSpan = mergeOverlappingHighlightSpan(
      selectedText: selectedText,
      startOffset: startOffset,
      endOffset: endOffset,
      color: effectiveColor,
      style: effectiveStyle,
      overlapping: overlapping,
    );
    final mergedNote = _mergedNote(overlapping, primary: trimmedNote);
    try {
      final created = await dataManager.createAnnotation(
        itemId: itemId,
        chapterId: chapter,
        startOffset: mergedSpan.startOffset,
        endOffset: mergedSpan.endOffset,
        highlightText: mergedSpan.highlightText,
        note: mergedNote,
        color: effectiveColor,
        style: effectiveStyle,
      );
      final replacedIds = await _deleteAnnotations(overlapping);
      _publish([
        ..._annotations.where(
          (a) => a.id != created.id && !replacedIds.contains(a.id),
        ),
        created,
      ]);
      // 划线本身在正文已有即时的色带视觉反馈，静默生效不弹遮挡正文的 Toast，仅移动端给轻触觉。
      OmniHaptic.tap();
    } on Exception catch (e) {
      if (kDebugMode) {
        readerDebugLog('ReaderAnnotationHandler: inline annotate failed: $e');
      }
      if (context.mounted) {
        showReaderSnackBar(
          context,
          AppLocalizations.of(context).readerAnnotationSaveFailed,
        );
      }
    }
  }

  /// 创建批注（弹出输入弹窗）。
  Future<void> annotate(
    String selectedText,
    int startOffset,
    int endOffset,
    BuildContext context, {
    String? style,
  }) async {
    // 弹窗 await 窗口长，章节归属必须在此刻原子捕获。
    final chapter = chapterId;
    final l10n = AppLocalizations.of(context);
    final initialStyle =
        ReaderAnnotationStyle.fromWire(
          style ?? _preferredHighlightStyle,
        ).wireValue;

    final result = await showReaderAnnotationEditor(
      context: context,
      title: l10n.readerAddAnnotation,
      quote: selectedText,
      palette: settings.palette,
      initialColor: _preferredHighlightColor,
      initialStyle: initialStyle,
      requireNote: true,
    );

    if (result != null) {
      _preferredHighlightColor = result.color;
      _preferredHighlightStyle = result.style;
      final overlapping = _findOverlapping(chapter, startOffset, endOffset);
      try {
        final created = await dataManager.createAnnotation(
          itemId: itemId,
          chapterId: chapter,
          startOffset: startOffset,
          endOffset: endOffset,
          highlightText: selectedText,
          note: _mergedNote(overlapping, primary: result.note),
          color: result.color,
          style: result.style,
        );
        final replacedIds = await _deleteAnnotations(overlapping);
        _publish([
          ..._annotations.where(
            (a) => a.id != created.id && !replacedIds.contains(a.id),
          ),
          created,
        ]);
      } on Exception catch (e) {
        // 批注是用户显式动作，失败必须可感知，否则用户误以为已保存。
        if (kDebugMode) {
          readerDebugLog(
            'ReaderAnnotationHandler: annotation creation failed: $e',
          );
        }
        if (context.mounted) {
          showReaderSnackBar(
            context,
            AppLocalizations.of(context).readerAnnotationSaveFailed,
          );
        }
      }
    }
  }

  /// 删除批注：含笔记时先确认，随后进入 6 秒可撤销的软删除窗口。
  Future<void> delete(ReaderAnnotation annotation, BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final hasNote = annotation.note?.trim().isNotEmpty == true;
    if (hasNote) {
      final confirmed = await showWorkstationConfirmDialog(
        context,
        title: l10n.readerDeleteAnnotation,
        message: l10n.readerDeleteAnnotationNoteConfirm,
        confirmLabel: l10n.readerDeleteAnnotation,
        destructive: true,
      );
      if (!confirmed || !context.mounted) {
        return;
      }
    }
    await _commitAllPendingDeletes();
    if (!context.mounted) {
      return;
    }
    final index = _annotations.indexWhere((a) => a.id == annotation.id);
    if (index < 0) {
      return;
    }
    _pendingDeletes[annotation.id] = (
      annotation: annotation,
      index: index,
      timer: Timer(_undoWindow, () => unawaited(_commitDelete(annotation.id))),
      context: context,
    );
    _publish(_annotations.where((a) => a.id != annotation.id).toList());
    showReaderSnackBar(
      context,
      l10n.readerAnnotationDeleted,
      duration: _undoWindow,
      action: SnackBarAction(
        label: l10n.readerUndo,
        onPressed: () => undoDelete(annotation.id),
      ),
    );
  }

  /// 6 秒窗口内撤销：不写数据库、不请求网络。
  void undoDelete(String annotationId) {
    final pending = _pendingDeletes.remove(annotationId);
    if (pending == null) {
      return;
    }
    pending.timer.cancel();
    final restored = [..._annotations];
    restored.insert(
      pending.index.clamp(0, restored.length),
      pending.annotation,
    );
    _publish(restored);
  }

  Future<void> _commitAllPendingDeletes() async {
    for (final id in _pendingDeletes.keys.toList()) {
      await _commitDelete(id);
    }
  }

  Future<void> _commitDelete(String annotationId) async {
    final pending = _pendingDeletes.remove(annotationId);
    if (pending == null) {
      return;
    }
    pending.timer.cancel();
    try {
      await dataManager.deleteAnnotation(annotationId);
    } on Exception catch (e) {
      if (kDebugMode) {
        readerDebugLog('ReaderAnnotationHandler: annotation delete failed: $e');
      }
      final restored = [..._annotations];
      restored.insert(
        pending.index.clamp(0, restored.length),
        pending.annotation,
      );
      _publish(restored);
      if (pending.context.mounted) {
        showReaderSnackBar(
          pending.context,
          AppLocalizations.of(pending.context).readerAnnotationDeleteFailed,
        );
      }
    }
  }

  /// 页面销毁时立即提交未到期的软删除，避免记录只留在内存。
  void dispose() {
    for (final id in _pendingDeletes.keys.toList()) {
      unawaited(_commitDelete(id));
    }
  }

  /// 原地切换标注颜色或样式，保留原备注、偏移与乐观锁版本号。
  Future<void> updateAppearance(
    ReaderAnnotation annotation,
    BuildContext context, {
    String? color,
    String? style,
  }) async {
    final nextColor = color ?? annotation.color;
    final nextStyle =
        style != null
            ? ReaderAnnotationStyle.fromWire(style).wireValue
            : annotation.style;
    if (color != null) {
      _preferredHighlightColor = color;
    }
    if (style != null) {
      _preferredHighlightStyle = nextStyle;
    }
    try {
      await dataManager.updateAnnotation(
        annotationId: annotation.id,
        note: annotation.note,
        color: nextColor,
        style: nextStyle,
      );
      _publish([
        for (final item in _annotations)
          if (item.id == annotation.id)
            ReaderAnnotation(
              id: item.id,
              readerItemId: item.readerItemId,
              startOffset: item.startOffset,
              endOffset: item.endOffset,
              chapterId: item.chapterId,
              highlightText: item.highlightText,
              note: item.note,
              color: nextColor,
              style: nextStyle,
              createdAt: item.createdAt,
              version: item.version,
            )
          else
            item,
      ]);
    } on Exception catch (e) {
      if (kDebugMode) {
        readerDebugLog(
          'ReaderAnnotationHandler: annotation appearance update failed: $e',
        );
      }
      if (context.mounted) {
        showReaderSnackBar(
          context,
          AppLocalizations.of(context).readerAnnotationSaveFailed,
        );
      }
    }
  }

  /// 原地切换高亮颜色，保留原备注、样式与选区偏移。
  Future<void> updateColor(
    ReaderAnnotation annotation,
    String color,
    BuildContext context,
  ) => updateAppearance(annotation, context, color: color);

  /// 原地切换标注样式（高亮 / 直线 / 波浪），保留原备注与颜色。
  Future<void> updateStyle(
    ReaderAnnotation annotation,
    String style,
    BuildContext context,
  ) => updateAppearance(annotation, context, style: style);

  /// 编辑批注的备注、高亮色与样式；把备注清空即等于取消附注，保留标注本体。
  Future<void> edit(ReaderAnnotation annotation, BuildContext context) async {
    final l10n = AppLocalizations.of(context);

    final result = await showReaderAnnotationEditor(
      context: context,
      title: l10n.readerEditAnnotation,
      palette: settings.palette,
      quote: annotation.highlightText,
      initialNote: annotation.note,
      initialColor: _presetColorOrDefault(annotation.color),
      initialStyle: annotation.style,
    );

    if (result != null) {
      _preferredHighlightColor = result.color;
      _preferredHighlightStyle = result.style;
      try {
        await dataManager.updateAnnotation(
          annotationId: annotation.id,
          note: result.note,
          color: result.color,
          style: result.style,
        );
        _publish([
          for (final item in _annotations)
            if (item.id == annotation.id)
              ReaderAnnotation(
                id: item.id,
                readerItemId: item.readerItemId,
                startOffset: item.startOffset,
                endOffset: item.endOffset,
                chapterId: item.chapterId,
                highlightText: item.highlightText,
                note: result.note,
                color: result.color,
                style: result.style,
                createdAt: item.createdAt,
                version: item.version,
              )
            else
              item,
        ]);
      } on Exception catch (e) {
        // 编辑是用户显式动作，失败必须可感知，否则用户以为清空已生效。
        if (kDebugMode) {
          readerDebugLog('ReaderAnnotationHandler: annotation edit failed: $e');
        }
        if (context.mounted) {
          showReaderSnackBar(
            context,
            AppLocalizations.of(context).readerAnnotationSaveFailed,
          );
        }
      }
    }
  }

  /// 构建由阅读器自适应面板承载的批注内容。
  Widget buildPanel(
    BuildContext context, {
    List<ReaderBookmark> bookmarks = const [],
    ValueChanged<ReaderBookmark>? onSelectBookmark,
    ValueChanged<ReaderBookmark>? onDeleteBookmark,
    VoidCallback? onAddBookmark,
    bool isBookmarked = false,
    ValueChanged<String>? onChangeInlineAnnotationMode,
    ValueChanged<bool>? onToggleInlineAnnotations,
    bool allowMarginMode = true,
    bool marginFallsBackToInterlinear = false,
  }) {
    return ReaderAnnotationPanel(
      annotations: chapterAnnotations,
      allAnnotations: _annotations,
      chapters: chapters,
      settings: settings,
      bookmarks: bookmarks,
      onSelectBookmark: onSelectBookmark,
      onDeleteBookmark: onDeleteBookmark,
      onAddBookmark: onAddBookmark,
      isBookmarked: isBookmarked,
      onChangeInlineAnnotationMode: onChangeInlineAnnotationMode,
      onToggleInlineAnnotations: onToggleInlineAnnotations,
      allowMarginMode: allowMarginMode,
      marginFallsBackToInterlinear: marginFallsBackToInterlinear,
      onDelete: (annotation) async {
        await delete(annotation, context);
      },
      onEdit: (annotation) {
        edit(annotation, context);
      },
      onSelect:
          onSelectAnnotation == null
              ? null
              : (annotation) => onSelectAnnotation!(
                annotation.chapterId,
                annotation.startOffset,
              ),
    );
  }
}
