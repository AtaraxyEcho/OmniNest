import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/navigation/photo_transition_registry.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/photos_chrome_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/widgets/animated_switcher_semantics.dart';
import 'package:omninest/core/widgets/env_empty_state.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_state_view.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/features/photos/application/photo_controller.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/features/photos/domain/photo_group.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_empty_view.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_masonry_grid.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_palette.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_places_globe.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_thumb_image.dart';

part 'frame_locations_hosted_view.dart';

/// Frame 地点视图：桌面展示卡片网格 + 单地点瀑布流，移动端展示统一地点足迹页。
class FrameLocationsView extends ConsumerStatefulWidget {
  const FrameLocationsView({
    required this.onOpenPhoto,
    this.onToggleFavorite,
    this.initialLocationKey,
    super.key,
  });

  final ValueChanged<PhotoItem> onOpenPhoto;

  /// null 时隐藏收藏入口（无 activity:write 的角色）。
  final ValueChanged<PhotoItem>? onToggleFavorite;
  final String? initialLocationKey;

  @override
  ConsumerState<FrameLocationsView> createState() => _FrameLocationsViewState();
}

class _FrameLocationsViewState extends ConsumerState<FrameLocationsView> {
  /// 服务端把无 GPS 的照片归到这个桶名，明细匹配必须用同一字面量。
  static const String _unknownLocationKey = '未知位置';

  String? _selectedLocation;
  final TextEditingController _queryController = TextEditingController();
  DateTimeRange? _dateRange;

  PhotoLocationDateRange? get _range =>
      _dateRange == null
          ? null
          : (start: _dateRange!.start, end: _dateRange!.end);

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final selected = await showDateRangePicker(
      context: context,
      initialDateRange: _dateRange,
      firstDate: DateTime(1900),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (!mounted || selected == null) return;
    setState(() => _dateRange = selected);
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hosted = MobileShellScope.isHosted(context);
    final range = _range;
    final groupsAsync = ref.watch(photoLocationGroupsForRangeProvider(range));
    if (groupsAsync.isLoading && !groupsAsync.hasValue) {
      return const Center(child: CircularProgressIndicator());
    }
    final groups = groupsAsync.asData?.value ?? const <PhotoGroup>[];
    final photos =
        ref.watch(photoCenterControllerProvider).asData?.value.visiblePhotos ??
        const <PhotoItem>[];
    final byCity = _groupByCity(photos);
    final locations = <_LocationEntry>[
      for (final group in groups)
        if (group.groupKey.isNotEmpty)
          _LocationEntry(
            name: group.groupKey,
            // 服务端桶名是数据契约，不能本地化；展示名单独取词条。
            displayName:
                group.groupKey == _unknownLocationKey
                    ? l10n.photosLocationsUnknown
                    : group.groupKey,
            totalCount: group.photoCount,
            photos: _resolvePhotos(
              group,
              range == null ? byCity[group.groupKey] : null,
            ),
          ),
    ];
    if (locations.isEmpty && range == null) {
      if (hosted) {
        return ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
          children: [
            EnvEmptyState(
              icon: OmniIcons.pin,
              title: l10n.photosFrameLocationsEmpty,
              message: l10n.photosFrameLocationsEmptyHint,
            ),
          ],
        );
      }
      return FrameEmptyView(
        icon: Icons.place_outlined,
        message: l10n.photosFrameLocationsEmpty,
        hint: l10n.photosFrameLocationsEmptyHint,
      );
    }

    if (hosted) {
      final globePins = <PhotoGlobePin>[
        for (final entry in locations)
          for (final photo in entry.photos)
            if (photo.gpsLatitude != null &&
                photo.gpsLongitude != null &&
                (photo.gpsLatitude!.abs() > 0.0001 ||
                    photo.gpsLongitude!.abs() > 0.0001)) ...[
              PhotoGlobePin(
                key: entry.name,
                label: entry.displayName,
                count: entry.totalCount,
                latDeg: photo.gpsLatitude!,
                lonDeg: photo.gpsLongitude!,
              ),
            ],
      ];
      final uniquePins = <PhotoGlobePin>[];
      final seenKeys = <String>{};
      for (final pin in globePins) {
        if (seenKeys.add(pin.key)) uniquePins.add(pin);
      }
      return _HostedPlacesBody(
        locations: locations,
        globePins: uniquePins,
        initialLocationKey: widget.initialLocationKey,
        onOpenPhoto: (photo, scopePhotos, locationKey) {
          ref
              .read(photoBrowseScopeProvider.notifier)
              .set(
                scopePhotos,
                PhotoBrowseSource.locations,
                sourceKey: locationKey,
              );
          widget.onOpenPhoto(photo);
        },
      );
    }

    final selected = _selectedLocation;
    final entry =
        locations.where((location) => location.name == selected).firstOrNull;
    final query = _queryController.text.trim().toLowerCase();
    final filteredLocations =
        query.isEmpty
            ? locations
            : locations
                .where(
                  (location) =>
                      location.name.toLowerCase().contains(query) ||
                      location.displayName.toLowerCase().contains(query),
                )
                .toList(growable: false);
    if (entry == null) {
      return _LocationGrid(
        locations: filteredLocations,
        queryController: _queryController,
        dateRange: _dateRange,
        onQueryChanged: (_) => setState(() {}),
        onPickDateRange: _pickDateRange,
        onClearDateRange: () => setState(() => _dateRange = null),
        onSelected: (name) => setState(() => _selectedLocation = name),
      );
    }
    // 内层返回语义：地点详情先回地点列表，不直接离开照片模块
    // （页级 PopScope 看不到本视图的私有选中态）。
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        setState(() => _selectedLocation = null);
      },
      child: _LocationDetail(
        locationKey: entry.name,
        displayName: entry.displayName,
        initialPhotos: entry.photos,
        dateRange: _dateRange,
        onBack: () => setState(() => _selectedLocation = null),
        onOpenPhoto: (photo, photos) {
          // 地点视图的浏览/幻灯片范围限定为当前地点的照片，
          // 与影集/时间线的区域隔离语义一致；幻灯片侧对 locations
          // 来源保留子集，不再回退全库替换。
          ref
              .read(photoBrowseScopeProvider.notifier)
              .set(photos, PhotoBrowseSource.locations, sourceKey: entry.name);
          widget.onOpenPhoto(photo);
        },
        onToggleFavorite: widget.onToggleFavorite,
      ),
    );
  }

  /// 按服务端同城口径给窗口内照片建索引：只看 `city`，缺失即未知位置。
  Map<String, List<PhotoItem>> _groupByCity(List<PhotoItem> photos) {
    final groups = <String, List<PhotoItem>>{};
    for (final photo in photos) {
      final city = photo.gpsLocation?['city']?.toString().trim();
      final key = (city == null || city.isEmpty) ? _unknownLocationKey : city;
      (groups[key] ??= <PhotoItem>[]).add(photo);
    }
    return groups;
  }

  /// 明细照片 = 窗口内同城照片 + 服务端预览补齐，按 id 去重。
  List<PhotoItem> _resolvePhotos(PhotoGroup group, List<PhotoItem>? inWindow) {
    final byId = <String, PhotoItem>{
      for (final photo in inWindow ?? const <PhotoItem>[]) photo.id: photo,
    };
    for (final photo in group.photos) {
      byId.putIfAbsent(photo.id, () => photo);
    }
    return byId.values.toList(growable: false);
  }
}

/// 一个地点的展示数据：名称、服务端总张数、可渲染的照片集合。
class _LocationEntry {
  const _LocationEntry({
    required this.name,
    required this.displayName,
    required this.totalCount,
    required this.photos,
  });

  /// 服务端分组键，用于匹配窗口内照片与选中态。
  final String name;

  /// 卡片与详情页展示名，未知地点按当前语言本地化。
  final String displayName;
  final int totalCount;
  final List<PhotoItem> photos;
}

/// 一级页面：地点卡片网格。
class _LocationGrid extends StatelessWidget {
  const _LocationGrid({
    required this.locations,
    required this.queryController,
    required this.dateRange,
    required this.onQueryChanged,
    required this.onPickDateRange,
    required this.onClearDateRange,
    required this.onSelected,
  });

  final List<_LocationEntry> locations;
  final TextEditingController queryController;
  final DateTimeRange? dateRange;
  final ValueChanged<String> onQueryChanged;
  final VoidCallback onPickDateRange;
  final VoidCallback onClearDateRange;
  final ValueChanged<String> onSelected;

  int _columnCountFor(double width) {
    if (width > 1280) return 4;
    if (width > 900) return 3;
    return 2;
  }

  String _formatDateRange(BuildContext context, DateTimeRange range) {
    final localizations = MaterialLocalizations.of(context);
    final start = localizations.formatShortDate(range.start);
    final end = localizations.formatShortDate(range.end);
    return '$start – $end';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: queryController,
                      onChanged: onQueryChanged,
                      textInputAction: TextInputAction.search,
                      style: TextStyle(
                        color: context.env.ink,
                        fontSize: AppTypography.bodyLarge,
                      ),
                      decoration: InputDecoration(
                        hintText: l10n.photosSearchHint,
                        hintStyle: TextStyle(color: context.env.inkMuted),
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          color: context.env.inkMuted,
                        ),
                        suffixIcon:
                            queryController.text.isEmpty
                                ? null
                                : IconButton(
                                  tooltip: l10n.coreClear,
                                  onPressed: () {
                                    queryController.clear();
                                    onQueryChanged('');
                                  },
                                  icon: Icon(
                                    Icons.close_rounded,
                                    color: context.env.inkMuted,
                                  ),
                                ),
                        filled: true,
                        fillColor: context.env.surfaceTint,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: context.env.line10),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: context.env.accentInk),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: l10n.desktopDockDateRange,
                    isSelected: dateRange != null,
                    onPressed: onPickDateRange,
                    icon: Icon(
                      Icons.date_range_rounded,
                      color:
                          dateRange == null
                              ? context.env.inkMuted
                              : context.env.accentInk,
                    ),
                  ),
                ],
              ),
              if (dateRange != null) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: InputChip(
                    avatar: const Icon(Icons.date_range_rounded, size: 18),
                    label: Text(_formatDateRange(context, dateRange!)),
                    onDeleted: onClearDateRange,
                  ),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child:
              locations.isEmpty
                  ? FrameEmptyView(
                    icon: Icons.search_off_rounded,
                    message: l10n.searchEmptyResult,
                  )
                  : LayoutBuilder(
                    builder: (context, constraints) {
                      final columns = _columnCountFor(constraints.maxWidth);
                      final showGlobe =
                          constraints.maxWidth >=
                          ResponsiveBreakpoints.tabletRailStart;
                      final globePins =
                          showGlobe
                              ? _extractGlobePins(locations)
                              : const <PhotoGlobePin>[];
                      if (globePins.isNotEmpty) {
                        return CustomScrollView(
                          slivers: [
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                              sliver: SliverToBoxAdapter(
                                child: PhotoPlacesGlobe(
                                  pins: globePins,
                                  onSelectPin: onSelected,
                                ),
                              ),
                            ),
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                              sliver: SliverGrid(
                                delegate: SliverChildBuilderDelegate((
                                  context,
                                  index,
                                ) {
                                  final entry = locations[index];
                                  return _LocationCard(
                                    name: entry.displayName,
                                    cover: entry.photos.firstOrNull,
                                    countLabel: l10n.photosTagsPhotoCount(
                                      entry.totalCount,
                                    ),
                                    onSelected: () => onSelected(entry.name),
                                  );
                                }, childCount: locations.length),
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: columns,
                                      crossAxisSpacing: 12,
                                      mainAxisSpacing: 12,
                                      childAspectRatio: 1.4,
                                    ),
                              ),
                            ),
                          ],
                        );
                      }
                      return GridView.builder(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: columns,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 1.4,
                        ),
                        itemCount: locations.length,
                        itemBuilder: (context, index) {
                          final entry = locations[index];
                          return _LocationCard(
                            name: entry.displayName,
                            cover: entry.photos.firstOrNull,
                            countLabel: l10n.photosTagsPhotoCount(
                              entry.totalCount,
                            ),
                            onSelected: () => onSelected(entry.name),
                          );
                        },
                      );
                    },
                  ),
        ),
      ],
    );
  }

  /// 从含真实 GPS 坐标的地点照片中提取地球仪锚点，无坐标地点不伪造位置。
  List<PhotoGlobePin> _extractGlobePins(List<_LocationEntry> entries) {
    final pins = <PhotoGlobePin>[];
    for (final entry in entries) {
      for (final photo in entry.photos) {
        final lat = photo.gpsLatitude;
        final lon = photo.gpsLongitude;
        if (lat != null &&
            lon != null &&
            (lat.abs() > 0.0001 || lon.abs() > 0.0001)) {
          pins.add(
            PhotoGlobePin(
              key: entry.name,
              label: entry.displayName,
              count: entry.totalCount,
              latDeg: lat,
              lonDeg: lon,
            ),
          );
          break;
        }
      }
    }
    return pins;
  }
}

/// 单个地点卡片：封面 + 底部地名与张数，悬停轻微放大。
class _LocationCard extends StatefulWidget {
  const _LocationCard({
    required this.name,
    required this.cover,
    required this.countLabel,
    required this.onSelected,
  });

  final String name;
  final PhotoItem? cover;
  final String countLabel;
  final VoidCallback onSelected;

  @override
  State<_LocationCard> createState() => _LocationCardState();
}

class _LocationCardState extends State<_LocationCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.cover;
    final cover = item?.coverUrl ?? item?.sourceUrl;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onSelected,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedScale(
                scale: _hover ? 1.05 : 1,
                duration:
                    MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
                child:
                    item != null && cover != null && cover.isNotEmpty
                        ? PhotoThumbImage(
                          imageUrl: cover,
                          // 缓存键与来源资源对应，避免污染封面/原图的磁盘缓存。
                          cacheKey:
                              cover == item.coverUrl
                                  ? item.coverCacheKey
                                  : item.sourceCacheKey,
                        )
                        : ColoredBox(color: context.frameColors.card),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  color: Colors.black.withValues(alpha: 0.48),
                  padding: const EdgeInsets.fromLTRB(12, 16, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: AppTypography.bodyLarge,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        widget.countLabel,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.60),
                          fontSize: AppTypography.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 二级页面：单地点照片瀑布流，按地点分页加载。
class _LocationDetail extends ConsumerStatefulWidget {
  const _LocationDetail({
    required this.locationKey,
    required this.displayName,
    required this.initialPhotos,
    required this.dateRange,
    required this.onBack,
    required this.onOpenPhoto,
    this.onToggleFavorite,
  });

  final String locationKey;
  final String displayName;
  final List<PhotoItem> initialPhotos;
  final DateTimeRange? dateRange;
  final VoidCallback onBack;
  final void Function(PhotoItem photo, List<PhotoItem> photos) onOpenPhoto;
  final ValueChanged<PhotoItem>? onToggleFavorite;

  @override
  ConsumerState<_LocationDetail> createState() => _LocationDetailState();
}

class _LocationDetailState extends ConsumerState<_LocationDetail> {
  static const int _pageSize = 60;

  final List<PhotoItem> _photos = <PhotoItem>[];
  int _nextPage = 0;
  int _totalCount = 0;
  bool _loading = false;
  bool _hasMore = true;
  bool _failed = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _reset(widget.initialPhotos);
    _loadNextPage();
  }

  @override
  void didUpdateWidget(covariant _LocationDetail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.locationKey != widget.locationKey ||
        oldWidget.dateRange != widget.dateRange) {
      _reset(widget.initialPhotos);
      _loadNextPage();
    }
  }

  void _reset(List<PhotoItem> initialPhotos) {
    _generation++;
    _photos
      ..clear()
      ..addAll(initialPhotos);
    _nextPage = 0;
    _totalCount = initialPhotos.length;
    _loading = false;
    _hasMore = true;
    _failed = false;
  }

  Future<void> _loadNextPage() async {
    if (_loading || !_hasMore) {
      return;
    }
    final generation = _generation;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final page = await ref
          .read(photoRepositoryProvider)
          .listByLocationPage(
            widget.locationKey,
            page: _nextPage,
            size: _pageSize,
            startDate: widget.dateRange?.start,
            endDate: widget.dateRange?.end,
          );
      if (!mounted || generation != _generation) {
        return;
      }
      setState(() {
        if (_nextPage == 0) {
          _photos.clear();
        }
        final existingIds = _photos.map((photo) => photo.id).toSet();
        _photos.addAll(
          page.items.where((photo) => !existingIds.contains(photo.id)),
        );
        _totalCount = page.totalElements;
        _nextPage = page.page + 1;
        _hasMore = page.hasMore;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || generation != _generation) {
        return;
      }
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.metrics.axis == Axis.vertical &&
        notification.metrics.maxScrollExtent > 0 &&
        notification.metrics.pixels >=
            notification.metrics.maxScrollExtent - 480 &&
        !_loading &&
        _hasMore) {
      // 滚动通知发生在布局/绘制阶段，推迟至本帧结束后再触发加载与 setState。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_loadNextPage());
        }
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.frameColors;
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: TextButton.icon(
            onPressed: widget.onBack,
            icon: Icon(Icons.arrow_back_rounded, size: 18, color: colors.sub),
            label: Text(
              l10n.photosLocationsBack,
              style: TextStyle(
                color: colors.sub,
                fontSize: AppTypography.bodyMedium,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                widget.displayName,
                style: TextStyle(
                  fontFamily: FramePalette.serifFamily,
                  fontFamilyFallback: FramePalette.serifFallback,
                  color: colors.ink,
                  fontSize: AppTypography.titleLarge,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                l10n.photosTagsPhotoCount(_totalCount),
                style: TextStyle(
                  color: colors.muted,
                  fontSize: AppTypography.bodySmall,
                ),
              ),
              if (_loading) ...[
                const SizedBox(width: 10),
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.6,
                    color: colors.muted,
                  ),
                ),
              ],
              if (_failed && _photos.isEmpty) ...[
                const SizedBox(width: 10),
                TextButton(
                  onPressed: _loadNextPage,
                  child: Text(l10n.commonRetry),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: FrameMasonryGrid(
              photos: List<PhotoItem>.unmodifiable(_photos),
              onOpenPhoto:
                  (photo) => widget.onOpenPhoto(
                    photo,
                    List<PhotoItem>.unmodifiable(_photos),
                  ),
              onToggleFavorite: widget.onToggleFavorite,
            ),
          ),
        ),
      ],
    );
  }
}
