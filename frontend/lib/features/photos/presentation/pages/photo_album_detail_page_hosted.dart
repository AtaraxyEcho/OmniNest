part of 'photo_album_detail_page.dart';

/// 相册详情托管形态（样例 AlbumDetail）：photos-overlay 深玻璃表面 +
/// 玻璃横幅 + album-toolbar + album-grid 三列网格（首格保留加卡）。
extension _PhotoAlbumDetailHostedBuild on _AlbumDetailBodyState {
  Widget buildHostedAlbumDetail(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final album = widget.album;
    final photos = _photos;
    final selectionMode = _selectionMode;
    final allSelected =
        photos.isNotEmpty && _selectedPhotoIds.length == photos.length;
    void closeSelection() {
      if (selectionMode) {
        _clearSelection();
      } else {
        context.popOrGo('/photos');
      }
    }

    final isTabletViewport = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    return PopScope(
      canPop: !selectionMode,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && selectionMode) {
          _clearSelection();
        }
      },
      child: MobilePageSurface(
        backdropOpacity: 0.92,
        child: MobileOverlayScaffold(
          // 平板横幅已以 36px 衬线展示相册名，顶栏改显示「相册」避免零偏移下双标题重复。
          title:
              !selectionMode && isTabletViewport
                  ? l10n.photosAlbums
                  : album.name,
          subtitle:
              selectionMode
                  ? l10n.photosSelectedCount(_selectedPhotoIds.length)
                  : l10n.photosAlbumPhotoCountLabel(album.photoCount),
          backTooltip: l10n.photosBack,
          onBack: closeSelection,
          actions:
              selectionMode
                  ? [
                    MobileGlassIconButton(
                      tooltip:
                          allSelected
                              ? l10n.photosDeselectAll
                              : l10n.photosSelectAll,
                      icon:
                          allSelected
                              ? Icons.deselect_rounded
                              : Icons.select_all_rounded,
                      onPressed: _toggleSelectAll,
                    ),
                    MobileGlassIconButton(
                      tooltip: l10n.photosRemoveFromAlbum,
                      icon:
                          _removingFromAlbum
                              ? Icons.hourglass_top_rounded
                              : Icons.delete_outline_rounded,
                      onPressed:
                          _removingFromAlbum
                              ? () {}
                              : () => unawaited(_removeSelectedFromAlbum()),
                    ),
                  ]
                  : [
                    MobileGlassIconButton(
                      tooltip: l10n.photosAddPhotos,
                      vector: OmniIcons.plus,
                      onPressed: () => unawaited(_openAlbumPhotoPicker()),
                    ),
                    if (photos.isNotEmpty)
                      MobileGlassIconButton(
                        tooltip: l10n.photosSelectPhotos,
                        vector: OmniIcons.check,
                        onPressed: () => _startPhotoSelection(photos.first),
                      ),
                  ],
          bodyBuilder: (context, topInset) {
            final isTablet = ResponsiveBreakpoints.isTabletViewport(
              MediaQuery.sizeOf(context),
            );
            final tabletHero =
                !selectionMode && isTablet
                    ? _buildTabletAlbumHero(context, l10n, album, photos)
                    : null;
            return Column(
              children: [
                SizedBox(height: topInset),
                if (!selectionMode && !isTablet)
                  PhotoHostedToolbarRow(
                    label: _hostedMetaText(context, l10n),
                    actions: [
                      PhotoHostedPillButton(
                        icon:
                            _compactDensity
                                ? Icons.grid_view_rounded
                                : Icons.view_module_rounded,
                        label: l10n.desktopCompactDensity,
                        onTap: _toggleDensity,
                      ),
                      if (photos.isNotEmpty)
                        PhotoHostedPillButton(
                          icon: Icons.slideshow_outlined,
                          label: l10n.photosSlideshow,
                          onTap: _startSlideshow,
                        ),
                      PhotoHostedPillButton(
                        icon: Icons.share_outlined,
                        label: l10n.photosShareAlbum,
                        onTap:
                            () => unawaited(
                              _showShareDialog(context, ref, album.id),
                            ),
                      ),
                      PhotoHostedPillButton(
                        icon: Icons.delete_outline_rounded,
                        label: l10n.photosDelete,
                        onTap: () => unawaited(_confirmDelete(context, ref)),
                      ),
                    ],
                  ),
                Expanded(
                  child:
                      photos.isEmpty
                          ? Column(
                            children: [
                              if (tabletHero != null) tabletHero,
                              Expanded(child: _hostedEmptyState(context, l10n)),
                            ],
                          )
                          : _hostedPhotoGrid(
                            context,
                            l10n,
                            header: tabletHero,
                          ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// 平板 v2 相册电影感横幅（对齐 `tablet-v2.css:3497-3597` `.tb-album-hero`，224px 高）。
  Widget _buildTabletAlbumHero(
    BuildContext context,
    AppLocalizations l10n,
    PhotoAlbum album,
    List<PhotoItem> photos,
  ) {
    final width = MediaQuery.sizeOf(context).width;
    final horizPad = (width * 0.04).clamp(28.0, 52.0);
    final tokens = TabletV2Tokens.of(context);
    final cover = photos.firstOrNull;
    final coverUrl = album.coverUrl ?? cover?.coverUrl ?? cover?.sourceUrl;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: Padding(
          padding: EdgeInsets.fromLTRB(horizPad, 12, horizPad, 18),
          child: Container(
            height: 224,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: TabletV2Tokens.stageChipBorder),
              boxShadow: tokens.panelShadows,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (coverUrl != null && coverUrl.isNotEmpty)
                    PhotoThumbImage(
                      imageUrl: coverUrl,
                      cacheKey:
                          cover?.coverCacheKey ?? 'album-hero:${album.id}',
                      fit: BoxFit.cover,
                    )
                  else
                    const ColoredBox(color: TabletV2Tokens.watchStillBg),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        stops: [0.0, 0.55, 1.0],
                        colors: [
                          TabletV2Tokens.albumHeroScrimLeft,
                          TabletV2Tokens.albumHeroScrimMid,
                          TabletV2Tokens.albumHeroScrimRight,
                        ],
                      ),
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.0, 1.0],
                        colors: [
                          TabletV2Tokens.watchStillScrimTop,
                          TabletV2Tokens.watchStillScrimBottom,
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 28,
                    right: 28,
                    bottom: 24,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${l10n.photosAlbums.toUpperCase()} · ${l10n.photosAlbumPhotoCountLabel(album.photoCount).toUpperCase()}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: TabletV2Tokens.watchStillEyebrow,
                                  fontSize: AppTypography.labelMicro,
                                  letterSpacing: 1.4,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                album.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: AppTypography.serifFamily,
                                  fontFamilyFallback:
                                      AppTypography.serifFamilyFallback,
                                  fontSize: AppTypography.displaySmall,
                                  height: 1.0,
                                  color: TabletV2Tokens.photoWindowInk,
                                ),
                              ),
                              if (album.description.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  album.description,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: TabletV2Tokens.watchStillSubtitle,
                                    fontSize:
                                        AppTypography.pageScrollHeadSubtitle,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          children: [
                            if (photos.isNotEmpty)
                              FilledButton.icon(
                                onPressed: _startSlideshow,
                                icon: OmniIcon(
                                  icon: OmniIcons.play,
                                  size: 14,
                                  color: tokens.btnAccentInk,
                                  filled: true,
                                ),
                                label: Text(
                                  l10n.photosSlideshow,
                                  style: TextStyle(
                                    fontSize: AppTypography.bodyMedium,
                                    fontWeight: FontWeight.w700,
                                    color: tokens.btnAccentInk,
                                  ),
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: tokens.btnAccent,
                                  foregroundColor: tokens.btnAccentInk,
                                  minimumSize: const Size(0, 40),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                  ),
                                  shape: const StadiumBorder(),
                                ),
                              ),
                            OutlinedButton.icon(
                              onPressed:
                                  () => unawaited(
                                    _showShareDialog(context, ref, album.id),
                                  ),
                              icon: const Icon(
                                Icons.link_rounded,
                                size: 15,
                                color: TabletV2Tokens.photoWindowInk,
                              ),
                              label: Text(
                                l10n.photosShareAlbum,
                                style: const TextStyle(
                                  fontSize: AppTypography.bodyMedium,
                                  fontWeight: FontWeight.w600,
                                  color: TabletV2Tokens.photoWindowInk,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                backgroundColor: TabletV2Tokens.stageGlassBtnBg,
                                foregroundColor: TabletV2Tokens.photoWindowInk,
                                side: const BorderSide(
                                  color: TabletV2Tokens.stageChipBorder,
                                ),
                                minimumSize: const Size(0, 40),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                ),
                                shape: const StadiumBorder(),
                              ),
                            ),
                            Tooltip(
                              message: l10n.desktopCompactDensity,
                              child: OutlinedButton(
                                onPressed: _toggleDensity,
                                style: OutlinedButton.styleFrom(
                                  backgroundColor:
                                      TabletV2Tokens.stageGlassBtnBg,
                                  foregroundColor:
                                      TabletV2Tokens.photoWindowInk,
                                  side: const BorderSide(
                                    color: TabletV2Tokens.stageChipBorder,
                                  ),
                                  minimumSize: const Size(40, 40),
                                  padding: EdgeInsets.zero,
                                  shape: const CircleBorder(),
                                ),
                                child: Icon(
                                  _compactDensity
                                      ? Icons.grid_view_rounded
                                      : Icons.view_module_rounded,
                                  size: 17,
                                  color: TabletV2Tokens.photoWindowInk,
                                ),
                              ),
                            ),
                            Tooltip(
                              message: l10n.photosDelete,
                              child: OutlinedButton(
                                onPressed:
                                    () => unawaited(
                                      _confirmDelete(context, ref),
                                    ),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor:
                                      TabletV2Tokens.stageGlassBtnBg,
                                  foregroundColor:
                                      TabletV2Tokens.photoWindowInk,
                                  side: const BorderSide(
                                    color: TabletV2Tokens.stageChipBorder,
                                  ),
                                  minimumSize: const Size(40, 40),
                                  padding: EdgeInsets.zero,
                                  shape: const CircleBorder(),
                                ),
                                child: const OmniIcon(
                                  icon: OmniIcons.trash,
                                  size: 16,
                                  color: TabletV2Tokens.photoWindowInk,
                                ),
                              ),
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
      ),
    );
  }

  /// 工具行说明：相册描述优先，缺省回落到最近更新时间，两者皆无时
  /// 显示照片数（与横幅副题同源，不额外造文案）。
  String _hostedMetaText(BuildContext context, AppLocalizations l10n) {
    final album = widget.album;
    if (album.description.isNotEmpty) {
      return album.description;
    }
    final date = album.updatedAt ?? album.createdAt;
    if (date == null) {
      return l10n.photosAlbumPhotoCountLabel(album.photoCount);
    }
    return DateFormat.yMMMMd(
      Localizations.localeOf(context).toString(),
    ).format(date);
  }

  /// 空相册：样例 .empty-action 形态（EnvEmptyState），主按钮直连选择页。
  Widget _hostedEmptyState(BuildContext context, AppLocalizations l10n) {
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        EnvEmptyState(
          icon: OmniIcons.image,
          title: l10n.photosAlbumEmpty,
          message: l10n.photosAlbumEmptyHint,
          actionLabel: l10n.photosAddPhotos,
          onAction: () => unawaited(_openAlbumPhotoPicker()),
        ),
      ],
    );
  }

  /// 三列网格：首格加卡，末格按分页状态给加载指示或重试钮。
  Widget _hostedPhotoGrid(
    BuildContext context,
    AppLocalizations l10n, {
    Widget? header,
  }) {
    final photos = _photos;
    final hasFooter = _isLoadingMore || _loadMoreError != null;
    final leadingCount = _selectionMode ? 0 : 1;
    return NotificationListener<ScrollNotification>(
      onNotification: _handleGridScrollNotification,
      child: PhotoHostedPhotoGrid(
        header: header,
        crossAxisCount: () {
          final w = MediaQuery.sizeOf(context).width;
          if (w >= 1000) return _compactDensity ? 7 : 6;
          if (w >= 700) return _compactDensity ? 6 : 5;
          return _compactDensity ? 4 : 3;
        }(),
        itemCount: photos.length + leadingCount + (hasFooter ? 1 : 0),
        itemBuilder: (context, index) {
          if (leadingCount == 1 && index == 0) {
            return PhotoHostedAddTile(
              label: l10n.photosAddPhotos,
              onTap: () => unawaited(_openAlbumPhotoPicker()),
            );
          }
          if (index >= photos.length + leadingCount) {
            return _hostedGridFooter(context, l10n);
          }
          final photo = photos[index - leadingCount];
          final selected = _selectedPhotoIds.contains(photo.id);
          return PhotoHostedSquareTile(
            key: ValueKey(photo.id),
            photo: photo,
            pickMode: _selectionMode,
            picked: selected,
            enableHero: !_selectionMode,
            onTap: () {
              if (_selectionMode) {
                _togglePhotoSelection(photo);
              } else {
                _openPhotoViewer(photo);
              }
            },
            onLongPress: () => _togglePhotoSelection(photo),
          );
        },
      ),
    );
  }

  Widget _hostedGridFooter(BuildContext context, AppLocalizations l10n) {
    if (_isLoadingMore) {
      return Center(
        child: SizedBox.square(
          dimension: 22,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: context.env.inkMuted,
          ),
        ),
      );
    }
    return Center(
      child: PhotoHostedPillButton(
        icon: Icons.refresh_rounded,
        label: l10n.coreRetry,
        minHeight: 35,
        radius: 10,
        iconSize: 15,
        onTap: () => unawaited(_loadMorePhotos()),
      ),
    );
  }
}

/// 托管态相册详情加载骨架：与主页托管加载同形（样例深底 + 占位块）。
class _HostedAlbumLoading extends StatelessWidget {
  const _HostedAlbumLoading();

  @override
  Widget build(BuildContext context) {
    return const MobilePageSurface(
      backdropOpacity: 0.92,
      // 整页首屏只留一处动画指示（此前两块占位各带一个转圈）。
      child: AppLoading(),
    );
  }
}

/// 托管态相册详情错误面：玻璃横幅 + 空态行动（样例 .empty-action）。
class _HostedAlbumError extends StatelessWidget {
  const _HostedAlbumError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MobilePageSurface(
      backdropOpacity: 0.92,
      child: Column(
        children: [
          MobileModuleHeader(
            title: l10n.photosAlbums,
            subtitle: l10n.photosOperationFailed,
            backTooltip: l10n.photosBack,
            onBack: () => context.popOrGo('/photos'),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                EnvEmptyState(
                  icon: OmniIcons.close,
                  title: l10n.photosOperationFailed,
                  message: message,
                  actionLabel: l10n.coreRetry,
                  onAction: onRetry,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 相册二次确认：托管态走底部玻璃面板，工位态保持 Frame 确认窗。
Future<bool> _confirmAlbumAction(
  BuildContext context, {
  required String title,
  required String body,
  required String confirmLabel,
  bool destructive = false,
}) {
  if (photosHostedForm(context)) {
    return showMobileConfirmSheet(
      context,
      title: title,
      message: body,
      confirmLabel: confirmLabel,
      destructive: destructive,
    );
  }
  return showFrameConfirmDialog(
    context,
    title: title,
    body: body,
    confirmLabel: confirmLabel,
    destructive: destructive,
  );
}
