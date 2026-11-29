part of 'file_browser_page.dart';

/// 移动端「新建」底部面板：上传/相机/新文件夹/刷新。
Future<void> _showFileCreateActions(
  BuildContext context,
  FileBrowserState state,
  FileBrowserController controller,
) async {
  final l10n = AppLocalizations.of(context);
  // 面板经根导航器呈现，默认落在壳层 Theme 与 MobileShellScope 之外：
  // 在宿主上下文捕获环境后在面板子树内重放。
  final ambience = MobileSheetAmbience.capture(context);
  final container = ProviderScope.containerOf(context, listen: false);
  final canContribute =
      container.read(userCapabilitiesProvider).canContributeContent;
  final canWrite =
      canContribute &&
      state.section == FileManagerSection.allFiles &&
      !state.isBusy;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: context.env.sheetSolid,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    // 横屏手机上默认 sheet 高度（9/16 屏高）放不下操作行，列表项会被
    // 裁到不可达；改为可滚动并按屏高上限封顶。
    isScrollControlled: true,
    builder:
        (sheetContext) => MobileSheetSemantics(
          child: ambience.wrap(
            SafeArea(
              top: false,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.8,
                ),
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _MobileSheetHandle(),
                        const SizedBox(height: 8),
                        _MobileCreateActionRow(
                          icon: Icons.upload_file_rounded,
                          label: l10n.filesUploadFile,
                          enabled: canWrite,
                          onTap:
                              canWrite
                                  ? () {
                                    Navigator.of(sheetContext).pop();
                                    _pickAndUploadFiles(context, controller);
                                  }
                                  : null,
                        ),
                        _MobileCreateActionRow(
                          icon: Icons.photo_camera_rounded,
                          label: l10n.filesCameraTakePhoto,
                          enabled: canWrite,
                          onTap:
                              canWrite
                                  ? () {
                                    Navigator.of(sheetContext).pop();
                                    unawaited(
                                      _pickPhotoFromCamera(context, controller),
                                    );
                                  }
                                  : null,
                        ),
                        _MobileCreateActionRow(
                          icon: Icons.videocam_rounded,
                          label: l10n.filesCameraRecordVideo,
                          enabled: canWrite,
                          onTap:
                              canWrite
                                  ? () {
                                    Navigator.of(sheetContext).pop();
                                    unawaited(
                                      _pickVideoFromCamera(context, controller),
                                    );
                                  }
                                  : null,
                        ),
                        _MobileCreateActionRow(
                          icon: Icons.create_new_folder_outlined,
                          label: l10n.filesNewFolder,
                          enabled: canWrite,
                          onTap:
                              canWrite
                                  ? () {
                                    Navigator.of(sheetContext).pop();
                                    // 首页内联列表不渲染工位草稿行，改走可见输入框。
                                    unawaited(
                                      showNewFolderNameDialog(
                                        context,
                                        controller,
                                        state,
                                      ),
                                    );
                                  }
                                  : null,
                        ),
                        _MobileCreateActionRow(
                          icon: Icons.refresh_rounded,
                          label: l10n.filesRefresh,
                          enabled: true,
                          onTap: () {
                            Navigator.of(sheetContext).pop();
                            unawaited(
                              _runFileAction(
                                context,
                                () => controller.loadSection(state.section),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
  );
}

/// 面板把手：原型 `.sheet-handle` 36×4 r3 白 22%。
class _MobileSheetHandle extends StatelessWidget {
  const _MobileSheetHandle();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(left: 8),
        child: Container(
          width: 36,
          height: 4,
          decoration: BoxDecoration(
            color: context.env.line25,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      ),
    );
  }
}

/// 原型 `.action-sheet-row`：50 高图标 + 11px 标签 + 发丝分隔线。
class _MobileCreateActionRow extends StatelessWidget {
  const _MobileCreateActionRow({
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = enabled ? context.env.ink : context.env.white46;
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 50),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: context.env.line07)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: foreground),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppTypography.labelSmall,
                  fontWeight: FontWeight.w500,
                  color: foreground,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
