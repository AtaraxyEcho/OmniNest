import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/widgets/desktop_window_controls.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/mobile_shell/mobile_shell_form.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/core/widgets/app_slider.dart';
import 'package:omninest/features/reader/domain/comic_models.dart';
import 'package:omninest/features/reader/domain/comic_reader_display_settings.dart';
import 'package:omninest/features/reader/domain/reader_bookmark.dart';
import 'package:omninest/features/reader/presentation/widgets/comic_catalog_tree.dart';
import 'package:omninest/features/reader/presentation/widgets/comic_reader_settings_panel.dart';
import 'package:omninest/features/reader/presentation/widgets/desktop_reader_popover.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_adaptive_panel.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_control_layout.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_panel_coordinator.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_reading_palette.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_shortcut_panel.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';
import 'package:omninest/platform/platform_capabilities.dart';

import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/omni_icons.dart';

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
    this.isLightCanvas = false,
    this.isRtl = false,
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

  /// 漫画画布是否为浅色纸底模式（控制顶栏渐变、状态栏文字极性与图标墨色）。
  final bool isLightCanvas;

  /// 当前是否启用日漫从右向左阅读方向（在紧凑顶栏展示轻量徽标）。
  final bool isRtl;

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
    final lightPalette = ReaderReadingPalette.comicLight;
    final bookMode = !isLightCanvas;
    final foreground =
        isLightCanvas ? lightPalette.onSurface : settings.bookDeskTextColor;
    final muted =
        isLightCanvas
            ? lightPalette.onSurfaceVariant
            : settings.bookDeskTextColor.withValues(alpha: 0.62);
    final accentInk =
        isLightCanvas ? lightPalette.accent : ReaderReadingPalette.dark.accent;

    final isMacOS = Theme.of(context).platform == TargetPlatform.macOS;
    final overlayStyle =
        isLightCanvas ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light;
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
                          colors:
                              isLightCanvas
                                  ? [
                                    lightPalette.surface.withValues(
                                      alpha: 0.96,
                                    ),
                                    lightPalette.surface.withValues(alpha: 0),
                                  ]
                                  : [
                                    Colors.black.withValues(alpha: 0.80),
                                    Colors.black.withValues(alpha: 0),
                                  ],
                          stops: const [0.60, 1],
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
                              final btnBg =
                                  isLightCanvas
                                      ? lightPalette.elevated
                                      : Colors.white.withValues(alpha: 0.14);
                              final btnBorder =
                                  isLightCanvas
                                      ? lightPalette.line
                                      : Colors.white.withValues(alpha: 0.22);
                              final activeFill =
                                  isLightCanvas ? foreground : Colors.white;
                              final activeFg =
                                  isLightCanvas
                                      ? lightPalette.elevated
                                      : ReaderReadingPalette.onAccentInk;
                              final isTabletBar = constraints.maxWidth >= 700;
                              final hasBookmarkAction =
                                  onToggleBookmark != null;
                              // 对齐底栏 ReaderControlDensity.medium (>= 600dp 隐藏底栏目录钮)，
                              // 600-699dp 横屏手机/折叠屏由顶栏承接目录入口，避免按钮真空。
                              final hasContentsAction =
                                  constraints.maxWidth >= 600;
                              final btnDim = isTabletBar ? 44.0 : 40.0;
                              const backDim = 48.0;
                              final actionCount =
                                  1 +
                                  (hasBookmarkAction ? 1 : 0) +
                                  (hasContentsAction ? 1 : 0);
                              final rightInset = actionCount * (btnDim + 8) + 8;
                              final subtitleLine =
                                  pageSubtitle != null &&
                                          pageSubtitle!.isNotEmpty
                                      ? (isRtl
                                          ? '$pageSubtitle · R→L'
                                          : pageSubtitle!)
                                      : null;
                              return SizedBox(
                                height: 64,
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: isTabletBar ? 24 : 14,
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
                                            elevation: isLightCanvas ? 1.5 : 0,
                                            shadowColor: lightPalette.shadow,
                                            shape: CircleBorder(
                                              side: BorderSide(
                                                color: btnBorder,
                                              ),
                                            ),
                                            clipBehavior: Clip.antiAlias,
                                            child: InkWell(
                                              onTap: onBack,
                                              child: SizedBox.square(
                                                dimension: backDim,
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
                                        padding: EdgeInsets.only(
                                          left: backDim + 12,
                                          right: rightInset,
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
                                            if (subtitleLine != null)
                                              Text(
                                                subtitleLine,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                textAlign: TextAlign.center,
                                                style: TextStyle(
                                                  color:
                                                      isRtl ? accentInk : muted,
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
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (hasContentsAction) ...[
                                              Tooltip(
                                                message:
                                                    l10n.readerTableOfContents,
                                                child: Material(
                                                  color:
                                                      activePanel ==
                                                              ReaderPanelType
                                                                  .contents
                                                          ? activeFill
                                                          : btnBg,
                                                  elevation:
                                                      isLightCanvas ? 1.5 : 0,
                                                  shadowColor:
                                                      lightPalette.shadow,
                                                  shape: CircleBorder(
                                                    side: BorderSide(
                                                      color:
                                                          activePanel ==
                                                                  ReaderPanelType
                                                                      .contents
                                                              ? Colors
                                                                  .transparent
                                                              : btnBorder,
                                                    ),
                                                  ),
                                                  clipBehavior: Clip.antiAlias,
                                                  child: InkWell(
                                                    onTap: onShowContents,
                                                    child: SizedBox.square(
                                                      dimension: btnDim,
                                                      child: Center(
                                                        child: OmniIcon(
                                                          icon: OmniIcons.list,
                                                          size: 18,
                                                          color:
                                                              activePanel ==
                                                                      ReaderPanelType
                                                                          .contents
                                                                  ? activeFg
                                                                  : foreground,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                            ],
                                            if (hasBookmarkAction) ...[
                                              Tooltip(
                                                message:
                                                    isBookmarked
                                                        ? l10n
                                                            .readerRemoveBookmark
                                                        : l10n
                                                            .readerAddBookmark,
                                                child: Material(
                                                  color:
                                                      isBookmarked
                                                          ? activeFill
                                                          : btnBg,
                                                  elevation:
                                                      isLightCanvas ? 1.5 : 0,
                                                  shadowColor:
                                                      lightPalette.shadow,
                                                  shape: CircleBorder(
                                                    side: BorderSide(
                                                      color:
                                                          isBookmarked
                                                              ? Colors
                                                                  .transparent
                                                              : btnBorder,
                                                    ),
                                                  ),
                                                  clipBehavior: Clip.antiAlias,
                                                  child: InkWell(
                                                    onTap: onToggleBookmark,
                                                    onLongPress:
                                                        onShowBookmarks,
                                                    child: SizedBox.square(
                                                      dimension: btnDim,
                                                      child: Center(
                                                        child: OmniIcon(
                                                          icon:
                                                              OmniIcons
                                                                  .bookmark,
                                                          size: 18,
                                                          filled: isBookmarked,
                                                          color:
                                                              isBookmarked
                                                                  ? activeFg
                                                                  : foreground,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                            ],
                                            Tooltip(
                                              message: l10n.readerSettingsTitle,
                                              child: Material(
                                                color:
                                                    activePanel ==
                                                            ReaderPanelType
                                                                .settings
                                                        ? activeFill
                                                        : btnBg,
                                                elevation:
                                                    isLightCanvas ? 1.5 : 0,
                                                shadowColor:
                                                    lightPalette.shadow,
                                                shape: CircleBorder(
                                                  side: BorderSide(
                                                    color:
                                                        activePanel ==
                                                                ReaderPanelType
                                                                    .settings
                                                            ? Colors.transparent
                                                            : btnBorder,
                                                  ),
                                                ),
                                                clipBehavior: Clip.antiAlias,
                                                child: InkWell(
                                                  onTap: onShowSettings,
                                                  child: SizedBox.square(
                                                    dimension: btnDim,
                                                    child: Center(
                                                      child: OmniIcon(
                                                        icon: OmniIcons.type,
                                                        size: 18,
                                                        color:
                                                            activePanel ==
                                                                    ReaderPanelType
                                                                        .settings
                                                                ? activeFg
                                                                : foreground,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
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

/// 统一三模式滑动胶囊（Book / Swipe / Scroll）。
class _ComicModeCapsule extends StatelessWidget {
  const _ComicModeCapsule({
    required this.mode,
    required this.foreground,
    required this.bookMode,
    required this.iconOnly,
    required this.onSelected,
  });

  final String mode;
  final Color foreground;
  final bool bookMode;
  final bool iconOnly;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final background =
        bookMode
            ? Colors.white.withValues(alpha: 0.08)
            : foreground.withValues(alpha: 0.08);
    final line =
        bookMode
            ? Colors.white.withValues(alpha: 0.12)
            : foreground.withValues(alpha: 0.12);
    final activeBg =
        bookMode
            ? Colors.white.withValues(alpha: 0.20)
            : foreground.withValues(alpha: 0.14);
    final options = [
      ('book', l10n.readerModeBook, Icons.auto_stories_outlined),
      ('page', l10n.readerModeSwipe, Icons.swap_horiz_rounded),
      ('scroll', l10n.readerModeScroll, Icons.view_stream_outlined),
    ];
    final activeIndex = mode == 'scroll' ? 2 : (mode == 'page' ? 1 : 0);
    final tabWidth = iconOnly ? 34.0 : 72.0;
    final slideDur = MotionToken.reduced(
      context,
      const Duration(milliseconds: 220),
    );

    return AnimatedContainer(
      duration: slideDur,
      height: 36,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: background,
        border: Border.all(color: line),
        borderRadius: BorderRadius.circular(11),
      ),
      child: SizedBox(
        width: tabWidth * options.length,
        height: 28,
        child: Stack(
          children: [
            AnimatedPositioned(
              duration: slideDur,
              curve: const Cubic(0.22, 1.0, 0.36, 1.0),
              left: activeIndex * tabWidth,
              top: 0,
              bottom: 0,
              width: tabWidth,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: activeBg,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            Row(
              children: [
                for (final (id, label, icon) in options)
                  SizedBox(
                    width: tabWidth,
                    child: Tooltip(
                      message: label,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: () => onSelected(id),
                          behavior: HitTestBehavior.opaque,
                          child: SizedBox(
                            height: 28,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  icon,
                                  size: 14,
                                  color:
                                      mode == id
                                          ? foreground
                                          : foreground.withValues(alpha: 0.65),
                                ),
                                if (!iconOnly) ...[
                                  const SizedBox(width: 5),
                                  Text(
                                    label,
                                    style: TextStyle(
                                      color:
                                          mode == id
                                              ? foreground
                                              : foreground.withValues(
                                                alpha: 0.65,
                                              ),
                                      fontSize:
                                          12.5, // ignore: font_size_whitelist
                                      fontWeight:
                                          mode == id
                                              ? FontWeight.w600
                                              : FontWeight.w400,
                                    ),
                                  ),
                                ],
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
        ),
      ),
    );
  }
}

class _ComicDesktopIconButton extends StatefulWidget {
  const _ComicDesktopIconButton({
    required this.icon,
    required this.tooltip,
    required this.foreground,
    required this.accent,
    required this.bookMode,
    required this.onPressed,
    this.selected = false,
    this.large = false,
  });

  final IconData icon;
  final String tooltip;
  final Color foreground;
  final Color accent;
  final bool bookMode;
  final VoidCallback? onPressed;
  final bool selected;
  final bool large;

  @override
  State<_ComicDesktopIconButton> createState() =>
      _ComicDesktopIconButtonState();
}

class _ComicDesktopIconButtonState extends State<_ComicDesktopIconButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final hoverBg =
        widget.bookMode
            ? Colors.white.withValues(alpha: 0.12)
            : widget.foreground.withValues(alpha: 0.10);
    final selectedBg =
        widget.bookMode
            ? widget.accent.withValues(alpha: 0.18)
            : widget.accent.withValues(alpha: 0.14);
    final bg =
        !enabled
            ? Colors.transparent
            : widget.selected
            ? selectedBg
            : _hovered
            ? hoverBg
            : Colors.transparent;
    final fg =
        !enabled
            ? widget.foreground.withValues(alpha: 0.35)
            : widget.selected
            ? widget.accent
            : _hovered
            ? widget.foreground
            : widget.foreground.withValues(alpha: 0.84);
    final side = widget.large ? 40.0 : 34.0;
    final radius = widget.large ? 12.0 : 9.0;

    return Tooltip(
      message: widget.tooltip,
      child: Semantics(
        button: true,
        selected: widget.selected,
        label: widget.tooltip,
        child: MouseRegion(
          cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            onTap: widget.onPressed,
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: MotionToken.resolve(context, MotionToken.fast),
              width: side,
              height: side,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(radius),
              ),
              child: Center(
                child: _buildComicButtonGlyph(
                  context,
                  icon: widget.icon,
                  size: widget.large ? 22 : 18,
                  color: fg,
                  filled: widget.selected,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 漫画阅读器的统一底部控制栏（对齐 `.bk-foot` 单行居中样式，RTL 自动反转进度条，
/// 支持拖动进度条实时预览页码区间与百分比，双页显示 `Pages X–Y of TOTAL`）。
class ComicReaderBottomBar extends StatefulWidget {
  const ComicReaderBottomBar({
    required this.currentPageIndex,
    required this.totalPages,
    required this.isPageMode,
    required this.settings,
    required this.onPrevious,
    required this.onNext,
    required this.onSeek,
    required this.onShowContents,
    this.onSwitchReadingMode,
    this.visible = true,
    this.isLightCanvas = false,
    this.isRtl = false,
    this.isDualPage = false,
    this.visibleEndPageIndex,
    this.resolvePreviewPageRange,
    this.previewThumbnailBuilder,
    this.zoomScale = 1.0,
    this.onResetZoom,
    this.onHoverChanged,
    super.key,
  });

  final int currentPageIndex;
  final int totalPages;
  final bool isPageMode;
  final ReaderViewSettings settings;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final ValueChanged<int> onSeek;
  final VoidCallback onShowContents;
  final VoidCallback? onSwitchReadingMode;

  /// 控件条显隐：子树常驻语义树，隐藏时仅淡出并屏蔽指针。
  final bool visible;

  /// 漫画画布是否为浅色纸底模式（控制底栏渐变、按钮与进度文字极性）。
  final bool isLightCanvas;

  /// RTL 日漫模式：自动反转进度条方向（`TextDirection.rtl`）。
  final bool isRtl;

  /// 双页模式：显示 `Pages X–Y of TOTAL`。
  final bool isDualPage;

  /// 当前跨页可见末页索引（0-based）。
  final int? visibleEndPageIndex;

  /// 拖动预览页码解析为所在跨页槽的起止页索引，保持与静止态双页区间口径完全一致。
  final ({int start, int end}) Function(int pageIndex)? resolvePreviewPageRange;

  /// 拖动进度条气泡中的 72px 页面缩略图构造器（对齐原型 Comic.tsx:125, comic.css:31-33）。
  final Widget Function(int pageIndex)? previewThumbnailBuilder;

  /// 当前缩放倍率（> 1.02 时展示可点击复位徽标）。
  final double zoomScale;
  final VoidCallback? onResetZoom;
  final ValueChanged<bool>? onHoverChanged;

  @override
  State<ComicReaderBottomBar> createState() => _ComicReaderBottomBarState();
}

class _ComicReaderBottomBarState extends State<ComicReaderBottomBar> {
  int? _previewPageIndex;

  @override
  void didUpdateWidget(ComicReaderBottomBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.totalPages != widget.totalPages) {
      _previewPageIndex = null;
    }
  }

  void _handlePreviewChanged(int? pageIndex) {
    if (_previewPageIndex != pageIndex) {
      setState(() => _previewPageIndex = pageIndex);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final totalPages = widget.totalPages;
    final maxPage = totalPages <= 1 ? 1.0 : (totalPages - 1).toDouble();
    final settings = widget.settings;
    final lightPalette = ReaderReadingPalette.comicLight;
    final isLightCanvas = widget.isLightCanvas;
    final barForeground =
        isLightCanvas ? lightPalette.onSurface : settings.bookDeskTextColor;
    final textColor =
        isLightCanvas
            ? lightPalette.onSurfaceVariant
            : settings.bookDeskTextColor.withValues(alpha: 0.82);
    final barAccent =
        isLightCanvas ? lightPalette.accent : ReaderReadingPalette.dark.accent;
    final isPreviewing = _previewPageIndex != null;
    final clampedRaw =
        (_previewPageIndex ?? widget.currentPageIndex)
            .clamp(0, math.max(0, totalPages - 1))
            .toInt();
    final int displayStartIndex;
    final int displayEndIndex;
    if (isPreviewing) {
      final range = widget.resolvePreviewPageRange?.call(clampedRaw);
      displayStartIndex =
          (range?.start ?? clampedRaw)
              .clamp(0, math.max(0, totalPages - 1))
              .toInt();
      displayEndIndex =
          math
              .max(displayStartIndex, range?.end ?? clampedRaw)
              .clamp(0, math.max(0, totalPages - 1))
              .toInt();
    } else {
      displayStartIndex = clampedRaw;
      displayEndIndex =
          math
              .max(
                displayStartIndex,
                widget.visibleEndPageIndex ?? displayStartIndex,
              )
              .clamp(0, math.max(0, totalPages - 1))
              .toInt();
    }
    final showDualRange =
        (isPreviewing
            ? widget.resolvePreviewPageRange != null
            : widget.isDualPage) &&
        displayEndIndex > displayStartIndex;
    final pageLabel =
        totalPages <= 0
            ? '0 / 0'
            : (showDualRange
                ? l10n.readerPageRange(
                  displayStartIndex + 1,
                  math.min(totalPages, displayEndIndex + 1),
                  totalPages,
                )
                : l10n.readerPageOf(displayStartIndex + 1, totalPages));
    final percent =
        totalPages <= 0
            ? 0
            : (((displayEndIndex + 1) / totalPages).clamp(0.0, 1.0) * 100)
                .round();

    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: IgnorePointer(
        ignoring: !widget.visible,
        child: MouseRegion(
          onEnter: (_) => widget.onHoverChanged?.call(true),
          onExit: (_) => widget.onHoverChanged?.call(false),
          child: AnimatedContainer(
            duration: MotionToken.reduced(context, MotionToken.pageSwitch),
            curve: Curves.easeOutCubic,
            transform: Matrix4.translationValues(0, widget.visible ? 0 : 8, 0),
            child: AnimatedOpacity(
              opacity: widget.visible ? 1 : 0,
              duration: MotionToken.reduced(context, MotionToken.pageSwitch),
              curve: Curves.easeOutCubic,
              alwaysIncludeSemantics: true,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors:
                        isLightCanvas
                            ? [
                              lightPalette.surface.withValues(alpha: 0),
                              lightPalette.surface.withValues(alpha: 0.96),
                            ]
                            : [
                              Colors.black.withValues(alpha: 0),
                              Colors.black.withValues(alpha: 0.86),
                            ],
                    stops: const [0, 0.58],
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final viewport = MediaQuery.sizeOf(context);
                      final shortLandscape =
                          viewport.height <= 480 &&
                          viewport.width > viewport.height;
                      final layout = ReaderControlLayout.resolve(
                        viewport: Size(constraints.maxWidth, viewport.height),
                        fontSize: AppTypography.titleMedium,
                      );
                      final compact =
                          layout.density == ReaderControlDensity.compact;

                      final scrubFrac =
                          totalPages <= 1
                              ? 0.0
                              : (clampedRaw / (totalPages - 1)).clamp(0.0, 1.0);
                      final bubbleFrac =
                          widget.isRtl ? 1.0 - scrubFrac : scrubFrac;
                      final compactLabel =
                          totalPages <= 0
                              ? '0 / 0'
                              : (showDualRange
                                  ? '${displayStartIndex + 1}–${displayEndIndex + 1} / $totalPages'
                                  : '${displayStartIndex + 1} / $totalPages');

                      Widget buildPreviewBubble() {
                        final thumb = widget.previewThumbnailBuilder?.call(
                          displayStartIndex,
                        );
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Align(
                            alignment: Alignment(
                              (bubbleFrac * 2 - 1).clamp(-0.85, 0.85),
                              0,
                            ),
                            child: IgnorePointer(
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.90),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.16),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.45,
                                      ),
                                      blurRadius: 18,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (thumb != null) ...[
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: SizedBox(
                                          width: 72,
                                          height: 100,
                                          child: thumb,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                    ],
                                    Text(
                                      compactLabel,
                                      style: TextStyle(
                                        color: settings.bookDeskTextColor,
                                        fontSize: AppTypography.labelSmall,
                                        fontWeight: FontWeight.w600,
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
                        );
                      }

                      if (!compact) {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(40, 10, 40, 18),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 900),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (isPreviewing && totalPages > 0)
                                    buildPreviewBubble(),
                                  Row(
                                    children: [
                                      SizedBox(
                                        width: 152,
                                        child: Text(
                                          pageLabel,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: textColor,
                                            fontSize: AppTypography.bodySmall,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Directionality(
                                          textDirection:
                                              widget.isRtl
                                                  ? TextDirection.rtl
                                                  : TextDirection.ltr,
                                          child: _ComicPageSlider(
                                            currentPageIndex: displayEndIndex,
                                            totalPages: totalPages,
                                            maxPage: maxPage,
                                            settings: settings,
                                            isLightCanvas: isLightCanvas,
                                            onPreviewChanged:
                                                _handlePreviewChanged,
                                            onSeek: widget.onSeek,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      if (widget.zoomScale > 1.02 &&
                                          widget.onResetZoom != null) ...[
                                        GestureDetector(
                                          onTap: widget.onResetZoom,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: barAccent.withValues(
                                                alpha: 0.16,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              '${(widget.zoomScale * 100).round()}%',
                                              style: TextStyle(
                                                color: barAccent,
                                                fontSize:
                                                    AppTypography.bodySmall,
                                                fontWeight: FontWeight.w600,
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                      ],
                                      SizedBox(
                                        width: 78,
                                        child: Text(
                                          widget.isRtl
                                              ? '${l10n.readerProgressPercent(percent)} · RTL'
                                              : l10n.readerProgressPercent(
                                                percent,
                                              ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.right,
                                          style: TextStyle(
                                            color: textColor,
                                            fontSize: AppTypography.bodySmall,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }

                      // 手机紧凑态对齐原型单行 `.cmx-bar`：[目录] [进度条] [页码]，
                      // 拖动进度条时在滑块上方浮现带 72px 缩略图的 `.cmx-bubble` 预览气泡。
                      return Padding(
                        padding: EdgeInsets.fromLTRB(
                          12,
                          shortLandscape ? 6 : 10,
                          16,
                          shortLandscape ? 6 : 10,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isPreviewing && totalPages > 0)
                              buildPreviewBubble(),
                            Row(
                              children: [
                                _ComicControlButton(
                                  icon: Icons.toc_rounded,
                                  tooltip: l10n.readerTableOfContents,
                                  settings: settings,
                                  isLightCanvas: isLightCanvas,
                                  onPressed: widget.onShowContents,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Directionality(
                                    textDirection:
                                        widget.isRtl
                                            ? TextDirection.rtl
                                            : TextDirection.ltr,
                                    child: _ComicPageSlider(
                                      currentPageIndex: displayEndIndex,
                                      totalPages: totalPages,
                                      maxPage: maxPage,
                                      settings: settings,
                                      isLightCanvas: isLightCanvas,
                                      onPreviewChanged: _handlePreviewChanged,
                                      onSeek: widget.onSeek,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                if (widget.zoomScale > 1.02 &&
                                    widget.onResetZoom != null) ...[
                                  GestureDetector(
                                    onTap: widget.onResetZoom,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: barAccent.withValues(
                                          alpha: 0.16,
                                        ),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: barAccent.withValues(
                                            alpha: 0.32,
                                          ),
                                        ),
                                      ),
                                      child: Text(
                                        '${(widget.zoomScale * 100).round()}%',
                                        style: TextStyle(
                                          color: barAccent,
                                          fontSize: AppTypography.labelMicro,
                                          fontWeight: FontWeight.w700,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                Text(
                                  '$compactLabel · $percent%',
                                  maxLines: 1,
                                  style: TextStyle(
                                    color: barForeground,
                                    fontSize: AppTypography.labelSmall,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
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
    );
  }
}

class _ComicPageSlider extends StatefulWidget {
  const _ComicPageSlider({
    required this.currentPageIndex,
    required this.totalPages,
    required this.maxPage,
    required this.settings,
    required this.onSeek,
    this.isLightCanvas = false,
    this.onPreviewChanged,
  });

  final int currentPageIndex;
  final int totalPages;
  final double maxPage;
  final ReaderViewSettings settings;
  final bool isLightCanvas;
  final ValueChanged<int> onSeek;
  final ValueChanged<int?>? onPreviewChanged;

  @override
  State<_ComicPageSlider> createState() => _ComicPageSliderState();
}

class _ComicPageSliderState extends State<_ComicPageSlider> {
  double? _dragValue;

  @override
  Widget build(BuildContext context) {
    final lightPalette = ReaderReadingPalette.comicLight;
    final activeAccent =
        widget.isLightCanvas
            ? lightPalette.accent
            : ReaderReadingPalette.dark.accent;
    final trackInactive =
        widget.isLightCanvas
            ? lightPalette.onSurface.withValues(alpha: 0.16)
            : Colors.white.withValues(alpha: 0.28);
    final thumbColor = widget.isLightCanvas ? activeAccent : Colors.white;
    return SizedBox(
      height: 28,
      child: SliderTheme(
        data: SliderThemeData(
          trackHeight: 3.5,
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6.5),
          overlayShape: const RoundSliderOverlayShape(overlayRadius: 13),
          activeTrackColor: activeAccent,
          inactiveTrackColor: trackInactive,
          thumbColor: thumbColor,
          overlayColor: activeAccent.withValues(alpha: 0.20),
          activeTickMarkColor: Colors.transparent,
          inactiveTickMarkColor: Colors.transparent,
        ),
        child: AppSlider(
          value: (_dragValue ?? widget.currentPageIndex.toDouble()).clamp(
            0,
            widget.maxPage,
          ),
          min: 0,
          max: widget.maxPage,
          divisions: widget.totalPages > 1 ? widget.totalPages - 1 : null,
          onChanged:
              widget.totalPages > 1
                  ? (value) {
                    setState(() => _dragValue = value);
                    widget.onPreviewChanged?.call(value.round());
                  }
                  : null,
          onChangeEnd:
              widget.totalPages > 1
                  ? (value) {
                    setState(() => _dragValue = null);
                    widget.onPreviewChanged?.call(null);
                    widget.onSeek(value.round());
                  }
                  : null,
        ),
      ),
    );
  }
}

/// 控件隐藏时显示的低干扰页码。
class ComicPageIndicator extends StatelessWidget {
  const ComicPageIndicator({
    required this.currentPageIndex,
    required this.totalPages,
    this.visible = true,
    this.visibleEndPageIndex,
    this.isLightCanvas = false,
    super.key,
  });

  final int currentPageIndex;
  final int totalPages;

  /// 页码显隐：与控件条互斥，子树常驻语义树。
  final bool visible;
  final int? visibleEndPageIndex;
  final bool isLightCanvas;

  @override
  Widget build(BuildContext context) {
    final lightPalette = ReaderReadingPalette.comicLight;
    final endIndex = math.max(
      currentPageIndex,
      visibleEndPageIndex ?? currentPageIndex,
    );
    final label =
        totalPages <= 0
            ? '0 / 0'
            : (endIndex > currentPageIndex
                ? '${currentPageIndex + 1}–${endIndex + 1} / $totalPages'
                : '${currentPageIndex + 1} / $totalPages');
    return Positioned(
      bottom: MediaQuery.paddingOf(context).bottom + 10,
      left: 0,
      right: 0,
      child: IgnorePointer(
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: MotionToken.reduced(context, MotionToken.fast),
          alwaysIncludeSemantics: true,
          child: Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color:
                    isLightCanvas
                        ? lightPalette.elevated.withValues(alpha: 0.88)
                        : Colors.black.withValues(alpha: 0.56),
                border: Border.all(
                  color:
                      isLightCanvas
                          ? lightPalette.line
                          : Colors.white.withValues(alpha: 0.14),
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    color:
                        isLightCanvas ? lightPalette.onSurface : Colors.white,
                    fontSize: AppTypography.bodySmall,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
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
        palette: activePalette,
        showScrim: active != ReaderPanelType.settings,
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
