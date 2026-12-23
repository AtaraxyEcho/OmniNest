part of 'desktop_photos_page.dart';

/// 回收站分区（样例 `seg === "Trash"`）：告警横幅 + Justified 照片墙 + 悬停 Restore 胶囊。
class _TrashSection extends StatelessWidget {
  const _TrashSection({
    required this.state,
    required this.loading,
    required this.onRetry,
    required this.onRestore,
    required this.onPurge,
    required this.purging,
    required this.onPurgeAll,
    this.error,
  });

  final PhotoCenterState? state;
  final bool loading;
  final String? error;
  final VoidCallback onRetry;
  final ValueChanged<PhotoItem> onRestore;
  final ValueChanged<PhotoItem> onPurge;
  final bool purging;
  final VoidCallback onPurgeAll;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final photos = state?.trashPhotos ?? const <PhotoItem>[];
    if (error != null) {
      return DesktopErrorView(message: error!, onRetry: onRetry);
    }
    final warnColor = Color.lerp(skin.accent, const Color(0xFFE0A458), 0.72)!;
    final bannerRadius = BorderRadius.circular(DesktopMetrics.radius);
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final bannerBox = Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color:
            backdropActive && !solidSurface
                ? (skin.isDark
                    ? DesktopPalette.stageBlack.withValues(alpha: 0.48)
                    : Colors.white.withValues(alpha: 0.72))
                : warnColor.withValues(alpha: 0.10),
        borderRadius: bannerRadius,
        border: Border.all(color: warnColor.withValues(alpha: 0.34)),
      ),
      child: DesktopSurfaceContext(
        onCardSurface: backdropActive && !solidSurface,
        child: Row(
          children: [
            Icon(DesktopIcons.info, size: 16, color: warnColor),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l10n.photosTrashHint,
                style: DesktopType.caption(
                  backdropActive && !solidSurface ? skin.text2 : tone.text2,
                ).copyWith(
                  shadows:
                      backdropActive && !solidSurface ? null : tone.textShadows,
                ),
              ),
            ),
            const SizedBox(width: 12),
            DesktopButton(
              label: l10n.photosEmptyTrash,
              icon: DesktopIcons.trash,
              variant: DesktopButtonVariant.soft,
              busy: purging,
              onPressed: photos.isEmpty || purging ? null : onPurgeAll,
            ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child:
              backdropActive && !solidSurface
                  ? DesktopGlassSurface(
                    borderRadius: bannerRadius,
                    blur: 18,
                    child: bannerBox,
                  )
                  : bannerBox,
        ),
        DesktopSkeletonSwitcher(
          regionId: 'photos-trash',
          hasData: photos.isNotEmpty,
          loading: photos.isEmpty && loading,
          skeleton: const DesktopSkeletonPhotoGrid(
            targetHeight: 200,
            showGroupHeaders: false,
          ),
          child:
              photos.isEmpty
                  ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 54),
                    child: DesktopEmpty(
                      icon: DesktopIcons.trash,
                      message: l10n.photosTrashHint,
                      actionLabel: null,
                    ),
                  )
                  : LayoutBuilder(
                    builder: (context, constraints) {
                      const targetHeight = 200.0;
                      const gap = 8.0;
                      final rows = _layoutTrashRows(
                        constraints.maxWidth,
                        photos,
                        targetHeight,
                      );
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final row in rows)
                            Padding(
                              padding: const EdgeInsets.only(bottom: gap),
                              child: Row(
                                children: [
                                  for (var i = 0; i < row.length; i++) ...[
                                    if (i > 0) const SizedBox(width: gap),
                                    Expanded(
                                      flex: (row[i].ratio * 1000).round(),
                                      child: _TrashPhotoTile(
                                        photo: row[i].photo,
                                        height: targetHeight,
                                        onRestore:
                                            () => onRestore(row[i].photo),
                                        onPurge: () => onPurge(row[i].photo),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                        ],
                      );
                    },
                  ),
        ),
      ],
    );
  }

  List<List<({PhotoItem photo, double ratio})>> _layoutTrashRows(
    double width,
    List<PhotoItem> photos,
    double targetHeight,
  ) {
    final rows = <List<({PhotoItem photo, double ratio})>>[];
    var current = <({PhotoItem photo, double ratio})>[];
    var ratioSum = 0.0;
    for (final photo in photos) {
      final w = photo.width ?? 0;
      final h = photo.height ?? 0;
      final ratio = w > 0 && h > 0 ? (w / h).clamp(0.5, 2.2) : 1.5;
      current.add((photo: photo, ratio: ratio));
      ratioSum += ratio;
      if (ratioSum * targetHeight >= width) {
        rows.add(current);
        current = <({PhotoItem photo, double ratio})>[];
        ratioSum = 0;
      }
    }
    if (current.isNotEmpty) {
      rows.add(current);
    }
    return rows;
  }
}

class _TrashPhotoTile extends StatelessWidget {
  const _TrashPhotoTile({
    required this.photo,
    required this.height,
    required this.onRestore,
    required this.onPurge,
  });

  final PhotoItem photo;
  final double height;
  final VoidCallback onRestore;
  final VoidCallback onPurge;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DesktopHover(
      builder: (context, hovered) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            height: height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                DesktopImage(
                  url: photo.coverUrl,
                  cacheWidth: 640,
                  fallbackIcon: DesktopIcons.image,
                ),
                AnimatedOpacity(
                  duration: DesktopMotion.of(context, DesktopMotion.soft),
                  opacity: hovered ? 1.0 : 0.0,
                  alwaysIncludeSemantics: true,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.34),
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          top: 8,
                          right: 8,
                          child: DesktopIconButton(
                            icon: DesktopIcons.trash,
                            size: 30,
                            iconSize: 15,
                            color: Colors.white,
                            tooltip: l10n.photosDeleteForever,
                            onPressed: onPurge,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // 样例回收站左下常驻暗色胶囊，避免滚动列表内每张照片挂载 BackdropFilter 导致卡顿。
                Positioned(
                  left: 10,
                  bottom: 10,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: onRestore,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.68),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.20),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              DesktopIcons.undo,
                              size: 13,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              l10n.photosRestore,
                              style: DesktopType.caption(Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 地点分区（样例 `Photos.tsx` 的 `seg === "Places"`）：顶部沉浸编辑部 Hero
/// （左侧地名/搜索/地点胶囊 + 右侧可拖拽缩放点阵地球），下方是选中地点的完整分页 Justified 照片墙。
class _PlacesLoadingSkeleton extends StatelessWidget {
  const _PlacesLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final heroHeight = constraints.maxWidth >= 900 ? 520.0 : 440.0;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DesktopSkeletonBox(
              height: heroHeight,
              radius: DesktopMetrics.radiusHero,
            ),
            const SizedBox(height: 28),
            const DesktopSkeletonBox(width: 190, height: 24),
            const SizedBox(height: 8),
            const DesktopSkeletonBox(width: 110, height: 12),
            const SizedBox(height: 14),
            const DesktopSkeletonPhotoGrid(
              targetHeight: 168,
              groups: 1,
              showGroupHeaders: false,
            ),
          ],
        );
      },
    );
  }
}

class _PlacesSection extends ConsumerStatefulWidget {
  const _PlacesSection({
    required this.groups,
    required this.onOpen,
    this.onToggleFavorite,
  });

  final List<PhotoGroup> groups;
  final void Function(PhotoItem photo, List<PhotoItem> photos) onOpen;
  final ValueChanged<PhotoItem>? onToggleFavorite;

  @override
  ConsumerState<_PlacesSection> createState() => _PlacesSectionState();
}

class _PlacesSectionState extends ConsumerState<_PlacesSection> {
  static const int _pageSize = 60;
  static int _cacheSessionEpoch = -1;
  static final Map<
    String,
    ({List<PhotoItem> photos, int total, int nextPage, bool hasMore})
  >
  _locationPageCache = {};

  String? _selected;
  int _requestToken = 0;
  bool _loading = false;
  bool _hasMore = false;
  int _nextPage = 0;
  List<PhotoItem>? _loadedPhotos;
  int? _loadedTotal;
  String? _loadedLocation;
  final Map<String, ({double lat, double lon})> _resolvedCoords = {};

  void _ensureSessionCache() {
    final epoch = ref.read(sessionEpochProvider);
    if (_cacheSessionEpoch != epoch) {
      _cacheSessionEpoch = epoch;
      _locationPageCache.clear();
    }
  }

  bool _seedFromCache(String location) {
    _ensureSessionCache();
    final cached = _locationPageCache[location];
    if (cached == null) {
      return false;
    }
    _loadedLocation = location;
    _loadedPhotos = List<PhotoItem>.of(cached.photos);
    _loadedTotal = cached.total;
    _nextPage = cached.nextPage;
    _hasMore = cached.hasMore;
    _loading = false;
    return true;
  }

  String? get _effectiveSelectedName {
    if (widget.groups.isEmpty) {
      return null;
    }
    if (_selected != null &&
        widget.groups.any((group) => group.groupKey == _selected)) {
      return _selected;
    }
    final places = _places;
    return places.isNotEmpty ? places.first.name : widget.groups.first.groupKey;
  }

  List<DesktopGlobePlace> get _places {
    final result = <DesktopGlobePlace>[];
    for (final group in widget.groups) {
      final photoWithGps =
          group.photos
              .where(
                (item) => item.gpsLatitude != null && item.gpsLongitude != null,
              )
              .firstOrNull;
      final cached = _resolvedCoords[group.groupKey];
      final lat = photoWithGps?.gpsLatitude ?? cached?.lat;
      final lon = photoWithGps?.gpsLongitude ?? cached?.lon;
      if (lat == null || lon == null) {
        continue;
      }
      result.add(
        DesktopGlobePlace(
          name: group.groupKey,
          count: group.photoCount,
          latitude: lat,
          longitude: lon,
          coverPhoto: group.photos.firstOrNull ?? photoWithGps,
        ),
      );
    }
    return result;
  }

  @override
  void initState() {
    super.initState();
    final initial = _effectiveSelectedName;
    if (initial != null && !_seedFromCache(initial)) {
      unawaited(_loadLocationPage(initial, reset: true));
    }
  }

  @override
  void didUpdateWidget(covariant _PlacesSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    final current = _effectiveSelectedName;
    if (current != null &&
        current != _loadedLocation &&
        !_seedFromCache(current)) {
      unawaited(_loadLocationPage(current, reset: true));
    }
  }

  void _selectLocation(String location) {
    if (_selected == location && _loadedLocation == location) {
      return;
    }
    setState(() {
      _selected = location;
      if (_seedFromCache(location)) {
        return;
      }
    });
    if (_loadedLocation != location) {
      unawaited(_loadLocationPage(location, reset: true));
    }
  }

  Future<void> _loadLocationPage(String location, {required bool reset}) async {
    if (!reset && (_loading || !_hasMore)) {
      return;
    }
    final token = ++_requestToken;
    final targetPage = reset ? 0 : _nextPage;
    setState(() {
      _loading = true;
      if (reset) {
        _loadedLocation = location;
        _loadedPhotos = null;
        _loadedTotal = null;
        _nextPage = 0;
        _hasMore = false;
      }
    });

    try {
      final page = await ref
          .read(photoRepositoryProvider)
          .listByLocationPage(location, page: targetPage, size: _pageSize);
      if (!mounted || token != _requestToken) {
        return;
      }
      final base =
          reset
              ? <PhotoItem>[]
              : List<PhotoItem>.from(_loadedPhotos ?? const <PhotoItem>[]);
      final existingIds = base.map((item) => item.id).toSet();
      for (final item in page.items) {
        if (existingIds.add(item.id)) {
          base.add(item);
        }
      }
      final gpsPhoto =
          base
              .where(
                (item) => item.gpsLatitude != null && item.gpsLongitude != null,
              )
              .firstOrNull;
      _ensureSessionCache();
      _locationPageCache[location] = (
        photos: List<PhotoItem>.of(base),
        total: page.totalElements,
        nextPage: page.page + 1,
        hasMore: page.hasMore,
      );
      setState(() {
        _loadedLocation = location;
        _loadedPhotos = base;
        _loadedTotal = page.totalElements;
        _nextPage = page.page + 1;
        _hasMore = page.hasMore;
        _loading = false;
        if (gpsPhoto != null && !_resolvedCoords.containsKey(location)) {
          _resolvedCoords[location] = (
            lat: gpsPhoto.gpsLatitude!,
            lon: gpsPhoto.gpsLongitude!,
          );
        }
      });
    } on Object {
      if (!mounted || token != _requestToken) {
        return;
      }
      setState(() {
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    if (widget.groups.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 54),
        child: DesktopEmpty(
          icon: DesktopIcons.pin,
          message: l10n.photosNoPlaces,
          actionLabel: null,
        ),
      );
    }
    final places = _places;
    final selectedName = _effectiveSelectedName ?? widget.groups.first.groupKey;
    final selectedGroup =
        widget.groups
            .where((group) => group.groupKey == selectedName)
            .firstOrNull ??
        widget.groups.first;

    final hasLoadedLocationPage =
        _loadedLocation == selectedName && _loadedPhotos != null;
    // 首地点分页加载期间保持骨架过渡，避免先渲 1~3 张缩略图再突变为完整分页导致二次跳动。
    final locationPageLoading = _loading && !hasLoadedLocationPage;
    final photos =
        hasLoadedLocationPage ? _loadedPhotos! : selectedGroup.photos;
    final displayCount =
        (_loadedLocation == selectedName && _loadedTotal != null)
            ? math.max(_loadedTotal!, photos.length)
            : selectedGroup.photoCount;
    final selectedPlace =
        places.where((p) => p.name == selectedName).firstOrNull;
    final coords =
        selectedPlace != null
            ? (lat: selectedPlace.latitude, lon: selectedPlace.longitude)
            : _resolvedCoords[selectedName];

    final locale = Localizations.localeOf(context);
    final tripSummary = _computePlaceTripSummary(photos, locale);

    // 按各地点最早拍摄时间排序生成旅行路线（对齐样例 `Photos.tsx:223` tripOrder）。
    final datedGroups =
        widget.groups.map((group) {
          final groupPhotos =
              group.groupKey == selectedName && hasLoadedLocationPage
                  ? photos
                  : group.photos;
          return (
            name: group.groupKey,
            earliest: _computePlaceTripSummary(groupPhotos, locale)?.earliest,
          );
        }).toList();
    datedGroups.sort((a, b) {
      if (a.earliest == null && b.earliest == null) return 0;
      if (a.earliest == null) return 1;
      if (b.earliest == null) return -1;
      return a.earliest!.compareTo(b.earliest!);
    });
    final routeOrder = datedGroups.map((e) => e.name).toList(growable: false);

    final sectionEyebrow =
        tripSummary == null
            ? l10n.desktopPhotosPlaceCount(displayCount)
            : '${l10n.desktopPhotosPlaceCount(displayCount)} · '
                '${tripSummary.rangeText}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PlacesEditorialHero(
          groups: widget.groups,
          places: places,
          routeOrder: routeOrder,
          selectedName: selectedName,
          selectedGroup: selectedGroup,
          displayCount: displayCount,
          tripSummary: tripSummary,
          resolvedCoords: coords,
          onSelect: _selectLocation,
        ),
        const SizedBox(height: 28),
        Text(
          sectionEyebrow.toUpperCase(),
          style: DesktopType.eyebrow(
            tone.text3,
          ).copyWith(shadows: tone.textShadows),
        ),
        const SizedBox(height: 4),
        Text(
          selectedName.isEmpty ? l10n.desktopPhotosLocation : selectedName,
          style: DesktopType.sectionTitle(
            tone.text,
          ).copyWith(shadows: tone.textShadows),
        ),
        const SizedBox(height: 16),
        DesktopSkeletonSwitcher(
          regionId: 'photos-places-grid-$selectedName',
          hasData: hasLoadedLocationPage,
          loading: locationPageLoading,
          skeleton: const DesktopSkeletonPhotoGrid(
            targetHeight: 180,
            groups: 1,
            rows: 2,
            showGroupHeaders: false,
          ),
          child:
              photos.isEmpty
                  ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: DesktopEmpty(
                      icon: DesktopIcons.image,
                      message: l10n.photosNoPlaces,
                      actionLabel: null,
                    ),
                  )
                  : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _JustifiedPhotos(
                        photos: photos,
                        targetHeight: 180,
                        selection: const <String>{},
                        onActivate:
                            (photo, groupPhotos) =>
                                widget.onOpen(photo, groupPhotos),
                        onToggleSelect: (_) {},
                        onToggleFavorite: widget.onToggleFavorite,
                        showSelectionControls: false,
                      ),
                      if (_hasMore)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(0, 22, 0, 6),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                l10n.desktopPhotosShowingCount(
                                  photos.length,
                                  displayCount,
                                ),
                                style: DesktopType.caption(
                                  tone.text3,
                                ).copyWith(shadows: tone.textShadows),
                              ),
                              const SizedBox(width: 14),
                              DesktopButton(
                                label: l10n.desktopPhotosShowMore,
                                variant: DesktopButtonVariant.soft,
                                busy: _loading,
                                onPressed:
                                    _loading
                                        ? null
                                        : () => unawaited(
                                          _loadLocationPage(
                                            selectedName,
                                            reset: false,
                                          ),
                                        ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
        ),
      ],
    );
  }
}
