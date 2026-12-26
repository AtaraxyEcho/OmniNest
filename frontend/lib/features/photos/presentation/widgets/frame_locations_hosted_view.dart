part of 'frame_locations_view.dart';

/// 移动端地点统一足迹页（对齐原型 Places single-page experience）：
/// 顶部可左右切换的 Hero 卡片（平板 ≥700×521 呈左文右 3D 地球仪分栏） ->
/// 地点搜索框 + 圆图胶囊条 -> 选中地点正文网格与幻灯片直达 ->
/// 下方 TRAVEL ROUTE 编号站点列表。
class _HostedPlacesBody extends ConsumerStatefulWidget {
  const _HostedPlacesBody({
    required this.locations,
    required this.globePins,
    required this.initialLocationKey,
    required this.onOpenPhoto,
  });

  final List<_LocationEntry> locations;
  final List<PhotoGlobePin> globePins;
  final String? initialLocationKey;
  final void Function(
    PhotoItem photo,
    List<PhotoItem> scopePhotos,
    String locationKey,
  )
  onOpenPhoto;

  @override
  ConsumerState<_HostedPlacesBody> createState() => _HostedPlacesBodyState();
}

class _HostedPlacesBodyState extends ConsumerState<_HostedPlacesBody> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  late String _activeKey;
  final Map<String, List<PhotoItem>> _loadedPhotosByKey =
      <String, List<PhotoItem>>{};
  final Map<String, bool> _hasMoreByKey = <String, bool>{};
  final Map<String, int> _nextPageByKey = <String, int>{};
  final Map<String, Object> _loadErrorsByKey = <String, Object>{};
  final Set<String> _loadingPlaceKeys = <String>{};

  bool get _loadingPlace => _loadingPlaceKeys.contains(_activeKey);

  @override
  void initState() {
    super.initState();
    _activeKey = _pickInitialKey();
    _loadPlacePhotos(_activeKey);
  }

  @override
  void didUpdateWidget(covariant _HostedPlacesBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.locations.any((entry) => entry.name == _activeKey)) {
      _activeKey = _pickInitialKey();
      _loadPlacePhotos(_activeKey);
    }
  }

  String _pickInitialKey() {
    final requested = widget.initialLocationKey;
    if (requested != null &&
        widget.locations.any((entry) => entry.name == requested)) {
      return requested;
    }
    return widget.locations.first.name;
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadPlacePhotos(String key, {bool nextPage = false}) async {
    final page = nextPage ? (_nextPageByKey[key] ?? 0) : 0;
    if (nextPage && _hasMoreByKey[key] == false) return;
    if (!nextPage && _loadedPhotosByKey.containsKey(key)) return;
    if (!_loadingPlaceKeys.add(key)) return;
    if (mounted && key == _activeKey) setState(() {});
    try {
      final result = await ref
          .read(photoRepositoryProvider)
          .listByLocationPage(key, page: page, size: 30);
      if (!mounted) return;
      setState(() {
        final existing = List<PhotoItem>.from(
          _loadedPhotosByKey[key] ?? const <PhotoItem>[],
        );
        final seen = existing.map((p) => p.id).toSet();
        for (final item in result.items) {
          if (seen.add(item.id)) existing.add(item);
        }
        _loadedPhotosByKey[key] = existing;
        _loadErrorsByKey.remove(key);
        _nextPageByKey[key] = result.page + 1;
        _hasMoreByKey[key] = result.hasMore;
      });
    } catch (error) {
      if (mounted) setState(() => _loadErrorsByKey[key] = error);
    } finally {
      _loadingPlaceKeys.remove(key);
      if (mounted) setState(() {});
    }
  }

  void _selectLocation(String key, {bool scrollToTop = false}) {
    if (_activeKey == key) {
      if (scrollToTop && _scrollController.hasClients) {
        unawaited(
          _scrollController.animateTo(
            0,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
          ),
        );
      }
      return;
    }
    OmniHaptic.select();
    setState(() => _activeKey = key);
    _loadPlacePhotos(key);
    if (scrollToTop && _scrollController.hasClients) {
      unawaited(
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  void _stepLocation(int delta) {
    if (widget.locations.length < 2) return;
    final currentIndex = widget.locations.indexWhere(
      (entry) => entry.name == _activeKey,
    );
    final safeIndex = currentIndex < 0 ? 0 : currentIndex;
    final nextIndex =
        (safeIndex + delta + widget.locations.length) % widget.locations.length;
    _selectLocation(widget.locations[nextIndex].name);
  }

  List<DateTime> _sortedPhotoDates(List<PhotoItem> photos) {
    final dates = photos
      .map((photo) => photo.dateTaken ?? photo.createdAt)
      .whereType<DateTime>()
      .toList(growable: false)..sort();
    return dates;
  }

  DateTime? _firstVisitDate(_LocationEntry location) {
    final dates = _sortedPhotoDates(location.photos);
    return dates.firstOrNull;
  }

  String? _visitSummary(AppLocalizations l10n, List<PhotoItem> photos) {
    final dates = _sortedPhotoDates(photos);
    if (dates.isEmpty) return null;

    final first = DateUtils.dateOnly(dates.first);
    final last = DateUtils.dateOnly(dates.last);
    final rangeLabel = _visitRange(photos);
    if (rangeLabel == null) return null;
    return l10n.desktopPhotosTripDays(
      rangeLabel,
      last.difference(first).inDays + 1,
    );
  }

  String? _visitRange(List<PhotoItem> photos) {
    final dates = _sortedPhotoDates(photos);
    if (dates.isEmpty) return null;
    final first = DateUtils.dateOnly(dates.first);
    final last = DateUtils.dateOnly(dates.last);
    final format = DateFormat.MMMd(Localizations.localeOf(context).toString());
    final startLabel = format.format(first);
    return first == last ? startLabel : '$startLabel – ${format.format(last)}';
  }

  String? _coordinateSummary(List<PhotoItem> photos) {
    for (final photo in photos) {
      final latitude = photo.gpsLatitude;
      final longitude = photo.gpsLongitude;
      if (latitude == null || longitude == null) continue;
      if (latitude.abs() <= 0.0001 && longitude.abs() <= 0.0001) continue;
      return _formatCoordinates(latitude, longitude);
    }
    return null;
  }

  String _formatCoordinates(double latitude, double longitude) {
    final latDirection = latitude >= 0 ? 'N' : 'S';
    final lonDirection = longitude >= 0 ? 'E' : 'W';
    return '${latitude.abs().toStringAsFixed(1)}°$latDirection '
        '${longitude.abs().toStringAsFixed(1)}°$lonDirection';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final size = MediaQuery.sizeOf(context);
    final width = size.width;
    final height = size.height;
    final isTablet = ResponsiveBreakpoints.isTabletViewport(size);
    final isWideGlobe = isTablet && height >= 521;
    // 竖屏平板按高宽方向判定，避免 12.9" iPad 竖屏（1024×1366）误落横屏排布。
    final isPortraitTablet = isWideGlobe && width < height;
    final activeIndex = widget.locations.indexWhere(
      (entry) => entry.name == _activeKey,
    );
    final active =
        activeIndex >= 0
            ? widget.locations[activeIndex]
            : widget.locations.first;

    final query = _searchController.text.trim().toLowerCase();
    final filteredLocations =
        query.isEmpty
            ? widget.locations
            : widget.locations
                .where(
                  (entry) =>
                      entry.name.toLowerCase().contains(query) ||
                      entry.displayName.toLowerCase().contains(query),
                )
                .toList(growable: false);

    final activePhotos = _resolvedActivePhotos(active);
    final cover = activePhotos.firstOrNull ?? active.photos.firstOrNull;
    final visitRange = _visitRange(activePhotos);
    final visitSummary = _visitSummary(l10n, activePhotos);
    final activePin =
        widget.globePins.where((pin) => pin.key == active.name).firstOrNull;
    final coordinateSummary =
        activePin == null
            ? _coordinateSummary(activePhotos)
            : _formatCoordinates(activePin.latDeg, activePin.lonDeg);
    final gridColumns = isTablet ? 6 : 3;
    final routeColumns =
        width >= 1100
            ? 3
            : width >= 700
            ? 2
            : 1;
    final hasMore = _hasMoreByKey[active.name] ?? false;
    final orderedLocations =
        widget.locations.asMap().entries.toList()..sort((a, b) {
          final firstDate = _firstVisitDate(a.value);
          final secondDate = _firstVisitDate(b.value);
          if (firstDate == null && secondDate == null) {
            return a.key.compareTo(b.key);
          }
          if (firstDate == null) return 1;
          if (secondDate == null) return -1;
          final byDate = firstDate.compareTo(secondDate);
          return byDate == 0 ? a.key.compareTo(b.key) : byDate;
        });
    final routeLocations = orderedLocations
        .map((entry) => entry.value)
        .toList(growable: false);
    final routeVisitSummaries = <String, String?>{
      for (final location in routeLocations)
        location.name: _visitSummary(l10n, location.photos),
    };

    final coverByKey = <String, ({String? coverUrl, String? coverCacheKey})>{
      for (final loc in widget.locations)
        loc.name: (
          coverUrl:
              loc.photos.firstOrNull?.coverUrl ??
              loc.photos.firstOrNull?.sourceUrl,
          coverCacheKey:
              loc.photos.firstOrNull?.coverCacheKey ??
              loc.photos.firstOrNull?.sourceCacheKey,
        ),
    };
    final enrichedPins = <PhotoGlobePin>[];
    for (final location in routeLocations) {
      final pin =
          widget.globePins
              .where((candidate) => candidate.key == location.name)
              .firstOrNull;
      if (pin == null) continue;
      enrichedPins.add(
        PhotoGlobePin(
          key: pin.key,
          label: pin.label,
          count: pin.count,
          latDeg: pin.latDeg,
          lonDeg: pin.lonDeg,
          coverUrl: coverByKey[pin.key]?.coverUrl,
          coverCacheKey: coverByKey[pin.key]?.coverCacheKey,
        ),
      );
    }

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        // 原型用距底部 600px 的 sentinel 自动拉取下一页，不显示“加载更多”按钮。
        if (notification.metrics.extentAfter < 600 &&
            hasMore &&
            !_loadingPlaceKeys.contains(active.name)) {
          unawaited(_loadPlacePhotos(active.name, nextPage: true));
        }
        return false;
      },
      // 移除随 _activeKey 变化的 ValueKey（避免切换地点销毁重建 Hero/Globe/Chips 状态），
      // 并以 CustomScrollView + SliverGrid 替代 shrinkWrap GridView 恢复虚拟化。
      child: CustomScrollView(
        controller: _scrollController,
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              isTablet ? (width * 0.036).clamp(24.0, 56.0) : 20,
              4,
              isTablet ? (width * 0.036).clamp(24.0, 56.0) : 20,
              0,
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _PlacesHeroCard(
                    locations: widget.locations,
                    activeIndex: activeIndex < 0 ? 0 : activeIndex,
                    active: active,
                    cover: cover,
                    isTablet: isTablet,
                    isWideGlobe: isWideGlobe,
                    isPortraitTablet: isPortraitTablet,
                    visitSummary: visitSummary,
                    coordinateSummary: coordinateSummary,
                    globePins: enrichedPins,
                    onSelectLocation: (key) => _selectLocation(key),
                    onStep: _stepLocation,
                  ),
                  const SizedBox(height: 14),
                  _PlacesSearchField(
                    controller: _searchController,
                    isTablet: isTablet,
                    hintText: l10n.desktopPhotosSearchPlaces,
                    clearLabel: l10n.coreClear,
                    onChanged: () => setState(() {}),
                  ),
                  const SizedBox(height: 12),
                  if (filteredLocations.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        '${l10n.desktopPhotosNoMatchingPlaces} “${_searchController.text.trim()}”',
                        style: TextStyle(
                          fontSize: AppTypography.bodySmall,
                          color: env.inkMuted,
                        ),
                      ),
                    )
                  else
                    _PlaceChipsBar(
                      locations: filteredLocations,
                      activeKey: active.name,
                      isTablet: isTablet,
                      onSelect: (key) => _selectLocation(key),
                    ),
                  const SizedBox(height: 24),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              <String>[
                                l10n.photosTagsPhotoCount(active.totalCount),
                                if (visitRange != null) visitRange,
                              ].join(' · ').toUpperCase(),
                              style: TextStyle(
                                fontSize: AppTypography.labelSmall,
                                letterSpacing: 1.4,
                                fontWeight: FontWeight.w700,
                                color: env.accentInk,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              active.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: AppTypography.serifFamily,
                                fontFamilyFallback:
                                    AppTypography.serifFamilyFallback,
                                fontSize: AppTypography.headlineSmall,
                                height: 1.05,
                                color: env.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (activePhotos.isNotEmpty)
                        Material(
                          color: env.line07,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(color: env.line09),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              ref
                                  .read(photoBrowseScopeProvider.notifier)
                                  .set(
                                    activePhotos,
                                    PhotoBrowseSource.locations,
                                    sourceKey: active.name,
                                  );
                              unawaited(
                                context.push(
                                  '/photos/slideshow',
                                  extra: {
                                    'photos': activePhotos,
                                    'initialIndex': 0,
                                    'initialPhotoId': activePhotos.first.id,
                                    'source': PhotoBrowseSource.locations,
                                    'sourceKey': active.name,
                                  },
                                ),
                              );
                            },
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 38),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.play_arrow_rounded,
                                    size: 16,
                                    color: env.ink,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    l10n.photosPlacesSlideshow,
                                    style: TextStyle(
                                      fontSize: AppTypography.labelSmall,
                                      fontWeight: FontWeight.w600,
                                      color: env.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
          if (_loadingPlace && activePhotos.isEmpty)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: CircularProgressIndicator.adaptive()),
              ),
            )
          else if (activePhotos.isNotEmpty) ...[
            SliverPadding(
              padding: EdgeInsets.symmetric(
                horizontal: isTablet ? (width * 0.036).clamp(24.0, 56.0) : 20,
              ),
              sliver: SliverGrid(
                key: ValueKey('places-grid-${active.name}'),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: gridColumns,
                  crossAxisSpacing: isTablet ? 4 : 3,
                  mainAxisSpacing: isTablet ? 4 : 3,
                ),
                delegate: SliverChildBuilderDelegate((tileContext, index) {
                  final photo = activePhotos[index];
                  return MobileStaggeredItem(
                    index: index,
                    child: PhotoTransitionSourceVisibility(
                      photoId: photo.id,
                      child: GestureDetector(
                        onTap: () {
                          if (photo.hasCover && !photo.isVideo) {
                            PhotoTransitionRegistry.capture(
                              context: tileContext,
                              photoId: photo.id,
                              imageUrl: photo.coverUrl!,
                              cacheKey: photo.coverCacheKey,
                              sourceRadius: 0,
                            );
                          }
                          widget.onOpenPhoto(photo, activePhotos, active.name);
                        },
                        child: ColoredBox(
                          color: env.stageSolid,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (photo.hasCover)
                                PhotoThumbImage(
                                  imageUrl: photo.coverUrl!,
                                  cacheKey: photo.coverCacheKey,
                                )
                              else
                                const ColoredBox(
                                  color: FramePalette.placeholder,
                                ),
                              if (photo.isVideo)
                                Positioned(
                                  right: 6,
                                  bottom: 6,
                                  child: IgnorePointer(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(
                                          alpha: 0.45,
                                        ),
                                        shape: BoxShape.circle,
                                      ),
                                      child: SizedBox.square(
                                        dimension: 22,
                                        child: Center(
                                          child: OmniIcon(
                                            icon: OmniIcons.play,
                                            size: 11,
                                            filled: true,
                                            color: MobileEnvPalette.dark.ink,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              if (photo.favorite)
                                Positioned(
                                  left: 6,
                                  bottom: 6,
                                  child: IgnorePointer(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Colors.black.withValues(
                                          alpha: 0.4,
                                        ),
                                      ),
                                      child: SizedBox.square(
                                        dimension: 20,
                                        child: Center(
                                          child: OmniIcon(
                                            icon: OmniIcons.heart,
                                            size: 11,
                                            filled: true,
                                            color:
                                                PhotosChromeColors.likedCoral,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }, childCount: activePhotos.length),
              ),
            ),
            if (_loadingPlace)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                    child: CircularProgressIndicator.adaptive(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(env.accent),
                    ),
                  ),
                ),
              ),
          ] else if (_loadErrorsByKey.containsKey(active.name)) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: TextButton.icon(
                    onPressed: () => _loadPlacePhotos(active.name),
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(l10n.coreRetry),
                  ),
                ),
              ),
            ),
          ],
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              isTablet ? (width * 0.036).clamp(24.0, 56.0) : 20,
              26,
              isTablet ? (width * 0.036).clamp(24.0, 56.0) : 20,
              MediaQuery.paddingOf(context).bottom + 96,
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.photosPlacesRouteTitle.toUpperCase(),
                    style: TextStyle(
                      fontSize: AppTypography.labelSmall,
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.w700,
                      color: env.inkMuted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _PlacesRouteGrid(
                    locations: routeLocations,
                    activeKey: active.name,
                    columns: routeColumns,
                    visitSummaries: routeVisitSummaries,
                    onSelect: (key) => _selectLocation(key, scrollToTop: true),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<PhotoItem> _resolvedActivePhotos(_LocationEntry active) {
    final loaded = _loadedPhotosByKey[active.name];
    if (loaded == null || loaded.isEmpty) {
      return active.photos;
    }
    return loaded;
  }
}

/// Places 搜索框（对齐原型 `.mph-search`）：46/50dp 高度、16px 输入字、
/// 聚焦时只提升边框，不引入 Material 默认内嵌描边。
class _PlacesSearchField extends StatefulWidget {
  const _PlacesSearchField({
    required this.controller,
    required this.isTablet,
    required this.hintText,
    required this.clearLabel,
    required this.onChanged,
  });

  final TextEditingController controller;
  final bool isTablet;
  final String hintText;
  final String clearLabel;
  final VoidCallback onChanged;

  @override
  State<_PlacesSearchField> createState() => _PlacesSearchFieldState();
}

class _PlacesSearchFieldState extends State<_PlacesSearchField> {
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode()..addListener(_onFocusChanged);
  }

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _focusNode
      ..removeListener(_onFocusChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final field = AnimatedContainer(
      duration: MotionToken.reduced(context, MotionToken.normal),
      curve: Curves.easeOut,
      height: widget.isTablet ? 50 : 46,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: env.line07,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _focusNode.hasFocus ? env.accentInk : env.line10,
        ),
      ),
      child: Row(
        children: [
          OmniIcon(icon: OmniIcons.search, size: 16, color: env.inkMuted),
          const SizedBox(width: 9),
          Expanded(
            child: TextField(
              controller: widget.controller,
              focusNode: _focusNode,
              onChanged: (_) => widget.onChanged(),
              cursorColor: env.accentInk,
              textAlignVertical: TextAlignVertical.center,
              style: TextStyle(
                fontSize: AppTypography.bodyLarge,
                color: env.ink,
              ),
              decoration: InputDecoration(
                isCollapsed: true,
                isDense: true,
                constraints: const BoxConstraints(),
                filled: false,
                fillColor: Colors.transparent,
                hoverColor: Colors.transparent,
                hintText: widget.hintText,
                hintStyle: TextStyle(
                  fontSize: AppTypography.bodyLarge,
                  color: env.inkMuted,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          if (widget.controller.text.isNotEmpty)
            IconButton(
              tooltip: widget.clearLabel,
              onPressed: () {
                widget.controller.clear();
                widget.onChanged();
                _focusNode.requestFocus();
              },
              icon: OmniIcon(
                icon: OmniIcons.close,
                size: 14,
                color: env.inkMuted,
              ),
              constraints: const BoxConstraints.tightFor(width: 28, height: 28),
              padding: EdgeInsets.zero,
            ),
        ],
      ),
    );
    if (!widget.isTablet) {
      return field;
    }
    // ListView 会给子项强行传入紧宽度，用 Align + ConstrainedBox 让 560px 上限真正生效。
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: field,
      ),
    );
  }
}

class _PlacesHeroCard extends StatelessWidget {
  const _PlacesHeroCard({
    required this.locations,
    required this.activeIndex,
    required this.active,
    required this.cover,
    required this.isTablet,
    required this.isWideGlobe,
    required this.isPortraitTablet,
    required this.visitSummary,
    required this.coordinateSummary,
    required this.globePins,
    required this.onSelectLocation,
    required this.onStep,
  });

  final List<_LocationEntry> locations;
  final int activeIndex;
  final _LocationEntry active;
  final PhotoItem? cover;
  final bool isTablet;
  final bool isWideGlobe;
  final bool isPortraitTablet;
  final String? visitSummary;
  final String? coordinateSummary;
  final List<PhotoGlobePin> globePins;
  final ValueChanged<String> onSelectLocation;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final coverUrl = cover?.coverUrl ?? cover?.sourceUrl;
    final city = _placeCityName(active.name);
    final region = _placeRegionName(active.name);
    final width = MediaQuery.sizeOf(context).width;
    final visitLabel = visitSummary;
    final heroMinHeight =
        isWideGlobe
            ? 520.0
            : isTablet
            ? 400.0
            : width >= 600
            ? 360.0
            : math.max(250.0, math.min(width * 0.62, 330.0));

    final heroCopy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${l10n.photosFrameNavLocations.toUpperCase()} · '
          '${(activeIndex + 1).toString().padLeft(2, '0')} / '
          '${locations.length.toString().padLeft(2, '0')}',
          style: TextStyle(
            fontSize: AppTypography.labelSmall,
            letterSpacing: 1.6,
            fontWeight: FontWeight.w700,
            color: MobileEnvPalette.dark.white78,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          city.isEmpty ? active.displayName : city,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: AppTypography.serifFamily,
            fontFamilyFallback: AppTypography.serifFamilyFallback,
            fontSize:
                isTablet
                    ? AppTypography.photosPlaceHeroTabletTitle(width)
                    : AppTypography.photosPlaceHeroPhoneTitle(width),
            height: 0.96,
            letterSpacing: -0.5,
            // polarity-stable
            color: Colors.white,
          ),
        ),
        if (region.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            region,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppTypography.bodyMedium,
              color: Colors.white.withValues(alpha: 0.78),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _PlacesMetaPill(
              icon: Icons.image_outlined,
              label: l10n.photosTagsPhotoCount(active.totalCount),
            ),
            if (visitLabel != null)
              _PlacesMetaPill(
                icon: Icons.access_time_rounded,
                label: visitLabel,
              ),
            if (coordinateSummary != null)
              _PlacesMetaPill(
                icon: Icons.place_outlined,
                label: coordinateSummary!,
              ),
          ],
        ),
      ],
    );

    final steppers = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _HeroRoundButton(
          icon: Icons.chevron_left_rounded,
          tooltip: l10n.photosPrevPhoto,
          onTap: () => onStep(-1),
        ),
        const SizedBox(width: 8),
        _HeroRoundButton(
          icon: Icons.chevron_right_rounded,
          tooltip: l10n.photosNextPhoto,
          onTap: () => onStep(1),
        ),
      ],
    );

    final dots = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < locations.length; i++) ...[
          if (i > 0) const SizedBox(width: 5),
          AnimatedContainer(
            duration: MotionToken.reduced(context, MotionToken.placesDotSlide),
            width: i == activeIndex ? 20 : 6,
            height: 6,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(3),
              color:
                  i == activeIndex
                      ? MobileEnvPalette.dark.accent
                      : MobileEnvPalette.dark.line25,
            ),
          ),
        ],
      ],
    );

    final radius = BorderRadius.circular(isTablet ? 30 : 26);
    final animatedHeroCopy = AnimatedSwitcher(
      duration: MotionToken.reduced(context, MotionToken.placesHeroCopyEnter),
      switchInCurve: MotionToken.easeOutMobile,
      layoutBuilder: excludeExitingSemanticsStack,
      transitionBuilder:
          (child, animation) => FadeTransition(
            opacity: animation,
            alwaysIncludeSemantics: true,
            child: SlideTransition(
              position: animation.drive(
                Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero),
              ),
              child: child,
            ),
          ),
      child: KeyedSubtree(key: ValueKey(active.name), child: heroCopy),
    );

    Widget buildGlobe(double availableWidth) {
      final globeSize =
          isPortraitTablet
              ? math.min(availableWidth * 0.56, 380.0).clamp(240.0, 380.0)
              : math.min(availableWidth, 560.0).clamp(280.0, 560.0);
      return PhotoPlacesGlobe(
        pins: globePins,
        selectedPinKey: active.name,
        onSelectPin: onSelectLocation,
        height: globeSize,
        transparentStage: true,
      );
    }

    Widget buildGlobeForWidth(double availableWidth) {
      final globeSize =
          isPortraitTablet
              ? math.min(availableWidth * 0.56, 380.0).clamp(240.0, 380.0)
              : math.min(availableWidth, 560.0).clamp(280.0, 560.0);
      return SizedBox(
        height: globeSize + 70,
        child: buildGlobe(availableWidth),
      );
    }

    return GestureDetector(
      onHorizontalDragEnd:
          isWideGlobe
              ? null
              : (details) {
                final v = details.primaryVelocity ?? 0;
                if (v < -160) onStep(1);
                if (v > 160) onStep(-1);
              },
      child: ClipRRect(
        borderRadius: radius,
        child: Container(
          constraints: BoxConstraints(minHeight: heroMinHeight),
          decoration: BoxDecoration(
            color:
                isWideGlobe ? PhotosChromeColors.globeBackdrop : env.stageSolid,
            borderRadius: radius,
          ),
          child: Stack(
            children: [
              if (cover != null && coverUrl != null && coverUrl.isNotEmpty)
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: AnimatedSwitcher(
                      duration: MotionToken.reduced(
                        context,
                        MotionToken.placesHeroImageEnter,
                      ),
                      switchInCurve: MotionToken.easeOutMobile,
                      transitionBuilder: (child, animation) {
                        final scale = Tween<double>(
                          begin: 1.12,
                          end: isWideGlobe ? 1.3 : 1.04,
                        ).animate(animation);
                        return FadeTransition(
                          opacity: Tween<double>(
                            begin: 0.35,
                            end: 1,
                          ).animate(animation),
                          child: ScaleTransition(scale: scale, child: child),
                        );
                      },
                      child: SizedBox.expand(
                        key: ValueKey(active.name),
                        child:
                            isWideGlobe
                                ? ImageFiltered(
                                  imageFilter: ImageFilter.blur(
                                    sigmaX: 40,
                                    sigmaY: 40,
                                  ),
                                  child: ColorFiltered(
                                    colorFilter: ColorFilter.mode(
                                      Colors.black.withValues(alpha: 0.55),
                                      BlendMode.darken,
                                    ),
                                    child: PhotoThumbImage(
                                      imageUrl: coverUrl,
                                      cacheKey: cover!.coverCacheKey,
                                    ),
                                  ),
                                )
                                : PhotoThumbImage(
                                  imageUrl: coverUrl,
                                  cacheKey: cover!.coverCacheKey,
                                ),
                      ),
                    ),
                  ),
                ),
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.25),
                          Colors.black.withValues(alpha: 0.12),
                          Colors.black.withValues(alpha: 0.86),
                        ],
                        stops: const [0.0, 0.35, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
              if (isWideGlobe)
                isPortraitTablet
                    ? Padding(
                      padding: const EdgeInsets.fromLTRB(28, 56, 28, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          animatedHeroCopy,
                          if (locations.length > 1) ...[
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: steppers,
                            ),
                          ],
                          const SizedBox(height: 8),
                          LayoutBuilder(
                            builder:
                                (context, constraints) =>
                                    buildGlobeForWidth(constraints.maxWidth),
                          ),
                        ],
                      ),
                    )
                    : Padding(
                      padding: const EdgeInsets.fromLTRB(32, 56, 32, 28),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            flex: 5,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                animatedHeroCopy,
                                if (locations.length > 1) ...[
                                  const SizedBox(height: 18),
                                  steppers,
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 24),
                          Expanded(
                            flex: 6,
                            child: LayoutBuilder(
                              builder:
                                  (context, constraints) =>
                                      buildGlobeForWidth(constraints.maxWidth),
                            ),
                          ),
                        ],
                      ),
                    )
              else
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 14, 22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: dots,
                            ),
                          ),
                          if (locations.length > 1) ...[
                            const SizedBox(width: 12),
                            steppers,
                          ],
                        ],
                      ),
                      SizedBox(height: math.max(36.0, heroMinHeight - 230.0)),
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: animatedHeroCopy,
                      ),
                    ],
                  ),
                ),
              if (isWideGlobe)
                Positioned(
                  top: 26,
                  left: 32,
                  right: 32,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: dots,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlacesMetaPill extends StatelessWidget {
  const _PlacesMetaPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    // 滚动流与 3D 地球同屏期间去除小胶囊 BackdropFilter，改用高对比半透明黑底避免多层重模糊。
    return Container(
      constraints: const BoxConstraints(minHeight: 30),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.62),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.white.withValues(alpha: 0.80)),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: AppTypography.labelSmall,
              fontFeatures: [FontFeature.tabularFigures()],
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroRoundButton extends StatelessWidget {
  const _HeroRoundButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.black.withValues(alpha: 0.56),
        shape: CircleBorder(
          side: BorderSide(color: Colors.white.withValues(alpha: 0.20)),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox.square(
            dimension: 40,
            child: Icon(
              icon,
              size: 22,
              // polarity-stable
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

class _PlaceChipsBar extends StatefulWidget {
  const _PlaceChipsBar({
    required this.locations,
    required this.activeKey,
    required this.isTablet,
    required this.onSelect,
  });

  final List<_LocationEntry> locations;
  final String activeKey;
  final bool isTablet;
  final ValueChanged<String> onSelect;

  @override
  State<_PlaceChipsBar> createState() => _PlaceChipsBarState();
}

class _PlaceChipsBarState extends State<_PlaceChipsBar> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _viewportKey = GlobalKey();
  final Map<String, GlobalKey> _chipKeys = <String, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    _scheduleCenterActive();
  }

  @override
  void didUpdateWidget(covariant _PlaceChipsBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeKey != widget.activeKey ||
        oldWidget.locations != widget.locations ||
        oldWidget.isTablet != widget.isTablet) {
      _scheduleCenterActive();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scheduleCenterActive() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.isTablet || !_scrollController.hasClients) return;
      final viewportContext = _viewportKey.currentContext;
      final chipContext = _chipKeys[widget.activeKey]?.currentContext;
      if (viewportContext == null || chipContext == null) return;
      final viewport = viewportContext.findRenderObject() as RenderBox?;
      final chip = chipContext.findRenderObject() as RenderBox?;
      if (viewport == null || chip == null) return;
      final viewportCenter =
          viewport.localToGlobal(Offset(viewport.size.width / 2, 0)).dx;
      final chipCenter = chip.localToGlobal(Offset(chip.size.width / 2, 0)).dx;
      final target =
          (_scrollController.offset + chipCenter - viewportCenter)
              .clamp(0.0, _scrollController.position.maxScrollExtent)
              .toDouble();
      unawaited(
        _scrollController.animateTo(
          target,
          duration: MotionToken.reduced(context, MotionToken.placesChipScroll),
          curve: MotionToken.easeSmooth,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final children = [
      for (final entry in widget.locations)
        KeyedSubtree(
          key: _chipKeys.putIfAbsent(entry.name, GlobalKey.new),
          child: _PlaceChip(
            entry: entry,
            selected: entry.name == widget.activeKey,
            onTap: () => widget.onSelect(entry.name),
          ),
        ),
    ];

    if (widget.isTablet) {
      return Wrap(spacing: 8, runSpacing: 8, children: children);
    }
    return SingleChildScrollView(
      key: _viewportKey,
      controller: _scrollController,
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _PlaceChip extends StatelessWidget {
  const _PlaceChip({
    required this.entry,
    required this.selected,
    required this.onTap,
  });

  final _LocationEntry entry;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final cover = entry.photos.firstOrNull;
    final coverUrl = cover?.coverUrl ?? cover?.sourceUrl;
    // 对齐原型 photos.css:113：选中城市胶囊使用强调色底 + 深字，而非反转墨色。
    final activeBg = env.accent;
    final activeFg = env.onAccentDeep;
    return Material(
      color: selected ? activeBg : env.surfaceTint,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(99),
        side: BorderSide(color: selected ? Colors.transparent : env.line10),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(99),
        onTap: onTap,
        child: Container(
          height: 44,
          padding: const EdgeInsets.fromLTRB(5, 0, 14, 0),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipOval(
                child: SizedBox.square(
                  dimension: 34,
                  child:
                      cover != null && coverUrl != null && coverUrl.isNotEmpty
                          ? PhotoThumbImage(
                            imageUrl: coverUrl,
                            cacheKey: cover.coverCacheKey,
                          )
                          : ColoredBox(color: env.line15),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _placeCityName(entry.name),
                style: TextStyle(
                  fontSize: AppTypography.bodySmall,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? activeFg : env.ink,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${entry.totalCount}',
                style: TextStyle(
                  fontSize: AppTypography.labelSmall,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color:
                      selected ? activeFg.withValues(alpha: 0.7) : env.inkMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _placeCityName(String name) => name.split(',').first.trim();

String _placeRegionName(String name) =>
    name.split(',').skip(1).join(',').trim();

class _PlacesRouteGrid extends StatelessWidget {
  const _PlacesRouteGrid({
    required this.locations,
    required this.activeKey,
    required this.columns,
    required this.visitSummaries,
    required this.onSelect,
  });

  final List<_LocationEntry> locations;
  final String activeKey;
  final int columns;
  final Map<String, String?> visitSummaries;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final colGap = columns > 1 ? 40.0 : 0.0;
        final itemWidth =
            (constraints.maxWidth - colGap * (columns - 1)) / columns;
        return Wrap(
          spacing: colGap,
          children: [
            for (var i = 0; i < locations.length; i++)
              SizedBox(
                width: itemWidth,
                child: InkWell(
                  onTap: () => onSelect(locations[i].name),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 60),
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: env.line07)),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color:
                                locations[i].name == activeKey
                                    ? env.accent
                                    : Colors.transparent,
                            border: Border.all(
                              width: 1.5,
                              color:
                                  locations[i].name == activeKey
                                      ? env.accent
                                      : env.line25,
                            ),
                          ),
                          child: Text(
                            '${i + 1}',
                            style: TextStyle(
                              fontSize: AppTypography.labelSmall,
                              fontWeight: FontWeight.w700,
                              color:
                                  locations[i].name == activeKey
                                      ? env.onAccent
                                      : env.inkMuted,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _placeCityName(locations[i].name),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: AppTypography.bodyMedium,
                                  fontWeight: FontWeight.w600,
                                  color: env.ink,
                                ),
                              ),
                              Text(
                                visitSummaries[locations[i].name] ??
                                    l10n.photosTagsPhotoCount(
                                      locations[i].totalCount,
                                    ),
                                style: TextStyle(
                                  fontSize: AppTypography.labelSmall,
                                  color: env.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 16,
                          color: env.inkMuted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
