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
    if (_isOAuthAccount(saved)) {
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
