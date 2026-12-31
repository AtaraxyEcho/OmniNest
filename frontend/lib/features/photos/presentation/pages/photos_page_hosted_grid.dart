part of 'photos_page.dart';

/// 托管照片页按日分组的 1:1 方形网格（对齐原型 `.mph-day` / `.mph-grid`）。
///
/// 支持密度切换（手机 3/4/2 列、平板 6/8/4 列）、单日全选圆圈、
/// 左下收藏心徽章、以及长按起手滑动连续选中。
class _HostedDayPhotoGrid extends ConsumerStatefulWidget {
  const _HostedDayPhotoGrid({
    super.key,
    required this.photos,
    required this.crossAxisCount,
    required this.onOpenPhoto,
    required this.emptyMessage,
    required this.emptySubtitle,
    required this.isFavorites,
  });

  final List<PhotoItem> photos;
  final int crossAxisCount;
  final ValueChanged<PhotoItem> onOpenPhoto;
  final String emptyMessage;
  final String emptySubtitle;
  final bool isFavorites;

  @override
  ConsumerState<_HostedDayPhotoGrid> createState() =>
      _HostedDayPhotoGridState();
}

class _HostedDayPhotoGridState extends ConsumerState<_HostedDayPhotoGrid> {
  final Map<String, GlobalKey> _tileKeys = <String, GlobalKey>{};
  bool _dragSelecting = false;
  bool _dragTargetSelected = true;
  int? _dragPointer;
  final Set<String> _dragVisitedIds = <String>{};
  bool _loadMoreScheduled = false;
  List<PhotoItem>? _cachedDaySourcePhotos;
  List<({DateTime day, List<PhotoItem> items})>? _cachedDayGroups;

  GlobalKey _keyFor(String id) =>
      _tileKeys.putIfAbsent(id, () => GlobalKey(debugLabel: 'mph-$id'));

  @override
  void didUpdateWidget(covariant _HostedDayPhotoGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.photos, widget.photos)) {
      // 随列表增删及时回收离开视图的 GlobalKey，避免长会话翻页后映射表无限膨胀。
      final activeIds = <String>{for (final photo in widget.photos) photo.id};
      _tileKeys.removeWhere((id, _) => !activeIds.contains(id));
    }
  }

  @override
  void dispose() {
    _tileKeys.clear();
    _dragVisitedIds.clear();
    super.dispose();
  }

  List<({DateTime day, List<PhotoItem> items})> _groupByDay(
    List<PhotoItem> photos,
  ) {
    final groups = <DateTime, List<PhotoItem>>{};
    for (final photo in photos) {
      final dt = photo.dateTaken ?? photo.createdAt ?? DateTime(1970);
      final day = DateTime(dt.year, dt.month, dt.day);
      (groups[day] ??= <PhotoItem>[]).add(photo);
    }
    final keys = groups.keys.toList(growable: false)
      ..sort((a, b) => b.compareTo(a));
    return [for (final key in keys) (day: key, items: groups[key]!)];
  }

  String _formatDayTitle(BuildContext context, DateTime day) {
    if (day.year <= 1970) {
      return AppLocalizations.of(context).photosDateTaken;
    }
    final locale = Localizations.localeOf(context).toString();
    return DateFormat.yMMMMd(locale).format(day);
  }

  void _startDragSelect(PhotoItem photo, Set<String> selectedIds) {
    final notifier = ref.read(photoCenterControllerProvider.notifier);
    final isSelectionMode =
        ref.read(photoCenterControllerProvider).asData?.value.isSelectionMode ??
        false;
    if (!isSelectionMode) {
      notifier.toggleSelectionMode();
    }
    final willSelect = !selectedIds.contains(photo.id);
    notifier.setPhotosSelected([photo.id], selected: willSelect);
    OmniHaptic.select();
    setState(() {
      _dragSelecting = true;
      _dragTargetSelected = willSelect;
      _dragVisitedIds
        ..clear()
        ..add(photo.id);
    });
  }

  void _updateDragSelect(Offset globalPosition) {
    if (!_dragSelecting) return;
    for (final photo in widget.photos) {
      if (_dragVisitedIds.contains(photo.id)) continue;
      final key = _tileKeys[photo.id];
      final ctx = key?.currentContext;
      if (ctx == null) continue;
      final render = ctx.findRenderObject();
      if (render is! RenderBox || !render.hasSize) continue;
      final local = render.globalToLocal(globalPosition);
      if (render.paintBounds.contains(local)) {
        _dragVisitedIds.add(photo.id);
        ref.read(photoCenterControllerProvider.notifier).setPhotosSelected([
          photo.id,
        ], selected: _dragTargetSelected);
        OmniHaptic.select();
        break;
      }
    }
  }

  void _endDragSelect() {
    if (!_dragSelecting) return;
    setState(() {
      _dragSelecting = false;
      _dragPointer = null;
      _dragVisitedIds.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final size = MediaQuery.sizeOf(context);
    final isTablet = ResponsiveBreakpoints.isTabletViewport(size);
    // 平板端按列数动态收紧缝隙与圆角：高密度 8 列不显零碎，4 列大图保持通透呼吸感。
    final spacing =
        isTablet
            ? (widget.crossAxisCount >= 7
                ? 3.0
                : (widget.crossAxisCount >= 5 ? 5.0 : 8.0))
            : 3.0;
    final gridRadius =
        isTablet
            ? (widget.crossAxisCount >= 7
                ? 6.0
                : (widget.crossAxisCount >= 5 ? 8.0 : 12.0))
            : 14.0;
    final safeBottom = MediaQuery.paddingOf(context).bottom;

    final selection = ref.watch(
      photoCenterControllerProvider.select((value) {
        final data = value.asData?.value;
        if (data == null) {
          return (isSelectionMode: false, selectedIds: const <String>{});
        }
        return (
          isSelectionMode: data.isSelectionMode,
          selectedIds: data.selectedPhotoIds,
        );
      }),
    );
    final isSelectionMode = selection.isSelectionMode;
    final selectedIds = selection.selectedIds;
    final notifier = ref.read(photoCenterControllerProvider.notifier);

    if (widget.photos.isEmpty) {
      return RefreshIndicator(
        displacement: 48,
        strokeWidth: 2.5,
        color: env.accent,
        onRefresh: () => notifier.refresh(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
          children: [
            EnvEmptyState(
              icon: widget.isFavorites ? OmniIcons.heart : OmniIcons.image,
              title: widget.emptyMessage,
              message: widget.emptySubtitle,
            ),
          ],
        ),
      );
    }

    final dayGroups =
        identical(_cachedDaySourcePhotos, widget.photos) &&
                _cachedDayGroups != null
            ? _cachedDayGroups!
            : (_cachedDayGroups = _groupByDay(
              _cachedDaySourcePhotos = widget.photos,
            ));
    final visibleIds = {for (final p in widget.photos) p.id};
    _tileKeys.removeWhere((id, _) => !visibleIds.contains(id));

    return Listener(
      onPointerDown: (event) {
        if (_dragSelecting && _dragPointer == null) {
          _dragPointer = event.pointer;
        }
      },
      onPointerMove: (event) {
        if (_dragSelecting &&
            (_dragPointer == null || _dragPointer == event.pointer)) {
          _dragPointer ??= event.pointer;
          _updateDragSelect(event.position);
        }
      },
      onPointerUp: (_) => _endDragSelect(),
      onPointerCancel: (_) => _endDragSelect(),
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification.depth != 0 ||
              notification.metrics.axis != Axis.vertical ||
              notification.metrics.extentAfter >= 640 ||
              _loadMoreScheduled) {
            return false;
          }
          _loadMoreScheduled = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _loadMoreScheduled = false;
            if (!mounted) return;
            notifier.loadMoreVisiblePhotos();
          });
          return false;
        },
        child: RefreshIndicator(
          displacement: 48,
          strokeWidth: 2.5,
          color: env.accent,
          onRefresh: () => notifier.refresh(),
          child: CustomScrollView(
            scrollCacheExtent: const ScrollCacheExtent.pixels(700),
            physics:
                _dragSelecting
                    ? const NeverScrollableScrollPhysics()
                    : const AlwaysScrollableScrollPhysics(),
            slivers: [
              if (widget.isFavorites) ...[
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    isTablet ? TabletV2Tokens.gutterFor(size.width) : 20.0,
                    8,
                    isTablet ? TabletV2Tokens.gutterFor(size.width) : 20.0,
                    10,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Builder(
                      builder: (context) {
                        final tb = isTablet ? TabletV2Tokens.of(context) : null;
                        return Text(
                          '${AppLocalizations.of(context).photosTabFavorites.toUpperCase()} · ${widget.photos.length}',
                          style: TextStyle(
                            color: tb?.canvasMuted ?? context.env.groupLabelInk,
                            fontSize: AppTypography.labelNano,
                            letterSpacing: 1.5,
                            fontWeight: FontWeight.w700,
                            shadows: tb?.canvasShadows,
                          ),
                        );
                      },
                    ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    isTablet ? TabletV2Tokens.gutterFor(size.width) : 20.0,
                    0,
                    isTablet ? TabletV2Tokens.gutterFor(size.width) : 20.0,
                    0,
                  ),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: widget.crossAxisCount,
                      mainAxisSpacing: spacing,
                      crossAxisSpacing: spacing,
                    ),
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final photo = widget.photos[index];
                      final selected = selectedIds.contains(photo.id);
                      final total = widget.photos.length;
                      final cols = widget.crossAxisCount;
                      final lastRow = (total - 1) ~/ cols;
                      final row = index ~/ cols;
                      final col = index % cols;
                      final isTopLeft = index == 0;
                      final isTopRight =
                          index == cols - 1 ||
                          (total < cols && index == total - 1);
                      final isBottomLeft = row == lastRow && col == 0;
                      final isBottomRight = index == total - 1;
                      final tile = _HostedSquarePhotoTile(
                        key: _keyFor(photo.id),
                        photo: photo,
                        isSelectionMode: isSelectionMode,
                        isSelected: selected,
                        onTap: () {
                          if (isSelectionMode) {
                            notifier.togglePhotoSelection(photo.id);
                            OmniHaptic.select();
                          } else {
                            widget.onOpenPhoto(photo);
                          }
                        },
                        onLongPressStart:
                            () => _startDragSelect(photo, selectedIds),
                      );
                      if (isTablet) {
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(gridRadius),
                          child: tile,
                        );
                      }
                      if (!isTopLeft &&
                          !isTopRight &&
                          !isBottomLeft &&
                          !isBottomRight) {
                        return tile;
                      }
                      final corner = Radius.circular(gridRadius);
                      return ClipRRect(
                        borderRadius: BorderRadius.only(
                          topLeft: isTopLeft ? corner : Radius.zero,
                          topRight: isTopRight ? corner : Radius.zero,
                          bottomLeft: isBottomLeft ? corner : Radius.zero,
                          bottomRight: isBottomRight ? corner : Radius.zero,
                        ),
                        child: tile,
                      );
                    }, childCount: widget.photos.length),
                  ),
                ),
              ] else
                for (var i = 0; i < dayGroups.length; i++) ...[
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      isTablet ? TabletV2Tokens.gutterFor(size.width) : 20.0,
                      i == 0 ? 4 : 14,
                      isTablet ? TabletV2Tokens.gutterFor(size.width) : 20.0,
                      6,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: Builder(
                        builder: (context) {
                          final dayItems = dayGroups[i].items;
                          final selectedInDay =
                              dayItems
                                  .where((p) => selectedIds.contains(p.id))
                                  .length;
                          return _DaySectionHeader(
                            title: _formatDayTitle(context, dayGroups[i].day),
                            // 原型写的是 `{n} items`（有选中时 `{n} of {m} selected`），
                            // 不是「N 张照片」。
                            countLabel:
                                selectedInDay == 0
                                    ? l10n.photosDayItemCount(dayItems.length)
                                    : l10n.photosDaySelectedOf(
                                      selectedInDay,
                                      dayItems.length,
                                    ),
                            isTablet: isTablet,
                            isSelectionMode: isSelectionMode,
                            selectedCount: selectedInDay,
                            totalCount: dayItems.length,
                            onToggleDay: () {
                              final dayIds = dayItems.map((p) => p.id);
                              final allSelected = dayIds.every(
                                selectedIds.contains,
                              );
                              notifier.setPhotosSelected(
                                dayIds,
                                selected: !allSelected,
                              );
                              OmniHaptic.select();
                            },
                          );
                        },
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.symmetric(
                      horizontal:
                          isTablet
                              ? TabletV2Tokens.gutterFor(size.width)
                              : 20.0,
                    ),
                    sliver: SliverGrid(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: widget.crossAxisCount,
                        mainAxisSpacing: spacing,
                        crossAxisSpacing: spacing,
                      ),
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final dayItems = dayGroups[i].items;
                        final photo = dayItems[index];
                        final selected = selectedIds.contains(photo.id);
                        final total = dayItems.length;
                        final cols = widget.crossAxisCount;
                        final lastRow = (total - 1) ~/ cols;
                        final row = index ~/ cols;
                        final col = index % cols;
                        final isTopLeft = index == 0;
                        final isTopRight =
                            index == cols - 1 ||
                            (total < cols && index == total - 1);
                        final isBottomLeft = row == lastRow && col == 0;
                        final isBottomRight = index == total - 1;
                        final tile = _HostedSquarePhotoTile(
                          key: _keyFor(photo.id),
                          photo: photo,
                          isSelectionMode: isSelectionMode,
                          isSelected: selected,
                          onTap: () {
                            if (isSelectionMode) {
                              notifier.togglePhotoSelection(photo.id);
                              OmniHaptic.select();
                            } else {
                              widget.onOpenPhoto(photo);
                            }
                          },
                          onLongPressStart:
                              () => _startDragSelect(photo, selectedIds),
                        );
                        if (isTablet) {
                          return ClipRRect(
                            borderRadius: BorderRadius.circular(gridRadius),
                            child: tile,
                          );
                        }
                        if (!isTopLeft &&
                            !isTopRight &&
                            !isBottomLeft &&
                            !isBottomRight) {
                          return tile;
                        }
                        final corner = Radius.circular(gridRadius);
                        return ClipRRect(
                          borderRadius: BorderRadius.only(
                            topLeft: isTopLeft ? corner : Radius.zero,
                            topRight: isTopRight ? corner : Radius.zero,
                            bottomLeft: isBottomLeft ? corner : Radius.zero,
                            bottomRight: isBottomRight ? corner : Radius.zero,
                          ),
                          child: tile,
                        );
                      }, childCount: dayGroups[i].items.length),
                    ),
                  ),
                ],
              SliverToBoxAdapter(child: SizedBox(height: 96 + safeBottom)),
            ],
          ),
        ),
      ),
    );
  }
}

class _DaySectionHeader extends StatelessWidget {
  const _DaySectionHeader({
    required this.title,
    required this.countLabel,
    required this.isTablet,
    required this.isSelectionMode,
    required this.selectedCount,
    required this.totalCount,
    required this.onToggleDay,
  });

  final String title;
  final String countLabel;
  final bool isTablet;
  final bool isSelectionMode;
  final int selectedCount;
  final int totalCount;
  final VoidCallback onToggleDay;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final tb = isTablet ? TabletV2Tokens.of(context) : null;
    final all = totalCount > 0 && selectedCount >= totalCount;
    final some = !all && selectedCount > 0;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 40),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTypography.serifFamily,
                    fontFamilyFallback: AppTypography.serifFamilyFallback,
                    // 原型 `.mph-day-head strong` 是 20px 衬线（平板 24）。
                    fontSize:
                        isTablet
                            ? AppTypography.headlineSmall
                            : AppTypography.titleLarge,
                    height: 1.0,
                    fontWeight: FontWeight.w400,
                    color: tb?.canvasInk ?? env.ink,
                    shadows: tb?.canvasShadows,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  countLabel,
                  style: TextStyle(
                    fontSize: AppTypography.labelSmall,
                    color: tb?.canvasMuted ?? env.inkMuted,
                    shadows: tb?.canvasShadows,
                  ),
                ),
              ],
            ),
          ),
          if (isSelectionMode)
            Tooltip(
              message: l10n.photosSelectDayAll,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onToggleDay,
                child: SizedBox.square(
                  dimension: 44,
                  child: Center(
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color:
                            all
                                ? env.accent
                                : (env.brightness == Brightness.light
                                    ? env.surfaceGlass.withValues(alpha: 0.78)
                                    : env.surfaceTint),
                        shape: BoxShape.circle,
                        border: Border.all(
                          width: 1.5,
                          // 浅色玻璃下未选环叠加半透亮底与高对比描边，避免在鲜艳壁纸上发虚。
                          color:
                              all || some
                                  ? env.accent
                                  : (env.brightness == Brightness.light
                                      ? env.inkMuted
                                      : env.line25),
                        ),
                      ),
                      child:
                          all
                              ? Center(
                                child: OmniIcon(
                                  icon: OmniIcons.check,
                                  size: 14,
                                  color: env.onAccent,
                                ),
                              )
                              : some
                              ? Center(
                                child: Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: env.accent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              )
                              : null,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HostedSquarePhotoTile extends StatelessWidget {
  const _HostedSquarePhotoTile({
    super.key,
    required this.photo,
    required this.isSelectionMode,
    required this.isSelected,
    required this.onTap,
    required this.onLongPressStart,
  });

  final PhotoItem photo;
  final bool isSelectionMode;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onLongPressStart;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final reduced = MotionToken.prefersReduced(context);
    final animDuration =
        reduced ? Duration.zero : const Duration(milliseconds: 220);

    final image =
        photo.hasCover
            ? PhotoThumbImage(
              imageUrl: photo.coverUrl!,
              cacheKey: photo.coverCacheKey,
            )
            : const ColoredBox(color: FramePalette.placeholder);

    final framedImage = AnimatedScale(
      scale: isSelected ? 0.86 : 1.0,
      duration: animDuration,
      curve: Curves.easeOutCubic,
      child: Opacity(
        opacity: isSelected ? 0.85 : 1.0,
        alwaysIncludeSemantics: true,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(isSelected ? 10 : 0),
          child: SizedBox.expand(child: image),
        ),
      ),
    );

    void openPhoto() {
      if (!isSelectionMode && !isSelected && photo.hasCover && !photo.isVideo) {
        PhotoTransitionRegistry.capture(
          context: context,
          photoId: photo.id,
          imageUrl: photo.coverUrl!,
          cacheKey: photo.coverCacheKey,
          sourceRadius: 0,
        );
      }
      onTap();
    }

    return PhotoTransitionSourceVisibility(
      photoId: photo.id,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: openPhoto,
        onLongPress: onLongPressStart,
        child: ColoredBox(
          color: env.stageSolid,
          // 选中态切换会同时改动缩放、透明度与圆角；不隔离重绘层时
          // 整屏所有瓦片（各自带一张已解码位图）会一起重绘，滑动选片明显掉帧。
          child: RepaintBoundary(
            child: Stack(
              fit: StackFit.expand,
              children: [
                framedImage,
                if (photo.isVideo)
                  Positioned(
                    right: 6,
                    bottom: 6,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          shape: BoxShape.circle,
                        ),
                        child: const SizedBox.square(
                          dimension: 22,
                          child: Center(
                            child: OmniIcon(
                              icon: OmniIcons.play,
                              size: 12,
                              filled: true,
                              color: PhotosChromeColors.whiteE6,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (photo.favorite && !isSelectionMode)
                  Positioned(
                    left: 6,
                    bottom: 6,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.black.withValues(alpha: 0.38),
                          border: Border.all(
                            color: PhotosChromeColors.favTileHeartRing,
                          ),
                        ),
                        child: const SizedBox.square(
                          dimension: 20,
                          child: Center(
                            child: OmniIcon(
                              icon: OmniIcons.heart,
                              size: 11,
                              filled: true,
                              color: PhotosChromeColors.favTileHeart,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (isSelectionMode)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color:
                            isSelected
                                ? env.accent
                                : Colors.black.withValues(alpha: 0.25),
                        border: Border.all(
                          width: 1.5,
                          // 原型 `.mph-check`：未选是 tint 80% 的实环，
                          // 之前用的 line25 在照片上几乎看不见。
                          color:
                              isSelected
                                  ? env.accent
                                  : Colors.white.withValues(alpha: 0.8),
                        ),
                      ),
                      child: SizedBox.square(
                        dimension: 24,
                        child:
                            isSelected
                                ? Center(
                                  child: OmniIcon(
                                    icon: OmniIcons.check,
                                    size: 14,
                                    color: env.onAccent,
                                  ),
                                )
                                : null,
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
}
