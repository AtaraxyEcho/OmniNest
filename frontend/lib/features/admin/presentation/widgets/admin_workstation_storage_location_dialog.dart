import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/widgets/app_dropdown.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/utils/status_labels.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/workstation_controls.dart';
import 'package:omninest/core/widgets/workstation_dialog.dart';
import 'package:omninest/features/admin/application/admin_operations_controller.dart';
import 'package:omninest/features/admin/domain/admin_operations.dart';
import 'package:omninest/features/admin/presentation/widgets/admin_external_storage_account_dialog.dart';

/// Workstation/Mobile 端新增存储位置对话框，与桌面端抽屉保持本地与远程能力一致。
class AdminWorkstationStorageLocationDialog extends ConsumerStatefulWidget {
  const AdminWorkstationStorageLocationDialog({
    required this.mounts,
    super.key,
  });

  final List<AdminTrustedMount> mounts;

  @override
  ConsumerState<AdminWorkstationStorageLocationDialog> createState() =>
      _AdminWorkstationStorageLocationDialogState();
}

class _AdminWorkstationStorageLocationDialogState
    extends ConsumerState<AdminWorkstationStorageLocationDialog> {
  final _nameController = TextEditingController();
  final _relativeRootController = TextEditingController(text: '.');
  final _presignTtlController = TextEditingController(text: '7200');
  String _providerType = 'LOCAL_FILESYSTEM';
  String? _mountKey;
  String? _externalAccountId;
  bool _directAccessible = true;
  String _scopeType = 'SYSTEM';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController.addListener(_onChanged);
    _relativeRootController.addListener(_onChanged);
    _presignTtlController.addListener(_onChanged);
  }

  void _onChanged() => setState(() {});

  @override
  void dispose() {
    _nameController.removeListener(_onChanged);
    _relativeRootController.removeListener(_onChanged);
    _presignTtlController.removeListener(_onChanged);
    _nameController.dispose();
    _relativeRootController.dispose();
    _presignTtlController.dispose();
    super.dispose();
  }

  bool get _isRemote =>
      _providerType == 'S3_EXTERNAL' || _providerType == 'RCLONE_EXTERNAL';

  bool get _isS3External => _providerType == 'S3_EXTERNAL';

  int? _parsedPresignTtl() {
    final parsed = int.tryParse(_presignTtlController.text.trim());
    if (parsed == null || parsed < 300 || parsed > 21600) {
      return null;
    }
    return parsed;
  }

  Future<void> _save({String? mountKey, String? externalAccountId}) async {
    if (_nameController.text.trim().isEmpty) return;
    final scopeId =
        _scopeType == 'USER'
            ? ref.read(authSessionProvider).value?.user?.id
            : null;
    if (_scopeType == 'USER' && scopeId == null) return;
    final relativeRoot =
        _relativeRootController.text.trim().isEmpty
            ? '.'
            : _relativeRootController.text.trim();
    final presignTtl = _isS3External ? (_parsedPresignTtl() ?? 7200) : null;
    setState(() => _saving = true);
    try {
      await ref
          .read(adminOperationsActionsProvider)
          .createStorageLocation(
            name: _nameController.text.trim(),
            mountKey: _isRemote ? '' : (mountKey ?? ''),
            relativeRoot: _isRemote ? relativeRoot : '.',
            scopeType: _scopeType,
            scopeId: scopeId,
            providerType: _providerType,
            externalAccountId: _isRemote ? externalAccountId : null,
            directAccessible: _isS3External ? _directAccessible : null,
            presignTtlSeconds: presignTtl,
          );
      if (!mounted) return;
      showOmniFeedback(
        context,
        AppLocalizations.of(context).adminStorageCreated,
        severity: OmniFeedbackSeverity.success,
      );
      Navigator.of(context).pop(true);
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        errorReason(error, AppLocalizations.of(context)),
        severity: OmniFeedbackSeverity.error,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final availableMounts = widget.mounts
        .where((mount) => mount.available)
        .toList(growable: false);
    final mountKey = _mountKey ?? availableMounts.firstOrNull?.mountKey;
    final sessionUser = ref.watch(authSessionProvider).value?.user;
    final userId = sessionUser?.id;
    final canCreateExternalAccount =
        sessionUser?.permissions.contains('file:write') ?? false;
    final externalAsync = ref.watch(adminExternalStorageProvider);
    final externalItems =
        externalAsync.asData?.value.items ?? const <AdminExternalStorageItem>[];
    final matchingExternalAccounts = externalItems
        .where((item) {
          if (item.status.toUpperCase() != 'ACTIVE') return false;
          if (userId != null && item.ownerUserId != userId) return false;
          final provider = item.provider.trim().toUpperCase();
          final isS3 = provider == 'S3' || provider == 'MINIO';
          return _isS3External ? isS3 : !isS3;
        })
        .toList(growable: false);
    final selectedExternalAccountId =
        matchingExternalAccounts.any((item) => item.id == _externalAccountId)
            ? _externalAccountId
            : matchingExternalAccounts.firstOrNull?.id;
    final hasValidSource =
        _isRemote ? selectedExternalAccountId != null : mountKey != null;
    final ttlValid = !_isS3External || _parsedPresignTtl() != null;

    return WorkstationDialogFrame(
      title: l10n.adminStorageAddLocation,
      headerLabel: l10n.adminStorageSectionLabel,
      body: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.adminStorageAddLocationHint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            AppDropdown<String>(
              value: _providerType,
              label: l10n.adminStorageProviderLabel,
              items: [
                AppDropdownItem(
                  value: 'LOCAL_FILESYSTEM',
                  label: providerTypeLabel(l10n, 'LOCAL_FILESYSTEM'),
                ),
                AppDropdownItem(
                  value: 'S3_EXTERNAL',
                  label: providerTypeLabel(l10n, 'S3_EXTERNAL'),
                ),
                AppDropdownItem(
                  value: 'RCLONE_EXTERNAL',
                  label: providerTypeLabel(l10n, 'RCLONE_EXTERNAL'),
                ),
              ],
              onChanged: (value) {
                if (value == null || _saving) return;
                setState(() {
                  _providerType = value;
                  _externalAccountId = null;
                });
              },
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _nameController,
              enabled: !_saving,
              decoration: InputDecoration(
                labelText: l10n.adminStorageDisplayName,
                hintText: l10n.adminStorageNameHint,
              ),
            ),
            const SizedBox(height: 14),
            if (!_isRemote) ...[
              if (availableMounts.isEmpty)
                Text(
                  l10n.adminTrustedMountsEmpty,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                )
              else
                AppDropdown<String>(
                  value: mountKey!,
                  label: l10n.adminStorageColumnMountKey,
                  items: [
                    for (final mount in availableMounts)
                      AppDropdownItem(
                        value: mount.mountKey,
                        label: '${mount.displayName} (${mount.mountKey})',
                      ),
                  ],
                  onChanged:
                      _saving
                          ? null
                          : (value) => setState(() => _mountKey = value),
                ),
            ] else ...[
              if (externalAsync.isLoading && externalAsync.asData == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Center(child: AppLoading()),
                )
              else if (externalAsync.hasError && externalAsync.asData == null)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        errorReason(externalAsync.error!, l10n),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed:
                          () => ref.invalidate(adminExternalStorageProvider),
                      child: Text(l10n.coreRetry),
                    ),
                  ],
                )
              else if (matchingExternalAccounts.isEmpty)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.adminStorageExternalAccountEmpty,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (canCreateExternalAccount)
                      TextButton.icon(
                        onPressed: () async {
                          final createdId =
                              await showAdminCreateExternalStorageDialog(
                                context,
                                desktop: false,
                                initialProvider:
                                    _isS3External ? 'S3' : 'WEBDAV',
                              );
                          if (!mounted ||
                              createdId == null ||
                              createdId.isEmpty) {
                            return;
                          }
                          setState(() => _externalAccountId = createdId);
                        },
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: Text(l10n.filesAddExternalStorage),
                      ),
                  ],
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppDropdown<String>(
                      value: selectedExternalAccountId!,
                      label: l10n.adminStorageExternalAccount,
                      items: [
                        for (final account in matchingExternalAccounts)
                          AppDropdownItem(
                            value: account.id,
                            label:
                                '${account.displayName} · ${account.provider}',
                          ),
                      ],
                      onChanged:
                          _saving
                              ? null
                              : (value) =>
                                  setState(() => _externalAccountId = value),
                    ),
                    if (canCreateExternalAccount)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () async {
                            final createdId =
                                await showAdminCreateExternalStorageDialog(
                                  context,
                                  desktop: false,
                                  initialProvider:
                                      _isS3External ? 'S3' : 'WEBDAV',
                                );
                            if (!mounted ||
                                createdId == null ||
                                createdId.isEmpty) {
                              return;
                            }
                            setState(() => _externalAccountId = createdId);
                          },
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label: Text(l10n.filesAddExternalStorage),
                        ),
                      ),
                  ],
                ),
              const SizedBox(height: 14),
              TextField(
                controller: _relativeRootController,
                enabled: !_saving,
                decoration: InputDecoration(
                  labelText: l10n.adminStorageFieldPath,
                  hintText: l10n.adminStorageRelativeRootHint,
                ),
              ),
            ],
            if (_isS3External) ...[
              const SizedBox(height: 12),
              WorkstationToggle(
                label: l10n.adminStorageDirectAccessible,
                value: _directAccessible,
                onChanged:
                    _saving
                        ? null
                        : (value) => setState(() => _directAccessible = value),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 12),
                child: Text(
                  l10n.adminStorageDirectAccessibleHint,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              TextField(
                controller: _presignTtlController,
                enabled: !_saving,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: l10n.adminStoragePresignTtlSeconds,
                  hintText: l10n.adminStoragePresignTtlHint,
                  errorText: ttlValid ? null : l10n.adminStoragePresignTtlHint,
                ),
              ),
            ],
            const SizedBox(height: 14),
            AppDropdown<String>(
              value: _scopeType,
              label: l10n.adminStorageVisibleTo,
              items: [
                AppDropdownItem(
                  value: 'SYSTEM',
                  label: l10n.adminStorageScopeEveryone,
                ),
                AppDropdownItem(
                  value: 'USER',
                  label: l10n.adminStorageScopeOneUser,
                ),
              ],
              onChanged: (value) {
                if (value == null || _saving) return;
                setState(() => _scopeType = value);
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.coreCancel),
        ),
        FilledButton(
          onPressed:
              _saving ||
                      !hasValidSource ||
                      !ttlValid ||
                      _nameController.text.trim().isEmpty ||
                      (_scopeType == 'USER' && userId == null)
                  ? null
                  : () => _save(
                    mountKey: mountKey,
                    externalAccountId: selectedExternalAccountId,
                  ),
          child: Text(_saving ? '…' : l10n.adminStorageMountAction),
        ),
      ],
    );
  }
}
