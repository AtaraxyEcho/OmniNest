part of 'photos_page.dart';

class _BatchActionBar extends StatelessWidget {
  const _BatchActionBar({required this.state, required this.ref});

  final PhotoCenterState state;
  final WidgetRef ref;

  /// 当前视图可见照片是否已全部选中。
  bool get _allVisibleSelected {
    final visibleIds = state.visiblePhotos.map((photo) => photo.id);
    return visibleIds.isNotEmpty &&
        visibleIds.every(state.selectedPhotoIds.contains);
  }

  /// 所选照片映射（用于判断批量收藏或取消收藏）。
  Map<String, PhotoItem> get _selectedPhotoMap {
    final byId = <String, PhotoItem>{};
    for (final photo in [
      ...state.visiblePhotos,
      ...state.photos,
      ...state.favorites,
    ]) {
      if (state.selectedPhotoIds.contains(photo.id)) {
        byId.putIfAbsent(photo.id, () => photo);
      }
    }
    return byId;
  }

  /// 当前所选照片是否已全部收藏。
  bool get _allSelectedFavorited {
    if (state.selectedPhotoIds.isEmpty) {
      return false;
    }
    final byId = _selectedPhotoMap;
    return state.selectedPhotoIds.every((id) => byId[id]?.favorite == true);
  }

  @override
  Widget build(BuildContext context) {
    // 托管移动态：样例 .selection-bar（酸绿实底胶囊、计数 + 纯图标钮）。
    if (MobileShellScope.isHosted(context)) {
      return _buildHostedBar(context);
    }
    // 壳层底栏隐藏后批量条贴底渲染；装饰铺满手势区，SafeArea 只避让内容。
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.photosColors.surfaceContainerHigh,
        border: Border(
          top: BorderSide(
            color: context.photosColors.outlineVariant.withValues(alpha: 0.32),
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 56,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                // 取消选择
                IconButton(
                  tooltip: AppLocalizations.of(context).photosDeselect,
                  onPressed: () {
                    ref
                        .read(photoCenterControllerProvider.notifier)
                        .toggleSelectionMode();
                  },
                  icon: Icon(
                    Icons.close_rounded,
                    color: context.photosColors.onSurfaceVariant,
                    size: 20,
                  ),
                ),
                SizedBox(width: 8),
                Text(
                  AppLocalizations.of(
                    context,
                  ).photosSelectedCount(state.selectedPhotoIds.length),
                  style: TextStyle(
                    color: context.photosColors.onSurface,
                    fontSize: AppTypography.bodyLarge,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 8),
                _BatchAction(
                  icon:
                      _allVisibleSelected
                          ? Icons.deselect_rounded
                          : Icons.select_all_rounded,
                  label:
                      _allVisibleSelected
                          ? AppLocalizations.of(context).photosDeselectAll
                          : AppLocalizations.of(context).photosSelectAll,
                  onTap: () {
                    ref
                        .read(photoCenterControllerProvider.notifier)
                        .toggleSelectAllVisible();
                  },
                ),
                const SizedBox(width: 8),
                // 批量操作区：窄宽度下横向滚动，避免溢出。
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        // 批量标签
                        _BatchAction(
                          icon: Icons.label_outline,
                          label: AppLocalizations.of(context).photosTag,
                          onTap: () => _showBatchTagDialog(context),
                        ),
                        const SizedBox(width: 8),
                        // 批量移动到相册
                        _BatchAction(
                          icon: Icons.photo_album_outlined,
                          label: AppLocalizations.of(context).photosMove,
                          onTap: () => _showBatchMoveDialog(context),
                        ),
                        const SizedBox(width: 8),
                        _BatchAction(
                          icon: Icons.archive_outlined,
                          label: AppLocalizations.of(context).photosExportZip,
                          onTap: () => _startBatchDownload(context),
                        ),
                        const SizedBox(width: 8),
                        // 批量删除
                        _BatchAction(
                          icon: Icons.delete_outline,
                          label: AppLocalizations.of(context).photosDeleteShort,
                          onTap: () => _confirmBatchTrash(context),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 原型静谧暗色磨砂多选浮动底座（`.mph-selbar`）：4 列主动作（收藏/相册/下载/删除），
  /// 未选照片时操作按钮淡化禁用，取消冗长的头行计数与关闭条。
  Widget _buildHostedBar(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final hasSelection = state.selectedPhotoIds.isNotEmpty;
    final allFavorited = _allSelectedFavorited;
    final canFavorite = ref.read(userCapabilitiesProvider).canManageOwnActivity;
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: MobileEnvBlur(
        sigma: 22,
        child: Container(
          decoration: BoxDecoration(
            color:
                LowPerfScope.isSolidSurface(context)
                    ? env.sheetSolid
                    : env.sheetSolid.withValues(alpha: 0.86),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: env.line12),
            boxShadow: const [
              BoxShadow(
                color: FramePalette.batchScrim,
                offset: Offset(0, 12),
                blurRadius: 28,
              ),
            ],
          ),
          padding: const EdgeInsets.all(6),
          child: Row(
            children: [
              if (canFavorite)
                Expanded(
                  child: _GlassDockAction(
                    vector: OmniIcons.heart,
                    filled: allFavorited,
                    label:
                        allFavorited
                            ? l10n.photosBatchUnfavorite
                            : l10n.photosBatchFavorite,
                    accent: allFavorited ? PhotosChromeColors.likedCoral : null,
                    enabled: hasSelection,
                    onTap: () => unawaited(_batchToggleFavorite(context)),
                  ),
                ),
              Expanded(
                child: _GlassDockAction(
                  vector: OmniIcons.plus,
                  label: l10n.photosAddToAlbum,
                  enabled: hasSelection,
                  onTap: () => _showBatchMoveDialog(context),
                ),
              ),
              Expanded(
                child: _GlassDockAction(
                  vector: OmniIcons.download,
                  label: l10n.photosDownloadPhoto,
                  enabled: hasSelection,
                  onTap: () => _startBatchDownload(context),
                ),
              ),
              Expanded(
                child: _GlassDockAction(
                  vector: OmniIcons.trash,
                  label: l10n.photosDeleteShort,
                  isDanger: true,
                  enabled: hasSelection,
                  onTap: () => _confirmBatchTrash(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 批量收藏 / 取消收藏所选照片。
  Future<void> _batchToggleFavorite(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    if (!ref.read(userCapabilitiesProvider).canManageOwnActivity) {
      showOmniFeedback(
        context,
        l10n.errorForbidden,
        severity: OmniFeedbackSeverity.error,
      );
      return;
    }
    final byId = _selectedPhotoMap;
    final photoIds = state.selectedPhotoIds.toList(growable: false);
    final shouldUnfavorite = _allSelectedFavorited;
    final controller = ref.read(photoCenterControllerProvider.notifier);
    var changed = 0;
    try {
      for (final id in photoIds) {
        final currentFav = byId[id]?.favorite ?? shouldUnfavorite;
        if (shouldUnfavorite && currentFav) {
          await controller.toggleFavorite(id, currentFavorite: true);
          changed++;
        } else if (!shouldUnfavorite && !currentFav) {
          await controller.toggleFavorite(id, currentFavorite: false);
          changed++;
        }
      }
      if (!context.mounted) return;
      controller.toggleSelectionMode();
      showOmniFeedback(
        context,
        shouldUnfavorite
            ? l10n.photosBatchUnfavorited(changed)
            : l10n.favoriteAdded,
        severity: OmniFeedbackSeverity.success,
      );
    } on Exception catch (error) {
      if (!context.mounted) return;
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.photosOperationFailed, error),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  Future<void> _showBatchTagDialog(BuildContext context) =>
      _openPhotoBatchTagDialog(context, ref);

  Future<void> _showBatchMoveDialog(BuildContext context) async {
    final notifier = ref.read(photoCenterControllerProvider.notifier);
    final albums = (await notifier.listAlbumsPage(size: 100)).items;
    if (!context.mounted) return;
    final l10n = AppLocalizations.of(context);
    final String? selected;
    if (MobileShellScope.isHosted(context)) {
      final ambience = MobileSheetAmbience.capture(context);
      final env = context.env;
      selected = await showMobileModalSheet<String>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        useSafeArea: false,
        backgroundColor: Colors.transparent,
        barrierColor: env.modalScrim,
        builder: (sheetContext) {
          final isZh =
              Localizations.localeOf(sheetContext).languageCode == 'zh';
          final maxH = MediaQuery.sizeOf(sheetContext).height * 0.72;
          return MobileSheetSemantics(
            child: ambience.wrap(
              DecoratedBox(
                decoration: BoxDecoration(
                  color: env.sheetSolid,
                  borderRadius: mobileSheetBorderRadius(sheetContext),
                  border:
                      isMobileTabletModal(sheetContext)
                          ? Border.all(color: env.line13)
                          : Border(top: BorderSide(color: env.line13)),
                ),
                child: SafeArea(
                  top: false,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: maxH),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const MobileSheetDragHandle(
                            topMargin: 0,
                            bottomMargin: 10,
                          ),
                          MobileSheetTitleBar(
                            eyebrow:
                                isZh
                                    ? '${state.selectedPhotoIds.length} 张照片'
                                    : '${state.selectedPhotoIds.length} ${state.selectedPhotoIds.length == 1 ? 'photo' : 'photos'}',
                            title: l10n.photosSelectAlbum,
                            padding: const EdgeInsets.only(bottom: 12),
                          ),
                          // 原型首行「新建相册」快捷入口。
                          InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () async {
                              final draft = await showFrameNewAlbumDialog(
                                sheetContext,
                              );
                              if (draft == null ||
                                  draft.$1.trim().isEmpty ||
                                  !sheetContext.mounted) {
                                return;
                              }
                              try {
                                final created = await notifier.createAlbum(
                                  name: draft.$1.trim(),
                                  description:
                                      draft.$2.trim().isEmpty
                                          ? null
                                          : draft.$2.trim(),
                                );
                                if (sheetContext.mounted) {
                                  Navigator.of(sheetContext).pop(created.id);
                                }
                              } on Exception catch (error) {
                                if (sheetContext.mounted) {
                                  showOmniFeedback(
                                    sheetContext,
                                    failureToast(
                                      l10n,
                                      isZh
                                          ? '新建相册失败'
                                          : 'Failed to create album',
                                      error,
                                    ),
                                    severity: OmniFeedbackSeverity.error,
                                  );
                                }
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: env.surfaceTint,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: env.line10),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: env.accent.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                    alignment: Alignment.center,
                                    child: OmniIcon(
                                      icon: OmniIcons.plus,
                                      size: 20,
                                      color: env.accentInk,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      isZh ? '新建相册' : 'New album',
                                      style: TextStyle(
                                        fontSize: AppTypography.bodyMedium,
                                        fontWeight: FontWeight.w600,
                                        color: env.ink,
                                      ),
                                    ),
                                  ),
                                  OmniIcon(
                                    icon: OmniIcons.chevron,
                                    size: 15,
                                    color: env.inkFaint,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (albums.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 20),
                              child: Text(
                                l10n.photosNoAlbumsCreateFirst,
                                textAlign: TextAlign.center,
                                style: TextStyle(color: env.inkMuted),
                              ),
                            )
                          else
                            Flexible(
                              child: ListView.separated(
                                shrinkWrap: true,
                                itemCount: albums.length,
                                separatorBuilder:
                                    (_, _) => Divider(
                                      height: 1,
                                      indent: 56,
                                      color: env.line07,
                                    ),
                                itemBuilder: (context, index) {
                                  final album = albums[index];
                                  return InkWell(
                                    onTap:
                                        () => Navigator.of(
                                          sheetContext,
                                        ).pop(album.id),
                                    borderRadius: BorderRadius.circular(14),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 8,
                                        horizontal: 4,
                                      ),
                                      child: Row(
                                        children: [
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              11,
                                            ),
                                            child: SizedBox(
                                              width: 44,
                                              height: 44,
                                              child:
                                                  album.coverUrl?.isNotEmpty ==
                                                          true
                                                      ? PhotoThumbImage(
                                                        imageUrl:
                                                            album.coverUrl!,
                                                      )
                                                      : ColoredBox(
                                                        color: env.surfaceTint,
                                                        child: Center(
                                                          child: OmniIcon(
                                                            icon:
                                                                OmniIcons.image,
                                                            size: 19,
                                                            color: env.inkMuted,
                                                          ),
                                                        ),
                                                      ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  album.name,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize:
                                                        AppTypography
                                                            .bodyMedium,
                                                    fontWeight: FontWeight.w600,
                                                    color: env.ink,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  l10n.photosAlbumPhotoCountLabel(
                                                    album.photoCount,
                                                  ),
                                                  style: TextStyle(
                                                    fontSize:
                                                        AppTypography
                                                            .labelMicro,
                                                    color: env.inkMuted,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          OmniIcon(
                                            icon: OmniIcons.chevron,
                                            size: 15,
                                            color: env.inkFaint,
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );
    } else {
      selected = await showFrameChoiceDialog<String>(
        context,
        title: l10n.photosSelectAlbum,
        choices: [
          for (final album in albums)
            FrameChoice(
              value: album.id,
              title: album.name,
              subtitle: l10n.photosAlbumPhotoCountLabel(album.photoCount),
            ),
        ],
        emptyMessage: l10n.photosNoAlbumsCreateFirst,
      );
    }
    if (selected != null && context.mounted) {
      try {
        final task = await ref
            .read(photoCenterControllerProvider.notifier)
            .createBatchTask(taskType: 'MOVE', params: {'albumId': selected});
        if (context.mounted) {
          _showProgressDialog(context, task.id);
        }
      } on Exception catch (error) {
        if (context.mounted) {
          showOmniFeedback(
            context,
            failureToast(
              AppLocalizations.of(context),
              AppLocalizations.of(context).photosTaskCreateFailed,
              error,
            ),
            severity: OmniFeedbackSeverity.error,
          );
        }
      }
    }
  }

  /// 两步删除：确认后将所选照片移入回收站。
  Future<void> _confirmBatchTrash(BuildContext context) async {
    final count = state.selectedPhotoIds.length;
    final photoIds = state.selectedPhotoIds.toList(growable: false);
    final l10n = AppLocalizations.of(context);
    final confirmed =
        MobileShellScope.isHosted(context)
            ? await showMobileConfirmSheet(
              context,
              title: l10n.photosMoveToTrashTitle,
              message: l10n.photosMoveToTrashBody(count),
              confirmLabel: l10n.photosMoveToTrashAction,
              destructive: true,
            )
            : await showFrameConfirmDialog(
              context,
              title: l10n.photosMoveToTrashTitle,
              body: l10n.photosMoveToTrashBody(count),
              confirmLabel: l10n.photosMoveToTrashAction,
              destructive: true,
            );
    if (confirmed && context.mounted) {
      // movePhotosToTrash 会立即关闭多选态并卸载 _BatchActionBar：
      // 提前持有 notifier 与根导航上下文，避免 await 后或点击撤销时因当前条卸载而静默跳过。
      final notifier = ref.read(photoCenterControllerProvider.notifier);
      final rootContext = Navigator.of(context, rootNavigator: true).context;
      final movedText = l10n.photosTrashMoved;
      final undoLabel = l10n.photosEditorUndo;
      final deleteFailedTitle = l10n.photosDeleteFailed;
      try {
        await notifier.movePhotosToTrash(photoIds);
        if (rootContext.mounted) {
          showOmniFeedback(
            rootContext,
            movedText,
            severity: OmniFeedbackSeverity.success,
            actionLabel: undoLabel,
            // 原型 Photos.tsx:93 的 Undo：把刚移入回收站的条目逐个还原，
            // 移入本身不弹二次确认，撤销才是唯一的回退路径。
            onAction: () async {
              for (final id in photoIds) {
                await notifier.restorePhotoFromTrash(id);
              }
            },
          );
        }
      } on Exception catch (error) {
        if (rootContext.mounted) {
          showOmniFeedback(
            rootContext,
            failureToast(
              AppLocalizations.of(rootContext),
              deleteFailedTitle,
              error,
            ),
            severity: OmniFeedbackSeverity.error,
          );
        }
      }
    }
  }

  Future<void> _startBatchDownload(BuildContext context) async {
    try {
      final task = await ref
          .read(photoCenterControllerProvider.notifier)
          .createBatchTask(taskType: 'DOWNLOAD');
      if (context.mounted) {
        _showProgressDialog(context, task.id);
      }
    } on Exception catch (error) {
      if (context.mounted) {
        showOmniFeedback(
          context,
          failureToast(
            AppLocalizations.of(context),
            AppLocalizations.of(context).photosTaskCreateFailed,
            error,
          ),
          severity: OmniFeedbackSeverity.error,
        );
      }
    }
  }

  void _showProgressDialog(BuildContext context, String taskId) {
    ref.read(photoCenterControllerProvider.notifier).toggleSelectionMode();
    showWorkstationDialog<void>(
      context: context,
      dismissible: false,
      builder: (ctx) => BatchProgressDialog(taskId: taskId),
    );
  }
}

/// 打开批量加标签弹窗并创建批量任务，供选择工具栏与底部底座复用。
Future<void> _openPhotoBatchTagDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  final l10n = AppLocalizations.of(context);
  final tag = await showFramePromptDialog(
    context,
    title: l10n.photosBatchAddTag,
    hint: l10n.photosTagNameHint,
    confirmLabel: l10n.photosAdd,
  );
  if (tag != null && tag.trim().isNotEmpty && context.mounted) {
    try {
      final task = await ref
          .read(photoCenterControllerProvider.notifier)
          .createBatchTask(taskType: 'TAG', params: {'tag': tag});
      if (!context.mounted) return;
      ref.read(photoCenterControllerProvider.notifier).toggleSelectionMode();
      await showWorkstationDialog<void>(
        context: context,
        dismissible: false,
        builder: (ctx) => BatchProgressDialog(taskId: task.id),
      );
    } on Exception catch (error) {
      if (context.mounted) {
        showOmniFeedback(
          context,
          failureToast(l10n, l10n.photosTaskCreateFailed, error),
          severity: OmniFeedbackSeverity.error,
        );
      }
    }
  }
}

class _BatchAction extends StatelessWidget {
  const _BatchAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                color: context.photosColors.onSurfaceVariant,
                size: 18,
              ),
              SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: context.photosColors.onSurfaceVariant,
                  fontSize: AppTypography.bodyMedium,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 暗色玻璃多选底座的 4 列动作项（图标 + 居中说明文字）。
class _GlassDockAction extends StatelessWidget {
  const _GlassDockAction({
    required this.vector,
    this.filled = false,
    required this.label,
    required this.onTap,
    this.accent,
    this.isDanger = false,
    this.enabled = true,
  });

  final OmniIconsData vector;
  final bool filled;
  final String label;
  final VoidCallback onTap;
  final Color? accent;
  final bool isDanger;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    // 浅色模式下删除按钮改用高对比深红 statusDanger（light.css:250 #b3261e），暗态沿用珊瑚红。
    final color =
        isDanger
            ? (env.brightness == Brightness.light
                ? env.statusDanger
                : PhotosChromeColors.selbarDangerCoral)
            : (accent ?? env.ink);
    return Tooltip(
      message: label,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.35,
        alwaysIncludeSemantics: true,
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                OmniIcon(icon: vector, size: 21, color: color, filled: filled),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.labelSmall,
                    fontWeight: FontWeight.w500,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
