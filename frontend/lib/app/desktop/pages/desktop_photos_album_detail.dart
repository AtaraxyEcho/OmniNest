part of 'desktop_photos_page.dart';

/// 相册详情内嵌在 Albums 分区中，保留样例顶部分类栏与照片墙布局。
class _DesktopAlbumDetail extends ConsumerStatefulWidget {
  const _DesktopAlbumDetail({
    required this.albumId,
    required this.onBack,
    required this.onShare,
    required this.onDelete,
    required this.onOpenPhoto,
    required this.onOrderChanged,
  });

  final String albumId;
  final VoidCallback onBack;
  final ValueChanged<PhotoAlbum> onShare;
  final ValueChanged<PhotoAlbum> onDelete;
  final void Function(PhotoItem photo, List<PhotoItem> photos) onOpenPhoto;
  final _PhotoOrderChanged onOrderChanged;

  @override
  ConsumerState<_DesktopAlbumDetail> createState() =>
      _DesktopAlbumDetailState();
}

class _DesktopAlbumDetailState extends ConsumerState<_DesktopAlbumDetail> {
  PhotoAlbum? _album;
  List<PhotoItem> _photos = const [];
  int _page = 0;
  bool _loading = true;
  bool _loadingMore = false;
  bool _initialLoadFinished = false;
  Object? _loadError;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    _seedFromCache();
    unawaited(_loadAlbum());
  }

  /// 命中会话内已缓存相册时同步填充首帧，避免返回相册后再点开重复闪骨架。
  void _seedFromCache() {
    final cached =
        ref.read(photoAlbumDetailProvider(widget.albumId)).asData?.value;
    if (cached == null) {
      return;
    }
    _album = cached.album;
    _photos = List<PhotoItem>.of(cached.photos);
    _page = 0;
    _loading = false;
    _initialLoadFinished = true;
    _loadError = null;
  }

  @override
  void didUpdateWidget(covariant _DesktopAlbumDetail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.albumId != widget.albumId) {
      _album = null;
      _photos = const [];
      _page = 0;
      _loading = true;
      _loadingMore = false;
      _initialLoadFinished = false;
      _loadError = null;
      _seedFromCache();
      unawaited(_loadAlbum());
    }
  }

  Future<void> _loadAlbum() async {
    final generation = ++_loadGeneration;
    try {
      final detail = await ref.read(
        photoAlbumDetailProvider(widget.albumId).future,
      );
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _album = detail.album;
        _photos = List<PhotoItem>.of(detail.photos);
        _page = 0;
        _loading = false;
        _initialLoadFinished = true;
        _loadError = null;
      });
      await _loadRemaining(generation: generation);
    } on Object catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _loading = false;
        _initialLoadFinished = true;
        _loadError = error;
      });
    }
  }

  void _retryLoadAlbum() {
    setState(() {
      _loading = true;
      _initialLoadFinished = false;
      _loadError = null;
    });
    ref.invalidate(photoAlbumDetailProvider(widget.albumId));
    unawaited(_loadAlbum());
  }

  void _replaceFromRefresh(PhotoAlbumDetail detail) {
    if (!_initialLoadFinished || !mounted) return;
    final currentAlbum = _album;
    final sameFirstPage =
        currentAlbum?.updatedAt == detail.album.updatedAt &&
        currentAlbum?.photoCount == detail.album.photoCount &&
        detail.photos.length <= _photos.length &&
        detail.photos.asMap().entries.every(
          (entry) => entry.value.id == _photos[entry.key].id,
        );
    if (sameFirstPage) return;
    final generation = ++_loadGeneration;
    setState(() {
      _album = detail.album;
      _photos = List<PhotoItem>.of(detail.photos);
      _page = 0;
      _loading = false;
      _loadingMore = false;
      _loadError = null;
    });
    unawaited(_loadRemaining(generation: generation));
  }

  Future<void> _loadRemaining({required int generation}) async {
    final album = _album;
    if (_loadingMore || album == null || _photos.length >= album.photoCount) {
      return;
    }
    setState(() {
      _loadingMore = true;
      _loadError = null;
    });
    try {
      while (mounted && _photos.length < album.photoCount) {
        final nextPage = _page + 1;
        final result = await ref
            .read(photoCenterControllerProvider.notifier)
            .listAlbumPhotos(albumId: widget.albumId, page: nextPage);
        if (!mounted || generation != _loadGeneration) return;
        final seen = _photos.map((photo) => photo.id).toSet();
        final added = [
          for (final photo in result.items)
            if (seen.add(photo.id)) photo,
        ];
        setState(() {
          _page = result.page;
          _photos = [..._photos, ...added];
        });
        if (result.items.isEmpty || added.isEmpty) break;
      }
    } on Object catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() => _loadError = error);
    } finally {
      if (mounted && generation == _loadGeneration) {
        setState(() => _loadingMore = false);
      }
    }
  }

  void _openPhotoContextMenu(
    PhotoItem photo,
    List<PhotoItem> photos,
    Offset globalPosition, {
    required String orderContext,
  }) {
    final l10n = AppLocalizations.of(context);
    ref.read(desktopShellProvider.notifier).openMenu(globalPosition, [
      DesktopMenuItem(
        label: l10n.desktopPhotosMoveToFront,
        icon: DesktopIcons.firstPage,
        disabled: photos.firstOrNull?.id == photo.id,
        onPressed:
            () => unawaited(_movePhotoToFront(photo, photos, orderContext)),
      ),
      DesktopMenuItem(
        label: l10n.photosRemoveFromAlbum,
        icon: DesktopIcons.trash,
        danger: true,
        onPressed: () => unawaited(_confirmRemoveFromAlbum(photo)),
      ),
      const DesktopMenuItem.separator(),
      DesktopMenuItem(
        label: l10n.desktopPhotosShareLink,
        icon: DesktopIcons.link,
        onPressed: () => unawaited(_sharePhotoLink(photo)),
      ),
    ]);
  }

  Future<void> _movePhotoToFront(
    PhotoItem photo,
    List<PhotoItem> photos,
    String orderContext,
  ) async {
    final ids = <String>[
      photo.id,
      ...photos.map((item) => item.id).where((id) => id != photo.id),
    ];
    await widget.onOrderChanged(orderContext, ids, 1);
  }

  Future<void> _confirmRemoveFromAlbum(PhotoItem photo) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDesktopConfirm(
      context,
      title: l10n.photosRemoveFromAlbum,
      message: l10n.photosRemoveFromAlbumConfirm(photo.title),
      confirmLabel: l10n.photosRemove,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await ref
          .read(photoCenterControllerProvider.notifier)
          .removePhotoFromAlbum(albumId: widget.albumId, photoId: photo.id);
      if (!mounted) return;
      showDesktopToast(
        context,
        l10n.photosRemovedFromAlbum(photo.title),
        icon: DesktopIcons.check,
      );
    } on Object catch (error) {
      if (!mounted) return;
      showDesktopToast(
        context,
        failureToast(l10n, l10n.photosOperationFailed, error),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    }
  }

  Future<void> _sharePhotoLink(PhotoItem photo) async {
    final l10n = AppLocalizations.of(context);
    final controller = ref.read(photoCenterControllerProvider.notifier);
    late final List<PhotoShareLink> shares;
    try {
      shares = await controller.listPhotoShares(photo.id);
    } on Object catch (error) {
      if (!mounted) return;
      showDesktopToast(
        context,
        failureToast(l10n, l10n.photosShareLinkFailed, error),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
      return;
    }
    if (!mounted) return;
    final result = await showPhotoShareDialog(
      context,
      title: l10n.photosSharePhoto,
      shares: shares,
      onRevoke: controller.revokeAlbumShare,
      onRevokeAll: () => controller.revokeAllPhotoShares(photo.id),
      shareUrlOf: (share) async {
        final baseUrl =
            await ref.read(webShareBaseUrlResolverProvider).resolve();
        return '$baseUrl/#/shared/photos/item/${share.token}';
      },
    );
    if (!mounted || result == null) return;
    try {
      final link = await controller.createPhotoShare(
        photo.id,
        password: result.$1.isEmpty ? null : result.$1,
        expiresAt: resolveShareExpiry(result.$2),
      );
      if (!mounted) return;
      final baseUrl = await ref.read(webShareBaseUrlResolverProvider).resolve();
      if (!mounted) return;
      final url = '$baseUrl/#/shared/photos/item/${link.token}';
      final copied = await copyTextToClipboard(url);
      if (!mounted) return;
      showDesktopToast(
        context,
        copied ? l10n.filesCopiedClipboard : l10n.photosShareLinkCreated(url),
        icon: DesktopIcons.share,
      );
    } on Object catch (error) {
      if (!mounted) return;
      showDesktopToast(
        context,
        failureToast(l10n, l10n.photosShareLinkFailed, error),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(photoAlbumDetailProvider(widget.albumId), (previous, next) {
      final detail = next.asData?.value;
      if (detail != null) _replaceFromRefresh(detail);
    });
    final l10n = AppLocalizations.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final orderContext = 'album:${widget.albumId}';
    final orders = ref.watch(photoDisplayOrderProvider);
    final orderedPhotos = applyPhotoDisplayOrder(_photos, orders[orderContext]);
    final album = _album;

    if (album == null) {
      final skeleton = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const DesktopSkeletonBox(width: 112, height: 12),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const DesktopSkeletonBox(width: 240, height: 30),
                    const SizedBox(height: 8),
                    const DesktopSkeletonBox(width: 120, height: 12),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              const DesktopSkeletonBox(width: 84, height: 34),
              const SizedBox(width: 8),
              const DesktopSkeletonBox(width: 96, height: 34),
            ],
          ),
          const SizedBox(height: 18),
          const DesktopSkeletonPhotoGrid(
            targetHeight: 200,
            showGroupHeaders: false,
          ),
        ],
      );
      return SliverToBoxAdapter(
        child: DesktopSkeletonSwitcher(
          regionId: 'photos-album-${widget.albumId}',
          hasData: false,
          loading: _loading,
          skeleton: skeleton,
          child: DesktopEmpty(
            icon: DesktopIcons.image,
            message: l10n.photosOperationFailed,
            actionLabel: l10n.commonRetry,
            onAction: _retryLoadAlbum,
            large: true,
          ),
        ),
      );
    }

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DesktopLink(
          label: l10n.photosTabAlbums,
          icon: DesktopIcons.left,
          color: tone.onDarkBackdrop ? tone.accent : null,
          shadows: tone.textShadows,
          trailing: false,
          onPressed: widget.onBack,
        ),
        const SizedBox(height: 4),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 16,
          runSpacing: 12,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  album.name,
                  style: DesktopType.display(
                    tone.text,
                  ).copyWith(shadows: tone.textShadows),
                ),
                const SizedBox(height: 3),
                Text(
                  l10n.desktopPhotosAlbumDetailCaption(album.photoCount),
                  style: DesktopType.caption(
                    tone.text3,
                  ).copyWith(shadows: tone.textShadows),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (orders.containsKey(orderContext))
                  DesktopButton(
                    label: l10n.desktopPhotosResetOrder,
                    icon: DesktopIcons.undo,
                    variant: DesktopButtonVariant.ghost,
                    onPressed:
                        () => unawaited(
                          ref
                              .read(photoDisplayOrderProvider.notifier)
                              .resetOrder(orderContext),
                        ),
                  ),
                DesktopButton(
                  label: l10n.filesShare,
                  icon: DesktopIcons.share,
                  variant: DesktopButtonVariant.soft,
                  onPressed: () => widget.onShare(album),
                ),
                DesktopButton(
                  label: l10n.photosDeleteAlbumTitle,
                  icon: DesktopIcons.trash,
                  variant: DesktopButtonVariant.ghost,
                  onPressed: () => widget.onDelete(album),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 18),
      ],
    );

    if (_photos.isEmpty) {
      return SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            DesktopEmpty(
              icon: DesktopIcons.image,
              message: l10n.photosAlbumEmpty,
              description: l10n.photosAlbumEmptyHint,
              actionLabel: l10n.desktopPhotosLibrary,
              onAction: widget.onBack,
              large: true,
            ),
          ],
        ),
      );
    }

    final footer =
        (_loadingMore || _loadError != null)
            ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_loadingMore)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: Center(
                      child: DesktopSpinner(size: 20, strokeWidth: 2),
                    ),
                  ),
                if (_loadError != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Center(
                      child: DesktopButton(
                        label: l10n.commonRetry,
                        variant: DesktopButtonVariant.soft,
                        onPressed:
                            () => unawaited(
                              _loadRemaining(generation: _loadGeneration),
                            ),
                      ),
                    ),
                  ),
              ],
            )
            : null;

    // 解除分页加载期 IgnorePointer 锁死，并按行 Sliver 虚拟化百张以上相册照片流。
    return _SliverJustifiedPhotos(
      key: ValueKey<String>('photos-album-sliver-${widget.albumId}'),
      photos: orderedPhotos,
      targetHeight: 200,
      selection: const <String>{},
      onActivate: (photo, photos) => widget.onOpenPhoto(photo, photos),
      onToggleSelect: (_) {},
      onSecondaryTap:
          (photo, photos, position) => _openPhotoContextMenu(
            photo,
            photos,
            position,
            orderContext: orderContext,
          ),
      orderContext: orderContext,
      onOrderChanged: widget.onOrderChanged,
      showCaption: false,
      showFavorite: false,
      showSelectionControls: false,
      header: header,
      footer: footer,
    );
  }
}
