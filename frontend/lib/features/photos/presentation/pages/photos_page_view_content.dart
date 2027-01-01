part of 'photos_page.dart';

/// Frame 视图内容分发：网格、时间线、地点、标签、影集与回收站。
///
/// 地点与回收站的完整交互在后续批次实现；标签视图已接入实时查询。
class _FrameViewContent extends ConsumerWidget {
  const _FrameViewContent({
    required this.state,
    required this.compact,
    required this.onOpenPhoto,
    required this.onOpenAlbum,
    required this.onDeleteAlbum,
    required this.onCreateAlbum,
    this.onToggleFavorite,
    required this.onRestoreFromTrash,
    required this.onDeleteForeverFromTrash,
    required this.onEmptyTrash,
    this.hostedGridColumns = 3,
    this.onCycleGridDensity,
    this.initialLocationKey,
  });

  final PhotoCenterState state;
  final bool compact;
  final ValueChanged<PhotoItem> onOpenPhoto;
  final ValueChanged<PhotoAlbum> onOpenAlbum;
  final ValueChanged<PhotoAlbum> onDeleteAlbum;
  final VoidCallback onCreateAlbum;

  /// null 时收藏入口整体隐藏（无 activity:write 的角色）。
  final ValueChanged<PhotoItem>? onToggleFavorite;
  final ValueChanged<PhotoItem> onRestoreFromTrash;
  final ValueChanged<PhotoItem> onDeleteForeverFromTrash;
  final VoidCallback onEmptyTrash;
  final int hostedGridColumns;
  final VoidCallback? onCycleGridDensity;
  final String? initialLocationKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final content = AnimatedSwitcher(
      duration:
          MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 200),
      // 视图切换会整棵替换内容，退场子树排除语义。
      layoutBuilder: excludeExitingSemanticsStack,
      transitionBuilder: semanticsSafeFadeTransition,
      child: switch (state.frameView) {
        FrameView.grid || FrameView.favorites => _buildGrid(context, ref),
        FrameView.timeline => _compactRefreshable(
          ref,
          () => ref
              .read(photoCenterControllerProvider.notifier)
              .loadTimeline(force: true),
          MobileShellScope.isHosted(context)
              ? _HostedTimelineBody(
                key: const ValueKey('frame-timeline'),
                state: state,
              )
              : PhotoTimelineView(
                key: const ValueKey('frame-timeline'),
                onOpenPhoto: (photo) {
                  // 时间线的浏览/幻灯片范围限定为点击照片所在月份，
                  // 与 period 页口径一致（sourceKey = 年-月）。
                  final timeline = state.timeline;
                  if (timeline != null) {
                    final month = _findTimelineMonthOf(timeline, photo.id);
                    if (month != null) {
                      ref
                          .read(photoBrowseScopeProvider.notifier)
                          .set(
                            month.$2.previewPhotos,
                            PhotoBrowseSource.timeline,
                            sourceKey: '${month.$1}-${month.$2.month}',
                          );
                    }
                  }
                  onOpenPhoto(photo);
                },
                state: state,
              ),
        ),
        FrameView.locations => _compactRefreshable(
          ref,
          () => ref.read(photoCenterControllerProvider.notifier).refresh(),
          FrameLocationsView(
            key: const ValueKey('frame-locations'),
            initialLocationKey: initialLocationKey,
            onOpenPhoto: onOpenPhoto,
            onToggleFavorite: onToggleFavorite,
          ),
        ),
        FrameView.tags => _compactRefreshable(
          ref,
          () => ref.read(photoCenterControllerProvider.notifier).refresh(),
          FrameTagsView(
            key: const ValueKey('frame-tags'),
            onOpenPhoto: onOpenPhoto,
            onToggleFavorite: onToggleFavorite,
          ),
        ),
        FrameView.albums => _compactRefreshable(
          ref,
          () => ref.read(photoCenterControllerProvider.notifier).refresh(),
          FrameAlbumsView(
            key: const ValueKey('frame-albums'),
            albums: state.albums,
            onOpenAlbum: onOpenAlbum,
            onDeleteAlbum: onDeleteAlbum,
            onCreateAlbum: onCreateAlbum,
            hasMore: state.albumsHasMore,
            isLoadingMore: state.isLoadingMoreAlbums,
            onLoadMore:
                () =>
                    ref
                        .read(photoCenterControllerProvider.notifier)
                        .loadMoreAlbums(),
          ),
        ),
        FrameView.trash => FrameTrashView(
          key: const ValueKey('frame-trash'),
          photos: state.trashPhotos,
          totalCount: state.trashTotalElements,
          isLoading: state.isLoadingTrash,
          errorMessage: state.trashPageError,
          onRestore: onRestoreFromTrash,
          onDeleteForever: onDeleteForeverFromTrash,
          onEmptyTrash: onEmptyTrash,
          hasMore: state.hasMoreTrash,
          isLoadingMore: state.isLoadingMoreTrash,
          onLoadMore:
              () =>
                  ref
                      .read(photoCenterControllerProvider.notifier)
                      .loadMoreTrash(),
        ),
      },
    );
    final pageError = switch (state.frameView) {
      FrameView.grid =>
        state.tab == PhotoTab.favorites
            ? state.favoritePageError
            : state.photoPageError,
      FrameView.favorites => state.favoritePageError,
      FrameView.timeline => state.timelinePageError,
      _ => null,
    };
    if (pageError == null) return content;
    final l10n = AppLocalizations.of(context);
    return Stack(
      fit: StackFit.passthrough,
      children: [
        content,
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: MaterialBanner(
            content: Text(pageError),
            actions: [
              TextButton(
                onPressed: () {
                  final notifier = ref.read(
                    photoCenterControllerProvider.notifier,
                  );
                  switch (state.frameView) {
                    case FrameView.grid || FrameView.favorites:
                      unawaited(notifier.retryVisiblePage());
                    case FrameView.timeline:
                      unawaited(notifier.retryTimeline());
                    default:
                      break;
                  }
                },
                child: Text(l10n.coreRetry),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// 紧凑档为视图包下拉刷新；宽屏沿用原布局。
  Widget _compactRefreshable(
    WidgetRef ref,
    Future<void> Function() onRefresh,
    Widget child,
  ) {
    if (!compact) {
      return child;
    }
    return Builder(
      builder: (context) {
        return RefreshIndicator(
          displacement: 48,
          strokeWidth: 2.5,
          color: context.frameColors.accent,
          onRefresh: onRefresh,
          child: child,
        );
      },
    );
  }

  /// 托管 All photos / Favorites 主体：工具行 + 按日分组 1:1 方形网格。
  Widget _hostedLibraryBody(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n, {
    required bool isFavorites,
  }) {
    final photos = state.visiblePhotos;
    final notifier = ref.read(photoCenterControllerProvider.notifier);
    final totalCount =
        isFavorites ? state.favoriteTotalElements : state.photoTotalElements;
    final allVisibleSelected =
        photos.isNotEmpty &&
        photos.every((p) => state.selectedPhotoIds.contains(p.id));
    // 原型 Favorites 收藏页签默认不显示计数/密度工具栏，仅在多选态显示选择控制条。
    final showToolbar =
        state.isSelectionMode ||
        (!isFavorites && (photos.isNotEmpty || totalCount > 0));
    final size = MediaQuery.sizeOf(context);
    final isTablet = ResponsiveBreakpoints.isTabletViewport(size);
    final grid = _HostedDayPhotoGrid(
      key: ValueKey(
        isFavorites ? 'frame-grid-hosted-fav' : 'frame-grid-hosted',
      ),
      photos: photos,
      crossAxisCount: hostedGridColumns,
      isFavorites: isFavorites,
      onOpenPhoto: (photo) {
        ref
            .read(photoBrowseScopeProvider.notifier)
            .set(
              photos,
              isFavorites
                  ? PhotoBrowseSource.favorites
                  : PhotoBrowseSource.library,
            );
        onOpenPhoto(photo);
      },
      emptyMessage: isFavorites ? l10n.photosNoFavorites : l10n.photosNoPhotos,
      emptySubtitle:
          isFavorites ? l10n.photosNoFavoritesHint : l10n.photosNoPhotosHint,
    );
    // 平板 v2 顶栏副题已展示照片总数，网格密度与选择入口已并入可滚走的分页栏右侧、
    // 多选操作移入顶栏动作位，此处不再在网格顶部固钉重复计数条与悬浮双钮。
    if (MobileShellScope.isTabletEmbedded(context)) {
      return grid;
    }
    final horizontalPad =
        isTablet ? TabletV2Tokens.gutterFor(size.width) : 20.0;
    final tb = isTablet ? TabletV2Tokens.of(context) : null;
    return Column(
      children: [
        if (showToolbar)
          Padding(
            padding: EdgeInsets.fromLTRB(horizontalPad, 8, horizontalPad, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    state.isSelectionMode
                        ? l10n.photosSelectedCount(
                          state.selectedPhotoIds.length,
                        )
                        : l10n.photosHostedToolbarCount(totalCount),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppTypography.labelMicro,
                      color: tb?.canvasMuted ?? context.env.inkMuted,
                      shadows: tb?.canvasShadows,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  flex: 2,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (!state.isSelectionMode &&
                              onCycleGridDensity != null) ...[
                            _ToolbarPillButton(
                              icon: Icons.grid_view_rounded,
                              label: '$hostedGridColumns',
                              onPressed: onCycleGridDensity!,
                            ),
                            const SizedBox(width: 7),
                          ],
                          if (state.isSelectionMode) ...[
                            if (state.selectedPhotoIds.isNotEmpty) ...[
                              Tooltip(
                                message: l10n.photosTag,
                                child: _ToolbarPillButton(
                                  icon: Icons.label_outline,
                                  label: l10n.photosTag,
                                  onPressed:
                                      () => unawaited(
                                        _openPhotoBatchTagDialog(context, ref),
                                      ),
                                ),
                              ),
                              const SizedBox(width: 7),
                            ],
                            _ToolbarPillButton(
                              icon:
                                  allVisibleSelected
                                      ? Icons.deselect_rounded
                                      : Icons.check_rounded,
                              label:
                                  allVisibleSelected
                                      ? l10n.photosDeselectAll
                                      : l10n.photosSelectAll,
                              onPressed:
                                  () => notifier.toggleSelectAllVisible(),
                            ),
                            const SizedBox(width: 7),
                          ],
                          _ToolbarPillButton(
                            label:
                                state.isSelectionMode
                                    ? l10n.photosDone
                                    : l10n.photosSelectPhotos,
                            active: state.isSelectionMode,
                            onPressed: () => notifier.toggleSelectionMode(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        Expanded(child: grid),
      ],
    );
  }

  Widget _buildGrid(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final isFavorites = state.tab == PhotoTab.favorites;
    if (state.visiblePhotos.isEmpty && state.errorMessage != null) {
      return AppErrorView(
        message: state.errorMessage!,
        onRetry:
            () => ref.read(photoCenterControllerProvider.notifier).refresh(),
      );
    }
    if (compact &&
        MobileShellScope.isHosted(context) &&
        (state.frameView == FrameView.grid ||
            state.frameView == FrameView.favorites)) {
      return _hostedLibraryBody(
        context,
        ref,
        l10n,
        isFavorites: isFavorites || state.frameView == FrameView.favorites,
      );
    }
    final grid = FrameMasonryGrid(
      key: ValueKey(isFavorites ? 'frame-grid-favorites' : 'frame-grid-all'),
      photos: state.visiblePhotos,
      crossAxisCountOverride:
          MobileShellScope.isHosted(context) ? hostedGridColumns : null,
      onOpenPhoto: (photo) {
        // 记录浏览范围：详情页的上一张/下一张与幻灯片以该序列为准。
        ref
            .read(photoBrowseScopeProvider.notifier)
            .set(
              state.visiblePhotos,
              isFavorites
                  ? PhotoBrowseSource.favorites
                  : PhotoBrowseSource.library,
            );
        onOpenPhoto(photo);
      },
      onToggleFavorite: onToggleFavorite,
      emptyMessage: isFavorites ? l10n.photosNoFavorites : l10n.photosNoPhotos,
      emptySubtitle:
          isFavorites ? l10n.photosNoFavoritesHint : l10n.photosNoPhotosHint,
    );
    if (!compact) {
      return grid;
    }
    return RefreshIndicator(
      displacement: 48,
      strokeWidth: 2.5,
      color: context.frameColors.accent,
      onRefresh:
          () => ref.read(photoCenterControllerProvider.notifier).refresh(),
      child: grid,
    );
  }
}

/// 在时间线中定位照片所属的 (年, 月分组)；跨月唯一，找不到返回 null。
(int, PhotoMonthGroup)? _findTimelineMonthOf(
  PhotoTimeline timeline,
  String photoId,
) {
  for (final year in timeline.years) {
    for (final month in year.months) {
      if (month.previewPhotos.any((item) => item.id == photoId)) {
        return (year.year, month);
      }
    }
  }
  return null;
}

/// 工具行胶囊钮（原型 `.mph-bar button`：r12 · 高 38 · 白 7% 底 · 白 9% 描边 ·
/// 图标 15 + 11px 文字；激活态是酸绿实底 + 深字加粗）。
class _ToolbarPillButton extends StatelessWidget {
  const _ToolbarPillButton({
    this.icon,
    required this.label,
    required this.onPressed,
    this.active = false,
  });

  final IconData? icon;
  final String label;
  final VoidCallback onPressed;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    final tb = isTablet ? TabletV2Tokens.of(context) : null;
    final noBlur =
        tb == null || tb.isSolid || LowPerfScope.disablesBlur(context);
    if (tb != null) {
      final surface = tb.controlSurface(context);
      final fg = active ? surface.chipActiveInk : surface.chipIdleInk;
      final bg = active ? surface.chipActiveFill : surface.chipIdleFill;
      final border = active ? surface.chipActiveBorder : surface.chipIdleBorder;
      final pill = Container(
        constraints: const BoxConstraints(minHeight: 38),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 15, color: fg),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: AppTypography.labelSmall,
                fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                color: fg,
              ),
            ),
          ],
        ),
      );
      return MobilePressable(
        semanticLabel: label,
        onTap: onPressed,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child:
              !surface.useBlur || noBlur || active
                  ? pill
                  : MobileEnvBlur(
                    sigma: tb.blurSigma,
                    saturation: tb.blurSaturation,
                    child: pill,
                  ),
        ),
      );
    }
    // 对齐原型 photos.css:30：激活态工具按钮使用强调色实底 + 深字。
    final activeBg = env.accent;
    final activeFg = env.onAccentDeep;
    return Material(
      color: active ? activeBg : env.line07,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: active ? Colors.transparent : env.line09),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onPressed,
        child: Container(
          constraints: const BoxConstraints(minHeight: 38),
          padding: const EdgeInsets.symmetric(horizontal: 11),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 15, color: active ? activeFg : env.ink),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: AppTypography.labelSmall,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w400,
                  color: active ? activeFg : env.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 托管态时间线（样例 Timeline 档）：月份眉标 + 三列方形照片网格，
/// 瓦片点击进入该月范围的查看器。
class _HostedTimelineBody extends ConsumerWidget {
  const _HostedTimelineBody({required this.state, super.key});

  final PhotoCenterState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final timeline = state.timeline;
    if (timeline == null) {
      if (state.timelinePageError != null) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  state.timelinePageError!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.env.inkMuted),
                ),
                const SizedBox(height: 12),
                PhotoHostedPillButton(
                  icon: Icons.refresh_rounded,
                  label: l10n.coreRetry,
                  onTap:
                      () => unawaited(
                        ref
                            .read(photoCenterControllerProvider.notifier)
                            .loadTimeline(),
                      ),
                ),
              ],
            ),
          ),
        );
      }
      return Center(
        child: CircularProgressIndicator.adaptive(
          strokeWidth: 2,
          valueColor: AlwaysStoppedAnimation<Color>(context.env.inkMuted),
        ),
      );
    }
    final languageCode = Localizations.localeOf(context).languageCode;
    // 翻页会不断把新月份累加进同一份 timeline：整列 children 会把可视窗外的
    // 每月网格与网络图全部建出来，随年限无界增长。按月惰性构建，行内仍是上限预览。
    final monthRows = [
      for (final year in timeline.years)
        for (final month in year.months) (year: year.year, month: month),
    ];
    if (monthRows.isEmpty) {
      return Center(
        child: Text(
          l10n.photosNoPhotos,
          style: TextStyle(color: context.env.inkMuted),
        ),
      );
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification is ScrollUpdateNotification &&
            notification.metrics.pixels >=
                notification.metrics.maxScrollExtent - 320 &&
            state.hasMoreTimeline &&
            !state.isLoadingMoreTimeline) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!context.mounted) return;
            unawaited(
              ref
                  .read(photoCenterControllerProvider.notifier)
                  .loadMoreTimeline(),
            );
          });
        }
        return false;
      },
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
        itemCount: monthRows.length,
        itemBuilder: (context, index) {
          final row = monthRows[index];
          final year = row.year;
          final month = row.month;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 16, 0, 6),
                child: Text(
                  DateFormat.yMMMM(
                    languageCode,
                  ).format(DateTime(year, month.month)).toUpperCase(),
                  style: TextStyle(
                    fontSize: AppTypography.labelMicro,
                    height: 1.45,
                    letterSpacing: 1.5,
                    fontWeight: FontWeight.w700,
                    color: context.env.groupLabelInk,
                  ),
                ),
              ),
              SamplePhotoGrid(
                tiles: [
                  for (final photo in month.previewPhotos)
                    SamplePhotoTile(
                      // 多列网格只加载派生缩略图：原图回退会在移动端按全尺寸解码，
                      // 缩略图未就绪时先显示占位，等任务完成后的列表刷新。
                      imageUrl: photo.coverUrl,
                      onTapWithContext: (tileContext) {
                        PhotoTransitionRegistry.capture(
                          context: tileContext,
                          photoId: photo.id,
                          imageUrl: photo.coverUrl ?? '',
                          cacheKey: photo.coverCacheKey,
                          sourceRadius: 0,
                        );
                        ref
                            .read(photoBrowseScopeProvider.notifier)
                            .set(
                              month.previewPhotos,
                              PhotoBrowseSource.timeline,
                              sourceKey: '$year-${month.month}',
                            );
                        context.push('/photos/${photo.id}');
                      },
                    ),
                ],
              ),
              // 月份只下发预览，整月内容走 period 页；仅在确有剩余时给跳转。
              if (month.photoCount > month.previewPhotos.length)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: PhotoHostedPillButton(
                      icon: Icons.expand_more_rounded,
                      label: l10n.photosViewAllMonth(month.photoCount),
                      onTap:
                          () => unawaited(
                            context.push('/photos/period/$year/${month.month}'),
                          ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
