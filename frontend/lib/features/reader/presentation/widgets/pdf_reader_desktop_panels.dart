import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/features/reader/domain/reader_bookmark.dart';
import 'package:omninest/features/reader/presentation/widgets/desktop_reader_popover.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_panel_coordinator.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_reading_palette.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_shortcut_panel.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';
import 'package:pdfrx/pdfrx.dart';

/// 桌面端 PDF 右侧毛玻璃抽屉聚合层：统一承载目录、文内搜索、书签、护眼/主题色板与快捷键面板。
class PdfDesktopPanelOverlay extends StatelessWidget {
  const PdfDesktopPanelOverlay({
    required this.active,
    required this.settings,
    required this.currentPage,
    required this.totalPages,
    required this.outline,
    required this.textSearcher,
    required this.bookmarks,
    required this.onClose,
    required this.onSelectOutlineNode,
    required this.onJumpToPage,
    required this.onDeleteBookmark,
    required this.onSettingsChanged,
    super.key,
  });

  final ReaderPanelType active;
  final ReaderViewSettings settings;
  final int currentPage;
  final int totalPages;
  final List<PdfOutlineNode> outline;
  final PdfTextSearcher? textSearcher;
  final List<ReaderBookmark> bookmarks;
  final VoidCallback onClose;
  final ValueChanged<PdfOutlineNode> onSelectOutlineNode;
  final ValueChanged<int> onJumpToPage;
  final ValueChanged<ReaderBookmark> onDeleteBookmark;
  final ValueChanged<ReaderViewSettings> onSettingsChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final eyebrow = switch (active) {
      ReaderPanelType.contents => l10n.readerTableOfContents,
      ReaderPanelType.search => l10n.readerSearchInBook,
      ReaderPanelType.annotations => l10n.readerBookmarksTab(bookmarks.length),
      ReaderPanelType.settings => l10n.readerSettingsTitle,
      ReaderPanelType.shortcuts => l10n.readerShortcutsTitle,
    };
    final width = switch (active) {
      ReaderPanelType.settings => 380.0,
      ReaderPanelType.search => 400.0,
      _ => 360.0,
    };
    final child = switch (active) {
      ReaderPanelType.contents => _PdfOutlinePanel(
        key: const ValueKey('pdf-panel-contents'),
        nodes: outline,
        currentPage: currentPage,
        settings: settings,
        onSelectNode: onSelectOutlineNode,
      ),
      ReaderPanelType.search => _PdfSearchPanel(
        key: const ValueKey('pdf-panel-search'),
        searcher: textSearcher,
        settings: settings,
      ),
      ReaderPanelType.annotations => _PdfBookmarksPanel(
        key: const ValueKey('pdf-panel-bookmarks'),
        bookmarks: bookmarks,
        currentPage: currentPage,
        totalPages: totalPages,
        settings: settings,
        onBookmarkTap: (bm) {
          onJumpToPage(bm.charOffset);
          onClose();
        },
        onBookmarkDelete: onDeleteBookmark,
      ),
      ReaderPanelType.settings => _PdfSettingsPanel(
        key: const ValueKey('pdf-panel-settings'),
        settings: settings,
        onChanged: onSettingsChanged,
      ),
      ReaderPanelType.shortcuts => ReaderShortcutPanel(
        key: const ValueKey('pdf-panel-shortcuts'),
        settings: settings,
        isComic: false,
        isPdf: true,
      ),
    };

    return DesktopReaderPopover(
      width: width,
      eyebrow: eyebrow,
      palette: settings.palette,
      showScrim: active != ReaderPanelType.settings,
      onDismissOutside: onClose,
      child: child,
    );
  }
}

class _PdfOutlineEntry {
  const _PdfOutlineEntry(this.node, this.depth);

  final PdfOutlineNode node;
  final int depth;
}

class _PdfOutlinePanel extends StatelessWidget {
  const _PdfOutlinePanel({
    required this.nodes,
    required this.currentPage,
    required this.settings,
    required this.onSelectNode,
    super.key,
  });

  final List<PdfOutlineNode> nodes;
  final int currentPage;
  final ReaderViewSettings settings;
  final ValueChanged<PdfOutlineNode> onSelectNode;

  List<_PdfOutlineEntry> _flatten(List<PdfOutlineNode> list, int depth) {
    final out = <_PdfOutlineEntry>[];
    for (final node in list) {
      out.add(_PdfOutlineEntry(node, depth));
      if (node.children.isNotEmpty) {
        out.addAll(_flatten(node.children, depth + 1));
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = ReaderPanelColors.resolve(context, settings.palette);
    final entries = _flatten(nodes, 0);
    if (entries.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.toc_rounded,
                size: 32,
                color: colors.onSurfaceVariant.withValues(alpha: 0.65),
              ),
              const SizedBox(height: 10),
              Text(
                l10n.readerPdfNoOutline,
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontSize: AppTypography.bodySmall,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: entries.length,
      separatorBuilder:
          (_, _) =>
              Divider(height: 1, indent: 20, endIndent: 20, color: colors.line),
      itemBuilder: (context, index) {
        final entry = entries[index];
        final pageNumber = entry.node.dest?.pageNumber;
        final isActive = pageNumber != null && pageNumber == currentPage;
        final leftInset = 20.0 + math.min(entry.depth, 4) * 14.0;
        return InkWell(
          onTap: pageNumber == null ? null : () => onSelectNode(entry.node),
          child: Container(
            color:
                isActive
                    ? colors.accent.withValues(alpha: 0.14)
                    : Colors.transparent,
            padding: EdgeInsets.fromLTRB(leftInset, 10, 20, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    entry.node.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isActive ? colors.accent : colors.onSurface,
                      fontSize: AppTypography.bodyMedium,
                      fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                      height: 1.35,
                    ),
                  ),
                ),
                if (pageNumber != null) ...[
                  const SizedBox(width: 10),
                  Text(
                    '$pageNumber',
                    style: TextStyle(
                      color: isActive ? colors.accent : colors.onSurfaceVariant,
                      fontSize: AppTypography.bodySmall,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PdfSearchPanel extends StatefulWidget {
  const _PdfSearchPanel({
    required this.searcher,
    required this.settings,
    super.key,
  });

  final PdfTextSearcher? searcher;
  final ReaderViewSettings settings;

  @override
  State<_PdfSearchPanel> createState() => _PdfSearchPanelState();
}

class _PdfSearchPanelState extends State<_PdfSearchPanel> {
  late final TextEditingController _controller = TextEditingController(
    text:
        widget.searcher?.pattern is String
            ? widget.searcher!.pattern as String
            : '',
  );
  final FocusNode _inputFocus = FocusNode();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _inputFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _controller.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    final searcher = widget.searcher;
    if (searcher == null) return;
    _searchDebounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      searcher.resetTextSearch();
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      searcher.startTextSearch(
        trimmed,
        caseInsensitive: true,
        goToFirstMatch: true,
      );
    });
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
    if (searcher == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            l10n.readerPdfSearching,
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: AppTypography.bodySmall,
            ),
          ),
        ),
      );
    }
    return ListenableBuilder(
      listenable: searcher,
      builder: (context, _) {
        final matches = searcher.matches;
        final currentIndex = searcher.currentIndex;
        final isSearching = searcher.isSearching;
        final hasQuery = _controller.text.trim().isNotEmpty;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      focusNode: _inputFocus,
                      style: TextStyle(
                        color: colors.onSurface,
                        fontSize: AppTypography.bodyMedium,
                      ),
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
                                    size: 16,
                                    color: colors.onSurfaceVariant,
                                  ),
                                  onPressed: () {
                                    _controller.clear();
                                    _onQueryChanged('');
                                  },
                                )
                                : null,
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.06),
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
                          borderSide: BorderSide(color: colors.accent),
                        ),
                      ),
                      onChanged: _onQueryChanged,
                      onSubmitted: (_) {
                        if (matches.isNotEmpty) {
                          unawaited(searcher.goToNextMatch());
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
            if (hasQuery)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 12, 8),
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
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: l10n.readerPreviousPage,
                      icon: Icon(
                        Icons.keyboard_arrow_up_rounded,
                        size: 20,
                        color: colors.onSurface,
                      ),
                      onPressed:
                          matches.isEmpty
                              ? null
                              : () => unawaited(searcher.goToPrevMatch()),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: l10n.readerNextPage,
                      icon: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 20,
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
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        itemCount: matches.length,
                        separatorBuilder:
                            (_, _) => Divider(
                              height: 1,
                              indent: 18,
                              endIndent: 18,
                              color: colors.line,
                            ),
                        itemBuilder: (context, index) {
                          final match = matches[index];
                          final isCurrent = index == currentIndex;
                          final snippet = _snippetFor(match);
                          return InkWell(
                            onTap:
                                () =>
                                    unawaited(searcher.goToMatchOfIndex(index)),
                            child: Container(
                              color:
                                  isCurrent
                                      ? colors.accent.withValues(alpha: 0.14)
                                      : Colors.transparent,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 10,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'P.${match.pageNumber}',
                                    style: TextStyle(
                                      color:
                                          isCurrent
                                              ? colors.accent
                                              : colors.onSurfaceVariant,
                                      fontSize: AppTypography.labelSmall,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                  if (snippet.isNotEmpty) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      snippet,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: colors.onSurface,
                                        fontSize: AppTypography.bodySmall,
                                        height: 1.4,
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
        );
      },
    );
  }
}

class _PdfBookmarksPanel extends StatelessWidget {
  const _PdfBookmarksPanel({
    required this.bookmarks,
    required this.currentPage,
    required this.totalPages,
    required this.settings,
    required this.onBookmarkTap,
    required this.onBookmarkDelete,
    super.key,
  });

  final List<ReaderBookmark> bookmarks;
  final int currentPage;
  final int totalPages;
  final ReaderViewSettings settings;
  final ValueChanged<ReaderBookmark> onBookmarkTap;
  final ValueChanged<ReaderBookmark> onBookmarkDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = ReaderPanelColors.resolve(context, settings.palette);
    if (bookmarks.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.bookmark_border_rounded,
                size: 32,
                color: colors.onSurfaceVariant.withValues(alpha: 0.65),
              ),
              const SizedBox(height: 10),
              Text(
                l10n.readerBookmarksTab(0),
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontSize: AppTypography.bodySmall,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: bookmarks.length,
      separatorBuilder:
          (_, _) =>
              Divider(height: 1, indent: 20, endIndent: 20, color: colors.line),
      itemBuilder: (context, index) {
        final bm = bookmarks[index];
        final isActive = bm.charOffset == currentPage;
        final pageText =
            totalPages > 0
                ? l10n.readerPdfPageIndicator(bm.charOffset, totalPages)
                : 'P.${bm.charOffset}';
        return InkWell(
          onTap: () => onBookmarkTap(bm),
          child: Container(
            color:
                isActive
                    ? colors.accent.withValues(alpha: 0.14)
                    : Colors.transparent,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Row(
              children: [
                Icon(
                  isActive
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  size: 18,
                  color: isActive ? colors.accent : colors.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pageText,
                        style: TextStyle(
                          color: isActive ? colors.accent : colors.onSurface,
                          fontSize: AppTypography.bodyMedium,
                          fontWeight:
                              isActive ? FontWeight.w600 : FontWeight.w500,
                        ),
                      ),
                      if (bm.note != null && bm.note!.trim().isNotEmpty)
                        Text(
                          bm.note!.trim(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.onSurfaceVariant,
                            fontSize: AppTypography.bodySmall,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: l10n.readerRemoveBookmark,
                  icon: Icon(
                    DesktopIcons.trash,
                    size: 16,
                    color: colors.onSurfaceVariant,
                  ),
                  onPressed: () => onBookmarkDelete(bm),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PdfSettingsPanel extends StatelessWidget {
  const _PdfSettingsPanel({
    required this.settings,
    required this.onChanged,
    super.key,
  });

  final ReaderViewSettings settings;
  final ValueChanged<ReaderViewSettings> onChanged;

  static const _palettes = <ReaderReadingPalette>[
    ReaderReadingPalette.light,
    ReaderReadingPalette.eyeCare,
    ReaderReadingPalette.dark,
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = ReaderPanelColors.resolve(context, settings.palette);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        Text(
          l10n.readerTheme,
          style: DesktopType.denseStrong(colors.onSurface),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final palette in _palettes) ...[
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: palette == _palettes.last ? 0 : 8,
                  ),
                  child: GestureDetector(
                    onTap:
                        () => onChanged(
                          settings.copyWith(
                            paletteId: palette.id,
                            autoNight: false,
                          ),
                        ),
                    child: Container(
                      height: 44,
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color:
                              settings.paletteId == palette.id
                                  ? colors.accent
                                  : colors.line,
                          width: settings.paletteId == palette.id ? 2 : 1,
                        ),
                      ),
                      child: Center(
                        child: Icon(
                          Icons.check_rounded,
                          size: 16,
                          color:
                              settings.paletteId == palette.id
                                  ? palette.accent
                                  : Colors.transparent,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              l10n.readerBrightness,
              style: DesktopType.denseStrong(colors.onSurface),
            ),
            Text(
              '${settings.brightness}%',
              style: DesktopType.numeric(colors.onSurfaceVariant),
            ),
          ],
        ),
        const SizedBox(height: 8),
        DesktopSlider(
          value: settings.brightness.toDouble(),
          min: 30,
          max: 100,
          trackColor: colors.controlFill,
          fillColor: colors.accent,
          onChanged: (v) => onChanged(settings.copyWith(brightness: v.round())),
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              l10n.readerWarmth,
              style: DesktopType.denseStrong(colors.onSurface),
            ),
            Text(
              '${settings.warmth}%',
              style: DesktopType.numeric(colors.onSurfaceVariant),
            ),
          ],
        ),
        const SizedBox(height: 8),
        DesktopSlider(
          value: settings.warmth.toDouble(),
          min: 0,
          max: 60,
          trackColor: colors.controlFill,
          fillColor: colors.accent,
          onChanged: (v) => onChanged(settings.copyWith(warmth: v.round())),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.readerAutoNight,
                style: DesktopType.denseStrong(colors.onSurface),
              ),
            ),
            DesktopToggle(
              value: settings.autoNight,
              label: l10n.readerAutoNight,
              onChanged: (v) => onChanged(settings.copyWith(autoNight: v)),
            ),
          ],
        ),
      ],
    );
  }
}
