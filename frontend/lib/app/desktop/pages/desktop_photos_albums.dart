part of 'desktop_photos_page.dart';

class _AlbumShelf extends StatelessWidget {
  const _AlbumShelf({
    required this.albums,
    required this.loading,
    required this.onOpen,
    required this.onCreate,
  });

  final List<PhotoAlbum> albums;
  final bool loading;
  final ValueChanged<PhotoAlbum> onOpen;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // desktop.css:346：minmax(220px,1fr) + gap26，246 为两者之和。
        final available = constraints.maxWidth;
        final columns = ((available + 26) / 246).floor().clamp(2, 7);
        final width = (available - (columns - 1) * 26) / columns;
        return Padding(
          // 对齐原型 polish.css:737 `.album-grid { padding-top: 14px; }`，
          // 防止首行叠层卡悬停上弹（-16px）被吸顶页头裁切。
          padding: const EdgeInsets.only(top: 14),
          child: Wrap(
            spacing: 26,
            runSpacing: 26,
            children: [
              if (loading)
                for (var i = 0; i < 5; i++)
                  SizedBox(
                    width: width,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AspectRatio(
                          aspectRatio: 4 / 3,
                          child: DesktopSkeletonBox(radius: 14, index: i * 3),
                        ),
                        const SizedBox(height: 10),
                        FractionallySizedBox(
                          widthFactor: 0.58,
                          alignment: Alignment.centerLeft,
                          child: DesktopSkeletonBox(
                            height: 14,
                            index: i * 3 + 1,
                          ),
                        ),
                        const SizedBox(height: 6),
                        FractionallySizedBox(
                          widthFactor: 0.34,
                          alignment: Alignment.centerLeft,
                          child: DesktopSkeletonBox(
                            height: 11,
                            index: i * 3 + 2,
                          ),
                        ),
                      ],
                    ),
                  ),
              for (var i = 0; i < albums.length; i++)
                SizedBox(
                  width: width,
                  child: DesktopStagger(
                    index: i,
                    child: _AlbumCard(album: albums[i], onOpen: onOpen),
                  ),
                ),
              SizedBox(
                width: width,
                child: _CreateAlbumCard(onCreate: onCreate),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AlbumCard extends StatelessWidget {
  const _AlbumCard({required this.album, required this.onOpen});

  final PhotoAlbum album;
  final ValueChanged<PhotoAlbum> onOpen;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final l10n = AppLocalizations.of(context);
    final duration = DesktopMotion.of(
      context,
      const Duration(milliseconds: 500),
    );
    const back1Angle = -3.0 * math.pi / 180.0;
    const back2Angle = 2.0 * math.pi / 180.0;

    return DesktopHover(
      builder: (context, hovered) {
        final back1Transform =
            Matrix4.identity()
              ..translateByDouble(0.0, hovered ? -16.0 : -8.0, 0.0, 1.0)
              ..rotateZ(hovered ? back1Angle : 0.0)
              ..scaleByDouble(0.92, 0.92, 1.0, 1.0);
        final back2Transform =
            Matrix4.identity()
              ..translateByDouble(0.0, hovered ? -9.0 : -4.0, 0.0, 1.0)
              ..rotateZ(hovered ? back2Angle : 0.0)
              ..scaleByDouble(0.96, 0.96, 1.0, 1.0);

        return RepaintBoundary(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: () => onOpen(album),
                behavior: HitTestBehavior.opaque,
                child: AspectRatio(
                  aspectRatio: 4 / 3,
                  child: Stack(
                    fit: StackFit.expand,
                    clipBehavior: Clip.none,
                    children: [
                      // 背卡 1：静息 -8px / scale .92 / op .5，hover 扇开 -16px / -3deg
                      Positioned.fill(
                        child: AnimatedContainer(
                          duration: duration,
                          curve: DesktopMotion.spring,
                          transformAlignment: Alignment.center,
                          transform: back1Transform,
                          decoration: BoxDecoration(
                            color: skin.raise3.withValues(
                              alpha: skin.raise3.a * 0.5,
                            ),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: skin.line2.withValues(
                                alpha: skin.line2.a * 0.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                      // 背卡 2：静息 -4px / scale .96 / op .75，hover 扇开 -9px / +2deg
                      Positioned.fill(
                        child: AnimatedContainer(
                          duration: duration,
                          curve: DesktopMotion.spring,
                          transformAlignment: Alignment.center,
                          transform: back2Transform,
                          decoration: BoxDecoration(
                            color: skin.raise3.withValues(
                              alpha: skin.raise3.a * 0.75,
                            ),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: skin.line2.withValues(
                                alpha: skin.line2.a * 0.75,
                              ),
                            ),
                          ),
                        ),
                      ),
                      // 主封面卡（14px 圆角 + 阴影）
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.6),
                                offset: const Offset(0, 14),
                                blurRadius: 30,
                                spreadRadius: -12,
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                DesktopCover(
                                  url: album.coverUrl,
                                  kind: DesktopCoverKind.network,
                                  fallbackIcon: DesktopIcons.image,
                                  cacheKey: 'desktop-album-${album.id}',
                                  cacheWidth: 480,
                                  cacheHeight: 360,
                                ),
                                const DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.transparent,
                                        Color(0x4D000000),
                                      ],
                                      stops: [0.70, 1.0],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                album.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DesktopType.bodyStrong(
                  tone.text,
                ).copyWith(shadows: tone.textShadows),
              ),
              const SizedBox(height: 2),
              Text(
                l10n.desktopItemCount(album.photoCount),
                style: DesktopType.caption(
                  tone.text3,
                ).copyWith(shadows: tone.textShadows),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CreateAlbumCard extends StatefulWidget {
  const _CreateAlbumCard({required this.onCreate});

  final VoidCallback onCreate;

  @override
  State<_CreateAlbumCard> createState() => _CreateAlbumCardState();
}

class _CreateAlbumCardState extends State<_CreateAlbumCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tone = DesktopCanvasTextTone.of(context);
    final l10n = AppLocalizations.of(context);
    final color = _hovered ? tone.accent : tone.text3;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            onTap: widget.onCreate,
            behavior: HitTestBehavior.opaque,
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: CustomPaint(
                painter: _CreateAlbumBorder(color: color),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(DesktopIcons.plus, size: 22, color: color),
                      const SizedBox(height: 10),
                      Text(
                        l10n.photosNewAlbum,
                        style: DesktopType.bodyStrong(color),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 样例新建相册卡只在悬停时强调虚线与文字颜色，不使用图片卡的光效。
class _CreateAlbumBorder extends CustomPainter {
  const _CreateAlbumBorder({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final inset = 0.5;
    final path =
        Path()..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              inset,
              inset,
              size.width - inset * 2,
              size.height - inset * 2,
            ),
            const Radius.circular(14),
          ),
        );
    final paint =
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5;
    final dashed = Path();
    for (final metric in path.computeMetrics()) {
      for (var distance = 0.0; distance < metric.length; distance += 8) {
        dashed.addPath(
          metric.extractPath(
            distance,
            (distance + 4).clamp(0.0, metric.length),
          ),
          Offset.zero,
        );
      }
    }
    canvas.drawPath(dashed, paint);
  }

  @override
  bool shouldRepaint(_CreateAlbumBorder oldDelegate) =>
      oldDelegate.color != color;
}

class _NewAlbumDrawer extends StatefulWidget {
  const _NewAlbumDrawer({required this.takenNames});

  final List<String> takenNames;

  @override
  State<_NewAlbumDrawer> createState() => _NewAlbumDrawerState();
}

class _NewAlbumDrawerState extends State<_NewAlbumDrawer> {
  final TextEditingController _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final name = _name.text.trim();
    final duplicate = widget.takenNames.any(
      (taken) => taken.toLowerCase() == name.toLowerCase(),
    );
    return DesktopDrawerFrame(
      eyebrow: l10n.modulePhotosTitle,
      title: l10n.photosNewAlbum,
      footer: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          DesktopButton(
            label: l10n.filesCancel,
            onPressed: () => closeDesktopModal(context),
          ),
          const SizedBox(width: 8),
          DesktopButton(
            label: l10n.photosNewAlbum,
            icon: DesktopIcons.plus,
            variant: DesktopButtonVariant.primary,
            onPressed:
                name.isEmpty || duplicate
                    ? null
                    : () => closeDesktopModal(context, name),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DesktopTextField(
            controller: _name,
            label: l10n.photosAlbumName,
            helper: l10n.desktopPhotosAlbumCollectionNote,
            error: duplicate ? l10n.desktopPhotosAlbumDuplicate : null,
            autofocus: true,
            maxLength: 60,
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
    );
  }
}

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
    ++_loadGeneration;
    setState(() {
      _album = detail.album;
      _photos = List<PhotoItem>.of(detail.photos);
      _page = 0;
      _loading = false;
      _loadingMore = false;
      _loadError = null;
    });
  }

  /// 按需加载下一页相册照片，直调 photoRepositoryProvider 避免误唤醒 4 接口 PhotoCenterController。
  Future<void> _loadNextPage({required int generation}) async {
    final album = _album;
    if (_loadingMore || album == null || _photos.length >= album.photoCount) {
      return;
    }
    setState(() {
      _loadingMore = true;
      _loadError = null;
    });
    try {
      final nextPage = _page + 1;
      final result = await ref
          .read(photoRepositoryProvider)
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
          child: DesktopErrorView(
            message:
                _loadError != null
                    ? errorReason(_loadError!, l10n)
                    : l10n.photosOperationFailed,
            onBack: widget.onBack,
            onRetry: _retryLoadAlbum,
          ),
        ),
      );
    }

    final skin = DesktopSkin.of(context);
    final locale = Localizations.localeOf(context);
    final tripSummary = _computePlaceTripSummary(orderedPhotos, locale);
    final coverUrl =
        album.coverUrl?.trim().isNotEmpty == true
            ? album.coverUrl!.trim()
            : orderedPhotos.firstOrNull?.coverUrl;
    final heroRadius = BorderRadius.circular(DesktopMetrics.radiusHero);
    final subtitleParts = <String>[
      l10n.desktopPhotosAlbumDetailCaption(album.photoCount),
      if (tripSummary != null) tripSummary.rangeText,
    ];
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DesktopDetailBackBar(
          label: l10n.photosTabAlbums,
          onBack: widget.onBack,
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: heroRadius,
            border: Border.all(color: skin.line2),
            boxShadow: skin.shadow,
          ),
          child: ClipRRect(
            borderRadius: heroRadius,
            child: SizedBox(
              height: 236,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (coverUrl != null && coverUrl.isNotEmpty)
                    Positioned.fill(
                      child: DesktopCover(
                        url: coverUrl,
                        fallbackIcon: DesktopIcons.album,
                        cacheKey: 'desktop-album-hero-${album.id}',
                        cacheWidth: 1440,
                      ),
                    )
                  else
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              DesktopPalette.placesHeroDark,
                              DesktopPalette.panelSolidDark,
                            ],
                          ),
                        ),
                      ),
                    ),
                  const Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x28040709),
                            Color(0x66040709),
                            Color(0xD6040709),
                          ],
                          stops: [0.0, 0.45, 1.0],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(30, 22, 30, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        DesktopChip(l10n.photosTabAlbums, solid: true),
                        const SizedBox(height: 10),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.end,
                          spacing: 20,
                          runSpacing: 14,
                          children: [
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 620),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    album.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: DesktopType.displayXl(
                                      Colors.white,
                                      MediaQuery.sizeOf(context).width,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    subtitleParts.join(' · '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: DesktopType.body(
                                      Colors.white.withValues(alpha: 0.82),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                if (orderedPhotos.isNotEmpty)
                                  DesktopButton(
                                    label: l10n.photosSlideshow,
                                    icon: DesktopIcons.play,
                                    variant: DesktopButtonVariant.primary,
                                    large: true,
                                    onPressed:
                                        () => widget.onOpenPhoto(
                                          orderedPhotos.first,
                                          orderedPhotos,
                                        ),
                                  ),
                                if (orders.containsKey(orderContext))
                                  DesktopButton(
                                    label: l10n.desktopPhotosResetOrder,
                                    icon: DesktopIcons.undo,
                                    variant: DesktopButtonVariant.glass,
                                    large: true,
                                    onPressed:
                                        () => unawaited(
                                          ref
                                              .read(
                                                photoDisplayOrderProvider
                                                    .notifier,
                                              )
                                              .resetOrder(orderContext),
                                        ),
                                  ),
                                DesktopButton(
                                  label: l10n.photosAddToAlbum,
                                  icon: DesktopIcons.plus,
                                  variant: DesktopButtonVariant.glass,
                                  large: true,
                                  onPressed:
                                      () => desktopPush(
                                        context,
                                        '/photos/albums/${album.id}/add',
                                      ),
                                ),
                                DesktopButton(
                                  label: l10n.filesShare,
                                  icon: DesktopIcons.share,
                                  variant: DesktopButtonVariant.glass,
                                  large: true,
                                  onPressed: () => widget.onShare(album),
                                ),
                                DesktopButton(
                                  label: l10n.photosDeleteAlbumTitle,
                                  icon: DesktopIcons.trash,
                                  variant: DesktopButtonVariant.dangerGhost,
                                  large: true,
                                  onPressed: () => widget.onDelete(album),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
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
              actionLabel: l10n.photosTabAlbums,
              onAction: widget.onBack,
              large: true,
            ),
          ],
        ),
      );
    }

    final hasMore = _photos.length < album.photoCount;
    final footer =
        (_loadingMore || _loadError != null || hasMore)
            ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_loadingMore)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: Center(
                      child: DesktopSpinner(size: 20, strokeWidth: 2),
                    ),
                  )
                else if (_loadError != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Center(
                      child: DesktopButton(
                        label: l10n.commonRetry,
                        variant: DesktopButtonVariant.soft,
                        onPressed:
                            () => unawaited(
                              _loadNextPage(generation: _loadGeneration),
                            ),
                      ),
                    ),
                  )
                else if (hasMore)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: DesktopButton(
                        label: l10n.photosLoadMore(
                          _photos.length,
                          album.photoCount,
                        ),
                        variant: DesktopButtonVariant.soft,
                        onPressed:
                            () => unawaited(
                              _loadNextPage(generation: _loadGeneration),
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
      showFavorite: true,
      showSelectionControls: false,
      header: header,
      footer: footer,
    );
  }
}

/// 桌面 Photos 批量加入相册的抽屉与创建后接续流程。
extension _PhotoAlbumPickerActions on _DesktopPhotosPageState {
  Future<void> _addSelectedToAlbum(void Function(VoidCallback) setState) async {
    final l10n = AppLocalizations.of(context);
    final photoIds = _selection.toList(growable: false);
    if (photoIds.isEmpty) return;

    // 首次从图库/收藏批量加入相册时 photoAlbumsProvider 可能尚未激活，先拉取一次避免列表为空。
    final albums =
        ref.read(photoAlbumsProvider).asData?.value ??
        await ref
            .read(photoAlbumsProvider.future)
            .catchError((_) => const <PhotoAlbum>[]);
    if (!mounted) return;

    // 样例点 Album 后先收起选中栏；取消抽屉也保持清空状态。
    setState(_selection.clear);
    final choice = await showDesktopDrawer<({String? albumId, bool createNew})>(
      context,
      width: 420,
      builder:
          (_) => _SelectedPhotoAlbumDrawer(
            photoCount: photoIds.length,
            albums: albums,
          ),
    );
    if (choice == null || !mounted) return;

    var createdAlbum = false;
    PhotoAlbum? newAlbum;
    setState(() => _selectionBusy = true);
    try {
      var albumId = choice.albumId;
      if (choice.createNew) {
        final takenNames = albums.map((album) => album.name).toList();
        final name = await showDesktopDrawer<String>(
          context,
          width: 420,
          builder: (_) => _NewAlbumDrawer(takenNames: takenNames),
        );
        if (name == null || !mounted) return;
        newAlbum = await ref
            .read(photoCenterControllerProvider.notifier)
            .createAlbum(name: name);
        if (!mounted) return;
        createdAlbum = true;
        albumId = newAlbum.id;
      }

      await ref
          .read(photoRepositoryProvider)
          .addPhotosToAlbum(albumId: albumId!, photoIds: photoIds);
      if (!mounted) return;
      ref.invalidate(photoAlbumsProvider);
      showDesktopToast(
        context,
        newAlbum == null
            ? l10n.photosAddedToAlbum
            : l10n.desktopPhotosAlbumCreatedWithPhotos(
              newAlbum.name,
              photoIds.length,
            ),
        icon: createdAlbum ? DesktopIcons.plus : DesktopIcons.check,
      );
    } on Object catch (error) {
      if (!mounted) return;
      if (createdAlbum) {
        ref.invalidate(photoAlbumsProvider);
      }
      showDesktopToast(
        context,
        userFacingErrorText(error),
        kind: DesktopToastKind.error,
      );
    } finally {
      if (mounted) {
        setState(() => _selectionBusy = false);
      }
    }
  }
}

class _SelectedPhotoAlbumDrawer extends StatelessWidget {
  const _SelectedPhotoAlbumDrawer({
    required this.photoCount,
    required this.albums,
  });

  final int photoCount;
  final List<PhotoAlbum> albums;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    return DesktopDrawerFrame(
      eyebrow: l10n.photosAlbumPhotoCountLabel(photoCount),
      title: l10n.photosAddToAlbum,
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: albums.length + 1,
        separatorBuilder: (_, _) => Divider(height: 1, color: skin.line),
        itemBuilder: (context, index) {
          if (index == 0) {
            return _PhotoAlbumPickerTile(
              title: l10n.photosNewAlbum,
              icon: DesktopIcons.plus,
              onTap:
                  () => closeDesktopModal(context, (
                    albumId: null,
                    createNew: true,
                  )),
            );
          }
          final album = albums[index - 1];
          return _PhotoAlbumPickerTile(
            title: album.name,
            subtitle: l10n.desktopItemCount(album.photoCount),
            album: album,
            onTap:
                () => closeDesktopModal(context, (
                  albumId: album.id,
                  createNew: false,
                )),
          );
        },
      ),
    );
  }
}

class _PhotoAlbumPickerTile extends StatelessWidget {
  const _PhotoAlbumPickerTile({
    required this.title,
    required this.onTap,
    this.icon,
    this.subtitle,
    this.album,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final PhotoAlbum? album;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return DesktopHover(
      builder:
          (context, hovered) => InkWell(
            onTap: onTap,
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              curve: DesktopMotion.ease,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
              decoration: BoxDecoration(
                color: hovered ? skin.raise : skin.raise.withValues(alpha: 0),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: SizedBox(
                      width: 40,
                      height: 40,
                      child:
                          album == null
                              ? ColoredBox(
                                color: skin.raise2,
                                child: Icon(icon, size: 18, color: skin.accent),
                              )
                              : DesktopCover(
                                url: album!.coverUrl,
                                kind: DesktopCoverKind.network,
                                fallbackIcon: DesktopIcons.album,
                                cacheKey: 'photo-album-picker-${album!.id}',
                              ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.denseStrong(skin.text),
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle!,
                            style: DesktopType.caption(skin.text3),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
    );
  }
}

class _PhotoDragPayload {
  _PhotoDragPayload({
    required this.contextKey,
    required this.orderIds,
    required this.baseOrderIds,
    required this.draggedId,
    required this.movingIds,
    required this.movingPhotos,
    required this.tileWidth,
    required this.feedbackWidth,
    required this.feedbackHeight,
    required this.fanOffsets,
    required this.grabOffset,
  });

  final String contextKey;
  final List<String> orderIds;
  final List<String> baseOrderIds;
  final String draggedId;
  final List<String> movingIds;
  final List<PhotoItem> movingPhotos;
  final double tileWidth;
  final double feedbackWidth;
  final double feedbackHeight;
  final List<_PhotoFlyOffset> fanOffsets;
  final Offset grabOffset;
}

class _PhotoFlyOffset {
  const _PhotoFlyOffset({this.dx = 0, this.dy = 0, this.sx = 1, this.sy = 1});

  final double dx;
  final double dy;
  final double sx;
  final double sy;
}

@immutable
class _GhostPose {
  const _GhostPose({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    this.dropping = false,
  });

  final double left;
  final double top;
  final double width;
  final double height;
  final bool dropping;

  Rect get rect => Rect.fromLTWH(left, top, width, height);

  _GhostPose copyWith({
    double? left,
    double? top,
    double? width,
    double? height,
    bool? dropping,
  }) {
    return _GhostPose(
      left: left ?? this.left,
      top: top ?? this.top,
      width: width ?? this.width,
      height: height ?? this.height,
      dropping: dropping ?? this.dropping,
    );
  }
}

/// 跨卡片共享的 FLIP 快照追踪器：在 `setState` 变更顺序前一次性记录
/// 所有卡片带滚动偏移补偿的视觉坐标，在下一帧 `paint` 前同步起播补间，
/// 彻底杜绝 1 帧瞬移闪烁。
class _PhotoFlipTracker {
  _PhotoFlipTracker({required this.scrollOffsetOf});

  final double Function() scrollOffsetOf;
  int epoch = 0;
  String? skipPhotoId;
  final Map<String, BuildContext> _tileContexts = <String, BuildContext>{};
  final Map<String, Offset> previousPositions = <String, Offset>{};
  final Map<String, Offset> activeVisualOffsets = <String, Offset>{};

  void register(String photoId, BuildContext context) {
    _tileContexts[photoId] = context;
  }

  void unregister(String photoId, BuildContext context) {
    if (identical(_tileContexts[photoId], context)) {
      _tileContexts.remove(photoId);
    }
  }

  Rect? rectFor(String photoId) {
    final ctx = _tileContexts[photoId];
    if (ctx == null || !ctx.mounted) return null;
    RenderObject? renderObject;
    try {
      renderObject = ctx.findRenderObject();
    } on FlutterError {
      return null;
    }
    if (renderObject is! RenderBox || !renderObject.hasSize) return null;
    return renderObject.localToGlobal(Offset.zero) & renderObject.size;
  }

  void snapshot() {
    previousPositions.clear();
    final scrollOffset = scrollOffsetOf();
    for (final entry in _tileContexts.entries) {
      final ctx = entry.value;
      if (!ctx.mounted) continue;
      RenderObject? renderObject;
      try {
        renderObject = ctx.findRenderObject();
      } on FlutterError {
        continue;
      }
      if (renderObject is! RenderBox || !renderObject.hasSize) continue;
      final visualOffset = activeVisualOffsets[entry.key] ?? Offset.zero;
      final globalTopLeft = renderObject.localToGlobal(Offset.zero);
      previousPositions[entry.key] = Offset(
        globalTopLeft.dx + visualOffset.dx,
        globalTopLeft.dy + scrollOffset + visualOffset.dy,
      );
    }
    epoch++;
  }

  void clear() {
    previousPositions.clear();
    activeVisualOffsets.clear();
    skipPhotoId = null;
  }
}

/// 零闪烁同步 FLIP 容器：使用显式 `AnimationController(460ms)` 与自定义
/// `RenderProxyBox`，在新布局首帧 `paint` 前即时计算带 `scrollOffset` 补偿的
/// 位移差并绘制在旧坐标，随后由控制器平滑归零。
class _FlipPhotoTile extends StatefulWidget {
  const _FlipPhotoTile({
    super.key,
    required this.photoId,
    required this.tracker,
    required this.epoch,
    required this.child,
  });

  final String photoId;
  final _PhotoFlipTracker tracker;
  final int epoch;
  final Widget child;

  @override
  State<_FlipPhotoTile> createState() => _FlipPhotoTileState();
}

class _FlipPhotoTileState extends State<_FlipPhotoTile>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Offset _flipDelta = Offset.zero;
  Offset _currentOffset = Offset.zero;
  int _handledEpoch = 0;

  @override
  void initState() {
    super.initState();
    _handledEpoch = widget.epoch;
    widget.tracker.register(widget.photoId, context);
  }

  /// 仅在实际触发拖拽重排 FLIP 时懒创建动画控制器，
  /// 常规浏览与高速滚动期间每张照片零 Ticker / AnimationController 分配。
  AnimationController _ensureController() {
    return _controller ??= AnimationController(
      vsync: this,
      duration: DesktopMotion.photoReorderFlip,
    )..addListener(_onTick);
  }

  @override
  void didUpdateWidget(_FlipPhotoTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tracker != widget.tracker ||
        oldWidget.photoId != widget.photoId) {
      oldWidget.tracker.unregister(oldWidget.photoId, context);
      widget.tracker.register(widget.photoId, context);
    }
    if (oldWidget.photoId != widget.photoId) {
      oldWidget.tracker.activeVisualOffsets.remove(oldWidget.photoId);
      _flipDelta = Offset.zero;
      _currentOffset = Offset.zero;
      _controller?.stop();
      _handledEpoch = widget.epoch;
    }
  }

  void _onTick() {
    final controller = _controller;
    if (controller == null) return;
    final eased = DesktopMotion.photoReorderFlipCurve.transform(
      controller.value.clamp(0.0, 1.0),
    );
    final next = _flipDelta * (1.0 - eased);
    _currentOffset = next.distanceSquared < 0.04 ? Offset.zero : next;
    if (_currentOffset == Offset.zero) {
      widget.tracker.activeVisualOffsets.remove(widget.photoId);
    } else {
      widget.tracker.activeVisualOffsets[widget.photoId] = _currentOffset;
    }
    final renderObject = context.findRenderObject();
    if (renderObject is _RenderFlipPhotoTile) {
      renderObject.paintOffset = _currentOffset;
    }
  }

  Offset _consumePendingFlip(Offset newCompensatedPosition) {
    if (widget.epoch == _handledEpoch) {
      return _currentOffset;
    }
    _handledEpoch = widget.epoch;
    if (widget.photoId == widget.tracker.skipPhotoId) {
      _flipDelta = Offset.zero;
      _currentOffset = Offset.zero;
      widget.tracker.activeVisualOffsets.remove(widget.photoId);
      return Offset.zero;
    }
    final oldPos = widget.tracker.previousPositions[widget.photoId];
    if (oldPos == null) {
      return _currentOffset;
    }
    final delta = oldPos - newCompensatedPosition;
    if (delta.distance <= 1.0) {
      return _currentOffset;
    }
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduced) {
      _flipDelta = Offset.zero;
      _currentOffset = Offset.zero;
      widget.tracker.activeVisualOffsets.remove(widget.photoId);
      return Offset.zero;
    }
    _flipDelta = delta;
    _currentOffset = delta;
    widget.tracker.activeVisualOffsets[widget.photoId] = delta;
    scheduleMicrotask(() {
      if (!mounted) return;
      final controller = _ensureController();
      controller.duration = DesktopMotion.of(
        context,
        DesktopMotion.photoReorderFlip,
      );
      controller.forward(from: 0.0);
    });
    return delta;
  }

  @override
  void dispose() {
    widget.tracker.unregister(widget.photoId, context);
    widget.tracker.activeVisualOffsets.remove(widget.photoId);
    _controller
      ?..removeListener(_onTick)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _FlipPhotoRenderWidget(
      epoch: widget.epoch,
      scrollOffsetOf: widget.tracker.scrollOffsetOf,
      onResolveFlip: _consumePendingFlip,
      initialOffset: _currentOffset,
      child: widget.child,
    );
  }
}

class _FlipPhotoRenderWidget extends SingleChildRenderObjectWidget {
  const _FlipPhotoRenderWidget({
    required this.epoch,
    required this.scrollOffsetOf,
    required this.onResolveFlip,
    required this.initialOffset,
    super.child,
  });

  final int epoch;
  final double Function() scrollOffsetOf;
  final Offset Function(Offset compensatedPosition) onResolveFlip;
  final Offset initialOffset;

  @override
  _RenderFlipPhotoTile createRenderObject(BuildContext context) {
    return _RenderFlipPhotoTile(
      epoch: epoch,
      scrollOffsetOf: scrollOffsetOf,
      onResolveFlip: onResolveFlip,
      paintOffset: initialOffset,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderFlipPhotoTile renderObject,
  ) {
    renderObject
      ..scrollOffsetOf = scrollOffsetOf
      ..onResolveFlip = onResolveFlip
      ..epoch = epoch;
  }
}

class _RenderFlipPhotoTile extends RenderProxyBox {
  _RenderFlipPhotoTile({
    required int epoch,
    required this.scrollOffsetOf,
    required this.onResolveFlip,
    required Offset paintOffset,
  }) : _epoch = epoch,
       _paintOffset = paintOffset;

  double Function() scrollOffsetOf;
  Offset Function(Offset compensatedPosition) onResolveFlip;

  int _epoch;
  bool _pendingResolve = false;
  Offset _paintOffset;

  set epoch(int value) {
    if (_epoch == value) return;
    _epoch = value;
    _pendingResolve = true;
    markNeedsPaint();
  }

  set paintOffset(Offset value) {
    if (_paintOffset == value) return;
    _paintOffset = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_pendingResolve) {
      _pendingResolve = false;
      final globalTopLeft = localToGlobal(Offset.zero);
      final compensated = Offset(
        globalTopLeft.dx,
        globalTopLeft.dy + scrollOffsetOf(),
      );
      _paintOffset = onResolveFlip(compensated);
    }
    if (_paintOffset == Offset.zero) {
      super.paint(context, offset);
      return;
    }
    context.pushTransform(
      needsCompositing,
      offset,
      Matrix4.translationValues(_paintOffset.dx, _paintOffset.dy, 0),
      super.paint,
    );
  }
}

class _PhotoDragFeedback extends StatelessWidget {
  const _PhotoDragFeedback({
    required this.photos,
    required this.fanOffsets,
    required this.width,
    required this.height,
    this.dropping = false,
  });

  final List<PhotoItem> photos;
  final List<_PhotoFlyOffset> fanOffsets;
  final double width;
  final double height;
  final bool dropping;

  @override
  Widget build(BuildContext context) {
    final stack = photos.length > 1;
    final visibleCards = photos.length.clamp(1, 9).toInt();
    final skin = DesktopSkin.of(context);
    return Material(
      color: Colors.transparent,
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (var index = visibleCards - 1; index >= 0; index--)
              _PhotoFanCard(
                key: ValueKey<String>('fan-card-${photos[index].id}'),
                photo: photos[index],
                source:
                    index < fanOffsets.length
                        ? fanOffsets[index]
                        : const _PhotoFlyOffset(),
                index: index,
                stack: stack,
                dropping: dropping,
              ),
            if (stack)
              Positioned(
                top: -10,
                right: -10,
                child: AnimatedOpacity(
                  opacity: dropping ? 0 : 1,
                  duration: DesktopMotion.photoReorderFastFade,
                  alwaysIncludeSemantics: true,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 28),
                    height: 28,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: skin.accent,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: Colors.white, width: 2.5),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.55),
                          offset: const Offset(0, 6),
                          blurRadius: 16,
                          spreadRadius: -4,
                        ),
                      ],
                    ),
                    child: Text(
                      '${photos.length}',
                      style: DesktopType.caption(skin.accentInk),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 幽灵扇形卡片：使用稳定 `ValueKey('fan-card-${id}')` + 显式控制器，
/// 松手收束时在 `didUpdateWidget` 平滑插值，绝不重建封面图。
class _PhotoFanCard extends StatefulWidget {
  const _PhotoFanCard({
    super.key,
    required this.photo,
    required this.source,
    required this.index,
    required this.stack,
    required this.dropping,
  });

  final PhotoItem photo;
  final _PhotoFlyOffset source;
  final int index;
  final bool stack;
  final bool dropping;

  @override
  State<_PhotoFanCard> createState() => _PhotoFanCardState();
}

class _PhotoFanCardState extends State<_PhotoFanCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _isDropPhase = false;

  Offset _fromOffset = Offset.zero;
  double _fromAngle = 0.0;
  double _fromScaleX = 1.0;
  double _fromScaleY = 1.0;
  double _fromOpacity = 1.0;

  Offset get _fanOffset => switch (widget.index) {
    1 => const Offset(-9, 7),
    2 => const Offset(10, 10),
    _ => Offset.zero,
  };

  double get _fanAngle => switch (widget.index) {
    1 => -0.10472,
    2 => 0.08727,
    _ => 0.0,
  };

  bool get _hidden => widget.stack && widget.index >= 3;

  double get _fanScale =>
      widget.stack && widget.index == 0 ? 1.04 : (widget.stack ? 1.0 : 1.05);

  @override
  void initState() {
    super.initState();
    _isDropPhase = widget.dropping;
    _controller = AnimationController(
      vsync: this,
      duration: _phaseDuration(dropping: _isDropPhase),
    );
    if (_isDropPhase) {
      _fromOffset = _hidden ? Offset.zero : _fanOffset;
      _fromAngle = _fanAngle;
      _fromScaleX = _fanScale;
      _fromScaleY = _fanScale;
      _fromOpacity = _hidden ? 0.0 : 1.0;
    }
    _controller.forward(from: 0.0);
  }

  Duration _phaseDuration({required bool dropping}) {
    if (dropping) {
      return widget.stack
          ? DesktopMotion.photoReorderDrop
          : DesktopMotion.photoReorderSettle;
    }
    return DesktopMotion.photoReorderFan +
        (DesktopMotion.photoReorderFanStagger * widget.index);
  }

  ({Offset offset, double angle, double scaleX, double scaleY, double opacity})
  _evaluatePose(double rawValue) {
    final progress = DesktopMotion.ease.transform(rawValue.clamp(0.0, 1.0));
    if (_isDropPhase) {
      return (
        offset: Offset.lerp(_fromOffset, Offset.zero, progress)!,
        angle: _mix(_fromAngle, 0.0, progress),
        scaleX: _mix(_fromScaleX, 1.0, progress),
        scaleY: _mix(_fromScaleY, 1.0, progress),
        opacity: _mix(_fromOpacity, _hidden ? 0.0 : 1.0, progress),
      );
    }
    final startOffset = Offset(widget.source.dx, widget.source.dy);
    final targetOffset = _hidden ? Offset.zero : _fanOffset;
    return (
      offset: Offset.lerp(startOffset, targetOffset, progress)!,
      angle: _fanAngle * progress,
      scaleX: _mix(widget.source.sx, _fanScale, progress),
      scaleY: _mix(widget.source.sy, _fanScale, progress),
      opacity: _hidden ? (1.0 - progress).clamp(0.0, 1.0) : 1.0,
    );
  }

  @override
  void didUpdateWidget(covariant _PhotoFanCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.dropping && widget.dropping) {
      final snapshot = _evaluatePose(_controller.value);
      _fromOffset = snapshot.offset;
      _fromAngle = snapshot.angle;
      _fromScaleX = snapshot.scaleX;
      _fromScaleY = snapshot.scaleY;
      _fromOpacity = snapshot.opacity;
      _isDropPhase = true;
      _controller.duration = _phaseDuration(dropping: true);
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final coverChild = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.6),
            offset: const Offset(0, 16),
            blurRadius: 34,
            spreadRadius: -10,
          ),
          BoxShadow(
            color: Colors.white.withValues(alpha: 0.4),
            blurRadius: 0,
            spreadRadius: 1.5,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox.expand(
          child: DesktopCover(
            url: widget.photo.coverUrl,
            kind: DesktopCoverKind.network,
            fit: BoxFit.cover,
            fallbackIcon: DesktopIcons.image,
            cacheKey: 'desktop-photo-${widget.photo.id}',
          ),
        ),
      ),
    );

    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _controller,
          child: coverChild,
          builder: (context, child) {
            final pose = _evaluatePose(_controller.value);
            return Opacity(
              opacity: pose.opacity,
              alwaysIncludeSemantics: true,
              child: Transform.translate(
                offset: pose.offset,
                child: Transform.rotate(
                  angle: pose.angle,
                  child: Transform.scale(
                    scaleX: pose.scaleX,
                    scaleY: pose.scaleY,
                    child: child,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  double _mix(double from, double to, double progress) =>
      from + (to - from) * progress;
}
