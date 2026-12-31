import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/desktop_brand.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop/widgets/desktop_error_view.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/errors/error_code_l10n.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/utils/clipboard_writer.dart';
import 'package:omninest/core/utils/download_url_opener.dart';
import 'package:omninest/core/utils/file_saver.dart';
import 'package:omninest/core/utils/file_size_formatter.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/features/files/application/file_browser_controller.dart';
import 'package:omninest/features/files/application/public_share_service.dart';
import 'package:omninest/features/files/domain/public_share.dart';
import 'package:omninest/features/files/presentation/pages/file_browser_page.dart';

/// 桌面端公开文件/文件夹分享预览页（对齐 `/s/:token`）。
class DesktopFileSharePreviewPage extends ConsumerStatefulWidget {
  const DesktopFileSharePreviewPage({
    required this.token,
    this.initialPassword,
    super.key,
  });

  final String token;
  final String? initialPassword;

  @override
  ConsumerState<DesktopFileSharePreviewPage> createState() =>
      _DesktopFileSharePreviewPageState();
}

class _ShareCrumb {
  const _ShareCrumb(this.id, this.name);
  final String id;
  final String name;
}

class _DesktopFileSharePreviewPageState
    extends ConsumerState<DesktopFileSharePreviewPage> {
  late final PublicShareService _service;
  final _passwordController = TextEditingController();
  String? _password;
  bool _needPassword = false;
  String? _passwordError;
  SharePreviewSuccess? _preview;
  String? _error;
  bool _loading = true;
  bool _saving = false;
  List<_ShareCrumb> _trail = const [];
  List<ShareChild> _children = const [];
  int _childTotal = 0;
  int _childPage = 0;
  bool _childHasMore = false;
  bool _childrenLoading = false;
  bool _childrenLoadingMore = false;
  String? _childrenError;
  int _childrenGeneration = 0;

  @override
  void initState() {
    super.initState();
    _password = widget.initialPassword;
    _passwordController.text = widget.initialPassword ?? '';
    _service = ref.read(publicShareServiceProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_loadPreview());
    });
  }

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  String? get _currentFolderId => _trail.isEmpty ? null : _trail.last.id;

  Future<void> _loadPreview() async {
    _childrenGeneration++;
    setState(() {
      _loading = true;
      _error = null;
      _passwordError = null;
      _trail = const [];
      _children = const [];
      _childTotal = 0;
      _childPage = 0;
      _childHasMore = false;
    });

    final result = await _service.preview(widget.token, password: _password);
    if (!mounted) return;
    setState(() {
      _loading = false;
      switch (result) {
        case SharePreviewSuccess():
          _preview = result;
          _needPassword = false;
          _passwordError = null;
        case SharePreviewNeedPassword(:final message):
          _needPassword = true;
          _passwordError = (_password?.isNotEmpty ?? false) ? message : null;
        case SharePreviewError(:final message):
          _error = message;
      }
    });

    if (_preview?.resourceType == 'FOLDER' && !_needPassword) {
      await _loadChildren(null);
    }
    if (!mounted) return;

    final session = await ref.read(authSessionProvider.future);
    if (!mounted) return;
    if (_preview != null &&
        !_needPassword &&
        _error == null &&
        _preview!.allowDownloads &&
        session.isAuthenticated &&
        _service.takePendingAccept(widget.token)) {
      await _acceptShare(askTarget: false);
    }
  }

  Future<void> _loadChildren(String? parentId) async {
    final generation = ++_childrenGeneration;
    setState(() {
      _childrenLoading = true;
      _childrenError = null;
      _children = const [];
      _childPage = 0;
      _childHasMore = false;
    });
    final result = await _service.listChildren(
      widget.token,
      parentId: parentId,
      page: 0,
    );
    if (!mounted || generation != _childrenGeneration) return;
    setState(() {
      _childrenLoading = false;
      switch (result) {
        case ShareChildrenSuccess(:final items, :final total):
          _children = items;
          _childTotal = total;
          _childHasMore = items.length < total;
        case ShareChildrenFailure(:final message):
          _childrenError = message;
      }
    });
  }

  Future<void> _loadMoreChildren() async {
    if (_childrenLoading || _childrenLoadingMore || !_childHasMore) return;
    final generation = _childrenGeneration;
    setState(() => _childrenLoadingMore = true);
    final nextPage = _childPage + 1;
    final result = await _service.listChildren(
      widget.token,
      parentId: _currentFolderId,
      page: nextPage,
    );
    if (!mounted || generation != _childrenGeneration) return;
    setState(() {
      _childrenLoadingMore = false;
      switch (result) {
        case ShareChildrenSuccess(:final items, :final total):
          final seen = _children.map((c) => c.id).toSet();
          _children = [
            ..._children,
            ...items.where((c) => !seen.contains(c.id)),
          ];
          _childTotal = total;
          _childPage = nextPage;
          _childHasMore = items.isNotEmpty && _children.length < total;
        case ShareChildrenFailure(:final message):
          _childrenError = message;
          _childHasMore = false;
      }
    });
  }

  Future<void> _downloadCurrentFile() async {
    final l10n = AppLocalizations.of(context);
    final preview = _preview;
    if (preview == null || !preview.allowDownloads) return;
    setState(() => _saving = true);
    final result = await _service.access(widget.token, password: _password);
    if (!mounted) return;
    setState(() => _saving = false);
    switch (result) {
      case ShareAccessSuccess(:final downloadUrl):
        await _openDownloadUrl(
          downloadUrl,
          fileName: preview.fileName,
          sizeBytes: preview.sizeBytes,
        );
      case ShareAccessFailure(:final message):
        showDesktopToast(
          context,
          l10n.messageForErrorCode(message, fallback: l10n.filesDownloadFailed),
          kind: DesktopToastKind.error,
        );
    }
  }

  Future<void> _openDownloadUrl(
    String url, {
    required String fileName,
    required int sizeBytes,
  }) async {
    final l10n = AppLocalizations.of(context);
    if (kIsWeb) {
      if (openDownloadUrl(url)) {
        showDesktopToast(context, l10n.filesDownloadOpened);
        return;
      }
      final copied = await copyTextToClipboard(url);
      if (!mounted) return;
      showDesktopToast(
        context,
        copied ? l10n.filesDownloadLinkCopied : l10n.clipboardCopyFailed,
        kind: copied ? DesktopToastKind.info : DesktopToastKind.error,
      );
      return;
    }
    try {
      final result = await saveDownloadUrlToLocalFile(
        url: url,
        fileName: fileName,
        sizeBytes: sizeBytes,
      );
      if (!mounted || result is LocalFileSaveCancelled) return;
      showDesktopToast(context, l10n.filesDownloadSaved);
    } on Exception catch (error) {
      if (!mounted) return;
      final reason = describeUserFacingError(error, l10n: l10n).displayMessage;
      showDesktopToast(
        context,
        '${l10n.filesDownloadFailed}: $reason',
        kind: DesktopToastKind.error,
      );
    }
  }

  Future<void> _acceptShare({bool askTarget = true}) async {
    if (_preview?.allowDownloads != true) return;
    final authState = ref.read(authSessionProvider);
    final isAuthenticated = authState.asData?.value.isAuthenticated ?? false;
    if (!isAuthenticated) {
      _service.markPendingAccept(widget.token);
      final redirect =
          Uri(path: '/s/${Uri.encodeComponent(widget.token)}').toString();
      if (mounted) {
        context.go('/login?redirect=${Uri.encodeQueryComponent(redirect)}');
      }
      return;
    }
    _service.takePendingAccept(widget.token);

    String? targetParentId;
    if (askTarget) {
      targetParentId = await showFilesFolderPickerDialog(context: context);
      if (!mounted || targetParentId == null) return;
    }

    setState(() => _saving = true);
    final result = await _service.accept(
      widget.token,
      password: _password,
      targetParentId: targetParentId,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    final l10n = AppLocalizations.of(context);
    switch (result) {
      case ShareAcceptSuccess():
        ref.invalidate(fileBrowserControllerProvider);
        showDesktopToast(
          context,
          l10n.filesSavedToMyFiles,
          icon: DesktopIcons.check,
        );
        context.go(DesktopRoutes.files);
      case ShareAcceptDuplicate(:final message):
        await showDesktopDialog<void>(
          context,
          builder:
              (ctx) => DesktopDialog(
                title: l10n.filesFileExists,
                content: Text(
                  l10n.messageForErrorCode(message, fallback: message),
                  style: DesktopType.body(DesktopSkin.of(ctx).text2),
                ),
                actions: [
                  DesktopButton(
                    label: l10n.filesGotIt,
                    variant: DesktopButtonVariant.primary,
                    onPressed: () => closeDesktopModal(ctx),
                  ),
                ],
              ),
        );
      case ShareAcceptError(:final message):
        showDesktopToast(
          context,
          l10n.filesSaveFailed(
            l10n.messageForErrorCode(message, fallback: message),
          ),
          kind: DesktopToastKind.error,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    return ColoredBox(
      color: skin.bg,
      child: Column(
        children: [
          Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: skin.line)),
            ),
            child: Row(
              children: [
                const DesktopBrandLockup(),
                const Spacer(),
                DesktopButton(
                  label: l10n.coreBackToPortal,
                  icon: DesktopIcons.home,
                  variant: DesktopButtonVariant.ghost,
                  onPressed:
                      () => exitDetailRoute(
                        context,
                        fallbackRoute: DesktopRoutes.home,
                      ),
                ),
              ],
            ),
          ),
          Expanded(child: _buildBody(context)),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    if (_loading) return const Center(child: AppLoading());
    if (_error != null) {
      return DesktopErrorView(
        message: l10n.messageForErrorCode(_error!, fallback: _error),
        onRetry: _loadPreview,
      );
    }
    if (_needPassword) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: DesktopCard(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: skin.accentWash(0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: skin.accentWash(0.32)),
                    ),
                    child: Icon(
                      DesktopIcons.lock,
                      size: 20,
                      color: skin.accent,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.filesPasswordAccess,
                  style: DesktopType.panelTitle(skin.text),
                ),
                if (_passwordError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    l10n.messageForErrorCode(
                      _passwordError!,
                      fallback: _passwordError,
                    ),
                    style: DesktopType.dense(skin.bad),
                  ),
                ],
                const SizedBox(height: 16),
                DesktopTextField(
                  controller: _passwordController,
                  obscure: true,
                  hint: l10n.filesEnterPassword,
                  onSubmitted: (_) {
                    _password = _passwordController.text.trim();
                    unawaited(_loadPreview());
                  },
                ),
                const SizedBox(height: 14),
                DesktopButton(
                  label: l10n.filesAccess,
                  variant: DesktopButtonVariant.primary,
                  fullWidth: true,
                  onPressed: () {
                    _password = _passwordController.text.trim();
                    unawaited(_loadPreview());
                  },
                ),
              ],
            ),
          ),
        ),
      );
    }
    final preview = _preview;
    if (preview == null) return const SizedBox.shrink();
    if (preview.resourceType == 'FOLDER') {
      return _buildFolderBody(context, preview);
    }
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: DesktopCard(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: skin.accentWash(0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: skin.accentWash(0.32)),
                    ),
                    child: Icon(
                      DesktopIcons.file,
                      size: 22,
                      color: skin.accent,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          preview.fileName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.panelTitle(skin.text),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          formatFileSize(preview.sizeBytes),
                          style: DesktopType.caption(skin.text3),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              if (preview.allowDownloads)
                Row(
                  children: [
                    Expanded(
                      child: DesktopButton(
                        label: l10n.filesDownload,
                        icon: DesktopIcons.download,
                        variant: DesktopButtonVariant.soft,
                        busy: _saving,
                        onPressed: _saving ? null : _downloadCurrentFile,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DesktopButton(
                        label: l10n.filesSaveToMyFiles,
                        icon: DesktopIcons.folder,
                        variant: DesktopButtonVariant.primary,
                        busy: _saving,
                        onPressed: _saving ? null : () => _acceptShare(),
                      ),
                    ),
                  ],
                )
              else
                Text(
                  l10n.filesDownloadsDisabled,
                  style: DesktopType.dense(skin.text3),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFolderBody(BuildContext context, SharePreviewSuccess preview) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final currentName = _trail.isEmpty ? preview.fileName : _trail.last.name;

    return DesktopScrollTopFade(
      child: SingleChildScrollView(
        child: DesktopPage(
          maxWidth: 960,
          children: [
            DesktopPageHead(
              eyebrow: l10n.filesShareItemCount(_childTotal),
              title: currentName,
              actions: [
                if (_trail.isNotEmpty)
                  DesktopButton(
                    label: l10n.coreBack,
                    icon: DesktopIcons.left,
                    variant: DesktopButtonVariant.soft,
                    onPressed: () {
                      setState(
                        () => _trail = _trail.sublist(0, _trail.length - 1),
                      );
                      unawaited(_loadChildren(_currentFolderId));
                    },
                  ),
                if (preview.allowDownloads)
                  DesktopButton(
                    label:
                        _trail.isEmpty
                            ? l10n.filesSaveToMyFiles
                            : l10n.filesSaveWholeSharedFolder,
                    icon: DesktopIcons.folder,
                    variant: DesktopButtonVariant.primary,
                    busy: _saving,
                    onPressed: _saving ? null : () => _acceptShare(),
                  ),
              ],
            ),
            if (_childrenLoading)
              const SizedBox(height: 180, child: Center(child: AppLoading()))
            else if (_childrenError != null)
              DesktopErrorView(
                message: l10n.messageForErrorCode(
                  _childrenError!,
                  fallback: _childrenError,
                ),
                onRetry: () => _loadChildren(_currentFolderId),
              )
            else if (_children.isEmpty)
              DesktopCard(
                child: DesktopEmpty(
                  icon: DesktopIcons.folder,
                  message: l10n.filesEmpty,
                ),
              )
            else
              DesktopCard(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: [
                    for (var i = 0; i < _children.length; i++) ...[
                      if (i > 0) Divider(height: 1, color: skin.line),
                      _DesktopShareChildRow(
                        child: _children[i],
                        allowDownloads: preview.allowDownloads,
                        onTap: () {
                          final item = _children[i];
                          if (item.isFolder) {
                            setState(
                              () =>
                                  _trail = [
                                    ..._trail,
                                    _ShareCrumb(item.id, item.name),
                                  ],
                            );
                            unawaited(_loadChildren(item.id));
                          } else if (preview.allowDownloads &&
                              item.downloadUrl != null &&
                              item.downloadUrl!.isNotEmpty) {
                            unawaited(
                              _openDownloadUrl(
                                item.downloadUrl!,
                                fileName: item.name,
                                sizeBytes: item.sizeBytes,
                              ),
                            );
                          }
                        },
                      ),
                    ],
                    if (_childHasMore)
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: DesktopButton(
                          label: l10n.photosLoadMore(
                            _children.length,
                            _childTotal,
                          ),
                          variant: DesktopButtonVariant.soft,
                          busy: _childrenLoadingMore,
                          onPressed:
                              _childrenLoadingMore ? null : _loadMoreChildren,
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DesktopShareChildRow extends StatelessWidget {
  const _DesktopShareChildRow({
    required this.child,
    required this.allowDownloads,
    required this.onTap,
  });

  final ShareChild child;
  final bool allowDownloads;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final showTrailingIcon = child.isFolder || allowDownloads;
    return DesktopHover(
      builder: (context, hovered) {
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: showTrailingIcon ? onTap : null,
          child: Container(
            color:
                hovered && showTrailingIcon ? skin.raise2 : Colors.transparent,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Row(
              children: [
                Icon(
                  child.isFolder ? DesktopIcons.folder : DesktopIcons.file,
                  size: 18,
                  color: child.isFolder ? skin.accent : skin.text2,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    child.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DesktopType.body(skin.text),
                  ),
                ),
                const SizedBox(width: 12),
                if (!child.isFolder)
                  Text(
                    formatFileSize(child.sizeBytes),
                    style: DesktopType.mono(skin.text3),
                  ),
                if (showTrailingIcon) ...[
                  const SizedBox(width: 8),
                  Icon(
                    child.isFolder
                        ? DesktopIcons.chevron
                        : DesktopIcons.download,
                    size: 16,
                    color: skin.text3,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
