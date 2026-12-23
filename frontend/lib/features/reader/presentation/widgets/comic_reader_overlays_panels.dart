part of 'comic_reader_overlays.dart';

/// 漫画阅读器目录内容，由外层自适应面板提供标题和关闭操作。
class ComicCatalogPanel extends StatelessWidget {
  const ComicCatalogPanel({
    required this.manifest,
    required this.currentPageIndex,
    required this.settings,
    required this.onNodeTap,
    super.key,
  });

  final ComicManifest manifest;
  final int currentPageIndex;
  final ReaderViewSettings settings;
  final ValueChanged<ComicCatalogNode> onNodeTap;

  @override
  Widget build(BuildContext context) {
    final hasCurrentPage =
        manifest.pages.isNotEmpty && currentPageIndex < manifest.pages.length;
    final currentNodeId =
        hasCurrentPage ? manifest.pages[currentPageIndex].catalogNodeId : null;
    final currentPageId =
        hasCurrentPage ? manifest.pages[currentPageIndex].id : null;
    final baseTheme = Theme.of(context);
    final inDarkGlass = ReaderPanelSurfaceScope.isDarkGlass(context);

    return Theme(
      data: baseTheme.copyWith(
        colorScheme: baseTheme.colorScheme.copyWith(
          surface:
              inDarkGlass
                  ? ReaderReadingPalette.desktopPopoverGlass
                  : settings.controlSurfaceColor,
          onSurface:
              inDarkGlass
                  ? ReaderReadingPalette.desktopPopoverOnSurface
                  : settings.onSurfaceColor,
          onSurfaceVariant:
              inDarkGlass
                  ? ReaderReadingPalette.desktopPopoverMuted
                  : settings.onSurfaceVariantColor,
          primary: settings.accentColor,
        ),
      ),
      child: ComicCatalogTree(
        nodes: manifest.catalog,
        currentNodeId: currentNodeId,
        currentPageId: currentPageId,
        pages: manifest.pages,
        sources: manifest.sources,
        onNodeTap: onNodeTap,
      ),
    );
  }
}

/// 漫画书签列表抽屉内容。
class ComicBookmarksPanel extends StatelessWidget {
  const ComicBookmarksPanel({
    required this.bookmarks,
    required this.currentPageIndex,
    required this.totalPages,
    required this.settings,
    required this.onBookmarkTap,
    required this.onBookmarkDelete,
    super.key,
  });

  final List<ReaderBookmark> bookmarks;
  final int currentPageIndex;
  final int totalPages;
  final ReaderViewSettings settings;
  final ValueChanged<ReaderBookmark> onBookmarkTap;
  final ValueChanged<ReaderBookmark> onBookmarkDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final inDarkGlass = ReaderPanelSurfaceScope.isDarkGlass(context);
    final fg =
        inDarkGlass
            ? ReaderReadingPalette.desktopPopoverOnSurface
            : settings.onSurfaceColor;
    final muted =
        inDarkGlass
            ? ReaderReadingPalette.desktopPopoverMuted
            : settings.onSurfaceVariantColor;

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
                color: muted.withValues(alpha: 0.65),
              ),
              const SizedBox(height: 10),
              Text(
                l10n.readerBookmarksTab(0),
                style: TextStyle(
                  color: muted,
                  fontSize: AppTypography.bodySmall,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: bookmarks.length,
      separatorBuilder:
          (_, _) => Divider(height: 1, color: fg.withValues(alpha: 0.08)),
      itemBuilder: (context, index) {
        final bm = bookmarks[index];
        final pageNumber = bm.charOffset + 1;
        final isCurrent = bm.charOffset == currentPageIndex;
        final title =
            (bm.note?.trim().isNotEmpty == true)
                ? bm.note!.trim()
                : (totalPages > 0
                    ? l10n.readerPageOf(pageNumber, totalPages)
                    : l10n.readerBookmarkFallback(pageNumber));
        final percent = (bm.progressPercent.clamp(0.0, 1.0) * 100).round();
        return ListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 2,
          ),
          leading: Icon(
            isCurrent ? Icons.bookmark_rounded : Icons.bookmark_outline_rounded,
            size: 18,
            color: isCurrent ? settings.accentColor : muted,
          ),
          title: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isCurrent ? settings.accentColor : fg,
              fontSize: AppTypography.bodyMedium,
              fontWeight: isCurrent ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
          subtitle: Text(
            '${l10n.readerPageNumber(pageNumber)} · ${l10n.readerProgressPercent(percent)}',
            style: TextStyle(
              color: muted,
              fontSize: AppTypography.bodySmall,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          trailing: IconButton(
            tooltip: l10n.readerRemoveBookmark,
            icon: Icon(Icons.delete_outline_rounded, size: 18, color: muted),
            onPressed: () => onBookmarkDelete(bm),
          ),
          onTap: () => onBookmarkTap(bm),
        );
      },
    );
  }
}

class _ComicControlButton extends StatelessWidget {
  const _ComicControlButton({
    required this.icon,
    required this.tooltip,
    required this.settings,
    required this.onPressed,
    this.isLightCanvas = false,
  });

  final IconData icon;
  final String tooltip;
  final ReaderViewSettings settings;
  final VoidCallback? onPressed;
  final bool isLightCanvas;

  @override
  Widget build(BuildContext context) {
    final lightPalette = ReaderReadingPalette.comicLight;
    final foreground =
        isLightCanvas ? lightPalette.onSurface : settings.bookDeskTextColor;
    final color =
        onPressed != null ? foreground : foreground.withValues(alpha: 0.40);
    return Tooltip(
      message: tooltip,
      child: Material(
        color:
            isLightCanvas
                ? lightPalette.elevated
                : Colors.white.withValues(alpha: 0.14),
        elevation: isLightCanvas ? 1.5 : 0,
        shadowColor: lightPalette.shadow,
        shape: CircleBorder(
          side: BorderSide(
            color:
                isLightCanvas
                    ? lightPalette.line
                    : Colors.white.withValues(alpha: 0.22),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox.square(
            dimension: 40,
            child: Center(
              child: _buildComicButtonGlyph(
                context,
                icon: icon,
                size: 19,
                color: color,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 漫画阅读器托管移动壳层下的图标映射：保持桌面端原始 Material 图标不变，
/// 移动端壳层统一替换为原型线条图标（OmniIcons）。
Widget _buildComicButtonGlyph(
  BuildContext context, {
  required IconData icon,
  required double size,
  required Color color,
  bool filled = false,
}) {
  if (!MobileShellScope.isHosted(context)) {
    return Icon(icon, size: size, color: color);
  }
  final vector = switch (icon) {
    Icons.chevron_left_rounded => OmniIcons.chevronLeft,
    Icons.chevron_right_rounded => OmniIcons.chevron,
    Icons.toc_rounded => OmniIcons.list,
    Icons.bookmark_rounded ||
    Icons.bookmark_border_rounded ||
    Icons.bookmarks_outlined => OmniIcons.bookmark,
    Icons.rotate_right_rounded ||
    Icons.swap_vert_rounded ||
    Icons.swap_horiz_rounded => OmniIcons.rotate,
    Icons.tune_rounded => OmniIcons.settings,
    Icons.close_rounded => OmniIcons.close,
    _ => null,
  };
  if (vector == null) {
    return Icon(icon, size: size, color: color);
  }
  return OmniIcon(
    icon: vector,
    size: size,
    color: color,
    filled: filled || icon == Icons.bookmark_rounded,
  );
}

/// 漫画阅读器面板浮层：桌面端复用统一磨砂抽屉 `DesktopReaderPopover`（保持顶栏可见支持一键切换），
/// 窄屏回退 `ReaderAdaptivePanelOverlay`。
class ComicReaderPanelOverlay extends StatelessWidget {
  const ComicReaderPanelOverlay({
    required this.active,
    required this.layout,
    required this.settings,
    required this.manifest,
    required this.currentPageIndex,
    required this.displaySettings,
    required this.volumeKeyPaging,
    required this.onClose,
    required this.onCatalogNodeTap,
    required this.onDisplaySettingsChanged,
    required this.onVolumeKeyPagingChanged,
    this.bookmarks = const [],
    this.onBookmarkTap,
    this.onBookmarkDelete,
    this.effectiveRtl,
    this.isLightCanvas = false,
    this.bookTitle,
    super.key,
  });

  final ReaderPanelType active;
  final ReaderControlLayout layout;
  final ReaderViewSettings settings;
  final ComicManifest manifest;
  final int currentPageIndex;
  final ComicReaderDisplaySettings displaySettings;
  final bool volumeKeyPaging;
  final VoidCallback onClose;
  final ValueChanged<ComicCatalogNode> onCatalogNodeTap;
  final ValueChanged<ComicReaderDisplaySettings> onDisplaySettingsChanged;
  final ValueChanged<bool> onVolumeKeyPagingChanged;
  final List<ReaderBookmark> bookmarks;
  final ValueChanged<ReaderBookmark>? onBookmarkTap;
  final ValueChanged<ReaderBookmark>? onBookmarkDelete;
  final bool? effectiveRtl;
  final bool isLightCanvas;
  final String? bookTitle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // 漫画抽屉严格联动漫画画布外观（浅色纸底 ↔ 深色影院），与电子书阅读主题相互隔离。
    final activePalette =
        isLightCanvas
            ? ReaderReadingPalette.comicLight
            : ReaderReadingPalette.dark;
    final panelSettings = settings.copyWith(
      paletteId:
          isLightCanvas
              ? ReaderReadingPalette.light.id
              : ReaderReadingPalette.dark.id,
      autoNight: false,
    );
    final title = switch (active) {
      ReaderPanelType.contents => l10n.readerTableOfContents,
      ReaderPanelType.annotations => l10n.readerBookmarksTab(bookmarks.length),
      ReaderPanelType.settings => l10n.readerSettingsTitle,
      _ => l10n.readerShortcutsTitle,
    };
    final child = switch (active) {
      ReaderPanelType.contents => ComicCatalogPanel(
        key: const ValueKey('comic-panel-contents'),
        manifest: manifest,
        currentPageIndex: currentPageIndex,
        settings: panelSettings,
        onNodeTap: onCatalogNodeTap,
      ),
      ReaderPanelType.annotations => ComicBookmarksPanel(
        key: const ValueKey('comic-panel-bookmarks'),
        bookmarks: bookmarks,
        currentPageIndex: currentPageIndex,
        totalPages: manifest.totalPages,
        settings: panelSettings,
        onBookmarkTap: onBookmarkTap ?? (_) {},
        onBookmarkDelete: onBookmarkDelete ?? (_) {},
      ),
      ReaderPanelType.settings => ComicReaderSettingsPanel(
        key: const ValueKey('comic-panel-settings'),
        displaySettings: displaySettings,
        themeSettings: panelSettings,
        palette: activePalette,
        onChanged: onDisplaySettingsChanged,
        volumeKeyPaging: volumeKeyPaging,
        onVolumeKeyPagingChanged: onVolumeKeyPagingChanged,
        effectiveRtl: effectiveRtl,
        mobile: shouldUseResponsiveMobileShell(
          mobilePlatform: isMobilePlatform,
          width: MediaQuery.sizeOf(context).width,
        ),
      ),
      _ => ReaderShortcutPanel(
        key: const ValueKey('comic-panel-shortcuts'),
        settings: panelSettings,
        isComic: true,
      ),
    };

    // 仅桌面端走 DesktopReaderPopover；移动/平板（含独立推入的全屏漫画页）统一交由
    // ReaderAdaptivePanelOverlay，让平板右侧悬浮抽屉遵循当前漫画亮暗画布与安全区。
    final useMobileShell = shouldUseResponsiveMobileShell(
      mobilePlatform: isMobilePlatform,
      width: MediaQuery.sizeOf(context).width,
    );
    if (layout.density != ReaderControlDensity.compact && !useMobileShell) {
      final width = switch (active) {
        ReaderPanelType.contents => 340.0,
        ReaderPanelType.annotations => 340.0,
        ReaderPanelType.settings => 352.0,
        _ => 380.0,
      };
      return DesktopReaderPopover(
        width: width,
        eyebrow: title,
        onDismissOutside: onClose,
        child: child,
      );
    }

    return ReaderAdaptivePanelOverlay(
      title: title,
      eyebrow: bookTitle,
      settings: panelSettings,
      layout: layout,
      shrinkWrapHeight: active == ReaderPanelType.settings,
      forcedPalette: activePalette,
      onClose: onClose,
      child: child,
    );
  }
}
