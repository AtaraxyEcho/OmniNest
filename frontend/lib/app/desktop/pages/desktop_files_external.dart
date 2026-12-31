part of 'desktop_files_page.dart';

bool _isOAuthAccount(ExternalStorageAccount account) => const {
  'ONEDRIVE',
  'GDRIVE',
  'GOOGLE_DRIVE',
  'DROPBOX',
}.contains(account.provider.toUpperCase());

/// 桌面外部存储：账号维护、授权、远端分页浏览与定向导入共用 controller。
class _ExternalSection extends ConsumerWidget {
  const _ExternalSection({required this.state, required this.controller});

  final FileBrowserState? state;
  final FileBrowserController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final accounts =
        state?.externalAccounts ?? const <ExternalStorageAccount>[];
    final browsing = state?.externalBrowseAccountId != null;
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 卡片顶栏已展示「外部存储」主标题，内容区只保留右对齐的新增动作，避免双标题叠放。
              Align(
                alignment: Alignment.centerRight,
                child: DesktopButton(
                  label: l10n.filesAddExternalStorage,
                  icon: DesktopIcons.plus,
                  variant: DesktopButtonVariant.soft,
                  onPressed:
                      () => unawaited(_showExternalAccountDialog(context)),
                ),
              ),
              const SizedBox(height: 14),
              if (accounts.isEmpty)
                DesktopEmpty(
                  icon: DesktopIcons.server,
                  message: l10n.filesExternalEmptyMessage,
                  actionLabel: l10n.filesAddExternalStorage,
                  onAction:
                      () => unawaited(_showExternalAccountDialog(context)),
                )
              else
                Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  children: [
                    for (var i = 0; i < accounts.length; i++)
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 370),
                        child: _accountCard(context, accounts[i]),
                      ),
                  ],
                ),
              if (browsing) const SizedBox(height: 18),
            ],
          ),
        ),
        if (browsing)
          ..._buildExternalBrowseSlivers(
            context: context,
            state: state!,
            controller: controller,
          ),
      ],
    );
  }

  Widget _accountCard(BuildContext context, ExternalStorageAccount account) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: skin.raise,
        borderRadius: BorderRadius.circular(DesktopMetrics.radius),
        border: Border.all(color: skin.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(DesktopIcons.cloud, size: 18, color: skin.accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  account.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DesktopType.cardTitle(skin.text),
                ),
              ),
              DesktopIconButton(
                icon: DesktopIcons.edit,
                size: 26,
                iconSize: 14,
                tooltip: l10n.filesEditExternalStorage,
                onPressed:
                    () => unawaited(
                      _showExternalAccountDialog(context, account: account),
                    ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${account.provider} · ${account.status}',
            style: DesktopType.caption(skin.text3),
          ),
          if (account.lastErrorCode case final errorCode?) ...[
            const SizedBox(height: 4),
            Text(
              l10n.messageForErrorCode(
                errorCode,
                fallback: l10n.filesLoadFailed(l10n.filesTestConnection),
              ),
              style: DesktopType.caption(DesktopPalette.danger),
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              DesktopButton(
                label: l10n.filesBrowseRemote,
                icon: DesktopIcons.folder,
                variant: DesktopButtonVariant.soft,
                onPressed:
                    () => unawaited(
                      _runExternalAction(
                        context,
                        l10n.filesBrowseRemote,
                        () => controller.browseExternalStorage(account.id),
                      ),
                    ),
              ),
              if (_isOAuthAccount(account))
                DesktopButton(
                  label: l10n.filesAuthorizeAccount,
                  icon: DesktopIcons.link,
                  onPressed:
                      () => unawaited(
                        _authorizeExternalAccount(context, account),
                      ),
                ),
              DesktopButton(
                label: l10n.filesTestConnection,
                icon: DesktopIcons.check,
                onPressed:
                    () => unawaited(
                      _runExternalAction(
                        context,
                        l10n.filesTestConnection,
                        () => controller.testExternalStorageConnection(
                          account.id,
                        ),
                      ),
                    ),
              ),
              DesktopButton(
                label: l10n.desktopFilesDisable,
                icon: DesktopIcons.close,
                onPressed:
                    () => unawaited(
                      _runExternalAction(
                        context,
                        l10n.desktopFilesDisable,
                        () => controller.disableExternalStorage(account),
                      ),
                    ),
              ),
              DesktopButton(
                label: l10n.filesDelete,
                icon: DesktopIcons.trash,
                variant: DesktopButtonVariant.danger,
                onPressed:
                    () => unawaited(
                      _confirmDeleteExternalAccount(
                        context,
                        controller,
                        account,
                      ),
                    ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 外部存储目录浏览面板 Sliver 列表：长目录项由 `SliverList.builder` 虚拟化构建，
/// 同时通过顶/中/底三段边框保持完整的卡片外壳。
List<Widget> _buildExternalBrowseSlivers({
  required BuildContext context,
  required FileBrowserState state,
  required FileBrowserController controller,
}) {
  final l10n = AppLocalizations.of(context);
  final skin = DesktopSkin.of(context);
  final accountId = state.externalBrowseAccountId!;
  final path = state.externalBrowsePath ?? '/';
  final enabled = !state.isBusy;
  final segments = path.split('/').where((part) => part.isNotEmpty).toList();
  final radius = Radius.circular(DesktopMetrics.radius);
  final showRows =
      !state.isExternalBrowseLoading &&
      state.externalBrowseError == null &&
      state.externalFiles.isNotEmpty;

  Widget breadcrumb(String label, String targetPath) => DesktopButton(
    label: label,
    variant: DesktopButtonVariant.ghost,
    onPressed:
        enabled
            ? () => unawaited(
              _runExternalAction(
                context,
                label,
                () => controller.browseExternalSubdirectory(
                  accountId,
                  targetPath,
                ),
              ),
            )
            : null,
  );

  return [
    SliverToBoxAdapter(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        decoration: BoxDecoration(
          color: skin.raise,
          borderRadius: BorderRadius.vertical(top: radius),
          border: Border(
            top: BorderSide(color: skin.line),
            left: BorderSide(color: skin.line),
            right: BorderSide(color: skin.line),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(DesktopIcons.folder, size: 18, color: skin.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        breadcrumb('/', '/'),
                        for (var i = 0; i < segments.length; i++) ...[
                          Text('/', style: DesktopType.caption(skin.text3)),
                          breadcrumb(
                            segments[i],
                            '/${segments.take(i + 1).join('/')}',
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                DesktopIconButton(
                  icon: DesktopIcons.close,
                  size: 26,
                  iconSize: 14,
                  tooltip: l10n.filesCloseBrowse,
                  onPressed: controller.closeExternalBrowse,
                ),
              ],
            ),
            if (state.externalSpace case final space?) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: skin.raise2,
                  borderRadius: BorderRadius.circular(
                    DesktopMetrics.radiusSmall,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.externalStorageSpace,
                      style: DesktopType.caption(skin.text2),
                    ),
                    const SizedBox(height: 8),
                    DesktopProgress(fraction: space.usagePercent),
                    const SizedBox(height: 7),
                    Text(
                      l10n.externalSpaceUsedOf(
                        formatFileSize(space.usedBytes),
                        formatFileSize(space.totalBytes),
                      ),
                      style: DesktopType.caption(skin.text3),
                    ),
                  ],
                ),
              ),
            ],
            if (state.isExternalBrowseLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 42),
                child: DesktopSkeletonRows(count: 3),
              )
            else if (state.externalBrowseError case final message?)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Column(
                  children: [
                    Icon(
                      DesktopIcons.info,
                      color: DesktopPalette.danger,
                      size: 26,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: DesktopType.body(skin.text2),
                    ),
                    const SizedBox(height: 12),
                    DesktopButton(
                      label: l10n.coreRetry,
                      icon: DesktopIcons.retry,
                      onPressed:
                          () => unawaited(
                            _runExternalAction(
                              context,
                              l10n.coreRetry,
                              () => controller.browseExternalStorage(
                                accountId,
                                path: path,
                              ),
                            ),
                          ),
                    ),
                  ],
                ),
              )
            else if (state.externalFiles.isEmpty)
              DesktopEmpty(
                icon: DesktopIcons.folder,
                message: l10n.filesDirectoryEmpty,
                actionLabel: null,
              ),
          ],
        ),
      ),
    ),
    if (showRows)
      SliverList.builder(
        itemCount: state.externalFiles.length,
        itemBuilder: (context, index) {
          final item = state.externalFiles[index];
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: skin.raise,
              border: Border(
                left: BorderSide(color: skin.line),
                right: BorderSide(color: skin.line),
              ),
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: skin.line)),
              ),
              child: Row(
                children: [
                  Icon(
                    item.isDir ? DesktopIcons.folder : DesktopIcons.file,
                    size: 17,
                    color: skin.text3,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.rowTitle(skin.text),
                        ),
                        if (!item.isDir) ...[
                          const SizedBox(height: 2),
                          Text(
                            formatFileSize(item.sizeBytes),
                            style: DesktopType.caption(skin.text3),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (item.isDir)
                    DesktopIconButton(
                      icon: DesktopIcons.chevron,
                      size: 28,
                      iconSize: 15,
                      tooltip: l10n.filesEnterFolder,
                      onPressed:
                          enabled
                              ? () => unawaited(
                                _runExternalAction(
                                  context,
                                  l10n.filesEnterFolder,
                                  () => controller.browseExternalSubdirectory(
                                    accountId,
                                    item.path,
                                  ),
                                ),
                              )
                              : null,
                    )
                  else
                    DesktopButton(
                      label: l10n.filesPreview,
                      icon: DesktopIcons.eye,
                      variant: DesktopButtonVariant.ghost,
                      onPressed:
                          enabled
                              ? () => unawaited(
                                _previewExternalItem(context, accountId, item),
                              )
                              : null,
                    ),
                  const SizedBox(width: 6),
                  DesktopButton(
                    label:
                        item.isDir
                            ? l10n.filesImportFolder
                            : l10n.filesImportFile,
                    icon: DesktopIcons.download,
                    onPressed:
                        enabled
                            ? () => unawaited(
                              _importExternalItem(
                                context,
                                controller,
                                accountId,
                                item,
                              ),
                            )
                            : null,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    SliverToBoxAdapter(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        decoration: BoxDecoration(
          color: skin.raise,
          borderRadius: BorderRadius.vertical(bottom: radius),
          border: Border(
            left: BorderSide(color: skin.line),
            right: BorderSide(color: skin.line),
            bottom: BorderSide(color: skin.line),
          ),
        ),
        child: DesktopPager(
          page: state.externalMeta.page,
          pageSize: state.externalMeta.size,
          totalItems: state.externalMeta.totalElements,
          onPageChanged:
              (page) => unawaited(
                _runExternalAction(
                  context,
                  l10n.filesBrowseRemote,
                  () => controller.browseExternalStorage(
                    accountId,
                    path: path,
                    page: page,
                  ),
                ),
              ),
          onPageSizeChanged:
              (size) => unawaited(
                _runExternalAction(
                  context,
                  l10n.filesBrowseRemote,
                  () => controller.browseExternalStorage(
                    accountId,
                    path: path,
                    page: 0,
                    size: size,
                  ),
                ),
              ),
        ),
      ),
    ),
  ];
}

class _ImportSpaceDialog extends StatefulWidget {
  const _ImportSpaceDialog({required this.initialSpace});

  final String initialSpace;

  @override
  State<_ImportSpaceDialog> createState() => _ImportSpaceDialogState();
}

class _ImportSpaceDialogState extends State<_ImportSpaceDialog> {
  late String _space = widget.initialSpace;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DesktopDialog(
      title: l10n.importSpaceSelectorTitle,
      width: 440,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.importSpaceSelectorDesc,
            style: DesktopType.body(DesktopSkin.of(context).text2),
          ),
          const SizedBox(height: 14),
          DesktopSelect<String>(
            value: _space,
            options: [
              DesktopSelectOption(
                value: 'PERSONAL',
                label: l10n.importToPersonalSpace,
              ),
              DesktopSelectOption(
                value: 'SHARED',
                label: l10n.importToSharedSpace,
              ),
            ],
            onChanged: (value) => setState(() => _space = value),
          ),
        ],
      ),
      actions: [
        DesktopButton(
          label: l10n.filesCancel,
          variant: DesktopButtonVariant.ghost,
          onPressed: () => closeDesktopModal(context),
        ),
        DesktopButton(
          label: l10n.filesImport,
          variant: DesktopButtonVariant.primary,
          onPressed: () => closeDesktopModal(context, _space),
        ),
      ],
    );
  }
}

Future<void> _openExternalAuthorizationUrl(
  BuildContext context,
  Uri uri,
  String url,
) async {
  final l10n = AppLocalizations.of(context);
  var copied = false;
  try {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    copied = !opened && await copyTextToClipboard(url);
  } on Object {
    copied = await copyTextToClipboard(url);
  }
  if (!context.mounted) return;
  if (copied) {
    showDesktopToast(
      context,
      l10n.desktopFilesLinkCopied,
      icon: DesktopIcons.copy,
    );
  }
}

Future<void> _runExternalAction(
  BuildContext context,
  String label,
  Future<void> Function() action,
) async {
  final l10n = AppLocalizations.of(context);
  try {
    await action();
  } on Object catch (error) {
    if (!context.mounted) return;
    showDesktopToast(
      context,
      failureToast(l10n, label, error),
      kind: DesktopToastKind.error,
      icon: DesktopIcons.info,
    );
  }
}

Future<void> _showExternalAccountDialog(
  BuildContext context, {
  ExternalStorageAccount? account,
}) async {
  final l10n = AppLocalizations.of(context);
  final fileController = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(fileBrowserControllerProvider.notifier);
  try {
    final connectors = await fileController.listExternalConnectors();
    if (!context.mounted) return;
    final draft = await showDesktopDialog<_ExternalAccountDraft>(
      context,
      builder:
          (dialogContext) =>
              _ExternalAccountDialog(account: account, connectors: connectors),
    );
    if (draft == null || !context.mounted) return;
    final ExternalStorageAccount saved;
    if (account == null) {
      saved = await fileController.createExternalStorage(
        provider: draft.provider,
        displayName: draft.displayName,
        encryptedCredentials: draft.credentialsJson,
      );
    } else {
      await fileController.updateExternalStorage(
        accountId: account.id,
        displayName: draft.displayName,
        encryptedCredentials: draft.credentialsJson,
      );
      saved = account;
    }
    if (!context.mounted) return;
    // 仅新建 OAuth 外部存储账号时自动拉起授权流程；编辑名称等属性不强迫重复授权。
    if (account == null && _isOAuthAccount(saved)) {
      await _authorizeExternalAccount(context, saved);
    }
  } on Object catch (error) {
    if (!context.mounted) return;
    showDesktopToast(
      context,
      failureToast(l10n, l10n.filesAddExternalStorage, error),
      kind: DesktopToastKind.error,
      icon: DesktopIcons.info,
    );
  }
}

Future<void> _confirmDeleteExternalAccount(
  BuildContext context,
  FileBrowserController controller,
  ExternalStorageAccount account,
) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showDesktopDialog<bool>(
    context,
    builder:
        (dialogContext) => DesktopDialog(
          eyebrow: l10n.filesExternalStorage,
          title: account.displayName,
          lead: Icon(DesktopIcons.trash, size: 20, color: DesktopPalette.bad),
          content: Text(
            l10n.filesDeleteConfirmMessage(account.displayName),
            style: DesktopType.dense(DesktopSkin.of(context).text2),
          ),
          actions: [
            DesktopButton(
              label: l10n.filesCancel,
              onPressed: () => closeDesktopModal(dialogContext, false),
            ),
            DesktopButton(
              label: l10n.filesDelete,
              icon: DesktopIcons.trash,
              variant: DesktopButtonVariant.danger,
              onPressed: () => closeDesktopModal(dialogContext, true),
            ),
          ],
        ),
  );
  if (confirmed != true || !context.mounted) {
    return;
  }
  await _runExternalAction(
    context,
    l10n.filesDelete,
    () => controller.deleteExternalStorage(account),
  );
}

Future<void> _authorizeExternalAccount(
  BuildContext context,
  ExternalStorageAccount account,
) async {
  final l10n = AppLocalizations.of(context);
  final fileController = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(fileBrowserControllerProvider.notifier);
  try {
    final url = await fileController.startExternalOAuth(
      connectorCode: account.provider,
      accountId: account.id,
    );
    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      throw const FormatException();
    }
    if (!context.mounted) return;
    await showDesktopDialog<void>(
      context,
      builder:
          (dialogContext) => DesktopDialog(
            title: l10n.filesAuthorizeAccount,
            lead: Icon(
              DesktopIcons.link,
              color: DesktopSkin.of(context).accent,
            ),
            width: 560,
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.filesAuthorizeHint,
                  style: DesktopType.body(DesktopSkin.of(context).text2),
                ),
                const SizedBox(height: 12),
                SelectableText(
                  url,
                  style: DesktopType.caption(DesktopSkin.of(context).text3),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  children: [
                    DesktopButton(
                      label: l10n.filesOpen,
                      icon: DesktopIcons.link,
                      onPressed:
                          () => unawaited(
                            _openExternalAuthorizationUrl(
                              dialogContext,
                              uri,
                              url,
                            ),
                          ),
                    ),
                    DesktopButton(
                      label: l10n.filesCopyLink,
                      icon: DesktopIcons.copy,
                      onPressed: () async {
                        final copied = await copyTextToClipboard(url);
                        if (!dialogContext.mounted) return;
                        showDesktopToast(
                          dialogContext,
                          copied
                              ? l10n.desktopFilesLinkCopied
                              : l10n.filesCopyLink,
                          icon: DesktopIcons.copy,
                          kind:
                              copied
                                  ? DesktopToastKind.success
                                  : DesktopToastKind.warn,
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
            actions: [
              DesktopButton(
                label: l10n.filesOAuthCompleted,
                variant: DesktopButtonVariant.primary,
                onPressed: () => closeDesktopModal(dialogContext),
              ),
            ],
          ),
    );
    if (!context.mounted) return;
    await _runExternalAction(
      context,
      l10n.filesAuthorizeAccount,
      () => fileController.testExternalStorageConnection(account.id),
    );
  } on Object catch (error) {
    if (!context.mounted) return;
    showDesktopToast(
      context,
      failureToast(l10n, l10n.filesAuthorizeAccount, error),
      kind: DesktopToastKind.error,
      icon: DesktopIcons.info,
    );
  }
}

Future<void> _importExternalItem(
  BuildContext context,
  FileBrowserController fileController,
  String accountId,
  ExternalFileItem item,
) async {
  final l10n = AppLocalizations.of(context);
  final current =
      ProviderScope.containerOf(
        context,
        listen: false,
      ).read(fileBrowserControllerProvider).asData?.value;
  final space = await showDesktopDialog<String>(
    context,
    builder:
        (dialogContext) => _ImportSpaceDialog(
          initialSpace: current?.spaceType == 'SHARED' ? 'SHARED' : 'PERSONAL',
        ),
  );
  if (space == null || !context.mounted) return;
  final confirmed = await showDesktopConfirm(
    context,
    title: l10n.filesImportConfirm,
    message:
        '${l10n.filesImportMessage(item.name)}\n${l10n.filesImportSizeGuardHint}',
    confirmLabel: l10n.filesImport,
  );
  if (!confirmed || !context.mounted) return;
  await _runExternalAction(context, l10n.filesImport, () async {
    await fileController.createImportTask(
      accountId,
      item.path,
      sourceKind: item.isDir ? 'DIRECTORY' : 'FILE',
      spaceType: space,
    );
    if (!context.mounted) return;
    showDesktopToast(context, l10n.filesImportQueued, icon: DesktopIcons.check);
  });
}

Future<void> _previewExternalItem(
  BuildContext context,
  String accountId,
  ExternalFileItem item,
) async {
  final target = ExternalFilePreviewTarget(
    accountId: accountId,
    path: item.path,
    name: item.name,
    sizeBytes: item.sizeBytes,
    mimeType: item.mimeType,
  );
  await showDesktopDialog<void>(
    context,
    builder:
        (dialogContext) => DesktopDialog(
          title: item.name,
          width: 920,
          content: SizedBox(
            height: 580,
            child: ExternalFilePreviewPage(target: target, embedded: true),
          ),
        ),
  );
}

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
          variant: DesktopButtonVariant.primary,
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
