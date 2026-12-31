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
    final photos = state?.trashPhotos ?? const <PhotoItem>[];
    if (error != null) {
      return SliverToBoxAdapter(
        child: DesktopErrorView(message: error!, onRetry: onRetry),
      );
    }
    final warnColor = skin.warm;
    final bannerRadius = BorderRadius.circular(DesktopMetrics.radius);
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final bannerBox = Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: skin
          .cardDecorationFor(
            solid: solidSurface,
            backdropActive: backdropActive,
            borderRadius: bannerRadius,
          )
          .copyWith(
            border: Border.all(color: warnColor.withValues(alpha: 0.42)),
          ),
      child: DesktopSurfaceContext(
        onCardSurface: true,
        child: Row(
          children: [
            Icon(DesktopIcons.info, size: 16, color: warnColor),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l10n.photosTrashHint,
                style: DesktopType.caption(skin.text2),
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
    final bannerWidget = Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child:
          backdropActive && !solidSurface
              ? DesktopGlassSurface(
                borderRadius: bannerRadius,
                blur: 18,
                child: bannerBox,
              )
              : bannerBox,
    );
    if (photos.isEmpty) {
      return SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            bannerWidget,
            DesktopSkeletonSwitcher(
              regionId: 'photos-trash',
              hasData: false,
              loading: loading,
              skeleton: const DesktopSkeletonPhotoGrid(
                targetHeight: 200,
                showGroupHeaders: false,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 54),
                child: DesktopEmpty(
                  icon: DesktopIcons.trash,
                  message: l10n.photosTrashHint,
                  actionLabel: null,
                ),
              ),
            ),
          ],
        ),
      );
    }
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        const targetHeight = 200.0;
        const gap = 8.0;
        final rows = _layoutTrashRows(
          constraints.crossAxisExtent,
          photos,
          targetHeight,
        );
        return SliverList.builder(
          itemCount: rows.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return bannerWidget;
            }
            final row = rows[index - 1];
            return RepaintBoundary(
              child: Padding(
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
                          onRestore: () => onRestore(row[i].photo),
                          onPurge: () => onPurge(row[i].photo),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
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
                DesktopCover(
                  url: photo.coverUrl,
                  kind: DesktopCoverKind.network,
                  cacheKey: 'desktop-photo-${photo.id}',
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
  static const int _maxCachedLocations = 20;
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
  Object? _loadError;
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
      // 避免在 didUpdateWidget 构建期同步 setState，推迟至帧尾发起分页拉取。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _effectiveSelectedName == current) {
          unawaited(_loadLocationPage(current, reset: true));
        }
      });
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
      _loadError = null;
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
      _locationPageCache.remove(location);
      _locationPageCache[location] = (
        photos: List<PhotoItem>.of(base),
        total: page.totalElements,
        nextPage: page.page + 1,
        hasMore: page.hasMore,
      );
      while (_locationPageCache.length > _maxCachedLocations) {
        _locationPageCache.remove(_locationPageCache.keys.first);
      }
      setState(() {
        _loadedLocation = location;
        _loadedPhotos = base;
        _loadedTotal = page.totalElements;
        _nextPage = page.page + 1;
        _hasMore = page.hasMore;
        _loading = false;
        _loadError = null;
        if (gpsPhoto != null && !_resolvedCoords.containsKey(location)) {
          _resolvedCoords[location] = (
            lat: gpsPhoto.gpsLatitude!,
            lon: gpsPhoto.gpsLongitude!,
          );
        }
      });
    } on Object catch (error) {
      if (!mounted || token != _requestToken) {
        return;
      }
      setState(() {
        _loading = false;
        _loadError = error;
      });
      if (!reset) {
        final l10n = AppLocalizations.of(context);
        showDesktopToast(
          context,
          failureToast(l10n, l10n.photosTabPlaces, error),
          kind: DesktopToastKind.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    if (widget.groups.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 54),
          child: DesktopEmpty(
            icon: DesktopIcons.pin,
            message: l10n.photosNoPlaces,
            actionLabel: null,
          ),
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

    final placesHeader = Column(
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
        const SizedBox(height: 22),
      ],
    );

    if (_loadError != null && !hasLoadedLocationPage && !locationPageLoading) {
      return SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            placesHeader,
            DesktopErrorView(
              message: errorReason(_loadError!, l10n),
              onRetry:
                  () => unawaited(_loadLocationPage(selectedName, reset: true)),
            ),
          ],
        ),
      );
    }

    if (locationPageLoading || photos.isEmpty) {
      return SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            placesHeader,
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
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: DesktopEmpty(
                  icon: DesktopIcons.image,
                  message: l10n.photosNoPlaces,
                  actionLabel: null,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final footer =
        _hasMore
            ? Padding(
              padding: const EdgeInsets.fromLTRB(0, 22, 0, 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    l10n.desktopPhotosShowingCount(photos.length, displayCount),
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
                              _loadLocationPage(selectedName, reset: false),
                            ),
                  ),
                ],
              ),
            )
            : null;

    return _SliverJustifiedPhotos(
      key: ValueKey<String>('photos-places-sliver-$selectedName'),
      photos: photos,
      targetHeight: 180,
      selection: const <String>{},
      onActivate: (photo, groupPhotos) => widget.onOpen(photo, groupPhotos),
      onToggleSelect: (_) {},
      onToggleFavorite: widget.onToggleFavorite,
      showSelectionControls: false,
      header: placesHeader,
      footer: footer,
    );
  }
}

/// 地点行程摘要：由真实照片的拍摄时间聚合出起止日期与跨越天数（样例 `Photos.tsx:216-223`）。
class _PlaceTripSummary {
  const _PlaceTripSummary({
    required this.rangeText,
    required this.days,
    required this.earliest,
  });

  final String rangeText;
  final int days;
  final DateTime earliest;
}

_PlaceTripSummary? _computePlaceTripSummary(
  List<PhotoItem> photos,
  Locale locale,
) {
  DateTime? earliest;
  DateTime? latest;
  for (final photo in photos) {
    final dt = photo.dateTaken ?? photo.createdAt;
    if (dt == null) {
      continue;
    }
    final day = DateTime(dt.year, dt.month, dt.day);
    if (earliest == null || day.isBefore(earliest)) {
      earliest = day;
    }
    if (latest == null || day.isAfter(latest)) {
      latest = day;
    }
  }
  if (earliest == null || latest == null) {
    return null;
  }
  final fmt = DateFormat.MMMd(locale.toLanguageTag());
  final rangeText =
      earliest == latest
          ? fmt.format(earliest)
          : '${fmt.format(earliest)} – ${fmt.format(latest)}';
  final days = latest.difference(earliest).inDays + 1;
  return _PlaceTripSummary(
    rangeText: rangeText,
    days: days,
    earliest: earliest,
  );
}

/// 地点页沉浸式编辑部 Hero（完整对齐样例 `Photos.tsx:173-186` 与 `polish.css:751-830`）：
/// 左侧为编号眉标、超大衬线地名、区域/照片数/行程日期/经纬度、前后切换圆钮、
/// 可展开搜索框与带边缘渐变羽化且自动居中滚动的地点胶囊；右侧为 3D 点阵地球与浮动控制胶囊。
class _PlacesEditorialHero extends StatefulWidget {
  const _PlacesEditorialHero({
    required this.groups,
    required this.places,
    required this.routeOrder,
    required this.selectedName,
    required this.selectedGroup,
    required this.displayCount,
    required this.tripSummary,
    required this.resolvedCoords,
    required this.onSelect,
  });

  final List<PhotoGroup> groups;
  final List<DesktopGlobePlace> places;
  final List<String> routeOrder;
  final String selectedName;
  final PhotoGroup selectedGroup;
  final int displayCount;
  final _PlaceTripSummary? tripSummary;
  final ({double lat, double lon})? resolvedCoords;
  final ValueChanged<String> onSelect;

  @override
  State<_PlacesEditorialHero> createState() => _PlacesEditorialHeroState();
}

class _PlacesEditorialHeroState extends State<_PlacesEditorialHero> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  final ScrollController _chipsScroll = ScrollController();
  final Map<String, GlobalKey> _chipKeys = {};
  String _query = '';
  bool _searchFocused = false;

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(_onFocusChange);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollChipToCenter());
  }

  @override
  void didUpdateWidget(covariant _PlacesEditorialHero oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedName != widget.selectedName) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _scrollChipToCenter(),
      );
    }
  }

  void _scrollChipToCenter() {
    if (!mounted || !_chipsScroll.hasClients) {
      return;
    }
    final key = _chipKeys[widget.selectedName];
    final chipContext = key?.currentContext;
    if (chipContext == null) {
      return;
    }
    Scrollable.ensureVisible(
      chipContext,
      alignment: 0.5,
      duration: DesktopMotion.of(context, DesktopMotion.soft),
      curve: DesktopMotion.ease,
    );
  }

  void _onFocusChange() {
    if (mounted && _searchFocused != _searchFocus.hasFocus) {
      setState(() => _searchFocused = _searchFocus.hasFocus);
    }
  }

  @override
  void dispose() {
    _searchFocus
      ..removeListener(_onFocusChange)
      ..dispose();
    _searchController.dispose();
    _chipsScroll.dispose();
    super.dispose();
  }

  void _step(int delta) {
    if (widget.groups.isEmpty) {
      return;
    }
    final current = widget.groups.indexWhere(
      (g) => g.groupKey == widget.selectedName,
    );
    final base = current < 0 ? 0 : current;
    final next = (base + delta + widget.groups.length) % widget.groups.length;
    widget.onSelect(widget.groups[next].groupKey);
  }

  String? _formatCoords(({double lat, double lon})? coords) {
    if (coords == null) {
      return null;
    }
    final latDir = coords.lat >= 0 ? 'N' : 'S';
    final lonDir = coords.lon >= 0 ? 'E' : 'W';
    return '${coords.lat.abs().toStringAsFixed(1)}°$latDir '
        '${coords.lon.abs().toStringAsFixed(1)}°$lonDir';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final isDark = skin.isDark;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    final useGlassHero = backdropActive && !solidSurface;

    // 样例 polish.css:806-807 + legible.css:143-233 + surface.css:70-84 双态变量：
    // Glass + 壁纸态走半透明磨砂玻璃透出壁纸，Solid 或无壁纸态保持原实底对比度。
    final bg =
        isDark ? DesktopPalette.placesHeroDark : DesktopPalette.placesHeroLight;
    final fg = isDark ? DesktopPalette.onStage : const Color(0xFF111614);
    final fg2 =
        isDark
            ? DesktopPalette.onStage.withValues(alpha: 0.72)
            : const Color(0xFF2E3A34);
    final fg3 =
        isDark
            ? DesktopPalette.onStage.withValues(alpha: 0.55)
            : const Color(0xFF4D5A53);
    final glass =
        solidSurface
            ? (isDark ? DesktopPalette.panelSolidDark : Colors.white)
            : (isDark
                ? DesktopPalette.onStage.withValues(alpha: 0.08)
                : Colors.white.withValues(alpha: 0.74));
    final glass2 =
        solidSurface
            ? (isDark
                ? DesktopPalette.darkMatteSegThumb
                : DesktopPalette.bg2Light)
            : (isDark
                ? DesktopPalette.onStage.withValues(alpha: 0.16)
                : Colors.white.withValues(alpha: 0.94));
    final line =
        isDark
            ? DesktopPalette.onStage.withValues(alpha: 0.12)
            : const Color(0xFF14201A).withValues(alpha: 0.15);
    final line2 =
        isDark
            ? DesktopPalette.onStage.withValues(alpha: 0.28)
            : const Color(0xFF14201A).withValues(alpha: 0.26);
    final chipOn = isDark ? DesktopPalette.onStage : const Color(0xFF141C18);
    final chipOnFg =
        isDark ? DesktopPalette.placesHeroChipInkDark : DesktopPalette.onStage;

    final rawName =
        widget.selectedName.isEmpty
            ? l10n.desktopPhotosLocation
            : widget.selectedName;
    final nameParts = rawName
        .split(RegExp(r'[,，]'))
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList(growable: false);
    final city = nameParts.isEmpty ? rawName : nameParts.first;
    final region = nameParts.length > 1 ? nameParts.skip(1).join(', ') : '';

    final selectedIndex = math.max(
      0,
      widget.groups.indexWhere((g) => g.groupKey == widget.selectedName),
    );
    final indexLabel =
        '${l10n.photosTabPlaces.toUpperCase()} · '
        '${(selectedIndex + 1).toString().padLeft(2, '0')} / '
        '${widget.groups.length.toString().padLeft(2, '0')}';

    final trip = widget.tripSummary;
    final tripLabel =
        trip == null
            ? null
            : l10n.desktopPhotosTripDays(trip.rangeText, trip.days);
    final coordsText = _formatCoords(widget.resolvedCoords);
    final subItems = <String>[
      if (region.isNotEmpty) region,
      l10n.desktopPhotosPlaceCount(widget.displayCount),
      if (tripLabel != null) tripLabel,
      if (coordsText != null) coordsText,
    ];

    final coverUrl = widget.selectedGroup.photos.firstOrNull?.coverUrl;
    final trimmedQuery = _query.trim().toLowerCase();
    final filteredGroups =
        trimmedQuery.isEmpty
            ? widget.groups
            : widget.groups
                .where((g) => g.groupKey.toLowerCase().contains(trimmedQuery))
                .toList(growable: false);

    final radius = BorderRadius.circular(DesktopMetrics.radiusHero);
    final lightGlassShadows =
        useGlassHero && !isDark
            ? const <Shadow>[
              Shadow(
                offset: Offset(0, 1),
                blurRadius: 10,
                color: Color.fromRGBO(255, 255, 255, 0.42),
              ),
            ]
            : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        final globeWidth = (constraints.maxWidth * 0.45).clamp(320.0, 560.0);
        final globeHeight = wide ? 470.0 : 350.0;

        final copyColumn = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            DesktopRise(
              key: ValueKey('pl-eyebrow-${widget.selectedName}'),
              child: Text(
                indexLabel,
                style: DesktopType.eyebrow(
                  isDark ? DesktopPalette.onStage.withValues(alpha: 0.70) : fg3,
                ).copyWith(shadows: lightGlassShadows),
              ),
            ),
            const SizedBox(height: 8),
            DesktopRise(
              key: ValueKey('pl-title-${widget.selectedName}'),
              delay: const Duration(milliseconds: 60),
              child: Text(
                city,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: DesktopType.placesHeroTitle(
                  fg,
                  constraints.maxWidth,
                ).copyWith(shadows: lightGlassShadows),
              ),
            ),
            const SizedBox(height: 10),
            DesktopRise(
              key: ValueKey('pl-sub-${widget.selectedName}'),
              delay: const Duration(milliseconds: 110),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (var i = 0; i < subItems.length; i++) ...[
                    if (i > 0)
                      Container(
                        width: 3,
                        height: 3,
                        decoration: BoxDecoration(
                          color: fg2.withValues(alpha: 0.6),
                          shape: BoxShape.circle,
                        ),
                      ),
                    Text(
                      subItems[i],
                      style: DesktopType.body(
                        fg2,
                      ).copyWith(shadows: lightGlassShadows),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _PlacesStepButton(
                  icon: DesktopIcons.left,
                  tooltip: l10n.desktopPhotosPrevious,
                  fg: fg,
                  glass: glass,
                  glass2: glass2,
                  line: line,
                  onTap: widget.groups.length > 1 ? () => _step(-1) : null,
                ),
                const SizedBox(width: 8),
                _PlacesStepButton(
                  icon: DesktopIcons.chevron,
                  tooltip: l10n.desktopPhotosNext,
                  fg: fg,
                  glass: glass,
                  glass2: glass2,
                  line: line,
                  onTap: widget.groups.length > 1 ? () => _step(1) : null,
                ),
              ],
            ),
            const SizedBox(height: 20),
            AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.soft),
              curve: DesktopMotion.ease,
              width: wide ? (_searchFocused ? 280 : 196) : double.infinity,
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 11),
              decoration: BoxDecoration(
                color: _searchFocused ? glass2 : glass,
                borderRadius: BorderRadius.circular(DesktopMetrics.radiusPill),
                border: Border.all(color: _searchFocused ? line2 : line),
              ),
              child: Row(
                children: [
                  Icon(DesktopIcons.search, size: 13, color: fg3),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      focusNode: _searchFocus,
                      style: DesktopType.dense(fg),
                      cursorColor: skin.accent,
                      textAlignVertical: TextAlignVertical.center,
                      // 显式关闭全局 InputDecorationTheme 的 filled/hover/border，
                      // 避免在胶囊搜索框内再套出一层灰底圆角输入框。
                      decoration: InputDecoration(
                        isCollapsed: true,
                        isDense: true,
                        constraints: const BoxConstraints(),
                        filled: false,
                        fillColor: Colors.transparent,
                        hoverColor: Colors.transparent,
                        contentPadding: EdgeInsets.zero,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        hintText: l10n.desktopPhotosSearchPlaces,
                        hintStyle: DesktopType.dense(fg3),
                      ),
                      onChanged: (value) => setState(() => _query = value),
                      onSubmitted: (_) {
                        if (filteredGroups.isNotEmpty) {
                          widget.onSelect(filteredGroups.first.groupKey);
                        }
                      },
                    ),
                  ),
                  if (_query.isNotEmpty)
                    MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        child: Icon(DesktopIcons.close, size: 13, color: fg3),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (filteredGroups.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  l10n.desktopPhotosNoMatchingPlaces,
                  style: DesktopType.caption(fg3),
                ),
              )
            else
              // 样例 polish.css:789：地点胶囊横向滚动带左右渐隐边缘遮罩。
              SizedBox(
                height: 38,
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback:
                      (bounds) => LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: const [
                          Colors.transparent,
                          Colors.black,
                          Colors.black,
                          Colors.transparent,
                        ],
                        stops: [
                          0.0,
                          (16 / math.max(100, bounds.width)).clamp(0.02, 0.12),
                          (1 - 24 / math.max(100, bounds.width)).clamp(
                            0.85,
                            0.98,
                          ),
                          1.0,
                        ],
                      ).createShader(bounds),
                  child: SingleChildScrollView(
                    controller: _chipsScroll,
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.only(left: 12, right: 24),
                    child: Row(
                      children: [
                        for (var i = 0; i < filteredGroups.length; i++) ...[
                          if (i > 0) const SizedBox(width: 8),
                          _PlacesChip(
                            key: _chipKeys.putIfAbsent(
                              filteredGroups[i].groupKey,
                              GlobalKey.new,
                            ),
                            group: filteredGroups[i],
                            selected:
                                filteredGroups[i].groupKey ==
                                widget.selectedName,
                            fg2: fg2,
                            glass: glass,
                            glass2: glass2,
                            line: line,
                            chipOn: chipOn,
                            chipOnFg: chipOnFg,
                            onTap:
                                () =>
                                    widget.onSelect(filteredGroups[i].groupKey),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );

        final globeWidget = TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0.0, end: 1.0),
          duration: DesktopMotion.of(context, DesktopMotion.slow),
          curve: DesktopMotion.ease,
          builder: (context, t, child) {
            final scale = 0.94 + 0.06 * t;
            final angle = -0.07 * (1.0 - t);
            return Opacity(
              opacity: t.clamp(0.0, 1.0),
              alwaysIncludeSemantics: true,
              child: Transform.rotate(
                angle: angle,
                child: Transform.scale(scale: scale, child: child),
              ),
            );
          },
          child: SizedBox(
            width: wide ? globeWidth : double.infinity,
            height: globeHeight,
            child: Center(
              child: DesktopPlacesGlobe(
                places: widget.places,
                selected: widget.selectedName,
                routeOrder: widget.routeOrder,
                autoRotateByDefault: true,
                heroTheme: true,
                onSelect: widget.onSelect,
              ),
            ),
          ),
        );

        Widget? coverBackdrop;
        if (coverUrl != null && coverUrl.isNotEmpty) {
          final coverImage = SizedBox.expand(
            key: ValueKey('pl-bg-$coverUrl'),
            child: Opacity(
              opacity:
                  useGlassHero
                      ? (isDark ? 0.34 : 0.38)
                      : (isDark ? 0.55 : 0.72),
              alwaysIncludeSemantics: true,
              child: Transform.scale(
                scale: 1.12,
                child: ImageFiltered(
                  imageFilter: ImageFilter.blur(
                    sigmaX: useGlassHero ? 5 : (isDark ? 14 : 6),
                    sigmaY: useGlassHero ? 5 : (isDark ? 14 : 6),
                    tileMode: TileMode.clamp,
                  ),
                  child: DesktopImage(
                    url: coverUrl,
                    fit: BoxFit.cover,
                    cacheWidth: 256,
                    fallbackIcon: DesktopIcons.image,
                  ),
                ),
              ),
            ),
          );

          final switchedCover = ExcludeSemantics(
            child: AnimatedSwitcher(
              duration: DesktopMotion.of(context, DesktopMotion.slow),
              layoutBuilder:
                  (currentChild, previousChildren) => Stack(
                    fit: StackFit.expand,
                    children: [
                      ...previousChildren,
                      if (currentChild != null) currentChild,
                    ],
                  ),
              child: coverImage,
            ),
          );

          // 对齐原型 legible.css:176-201：Glass + 壁纸态以地球仪为中心做径向透明坍缩遮罩，
          // 球体周围（0%~36%）形成通透的透明玻璃视窗，向外围与左侧文案区柔和过渡出地点封面。
          coverBackdrop = Positioned.fill(
            child: RepaintBoundary(
              child:
                  useGlassHero
                      ? ShaderMask(
                        blendMode: BlendMode.dstIn,
                        shaderCallback: (rect) {
                          final cx = rect.width * (wide ? 0.74 : 0.50);
                          final cy = rect.height * (wide ? 0.50 : 0.28);
                          final dx = math.max(cx, rect.width - cx);
                          final dy = math.max(cy, rect.height - cy);
                          final maxR = math.sqrt(dx * dx + dy * dy);
                          final alignment = Alignment(
                            (cx / rect.width) * 2 - 1,
                            (cy / rect.height) * 2 - 1,
                          );
                          return RadialGradient(
                            center: alignment,
                            radius:
                                rect.shortestSide > 0
                                    ? maxR / rect.shortestSide
                                    : 1.0,
                            stops:
                                isDark
                                    ? const [0.0, 0.36, 0.66, 0.90]
                                    : const [0.0, 0.36, 0.64, 0.88],
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.06),
                              Colors.black.withValues(
                                alpha: isDark ? 0.62 : 0.58,
                              ),
                              Colors.black,
                            ],
                          ).createShader(rect);
                        },
                        child: switchedCover,
                      )
                      : switchedCover,
            ),
          );
        }

        final heroCard = Container(
          constraints: BoxConstraints(minHeight: wide ? 520 : 0),
          // 对齐原型 legible.css:170-206：Glass + 壁纸态使用极轻透明底色（暗 10% / 亮 5%），
          // 不在滚动容器内叠加 BackdropFilter，确保顶部 26px ShaderMaskLayer 羽化与地球中心
          // 透明玻璃视窗和平共存、滚动零模糊跳变。
          decoration: BoxDecoration(
            color:
                useGlassHero
                    ? (isDark
                        ? const Color.fromRGBO(8, 12, 16, 0.10)
                        : const Color.fromRGBO(245, 247, 244, 0.05))
                    : (isDark ? bg : const Color(0xFFEEF2EF)),
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
              color:
                  useGlassHero
                      ? Colors.white.withValues(alpha: isDark ? 0.14 : 0.34)
                      : skin.line.withValues(alpha: isDark ? 0.55 : 0.65),
            ),
          ),
          child: DesktopSurfaceContext(
            onCardSurface: true,
            child: Stack(
              children: [
                if (coverBackdrop != null) coverBackdrop,
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _PlacesHeroVeilPainter(
                        isDark: isDark,
                        useGlassHero: useGlassHero,
                        wide: wide,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: wide ? 36 : 20,
                    vertical: wide ? 26 : 20,
                  ),
                  child:
                      wide
                          ? Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(child: copyColumn),
                              const SizedBox(width: 12),
                              globeWidget,
                            ],
                          )
                          : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              globeWidget,
                              const SizedBox(height: 12),
                              copyColumn,
                            ],
                          ),
                ),
              ],
            ),
          ),
        );

        final heroShadows =
            useGlassHero
                ? (isDark
                    ? const <BoxShadow>[
                      BoxShadow(
                        color: Color.fromRGBO(0, 0, 0, 0.50),
                        blurRadius: 52,
                        spreadRadius: -22,
                        offset: Offset(0, 24),
                      ),
                    ]
                    : const <BoxShadow>[
                      BoxShadow(
                        color: Color.fromRGBO(10, 18, 14, 0.28),
                        blurRadius: 48,
                        spreadRadius: -22,
                        offset: Offset(0, 22),
                      ),
                    ])
                : (isDark ? const <BoxShadow>[] : skin.shadow);

        // 统一使用 ClipRRect 裁切：保留原型以地球为中心的透明玻璃径向渐变与顶部羽化，
        // 避免 BackdropFilter 在滚动 ShaderMaskLayer 内触发的模糊跳变。
        return DesktopOutsetShadow(
          borderRadius: radius,
          shadows: heroShadows,
          child: ClipRRect(borderRadius: radius, child: heroCard),
        );
      },
    );
  }
}

/// 地点 Hero 卡片的径向椭圆玻璃暗纱与左侧文案可读性渐变（对齐原型 `legible.css:182-206` 与 `278`）：
/// Glass + 壁纸态以地球仪中心 `(74%, 50%)` 为圆心保持大面积通透，仅向边缘与左侧文字区柔和收拢薄纱，
/// 并在顶边绘出 1px 玻璃内高光边线。
class _PlacesHeroVeilPainter extends CustomPainter {
  const _PlacesHeroVeilPainter({
    required this.isDark,
    required this.useGlassHero,
    required this.wide,
  });

  final bool isDark;
  final bool useGlassHero;
  final bool wide;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final rect = Offset.zero & size;
    final veilRgb =
        useGlassHero
            ? (isDark
                ? const Color.fromRGBO(7, 10, 14, 1)
                : const Color.fromRGBO(245, 247, 244, 1))
            : (isDark
                ? const Color.fromRGBO(5, 8, 10, 1)
                : const Color.fromRGBO(238, 242, 239, 1));

    // 1. 径向椭圆薄纱：以地球仪中心向外展开（wide: 74% 50%，窄屏: 50% 28%）
    final cx =
        size.width * (wide ? (useGlassHero || !isDark ? 0.74 : 0.78) : 0.50);
    final cy = size.height * (wide ? 0.50 : 0.28);
    final rx = size.width * (wide ? (useGlassHero ? 0.62 : 0.75) : 0.78);
    final ry = size.height * (wide ? (useGlassHero ? 1.08 : 0.85) : 0.56);

    final radialStops =
        useGlassHero
            ? const [0.0, 0.60, 1.0]
            : (isDark ? const [0.0, 0.70] : const [0.0, 0.76]);
    final radialColors =
        useGlassHero
            ? [
              veilRgb.withValues(alpha: 0.0),
              veilRgb.withValues(alpha: isDark ? 0.10 : 0.08),
              veilRgb.withValues(alpha: 0.46),
            ]
            : [
              veilRgb.withValues(alpha: 0.0),
              veilRgb.withValues(alpha: isDark ? 0.55 : 0.54),
            ];

    canvas.save();
    canvas.translate(cx, cy);
    canvas.scale(rx, ry);
    final invRect = Rect.fromLTRB(
      -cx / rx,
      -cy / ry,
      (size.width - cx) / rx,
      (size.height - cy) / ry,
    );
    canvas.drawRect(
      invRect,
      Paint()
        ..shader = RadialGradient(
          stops: radialStops,
          colors: radialColors,
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1.0)),
    );
    canvas.restore();

    // 2. 左侧文案区线性保护渐变
    final List<double> linearStops;
    final List<Color> linearColors;
    if (useGlassHero) {
      if (isDark) {
        linearStops = const [0.0, 0.38, 0.64];
        linearColors = [
          veilRgb.withValues(alpha: 0.54),
          veilRgb.withValues(alpha: 0.22),
          veilRgb.withValues(alpha: 0.0),
        ];
      } else {
        linearStops = const [0.0, 0.30, 0.56, 1.0];
        linearColors = [
          veilRgb.withValues(alpha: 0.68),
          veilRgb.withValues(alpha: 0.42),
          veilRgb.withValues(alpha: 0.06),
          veilRgb.withValues(alpha: 0.0),
        ];
      }
    } else if (isDark) {
      linearStops = const [0.0, 0.70];
      linearColors = [
        veilRgb.withValues(alpha: 0.55),
        veilRgb.withValues(alpha: 0.0),
      ];
    } else {
      linearStops = const [0.0, 0.64, 1.0];
      linearColors = [
        veilRgb.withValues(alpha: 0.92),
        veilRgb.withValues(alpha: 0.40),
        veilRgb.withValues(alpha: 0.08),
      ];
    }

    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          stops: linearStops,
          colors: linearColors,
        ).createShader(rect),
    );

    // 3. Glass 态顶边 1px 玻璃折射内高光（对齐 inset 0 1px 0 rgba(255,255,255,.14/.62)）
    if (useGlassHero) {
      canvas.drawLine(
        const Offset(0, 0.5),
        Offset(size.width, 0.5),
        Paint()
          ..color = Colors.white.withValues(alpha: isDark ? 0.14 : 0.62)
          ..strokeWidth = 1.0,
      );
    }
  }

  @override
  bool shouldRepaint(_PlacesHeroVeilPainter oldDelegate) =>
      oldDelegate.isDark != isDark ||
      oldDelegate.useGlassHero != useGlassHero ||
      oldDelegate.wide != wide;
}

class _PlacesStepButton extends StatelessWidget {
  const _PlacesStepButton({
    required this.icon,
    required this.tooltip,
    required this.fg,
    required this.glass,
    required this.glass2,
    required this.line,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final Color fg;
  final Color glass;
  final Color glass2;
  final Color line;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return DesktopHover(
      builder: (context, hovered) {
        return Tooltip(
          message: tooltip,
          child: MouseRegion(
            cursor:
                enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
            child: GestureDetector(
              onTap: onTap,
              behavior: HitTestBehavior.opaque,
              child: AnimatedScale(
                scale: enabled && hovered ? 1.08 : 1.0,
                duration: DesktopMotion.of(context, DesktopMotion.fast),
                curve: DesktopMotion.ease,
                child: AnimatedContainer(
                  duration: DesktopMotion.of(context, DesktopMotion.fast),
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: enabled && hovered ? glass2 : glass,
                    border: Border.all(color: line),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    icon,
                    size: 18,
                    color: enabled ? fg : fg.withValues(alpha: 0.35),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PlacesChip extends StatelessWidget {
  const _PlacesChip({
    required this.group,
    required this.selected,
    required this.fg2,
    required this.glass,
    required this.glass2,
    required this.line,
    required this.chipOn,
    required this.chipOnFg,
    required this.onTap,
    super.key,
  });

  final PhotoGroup group;
  final bool selected;
  final Color fg2;
  final Color glass;
  final Color glass2;
  final Color line;
  final Color chipOn;
  final Color chipOnFg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final label =
        group.groupKey.isEmpty
            ? l10n.desktopPhotosLocation
            : group.groupKey.split(RegExp(r'[,，]')).first.trim();
    final coverUrl = group.photos.firstOrNull?.coverUrl;
    return DesktopHover(
      builder: (context, hovered) {
        return MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              curve: DesktopMotion.ease,
              transform:
                  hovered && !selected
                      ? Matrix4.translationValues(0, -1, 0)
                      : Matrix4.identity(),
              padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
              decoration: BoxDecoration(
                color:
                    selected
                        ? chipOn
                        : hovered
                        ? glass2
                        : glass,
                borderRadius: BorderRadius.circular(DesktopMetrics.radiusPill),
                border: Border.all(color: selected ? chipOn : line),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipOval(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: DesktopImage(
                        url: coverUrl,
                        cacheWidth: 96,
                        fallbackIcon: DesktopIcons.pin,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: DesktopType.dense(selected ? chipOnFg : fg2),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${group.photoCount}',
                    style: DesktopType.caption(
                      (selected ? chipOnFg : fg2).withValues(alpha: 0.60),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
