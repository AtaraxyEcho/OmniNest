part of 'admin_operations_pages.dart';

class _DesktopGeoImportDialog extends StatefulWidget {
  const _DesktopGeoImportDialog();

  @override
  State<_DesktopGeoImportDialog> createState() =>
      _DesktopGeoImportDialogState();
}

class _DesktopGeoImportDialogState extends State<_DesktopGeoImportDialog> {
  final TextEditingController _dumpDate = TextEditingController();
  final TextEditingController _sourceHash = TextEditingController();
  bool _showRequired = false;

  @override
  void dispose() {
    _dumpDate.dispose();
    _sourceHash.dispose();
    super.dispose();
  }

  void _submit() {
    final dumpDate = _dumpDate.text.trim();
    if (dumpDate.isEmpty) {
      setState(() => _showRequired = true);
      return;
    }
    closeDesktopModal(context, (
      dumpDate: dumpDate,
      sourceHash: _sourceHash.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DesktopDialog(
      title: l10n.adminMaintenanceGeoImport,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DesktopTextField(
            controller: _dumpDate,
            autofocus: true,
            label: l10n.adminMaintenanceGeoDumpDate,
            hint: l10n.adminMaintenanceGeoDumpDateHint,
            error:
                _showRequired ? l10n.adminMaintenanceGeoDumpDateRequired : null,
            onChanged: (_) {
              if (_showRequired) setState(() => _showRequired = false);
            },
          ),
          const SizedBox(height: 12),
          DesktopTextField(
            controller: _sourceHash,
            label: l10n.adminMaintenanceGeoSourceHash,
          ),
        ],
      ),
      actions: [
        DesktopButton(
          label: l10n.coreCancel,
          variant: DesktopButtonVariant.ghost,
          onPressed: () => closeDesktopModal(context),
        ),
        DesktopButton(
          label: l10n.adminMaintenanceGeoImport,
          variant: DesktopButtonVariant.primary,
          onPressed: _submit,
        ),
      ],
    );
  }
}

class _DesktopGeoBackfillDialog extends StatefulWidget {
  const _DesktopGeoBackfillDialog();

  @override
  State<_DesktopGeoBackfillDialog> createState() =>
      _DesktopGeoBackfillDialogState();
}

class _DesktopGeoBackfillDialogState extends State<_DesktopGeoBackfillDialog> {
  final TextEditingController _batchSize = TextEditingController();

  @override
  void dispose() {
    _batchSize.dispose();
    super.dispose();
  }

  void _submit() {
    final raw = _batchSize.text.trim();
    final parsed = raw.isEmpty ? null : int.tryParse(raw);
    closeDesktopModal(context, (batchSize: parsed?.clamp(1, 1000)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DesktopDialog(
      title: l10n.adminMaintenanceGeoBackfill,
      content: DesktopTextField(
        controller: _batchSize,
        autofocus: true,
        label: l10n.adminMaintenanceGeoBatchSize,
        keyboardType: TextInputType.number,
      ),
      actions: [
        DesktopButton(
          label: l10n.coreCancel,
          variant: DesktopButtonVariant.ghost,
          onPressed: () => closeDesktopModal(context),
        ),
        DesktopButton(
          label: l10n.adminMaintenanceGeoBackfill,
          variant: DesktopButtonVariant.primary,
          onPressed: _submit,
        ),
      ],
    );
  }
}
