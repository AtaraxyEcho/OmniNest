import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_annotation_handler.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_reading_palette.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';

/// 批注卡片操作按钮边长，兼顾触控下限与桌面紧凑密度。
const double _kActionTargetSize = 32;

/// 阅读批注与书签列表：由阅读器悬浮检视抽屉或自适应底部抽屉承载。
///
/// 支持在「批注 / 书签」间平滑切换、按关键词检索批注，以及在「本章 / 全书」间切换范围。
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

  /// 点按卡片时回调：跳转到批注所在章节与偏移。
  final ValueChanged<ReaderAnnotation>? onSelect;
  final List<ReaderBookmark> bookmarks;
  final ValueChanged<ReaderBookmark>? onSelectBookmark;
  final ValueChanged<ReaderBookmark>? onDeleteBookmark;

  /// 加入/取消当前页书签。
  final VoidCallback? onAddBookmark;
  final bool isBookmarked;

  @override
  State<ReaderAnnotationPanel> createState() => _ReaderAnnotationPanelState();
}

class _ReaderAnnotationPanelState extends State<ReaderAnnotationPanel> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _showAllChapters = false;
  bool _showBookmarksTab = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<ReaderAnnotation> get _filteredAnnotations {
    final source =
        _showAllChapters ? widget.allAnnotations : widget.annotations;
    final trimmed = _searchQuery.trim();
    if (trimmed.isEmpty) {
      return source;
    }
    final query = trimmed.toLowerCase();
    return source.where((a) {
      final highlight = a.highlightText?.toLowerCase() ?? '';
      final note = a.note?.toLowerCase() ?? '';
      return highlight.contains(query) || note.contains(query);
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = ReaderPanelColors.resolve(context, widget.settings.palette);

    return Column(
      mainAxisSize: MainAxisSize.max,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: _SlidingPanelTabs(
            selectedIndex: _showBookmarksTab ? 1 : 0,
            colors: colors,
            tabs: [
              (l10n.readerAnnotations, widget.allAnnotations.length),
              (l10n.readerDetailBookmarks, widget.bookmarks.length),
            ],
            onChanged: (index) {
              setState(() => _showBookmarksTab = index == 1);
            },
          ),
        ),
        if (_showBookmarksTab)
          Expanded(child: _buildBookmarksList(l10n, colors))
        else ...[
          _buildSearchBar(l10n, colors),
          _buildScopeToolbar(l10n, colors),
          Expanded(child: _buildBody(l10n, colors)),
        ],
      ],
    );
  }

  Widget _buildSearchBar(AppLocalizations l10n, ReaderPanelColors colors) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: TextField(
        controller: _searchController,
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
            fontSize: AppTypography.bodyMedium,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            size: 17,
            color: colors.onSurfaceVariant,
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 36,
            minHeight: 36,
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
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          filled: true,
          fillColor: colors.controlFill,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: colors.line),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: colors.line),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(
              color: colors.accent.withValues(alpha: 0.65),
              width: 1.2,
            ),
          ),
        ),
      ),
    );
  }

  /// 「本章 / 全书」轻量范围切换 + 非零计数显示（空态时避免与下方空态重复文案）。
  Widget _buildScopeToolbar(AppLocalizations l10n, ReaderPanelColors colors) {
    final filtered = _filteredAnnotations;
    final showCount = filtered.isNotEmpty || _searchQuery.trim().isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          _ScopeChipPill(
            label: l10n.readerThisChapter,
            count: widget.annotations.length,
            selected: !_showAllChapters,
            colors: colors,
            onTap: () => setState(() => _showAllChapters = false),
          ),
          _ScopeChipPill(
            label: l10n.readerAllChapters,
            count: widget.allAnnotations.length,
            selected: _showAllChapters,
            colors: colors,
            onTap: () => setState(() => _showAllChapters = true),
          ),
          if (showCount)
            Text(
              l10n.readerAnnotationCount(filtered.length),
              style: TextStyle(
                color: colors.faint,
                fontSize: AppTypography.labelMicro,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBody(AppLocalizations l10n, ReaderPanelColors colors) {
    final filtered = _filteredAnnotations;
    if (filtered.isEmpty) {
      return _PanelEmptyState(
        icon: Icons.edit_note_rounded,
        title: l10n.readerNoAnnotations,
        subtitle:
            _searchQuery.trim().isEmpty
                ? l10n.readerAnnotationsEmptyHint
                : l10n.readerNoSearchResults,
        colors: colors,
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 20),
      itemCount: filtered.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final annotation = filtered[index];
        final chapterName =
            _showAllChapters ? _chapterTitle(annotation.chapterId) : '';
        return _AnnotationCard(
          annotation: annotation,
          colors: colors,
          chapterTitle: chapterName,
          onDelete: widget.onDelete,
          onEdit: widget.onEdit,
          onSelect: widget.onSelect,
        );
      },
    );
  }

  Widget _buildBookmarksList(AppLocalizations l10n, ReaderPanelColors colors) {
    final addAction =
        widget.onAddBookmark == null
            ? const SizedBox.shrink()
            : Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: _BookmarkToggleAction(
                isBookmarked: widget.isBookmarked,
                label:
                    widget.isBookmarked
                        ? l10n.readerRemoveBookmark
                        : l10n.readerAddBookmark,
                colors: colors,
                onTap: widget.onAddBookmark!,
              ),
            );

    if (widget.bookmarks.isEmpty) {
      return Column(
        children: [
          addAction,
          Expanded(
            child: _PanelEmptyState(
              icon: Icons.bookmark_border_rounded,
              title: l10n.readerNoBookmarks,
              subtitle: l10n.readerBookmarksEmptyHint,
              colors: colors,
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        addAction,
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            itemCount: widget.bookmarks.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final bm = widget.bookmarks[index];
              final title = _chapterTitle(bm.chapterId);
              final pct = (bm.progressPercent * 100).round();
              return _BookmarkRowCard(
                title:
                    title.isNotEmpty
                        ? title
                        : l10n.readerBookmarkFallback(index + 1),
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
          ),
        ),
      ],
    );
  }
}

/// 顶部平滑滑块分段页签（批注 / 书签），带内联数字胶囊。
class _SlidingPanelTabs extends StatelessWidget {
  const _SlidingPanelTabs({
    required this.selectedIndex,
    required this.tabs,
    required this.colors,
    required this.onChanged,
  });

  final int selectedIndex;
  final List<(String, int)> tabs;
  final ReaderPanelColors colors;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final dur = MotionToken.reduced(context, MotionToken.pageSwitch);
    return Container(
      height: 38,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.controlFill,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: colors.line),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tabWidth = constraints.maxWidth / tabs.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: dur,
                curve: MotionToken.opticalGlideCurve,
                left: selectedIndex * tabWidth,
                top: 0,
                bottom: 0,
                width: tabWidth,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.controlActiveFill,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: colors.line),
                    boxShadow:
                        colors.isDark
                            ? null
                            : [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.05),
                                blurRadius: 4,
                                offset: const Offset(0, 1),
                              ),
                            ],
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < tabs.length; i++)
                    Expanded(
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onChanged(i),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Center(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      tabs[i].$1,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color:
                                            i == selectedIndex
                                                ? colors.onSurface
                                                : colors.onSurfaceVariant,
                                        fontSize: AppTypography.bodyMedium,
                                        fontWeight:
                                            i == selectedIndex
                                                ? FontWeight.w600
                                                : FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  AnimatedContainer(
                                    duration: dur,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          i == selectedIndex
                                              ? colors.accentSoft
                                              : colors.onSurface.withValues(
                                                alpha: 0.06,
                                              ),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      '${tabs[i].$2}',
                                      style: TextStyle(
                                        color:
                                            i == selectedIndex
                                                ? colors.accent
                                                : colors.faint,
                                        fontSize: AppTypography.labelMicro,
                                        fontWeight: FontWeight.w600,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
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
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ScopeChipPill extends StatefulWidget {
  const _ScopeChipPill({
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
  State<_ScopeChipPill> createState() => _ScopeChipPillState();
}

class _ScopeChipPillState extends State<_ScopeChipPill> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final bg =
        widget.selected
            ? widget.colors.accentSoft
            : _hovered
            ? widget.colors.hoverFill
            : Colors.transparent;
    final fg =
        widget.selected ? widget.colors.accent : widget.colors.onSurfaceVariant;

    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.label,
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
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color:
                    widget.selected
                        ? widget.colors.accent.withValues(alpha: 0.28)
                        : widget.colors.line,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.label,
                  style: TextStyle(
                    color: fg,
                    fontSize: AppTypography.bodySmall,
                    fontWeight:
                        widget.selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
                if (widget.count > 0) ...[
                  const SizedBox(width: 4),
                  Text(
                    '${widget.count}',
                    style: TextStyle(
                      color:
                          widget.selected
                              ? widget.colors.accent
                              : widget.colors.faint,
                      fontSize: AppTypography.labelMicro,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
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

class _PanelEmptyState extends StatelessWidget {
  const _PanelEmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.colors,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final ReaderPanelColors colors;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 44),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: colors.cardSurface,
              shape: BoxShape.circle,
              border: Border.all(color: colors.line),
            ),
            child: Icon(icon, size: 22, color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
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
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

/// 单条批注卡片：柔和分区底 + 高亮色胶囊引文 + 笔记正文 + 紧凑操作按钮。
class _AnnotationCard extends StatefulWidget {
  const _AnnotationCard({
    required this.annotation,
    required this.colors,
    this.chapterTitle,
    this.onDelete,
    this.onEdit,
    this.onSelect,
  });

  final ReaderAnnotation annotation;
  final ReaderPanelColors colors;
  final String? chapterTitle;
  final ValueChanged<ReaderAnnotation>? onDelete;
  final ValueChanged<ReaderAnnotation>? onEdit;
  final ValueChanged<ReaderAnnotation>? onSelect;

  @override
  State<_AnnotationCard> createState() => _AnnotationCardState();
}

class _AnnotationCardState extends State<_AnnotationCard> {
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
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: MotionToken.reduced(context, MotionToken.fast),
            curve: MotionToken.curve,
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            decoration: BoxDecoration(
              color: colors.cardSurface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color:
                    _hovered
                        ? colors.accent.withValues(alpha: 0.35)
                        : colors.line,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                          hasChapter
                              ? Text(
                                widget.chapterTitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: colors.onSurfaceVariant,
                                  fontSize: AppTypography.bodySmall,
                                  fontWeight: FontWeight.w500,
                                ),
                              )
                              : const SizedBox.shrink(),
                    ),
                    if (widget.onEdit != null)
                      _CardActionButton(
                        icon: Icons.edit_outlined,
                        tooltip: l10n.readerEditAnnotation,
                        colors: colors,
                        emphasized: _hovered,
                        onTap: () => widget.onEdit!(widget.annotation),
                      ),
                    if (widget.onDelete != null)
                      _CardActionButton(
                        icon: Icons.delete_outline_rounded,
                        tooltip: l10n.readerDeleteAnnotation,
                        colors: colors,
                        emphasized: _hovered,
                        onTap: () => widget.onDelete!(widget.annotation),
                      ),
                  ],
                ),
                if (_hasHighlight) ...[
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: highlightColor.withValues(
                          alpha: colors.isDark ? 0.14 : 0.18,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              width: 2.5,
                              decoration: BoxDecoration(
                                color: highlightColor.withValues(alpha: 0.85),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                widget.annotation.highlightText!,
                                maxLines: 4,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: colors.onSurface,
                                  fontSize: AppTypography.bodyMedium,
                                  height: 1.55,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
                if (_hasNote) ...[
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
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

class _CardActionButton extends StatefulWidget {
  const _CardActionButton({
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
  State<_CardActionButton> createState() => _CardActionButtonState();
}

class _CardActionButtonState extends State<_CardActionButton> {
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
              size: 16,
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

class _BookmarkToggleAction extends StatefulWidget {
  const _BookmarkToggleAction({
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
  State<_BookmarkToggleAction> createState() => _BookmarkToggleActionState();
}

class _BookmarkToggleActionState extends State<_BookmarkToggleAction> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: MotionToken.reduced(context, MotionToken.fast),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color:
                  widget.isBookmarked
                      ? colors.accentSoft
                      : _hovered
                      ? colors.hoverFill
                      : colors.cardSurface,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color:
                    widget.isBookmarked
                        ? colors.accent.withValues(alpha: 0.35)
                        : colors.line,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  widget.isBookmarked
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_add_outlined,
                  size: 17,
                  color: colors.accent,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.label,
                    style: TextStyle(
                      color:
                          widget.isBookmarked
                              ? colors.accent
                              : colors.onSurface,
                      fontSize: AppTypography.bodyMedium,
                      fontWeight: FontWeight.w600,
                    ),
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

class _BookmarkRowCard extends StatefulWidget {
  const _BookmarkRowCard({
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
  State<_BookmarkRowCard> createState() => _BookmarkRowCardState();
}

class _BookmarkRowCardState extends State<_BookmarkRowCard> {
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
          borderRadius: BorderRadius.circular(11),
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: MotionToken.reduced(context, MotionToken.fast),
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            decoration: BoxDecoration(
              color: colors.cardSurface,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color:
                    _hovered
                        ? colors.accent.withValues(alpha: 0.35)
                        : colors.line,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: colors.accentSoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.bookmark_rounded,
                    size: 15,
                    color: colors.accent,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.onSurface,
                          fontSize: AppTypography.bodyMedium,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.percentLabel,
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          fontSize: AppTypography.labelMicro,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.onDelete != null)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    splashRadius: 15,
                    icon: Icon(
                      Icons.close_rounded,
                      size: 16,
                      color: _hovered ? colors.onSurfaceVariant : colors.faint,
                    ),
                    onPressed: widget.onDelete,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
