import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
import 'package:omninest/app/desktop/widgets/desktop_select.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/app/widgets/app_dropdown.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/widgets/workstation_dialog.dart';
import 'package:omninest/features/admin/application/admin_operations_controller.dart';

const _adminS3Providers = [
  'Minio',
  'AWS',
  'Alibaba',
  'TencentCOS',
  'HuaweiOBS',
  'Cloudflare',
  'Other',
];

const _adminWebdavVendors = [
  'other',
  'nextcloud',
  'owncloud',
  'sharepoint',
  'fastmail',
  'yandex',
];

/// 在管理后台存储页直接新增外部存储账户（S3 / WebDAV），成功后返回新建账户 ID。
Future<String?> showAdminCreateExternalStorageDialog(
  BuildContext context, {
  required bool desktop,
  String initialProvider = 'S3',
}) {
  if (desktop) {
    return showDesktopDialog<String>(
      context,
      builder:
          (_) => _AdminCreateExternalStorageDialog(
            desktop: true,
            initialProvider: initialProvider,
          ),
    );
  }
  return showWorkstationDialog<String>(
    context: context,
    builder:
        (_) => _AdminCreateExternalStorageDialog(
          desktop: false,
          initialProvider: initialProvider,
        ),
  );
}

class _AdminCreateExternalStorageDialog extends ConsumerStatefulWidget {
  const _AdminCreateExternalStorageDialog({
    required this.desktop,
    required this.initialProvider,
  });

  final bool desktop;
  final String initialProvider;

  @override
  ConsumerState<_AdminCreateExternalStorageDialog> createState() =>
      _AdminCreateExternalStorageDialogState();
}

class _AdminCreateExternalStorageDialogState
    extends ConsumerState<_AdminCreateExternalStorageDialog> {
  late String _provider =
      widget.initialProvider.toUpperCase() == 'WEBDAV' ? 'WEBDAV' : 'S3';
  String _s3Provider = 'Minio';
  String _s3PathStyle = 'auto';
  String _webdavVendor = 'other';
  bool _saving = false;

  final _nameCtrl = TextEditingController();
  final _accessKeyCtrl = TextEditingController();
  final _secretKeyCtrl = TextEditingController();
  final _endpointCtrl = TextEditingController();
  final _regionCtrl = TextEditingController();
  final _bucketCtrl = TextEditingController();
  final _webdavUrlCtrl = TextEditingController();
  final _webdavUserCtrl = TextEditingController();
  final _webdavPassCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    for (final ctrl in [
      _nameCtrl,
      _accessKeyCtrl,
      _secretKeyCtrl,
      _endpointCtrl,
      _regionCtrl,
      _bucketCtrl,
      _webdavUrlCtrl,
      _webdavUserCtrl,
      _webdavPassCtrl,
    ]) {
      ctrl.addListener(_onChanged);
    }
  }

  void _onChanged() => setState(() {});

  @override
  void dispose() {
    for (final ctrl in [
      _nameCtrl,
      _accessKeyCtrl,
      _secretKeyCtrl,
      _endpointCtrl,
      _regionCtrl,
      _bucketCtrl,
      _webdavUrlCtrl,
      _webdavUserCtrl,
      _webdavPassCtrl,
    ]) {
      ctrl.removeListener(_onChanged);
      ctrl.dispose();
    }
    super.dispose();
  }

  bool get _canSubmit {
    if (_saving || _nameCtrl.text.trim().isEmpty) return false;
    if (_provider == 'WEBDAV') {
      return _webdavUrlCtrl.text.trim().isNotEmpty &&
          _webdavUserCtrl.text.trim().isNotEmpty &&
          _webdavPassCtrl.text.trim().isNotEmpty;
    }
    return _accessKeyCtrl.text.trim().isNotEmpty &&
        _secretKeyCtrl.text.trim().isNotEmpty &&
        (_s3Provider == 'AWS' || _endpointCtrl.text.trim().isNotEmpty);
  }

  String _buildCredentialsJson() {
    if (_provider == 'WEBDAV') {
      return jsonEncode({
        'vendor': _webdavVendor,
        'url': _webdavUrlCtrl.text.trim(),
        'user': _webdavUserCtrl.text.trim(),
        'pass': _webdavPassCtrl.text.trim(),
      });
    }
    return jsonEncode({
      'provider': _s3Provider,
      'access_key_id': _accessKeyCtrl.text.trim(),
      'secret_access_key': _secretKeyCtrl.text.trim(),
      if (_endpointCtrl.text.trim().isNotEmpty)
        'endpoint': _endpointCtrl.text.trim(),
      if (_regionCtrl.text.trim().isNotEmpty) 'region': _regionCtrl.text.trim(),
      if (_bucketCtrl.text.trim().isNotEmpty) 'bucket': _bucketCtrl.text.trim(),
      if (_s3PathStyle != 'auto') 'force_path_style': _s3PathStyle,
    });
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;
    setState(() => _saving = true);
    try {
      final createdId = await ref
          .read(adminOperationsActionsProvider)
          .createExternalStorageAccount(
            provider: _provider,
            displayName: _nameCtrl.text.trim(),
            encryptedCredentials: _buildCredentialsJson(),
          );
      if (!mounted) return;
      if (widget.desktop) {
        closeDesktopModal(context, createdId);
      } else {
        Navigator.of(context).pop(createdId);
      }
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        userFacingErrorText(error, l10n: AppLocalizations.of(context)),
        severity: OmniFeedbackSeverity.error,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (widget.desktop) {
      return _buildDesktop(context, l10n);
    }
    return _buildWorkstation(context, l10n);
  }

  Widget _buildDesktop(BuildContext context, AppLocalizations l10n) {
    final skin = DesktopSkin.of(context);
    return DesktopDialog(
      title: l10n.filesAddExternalStorage,
      width: 520,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.filesStorageType,
            style: DesktopType.fieldLabel(skin.text2),
          ),
          const SizedBox(height: 6),
          DesktopSelect<String>(
            value: _provider,
            options: [
              DesktopSelectOption(value: 'S3', label: l10n.filesS3Compatible),
              const DesktopSelectOption(value: 'WEBDAV', label: 'WebDAV'),
            ],
            onChanged: (value) => setState(() => _provider = value),
          ),
          const SizedBox(height: 12),
          DesktopTextField(
            controller: _nameCtrl,
            label: l10n.filesDisplayName,
            hint: l10n.filesDisplayNameHint,
            required: true,
            autofocus: true,
          ),
          const SizedBox(height: 14),
          if (_provider == 'S3') ...[
            Text(
              l10n.filesS3Provider,
              style: DesktopType.fieldLabel(skin.text2),
            ),
            const SizedBox(height: 6),
            DesktopSelect<String>(
              value: _s3Provider,
              options: [
                for (final item in _adminS3Providers)
                  DesktopSelectOption(value: item, label: item),
              ],
              onChanged: (value) => setState(() => _s3Provider = value),
            ),
            const SizedBox(height: 12),
            DesktopTextField(
              controller: _accessKeyCtrl,
              label: l10n.filesAccessKeyId,
              required: true,
            ),
            const SizedBox(height: 12),
            DesktopTextField(
              controller: _secretKeyCtrl,
              label: l10n.filesSecretAccessKey,
              obscure: true,
              required: true,
            ),
            const SizedBox(height: 12),
            DesktopTextField(
              controller: _endpointCtrl,
              label:
                  _s3Provider == 'AWS'
                      ? l10n.filesEndpoint
                      : l10n.filesEndpointRequired,
              hint: _s3Provider == 'AWS' ? null : l10n.filesEndpointHint,
              required: _s3Provider != 'AWS',
            ),
            const SizedBox(height: 12),
            DesktopTextField(
              controller: _regionCtrl,
              label: l10n.filesRegion,
              hint: l10n.filesRegionHint,
            ),
            const SizedBox(height: 12),
            DesktopTextField(
              controller: _bucketCtrl,
              label: l10n.filesS3Bucket,
              hint: l10n.filesS3BucketHint,
            ),
            const SizedBox(height: 12),
            Text(
              l10n.filesS3PathStyle,
              style: DesktopType.fieldLabel(skin.text2),
            ),
            const SizedBox(height: 6),
            DesktopSelect<String>(
              value: _s3PathStyle,
              options: [
                DesktopSelectOption(
                  value: 'auto',
                  label: l10n.filesS3PathStyleAuto,
                ),
                DesktopSelectOption(
                  value: 'true',
                  label: l10n.filesS3PathStylePath,
                ),
                DesktopSelectOption(
                  value: 'false',
                  label: l10n.filesS3PathStyleVirtualHost,
                ),
              ],
              onChanged: (value) => setState(() => _s3PathStyle = value),
            ),
          ] else ...[
            Text(
              l10n.filesServiceType,
              style: DesktopType.fieldLabel(skin.text2),
            ),
            const SizedBox(height: 6),
            DesktopSelect<String>(
              value: _webdavVendor,
              options: [
                for (final vendor in _adminWebdavVendors)
                  DesktopSelectOption(value: vendor, label: vendor),
              ],
              onChanged: (value) => setState(() => _webdavVendor = value),
            ),
            const SizedBox(height: 12),
            DesktopTextField(
              controller: _webdavUrlCtrl,
              label: l10n.filesWebdavUrl,
              hint: 'https://dav.example.com/dav/',
              required: true,
            ),
            const SizedBox(height: 12),
            DesktopTextField(
              controller: _webdavUserCtrl,
              label: l10n.filesUsername,
              required: true,
            ),
            const SizedBox(height: 12),
            DesktopTextField(
              controller: _webdavPassCtrl,
              label: l10n.filesPasswordOrApp,
              obscure: true,
              required: true,
            ),
          ],
        ],
      ),
      actions: [
        DesktopButton(
          label: l10n.coreCancel,
          variant: DesktopButtonVariant.ghost,
          onPressed: _saving ? null : () => closeDesktopModal(context),
        ),
        DesktopButton(
          label: l10n.filesAddExternalStorage,
          variant: DesktopButtonVariant.primary,
          busy: _saving,
          onPressed: _canSubmit ? _submit : null,
        ),
      ],
    );
  }

  Widget _buildWorkstation(BuildContext context, AppLocalizations l10n) {
    return WorkstationDialogFrame(
      title: l10n.filesAddExternalStorage,
      headerLabel: l10n.adminExternalStorageIntegration,
      body: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppDropdown<String>(
              value: _provider,
              label: l10n.filesStorageType,
              items: [
                AppDropdownItem(value: 'S3', label: l10n.filesS3Compatible),
                const AppDropdownItem(value: 'WEBDAV', label: 'WebDAV'),
              ],
              onChanged: (value) {
                if (value != null && !_saving) {
                  setState(() => _provider = value);
                }
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nameCtrl,
              enabled: !_saving,
              decoration: InputDecoration(
                labelText: l10n.filesDisplayName,
                hintText: l10n.filesDisplayNameHint,
              ),
            ),
            const SizedBox(height: 12),
            if (_provider == 'S3') ...[
              AppDropdown<String>(
                value: _s3Provider,
                label: l10n.filesS3Provider,
                items: [
                  for (final item in _adminS3Providers)
                    AppDropdownItem(value: item, label: item),
                ],
                onChanged: (value) {
                  if (value != null && !_saving) {
                    setState(() => _s3Provider = value);
                  }
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _accessKeyCtrl,
                enabled: !_saving,
                decoration: InputDecoration(labelText: l10n.filesAccessKeyId),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _secretKeyCtrl,
                enabled: !_saving,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: l10n.filesSecretAccessKey,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _endpointCtrl,
                enabled: !_saving,
                decoration: InputDecoration(
                  labelText:
                      _s3Provider == 'AWS'
                          ? l10n.filesEndpoint
                          : l10n.filesEndpointRequired,
                  hintText:
                      _s3Provider == 'AWS' ? null : l10n.filesEndpointHint,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _regionCtrl,
                enabled: !_saving,
                decoration: InputDecoration(
                  labelText: l10n.filesRegion,
                  hintText: l10n.filesRegionHint,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _bucketCtrl,
                enabled: !_saving,
                decoration: InputDecoration(
                  labelText: l10n.filesS3Bucket,
                  hintText: l10n.filesS3BucketHint,
                ),
              ),
              const SizedBox(height: 12),
              AppDropdown<String>(
                value: _s3PathStyle,
                label: l10n.filesS3PathStyle,
                items: [
                  AppDropdownItem(
                    value: 'auto',
                    label: l10n.filesS3PathStyleAuto,
                  ),
                  AppDropdownItem(
                    value: 'true',
                    label: l10n.filesS3PathStylePath,
                  ),
                  AppDropdownItem(
                    value: 'false',
                    label: l10n.filesS3PathStyleVirtualHost,
                  ),
                ],
                onChanged: (value) {
                  if (value != null && !_saving) {
                    setState(() => _s3PathStyle = value);
                  }
                },
              ),
            ] else ...[
              AppDropdown<String>(
                value: _webdavVendor,
                label: l10n.filesServiceType,
                items: [
                  for (final vendor in _adminWebdavVendors)
                    AppDropdownItem(value: vendor, label: vendor),
                ],
                onChanged: (value) {
                  if (value != null && !_saving) {
                    setState(() => _webdavVendor = value);
                  }
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _webdavUrlCtrl,
                enabled: !_saving,
                decoration: InputDecoration(
                  labelText: l10n.filesWebdavUrl,
                  hintText: 'https://dav.example.com/dav/',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _webdavUserCtrl,
                enabled: !_saving,
                decoration: InputDecoration(labelText: l10n.filesUsername),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _webdavPassCtrl,
                enabled: !_saving,
                obscureText: true,
                decoration: InputDecoration(labelText: l10n.filesPasswordOrApp),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.coreCancel),
        ),
        FilledButton(
          onPressed: _canSubmit ? _submit : null,
          child: Text(_saving ? '…' : l10n.filesAddExternalStorage),
        ),
      ],
    );
  }
}
