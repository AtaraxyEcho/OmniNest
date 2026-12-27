import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/features/reader/domain/reader_chapter_hierarchy.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/reader_l10n_helpers.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_reading_palette.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';

// 移动端稿子 `.chapter-*` 的签名密度，保持不变。
const double _rowMinHeight = 65;
const double _rowVerticalPadding = 8;
const double _rowHorizontalPadding = 4;
const double _rowGap = 12;
const double _listHorizontalPadding = 20;
const double _numberWidth = 27;
const double _titleFontSize = AppTypography.bodySmall;
const double _subLabelFontSize = AppTypography.labelNano;
const double _subLabelTopGap = 4;
const double _pillMinHeight = 24;
const double _summaryFontSize = AppTypography.labelMicro;
const double _summaryTextGap = 14;
const double _summaryListGap = 8;

/// 卷/节层级的缩进。
const double _levelIndent = 24;

/// 章节列表：桌面悬浮检视态采用柔和圆角导航条目与顶部进度摘要；
/// 移动端继续保持 `.chapter-summary` + `.chapter-list` 签名密度。
class ChapterPanel extends StatefulWidget {
  const ChapterPanel({
    required this.chapters,
    required this.currentChapterId,
    required this.settings,
    required this.onChapterTap,
    super.key,
  });

  final List<ReaderChapter> chapters;
  final String currentChapterId;
  final ReaderViewSettings settings;
  final ValueChanged<String> onChapterTap;

  @override
  State<ChapterPanel> createState() => ChapterPanelState();
}

class ChapterPanelState extends State<ChapterPanel> {
  final Set<String> _collapsed = {};
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _filterController = TextEditingController();
  String _filterQuery = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final idx = widget.chapters.indexWhere(
        (c) => c.id == widget.currentChapterId,
      );
      if (idx > 2) {
        final offset = (idx * 48.0).clamp(
          0.0,
          _scrollController.position.maxScrollExtent,
        );
        _scrollController.jumpTo(offset);
      }
    });
  }

  @override
  void dispose() {
    _filterController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  bool _hasChildren(ReaderChapter chapter) {
    return ReaderChapterHierarchy.hasChildren(widget.chapters, chapter);
  }

  void _toggle(String id) {
    setState(() {
      if (_collapsed.contains(id)) {
        _collapsed.remove(id);
      } else {
        _collapsed.add(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = ReaderPanelColors.resolve(context, widget.settings.palette);
    final rawVisible = ReaderChapterHierarchy.visibleChapters(
      widget.chapters,
      _collapsed,
    );
    final trimmed = _filterQuery.trim().toLowerCase();
    final visible =
        trimmed.isEmpty
            ? rawVisible
            : rawVisible
                .where((c) => c.title.toLowerCase().contains(trimmed))
                .toList();
    final currentIndex = widget.chapters.indexWhere(
      (chapter) => chapter.id == widget.currentChapterId,
    );

    if (colors.isDesktopPanel) {
      return _buildDesktopBody(context, visible, currentIndex, colors);
    }

    return Column(
      children: [
        if (widget.chapters.length > 12)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: _buildFilterField(context, colors),
          ),
        _buildMobileSummary(context, currentIndex, colors),
        Expanded(child: _buildMobileChapterList(visible, colors)),
      ],
    );
  }

  Widget _buildDesktopBody(
    BuildContext context,
    List<ReaderChapter> visible,
    int currentIndex,
    ReaderPanelColors colors,
  ) {
    final l10n = AppLocalizations.of(context);
    final total = widget.chapters.length;
    final progress =
        total > 0 && currentIndex >= 0
            ? ((currentIndex + 1) / total).clamp(0.0, 1.0)
            : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 摘要区与顶栏分隔线保持充裕呼吸间距，并附带阅读位置进度条。
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.readerTotalChapters('$total'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: AppTypography.bodySmall,
                        fontWeight: FontWeight.w500,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  if (currentIndex >= 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: colors.cardSurface,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: colors.line),
                      ),
                      child: Text(
                        l10n.readerChapterPosition(currentIndex + 1, total),
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          fontSize: AppTypography.labelMicro,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: Container(
                  height: 3,
                  color: colors.controlFill,
                  alignment: Alignment.centerLeft,
                  child: AnimatedFractionallySizedBox(
                    duration: MotionToken.reduced(context, MotionToken.fast),
                    curve: MotionToken.curve,
                    widthFactor: progress,
                    child: ColoredBox(
                      color: colors.accent,
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
              if (widget.chapters.length > 12) ...[
                const SizedBox(height: 12),
                _buildFilterField(context, colors),
              ],
            ],
          ),
        ),
        Divider(height: 1, thickness: 1, color: colors.line),
        Expanded(
          child:
              visible.isEmpty
                  ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        l10n.desktopBookChaptersNoMatches,
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          fontSize: AppTypography.bodyMedium,
                        ),
                      ),
                    ),
                  )
                  : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 16),
                    itemCount: visible.length,
                    itemBuilder: (_, index) {
                      final chapter = visible[index];
                      final isCurrent = chapter.id == widget.currentChapterId;
                      final isParent = _hasChildren(chapter);
                      final isExpanded = !_collapsed.contains(chapter.id);
                      final topOrdinal = _topLevelOrdinal(visible, index);

                      return _DesktopChapterRow(
                        chapter: chapter,
                        ordinalLabel:
                            chapter.level == 0
                                ? '$topOrdinal'.padLeft(2, '0')
                                : null,
                        subLabel:
                            chapter.level > 0
                                ? readerChapterLabelText(
                                  l10n,
                                  chapter.chapterNumber,
                                )
                                : null,
                        isCurrent: isCurrent,
                        isParent: isParent,
                        isExpanded: isExpanded,
                        colors: colors,
                        nowReadingLabel: l10n.readerNowReading,
                        toggleTooltip:
                            isExpanded
                                ? l10n.readerCollapse
                                : l10n.readerExpand,
                        onTap: () => widget.onChapterTap(chapter.id),
                        onToggleExpand: () => _toggle(chapter.id),
                      );
                    },
                  ),
        ),
      ],
    );
  }

  /// 仅对顶级章节连续编号，避免子章节打乱 01 / 02 / 03 序号。
  int _topLevelOrdinal(List<ReaderChapter> visible, int index) {
    var count = 0;
    for (var i = 0; i <= index; i++) {
      if (visible[i].level == 0) {
        count++;
      }
    }
    return count;
  }

  Widget _buildFilterField(BuildContext context, ReaderPanelColors colors) {
    return TextField(
      controller: _filterController,
      style: TextStyle(
        color: colors.onSurface,
        fontSize: AppTypography.bodyMedium,
      ),
      cursorColor: colors.accent,
      decoration: InputDecoration(
        hintText: AppLocalizations.of(context).readerFilterChaptersHint,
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
            _filterQuery.isEmpty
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
                    _filterController.clear();
                    setState(() => _filterQuery = '');
                  },
                ),
        isDense: true,
        filled: true,
        fillColor: colors.controlFill,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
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
      onChanged: (v) => setState(() => _filterQuery = v),
    );
  }

  /// 移动端 `.chapter-summary`：左右两段弱化信息，底下压一条发丝线。
  Widget _buildMobileSummary(
    BuildContext context,
    int currentIndex,
    ReaderPanelColors colors,
  ) {
    final l10n = AppLocalizations.of(context);
    final summaryStyle = TextStyle(
      color: colors.onSurfaceVariant,
      fontSize: _summaryFontSize,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, _summaryListGap),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: _summaryTextGap),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.readerTotalChapters('${widget.chapters.length}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: summaryStyle,
                  ),
                ),
                if (currentIndex >= 0)
                  Text(
                    l10n.readerChapterPosition(
                      currentIndex + 1,
                      widget.chapters.length,
                    ),
                    style: summaryStyle,
                  ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: colors.line),
        ],
      ),
    );
  }

  Widget _buildMobileChapterList(
    List<ReaderChapter> visible,
    ReaderPanelColors colors,
  ) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return ListView.builder(
      controller: _scrollController,
      padding: EdgeInsets.fromLTRB(
        _listHorizontalPadding,
        0,
        _listHorizontalPadding,
        bottomInset + 8,
      ),
      itemCount: visible.length,
      itemBuilder: (_, index) {
        final chapter = visible[index];
        final isCurrent = chapter.id == widget.currentChapterId;
        final isParent = _hasChildren(chapter);
        final isExpanded = !_collapsed.contains(chapter.id);
        final indent = chapter.level * _levelIndent;
        final rowColor = isCurrent ? colors.accent : colors.onSurface;

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => widget.onChapterTap(chapter.id),
            child: Padding(
              padding: EdgeInsets.only(left: indent),
              child: Container(
                constraints: const BoxConstraints(minHeight: _rowMinHeight),
                padding: const EdgeInsets.symmetric(
                  horizontal: _rowHorizontalPadding,
                  vertical: _rowVerticalPadding,
                ),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: colors.line)),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: _numberWidth,
                      child:
                          chapter.level > 0
                              ? Icon(Icons.circle, color: colors.faint, size: 5)
                              : Text(
                                '${index + 1}'.padLeft(2, '0'),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: AppTypography.serifFamily,
                                  fontFamilyFallback:
                                      AppTypography.serifFamilyFallback,
                                  fontSize: AppTypography.titleSmall,
                                  color:
                                      isCurrent ? colors.accent : colors.faint,
                                ),
                              ),
                    ),
                    const SizedBox(width: _rowGap),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            chapter.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: rowColor,
                              fontSize: _titleFontSize,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (chapter.level > 0)
                            Padding(
                              padding: const EdgeInsets.only(
                                top: _subLabelTopGap,
                              ),
                              child: Text(
                                readerChapterLabelText(
                                  AppLocalizations.of(context),
                                  chapter.chapterNumber,
                                ),
                                style: TextStyle(
                                  color: colors.onSurfaceVariant,
                                  fontSize: _subLabelFontSize,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (isCurrent) ...[
                      const SizedBox(width: _rowGap),
                      _buildMobileReadingPill(context, colors),
                    ],
                    if (isParent)
                      IconButton(
                        onPressed: () => _toggle(chapter.id),
                        tooltip:
                            isExpanded
                                ? AppLocalizations.of(context).readerCollapse
                                : AppLocalizations.of(context).readerExpand,
                        visualDensity: VisualDensity.compact,
                        icon: AnimatedRotation(
                          turns: isExpanded ? 0.25 : 0,
                          duration: MotionToken.reduced(
                            context,
                            MotionToken.pageSwitch,
                          ),
                          child: Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildMobileReadingPill(
    BuildContext context,
    ReaderPanelColors colors,
  ) {
    return Container(
      constraints: const BoxConstraints(minHeight: _pillMinHeight),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: colors.accentSoft,
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: Alignment.center,
      child: Text(
        AppLocalizations.of(context).readerNowReading,
        style: TextStyle(
          color: colors.accent,
          fontSize: AppTypography.labelFloor,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _DesktopChapterRow extends StatefulWidget {
  const _DesktopChapterRow({
    required this.chapter,
    required this.ordinalLabel,
    required this.subLabel,
    required this.isCurrent,
    required this.isParent,
    required this.isExpanded,
    required this.colors,
    required this.nowReadingLabel,
    required this.toggleTooltip,
    required this.onTap,
    required this.onToggleExpand,
  });

  final ReaderChapter chapter;
  final String? ordinalLabel;
  final String? subLabel;
  final bool isCurrent;
  final bool isParent;
  final bool isExpanded;
  final ReaderPanelColors colors;
  final String nowReadingLabel;
  final String toggleTooltip;
  final VoidCallback onTap;
  final VoidCallback onToggleExpand;

  @override
  State<_DesktopChapterRow> createState() => _DesktopChapterRowState();
}

class _DesktopChapterRowState extends State<_DesktopChapterRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final isSubChapter = widget.chapter.level > 0;
    final bg =
        widget.isCurrent
            ? colors.accentSoft
            : _hovered
            ? colors.hoverFill
            : Colors.transparent;
    final titleColor = widget.isCurrent ? colors.accent : colors.onSurface;
    final leftIndent =
        isSubChapter ? (widget.chapter.level - 1) * 14.0 + 18.0 : 0.0;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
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
            constraints: BoxConstraints(minHeight: isSubChapter ? 40 : 44),
            padding: EdgeInsets.fromLTRB(
              10 + leftIndent,
              isSubChapter ? 7 : 9,
              widget.isParent ? 6 : 12,
              isSubChapter ? 7 : 9,
            ),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                if (isSubChapter) ...[
                  Container(
                    width: 2,
                    height: widget.subLabel != null ? 24 : 14,
                    decoration: BoxDecoration(
                      color:
                          widget.isCurrent
                              ? colors.accent
                              : colors.onSurface.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 12),
                ] else if (widget.ordinalLabel != null) ...[
                  SizedBox(
                    width: 24,
                    child: Text(
                      widget.ordinalLabel!,
                      style: TextStyle(
                        color: widget.isCurrent ? colors.accent : colors.faint,
                        fontSize: AppTypography.bodySmall,
                        fontWeight:
                            widget.isCurrent
                                ? FontWeight.w600
                                : FontWeight.w500,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.chapter.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: titleColor,
                          fontSize:
                              isSubChapter
                                  ? AppTypography.bodyMedium
                                  : AppTypography.bodyLarge,
                          fontWeight:
                              widget.isCurrent
                                  ? FontWeight.w600
                                  : isSubChapter
                                  ? FontWeight.w400
                                  : FontWeight.w500,
                          height: 1.3,
                        ),
                      ),
                      if (widget.subLabel != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          widget.subLabel!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.faint,
                            fontSize: AppTypography.labelMicro,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (widget.isCurrent) ...[
                  const SizedBox(width: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: colors.accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        widget.nowReadingLabel,
                        style: TextStyle(
                          color: colors.accent,
                          fontSize: AppTypography.labelMicro,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
                if (widget.isParent) ...[
                  const SizedBox(width: 4),
                  Tooltip(
                    message: widget.toggleTooltip,
                    child: InkWell(
                      onTap: widget.onToggleExpand,
                      borderRadius: BorderRadius.circular(7),
                      child: SizedBox(
                        width: 28,
                        height: 28,
                        child: Center(
                          child: AnimatedRotation(
                            turns: widget.isExpanded ? 0.25 : 0,
                            duration: MotionToken.reduced(
                              context,
                              MotionToken.fast,
                            ),
                            child: Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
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
