import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop/widgets/desktop_window_controls.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/widgets/app_slider.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_comfort_filter.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';

/// 桌面端 PDF 整页容器：承载键盘快捷键、64px 悬浮顶栏、底部页码滑杆与沉浸态恢复按钮。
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
    required this.onBack,
    required this.onJumpToPage,
    required this.onZoomOut,
    required this.onZoomReset,
    required this.onZoomIn,
    required this.onComfortTap,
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
  final VoidCallback onBack;
  final ValueChanged<int> onJumpToPage;
  final VoidCallback onZoomOut;
  final VoidCallback onZoomReset;
  final VoidCallback onZoomIn;
  final VoidCallback onComfortTap;
  final VoidCallback onToggleChrome;

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.pageUp) {
      onJumpToPage(currentPage - 1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.pageDown ||
        key == LogicalKeyboardKey.space) {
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
    if (key == LogicalKeyboardKey.digit0 || key == LogicalKeyboardKey.numpad0) {
      onZoomReset();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyF || key == LogicalKeyboardKey.keyM) {
      onToggleChrome();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      if (!chromeVisible) {
        onToggleChrome();
      } else {
        onBack();
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final animDuration = DesktopMotion.of(context, DesktopMotion.fast);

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
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                ignoring: !chromeVisible,
                child: AnimatedOpacity(
                  opacity: chromeVisible ? 1 : 0,
                  duration: animDuration,
                  alwaysIncludeSemantics: true,
                  child: AnimatedSlide(
                    offset:
                        chromeVisible ? Offset.zero : const Offset(0, -0.25),
                    duration: animDuration,
                    curve: DesktopMotion.ease,
                    child: PdfDesktopTopBar(
                      settings: settings,
                      title: title,
                      currentPage: currentPage,
                      totalPages: totalPages,
                      immersive: !chromeVisible,
                      viewerReady: viewerReady,
                      onBack: onBack,
                      onZoomOut: onZoomOut,
                      onZoomReset: onZoomReset,
                      onZoomIn: onZoomIn,
                      onComfortTap: onComfortTap,
                      onToggleImmersive: onToggleChrome,
                    ),
                  ),
                ),
              ),
            ),
            if (totalPages > 1)
              Positioned(
                left: 24,
                right: 24,
                bottom: 20,
                child: IgnorePointer(
                  ignoring: !chromeVisible,
                  child: AnimatedOpacity(
                    opacity: chromeVisible ? 1 : 0,
                    duration: animDuration,
                    alwaysIncludeSemantics: true,
                    child: AnimatedSlide(
                      offset:
                          chromeVisible ? Offset.zero : const Offset(0, 0.3),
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
            if (!chromeVisible)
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

/// 桌面端 PDF 阅读器 64px 顶栏：含窗口拖拽区、衬线书名、缩放控制、护眼调节与沉浸开关。
class PdfDesktopTopBar extends StatelessWidget {
  const PdfDesktopTopBar({
    required this.settings,
    required this.title,
    required this.currentPage,
    required this.totalPages,
    required this.immersive,
    required this.viewerReady,
    required this.onBack,
    required this.onZoomOut,
    required this.onZoomReset,
    required this.onZoomIn,
    required this.onComfortTap,
    required this.onToggleImmersive,
    super.key,
  });

  final ReaderViewSettings settings;
  final String title;
  final int currentPage;
  final int totalPages;
  final bool immersive;
  final bool viewerReady;
  final VoidCallback onBack;
  final VoidCallback onZoomOut;
  final VoidCallback onZoomReset;
  final VoidCallback onZoomIn;
  final VoidCallback onComfortTap;
  final VoidCallback onToggleImmersive;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final foreground = settings.onSurfaceColor;
    final muted = settings.onSurfaceVariantColor;
    final surface = settings.surfaceColor;

    return SafeArea(
      bottom: false,
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: surface.withValues(alpha: 0.88),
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
                        const SizedBox(width: 8),
                        Container(
                          width: 1,
                          height: 18,
                          color: foreground.withValues(alpha: 0.14),
                        ),
                        const SizedBox(width: 8),
                        _PdfChromeIconButton(
                          icon: Icons.tune_rounded,
                          tooltip: l10n.readerSettingsTitle,
                          foreground: foreground,
                          onPressed: onComfortTap,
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
          ),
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

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540),
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: settings.surfaceColor.withValues(alpha: 0.90),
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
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
                          inactiveTrackColor: foreground.withValues(
                            alpha: 0.16,
                          ),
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
                    Text(
                      '$currentPage / $totalPages · $percent%',
                      style: TextStyle(
                        color: muted,
                        fontSize: AppTypography.bodySmall,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 6),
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

/// 桌面端 PDF 护眼调节弹框（替代移动端底部表单）。
Future<void> showPdfDesktopComfortDialog({
  required BuildContext context,
  required ReaderViewSettings initialSettings,
  required ValueChanged<ReaderViewSettings> onChanged,
}) {
  final l10n = AppLocalizations.of(context);
  return showDesktopDialog<void>(
    context,
    builder: (dialogContext) {
      var current = initialSettings;
      return StatefulBuilder(
        builder: (context, setModalState) {
          final skin = DesktopSkin.of(context);
          void update(ReaderViewSettings next) {
            setModalState(() => current = next);
            onChanged(next);
          }

          return DesktopDialog(
            title: l10n.readerSettingsTitle,
            width: 400,
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      l10n.readerBrightness,
                      style: DesktopType.denseStrong(skin.text),
                    ),
                    Text(
                      '${current.brightness}%',
                      style: DesktopType.numeric(skin.text2),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                DesktopSlider(
                  value: current.brightness.toDouble(),
                  min: 30,
                  max: 100,
                  onChanged:
                      (v) => update(current.copyWith(brightness: v.round())),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      l10n.readerWarmth,
                      style: DesktopType.denseStrong(skin.text),
                    ),
                    Text(
                      '${current.warmth}%',
                      style: DesktopType.numeric(skin.text2),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                DesktopSlider(
                  value: current.warmth.toDouble(),
                  min: 0,
                  max: 60,
                  onChanged: (v) => update(current.copyWith(warmth: v.round())),
                ),
              ],
            ),
            actions: [
              DesktopButton(
                label: l10n.coreClose,
                variant: DesktopButtonVariant.soft,
                onPressed: () => closeDesktopModal(dialogContext),
              ),
            ],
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
  });

  final IconData icon;
  final String tooltip;
  final Color foreground;
  final VoidCallback? onPressed;

  @override
  State<_PdfChromeIconButton> createState() => _PdfChromeIconButtonState();
}

class _PdfChromeIconButtonState extends State<_PdfChromeIconButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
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
                  enabled && _hovered
                      ? widget.foreground.withValues(alpha: 0.10)
                      : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              widget.icon,
              size: 18,
              color: widget.foreground.withValues(alpha: enabled ? 0.92 : 0.32),
            ),
          ),
        ),
      ),
    );
  }
}
