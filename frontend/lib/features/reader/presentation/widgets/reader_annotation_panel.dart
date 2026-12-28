import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/animated_switcher_semantics.dart';
import 'package:omninest/features/reader/domain/reader_highlight_palette.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_annotation_handler.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_inline_highlight_layer.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_reading_palette.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';

/// 批注操作按钮边长，兼顾触控舒适度与桌面紧凑密度。
const double _kActionTargetSize = 30;

/// 出版旁注（Marginalia）风格阅读批注与书签面板。
///
/// 摒弃厚重三层控件盒与卡片套卡片结构：
/// - 顶部采用下划线文字页签（批注 / 书签）与右对齐紧贴范围切换（本章 / 全书）或收藏书签动作；
/// - 搜索框收敛为静谧发丝线索引行，有批注时自动呈现 4 档高亮色筛选墨点；
/// - 列表回归发丝线分隔编辑流，原文摘录用衬线体 + 柔光荧光底晕、读者想法用无衬线体，
///   自然拉开「原书声音 vs 个人思考」的双重奏。
class ReaderAnnotationPanel extends StatefulWidget {
  const ReaderAnnotationPanel({
    required this.annotations,
    required this.allAnnotations,
    required this.chapters,
    required this.settings,
    this.bookmarks = const [],
    this.onSelectBookmark,
    this.onDeleteBookmark,
    this.onAddBookmark,
    this.isBookmarked = false,
    this.onChangeInlineAnnotationMode,
    this.onToggleInlineAnnotations,
    this.allowMarginMode = true,
    this.marginFallsBackToInterlinear = false,
    this.onDelete,
    this.onEdit,
    this.onSelect,
    super.key,
  });

  /// 当前章节的批注列表。
  final List<ReaderAnnotation> annotations;

  /// 所有章节的批注列表（用于全书模式）。
  final List<ReaderAnnotation> allAnnotations;

  /// 章节列表，用于在全书模式下查找章节标题。
  final List<ReaderChapter> chapters;

  final ReaderViewSettings settings;
  final ValueChanged<ReaderAnnotation>? onDelete;
  final ValueChanged<ReaderAnnotation>? onEdit;

  /// 点按条目时回调：跳转到批注所在章节与偏移。
  final ValueChanged<ReaderAnnotation>? onSelect;
  final List<ReaderBookmark> bookmarks;
  final ValueChanged<ReaderBookmark>? onSelectBookmark;
  final ValueChanged<ReaderBookmark>? onDeleteBookmark;

  /// 加入/取消当前页书签。
  final VoidCallback? onAddBookmark;
  final bool isBookmarked;

  /// 正文批注展现模式切换回调：'off'（关闭）/ 'margin'（页边旁批）/ 'interlinear'（段间夹批）。
  final ValueChanged<String>? onChangeInlineAnnotationMode;

  /// 旧版布尔开关兼容回调（优先使用 [onChangeInlineAnnotationMode]）。
  final ValueChanged<bool>? onToggleInlineAnnotations;

  /// 是否展示「页边旁批」选项（手机端无右侧留白，收拢为「关闭 / 段间夹批」二态切换）。
  final bool allowMarginMode;

  /// 桌面窄窗或双栏模式下，当前选中的「页边旁批」是否正自动回落为段间夹批展示。
  final bool marginFallsBackToInterlinear;

  @override
  State<ReaderAnnotationPanel> createState() => _ReaderAnnotationPanelState();
}

class _ReaderAnnotationPanelState extends State<ReaderAnnotationPanel> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  String _searchQuery = '';
  bool _showAllChapters = false;
  bool _showBookmarksTab = false;
  String? _selectedColorHex;
  bool _searchFocused = false;

  @override
  void initState() {
    super.initState();
    _searchFocusNode.addListener(_handleSearchFocusChange);
  }

  void _handleSearchFocusChange() {
    if (!mounted) return;
    if (_searchFocused != _searchFocusNode.hasFocus) {
      setState(() => _searchFocused = _searchFocusNode.hasFocus);
    }
  }

  @override
  void dispose() {
    _searchFocusNode.removeListener(_handleSearchFocusChange);
    _searchFocusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  List<ReaderAnnotation> get _filteredAnnotations {
    final source =
        _showAllChapters ? widget.allAnnotations : widget.annotations;
    final trimmed = _searchQuery.trim().toLowerCase();
    final filterColor = _selectedColorHex?.toUpperCase();
    if (trimmed.isEmpty && filterColor == null) {
      return source;
    }
    return source.where((a) {
      if (filterColor != null && a.color.trim().toUpperCase() != filterColor) {
        return false;
      }
      if (trimmed.isEmpty) return true;
      final highlight = a.highlightText?.toLowerCase() ?? '';
      final note = a.note?.toLowerCase() ?? '';
      return highlight.contains(trimmed) || note.contains(trimmed);
    }).toList();
  }

  String _chapterTitle(String? chapterId) {
    if (chapterId == null) return '';
    for (final chapter in widget.chapters) {
      if (chapter.id == chapterId) {
        return chapter.title;
      }
    }
    return '';
  }

  String _formatDateLabel(DateTime? dateTime) {
    if (dateTime == null) return '';
    final now = DateTime.now();
    final sameYear = dateTime.year == now.year;
    final m = dateTime.month.toString().padLeft(2, '0');
    final d = dateTime.day.toString().padLeft(2, '0');
    return sameYear ? '$m/$d' : '${dateTime.year}/$m/$d';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = ReaderPanelColors.resolve(context, widget.settings.palette);
    final tabDuration = MotionToken.reduced(context, MotionToken.pageSwitch);
    final tabReverseDuration = MotionToken.reduced(context, MotionToken.fast);

    return Column(
      mainAxisSize: MainAxisSize.max,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildTopHeader(l10n, colors),
        Expanded(
          child: AnimatedSwitcher(
            duration: tabDuration,
            reverseDuration: tabReverseDuration,
            switchInCurve: MotionToken.pageCurve,
            switchOutCurve: MotionToken.curveIn,
            layoutBuilder:
                (currentChild, previousChildren) =>
                    excludeExitingSemanticsStack(
                      currentChild,
                      previousChildren,
                      alignment: Alignment.topCenter,
                      fit: StackFit.expand,
                    ),
            transitionBuilder: (child, animation) {
              final slide = Tween<Offset>(
                begin: const Offset(0, 0.012),
                end: Offset.zero,
              ).animate(animation);
              return FadeTransition(
                opacity: animation,
                alwaysIncludeSemantics: true,
                child: SlideTransition(position: slide, child: child),
              );
            },
            child:
                _showBookmarksTab
                    ? KeyedSubtree(
                      key: const ValueKey('reader_panel_bookmarks_tab'),
                      child: _buildBookmarksList(l10n, colors),
                    )
                    : KeyedSubtree(
                      key: const ValueKey('reader_panel_annotations_tab'),
                      child: Column(
                        mainAxisSize: MainAxisSize.max,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildHairlineSearchRow(l10n, colors),
                          if (widget.onChangeInlineAnnotationMode != null ||
                              widget.onToggleInlineAnnotations != null)
                            _buildInlineAnnotationModeRow(l10n, colors),
                          if (widget.allAnnotations.isNotEmpty)
                            _buildColorFilterRow(l10n, colors),
                          Expanded(child: _buildBody(l10n, colors)),
                        ],
                      ),
                    ),
          ),
        ),
      ],
    );
  }

  /// 第 1 行：下划线文字页签（批注 / 书签）+ 右侧紧贴范围切换或书签动作。
  ///
  /// 常规宽度单行两端排布，极窄屏大字体（如 320px × 1.5x 英文）自动换行而不溢出。
  Widget _buildTopHeader(AppLocalizations l10n, ReaderPanelColors colors) {
    final trailingChild =
        !_showBookmarksTab
            ? Padding(
              key: const ValueKey('reader_panel_trailing_scope'),
              padding: const EdgeInsets.only(bottom: 7),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: _CompactScopeSwitch(
                  thisChapterLabel: l10n.readerThisChapter,
                  allChaptersLabel: l10n.readerAllChapters,
                  showAll: _showAllChapters,
                  colors: colors,
                  onChanged: (showAll) {
                    setState(() => _showAllChapters = showAll);
                  },
                ),
              ),
            )
            : widget.onAddBookmark != null
            ? Padding(
              key: const ValueKey('reader_panel_trailing_bookmark'),
              padding: const EdgeInsets.only(bottom: 6),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: _InlineBookmarkAction(
                  isBookmarked: widget.isBookmarked,
                  label:
                      widget.isBookmarked
                          ? l10n.readerRemoveBookmark
                          : l10n.readerAddBookmark,
                  colors: colors,
                  onTap: widget.onAddBookmark!,
                ),
              ),
            )
            : const SizedBox.shrink(
              key: ValueKey('reader_panel_trailing_empty'),
            );

    final trailing = AnimatedSwitcher(
      duration: MotionToken.reduced(context, MotionToken.fast),
      switchInCurve: MotionToken.curve,
      switchOutCurve: MotionToken.curveIn,
      layoutBuilder:
          (currentChild, previousChildren) => excludeExitingSemanticsStack(
            currentChild,
            previousChildren,
            alignment: Alignment.centerRight,
          ),
      transitionBuilder: semanticsSafeFadeTransition,
      child: trailingChild,
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 6, 16, 0),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.line)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.end,
        spacing: 12,
        runSpacing: 4,
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 0,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              _MarginaliaTabItem(
                label: l10n.readerAnnotations,
                count: widget.allAnnotations.length,
                selected: !_showBookmarksTab,
                colors: colors,
                onTap: () => setState(() => _showBookmarksTab = false),
              ),
              _MarginaliaTabItem(
                label: l10n.readerDetailBookmarks,
                count: widget.bookmarks.length,
                selected: _showBookmarksTab,
                colors: colors,
                onTap: () => setState(() => _showBookmarksTab = true),
              ),
            ],
          ),
          trailing,
        ],
      ),
    );
  }

  /// 第 2 行：无盒发丝线搜索索引条。
  Widget _buildHairlineSearchRow(
    AppLocalizations l10n,
    ReaderPanelColors colors,
  ) {
    final activeBorder =
        _searchFocused ? colors.accent.withValues(alpha: 0.65) : colors.line;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 16, 4),
      child: AnimatedContainer(
        duration: MotionToken.reduced(context, MotionToken.fast),
        curve: MotionToken.curve,
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: activeBorder,
              width: _searchFocused ? 1.2 : 1.0,
            ),
          ),
        ),
        child: TextField(
          controller: _searchController,
          focusNode: _searchFocusNode,
          onChanged: (v) => setState(() => _searchQuery = v),
          style: TextStyle(
            color: colors.onSurface,
            fontSize: AppTypography.bodyMedium,
          ),
          cursorColor: colors.accent,
          decoration: InputDecoration(
            hintText: l10n.readerSearchAnnotationsHint,
            hintStyle: TextStyle(
              color: colors.faint,
              fontSize: AppTypography.bodySmall,
            ),
            prefixIcon: Icon(
              Icons.search_rounded,
              size: 16,
              color: _searchFocused ? colors.accent : colors.faint,
            ),
            prefixIconConstraints: const BoxConstraints(
              minWidth: 26,
              minHeight: 34,
            ),
            suffixIcon:
                _searchQuery.isEmpty
                    ? null
                    : IconButton(
                      visualDensity: VisualDensity.compact,
                      splashRadius: 14,
                      icon: Icon(
                        Icons.close_rounded,
                        size: 15,
                        color: colors.onSurfaceVariant,
                      ),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                    ),
            isDense: true,
            filled: false,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 0,
              vertical: 8,
            ),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
          ),
        ),
      ),
    );
  }

  /// 第 3 行：正文批注展示切换（桌面/平板三态：关闭 / 页边旁批 / 段间夹批；手机二态：关闭 / 段间夹批）。
  Widget _buildInlineAnnotationModeRow(
    AppLocalizations l10n,
    ReaderPanelColors colors,
  ) {
    final rawMode = widget.settings.inlineAnnotationMode;
    final effectiveMode =
        !widget.allowMarginMode &&
                rawMode == ReaderViewSettings.inlineAnnotationMargin
            ? ReaderViewSettings.inlineAnnotationInterlinear
            : rawMode;
    void selectMode(String mode) {
      if (widget.onChangeInlineAnnotationMode != null) {
        widget.onChangeInlineAnnotationMode!(mode);
      } else {
        widget.onToggleInlineAnnotations?.call(
          mode != ReaderViewSettings.inlineAnnotationOff,
        );
      }
    }

    final showFallbackHint =
        widget.allowMarginMode &&
        widget.marginFallsBackToInterlinear &&
        rawMode == ReaderViewSettings.inlineAnnotationMargin;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 6,
            children: [
              Text(
                l10n.readerInlineNotesToggle,
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontSize: AppTypography.labelSmall,
                  fontWeight: FontWeight.w500,
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: _InlineAnnotationModeSwitch(
                  currentMode: effectiveMode,
                  allowMarginMode: widget.allowMarginMode,
                  offLabel: l10n.readerInlineAnnotationOff,
                  marginLabel: l10n.readerInlineAnnotationMargin,
                  interlinearLabel: l10n.readerInlineAnnotationInterlinear,
                  colors: colors,
                  onChanged: selectMode,
                ),
              ),
            ],
          ),
          if (showFallbackHint) ...[
            const SizedBox(height: 5),
            Text(
              l10n.localeName.startsWith('zh')
                  ? '当前版宽不足以排旁批，已自动以段间夹批呈现'
                  : 'Using inline commentary while margin space is narrow',
              style: TextStyle(
                color: colors.faint,
                fontSize: AppTypography.labelMicro,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 仅在存在批注时显示的五色筛选墨点与计数摘要行。
  Widget _buildColorFilterRow(AppLocalizations l10n, ReaderPanelColors colors) {
    final filtered = _filteredAnnotations;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: Row(
        children: [
          for (final colorHex in ReaderHighlightPalette.colors) ...[
            _HighlightFilterDot(
              colorHex: colorHex,
              selected: _selectedColorHex?.toUpperCase() == colorHex,
              colors: colors,
              onTap: () {
                setState(() {
                  _selectedColorHex =
                      _selectedColorHex?.toUpperCase() == colorHex
                          ? null
                          : colorHex;
                });
              },
            ),
            const SizedBox(width: 8),
          ],
          const Spacer(),
          AnimatedSwitcher(
            duration: MotionToken.reduced(context, MotionToken.fast),
            switchInCurve: MotionToken.curve,
            switchOutCurve: MotionToken.curveIn,
            layoutBuilder:
                (currentChild, previousChildren) =>
                    excludeExitingSemanticsStack(
                      currentChild,
                      previousChildren,
                      alignment: Alignment.centerRight,
                    ),
            transitionBuilder: semanticsSafeFadeTransition,
            child: Text(
              l10n.readerAnnotationCount(filtered.length),
              key: ValueKey('annotation_count_${filtered.length}'),
              style: TextStyle(
                color: colors.faint,
                fontSize: AppTypography.labelMicro,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(AppLocalizations l10n, ReaderPanelColors colors) {
    final filtered = _filteredAnnotations;
    final hasActiveFilter =
        _searchQuery.trim().isNotEmpty || _selectedColorHex != null;
    final viewKey = ValueKey(
      'annotations_body_${_showAllChapters}_${_selectedColorHex ?? 'all'}_${filtered.isEmpty}',
    );
    final Widget bodyContent =
        filtered.isEmpty
            ? _MarginaliaEmptyState(
              key: viewKey,
              isBookmark: false,
              title: l10n.readerNoAnnotations,
              subtitle:
                  hasActiveFilter
                      ? l10n.readerNoSearchResults
                      : l10n.readerAnnotationsEmptyHint,
              colors: colors,
            )
            : ListView.separated(
              key: viewKey,
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
              itemCount: filtered.length,
              separatorBuilder:
                  (_, _) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Divider(height: 1, thickness: 1, color: colors.line),
                  ),
              itemBuilder: (context, index) {
                final annotation = filtered[index];
                final chapterName =
                    _showAllChapters ? _chapterTitle(annotation.chapterId) : '';
                return _MarginaliaEntry(
                  annotation: annotation,
                  colors: colors,
                  chapterTitle: chapterName,
                  dateLabel: _formatDateLabel(annotation.createdAt),
                  onDelete: widget.onDelete,
                  onEdit: widget.onEdit,
                  onSelect: widget.onSelect,
                );
              },
            );

    return AnimatedSwitcher(
      duration: MotionToken.reduced(context, MotionToken.fast),
      switchInCurve: MotionToken.curve,
      switchOutCurve: MotionToken.curveIn,
      layoutBuilder:
          (currentChild, previousChildren) => excludeExitingSemanticsStack(
            currentChild,
            previousChildren,
            alignment: Alignment.topCenter,
            fit: StackFit.expand,
          ),
      transitionBuilder: semanticsSafeFadeTransition,
      child: bodyContent,
    );
  }

  Widget _buildBookmarksList(AppLocalizations l10n, ReaderPanelColors colors) {
    if (widget.bookmarks.isEmpty) {
      return _MarginaliaEmptyState(
        isBookmark: true,
        title: l10n.readerNoBookmarks,
        subtitle: l10n.readerBookmarksEmptyHint,
        colors: colors,
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      itemCount: widget.bookmarks.length,
      separatorBuilder:
          (_, _) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Divider(height: 1, thickness: 1, color: colors.line),
          ),
      itemBuilder: (context, index) {
        final bm = widget.bookmarks[index];
        final title = _chapterTitle(bm.chapterId);
        final pct = (bm.progressPercent * 100).round();
        return _MarginaliaBookmarkRow(
          title:
              title.isNotEmpty ? title : l10n.readerBookmarkFallback(index + 1),
          percentLabel: '$pct%',
          colors: colors,
          onTap:
              widget.onSelectBookmark == null
                  ? null
                  : () => widget.onSelectBookmark!(bm),
          onDelete:
              widget.onDeleteBookmark == null
                  ? null
                  : () => widget.onDeleteBookmark!(bm),
        );
      },
    );
  }
}

/// 顶栏文字下划线页签：去胶囊外框，仅用字重、墨色与 2px 强调色短底线表达选中态。
class _MarginaliaTabItem extends StatefulWidget {
  const _MarginaliaTabItem({
    required this.label,
    required this.count,
    required this.selected,
    required this.colors,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final ReaderPanelColors colors;
  final VoidCallback onTap;

  @override
  State<_MarginaliaTabItem> createState() => _MarginaliaTabItemState();
}

class _MarginaliaTabItemState extends State<_MarginaliaTabItem> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final dur = MotionToken.reduced(context, MotionToken.fast);
    final barDur = MotionToken.reduced(context, MotionToken.pageSwitch);
    final labelColor =
        widget.selected
            ? colors.onSurface
            : _hovered
            ? colors.onSurface.withValues(alpha: 0.86)
            : colors.onSurfaceVariant;
    final baseStyle = DefaultTextStyle.of(context).style;
    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit:
            (_) => setState(() {
              _hovered = false;
              _pressed = false;
            }),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _pressed ? 0.97 : 1.0,
            duration: dur,
            curve: MotionToken.curve,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 6, bottom: 9),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      AnimatedDefaultTextStyle(
                        duration: dur,
                        curve: MotionToken.curve,
                        style: baseStyle.copyWith(
                          color: labelColor,
                          fontSize: AppTypography.bodyMedium,
                          fontWeight:
                              widget.selected
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                        ),
                        child: Text(widget.label),
                      ),
                      if (widget.count > 0) ...[
                        const SizedBox(width: 4),
                        AnimatedDefaultTextStyle(
                          duration: dur,
                          curve: MotionToken.curve,
                          style: baseStyle.copyWith(
                            color:
                                widget.selected ? colors.accent : colors.faint,
                            fontSize: AppTypography.labelMicro,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                          child: Text('${widget.count}'),
                        ),
                      ],
                    ],
                  ),
                ),
                AnimatedContainer(
                  duration: barDur,
                  curve: MotionToken.easeSmooth,
                  height: 2,
                  width: widget.selected ? 22 : (_hovered ? 8 : 0),
                  decoration: BoxDecoration(
                    color:
                        widget.selected
                            ? colors.accent
                            : colors.onSurfaceVariant.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(1),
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

/// 分段项描述符：供 [_SlidingPillSegmentedControl] 渲染不等宽滑移胶囊项。
class _SlidingSegmentOption<T> {
  const _SlidingSegmentOption({required this.value, required this.label});

  final T value;
  final String label;
}

/// 带真实物理滑移与自适应变宽滑块的分段胶囊控件。
///
/// 通过自定义渲染盒直接同步读取每段真实像素边界（首帧即精确定位，零跳变），
/// 并在单次绘制阶段驱动滑块沿轨道顺滑滑移与形变：支持快速连点中途平滑转向、
/// 悬停墨色轻提亮、按压微缩触感与减弱动效降级。
class _SlidingPillSegmentedControl<T> extends StatefulWidget {
  const _SlidingPillSegmentedControl({
    required this.options,
    required this.selectedValue,
    required this.colors,
    required this.onChanged,
    this.segmentPadding = const EdgeInsets.symmetric(
      horizontal: 9,
      vertical: 5,
    ),
    this.trackRadius = 9.0,
    this.thumbRadius = 6.5,
    this.trackKey,
  });

  final List<_SlidingSegmentOption<T>> options;
  final T selectedValue;
  final ReaderPanelColors colors;
  final ValueChanged<T> onChanged;
  final EdgeInsets segmentPadding;
  final double trackRadius;
  final double thumbRadius;
  final Key? trackKey;

  @override
  State<_SlidingPillSegmentedControl<T>> createState() =>
      _SlidingPillSegmentedControlState<T>();
}

class _SlidingPillSegmentedControlState<T>
    extends State<_SlidingPillSegmentedControl<T>>
    with SingleTickerProviderStateMixin {
  late final AnimationController _slideController;
  int _selectedIndex = 0;
  int _previousIndex = 0;
  int? _hoveredIndex;
  int? _pressedIndex;

  int _resolveIndex(List<_SlidingSegmentOption<T>> options, T value) {
    final idx = options.indexWhere((o) => o.value == value);
    return idx < 0 ? 0 : idx;
  }

  @override
  void initState() {
    super.initState();
    _selectedIndex = _resolveIndex(widget.options, widget.selectedValue);
    _previousIndex = _selectedIndex;
    _slideController = AnimationController(
      vsync: this,
      duration: MotionToken.pageSwitch,
      value: 1.0,
    );
  }

  @override
  void didUpdateWidget(_SlidingPillSegmentedControl<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextIndex = _resolveIndex(widget.options, widget.selectedValue);
    if (nextIndex != _selectedIndex) {
      _previousIndex = _selectedIndex;
      _selectedIndex = nextIndex;
      final dur = MotionToken.reduced(context, MotionToken.pageSwitch);
      _slideController.duration = dur;
      if (dur == Duration.zero) {
        _slideController.value = 1.0;
      } else {
        _slideController.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _slideController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final dur = MotionToken.reduced(context, MotionToken.fast);
    final baseStyle = DefaultTextStyle.of(context).style;
    final thumbBorderColor =
        colors.isDark
            ? Colors.white.withValues(alpha: 0.10)
            : colors.panelBorder.withValues(alpha: colors.panelBorder.a * 0.65);
    final thumbDecoration = BoxDecoration(
      color: colors.controlActiveFill,
      borderRadius: BorderRadius.circular(widget.thumbRadius),
      border: Border.all(color: thumbBorderColor, width: 0.5),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: colors.isDark ? 0.28 : 0.08),
          blurRadius: 4,
          offset: const Offset(0, 1.2),
        ),
        BoxShadow(
          color: Colors.black.withValues(alpha: colors.isDark ? 0.16 : 0.04),
          blurRadius: 1,
          offset: const Offset(0, 0.5),
        ),
      ],
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.controlFill,
        borderRadius: BorderRadius.circular(widget.trackRadius),
        border: Border.all(color: colors.line, width: 0.6),
      ),
      child: Padding(
        padding: const EdgeInsets.all(2.5),
        child: _SlidingPillTrack(
          key: widget.trackKey,
          selectedIndex: _selectedIndex,
          previousIndex: _previousIndex,
          animation: _slideController,
          curve: MotionToken.easeSmooth,
          thumbDecoration: thumbDecoration,
          isPressedOnSelected: _pressedIndex == _selectedIndex,
          children: [
            for (var i = 0; i < widget.options.length; i++)
              _SlidingSegmentCell(
                label: widget.options[i].label,
                selected: i == _selectedIndex,
                hovered: i == _hoveredIndex && i != _selectedIndex,
                pressed: i == _pressedIndex,
                padding: widget.segmentPadding,
                thumbRadius: widget.thumbRadius,
                colors: colors,
                baseStyle: baseStyle,
                duration: dur,
                onHoverChanged: (hovering) {
                  if (!mounted) return;
                  setState(() {
                    if (hovering) {
                      _hoveredIndex = i;
                    } else if (_hoveredIndex == i) {
                      _hoveredIndex = null;
                      if (_pressedIndex == i) _pressedIndex = null;
                    }
                  });
                },
                onPressChanged: (pressing) {
                  if (!mounted) return;
                  setState(() {
                    if (pressing) {
                      _pressedIndex = i;
                    } else if (_pressedIndex == i) {
                      _pressedIndex = null;
                    }
                  });
                },
                onTap: () => widget.onChanged(widget.options[i].value),
              ),
          ],
        ),
      ),
    );
  }
}

class _SlidingSegmentCell extends StatelessWidget {
  const _SlidingSegmentCell({
    required this.label,
    required this.selected,
    required this.hovered,
    required this.pressed,
    required this.padding,
    required this.thumbRadius,
    required this.colors,
    required this.baseStyle,
    required this.duration,
    required this.onHoverChanged,
    required this.onPressChanged,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool hovered;
  final bool pressed;
  final EdgeInsets padding;
  final double thumbRadius;
  final ReaderPanelColors colors;
  final TextStyle baseStyle;
  final Duration duration;
  final ValueChanged<bool> onHoverChanged;
  final ValueChanged<bool> onPressChanged;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textColor =
        selected
            ? colors.onSurface
            : hovered
            ? colors.onSurface.withValues(alpha: 0.84)
            : colors.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => onHoverChanged(true),
        onExit: (_) => onHoverChanged(false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => onPressChanged(true),
          onTapUp: (_) => onPressChanged(false),
          onTapCancel: () => onPressChanged(false),
          onTap: onTap,
          child: AnimatedContainer(
            duration: duration,
            curve: MotionToken.curve,
            padding: padding,
            decoration: BoxDecoration(
              color: hovered ? colors.hoverFill : Colors.transparent,
              borderRadius: BorderRadius.circular(thumbRadius),
            ),
            child: AnimatedScale(
              scale: pressed ? 0.955 : 1.0,
              duration: duration,
              curve: MotionToken.curve,
              child: AnimatedDefaultTextStyle(
                duration: duration,
                curve: MotionToken.curve,
                style: baseStyle.copyWith(
                  color: textColor,
                  fontSize: AppTypography.labelMicro,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  height: 1.2,
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SlidingPillTrack extends MultiChildRenderObjectWidget {
  const _SlidingPillTrack({
    required this.selectedIndex,
    required this.previousIndex,
    required this.animation,
    required this.curve,
    required this.thumbDecoration,
    required this.isPressedOnSelected,
    required super.children,
    super.key,
  });

  final int selectedIndex;
  final int previousIndex;
  final Animation<double> animation;
  final Curve curve;
  final BoxDecoration thumbDecoration;
  final bool isPressedOnSelected;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderSlidingPillTrack(
      selectedIndex: selectedIndex,
      previousIndex: previousIndex,
      animation: animation,
      curve: curve,
      thumbDecoration: thumbDecoration,
      isPressedOnSelected: isPressedOnSelected,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSlidingPillTrack renderObject,
  ) {
    renderObject
      ..updateSelection(
        selectedIndex: selectedIndex,
        previousIndex: previousIndex,
      )
      ..animation = animation
      ..curve = curve
      ..thumbDecoration = thumbDecoration
      ..isPressedOnSelected = isPressedOnSelected;
  }
}

class _SlidingPillParentData extends ContainerBoxParentData<RenderBox> {}

/// 分段轨道自定义渲染盒：同步布局各段并直接绘制连续滑移、中途可打断转向的胶囊滑块。
class _RenderSlidingPillTrack extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _SlidingPillParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _SlidingPillParentData> {
  _RenderSlidingPillTrack({
    required int selectedIndex,
    required int previousIndex,
    required Animation<double> animation,
    required Curve curve,
    required BoxDecoration thumbDecoration,
    required bool isPressedOnSelected,
  }) : _selectedIndex = selectedIndex,
       _previousIndex = previousIndex,
       _animation = animation,
       _curve = curve,
       _thumbDecoration = thumbDecoration,
       _isPressedOnSelected = isPressedOnSelected;

  int _selectedIndex;
  int _previousIndex;
  Animation<double> _animation;
  Curve _curve;
  BoxDecoration _thumbDecoration;
  bool _isPressedOnSelected;

  BoxPainter? _thumbPainter;
  final List<Rect> _childRects = <Rect>[];
  Rect? _capturedStartRect;
  Rect? _lastPaintedThumbRect;

  /// 当前绘制帧滑块在轨道坐标系中的精确矩形（供自动化测试断言连续滑移）。
  Rect? get currentThumbRect => _computeCurrentThumbRect();

  void updateSelection({
    required int selectedIndex,
    required int previousIndex,
  }) {
    if (_selectedIndex == selectedIndex && _previousIndex == previousIndex) {
      return;
    }
    // 使用上一帧实际落屏的滑块矩形作为新起点（即便 didUpdateWidget 已先将动画归零，
    // 快速连点依然能从半途真实像素位置无缝转向，绝不回弹闪跳）。
    _capturedStartRect = _lastPaintedThumbRect;
    _selectedIndex = selectedIndex;
    _previousIndex = previousIndex;
    markNeedsPaint();
  }

  set animation(Animation<double> value) {
    if (identical(_animation, value)) return;
    if (attached) {
      _animation.removeListener(_onTick);
      value.addListener(_onTick);
    }
    _animation = value;
    markNeedsPaint();
  }

  set curve(Curve value) {
    if (_curve == value) return;
    _curve = value;
    markNeedsPaint();
  }

  set thumbDecoration(BoxDecoration value) {
    if (_thumbDecoration == value) return;
    _thumbDecoration = value;
    _thumbPainter?.dispose();
    _thumbPainter = null;
    markNeedsPaint();
  }

  set isPressedOnSelected(bool value) {
    if (_isPressedOnSelected == value) return;
    _isPressedOnSelected = value;
    markNeedsPaint();
  }

  void _onTick() {
    if (_animation.value >= 1.0) {
      _capturedStartRect = null;
    }
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _animation.addListener(_onTick);
  }

  @override
  void detach() {
    _animation.removeListener(_onTick);
    _thumbPainter?.dispose();
    _thumbPainter = null;
    super.detach();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SlidingPillParentData) {
      child.parentData = _SlidingPillParentData();
    }
  }

  @override
  double computeMinIntrinsicWidth(double height) {
    var width = 0.0;
    var child = firstChild;
    while (child != null) {
      width += child.getMinIntrinsicWidth(height);
      child = childAfter(child);
    }
    return width;
  }

  @override
  double computeMaxIntrinsicWidth(double height) {
    var width = 0.0;
    var child = firstChild;
    while (child != null) {
      width += child.getMaxIntrinsicWidth(height);
      child = childAfter(child);
    }
    return width;
  }

  @override
  double computeMinIntrinsicHeight(double width) {
    var maxH = 0.0;
    var child = firstChild;
    while (child != null) {
      maxH = math.max(maxH, child.getMinIntrinsicHeight(width));
      child = childAfter(child);
    }
    return maxH;
  }

  @override
  double computeMaxIntrinsicHeight(double width) {
    var maxH = 0.0;
    var child = firstChild;
    while (child != null) {
      maxH = math.max(maxH, child.getMaxIntrinsicHeight(width));
      child = childAfter(child);
    }
    return maxH;
  }

  @override
  void performLayout() {
    _childRects.clear();
    final childConstraints = BoxConstraints(
      maxHeight: constraints.maxHeight,
      maxWidth: constraints.maxWidth,
    );
    var dx = 0.0;
    var maxHeight = 0.0;
    var child = firstChild;
    while (child != null) {
      child.layout(childConstraints, parentUsesSize: true);
      final pd = child.parentData! as _SlidingPillParentData;
      pd.offset = Offset(dx, 0);
      dx += child.size.width;
      maxHeight = math.max(maxHeight, child.size.height);
      child = pd.nextSibling;
    }

    // 纵向居中对齐所有段并记录统一高度的滑块锚点矩形。
    child = firstChild;
    while (child != null) {
      final pd = child.parentData! as _SlidingPillParentData;
      final dy = (maxHeight - child.size.height) * 0.5;
      pd.offset = Offset(pd.offset.dx, dy);
      _childRects.add(
        Rect.fromLTWH(pd.offset.dx, 0, child.size.width, maxHeight),
      );
      child = pd.nextSibling;
    }

    size = constraints.constrain(Size(dx, maxHeight));
  }

  Rect? _computeCurrentThumbRect() {
    if (_childRects.isEmpty) return null;
    final targetIdx = _selectedIndex.clamp(0, _childRects.length - 1);
    final prevIdx = _previousIndex.clamp(0, _childRects.length - 1);
    final targetRect = _childRects[targetIdx];
    final rawT = _animation.value;
    if (rawT >= 1.0) return targetRect;
    final fromRect = _capturedStartRect ?? _childRects[prevIdx];
    final t = _curve.transform(rawT.clamp(0.0, 1.0));
    return Rect.lerp(fromRect, targetRect, t) ?? targetRect;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final thumbRect = _computeCurrentThumbRect();
    _lastPaintedThumbRect = thumbRect;
    if (thumbRect != null && !thumbRect.isEmpty) {
      // 按压选中段时滑块轻微内收 0.6px，提供诚实的按压回弹触感。
      final paintedRect =
          _isPressedOnSelected ? thumbRect.deflate(0.6) : thumbRect;
      _thumbPainter ??= _thumbDecoration.createBoxPainter(markNeedsPaint);
      _thumbPainter!.paint(
        context.canvas,
        offset + paintedRect.topLeft,
        ImageConfiguration(size: paintedRect.size),
      );
    }
    defaultPaint(context, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    return defaultHitTestChildren(result, position: position);
  }
}

/// 紧贴排列的「本章 / 全书」滑移胶囊切换，彻底消除两端拉伸空洞。
class _CompactScopeSwitch extends StatelessWidget {
  const _CompactScopeSwitch({
    required this.thisChapterLabel,
    required this.allChaptersLabel,
    required this.showAll,
    required this.colors,
    required this.onChanged,
  });

  final String thisChapterLabel;
  final String allChaptersLabel;
  final bool showAll;
  final ReaderPanelColors colors;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return _SlidingPillSegmentedControl<bool>(
      trackKey: const ValueKey('reader_annotation_scope_track'),
      options: [
        _SlidingSegmentOption(value: false, label: thisChapterLabel),
        _SlidingSegmentOption(value: true, label: allChaptersLabel),
      ],
      selectedValue: showAll,
      colors: colors,
      segmentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      trackRadius: 8.5,
      thumbRadius: 6.0,
      onChanged: onChanged,
    );
  }
}

/// 正文批注展现模式滑移胶囊（桌面/平板三态：关闭 / 页边旁批 / 段间夹批；手机二态：关闭 / 段间夹批）。
class _InlineAnnotationModeSwitch extends StatelessWidget {
  const _InlineAnnotationModeSwitch({
    required this.currentMode,
    required this.allowMarginMode,
    required this.offLabel,
    required this.marginLabel,
    required this.interlinearLabel,
    required this.colors,
    required this.onChanged,
  });

  final String currentMode;
  final bool allowMarginMode;
  final String offLabel;
  final String marginLabel;
  final String interlinearLabel;
  final ReaderPanelColors colors;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return _SlidingPillSegmentedControl<String>(
      trackKey: const ValueKey('reader_inline_annotation_mode_track'),
      options: [
        _SlidingSegmentOption(
          value: ReaderViewSettings.inlineAnnotationOff,
          label: offLabel,
        ),
        if (allowMarginMode)
          _SlidingSegmentOption(
            value: ReaderViewSettings.inlineAnnotationMargin,
            label: marginLabel,
          ),
        _SlidingSegmentOption(
          value: ReaderViewSettings.inlineAnnotationInterlinear,
          label: interlinearLabel,
        ),
      ],
      selectedValue: currentMode,
      colors: colors,
      segmentPadding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      trackRadius: 9.0,
      thumbRadius: 6.5,
      onChanged: onChanged,
    );
  }
}

/// 书签页签顶栏右侧轻动作按钮（替代原先厚重的大卡片）。
class _InlineBookmarkAction extends StatefulWidget {
  const _InlineBookmarkAction({
    required this.isBookmarked,
    required this.label,
    required this.colors,
    required this.onTap,
  });

  final bool isBookmarked;
  final String label;
  final ReaderPanelColors colors;
  final VoidCallback onTap;

  @override
  State<_InlineBookmarkAction> createState() => _InlineBookmarkActionState();
}

class _InlineBookmarkActionState extends State<_InlineBookmarkAction> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final dur = MotionToken.reduced(context, MotionToken.fast);
    final baseStyle = DefaultTextStyle.of(context).style;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit:
          (_) => setState(() {
            _hovered = false;
            _pressed = false;
          }),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed ? 0.96 : 1.0,
          duration: dur,
          curve: MotionToken.curve,
          child: AnimatedContainer(
            duration: dur,
            curve: MotionToken.curve,
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color:
                  widget.isBookmarked
                      ? colors.accentSoft
                      : _hovered
                      ? colors.hoverFill
                      : colors.cardSurface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color:
                    widget.isBookmarked
                        ? colors.accent.withValues(alpha: 0.35)
                        : colors.line,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedSwitcher(
                  duration: dur,
                  switchInCurve: MotionToken.curve,
                  switchOutCurve: MotionToken.curveIn,
                  layoutBuilder:
                      (currentChild, previousChildren) =>
                          excludeExitingSemanticsStack(
                            currentChild,
                            previousChildren,
                            alignment: Alignment.center,
                          ),
                  transitionBuilder: semanticsSafeFadeTransition,
                  child: Icon(
                    widget.isBookmarked
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_add_outlined,
                    key: ValueKey(widget.isBookmarked),
                    size: 14,
                    color: colors.accent,
                  ),
                ),
                const SizedBox(width: 4),
                AnimatedDefaultTextStyle(
                  duration: dur,
                  curve: MotionToken.curve,
                  style: baseStyle.copyWith(
                    color:
                        widget.isBookmarked ? colors.accent : colors.onSurface,
                    fontSize: AppTypography.labelMicro,
                    fontWeight: FontWeight.w600,
                  ),
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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

/// 5 档高亮色筛选墨点：点击按对应颜色过滤批注，再点取消。
class _HighlightFilterDot extends StatefulWidget {
  const _HighlightFilterDot({
    required this.colorHex,
    required this.selected,
    required this.colors,
    required this.onTap,
  });

  final String colorHex;
  final bool selected;
  final ReaderPanelColors colors;
  final VoidCallback onTap;

  @override
  State<_HighlightFilterDot> createState() => _HighlightFilterDotState();
}

class _HighlightFilterDotState extends State<_HighlightFilterDot> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final swatch = ReaderAnnotationHandler.parseAnnotationColor(
      widget.colorHex,
    );
    final dur = MotionToken.reduced(context, MotionToken.fast);
    final scale =
        _pressed
            ? 0.90
            : _hovered
            ? 1.12
            : widget.selected
            ? 1.06
            : 1.0;
    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.colorHex,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit:
            (_) => setState(() {
              _hovered = false;
              _pressed = false;
            }),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: scale,
            duration: dur,
            curve: MotionToken.curve,
            child: AnimatedContainer(
              duration: dur,
              curve: MotionToken.curve,
              width: 22,
              height: 22,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color:
                      widget.selected
                          ? widget.colors.onSurface
                          : _hovered
                          ? widget.colors.onSurfaceVariant.withValues(
                            alpha: 0.45,
                          )
                          : Colors.transparent,
                  width: 1.5,
                ),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: swatch,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 书卷空态：以微缩纸页划句 / 书签丝带排版剪影替代冰冷圆圈图标。
class _MarginaliaEmptyState extends StatelessWidget {
  const _MarginaliaEmptyState({
    required this.isBookmark,
    required this.title,
    required this.subtitle,
    required this.colors,
    super.key,
  });

  final bool isBookmark;
  final String title;
  final String subtitle;
  final ReaderPanelColors colors;

  @override
  Widget build(BuildContext context) {
    final highlightSwatch = ReaderAnnotationHandler.parseAnnotationColor(
      ReaderHighlightPalette.defaultColor,
    );
    final lineInk = colors.onSurface.withValues(alpha: 0.11);
    final faintLineInk = colors.onSurface.withValues(alpha: 0.07);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 微缩纸页剪影：直觉传达「书页划线」或「折角书签」语义。
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 120,
                  height: 82,
                  padding: const EdgeInsets.fromLTRB(14, 15, 14, 12),
                  decoration: BoxDecoration(
                    color: colors.cardSurface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: colors.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 58,
                        height: 4,
                        decoration: BoxDecoration(
                          color: lineInk,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 9),
                      if (isBookmark)
                        Container(
                          width: 86,
                          height: 4,
                          decoration: BoxDecoration(
                            color: lineInk,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        )
                      else
                        Container(
                          width: 82,
                          height: 8,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 3,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: highlightSwatch.withValues(
                              alpha: colors.isDark ? 0.30 : 0.45,
                            ),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              color: colors.onSurface.withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      const SizedBox(height: 9),
                      Container(
                        width: 74,
                        height: 4,
                        decoration: BoxDecoration(
                          color: faintLineInk,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const Spacer(),
                      if (!isBookmark)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final hex
                                in ReaderHighlightPalette.colors) ...[
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color:
                                      ReaderAnnotationHandler.parseAnnotationColor(
                                        hex,
                                      ).withValues(alpha: 0.85),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 5),
                            ],
                          ],
                        )
                      else
                        Container(
                          width: 44,
                          height: 4,
                          decoration: BoxDecoration(
                            color: faintLineInk,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                    ],
                  ),
                ),
                if (isBookmark)
                  Positioned(
                    top: -2,
                    right: 16,
                    child: Icon(
                      Icons.bookmark_rounded,
                      size: 22,
                      color: colors.accent,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.onSurface,
                fontSize: AppTypography.bodyLarge,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.onSurfaceVariant,
                fontSize: AppTypography.bodySmall,
                height: 1.55,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 出版旁注单条：无嵌套盒、无左彩条，衬线荧光摘录 + 无衬线读者想法。
class _MarginaliaEntry extends StatefulWidget {
  const _MarginaliaEntry({
    required this.annotation,
    required this.colors,
    required this.dateLabel,
    this.chapterTitle,
    this.onDelete,
    this.onEdit,
    this.onSelect,
  });

  final ReaderAnnotation annotation;
  final ReaderPanelColors colors;
  final String? chapterTitle;
  final String dateLabel;
  final ValueChanged<ReaderAnnotation>? onDelete;
  final ValueChanged<ReaderAnnotation>? onEdit;
  final ValueChanged<ReaderAnnotation>? onSelect;

  @override
  State<_MarginaliaEntry> createState() => _MarginaliaEntryState();
}

class _MarginaliaEntryState extends State<_MarginaliaEntry> {
  bool _hovered = false;

  bool get _hasNote => widget.annotation.note?.trim().isNotEmpty == true;
  bool get _hasHighlight =>
      widget.annotation.highlightText?.trim().isNotEmpty == true;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = widget.colors;
    final highlightColor = ReaderAnnotationHandler.parseAnnotationColor(
      widget.annotation.color,
    );
    final hasChapter =
        widget.chapterTitle != null && widget.chapterTitle!.isNotEmpty;
    final metaParts = <String>[
      if (hasChapter) widget.chapterTitle!,
      if (widget.dateLabel.isNotEmpty) widget.dateLabel,
    ];

    return MouseRegion(
      cursor:
          widget.onSelect == null
              ? SystemMouseCursors.basic
              : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap:
              widget.onSelect == null
                  ? null
                  : () => widget.onSelect!(widget.annotation),
          borderRadius: BorderRadius.circular(10),
          child: AnimatedContainer(
            duration: MotionToken.reduced(context, MotionToken.fast),
            curve: MotionToken.curve,
            padding: const EdgeInsets.fromLTRB(10, 12, 6, 13),
            decoration: BoxDecoration(
              color: _hovered ? colors.hoverFill : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 顶部元信息行：色点 + 章节/日期 + 克制操作按钮。
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: highlightColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child:
                          metaParts.isNotEmpty
                              ? Text(
                                metaParts.join(' · '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: colors.faint,
                                  fontSize: AppTypography.labelMicro,
                                  fontWeight: FontWeight.w500,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              )
                              : const SizedBox.shrink(),
                    ),
                    if (widget.onEdit != null)
                      _EntryActionButton(
                        icon: Icons.edit_outlined,
                        tooltip: l10n.readerEditAnnotation,
                        colors: colors,
                        emphasized: _hovered,
                        onTap: () => widget.onEdit!(widget.annotation),
                      ),
                    if (widget.onDelete != null)
                      _EntryActionButton(
                        icon: Icons.delete_outline_rounded,
                        tooltip: l10n.readerDeleteAnnotation,
                        colors: colors,
                        emphasized: _hovered,
                        onTap: () => widget.onDelete!(widget.annotation),
                      ),
                  ],
                ),
                // 原书声音：衬线体 + 统一行盒荧光柔光带（零嵌套盒、零左彩条、零字符高低锯齿）。
                if (_hasHighlight) ...[
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.only(left: 16, right: 6),
                    child: () {
                      final excerpt = widget.annotation.highlightText!;
                      final excerptStyle = TextStyle(
                        fontFamily: AppTypography.serifFamily,
                        fontFamilyFallback: AppTypography.serifFamilyFallback,
                        color: colors.onSurface,
                        fontSize: AppTypography.bodyMedium,
                        height: 1.72,
                        leadingDistribution: TextLeadingDistribution.even,
                      );
                      final span = TextSpan(text: excerpt, style: excerptStyle);
                      return ClipRect(
                        child: ReaderInlineHighlightLayer(
                          fontSize: AppTypography.bodyMedium,
                          isDark: colors.isDark,
                          highlightRanges: [
                            ReaderHighlightSpanRange(
                              start: 0,
                              end: excerpt.length,
                              color: highlightColor,
                              style: widget.annotation.annotationStyle,
                            ),
                          ],
                          child: Text.rich(
                            span,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            strutStyle: StrutStyle(
                              fontFamily: AppTypography.serifFamily,
                              fontFamilyFallback:
                                  AppTypography.serifFamilyFallback,
                              fontSize: AppTypography.bodyMedium,
                              height: 1.72,
                              leadingDistribution: TextLeadingDistribution.even,
                              forceStrutHeight: true,
                            ),
                          ),
                        ),
                      );
                    }(),
                  ),
                ],
                // 读者声音：清晰无衬线体紧随其下，形成书语与批语的声部对比。
                if (_hasNote) ...[
                  SizedBox(height: _hasHighlight ? 9 : 5),
                  Padding(
                    padding: const EdgeInsets.only(left: 16, right: 6),
                    child: Text(
                      widget.annotation.note!,
                      style: TextStyle(
                        color: colors.onSurface,
                        fontSize: AppTypography.bodyLarge,
                        height: 1.55,
                      ),
                    ),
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

class _EntryActionButton extends StatefulWidget {
  const _EntryActionButton({
    required this.icon,
    required this.tooltip,
    required this.colors,
    required this.emphasized,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final ReaderPanelColors colors;
  final bool emphasized;
  final VoidCallback onTap;

  @override
  State<_EntryActionButton> createState() => _EntryActionButtonState();
}

class _EntryActionButtonState extends State<_EntryActionButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(7),
          child: AnimatedContainer(
            duration: MotionToken.reduced(context, MotionToken.fast),
            width: _kActionTargetSize,
            height: _kActionTargetSize,
            decoration: BoxDecoration(
              color: _hovered ? widget.colors.hoverFill : Colors.transparent,
              borderRadius: BorderRadius.circular(7),
            ),
            child: Icon(
              widget.icon,
              size: 15,
              color:
                  _hovered
                      ? widget.colors.onSurface
                      : widget.emphasized
                      ? widget.colors.onSurfaceVariant
                      : widget.colors.faint,
            ),
          ),
        ),
      ),
    );
  }
}

/// 轻盈发丝线书签行，与目录列表同源克制。
class _MarginaliaBookmarkRow extends StatefulWidget {
  const _MarginaliaBookmarkRow({
    required this.title,
    required this.percentLabel,
    required this.colors,
    this.onTap,
    this.onDelete,
  });

  final String title;
  final String percentLabel;
  final ReaderPanelColors colors;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  @override
  State<_MarginaliaBookmarkRow> createState() => _MarginaliaBookmarkRowState();
}

class _MarginaliaBookmarkRowState extends State<_MarginaliaBookmarkRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    return MouseRegion(
      cursor:
          widget.onTap == null
              ? SystemMouseCursors.basic
              : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: MotionToken.reduced(context, MotionToken.fast),
            padding: const EdgeInsets.fromLTRB(10, 11, 6, 11),
            decoration: BoxDecoration(
              color: _hovered ? colors.hoverFill : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(Icons.bookmark_rounded, size: 15, color: colors.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.onSurface,
                      fontSize: AppTypography.bodyMedium,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  widget.percentLabel,
                  style: TextStyle(
                    color: colors.faint,
                    fontSize: AppTypography.labelMicro,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (widget.onDelete != null) ...[
                  const SizedBox(width: 4),
                  _EntryActionButton(
                    icon: Icons.close_rounded,
                    tooltip:
                        MaterialLocalizations.of(context).deleteButtonTooltip,
                    colors: colors,
                    emphasized: _hovered,
                    onTap: widget.onDelete!,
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
