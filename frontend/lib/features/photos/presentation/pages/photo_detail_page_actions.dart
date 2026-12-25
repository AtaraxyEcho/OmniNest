part of 'photo_detail_page.dart';

/// 观看器动作：下载原片、连播、关闭、删除、加入相册与收藏。
///
/// 这些流程只按当前页读状态，不参与 build 的响应式订阅，因此从页面主体拆出，
/// 避免下载与删除的分支继续把主文件堆成千行。
extension _PhotoDetailViewerActions on _PhotoDetailBodyState {
  // ─── 下载原片 ───

  Future<void> _downloadPhoto() async {
    final l10n = AppLocalizations.of(context);
    final photoId = _current.id;
    // 下载必须使用详情接口新签发的 sourceUrl：列表种子无 sourceUrl，
    // 内存缓存与会话内旧详情都可能持有已过期的预签名地址。
    final PhotoItem photo;
    try {
      ref.invalidate(photoDetailProvider(photoId));
      photo = await ref.read(photoDetailProvider(photoId).future);
    } on Exception catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.photosDownloadFailed, error),
        severity: OmniFeedbackSeverity.error,
      );
      return;
    }
    if (!mounted) return;
    final sourceUrl = photo.sourceUrl;
    if (sourceUrl == null || sourceUrl.isEmpty) {
      showOmniFeedback(context, l10n.photosDownloadSourceUnavailable);
      return;
    }
    final fileName = photo.downloadFileName;
    try {
      if (kIsWeb) {
        await downloadPhotoBatchInBrowser(url: sourceUrl, fileName: fileName);
        if (!mounted) {
          return;
        }
        showOmniFeedback(
          context,
          l10n.photosDownloadStarted,
          severity: OmniFeedbackSeverity.success,
        );
        return;
      }
      final exportResult = await ref
          .read(photoCenterControllerProvider.notifier)
          .savePhotoFileToDisk(
            url: sourceUrl,
            sizeBytes: photo.fileSize,
            suggestedName: fileName,
          );
      if (!mounted || exportResult is PhotoExportCancelled) return;
      final message = switch (exportResult) {
        PhotoExportSaved(:final path) => l10n.photosDownloadSaved(path),
        PhotoExportShared() => l10n.photosExportShared,
        PhotoExportCancelled() => null,
      };
      if (message != null) {
        showOmniFeedback(context, message);
      }
    } on Exception catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.photosDownloadFailed, error),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  /// 启动沉浸幻灯片页；关闭后按回传结果恢复查看器位置。
  Future<void> _launchSlideshow() async {
    final scope = ref.read(photoBrowseScopeProvider);
    final startIndex = _currentPage.clamp(
      0,
      _pages.isEmpty ? 0 : _pages.length - 1,
    );
    final startPhoto = _pages.isEmpty ? _current : _pages[startIndex];
    final result = await context.push<Object>(
      '/photos/slideshow',
      extra: {
        'photos': _pages,
        'initialIndex': startIndex,
        'initialPhotoId': startPhoto.id,
        'source': scope.source,
        'sourceKey': scope.sourceKey,
      },
    );
    if (!mounted || result is! Map) return;
    final restored = result['photoId'];
    if (restored is String && restored.isNotEmpty) {
      _updateState(() => _currentPhotoId = restored);
    }
  }

  /// 关闭查看器：先按当前页定位目标瓦片并记录起飞变换，再退出路由。
  Future<void> _closeViewer({PhotoStageDismissSnapshot? snapshot}) async {
    if (_closing || !mounted) return;
    _closing = true;
    final currentId = _current.id;
    final effectiveSnapshot =
        snapshot ??
        _stageKeys[currentId]?.currentState?.readSnapshot() ??
        const PhotoStageDismissSnapshot();
    final skipFlight =
        _quarterTurns % 4 != 0 || MediaQuery.disableAnimationsOf(context);
    await PhotoTransitionRegistry.prepareExit(
      currentPhotoId: currentId,
      skipFlight: skipFlight,
      startOffset: effectiveSnapshot.offset,
      startScale: effectiveSnapshot.scale,
      startBackdropAlpha: effectiveSnapshot.backdropAlpha,
    );
    if (!mounted) return;
    context.popOrGo('/photos');
  }

  Future<void> _confirmDelete() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showFrameConfirmDialog(
      context,
      title: l10n.photosMoveToTrashTitle,
      body: l10n.photosMoveToTrashBodyOne,
      confirmLabel: l10n.photosMoveToTrashAction,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    final deletedId = _current.id;
    final notifier = ref.read(photoCenterControllerProvider.notifier);
    // 删最后一张会立即退栈：预先捕获根 Navigator 上下文用于展示带「撤销」的反馈条。
    final feedbackContext = Navigator.of(context, rootNavigator: true).context;
    try {
      await notifier.movePhotoToTrash(deletedId);
      if (!mounted) return;
      _deletedIds.add(deletedId);
      if (feedbackContext.mounted) {
        showOmniFeedback(
          feedbackContext,
          l10n.photosTrashMoved,
          severity: OmniFeedbackSeverity.success,
          actionLabel: l10n.photosEditorUndo,
          onAction: () {
            _deletedIds.remove(deletedId);
            unawaited(notifier.restorePhotoFromTrash(deletedId));
          },
        );
      }
      if (_pages.length <= 1) {
        unawaited(_closeViewer());
      } else {
        final nextPages = _pages
            .where((item) => item.id != deletedId)
            .toList(growable: false);
        final nextIndex = _currentPage.clamp(0, nextPages.length - 1);
        final nextId = nextPages[nextIndex].id;
        _updateState(() {
          _pages = nextPages;
          _currentPage = nextIndex;
          _currentPhotoId = nextId;
          _cachedAnchorId = nextId;
          _pageIndexById = {
            for (var i = 0; i < nextPages.length; i++) nextPages[i].id: i,
          };
        });
        PhotoTransitionRegistry.setCurrentViewerPhotoId(nextId);
        if (_pageController.hasClients) {
          _pageController.jumpToPage(nextIndex);
        }
      }
    } on Exception catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        failureToast(
          AppLocalizations.of(context),
          AppLocalizations.of(context).photosDeleteFailed,
          error,
        ),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  Future<void> _showAddToAlbumDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final albums =
        (await ref
            .read(photoCenterControllerProvider.notifier)
            .listAlbumsPage(size: 100)).items;
    if (!context.mounted) return;

    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(photoCenterControllerProvider.notifier);
    final String? selected;
    if (MobileShellScope.isHosted(context)) {
      final ambience = MobileSheetAmbience.capture(context);
      final env = context.env;
      final isZh = Localizations.localeOf(context).languageCode == 'zh';
      selected = await showMobileModalSheet<String>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        useSafeArea: false,
        backgroundColor: Colors.transparent,
        barrierColor: env.modalScrim,
        builder: (sheetContext) {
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
                            eyebrow: isZh ? '1 张照片' : '1 photo',
                            title: l10n.photosSelectAlbum,
                            padding: const EdgeInsets.only(bottom: 12),
                          ),
                          InkWell(
                            borderRadius: BorderRadius.circular(14),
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
                                      l10n.photosNewAlbum,
                                      error,
                                    ),
                                    severity: OmniFeedbackSeverity.error,
                                  );
                                }
                              }
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Row(
                                children: [
                                  Container(
                                    width: 46,
                                    height: 46,
                                    decoration: BoxDecoration(
                                      color: env.accent.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(12),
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
                                      l10n.photosNewAlbum,
                                      style: TextStyle(
                                        color: env.ink,
                                        fontSize: AppTypography.bodyMedium,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (albums.isNotEmpty) ...[
                            Divider(height: 16, color: env.line09),
                            Flexible(
                              child: ListView.separated(
                                shrinkWrap: true,
                                itemCount: albums.length,
                                separatorBuilder:
                                    (_, _) =>
                                        Divider(height: 1, color: env.line07),
                                itemBuilder: (_, index) {
                                  final album = albums[index];
                                  return InkWell(
                                    borderRadius: BorderRadius.circular(12),
                                    onTap:
                                        () => Navigator.of(
                                          sheetContext,
                                        ).pop(album.id),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 8,
                                      ),
                                      child: Row(
                                        children: [
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            child: SizedBox.square(
                                              dimension: 46,
                                              child:
                                                  album.coverUrl != null &&
                                                          album
                                                              .coverUrl!
                                                              .isNotEmpty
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
                                                            size: 18,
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
                                                    color: env.ink,
                                                    fontSize:
                                                        AppTypography
                                                            .bodyMedium,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  l10n.photosAlbumPhotoCountLabel(
                                                    album.photoCount,
                                                  ),
                                                  style: TextStyle(
                                                    color: env.inkMuted,
                                                    fontSize:
                                                        AppTypography
                                                            .labelSmall,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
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
        await ref
            .read(photoCenterControllerProvider.notifier)
            .addPhotosToAlbum(albumId: selected, photoIds: [_current.id]);
        if (context.mounted) {
          showOmniFeedback(
            context,
            AppLocalizations.of(context).photosAddedToAlbum,
            severity: OmniFeedbackSeverity.success,
          );
        }
      } on Exception catch (error) {
        if (context.mounted) {
          showOmniFeedback(
            context,
            failureToast(
              AppLocalizations.of(context),
              AppLocalizations.of(context).photosAddFailed,
              error,
            ),
            severity: OmniFeedbackSeverity.error,
          );
        }
      }
    }
  }

  /// 查看器收藏切换（头部与紧凑底部动作行共用）。
  Future<void> _toggleViewerFavorite(PhotoItem photo) async {
    // 无 activity:write 的角色：按钮保留但点击明确提示无权限。
    if (!ref.read(userCapabilitiesProvider).canManageOwnActivity) {
      if (mounted) {
        showOmniFeedback(
          context,
          AppLocalizations.of(context).errorForbidden,
          severity: OmniFeedbackSeverity.error,
        );
      }
      return;
    }
    try {
      final wasFavorite = photo.favorite;
      await ref
          .read(photoCenterControllerProvider.notifier)
          .toggleFavorite(photo.id, currentFavorite: photo.favorite);
      if (!mounted) return;
      showOmniFeedback(
        context,
        wasFavorite
            ? AppLocalizations.of(context).favoriteRemoved
            : AppLocalizations.of(context).favoriteAdded,
        severity: OmniFeedbackSeverity.success,
      );
      ref.invalidate(photoDetailProvider(photo.id));
    } on Exception catch (error) {
      if (mounted) {
        showOmniFeedback(
          context,
          failureToast(
            AppLocalizations.of(context),
            AppLocalizations.of(context).photosOperationFailed,
            error,
          ),
          severity: OmniFeedbackSeverity.error,
        );
      }
    }
  }
}
