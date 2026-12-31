import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter/rendering.dart' show SelectedContent;
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/features/reader/reader_debug_log.dart';
import 'package:omninest/features/reader/domain/reader_highlight_palette.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/block_clipper.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_block_text.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_content_annotations.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_content_block_item.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_control_layout.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_html_parser.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_inline_highlight_layer.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_selection_color_toolbar.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_selection_key_actions.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_span_style.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_viewport_metrics.dart';

class ReaderViewContent extends StatefulWidget {
  const ReaderViewContent({
    required this.htmlContent,
    required this.settings,
    this.itemId,
    this.chapterId,
    this.annotations = const [],
    this.searchQuery = '',
    this.visibleBlocks,
    this.rawBlocks,
    this.stylesheetCss = '',
    this.scrollController,
    this.scrollPhysics,
    this.initialScrollOffset,
    this.footer,
    this.footerExtent,
    this.blockExtents,
    this.pageInsets,
    this.pageContentWidth,
    this.pageContentHeight,
    this.scrollColumnMaxWidth,
    this.scrollHorizontalPadding,
    this.onBackwardChapterRequest,
    this.onForwardChapterRequest,
    this.selectionDisabled = false,
    this.isFirstBlockContinuation = false,
    this.onImageTap,
    this.onLinkTap,
    this.onHighlight,
    this.onHighlightColor,
    this.onHighlightWithStyle,
    this.onUpdateAnnotationColor,
    this.onUpdateAnnotationStyle,
    this.onEditAnnotation,
    this.onAnnotate,
    this.onAnnotateInline,
    this.onRemoveHighlight,
    this.onRemoveAnnotation,
    this.onOpenAnnotationPanel,
    this.preferredAnnotationStyle = ReaderAnnotationStyle.highlight,
    this.defaultMouseCursor,
    this.clearSelectionTrigger,
    this.activeSelectionOwnerListenable,
    this.onSelectionOwnerChanged,
    this.onSelectionActive,
    this.onRegisterSelectionKeyActions,
    this.onTap,
    this.onRegisterClearSelection,
    super.key,
  });

  final String htmlContent;
  final ReaderViewSettings settings;

  /// 书籍 ID，用于从 SQLite 加载图片字节
  final String? itemId;

  /// 当前章节标识；块内链接的 recognizer 缓存键与语义上下文必须用它，不能用书籍 ID。
  final String? chapterId;
  final List<ReaderAnnotation> annotations;

  /// 书内搜索当前查询词；长度 ≥ 2 时正文实时叠加命中高亮，空串即清除。
  final String searchQuery;

  /// 当前页的 block 子集（用于分页模式下的页面切片渲染）。
  /// 为 null 时使用 htmlContent 解析的全量 blocks。
  final List<ContentBlock>? visibleBlocks;

  /// 全章原始 blocks（用于 _findTextOffset 批注偏移定位）。
  /// 仅在 visibleBlocks 非 null 时生效；为 null 时 fallback 到 visibleBlocks。
  final List<ContentBlock>? rawBlocks;

  /// 这本书在 [htmlContent] 所属章节生效的样式表全文。
  ///
  /// 只在 widget 自己解析正文时用到（[visibleBlocks] 为 null 的那条路径）：
  /// 样式表不进 htmlContent，走的是书级池 + 章节次序引用，漏传就等于关掉「跟随
  /// 原书」——同一段正文会按两套排版折行，块高与字符偏移随之漂。
  final String stylesheetCss;
  final ScrollController? scrollController;
  final ScrollPhysics? scrollPhysics;

  /// 初始滚动偏移量（仅在 scrollController 为 null 时生效）。
  /// 用于恢复阅读进度时设置 ListView 的起始位置。
  final double? initialScrollOffset;

  /// 章末条目（稿子的 `.chapter-end` + `.next-chapter`）。非空时替换末尾留白，
  /// 因此必须同时给出 [footerExtent]——懒建列表按确定高度算滚动范围。
  final Widget? footer;
  final double? footerExtent;

  /// 跨页模式专用：样例 `.pg { padding: 7% 9% 8% }`，百分比一律按页宽算。
  /// 非 null 时替代默认的横向内距，并把内容从页顶排起（而不是垂直居中）。
  final EdgeInsets? pageInsets;

  /// 与 [pageInsets] 配套的文字列宽，等于分页器 `computePage` 的 `pageWidth`。
  /// 两者必须同源，否则折行位置与切片边界会错开。
  final double? pageContentWidth;

  /// 与 [pageInsets] 配套的真实可用页高，透传给图片块以突破 SingleChildScrollView 无界高度。
  final double? pageContentHeight;

  /// 滚动模式正文列最大宽度（来自 ReaderViewportMetrics，与测量同源）。
  final double? scrollColumnMaxWidth;

  /// 滚动模式水平内边距（来自 ReaderViewportMetrics，与测量同源）。
  final double? scrollHorizontalPadding;

  /// 桌面端顶部继续上滚时触发的上一章回退回调。
  final VoidCallback? onBackwardChapterRequest;

  /// 滚动到底部（含封面等短章 maxScrollExtent == 0）继续下滚时触发的下一章推进回调。
  final VoidCallback? onForwardChapterRequest;

  /// 为 true 时跳过 SelectionArea 与 FocusNode 注册（专用于离屏卷页抓图槽）。
  final bool selectionDisabled;

  /// 滚动列表末尾留白条目高度，同时作为该项的确定高度。
  static const double trailingSpacerHeight = 80.0;

  /// 标题槽位在高度表之外另留的余量。
  ///
  /// 块高由 TextPainter 量得，渲染侧 RenderParagraph 的 tight 行盒与之最多差
  /// 2px（reader_block_measure_render_matrix_test 就按这条容差把关）。标题字号
  /// 是正文的 1.25/1.63 倍且一档行高收到 1.25，差值落在放大行盒上最明显，固定
  /// itemExtent 便报 RenderFlex overflowed by 2.0 pixels。表格保持"量到的值"，
  /// 余量由渲染侧吸收。
  static const double headingSlotSlack = 2.0;

  /// 逐块确定高度，来自整章测得后的章节高度表。
  ///
  /// 懒构建的 SliverList 会用已构建项的均值外推未构建项，使 maxScrollExtent
  /// 随构建进度变化；深位置恢复按虚高范围 jumpTo 后，范围收缩会把落点钳到目标
  /// 之前。给出确定高度可让滚动范围与构建进度无关。null 表示高度表尚未覆盖
  /// 整章（itemExtentBuilder 不接受空洞高度），此时沿用列表自身估算。
  final List<double>? blockExtents;

  /// 第一个 block 是否是段落续接（前一页段落的延续）。
  /// 为 true 时，第一个 block 的首行不加首行缩进。
  final bool isFirstBlockContinuation;
  final ValueChanged<String>? onImageTap;
  final ValueChanged<String>? onLinkTap;
  final void Function(String selectedText, int startOffset, int endOffset)?
  onHighlight;
  final void Function(
    String selectedText,
    int startOffset,
    int endOffset,
    String colorHex,
  )?
  onHighlightColor;
  final void Function(
    String selectedText,
    int startOffset,
    int endOffset,
    String? colorHex,
    String style,
  )?
  onHighlightWithStyle;
  final void Function(ReaderAnnotation annotation, String colorHex)?
  onUpdateAnnotationColor;
  final void Function(ReaderAnnotation annotation, String style)?
  onUpdateAnnotationStyle;
  final ValueChanged<ReaderAnnotation>? onEditAnnotation;
  final void Function(String selectedText, int startOffset, int endOffset)?
  onAnnotate;
  final void Function(
    String selectedText,
    int startOffset,
    int endOffset,
    String note,
  )?
  onAnnotateInline;
  final ValueChanged<ReaderAnnotation>? onRemoveHighlight;
  final ValueChanged<ReaderAnnotation>? onRemoveAnnotation;

  /// 页边旁批极端溢出点击「+N 条本页旁批」胶囊时直达批注面板。
  final VoidCallback? onOpenAnnotationPanel;

  /// 用户当前偏好的批注样式（用于新建选区浮条初始高亮态）。
  final ReaderAnnotationStyle preferredAnnotationStyle;

  /// 正文默认悬停光标：3D 图书仿真模式传 `SystemMouseCursors.basic`，
  /// 避免整本仿真书任意悬停均呈 I-beam 文本选中光标（划选与标注点击光标不受影响）。
  final MouseCursor? defaultMouseCursor;

  /// 跨页/双栏清除选区广播触发器：每次变更强制清空本页 `SelectableRegion`。
  final ValueListenable<int>? clearSelectionTrigger;

  /// 双栏/跨页场景下当前活跃选区归属者广播：当兄弟页建立新选区时自动静默清空本页旧选区。
  final ValueListenable<Object?>? activeSelectionOwnerListenable;

  /// 带实例归属标识的选区活跃态回调（与 [onSelectionActive] 并存以兼容既有单页调用方）。
  final void Function(Object owner, bool active)? onSelectionOwnerChanged;

  /// 选中状态变化回调（true=有选中文本，false=无选中）
  final ValueChanged<bool>? onSelectionActive;

  /// 未形成文本选区时点击正文的回调。
  final VoidCallback? onTap;

  /// 注册清除选中函数（子组件初始化时注册，父组件可调用）
  final void Function(VoidCallback fn)? onRegisterClearSelection;

  /// 注册/清除选区键盘动作（1–5 选色、N 取消高亮），由页面按键处理器分发。
  final void Function(ReaderSelectionKeyActions? actions)?
  onRegisterSelectionKeyActions;

  /// 行内样式的唯一事实源在 `reader_view_span_style.dart`；这里保留转发，
  /// 让分页引擎与渲染侧继续共用同一份测量口径。
  static TextStyle spanStyle(
    ReaderInlineSpan span,
    ReaderViewSettings settings,
  ) => readerSpanStyle(span, settings);

  @override
  State<ReaderViewContent> createState() => _ReaderViewContentState();
}

class _ReaderViewContentState extends State<ReaderViewContent> {
  /// 选区文本仅用于抬手弹出浮条与动作闭包读取，不参与 build；
  /// 严禁在此调用 setState，否则拖拽划选期间每移动一字就会全量重建正文导致闪烁。
  void _updateSelectionText(String value) {
    _selectedText = value;
  }

  List<ContentBlock> _blocks = [];
  List<ContentBlock> _rawBlocks = [];
  Map<int, Set<String>> _interlinearOwnersByBlock = const {};

  /// 选区语料缓存：拖动选区会反复解析同一批块，块身份不变就不必重建整章文本与偏移表。
  List<ContentBlock>? _selectionCorpusBlocks;
  ChapterSearchCorpus? _selectionCorpus;
  int _parseGeneration = 0;
  bool _isLoading = true;
  late final FocusNode _selectionFocusNode;
  final GlobalKey<SelectionAreaState> _selectionAreaKey =
      GlobalKey<SelectionAreaState>();
  final Object _selectionOwnerToken = Object();
  final GlobalKey _pageRootKey = GlobalKey();
  final ReaderMarginNotesController _marginNotesController =
      ReaderMarginNotesController();
  final ValueNotifier<String?> _hoveredAnnotationId = ValueNotifier<String?>(
    null,
  );
  String _selectedText = '';
  String _lastSelectionRawText = '';
  Offset? _pointerDownPosition;
  DateTime? _pointerDownAt;
  PointerDeviceKind? _lastPointerKind;
  Timer? _interlinearCollapseTimer;
  bool _interlinearCollapsing = false;
  Timer? _longPressGuardTimer;
  bool _longPressThresholdReached = false;
  bool _pointerMoved = false;
  bool _pointerMovedBeforeLongPress = false;
  bool _selectionWasActiveOnPointerDown = false;
  bool _suppressNextContentTap = false;
  OverlayEntry? _mouseSelectionOverlay;
  OverlayEntry? _inlineAnnotationOverlay;
  double _topWheelAccum = 0;
  DateTime _topWheelWindowStart = DateTime.fromMillisecondsSinceEpoch(0);
  double _bottomWheelAccum = 0;
  DateTime _bottomWheelWindowStart = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _selectionFocusNode = FocusNode(debugLabel: 'reader-selection');
    widget.scrollController?.addListener(_handleScrollHideOverlay);
    widget.clearSelectionTrigger?.addListener(_handleExternalClearSelection);
    widget.activeSelectionOwnerListenable?.addListener(
      _handleActiveSelectionOwnerChanged,
    );
    if (!widget.selectionDisabled) {
      widget.onRegisterClearSelection?.call(clearSelection);
    }
    if (widget.visibleBlocks != null) {
      _applyVisibleBlocks(notify: false);
    } else if (widget.rawBlocks != null && widget.rawBlocks!.isNotEmpty) {
      // 滚动模式：直接使用内容加载器已解析的 blocks，避免重复解析
      _applyRawBlocks(notify: false);
    } else {
      _parseContent();
    }
  }

  @override
  void didUpdateWidget(ReaderViewContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController?.removeListener(_handleScrollHideOverlay);
      widget.scrollController?.addListener(_handleScrollHideOverlay);
    }
    if (oldWidget.clearSelectionTrigger != widget.clearSelectionTrigger) {
      oldWidget.clearSelectionTrigger?.removeListener(
        _handleExternalClearSelection,
      );
      widget.clearSelectionTrigger?.addListener(_handleExternalClearSelection);
    }
    if (oldWidget.activeSelectionOwnerListenable !=
        widget.activeSelectionOwnerListenable) {
      oldWidget.activeSelectionOwnerListenable?.removeListener(
        _handleActiveSelectionOwnerChanged,
      );
      widget.activeSelectionOwnerListenable?.addListener(
        _handleActiveSelectionOwnerChanged,
      );
    }
    if (oldWidget.settings.inlineAnnotationMode !=
        widget.settings.inlineAnnotationMode) {
      _interlinearCollapseTimer?.cancel();
      _interlinearCollapseTimer = null;
      final wasActive =
          oldWidget.settings.isInterlinearAnnotationMode ||
          oldWidget.settings.isMarginAnnotationMode;
      final isNowOff = !widget.settings.showInlineAnnotations;
      if (wasActive && isNowOff) {
        final exitDur = MotionToken.reduced(context, MotionToken.fast);
        if (exitDur > Duration.zero) {
          _interlinearCollapsing = true;
          _interlinearCollapseTimer = Timer(exitDur, () {
            _interlinearCollapseTimer = null;
            if (mounted && _interlinearCollapsing) {
              setState(() => _interlinearCollapsing = false);
            }
          });
        } else {
          _interlinearCollapsing = false;
        }
      } else {
        _interlinearCollapsing = false;
      }
    }
    if (widget.visibleBlocks != null) {
      // 分页模式：visibleBlocks 变化时重新应用
      if (!identical(oldWidget.visibleBlocks, widget.visibleBlocks) ||
          !identical(oldWidget.annotations, widget.annotations) ||
          oldWidget.searchQuery != widget.searchQuery) {
        _applyVisibleBlocks(notify: false);
      }
    } else if ((!identical(oldWidget.rawBlocks, widget.rawBlocks) ||
            oldWidget.searchQuery != widget.searchQuery) &&
        widget.rawBlocks != null &&
        widget.rawBlocks!.isNotEmpty) {
      // 滚动模式：rawBlocks 变化时直接使用
      _applyRawBlocks(notify: false);
    } else if (oldWidget.htmlContent != widget.htmlContent) {
      _isLoading = true;
      _blocks = [];
      if (widget.rawBlocks != null && widget.rawBlocks!.isNotEmpty) {
        _applyRawBlocks(notify: false);
      } else {
        _parseContent();
      }
    } else if (!identical(oldWidget.annotations, widget.annotations) ||
        oldWidget.searchQuery != widget.searchQuery) {
      // 批注列表或搜索词变更但内容相同 — 基于原始块重新应用高亮
      _blocks = _applyAnnotations(_rawBlocks);
    }
  }

  @override
  void dispose() {
    _longPressGuardTimer?.cancel();
    _longPressGuardTimer = null;
    _interlinearCollapseTimer?.cancel();
    _interlinearCollapseTimer = null;
    widget.scrollController?.removeListener(_handleScrollHideOverlay);
    widget.clearSelectionTrigger?.removeListener(_handleExternalClearSelection);
    widget.activeSelectionOwnerListenable?.removeListener(
      _handleActiveSelectionOwnerChanged,
    );
    if (_selectedText.isNotEmpty) {
      _selectedText = '';
      if (widget.onSelectionOwnerChanged != null) {
        widget.onSelectionOwnerChanged!(_selectionOwnerToken, false);
      } else {
        widget.onSelectionActive?.call(false);
      }
    }
    _hideMouseSelectionOverlay();
    _hideInlineAnnotationOverlay();
    _clearSelectionKeyActions();
    _hoveredAnnotationId.dispose();
    _marginNotesController.dispose();
    _selectionFocusNode.dispose();
    super.dispose();
  }

  void _handleExternalClearSelection() {
    if (!mounted) return;
    clearSelection();
  }

  void _handleActiveSelectionOwnerChanged() {
    if (!mounted) return;
    final owner = widget.activeSelectionOwnerListenable?.value;
    if (owner == null || identical(owner, _selectionOwnerToken)) return;
    if (_selectedText.isEmpty &&
        _mouseSelectionOverlay == null &&
        _inlineAnnotationOverlay == null) {
      return;
    }
    _clearLocalSelectionForSibling();
  }

  void _handleScrollHideOverlay() {
    if (_hoveredAnnotationId.value != null) {
      _hoveredAnnotationId.value = null;
    }
    if (_mouseSelectionOverlay != null) {
      _hideMouseSelectionOverlay();
    }
    if (_inlineAnnotationOverlay != null) {
      _hideInlineAnnotationOverlay();
    }
  }

  Future<void> _parseContent() async {
    final generation = ++_parseGeneration;
    // 小章节（<500 字符）同步解析，避免 isolate 开销；大章节在 isolate 中解析
    // Web 平台 compute 返回 JSArray，无法转为 Dart List，直接调用
    final chapter = (html: widget.htmlContent, css: widget.stylesheetCss);
    final result =
        (widget.htmlContent.length < 500 || kIsWeb)
            ? parseChapterPayload(chapter).blocks
            : (await compute(parseChapterPayload, chapter)).blocks;
    // 检查是否已被更新的内容取代
    if (!mounted || generation != _parseGeneration) return;
    setState(() {
      _rawBlocks = result;
      _blocks = _applyAnnotations(result);
      _isLoading = false;
    });
  }

  /// 分页模式：直接使用提供的 visibleBlocks，跳过 HTML 解析。
  void _applyVisibleBlocks({bool notify = true}) {
    final visible = widget.visibleBlocks!;
    _rawBlocks = widget.rawBlocks ?? visible;
    void apply() {
      _blocks = _applyAnnotations(visible);
      _isLoading = false;
    }

    if (notify) {
      setState(apply);
    } else {
      apply();
    }
  }

  /// 滚动模式：直接使用内容加载器已解析的 rawBlocks，跳过重复 HTML 解析。
  void _applyRawBlocks({bool notify = true}) {
    final raw = widget.rawBlocks!;
    _rawBlocks = raw;
    void apply() {
      _blocks = _applyAnnotations(raw);
      _isLoading = false;
    }

    if (notify) {
      setState(apply);
    } else {
      apply();
    }
  }

  List<ContentBlock> _applyAnnotations(List<ContentBlock> blocks) {
    final projected = ReaderContentAnnotationProjector.apply(
      blocks,
      widget.annotations,
      searchQuery: widget.searchQuery,
    );
    _interlinearOwnersByBlock = _computeInterlinearOwnersByBlock(
      visibleBlocks: projected,
      rawBlocks: _rawBlocks,
      annotations: widget.annotations,
    );
    return projected;
  }

  /// 计算本页/本章内每条带想法批注的唯一段间夹批归属块，避免跨页或跨段高亮重复渲染。
  static Map<int, Set<String>> _computeInterlinearOwnersByBlock({
    required List<ContentBlock> visibleBlocks,
    required List<ContentBlock> rawBlocks,
    required List<ReaderAnnotation> annotations,
  }) {
    final noted = <ReaderAnnotation>[
      for (final a in annotations)
        if (a.hasNote) a,
    ];
    if (noted.isEmpty || visibleBlocks.isEmpty) {
      return const {};
    }

    Iterable<ReaderInlineSpan> blockSpans(ContentBlock block) sync* {
      switch (block) {
        case ParagraphBlock(:final lines):
          for (final line in lines) {
            yield* line.spans;
          }
        case BlockquoteBlock(:final lines):
          for (final line in lines) {
            yield* line.spans;
          }
        case ListBlock(:final items):
          for (final item in items) {
            yield* item.spans;
          }
        case TableBlock():
        case HeadingBlock():
        case ImageBlock():
        case DividerBlock():
          break;
      }
    }

    final chapterMaxEndById = <String, int>{};
    for (final block in rawBlocks) {
      for (final span in blockSpans(block)) {
        final spanStart = span.startOffset;
        final spanEnd = spanStart + span.text.length;
        if (spanEnd <= spanStart) continue;
        for (final ann in noted) {
          if (ann.startOffset < spanEnd && ann.endOffset > spanStart) {
            final overlapEnd = math.min(ann.endOffset, spanEnd);
            final prev = chapterMaxEndById[ann.id];
            if (prev == null || overlapEnd > prev) {
              chapterMaxEndById[ann.id] = overlapEnd;
            }
          }
        }
      }
    }

    final pageLastBlockById = <String, int>{};
    final pageMaxEndById = <String, int>{};
    for (var i = 0; i < visibleBlocks.length; i++) {
      for (final span in blockSpans(visibleBlocks[i])) {
        final ann = span.annotation;
        if (ann == null || !ann.hasNote) continue;
        final spanEnd = span.startOffset + span.text.length;
        pageLastBlockById[ann.id] = i;
        final prev = pageMaxEndById[ann.id];
        if (prev == null || spanEnd > prev) {
          pageMaxEndById[ann.id] = spanEnd;
        }
      }
    }

    if (pageLastBlockById.isEmpty) return const {};
    final owners = <int, Set<String>>{};
    for (final entry in pageLastBlockById.entries) {
      final id = entry.key;
      final chapterEnd = chapterMaxEndById[id];
      final pageEnd = pageMaxEndById[id] ?? 0;
      if (chapterEnd != null && pageEnd < chapterEnd) {
        // 该高亮跨页延续到下一页，段间夹批延后至高亮终结页展示，不在当前页重复挂出。
        continue;
      }
      owners.putIfAbsent(entry.value, () => <String>{}).add(id);
    }
    return owners;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_blocks.isEmpty) {
      if (_isLoading) {
        return const Center(child: CircularProgressIndicator());
      }
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Text(
            l10n.readerNoContent,
            style: TextStyle(
              color: widget.settings.onSurfaceVariantColor,
              fontSize: AppTypography.titleMedium,
            ),
          ),
        ),
      );
    }

    // 翻页模式（NeverScrollableScrollPhysics）：无额外 padding/spacer，避免高度不一致
    // 滚动模式：保留 padding 和末尾 spacer
    final isPageMode = widget.scrollPhysics is NeverScrollableScrollPhysics;
    final extents = widget.blockExtents;
    final layout = ReaderControlLayout.resolve(
      viewport: MediaQuery.sizeOf(context),
      fontSize: widget.settings.fontSize,
      textScale: MediaQuery.textScalerOf(context).scale(1),
    );
    final pageInsets = widget.pageInsets;
    final frameWidth =
        widget.pageContentWidth != null
            ? widget.pageContentWidth! + (pageInsets?.horizontal ?? 0)
            : layout.contentFrameWidth;
    final insets =
        pageInsets ??
        EdgeInsets.symmetric(horizontal: layout.horizontalPadding);
    if (!isPageMode) {
      final viewportHeight = MediaQuery.sizeOf(context).height;
      final scrollInsets = ReaderChromeLayout.scrollContentInsets(
        viewportHeight: viewportHeight,
        frame:
            ReaderChromeLayout.resolve(
              immersiveMode: widget.settings.immersiveMode,
              isPageMode: false,
            ).contentPadding,
        immersiveMode: widget.settings.immersiveMode,
        safePadding: MediaQuery.viewPaddingOf(context),
      );
      final colMaxW = widget.scrollColumnMaxWidth ?? 720.0;
      final hPad = widget.scrollHorizontalPadding ?? layout.horizontalPadding;
      final scrollViewportW = MediaQuery.sizeOf(context).width;
      final scrollEffectiveCol =
          colMaxW < scrollViewportW ? colMaxW : scrollViewportW;
      final scrollTextColW = (scrollEffectiveCol - hPad * 2).clamp(
        0.0,
        scrollViewportW,
      );
      final scrollRightMargin = (scrollViewportW - scrollTextColW) * 0.5;
      final scrollUsesInterlinear =
          widget.settings.isInterlinearAnnotationMode ||
          (widget.settings.isMarginAnnotationMode &&
              scrollRightMargin < ReaderViewportMetrics.marginSidenoteMinWidth);
      final hasInterlinearNotes =
          (scrollUsesInterlinear || _interlinearCollapsing) &&
          widget.annotations.any((a) => a.hasNote);
      // 滚动模式：ListView 占满全视口宽度以在桌面端任意空白处响应滚轮，
      // 居中限宽下沉到 itemBuilder 内部；启用段间夹批时取消固定行高避免 RenderFlex 溢出。
      return Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _handlePointerDown,
        onPointerMove: _handlePointerMove,
        onPointerUp: _handlePointerUp,
        onPointerCancel: (_) => _resetPointerTracking(),
        onPointerSignal: _handleScrollPointerSignal,
        child: ReaderMarginNotesScope(
          controller: null,
          hasExternalSidenotes: false,
          hoveredAnnotationId:
              hasInterlinearNotes ? _hoveredAnnotationId : null,
          child: Theme(
            data: Theme.of(context).copyWith(
              textSelectionTheme: TextSelectionThemeData(
                selectionColor: widget.settings.selectionColor,
              ),
            ),
            child: SelectionArea(
              key: _selectionAreaKey,
              focusNode: _selectionFocusNode,
              onSelectionChanged: _handleSelectionChanged,
              contextMenuBuilder: _buildSelectionMenu,
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(
                  context,
                ).copyWith(scrollbars: false),
                child: ListView.builder(
                  controller: widget.scrollController,
                  physics:
                      widget.scrollPhysics ??
                      const AlwaysScrollableScrollPhysics(),
                  padding: scrollInsets,
                  itemCount: _blocks.length + 1,
                  itemExtentBuilder:
                      (extents == null || hasInterlinearNotes)
                          ? null
                          : (index, creator) =>
                              index < extents.length
                                  ? extents[index] +
                                      (_blocks[index] is HeadingBlock
                                          ? ReaderViewContent.headingSlotSlack
                                          : 0.0)
                                  : (widget.footerExtent ??
                                      ReaderViewContent.trailingSpacerHeight),
                  addAutomaticKeepAlives: false,
                  addRepaintBoundaries: false,
                  itemBuilder: (context, index) {
                    if (index == _blocks.length) {
                      return Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: colMaxW),
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: hPad),
                            child:
                                widget.footer ??
                                const SizedBox(
                                  height:
                                      ReaderViewContent.trailingSpacerHeight,
                                ),
                          ),
                        ),
                      );
                    }
                    final block = _blocks[index];
                    final blockHasNotes = _blockHasNotedAnnotation(block);
                    return RepaintBoundary(
                      child: LayoutBuilder(
                        builder: (context, rowConstraints) {
                          final rowWidth =
                              rowConstraints.hasBoundedWidth
                                  ? rowConstraints.maxWidth
                                  : MediaQuery.sizeOf(context).width;
                          final effectiveCol =
                              colMaxW < rowWidth ? colMaxW : rowWidth;
                          final textColWidth = (effectiveCol - hPad * 2).clamp(
                            0.0,
                            rowWidth,
                          );
                          final rightMargin = (rowWidth - textColWidth) * 0.5;
                          final rowSupportsMargin =
                              rightMargin >=
                              ReaderViewportMetrics.marginSidenoteMinWidth;
                          final rowEffectiveInterlinear =
                              widget.settings.isInterlinearAnnotationMode ||
                              (widget.settings.isMarginAnnotationMode &&
                                  !rowSupportsMargin);
                          final rowEffectiveMargin =
                              widget.settings.isMarginAnnotationMode &&
                              rowSupportsMargin;
                          final canHostSidenotes =
                              blockHasNotes && rowSupportsMargin;
                          final centerBody = Center(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: colMaxW),
                              child: Padding(
                                padding: EdgeInsets.symmetric(horizontal: hPad),
                                child: _buildBlock(
                                  index,
                                  effectiveInterlinear: rowEffectiveInterlinear,
                                  effectiveMargin: rowEffectiveMargin,
                                ),
                              ),
                            ),
                          );
                          if (!canHostSidenotes) {
                            return centerBody;
                          }
                          final textColumnRight =
                              (rowWidth + textColWidth) * 0.5;
                          final railLeft = textColumnRight + 32.0;
                          final railWidth = (rightMargin - 56.0).clamp(
                            180.0,
                            220.0,
                          );
                          return ReaderScrollSidenoteHost(
                            showSidenotes: rowEffectiveMargin,
                            textColumnRight: textColumnRight,
                            railLeft: railLeft,
                            railWidth: railWidth,
                            palette: widget.settings.palette,
                            hoverAnnotationId: _hoveredAnnotationId,
                            onTapAnnotation: _showInlineAnnotationPopover,
                            onOpenAnnotationPanel: widget.onOpenAnnotationPanel,
                            child: centerBody,
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, pageConstraints) {
        final fullWidth =
            pageConstraints.hasBoundedWidth
                ? pageConstraints.maxWidth
                : MediaQuery.sizeOf(context).width;
        final textColWidth =
            widget.pageContentWidth ??
            (frameWidth - insets.horizontal).clamp(0.0, fullWidth);
        final rightMargin = (fullWidth - textColWidth) * 0.5;
        final supportsMargin =
            rightMargin >= ReaderViewportMetrics.marginSidenoteMinWidth;
        final showMarginSidenotes =
            widget.settings.isMarginAnnotationMode &&
            !widget.selectionDisabled &&
            supportsMargin;
        final effectiveInterlinear =
            widget.settings.isInterlinearAnnotationMode ||
            (widget.settings.isMarginAnnotationMode && !supportsMargin);
        final pageHasInterlinearNotes =
            (effectiveInterlinear || _interlinearCollapsing) &&
            _blocks.any(_blockHasNotedAnnotation);

        final body = ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          child: SingleChildScrollView(
            // 段间夹批会温和增加单页垂直高度，允许该页局部纵向轻滑作为极端超长批注兜底。
            physics:
                pageHasInterlinearNotes
                    ? const ClampingScrollPhysics()
                    : const NeverScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var index = 0; index < _blocks.length; index++)
                  RepaintBoundary(
                    child: _buildBlock(
                      index,
                      effectiveInterlinear: effectiveInterlinear,
                      effectiveMargin: showMarginSidenotes,
                    ),
                  ),
              ],
            ),
          ),
        );

        final selectableBody =
            widget.selectionDisabled
                ? body
                : Theme(
                  data: Theme.of(context).copyWith(
                    textSelectionTheme: TextSelectionThemeData(
                      selectionColor: widget.settings.selectionColor,
                    ),
                  ),
                  child: DefaultSelectionStyle.merge(
                    mouseCursor: widget.defaultMouseCursor,
                    child: SelectionArea(
                      key: _selectionAreaKey,
                      focusNode: _selectionFocusNode,
                      onSelectionChanged: _handleSelectionChanged,
                      contextMenuBuilder: _buildSelectionMenu,
                      child: body,
                    ),
                  ),
                );

        final framed = ConstrainedBox(
          constraints: BoxConstraints(maxWidth: frameWidth),
          child: Padding(padding: insets, child: selectableBody),
        );

        final positionedFramed =
            pageInsets != null
                ? Align(alignment: Alignment.topCenter, child: framed)
                : Center(child: framed);

        final textColumnRight = (fullWidth + textColWidth) * 0.5;
        final railLeft = textColumnRight + 32.0;
        final railWidth = (rightMargin - 56.0).clamp(180.0, 220.0);

        return Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: _handlePointerDown,
          onPointerMove: _handlePointerMove,
          onPointerUp: _handlePointerUp,
          onPointerCancel: (_) => _resetPointerTracking(),
          child: ReaderMarginNotesScope(
            controller: showMarginSidenotes ? _marginNotesController : null,
            hasExternalSidenotes: showMarginSidenotes,
            hoveredAnnotationId:
                (!widget.selectionDisabled &&
                        (showMarginSidenotes || pageHasInterlinearNotes))
                    ? _hoveredAnnotationId
                    : null,
            child: Stack(
              key: _pageRootKey,
              fit: StackFit.expand,
              clipBehavior: Clip.none,
              children: [
                positionedFramed,
                Positioned.fill(
                  child: ReaderAnimatedMarginRailSlot(
                    visible: showMarginSidenotes,
                    controller: _marginNotesController,
                    ancestorKey: _pageRootKey,
                    textColumnRight: textColumnRight,
                    left: railLeft,
                    width: railWidth,
                    palette: widget.settings.palette,
                    hoverAnnotationId: _hoveredAnnotationId,
                    onTapAnnotation: _showInlineAnnotationPopover,
                    onOpenAnnotationPanel: widget.onOpenAnnotationPanel,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 判断单个内容块内是否包含带想法的批注（供滚动模式按需挂载旁批锚点轨道）。
  bool _blockHasNotedAnnotation(ContentBlock block) {
    bool hasInSpans(List<ReaderInlineSpan> spans) {
      for (final s in spans) {
        if (s.annotation?.hasNote == true) return true;
      }
      return false;
    }

    switch (block) {
      case ParagraphBlock(:final lines):
        return lines.any((line) => hasInSpans(line.spans));
      case BlockquoteBlock(:final lines):
        return lines.any((line) => hasInSpans(line.spans));
      case ListBlock(:final items):
        return items.any((item) => hasInSpans(item.spans));
      case TableBlock(:final rows):
        return rows.any((row) => row.cells.any(hasInSpans));
      case HeadingBlock():
      case ImageBlock():
      case DividerBlock():
        return false;
    }
  }

  Widget _buildBlock(
    int index, {
    required bool effectiveInterlinear,
    required bool effectiveMargin,
  }) {
    final block = _blocks[index];
    final item = ReaderContentBlockItem(
      block: block,
      settings: widget.settings,
      itemId: widget.itemId ?? '',
      chapterId: widget.chapterId ?? '',
      annotations: widget.annotations,
      allowedInterlinearAnnotationIds:
          _interlinearOwnersByBlock[index] ?? const <String>{},
      effectiveInterlinearMode: effectiveInterlinear,
      effectiveMarginMode: effectiveMargin,
      onTapInlineAnnotation: _showInlineAnnotationPopover,
      // 仅分页模式的首块可能是段落续接，避免后续块误去缩进。
      isFirstBlockContinuation: widget.isFirstBlockContinuation && index == 0,
      // 条目高度已由高度表定死时，槽位不能再被可用高度反向钳制；
      // 页框等真有界的上下文仍然钳制，避免整块溢出。
      clampImageSlotToConstraints: widget.blockExtents == null,
      maxImageAvailableHeight: widget.pageContentHeight,
      onLinkTap: _launchUrl,
      onImageTap: _handleImageTap,
    );
    // 标题后的间距属于块自身的盒（ReaderContentBlockItem._heading），
    // 不再由包装层追加：包装层里的那一份测量侧看不见，每页会按标题数少算。
    return item;
  }

  void _launchUrl(String href) {
    _suppressNextContentTap = true;
    widget.onLinkTap?.call(href);
  }

  void _handleImageTap(String source) {
    _suppressNextContentTap = true;
    widget.onImageTap?.call(source);
  }

  void _handlePointerDown(PointerDownEvent event) {
    // 新的按压开始立即收起残留的桌面选区浮条与正文批注浮卡，避免拖拽新选区时旧浮条僵在屏幕上闪烁。
    _hideMouseSelectionOverlay();
    if (event.buttons != kPrimaryButton) {
      _resetPointerTracking();
      return;
    }
    _pointerDownPosition = event.position;
    _pointerDownAt = DateTime.now();
    _lastPointerKind = event.kind;
    _pointerMoved = false;
    _pointerMovedBeforeLongPress = false;
    _longPressThresholdReached = false;
    _longPressGuardTimer?.cancel();
    // 使用 Dart 单调事件环定时器替代系统墙钟计算长按阈值，既免疫系统校时跳变与静止帧 VSync 暂停，
    // 也与 Flutter LongPressGestureRecognizer 及 WidgetTester 虚拟时钟严格同源。
    if (event.kind == PointerDeviceKind.touch) {
      _longPressGuardTimer = Timer(const Duration(milliseconds: 420), () {
        _longPressThresholdReached = true;
      });
    }
    _selectionWasActiveOnPointerDown = _selectedText.isNotEmpty;
    _suppressNextContentTap = false;
  }

  void _handlePointerMove(PointerMoveEvent event) {
    final pointerDownPosition = _pointerDownPosition;
    if (pointerDownPosition == null) {
      return;
    }
    if ((event.position - pointerDownPosition).distance > 12) {
      _pointerMoved = true;
      // 在长按阈值（420ms）之前已经发生超过 12px 位移（左右翻页或上下滚动），
      // 标记为滑动手势，阻止后续误触长按批注。
      if (!_longPressThresholdReached) {
        _pointerMovedBeforeLongPress = true;
      }
    }
  }

  void _handlePointerUp(PointerUpEvent event) {
    // 桌面端鼠标划选或双击/三击选词松手后统一唤起选区浮条；
    // 已有选区时的纯单击（无拖动）用于清除选区，不重弹浮条。
    final shouldShowMouseToolbar =
        event.kind == PointerDeviceKind.mouse &&
        (_pointerMoved || !_selectionWasActiveOnPointerDown);
    if (shouldShowMouseToolbar) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            _selectedText.isEmpty ||
            _inlineAnnotationOverlay != null) {
          return;
        }
        _showMouseSelectionOverlay();
      });
    }
    final pointerDownPosition = _pointerDownPosition;
    final pointerDownAt = _pointerDownAt;
    final isTapLike =
        pointerDownPosition != null &&
        pointerDownAt != null &&
        !_pointerMoved &&
        (event.position - pointerDownPosition).distance <= 12 &&
        // 上限只用于区分"长按选词"（触摸长按约 600ms 后触发选择），
        // 不再要求短于 450ms，否则读到段落末尾的慢点会静默失去切换控制栏的能力。
        DateTime.now().difference(pointerDownAt) <=
            const Duration(milliseconds: 800);
    final hadSelection = _selectionWasActiveOnPointerDown;
    _resetPointerTracking();
    if (!isTapLike) {
      return;
    }

    scheduleMicrotask(() {
      if (!mounted || _suppressNextContentTap) {
        _suppressNextContentTap = false;
        return;
      }
      // 本次按下-抬起新产生了选区（小距离拖选或双击选词）：是选择手势而非点击，
      // 不得切换顶栏/底栏，否则选词过程中控制栏反复弹出遮挡内容。
      if (!hadSelection && _selectedText.isNotEmpty) {
        return;
      }
      // 残留选区下的单击：清除选中的同时继续切换控制栏，一次点击一个动作。
      if (hadSelection) {
        clearSelection();
      }
      // 滚动模式下仅点击视口中央 30%-70% 区域切换顶底栏（对齐 ReaderView.tsx:419）。
      if (widget.scrollPhysics is! NeverScrollableScrollPhysics) {
        final w = context.size?.width ?? 0;
        if (w > 0) {
          final fx = event.localPosition.dx / w;
          if (fx <= 0.30 || fx >= 0.70) return;
        }
      }
      widget.onTap?.call();
    });
  }

  void _handleScrollPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    _hideMouseSelectionOverlay();
    _hideInlineAnnotationOverlay();
    final ctrl = widget.scrollController;
    if (ctrl == null || !ctrl.hasClients) return;
    final max = ctrl.position.maxScrollExtent;
    final dy = event.scrollDelta.dy;
    if (ctrl.offset <= 0.5 && dy < 0) {
      _bottomWheelAccum = 0;
      final now = DateTime.now();
      if (now.difference(_topWheelWindowStart).inMilliseconds > 600) {
        _topWheelAccum = 0;
        _topWheelWindowStart = now;
      }
      _topWheelAccum += dy.abs();
      if (_topWheelAccum >= 180) {
        _topWheelAccum = 0;
        widget.onBackwardChapterRequest?.call();
      }
    } else if (ctrl.offset >= max - 0.5 && dy > 0) {
      // 封面页或短章整章落在一屏内（maxScrollExtent == 0）以及长章滚至章底时，
      // 继续向下滚轮平滑推进到下一章，避免滚动模式卡死在封面页。
      _topWheelAccum = 0;
      final now = DateTime.now();
      if (now.difference(_bottomWheelWindowStart).inMilliseconds > 600) {
        _bottomWheelAccum = 0;
        _bottomWheelWindowStart = now;
      }
      _bottomWheelAccum += dy.abs();
      if (_bottomWheelAccum >= 120) {
        _bottomWheelAccum = 0;
        widget.onForwardChapterRequest?.call();
      }
    } else {
      _topWheelAccum = 0;
      _bottomWheelAccum = 0;
    }
  }

  void _resetPointerTracking() {
    _longPressGuardTimer?.cancel();
    _longPressGuardTimer = null;
    _longPressThresholdReached = false;
    _pointerDownPosition = null;
    _pointerDownAt = null;
    _pointerMoved = false;
    _pointerMovedBeforeLongPress = false;
    _selectionWasActiveOnPointerDown = false;
  }
}

/// 选区菜单、选区回指与调试辅助。
///
/// 从 ReaderViewContent 主体拆出，按职责独立成 part 以守住源码行数棘轮。
extension _ReaderViewContentSelection on _ReaderViewContentState {
  void _notifySelectionActive(bool active) {
    if (widget.onSelectionOwnerChanged != null) {
      widget.onSelectionOwnerChanged!(_selectionOwnerToken, active);
    } else {
      widget.onSelectionActive?.call(active);
    }
  }

  void _clearLocalSelectionForSibling() {
    _selectedText = '';
    _hideMouseSelectionOverlay();
    _hideInlineAnnotationOverlay();
    final region = _selectionAreaKey.currentState?.selectableRegion;
    region?.hideToolbar();
    region?.clearSelection();
    if (_selectionFocusNode.hasFocus) {
      _selectionFocusNode.unfocus();
    }
    widget.onSelectionOwnerChanged?.call(_selectionOwnerToken, false);
  }

  void clearSelection() {
    _selectedText = '';
    _hideMouseSelectionOverlay();
    _clearSelectionKeyActions();
    final region = _selectionAreaKey.currentState?.selectableRegion;
    region?.hideToolbar();
    region?.clearSelection();
    if (_selectionFocusNode.hasFocus) {
      _selectionFocusNode.unfocus();
    }
    _notifySelectionActive(false);
  }

  /// 选区结束即撤下键盘动作，避免页面按键命中已失效的选区闭包；
  /// 双栏/跨页场景下若兄弟页已接管选区归属，不得误清兄弟页的键盘动作。
  void _clearSelectionKeyActions() {
    final activeOwner = widget.activeSelectionOwnerListenable?.value;
    if (activeOwner != null && !identical(activeOwner, _selectionOwnerToken)) {
      return;
    }
    widget.onRegisterSelectionKeyActions?.call(null);
  }

  void _handleSelectionChanged(SelectedContent? selection) {
    final rawText = selection?.plainText ?? '';
    final selectedText = rawText.trim();
    // 移动端触控防误触守卫：批注/选字只允许由“单点静止长按（>= 420ms 且位移 <= 12px）”触发。
    // 快速连点翻页触发的双击选词、或按住未满阈值即左右/上下滑动触发的误选一律立即撤回。
    if (selectedText.isNotEmpty &&
        !_selectionWasActiveOnPointerDown &&
        _selectedText.isEmpty &&
        _lastPointerKind == PointerDeviceKind.touch) {
      final isStationaryLongPress =
          _longPressThresholdReached && !_pointerMovedBeforeLongPress;
      if (!isStationaryLongPress) {
        _lastSelectionRawText = '';
        _updateSelectionText('');
        _notifySelectionActive(false);
        scheduleMicrotask(() {
          if (!mounted) return;
          final region = _selectionAreaKey.currentState?.selectableRegion;
          region?.hideToolbar();
          region?.clearSelection();
        });
        return;
      }
      OmniHaptic.success();
    }
    _lastSelectionRawText = rawText;
    // 桌面端第一次点击会由 SelectableRegion 自己发出"选中已清空"的空事件。
    // 只接受非空事件会让 _selectedText 长期停在旧值，之后每一次单击都被
    // 当成"仅清除选中"消费掉，控制栏再也弹不出来。
    _updateSelectionText(selectedText);
    if (selectedText.isEmpty) {
      _hideMouseSelectionOverlay();
      _clearSelectionKeyActions();
    }
    _notifySelectionActive(selectedText.isNotEmpty);
  }

  /// 桌面鼠标划选松手：Flutter 的 SelectableRegion 在桌面 drag end 明确不弹
  /// selection overlay，这里把同一份统一浮条挂到应用 Overlay（锚点本就是全局坐标），
  /// 清选区、执行动作或卸载时统一撤下。
  void _showMouseSelectionOverlay() {
    final selectableRegion = _selectionAreaKey.currentState?.selectableRegion;
    final overlay = Overlay.maybeOf(context);
    if (selectableRegion == null || overlay == null || _selectedText.isEmpty) {
      return;
    }
    _hideInlineAnnotationOverlay();
    _hideMouseSelectionOverlay();
    final entry = OverlayEntry(
      builder:
          (overlayContext) => SizedBox.expand(
            child: _buildSelectionMenu(overlayContext, selectableRegion),
          ),
    );
    _mouseSelectionOverlay = entry;
    overlay.insert(entry);
  }

  void _hideMouseSelectionOverlay() {
    _mouseSelectionOverlay?.remove();
    _mouseSelectionOverlay = null;
  }

  void _hideInlineAnnotationOverlay() {
    _inlineAnnotationOverlay?.remove();
    _inlineAnnotationOverlay = null;
  }

  /// 点击正文标注或宽屏旁批时就地弹出同纸面轻浮批注卡，不打断当前页阅读。
  void _showInlineAnnotationPopover(
    ReaderAnnotation annotation,
    Offset globalAnchor,
  ) {
    _suppressNextContentTap = true;
    _hoveredAnnotationId.value = null;
    clearSelection();
    _hideInlineAnnotationOverlay();
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    final entry = OverlayEntry(
      builder:
          (_) => ReaderInlineAnnotationPopover(
            anchor: globalAnchor,
            annotation: annotation,
            palette: widget.settings.palette,
            onDismiss: _hideInlineAnnotationOverlay,
            onEdit:
                widget.onEditAnnotation == null
                    ? null
                    : () {
                      _hideInlineAnnotationOverlay();
                      widget.onEditAnnotation!(annotation);
                    },
            onDelete:
                widget.onRemoveAnnotation == null
                    ? null
                    : () {
                      _hideInlineAnnotationOverlay();
                      widget.onRemoveAnnotation!(annotation);
                    },
            onChangeColor:
                widget.onUpdateAnnotationColor == null
                    ? null
                    : (colorHex) {
                      _hideInlineAnnotationOverlay();
                      widget.onUpdateAnnotationColor!(annotation, colorHex);
                    },
            onChangeStyle:
                widget.onUpdateAnnotationStyle == null
                    ? null
                    : (style) {
                      _hideInlineAnnotationOverlay();
                      widget.onUpdateAnnotationStyle!(annotation, style);
                    },
          ),
    );
    _inlineAnnotationOverlay = entry;
    overlay.insert(entry);
  }

  Widget _buildSelectionMenu(
    BuildContext context,
    SelectableRegionState selectableRegionState,
  ) {
    // 卸载/路由替换期间 Flutter 仍可能重建上下文菜单，此时 Localizations 已不可用，
    // 直接返回空占位，避免在失活上下文上查本地化触发空断言。
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    if (!mounted || l10n == null) {
      return const SizedBox.shrink();
    }
    final range = _resolveSelectionRange(_selectedText);
    // 选中范围与已有高亮重叠时，高亮项切换为取消高亮（再次选中可移除而非只能重建）。
    final overlappingHighlights =
        range == null
            ? const <ReaderAnnotation>[]
            : widget.annotations
                .where(
                  (a) => a.startOffset < range.$2 && a.endOffset > range.$1,
                )
                .toList();
    final hasHighlightOverlap = overlappingHighlights.isNotEmpty;
    void removeOverlappingHighlights() {
      _hideMouseSelectionOverlay();
      selectableRegionState.hideToolbar();
      selectableRegionState.clearSelection();
      for (final annotation in overlappingHighlights) {
        widget.onRemoveHighlight?.call(annotation);
      }
    }

    readerDebugLog(
      '[reader-selection][menu] '
      'mode=${widget.visibleBlocks != null ? 'page' : 'scroll'} '
      'rawLen=${_lastSelectionRawText.length} rawHash=${_debugTextHash(_lastSelectionRawText)} '
      'trimmedLen=${_selectedText.length} trimmedHash=${_debugTextHash(_selectedText)} '
      'range=${range == null ? 'null' : '(${range.$1}, ${range.$2})'} '
      'annotations=[${_debugDescribeAnnotations(widget.annotations)}] '
      'overlap=[${_debugDescribeAnnotations(overlappingHighlights)}]',
    );
    final colorPickerEnabled =
        range != null &&
        (widget.onHighlightColor != null ||
            (hasHighlightOverlap && widget.onUpdateAnnotationColor != null));
    final copyItem =
        selectableRegionState.contextMenuButtonItems
            .where((e) => e.type == ContextMenuButtonType.copy)
            .firstOrNull;
    final selectAllItem =
        selectableRegionState.contextMenuButtonItems
            .where((e) => e.type == ContextMenuButtonType.selectAll)
            .firstOrNull;
    // 彻底删除旧版“仅复制/全选”降级样式：即使极端跨页未命中偏移也统一呈现完整暗色毛玻璃工具条。
    if (!colorPickerEnabled) {
      widget.onRegisterSelectionKeyActions?.call(null);
      return ReaderSelectionColorToolbar(
        anchors: selectableRegionState.contextMenuAnchors,
        selectedColor: null,
        // 选区未能映射到章节字符区间时禁用高亮色点，避免用户点按后无响应。
        highlightEnabled: false,
        onSelectColor: (_) {},
        addAnnotationLabel: l10n.readerAddAnnotation,
        copyLabel:
            copyItem?.label ??
            MaterialLocalizations.of(context).copyButtonLabel,
        selectAllLabel:
            selectAllItem?.label ??
            MaterialLocalizations.of(context).selectAllButtonLabel,
        onCopy: () {
          _hideMouseSelectionOverlay();
          if (copyItem?.onPressed != null) {
            copyItem!.onPressed!();
          } else if (_selectedText.isNotEmpty) {
            Clipboard.setData(ClipboardData(text: _selectedText));
            selectableRegionState.hideToolbar();
            selectableRegionState.clearSelection();
          }
        },
        onSelectAll:
            selectAllItem?.onPressed == null
                ? null
                : () {
                  _hideMouseSelectionOverlay();
                  selectAllItem!.onPressed!();
                },
      );
    }
    final selectedColor =
        hasHighlightOverlap
            ? overlappingHighlights.first.color.toUpperCase()
            : null;
    final selectedStyle =
        hasHighlightOverlap
            ? overlappingHighlights.first.annotationStyle
            : widget.preferredAnnotationStyle;
    void selectColor(String colorHex) {
      final selectionRange = range;
      // clearSelection 会同步清空 _selectedText，命中文本必须在此之前捕获。
      final selectedText = _selectedText;
      _hideMouseSelectionOverlay();
      selectableRegionState.hideToolbar();
      selectableRegionState.clearSelection();
      if (hasHighlightOverlap) {
        if (colorHex.toUpperCase() == selectedColor) {
          removeOverlappingHighlights();
        } else {
          for (final annotation in overlappingHighlights) {
            widget.onUpdateAnnotationColor?.call(annotation, colorHex);
          }
        }
        return;
      }
      widget.onHighlightColor?.call(
        selectedText,
        selectionRange.$1,
        selectionRange.$2,
        colorHex,
      );
    }

    void selectStyle(ReaderAnnotationStyle style) {
      final selectionRange = range;
      final selectedText = _selectedText;
      _hideMouseSelectionOverlay();
      selectableRegionState.hideToolbar();
      selectableRegionState.clearSelection();
      if (hasHighlightOverlap) {
        for (final annotation in overlappingHighlights) {
          widget.onUpdateAnnotationStyle?.call(annotation, style.wireValue);
        }
        return;
      }
      if (widget.onHighlightWithStyle != null) {
        widget.onHighlightWithStyle!(
          selectedText,
          selectionRange.$1,
          selectionRange.$2,
          null,
          style.wireValue,
        );
      } else {
        widget.onHighlightColor?.call(
          selectedText,
          selectionRange.$1,
          selectionRange.$2,
          ReaderHighlightPalette.defaultColor,
        );
      }
    }

    widget.onRegisterSelectionKeyActions?.call(
      ReaderSelectionKeyActions(
        colors: ReaderHighlightPalette.colors,
        applyColor: selectColor,
        removeHighlight:
            hasHighlightOverlap && widget.onRemoveHighlight != null
                ? removeOverlappingHighlights
                : null,
      ),
    );
    return ReaderSelectionColorToolbar(
      anchors: selectableRegionState.contextMenuAnchors,
      selectedColor: selectedColor,
      onSelectColor: selectColor,
      selectedStyle: selectedStyle,
      onSelectStyle:
          (widget.onHighlightWithStyle != null ||
                  widget.onUpdateAnnotationStyle != null)
              ? selectStyle
              : null,
      addAnnotationLabel: l10n.readerAddAnnotation,
      copyLabel:
          copyItem?.label ?? MaterialLocalizations.of(context).copyButtonLabel,
      selectAllLabel:
          selectAllItem?.label ??
          MaterialLocalizations.of(context).selectAllButtonLabel,
      onCopy: () {
        _hideMouseSelectionOverlay();
        if (copyItem?.onPressed != null) {
          copyItem!.onPressed!();
        } else if (_selectedText.isNotEmpty) {
          Clipboard.setData(ClipboardData(text: _selectedText));
          selectableRegionState.hideToolbar();
          selectableRegionState.clearSelection();
        }
      },
      onSelectAll:
          selectAllItem?.onPressed == null
              ? null
              : () {
                _hideMouseSelectionOverlay();
                selectAllItem!.onPressed!();
              },
      removeHighlightLabel:
          hasHighlightOverlap && widget.onRemoveHighlight != null
              ? (overlappingHighlights.any((a) => (a.note ?? '').isNotEmpty)
                  ? l10n.readerRemoveAnnotation
                  : l10n.readerRemoveHighlight)
              : null,
      onRemoveHighlight:
          hasHighlightOverlap && widget.onRemoveHighlight != null
              ? removeOverlappingHighlights
              : null,
      onSubmitInlineNote:
          widget.onAnnotateInline == null
              ? null
              : (note) {
                final selectedText = _selectedText;
                _hideMouseSelectionOverlay();
                selectableRegionState.hideToolbar();
                selectableRegionState.clearSelection();
                widget.onAnnotateInline?.call(
                  selectedText,
                  range.$1,
                  range.$2,
                  note,
                );
              },
      onAnnotate:
          widget.onAnnotate == null
              ? null
              : () {
                final selectedText = _selectedText;
                _hideMouseSelectionOverlay();
                selectableRegionState.hideToolbar();
                selectableRegionState.clearSelection();
                widget.onAnnotate?.call(selectedText, range.$1, range.$2);
              },
    );
  }

  /// 把选中的可绘制文本回指到块源字符域。
  ///
  /// 逐个 span 查找在真实正文里必然落空：一个自然段会被软换行拆成多行，内联加粗、链接、
  /// 代码各自切开 span，已有高亮的边界还会再切一次——跨这些边界的选区拿不到偏移，
  /// 高亮与批注按钮整体消失；章内重复出现的短词更会永远命中首次出现的位置。
  /// 这里改用整块连续文本加逐码元源偏移映射，命中区间直接由映射表给出。
  (int, int)? _resolveSelectionRange(String selectedText) {
    if (selectedText.isEmpty) {
      return null;
    }
    // 首行缩进是定宽 WidgetSpan，选到的行首会带一个 0xFFFC 对象替换字符：
    // 它不属于任何源文本 span，先去掉再回指源文本区间。
    final needle = selectedText.replaceAll('￼', '').trim();
    if (needle.isEmpty) {
      return null;
    }
    final candidates = <List<ContentBlock>>[
      _blocks,
      if (!identical(_rawBlocks, _blocks)) _rawBlocks,
    ];
    for (final blocks in candidates) {
      final range = _matchSelectionInBlocks(blocks, needle);
      if (range != null) {
        readerDebugLog(
          '[reader-selection][range] 命中 blocks=${blocks.length} '
          'range=(${range.$1}, ${range.$2})',
        );
        return range;
      }
    }
    readerDebugLog(
      '[reader-selection][range] 未命中任何块：候选 ${candidates.length} 组，'
      '选中 len=${needle.length} hash=${_debugTextHash(needle)}',
    );
    return null;
  }

  (int, int)? _matchSelectionInBlocks(
    List<ContentBlock> blocks,
    String needle,
  ) {
    return matchCorpusRange(
      _corpusFor(blocks),
      needle,
      anchorCharOffset: _viewportAnchorCharOffset(blocks),
    );
  }

  ChapterSearchCorpus _corpusFor(List<ContentBlock> blocks) {
    if (identical(_selectionCorpusBlocks, blocks) && _selectionCorpus != null) {
      return _selectionCorpus!;
    }
    final corpus = ChapterSearchCorpus.fromBlocks(blocks);
    _selectionCorpusBlocks = blocks;
    _selectionCorpus = corpus;
    return corpus;
  }

  /// 视口中心在块源字符域的位置，用来给章内重复出现的短词就近消歧。
  ///
  /// 按块确定高度累加定位，量不到（无高度表、列表未挂载）时返回 null，
  /// 调用方退回"取第一个命中"的旧行为。
  int? _viewportAnchorCharOffset(List<ContentBlock> blocks) {
    final controller = widget.scrollController;
    final extents = widget.blockExtents;
    if (controller == null ||
        !controller.hasClients ||
        extents == null ||
        extents.isEmpty) {
      return null;
    }
    final position = controller.position;
    final target = position.pixels + position.viewportDimension * 0.5;
    final limit =
        extents.length < blocks.length ? extents.length : blocks.length;
    var consumed = 0.0;
    var chars = 0;
    for (var i = 0; i < limit; i++) {
      if (consumed + extents[i] >= target) {
        return chars;
      }
      consumed += extents[i];
      chars += BlockClipper.blockCharCount(blocks[i]);
    }
    return chars;
  }

  String _debugTextHash(String text) {
    return text.hashCode.toRadixString(16);
  }

  String _debugDescribeAnnotations(List<ReaderAnnotation> annotations) {
    return annotations
        .map(
          (a) =>
              '${a.id.length > 8 ? a.id.substring(0, 8) : a.id}'
              ':${a.startOffset}..${a.endOffset}',
        )
        .join(', ');
  }
}
