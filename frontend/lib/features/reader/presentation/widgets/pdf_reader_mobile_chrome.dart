import 'dart:async';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/app_slider.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/reader/domain/reader_bookmark.dart';
import 'package:omninest/features/reader/presentation/widgets/pdf_reader_desktop_chrome.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_comfort_filter.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_progress_indicator.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_reading_palette.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';
import 'package:pdfrx/pdfrx.dart';

/// 移动端 PDF 阅读沉浸式壳层：单击显隐顶底栏，完整接出目录、全文搜索、
/// 书签开关与抽屉、缩放复位、护眼设置与底部页码拖拽滑块。
class PdfMobileReaderScaffold extends StatelessWidget {
  const PdfMobileReaderScaffold({
    required this.settings,
    required this.title,
    required this.currentPage,
    required this.totalPages,
    required this.chromeVisible,
    required this.viewerReady,
    required this.viewer,
    required this.outline,
    required this.textSearcher,
    required this.bookmarks,
    required this.isCurrentPageBookmarked,
    required this.onBack,
    required this.onToggleChrome,
    required this.onJumpToPage,
    required this.onZoomReset,
    this.onRotate,
    required this.onToggleBookmark,
    required this.onDeleteBookmark,
    required this.onSelectOutlineNode,
    required this.onSettingsChanged,
    super.key,
  });

  final ReaderViewSettings settings;
  final String title;
  final int currentPage;
  final int totalPages;
  final bool chromeVisible;
  final bool viewerReady;
  final Widget viewer;
  final List<PdfOutlineNode> outline;
  final PdfTextSearcher? textSearcher;
  final List<ReaderBookmark> bookmarks;
  final bool isCurrentPageBookmarked;
  final VoidCallback onBack;
  final VoidCallback onToggleChrome;
  final ValueChanged<int> onJumpToPage;
  final VoidCallback onZoomReset;
  final VoidCallback? onRotate;
  final VoidCallback onToggleBookmark;
  final ValueChanged<ReaderBookmark> onDeleteBookmark;
  final ValueChanged<PdfOutlineNode> onSelectOutlineNode;
  final ValueChanged<ReaderViewSettings> onSettingsChanged;

  @override
  Widget build(BuildContext context) {
    final duration = MotionToken.reduced(context, MotionToken.pageSwitch);
    return Scaffold(
      backgroundColor: settings.surfaceColor,
      body: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: onToggleChrome,
              child: ReaderComfortFilter(
                brightness: settings.brightness,
                warmth: settings.warmth,
                child: viewer,
              ),
            ),
          ),
          if (totalPages > 0)
            Positioned(
              right: 16,
              bottom: MediaQuery.paddingOf(context).bottom + 16,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: chromeVisible ? 0 : 1,
                  duration: duration,
                  curve: MotionToken.curve,
                  alwaysIncludeSemantics: true,
                  child: ReaderProgressIndicator(
                    settings: settings,
                    progress: currentPage / totalPages,
                    currentPage: currentPage - 1,
                    totalPages: totalPages,
                  ),
                ),
              ),
            ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              ignoring: !chromeVisible,
              child: AnimatedOpacity(
                opacity: chromeVisible ? 1 : 0,
                duration: duration,
                curve: MotionToken.curve,
                alwaysIncludeSemantics: true,
                child: _PdfMobileTopBar(
                  settings: settings,
                  title: title,
                  currentPage: currentPage,
                  totalPages: totalPages,
                  viewerReady: viewerReady,
                  isBookmarked: isCurrentPageBookmarked,
                  onBack: onBack,
                  onSearch:
                      viewerReady && textSearcher != null
                          ? () => _showSearchSheet(context)
                          : null,
                  onToggleBookmark: viewerReady ? onToggleBookmark : null,
                  onZoomReset: viewerReady ? onZoomReset : null,
                  onRotate: viewerReady ? onRotate : null,
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: IgnorePointer(
              ignoring: !chromeVisible,
              child: AnimatedOpacity(
                opacity: chromeVisible ? 1 : 0,
                duration: duration,
                curve: MotionToken.curve,
                alwaysIncludeSemantics: true,
                child: _PdfMobileBottomBar(
                  settings: settings,
                  currentPage: currentPage,
                  totalPages: totalPages,
                  viewerReady: viewerReady,
                  bookmarkCount: bookmarks.length,
                  onJumpToPage: onJumpToPage,
                  onShowOutline: () => _showOutlineSheet(context),
                  onShowBookmarks: () => _showBookmarksSheet(context),
                  onShowSearch:
                      viewerReady && textSearcher != null
                          ? () => _showSearchSheet(context)
                          : null,
                  onShowComfort:
                      () => showPdfMobileComfortSheet(
                        context: context,
                        initialSettings: settings,
                        onChanged: onSettingsChanged,
                      ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showOutlineSheet(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    showMobileModalSheet<void>(
      context: context,
      isScrollControlled: true,
      presentation: MobileSheetPresentation.sideDrawer,
      useSafeArea: true,
      backgroundColor: settings.controlSurfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: mobileSheetBorderRadius(context),
      ),
      builder:
          (sheetContext) => MobileSheetSemantics(
            child: _PdfMobileOutlineSheet(
              title: l10n.readerPdfOutline,
              nodes: outline,
              currentPage: currentPage,
              settings: settings,
              onSelectNode: (node) {
                Navigator.of(sheetContext).pop();
                onSelectOutlineNode(node);
              },
            ),
          ),
    );
  }

  void _showBookmarksSheet(BuildContext context) {
    showMobileModalSheet<void>(
      context: context,
      isScrollControlled: true,
      presentation: MobileSheetPresentation.sideDrawer,
      useSafeArea: true,
      backgroundColor: settings.controlSurfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: mobileSheetBorderRadius(context),
      ),
      builder:
          (sheetContext) => MobileSheetSemantics(
            child: _PdfMobileBookmarksSheet(
              bookmarks: bookmarks,
              currentPage: currentPage,
              totalPages: totalPages,
              settings: settings,
              onSelectBookmark: (bookmark) {
                Navigator.of(sheetContext).pop();
                onJumpToPage(bookmark.charOffset);
              },
              onDeleteBookmark: onDeleteBookmark,
            ),
          ),
    );
  }

  void _showSearchSheet(BuildContext context) {
    final searcher = textSearcher;
    if (searcher == null) {
      return;
    }
    showMobileModalSheet<void>(
      context: context,
      isScrollControlled: true,
      presentation: MobileSheetPresentation.sideDrawer,
      useSafeArea: true,
      backgroundColor: settings.controlSurfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: mobileSheetBorderRadius(context),
      ),
      builder:
          (sheetContext) => MobileSheetSemantics(
            child: _PdfMobileSearchSheet(
              searcher: searcher,
              settings: settings,
              onSelectMatch: (index) {
                Navigator.of(sheetContext).pop();
                unawaited(searcher.goToMatchOfIndex(index));
              },
            ),
          ),
    );
  }
}

class _PdfMobileTopBar extends StatelessWidget {
  const _PdfMobileTopBar({
    required this.settings,
    required this.title,
    required this.currentPage,
    required this.totalPages,
    required this.viewerReady,
    required this.isBookmarked,
    required this.onBack,
    required this.onSearch,
    required this.onToggleBookmark,
    required this.onZoomReset,
    this.onRotate,
  });

  final ReaderViewSettings settings;
  final String title;
  final int currentPage;
  final int totalPages;
  final bool viewerReady;
  final bool isBookmarked;
  final VoidCallback onBack;
  final VoidCallback? onSearch;
  final VoidCallback? onToggleBookmark;
  final VoidCallback? onZoomReset;
  final VoidCallback? onRotate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final foreground = settings.onSurfaceColor;
    final muted = settings.onSurfaceVariantColor;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final topColor =
        solidSurface ? settings.controlSurfaceColor : settings.glassColor;
    return ClipRect(
      child: MobileEnvBlur(
        sigma: solidSurface ? 0 : 22,
        child: Material(
          color: topColor,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: settings.lineColor)),
            ),
            child: SafeArea(
              bottom: false,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 58),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip:
                            MaterialLocalizations.of(context).backButtonTooltip,
                        icon: OmniIcon(
                          icon: OmniIcons.arrow,
                          size: 20,
                          color: foreground,
                        ),
                        onPressed: onBack,
                      ),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: foreground,
                                fontSize: AppTypography.bodyLarge,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (totalPages > 0)
                              Text(
                                l10n.readerPdfPageIndicator(
                                  currentPage,
                                  totalPages,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: muted,
                                  fontSize: AppTypography.labelSmall,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.readerSearchInBook,
                        icon: OmniIcon(
                          icon: OmniIcons.search,
                          size: 19,
                          color: foreground,
                        ),
                        onPressed: onSearch,
                      ),
                      IconButton(
                        tooltip:
                            isBookmarked
                                ? l10n.readerRemoveBookmark
                                : l10n.readerAddBookmark,
                        icon: OmniIcon(
                          icon: OmniIcons.bookmark,
                          size: 19,
                          filled: isBookmarked,
                          color:
                              isBookmarked ? settings.accentColor : foreground,
                        ),
                        onPressed: onToggleBookmark,
                      ),
                      if (onRotate != null)
                        IconButton(
                          tooltip: l10n.readerComicRotatePage,
                          icon: OmniIcon(
                            icon: OmniIcons.rotate,
                            size: 19,
                            color: foreground,
                          ),
                          onPressed: viewerReady ? onRotate : null,
                        ),
                      IconButton(
                        tooltip: l10n.readerPdfResetZoom,
                        icon: OmniIcon(
                          icon: OmniIcons.expand,
                          size: 19,
                          color: foreground,
                        ),
                        onPressed: viewerReady ? onZoomReset : null,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PdfMobileBottomBar extends StatefulWidget {
  const _PdfMobileBottomBar({
    required this.settings,
    required this.currentPage,
    required this.totalPages,
    required this.viewerReady,
    required this.bookmarkCount,
    required this.onJumpToPage,
    required this.onShowOutline,
    required this.onShowBookmarks,
    required this.onShowSearch,
    required this.onShowComfort,
  });

  final ReaderViewSettings settings;
  final int currentPage;
  final int totalPages;
  final bool viewerReady;
  final int bookmarkCount;
  final ValueChanged<int> onJumpToPage;
  final VoidCallback onShowOutline;
  final VoidCallback onShowBookmarks;
  final VoidCallback? onShowSearch;
  final VoidCallback onShowComfort;

  @override
  State<_PdfMobileBottomBar> createState() => _PdfMobileBottomBarState();
}

class _PdfMobileBottomBarState extends State<_PdfMobileBottomBar> {
  double? _dragPage;

  @override
  void didUpdateWidget(covariant _PdfMobileBottomBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.totalPages != widget.totalPages) {
      _dragPage = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final foreground = widget.settings.onSurfaceColor;
    final muted = widget.settings.onSurfaceVariantColor;
    final accent = widget.settings.accentColor;
    final total = widget.totalPages;
    final displayPage =
        total <= 0
            ? 0
            : (_dragPage?.round() ?? widget.currentPage).clamp(1, total);

    final solidSurface = LowPerfScope.isSolidSurface(context);
    final bottomColor =
        solidSurface
            ? widget.settings.controlSurfaceColor
            : widget.settings.glassColor;
    return ClipRect(
      child: MobileEnvBlur(
        sigma: solidSurface ? 0 : 22,
        child: Material(
          color: bottomColor,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: widget.settings.lineColor)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (total > 1)
                      Row(
                        children: [
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: l10n.readerPreviousPage,
                            icon: Icon(
                              Icons.chevron_left_rounded,
                              color: foreground,
                            ),
                            onPressed:
                                widget.viewerReady && widget.currentPage > 1
                                    ? () => widget.onJumpToPage(
                                      widget.currentPage - 1,
                                    )
                                    : null,
                          ),
                          Expanded(
                            child: Semantics(
                              label: l10n.readerPdfJumpToPage,
                              child: SliderTheme(
                                data: SliderTheme.of(context).copyWith(
                                  activeTrackColor: accent,
                                  inactiveTrackColor: foreground.withValues(
                                    alpha: 0.2,
                                  ),
                                  thumbColor: accent,
                                  overlayColor: accent.withValues(alpha: 0.16),
                                  trackHeight: 3,
                                ),
                                child: AppSlider(
                                  value: displayPage.toDouble(),
                                  min: 1,
                                  max: total.toDouble(),
                                  divisions: total - 1,
                                  onChanged:
                                      widget.viewerReady
                                          ? (value) =>
                                              setState(() => _dragPage = value)
                                          : null,
                                  onChangeEnd:
                                      widget.viewerReady
                                          ? (value) {
                                            final target = value.round();
                                            setState(() => _dragPage = null);
                                            widget.onJumpToPage(target);
                                          }
                                          : null,
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: l10n.readerNextPage,
                            icon: Icon(
                              Icons.chevron_right_rounded,
                              color: foreground,
                            ),
                            onPressed:
                                widget.viewerReady && widget.currentPage < total
                                    ? () => widget.onJumpToPage(
                                      widget.currentPage + 1,
                                    )
                                    : null,
                          ),
                          ConstrainedBox(
                            constraints: const BoxConstraints(minWidth: 64),
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap:
                                  widget.viewerReady
                                      ? () => showPdfJumpPageDialog(
                                        context: context,
                                        currentPage: widget.currentPage,
                                        totalPages: total,
                                        onJumpToPage: widget.onJumpToPage,
                                      )
                                      : null,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                  horizontal: 2,
                                ),
                                child: Text(
                                  '$displayPage / $total',
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                    color: muted,
                                    fontSize: AppTypography.labelSmall,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _MobileBarAction(
                          icon: Icons.toc_rounded,
                          label: l10n.readerPdfOutline,
                          color: foreground,
                          onPressed: widget.onShowOutline,
                        ),
                        _MobileBarAction(
                          icon: Icons.bookmarks_outlined,
                          label: l10n.readerBookmarksTab(widget.bookmarkCount),
                          color: foreground,
                          onPressed: widget.onShowBookmarks,
                        ),
                        _MobileBarAction(
                          icon: Icons.search_rounded,
                          label: l10n.readerSearchInBook,
                          color: foreground,
                          onPressed: widget.onShowSearch,
                        ),
                        _MobileBarAction(
                          icon: Icons.tune_rounded,
                          label: l10n.readerSettingsTitle,
                          color: foreground,
                          onPressed: widget.onShowComfort,
                        ),
                      ],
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
}

class _MobileBarAction extends StatelessWidget {
  const _MobileBarAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final effectiveColor =
        onPressed == null ? color.withValues(alpha: 0.35) : color;
    return Expanded(
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20, color: effectiveColor),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: effectiveColor,
                  fontSize: AppTypography.labelMicro,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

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
  Timer? _searchDebounce;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _searchDebounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      widget.searcher.resetTextSearch();
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      widget.searcher.startTextSearch(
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
