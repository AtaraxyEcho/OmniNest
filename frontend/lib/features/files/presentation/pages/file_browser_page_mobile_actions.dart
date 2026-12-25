part of 'file_browser_page.dart';

/// 移动端「新建」底部面板：上传/相机/新文件夹/刷新（统一走原型 ActionSheet `.m-rows` 风格）。
Future<void> _showFileCreateActions(
  BuildContext context,
  FileBrowserState state,
  FileBrowserController controller,
) async {
  final l10n = AppLocalizations.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  final canContribute =
      container.read(userCapabilitiesProvider).canContributeContent;
  final canWrite =
      canContribute &&
      (state.section == FileManagerSection.allFiles ||
          state.section == FileManagerSection.sharedSpace) &&
      !state.isBusy;
  await showMobileActionSheet(
    context,
    title: l10n.filesUploadFile,
    eyebrow: l10n.filesHomeTabMyFiles,
    actions: [
      MobileActionItem(
        label: l10n.filesUploadFile,
        vector: OmniIcons.upload,
        enabled: canWrite,
        onTap: () => _pickAndUploadFiles(context, controller),
      ),
      MobileActionItem(
        label: l10n.filesCameraTakePhoto,
        icon: Icons.photo_camera_rounded,
        enabled: canWrite,
        onTap: () => unawaited(_pickPhotoFromCamera(context, controller)),
      ),
      MobileActionItem(
        label: l10n.filesCameraRecordVideo,
        icon: Icons.videocam_rounded,
        enabled: canWrite,
        onTap: () => unawaited(_pickVideoFromCamera(context, controller)),
      ),
      MobileActionItem(
        label: l10n.filesNewFolder,
        icon: Icons.create_new_folder_outlined,
        enabled: canWrite,
        onTap:
            () =>
                unawaited(showNewFolderNameDialog(context, controller, state)),
      ),
      MobileActionItem(
        label: l10n.filesRefresh,
        vector: OmniIcons.refresh,
        group: 1,
        onTap:
            () => unawaited(
              _runFileAction(
                context,
                () => controller.loadSection(state.section),
              ),
            ),
      ),
    ],
  );
}

/// 个人/共享空间切换项（对齐原型 `.mf-switch button`）。
class _SpaceSwitchItem extends StatelessWidget {
  const _SpaceSwitchItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final OmniIconsData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final solid = LowPerfScope.isSolidSurface(context);
    final backdropVisual = BackdropVisualScope.of(context);
    final crystal = backdropVisual.isLightGlassOverDarkWallpaper(
      env,
      solidSurface: solid,
    );
    final idleColor = backdropVisual.l1CardMutedInk(env, solidSurface: solid);
    final activeInk = crystal ? MobileSurfaceTokens.crystalGlassInk : env.ink;
    final activeIcon =
        crystal
            ? MobileEnvPalette.dark.accent
            : (env.brightness == Brightness.light ? env.accentInk : env.accent);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: MobilePressable(
        onTap: onTap,
        child: SizedBox(
          height: 40,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OmniIcon(
                icon: icon,
                size: 16,
                color: selected ? activeIcon : idleColor,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? activeInk : idleColor,
                    fontSize: AppTypography.bodyMedium,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 文件工具栏方形图标钮（对齐原型 `.mf-tools` 40×40 r13 统一中性按钮）。
class _FilesToolSquareButton extends StatelessWidget {
  const _FilesToolSquareButton({
    required this.tooltip,
    required this.onTap,
    required this.child,
  });

  final String tooltip;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropVisual = BackdropVisualScope.of(context);
    return Tooltip(
      message: tooltip,
      child: MobilePressable(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: backdropVisual.toolControlFill(
              env,
              solidSurface: solidSurface,
            ),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color:
                  solidSurface
                      ? env.line09
                      : (backdropVisual.active ? env.line10 : env.line09),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
