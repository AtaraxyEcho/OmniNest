import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/mobile_shell/mobile_environment_scope.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/files_colors.dart';
import 'package:omninest/app/theme/mobile_app_theme.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/errors/error_code_l10n.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/utils/clipboard_writer.dart';
import 'package:omninest/core/utils/download_url_opener.dart';
import 'package:omninest/core/utils/file_saver.dart';
import 'package:omninest/core/utils/file_size_formatter.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/core/log/dev_log.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/infinite_scroll.dart';
import 'package:omninest/core/widgets/mobile_login_brand_mark.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/bundled_wallpaper_poster.dart';
import 'package:omninest/features/files/application/file_browser_controller.dart';
import 'package:omninest/features/files/application/public_share_service.dart';
import 'package:omninest/features/files/domain/public_share.dart';
import 'package:omninest/features/files/presentation/pages/file_browser_page.dart';
import 'package:omninest/features/files/presentation/widgets/files_dialog.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';

/// 文件分享预览页面（公开，无需登录即可查看）。
class FileSharePreviewPage extends ConsumerStatefulWidget {
  const FileSharePreviewPage({
    required this.token,
    this.initialPassword,
    super.key,
  });

  final String token;
  final String? initialPassword;

  @override
  ConsumerState<FileSharePreviewPage> createState() =>
      _FileSharePreviewPageState();
}

class _MobileSharePanel extends StatelessWidget {
  const _MobileSharePanel({required this.child});

  final Widget child;
  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Center(
      child: Container(
        margin: const EdgeInsets.all(16),
        constraints: const BoxConstraints(maxWidth: 436),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: env.surfaceRaised,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: env.line13),
          boxShadow: [BoxShadow(color: env.cardGlow, blurRadius: 35)],
        ),
        child: child,
      ),
    );
  }
}

class _FileSharePreviewPageState extends ConsumerState<FileSharePreviewPage> {
  late final PublicShareService _service;
  String? _password;
  bool _needPassword = false;

  /// 提取码被服务端拒绝时的提示；首次要求输入时保持为空。
  String? _passwordError;
  SharePreviewSuccess? _preview;
  String? _error;
  bool _loading = true;
  bool _saving = false;
  bool _downloading = false;
  List<_ShareFolderCrumb> _trail = const [];
  List<ShareChild> _children = const [];
  int _childTotal = 0;
  int _childPage = 0;
  bool _childHasMore = false;
  bool _childrenLoading = false;
  bool _childrenLoadingMore = false;
  String? _childrenError;

  /// 目录切换世代号：快速「进入子目录再立刻返回上级」时两个请求并发在途，
  /// 慢返回的旧目录结果必须按世代号丢弃，否则会用旧列表覆盖当前目录。
  int _childrenGeneration = 0;

  @override
  void initState() {
    super.initState();
    _password = widget.initialPassword;
    _service = ref.read(publicShareServiceProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadPreview();
    });
  }

  Future<void> _loadPreview() async {
    // 重新预览（例如换口令）会重建整棵子树，在途的子项结果必须作废。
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
          // 预览成功即代表已通过服务端授权（口令或缓存会话），不能再以
          // “链接带口令”为由要求二次输入。
          _preview = result;
          _needPassword = false;
          _passwordError = null;
        case SharePreviewNeedPassword(:final message):
          _needPassword = true;
          // 已经提交过提取码仍被拒，才把服务端文案当错误显示；
          // 首次要求输入不是错误，否则一进页面就满屏红。
          _passwordError = (_password?.isNotEmpty ?? false) ? message : null;
        case SharePreviewError(:final message):
          _error = message;
      }
    });

    if (_preview?.resourceType == 'FOLDER' && !_needPassword) {
      await _loadChildren(null);
    }

    if (!mounted) return;

    // 登录回跳后自动完成刚才被登录打断的转存；未登录时保留标记，等用户登录。
    final session = await ref.read(authSessionProvider.future);
    if (!mounted) {
      return;
    }
    // 只有预览成功才允许消费待转存标记；需要提取码或加载出错时必须保留标记，
    // 否则用户解锁后不会再自动继续转存。
    if (_preview != null &&
        !_needPassword &&
        _error == null &&
        _preview!.allowDownloads &&
        session.isAuthenticated &&
        _service.takePendingAccept(widget.token)) {
      // 登录回跳的自动转存沿用根目录，避免恢复流程里再弹出目录选择。
      await _acceptShare(askTarget: false);
    }
  }

  /// 逐级读取分享子树；服务端只放行根目录之下的节点，越界一律按不存在处理。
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
      page: _childPage,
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
          _children = const [];
          _childTotal = 0;
          _childHasMore = false;
          _childrenError = message;
      }
    });
  }

  /// 触底续页：按已有条目数量取下一页并去重追加，失败静默等下次触底重试。
  Future<void> _loadMoreChildren(String? parentId) async {
    if (_childrenLoading || _childrenLoadingMore || !_childHasMore) {
      return;
    }
    final generation = _childrenGeneration;
    setState(() => _childrenLoadingMore = true);
    final nextPage = _childPage + 1;
    final result = await _service.listChildren(
      widget.token,
      parentId: parentId,
      page: nextPage,
    );
    if (!mounted || generation != _childrenGeneration) return;
    setState(() {
      _childrenLoadingMore = false;
      switch (result) {
        case ShareChildrenSuccess(:final items, :final total):
          final seen = _children.map((child) => child.id).toSet();
          _children = [
            ..._children,
            ...items.where((child) => !seen.contains(child.id)),
          ];
          _childTotal = total;
          _childPage = nextPage;
          // 空页必须终止：只按 total 比较时，服务端提前返空会让触底无限重投。
          _childHasMore = items.isNotEmpty && _children.length < total;
        case ShareChildrenFailure(:final message):
          _childrenError = message;
          _childHasMore = false;
      }
    });
  }

  String? get _currentFolderId => _trail.isEmpty ? null : _trail.last.id;

  Future<void> _descend(ShareChild folder) async {
    setState(() {
      _trail = [..._trail, _ShareFolderCrumb(folder.id, folder.name)];
    });
    await _loadChildren(folder.id);
  }

  Future<void> _ascend() async {
    if (_trail.isEmpty) return;
    setState(() {
      _trail = _trail.sublist(0, _trail.length - 1);
    });
    await _loadChildren(_currentFolderId);
  }

  Future<void> _openChild(ShareChild child) async {
    final url = child.downloadUrl;
    if (url == null || url.isEmpty) {
      return;
    }
    await _openDownloadUrl(
      url,
      fileName: child.name,
      sizeBytes: child.sizeBytes,
    );
  }

  /// 单文件分享免登录直接下载：后端 `GET /s/{token}` 凭分享会话即可签发地址。
  Future<void> _downloadCurrentFile() async {
    final l10n = AppLocalizations.of(context);
    final preview = _preview;
    if (preview == null || !preview.allowDownloads || _saving || _downloading) {
      return;
    }
    _downloading = true;
    setState(() => _saving = true);
    try {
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
          showOmniFeedback(
            context,
            l10n.messageForErrorCode(
              message,
              fallback: l10n.filesDownloadFailed,
            ),
            severity: OmniFeedbackSeverity.error,
          );
      }
    } finally {
      _downloading = false;
      if (mounted && _saving) {
        setState(() => _saving = false);
      }
    }
  }

  /// 与文件页同一口径：Web 开新标签，桌面与移动流式落盘。
  Future<void> _openDownloadUrl(
    String url, {
    required String fileName,
    required int sizeBytes,
  }) async {
    final l10n = AppLocalizations.of(context);
    if (kIsWeb) {
      if (openDownloadUrl(url)) {
        if (!mounted) return;
        showOmniFeedback(
          context,
          l10n.filesDownloadOpened,
          severity: OmniFeedbackSeverity.success,
        );
        return;
      }
      final copied = await copyTextToClipboard(url);
      if (!mounted) return;
      showOmniFeedback(
        context,
        copied ? l10n.filesDownloadLinkCopied : l10n.clipboardCopyFailed,
        severity:
            copied ? OmniFeedbackSeverity.success : OmniFeedbackSeverity.error,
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
      showOmniFeedback(
        context,
        l10n.filesDownloadSaved,
        severity: OmniFeedbackSeverity.success,
      );
    } on Exception catch (error) {
      if (!mounted) return;
      final reason = describeUserFacingError(error, l10n: l10n).displayMessage;
      showOmniFeedback(
        context,
        '${l10n.filesDownloadFailed}: $reason',
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  Future<void> _onPasswordSubmit(String password) async {
    _password = password;
    await _loadPreview();
  }

  Future<void> _acceptShare({bool askTarget = true}) async {
    if (_saving || _downloading || _preview?.allowDownloads != true) {
      return;
    }
    // 检查登录状态
    final authState = ref.read(authSessionProvider);
    final isAuthenticated = authState.asData?.value.isAuthenticated ?? false;
    if (!isAuthenticated) {
      // 密码不进 URL：地址栏/历史/收藏不得留存分享口令；已授权的会话令牌
      // 留在 PublicShareService 内存里，登录回跳后直接复用并继续转存。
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
      if (!mounted || targetParentId == null) {
        return;
      }
    }

    setState(() => _saving = true);

    final result = await _service.accept(
      widget.token,
      password: _password,
      targetParentId: targetParentId,
    );

    if (!mounted) return;
    setState(() => _saving = false);

    switch (result) {
      case ShareAcceptSuccess():
        try {
          // 转存直接写入个人空间，回到文件页前必须重载列表，否则看不到新文件。
          await ref.read(fileBrowserControllerProvider.notifier).showFiles();
        } on Exception catch (error) {
          devLog('转存后刷新文件列表失败: $error');
        }
        if (!mounted) return;
        showOmniFeedback(
          context,
          AppLocalizations.of(context).filesSavedToMyFiles,
          severity: OmniFeedbackSeverity.success,
        );
        context.go('/files');
      case ShareAcceptDuplicate(:final message):
        showFilesDialog<void>(
          context: context,
          builder:
              (ctx) => FilesDialogFrame(
                title: AppLocalizations.of(context).filesFileExists,
                body: Text(
                  AppLocalizations.of(
                    context,
                  ).messageForErrorCode(message, fallback: message),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text(AppLocalizations.of(context).filesGotIt),
                  ),
                ],
              ),
        );
      case ShareAcceptError(:final message):
        showOmniFeedback(
          context,
          AppLocalizations.of(context).filesSaveFailed(
            AppLocalizations.of(
              context,
            ).messageForErrorCode(message, fallback: message),
          ),
          severity: OmniFeedbackSeverity.error,
        );
    }
  }

  bool _useMobileSkin(BuildContext context) {
    return MediaQuery.sizeOf(context).width < 1200 || isMobileOrTouchWeb;
  }

  @override
  Widget build(BuildContext context) {
    // 原型 App.tsx:829-854：手机、平板（含 1200dp+ 触控平板）均套用 Living Glass 圆角卡片与环境色系。
    final compact = _useMobileSkin(context);
    Widget buildScaffold(BuildContext ctx) {
      return PopScope(
        canPop: _trail.isEmpty,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) {
            return;
          }
          if (_trail.isNotEmpty) {
            unawaited(_ascend());
          }
        },
        child: Scaffold(
          backgroundColor:
              compact ? Colors.transparent : ctx.filesColors.surface,
          // 本页挂在应用壳层之外：刘海/横屏会切到卡片，同时路由本身没有
          // 任何返回入口，访客直达链接后会被困在此页。
          body: SafeArea(
            child: Column(
              children: [
                _buildTopBar(ctx),
                Expanded(child: _buildMobileBody(ctx)),
              ],
            ),
          ),
        ),
      );
    }

    if (!compact) {
      return buildScaffold(context);
    }
    final baseTheme = Theme.of(context);
    final appearance = ref.watch(desktopAppearanceProvider);
    final palette = mobileEnvPaletteFor(
      baseTheme,
      accent: appearance.accent,
      solidSurface: appearance.mobileChromeSolid,
    );
    final shellTheme = MobileAppTheme.resolve(
      baseTheme,
      envPalette: palette,
    ).withEnvPalette(palette);
    final mobileFiles = FilesColors.of(context).copyWith(
      surface: palette.stage,
      surfaceContainerHighest: Colors.transparent,
      onSurface: palette.ink,
      onSurfaceVariant: palette.inkMuted,
      outlineVariant: palette.line07,
      primary: palette.accentInk,
      error: palette.statusDanger,
    );
    final themed = shellTheme.copyWith(
      extensions: [
        for (final extension in shellTheme.extensions.values)
          if (extension is! FilesColors) extension,
        mobileFiles,
      ],
    );
    return Theme(
      data: themed,
      child: MobileEnvironmentScope(
        photographic: true,
        child: _SharePhotoBackdrop(child: Builder(builder: buildScaffold)),
      ),
    );
  }

  Widget _buildMobileBody(BuildContext context) {
    final body = _buildBody();
    final folder = _preview?.resourceType == 'FOLDER';
    if (!_useMobileSkin(context)) {
      return body;
    }
    if (folder) {
      return MobilePageSurface(exposeBackdrop: false, child: body);
    }
    return _MobileSharePanel(child: body);
  }

  /// 顶部逃生控件：48dp 返回键，栈内 pop、直达链接兜底回门户。
  Widget _buildTopBar(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = _useMobileSkin(context);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 4, vertical: 2),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 48,
            child: IconButton(
              tooltip: l10n.coreBackToPortal,
              icon: const Icon(Icons.arrow_back_rounded),
              style:
                  compact
                      ? IconButton.styleFrom(
                        backgroundColor: context.env.iconButtonGlass,
                        foregroundColor: context.env.ink,
                        side: BorderSide(color: context.env.line10),
                        minimumSize: const Size.square(48),
                      )
                      : null,
              onPressed:
                  () => exitDetailRoute(context, fallbackRoute: '/portal'),
            ),
          ),
          if (compact) ...[
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                l10n.filesPreview,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.env.ink,
                  fontSize: AppTypography.titleMedium,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const AppLoading();

    if (_error != null) {
      return _buildErrorView(
        AppLocalizations.of(
          context,
        ).messageForErrorCode(_error!, fallback: _error),
      );
    }

    if (_needPassword) {
      return _PasswordPrompt(
        initialPassword: _password,
        errorText: _passwordError,
        onSubmit: _onPasswordSubmit,
      );
    }

    if (_preview == null) return const SizedBox.shrink();

    if (_preview!.resourceType == 'FOLDER') {
      return _buildFolderView(context);
    }

    return _PreviewCard(
      preview: _preview!,
      saving: _saving,
      onAccept: () => _acceptShare(),
      onDownload: _downloadCurrentFile,
    );
  }

  /// 文件夹分享：顶部是面包屑与当前目录，中部是可滚动的子项列表，底部保留整份保存入口。
  Widget _buildFolderView(BuildContext context) {
    return Column(
      children: [
        _buildTrailBar(context),
        Expanded(child: _buildChildList(context)),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child:
              _preview!.allowDownloads
                  ? _SaveToMyFilesButton(
                    saving: _saving,
                    onAccept: () => _acceptShare(),
                    label:
                        _trail.isEmpty
                            ? null
                            : AppLocalizations.of(
                              context,
                            ).filesSaveWholeSharedFolder,
                  )
                  : Text(
                    AppLocalizations.of(context).filesDownloadsDisabled,
                    style: TextStyle(
                      fontSize: AppTypography.bodyMedium,
                      color: context.filesColors.onSurfaceVariant,
                    ),
                  ),
        ),
      ],
    );
  }

  Widget _buildTrailBar(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final currentName = _trail.isEmpty ? _preview!.fileName : _trail.last.name;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: context.filesColors.outlineVariant),
        ),
      ),
      child: Row(
        children: [
          if (_trail.isNotEmpty)
            IconButton(
              tooltip: l10n.coreBack,
              icon: const Icon(Icons.arrow_upward_rounded, size: 20),
              onPressed: _ascend,
            ),
          Expanded(
            child: Text(
              currentName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppTypography.titleMedium,
                fontWeight: FontWeight.w700,
                color: context.filesColors.onSurface,
              ),
            ),
          ),
          if (!_childrenLoading && _childrenError == null)
            Text(
              l10n.filesShareItemCount(_childTotal),
              style: TextStyle(
                fontSize: AppTypography.labelMedium,
                color: context.filesColors.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildChildList(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_childrenLoading) {
      return const AppLoading();
    }
    if (_childrenError != null) {
      return _buildErrorView(
        l10n.messageForErrorCode(_childrenError!, fallback: _childrenError),
      );
    }
    if (_children.isEmpty) {
      return Center(
        child: Text(
          l10n.filesFolderEmpty,
          style: TextStyle(
            fontSize: AppTypography.bodyMedium,
            color: context.filesColors.onSurfaceVariant,
          ),
        ),
      );
    }
    return InfiniteScrollTrigger(
      enabled: _childHasMore && !_childrenLoadingMore,
      onLoadMore: () => unawaited(_loadMoreChildren(_currentFolderId)),
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        itemCount: _children.length,
        itemBuilder:
            (context, index) => _buildChildRow(context, _children[index]),
      ),
    );
  }

  Widget _buildChildRow(BuildContext context, ShareChild child) {
    return Material(
      type: MaterialType.transparency,
      child: ListTile(
        onTap: () {
          if (child.isFolder) {
            unawaited(_descend(child));
            return;
          }
          unawaited(_openChild(child));
        },
        leading: Icon(
          child.isFolder
              ? Icons.folder_rounded
              : Icons.insert_drive_file_outlined,
          size: 22,
          color: context.filesColors.primary,
        ),
        title: Text(
          child.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: AppTypography.bodyLarge,
            color: context.filesColors.onSurface,
          ),
        ),
        trailing: Text(
          child.isFolder ? '' : formatFileSize(child.sizeBytes),
          style: TextStyle(
            fontSize: AppTypography.labelMedium,
            color: context.filesColors.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  Widget _buildErrorView(String message) {
    return Center(
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(horizontal: 16),
        constraints: BoxConstraints(maxWidth: 416),
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: context.filesColors.surfaceContainerHighest,
          borderRadius: BorderRadius.zero,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              color: context.filesColors.error,
              size: 48,
            ),
            const SizedBox(height: 16),
            Text(
              AppLocalizations.of(context).filesShareAccessError,
              style: TextStyle(
                fontSize: AppTypography.titleMedium,
                fontWeight: FontWeight.w700,
                color: context.filesColors.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.filesColors.onSurfaceVariant,
                fontSize: AppTypography.bodyMedium,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _loadPreview,
              child: Text(AppLocalizations.of(context).filesRetry),
            ),
          ],
        ),
      ),
    );
  }
}

class _SharePhotoBackdrop extends StatelessWidget {
  const _SharePhotoBackdrop({required this.child});

  final Widget child;
  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Stack(
      fit: StackFit.expand,
      children: [
        const Positioned.fill(child: BundledWallpaperPoster()),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  env.stage.withValues(alpha: 0.28),
                  env.stage.withValues(alpha: 0.92),
                ],
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// 密码输入提示。
class _PasswordPrompt extends StatefulWidget {
  const _PasswordPrompt({
    required this.onSubmit,
    this.initialPassword,
    this.errorText,
  });

  final ValueChanged<String> onSubmit;
  final String? initialPassword;

  /// 提取码被拒绝时的提示文案，为空表示首次要求输入。
  final String? errorText;

  @override
  State<_PasswordPrompt> createState() => _PasswordPromptState();
}

class _PasswordPromptState extends State<_PasswordPrompt> {
  late final TextEditingController _controller;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialPassword);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isMobileLike = MediaQuery.sizeOf(context).width < 1200;
    final env = context.env;
    return Center(
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(horizontal: 16),
        constraints: const BoxConstraints(maxWidth: 420),
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color:
              isMobileLike
                  ? env.sheetSolid
                  : context.filesColors.surfaceContainerHighest,
          borderRadius:
              isMobileLike ? BorderRadius.circular(24) : BorderRadius.zero,
          border: isMobileLike ? Border.all(color: env.line10) : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isMobileLike)
              const MobileLoginBrandMark(size: 48)
            else
              Icon(
                Icons.lock_outline_rounded,
                color: context.filesColors.primary,
                size: 48,
              ),
            const SizedBox(height: 16),
            Text(
              AppLocalizations.of(context).filesPasswordAccess,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: isMobileLike ? AppTypography.serifFamily : null,
                fontFamilyFallback:
                    isMobileLike ? AppTypography.serifFamilyFallback : null,
                color: isMobileLike ? env.ink : context.filesColors.onSurface,
                fontSize:
                    isMobileLike
                        ? AppTypography.headlineSection
                        : AppTypography.titleMedium,
                fontWeight: isMobileLike ? FontWeight.w400 : FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              AppLocalizations.of(context).filesEnterSharePassword,
              style: TextStyle(
                color: context.filesColors.onSurfaceVariant,
                fontSize: AppTypography.bodyMedium,
              ),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _controller,
              obscureText: _obscure,
              autofocus: widget.initialPassword == null,
              style: TextStyle(color: context.filesColors.onSurface),
              decoration: InputDecoration(
                hintText: AppLocalizations.of(context).filesEnterPassword,
                errorText:
                    widget.errorText == null
                        ? null
                        : AppLocalizations.of(context).messageForErrorCode(
                          widget.errorText!,
                          fallback: widget.errorText,
                        ),
                hintStyle: TextStyle(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
                ),
                prefixIcon: const Icon(Icons.key_rounded, size: 18),
                suffixIcon: IconButton(
                  tooltip:
                      _obscure
                          ? AppLocalizations.of(context).coreShowPassword
                          : AppLocalizations.of(context).coreHidePassword,
                  icon: Icon(
                    _obscure ? Icons.visibility_off : Icons.visibility,
                    size: 18,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
                border: OutlineInputBorder(borderRadius: BorderRadius.zero),
              ),
              onSubmitted: (v) {
                if (v.isNotEmpty) widget.onSubmit(v);
              },
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  final text = _controller.text.trim();
                  if (text.isNotEmpty) widget.onSubmit(text);
                },
                child: Text(AppLocalizations.of(context).filesAccess),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 保存到"我的文件"的主操作按钮；文件态与文件夹态共用一份，
/// 避免同一页面出现两处内联转圈。
class _SaveToMyFilesButton extends StatelessWidget {
  const _SaveToMyFilesButton({
    required this.saving,
    required this.onAccept,
    this.label,
  });

  final bool saving;
  final VoidCallback onAccept;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: saving ? null : onAccept,
        icon:
            saving
                ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
                : const Icon(Icons.save_alt),
        label: Text(label ?? AppLocalizations.of(context).filesSaveToMyFiles),
      ),
    );
  }
}

/// 预览卡片内容。
class _PreviewCard extends StatelessWidget {
  const _PreviewCard({
    required this.preview,
    required this.saving,
    required this.onAccept,
    required this.onDownload,
  });

  final SharePreviewSuccess preview;
  final bool saving;
  final VoidCallback onAccept;

  /// 免登录直接下载：没有系统账号的外部访客也能拿到文件。
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 700;
    final env = compact ? context.env : null;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    return Center(
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(horizontal: 16),
        constraints: BoxConstraints(maxWidth: compact ? 420 : 436),
        padding: EdgeInsets.all(compact ? 24 : 32),
        // 手机端对齐原型 ShareScreen（r24 柔和卡片 + 衬线标题），桌面端保留工位极简描边。
        decoration: BoxDecoration(
          color:
              compact
                  ? (solidSurface ? env!.surfaceGlass : env!.sheetSolid)
                  : context.filesColors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(compact ? 24 : 0),
          border: Border.all(
            color: compact ? env!.line12 : context.filesColors.outlineVariant,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 文件图标
            Container(
              width: compact ? 64 : 72,
              height: compact ? 64 : 72,
              decoration: BoxDecoration(
                color:
                    compact
                        ? env!.settingIconBg
                        : Theme.of(
                          context,
                        ).colorScheme.primaryContainer.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(compact ? 18 : 0),
              ),
              child: Icon(
                _fileIcon(preview.mimeType, preview.resourceType),
                size: compact ? 30 : 36,
                color:
                    compact
                        ? (env!.brightness == Brightness.light
                            ? env.accentInk
                            : env.accent)
                        : context.filesColors.primary,
              ),
            ),
            const SizedBox(height: 20),
            // 文件名
            Text(
              preview.fileName,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: compact ? AppTypography.serifFamily : null,
                fontFamilyFallback:
                    compact ? AppTypography.serifFamilyFallback : null,
                fontSize:
                    compact
                        ? AppTypography.headlineSmall
                        : AppTypography.titleLarge,
                fontWeight: compact ? FontWeight.w400 : FontWeight.w700,
                color: compact ? env!.ink : context.filesColors.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            // 文件信息
            Text(
              _formatSize(preview.sizeBytes),
              style: TextStyle(
                fontSize: AppTypography.bodyLarge,
                color:
                    compact
                        ? env!.inkMuted
                        : context.filesColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 28),
            if (preview.allowDownloads) ...[
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: saving ? null : onDownload,
                  style:
                      compact
                          ? OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            foregroundColor: env!.ink,
                            side: BorderSide(color: env.line15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          )
                          : null,
                  icon: const Icon(Icons.download_rounded),
                  label: Text(AppLocalizations.of(context).filesDownload),
                ),
              ),
              const SizedBox(height: 12),
              _SaveToMyFilesButton(saving: saving, onAccept: onAccept),
            ] else
              Text(
                AppLocalizations.of(context).filesDownloadsDisabled,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppTypography.bodyMedium,
                  color:
                      compact
                          ? env!.inkMuted
                          : context.filesColors.onSurfaceVariant,
                ),
              ),
            const SizedBox(height: 12),
            Text(
              'Powered by OmniNest',
              style: TextStyle(
                fontSize: AppTypography.labelSmall,
                color:
                    compact
                        ? env!.inkFaint
                        : Theme.of(
                          context,
                        ).colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _fileIcon(String? mimeType, String resourceType) {
    if (resourceType == 'FOLDER') return Icons.folder_rounded;
    if (mimeType == null) return Icons.insert_drive_file_outlined;
    if (mimeType.startsWith('image/')) return Icons.image_outlined;
    if (mimeType.startsWith('video/')) return Icons.movie_outlined;
    if (mimeType.startsWith('audio/')) return Icons.music_note_outlined;
    if (mimeType.contains('pdf')) return Icons.picture_as_pdf_outlined;
    if (mimeType.contains('zip') || mimeType.contains('archive')) {
      return Icons.archive_outlined;
    }
    return Icons.insert_drive_file_outlined;
  }

  String _formatSize(int bytes) => formatFileSize(bytes);
}

/// 访客进入分享子树的路径节点，只保留标识与目录名。
class _ShareFolderCrumb {
  const _ShareFolderCrumb(this.id, this.name);

  final String id;
  final String name;
}
