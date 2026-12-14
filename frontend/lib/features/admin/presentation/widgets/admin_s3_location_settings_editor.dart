import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/features/admin/application/admin_operations_controller.dart';
import 'package:omninest/features/admin/domain/admin_operations.dart';

/// 外部 S3 存储位置直连开关与预签名有效期行内编辑器。
class AdminS3LocationSettingsEditor extends ConsumerStatefulWidget {
  const AdminS3LocationSettingsEditor({
    required this.location,
    required this.desktop,
    required this.onSaved,
    super.key,
  });

  final AdminStorageLocation location;
  final bool desktop;
  final VoidCallback onSaved;

  @override
  ConsumerState<AdminS3LocationSettingsEditor> createState() =>
      _AdminS3LocationSettingsEditorState();
}

class _AdminS3LocationSettingsEditorState
    extends ConsumerState<AdminS3LocationSettingsEditor> {
  late bool _directAccessible = widget.location.directAccessible;
  late final TextEditingController _ttlController = TextEditingController(
    text: '${widget.location.presignTtlSeconds}',
  );
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _ttlController.addListener(_onChanged);
  }

  void _onChanged() => setState(() {});

  @override
  void dispose() {
    _ttlController.removeListener(_onChanged);
    _ttlController.dispose();
    super.dispose();
  }

  int? _parsedTtl() {
    final parsed = int.tryParse(_ttlController.text.trim());
    if (parsed == null || parsed < 300 || parsed > 21600) {
      return null;
    }
    return parsed;
  }

  bool get _hasChanges {
    final parsedTtl = _parsedTtl();
    return _directAccessible != widget.location.directAccessible ||
        (parsedTtl != null && parsedTtl != widget.location.presignTtlSeconds);
  }

  Future<void> _save() async {
    final ttl = _parsedTtl();
    if (_saving || ttl == null) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _saving = true);
    try {
      await ref
          .read(adminOperationsActionsProvider)
          .updateStorageLocation(
            location: widget.location,
            enabled: widget.location.enabled,
            directAccessible: _directAccessible,
            presignTtlSeconds: ttl,
          );
      if (!mounted) return;
      showOmniFeedback(
        context,
        l10n.adminStorageUpdated,
        severity: OmniFeedbackSeverity.success,
      );
      widget.onSaved();
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        errorReason(error, l10n),
        severity: OmniFeedbackSeverity.error,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ttlValid = _parsedTtl() != null;
    final canSave = !_saving && ttlValid && _hasChanges;

    if (widget.desktop) {
      final skin = DesktopSkin.of(context);
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: skin.raise,
          border: Border.all(color: skin.line),
          borderRadius: BorderRadius.circular(DesktopMetrics.radius),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.adminStorageDirectAccessible,
                    style: DesktopType.fieldLabel(skin.text),
                  ),
                ),
                DesktopToggle(
                  label: l10n.adminStorageDirectAccessible,
                  value: _directAccessible,
                  onChanged:
                      (value) => setState(() => _directAccessible = value),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              l10n.adminStorageDirectAccessibleHint,
              style: DesktopType.caption(skin.text3),
            ),
            const SizedBox(height: 12),
            DesktopTextField(
              controller: _ttlController,
              label: l10n.adminStoragePresignTtlSeconds,
              hint: l10n.adminStoragePresignTtlHint,
              keyboardType: TextInputType.number,
              error: ttlValid ? null : l10n.adminStoragePresignTtlHint,
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: DesktopButton(
                label: l10n.adminStorageSaveSettings,
                variant: DesktopButtonVariant.primary,
                busy: _saving,
                onPressed: canSave ? _save : null,
              ),
            ),
          ],
        ),
      );
    }

    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.adminStorageDirectAccessible),
          subtitle: Text(
            l10n.adminStorageDirectAccessibleHint,
            style: theme.textTheme.bodySmall,
          ),
          value: _directAccessible,
          onChanged:
              _saving
                  ? null
                  : (value) => setState(() => _directAccessible = value),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _ttlController,
          enabled: !_saving,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: l10n.adminStoragePresignTtlSeconds,
            helperText: l10n.adminStoragePresignTtlHint,
            errorText: ttlValid ? null : l10n.adminStoragePresignTtlHint,
          ),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(
            onPressed: canSave ? _save : null,
            child: Text(l10n.adminStorageSaveSettings),
          ),
        ),
      ],
    );
  }
}
