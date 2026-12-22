import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';

/// 桌面端高危短语二次确认弹窗：要求用户输入 [confirmPhrase] 后才解锁确认按钮。
Future<bool> showDesktopPhraseConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmPhrase,
  required String confirmLabel,
  String? cancelLabel,
}) async {
  final result = await showDesktopDialog<bool>(
    context,
    builder:
        (_) => _DesktopPhraseConfirmModal(
          title: title,
          message: message,
          confirmPhrase: confirmPhrase,
          confirmLabel: confirmLabel,
          cancelLabel: cancelLabel,
        ),
  );
  return result == true;
}

class _DesktopPhraseConfirmModal extends StatefulWidget {
  const _DesktopPhraseConfirmModal({
    required this.title,
    required this.message,
    required this.confirmPhrase,
    required this.confirmLabel,
    this.cancelLabel,
  });

  final String title;
  final String message;
  final String confirmPhrase;
  final String confirmLabel;
  final String? cancelLabel;

  @override
  State<_DesktopPhraseConfirmModal> createState() =>
      _DesktopPhraseConfirmModalState();
}

class _DesktopPhraseConfirmModalState
    extends State<_DesktopPhraseConfirmModal> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final matched = _controller.text.trim() == widget.confirmPhrase;
    return DesktopDialog(
      width: 440,
      title: widget.title,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            widget.message,
            style: DesktopType.body(skin.text2).copyWith(height: 1.55),
          ),
          const SizedBox(height: 14),
          DesktopTextField(
            controller: _controller,
            label: l10n.desktopPhraseConfirmPrompt(widget.confirmPhrase),
            hint: widget.confirmPhrase,
            autofocus: true,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) {
              if (_controller.text.trim() == widget.confirmPhrase) {
                closeDesktopModal(context, true);
              }
            },
          ),
        ],
      ),
      actions: [
        DesktopButton(
          label: widget.cancelLabel ?? l10n.coreCancel,
          variant: DesktopButtonVariant.ghost,
          onPressed: () => closeDesktopModal(context, false),
        ),
        DesktopButton(
          label: widget.confirmLabel,
          variant: DesktopButtonVariant.danger,
          onPressed: matched ? () => closeDesktopModal(context, true) : null,
        ),
      ],
    );
  }
}
