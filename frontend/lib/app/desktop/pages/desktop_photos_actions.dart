part of 'desktop_photos_page.dart';

/// 照片页的排序、相册与批量选择动作（与页面 state 共用同一批字段）。
extension _DesktopPhotosActions on _DesktopPhotosPageState {
  Future<void> _savePhotoOrder(
    String contextKey,
    List<String> ids,
    int movedCount,
  ) async {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(photoDisplayOrderProvider.notifier)
          .saveOrder(contextKey, ids);
      if (!mounted) return;
      showDesktopToast(
        context,
        movedCount > 1
            ? l10n.desktopPhotosMovedCount(movedCount)
            : l10n.desktopPhotosOrderSaved,
        icon: DesktopIcons.check,
      );
    } on Object {
      if (!mounted) return;
      showDesktopToast(
        context,
        l10n.desktopPhotosOrderSaveFailed,
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    }
  }

  Future<void> _resetPhotoOrder(String contextKey) async {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    try {
      await ref.read(photoDisplayOrderProvider.notifier).resetOrder(contextKey);
      if (!mounted) return;
      showDesktopToast(
        context,
        l10n.desktopPhotosOrderReset,
        icon: DesktopIcons.check,
      );
    } on Object {
      if (!mounted) return;
      showDesktopToast(
        context,
        l10n.desktopPhotosOrderSaveFailed,
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    }
  }

  void _openAlbum(PhotoAlbum album) {
    _update(() {
      _tab = DesktopPhotosTab.albums;
      _selectedAlbumId = album.id;
      _selection.clear();
      _selectionMode = false;
      _lastSelectedPhotoId = null;
    });
  }

  void _openAlbumPhoto(PhotoItem photo, List<PhotoItem> photos) {
    ref.read(desktopAmbientHintProvider.notifier).rememberPhotoId(photo.id);
    ref
        .read(photoBrowseScopeProvider.notifier)
        .set(photos, PhotoBrowseSource.album, sourceKey: _selectedAlbumId);
    desktopPush(context, DesktopRoutes.photoDetail(photo.id));
  }

  Future<void> _shareAlbum(PhotoAlbum album) async {
    final l10n = AppLocalizations.of(context);
    final controller = ref.read(photoCenterControllerProvider.notifier);
    late final List<PhotoShareLink> shares;
    try {
      shares = await controller.listAlbumShares(album.id);
    } on Object catch (error) {
      if (!mounted) return;
      showDesktopToast(
        context,
        failureToast(l10n, l10n.photosShareAlbum, error),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
      return;
    }
    if (!mounted) return;
    final result = await showPhotoShareDialog(
      context,
      title: l10n.photosShareAlbum,
      shares: shares,
      onRevoke: controller.revokeAlbumShare,
      onRevokeAll: () => controller.revokeAllAlbumShares(album.id),
      shareUrlOf: (share) async {
        final baseUrl =
            await ref.read(webShareBaseUrlResolverProvider).resolve();
        return '$baseUrl/#/shared/photos/${share.token}';
      },
    );
    if (!mounted || result == null) return;
    try {
      final link = await controller.createAlbumShare(
        album.id,
        password: result.$1.isEmpty ? null : result.$1,
        expiresAt: resolveShareExpiry(result.$2),
      );
      if (!mounted) return;
      final baseUrl = await ref.read(webShareBaseUrlResolverProvider).resolve();
      if (!mounted) return;
      final copied = await copyTextToClipboard(
        '$baseUrl/#/shared/photos/${link.token}',
      );
      if (!mounted) return;
      showDesktopToast(
        context,
        copied
            ? l10n.filesCopiedClipboard
            : l10n.photosShareLinkCreated(
              '$baseUrl/#/shared/photos/${link.token}',
            ),
        icon: DesktopIcons.share,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.photosShareLinkFailed, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    }
  }

  Future<void> _deleteAlbum(PhotoAlbum album) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDesktopDialog<bool>(
      context,
      builder:
          (dialogContext) => DesktopDialog(
            width: 440,
            eyebrow: l10n.photosTabAlbums,
            title: l10n.photosDeleteAlbumTitle,
            content: Text(
              l10n.photosDeleteAlbumConfirm(album.name),
              style: DesktopType.dense(DesktopSkin.of(context).text2),
            ),
            actions: [
              DesktopButton(
                label: l10n.photosClose,
                onPressed: () => closeDesktopModal(dialogContext, false),
              ),
              DesktopButton(
                label: l10n.photosDelete,
                icon: DesktopIcons.trash,
                variant: DesktopButtonVariant.danger,
                onPressed: () => closeDesktopModal(dialogContext, true),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref
          .read(photoCenterControllerProvider.notifier)
          .deleteAlbum(album.id);
      if (!mounted) return;
      _update(() => _selectedAlbumId = null);
      showDesktopToast(
        context,
        l10n.photosDeletedAlbum(album.name),
        icon: DesktopIcons.trash,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.photosDeleteAlbumTitle, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    }
  }

  Future<void> _createAlbum() async {
    final l10n = AppLocalizations.of(context);
    final takenNames =
        ref
            .read(photoAlbumsProvider)
            .asData
            ?.value
            .map((album) => album.name)
            .toList(growable: false) ??
        const <String>[];
    final name = await showDesktopDrawer<String>(
      context,
      width: 420,
      builder: (_) => _NewAlbumDrawer(takenNames: takenNames),
    );
    if (name == null || !mounted) {
      return;
    }
    try {
      final album = await ref
          .read(photoCenterControllerProvider.notifier)
          .createAlbum(name: name);
      if (mounted) {
        showDesktopToast(
          context,
          l10n.photosAlbumCreated(album.name),
          icon: DesktopIcons.plus,
        );
      }
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.photosNewAlbum, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    }
  }

  /// 样例 `Photos.tsx:65`：支持 Shift 连选、Ctrl/Cmd 加选、多选模式下点击切换选中，
  /// 否则打开大图。
  void _activatePhoto(
    PhotoItem photo,
    List<PhotoItem> photos, {
    required PhotoBrowseSource source,
  }) {
    final hardware = HardwareKeyboard.instance;
    if (hardware.isShiftPressed && _lastSelectedPhotoId != null) {
      final anchorIndex = photos.indexWhere(
        (item) => item.id == _lastSelectedPhotoId,
      );
      final targetIndex = photos.indexWhere((item) => item.id == photo.id);
      if (anchorIndex >= 0 && targetIndex >= 0) {
        final start = math.min(anchorIndex, targetIndex);
        final end = math.max(anchorIndex, targetIndex);
        _update(() {
          for (var i = start; i <= end; i++) {
            _selection.add(photos[i].id);
          }
          _lastSelectedPhotoId = photo.id;
        });
        _syncPhotoSelectionDetail();
        return;
      }
    }
    final additive =
        _selectionMode ||
        _selection.isNotEmpty ||
        hardware.isControlPressed ||
        hardware.isMetaPressed;
    if (additive) {
      _toggleSelect(photo);
      return;
    }
    _openPhoto(photo, photos, source);
  }

  void _toggleSelect(PhotoItem photo) {
    _update(() {
      if (!_selection.remove(photo.id)) {
        _selection.add(photo.id);
      }
      _lastSelectedPhotoId = photo.id;
    });
    _syncPhotoSelectionDetail();
  }

  Future<void> _favoriteSelected() async {
    final l10n = AppLocalizations.of(context);
    final ids = _selection.toList(growable: false);
    // `toggleFavorite` 要真实当前值，否则会把「已在收藏」误判成收藏。
    final visible = <String, PhotoItem>{
      if (ref.exists(photoFavoritesProvider))
        for (final photo
            in ref.read(photoFavoritesProvider).asData?.value.items ??
                const <PhotoItem>[])
          photo.id: photo,
      for (final photo
          in ref.read(photoListProvider).asData?.value.items ??
              const <PhotoItem>[])
        photo.id: photo,
    };
    final pending = ids
        .map((id) => visible[id])
        .whereType<PhotoItem>()
        .where((photo) => !photo.favorite)
        .toList(growable: false);
    if (pending.isEmpty) {
      _update(() {
        _selection.clear();
        _selectionMode = false;
        _lastSelectedPhotoId = null;
      });
      ref.read(desktopShellProvider.notifier).clearDetail();
      return;
    }
    _update(() => _selectionBusy = true);
    PhotoItem? currentOptimistic;
    final repo = ref.read(photoRepositoryProvider);
    final cache = ref.read(photoDetailMemoryCacheProvider);
    try {
      for (final photo in pending) {
        if (!mounted) {
          return;
        }
        currentOptimistic = photo;
        if (ref.exists(photoListProvider)) {
          ref
              .read(photoListProvider.notifier)
              .applyFavoriteLocal(photo.id, true);
        }
        if (ref.exists(photoFavoritesProvider)) {
          ref
              .read(photoFavoritesProvider.notifier)
              .applyFavoriteLocal(photo.id, true, seed: photo);
        }
        if (ref.exists(photoCenterControllerProvider)) {
          ref
              .read(photoCenterControllerProvider.notifier)
              .applyFavoriteLocal(photo.id, true, fallbackItem: photo);
        }
        final cached = cache.get(photo.id);
        cache.put((cached ?? photo).copyWith(favorite: true));
        await repo.addFavorite(photo.id);
        currentOptimistic = null;
        if (!mounted) {
          return;
        }
        if (ref.exists(photoDetailProvider(photo.id))) {
          ref.invalidate(photoDetailProvider(photo.id));
        }
      }
      if (!mounted) {
        return;
      }
      _update(() {
        _selection.clear();
        _selectionMode = false;
        _lastSelectedPhotoId = null;
      });
      ref.read(desktopShellProvider.notifier).clearDetail();
      showDesktopToast(
        context,
        l10n.desktopPhotosFavorited(pending.length),
        icon: DesktopIcons.heart,
      );
    } on Object catch (error) {
      final failed = currentOptimistic;
      if (failed != null && mounted) {
        if (ref.exists(photoListProvider)) {
          ref
              .read(photoListProvider.notifier)
              .applyFavoriteLocal(failed.id, false);
        }
        if (ref.exists(photoFavoritesProvider)) {
          ref
              .read(photoFavoritesProvider.notifier)
              .applyFavoriteLocal(failed.id, false);
        }
        if (ref.exists(photoCenterControllerProvider)) {
          ref
              .read(photoCenterControllerProvider.notifier)
              .applyFavoriteLocal(failed.id, false, fallbackItem: failed);
        }
        final cached = cache.get(failed.id);
        cache.put((cached ?? failed).copyWith(favorite: false));
      }
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.photosFavorite, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    } finally {
      if (mounted) {
        _update(() => _selectionBusy = false);
      }
    }
  }

  Future<void> _deleteSelected() async {
    final l10n = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final ids = _selection.toList(growable: false);
    _update(() => _selectionBusy = true);
    try {
      await ref
          .read(photoCenterControllerProvider.notifier)
          .movePhotosToTrash(ids);
      if (!mounted) {
        return;
      }
      _update(() {
        _selection.clear();
        _selectionMode = false;
      });
      showDesktopToast(
        context,
        l10n.desktopPhotosMovedToTrash(ids.length),
        icon: DesktopIcons.trash,
        actionLabel: l10n.desktopUndo,
        onAction:
            () => unawaited(_restoreSelectedFromTrash(container, ids, l10n)),
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.photosDelete, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    } finally {
      if (mounted) {
        _update(() => _selectionBusy = false);
      }
    }
  }

  Future<void> _restoreSelectedFromTrash(
    ProviderContainer container,
    List<String> photoIds,
    AppLocalizations l10n,
  ) async {
    try {
      final controller = container.read(photoCenterControllerProvider.notifier);
      for (final photoId in photoIds) {
        await controller.restorePhotoFromTrash(photoId);
      }
      container
          .read(desktopToastProvider.notifier)
          .show(
            l10n.desktopPhotosRestoredFromTrash(photoIds.length),
            icon: DesktopIcons.check,
          );
    } on Object catch (error) {
      container
          .read(desktopToastProvider.notifier)
          .show(
            failureToast(l10n, l10n.photosRestore, error),
            kind: DesktopToastKind.error,
            icon: DesktopIcons.info,
          );
    }
  }

  Future<void> _restorePhoto(PhotoItem photo) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(photoCenterControllerProvider.notifier)
          .restorePhotoFromTrash(photo.id);
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.photosRestore, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    }
  }

  Future<void> _confirmPurgePhoto(PhotoItem photo) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDesktopDialog<bool>(
      context,
      builder:
          (dialogContext) => DesktopDialog(
            width: 440,
            eyebrow: l10n.photosTabTrash,
            title: l10n.photosDeleteForever,
            content: Text(
              photo.title,
              style: DesktopType.dense(DesktopSkin.of(context).text2),
            ),
            actions: [
              DesktopButton(
                label: l10n.photosClose,
                onPressed: () => closeDesktopModal(dialogContext, false),
              ),
              DesktopButton(
                label: l10n.photosDeleteForever,
                icon: DesktopIcons.trash,
                variant: DesktopButtonVariant.danger,
                onPressed: () => closeDesktopModal(dialogContext, true),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    try {
      await ref
          .read(photoCenterControllerProvider.notifier)
          .purgePhotoFromTrash(photo.id);
      if (mounted) {
        showDesktopToast(
          context,
          l10n.photosDeleteForever,
          icon: DesktopIcons.trash,
        );
      }
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.photosDeleteForever, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    }
  }

  Future<void> _confirmPurgeAllTrash() async {
    if (_purgingTrash) return;
    final l10n = AppLocalizations.of(context);
    final state = ref.read(photoCenterControllerProvider).asData?.value;
    final count = state?.trashTotalElements ?? state?.trashPhotos.length ?? 0;
    if (count == 0) return;
    final confirmed = await showDesktopDialog<bool>(
      context,
      builder:
          (dialogContext) => DesktopDialog(
            width: 440,
            eyebrow: l10n.photosTabTrash,
            title: l10n.photosEmptyTrashConfirmTitle,
            content: Text(
              l10n.photosEmptyTrashConfirmBody(count),
              style: DesktopType.dense(DesktopSkin.of(context).text2),
            ),
            actions: [
              DesktopButton(
                label: l10n.photosClose,
                onPressed: () => closeDesktopModal(dialogContext, false),
              ),
              DesktopButton(
                label: l10n.photosDeleteForever,
                icon: DesktopIcons.trash,
                variant: DesktopButtonVariant.danger,
                onPressed: () => closeDesktopModal(dialogContext, true),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) return;
    _update(() => _purgingTrash = true);
    try {
      await ref.read(photoCenterControllerProvider.notifier).purgeTrash();
      if (!mounted) return;
      showDesktopToast(
        context,
        l10n.photosTrashPurged,
        icon: DesktopIcons.trash,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.photosEmptyTrash, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    } finally {
      if (mounted) _update(() => _purgingTrash = false);
    }
  }

  static String? _photoLocationLabel(PhotoItem photo) {
    final loc = photo.gpsLocation;
    if (loc != null && loc.isNotEmpty) {
      final parts = <String>[];
      for (final key in const [
        'displayName',
        'name',
        'city',
        'state',
        'province',
        'country',
      ]) {
        final raw = loc[key]?.toString().trim();
        if (raw != null && raw.isNotEmpty && !parts.contains(raw)) {
          parts.add(raw);
          if (key == 'displayName') break;
        }
      }
      if (parts.isNotEmpty) {
        return parts.join(', ');
      }
    }
    if (photo.gpsLatitude != null && photo.gpsLongitude != null) {
      return '${photo.gpsLatitude!.toStringAsFixed(4)}, ${photo.gpsLongitude!.toStringAsFixed(4)}';
    }
    return null;
  }

  DesktopDetailData _buildPhotoDetailData(
    PhotoItem photo,
    List<PhotoItem> photos, {
    required PhotoBrowseSource source,
  }) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final taken = photo.dateTaken ?? photo.createdAt;
    final takenText =
        taken == null ? '—' : DateFormat.yMMMd(locale).add_Hm().format(taken);
    final camera = [
      photo.cameraMake?.trim(),
      photo.cameraModel?.trim(),
    ].whereType<String>().where((s) => s.isNotEmpty).join(' ');
    final exposureParts = <String>[
      if (photo.aperture != null && photo.aperture!.trim().isNotEmpty)
        photo.aperture!.trim(),
      if (photo.shutterSpeed != null && photo.shutterSpeed!.trim().isNotEmpty)
        photo.shutterSpeed!.trim(),
      if (photo.iso != null) 'ISO ${photo.iso}',
      if (photo.focalLength != null && photo.focalLength!.trim().isNotEmpty)
        photo.focalLength!.trim(),
    ];
    final resolution =
        photo.width != null && photo.height != null
            ? '${photo.width} × ${photo.height}'
            : null;
    final location = _photoLocationLabel(photo);

    return DesktopDetailData(
      id: 'photo:${photo.id}',
      kind: 'photo',
      title: photo.title,
      subtitle: takenText,
      imageUrl: photo.coverUrl ?? photo.sourceUrl,
      fallbackIcon: DesktopIcons.image,
      badge: photo.isVideo ? 'VIDEO' : photo.format.toUpperCase(),
      squareArt: false,
      chips: photo.tags,
      chipsLabel: l10n.desktopPhotosTags,
      factsLabel: l10n.desktopPhotosExifMetadata,
      facts: [
        if (camera.isNotEmpty) MapEntry(l10n.desktopPhotosCameraModel, camera),
        if (photo.lensModel != null && photo.lensModel!.trim().isNotEmpty)
          MapEntry(l10n.desktopPhotosLens, photo.lensModel!.trim()),
        if (exposureParts.isNotEmpty)
          MapEntry(l10n.desktopPhotosExposure, exposureParts.join(' · ')),
        if (location != null) MapEntry(l10n.desktopPhotosLocation, location),
        if (resolution != null)
          MapEntry(l10n.desktopPhotosResolution, resolution),
        MapEntry(l10n.desktopPhotosDateTaken, takenText),
        MapEntry(
          l10n.desktopFilesSize,
          '${formatFileSize(photo.fileSize)} · ${photo.format.toUpperCase()}',
        ),
      ],
      primary: DesktopDetailAction(
        label: l10n.filesOpen,
        icon: DesktopIcons.image,
        onPressed: (_, _) => _openPhoto(photo, photos, source),
      ),
      secondary: DesktopDetailAction(
        label: photo.favorite ? l10n.photosUnfavorite : l10n.photosFavorite,
        icon: photo.favorite ? DesktopIcons.heartFilled : DesktopIcons.heart,
        onPressed: (_, _) => unawaited(_toggleSingleFavorite(photo)),
      ),
      extraActions: [
        DesktopDetailAction(
          label: l10n.photosAddToAlbum,
          icon: DesktopIcons.album,
          onPressed: (_, _) {
            if (!_selection.contains(photo.id)) {
              _update(() {
                _selection
                  ..clear()
                  ..add(photo.id);
              });
            }
            unawaited(_addSelectedToAlbum(_update));
          },
        ),
        DesktopDetailAction(
          label: l10n.photosDownload,
          icon: DesktopIcons.download,
          onPressed: (_, _) => unawaited(_downloadSinglePhoto(photo)),
        ),
      ],
    );
  }

  void _inspectPhoto(
    PhotoItem photo,
    List<PhotoItem> photos, {
    required PhotoBrowseSource source,
  }) {
    if (!mounted) return;
    ref
        .read(desktopShellProvider.notifier)
        .showDetail(_buildPhotoDetailData(photo, photos, source: source));
  }

  void _syncPhotoSelectionDetail() {
    if (!mounted) return;
    final shell = ref.read(desktopShellProvider.notifier);
    if (_selection.isEmpty) {
      shell.clearDetail();
      return;
    }
    final photos = _visibleSelectablePhotos();
    final source =
        _tab == DesktopPhotosTab.favorites
            ? PhotoBrowseSource.favorites
            : PhotoBrowseSource.library;
    final selectedItems = photos
        .where((item) => _selection.contains(item.id))
        .toList(growable: false);
    if (selectedItems.isEmpty) {
      shell.clearDetail();
      return;
    }
    if (selectedItems.length == 1) {
      shell.selectDetail(
        _buildPhotoDetailData(selectedItems.first, photos, source: source),
      );
      return;
    }
    final l10n = AppLocalizations.of(context);
    final totalBytes = selectedItems.fold<int>(
      0,
      (sum, item) => sum + item.fileSize,
    );
    final videoCount = selectedItems.where((item) => item.isVideo).length;
    final photoCount = selectedItems.length - videoCount;
    shell.selectDetail(
      DesktopDetailData(
        id: 'photos-multi:${selectedItems.map((e) => e.id).join(",")}',
        kind: 'photo',
        title: l10n.desktopSelectedItemsCount(selectedItems.length),
        subtitle: formatFileSize(totalBytes),
        imageUrl: selectedItems.first.coverUrl ?? selectedItems.first.sourceUrl,
        fallbackIcon: DesktopIcons.image,
        badge: '${selectedItems.length}',
        squareArt: false,
        factsLabel: l10n.desktopSelectionSummary,
        facts: [
          MapEntry(l10n.desktopPhotosPhotosLabel, '$photoCount'),
          MapEntry(l10n.desktopPhotosVideosLabel, '$videoCount'),
          MapEntry(l10n.desktopFilesSize, formatFileSize(totalBytes)),
        ],
        primary: DesktopDetailAction(
          label: l10n.photosFavorite,
          icon: DesktopIcons.heart,
          onPressed: (_, _) => unawaited(_favoriteSelected()),
        ),
        secondary: DesktopDetailAction(
          label: l10n.photosAddToAlbum,
          icon: DesktopIcons.album,
          onPressed: (_, _) => unawaited(_addSelectedToAlbum(_update)),
        ),
        extraActions: [
          DesktopDetailAction(
            label: l10n.photosDownload,
            icon: DesktopIcons.download,
            onPressed: (_, _) => unawaited(_downloadSelected(_update)),
          ),
          DesktopDetailAction(
            label: l10n.photosDelete,
            icon: DesktopIcons.trash,
            danger: true,
            onPressed: (_, _) => unawaited(_deleteSelected()),
          ),
        ],
      ),
    );
  }
}

extension _DesktopPhotosImportActions on _DesktopPhotosPageState {
  Widget _importAction(BuildContext context, AppLocalizations l10n) {
    final appContainer = ProviderScope.containerOf(context, listen: false);
    bool isCurrentSession(int epoch) =>
        appContainer.read(sessionEpochProvider) == epoch;

    void refreshVisibleData() {
      appContainer.invalidate(photoDashboardProvider);
      appContainer.invalidate(photoListProvider);
      appContainer.invalidate(photoFavoritesProvider);
      appContainer.invalidate(photoAlbumsProvider);
    }

    Future<MediaImportCompletionState?> completeImport(
      MediaImportBatchResult result, {
      required int sessionEpoch,
    }) async {
      if (!isCurrentSession(sessionEpoch)) return null;
      if (result.imported.isEmpty) {
        return result.failures.isEmpty
            ? MediaImportCompletionState.completed
            : MediaImportCompletionState.failed;
      }
      final controller = appContainer.read(
        photoCenterControllerProvider.notifier,
      );
      final visible = await controller.refreshAfterImport(
        expectedFileIds: result.imported.map((file) => file.fileNodeId),
        taskIds:
            result.imported
                .map((file) => file.mediaAutoImportTaskId)
                .whereType<String>(),
      );
      if (!isCurrentSession(sessionEpoch)) return null;
      refreshVisibleData();
      final failure = controller.lastImportNotice;
      if (!visible && failure != null && mounted && context.mounted) {
        showDesktopToast(
          context,
          photoImportNoticeText(l10n, failure),
          kind: DesktopToastKind.warn,
        );
        return MediaImportCompletionState.failed;
      }
      return visible
          ? MediaImportCompletionState.completed
          : MediaImportCompletionState.processing;
    }

    return MediaImportButton(
      key: _mediaImportKey,
      subsystemDirectory: 'Photos',
      allowSharedSpace: false,
      reuseExistingFiles: true,
      acceptedExtensions: importExtensionsFor(DesktopImportModule.photo),
      label: l10n.filesImport,
      onPressedOverride: () => unawaited(_openImportDialog(context, l10n)),
      buttonBuilder:
          (context, {required onPressed, required busy}) => DesktopButton(
            label: l10n.filesImport,
            icon: DesktopIcons.download,
            variant: DesktopButtonVariant.soft,
            onPressed: onPressed,
            busy: busy,
          ),
      onFilesPicked: (files, spaceType) {
        final importSessionEpoch = appContainer.read(sessionEpochProvider);
        ref
            .read(mediaImportQueueProvider.notifier)
            .enqueue(
              files: files,
              directoryName: 'Photos',
              spaceType: spaceType,
              reuseExistingFiles: true,
              titleForFile:
                  (file) =>
                      '${l10n.desktopMediaImportTaskPhotos} · ${file.name}',
              onComplete: (result) async {
                final completion = await completeImport(
                  result,
                  sessionEpoch: importSessionEpoch,
                );
                if (!isCurrentSession(importSessionEpoch) ||
                    !mounted ||
                    !context.mounted) {
                  return;
                }
                if (result.failures.isNotEmpty ||
                    completion == MediaImportCompletionState.failed) {
                  showDesktopToast(
                    context,
                    l10n.importFailed,
                    kind: DesktopToastKind.warn,
                  );
                } else if (completion ==
                    MediaImportCompletionState.processing) {
                  showDesktopToast(
                    context,
                    l10n.importProcessing(result.imported.length),
                    icon: DesktopIcons.download,
                    actionLabel: l10n.desktopBackgroundTasks,
                    onAction:
                        () => appContainer
                            .read(desktopShellProvider.notifier)
                            .setPanel(DesktopPanel.tasks),
                  );
                } else if (completion == MediaImportCompletionState.completed) {
                  showDesktopToast(
                    context,
                    l10n.importComplete(result.imported.length),
                    icon: DesktopIcons.check,
                  );
                }
              },
            );
        showDesktopToast(
          context,
          l10n.desktopMediaImportQueued(files.length),
          icon: DesktopIcons.download,
          actionLabel: l10n.desktopViewTasks,
          onAction:
              () => appContainer
                  .read(desktopShellProvider.notifier)
                  .setPanel(DesktopPanel.tasks),
        );
      },
      onImportComplete: refreshVisibleData,
      onImportCompleteWithResult:
          (result) => completeImport(
            result,
            sessionEpoch: appContainer.read(sessionEpochProvider),
          ),
    );
  }

  Future<void> _openImportDialog(
    BuildContext context,
    AppLocalizations l10n,
  ) async {
    final selection = await showDesktopMediaImportDialog(
      context,
      kind: DesktopMediaImportKind.photos,
      allowSharedSpace: false,
    );
    if (!mounted || !context.mounted || selection == null) return;
    if (selection.deviceFiles.isNotEmpty) {
      await _mediaImportKey.currentState?.importFiles(selection.deviceFiles);
      return;
    }
    if (selection.fileNodeIds.isNotEmpty) {
      await _importExistingFiles(context, l10n, selection);
    }
  }

  Future<void> _importExistingFiles(
    BuildContext context,
    AppLocalizations l10n,
    DesktopMediaImportSelection selection,
  ) async {
    try {
      final tasks = await ref
          .read(fileBrowserControllerProvider.notifier)
          .requestMediaImports(
            fileNodeIds: selection.fileNodeIds,
            mediaType: 'PHOTO',
          );
      if (!mounted || !context.mounted) return;
      final controller = ref.read(photoCenterControllerProvider.notifier);
      final visible = await controller.refreshAfterImport(
        expectedFileIds: selection.fileNodeIds,
        taskIds: tasks.map((task) => task.taskId),
      );
      if (!mounted || !context.mounted) return;
      ref.invalidate(photoDashboardProvider);
      ref.invalidate(photoListProvider);
      ref.invalidate(photoFavoritesProvider);
      ref.invalidate(photoAlbumsProvider);
      final failure = controller.lastImportNotice;
      if (!visible && failure != null) {
        showDesktopToast(
          context,
          photoImportNoticeText(l10n, failure),
          kind: DesktopToastKind.warn,
        );
      } else if (visible) {
        showDesktopToast(
          context,
          l10n.importComplete(selection.fileNodeIds.length),
          kind: DesktopToastKind.success,
        );
      } else {
        showDesktopToast(
          context,
          l10n.importProcessing(tasks.length),
          kind: DesktopToastKind.info,
        );
      }
    } on Object catch (error) {
      if (!mounted || !context.mounted) return;
      showDesktopToast(
        context,
        failureToast(l10n, l10n.filesImport, error),
        kind: DesktopToastKind.error,
      );
    }
  }
}

/// 单张照片上下文菜单、收藏、下载与删除动作（从 desktop_photos_page.dart 拆出）。
extension _DesktopPhotosSingleActions on _DesktopPhotosPageState {
  void _openPhotoContextMenu(
    PhotoItem photo,
    List<PhotoItem> photos,
    Offset globalPosition, {
    required PhotoBrowseSource source,
  }) {
    final l10n = AppLocalizations.of(context);
    final isSelected = _selection.contains(photo.id);
    ref.read(desktopShellProvider.notifier).openMenu(globalPosition, [
      DesktopMenuItem(
        label: l10n.filesOpen,
        icon: DesktopIcons.image,
        onPressed: () => _openPhoto(photo, photos, source),
      ),
      DesktopMenuItem(
        label: l10n.desktopPhotosInspectInfo,
        icon: DesktopIcons.info,
        onPressed: () => _inspectPhoto(photo, photos, source: source),
      ),
      DesktopMenuItem(
        label:
            isSelected
                ? l10n.desktopPhotosClearSelection
                : l10n.desktopPhotosSelect,
        icon: DesktopIcons.check,
        onPressed: () => _toggleSelect(photo),
      ),
      const DesktopMenuItem.separator(),
      DesktopMenuItem(
        label: photo.favorite ? l10n.photosUnfavorite : l10n.photosFavorite,
        icon: DesktopIcons.heart,
        onPressed: () => unawaited(_toggleSingleFavorite(photo)),
      ),
      DesktopMenuItem(
        label: l10n.photosAddToAlbum,
        icon: DesktopIcons.album,
        onPressed: () {
          if (!_selection.contains(photo.id)) {
            _update(() {
              _selection
                ..clear()
                ..add(photo.id);
            });
          }
          unawaited(_addSelectedToAlbum(_update));
        },
      ),
      DesktopMenuItem(
        label: l10n.photosDownload,
        icon: DesktopIcons.download,
        onPressed: () => unawaited(_downloadSinglePhoto(photo)),
      ),
      const DesktopMenuItem.separator(),
      DesktopMenuItem(
        label: l10n.photosDelete,
        icon: DesktopIcons.trash,
        danger: true,
        onPressed: () => unawaited(_deleteSinglePhoto(photo)),
      ),
    ]);
  }

  Future<void> _toggleSingleFavorite(PhotoItem photo) async {
    if (_favoriteInFlightIds.contains(photo.id)) {
      return;
    }
    _favoriteInFlightIds.add(photo.id);
    final l10n = AppLocalizations.of(context);
    final currentFavorite = photo.favorite;
    final nextFavorite = !currentFavorite;
    // 0ms 乐观更新当前可见的分页图库、收藏页、详情缓存及已挂载的中心态，
    // 不主动触发未激活的 photoCenterControllerProvider 全库 5 路初始化请求。
    if (ref.exists(photoListProvider)) {
      ref
          .read(photoListProvider.notifier)
          .applyFavoriteLocal(photo.id, nextFavorite);
    }
    if (ref.exists(photoFavoritesProvider)) {
      ref
          .read(photoFavoritesProvider.notifier)
          .applyFavoriteLocal(photo.id, nextFavorite, seed: photo);
    }
    if (ref.exists(photoCenterControllerProvider)) {
      ref
          .read(photoCenterControllerProvider.notifier)
          .applyFavoriteLocal(photo.id, nextFavorite, fallbackItem: photo);
    }
    final cache = ref.read(photoDetailMemoryCacheProvider);
    final cached = cache.get(photo.id);
    cache.put((cached ?? photo).copyWith(favorite: nextFavorite));

    try {
      final repo = ref.read(photoRepositoryProvider);
      if (currentFavorite) {
        await repo.removeFavorite(photo.id);
      } else {
        await repo.addFavorite(photo.id);
      }
      if (ref.exists(photoDetailProvider(photo.id))) {
        ref.invalidate(photoDetailProvider(photo.id));
      }
    } on Object catch (error) {
      if (ref.exists(photoListProvider)) {
        ref
            .read(photoListProvider.notifier)
            .applyFavoriteLocal(photo.id, currentFavorite);
      }
      if (ref.exists(photoFavoritesProvider)) {
        ref
            .read(photoFavoritesProvider.notifier)
            .applyFavoriteLocal(photo.id, currentFavorite, seed: photo);
      }
      if (ref.exists(photoCenterControllerProvider)) {
        ref
            .read(photoCenterControllerProvider.notifier)
            .applyFavoriteLocal(photo.id, currentFavorite, fallbackItem: photo);
      }
      final liveCached = cache.get(photo.id);
      if (liveCached != null) {
        cache.put(liveCached.copyWith(favorite: currentFavorite));
      }
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.photosFavorite, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    } finally {
      _favoriteInFlightIds.remove(photo.id);
    }
  }

  Future<void> _downloadSinglePhoto(PhotoItem photo) async {
    final l10n = AppLocalizations.of(context);
    final url = photo.sourceUrl;
    if (url == null || url.isEmpty) {
      showDesktopToast(
        context,
        l10n.photosDownloadNeedsOriginal,
        kind: DesktopToastKind.warn,
        icon: DesktopIcons.download,
      );
      return;
    }
    try {
      final repo = ref.read(photoRepositoryProvider);
      var downloadUrl = url.trim();
      var sizeBytes = photo.fileSize;
      if (downloadUrl.isEmpty) {
        final fresh = await repo.getPhoto(photo.id);
        if (!mounted) return;
        downloadUrl = fresh.sourceUrl?.trim() ?? '';
        sizeBytes = fresh.fileSize;
      }
      if (downloadUrl.isEmpty) {
        showDesktopToast(
          context,
          l10n.photosDownloadNeedsOriginal,
          kind: DesktopToastKind.warn,
          icon: DesktopIcons.download,
        );
        return;
      }
      final ext = photo.format.isEmpty ? 'jpg' : photo.format.toLowerCase();
      final name = '${photo.title}.$ext';
      final path = await resolvePhotoExportPath(suggestedName: name);
      if (path == null || !mounted) return;
      await repo.downloadPhotoFile(
        url: downloadUrl,
        sizeBytes: sizeBytes,
        destinationPath: path,
      );
      if (!mounted) return;
      await deliverPhotoExport(path: path, fileName: name);
      if (!mounted) return;
      showDesktopToast(
        context,
        l10n.photosSavedCount(1),
        icon: DesktopIcons.check,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          userFacingErrorText(error),
          kind: DesktopToastKind.error,
        );
      }
    }
  }

  Future<void> _deleteSinglePhoto(PhotoItem photo) async {
    final l10n = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final ids = <String>[photo.id];
    try {
      await ref
          .read(photoCenterControllerProvider.notifier)
          .movePhotosToTrash(ids);
      if (!mounted) return;
      _update(() => _selection.remove(photo.id));
      showDesktopToast(
        context,
        l10n.desktopPhotosMovedToTrash(1),
        icon: DesktopIcons.trash,
        actionLabel: l10n.desktopUndo,
        onAction:
            () => unawaited(_restoreSelectedFromTrash(container, ids, l10n)),
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.photosDelete, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    }
  }

  void _openPhoto(
    PhotoItem photo,
    List<PhotoItem> photos,
    PhotoBrowseSource source,
  ) {
    ref.read(desktopAmbientHintProvider.notifier).rememberPhotoId(photo.id);
    ref.read(photoBrowseScopeProvider.notifier).set(photos, source);
    desktopPush(context, DesktopRoutes.photoDetail(photo.id));
  }

  /// 供拆分出的动作扩展调用的状态刷新出口。
}
