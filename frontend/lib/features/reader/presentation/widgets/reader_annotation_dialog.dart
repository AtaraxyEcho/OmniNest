import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/workstation_dialog.dart';
import 'package:omninest/features/reader/domain/reader_highlight_palette.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_annotation_handler.dart';

/// 批注对话框/底部表单的确认结果。
class ReaderAnnotationDraft {
  const ReaderAnnotationDraft({required this.note, required this.color});

  final String note;
  final String color;
}

/// 展示批注编辑入口：托管移动端使用语义化底部表单并避让软键盘，桌面端沿用工位对话框。
Future<ReaderAnnotationDraft?> showReaderAnnotationEditor({
  required BuildContext context,
  required String title,
  required String initialColor,
  String? initialNote,
  String? quote,
  bool requireNote = false,
}) {
  if (MobileShellScope.isHosted(context)) {
    return showModalBottomSheet<ReaderAnnotationDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: context.env.modalScrim,
      builder:
          (sheetContext) => MobileSheetSemantics(
            child: _AnnotationMobileSheet(
              title: title,
              initialColor: initialColor,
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
          initialColor: initialColor,
          initialNote: initialNote,
          quote: quote,
          requireNote: requireNote,
        ),
  );
}

/// 预设高亮色选一列：新建与编辑批注共用同一份色板与选中态。
class _PresetColorRow extends StatelessWidget {
  const _PresetColorRow({required this.selectedColor, required this.onChanged});

  final String selectedColor;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final colorHex in ReaderHighlightPalette.colors)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: InkWell(
              onTap: () => onChanged(colorHex),
              customBorder: const CircleBorder(),
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ReaderAnnotationHandler.parseAnnotationColor(colorHex),
                  border: Border.all(
                    color:
                        selectedColor == colorHex
                            ? Theme.of(context).colorScheme.outline
                            : Colors.transparent,
                    width: 2,
                  ),
                ),
                child:
                    selectedColor == colorHex
                        ? const Icon(Icons.check, size: 16, color: Colors.black)
                        : null,
              ),
            ),
          ),
      ],
    );
  }
}

/// 托管移动端批注底部表单：顶部圆角 + 拖拽把手 + 软键盘 viewInsets.bottom 避让。
class _AnnotationMobileSheet extends StatefulWidget {
  const _AnnotationMobileSheet({
    required this.title,
    required this.initialColor,
    this.initialNote,
    this.quote,
    this.requireNote = false,
  });

  final String title;
  final String initialColor;
  final String? initialNote;
  final String? quote;
  final bool requireNote;

  @override
  State<_AnnotationMobileSheet> createState() => _AnnotationMobileSheetState();
}

class _AnnotationMobileSheetState extends State<_AnnotationMobileSheet> {
  late final TextEditingController _noteController = TextEditingController(
    text: widget.initialNote,
  );
  late String _selectedColor = widget.initialColor;
  late bool _noteEmpty = _noteController.text.trim().isEmpty;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.env.sheetSolid,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 10, 20, 16 + bottomInset),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: context.env.line15,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Text(
                  widget.title,
                  style: TextStyle(
                    color: context.env.ink,
                    fontSize: AppTypography.titleMedium,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                if (widget.quote != null) ...[
                  _QuoteBox(text: widget.quote!),
                  const SizedBox(height: 12),
                ],
                _PresetColorRow(
                  selectedColor: _selectedColor,
                  onChanged:
                      (colorHex) => setState(() => _selectedColor = colorHex),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _noteController,
                  maxLines: 3,
                  autofocus: true,
                  onChanged: (value) {
                    setState(() => _noteEmpty = value.trim().isEmpty);
                  },
                  decoration: InputDecoration(
                    hintText: l10n.readerAnnotationHint,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(
                        MaterialLocalizations.of(context).cancelButtonLabel,
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed:
                          _noteEmpty && widget.requireNote
                              ? null
                              : () => Navigator.pop(
                                context,
                                ReaderAnnotationDraft(
                                  note: _noteController.text.trim(),
                                  color: _selectedColor,
                                ),
                              ),
                      child: Text(
                        MaterialLocalizations.of(context).okButtonLabel,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 批注编辑对话框：桌面/非托管新建与修改共用。
class _AnnotationDialog extends StatefulWidget {
  const _AnnotationDialog({
    required this.title,
    required this.initialColor,
    this.initialNote,
    this.quote,
    this.requireNote = false,
  });

  final String title;
  final String initialColor;
  final String? initialNote;
  final String? quote;
  final bool requireNote;

  @override
  State<_AnnotationDialog> createState() => _AnnotationDialogState();
}

class _AnnotationDialogState extends State<_AnnotationDialog> {
  late final TextEditingController _noteController = TextEditingController(
    text: widget.initialNote,
  );
  late String _selectedColor = widget.initialColor;
  late bool _noteEmpty = _noteController.text.trim().isEmpty;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.quote != null) ...[
              _QuoteBox(text: widget.quote!),
              const SizedBox(height: 12),
            ],
            _PresetColorRow(
              selectedColor: _selectedColor,
              onChanged:
                  (colorHex) => setState(() => _selectedColor = colorHex),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteController,
              maxLines: 3,
              onChanged: (value) {
                setState(() => _noteEmpty = value.trim().isEmpty);
              },
              decoration: InputDecoration(
                hintText: l10n.readerAnnotationHint,
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          onPressed:
              _noteEmpty && widget.requireNote
                  ? null
                  : () => Navigator.pop(
                    context,
                    ReaderAnnotationDraft(
                      note: _noteController.text.trim(),
                      color: _selectedColor,
                    ),
                  ),
          child: Text(MaterialLocalizations.of(context).okButtonLabel),
        ),
      ],
    );
  }
}

/// 新建批注时展示的选中文本引用块。
class _QuoteBox extends StatelessWidget {
  const _QuoteBox({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 150),
      child: SingleChildScrollView(
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: Theme.of(
                context,
              ).colorScheme.outlineVariant.withValues(alpha: 0.3),
            ),
          ),
          child: Text(
            text,
            style: const TextStyle(
              fontSize: AppTypography.bodyMedium,
              fontStyle: FontStyle.italic,
            ),
          ),
        ),
      ),
    );
  }
}
