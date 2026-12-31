import 'dart:async' show Timer, unawaited;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/features/reader/application/reader_tts_playback_controller.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_inline_highlight_layer.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_tts_voice_sheet.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';

/// 阅读器模式 B：独立「歌词式」句子级沉浸听书视图。
///
/// - 朗读单位为自然句（[TtsSentenceChunk]），当前句居中高亮、周围句渐隐；
/// - 拖动/滚轮浏览句子列表不立即跳转音频，而是升起「跳到这里播放」确认胶囊，
///   确认后才 seek；放弃拖动 3 秒后自动平滑滑回当前朗读句；
/// - 可随时点击「返回原文」退回模式 A 并自动同步到当前朗读句，全程不中断语音。
class ReaderTtsImmersiveView extends StatefulWidget {
  const ReaderTtsImmersiveView({
    required this.controller,
    required this.settings,
    required this.bookTitle,
    required this.chapterTitle,
    required this.onBackToText,
    this.authorName,
    this.onPreviousChapter,
    this.onNextChapter,
    this.hasPreviousChapter = false,
    this.hasNextChapter = false,
    this.scrubSnapBackDelay = const Duration(seconds: 3),
    super.key,
  });

  final ReaderTtsPlaybackController controller;
  final ReaderViewSettings settings;
  final String bookTitle;
  final String chapterTitle;
  final String? authorName;

  /// 退出沉浸听书、返回阅读正文并同步定位到当前句（不停止音频）。
  final VoidCallback onBackToText;

  final VoidCallback? onPreviousChapter;
  final VoidCallback? onNextChapter;
  final bool hasPreviousChapter;
  final bool hasNextChapter;

  /// 放弃拖动后自动滑回当前朗读句的等待时长（默认 3 秒，测试可缩短）。
  final Duration scrubSnapBackDelay;

  @override
  State<ReaderTtsImmersiveView> createState() => _ReaderTtsImmersiveViewState();
}

class _ReaderTtsImmersiveViewState extends State<ReaderTtsImmersiveView> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _stageKey = GlobalKey();
  final Map<int, double> _measuredItemHeights = <int, double>{};
  final Map<int, BuildContext> _mountedItemContexts = <int, BuildContext>{};

  bool _isScrubbing = false;
  int _previewIndex = 0;
  int _lastSyncedActiveIndex = -1;
  String _lastChapterId = '';
  double _stageHeight = 520;
  double _contentWidth = 560;
  bool _programmaticScrolling = false;
  bool _showSpeedStrip = false;
  bool _previewSyncScheduled = false;
  Timer? _scrubSnapBackTimer;

  static const double _focusAnchorRatio = 0.40;
  static const List<double> _speedPresets = <double>[
    0.5,
    0.75,
    1.0,
    1.25,
    1.5,
    1.75,
    2.0,
  ];

  @override
  void initState() {
    super.initState();
    _lastChapterId = widget.controller.chapterId;
    _lastSyncedActiveIndex = widget.controller.chunkIndex;
    _previewIndex = widget.controller.chunkIndex;
    widget.controller.addListener(_handleControllerChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _scrollToSentence(widget.controller.chunkIndex, animate: false);
    });
  }

  @override
  void didUpdateWidget(covariant ReaderTtsImmersiveView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.removeListener(_handleControllerChanged);
      widget.controller.addListener(_handleControllerChanged);
      _measuredItemHeights.clear();
      _lastChapterId = widget.controller.chapterId;
      _lastSyncedActiveIndex = widget.controller.chunkIndex;
      _previewIndex = widget.controller.chunkIndex;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _scrollToSentence(widget.controller.chunkIndex, animate: false);
        }
      });
    }
  }

  @override
  void dispose() {
    _scrubSnapBackTimer?.cancel();
    _scrubSnapBackTimer = null;
    widget.controller.removeListener(_handleControllerChanged);
    _scrollController.dispose();
    super.dispose();
  }

  void _handleControllerChanged() {
    if (!mounted) return;
    final ctrl = widget.controller;
    final chapterChanged = ctrl.chapterId != _lastChapterId;
    if (chapterChanged) {
      _lastChapterId = ctrl.chapterId;
      _measuredItemHeights.clear();
      _cancelScrubState(scrollBack: false);
      _lastSyncedActiveIndex = ctrl.chunkIndex;
      _previewIndex = ctrl.chunkIndex;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _scrollToSentence(ctrl.chunkIndex, animate: false);
        }
      });
      return;
    }

    final nextIndex = ctrl.chunkIndex;
    if (nextIndex != _lastSyncedActiveIndex) {
      _lastSyncedActiveIndex = nextIndex;
      if (!_isScrubbing) {
        _previewIndex = nextIndex;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_isScrubbing) {
            _scrollToSentence(nextIndex, animate: true);
          }
        });
      }
    }
  }

  double get _verticalPadding => math.max(120.0, _stageHeight * 0.36);

  /// 估算未渲染句子的占位高度，供跨多句平滑居中与拖动准星快速定位。
  double _itemExtentFor(int index, List<TtsSentenceChunk> chunks) {
    final measured = _measuredItemHeights[index];
    if (measured != null && measured > 0) return measured;
    if (index < 0 || index >= chunks.length) return 72.0;
    final textLen = chunks[index].text.length;
    final charsPerLine = math.max(12, (_contentWidth / 22.0).floor());
    final lines = math.max(1, (textLen / charsPerLine).ceil());
    return (lines * 34.0 + 30.0).clamp(62.0, 420.0);
  }

  /// 计算让第 [index] 句中心对齐视口光学焦点（40% 高度）所需的滚动偏移。
  double _targetScrollOffsetFor(int index, List<TtsSentenceChunk> chunks) {
    if (chunks.isEmpty) return 0.0;
    final clamped = index.clamp(0, chunks.length - 1);
    var offset = _verticalPadding;
    for (var i = 0; i < clamped; i++) {
      offset += _itemExtentFor(i, chunks);
    }
    final itemCenter = offset + _itemExtentFor(clamped, chunks) * 0.5;
    final target = itemCenter - _stageHeight * _focusAnchorRatio;
    if (!_scrollController.hasClients) {
      return math.max(0.0, target);
    }
    return target.clamp(0.0, _scrollController.position.maxScrollExtent);
  }

  /// 根据当前滚动位置反算距离视口光学焦点（40% 高度）最近的句子下标。
  ///
  /// 优先直接读取已挂载条目的真实舞台坐标，避免长章前缀高度估算累积漂移导致准星与高亮错位。
  int _nearestSentenceToFocus(
    double scrollOffset,
    List<TtsSentenceChunk> chunks,
  ) {
    if (chunks.isEmpty) return 0;
    final stageBox = _stageKey.currentContext?.findRenderObject();
    if (stageBox is RenderBox &&
        stageBox.attached &&
        stageBox.hasSize &&
        _mountedItemContexts.isNotEmpty) {
      final targetScreenY = stageBox.size.height * _focusAnchorRatio;
      int? bestMounted;
      var bestDist = double.infinity;
      final staleKeys = <int>[];
      for (final entry in _mountedItemContexts.entries) {
        final ctx = entry.value;
        if (!ctx.mounted) {
          staleKeys.add(entry.key);
          continue;
        }
        final box = ctx.findRenderObject();
        if (box is! RenderBox || !box.attached || !box.hasSize) continue;
        final centerY =
            box
                .localToGlobal(
                  Offset(0, box.size.height * 0.5),
                  ancestor: stageBox,
                )
                .dy;
        final dist = (centerY - targetScreenY).abs();
        if (dist < bestDist) {
          bestDist = dist;
          bestMounted = entry.key;
        }
      }
      for (final k in staleKeys) {
        _mountedItemContexts.remove(k);
      }
      if (bestMounted != null) {
        return bestMounted.clamp(0, chunks.length - 1);
      }
    }

    final focusY = scrollOffset + _stageHeight * _focusAnchorRatio;
    var cursor = _verticalPadding;
    var bestIndex = 0;
    var bestDistance = double.infinity;
    for (var i = 0; i < chunks.length; i++) {
      final h = _itemExtentFor(i, chunks);
      final center = cursor + h * 0.5;
      final dist = (center - focusY).abs();
      if (dist < bestDistance) {
        bestDistance = dist;
        bestIndex = i;
      }
      cursor += h;
    }
    return bestIndex;
  }

  /// 读取目标句在当前舞台内的真实垂直偏差（>0 表示偏低，需要增大 scrollOffset）。
  double? _realVerticalDeltaToFocus(int index) {
    final stageBox = _stageKey.currentContext?.findRenderObject();
    final itemCtx = _mountedItemContexts[index];
    if (stageBox is! RenderBox ||
        !stageBox.attached ||
        !stageBox.hasSize ||
        itemCtx == null ||
        !itemCtx.mounted) {
      return null;
    }
    final itemBox = itemCtx.findRenderObject();
    if (itemBox is! RenderBox || !itemBox.attached || !itemBox.hasSize) {
      return null;
    }
    final itemCenterY =
        itemBox
            .localToGlobal(
              Offset(0, itemBox.size.height * 0.5),
              ancestor: stageBox,
            )
            .dy;
    return itemCenterY - stageBox.size.height * _focusAnchorRatio;
  }

  /// 远距离跳转后在后续最多 [remainingPasses] 帧内基于已挂载项的真实高度与下标闭环纠偏，
  /// 保证任意句号（第 1 句、第 40 句或第 300 句）均严格落于视口光学焦点（40% 高度）。
  void _scheduleCenterRefinement(int clamped, {required int remainingPasses}) {
    if (remainingPasses <= 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _isScrubbing || !_scrollController.hasClients) return;
      final pos = _scrollController.position;
      final residual = _realVerticalDeltaToFocus(clamped);
      if (residual != null) {
        if (residual.abs() > 3.0) {
          final refined = (_scrollController.offset + residual).clamp(
            0.0,
            pos.maxScrollExtent,
          );
          _programmaticScrolling = true;
          try {
            _scrollController.jumpTo(refined);
          } finally {
            _programmaticScrolling = false;
          }
        }
        return;
      }
      if (_mountedItemContexts.isEmpty) return;
      var minIdx = _mountedItemContexts.keys.first;
      var maxIdx = minIdx;
      var sumH = 0.0;
      var countH = 0;
      for (final entry in _mountedItemContexts.entries) {
        if (entry.key < minIdx) minIdx = entry.key;
        if (entry.key > maxIdx) maxIdx = entry.key;
        final h = _measuredItemHeights[entry.key];
        if (h != null && h > 0) {
          sumH += h;
          countH++;
        }
      }
      final avgH = countH > 0 ? (sumH / countH) : 64.0;
      final double stepDelta;
      if (clamped < minIdx) {
        stepDelta = -(minIdx - clamped + 1.5) * avgH;
      } else if (clamped > maxIdx) {
        stepDelta = (clamped - maxIdx + 1.5) * avgH;
      } else {
        return;
      }
      final nextOffset = (_scrollController.offset + stepDelta).clamp(
        0.0,
        pos.maxScrollExtent,
      );
      if ((nextOffset - _scrollController.offset).abs() < 1.0) return;
      _programmaticScrolling = true;
      try {
        _scrollController.jumpTo(nextOffset);
      } finally {
        _programmaticScrolling = false;
      }
      _scheduleCenterRefinement(clamped, remainingPasses: remainingPasses - 1);
    });
  }

  Future<void> _scrollToSentence(int index, {required bool animate}) async {
    if (!mounted || !_scrollController.hasClients) return;
    final chunks = widget.controller.chunks;
    if (chunks.isEmpty) return;
    final clamped = index.clamp(0, chunks.length - 1);
    final pos = _scrollController.position;

    // 若目标句已在树中，直接按真实 RenderBox 偏移精确定位；否则先按估算跳转再帧末闭环精校。
    final directDelta = _realVerticalDeltaToFocus(clamped);
    final double target;
    if (directDelta != null) {
      target = (_scrollController.offset + directDelta).clamp(
        0.0,
        pos.maxScrollExtent,
      );
    } else {
      target = _targetScrollOffsetFor(clamped, chunks);
    }

    final duration =
        animate
            ? MotionToken.reduced(context, MotionToken.normal)
            : Duration.zero;
    _programmaticScrolling = true;
    try {
      if (duration == Duration.zero) {
        _scrollController.jumpTo(target);
      } else {
        await _scrollController.animateTo(
          target,
          duration: duration,
          curve: MotionToken.curve,
        );
      }
      if (directDelta == null && mounted && !_isScrubbing) {
        _scheduleCenterRefinement(clamped, remainingPasses: 4);
      }
    } finally {
      _programmaticScrolling = false;
    }
  }

  void _enterScrubMode({int? explicitPreview}) {
    _scrubSnapBackTimer?.cancel();
    _scrubSnapBackTimer = null;
    final chunks = widget.controller.chunks;
    if (chunks.isEmpty) return;
    final nextPreview =
        explicitPreview ??
        (_scrollController.hasClients
            ? _nearestSentenceToFocus(_scrollController.offset, chunks)
            : widget.controller.chunkIndex);
    if (!_isScrubbing || _previewIndex != nextPreview) {
      setState(() {
        _isScrubbing = true;
        _previewIndex = nextPreview.clamp(0, chunks.length - 1);
      });
    }
  }

  void _armSnapBackTimer() {
    _scrubSnapBackTimer?.cancel();
    _scrubSnapBackTimer = Timer(widget.scrubSnapBackDelay, () {
      if (!mounted || !_isScrubbing) return;
      _cancelScrubState(scrollBack: true);
    });
  }

  void _cancelScrubState({required bool scrollBack}) {
    _scrubSnapBackTimer?.cancel();
    _scrubSnapBackTimer = null;
    if (_isScrubbing && mounted) {
      setState(() {
        _isScrubbing = false;
        _previewIndex = widget.controller.chunkIndex;
      });
    } else {
      _isScrubbing = false;
    }
    if (scrollBack) {
      unawaited(_scrollToSentence(widget.controller.chunkIndex, animate: true));
    }
  }

  Future<void> _confirmJumpToPreview() async {
    final target = _previewIndex;
    _scrubSnapBackTimer?.cancel();
    _scrubSnapBackTimer = null;
    setState(() {
      _isScrubbing = false;
      _lastSyncedActiveIndex = target;
    });
    await widget.controller.seekToSentence(target, autoPlay: true);
    if (mounted) {
      unawaited(_scrollToSentence(target, animate: true));
    }
  }

  void _handleSentenceTap(int index) {
    final active = widget.controller.chunkIndex;
    if (index == active && !_isScrubbing) {
      unawaited(widget.controller.toggle());
      return;
    }
    // 点击非当前句先进入定位预览并居中展示「跳到这里播放」，防止误触打断朗读。
    _enterScrubMode(explicitPreview: index);
    unawaited(_scrollToSentence(index, animate: true));
    _armSnapBackTimer();
  }

  void _schedulePreviewSyncFromLayout() {
    if (_previewSyncScheduled) return;
    _previewSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _previewSyncScheduled = false;
      if (!mounted || !_isScrubbing || !_scrollController.hasClients) return;
      final chunks = widget.controller.chunks;
      if (chunks.isEmpty) return;
      final next = _nearestSentenceToFocus(_scrollController.offset, chunks);
      if (next != _previewIndex) {
        setState(() => _previewIndex = next);
      }
    });
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (_programmaticScrolling) return false;
    final chunks = widget.controller.chunks;
    if (chunks.isEmpty) return false;

    if (notification is UserScrollNotification) {
      if (notification.direction != ScrollDirection.idle) {
        _enterScrubMode();
        _schedulePreviewSyncFromLayout();
      } else if (_isScrubbing) {
        _schedulePreviewSyncFromLayout();
        _armSnapBackTimer();
      }
      return false;
    }
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _enterScrubMode();
      _schedulePreviewSyncFromLayout();
      return false;
    }
    if (notification is ScrollUpdateNotification) {
      if (notification.dragDetails != null || _isScrubbing) {
        final next = _nearestSentenceToFocus(
          notification.metrics.pixels,
          chunks,
        );
        if (!_isScrubbing || next != _previewIndex) {
          setState(() {
            _isScrubbing = true;
            _previewIndex = next;
          });
        }
        _schedulePreviewSyncFromLayout();
        _scrubSnapBackTimer?.cancel();
      }
      return false;
    }
    if (notification is ScrollEndNotification && _isScrubbing) {
      _schedulePreviewSyncFromLayout();
      _armSnapBackTimer();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final settings = widget.settings;
    final surface = settings.surfaceColor;
    final elevated = settings.elevatedColor;
    final controlSurface = settings.controlSurfaceColor;
    final fg = settings.onSurfaceColor;
    final muted = settings.onSurfaceVariantColor;
    final faint = settings.faintColor;
    final accent = settings.accentColor;
    final line = settings.lineColor;
    final shadow = settings.shadowColor;
    final isDark = settings.isDark;
    final onAccent =
        accent.computeLuminance() > 0.52
            ? (isDark ? surface : fg)
            : Colors.white;
    final safePadding = MediaQuery.viewPaddingOf(context);
    final viewport = MediaQuery.sizeOf(context);
    final isCompact = viewport.width < 600;
    final guideDur = MotionToken.reduced(context, MotionToken.lyricScrollGuide);
    final lineScaleDur = MotionToken.reduced(
      context,
      MotionToken.lyricLineScale,
    );

    return Material(
      key: const ValueKey('readerTtsImmersiveView'),
      color: surface,
      child: Stack(
        children: [
          // 柔和氛围径向光晕：贴合阅读器当前主题色板，无刺眼反差。
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0, -0.35),
                    radius: 1.15,
                    colors: [
                      accent.withValues(alpha: isDark ? 0.14 : 0.08),
                      elevated.withValues(alpha: isDark ? 0.04 : 0.32),
                      surface,
                    ],
                    stops: const [0.0, 0.45, 1.0],
                  ),
                ),
              ),
            ),
          ),
          Column(
            children: [
              // ── 顶部栏：返回原文 + 书名/章节眉标 + 句数进度 ──
              Padding(
                padding: EdgeInsets.fromLTRB(
                  isCompact ? 14 : 28,
                  safePadding.top + (isCompact ? 10 : 16),
                  isCompact ? 14 : 28,
                  10,
                ),
                child: ListenableBuilder(
                  listenable: widget.controller,
                  builder: (context, _) {
                    final total = widget.controller.chunks.length;
                    final current =
                        total > 0 ? widget.controller.chunkIndex + 1 : 0;
                    return Row(
                      children: [
                        Material(
                          color: controlSurface.withValues(alpha: 0.92),
                          shape: StadiumBorder(side: BorderSide(color: line)),
                          child: InkWell(
                            key: const ValueKey('readerTtsImmersiveBackToText'),
                            customBorder: const StadiumBorder(),
                            onTap: widget.onBackToText,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 13,
                                vertical: 8,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.menu_book_rounded,
                                    size: 16,
                                    color: fg,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    isZh ? '返回原文' : 'Back to Text',
                                    style: TextStyle(
                                      color: fg,
                                      fontSize: AppTypography.labelSmall,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                widget.bookTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: muted,
                                  fontSize: AppTypography.labelSmall,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                widget.chapterTitle.isNotEmpty
                                    ? widget.chapterTitle
                                    : (isZh ? '正在听书' : 'Listening'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: fg,
                                  fontSize: AppTypography.titleSmall,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (isCompact &&
                                  widget.controller.isUsingNeuralVoice) ...[
                                const SizedBox(height: 2),
                                Text(
                                  isZh ? '神经语音' : 'Neural TTS',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color:
                                        isDark
                                            ? accent
                                            : Color.lerp(accent, fg, 0.28) ??
                                                accent,
                                    fontSize: AppTypography.labelMicro,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: controlSurface.withValues(alpha: 0.72),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: line),
                          ),
                          child: Text(
                            total > 0
                                ? (!isCompact &&
                                        widget.controller.isUsingNeuralVoice
                                    ? '${isZh ? '神经语音' : 'Neural'} · $current / $total'
                                    : '$current / $total')
                                : '0 / 0',
                            style: TextStyle(
                              color: muted,
                              fontSize: AppTypography.labelMicro,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),

              // ── 中央句子级歌词流舞台 ──
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    _stageHeight =
                        constraints.maxHeight > 0 ? constraints.maxHeight : 520;
                    _contentWidth = math.min(
                      720.0,
                      math.max(
                        240.0,
                        constraints.maxWidth - (isCompact ? 48 : 88),
                      ),
                    );
                    final vPad = _verticalPadding;
                    return ListenableBuilder(
                      listenable: widget.controller,
                      builder: (context, _) {
                        final ctrl = widget.controller;
                        final chunks = ctrl.chunks;
                        final activeIndex = ctrl.chunkIndex;
                        final focusIndex =
                            _isScrubbing ? _previewIndex : activeIndex;

                        if (chunks.isEmpty) {
                          return Center(
                            child: Text(
                              ctrl.chapterLoading
                                  ? (isZh ? '正在加载下一章…' : 'Loading chapter…')
                                  : l10n.readerNoContent,
                              style: TextStyle(
                                color: muted,
                                fontSize: AppTypography.bodyLarge,
                              ),
                            ),
                          );
                        }

                        return Stack(
                          key: _stageKey,
                          children: [
                            // 拖动浏览时的居中光学焦点参考线（左右微弱发丝线，不遮文字）。
                            Positioned(
                              top: _stageHeight * _focusAnchorRatio,
                              left: isCompact ? 12 : 36,
                              right: isCompact ? 12 : 36,
                              child: IgnorePointer(
                                child: AnimatedOpacity(
                                  opacity: _isScrubbing ? 1.0 : 0.0,
                                  duration: guideDur,
                                  alwaysIncludeSemantics: true,
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 6,
                                        height: 6,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: accent.withValues(alpha: 0.75),
                                        ),
                                      ),
                                      Expanded(
                                        child: Container(
                                          height: 1,
                                          margin: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: [
                                                accent.withValues(alpha: 0.42),
                                                accent.withValues(alpha: 0.0),
                                                accent.withValues(alpha: 0.0),
                                                accent.withValues(alpha: 0.42),
                                              ],
                                              stops: const [
                                                0.0,
                                                0.22,
                                                0.78,
                                                1.0,
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      Container(
                                        width: 6,
                                        height: 6,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: accent.withValues(alpha: 0.75),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            // 句子滚动流（上下边缘柔和羽化遮罩）。
                            Listener(
                              onPointerSignal: (event) {
                                if (event is PointerScrollEvent) {
                                  _enterScrubMode();
                                  _armSnapBackTimer();
                                }
                              },
                              child: NotificationListener<ScrollNotification>(
                                onNotification: _handleScrollNotification,
                                child: ShaderMask(
                                  shaderCallback: (bounds) {
                                    return const LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.transparent,
                                        Colors.white,
                                        Colors.white,
                                        Colors.transparent,
                                      ],
                                      stops: [0.0, 0.11, 0.89, 1.0],
                                    ).createShader(bounds);
                                  },
                                  blendMode: BlendMode.dstIn,
                                  child: ScrollConfiguration(
                                    behavior: ScrollConfiguration.of(
                                      context,
                                    ).copyWith(scrollbars: false),
                                    child: ListView.builder(
                                      key: const ValueKey(
                                        'readerTtsImmersiveSentenceList',
                                      ),
                                      controller: _scrollController,
                                      physics:
                                          const AlwaysScrollableScrollPhysics(),
                                      padding: EdgeInsets.symmetric(
                                        vertical: vPad,
                                        horizontal: isCompact ? 18 : 36,
                                      ),
                                      itemCount: chunks.length,
                                      itemBuilder: (context, index) {
                                        final chunk = chunks[index];
                                        final isActive = index == activeIndex;
                                        final isPreview =
                                            _isScrubbing &&
                                            index == _previewIndex;
                                        final dist = (index - focusIndex).abs();
                                        final double opacity;
                                        if (isPreview) {
                                          opacity = 0.96;
                                        } else if (isActive) {
                                          opacity = ctrl.isPlaying ? 1.0 : 0.78;
                                        } else if (dist == 1) {
                                          opacity = 0.42;
                                        } else if (dist == 2) {
                                          opacity = 0.24;
                                        } else {
                                          opacity = 0.14;
                                        }

                                        return Center(
                                          child: ConstrainedBox(
                                            constraints: const BoxConstraints(
                                              maxWidth: 700,
                                            ),
                                            child: _MeasuredSentenceSlot(
                                              index: index,
                                              onMountContext: (idx, ctx) {
                                                _mountedItemContexts[idx] = ctx;
                                              },
                                              onUnmountContext: (idx, ctx) {
                                                if (identical(
                                                  _mountedItemContexts[idx],
                                                  ctx,
                                                )) {
                                                  _mountedItemContexts.remove(
                                                    idx,
                                                  );
                                                }
                                              },
                                              onMeasured: (height) {
                                                _measuredItemHeights[index] =
                                                    height;
                                              },
                                              child: _SentenceFlowTile(
                                                key: ValueKey(
                                                  'readerTtsSentence_$index',
                                                ),
                                                chunk: chunk,
                                                chapterId: ctrl.chapterId,
                                                index: index,
                                                isActive: isActive,
                                                isPreview: isPreview,
                                                isPlaying: ctrl.isPlaying,
                                                opacity: opacity,
                                                duration: lineScaleDur,
                                                isCompact: isCompact,
                                                settings: settings,
                                                highlightListenable:
                                                    ctrl.highlightListenable,
                                                onTap:
                                                    () => _handleSentenceTap(
                                                      index,
                                                    ),
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            // 拖动寻址确认浮层：「跳到这里播放」+「回到当前」
                            Positioned(
                              left: 16,
                              right: 16,
                              bottom: 14,
                              child: Center(
                                child: IgnorePointer(
                                  ignoring: !_isScrubbing,
                                  child: AnimatedOpacity(
                                    opacity: _isScrubbing ? 1.0 : 0.0,
                                    duration: guideDur,
                                    alwaysIncludeSemantics: true,
                                    child: AnimatedSlide(
                                      offset:
                                          _isScrubbing
                                              ? Offset.zero
                                              : const Offset(0, 0.25),
                                      duration: guideDur,
                                      curve: MotionToken.curve,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Material(
                                            color: accent,
                                            elevation: 8,
                                            shadowColor: shadow.withValues(
                                              alpha: 0.30,
                                            ),
                                            shape: const StadiumBorder(),
                                            child: InkWell(
                                              key: const ValueKey(
                                                'readerTtsJumpHereButton',
                                              ),
                                              customBorder:
                                                  const StadiumBorder(),
                                              onTap:
                                                  () => unawaited(
                                                    _confirmJumpToPreview(),
                                                  ),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 18,
                                                      vertical: 10,
                                                    ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                      Icons.play_arrow_rounded,
                                                      size: 18,
                                                      color: onAccent,
                                                    ),
                                                    const SizedBox(width: 6),
                                                    Text(
                                                      isZh
                                                          ? '跳到这里播放 · 第 ${_previewIndex + 1} 句'
                                                          : 'Jump here · #${_previewIndex + 1}',
                                                      style: TextStyle(
                                                        color: onAccent,
                                                        fontSize:
                                                            AppTypography
                                                                .labelMedium,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        fontFeatures: const [
                                                          FontFeature.tabularFigures(),
                                                        ],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Material(
                                            color: controlSurface.withValues(
                                              alpha: 0.94,
                                            ),
                                            elevation: 4,
                                            shape: StadiumBorder(
                                              side: BorderSide(color: line),
                                            ),
                                            child: InkWell(
                                              key: const ValueKey(
                                                'readerTtsCancelScrubButton',
                                              ),
                                              customBorder:
                                                  const StadiumBorder(),
                                              onTap:
                                                  () => _cancelScrubState(
                                                    scrollBack: true,
                                                  ),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 12,
                                                      vertical: 10,
                                                    ),
                                                child: Text(
                                                  isZh ? '回到当前' : 'Current',
                                                  style: TextStyle(
                                                    color: muted,
                                                    fontSize:
                                                        AppTypography
                                                            .labelSmall,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    );
                  },
                ),
              ),

              // ── 底部听书控制台 ──
              Padding(
                padding: EdgeInsets.fromLTRB(
                  isCompact ? 10 : 28,
                  6,
                  isCompact ? 10 : 28,
                  safePadding.bottom + (isCompact ? 14 : 22),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: ListenableBuilder(
                      listenable: widget.controller,
                      builder: (context, _) {
                        final ctrl = widget.controller;
                        final total = ctrl.chunks.length;
                        final progress =
                            total > 1
                                ? (ctrl.chunkIndex / (total - 1)).clamp(
                                  0.0,
                                  1.0,
                                )
                                : (total == 1 ? 1.0 : 0.0);
                        final speed = ctrl.displaySpeed;
                        final sleepActive =
                            ctrl.sleepMode != TtsSleepTimerMode.off;
                        final viewportWidth = MediaQuery.sizeOf(context).width;
                        final isVeryCompact = viewportWidth < 420;
                        final isUltraNarrow = viewportWidth < 360;

                        return Material(
                          color: controlSurface.withValues(alpha: 0.94),
                          elevation: 10,
                          shadowColor: shadow.withValues(alpha: 0.24),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(22),
                            side: BorderSide(color: line),
                          ),
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              isVeryCompact ? 10 : (isCompact ? 14 : 20),
                              14,
                              isVeryCompact ? 10 : (isCompact ? 14 : 20),
                              14,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // 章节句级进度条 + 章间快捷切换
                                Row(
                                  children: [
                                    if (widget.onPreviousChapter != null)
                                      _ChapterStepButton(
                                        label: isZh ? '上一章' : 'Prev Ch',
                                        enabled: widget.hasPreviousChapter,
                                        color: muted,
                                        faint: faint,
                                        onTap: widget.onPreviousChapter!,
                                      ),
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                          child: LinearProgressIndicator(
                                            value: progress,
                                            minHeight: 3.5,
                                            backgroundColor: fg.withValues(
                                              alpha: 0.12,
                                            ),
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                                  accent,
                                                ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (widget.onNextChapter != null)
                                      _ChapterStepButton(
                                        label: isZh ? '下一章' : 'Next Ch',
                                        enabled: widget.hasNextChapter,
                                        color: muted,
                                        faint: faint,
                                        onTap: widget.onNextChapter!,
                                      ),
                                  ],
                                ),

                                // 展开式倍速档位条（单点直达任意语速，不遮挡歌词）
                                AnimatedSize(
                                  duration: MotionToken.reduced(
                                    context,
                                    MotionToken.fast,
                                  ),
                                  curve: MotionToken.curve,
                                  child:
                                      _showSpeedStrip
                                          ? Padding(
                                            padding: const EdgeInsets.only(
                                              top: 12,
                                              bottom: 2,
                                            ),
                                            child: Wrap(
                                              spacing: 6,
                                              runSpacing: 6,
                                              alignment: WrapAlignment.center,
                                              children: [
                                                for (final preset
                                                    in _speedPresets)
                                                  _SpeedPresetChip(
                                                    speed: preset,
                                                    selected:
                                                        (speed - preset).abs() <
                                                        0.05,
                                                    accent: accent,
                                                    onAccent: onAccent,
                                                    fg: fg,
                                                    line: line,
                                                    onTap: () {
                                                      unawaited(
                                                        ctrl.setSpeed(preset),
                                                      );
                                                      setState(
                                                        () =>
                                                            _showSpeedStrip =
                                                                false,
                                                      );
                                                    },
                                                  ),
                                              ],
                                            ),
                                          )
                                          : const SizedBox.shrink(),
                                ),

                                const SizedBox(height: 12),

                                // 主播放控制行
                                Row(
                                  children: [
                                    // 左：倍速胶囊 + 音色选择
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        InkWell(
                                          key: const ValueKey(
                                            'readerTtsImmersiveSpeedButton',
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                          onTap:
                                              () => setState(
                                                () =>
                                                    _showSpeedStrip =
                                                        !_showSpeedStrip,
                                              ),
                                          child: Container(
                                            padding: EdgeInsets.symmetric(
                                              horizontal:
                                                  isVeryCompact ? 8 : 11,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color:
                                                  _showSpeedStrip
                                                      ? accent.withValues(
                                                        alpha: 0.14,
                                                      )
                                                      : Colors.transparent,
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              border: Border.all(
                                                color:
                                                    _showSpeedStrip
                                                        ? accent.withValues(
                                                          alpha: 0.5,
                                                        )
                                                        : line,
                                              ),
                                            ),
                                            child: Text(
                                              '${speed.toStringAsFixed(speed % 0.5 == 0 ? 1 : 2)}x',
                                              style: TextStyle(
                                                color:
                                                    _showSpeedStrip
                                                        ? accent
                                                        : fg,
                                                fontSize:
                                                    AppTypography.labelSmall,
                                                fontWeight: FontWeight.w600,
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                        SizedBox(width: isVeryCompact ? 4 : 6),
                                        InkWell(
                                          key: const ValueKey(
                                            'readerTtsImmersiveVoiceButton',
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                          onTap:
                                              () => unawaited(
                                                showReaderTtsVoiceSheet(
                                                  context: context,
                                                  controller: ctrl,
                                                  settings: settings,
                                                ),
                                              ),
                                          child: Container(
                                            padding: EdgeInsets.symmetric(
                                              horizontal:
                                                  isVeryCompact
                                                      ? 7
                                                      : (isCompact ? 8 : 10),
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              border: Border.all(color: line),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons
                                                      .record_voice_over_rounded,
                                                  size: 14,
                                                  color:
                                                      ctrl.isUsingNeuralVoice
                                                          ? accent
                                                          : muted,
                                                ),
                                                if (!isCompact) ...[
                                                  const SizedBox(width: 4),
                                                  ConstrainedBox(
                                                    constraints:
                                                        const BoxConstraints(
                                                          maxWidth: 68,
                                                        ),
                                                    child: Text(
                                                      ctrl.activeVoiceLabel ??
                                                          (isZh
                                                              ? '音色'
                                                              : 'Voice'),
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        color: fg,
                                                        fontSize:
                                                            AppTypography
                                                                .labelSmall,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),

                                    const Spacer(),

                                    // 中：上一句 / 大尺寸播放暂停 / 下一句
                                    IconButton(
                                      tooltip: l10n.readerPreviousPage,
                                      padding:
                                          isVeryCompact
                                              ? EdgeInsets.zero
                                              : const EdgeInsets.all(8),
                                      visualDensity:
                                          isVeryCompact
                                              ? VisualDensity.compact
                                              : VisualDensity.standard,
                                      constraints:
                                          isVeryCompact
                                              ? const BoxConstraints.tightFor(
                                                width: 34,
                                                height: 34,
                                              )
                                              : null,
                                      icon: Icon(
                                        Icons.skip_previous_rounded,
                                        size: isVeryCompact ? 22 : 26,
                                        color:
                                            ctrl.hasChunks &&
                                                    ctrl.chunkIndex > 0
                                                ? fg
                                                : faint,
                                      ),
                                      onPressed:
                                          ctrl.hasChunks && ctrl.chunkIndex > 0
                                              ? () => unawaited(
                                                ctrl.stepSentence(-1),
                                              )
                                              : null,
                                    ),
                                    SizedBox(width: isVeryCompact ? 4 : 10),
                                    Tooltip(
                                      message:
                                          ctrl.isPlaying
                                              ? l10n.readerTtsPause
                                              : l10n.readerTtsPlay,
                                      child: Material(
                                        color:
                                            ctrl.hasChunks
                                                ? accent
                                                : muted.withValues(alpha: 0.2),
                                        elevation: ctrl.hasChunks ? 6 : 0,
                                        shadowColor: accent.withValues(
                                          alpha: 0.36,
                                        ),
                                        shape: const CircleBorder(),
                                        child: InkWell(
                                          key: const ValueKey(
                                            'readerTtsImmersivePlayPause',
                                          ),
                                          customBorder: const CircleBorder(),
                                          onTap:
                                              ctrl.hasChunks
                                                  ? () =>
                                                      unawaited(ctrl.toggle())
                                                  : null,
                                          child: SizedBox(
                                            width: isVeryCompact ? 46 : 54,
                                            height: isVeryCompact ? 46 : 54,
                                            child: Icon(
                                              ctrl.isPlaying
                                                  ? Icons.pause_rounded
                                                  : Icons.play_arrow_rounded,
                                              size: isVeryCompact ? 26 : 30,
                                              color:
                                                  ctrl.hasChunks
                                                      ? onAccent
                                                      : muted,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: isVeryCompact ? 4 : 10),
                                    IconButton(
                                      tooltip: l10n.readerNextPage,
                                      padding:
                                          isVeryCompact
                                              ? EdgeInsets.zero
                                              : const EdgeInsets.all(8),
                                      visualDensity:
                                          isVeryCompact
                                              ? VisualDensity.compact
                                              : VisualDensity.standard,
                                      constraints:
                                          isVeryCompact
                                              ? const BoxConstraints.tightFor(
                                                width: 34,
                                                height: 34,
                                              )
                                              : null,
                                      icon: Icon(
                                        Icons.skip_next_rounded,
                                        size: isVeryCompact ? 22 : 26,
                                        color:
                                            ctrl.hasChunks &&
                                                    ctrl.chunkIndex + 1 < total
                                                ? fg
                                                : faint,
                                      ),
                                      onPressed:
                                          ctrl.hasChunks &&
                                                  ctrl.chunkIndex + 1 < total
                                              ? () => unawaited(
                                                ctrl.stepSentence(1),
                                              )
                                              : null,
                                    ),

                                    const Spacer(),

                                    // 右：睡眠定时胶囊
                                    InkWell(
                                      key: const ValueKey(
                                        'readerTtsImmersiveSleepButton',
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                      onTap: ctrl.cycleSleepTimer,
                                      child: Container(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: isVeryCompact ? 8 : 10,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color:
                                              sleepActive
                                                  ? accent.withValues(
                                                    alpha: 0.14,
                                                  )
                                                  : Colors.transparent,
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                          border: Border.all(
                                            color:
                                                sleepActive
                                                    ? accent.withValues(
                                                      alpha: 0.48,
                                                    )
                                                    : line,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.timer_outlined,
                                              size: 14,
                                              color:
                                                  sleepActive ? accent : muted,
                                            ),
                                            if (!isUltraNarrow ||
                                                sleepActive) ...[
                                              const SizedBox(width: 4),
                                              Text(
                                                ctrl.sleepLabel(isZh: isZh),
                                                style: TextStyle(
                                                  color:
                                                      sleepActive
                                                          ? accent
                                                          : muted,
                                                  fontSize:
                                                      AppTypography.labelSmall,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SentenceFlowTile extends StatelessWidget {
  const _SentenceFlowTile({
    required this.chunk,
    required this.chapterId,
    required this.index,
    required this.isActive,
    required this.isPreview,
    required this.isPlaying,
    required this.opacity,
    required this.duration,
    required this.isCompact,
    required this.settings,
    required this.highlightListenable,
    required this.onTap,
    super.key,
  });

  final TtsSentenceChunk chunk;
  final String chapterId;
  final int index;
  final bool isActive;
  final bool isPreview;
  final bool isPlaying;
  final double opacity;
  final Duration duration;
  final bool isCompact;
  final ReaderViewSettings settings;
  final ValueListenable<ReaderTtsHighlightState?> highlightListenable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = settings.accentColor;
    final fg = settings.onSurfaceColor;
    final isDark = settings.isDark;
    final activeFontSize =
        isCompact ? AppTypography.titleLarge : AppTypography.headlineSmall;
    final previewFontSize =
        isCompact ? AppTypography.titleMedium : AppTypography.titleLarge;
    final restFontSize =
        isCompact ? AppTypography.bodyLarge : AppTypography.titleSmall;

    // 无边框纯排版聚光：当前朗读句不套框、不加竖线，靠字号/字重/明度自然浮出；
    // 仅拖动寻址预览态叠加极轻无边框柔光底，辅助锁定目标句。
    final Color bgColor =
        isPreview
            ? accent.withValues(alpha: isDark ? 0.12 : 0.08)
            : Colors.transparent;

    final effectiveFontSize =
        isActive
            ? activeFontSize
            : (isPreview ? previewFontSize : restFontSize);

    final textStyle = TextStyle(
      fontFamily: settings.resolvedFontFamily,
      fontFamilyFallback: settings.resolvedFontFamilyFallback,
      fontSize: effectiveFontSize,
      height: isActive ? 1.66 : 1.72,
      letterSpacing: isActive ? 0.35 : 0.2,
      fontWeight:
          isActive
              ? FontWeight.w600
              : (isPreview ? FontWeight.w500 : FontWeight.w400),
      color: fg,
    );

    Widget textChild = AnimatedDefaultTextStyle(
      duration: duration,
      curve: MotionToken.curve,
      style: textStyle,
      child: Text(chunk.text),
    );
    if (isActive) {
      // 仅对当前活跃句接入逐词滑动背景胶囊，零文字变色与零重排。
      textChild = _ActiveSentenceWordHighlightScope(
        source: highlightListenable,
        chapterId: chapterId,
        sentenceIndex: index,
        accentColor: accent,
        child: ReaderInlineHighlightLayer(
          fontSize: activeFontSize,
          isDark: isDark,
          chapterId: chapterId,
          sourceSpans: [
            ReaderTextSourceSpan(
              utf16Start: 0,
              utf16End: chunk.text.length,
              sourceStart: chunk.startOffset,
              sourceEnd: chunk.endOffset,
            ),
          ],
          highlightRanges: const [],
          child: textChild,
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          hoverColor: accent.withValues(alpha: isDark ? 0.06 : 0.04),
          onTap: onTap,
          child: AnimatedContainer(
            width: double.infinity,
            duration: duration,
            curve: MotionToken.curve,
            padding: EdgeInsets.symmetric(
              horizontal: isCompact ? 16 : 22,
              vertical: isActive ? 18 : 11,
            ),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(16),
            ),
            child: AnimatedOpacity(
              opacity: opacity,
              duration: duration,
              curve: MotionToken.curve,
              alwaysIncludeSemantics: true,
              child: textChild,
            ),
          ),
        ),
      ),
    );
  }
}

/// 为沉浸听书活跃句托管逐词高亮适配器生命周期，避免每次 build 重复注册监听。
class _ActiveSentenceWordHighlightScope extends StatefulWidget {
  const _ActiveSentenceWordHighlightScope({
    required this.source,
    required this.chapterId,
    required this.sentenceIndex,
    required this.accentColor,
    required this.child,
  });

  final ValueListenable<ReaderTtsHighlightState?> source;
  final String chapterId;
  final int sentenceIndex;
  final Color accentColor;
  final Widget child;

  @override
  State<_ActiveSentenceWordHighlightScope> createState() =>
      _ActiveSentenceWordHighlightScopeState();
}

class _ActiveSentenceWordHighlightScopeState
    extends State<_ActiveSentenceWordHighlightScope> {
  late final ValueNotifier<ReaderTtsHighlightState?> _projected =
      ValueNotifier<ReaderTtsHighlightState?>(_project(widget.source.value));

  ReaderTtsHighlightState? _project(ReaderTtsHighlightState? state) {
    if (state == null ||
        state.chapterId != widget.chapterId ||
        state.sentenceIndex != widget.sentenceIndex ||
        !state.hasWordRange ||
        !state.isPlaying) {
      return null;
    }
    return ReaderTtsHighlightState(
      chapterId: state.chapterId,
      sentenceIndex: state.sentenceIndex,
      sentenceStart: state.wordStart!,
      sentenceEnd: state.wordEnd!,
      isPlaying: true,
      wordStart: state.wordStart,
      wordEnd: state.wordEnd,
      localWordStart: state.localWordStart,
      localWordEnd: state.localWordEnd,
    );
  }

  void _sync() {
    _projected.value = _project(widget.source.value);
  }

  @override
  void initState() {
    super.initState();
    widget.source.addListener(_sync);
  }

  @override
  void didUpdateWidget(covariant _ActiveSentenceWordHighlightScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.source, widget.source)) {
      oldWidget.source.removeListener(_sync);
      widget.source.addListener(_sync);
    }
    _sync();
  }

  @override
  void dispose() {
    widget.source.removeListener(_sync);
    _projected.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ReaderTtsHighlightScope(
      highlightListenable: _projected,
      accentColor: widget.accentColor,
      child: widget.child,
    );
  }
}

/// 轻量尺寸观测器：每条句子渲染后记录真实高度与挂载上下文，让拖动寻址与居中计算精确到像素。
class _MeasuredSentenceSlot extends StatefulWidget {
  const _MeasuredSentenceSlot({
    required this.index,
    required this.onMountContext,
    required this.onUnmountContext,
    required this.onMeasured,
    required this.child,
  });

  final int index;
  final void Function(int index, BuildContext context) onMountContext;
  final void Function(int index, BuildContext context) onUnmountContext;
  final ValueChanged<double> onMeasured;
  final Widget child;

  @override
  State<_MeasuredSentenceSlot> createState() => _MeasuredSentenceSlotState();
}

class _MeasuredSentenceSlotState extends State<_MeasuredSentenceSlot> {
  double? _lastHeight;

  @override
  void initState() {
    super.initState();
    widget.onMountContext(widget.index, context);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scheduleMeasure();
  }

  @override
  void didUpdateWidget(covariant _MeasuredSentenceSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) {
      oldWidget.onUnmountContext(oldWidget.index, context);
      widget.onMountContext(widget.index, context);
    }
    _scheduleMeasure();
  }

  @override
  void dispose() {
    widget.onUnmountContext(widget.index, context);
    super.dispose();
  }

  void _scheduleMeasure() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final render = context.findRenderObject();
      if (render is RenderBox && render.hasSize) {
        final h = render.size.height;
        if (h > 0 && (_lastHeight == null || (_lastHeight! - h).abs() > 0.5)) {
          _lastHeight = h;
          widget.onMeasured(h);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _ChapterStepButton extends StatelessWidget {
  const _ChapterStepButton({
    required this.label,
    required this.enabled,
    required this.color,
    required this.faint,
    required this.onTap,
  });

  final String label;
  final bool enabled;
  final Color color;
  final Color faint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: enabled ? onTap : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Text(
          label,
          style: TextStyle(
            color: enabled ? color : faint,
            fontSize: AppTypography.labelMicro,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _SpeedPresetChip extends StatelessWidget {
  const _SpeedPresetChip({
    required this.speed,
    required this.selected,
    required this.accent,
    required this.onAccent,
    required this.fg,
    required this.line,
    required this.onTap,
  });

  final double speed;
  final bool selected;
  final Color accent;
  final Color onAccent;
  final Color fg;
  final Color line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = '${speed.toStringAsFixed(speed % 0.5 == 0 ? 1 : 2)}x';
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? accent : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? accent : line),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: selected ? onAccent : fg,
            fontSize: AppTypography.labelMicro,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
