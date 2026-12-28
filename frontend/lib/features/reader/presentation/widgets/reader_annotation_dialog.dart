import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/workstation_dialog.dart';
import 'package:omninest/features/reader/domain/reader_annotation.dart';
import 'package:omninest/features/reader/domain/reader_highlight_palette.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_annotation_handler.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_inline_highlight_layer.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_reading_palette.dart';

/// 批注对话框/底部表单的确认结果。
class ReaderAnnotationDraft {
  const ReaderAnnotationDraft({
    required this.note,
    required this.color,
    this.style = 'highlight',
  });

  final String note;
  final String color;
  final String style;
}

/// 展示批注编辑入口：移动端使用与当前纸面色板联动的底部表单并避让软键盘，
/// 桌面/平板端使用宽敞舒展的同源纸面悬浮对话框（480–560px）。
Future<ReaderAnnotationDraft?> showReaderAnnotationEditor({
  required BuildContext context,
  required String title,
  required String initialColor,
  String initialStyle = 'highlight',
  ReaderReadingPalette? palette,
  String? initialNote,
  String? quote,
  bool requireNote = false,
}) {
  final effectivePalette =
      palette ??
      context
          .dependOnInheritedWidgetOfExactType<ReaderPanelSurfaceScope>()
          ?.palette ??
      (Theme.of(context).brightness == Brightness.dark
          ? ReaderReadingPalette.dark
          : ReaderReadingPalette.light);
  final surface = DesktopReaderSurfaceColors.fromPalette(effectivePalette);

  if (MobileShellScope.isHosted(context)) {
    return showMobileModalSheet<ReaderAnnotationDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: surface.scrimColor.withValues(alpha: 0.42),
      builder:
          (_) => MobileSheetSemantics(
            child: _AnnotationMobileSheet(
              title: title,
              surface: surface,
              initialColor: initialColor,
              initialStyle: initialStyle,
              initialNote: initialNote,
              quote: quote,
              requireNote: requireNote,
            ),
          ),
    );
  }
  return showWorkstationDialog<ReaderAnnotationDraft>(
    context: context,
    builder:
        (_) => _AnnotationDialog(
          title: title,
          surface: surface,
          initialColor: initialColor,
          initialStyle: initialStyle,
          initialNote: initialNote,
          quote: quote,
          requireNote: requireNote,
        ),
  );
}

/// 共享的出版风格批注编辑主体：实时变色/变样式摘录 + 舒展笔记输入区 + 5 色墨点 + 3 样式 + Ctrl/⌘+Enter 保存。
class _AnnotationEditorContent extends StatefulWidget {
  const _AnnotationEditorContent({
    required this.title,
    required this.surface,
    required this.initialColor,
    required this.initialStyle,
    required this.isMobileSheet,
    this.initialNote,
    this.quote,
    this.requireNote = false,
  });

  final String title;
  final DesktopReaderSurfaceColors surface;
  final String initialColor;
  final String initialStyle;
  final bool isMobileSheet;
  final String? initialNote;
  final String? quote;
  final bool requireNote;

  @override
  State<_AnnotationEditorContent> createState() =>
      _AnnotationEditorContentState();
}

class _AnnotationEditorContentState extends State<_AnnotationEditorContent> {
  late final TextEditingController _noteController = TextEditingController(
    text: widget.initialNote,
  );
  late String _selectedColor = widget.initialColor;
  late ReaderAnnotationStyle _selectedStyle = ReaderAnnotationStyle.fromWire(
    widget.initialStyle,
  );
  late int _charCount = _noteController.text.trim().length;
  bool _quoteExpanded = false;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  bool get _canSubmit => !(_charCount == 0 && widget.requireNote);

  void _submit() {
    if (!_canSubmit) return;
    Navigator.pop(
      context,
      ReaderAnnotationDraft(
        note: _noteController.text.trim(),
        color: _selectedColor,
        style: _selectedStyle.wireValue,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final surface = widget.surface;
    final swatch = ReaderAnnotationHandler.parseAnnotationColor(_selectedColor);
    final trimmedQuote = widget.quote?.trim() ?? '';
    final hasQuote = trimmedQuote.isNotEmpty;
    final collapsedLines = widget.isMobileSheet ? 2 : 4;
    final showQuoteExpandToggle =
        trimmedQuote.length > (widget.isMobileSheet ? 54 : 110);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter, control: true): _submit,
        const SingleActivator(LogicalKeyboardKey.enter, meta: true): _submit,
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.title,
                  style: TextStyle(
                    fontFamily:
                        widget.isMobileSheet ? AppTypography.serifFamily : null,
                    color: surface.onSurface,
                    fontSize:
                        widget.isMobileSheet
                            ? AppTypography.titleLarge
                            : AppTypography.titleMedium,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                onPressed: () => Navigator.pop(context),
                icon: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: surface.onSurfaceVariant,
                ),
              ),
            ],
          ),
          if (hasQuote) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(14, 11, 14, 10),
              decoration: BoxDecoration(
                color: surface.cardSurface,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: surface.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: _quoteExpanded ? 190 : 128,
                    ),
                    child: SingleChildScrollView(
                      physics:
                          _quoteExpanded
                              ? const BouncingScrollPhysics()
                              : const NeverScrollableScrollPhysics(),
                      child: () {
                        final quoteStyle = TextStyle(
                          fontFamily: AppTypography.serifFamily,
                          fontFamilyFallback: AppTypography.serifFamilyFallback,
                          color: surface.onSurface,
                          fontSize: AppTypography.bodyMedium,
                          height: 1.72,
                          leadingDistribution: TextLeadingDistribution.even,
                        );
                        final span = TextSpan(
                          text: trimmedQuote,
                          style: quoteStyle,
                        );
                        final textWidget = Text.rich(
                          span,
                          maxLines: _quoteExpanded ? null : collapsedLines,
                          overflow:
                              _quoteExpanded
                                  ? TextOverflow.visible
                                  : TextOverflow.ellipsis,
                          strutStyle: StrutStyle(
                            fontFamily: AppTypography.serifFamily,
                            fontFamilyFallback:
                                AppTypography.serifFamilyFallback,
                            fontSize: AppTypography.bodyMedium,
                            height: 1.72,
                            leadingDistribution: TextLeadingDistribution.even,
                            forceStrutHeight: true,
                          ),
                        );
                        return ReaderInlineHighlightLayer(
                          fontSize: AppTypography.bodyMedium,
                          isDark: surface.isDark,
                          highlightRanges: [
                            ReaderHighlightSpanRange(
                              start: 0,
                              end: trimmedQuote.length,
                              color: swatch,
                              style: _selectedStyle,
                            ),
                          ],
                          child: textWidget,
                        );
                      }(),
                    ),
                  ),
                  if (showQuoteExpandToggle) ...[
                    const SizedBox(height: 4),
                    Align(
                      alignment: Alignment.centerRight,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            setState(() => _quoteExpanded = !_quoteExpanded);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            child: Text(
                              _quoteExpanded
                                  ? (isZh ? '收起引文' : 'Collapse')
                                  : (isZh ? '展开全部引文' : 'Show full quote'),
                              style: TextStyle(
                                color: surface.accent,
                                fontSize: AppTypography.labelMicro,
                                fontWeight: FontWeight.w600,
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
          ],
          const SizedBox(height: 14),
          TextField(
            controller: _noteController,
            maxLines: widget.isMobileSheet ? 7 : 12,
            minLines: widget.isMobileSheet ? 4 : 6,
            autofocus: true,
            cursorColor: surface.accent,
            onChanged: (value) {
              final count = value.trim().length;
              if (_charCount != count) {
                setState(() => _charCount = count);
              }
            },
            style: TextStyle(
              color: surface.onSurface,
              fontSize: AppTypography.bodyLarge,
              height: 1.65,
            ),
            decoration: InputDecoration(
              hintText: l10n.readerAnnotationHint,
              hintStyle: TextStyle(
                color: surface.faint,
                fontSize: AppTypography.bodyMedium,
              ),
              filled: true,
              fillColor: surface.cardSurface,
              contentPadding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(11),
                borderSide: BorderSide(color: surface.line),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(11),
                borderSide: BorderSide(color: surface.line),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(11),
                borderSide: BorderSide(
                  color: surface.accent.withValues(alpha: 0.72),
                  width: 1.3,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _PresetColorRow(
                selectedColor: _selectedColor,
                surface: surface,
                onChanged:
                    (colorHex) => setState(() => _selectedColor = colorHex),
              ),
              Container(
                width: 1,
                height: 18,
                margin: const EdgeInsets.symmetric(horizontal: 6),
                color: surface.line,
              ),
              ReaderAnnotationStylePicker(
                selectedStyle: _selectedStyle,
                accentColor: swatch,
                foregroundColor: surface.onSurface,
                activeFillColor: surface.controlFill,
                onSelect: (style) => setState(() => _selectedStyle = style),
              ),
              if (!widget.isMobileSheet && _charCount > 0) ...[
                const SizedBox(width: 8),
                Text(
                  isZh ? '$_charCount 字' : '$_charCount',
                  style: TextStyle(
                    color: surface.faint,
                    fontSize: AppTypography.labelMicro,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
              const Spacer(),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: surface.onSurfaceVariant,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                ),
                onPressed: () => Navigator.pop(context),
                child: Text(
                  MaterialLocalizations.of(context).cancelButtonLabel,
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: surface.accent,
                  foregroundColor: surface.onAccent,
                  disabledBackgroundColor: surface.controlFill,
                  disabledForegroundColor: surface.faint,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
                onPressed: _canSubmit ? _submit : null,
                child: Text(MaterialLocalizations.of(context).okButtonLabel),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 预设高亮色选一列：柔和外环选中反馈，替代硬压黑色对勾。
class _PresetColorRow extends StatelessWidget {
  const _PresetColorRow({
    required this.selectedColor,
    required this.surface,
    required this.onChanged,
  });

  final String selectedColor;
  final DesktopReaderSurfaceColors surface;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final normalized = selectedColor.trim().toUpperCase();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final colorHex in ReaderHighlightPalette.colors)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Semantics(
              button: true,
              selected: normalized == colorHex,
              label: colorHex,
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(colorHex),
                  child: AnimatedContainer(
                    duration: MotionToken.reduced(context, MotionToken.fast),
                    curve: MotionToken.curve,
                    width: 28,
                    height: 28,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color:
                            normalized == colorHex
                                ? surface.onSurface
                                : Colors.transparent,
                        width: 1.6,
                      ),
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: ReaderAnnotationHandler.parseAnnotationColor(
                          colorHex,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// 移动端同主题纸面底部编辑表单：顶部圆角 + 拖拽把手 + 软键盘 viewInsets.bottom 避让。
class _AnnotationMobileSheet extends StatelessWidget {
  const _AnnotationMobileSheet({
    required this.title,
    required this.surface,
    required this.initialColor,
    required this.initialStyle,
    this.initialNote,
    this.quote,
    this.requireNote = false,
  });

  final String title;
  final DesktopReaderSurfaceColors surface;
  final String initialColor;
  final String initialStyle;
  final String? initialNote;
  final String? quote;
  final bool requireNote;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Material(
      color: surface.panelSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      clipBehavior: Clip.antiAlias,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: surface.panelBorder)),
        ),
        child: SafeArea(
          top: false,
          bottom: !isMobileTabletModal(context),
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 10, 20, 16 + bottomInset),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: surface.onSurface.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  _AnnotationEditorContent(
                    title: title,
                    surface: surface,
                    initialColor: initialColor,
                    initialStyle: initialStyle,
                    isMobileSheet: true,
                    initialNote: initialNote,
                    quote: quote,
                    requireNote: requireNote,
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

/// 桌面/平板同主题纸面悬浮对话框：按视口宽度自适应 480–560px，提供舒展的长文笔记空间。
class _AnnotationDialog extends StatelessWidget {
  const _AnnotationDialog({
    required this.title,
    required this.surface,
    required this.initialColor,
    required this.initialStyle,
    this.initialNote,
    this.quote,
    this.requireNote = false,
  });

  final String title;
  final DesktopReaderSurfaceColors surface;
  final String initialColor;
  final String initialStyle;
  final String? initialNote;
  final String? quote;
  final bool requireNote;

  @override
  Widget build(BuildContext context) {
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final dialogWidth = (viewportWidth * 0.44).clamp(480.0, 560.0);
    return AlertDialog(
      backgroundColor: surface.panelSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      contentPadding: const EdgeInsets.fromLTRB(24, 18, 24, 20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: surface.panelBorder),
      ),
      content: SizedBox(
        width: dialogWidth,
        child: SingleChildScrollView(
          child: _AnnotationEditorContent(
            title: title,
            surface: surface,
            initialColor: initialColor,
            initialStyle: initialStyle,
            isMobileSheet: false,
            initialNote: initialNote,
            quote: quote,
            requireNote: requireNote,
          ),
        ),
      ),
    );
  }
}
