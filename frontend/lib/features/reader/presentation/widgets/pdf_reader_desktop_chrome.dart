import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/widgets/desktop_window_controls.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/app_slider.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/features/reader/domain/reader_bookmark.dart';
import 'package:omninest/features/reader/presentation/widgets/pdf_reader_desktop_panels.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_comfort_filter.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_panel_coordinator.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';
import 'package:pdfrx/pdfrx.dart';

/// 桌面端 PDF 整页容器：承载键盘快捷键、64px 悬浮顶栏、底部页码滑杆、右侧毛玻璃抽屉与沉浸态恢复按钮。
class PdfDesktopReaderScaffold extends StatelessWidget {
  const PdfDesktopReaderScaffold({
    required this.focusNode,
    required this.settings,
    required this.title,
    required this.currentPage,
    required this.totalPages,
    required this.chromeVisible,
    required this.viewerReady,
    required this.viewer,
    required this.activePanel,
    required this.outline,
    required this.textSearcher,
    required this.bookmarks,
    required this.isCurrentPageBookmarked,
    required this.onBack,
    required this.onJumpToPage,
    required this.onZoomOut,
    required this.onZoomReset,
    required this.onZoomIn,
    this.onRotate,
    required this.onTogglePanel,
    required this.onClosePanel,
    required this.onToggleBookmark,
    required this.onDeleteBookmark,
    required this.onSelectOutlineNode,
    required this.onSettingsChanged,
    required this.onToggleChrome,
    super.key,
  });

  final FocusNode focusNode;
  final ReaderViewSettings settings;
  final String title;
  final int currentPage;
  final int totalPages;
  final bool chromeVisible;
  final bool viewerReady;
  final Widget viewer;
  final ReaderPanelType? activePanel;
  final List<PdfOutlineNode> outline;
  final PdfTextSearcher? textSearcher;
  final List<ReaderBookmark> bookmarks;
  final bool isCurrentPageBookmarked;
  final VoidCallback onBack;
  final ValueChanged<int> onJumpToPage;
  final VoidCallback onZoomOut;
  final VoidCallback onZoomReset;
  final VoidCallback onZoomIn;
  final VoidCallback? onRotate;
  final ValueChanged<ReaderPanelType> onTogglePanel;
  final VoidCallback onClosePanel;
  final VoidCallback onToggleBookmark;
  final ValueChanged<ReaderBookmark> onDeleteBookmark;
  final ValueChanged<PdfOutlineNode> onSelectOutlineNode;
  final ValueChanged<ReaderViewSettings> onSettingsChanged;
  final VoidCallback onToggleChrome;

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final isRepeat = event is KeyRepeatEvent;
    final key = event.logicalKey;
    final ctrlOrMeta =
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    final altPressed = HardwareKeyboard.instance.isAltPressed;
    if (ctrlOrMeta &&
        !altPressed &&
        !isRepeat &&
        key == LogicalKeyboardKey.keyF) {
      onTogglePanel(ReaderPanelType.search);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      if (isRepeat) return KeyEventResult.handled;
      if (activePanel != null) {
        onClosePanel();
      } else if (!chromeVisible) {
        onToggleChrome();
      } else {
        onBack();
      }
      return KeyEventResult.handled;
    }
    final focusedContext = FocusManager.instance.primaryFocus?.context;
    final isTextInput =
        focusedContext?.widget is EditableText ||
        focusedContext?.findAncestorWidgetOfExactType<EditableText>() != null;
    if (isTextInput || ctrlOrMeta || altPressed) {
      return KeyEventResult.ignored;
    }
    if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.pageUp) {
      onJumpToPage(currentPage - 1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.space) {
      final shiftPressed = HardwareKeyboard.instance.isShiftPressed;
      onJumpToPage(shiftPressed ? currentPage - 1 : currentPage + 1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.pageDown) {
      onJumpToPage(currentPage + 1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.equal ||
        key == LogicalKeyboardKey.numpadAdd) {
      onZoomIn();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.minus ||
        key == LogicalKeyboardKey.numpadSubtract) {
      onZoomOut();
      return KeyEventResult.handled;
    }
    if (isRepeat) {
      return KeyEventResult.ignored;
    }
    if (key == LogicalKeyboardKey.digit0 || key == LogicalKeyboardKey.numpad0) {
      onZoomReset();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyR && onRotate != null) {
      onRotate!.call();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyT) {
      onTogglePanel(ReaderPanelType.contents);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyB) {
      onToggleBookmark();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyN) {
      onTogglePanel(ReaderPanelType.annotations);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.question ||
        (key == LogicalKeyboardKey.slash &&
            HardwareKeyboard.instance.isShiftPressed)) {
      onTogglePanel(ReaderPanelType.shortcuts);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyF || key == LogicalKeyboardKey.keyM) {
      onToggleChrome();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final animDuration = DesktopMotion.of(context, DesktopMotion.fast);
    final topBarVisible = chromeVisible || activePanel != null;

    return Focus(
      autofocus: true,
      focusNode: focusNode,
      onKeyEvent: _onKeyEvent,
      child: Scaffold(
        backgroundColor: settings.surfaceColor,
        body: Stack(
          children: [
            Positioned.fill(
              child: ReaderComfortFilter(
                brightness: settings.brightness,
                warmth: settings.warmth,
                child: viewer,
              ),
            ),
            if (totalPages > 1)
              Positioned(
                left: 24,
                right: 24,
                bottom: 20,
                child: IgnorePointer(
                  ignoring: !chromeVisible || activePanel != null,
                  child: AnimatedOpacity(
                    opacity: chromeVisible && activePanel == null ? 1 : 0,
                    duration: animDuration,
                    alwaysIncludeSemantics: true,
                    child: AnimatedSlide(
                      offset:
                          chromeVisible && activePanel == null
                              ? Offset.zero
                              : const Offset(0, 0.3),
                      duration: animDuration,
                      curve: DesktopMotion.ease,
                      child: PdfDesktopBottomBar(
                        settings: settings,
                        currentPage: currentPage,
                        totalPages: totalPages,
                        viewerReady: viewerReady,
                        onJumpToPage: onJumpToPage,
                      ),
                    ),
                  ),
                ),
              ),
            if (activePanel != null)
              Positioned.fill(
                child: PdfDesktopPanelOverlay(
                  active: activePanel!,
                  settings: settings,
                  currentPage: currentPage,
                  totalPages: totalPages,
                  outline: outline,
                  textSearcher: textSearcher,
                  bookmarks: bookmarks,
                  onClose: onClosePanel,
                  onSelectOutlineNode: onSelectOutlineNode,
                  onJumpToPage: onJumpToPage,
                  onDeleteBookmark: onDeleteBookmark,
                  onSettingsChanged: onSettingsChanged,
                ),
              ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                ignoring: !topBarVisible,
                child: AnimatedOpacity(
                  opacity: topBarVisible ? 1 : 0,
                  duration: animDuration,
                  alwaysIncludeSemantics: true,
                  child: AnimatedSlide(
                    offset:
                        topBarVisible ? Offset.zero : const Offset(0, -0.25),
                    duration: animDuration,
                    curve: DesktopMotion.ease,
                    child: PdfDesktopTopBar(
                      settings: settings,
                      title: title,
                      currentPage: currentPage,
                      totalPages: totalPages,
                      immersive: !chromeVisible,
                      viewerReady: viewerReady,
                      activePanel: activePanel,
                      isBookmarked: isCurrentPageBookmarked,
                      bookmarkCount: bookmarks.length,
                      onBack: onBack,
                      onZoomOut: onZoomOut,
                      onZoomReset: onZoomReset,
                      onZoomIn: onZoomIn,
                      onRotate: onRotate,
                      onTogglePanel: onTogglePanel,
                      onToggleBookmark: onToggleBookmark,
                      onToggleImmersive: onToggleChrome,
                    ),
                  ),
                ),
              ),
            ),
            if (!topBarVisible)
              Positioned(
                top: 16,
                right: 20,
                child: SafeArea(
                  child: Tooltip(
                    message: l10n.readerShortcutImmersive,
                    child: Material(
                      color: settings.surfaceColor.withValues(alpha: 0.85),
                      shape: const CircleBorder(),
                      elevation: 2,
                      child: IconButton(
                        icon: Icon(
                          Icons.close_fullscreen_rounded,
                          size: 18,
                          color: settings.onSurfaceColor,
                        ),
                        onPressed: onToggleChrome,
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
}

/// 桌面端 PDF 阅读器 64px 顶栏：含窗口拖拽区、衬线书名、缩放控制、目录/搜索/书签/设置/快捷键抽屉与沉浸开关。
class PdfDesktopTopBar extends StatelessWidget {
  const PdfDesktopTopBar({
    required this.settings,
    required this.title,
    required this.currentPage,
    required this.totalPages,
    required this.immersive,
    required this.viewerReady,
    required this.activePanel,
    required this.isBookmarked,
    required this.bookmarkCount,
    required this.onBack,
    required this.onZoomOut,
    required this.onZoomReset,
    required this.onZoomIn,
    this.onRotate,
    required this.onTogglePanel,
    required this.onToggleBookmark,
    required this.onToggleImmersive,
    super.key,
  });

  final ReaderViewSettings settings;
  final String title;
  final int currentPage;
  final int totalPages;
  final bool immersive;
  final bool viewerReady;
  final ReaderPanelType? activePanel;
  final bool isBookmarked;
  final int bookmarkCount;
  final VoidCallback onBack;
  final VoidCallback onZoomOut;
  final VoidCallback onZoomReset;
  final VoidCallback onZoomIn;
  final VoidCallback? onRotate;
  final ValueChanged<ReaderPanelType> onTogglePanel;
  final VoidCallback onToggleBookmark;
  final VoidCallback onToggleImmersive;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final foreground = settings.onSurfaceColor;
    final muted = settings.onSurfaceVariantColor;
    final surface = settings.surfaceColor;

    final disablesBlur = LowPerfScope.disablesBlur(context);
    final bar = DecoratedBox(
      decoration: BoxDecoration(
        color: disablesBlur ? surface : surface.withValues(alpha: 0.88),
        border: Border(
          bottom: BorderSide(color: foreground.withValues(alpha: 0.08)),
        ),
      ),
      child: SizedBox(
        height: 64,
        child: Stack(
          children: [
            const Positioned.fill(
              child: DesktopWindowDragRegion(child: SizedBox.expand()),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  const DesktopMacOsTrafficLightGap(),
                  _PdfChromeIconButton(
                    icon: DesktopIcons.left,
                    tooltip: l10n.readerClose,
                    foreground: foreground,
                    onPressed: onBack,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: IgnorePointer(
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
                              fontFamily: AppTypography.serifFamily,
                              fontFamilyFallback:
                                  AppTypography.serifFamilyFallback,
                              fontSize: 17, // ignore: font_size_whitelist
                              fontWeight: FontWeight.w400,
                              height: 1.25,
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
                                fontSize: AppTypography.bodySmall,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  _PdfChromeIconButton(
                    icon: Icons.zoom_out_rounded,
                    tooltip: '-',
                    foreground: foreground,
                    onPressed: viewerReady ? onZoomOut : null,
                  ),
                  const SizedBox(width: 2),
                  _PdfChromeIconButton(
                    icon: Icons.fit_screen_rounded,
                    tooltip: '100%',
                    foreground: foreground,
                    onPressed: viewerReady ? onZoomReset : null,
                  ),
                  const SizedBox(width: 2),
                  _PdfChromeIconButton(
                    icon: Icons.zoom_in_rounded,
                    tooltip: '+',
                    foreground: foreground,
                    onPressed: viewerReady ? onZoomIn : null,
                  ),
                  if (onRotate != null) ...[
                    const SizedBox(width: 2),
                    _PdfChromeIconButton(
                      icon: Icons.rotate_right_rounded,
                      tooltip: '${l10n.readerComicRotatePage} (R)',
                      foreground: foreground,
                      onPressed: viewerReady ? onRotate : null,
                    ),
                  ],
                  const SizedBox(width: 8),
                  Container(
                    width: 1,
                    height: 18,
                    color: foreground.withValues(alpha: 0.14),
                  ),
                  const SizedBox(width: 8),
                  _PdfChromeIconButton(
                    icon: Icons.toc_rounded,
                    tooltip: '${l10n.readerTableOfContents} (T)',
                    foreground: foreground,
                    active: activePanel == ReaderPanelType.contents,
                    accent: settings.accentColor,
                    onPressed: () => onTogglePanel(ReaderPanelType.contents),
                  ),
                  const SizedBox(width: 2),
                  _PdfChromeIconButton(
                    icon: Icons.search_rounded,
                    tooltip: '${l10n.readerSearchInBook} (Ctrl+F)',
                    foreground: foreground,
                    active: activePanel == ReaderPanelType.search,
                    accent: settings.accentColor,
                    onPressed:
                        viewerReady
                            ? () => onTogglePanel(ReaderPanelType.search)
                            : null,
                  ),
                  const SizedBox(width: 2),
                  _PdfChromeIconButton(
                    icon:
                        isBookmarked
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                    tooltip:
                        isBookmarked
                            ? l10n.readerRemoveBookmark
                            : '${l10n.readerAddBookmark} (B)',
                    foreground: foreground,
                    active: isBookmarked,
                    accent: settings.accentColor,
                    onPressed: viewerReady ? onToggleBookmark : null,
                  ),
                  const SizedBox(width: 2),
                  _PdfChromeIconButton(
                    icon: Icons.bookmarks_outlined,
                    tooltip: '${l10n.readerBookmarksTab(bookmarkCount)} (N)',
                    foreground: foreground,
                    active: activePanel == ReaderPanelType.annotations,
                    accent: settings.accentColor,
                    onPressed: () => onTogglePanel(ReaderPanelType.annotations),
                  ),
                  const SizedBox(width: 2),
                  _PdfChromeIconButton(
                    icon: Icons.tune_rounded,
                    tooltip: l10n.readerSettingsTitle,
                    foreground: foreground,
                    active: activePanel == ReaderPanelType.settings,
                    accent: settings.accentColor,
                    onPressed: () => onTogglePanel(ReaderPanelType.settings),
                  ),
                  const SizedBox(width: 2),
                  _PdfChromeIconButton(
                    icon: Icons.keyboard_rounded,
                    tooltip: '${l10n.readerShortcutsTitle} (?)',
                    foreground: foreground,
                    active: activePanel == ReaderPanelType.shortcuts,
                    accent: settings.accentColor,
                    onPressed: () => onTogglePanel(ReaderPanelType.shortcuts),
                  ),
                  const SizedBox(width: 2),
                  _PdfChromeIconButton(
                    icon:
                        immersive
                            ? Icons.close_fullscreen_rounded
                            : DesktopIcons.expand,
                    tooltip: l10n.readerShortcutImmersive,
                    foreground: foreground,
                    onPressed: onToggleImmersive,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return SafeArea(
      bottom: false,
      child: ClipRect(
        child:
            disablesBlur
                ? bar
                : BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                  child: bar,
                ),
      ),
    );
  }
}

/// 桌面端 PDF 阅读器底部悬浮页码滑杆条：支持前后翻页按钮与实时拖拽跳页。
class PdfDesktopBottomBar extends StatelessWidget {
  const PdfDesktopBottomBar({
    required this.settings,
    required this.currentPage,
    required this.totalPages,
    required this.viewerReady,
    required this.onJumpToPage,
    super.key,
  });

  final ReaderViewSettings settings;
  final int currentPage;
  final int totalPages;
  final bool viewerReady;
  final ValueChanged<int> onJumpToPage;

  @override
  Widget build(BuildContext context) {
    if (totalPages <= 1) {
      return const SizedBox.shrink();
    }
    final foreground = settings.onSurfaceColor;
    final muted = settings.onSurfaceVariantColor;
    final accent = settings.accentColor;
    final percent = ((currentPage / totalPages) * 100).round().clamp(0, 100);
    final radius = BorderRadius.circular(999);

    final disablesBlur = LowPerfScope.disablesBlur(context);
    final pillBody = DecoratedBox(
      decoration: BoxDecoration(
        color:
            disablesBlur
                ? settings.surfaceColor
                : settings.surfaceColor.withValues(alpha: 0.90),
        borderRadius: radius,
        border: Border.all(color: foreground.withValues(alpha: 0.12)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          children: [
            _PdfChromeIconButton(
              icon: DesktopIcons.left,
              tooltip: '←',
              foreground: foreground,
              onPressed:
                  viewerReady && currentPage > 1
                      ? () => onJumpToPage(currentPage - 1)
                      : null,
            ),
            Expanded(
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: accent,
                  inactiveTrackColor: foreground.withValues(alpha: 0.16),
                  thumbColor: accent,
                  overlayColor: accent.withValues(alpha: 0.16),
                  trackHeight: 3,
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 6,
                  ),
                ),
                child: AppSlider(
                  value: currentPage.clamp(1, totalPages).toDouble(),
                  min: 1,
                  max: totalPages.toDouble(),
                  divisions: totalPages - 1,
                  onChanged:
                      viewerReady
                          ? (value) => onJumpToPage(value.round())
                          : null,
                ),
              ),
            ),
            _PdfChromeIconButton(
              icon: DesktopIcons.chevron,
              tooltip: '→',
              foreground: foreground,
              onPressed:
                  viewerReady && currentPage < totalPages
                      ? () => onJumpToPage(currentPage + 1)
                      : null,
            ),
            const SizedBox(width: 6),
            Tooltip(
              message: AppLocalizations.of(context).readerPdfJumpToPage,
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap:
                    viewerReady
                        ? () => showPdfJumpPageDialog(
                          context: context,
                          currentPage: currentPage,
                          totalPages: totalPages,
                          onJumpToPage: onJumpToPage,
                        )
                        : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: Text(
                    '$currentPage / $totalPages · $percent%',
                    style: TextStyle(
                      color: muted,
                      fontSize: AppTypography.bodySmall,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
          ],
        ),
      ),
    );
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540),
        child: ClipRRect(
          borderRadius: radius,
          child:
              disablesBlur
                  ? pillBody
                  : BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                    child: pillBody,
                  ),
        ),
      ),
    );
  }
}

/// PDF 页码直达跳转弹窗：供桌面与移动底栏点击页码计数时快速定位任意页。
Future<void> showPdfJumpPageDialog({
  required BuildContext context,
  required int currentPage,
  required int totalPages,
  required ValueChanged<int> onJumpToPage,
}) async {
  if (totalPages <= 1) return;
  final l10n = AppLocalizations.of(context);
  final controller = TextEditingController(text: '$currentPage');
  final target = await showDialog<int>(
    context: context,
    builder: (dialogContext) {
      void submit() {
        final parsed = int.tryParse(controller.text.trim());
        if (parsed != null && parsed >= 1 && parsed <= totalPages) {
          Navigator.of(dialogContext).pop(parsed);
        }
      }

      return AlertDialog(
        title: Text(l10n.readerPdfJumpToPage),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            hintText: '1 – $totalPages',
            suffixText: '/ $totalPages',
          ),
          onSubmitted: (_) => submit(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.coreCancel),
          ),
          FilledButton(onPressed: submit, child: Text(l10n.coreConfirm)),
        ],
      );
    },
  );
  controller.dispose();
  if (target != null) {
    onJumpToPage(target);
  }
}

/// 移动端 PDF 顶栏快捷护眼调节底部表单：亮度与暖色实时预览并同步到云端偏好。
void showPdfMobileComfortSheet({
  required BuildContext context,
  required ReaderViewSettings initialSettings,
  required ValueChanged<ReaderViewSettings> onChanged,
}) {
  final l10n = AppLocalizations.of(context);
  showMobileModalSheet<void>(
    context: context,
    builder: (sheetContext) {
      var current = initialSettings;
      return StatefulBuilder(
        builder: (context, setModalState) {
          void update(ReaderViewSettings next) {
            setModalState(() => current = next);
            onChanged(next);
          }

          return MobileSheetSemantics(
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(l10n.readerBrightness),
                        Text('${current.brightness}%'),
                      ],
                    ),
                    AppSlider(
                      value: current.brightness.toDouble(),
                      min: 30,
                      max: 100,
                      divisions: 70,
                      onChanged:
                          (v) =>
                              update(current.copyWith(brightness: v.round())),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(l10n.readerWarmth),
                        Text('${current.warmth}%'),
                      ],
                    ),
                    AppSlider(
                      value: current.warmth.toDouble(),
                      min: 0,
                      max: 60,
                      divisions: 60,
                      onChanged:
                          (v) => update(current.copyWith(warmth: v.round())),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

class _PdfChromeIconButton extends StatefulWidget {
  const _PdfChromeIconButton({
    required this.icon,
    required this.tooltip,
    required this.foreground,
    required this.onPressed,
    this.active = false,
    this.accent,
  });

  final IconData icon;
  final String tooltip;
  final Color foreground;
  final VoidCallback? onPressed;
  final bool active;
  final Color? accent;

  @override
  State<_PdfChromeIconButton> createState() => _PdfChromeIconButtonState();
}

class _PdfChromeIconButtonState extends State<_PdfChromeIconButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final activeAccent = widget.accent ?? widget.foreground;
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onPressed,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: DesktopMotion.of(context, DesktopMotion.fast),
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color:
                  widget.active
                      ? activeAccent.withValues(alpha: 0.16)
                      : enabled && _hovered
                      ? widget.foreground.withValues(alpha: 0.10)
                      : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              widget.icon,
              size: 18,
              color:
                  widget.active
                      ? activeAccent
                      : widget.foreground.withValues(
                        alpha: enabled ? 0.92 : 0.32,
                      ),
            ),
          ),
        ),
      ),
    );
  }
}
