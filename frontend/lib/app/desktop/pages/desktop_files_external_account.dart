part of 'desktop_files_page.dart';

typedef _ExternalAccountDraft =
    ({String provider, String displayName, String credentialsJson});

const _s3ProviderTypes = [
  'Minio',
  'AWS',
  'Alibaba',
  'TencentCOS',
  'HuaweiOBS',
  'Cloudflare',
  'Other',
];
const _webdavVendors = [
  'other',
  'nextcloud',
  'owncloud',
  'sharepoint',
  'fastmail',
  'yandex',
];

/// 桌面外部存储账号表单；凭据仅提交给 application 层加密，不落本地状态。
class _ExternalAccountDialog extends StatefulWidget {
  const _ExternalAccountDialog({this.account, this.connectors = const []});

  final ExternalStorageAccount? account;
  final List<ExternalStorageConnector> connectors;

  @override
  State<_ExternalAccountDialog> createState() => _ExternalAccountDialogState();
}

class _ExternalAccountDialogState extends State<_ExternalAccountDialog> {
  late final TextEditingController _name;
  late final TextEditingController _accessKey;
  late final TextEditingController _secretKey;
  late final TextEditingController _endpoint;
  late final TextEditingController _region;
  late final TextEditingController _bucket;
  late final TextEditingController _url;
  late final TextEditingController _user;
  late final TextEditingController _password;
  String _provider = 'S3';
  String _s3Type = 'Minio';
  String _s3PathStyle = 'auto';
  String _webdavVendor = 'other';

  bool get _isEdit => widget.account != null;
  bool get _isOAuth => const {
    'ONEDRIVE',
    'GDRIVE',
    'GOOGLE_DRIVE',
    'DROPBOX',
  }.contains(_provider.toUpperCase());
  bool get _oauthMissing {
    if (!_isOAuth) return false;
    final matches = widget.connectors.where(
      (item) => item.code.toUpperCase() == _provider.toUpperCase(),
    );
    return matches.isNotEmpty && !matches.first.oauthConfigured;
  }

  bool get _canSubmit {
    if (_name.text.trim().isEmpty || _oauthMissing) return false;
    if (_isOAuth) return true;
    final keepSecret = widget.account?.credentialsConfigured == true;
    return switch (_provider.toUpperCase()) {
      'S3' =>
        _accessKey.text.trim().isNotEmpty &&
            (keepSecret || _secretKey.text.trim().isNotEmpty) &&
            (_s3Type == 'AWS' || _endpoint.text.trim().isNotEmpty),
      'WEBDAV' =>
        _url.text.trim().isNotEmpty &&
            _user.text.trim().isNotEmpty &&
            (keepSecret || _password.text.trim().isNotEmpty),
      _ => false,
    };
  }

  @override
  void initState() {
    super.initState();
    final account = widget.account;
    _name = TextEditingController(text: account?.displayName ?? '');
    _accessKey = TextEditingController();
    _secretKey = TextEditingController();
    _endpoint = TextEditingController();
    _region = TextEditingController();
    _bucket = TextEditingController();
    _url = TextEditingController();
    _user = TextEditingController();
    _password = TextEditingController();
    if (account != null) {
      _provider = account.provider;
      final metadata = account.connectionMetadata;
      _s3Type = metadata['provider'] ?? 'Minio';
      _accessKey.text = metadata['access_key_id'] ?? '';
      _endpoint.text = metadata['endpoint'] ?? '';
      _region.text = metadata['region'] ?? '';
      _bucket.text = metadata['bucket'] ?? '';
      final rawPathStyle = metadata['force_path_style']?.trim().toLowerCase();
      _s3PathStyle =
          rawPathStyle == 'true' || rawPathStyle == 'false'
              ? rawPathStyle!
              : 'auto';
      _webdavVendor = metadata['vendor'] ?? 'other';
      _url.text = metadata['url'] ?? '';
      _user.text = metadata['user'] ?? '';
    }
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _accessKey,
      _secretKey,
      _endpoint,
      _region,
      _bucket,
      _url,
      _user,
      _password,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _submit() {
    if (!_canSubmit) return;
    final credentials = switch (_provider.toUpperCase()) {
      'S3' => <String, String>{
        'provider': _s3Type,
        'access_key_id': _accessKey.text.trim(),
        if (_secretKey.text.trim().isNotEmpty)
          'secret_access_key': _secretKey.text.trim(),
        if (_isEdit || _endpoint.text.trim().isNotEmpty)
          'endpoint': _endpoint.text.trim(),
        if (_isEdit || _region.text.trim().isNotEmpty)
          'region': _region.text.trim(),
        if (_isEdit || _bucket.text.trim().isNotEmpty)
          'bucket': _bucket.text.trim(),
        if (_s3PathStyle != 'auto')
          'force_path_style': _s3PathStyle
        else if (_isEdit)
          'force_path_style': '',
      },
      'WEBDAV' => <String, String>{
        'vendor': _webdavVendor,
        'url': _url.text.trim(),
        'user': _user.text.trim(),
        if (_password.text.trim().isNotEmpty) 'pass': _password.text.trim(),
      },
      _ => <String, String>{},
    };
    closeDesktopModal(context, (
      provider: _provider,
      displayName: _name.text.trim(),
      credentialsJson: jsonEncode(credentials),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final connectors = widget.connectors;
    final providerOptions =
        connectors.isNotEmpty
            ? connectors
                .map(
                  (item) => DesktopSelectOption(
                    value: item.code,
                    label: item.displayName,
                  ),
                )
                .toList()
            : [
              DesktopSelectOption(value: 'S3', label: l10n.filesS3Compatible),
              const DesktopSelectOption(value: 'WEBDAV', label: 'WebDAV'),
              const DesktopSelectOption(value: 'ONEDRIVE', label: 'OneDrive'),
              const DesktopSelectOption(value: 'GDRIVE', label: 'Google Drive'),
              const DesktopSelectOption(value: 'DROPBOX', label: 'Dropbox'),
            ];
    return DesktopDialog(
      title:
          _isEdit
              ? l10n.filesEditExternalStorage
              : l10n.filesAddExternalStorage,
      width: 520,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.filesStorageType,
            style: DesktopType.caption(DesktopSkin.of(context).text3),
          ),
          const SizedBox(height: 6),
          DesktopSelect<String>(
            value: _provider,
            options: providerOptions,
            onChanged:
                _isEdit ? (_) {} : (value) => setState(() => _provider = value),
          ),
          const SizedBox(height: 12),
          DesktopTextField(
            controller: _name,
            label: l10n.filesDisplayName,
            hint: l10n.filesDisplayNameHint,
            required: true,
            onChanged: (_) => setState(() {}),
            keyName: 'external-storage-name',
          ),
          if (_isOAuth) ...[
            const SizedBox(height: 12),
            Text(
              l10n.filesAuthorizeHint,
              style: DesktopType.caption(DesktopSkin.of(context).text3),
            ),
            if (_oauthMissing) ...[
              const SizedBox(height: 8),
              Text(
                l10n.filesOAuthAppMissing,
                style: DesktopType.caption(Theme.of(context).colorScheme.error),
              ),
            ],
          ] else ...[
            const SizedBox(height: 16),
            Text(
              l10n.filesConnectionCredentials,
              style: DesktopType.bodyStrong(DesktopSkin.of(context).text2),
            ),
            if (_isEdit && widget.account!.credentialsConfigured) ...[
              const SizedBox(height: 6),
              Text(
                l10n.filesExistingSecretPreserved,
                style: DesktopType.caption(DesktopSkin.of(context).text3),
              ),
            ],
            const SizedBox(height: 10),
            ..._credentialFields(l10n),
          ],
        ],
      ),
      actions: [
        DesktopButton(
          label: l10n.filesCancel,
          variant: DesktopButtonVariant.ghost,
          onPressed: () => closeDesktopModal(context),
        ),
        DesktopButton(
          label: _isEdit ? l10n.filesSave : l10n.filesAddExternalStorage,
          onPressed: _canSubmit ? _submit : null,
        ),
      ],
    );
  }

  List<Widget> _credentialFields(AppLocalizations l10n) {
    if (_provider.toUpperCase() == 'WEBDAV') {
      return [
        _select(
          l10n.filesServiceType,
          _webdavVendor,
          _webdavVendors,
          (value) => setState(() => _webdavVendor = value),
        ),
        DesktopTextField(
          controller: _url,
          label: l10n.filesWebdavUrl,
          required: true,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        DesktopTextField(
          controller: _user,
          label: l10n.filesUsername,
          required: true,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        DesktopTextField(
          controller: _password,
          label: l10n.filesPasswordOrApp,
          hint: _isEdit ? l10n.filesKeepExistingSecretHint : null,
          obscure: true,
          required: !_isEdit,
          onChanged: (_) => setState(() {}),
        ),
      ];
    }
    return [
      _select(
        l10n.filesS3Provider,
        _s3Type,
        _s3ProviderTypes,
        (value) => setState(() => _s3Type = value),
      ),
      DesktopTextField(
        controller: _accessKey,
        label: l10n.filesAccessKeyId,
        required: true,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 10),
      DesktopTextField(
        controller: _secretKey,
        label: l10n.filesSecretAccessKey,
        hint: _isEdit ? l10n.filesKeepExistingSecretHint : null,
        obscure: true,
        required: !_isEdit,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 10),
      DesktopTextField(
        controller: _endpoint,
        label:
            _s3Type == 'AWS' ? l10n.filesEndpoint : l10n.filesEndpointRequired,
        hint: _s3Type == 'AWS' ? null : l10n.filesEndpointHint,
        required: _s3Type != 'AWS',
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 10),
      DesktopTextField(
        controller: _region,
        label: l10n.filesRegion,
        hint: l10n.filesRegionHint,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 10),
      DesktopTextField(
        controller: _bucket,
        label: l10n.filesS3Bucket,
        hint: l10n.filesS3BucketHint,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 10),
      Text(
        l10n.filesS3PathStyle,
        style: DesktopType.caption(DesktopSkin.of(context).text3),
      ),
      const SizedBox(height: 6),
      DesktopSelect<String>(
        value: _s3PathStyle,
        options: [
          DesktopSelectOption(value: 'auto', label: l10n.filesS3PathStyleAuto),
          DesktopSelectOption(value: 'true', label: l10n.filesS3PathStylePath),
          DesktopSelectOption(
            value: 'false',
            label: l10n.filesS3PathStyleVirtualHost,
          ),
        ],
        onChanged: (value) => setState(() => _s3PathStyle = value),
      ),
    ];
  }

  Widget _select(
    String label,
    String value,
    List<String> options,
    ValueChanged<String> onChanged,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: DesktopType.caption(DesktopSkin.of(context).text3)),
        const SizedBox(height: 6),
        DesktopSelect<String>(
          value: value,
          options: [
            for (final option in options)
              DesktopSelectOption(value: option, label: option),
          ],
          onChanged: onChanged,
        ),
      ],
    ),
  );
}
