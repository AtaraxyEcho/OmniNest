import 'dart:async';
import 'package:omninest/core/widgets/mobile_ui.dart';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/platform/file_pick.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/providers.dart';
import 'package:omninest/app/session/session_epoch.dart';
import 'package:omninest/app/theme/control_tokens.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/core/widgets/space_selector_sheet.dart';
import 'package:omninest/features/files/application/media_import_file_picker.dart';
import 'package:omninest/features/files/application/media_import_queue_controller.dart';
import 'package:omninest/features/files/application/media_import_service.dart';
import 'package:omninest/features/files/presentation/widgets/mobile_media_import_sheet.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';

/// 导入按钮样式。
enum ImportButtonStyle { textButton, iconButton, filledButton, outlinedButton }

/// 媒体导入使用的文件选择函数。
typedef MediaImportFilePicker =
    Future<List<XFile>> Function(List<XTypeGroup> acceptedTypeGroups);

/// 允许外壳用本地设计系统绘制入口，同时继续复用媒体导入流程。
typedef MediaImportButtonBuilder =
    Widget Function(
      BuildContext context, {
      required VoidCallback? onPressed,
      required bool busy,
    });

typedef ExistingMediaImportHandler =
    FutureOr<MediaImportCompletionState?> Function({
      required List<String> fileNodeIds,
      required String spaceType,
      required bool matchMetadata,
    });

typedef MediaImportCompletionHandlerWithOptions =
    FutureOr<MediaImportCompletionState?> Function(
      MediaImportBatchResult result, {
      required bool matchMetadata,
    });

/// 提供可替换的文件选择入口，便于隔离原生选择器并覆盖测试场景。
final mediaImportFilePickerProvider = Provider<MediaImportFilePicker>((ref) {
  return pickMediaImportFiles;
});

/// 可复用的媒体导入按钮。
///
/// 桌面设备导入进入后台队列并立即返回；紧凑界面保留适合移动端的进度反馈。
/// 提供 [onFilesPicked] 时由调用方接管排队与导入完成处理。
class MediaImportButton extends ConsumerStatefulWidget {
  const MediaImportButton({
    required this.subsystemDirectory,
    required this.onImportComplete,
    this.onImportCompleteWithResult,
    this.onImportCompleteWithOptions,
    this.allowSharedSpace = true,
    this.style = ImportButtonStyle.textButton,
    this.color,
    this.acceptedExtensions = const <String>[],
    this.unsupportedExtensions = const <String>[],
    this.reuseExistingFiles = false,
    this.enableCamera = false,
    this.onFilesPicked,
    this.onExistingFilesPicked,
    this.showMetadataMatching = false,
    this.onPressedOverride,
    this.label,
    this.sheetTitle,
    this.buttonBuilder,
    super.key,
  });

  /// 子系统目录名称（如 'Movies'、'Music'）。
  final String subsystemDirectory;

  /// 导入完成后的刷新回调。
  final FutureOr<void> Function() onImportComplete;

  /// 需要导入文件 ID 的业务模块可使用的详细完成回调。
  final FutureOr<MediaImportCompletionState?> Function(
    MediaImportBatchResult result,
  )?
  onImportCompleteWithResult;

  /// 需要根据移动端导入选项执行后处理的模块可读取筛选结果。
  final MediaImportCompletionHandlerWithOptions? onImportCompleteWithOptions;

  /// 是否允许导入到共享空间。
  final bool allowSharedSpace;

  /// 按钮样式。
  final ImportButtonStyle style;

  /// 图标颜色，不传则使用主题默认；outlined 样式下同时作为整枚按钮前景色。
  final Color? color;

  /// 允许选择的扩展名。空列表表示由系统展示全部文件。
  final List<String> acceptedExtensions;

  /// 选择器可展示但当前业务明确拒绝的扩展名，拒绝时给出格式反馈。
  final List<String> unsupportedExtensions;

  /// 是否允许复用目标目录或回收站中的同名同大小文件。
  final bool reuseExistingFiles;

  /// 移动端是否提供「拍摄上传」入口。
  final bool enableCamera;

  /// 选择文件后交给外部队列处理，不弹模态进度窗口。
  ///
  /// 设置后仍会弹出空间选择（[allowSharedSpace] 为 false 时直接用个人空间），
  /// 但跳过阻塞式上传对话框；上传、扫描与入库由调用方异步完成。
  final void Function(List<XFile> files, String spaceType)? onFilesPicked;

  /// 从 OmniNest 文件库选择已有文件时，由业务模块接管媒体入库流程。
  final ExistingMediaImportHandler? onExistingFilesPicked;

  /// 是否显示影视导入后的刮削开关。
  final bool showMetadataMatching;

  /// 页面需要先选择导入来源时覆盖默认设备文件选择动作。
  final VoidCallback? onPressedOverride;

  /// 按钮文案；不传则使用通用「导入文件」。
  final String? label;

  /// 导入目标目录名与模块名不一致时，自定义紧凑布局来源抽屉标题。
  final String? sheetTitle;

  /// 覆盖按钮外观，不改变文件选择、上传、取消和完成反馈流程。
  final MediaImportButtonBuilder? buttonBuilder;

  @override
  ConsumerState<MediaImportButton> createState() => MediaImportButtonState();
}

class MediaImportButtonState extends ConsumerState<MediaImportButton> {
  bool _busy = false;
  bool _routeClosing = false;
  bool _matchMetadataForCurrentImport = true;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final buttonLabel = widget.label ?? l10n.importFiles;
    final onPressed = _busy ? null : widget.onPressedOverride ?? _handleImport;
    final buttonBuilder = widget.buttonBuilder;
    if (buttonBuilder != null) {
      return buttonBuilder(context, onPressed: onPressed, busy: _busy);
    }

    return switch (widget.style) {
      ImportButtonStyle.textButton => TextButton.icon(
        onPressed: onPressed,
        icon: _ImportButtonIcon(
          busy: _busy,
          color: widget.color,
          size: AppControlTokens.buttonIconSize,
        ),
        label: Text(buttonLabel),
      ),
      ImportButtonStyle.iconButton => IconButton(
        onPressed: onPressed,
        icon: _ImportButtonIcon(
          busy: _busy,
          color: widget.color,
          size: AppControlTokens.iconButtonIconSize,
        ),
        tooltip: buttonLabel,
      ),
      ImportButtonStyle.filledButton => FilledButton.icon(
        onPressed: onPressed,
        icon: _ImportButtonIcon(
          busy: _busy,
          color: widget.color ?? Theme.of(context).colorScheme.onPrimary,
          size: AppControlTokens.buttonIconSize,
        ),
        label: Text(buttonLabel),
      ),
      ImportButtonStyle.outlinedButton => OutlinedButton.icon(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(foregroundColor: widget.color),
        icon: _ImportButtonIcon(
          busy: _busy,
          color: widget.color,
          size: AppControlTokens.buttonIconSize,
        ),
        label: Text(buttonLabel),
      ),
    };
  }

  Future<void> _handleImport() async {
    if (_busy) return;
    setState(() => _busy = true);
    final l10n = AppLocalizations.of(context);
    try {
      if (ResponsiveBreakpoints.isCompact(MediaQuery.sizeOf(context).width)) {
        final selection = await showMobileMediaImportSheet(
          context,
          subsystemDirectory: widget.subsystemDirectory,
          titleOverride: widget.sheetTitle,
          acceptedExtensions: widget.acceptedExtensions,
          allowSharedSpace: widget.allowSharedSpace,
          showMetadataMatching: widget.showMetadataMatching,
          onChooseDeviceFiles: () => _pickImportFiles(l10n),
        );
        if (!mounted || selection == null) return;
        _matchMetadataForCurrentImport = selection.matchMetadata;
        if (selection.deviceFiles.isNotEmpty) {
          await _processPickedFiles(
            selection.deviceFiles,
            l10n,
            spaceType: selection.spaceType,
          );
        } else if (selection.fileNodeIds.isNotEmpty) {
          final handler = widget.onExistingFilesPicked;
          if (handler == null) {
            _showSnack(l10n.desktopMediaImportNoCompatibleFiles);
            return;
          }
          final completionState = await handler(
            fileNodeIds: selection.fileNodeIds,
            spaceType: selection.spaceType,
            matchMetadata: selection.matchMetadata,
          );
          if (!mounted) return;
          if (completionState == MediaImportCompletionState.failed) return;
          if (completionState == MediaImportCompletionState.processing) {
            _showSnack(l10n.importProcessing(selection.fileNodeIds.length));
            return;
          }
          _showSnack(l10n.importComplete(selection.fileNodeIds.length));
        }
        return;
      }
      final files = await _pickImportFiles(l10n);
      if (files.isEmpty || !mounted) return;
      await _processPickedFiles(files, l10n);
    } on Object {
      if (mounted && context.mounted) {
        _showSnack(l10n.importFailed);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  /// 通过与普通按钮相同的校验、上传与完成反馈流程导入外部选择器中的文件。
  Future<void> importFiles(List<XFile> files, {String? spaceType}) async {
    if (_busy || files.isEmpty) return;
    setState(() => _busy = true);
    final l10n = AppLocalizations.of(context);
    try {
      await _processPickedFiles(files, l10n, spaceType: spaceType);
    } on Object {
      if (mounted && context.mounted) {
        _showSnack(l10n.importFailed);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _processPickedFiles(
    List<XFile> files,
    AppLocalizations l10n, {
    String? spaceType,
  }) async {
    if (!mounted || !context.mounted) return;
    final unsupportedFiles = _unsupportedFiles(files);
    if (unsupportedFiles.isNotEmpty) {
      _showSnack(
        l10n.importUnsupportedFormat(
          _unsupportedFileNames(unsupportedFiles),
          _supportedExtensionNames(),
        ),
      );
      return;
    }

    final String effectiveSpace;
    if (spaceType != null) {
      effectiveSpace = spaceType;
    } else {
      final selection = await showSpaceSelectorSheet(
        context,
        allowShared: widget.allowSharedSpace,
      );
      if (selection == null || !mounted) return;
      effectiveSpace =
          selection == SpaceSelection.shared ? 'SHARED' : 'PERSONAL';
    }

    final onFilesPicked = widget.onFilesPicked;
    if (onFilesPicked != null) {
      onFilesPicked(files, effectiveSpace);
      return;
    }

    final isCompact = ResponsiveBreakpoints.isCompact(
      MediaQuery.sizeOf(context).width,
    );
    if (isCompact) {
      final importService = ref.read(mediaImportServiceProvider);
      await _showProgressSheet(
        context,
        importService: importService,
        files: files,
        spaceType: effectiveSpace,
        l10n: l10n,
      );
    } else {
      _enqueueDesktopImport(files, effectiveSpace, l10n);
    }
  }

  void _enqueueDesktopImport(
    List<XFile> files,
    String spaceType,
    AppLocalizations l10n,
  ) {
    // 样例 `spaceTag`：共享空间的任务标题带后缀，照片固定落个人空间所以没有。
    final spaceTag =
        spaceType == 'SHARED' && widget.allowSharedSpace
            ? l10n.desktopMediaImportSharedTaskSuffix
            : '';
    final container = ProviderScope.containerOf(context, listen: false);
    final epoch = container.read(sessionEpochProvider);
    container
        .read(mediaImportQueueProvider.notifier)
        .enqueue(
          files: files,
          directoryName: widget.subsystemDirectory,
          spaceType: spaceType,
          reuseExistingFiles: widget.reuseExistingFiles,
          titleForFile:
              (file) => '${widget.subsystemDirectory} · ${file.name}$spaceTag',
          onComplete: (result) async {
            if (!mounted ||
                !context.mounted ||
                container.read(sessionEpochProvider) != epoch) {
              return;
            }
            await _handleImportComplete(result, l10n);
          },
        );
    showDesktopToast(
      context,
      l10n.desktopMediaImportQueued(files.length),
      icon: DesktopIcons.download,
      actionLabel: l10n.desktopViewTasks,
      onAction:
          () => container
              .read(desktopShellProvider.notifier)
              .setPanel(DesktopPanel.tasks),
    );
  }

  void _showSnack(String message) {
    showOmniFeedback(context, message);
  }

  Future<List<XFile>> _pickImportFiles(AppLocalizations l10n) async {
    if (widget.enableCamera && _cameraSupported) {
      final ambience = MobileSheetAmbience.capture(context);
      final source = await showMobileModalSheet<String>(
        context: context,
        builder: (sheetContext) {
          return MobileSheetSemantics(
            child: ambience.wrap(
              Builder(
                builder: (innerContext) {
                  final env = innerContext.env;
                  return ClipRRect(
                    borderRadius: mobileSheetBorderRadius(innerContext),
                    child: ColoredBox(
                      color: env.sheetSolid,
                      child: SafeArea(
                        top: false,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ListTile(
                              leading: OmniIcon(
                                icon: OmniIcons.folder,
                                size: 20,
                                color: env.ink,
                              ),
                              title: Text(
                                l10n.importFiles,
                                style: TextStyle(color: env.ink),
                              ),
                              onTap:
                                  () => Navigator.of(sheetContext).pop('files'),
                            ),
                            ListTile(
                              leading: OmniIcon(
                                icon: OmniIcons.image,
                                size: 20,
                                color: env.ink,
                              ),
                              title: Text(
                                l10n.filesCameraTakePhoto,
                                style: TextStyle(color: env.ink),
                              ),
                              onTap:
                                  () =>
                                      Navigator.of(sheetContext).pop('camera'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          );
        },
      );
      if (!mounted) {
        return const <XFile>[];
      }
      if (source == 'camera') {
        try {
          final shot = await FilePick.pickCameraPhoto(maxWidth: 4096);
          return shot == null ? const <XFile>[] : <XFile>[shot];
        } on Exception {
          return const <XFile>[];
        }
      }
      if (source != 'files') {
        return const <XFile>[];
      }
    }
    final acceptedTypeGroups =
        widget.acceptedExtensions.isEmpty
            ? const <XTypeGroup>[]
            : <XTypeGroup>[
              XTypeGroup(
                label: widget.subsystemDirectory,
                extensions: widget.acceptedExtensions,
              ),
            ];
    return ref.read(mediaImportFilePickerProvider)(acceptedTypeGroups);
  }

  bool get _cameraSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> _showProgressSheet(
    BuildContext context, {
    required MediaImportService importService,
    required List<XFile> files,
    required String spaceType,
    required AppLocalizations l10n,
  }) async {
    _routeClosing = false;
    final ambience = MobileSheetAmbience.capture(context);
    final result = await showMobileModalSheet<MediaImportBatchResult>(
      context: context,
      isScrollControlled: true,
      // 遮罩恒为 dismissible：不可关闭的 ModalBarrier 被点击会发系统 alert
      // （Windows 上是 MessageBeep）。导入进行中不允许关闭的语义交给
      // PopScope，点遮罩只是静默地被拦下。
      isDismissible: true,
      enableDrag: false,
      builder:
          (sheetContext) => PopScope(
            canPop: false,
            child: MobileSheetSemantics(
              child: ambience.wrap(
                Builder(
                  builder: (innerContext) {
                    final env = innerContext.env;
                    return ClipRRect(
                      borderRadius: mobileSheetBorderRadius(innerContext),
                      child: ColoredBox(
                        color: env.sheetSolid,
                        child: SafeArea(
                          top: false,
                          child: _ImportProgressContent(
                            importService: importService,
                            files: files,
                            subsystemDirectory: widget.subsystemDirectory,
                            spaceType: spaceType,
                            reuseExistingFiles: widget.reuseExistingFiles,
                            l10n: l10n,
                            onComplete:
                                (result) =>
                                    _completeImport(sheetContext, result),
                            onClose: () => _closeProgressRoute(sheetContext),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
    );
    await _handleImportComplete(result, l10n);
  }

  void _closeProgressRoute<T>(BuildContext routeContext, [T? result]) {
    if (_routeClosing || !routeContext.mounted) return;
    final navigator = Navigator.of(routeContext);
    if (!navigator.canPop()) return;
    _routeClosing = true;
    navigator.pop<T>(result);
  }

  Future<void> _completeImport(
    BuildContext routeContext,
    MediaImportBatchResult result,
  ) async {
    if (!mounted || !routeContext.mounted) return;
    _closeProgressRoute(routeContext, result);
  }

  Future<void> _handleImportComplete(
    MediaImportBatchResult? result,
    AppLocalizations l10n,
  ) async {
    if (result == null || result.imported.isEmpty || !mounted) {
      return;
    }
    try {
      final callbackWithOptions = widget.onImportCompleteWithOptions;
      final callback = widget.onImportCompleteWithResult;
      if (callbackWithOptions != null) {
        final completionState = await callbackWithOptions(
          result,
          matchMetadata: _matchMetadataForCurrentImport,
        );
        if (completionState == MediaImportCompletionState.processing) {
          if (!mounted || !context.mounted) return;
          final failureSuffix =
              result.failures.isEmpty
                  ? ''
                  : ' (${result.failures.take(2).map((f) => _failureSummary(f, l10n)).join('; ')})';
          _showSnack(
            '${l10n.importProcessing(result.imported.length)}$failureSuffix',
          );
          return;
        }
        if (completionState == MediaImportCompletionState.failed) {
          return;
        }
      } else if (callback != null) {
        final completionState = await callback(result);
        if (completionState == MediaImportCompletionState.processing) {
          if (!mounted || !context.mounted) return;
          final failureSuffix =
              result.failures.isEmpty
                  ? ''
                  : ' (${result.failures.take(2).map((f) => _failureSummary(f, l10n)).join('; ')})';
          _showSnack(
            '${l10n.importProcessing(result.imported.length)}$failureSuffix',
          );
          return;
        }
        if (completionState == MediaImportCompletionState.failed) {
          return;
        }
      } else {
        await widget.onImportComplete();
      }
      if (!mounted || !context.mounted) return;
      final failureSuffix =
          result.failures.isEmpty
              ? ''
              : ' (${result.failures.take(2).map((f) => _failureSummary(f, l10n)).join('; ')})';
      _showSnack(
        '${l10n.importComplete(result.imported.length)}$failureSuffix',
      );
    } on Object {
      if (!mounted || !context.mounted) return;
      _showSnack(l10n.importRefreshFailed);
    }
  }

  String _failureSummary(MediaImportFailure failure, AppLocalizations l10n) {
    final message =
        describeUserFacingError(failure.error, l10n: l10n).displayMessage;
    return '${failure.fileName}: $message';
  }

  List<XFile> _unsupportedFiles(List<XFile> files) {
    final supported =
        widget.acceptedExtensions.map(_normalizeExtension).toSet();
    final unsupported =
        widget.unsupportedExtensions.map(_normalizeExtension).toSet();
    if (supported.isEmpty && unsupported.isEmpty) {
      return const <XFile>[];
    }
    return files.where((file) {
      final extension = _fileExtension(file);
      return unsupported.contains(extension) ||
          (supported.isNotEmpty && !supported.contains(extension));
    }).toList();
  }

  String _supportedExtensionNames() {
    final unsupported =
        widget.unsupportedExtensions.map(_normalizeExtension).toSet();
    return widget.acceptedExtensions
        .map(_normalizeExtension)
        .where((extension) => !unsupported.contains(extension))
        .where((extension) => extension.isNotEmpty)
        .map((extension) => extension.toUpperCase())
        .join(', ');
  }

  String _unsupportedFileNames(List<XFile> files) {
    final names = files
        .take(3)
        .map((file) => file.name.isNotEmpty ? file.name : file.path)
        .join(', ');
    if (files.length <= 3) return names;
    return '$names ...';
  }
}

String _fileExtension(XFile file) {
  final name = file.name.isNotEmpty ? file.name : file.path;
  final separator = name.lastIndexOf('.');
  if (separator < 0 || separator == name.length - 1) return '';
  return _normalizeExtension(name.substring(separator + 1));
}

String _normalizeExtension(String extension) {
  return extension.replaceFirst(RegExp(r'^\.'), '').trim().toLowerCase();
}

class _ImportButtonIcon extends StatelessWidget {
  const _ImportButtonIcon({
    required this.busy,
    required this.color,
    required this.size,
  });

  final bool busy;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (!busy) {
      return Icon(Icons.cloud_upload_outlined, size: size, color: color);
    }
    return SizedBox.square(
      dimension: size,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        color: color ?? Theme.of(context).colorScheme.primary,
      ),
    );
  }
}

class _ImportProgressContent extends StatefulWidget {
  const _ImportProgressContent({
    required this.importService,
    required this.files,
    required this.subsystemDirectory,
    required this.spaceType,
    required this.reuseExistingFiles,
    required this.l10n,
    required this.onComplete,
    required this.onClose,
  });

  final MediaImportService importService;
  final List<XFile> files;
  final String subsystemDirectory;
  final String spaceType;
  final bool reuseExistingFiles;
  final AppLocalizations l10n;
  final Future<void> Function(MediaImportBatchResult result) onComplete;
  final VoidCallback onClose;

  @override
  State<_ImportProgressContent> createState() => _ImportProgressContentState();
}

class _ImportProgressContentState extends State<_ImportProgressContent> {
  String _currentFile = '';
  double _progress = 0;
  bool _started = false;
  String? _error;
  MediaImportCancellationToken _cancellationToken =
      MediaImportCancellationToken();

  @override
  void initState() {
    super.initState();
    unawaited(_startImport());
  }

  Future<void> _startImport() async {
    if (_started) return;
    _started = true;

    try {
      final importService = widget.importService;

      // 确保目录存在
      final parentId = await importService.ensureDefaultDirectory(
        directoryName: widget.subsystemDirectory,
        spaceType: widget.spaceType,
      );
      if (!mounted) return;
      _cancellationToken.throwIfCancelled();
      if (parentId == null) {
        setState(() => _error = widget.l10n.importFailed);
        return;
      }

      // 上传文件
      final batchResult = await importService.importFilesDetailed(
        files: widget.files,
        parentId: parentId,
        spaceType: widget.spaceType,
        reuseExistingFiles: widget.reuseExistingFiles,
        cancellationToken: _cancellationToken,
        onProgress: (fileName, uploaded, total) {
          if (mounted) {
            setState(() {
              _currentFile = fileName;
              _progress = total > 0 ? uploaded / total : 0;
            });
          }
        },
      );
      if (!mounted) return;
      if (batchResult.imported.isEmpty) {
        setState(() => _error = _formatFailures(batchResult));
        return;
      }
      await widget.onComplete(batchResult);
      if (!mounted) return;
    } on MediaImportCancelledException {
      if (mounted) widget.onClose();
    } on Object catch (error) {
      if (mounted) {
        setState(
          () =>
              _error =
                  describeUserFacingError(
                    error,
                    l10n: widget.l10n,
                  ).displayMessage,
        );
      }
    }
  }

  String _formatFailures(MediaImportBatchResult result) {
    if (result.failures.isEmpty) return widget.l10n.importFailed;
    final details = result.failures
        .take(3)
        .map(
          (failure) =>
              '${failure.fileName}: ${describeUserFacingError(failure.error, l10n: widget.l10n).displayMessage}',
        )
        .join('\n');
    final suffix = result.failures.length > 3 ? '\n...' : '';
    return '${widget.l10n.importFailed}\n$details$suffix';
  }

  @override
  void dispose() {
    _cancellationToken.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.l10n.importUploading,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          if (_error != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _error!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.error,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: () {
                        if (!mounted) return;
                        if (_cancellationToken.isCancelled) {
                          _cancellationToken = MediaImportCancellationToken();
                        }
                        setState(() {
                          _error = null;
                          _progress = 0;
                          _currentFile = '';
                          _started = false;
                        });
                        unawaited(_startImport());
                      },
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: Text(widget.l10n.coreRetry),
                    ),
                    TextButton(
                      onPressed: widget.onClose,
                      child: Text(widget.l10n.coreClose),
                    ),
                  ],
                ),
              ],
            )
          else ...[
            Text(
              _currentFile,
              style: theme.textTheme.bodyMedium,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(value: _progress > 0 ? _progress : null),
            const SizedBox(height: 4),
            Text(
              '${widget.files.length} ${widget.l10n.importFiles}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: () {
                _cancellationToken.cancel();
                widget.onClose();
              },
              icon: const Icon(Icons.close_rounded, size: 18),
              label: Text(widget.l10n.coreCancel),
            ),
          ],
        ],
      ),
    );
  }
}
