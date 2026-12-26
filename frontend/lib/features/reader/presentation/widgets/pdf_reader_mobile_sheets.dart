part of 'pdf_reader_mobile_chrome.dart';

class _PdfOutlineEntry {
  const _PdfOutlineEntry(this.node, this.depth);

  final PdfOutlineNode node;
  final int depth;
}

class _PdfMobileOutlineSheet extends StatelessWidget {
  const _PdfMobileOutlineSheet({
    required this.title,
    required this.nodes,
    required this.currentPage,
    required this.settings,
    required this.onSelectNode,
  });

  final String title;
  final List<PdfOutlineNode> nodes;
  final int currentPage;
  final ReaderViewSettings settings;
  final ValueChanged<PdfOutlineNode> onSelectNode;

  List<_PdfOutlineEntry> _flatten(List<PdfOutlineNode> list, int depth) {
    final result = <_PdfOutlineEntry>[];
    for (final node in list) {
      result.add(_PdfOutlineEntry(node, depth));
      if (node.children.isNotEmpty) {
        result.addAll(_flatten(node.children, depth + 1));
      }
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = ReaderPanelColors.resolve(context, settings.palette);
    final entries = _flatten(nodes, 0);
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.65,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SheetHeader(title: title, colors: colors),
          Divider(height: 1, color: colors.line),
          Expanded(
            child:
                entries.isEmpty
                    ? Center(
                      child: Text(
                        l10n.readerPdfNoOutline,
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          fontSize: AppTypography.bodyMedium,
                        ),
                      ),
                    )
                    : ListView.separated(
                      itemCount: entries.length,
                      separatorBuilder:
                          (_, _) => Divider(
                            height: 1,
                            indent: 20,
                            endIndent: 20,
                            color: colors.line,
                          ),
                      itemBuilder: (context, index) {
                        final entry = entries[index];
                        final pageNumber = entry.node.dest?.pageNumber;
                        final active =
                            pageNumber != null && pageNumber == currentPage;
                        final leftInset = 20.0 + math.min(entry.depth, 4) * 14;
                        return InkWell(
                          onTap:
                              pageNumber == null
                                  ? null
                                  : () => onSelectNode(entry.node),
                          child: Container(
                            color:
                                active
                                    ? colors.accent.withValues(alpha: 0.14)
                                    : Colors.transparent,
                            padding: EdgeInsets.fromLTRB(leftInset, 12, 20, 12),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    entry.node.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color:
                                          active
                                              ? colors.accent
                                              : colors.onSurface,
                                      fontSize: AppTypography.bodyMedium,
                                      fontWeight:
                                          active
                                              ? FontWeight.w600
                                              : FontWeight.w400,
                                    ),
                                  ),
                                ),
                                if (pageNumber != null) ...[
                                  const SizedBox(width: 10),
                                  Text(
                                    '$pageNumber',
                                    style: TextStyle(
                                      color:
                                          active
                                              ? colors.accent
                                              : colors.onSurfaceVariant,
                                      fontSize: AppTypography.bodySmall,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
          ),
        ],
      ),
    );
  }
}

class _PdfMobileBookmarksSheet extends StatefulWidget {
  const _PdfMobileBookmarksSheet({
    required this.bookmarks,
    required this.currentPage,
    required this.totalPages,
    required this.settings,
    required this.onSelectBookmark,
    required this.onDeleteBookmark,
  });

  final List<ReaderBookmark> bookmarks;
  final int currentPage;
  final int totalPages;
  final ReaderViewSettings settings;
  final ValueChanged<ReaderBookmark> onSelectBookmark;
  final ValueChanged<ReaderBookmark> onDeleteBookmark;

  @override
  State<_PdfMobileBookmarksSheet> createState() =>
      _PdfMobileBookmarksSheetState();
}

class _PdfMobileBookmarksSheetState extends State<_PdfMobileBookmarksSheet> {
  late List<ReaderBookmark> _items = List<ReaderBookmark>.of(widget.bookmarks);

  @override
  void didUpdateWidget(covariant _PdfMobileBookmarksSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bookmarks != widget.bookmarks) {
      _items = List<ReaderBookmark>.of(widget.bookmarks);
    }
  }

  void _handleDelete(ReaderBookmark bookmark) {
    widget.onDeleteBookmark(bookmark);
    if (!mounted) {
      return;
    }
    setState(() {
      _items.removeWhere(
        (item) =>
            bookmark.id.isNotEmpty
                ? item.id == bookmark.id
                : identical(item, bookmark),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = ReaderPanelColors.resolve(context, widget.settings.palette);
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.6,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SheetHeader(
            title: l10n.readerBookmarksTab(_items.length),
            colors: colors,
          ),
          Divider(height: 1, color: colors.line),
          Expanded(
            child:
                _items.isEmpty
                    ? Center(
                      child: Text(
                        l10n.readerNoBookmarks,
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          fontSize: AppTypography.bodyMedium,
                        ),
                      ),
                    )
                    : ListView.separated(
                      itemCount: _items.length,
                      separatorBuilder:
                          (_, _) => Divider(
                            height: 1,
                            indent: 20,
                            endIndent: 20,
                            color: colors.line,
                          ),
                      itemBuilder: (context, index) {
                        final bookmark = _items[index];
                        final active =
                            bookmark.charOffset == widget.currentPage;
                        final pageLabel =
                            widget.totalPages > 0
                                ? l10n.readerPdfPageIndicator(
                                  bookmark.charOffset,
                                  widget.totalPages,
                                )
                                : 'P.${bookmark.charOffset}';
                        return ListTile(
                          onTap: () => widget.onSelectBookmark(bookmark),
                          leading: Icon(
                            active
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                            color:
                                active
                                    ? colors.accent
                                    : colors.onSurfaceVariant,
                          ),
                          title: Text(
                            pageLabel,
                            style: TextStyle(
                              color: active ? colors.accent : colors.onSurface,
                              fontWeight:
                                  active ? FontWeight.w600 : FontWeight.w500,
                            ),
                          ),
                          subtitle:
                              bookmark.note?.trim().isNotEmpty == true
                                  ? Text(
                                    bookmark.note!.trim(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: colors.onSurfaceVariant,
                                      fontSize: AppTypography.bodySmall,
                                    ),
                                  )
                                  : null,
                          trailing: IconButton(
                            tooltip: l10n.readerRemoveBookmark,
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              color: colors.onSurfaceVariant,
                            ),
                            onPressed: () => _handleDelete(bookmark),
                          ),
                        );
                      },
                    ),
          ),
        ],
      ),
    );
  }
}

class _PdfMobileSearchSheet extends StatefulWidget {
  const _PdfMobileSearchSheet({
    required this.searcher,
    required this.settings,
    required this.onSelectMatch,
  });

  final PdfTextSearcher searcher;
  final ReaderViewSettings settings;
  final ValueChanged<int> onSelectMatch;

  @override
  State<_PdfMobileSearchSheet> createState() => _PdfMobileSearchSheetState();
}

class _PdfMobileSearchSheetState extends State<_PdfMobileSearchSheet> {
  late final TextEditingController _controller = TextEditingController(
    text:
        widget.searcher.pattern is String
            ? widget.searcher.pattern as String
            : '',
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    widget.searcher.startTextSearch(
      value.trim(),
      caseInsensitive: true,
      goToFirstMatch: true,
    );
  }

  String _snippetFor(PdfPageTextRange match) {
    final text = match.pageText.fullText;
    if (text.isEmpty) return '';
    final start = math.max(0, match.start - 20);
    final end = math.min(text.length, match.end + 48);
    final raw = text.substring(start, end).replaceAll(RegExp(r'\s+'), ' ');
    return '${start > 0 ? '…' : ''}${raw.trim()}${end < text.length ? '…' : ''}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = ReaderPanelColors.resolve(context, widget.settings.palette);
    final searcher = widget.searcher;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final topPadding = MediaQuery.paddingOf(context).top;
    final maxHeight = math.max(
      0.0,
      math.min(
        screenHeight * 0.65,
        screenHeight - bottomInset - topPadding - 16,
      ),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: ListenableBuilder(
          listenable: searcher,
          builder: (context, _) {
            final matches = searcher.matches;
            final currentIndex = searcher.currentIndex;
            final isSearching = searcher.isSearching;
            final hasQuery = _controller.text.trim().isNotEmpty;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SheetHeader(title: l10n.readerSearchInBook, colors: colors),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: TextField(
                    controller: _controller,
                    autofocus: true,
                    style: TextStyle(
                      color: colors.onSurface,
                      fontSize: AppTypography.bodyMedium,
                    ),
                    onChanged: _onQueryChanged,
                    onSubmitted: (_) {
                      if (matches.isNotEmpty) {
                        unawaited(searcher.goToNextMatch());
                      }
                    },
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: l10n.readerSearchInBookHint,
                      hintStyle: TextStyle(color: colors.onSurfaceVariant),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        size: 18,
                        color: colors.onSurfaceVariant,
                      ),
                      suffixIcon:
                          hasQuery
                              ? IconButton(
                                icon: Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: colors.onSurfaceVariant,
                                ),
                                onPressed: () {
                                  _controller.clear();
                                  _onQueryChanged('');
                                },
                              )
                              : null,
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: colors.line),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: colors.accent),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: colors.line),
                      ),
                    ),
                  ),
                ),
                if (hasQuery)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 8, 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            matches.isEmpty
                                ? (isSearching
                                    ? l10n.readerPdfSearching
                                    : l10n.readerNoSearchResults)
                                : '${(currentIndex ?? 0) + 1} / ${matches.length}',
                            style: TextStyle(
                              color: colors.onSurfaceVariant,
                              fontSize: AppTypography.bodySmall,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.readerPreviousPage,
                          icon: Icon(
                            Icons.keyboard_arrow_up_rounded,
                            color: colors.onSurface,
                          ),
                          onPressed:
                              matches.isEmpty
                                  ? null
                                  : () => unawaited(searcher.goToPrevMatch()),
                        ),
                        IconButton(
                          tooltip: l10n.readerNextPage,
                          icon: Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: colors.onSurface,
                          ),
                          onPressed:
                              matches.isEmpty
                                  ? null
                                  : () => unawaited(searcher.goToNextMatch()),
                        ),
                      ],
                    ),
                  ),
                if (isSearching)
                  LinearProgressIndicator(
                    minHeight: 2,
                    value: searcher.searchProgress,
                    color: colors.accent,
                    backgroundColor: colors.line,
                  ),
                Divider(height: 1, color: colors.line),
                Expanded(
                  child:
                      matches.isEmpty
                          ? Center(
                            child: Text(
                              hasQuery
                                  ? (isSearching
                                      ? l10n.readerPdfSearching
                                      : l10n.readerNoSearchResults)
                                  : l10n.readerSearchInBookHint,
                              style: TextStyle(
                                color: colors.onSurfaceVariant,
                                fontSize: AppTypography.bodySmall,
                              ),
                            ),
                          )
                          : ListView.separated(
                            itemCount: matches.length,
                            separatorBuilder:
                                (_, _) => Divider(
                                  height: 1,
                                  indent: 16,
                                  endIndent: 16,
                                  color: colors.line,
                                ),
                            itemBuilder: (context, index) {
                              final match = matches[index];
                              final isCurrent = index == currentIndex;
                              final snippet = _snippetFor(match);
                              return ListTile(
                                selected: isCurrent,
                                onTap: () => widget.onSelectMatch(index),
                                title: Text(
                                  'P.${match.pageNumber}',
                                  style: TextStyle(
                                    color:
                                        isCurrent
                                            ? colors.accent
                                            : colors.onSurfaceVariant,
                                    fontSize: AppTypography.labelSmall,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle:
                                    snippet.isNotEmpty
                                        ? Text(
                                          snippet,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: colors.onSurfaceVariant,
                                            fontSize: AppTypography.bodySmall,
                                          ),
                                        )
                                        : null,
                              );
                            },
                          ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SheetHeader extends StatelessWidget {
  const _SheetHeader({required this.title, required this.colors});

  final String title;
  final ReaderPanelColors colors;

  @override
  Widget build(BuildContext context) {
    final isTablet = isMobileTabletModal(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const MobileSheetDragHandle(topMargin: 10, bottomMargin: 6),
        Padding(
          padding: EdgeInsets.fromLTRB(20, isTablet ? 14 : 4, 14, 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTypography.serifFamily,
                    fontFamilyFallback: AppTypography.serifFamilyFallback,
                    fontSize: AppTypography.headlineSection,
                    height: 1.12,
                    fontWeight: FontWeight.w400,
                    // 消费阅读器自身面板前景色，避免跨极性主题（如浅色应用下暗色 PDF）标题隐身。
                    color: colors.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox.square(
                dimension: 48,
                child: IconButton(
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: OmniIcon(
                    icon: OmniIcons.close,
                    size: 18,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
