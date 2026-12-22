part of 'comic_reader_overlays.dart';

/// 漫画阅读器的统一响应式顶部控制栏。
///
/// 桌面端对齐统一 `.bk-top` 64px 样式，底层铺设全宽 `DesktopWindowDragRegion` 支持任意空白区
/// 窗口拖拽与双击最大化；展示正确漫画书名 `bookTitle`、页码副标题、`Book / Swipe / Scroll`
/// 三模式胶囊、目录、书签切换、书签列表计数角标、旋转 90° 快捷按钮与设置；
/// 展开右侧 `DesktopReaderPopover` 抽屉时顶栏保持可见支持一键切换面板。
class ComicReaderTopBar extends StatelessWidget {
  const ComicReaderTopBar({
    required this.catalogTitle,
    required this.isPageMode,
    required this.settings,
    required this.onBack,
    required this.onShowContents,
    required this.onShowSettings,
    required this.onShowShortcuts,
    this.onSwitchReadingMode,
    this.visible = true,
    this.bookTitle,
    this.pageSubtitle,
    this.readingMode,
    this.onSelectReadingMode,
    this.isBookmarked = false,
    this.bookmarkCount = 0,
    this.onToggleBookmark,
    this.onShowBookmarks,
    this.onRotatePage,
    this.activePanel,
    this.onHoverChanged,
    super.key,
  });

  final String catalogTitle;
  final bool isPageMode;
  final ReaderViewSettings settings;
  final VoidCallback onBack;
  final VoidCallback onShowContents;
  final VoidCallback onShowSettings;
  final VoidCallback onShowShortcuts;
  final VoidCallback? onSwitchReadingMode;

  /// 控件条显隐：子树常驻语义树，隐藏时仅淡出并屏蔽指针。
  final bool visible;

  /// 漫画正式书名（`item.title`）；缺省时回退 `catalogTitle`。
  final String? bookTitle;

  /// 页码副标题（如 `Page 3 of 42` 或 `Pages 4–5 of 42`）。
  final String? pageSubtitle;

  /// 当前阅读模式键：`book` / `page` / `scroll`。
  final String? readingMode;

  /// 统一三模式切换回调（桌面端优先显示 `Book / Swipe / Scroll` 胶囊）。
  final ValueChanged<String>? onSelectReadingMode;

  /// 当前页是否已加书签。
  final bool isBookmarked;

  /// 漫画书签总数（用于书签列表按钮角标）。
  final int bookmarkCount;

  /// 当前页一键添加/取消书签。
  final VoidCallback? onToggleBookmark;

  /// 打开漫画书签列表抽屉。
  final VoidCallback? onShowBookmarks;

  /// 顶栏快捷旋转当前页 90°。
  final VoidCallback? onRotatePage;

  /// 当前激活的右侧抽屉类型（用于高亮对应顶栏图标）。
  final ReaderPanelType? activePanel;
  final ValueChanged<bool>? onHoverChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final rotateLabel = isZh ? '旋转 90°' : 'Rotate 90°';
    final resolvedTitle =
        (bookTitle?.trim().isNotEmpty == true)
            ? bookTitle!.trim()
            : catalogTitle;
    final effectiveMode = readingMode ?? (isPageMode ? 'page' : 'scroll');
    // 原型 comic.css:2-6：漫画阅读器恒为影院暗色桌面，顶栏恒用白色系墨色与深色渐变，不受纸感/浅色阅读主题干扰。
    const bookMode = true;
    final foreground = settings.bookDeskTextColor;
    final muted = settings.bookDeskTextColor.withValues(alpha: 0.62);

    final isMacOS = Theme.of(context).platform == TargetPlatform.macOS;
    const overlayStyle = SystemUiOverlayStyle.light;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayStyle,
        child: Stack(
          children: [
            if (isDesktopPlatform && !visible)
              Positioned(
                top: 0,
                left: isMacOS ? 80 : 0,
                right: 0,
                height: 46,
                child: const DesktopWindowDragRegion(
                  behavior: HitTestBehavior.translucent,
                  child: SizedBox.expand(),
                ),
              ),
            IgnorePointer(
              ignoring: !visible,
              child: MouseRegion(
                onEnter: (_) => onHoverChanged?.call(true),
                onExit: (_) => onHoverChanged?.call(false),
                child: AnimatedContainer(
                  duration: MotionToken.reduced(
                    context,
                    MotionToken.pageSwitch,
                  ),
                  curve: Curves.easeOutCubic,
                  transform: Matrix4.translationValues(0, visible ? 0 : -8, 0),
                  child: AnimatedOpacity(
                    opacity: visible ? 1 : 0,
                    duration: MotionToken.reduced(
                      context,
                      MotionToken.pageSwitch,
                    ),
                    curve: Curves.easeOutCubic,
                    alwaysIncludeSemantics: true,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.82),
                            Colors.black.withValues(alpha: 0),
                          ],
                          stops: const [0.58, 1],
                        ),
                      ),
                      child: SafeArea(
                        bottom: false,
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final layout = ReaderControlLayout.resolve(
                              viewport: Size(
                                constraints.maxWidth,
                                MediaQuery.sizeOf(context).height,
                              ),
                              fontSize: AppTypography.titleMedium,
                            );
                            final compact =
                                MobileShellScope.isHosted(context) ||
                                constraints.maxWidth < 1200 ||
                                layout.density == ReaderControlDensity.compact;
                            final iconOnlyModes = constraints.maxWidth < 960;

                            if (compact) {
                              final btnBg = foreground.withValues(alpha: 0.08);
                              final btnBorder = foreground.withValues(
                                alpha: 0.14,
                              );
                              return SizedBox(
                                height: 64,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      Align(
                                        alignment: Alignment.centerLeft,
                                        child: Tooltip(
                                          message: l10n.coreBack,
                                          child: Material(
                                            color: btnBg,
                                            shape: CircleBorder(
                                              side: BorderSide(
                                                color: btnBorder,
                                              ),
                                            ),
                                            clipBehavior: Clip.antiAlias,
                                            child: InkWell(
                                              onTap: onBack,
                                              child: SizedBox.square(
                                                dimension: 42,
                                                child: Icon(
                                                  Icons.chevron_left_rounded,
                                                  size: 24,
                                                  color: foreground,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 54,
                                        ),
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              resolvedTitle,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                color: foreground,
                                                fontFamily:
                                                    AppTypography.serifFamily,
                                                fontFamilyFallback:
                                                    AppTypography
                                                        .serifFamilyFallback,
                                                fontSize:
                                                    AppTypography.titleMedium,
                                                fontWeight: FontWeight.w500,
                                                height: 1.2,
                                              ),
                                            ),
                                            if (pageSubtitle != null &&
                                                pageSubtitle!.isNotEmpty)
                                              Text(
                                                pageSubtitle!,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                textAlign: TextAlign.center,
                                                style: TextStyle(
                                                  color: muted,
                                                  fontSize:
                                                      AppTypography.labelMicro,
                                                  height: 1.3,
                                                  fontFeatures: const [
                                                    FontFeature.tabularFigures(),
                                                  ],
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: Tooltip(
                                          message: l10n.readerSettingsTitle,
                                          child: Material(
                                            color: btnBg,
                                            shape: CircleBorder(
                                              side: BorderSide(
                                                color: btnBorder,
                                              ),
                                            ),
                                            clipBehavior: Clip.antiAlias,
                                            child: InkWell(
                                              onTap: onShowSettings,
                                              child: SizedBox.square(
                                                dimension: 42,
                                                child: Center(
                                                  child: OmniIcon(
                                                    icon: OmniIcons.type,
                                                    size: 18,
                                                    color: foreground,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }

                            return SizedBox(
                              height: 64,
                              child: Stack(
                                children: [
                                  // 64px 全宽底层窗口拖拽区：任意空白区均可拖拽与双击最大化，
                                  // 上层按钮与模式胶囊作为独立兄弟节点保持 0ms 响应；opaque 防止双击穿透触发底图缩放。
                                  const Positioned.fill(
                                    child: DesktopWindowDragRegion(
                                      behavior: HitTestBehavior.opaque,
                                      child: SizedBox.expand(),
                                    ),
                                  ),
                                  Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: compact ? 8 : 20,
                                    ),
                                    child: Row(
                                      children: [
                                        const DesktopMacOsTrafficLightGap(),
                                        _ComicDesktopIconButton(
                                          icon: Icons.chevron_left_rounded,
                                          tooltip: l10n.coreBack,
                                          foreground: foreground,
                                          accent: settings.accentColor,
                                          bookMode: bookMode,
                                          large: true,
                                          onPressed: onBack,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: IgnorePointer(
                                            child: SizedBox(
                                              height: 64,
                                              child: Align(
                                                alignment: Alignment.centerLeft,
                                                child: ConstrainedBox(
                                                  constraints: BoxConstraints(
                                                    maxWidth:
                                                        iconOnlyModes
                                                            ? 200
                                                            : 320,
                                                  ),
                                                  child: Column(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        resolvedTitle,
                                                        maxLines: 1,
                                                        overflow:
                                                            TextOverflow
                                                                .ellipsis,
                                                        style: TextStyle(
                                                          color: foreground,
                                                          fontFamily:
                                                              AppTypography
                                                                  .serifFamily,
                                                          fontFamilyFallback:
                                                              AppTypography
                                                                  .serifFamilyFallback,
                                                          fontSize:
                                                              17, // ignore: font_size_whitelist
                                                          fontWeight:
                                                              FontWeight.w400,
                                                          height: 1.25,
                                                        ),
                                                      ),
                                                      if (pageSubtitle !=
                                                              null &&
                                                          pageSubtitle!
                                                              .isNotEmpty)
                                                        Text(
                                                          pageSubtitle!,
                                                          maxLines: 1,
                                                          overflow:
                                                              TextOverflow
                                                                  .ellipsis,
                                                          style: TextStyle(
                                                            color: muted,
                                                            fontSize:
                                                                12, // ignore: font_size_whitelist
                                                            height: 1.3,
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
                                          ),
                                        ),
                                        if (!compact &&
                                            onSelectReadingMode != null) ...[
                                          _ComicModeCapsule(
                                            mode: effectiveMode,
                                            foreground: foreground,
                                            bookMode: bookMode,
                                            iconOnly: iconOnlyModes,
                                            onSelected: onSelectReadingMode!,
                                          ),
                                          const SizedBox(width: 10),
                                        ] else if (onSwitchReadingMode !=
                                            null) ...[
                                          _ComicDesktopIconButton(
                                            icon:
                                                isPageMode
                                                    ? Icons.swap_vert_rounded
                                                    : Icons.swap_horiz_rounded,
                                            tooltip:
                                                isPageMode
                                                    ? l10n.readerComicModeScroll
                                                    : l10n.readerComicModePage,
                                            foreground: foreground,
                                            accent: settings.accentColor,
                                            bookMode: bookMode,
                                            onPressed: onSwitchReadingMode,
                                          ),
                                          const SizedBox(width: 4),
                                        ],
                                        if (!compact) ...[
                                          _ComicDesktopIconButton(
                                            icon: Icons.toc_rounded,
                                            tooltip:
                                                '${l10n.readerTableOfContents} (T)',
                                            foreground: foreground,
                                            accent: settings.accentColor,
                                            bookMode: bookMode,
                                            selected:
                                                activePanel ==
                                                ReaderPanelType.contents,
                                            onPressed: onShowContents,
                                          ),
                                          if (onToggleBookmark != null) ...[
                                            const SizedBox(width: 4),
                                            _ComicDesktopIconButton(
                                              icon:
                                                  isBookmarked
                                                      ? Icons.bookmark_rounded
                                                      : Icons
                                                          .bookmark_border_rounded,
                                              tooltip:
                                                  isBookmarked
                                                      ? l10n
                                                          .readerRemoveBookmark
                                                      : l10n.readerAddBookmark,
                                              foreground: foreground,
                                              accent: settings.accentColor,
                                              bookMode: bookMode,
                                              selected: isBookmarked,
                                              onPressed: onToggleBookmark,
                                            ),
                                          ],
                                          if (onShowBookmarks != null) ...[
                                            const SizedBox(width: 4),
                                            Stack(
                                              clipBehavior: Clip.none,
                                              children: [
                                                _ComicDesktopIconButton(
                                                  icon:
                                                      Icons.bookmarks_outlined,
                                                  tooltip: l10n
                                                      .readerBookmarksTab(
                                                        bookmarkCount,
                                                      ),
                                                  foreground: foreground,
                                                  accent: settings.accentColor,
                                                  bookMode: bookMode,
                                                  selected:
                                                      activePanel ==
                                                      ReaderPanelType
                                                          .annotations,
                                                  onPressed: onShowBookmarks,
                                                ),
                                                if (bookmarkCount > 0)
                                                  Positioned(
                                                    top: -2,
                                                    right: -2,
                                                    child: IgnorePointer(
                                                      child: Container(
                                                        constraints:
                                                            const BoxConstraints(
                                                              minWidth: 16,
                                                            ),
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 4,
                                                              vertical: 1,
                                                            ),
                                                        decoration: BoxDecoration(
                                                          color:
                                                              settings
                                                                  .accentColor,
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                99,
                                                              ),
                                                        ),
                                                        child: Text(
                                                          bookmarkCount > 99
                                                              ? '99+'
                                                              : '$bookmarkCount',
                                                          textAlign:
                                                              TextAlign.center,
                                                          style: const TextStyle(
                                                            color:
                                                                ReaderReadingPalette
                                                                    .onAccentInk,
                                                            fontSize:
                                                                10, // ignore: font_size_whitelist
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            height: 1.15,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ],
                                          if (onRotatePage != null) ...[
                                            const SizedBox(width: 4),
                                            _ComicDesktopIconButton(
                                              icon: Icons.rotate_right_rounded,
                                              tooltip: rotateLabel,
                                              foreground: foreground,
                                              accent: settings.accentColor,
                                              bookMode: bookMode,
                                              onPressed: onRotatePage,
                                            ),
                                          ],
                                          const SizedBox(width: 4),
                                          _ComicDesktopIconButton(
                                            icon: Icons.tune_rounded,
                                            tooltip: l10n.readerSettingsTitle,
                                            foreground: foreground,
                                            accent: settings.accentColor,
                                            bookMode: bookMode,
                                            selected:
                                                activePanel ==
                                                ReaderPanelType.settings,
                                            onPressed: onShowSettings,
                                          ),
                                          if (layout.density ==
                                                  ReaderControlDensity
                                                      .expanded &&
                                              PlatformCapabilities.current()
                                                  .supportsPhysicalKeyboard) ...[
                                            const SizedBox(width: 4),
                                            _ComicDesktopIconButton(
                                              icon: Icons.keyboard_rounded,
                                              tooltip:
                                                  l10n.readerShortcutsTitle,
                                              foreground: foreground,
                                              accent: settings.accentColor,
                                              bookMode: bookMode,
                                              selected:
                                                  activePanel ==
                                                  ReaderPanelType.shortcuts,
                                              onPressed: onShowShortcuts,
                                            ),
                                          ],
                                        ],
                                        if (compact)
                                          PopupMenuButton<_ComicTopAction>(
                                            tooltip:
                                                MaterialLocalizations.of(
                                                  context,
                                                ).moreButtonTooltip,
                                            color: settings.controlSurfaceColor,
                                            icon: Icon(
                                              Icons.more_vert_rounded,
                                              color: foreground,
                                            ),
                                            onSelected: (action) {
                                              switch (action) {
                                                case _ComicTopAction.contents:
                                                  onShowContents();
                                                  return;
                                                case _ComicTopAction.bookmark:
                                                  onToggleBookmark?.call();
                                                  return;
                                                case _ComicTopAction.bookmarks:
                                                  onShowBookmarks?.call();
                                                  return;
                                                case _ComicTopAction.rotate:
                                                  onRotatePage?.call();
                                                  return;
                                                case _ComicTopAction.settings:
                                                  onShowSettings();
                                                  return;
                                                case _ComicTopAction.shortcuts:
                                                  onShowShortcuts();
                                                  return;
                                              }
                                            },
                                            itemBuilder:
                                                (context) => [
                                                  _menuItem(
                                                    _ComicTopAction.contents,
                                                    Icons.toc_rounded,
                                                    l10n.readerTableOfContents,
                                                  ),
                                                  if (onToggleBookmark != null)
                                                    _menuItem(
                                                      _ComicTopAction.bookmark,
                                                      isBookmarked
                                                          ? Icons
                                                              .bookmark_rounded
                                                          : Icons
                                                              .bookmark_border_rounded,
                                                      isBookmarked
                                                          ? l10n
                                                              .readerRemoveBookmark
                                                          : l10n
                                                              .readerAddBookmark,
                                                    ),
                                                  if (onShowBookmarks != null)
                                                    _menuItem(
                                                      _ComicTopAction.bookmarks,
                                                      Icons.bookmarks_outlined,
                                                      l10n.readerBookmarksTab(
                                                        bookmarkCount,
                                                      ),
                                                    ),
                                                  if (onRotatePage != null)
                                                    _menuItem(
                                                      _ComicTopAction.rotate,
                                                      Icons
                                                          .rotate_right_rounded,
                                                      rotateLabel,
                                                    ),
                                                  _menuItem(
                                                    _ComicTopAction.settings,
                                                    Icons.tune_rounded,
                                                    l10n.readerSettingsTitle,
                                                  ),
                                                  if (PlatformCapabilities.current()
                                                      .supportsPhysicalKeyboard)
                                                    _menuItem(
                                                      _ComicTopAction.shortcuts,
                                                      Icons.keyboard_rounded,
                                                      l10n.readerShortcutsTitle,
                                                    ),
                                                ],
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  PopupMenuItem<_ComicTopAction> _menuItem(
    _ComicTopAction value,
    IconData icon,
    String label,
  ) {
    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 20, color: settings.onSurfaceVariantColor),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: settings.onSurfaceColor),
            ),
          ),
        ],
      ),
    );
  }
}

enum _ComicTopAction {
  contents,
  bookmark,
  bookmarks,
  rotate,
  settings,
  shortcuts,
}
