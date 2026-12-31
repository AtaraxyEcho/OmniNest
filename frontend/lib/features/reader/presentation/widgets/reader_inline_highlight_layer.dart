import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart' show PointerHoverEvent, kPrimaryButton;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/animated_switcher_semantics.dart';
import 'package:omninest/features/reader/application/reader_tts_playback_controller.dart';
import 'package:omninest/features/reader/domain/reader_highlight_palette.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_annotation_handler.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_interaction_gate.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_reading_palette.dart';

/// 根据纸面明暗将柔和荧光色校准为钢笔/朱批级清晰墨色（专用于直线、波浪线、旁批与夹批竖线）。
///
/// 浅色/护眼纸面上，荧光底色原本是低饱和淡彩，直接做 1.7px 细线会偏淡发虚；
/// 适度压暗明度并微提饱和度后，即可呈现类似古籍朱砂/靛蓝/石绿/赭黄的锐利笔触。
Color resolveAnnotationInkColor(Color baseColor, {required bool isDark}) {
  final hsl = HSLColor.fromColor(baseColor);
  if (isDark) {
    return hsl
        .withLightness((hsl.lightness + 0.04).clamp(0.56, 0.82))
        .withSaturation((hsl.saturation + 0.06).clamp(0.32, 0.78))
        .toColor();
  }
  return hsl
      .withLightness((hsl.lightness - 0.17).clamp(0.32, 0.58))
      .withSaturation((hsl.saturation + 0.10).clamp(0.34, 0.76))
      .toColor();
}

/// 调制 TTS 阅读内跟随高亮的通透柔光色，避免低明度强调色直接叠加暖黄纸面产生发灰脏感。
Color _resolveTtsGlowColor(Color accentColor, {required bool isDark}) {
  final hsl = HSLColor.fromColor(accentColor);
  if (isDark) {
    return hsl
        .withLightness(hsl.lightness.clamp(0.58, 0.78))
        .withSaturation(hsl.saturation.clamp(0.30, 0.62))
        .toColor();
  }
  return hsl
      .withLightness(math.max(hsl.lightness, 0.50).clamp(0.50, 0.64))
      .withSaturation(hsl.saturation.clamp(0.34, 0.58))
      .toColor();
}

/// 根据纸面明暗为水彩涂色高亮调制通透颜料色，避免在暖黄/浅纸面上发灰发脏。
Color _resolveWatercolorMarkerColor(Color baseColor, {required bool isDark}) {
  final hsl = HSLColor.fromColor(baseColor);
  if (isDark) {
    return hsl
        .withLightness((hsl.lightness + 0.02).clamp(0.46, 0.76))
        .withSaturation((hsl.saturation + 0.05).clamp(0.32, 0.76))
        .toColor();
  }
  return hsl
      .withLightness((hsl.lightness - 0.03).clamp(0.44, 0.74))
      .withSaturation((hsl.saturation + 0.12).clamp(0.36, 0.80))
      .toColor();
}

/// 将 1-based 段间夹批序号格式化为古籍校注圈码（①–⑳，超过 20 回退为 `[N]`）。
String formatInterlinearMarker(int index) {
  if (index >= 1 && index <= 20) {
    return String.fromCharCode(0x2460 + index - 1);
  }
  return '[$index]';
}

/// 单个行内标注在段落 `TextSpan` UTF-16 坐标域中的区间、颜色、样式与所属批注实体。
class ReaderHighlightSpanRange {
  const ReaderHighlightSpanRange({
    required this.start,
    required this.end,
    required this.color,
    this.style = ReaderAnnotationStyle.highlight,
    this.annotation,
    this.interlinearIndex,
  });

  final int start;
  final int end;
  final Color color;
  final ReaderAnnotationStyle style;
  final ReaderAnnotation? annotation;

  /// 段间夹批模式下的 1-based 校注圈码（① ② ③…），仅在对应正文标注末尾上标绘制。
  final int? interlinearIndex;
}

/// 宽屏右页边 Tufte 旁批的段落锚点。
class ReaderMarginNoteAnchor {
  const ReaderMarginNoteAnchor({
    required this.annotation,
    required this.localTopY,
    required this.paragraphBox,
  });

  final ReaderAnnotation annotation;

  /// 批注首行字形视觉顶部在所属段落内的纵坐标（与首行汉字上缘光学平齐）。
  final double localTopY;
  final RenderBox paragraphBox;
}

/// 协调单页/视口内各段落上报的 Tufte 旁批锚点，统一做跨段排序与防重叠布局。
class ReaderMarginNotesController extends ChangeNotifier {
  final Map<Object, List<ReaderMarginNoteAnchor>> _bySource = {};
  bool _notifyScheduled = false;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _bySource.clear();
    super.dispose();
  }

  void updateSource(Object sourceKey, List<ReaderMarginNoteAnchor> anchors) {
    if (_disposed) return;
    final prev = _bySource[sourceKey];
    if (anchors.isEmpty) {
      if (prev == null || prev.isEmpty) return;
      _bySource.remove(sourceKey);
      _scheduleNotify();
      return;
    }
    if (prev != null && _sameAnchors(prev, anchors)) {
      return;
    }
    _bySource[sourceKey] = anchors;
    _scheduleNotify();
  }

  void removeSource(Object sourceKey) {
    if (_disposed) return;
    if (_bySource.remove(sourceKey) != null) {
      _scheduleNotify();
    }
  }

  bool _sameAnchors(
    List<ReaderMarginNoteAnchor> a,
    List<ReaderMarginNoteAnchor> b,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].annotation.id != b[i].annotation.id ||
          a[i].annotation.note != b[i].annotation.note ||
          a[i].annotation.color != b[i].annotation.color ||
          a[i].annotation.style != b[i].annotation.style ||
          (a[i].localTopY - b[i].localTopY).abs() > 0.5 ||
          !identical(a[i].paragraphBox, b[i].paragraphBox)) {
        return false;
      }
    }
    return true;
  }

  void _scheduleNotify() {
    if (_disposed || _notifyScheduled) return;
    _notifyScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _notifyScheduled = false;
      if (!_disposed && hasListeners) {
        notifyListeners();
      }
    });
  }

  /// 将全部段落锚点投影到 [ancestorBox] 坐标系，按 annotation.id 去重并按纵坐标排序。
  List<({ReaderAnnotation annotation, double topY})> resolveForAncestor(
    RenderBox ancestorBox,
  ) {
    if (_disposed || !ancestorBox.attached) return const [];
    final byId = <String, ({ReaderAnnotation annotation, double topY})>{};
    for (final list in _bySource.values) {
      for (final anchor in list) {
        final box = anchor.paragraphBox;
        if (!box.attached) continue;
        final offset = box.localToGlobal(
          Offset(0, anchor.localTopY),
          ancestor: ancestorBox,
        );
        final existing = byId[anchor.annotation.id];
        if (existing == null || offset.dy < existing.topY) {
          byId[anchor.annotation.id] = (
            annotation: anchor.annotation,
            topY: offset.dy,
          );
        }
      }
    }
    final result =
        byId.values.toList()..sort((a, b) => a.topY.compareTo(b.topY));
    return result;
  }
}

/// 向下传递 [ReaderMarginNotesController] 与双向悬停聚光 [hoveredAnnotationId] 的作用域。
///
/// 当宽屏已由右侧留白区的 Tufte 旁批承接想法展示时（`controller != null || hasExternalSidenotes`），
/// 正文内部自动关闭冗余的点状双线；窄屏/双栏/移动端无旁批栏时则自动退回抽象点线提示。
class ReaderMarginNotesScope extends InheritedWidget {
  const ReaderMarginNotesScope({
    required this.controller,
    required super.child,
    this.hasExternalSidenotes = false,
    this.hoveredAnnotationId,
    super.key,
  });

  final ReaderMarginNotesController? controller;
  final bool hasExternalSidenotes;

  /// 正文与旁批共享的双向悬停高亮 ID（局部重绘，零 Widget 树重建）。
  final ValueNotifier<String?>? hoveredAnnotationId;

  static ReaderMarginNotesScope? maybeScopeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<ReaderMarginNotesScope>();
  }

  static ReaderMarginNotesController? maybeOf(BuildContext context) {
    return maybeScopeOf(context)?.controller;
  }

  static ValueNotifier<String?>? hoverNotifierOf(BuildContext context) {
    return maybeScopeOf(context)?.hoveredAnnotationId;
  }

  @override
  bool updateShouldNotify(ReaderMarginNotesScope oldWidget) =>
      !identical(oldWidget.controller, controller) ||
      oldWidget.hasExternalSidenotes != hasExternalSidenotes ||
      !identical(oldWidget.hoveredAnnotationId, hoveredAnnotationId);
}

/// 段落内一段连续可绘制文本在 UTF-16 与章节源字符域之间的坐标映射。
///
/// 供 TTS 跟随高亮直接把章节 `charOffset` 换算为 `RenderParagraph` 的本地选区，
/// 避免改写 `TextSpan` 触发整段文本重排。
class ReaderTextSourceSpan {
  const ReaderTextSourceSpan({
    required this.utf16Start,
    required this.utf16End,
    required this.sourceStart,
    required this.sourceEnd,
  });

  final int utf16Start;
  final int utf16End;
  final int sourceStart;
  final int sourceEnd;
}

/// 向下广播当前 TTS 句/词高亮信号的轻量作用域（仅命中区间的单个段落局部重绘，零树重建）。
class ReaderTtsHighlightScope extends InheritedWidget {
  const ReaderTtsHighlightScope({
    required this.highlightListenable,
    required this.accentColor,
    required super.child,
    super.key,
  });

  final ValueListenable<ReaderTtsHighlightState?>? highlightListenable;
  final Color accentColor;

  static ReaderTtsHighlightScope? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<ReaderTtsHighlightScope>();
  }

  @override
  bool updateShouldNotify(ReaderTtsHighlightScope oldWidget) =>
      !identical(oldWidget.highlightListenable, highlightListenable) ||
      oldWidget.accentColor != accentColor;
}

/// 基于真实 `RenderParagraph` 的统一行盒标注与选区绘制层（水彩荧光笔触 / 直线 / 波浪线 + 等高齐平选区 + 缓动双向悬停聚光 + TTS 句/词平滑胶囊）。
///
/// - 标注、TTS 朗读跟随与实时选区均直接向子级已排版的 `RenderParagraph` 请求 `ui.BoxHeightStyle.strut` 选区盒并逐行合并，
///   彻底根除中英混排、破折号（——）与书名号（《》）造成的选区与高亮凹凸不齐；
/// - 传入 [selectionColor] 时自动通过 `DefaultSelectionStyle` 将原生紧贴字形选区置透明，
///   由本层统一绘制齐平选区，同时完整保留原生拖拽、双击、移动端手柄与复制能力；
/// - 背景高亮与前景划线分别在 `super.paint` 前后独立获取 `context.canvas`，兼容 `SelectionArea`
///   内合成图层（`needsCompositing`）导致的 `PictureRecorder` 切换；
/// - 响应 [ReaderMarginNotesScope.hoveredAnnotationId] 与 [ReaderTtsHighlightScope]，均走局部重绘与 60fps 丝滑过渡；
/// - 支持直接轻点正文中的已有标注弹出轻浮卡，并通过 [ReaderPointerClaimScope] 拦截外层翻页热区。
class ReaderInlineHighlightLayer extends StatefulWidget {
  const ReaderInlineHighlightLayer({
    required this.fontSize,
    required this.isDark,
    required this.highlightRanges,
    required this.child,
    this.chapterId,
    this.sourceSpans = const [],
    this.selectionColor,
    this.showNoteCues = false,
    this.showInterlinearMarkers = false,
    this.onTapInlineAnnotation,
    super.key,
  });

  final double fontSize;
  final bool isDark;
  final List<ReaderHighlightSpanRange> highlightRanges;

  /// 当前段落所属章节 ID 与源字符映射表（用于 TTS 阅读内跟随高亮的零重排命中）。
  final String? chapterId;
  final List<ReaderTextSourceSpan> sourceSpans;

  /// 非空时接管该段落的文本选区绘制，使用统一 strut 行盒消除原生紧贴字形选区的凹凸锯齿。
  final Color? selectionColor;

  /// 开启页边旁批模式时，在窄屏无旁批栏处叠加极轻点状底纹并在宽屏上报右页边旁批锚点。
  final bool showNoteCues;

  /// 开启段间夹批模式时，在带想法标注末尾绘制不占行高、不污染选区的微印上标圈码（① ② ③…）。
  final bool showInterlinearMarkers;
  final void Function(ReaderAnnotation annotation, Offset globalAnchor)?
  onTapInlineAnnotation;
  final Widget child;

  @override
  State<ReaderInlineHighlightLayer> createState() =>
      _ReaderInlineHighlightLayerState();
}

class _ReaderInlineHighlightLayerState extends State<ReaderInlineHighlightLayer>
    with TickerProviderStateMixin {
  final GlobalKey _renderKey = GlobalKey();
  final Object _marginSourceKey = Object();
  ReaderMarginNotesController? _marginController;
  ValueNotifier<String?>? _hoverNotifier;
  ValueListenable<ReaderTtsHighlightState?>? _ttsHighlightListenable;
  Color? _ttsAccentColor;
  int _minSourceOffset = 0;
  int _maxSourceOffset = 0;
  TextSelection? _ttsSentenceSelection;
  TextSelection? _ttsWordSelection;
  bool _ttsIsPlaying = false;
  AnimationController? _ttsWordSlideController;
  AnimationController? _ttsFadeController;
  bool _hasExternalSidenotes = false;
  String? _localHoveredAnnotationId;
  bool _hoveringInteractiveAnnotation = false;

  // 仅在存在标注且接入悬停作用域时按需懒创建动画控制器，无标注段落零 Ticker 开销。
  AnimationController? _hoverController;
  String? _displayHoveredId;
  SelectionRegistrar? _parentRegistrar;
  _ObservingSelectionRegistrar? _selectionRegistrar;

  int? _downPointer;
  Offset? _downGlobalPos;
  DateTime? _downAt;
  DateTime? _lastTapUpAt;
  Offset? _lastTapUpPos;
  ReaderAnnotation? _downAnnotation;

  static const double _tapMaxDistance = 8.0;
  static const Duration _tapMaxDuration = Duration(milliseconds: 340);
  static const Duration _doubleClickWindow = Duration(milliseconds: 360);

  @override
  void initState() {
    super.initState();
    _recomputeSourceBounds();
  }

  void _recomputeSourceBounds() {
    final spans = widget.sourceSpans;
    if (spans.isEmpty) {
      _minSourceOffset = 0;
      _maxSourceOffset = 0;
      return;
    }
    var minOff = spans.first.sourceStart;
    var maxOff = spans.first.sourceEnd;
    for (var i = 1; i < spans.length; i++) {
      if (spans[i].sourceStart < minOff) minOff = spans[i].sourceStart;
      if (spans[i].sourceEnd > maxOff) maxOff = spans[i].sourceEnd;
    }
    _minSourceOffset = minOff;
    _maxSourceOffset = maxOff;
  }

  TextSelection? _mapSourceRangeToUtf16(int start, int end) {
    final spans = widget.sourceSpans;
    if (spans.isEmpty || end <= start) return null;
    if (end <= _minSourceOffset || start >= _maxSourceOffset) return null;
    int? utfStart;
    int? utfEnd;
    for (final span in spans) {
      if (span.sourceEnd <= start || span.sourceStart >= end) continue;
      final overlapStart = math.max(span.sourceStart, start);
      final overlapEnd = math.min(span.sourceEnd, end);
      if (overlapEnd <= overlapStart) continue;
      final localStart = (span.utf16Start + (overlapStart - span.sourceStart))
          .clamp(span.utf16Start, span.utf16End);
      final localEnd = (span.utf16Start + (overlapEnd - span.sourceStart))
          .clamp(span.utf16Start, span.utf16End);
      if (localEnd <= localStart) continue;
      if (utfStart == null || localStart < utfStart) {
        utfStart = localStart;
      }
      if (utfEnd == null || localEnd > utfEnd) {
        utfEnd = localEnd;
      }
    }
    if (utfStart == null || utfEnd == null || utfEnd <= utfStart) return null;
    return TextSelection(baseOffset: utfStart, extentOffset: utfEnd);
  }

  AnimationController _ensureTtsWordSlideController() {
    return _ttsWordSlideController ??= AnimationController(
      vsync: this,
      duration: MotionToken.fast,
      value: 1.0,
    )..addListener(_syncTtsVisualToRenderBox);
  }

  AnimationController _ensureTtsFadeController() {
    return _ttsFadeController ??=
        AnimationController(
            vsync: this,
            duration: MotionToken.fast,
            reverseDuration: MotionToken.fast,
            value: 0.0,
          )
          ..addListener(_syncTtsVisualToRenderBox)
          ..addStatusListener((status) {
            if (status == AnimationStatus.dismissed &&
                _ttsSentenceSelection == null) {
              _syncTtsVisualToRenderBox();
            }
          });
  }

  void _syncTtsVisualToRenderBox() {
    final slideT =
        _ttsWordSlideController == null
            ? 1.0
            : MotionToken.curve.transform(_ttsWordSlideController!.value);
    final fadeT =
        _ttsFadeController == null
            ? (_ttsSentenceSelection != null ? 1.0 : 0.0)
            : MotionToken.curve.transform(_ttsFadeController!.value);
    _renderBox?.updateTtsHighlight(
      sentence: fadeT > 0.002 ? _ttsSentenceSelection : null,
      word: _ttsWordSelection,
      accentColor: _ttsAccentColor,
      isPlaying: _ttsIsPlaying,
      fadeProgress: fadeT,
      wordSlideProgress: slideT,
    );
  }

  void _handleTtsHighlightChanged({bool animateWordSlide = true}) {
    if (!mounted) return;
    final state = _ttsHighlightListenable?.value;
    final hadSentence = _ttsSentenceSelection != null;
    final prevSentence = _ttsSentenceSelection;
    final prevWord = _ttsWordSelection;
    final prevIsPlaying = _ttsIsPlaying;

    TextSelection? nextSentence;
    TextSelection? nextWord;
    var nextPlaying = false;
    if (state != null &&
        widget.sourceSpans.isNotEmpty &&
        (widget.chapterId == null || state.chapterId == widget.chapterId) &&
        state.sentenceEnd > _minSourceOffset &&
        state.sentenceStart < _maxSourceOffset) {
      nextSentence = _mapSourceRangeToUtf16(
        state.sentenceStart,
        state.sentenceEnd,
      );
      if (nextSentence != null) {
        nextPlaying = state.isPlaying;
        if (state.hasWordRange) {
          nextWord = _mapSourceRangeToUtf16(state.wordStart!, state.wordEnd!);
        }
      }
    }

    if (!hadSentence && nextSentence == null) {
      return;
    }
    if (nextSentence == prevSentence &&
        nextWord == prevWord &&
        nextPlaying == prevIsPlaying) {
      return;
    }

    final wordChangedInSameSentence =
        animateWordSlide &&
        nextSentence != null &&
        nextSentence == prevSentence &&
        prevWord != null &&
        nextWord != null &&
        prevWord != nextWord;
    final sentenceChanged = nextSentence != prevSentence;

    _ttsSentenceSelection = nextSentence;
    _ttsWordSelection = nextWord;
    _ttsIsPlaying = nextPlaying;

    if (sentenceChanged) {
      final dur = MotionToken.resolve(context, MotionToken.fast);
      if (nextSentence != null) {
        if (animateWordSlide && dur > Duration.zero) {
          final fade = _ensureTtsFadeController();
          fade.duration = dur;
          fade.forward(from: hadSentence ? 0.35 : 0.0);
        } else {
          _ttsFadeController?.value = 1.0;
        }
      } else {
        // 退场直接复位，避免下一句已经亮起时旧句残留重叠。
        _ttsFadeController?.value = 0.0;
      }
    }

    if (wordChangedInSameSentence) {
      final dur = MotionToken.resolve(context, MotionToken.fast);
      if (dur > Duration.zero) {
        _renderBox?.capturePreviousTtsWordRect();
        final controller = _ensureTtsWordSlideController();
        controller.duration = dur;
        controller.forward(from: 0.0);
        _syncTtsVisualToRenderBox();
        return;
      }
    }
    _renderBox?.clearPreviousTtsWordRect();
    _ttsWordSlideController?.value = 1.0;
    _syncTtsVisualToRenderBox();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = ReaderMarginNotesScope.maybeScopeOf(context);
    final nextController = scope?.controller;
    final nextHover = scope?.hoveredAnnotationId;
    _hasExternalSidenotes =
        (scope?.hasExternalSidenotes ?? false) || nextController != null;
    if (!identical(_marginController, nextController)) {
      _marginController?.removeSource(_marginSourceKey);
      _marginController = nextController;
    }
    if (!identical(_hoverNotifier, nextHover)) {
      _hoverNotifier?.removeListener(_handleExternalHoverChanged);
      _hoverNotifier = nextHover;
      _hoverNotifier?.addListener(_handleExternalHoverChanged);
      _handleExternalHoverChanged();
    }
    final ttsScope = ReaderTtsHighlightScope.maybeOf(context);
    final nextTtsListenable = ttsScope?.highlightListenable;
    final nextTtsAccent = ttsScope?.accentColor;
    final accentChanged = nextTtsAccent != _ttsAccentColor;
    _ttsAccentColor = nextTtsAccent;
    if (!identical(_ttsHighlightListenable, nextTtsListenable)) {
      _ttsHighlightListenable?.removeListener(_handleTtsHighlightChanged);
      _ttsHighlightListenable = nextTtsListenable;
      _ttsHighlightListenable?.addListener(_handleTtsHighlightChanged);
      _handleTtsHighlightChanged(animateWordSlide: false);
    } else if (accentChanged && _ttsSentenceSelection != null) {
      _syncTtsVisualToRenderBox();
    }
    final nextRegistrar = SelectionContainer.maybeOf(context);
    if (!identical(_parentRegistrar, nextRegistrar)) {
      _selectionRegistrar?.detachListeners();
      _parentRegistrar = nextRegistrar;
      _selectionRegistrar =
          nextRegistrar == null
              ? null
              : _ObservingSelectionRegistrar(
                nextRegistrar,
                _handleObservedSelectionChanged,
              );
    }
  }

  @override
  void didUpdateWidget(ReaderInlineHighlightLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.sourceSpans, widget.sourceSpans) ||
        oldWidget.chapterId != widget.chapterId) {
      _recomputeSourceBounds();
      _handleTtsHighlightChanged(animateWordSlide: false);
    }
    if (widget.highlightRanges.isEmpty &&
        oldWidget.highlightRanges.isNotEmpty) {
      _marginController?.removeSource(_marginSourceKey);
      _clearLocalHover();
      _displayHoveredId = null;
      _hoverController?.value = 0.0;
    } else if (!widget.showNoteCues && oldWidget.showNoteCues) {
      _marginController?.removeSource(_marginSourceKey);
    }
  }

  @override
  void dispose() {
    _clearLocalHover();
    _hoverNotifier?.removeListener(_handleExternalHoverChanged);
    _hoverController?.dispose();
    _hoverController = null;
    _ttsHighlightListenable?.removeListener(_handleTtsHighlightChanged);
    _ttsHighlightListenable = null;
    _ttsWordSlideController?.dispose();
    _ttsWordSlideController = null;
    _ttsFadeController?.dispose();
    _ttsFadeController = null;
    _selectionRegistrar?.detachListeners();
    _selectionRegistrar = null;
    _marginController?.removeSource(_marginSourceKey);
    super.dispose();
  }

  void _handleObservedSelectionChanged() {
    _renderBox?.markNeedsPaint();
  }

  AnimationController _ensureHoverController() {
    return _hoverController ??=
        AnimationController(
            vsync: this,
            duration: MotionToken.press,
            reverseDuration: MotionToken.fast,
          )
          ..addListener(_syncHoverVisualToRenderBox)
          ..addStatusListener((status) {
            if (status == AnimationStatus.dismissed &&
                _hoverNotifier?.value == null) {
              _displayHoveredId = null;
              _syncHoverVisualToRenderBox();
            }
          });
  }

  void _syncHoverVisualToRenderBox() {
    final controller = _hoverController;
    final t =
        controller == null
            ? 0.0
            : MotionToken.curve.transform(controller.value);
    _renderBox?.updateHoverVisual(_displayHoveredId, t);
  }

  void _handleExternalHoverChanged() {
    if (!mounted || widget.highlightRanges.isEmpty) return;
    final nextId = _hoverNotifier?.value;
    if (nextId == null && _displayHoveredId == null) return;
    final controller = _ensureHoverController();
    final enterDur = MotionToken.resolve(context, MotionToken.press);
    final exitDur = MotionToken.resolve(context, MotionToken.fast);
    controller.duration = enterDur;
    controller.reverseDuration = exitDur;
    if (nextId != null) {
      _displayHoveredId = nextId;
      if (enterDur == Duration.zero) {
        controller.value = 1.0;
        _syncHoverVisualToRenderBox();
      } else {
        controller.forward();
      }
    } else {
      if (exitDur == Duration.zero) {
        controller.value = 0.0;
        _displayHoveredId = null;
        _syncHoverVisualToRenderBox();
      } else {
        controller.reverse();
      }
    }
  }

  void _clearLocalHover() {
    final id = _localHoveredAnnotationId;
    _localHoveredAnnotationId = null;
    if (id != null && _hoverNotifier?.value == id) {
      _hoverNotifier?.value = null;
    }
    if (_hoveringInteractiveAnnotation) {
      if (mounted) {
        setState(() => _hoveringInteractiveAnnotation = false);
      } else {
        _hoveringInteractiveAnnotation = false;
      }
    }
  }

  _RenderParagraphDecorationBox? get _renderBox =>
      _renderKey.currentContext?.findRenderObject()
          as _RenderParagraphDecorationBox?;

  void _handleMarginAnchors(List<ReaderMarginNoteAnchor> anchors) {
    final controller = _marginController;
    if (controller == null) return;
    if (!widget.showNoteCues) {
      controller.removeSource(_marginSourceKey);
      return;
    }
    controller.updateSource(_marginSourceKey, anchors);
  }

  void _handlePointerHover(PointerHoverEvent event) {
    final hit = _renderBox?.annotationAt(event.localPosition);
    final isHoveringHit = hit != null;
    if (isHoveringHit != _hoveringInteractiveAnnotation && mounted) {
      setState(() => _hoveringInteractiveAnnotation = isHoveringHit);
    }
    final notifier = _hoverNotifier;
    if (notifier == null) return;
    final nextId = (hit != null && hit.hasNote) ? hit.id : null;
    if (nextId == _localHoveredAnnotationId) return;
    final prevLocal = _localHoveredAnnotationId;
    _localHoveredAnnotationId = nextId;
    if (nextId != null) {
      notifier.value = nextId;
    } else if (prevLocal != null && notifier.value == prevLocal) {
      notifier.value = null;
    }
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (widget.onTapInlineAnnotation == null ||
        event.buttons != kPrimaryButton) {
      _resetTap();
      return;
    }
    final hit = _renderBox?.annotationAt(event.localPosition);
    if (hit == null) {
      _resetTap();
      return;
    }
    // 双击选词场景：短时间内同点二次按下交给 SelectableRegion 处理，不拦截成弹卡。
    final now = DateTime.now();
    if (_lastTapUpAt != null &&
        _lastTapUpPos != null &&
        now.difference(_lastTapUpAt!) <= _doubleClickWindow &&
        (event.position - _lastTapUpPos!).distance <= 16.0) {
      _resetTap();
      return;
    }
    // 命中正文已有标注：立即向外层 ReaderPageView 认领本次点击指针，
    // 避免点击批注时同时触发左右热区翻页或弹出顶底控制栏（水平滑页与划选不受影响）。
    ReaderPointerClaimScope.claimTap(context, event.pointer);
    _downPointer = event.pointer;
    _downGlobalPos = event.position;
    _downAt = now;
    _downAnnotation = hit;
  }

  void _handlePointerUp(PointerUpEvent event) {
    final annotation = _downAnnotation;
    final downPos = _downGlobalPos;
    final downAt = _downAt;
    final pointer = _downPointer;
    _resetTap();
    if (annotation == null ||
        downPos == null ||
        downAt == null ||
        pointer != event.pointer) {
      return;
    }
    final moved = (event.position - downPos).distance;
    final now = DateTime.now();
    final held = now.difference(downAt);
    if (moved <= _tapMaxDistance && held <= _tapMaxDuration) {
      _lastTapUpAt = now;
      _lastTapUpPos = event.position;
      widget.onTapInlineAnnotation?.call(annotation, event.position);
    }
  }

  void _resetTap() {
    _downPointer = null;
    _downGlobalPos = null;
    _downAt = null;
    _downAnnotation = null;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.highlightRanges.isEmpty &&
        widget.selectionColor == null &&
        (_ttsHighlightListenable == null || widget.sourceSpans.isEmpty)) {
      return widget.child;
    }
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final hasInteractiveAnnotations =
        widget.onTapInlineAnnotation != null &&
        widget.highlightRanges.any((r) => r.annotation != null);
    final hoverCursor =
        (hasInteractiveAnnotations && _hoveringInteractiveAnnotation)
            ? SystemMouseCursors.click
            : null;
    final childWithSelectionStyle =
        (widget.selectionColor == null && hoverCursor == null)
            ? widget.child
            : DefaultSelectionStyle.merge(
              selectionColor:
                  widget.selectionColor == null ? null : Colors.transparent,
              mouseCursor: hoverCursor,
              child: widget.child,
            );
    final childText =
        (_selectionRegistrar == null || widget.selectionColor == null)
            ? childWithSelectionStyle
            : SelectionRegistrarScope(
              registrar: _selectionRegistrar!,
              child: childWithSelectionStyle,
            );
    final hoverT =
        _hoverController == null
            ? 0.0
            : MotionToken.curve.transform(_hoverController!.value);
    final wordSlideT =
        _ttsWordSlideController == null
            ? 1.0
            : MotionToken.curve.transform(_ttsWordSlideController!.value);
    final ttsFadeT =
        _ttsFadeController == null
            ? (_ttsSentenceSelection != null ? 1.0 : 0.0)
            : MotionToken.curve.transform(_ttsFadeController!.value);

    final decorated = _ParagraphDecorationRenderWidget(
      key: _renderKey,
      fontSize: widget.fontSize,
      textScale: textScale,
      isDark: widget.isDark,
      selectionColor: widget.selectionColor,
      selectionRangesProvider: _selectionRegistrar?.activeSelections,
      showNoteCues: widget.showNoteCues,
      showInterlinearMarkers: widget.showInterlinearMarkers,
      paintDottedCue: widget.showNoteCues && !_hasExternalSidenotes,
      hoveredAnnotationId: _displayHoveredId,
      hoverProgress: hoverT,
      ranges: widget.highlightRanges,
      ttsSentenceSelection: _ttsSentenceSelection,
      ttsWordSelection: _ttsWordSelection,
      ttsAccentColor: _ttsAccentColor,
      ttsIsPlaying: _ttsIsPlaying,
      ttsFadeProgress: ttsFadeT,
      ttsWordSlideProgress: wordSlideT,
      onMarginAnchorsMeasured:
          (_marginController == null || widget.highlightRanges.isEmpty)
              ? null
              : _handleMarginAnchors,
      child: childText,
    );

    if (!hasInteractiveAnnotations) {
      return decorated;
    }
    final withTap = Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _handlePointerDown,
      onPointerUp: _handlePointerUp,
      onPointerCancel: (_) => _resetTap(),
      child: decorated,
    );
    return MouseRegion(
      opaque: false,
      onHover: _handlePointerHover,
      onExit: (_) => _clearLocalHover(),
      child: withTap,
    );
  }
}

/// 透明代理上级 [SelectionRegistrar]，只读观察本段 `Selectable` 的公开选区范围，
/// 避免访问 `@visibleForTesting` 的内部字段，同时完整透传原生选区注册与复制能力。
class _ObservingSelectionRegistrar extends SelectionRegistrar {
  _ObservingSelectionRegistrar(this._parent, this._onChanged);

  final SelectionRegistrar _parent;
  final VoidCallback _onChanged;
  final List<Selectable> _selectables = [];

  @override
  void add(Selectable selectable) {
    if (!_selectables.contains(selectable)) {
      _selectables.add(selectable);
      selectable.addListener(_onChanged);
    }
    _parent.add(selectable);
  }

  @override
  void remove(Selectable selectable) {
    selectable.removeListener(_onChanged);
    _selectables.remove(selectable);
    _parent.remove(selectable);
  }

  void detachListeners() {
    for (final selectable in _selectables) {
      selectable.removeListener(_onChanged);
    }
    _selectables.clear();
  }

  List<TextSelection> activeSelections() {
    if (_selectables.isEmpty) return const [];
    final out = <TextSelection>[];
    for (final selectable in _selectables) {
      final range = selectable.getSelection();
      if (range == null || range.startOffset == range.endOffset) continue;
      out.add(
        TextSelection(
          baseOffset: range.startOffset,
          extentOffset: range.endOffset,
        ),
      );
    }
    return out;
  }
}

class _ParagraphDecorationRenderWidget extends SingleChildRenderObjectWidget {
  const _ParagraphDecorationRenderWidget({
    required this.fontSize,
    required this.textScale,
    required this.isDark,
    required this.showNoteCues,
    required this.showInterlinearMarkers,
    required this.paintDottedCue,
    required this.ranges,
    required super.child,
    this.selectionColor,
    this.selectionRangesProvider,
    this.hoveredAnnotationId,
    this.hoverProgress = 0.0,
    this.ttsSentenceSelection,
    this.ttsWordSelection,
    this.ttsAccentColor,
    this.ttsIsPlaying = false,
    this.ttsFadeProgress = 1.0,
    this.ttsWordSlideProgress = 1.0,
    this.onMarginAnchorsMeasured,
    super.key,
  });

  final double fontSize;
  final double textScale;
  final bool isDark;
  final Color? selectionColor;
  final List<TextSelection> Function()? selectionRangesProvider;
  final bool showNoteCues;
  final bool showInterlinearMarkers;
  final bool paintDottedCue;
  final String? hoveredAnnotationId;
  final double hoverProgress;
  final List<ReaderHighlightSpanRange> ranges;
  final TextSelection? ttsSentenceSelection;
  final TextSelection? ttsWordSelection;
  final Color? ttsAccentColor;
  final bool ttsIsPlaying;
  final double ttsFadeProgress;
  final double ttsWordSlideProgress;
  final ValueChanged<List<ReaderMarginNoteAnchor>>? onMarginAnchorsMeasured;

  @override
  _RenderParagraphDecorationBox createRenderObject(BuildContext context) {
    return _RenderParagraphDecorationBox(
      fontSize: fontSize,
      textScale: textScale,
      isDark: isDark,
      selectionColor: selectionColor,
      selectionRangesProvider: selectionRangesProvider,
      showNoteCues: showNoteCues,
      showInterlinearMarkers: showInterlinearMarkers,
      paintDottedCue: paintDottedCue,
      hoveredAnnotationId: hoveredAnnotationId,
      hoverProgress: hoverProgress,
      ranges: ranges,
      ttsSentenceSelection: ttsSentenceSelection,
      ttsWordSelection: ttsWordSelection,
      ttsAccentColor: ttsAccentColor,
      ttsIsPlaying: ttsIsPlaying,
      ttsFadeProgress: ttsFadeProgress,
      ttsWordSlideProgress: ttsWordSlideProgress,
      onMarginAnchorsMeasured: onMarginAnchorsMeasured,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderParagraphDecorationBox renderObject,
  ) {
    renderObject
      ..fontSize = fontSize
      ..textScale = textScale
      ..isDark = isDark
      ..selectionColor = selectionColor
      ..selectionRangesProvider = selectionRangesProvider
      ..showNoteCues = showNoteCues
      ..showInterlinearMarkers = showInterlinearMarkers
      ..paintDottedCue = paintDottedCue
      ..updateHoverVisual(hoveredAnnotationId, hoverProgress)
      ..updateTtsHighlight(
        sentence: ttsSentenceSelection,
        word: ttsWordSelection,
        accentColor: ttsAccentColor,
        isPlaying: ttsIsPlaying,
        fadeProgress: ttsFadeProgress,
        wordSlideProgress: ttsWordSlideProgress,
      )
      ..ranges = ranges
      ..onMarginAnchorsMeasured = onMarginAnchorsMeasured;
  }
}

class _LineSegmentDecoration {
  const _LineSegmentDecoration({
    required this.left,
    required this.right,
    required this.strutTop,
    required this.strutBottom,
    required this.glyphTop,
    required this.glyphBottom,
    required this.color,
    required this.style,
    required this.hasNoteCue,
    required this.annotation,
    required this.isFirstSegment,
    required this.isLastSegment,
    this.interlinearIndex,
  });

  final double left;
  final double right;
  final double strutTop;
  final double strutBottom;
  final double glyphTop;
  final double glyphBottom;
  final Color color;
  final ReaderAnnotationStyle style;
  final bool hasNoteCue;
  final ReaderAnnotation? annotation;
  final bool isFirstSegment;
  final bool isLastSegment;
  final int? interlinearIndex;
}

class _RenderParagraphDecorationBox extends RenderProxyBox {
  _RenderParagraphDecorationBox({
    required double fontSize,
    required double textScale,
    required bool isDark,
    required bool showNoteCues,
    required bool showInterlinearMarkers,
    required bool paintDottedCue,
    required List<ReaderHighlightSpanRange> ranges,
    Color? selectionColor,
    List<TextSelection> Function()? selectionRangesProvider,
    String? hoveredAnnotationId,
    double hoverProgress = 0.0,
    TextSelection? ttsSentenceSelection,
    TextSelection? ttsWordSelection,
    Color? ttsAccentColor,
    bool ttsIsPlaying = false,
    double ttsFadeProgress = 1.0,
    double ttsWordSlideProgress = 1.0,
    ValueChanged<List<ReaderMarginNoteAnchor>>? onMarginAnchorsMeasured,
  }) : _fontSize = fontSize,
       _textScale = textScale,
       _isDark = isDark,
       _selectionColor = selectionColor,
       _selectionRangesProvider = selectionRangesProvider,
       _showNoteCues = showNoteCues,
       _showInterlinearMarkers = showInterlinearMarkers,
       _paintDottedCue = paintDottedCue,
       _hoveredAnnotationId = hoveredAnnotationId,
       _hoverProgress = hoverProgress,
       _ttsSentenceSelection = ttsSentenceSelection,
       _ttsWordSelection = ttsWordSelection,
       _ttsAccentColor = ttsAccentColor,
       _ttsIsPlaying = ttsIsPlaying,
       _ttsFadeProgress = ttsFadeProgress,
       _ttsWordSlideProgress = ttsWordSlideProgress,
       _ranges = ranges,
       _onMarginAnchorsMeasured = onMarginAnchorsMeasured;

  double _fontSize;
  double get fontSize => _fontSize;
  set fontSize(double value) {
    if (_fontSize == value) return;
    _fontSize = value;
    markNeedsPaint();
  }

  double _textScale;
  double get textScale => _textScale;
  set textScale(double value) {
    if (_textScale == value) return;
    _textScale = value;
    markNeedsPaint();
  }

  bool _isDark;
  bool get isDark => _isDark;
  set isDark(bool value) {
    if (_isDark == value) return;
    _isDark = value;
    markNeedsPaint();
  }

  Color? _selectionColor;
  set selectionColor(Color? value) {
    if (_selectionColor == value) return;
    _selectionColor = value;
    markNeedsPaint();
  }

  List<TextSelection> Function()? _selectionRangesProvider;
  set selectionRangesProvider(List<TextSelection> Function()? value) {
    if (_selectionRangesProvider == value) return;
    _selectionRangesProvider = value;
    markNeedsPaint();
  }

  bool _showNoteCues;
  bool get showNoteCues => _showNoteCues;
  set showNoteCues(bool value) {
    if (_showNoteCues == value) return;
    _showNoteCues = value;
    markNeedsPaint();
  }

  bool _showInterlinearMarkers;
  bool get showInterlinearMarkers => _showInterlinearMarkers;
  set showInterlinearMarkers(bool value) {
    if (_showInterlinearMarkers == value) return;
    _showInterlinearMarkers = value;
    markNeedsPaint();
  }

  bool _paintDottedCue;
  bool get paintDottedCue => _paintDottedCue;
  set paintDottedCue(bool value) {
    if (_paintDottedCue == value) return;
    _paintDottedCue = value;
    markNeedsPaint();
  }

  String? _hoveredAnnotationId;
  double _hoverProgress;

  /// 由动画控制器逐帧推送平滑插值后的悬停聚光进度（仅触发局部重绘，零 Widget 重建）。
  void updateHoverVisual(String? hoveredId, double progress) {
    final clamped = progress.clamp(0.0, 1.0);
    if (_hoveredAnnotationId == hoveredId &&
        (_hoverProgress - clamped).abs() < 0.002) {
      return;
    }
    _hoveredAnnotationId = hoveredId;
    _hoverProgress = clamped;
    markNeedsPaint();
  }

  TextSelection? _ttsSentenceSelection;
  TextSelection? _ttsWordSelection;
  Color? _ttsAccentColor;
  bool _ttsIsPlaying;
  double _ttsFadeProgress;
  double _ttsWordSlideProgress;
  Rect? _prevTtsWordLocalRect;
  Rect? _lastTtsWordLocalRect;

  void capturePreviousTtsWordRect() {
    _prevTtsWordLocalRect = _lastTtsWordLocalRect;
  }

  void clearPreviousTtsWordRect() {
    _prevTtsWordLocalRect = null;
    _lastTtsWordLocalRect = null;
  }

  /// 更新 TTS 句/词局部高亮（仅触发本段落 Canvas 重绘，零布局抖动）。
  void updateTtsHighlight({
    required TextSelection? sentence,
    required TextSelection? word,
    required Color? accentColor,
    required bool isPlaying,
    required double fadeProgress,
    required double wordSlideProgress,
  }) {
    final clampedFade = fadeProgress.clamp(0.0, 1.0);
    final clampedSlide = wordSlideProgress.clamp(0.0, 1.0);
    if (_ttsSentenceSelection == sentence &&
        _ttsWordSelection == word &&
        _ttsAccentColor == accentColor &&
        _ttsIsPlaying == isPlaying &&
        (_ttsFadeProgress - clampedFade).abs() < 0.002 &&
        (_ttsWordSlideProgress - clampedSlide).abs() < 0.002) {
      return;
    }
    if (sentence == null) {
      _prevTtsWordLocalRect = null;
      _lastTtsWordLocalRect = null;
    }
    _ttsSentenceSelection = sentence;
    _ttsWordSelection = word;
    _ttsAccentColor = accentColor;
    _ttsIsPlaying = isPlaying;
    _ttsFadeProgress = clampedFade;
    _ttsWordSlideProgress = clampedSlide;
    markNeedsPaint();
  }

  List<ReaderHighlightSpanRange> _ranges;
  List<ReaderHighlightSpanRange> get ranges => _ranges;
  set ranges(List<ReaderHighlightSpanRange> value) {
    if (_sameRanges(_ranges, value)) return;
    _ranges = value;
    markNeedsPaint();
  }

  ValueChanged<List<ReaderMarginNoteAnchor>>? _onMarginAnchorsMeasured;
  set onMarginAnchorsMeasured(
    ValueChanged<List<ReaderMarginNoteAnchor>>? value,
  ) {
    if (_onMarginAnchorsMeasured == value) return;
    _onMarginAnchorsMeasured = value;
    if (value != null) {
      markNeedsPaint();
    }
  }

  final List<({Rect rect, ReaderAnnotation annotation})> _hitTargets = [];

  static bool _sameRanges(
    List<ReaderHighlightSpanRange> a,
    List<ReaderHighlightSpanRange> b,
  ) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].start != b[i].start ||
          a[i].end != b[i].end ||
          a[i].color != b[i].color ||
          a[i].style != b[i].style ||
          a[i].interlinearIndex != b[i].interlinearIndex ||
          a[i].annotation?.id != b[i].annotation?.id ||
          a[i].annotation?.note != b[i].annotation?.note) {
        return false;
      }
    }
    return true;
  }

  RenderParagraph? _findRenderParagraph(RenderObject? node) {
    if (node == null) return null;
    if (node is RenderParagraph) return node;
    RenderParagraph? found;
    node.visitChildren((child) {
      found ??= _findRenderParagraph(child);
    });
    return found;
  }

  ReaderAnnotation? annotationAt(Offset localPosition) {
    for (var i = _hitTargets.length - 1; i >= 0; i--) {
      if (_hitTargets[i].rect.contains(localPosition)) {
        return _hitTargets[i].annotation;
      }
    }
    return null;
  }

  /// 将原始 `TextBox` 按视觉行聚类并合并相邻片段，同时结合 `BoxHeightStyle.max` 获取每行真实字形顶底，
  /// 既保证每行绝对水平齐平（无锯齿），又彻底避免 CJK 字符顶部超出高亮或选区覆盖范围。
  List<
    ({
      double left,
      double right,
      double top,
      double bottom,
      double glyphTop,
      double glyphBottom,
    })
  >
  _mergeStrutBoxesByLine(
    List<ui.TextBox> strutBoxes,
    List<ui.TextBox> maxBoxes,
    Offset paragraphOffset,
  ) {
    if (strutBoxes.isEmpty) return const [];
    final lineGroups =
        <({double top, double bottom, List<(double, double)> xs})>[];
    for (final box in strutBoxes) {
      if (box.right - box.left < 0.5) continue;
      final top = box.top + paragraphOffset.dy;
      final bottom = box.bottom + paragraphOffset.dy;
      final left = box.left + paragraphOffset.dx;
      final right = box.right + paragraphOffset.dx;
      ({double top, double bottom, List<(double, double)> xs})? target;
      for (final group in lineGroups) {
        if ((group.top - top).abs() < 2.0) {
          target = group;
          break;
        }
      }
      if (target == null) {
        lineGroups.add((top: top, bottom: bottom, xs: [(left, right)]));
      } else {
        target.xs.add((left, right));
      }
    }

    final merged =
        <
          ({
            double left,
            double right,
            double top,
            double bottom,
            double glyphTop,
            double glyphBottom,
          })
        >[];
    for (final group in lineGroups) {
      var gTop = double.infinity;
      var gBottom = double.negativeInfinity;
      for (final mBox in maxBoxes) {
        final mTop = mBox.top + paragraphOffset.dy;
        final mBottom = mBox.bottom + paragraphOffset.dy;
        final mMid = (mTop + mBottom) * 0.5;
        if (mMid >= group.top - 2.0 && mMid <= group.bottom + 2.0) {
          if (mTop < gTop) gTop = mTop;
          if (mBottom > gBottom) gBottom = mBottom;
        }
      }
      final resolvedGlyphTop = gTop.isFinite ? gTop : group.top;
      final resolvedGlyphBottom = gBottom.isFinite ? gBottom : group.bottom;

      group.xs.sort((a, b) => a.$1.compareTo(b.$1));
      var curLeft = group.xs.first.$1;
      var curRight = group.xs.first.$2;
      for (var i = 1; i < group.xs.length; i++) {
        final next = group.xs[i];
        if (next.$1 <= curRight + 3.5) {
          if (next.$2 > curRight) curRight = next.$2;
        } else {
          merged.add((
            left: curLeft,
            right: curRight,
            top: group.top,
            bottom: group.bottom,
            glyphTop: resolvedGlyphTop,
            glyphBottom: resolvedGlyphBottom,
          ));
          curLeft = next.$1;
          curRight = next.$2;
        }
      }
      merged.add((
        left: curLeft,
        right: curRight,
        top: group.top,
        bottom: group.bottom,
        glyphTop: resolvedGlyphTop,
        glyphBottom: resolvedGlyphBottom,
      ));
    }
    return merged;
  }

  /// 计算光学齐平且完整覆盖汉字顶部的纵向上下边界（同时用于轻水彩高亮与文本选区）。
  ({double top, double bottom}) _resolveOpticalBandVertical({
    required double strutTop,
    required double strutBottom,
    required double glyphTop,
    required double glyphBottom,
    required double glyphH,
    required double extraTopPad,
    required double extraBottomPad,
  }) {
    final lineH = strutBottom - strutTop;
    final centerY = (strutTop + strutBottom) * 0.5;
    // 以 BoxHeightStyle.max 的真实字形顶底为基准，保证中文字顶笔画完全被包覆；
    // 同时以 strut 中心最小字高兜底，确保纯英文小写/标点行与汉字行保持齐平厚薄。
    final maxBandTop = glyphTop - extraTopPad;
    final maxBandBottom = glyphBottom + extraBottomPad;
    final minUniformH = math.min(
      glyphH * 1.24,
      math.max(glyphH + 2.0, lineH - 4.0),
    );
    final floorTop = centerY - minUniformH * 0.54;
    final floorBottom = centerY + minUniformH * 0.46;

    final rawTop = math.min(maxBandTop, floorTop);
    final rawBottom = math.max(maxBandBottom, floorBottom);
    final maxAllowedMargin = lineH > glyphH + 4.0 ? 1.5 : 0.0;
    final bandTop = rawTop.clamp(strutTop + maxAllowedMargin, centerY);
    final bandBottom = rawBottom.clamp(centerY, strutBottom - maxAllowedMargin);
    return (top: bandTop, bottom: bandBottom);
  }

  List<_LineSegmentDecoration> _computeDecorations(
    RenderParagraph paragraph,
    Offset paragraphOffset,
  ) {
    // 合并同一批注跨加粗/斜体/链接拆分的连续 span 区间，保证整段水彩笔触连贯无断口。
    final coalesced = <ReaderHighlightSpanRange>[];
    for (final range in _ranges) {
      if (range.start < 0 || range.end <= range.start) continue;
      if (coalesced.isNotEmpty) {
        final prev = coalesced.last;
        final sameAnnotation =
            prev.annotation != null &&
            range.annotation != null &&
            prev.annotation!.id == range.annotation!.id;
        final sameAnonymous =
            prev.annotation == null &&
            range.annotation == null &&
            prev.color == range.color &&
            prev.style == range.style;
        if ((sameAnnotation || sameAnonymous) && range.start <= prev.end) {
          coalesced[coalesced.length - 1] = ReaderHighlightSpanRange(
            start: prev.start,
            end: math.max(prev.end, range.end),
            color: prev.color,
            style: prev.style,
            annotation: prev.annotation,
            interlinearIndex: prev.interlinearIndex ?? range.interlinearIndex,
          );
          continue;
        }
      }
      coalesced.add(range);
    }

    final segments = <_LineSegmentDecoration>[];
    for (final range in coalesced) {
      final sel = TextSelection(
        baseOffset: range.start,
        extentOffset: range.end,
      );
      final strutBoxes = paragraph.getBoxesForSelection(
        sel,
        boxHeightStyle: ui.BoxHeightStyle.strut,
      );
      final maxBoxes = paragraph.getBoxesForSelection(
        sel,
        boxHeightStyle: ui.BoxHeightStyle.max,
      );
      final merged = _mergeStrutBoxesByLine(
        strutBoxes,
        maxBoxes,
        paragraphOffset,
      );
      if (merged.isEmpty) continue;
      final hasNoteCue =
          _showNoteCues &&
          range.annotation != null &&
          range.annotation!.hasNote;
      for (var i = 0; i < merged.length; i++) {
        final line = merged[i];
        segments.add(
          _LineSegmentDecoration(
            left: line.left,
            right: line.right,
            strutTop: line.top,
            strutBottom: line.bottom,
            glyphTop: line.glyphTop,
            glyphBottom: line.glyphBottom,
            color: range.color,
            style: range.style,
            hasNoteCue: hasNoteCue,
            annotation: range.annotation,
            isFirstSegment: i == 0,
            isLastSegment: i == merged.length - 1,
            interlinearIndex: range.interlinearIndex,
          ),
        );
      }
    }
    return segments;
  }

  /// 绘制柔和浸纸马克笔触：摒弃与直立汉字冲突的斜切平行四边形，
  /// 改用直立柔和圆润笔头（首尾 6px 柔角、折行 2px 自然衔接）+ 亚像素浸纸柔边 + 双层轻水彩墨韵。
  void _paintWatercolorMarker(
    Canvas canvas, {
    required Rect rect,
    required Color baseColor,
    required double alpha,
    required bool isStart,
    required bool isEnd,
  }) {
    final pigment = _resolveWatercolorMarkerColor(baseColor, isDark: _isDark);
    final leftRadius =
        isStart ? const Radius.circular(6.0) : const Radius.circular(2.0);
    final rightRadius =
        isEnd ? const Radius.circular(6.0) : const Radius.circular(2.0);
    final outerRRect = RRect.fromRectAndCorners(
      rect,
      topLeft: leftRadius,
      bottomLeft: leftRadius,
      topRight: rightRadius,
      bottomRight: rightRadius,
    );

    // 主水彩铺底：温和纵向墨韵 + 0.85px 亚像素浸纸柔边，消除硬邦邦的矢量色块感。
    final baseShader = ui.Gradient.linear(
      Offset(rect.left, rect.top),
      Offset(rect.left, rect.bottom),
      [
        pigment.withValues(alpha: (alpha * 0.86).clamp(0.0, 1.0)),
        pigment.withValues(alpha: (alpha * 0.98).clamp(0.0, 1.0)),
        pigment.withValues(alpha: (alpha * 1.04).clamp(0.0, 1.0)),
        pigment.withValues(alpha: (alpha * 0.92).clamp(0.0, 1.0)),
      ],
      const [0.0, 0.20, 0.82, 1.0],
    );
    canvas.drawRRect(
      outerRRect,
      Paint()
        ..style = PaintingStyle.fill
        ..isAntiAlias = true
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.85)
        ..shader = baseShader,
    );

    // 轻笔腹积墨层：在笔触中下部叠加极淡柔和色心，模拟真实荧光笔纤维渗墨层次。
    if (rect.width >= 10.0 && rect.height >= 12.0) {
      final coreRect = Rect.fromLTRB(
        rect.left + (isStart ? 2.5 : 0.5),
        rect.top + rect.height * 0.24,
        rect.right - (isEnd ? 2.5 : 0.5),
        rect.bottom - rect.height * 0.14,
      );
      if (coreRect.width > 2.0 && coreRect.height > 2.0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(coreRect, const Radius.circular(3.5)),
          Paint()
            ..style = PaintingStyle.fill
            ..isAntiAlias = true
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.0)
            ..color = pigment.withValues(alpha: (alpha * 0.16).clamp(0.0, 1.0)),
        );
      }
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _hitTargets.clear();
    final paragraph = _findRenderParagraph(child);
    if (paragraph == null || !paragraph.hasSize) {
      super.paint(context, offset);
      _onMarginAnchorsMeasured?.call(const []);
      return;
    }

    final activeSelections =
        (_selectionColor == null || _selectionRangesProvider == null)
            ? const <TextSelection>[]
            : _selectionRangesProvider!();

    if (_ranges.isEmpty &&
        activeSelections.isEmpty &&
        _ttsSentenceSelection == null) {
      super.paint(context, offset);
      _onMarginAnchorsMeasured?.call(const []);
      return;
    }

    final paragraphOffset =
        identical(paragraph, child)
            ? Offset.zero
            : paragraph.localToGlobal(Offset.zero, ancestor: this);
    final segments =
        _ranges.isEmpty
            ? const <_LineSegmentDecoration>[]
            : _computeDecorations(paragraph, paragraphOffset);
    final glyphH = _fontSize * _textScale;
    final marginAnchorsById = <String, ReaderMarginNoteAnchor>{};
    final hoveredId = _hoverProgress > 0.002 ? _hoveredAnnotationId : null;
    final hoverT = hoveredId == null ? 0.0 : _hoverProgress;
    var hasForegroundStrokes = false;
    var hasInterlinearMarkers = false;

    // 第 0.5 遍：TTS 阅读内跟随高亮——单层通透软光胶囊（去竖线、去底线、零文本重排）。
    Canvas? bgCanvas;
    final ttsSentence = _ttsSentenceSelection;
    final ttsAccent = _ttsAccentColor;
    if (ttsSentence != null && ttsAccent != null && _ttsFadeProgress > 0.002) {
      final strutBoxes = paragraph.getBoxesForSelection(
        ttsSentence,
        boxHeightStyle: ui.BoxHeightStyle.strut,
      );
      final maxBoxes = paragraph.getBoxesForSelection(
        ttsSentence,
        boxHeightStyle: ui.BoxHeightStyle.max,
      );
      final ttsLines = _mergeStrutBoxesByLine(
        strutBoxes,
        maxBoxes,
        paragraphOffset,
      );
      if (ttsLines.isNotEmpty) {
        bgCanvas ??= context.canvas;
        final glowColor = _resolveTtsGlowColor(ttsAccent, isDark: _isDark);
        final baseAlpha =
            (_isDark
                ? (_ttsIsPlaying ? 0.17 : 0.10)
                : (_ttsIsPlaying ? 0.15 : 0.09)) *
            _ttsFadeProgress;

        for (var i = 0; i < ttsLines.length; i++) {
          final line = ttsLines[i];
          final band = _resolveOpticalBandVertical(
            strutTop: line.top,
            strutBottom: line.bottom,
            glyphTop: line.glyphTop,
            glyphBottom: line.glyphBottom,
            glyphH: glyphH,
            extraTopPad: 1.0,
            extraBottomPad: 1.0,
          );
          final isFirst = i == 0;
          final isLast = i == ttsLines.length - 1;
          final rect = Rect.fromLTRB(
            offset.dx + math.max(0.0, line.left - (isFirst ? 4.0 : 1.5)),
            offset.dy + band.top,
            offset.dx + math.min(size.width, line.right + (isLast ? 4.0 : 1.5)),
            offset.dy + band.bottom,
          );
          final leftR =
              isFirst ? const Radius.circular(8.0) : const Radius.circular(4.0);
          final rightR =
              isLast ? const Radius.circular(8.0) : const Radius.circular(4.0);
          final rrect = RRect.fromRectAndCorners(
            rect,
            topLeft: leftR,
            bottomLeft: leftR,
            topRight: rightR,
            bottomRight: rightR,
          );
          // 柔和纵向微光渐变 + 0.55px 亚像素柔边，呈纸面轻扫柔光质感而非生硬色块。
          final shader = ui.Gradient.linear(
            Offset(rect.left, rect.top),
            Offset(rect.left, rect.bottom),
            [
              glowColor.withValues(alpha: (baseAlpha * 0.82).clamp(0.0, 1.0)),
              glowColor.withValues(alpha: (baseAlpha * 1.04).clamp(0.0, 1.0)),
              glowColor.withValues(alpha: (baseAlpha * 0.90).clamp(0.0, 1.0)),
            ],
            const [0.0, 0.52, 1.0],
          );
          bgCanvas.drawRRect(
            rrect,
            Paint()
              ..style = PaintingStyle.fill
              ..isAntiAlias = true
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.55)
              ..shader = shader,
          );
        }

        // 逐词滑动胶囊（仅底层平台触发真实 onProgress 时启用，零文字变色与零重排）。
        final ttsWord = _ttsWordSelection;
        if (ttsWord != null && _ttsIsPlaying) {
          final wordStrut = paragraph.getBoxesForSelection(
            ttsWord,
            boxHeightStyle: ui.BoxHeightStyle.strut,
          );
          final wordMax = paragraph.getBoxesForSelection(
            ttsWord,
            boxHeightStyle: ui.BoxHeightStyle.max,
          );
          final wordLines = _mergeStrutBoxesByLine(
            wordStrut,
            wordMax,
            paragraphOffset,
          );
          if (wordLines.isNotEmpty) {
            final wordPaint =
                Paint()
                  ..style = PaintingStyle.fill
                  ..isAntiAlias = true
                  ..color = glowColor.withValues(
                    alpha: (_isDark ? 0.28 : 0.24) * _ttsFadeProgress,
                  );
            if (wordLines.length == 1) {
              final line = wordLines.first;
              final band = _resolveOpticalBandVertical(
                strutTop: line.top,
                strutBottom: line.bottom,
                glyphTop: line.glyphTop,
                glyphBottom: line.glyphBottom,
                glyphH: glyphH,
                extraTopPad: 0.6,
                extraBottomPad: 0.6,
              );
              final localRect = Rect.fromLTRB(
                math.max(0.0, line.left - 2.0),
                band.top,
                math.min(size.width, line.right + 2.0),
                band.bottom,
              );
              _lastTtsWordLocalRect = localRect;
              final prev = _prevTtsWordLocalRect;
              final animatedLocal =
                  (prev != null &&
                          _ttsWordSlideProgress < 1.0 &&
                          (prev.center.dy - localRect.center.dy).abs() <
                              glyphH * 1.6)
                      ? Rect.lerp(prev, localRect, _ttsWordSlideProgress)!
                      : localRect;
              bgCanvas.drawRRect(
                RRect.fromRectAndRadius(
                  animatedLocal.shift(offset),
                  const Radius.circular(6.0),
                ),
                wordPaint,
              );
            } else {
              _lastTtsWordLocalRect = null;
              for (final line in wordLines) {
                final band = _resolveOpticalBandVertical(
                  strutTop: line.top,
                  strutBottom: line.bottom,
                  glyphTop: line.glyphTop,
                  glyphBottom: line.glyphBottom,
                  glyphH: glyphH,
                  extraTopPad: 0.6,
                  extraBottomPad: 0.6,
                );
                final rect = Rect.fromLTRB(
                  offset.dx + math.max(0.0, line.left - 2.0),
                  offset.dy + band.top,
                  offset.dx + math.min(size.width, line.right + 2.0),
                  offset.dy + band.bottom,
                );
                bgCanvas.drawRRect(
                  RRect.fromRectAndRadius(rect, const Radius.circular(5.5)),
                  wordPaint,
                );
              }
            }
          }
        }
      }
    }

    // 第 1 遍：在文字下方绘制轻水彩荧光笔触（以及直线/波浪线在悬停聚光态下的柔光底晕）。
    for (final seg in segments) {
      final band = _resolveOpticalBandVertical(
        strutTop: seg.strutTop,
        strutBottom: seg.strutBottom,
        glyphTop: seg.glyphTop,
        glyphBottom: seg.glyphBottom,
        glyphH: glyphH,
        extraTopPad: 0.2,
        extraBottomPad: 0.2,
      );
      final bandTop = band.top;
      final bandBottom = band.bottom;
      final annotation = seg.annotation;
      final isFocused =
          hoveredId != null && annotation != null && annotation.id == hoveredId;
      final isDimmed =
          hoveredId != null && annotation != null && annotation.id != hoveredId;
      final drawsMarker =
          _showInterlinearMarkers &&
          seg.isLastSegment &&
          seg.interlinearIndex != null;
      if (drawsMarker) {
        hasInterlinearMarkers = true;
      }

      if (annotation != null) {
        _hitTargets.add((
          rect: Rect.fromLTRB(
            math.max(0.0, seg.left - 2.0),
            seg.strutTop,
            math.min(size.width, seg.right + (drawsMarker ? 13.0 : 2.0)),
            seg.strutBottom,
          ),
          annotation: annotation,
        ));
        if (seg.hasNoteCue) {
          final existing = marginAnchorsById[annotation.id];
          if (existing == null || bandTop < existing.localTopY) {
            marginAnchorsById[annotation.id] = ReaderMarginNoteAnchor(
              annotation: annotation,
              localTopY: bandTop,
              paragraphBox: this,
            );
          }
        }
      }

      if (seg.style == ReaderAnnotationStyle.highlight) {
        bgCanvas ??= context.canvas;
        final baseAlpha = _isDark ? 0.27 : 0.34;
        final focusAlpha = _isDark ? 0.44 : 0.52;
        final dimAlpha = baseAlpha * 0.44;
        final alpha =
            isFocused
                ? ui.lerpDouble(baseAlpha, focusAlpha, hoverT)!
                : isDimmed
                ? ui.lerpDouble(baseAlpha, dimAlpha, hoverT)!
                : baseAlpha;
        final leftExtend = seg.isFirstSegment ? 2.5 : 0.5;
        final rightExtend = seg.isLastSegment ? 2.5 : 0.5;
        final rect = Rect.fromLTRB(
          offset.dx + math.max(0.0, seg.left - leftExtend),
          offset.dy + bandTop,
          offset.dx + math.min(size.width, seg.right + rightExtend),
          offset.dy + bandBottom,
        );
        _paintWatercolorMarker(
          bgCanvas,
          rect: rect,
          baseColor: seg.color,
          alpha: alpha,
          isStart: seg.isFirstSegment,
          isEnd: seg.isLastSegment,
        );
        if (seg.hasNoteCue && _paintDottedCue) {
          final dotY = math.min(seg.strutBottom - 1.2, bandBottom + 1.8);
          final ink = resolveAnnotationInkColor(seg.color, isDark: _isDark);
          final restDotAlpha = _isDark ? 0.78 : 0.85;
          final dotAlpha =
              isDimmed
                  ? ui.lerpDouble(restDotAlpha, 0.34, hoverT)!
                  : restDotAlpha;
          _paintDottedCueLine(
            bgCanvas,
            left: offset.dx + seg.left,
            right: offset.dx + seg.right,
            y: offset.dy + dotY,
            color: ink.withValues(alpha: dotAlpha),
          );
        }
      } else {
        hasForegroundStrokes = true;
        // 直线 / 波浪线在悬停聚光态下平滑晕开极柔水彩底光，同色多条批注 0.1 秒辨识归属。
        if (isFocused && hoverT > 0.01) {
          bgCanvas ??= context.canvas;
          final rect = Rect.fromLTRB(
            offset.dx + math.max(0.0, seg.left - 1.5),
            offset.dy + bandTop,
            offset.dx + math.min(size.width, seg.right + 1.5),
            offset.dy + bandBottom,
          );
          _paintWatercolorMarker(
            bgCanvas,
            rect: rect,
            baseColor: seg.color,
            alpha: (_isDark ? 0.16 : 0.18) * hoverT,
            isStart: seg.isFirstSegment,
            isEnd: seg.isLastSegment,
          );
        }
      }
    }

    // 第 1.5 遍：以统一 strut 行盒绘制实时文本选区，彻底根除中英/破折号/书名号混排的凹凸锯齿。
    if (activeSelections.isNotEmpty && _selectionColor != null) {
      bgCanvas ??= context.canvas;
      final selectionPaint =
          Paint()
            ..style = PaintingStyle.fill
            ..isAntiAlias = true
            ..color = _selectionColor!;
      for (final sel in activeSelections) {
        final strutBoxes = paragraph.getBoxesForSelection(
          sel,
          boxHeightStyle: ui.BoxHeightStyle.strut,
        );
        final maxBoxes = paragraph.getBoxesForSelection(
          sel,
          boxHeightStyle: ui.BoxHeightStyle.max,
        );
        final merged = _mergeStrutBoxesByLine(
          strutBoxes,
          maxBoxes,
          paragraphOffset,
        );
        for (final line in merged) {
          final band = _resolveOpticalBandVertical(
            strutTop: line.top,
            strutBottom: line.bottom,
            glyphTop: line.glyphTop,
            glyphBottom: line.glyphBottom,
            glyphH: glyphH,
            extraTopPad: 0.4,
            extraBottomPad: 0.4,
          );
          final rect = Rect.fromLTRB(
            offset.dx + math.max(0.0, line.left - 1.0),
            offset.dy + band.top,
            offset.dx + math.min(size.width, line.right + 1.0),
            offset.dy + band.bottom,
          );
          bgCanvas.drawRRect(
            RRect.fromRectAndRadius(rect, const Radius.circular(3.0)),
            selectionPaint,
          );
        }
      }
    }

    // 绘制真实文字本身；之后重新获取 context.canvas，避免复用被合成层关闭释放的旧画布。
    super.paint(context, offset);

    // 第 2 遍：绘制前景直线 / 波浪线与段间夹批上标圈码（悬停时同步插值聚光）。
    if (hasForegroundStrokes || hasInterlinearMarkers) {
      final fgCanvas = context.canvas;
      for (final seg in segments) {
        final annotation = seg.annotation;
        final isFocused =
            hoveredId != null &&
            annotation != null &&
            annotation.id == hoveredId;
        final isDimmed =
            hoveredId != null &&
            annotation != null &&
            annotation.id != hoveredId;
        final centerY = (seg.strutTop + seg.strutBottom) * 0.5;
        final inkColor = resolveAnnotationInkColor(seg.color, isDark: _isDark);

        if (seg.style != ReaderAnnotationStyle.highlight) {
          final restAlpha = _isDark ? 0.90 : 0.94;
          final strokeAlpha =
              isFocused
                  ? ui.lerpDouble(restAlpha, 1.0, hoverT)!
                  : isDimmed
                  ? ui.lerpDouble(restAlpha, 0.38, hoverT)!
                  : restAlpha;
          final strokeColor = inkColor.withValues(alpha: strokeAlpha);

          if (seg.style == ReaderAnnotationStyle.underline) {
            final lineY = math.min(
              seg.strutBottom - 1.8,
              centerY + glyphH * 0.56,
            );
            final width = isFocused ? ui.lerpDouble(1.75, 2.25, hoverT)! : 1.75;
            fgCanvas.drawLine(
              Offset(offset.dx + seg.left, offset.dy + lineY),
              Offset(offset.dx + seg.right, offset.dy + lineY),
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = width
                ..strokeCap = StrokeCap.round
                ..color = strokeColor,
            );
            if (seg.hasNoteCue && _paintDottedCue) {
              final dotY = math.min(seg.strutBottom - 0.8, lineY + 3.0);
              final restDot = _isDark ? 0.65 : 0.72;
              _paintDottedCueLine(
                fgCanvas,
                left: offset.dx + seg.left,
                right: offset.dx + seg.right,
                y: offset.dy + dotY,
                color: inkColor.withValues(
                  alpha:
                      isDimmed
                          ? ui.lerpDouble(restDot, 0.30, hoverT)!
                          : restDot,
                ),
              );
            }
          } else if (seg.style == ReaderAnnotationStyle.wavy) {
            final waveY = math.min(
              seg.strutBottom - 2.6,
              centerY + glyphH * 0.58,
            );
            final width = isFocused ? ui.lerpDouble(1.55, 2.05, hoverT)! : 1.55;
            _paintWavyLine(
              fgCanvas,
              left: offset.dx + seg.left,
              right: offset.dx + seg.right,
              y: offset.dy + waveY,
              strokeWidth: width,
              color: strokeColor,
            );
            if (seg.hasNoteCue && _paintDottedCue) {
              final dotY = math.min(seg.strutBottom - 0.8, waveY + 3.4);
              final restDot = _isDark ? 0.65 : 0.72;
              _paintDottedCueLine(
                fgCanvas,
                left: offset.dx + seg.left,
                right: offset.dx + seg.right,
                y: offset.dy + dotY,
                color: inkColor.withValues(
                  alpha:
                      isDimmed
                          ? ui.lerpDouble(restDot, 0.30, hoverT)!
                          : restDot,
                ),
              );
            }
          }
        }

        // 段间夹批模式：在带想法标注末尾绘制极克制上标圈码（① ② ③…），
        // 零字符注入、不污染选区复制、不撑高行距，手机与桌面均能 0.1 秒对齐原句。
        if (_showInterlinearMarkers &&
            seg.isLastSegment &&
            seg.interlinearIndex != null) {
          final band = _resolveOpticalBandVertical(
            strutTop: seg.strutTop,
            strutBottom: seg.strutBottom,
            glyphTop: seg.glyphTop,
            glyphBottom: seg.glyphBottom,
            glyphH: glyphH,
            extraTopPad: 0.2,
            extraBottomPad: 0.2,
          );
          final restMarkerAlpha = _isDark ? 0.86 : 0.90;
          final markerAlpha =
              isFocused
                  ? ui.lerpDouble(restMarkerAlpha, 1.0, hoverT)!
                  : isDimmed
                  ? ui.lerpDouble(restMarkerAlpha, 0.34, hoverT)!
                  : restMarkerAlpha;
          final markerPainter = TextPainter(
            text: TextSpan(
              text: formatInterlinearMarker(seg.interlinearIndex!),
              style: TextStyle(
                fontFamily: AppTypography.serifFamily,
                fontFamilyFallback: const ['NotoSerifSC', 'NotoSansSC'],
                fontSize: AppTypography.labelMicro,
                fontWeight: FontWeight.w600,
                height: 1.0,
                color: inkColor.withValues(alpha: markerAlpha),
              ),
            ),
            textDirection: TextDirection.ltr,
            textScaler: TextScaler.linear(_textScale),
            maxLines: 1,
          )..layout();
          final bx = math.min(
            math.max(0.0, size.width - markerPainter.width - 0.5),
            seg.right + 1.5,
          );
          final by = math.max(0.0, band.top - 2.2);
          markerPainter.paint(fgCanvas, Offset(offset.dx + bx, offset.dy + by));
          markerPainter.dispose();
        }
      }
    }

    if (_onMarginAnchorsMeasured != null) {
      _onMarginAnchorsMeasured!(marginAnchorsById.values.toList());
    }
  }

  void _paintWavyLine(
    Canvas canvas, {
    required double left,
    required double right,
    required double y,
    required Color color,
    double strokeWidth = 1.6,
  }) {
    if (right - left < 2.0) return;
    const halfWave = 3.6;
    const amplitude = 1.45;
    final path = Path()..moveTo(left, y);
    var x = left;
    var up = true;
    while (x < right) {
      final nextX = math.min(x + halfWave, right);
      final midX = (x + nextX) * 0.5;
      final ctrlY = up ? y - amplitude : y + amplitude;
      path.quadraticBezierTo(midX, ctrlY, nextX, y);
      x = nextX;
      up = !up;
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true
        ..color = color,
    );
  }

  void _paintDottedCueLine(
    Canvas canvas, {
    required double left,
    required double right,
    required double y,
    required Color color,
  }) {
    if (right - left < 2.0) return;
    const radius = 0.85;
    const step = 4.4;
    final paint =
        Paint()
          ..style = PaintingStyle.fill
          ..isAntiAlias = true
          ..color = color;
    for (var x = left + 1.0; x <= right - 1.0; x += step) {
      canvas.drawCircle(Offset(x, y), radius, paint);
    }
  }
}

/// 供悬停 1px 沟道发丝引线读取的精确排布几何快照。
class _TuftePlacedNoteGeometry {
  const _TuftePlacedNoteGeometry({
    required this.annotation,
    required this.anchorY,
    required this.cardTopY,
    required this.cardHeight,
  });

  final ReaderAnnotation annotation;
  final double anchorY;
  final double cardTopY;
  final double cardHeight;
}

/// 宽屏右侧纸面留白区的渐进式 Edward Tufte 铅笔轻注旁批轨道（正文保持绝对居中 0px 偏移）。
///
/// - **精确双向防重叠**：基于 `CustomMultiChildLayout` 获取每条旁批真实像素高度，先向下顺延、
///   触底再向上回拉，充分利用整列留白；极端超限时在底端呈现「+N 条本页旁批」轻胶囊；
/// - **密度自适应**：1–3 条舒展呈现 2–3 行铅笔轻注；≥ 4 条自动收敛为单行书边微注，
///   单页轻松对齐 10+ 条且零挤压；
/// - **双向悬停聚光 + 1px 沟道引线 + 原地展开**：悬停旁批或正文标注同步聚光消歧，
///   并在沟道中浮现 1px 柔弧发丝引线；紧凑/截断条目悬停时原地无抖动浮现完整全文预览。
class ReaderTufteSidenoteRail extends StatefulWidget {
  const ReaderTufteSidenoteRail({
    required this.controller,
    required this.ancestorKey,
    required this.textColumnRight,
    required this.left,
    required this.width,
    required this.palette,
    required this.onTapAnnotation,
    this.hoverAnnotationId,
    this.onOpenAnnotationPanel,
    this.freezeAnchors = false,
    super.key,
  });

  final ReaderMarginNotesController controller;
  final GlobalKey ancestorKey;
  final double textColumnRight;
  final double left;
  final double width;
  final ReaderReadingPalette palette;
  final void Function(ReaderAnnotation annotation, Offset globalAnchor)
  onTapAnnotation;
  final ValueNotifier<String?>? hoverAnnotationId;
  final VoidCallback? onOpenAnnotationPanel;

  /// 退场淡出期间冻结最后一次锚点快照，避免作用域先注销锚点导致退场动效首帧骤消。
  final bool freezeAnchors;

  @override
  State<ReaderTufteSidenoteRail> createState() =>
      _ReaderTufteSidenoteRailState();
}

class _ReaderTufteSidenoteRailState extends State<ReaderTufteSidenoteRail>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<Map<String, _TuftePlacedNoteGeometry>> _placedNotifier =
      ValueNotifier<Map<String, _TuftePlacedNoteGeometry>>(const {});
  final ValueNotifier<int> _overflowCountNotifier = ValueNotifier<int>(0);
  List<({ReaderAnnotation annotation, double topY})> _lastResolvedAnchors =
      const [];

  late final AnimationController _tetherController;
  String? _tetherAnnotationId;

  @override
  void initState() {
    super.initState();
    _tetherController = AnimationController(
      vsync: this,
      duration: MotionToken.press,
      reverseDuration: MotionToken.fast,
    )..addStatusListener((status) {
      if (status == AnimationStatus.dismissed &&
          widget.hoverAnnotationId?.value == null) {
        _tetherAnnotationId = null;
      }
    });
    widget.hoverAnnotationId?.addListener(_handleHoverChanged);
  }

  @override
  void didUpdateWidget(ReaderTufteSidenoteRail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.hoverAnnotationId, widget.hoverAnnotationId)) {
      oldWidget.hoverAnnotationId?.removeListener(_handleHoverChanged);
      widget.hoverAnnotationId?.addListener(_handleHoverChanged);
      _handleHoverChanged();
    }
  }

  @override
  void dispose() {
    widget.hoverAnnotationId?.removeListener(_handleHoverChanged);
    _tetherController.dispose();
    _placedNotifier.dispose();
    _overflowCountNotifier.dispose();
    super.dispose();
  }

  void _handleHoverChanged() {
    if (!mounted) return;
    final nextId = widget.hoverAnnotationId?.value;
    final enterDur = MotionToken.resolve(context, MotionToken.press);
    final exitDur = MotionToken.resolve(context, MotionToken.fast);
    _tetherController.duration = enterDur;
    _tetherController.reverseDuration = exitDur;
    if (nextId != null) {
      _tetherAnnotationId = nextId;
      if (enterDur == Duration.zero) {
        _tetherController.value = 1.0;
      } else {
        _tetherController.forward();
      }
    } else if (_tetherAnnotationId != null) {
      if (exitDur == Duration.zero) {
        _tetherController.value = 0.0;
        _tetherAnnotationId = null;
      } else {
        _tetherController.reverse();
      }
    }
  }

  void _handleLayoutResolved(
    Map<String, _TuftePlacedNoteGeometry> placed,
    int overflowCount,
  ) {
    // 布局回调期间不得同步通知正在 build 的监听者，推迟到帧末更新发丝引线与溢出胶囊。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _placedNotifier.value = placed;
      if (_overflowCountNotifier.value != overflowCount) {
        _overflowCountNotifier.value = overflowCount;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final List<({ReaderAnnotation annotation, double topY})> anchors;
        if (widget.freezeAnchors) {
          anchors = _lastResolvedAnchors;
        } else {
          final ancestorBox =
              widget.ancestorKey.currentContext?.findRenderObject()
                  as RenderBox?;
          if (ancestorBox == null || !ancestorBox.attached) {
            return const SizedBox.shrink();
          }
          anchors = widget.controller.resolveForAncestor(ancestorBox);
          _lastResolvedAnchors = anchors;
        }
        if (anchors.isEmpty) {
          return const SizedBox.shrink();
        }
        final isCompact = anchors.length >= 4;
        final hoverNotifier = widget.hoverAnnotationId;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            if (hoverNotifier != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _TufteTetherPainter(
                      activeIdProvider: () => _tetherAnnotationId,
                      tetherAnimation: _tetherController,
                      placedNotifier: _placedNotifier,
                      textColumnRight: widget.textColumnRight,
                      railLeft: widget.left,
                      isDark: widget.palette.id == ReaderReadingPalette.dark.id,
                    ),
                  ),
                ),
              ),
            Positioned.fill(
              child: CustomMultiChildLayout(
                delegate: _TufteRailLayoutDelegate(
                  anchors: anchors,
                  railLeft: widget.left,
                  railWidth: widget.width,
                  gap: isCompact ? 8.0 : 12.0,
                  onLayoutResolved: _handleLayoutResolved,
                ),
                children: [
                  for (var i = 0; i < anchors.length; i++)
                    LayoutId(
                      id: i,
                      child: SelectionContainer.disabled(
                        child: _TufteSidenoteItem(
                          annotation: anchors[i].annotation,
                          palette: widget.palette,
                          compact: isCompact,
                          hoverAnnotationId: hoverNotifier,
                          onHoverChanged: (hovering) {
                            if (hovering) {
                              hoverNotifier?.value = anchors[i].annotation.id;
                            } else if (hoverNotifier?.value ==
                                anchors[i].annotation.id) {
                              hoverNotifier?.value = null;
                            }
                          },
                          onTap: widget.onTapAnnotation,
                        ),
                      ),
                    ),
                  LayoutId(
                    id: _TufteRailLayoutDelegate.overflowPillId,
                    child: ValueListenableBuilder<int>(
                      valueListenable: _overflowCountNotifier,
                      builder: (context, count, _) {
                        if (count <= 0) return const SizedBox.shrink();
                        return SelectionContainer.disabled(
                          child: _TufteOverflowPill(
                            count: count,
                            palette: widget.palette,
                            onTap: widget.onOpenAnnotationPanel,
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TufteRailLayoutDelegate extends MultiChildLayoutDelegate {
  _TufteRailLayoutDelegate({
    required this.anchors,
    required this.railLeft,
    required this.railWidth,
    required this.gap,
    required this.onLayoutResolved,
  });

  static const Object overflowPillId = 'overflow_pill';

  final List<({ReaderAnnotation annotation, double topY})> anchors;
  final double railLeft;
  final double railWidth;
  final double gap;
  final void Function(
    Map<String, _TuftePlacedNoteGeometry> placed,
    int overflowCount,
  )
  onLayoutResolved;

  static const double _minTopY = 8.0;
  static const double _bottomPad = 14.0;
  static const double _pillReserve = 30.0;

  @override
  void performLayout(Size size) {
    final n = anchors.length;
    if (n == 0) {
      if (hasChild(overflowPillId)) {
        layoutChild(overflowPillId, BoxConstraints.loose(size));
        positionChild(overflowPillId, const Offset(-10000, -10000));
      }
      onLayoutResolved(const {}, 0);
      return;
    }

    final childConstraints = BoxConstraints(
      minWidth: railWidth,
      maxWidth: railWidth,
      maxHeight: 240.0,
    );
    final heights = List<double>.filled(n, 0.0);
    for (var i = 0; i < n; i++) {
      if (hasChild(i)) {
        heights[i] = layoutChild(i, childConstraints).height;
      }
    }
    Size pillSize = Size.zero;
    if (hasChild(overflowPillId)) {
      pillSize = layoutChild(
        overflowPillId,
        BoxConstraints(maxWidth: railWidth, maxHeight: 36.0),
      );
    }

    final maxBottomY = math.max(_minTopY + 40.0, size.height - _bottomPad);

    List<double> solvePositions(int count, double limitBottomY) {
      if (count == 0) return const [];
      final ys = List<double>.filled(count, 0.0);
      // 1) 向下顺延
      for (var i = 0; i < count; i++) {
        final ideal = math.max(_minTopY, anchors[i].topY - 3.0);
        if (i == 0) {
          ys[i] = ideal;
        } else {
          final minAllowed = ys[i - 1] + heights[i - 1] + gap;
          ys[i] = math.max(ideal, minAllowed);
        }
      }
      // 2) 若末条触底，触发反向向上回拉（Upward Pull-Back），充分利用上方留白。
      final overflow = (ys[count - 1] + heights[count - 1]) - limitBottomY;
      if (overflow > 0) {
        ys[count - 1] = math.max(_minTopY, ys[count - 1] - overflow);
        for (var i = count - 2; i >= 0; i--) {
          final maxAllowed = ys[i + 1] - heights[i] - gap;
          if (ys[i] > maxAllowed) {
            ys[i] = maxAllowed;
          }
        }
        // 若顶条被推到 _minTopY 之上，再顺推保底不越上界。
        if (ys[0] < _minTopY) {
          ys[0] = _minTopY;
          for (var i = 1; i < count; i++) {
            final minAllowed = ys[i - 1] + heights[i - 1] + gap;
            if (ys[i] < minAllowed) {
              ys[i] = minAllowed;
            }
          }
        }
      }
      return ys;
    }

    // 先尝试放下全部条目
    var visibleCount = n;
    var ys = solvePositions(n, maxBottomY);
    if (ys.isNotEmpty && ys.last + heights[n - 1] > maxBottomY + 0.5) {
      // 超出底界：留出底部溢出胶囊空间，寻找最大可完整容纳条目数。
      final budgetWithPill = math.max(
        _minTopY + 24.0,
        maxBottomY - _pillReserve,
      );
      visibleCount = 0;
      var used = _minTopY;
      for (var i = 0; i < n; i++) {
        final next = (i == 0 ? 0.0 : gap) + heights[i];
        if (used + next <= budgetWithPill) {
          used += next;
          visibleCount = i + 1;
        } else {
          break;
        }
      }
      if (visibleCount == 0 && n > 0) visibleCount = 1;
      ys = solvePositions(visibleCount, budgetWithPill);
    }

    final placedMap = <String, _TuftePlacedNoteGeometry>{};
    for (var i = 0; i < n; i++) {
      if (!hasChild(i)) continue;
      if (i < visibleCount) {
        positionChild(i, Offset(railLeft, ys[i]));
        placedMap[anchors[i].annotation.id] = _TuftePlacedNoteGeometry(
          annotation: anchors[i].annotation,
          anchorY: anchors[i].topY,
          cardTopY: ys[i],
          cardHeight: heights[i],
        );
      } else {
        positionChild(i, const Offset(-10000, -10000));
      }
    }

    final overflowCount = n - visibleCount;
    if (hasChild(overflowPillId)) {
      if (overflowCount > 0) {
        final pillY =
            visibleCount > 0
                ? math.min(
                  maxBottomY - pillSize.height,
                  ys[visibleCount - 1] + heights[visibleCount - 1] + gap + 2.0,
                )
                : _minTopY;
        positionChild(overflowPillId, Offset(railLeft, pillY));
      } else {
        positionChild(overflowPillId, const Offset(-10000, -10000));
      }
    }

    onLayoutResolved(placedMap, overflowCount);
  }

  @override
  bool shouldRelayout(_TufteRailLayoutDelegate oldDelegate) {
    if (oldDelegate.railLeft != railLeft ||
        oldDelegate.railWidth != railWidth ||
        oldDelegate.gap != gap ||
        oldDelegate.anchors.length != anchors.length) {
      return true;
    }
    for (var i = 0; i < anchors.length; i++) {
      if (oldDelegate.anchors[i].annotation.id != anchors[i].annotation.id ||
          oldDelegate.anchors[i].annotation.note !=
              anchors[i].annotation.note ||
          (oldDelegate.anchors[i].topY - anchors[i].topY).abs() > 0.5) {
        return true;
      }
    }
    return false;
  }
}

/// 悬停缓动羽化 1px 沟道发丝引线：静止时 0 绘制，悬停时以两端渐隐柔弧轻牵正文与旁批（无生硬端点圆球）。
class _TufteTetherPainter extends CustomPainter {
  _TufteTetherPainter({
    required this.activeIdProvider,
    required this.tetherAnimation,
    required this.placedNotifier,
    required this.textColumnRight,
    required this.railLeft,
    required this.isDark,
  }) : super(repaint: Listenable.merge([tetherAnimation, placedNotifier]));

  final String? Function() activeIdProvider;
  final Animation<double> tetherAnimation;
  final ValueNotifier<Map<String, _TuftePlacedNoteGeometry>> placedNotifier;
  final double textColumnRight;
  final double railLeft;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final t = MotionToken.curve.transform(tetherAnimation.value);
    if (t <= 0.005) return;
    final hoveredId = activeIdProvider();
    if (hoveredId == null) return;
    final geom = placedNotifier.value[hoveredId];
    if (geom == null) return;

    final rawColor = ReaderAnnotationHandler.parseAnnotationColor(
      geom.annotation.color,
    );
    final ink = resolveAnnotationInkColor(rawColor, isDark: isDark);
    final peakAlpha = (isDark ? 0.42 : 0.36) * t;

    final startX = textColumnRight + 4.0;
    final endX = railLeft - 4.0;
    if (endX <= startX + 4.0) return;

    final startY = geom.anchorY + 9.0;
    final endY = geom.cardTopY + math.min(11.0, geom.cardHeight * 0.45);
    final midX = (startX + endX) * 0.5;

    final path =
        Path()
          ..moveTo(startX, startY)
          ..cubicTo(midX, startY, midX, endY, endX, endY);

    final shader = ui.Gradient.linear(
      Offset(startX, startY),
      Offset(endX, endY),
      [
        ink.withValues(alpha: 0.0),
        ink.withValues(alpha: peakAlpha),
        ink.withValues(alpha: peakAlpha),
        ink.withValues(alpha: 0.0),
      ],
      const [0.0, 0.22, 0.78, 1.0],
    );

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true
        ..shader = shader,
    );
  }

  @override
  bool shouldRepaint(_TufteTetherPainter oldDelegate) =>
      oldDelegate.textColumnRight != textColumnRight ||
      oldDelegate.railLeft != railLeft ||
      oldDelegate.isDark != isDark;
}

/// 极端多条批注超限时的底部收纳轻胶囊，点击直达批注面板。
class _TufteOverflowPill extends StatefulWidget {
  const _TufteOverflowPill({
    required this.count,
    required this.palette,
    this.onTap,
  });

  final int count;
  final ReaderReadingPalette palette;
  final VoidCallback? onTap;

  @override
  State<_TufteOverflowPill> createState() => _TufteOverflowPillState();
}

class _TufteOverflowPillState extends State<_TufteOverflowPill> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final surface = DesktopReaderSurfaceColors.fromPalette(widget.palette);
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        if (e.buttons == kPrimaryButton) {
          ReaderPointerClaimScope.claimTap(context, e.pointer);
        }
      },
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: MotionToken.reduced(context, MotionToken.fast),
            curve: MotionToken.curve,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: _hovered ? surface.controlFill : surface.cardSurface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: surface.line),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.readerInlineAnnotationOverflowCount(widget.count),
                  style: TextStyle(
                    color: surface.accent,
                    fontSize: AppTypography.labelMicro,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 2),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 13,
                  color: surface.accent,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 页边旁批轨道的平顺显隐承载体：开启时伴随 10px 轻柔横移淡入，关闭时冻结快照优雅淡出并彻底卸载。
class ReaderAnimatedMarginRailSlot extends StatefulWidget {
  const ReaderAnimatedMarginRailSlot({
    required this.visible,
    required this.controller,
    required this.ancestorKey,
    required this.textColumnRight,
    required this.left,
    required this.width,
    required this.palette,
    required this.onTapAnnotation,
    this.hoverAnnotationId,
    this.onOpenAnnotationPanel,
    super.key,
  });

  final bool visible;
  final ReaderMarginNotesController controller;
  final GlobalKey ancestorKey;
  final double textColumnRight;
  final double left;
  final double width;
  final ReaderReadingPalette palette;
  final void Function(ReaderAnnotation annotation, Offset globalAnchor)
  onTapAnnotation;
  final ValueNotifier<String?>? hoverAnnotationId;
  final VoidCallback? onOpenAnnotationPanel;

  @override
  State<ReaderAnimatedMarginRailSlot> createState() =>
      _ReaderAnimatedMarginRailSlotState();
}

class _ReaderAnimatedMarginRailSlotState
    extends State<ReaderAnimatedMarginRailSlot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _curvedAnimation;
  late bool _mounted;

  @override
  void initState() {
    super.initState();
    _mounted = widget.visible;
    _controller = AnimationController(
      vsync: this,
      duration: MotionToken.pageSwitch,
      reverseDuration: MotionToken.fast,
      value: widget.visible ? 1.0 : 0.0,
    )..addStatusListener(_handleStatus);
    _curvedAnimation = CurvedAnimation(
      parent: _controller,
      curve: MotionToken.pageCurve,
      reverseCurve: MotionToken.curveIn,
    );
  }

  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && !widget.visible && _mounted) {
      setState(() => _mounted = false);
    }
  }

  @override
  void didUpdateWidget(ReaderAnimatedMarginRailSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible == widget.visible) return;
    final enterDur = MotionToken.reduced(context, MotionToken.pageSwitch);
    final exitDur = MotionToken.reduced(context, MotionToken.fast);
    _controller.duration = enterDur;
    _controller.reverseDuration = exitDur;
    if (widget.visible) {
      _mounted = true;
      if (enterDur == Duration.zero) {
        _controller.value = 1.0;
      } else {
        _controller.forward();
      }
    } else {
      if (exitDur == Duration.zero) {
        _controller.value = 0.0;
        _mounted = false;
      } else {
        _controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_handleStatus);
    _curvedAnimation.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_mounted) return const SizedBox.shrink();
    return IgnorePointer(
      ignoring: !widget.visible,
      child: AnimatedBuilder(
        animation: _curvedAnimation,
        builder: (context, child) {
          final t = _curvedAnimation.value;
          return Opacity(
            opacity: t,
            alwaysIncludeSemantics: true,
            child: Transform.translate(
              offset: Offset((1.0 - t) * 10.0, 0),
              child: child,
            ),
          );
        },
        child: ReaderTufteSidenoteRail(
          controller: widget.controller,
          ancestorKey: widget.ancestorKey,
          textColumnRight: widget.textColumnRight,
          left: widget.left,
          width: widget.width,
          palette: widget.palette,
          hoverAnnotationId: widget.hoverAnnotationId,
          onTapAnnotation: widget.onTapAnnotation,
          onOpenAnnotationPanel: widget.onOpenAnnotationPanel,
          freezeAnchors: !widget.visible,
        ),
      ),
    );
  }
}

/// 滚动模式单行承载渐进式 Tufte 旁批的自适应容器。
class ReaderScrollSidenoteHost extends StatefulWidget {
  const ReaderScrollSidenoteHost({
    required this.showSidenotes,
    required this.textColumnRight,
    required this.railLeft,
    required this.railWidth,
    required this.palette,
    required this.onTapAnnotation,
    required this.child,
    this.hoverAnnotationId,
    this.onOpenAnnotationPanel,
    super.key,
  });

  final bool showSidenotes;
  final double textColumnRight;
  final double railLeft;
  final double railWidth;
  final ReaderReadingPalette palette;
  final void Function(ReaderAnnotation annotation, Offset globalAnchor)
  onTapAnnotation;
  final ValueNotifier<String?>? hoverAnnotationId;
  final VoidCallback? onOpenAnnotationPanel;
  final Widget child;

  @override
  State<ReaderScrollSidenoteHost> createState() =>
      _ReaderScrollSidenoteHostState();
}

class _ReaderScrollSidenoteHostState extends State<ReaderScrollSidenoteHost> {
  final GlobalKey _rowKey = GlobalKey();
  final ReaderMarginNotesController _controller = ReaderMarginNotesController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ReaderMarginNotesScope(
      controller: widget.showSidenotes ? _controller : null,
      hasExternalSidenotes: widget.showSidenotes,
      hoveredAnnotationId: widget.hoverAnnotationId,
      child: Stack(
        key: _rowKey,
        clipBehavior: Clip.none,
        children: [
          widget.child,
          Positioned.fill(
            child: ReaderAnimatedMarginRailSlot(
              visible: widget.showSidenotes,
              controller: _controller,
              ancestorKey: _rowKey,
              textColumnRight: widget.textColumnRight,
              left: widget.railLeft,
              width: widget.railWidth,
              palette: widget.palette,
              hoverAnnotationId: widget.hoverAnnotationId,
              onTapAnnotation: widget.onTapAnnotation,
              onOpenAnnotationPanel: widget.onOpenAnnotationPanel,
            ),
          ),
        ],
      ),
    );
  }
}

class _TufteSidenoteItem extends StatefulWidget {
  const _TufteSidenoteItem({
    required this.annotation,
    required this.palette,
    required this.compact,
    required this.onTap,
    this.hoverAnnotationId,
    this.onHoverChanged,
  });

  final ReaderAnnotation annotation;
  final ReaderReadingPalette palette;
  final bool compact;
  final void Function(ReaderAnnotation annotation, Offset globalAnchor) onTap;
  final ValueNotifier<String?>? hoverAnnotationId;
  final ValueChanged<bool>? onHoverChanged;

  @override
  State<_TufteSidenoteItem> createState() => _TufteSidenoteItemState();
}

class _TufteSidenoteItemState extends State<_TufteSidenoteItem> {
  bool _selfHovered = false;

  void _handleTap() {
    final box = context.findRenderObject() as RenderBox?;
    final anchor =
        box != null
            ? box.localToGlobal(Offset(box.size.width * 0.25, box.size.height))
            : Offset.zero;
    widget.onTap(widget.annotation, anchor);
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return '';
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return dt.year == DateTime.now().year ? '$m/$d' : '${dt.year}/$m/$d';
  }

  void _setHover(bool hovering) {
    if (_selfHovered == hovering) return;
    setState(() => _selfHovered = hovering);
    widget.onHoverChanged?.call(hovering);
  }

  @override
  Widget build(BuildContext context) {
    final note = widget.annotation.note?.trim() ?? '';
    if (note.isEmpty) return const SizedBox.shrink();
    final isDark = widget.palette.id == ReaderReadingPalette.dark.id;
    final rawSwatch = ReaderAnnotationHandler.parseAnnotationColor(
      widget.annotation.color,
    );
    final ink = resolveAnnotationInkColor(rawSwatch, isDark: isDark);
    final dateLabel = _formatDate(widget.annotation.createdAt);
    final dur = MotionToken.reduced(context, MotionToken.fast);
    final unfoldDur = MotionToken.reduced(context, MotionToken.pageSwitch);

    Widget buildVisual(String? hoveredId) {
      final isHighlighted = _selfHovered || hoveredId == widget.annotation.id;
      final isDimmed = hoveredId != null && !isHighlighted;
      final barColor = ink.withValues(
        alpha:
            isHighlighted
                ? 0.96
                : isDimmed
                ? 0.32
                : (isDark ? 0.58 : 0.68),
      );
      final textColor =
          isHighlighted
              ? widget.palette.onSurface.withValues(alpha: 0.94)
              : widget.palette.onSurfaceVariant.withValues(
                alpha: isDimmed ? 0.42 : 0.74,
              );
      final hoverBg =
          isHighlighted
              ? widget.palette.onSurface.withValues(
                alpha: isDark ? 0.036 : 0.022,
              )
              : Colors.transparent;
      // 方案 A：零卡片原地纸面展开——悬停时直接平滑展开最多 8 行全文，下方邻居沿轨道顺滑让位。
      final maxLines = isHighlighted ? 8 : (widget.compact ? 1 : 3);
      final showDate =
          (!widget.compact || isHighlighted) && dateLabel.isNotEmpty;

      return Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) {
          if (event.buttons == kPrimaryButton) {
            ReaderPointerClaimScope.claimTap(context, event.pointer);
          }
        },
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => _setHover(true),
          onExit: (_) => _setHover(false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _handleTap,
            child: AnimatedContainer(
              duration: dur,
              curve: MotionToken.curve,
              padding: EdgeInsets.fromLTRB(
                0,
                isHighlighted ? 4 : (widget.compact ? 2 : 3),
                6,
                isHighlighted ? 5 : (widget.compact ? 2 : 4),
              ),
              decoration: BoxDecoration(
                color: hoverBg,
                borderRadius: const BorderRadius.only(
                  topRight: Radius.circular(6),
                  bottomRight: Radius.circular(6),
                ),
              ),
              child: AnimatedSize(
                duration: unfoldDur,
                reverseDuration: dur,
                curve: MotionToken.pageCurve,
                alignment: Alignment.topLeft,
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AnimatedContainer(
                        duration: dur,
                        curve: MotionToken.curve,
                        width: isHighlighted ? 2.4 : 1.8,
                        margin: const EdgeInsets.symmetric(vertical: 2),
                        decoration: BoxDecoration(
                          color: barColor,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AnimatedDefaultTextStyle(
                              duration: dur,
                              curve: MotionToken.curve,
                              style: DefaultTextStyle.of(
                                context,
                              ).style.copyWith(
                                color: textColor,
                                fontSize: AppTypography.bodySmall,
                                height:
                                    (!widget.compact || isHighlighted)
                                        ? 1.54
                                        : 1.42,
                                letterSpacing: 0.1,
                              ),
                              child: Text(
                                note,
                                maxLines: maxLines,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (showDate) ...[
                              const SizedBox(height: 3),
                              AnimatedDefaultTextStyle(
                                duration: dur,
                                curve: MotionToken.curve,
                                style: DefaultTextStyle.of(
                                  context,
                                ).style.copyWith(
                                  color: widget.palette.faint.withValues(
                                    alpha:
                                        isHighlighted
                                            ? 0.84
                                            : (isDimmed ? 0.34 : 0.56),
                                  ),
                                  fontSize: AppTypography.labelMicro,
                                  height: 1.2,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                                child: Text(dateLabel),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final notifier = widget.hoverAnnotationId;
    if (notifier == null) {
      return buildVisual(null);
    }
    return ValueListenableBuilder<String?>(
      valueListenable: notifier,
      builder: (_, hoveredId, _) => buildVisual(hoveredId),
    );
  }
}

/// 段间夹批的平滑折叠/展开槽位：切入段间夹批时段落温润让开并淡入，切出时平滑收拢归零。
///
/// 非段间夹批态下高度严格为 0 且不挂载 [ReaderInterlinearNoteBlock]，对常规阅读与分页测量零开销。
class ReaderAnimatedInterlinearSlot extends StatelessWidget {
  const ReaderAnimatedInterlinearSlot({
    required this.visible,
    required this.annotations,
    required this.palette,
    required this.onTapAnnotation,
    this.topSpacing = 0.0,
    super.key,
  });

  final bool visible;
  final List<ReaderAnnotation> annotations;
  final ReaderReadingPalette palette;
  final void Function(ReaderAnnotation annotation, Offset globalAnchor)?
  onTapAnnotation;
  final double topSpacing;

  @override
  Widget build(BuildContext context) {
    if (annotations.isEmpty) return const SizedBox.shrink();
    final enterDur = MotionToken.reduced(context, MotionToken.pageSwitch);
    final exitDur = MotionToken.reduced(context, MotionToken.fast);

    final Widget activeChild =
        topSpacing > 0
            ? Padding(
              key: const ValueKey('reader_interlinear_visible'),
              padding: EdgeInsets.only(top: topSpacing),
              child: ReaderInterlinearNoteBlock(
                annotations: annotations,
                palette: palette,
                onTapAnnotation: onTapAnnotation,
              ),
            )
            : ReaderInterlinearNoteBlock(
              key: const ValueKey('reader_interlinear_visible'),
              annotations: annotations,
              palette: palette,
              onTapAnnotation: onTapAnnotation,
            );

    return ClipRect(
      child: AnimatedSize(
        duration: enterDur,
        reverseDuration: exitDur,
        curve: MotionToken.pageCurve,
        alignment: Alignment.topLeft,
        child: AnimatedSwitcher(
          duration: enterDur,
          reverseDuration: exitDur,
          switchInCurve: MotionToken.pageCurve,
          switchOutCurve: MotionToken.curveIn,
          layoutBuilder:
              (currentChild, previousChildren) => excludeExitingSemanticsStack(
                currentChild,
                previousChildren,
                alignment: Alignment.topLeft,
              ),
          transitionBuilder: semanticsSafeFadeTransition,
          child:
              visible
                  ? activeChild
                  : const SizedBox.shrink(
                    key: ValueKey('reader_interlinear_hidden'),
                  ),
        ),
      ),
    );
  }
}

/// 古籍朱批评点体段间轻夹批（Classical Interlinear Commentary）：
///
/// 彻底摆脱与原书引用块撞车的左竖条形态，采用柔和微衬纸签 + 古籍圈码（① ② ③…）
/// 与正文句尾微印圈码一一呼应；多条批注同段时自动附加淡墨简短引词（`「……」`）实现
/// 零悬停 0.1 秒消歧；单条超 3 行温和收束，点击原地弹出完整轻浮批注卡并通过
/// [ReaderPointerClaimScope] 阻断误翻页。
class ReaderInterlinearNoteBlock extends StatelessWidget {
  const ReaderInterlinearNoteBlock({
    required this.annotations,
    required this.palette,
    required this.onTapAnnotation,
    this.startIndex = 1,
    super.key,
  });

  /// 外层留白、纸签内边距与行间距常量，渲染侧与分页测高侧 100% 同源。
  static const int maxDisplayLines = 3;
  static const double slipMarginLeft = 16.0;
  static const double slipMarginRight = 10.0;
  static const double slipMarginTop = 6.0;
  static const double slipMarginBottom = 6.0;
  static const double slipPadHorizontal = 12.0;
  static const double slipPadVertical = 8.0;
  static const double rowGap = 6.0;
  static const double rowVerticalPadding = 4.0;
  static const double _rowSafetySlack = 2.0;

  /// 与渲染侧共用的古籍衬线批注正文样式（消除跨平台字体回退折行误差）。
  static TextStyle noteBodyTextStyle({required Color color}) => TextStyle(
    fontFamily: AppTypography.serifFamily,
    fontFamilyFallback: const ['NotoSerifSC', 'NotoSansSC'],
    color: color,
    fontSize: AppTypography.bodyMedium,
    height: 1.62,
    letterSpacing: 0.2,
  );

  /// 圈码印记样式（① ② ③…）。
  static TextStyle noteMarkerTextStyle({required Color color}) => TextStyle(
    fontFamily: AppTypography.serifFamily,
    fontFamilyFallback: const ['NotoSerifSC', 'NotoSansSC'],
    color: color,
    fontSize: AppTypography.bodyMedium,
    fontWeight: FontWeight.w600,
    height: 1.62,
  );

  /// 同段多条批注时的极简引词（最多 8 字，例如 `「灵魂的冒险…」`），用于零悬停快速消歧。
  static String? buildQuoteLeadIn(
    ReaderAnnotation annotation, {
    required bool multiNote,
  }) {
    if (!multiNote) return null;
    final raw = (annotation.highlightText ?? '').replaceAll(RegExp(r'\s+'), '');
    if (raw.isEmpty) return null;
    final excerpt = raw.length <= 8 ? raw : '${raw.substring(0, 8)}…';
    return '「$excerpt」';
  }

  /// 构建单条段间夹批的富文本 Span（测高与渲染共用同一份结构）。
  static TextSpan buildNoteTextSpan({
    required ReaderAnnotation annotation,
    required int displayIndex,
    required bool multiNote,
    required Color markerColor,
    required Color quoteColor,
    required Color bodyColor,
  }) {
    final note = (annotation.note ?? '').trim();
    final leadIn = buildQuoteLeadIn(annotation, multiNote: multiNote);
    return TextSpan(
      style: noteBodyTextStyle(color: bodyColor),
      children: [
        TextSpan(
          text: '${formatInterlinearMarker(displayIndex)} ',
          style: noteMarkerTextStyle(color: markerColor),
        ),
        if (leadIn != null)
          TextSpan(
            text: '$leadIn ',
            style: TextStyle(
              color: quoteColor,
              fontSize: AppTypography.bodySmall,
            ),
          ),
        TextSpan(text: note),
      ],
    );
  }

  /// 精确测量一组段间夹批在 [availableWidth] 下占据的垂直像素高度（含纸签内外边距与 3 行上限）。
  ///
  /// 供分页引擎预留页面高度预算，确保夹批始终同页完整展示且不挤裁页底正文。
  static double measureHeight(
    List<ReaderAnnotation> annotations, {
    required double availableWidth,
    double textScale = 1.0,
    double topSpacing = 0.0,
    int startIndex = 1,
  }) {
    final valid = <ReaderAnnotation>[
      for (final a in annotations)
        if ((a.note ?? '').trim().isNotEmpty) a,
    ];
    if (valid.isEmpty) return 0.0;

    final multiNote = valid.length >= 2;
    final textMaxWidth = math.max(
      40.0,
      availableWidth -
          slipMarginLeft -
          slipMarginRight -
          slipPadHorizontal * 2 -
          8.0,
    );
    var total =
        topSpacing +
        slipMarginTop +
        slipMarginBottom +
        slipPadVertical * 2 +
        2.0;
    for (var i = 0; i < valid.length; i++) {
      if (i > 0) total += rowGap;
      final painter = TextPainter(
        text: buildNoteTextSpan(
          annotation: valid[i],
          displayIndex: startIndex + i,
          multiNote: multiNote,
          markerColor: Colors.black,
          quoteColor: Colors.black,
          bodyColor: Colors.black,
        ),
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.linear(textScale),
        maxLines: maxDisplayLines,
        ellipsis: '…',
      )..layout(maxWidth: textMaxWidth);
      total += painter.height + rowVerticalPadding + _rowSafetySlack;
      painter.dispose();
    }
    return total;
  }

  final List<ReaderAnnotation> annotations;
  final ReaderReadingPalette palette;
  final void Function(ReaderAnnotation annotation, Offset globalAnchor)?
  onTapAnnotation;

  /// 该组夹批的起始圈码序号（默认 1，对应 ① ② ③…）。
  final int startIndex;

  @override
  Widget build(BuildContext context) {
    final valid = <ReaderAnnotation>[
      for (final a in annotations)
        if ((a.note ?? '').trim().isNotEmpty) a,
    ];
    if (valid.isEmpty) return const SizedBox.shrink();
    final isDark = palette.id == ReaderReadingPalette.dark.id;
    final slipBg = palette.onSurface.withValues(alpha: isDark ? 0.036 : 0.025);
    final slipBorder = palette.line.withValues(alpha: palette.line.a * 0.78);
    final multiNote = valid.length >= 2;

    return SelectionContainer.disabled(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          slipMarginLeft,
          slipMarginTop,
          slipMarginRight,
          slipMarginBottom,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: slipBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: slipBorder, width: 0.6),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: slipPadHorizontal,
              vertical: slipPadVertical,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < valid.length; i++) ...[
                  if (i > 0) const SizedBox(height: rowGap),
                  _InterlinearNoteRow(
                    annotation: valid[i],
                    displayIndex: startIndex + i,
                    multiNote: multiNote,
                    palette: palette,
                    onTap: onTapAnnotation,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InterlinearNoteRow extends StatefulWidget {
  const _InterlinearNoteRow({
    required this.annotation,
    required this.displayIndex,
    required this.multiNote,
    required this.palette,
    this.onTap,
  });

  final ReaderAnnotation annotation;
  final int displayIndex;
  final bool multiNote;
  final ReaderReadingPalette palette;
  final void Function(ReaderAnnotation annotation, Offset globalAnchor)? onTap;

  @override
  State<_InterlinearNoteRow> createState() => _InterlinearNoteRowState();
}

class _InterlinearNoteRowState extends State<_InterlinearNoteRow> {
  bool _selfHovered = false;
  ValueNotifier<String?>? _hoverNotifier;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _hoverNotifier = ReaderMarginNotesScope.hoverNotifierOf(context);
  }

  @override
  void dispose() {
    if (_selfHovered && _hoverNotifier?.value == widget.annotation.id) {
      _hoverNotifier?.value = null;
    }
    super.dispose();
  }

  void _setHover(bool hovering) {
    if (_selfHovered == hovering) return;
    setState(() => _selfHovered = hovering);
    final notifier = _hoverNotifier;
    if (notifier == null) return;
    if (hovering) {
      notifier.value = widget.annotation.id;
    } else if (notifier.value == widget.annotation.id) {
      notifier.value = null;
    }
  }

  void _handleTap() {
    final cb = widget.onTap;
    if (cb == null) return;
    final box = context.findRenderObject() as RenderBox?;
    final anchor =
        box != null
            ? box.localToGlobal(Offset(box.size.width * 0.5, box.size.height))
            : Offset.zero;
    cb(widget.annotation, anchor);
  }

  @override
  Widget build(BuildContext context) {
    final note = (widget.annotation.note ?? '').trim();
    if (note.isEmpty) return const SizedBox.shrink();
    final isDark = widget.palette.id == ReaderReadingPalette.dark.id;
    final ink = resolveAnnotationInkColor(
      ReaderAnnotationHandler.parseAnnotationColor(widget.annotation.color),
      isDark: isDark,
    );
    final dur = MotionToken.reduced(context, MotionToken.fast);

    Widget buildVisual(String? hoveredId) {
      final isHighlighted = _selfHovered || hoveredId == widget.annotation.id;
      final isDimmed = hoveredId != null && !isHighlighted;
      final markerColor = ink.withValues(
        alpha:
            isHighlighted
                ? 1.0
                : isDimmed
                ? 0.36
                : (isDark ? 0.86 : 0.90),
      );
      final quoteColor = widget.palette.onSurfaceVariant.withValues(
        alpha:
            isHighlighted
                ? 0.86
                : isDimmed
                ? 0.36
                : (isDark ? 0.68 : 0.64),
      );
      final bodyColor =
          isHighlighted
              ? widget.palette.onSurface.withValues(alpha: 0.95)
              : widget.palette.onSurfaceVariant.withValues(
                alpha: isDimmed ? 0.44 : 0.88,
              );

      return Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) {
          if (e.buttons == kPrimaryButton && widget.onTap != null) {
            ReaderPointerClaimScope.claimTap(context, e.pointer);
          }
        },
        child: MouseRegion(
          cursor:
              widget.onTap != null
                  ? SystemMouseCursors.click
                  : SystemMouseCursors.basic,
          onEnter: (_) => _setHover(true),
          onExit: (_) => _setHover(false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap != null ? _handleTap : null,
            child: AnimatedContainer(
              duration: dur,
              curve: MotionToken.curve,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              decoration: BoxDecoration(
                color:
                    isHighlighted
                        ? widget.palette.onSurface.withValues(
                          alpha: isDark ? 0.048 : 0.032,
                        )
                        : Colors.transparent,
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text.rich(
                ReaderInterlinearNoteBlock.buildNoteTextSpan(
                  annotation: widget.annotation,
                  displayIndex: widget.displayIndex,
                  multiNote: widget.multiNote,
                  markerColor: markerColor,
                  quoteColor: quoteColor,
                  bodyColor: bodyColor,
                ),
                maxLines: ReaderInterlinearNoteBlock.maxDisplayLines,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
      );
    }

    final notifier = _hoverNotifier;
    if (notifier == null) {
      return buildVisual(null);
    }
    return ValueListenableBuilder<String?>(
      valueListenable: notifier,
      builder: (_, hoveredId, _) => buildVisual(hoveredId),
    );
  }
}

/// 三样式（荧光高亮 / 直线下划线 / 波浪下划线）极简选择器。
///
/// 统一复用于选区暗色浮条、正文轻浮批注卡与批注编辑弹窗。
class ReaderAnnotationStylePicker extends StatelessWidget {
  const ReaderAnnotationStylePicker({
    required this.selectedStyle,
    required this.accentColor,
    required this.onSelect,
    this.darkToolbar = false,
    this.foregroundColor,
    this.activeFillColor,
    super.key,
  });

  final ReaderAnnotationStyle selectedStyle;
  final Color accentColor;
  final ValueChanged<ReaderAnnotationStyle> onSelect;
  final bool darkToolbar;
  final Color? foregroundColor;
  final Color? activeFillColor;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final fg =
        foregroundColor ??
        (darkToolbar ? Colors.white : Theme.of(context).colorScheme.onSurface);
    final activeBg =
        activeFillColor ??
        (darkToolbar
            ? Colors.white.withValues(alpha: 0.16)
            : fg.withValues(alpha: 0.09));
    final effectiveAccent =
        darkToolbar
            ? accentColor
            : resolveAnnotationInkColor(
              accentColor,
              isDark: Theme.of(context).brightness == Brightness.dark,
            );

    String tooltipOf(ReaderAnnotationStyle style) => switch (style) {
      ReaderAnnotationStyle.highlight => l10n.readerAnnotationStyleHighlight,
      ReaderAnnotationStyle.underline => l10n.readerAnnotationStyleUnderline,
      ReaderAnnotationStyle.wavy => l10n.readerAnnotationStyleWavy,
    };

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final style in ReaderAnnotationStyle.values) ...[
          _StyleGlyphButton(
            style: style,
            selected: selectedStyle == style,
            tooltip: tooltipOf(style),
            accentColor: effectiveAccent,
            foregroundColor: fg,
            activeFillColor: activeBg,
            onTap: () => onSelect(style),
          ),
          if (style != ReaderAnnotationStyle.values.last)
            const SizedBox(width: 2),
        ],
      ],
    );
  }
}

class _StyleGlyphButton extends StatefulWidget {
  const _StyleGlyphButton({
    required this.style,
    required this.selected,
    required this.tooltip,
    required this.accentColor,
    required this.foregroundColor,
    required this.activeFillColor,
    required this.onTap,
  });

  final ReaderAnnotationStyle style;
  final bool selected;
  final String tooltip;
  final Color accentColor;
  final Color foregroundColor;
  final Color activeFillColor;
  final VoidCallback onTap;

  @override
  State<_StyleGlyphButton> createState() => _StyleGlyphButtonState();
}

class _StyleGlyphButtonState extends State<_StyleGlyphButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      child: Semantics(
        button: true,
        selected: widget.selected,
        label: widget.tooltip,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            child: AnimatedContainer(
              duration: MotionToken.reduced(context, MotionToken.fast),
              curve: MotionToken.curve,
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color:
                    widget.selected
                        ? widget.activeFillColor
                        : _hovered
                        ? widget.activeFillColor.withValues(alpha: 0.55)
                        : Colors.transparent,
                borderRadius: BorderRadius.circular(7),
              ),
              child: CustomPaint(
                painter: _StyleGlyphPainter(
                  style: widget.style,
                  glyphColor: widget.foregroundColor.withValues(
                    alpha: widget.selected ? 0.96 : 0.68,
                  ),
                  markColor: widget.accentColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StyleGlyphPainter extends CustomPainter {
  const _StyleGlyphPainter({
    required this.style,
    required this.glyphColor,
    required this.markColor,
  });

  final ReaderAnnotationStyle style;
  final Color glyphColor;
  final Color markColor;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * 0.5;
    final cy = size.height * 0.44;
    if (style == ReaderAnnotationStyle.highlight) {
      final band = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy), width: 14, height: 11),
        const Radius.circular(2.5),
      );
      canvas.drawRRect(
        band,
        Paint()..color = markColor.withValues(alpha: 0.45),
      );
    }

    final aPaint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = glyphColor;
    final aPath =
        Path()
          ..moveTo(cx - 4.0, cy + 4.2)
          ..lineTo(cx, cy - 4.5)
          ..lineTo(cx + 4.0, cy + 4.2);
    canvas.drawPath(aPath, aPaint);
    canvas.drawLine(
      Offset(cx - 2.4, cy + 1.3),
      Offset(cx + 2.4, cy + 1.3),
      aPaint,
    );

    if (style == ReaderAnnotationStyle.underline) {
      canvas.drawLine(
        Offset(cx - 6.2, size.height - 5.2),
        Offset(cx + 6.2, size.height - 5.2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round
          ..color = markColor,
      );
    } else if (style == ReaderAnnotationStyle.wavy) {
      final y = size.height - 5.0;
      final wave = Path()..moveTo(cx - 6.5, y);
      var x = cx - 6.5;
      var up = true;
      while (x < cx + 6.5) {
        final nextX = math.min(x + 3.25, cx + 6.5);
        wave.quadraticBezierTo(
          (x + nextX) * 0.5,
          up ? y - 1.5 : y + 1.5,
          nextX,
          y,
        );
        x = nextX;
        up = !up;
      }
      canvas.drawPath(
        wave,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = markColor,
      );
    }
  }

  @override
  bool shouldRepaint(_StyleGlyphPainter oldDelegate) =>
      oldDelegate.style != style ||
      oldDelegate.glyphColor != glyphColor ||
      oldDelegate.markColor != markColor;
}

/// 点击正文标注、页边旁批或段间夹批后就地弹出的同纸面轻浮批注卡（支持 3 样式 × 5 色实时切换）。
class ReaderInlineAnnotationPopover extends StatelessWidget {
  const ReaderInlineAnnotationPopover({
    required this.anchor,
    required this.annotation,
    required this.palette,
    required this.onDismiss,
    this.onEdit,
    this.onDelete,
    this.onChangeColor,
    this.onChangeStyle,
    super.key,
  });

  final Offset anchor;
  final ReaderAnnotation annotation;
  final ReaderReadingPalette palette;
  final VoidCallback onDismiss;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final ValueChanged<String>? onChangeColor;
  final ValueChanged<String>? onChangeStyle;

  String _formatDate(DateTime? dt) {
    if (dt == null) return '';
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return dt.year == DateTime.now().year ? '$m/$d' : '${dt.year}/$m/$d';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final surface = DesktopReaderSurfaceColors.fromPalette(palette);
    final swatch = ReaderAnnotationHandler.parseAnnotationColor(
      annotation.color,
    );
    final dateLabel = _formatDate(annotation.createdAt);
    final normalizedColor = annotation.color.trim().toUpperCase();
    final currentStyle = annotation.annotationStyle;
    final trimmedNote = (annotation.note ?? '').trim();
    final trimmedQuote = (annotation.highlightText ?? '').trim();

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onDismiss,
            child: const SizedBox.expand(),
          ),
        ),
        CustomSingleChildLayout(
          delegate: _InlinePopoverLayoutDelegate(anchor: anchor),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: 1.0),
            duration: MotionToken.reduced(context, MotionToken.fast),
            curve: MotionToken.pageCurve,
            builder: (context, t, child) {
              return Opacity(
                opacity: t,
                alwaysIncludeSemantics: true,
                child: Transform.translate(
                  offset: Offset(0, (1.0 - t) * 4.0),
                  child: Transform.scale(
                    scale: ui.lerpDouble(0.97, 1.0, t)!,
                    child: child,
                  ),
                ),
              );
            },
            child: Material(
              color: Colors.transparent,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 332, minWidth: 256),
                decoration: BoxDecoration(
                  color: surface.panelSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: surface.panelBorder),
                  boxShadow: [
                    BoxShadow(
                      color: surface.shadowAmbient.withValues(
                        alpha: surface.shadowAmbient.a * 0.65,
                      ),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                padding: const EdgeInsets.fromLTRB(14, 10, 10, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: swatch,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            dateLabel.isEmpty
                                ? l10n.readerAnnotations
                                : '${l10n.readerAnnotations} · $dateLabel',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: surface.faint,
                              fontSize: AppTypography.labelMicro,
                              fontWeight: FontWeight.w500,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                        if (onEdit != null)
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip:
                                trimmedNote.isEmpty
                                    ? l10n.readerAddAnnotation
                                    : l10n.readerEditAnnotation,
                            iconSize: 15,
                            color: surface.onSurfaceVariant,
                            onPressed: onEdit,
                            icon: const Icon(Icons.edit_outlined),
                          ),
                        if (onDelete != null)
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: l10n.readerDeleteAnnotation,
                            iconSize: 15,
                            color: surface.onSurfaceVariant,
                            onPressed: onDelete,
                            icon: const Icon(Icons.delete_outline_rounded),
                          ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip:
                              MaterialLocalizations.of(
                                context,
                              ).closeButtonTooltip,
                          iconSize: 15,
                          color: surface.onSurfaceVariant,
                          onPressed: onDismiss,
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    if (trimmedNote.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 180),
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.only(right: 4),
                          child: Text(
                            trimmedNote,
                            style: TextStyle(
                              color: surface.onSurface,
                              fontSize: AppTypography.bodyMedium,
                              height: 1.6,
                            ),
                          ),
                        ),
                      ),
                    ] else if (trimmedQuote.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        trimmedQuote,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppTypography.serifFamily,
                          fontFamilyFallback: AppTypography.serifFamilyFallback,
                          color: surface.onSurfaceVariant,
                          fontSize: AppTypography.bodySmall,
                          height: 1.55,
                        ),
                      ),
                    ],
                    if (onChangeColor != null || onChangeStyle != null) ...[
                      const SizedBox(height: 10),
                      Divider(height: 1, thickness: 1, color: surface.line),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          if (onChangeColor != null)
                            for (final hex
                                in ReaderHighlightPalette.colors) ...[
                              MouseRegion(
                                cursor: SystemMouseCursors.click,
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => onChangeColor!(hex),
                                  child: Container(
                                    width: 22,
                                    height: 22,
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color:
                                            normalizedColor == hex
                                                ? surface.onSurface
                                                : Colors.transparent,
                                        width: 1.4,
                                      ),
                                    ),
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color:
                                            ReaderAnnotationHandler.parseAnnotationColor(
                                              hex,
                                            ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                            ],
                          if (onChangeColor != null &&
                              onChangeStyle != null) ...[
                            const Spacer(),
                            Container(
                              width: 1,
                              height: 16,
                              margin: const EdgeInsets.symmetric(horizontal: 6),
                              color: surface.line,
                            ),
                          ],
                          if (onChangeStyle != null)
                            ReaderAnnotationStylePicker(
                              selectedStyle: currentStyle,
                              accentColor: swatch,
                              foregroundColor: surface.onSurface,
                              activeFillColor: surface.controlFill,
                              onSelect:
                                  (style) => onChangeStyle!(style.wireValue),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _InlinePopoverLayoutDelegate extends SingleChildLayoutDelegate {
  const _InlinePopoverLayoutDelegate({required this.anchor});

  final Offset anchor;

  static const double _margin = 14.0;
  static const double _gap = 12.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final idealX = anchor.dx - childSize.width * 0.5;
    final x = idealX.clamp(
      _margin,
      math.max(_margin, size.width - childSize.width - _margin),
    );
    final belowY = anchor.dy + _gap;
    final aboveY = anchor.dy - childSize.height - _gap;
    final y =
        belowY + childSize.height <= size.height - _margin
            ? belowY
            : aboveY.clamp(
              _margin,
              math.max(_margin, size.height - childSize.height - _margin),
            );
    return Offset(x.toDouble(), y.toDouble());
  }

  @override
  bool shouldRelayout(_InlinePopoverLayoutDelegate oldDelegate) =>
      oldDelegate.anchor != anchor;
}
