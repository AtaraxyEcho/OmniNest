import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/gestures.dart'
    show
        GestureBinding,
        PointerCancelEvent,
        PointerDownEvent,
        PointerEvent,
        PointerMoveEvent,
        PointerUpEvent,
        kPrimaryButton;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart'
    show HardwareKeyboard, KeyDownEvent, KeyEvent, LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:omninest/app/desktop/desktop_ambient_hints.dart';
import 'package:omninest/app/desktop_smooth_scroll.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_keyboard_scope.dart';
import 'package:omninest/app/desktop/desktop_import_filter.dart'
    show DesktopImportModule, importExtensionsFor;
import 'package:omninest/app/desktop/desktop_photo_transition.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/providers.dart';
import 'package:omninest/app/session/session_epoch.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_detail_kit.dart';
import 'package:omninest/app/desktop/widgets/desktop_error_view.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/app/desktop/widgets/desktop_skeleton.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
import 'package:omninest/app/desktop/widgets/desktop_glass.dart';
import 'package:omninest/app/desktop/widgets/desktop_media_import_dialog.dart'
    show
        DesktopMediaImportKind,
        DesktopMediaImportSelection,
        showDesktopMediaImportDialog;
import 'package:omninest/app/desktop/widgets/desktop_places_globe.dart';
import 'package:omninest/app/desktop/widgets/desktop_presence.dart';
import 'package:omninest/app/desktop/widgets/desktop_press.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/utils/clipboard_writer.dart';
import 'package:omninest/core/utils/file_size_formatter.dart';
import 'package:omninest/core/utils/image_decode_width.dart';
import 'package:omninest/features/files/media_import_ui.dart'
    show MediaImportButton, MediaImportButtonState, MediaImportCompletionState;
import 'package:omninest/features/files/application/file_browser_controller.dart';
import 'package:omninest/features/files/application/media_import_queue_controller.dart';
import 'package:omninest/features/files/application/media_import_service.dart'
    show MediaImportBatchResult;
import 'package:omninest/features/photos/photo_dashboard.dart';
import 'package:omninest/features/photos/domain/photo_album.dart'
    show PhotoAlbumDetail;
import 'package:omninest/features/photos/domain/photo_share_link.dart';
import 'package:omninest/features/photos/application/photo_display_order_controller.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_share_dialog.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_common_widgets.dart'
    show photoImportNoticeText;

part 'desktop_photos_albums.dart';
part 'desktop_photos_sections.dart';
part 'desktop_photos_justified.dart';
part 'desktop_photos_actions.dart';

/// 桌面相册页（样例 `Photos.tsx`）。
///
/// 三档视图：按日分组的胶片流、收藏、相册架。样例的分组是「等高一排、
/// 按宽高比铺满」的 justified 行——不是固定列网格，这正是它看起来像
/// 相片墙而不是表格的原因。
/// 顺序必须与样例 `Photos.tsx:54` 一致：Library · Albums · Places ·
/// Favorites · Trash。`DesktopSeg` 直接按枚举值顺序渲染，改这里就是改
/// 分类栏的排列。
enum DesktopPhotosTab { library, albums, places, favorites, trash }

typedef _PhotoOrderChanged =
    Future<void> Function(String contextKey, List<String> ids, int movedCount);

DesktopPhotosTab desktopPhotosTabFromSection(String? section) {
  return switch (section) {
    'albums' => DesktopPhotosTab.albums,
    'places' => DesktopPhotosTab.places,
    'favorites' => DesktopPhotosTab.favorites,
    'trash' => DesktopPhotosTab.trash,
    _ => DesktopPhotosTab.library,
  };
}

class DesktopPhotosPage extends ConsumerStatefulWidget {
  const DesktopPhotosPage({
    this.initialTab = DesktopPhotosTab.library,
    this.initialAlbumId,
    this.sectionNavigationToken = 0,
    super.key,
  });

  final DesktopPhotosTab initialTab;
  final String? initialAlbumId;
  final int sectionNavigationToken;

  @override
  ConsumerState<DesktopPhotosPage> createState() => _DesktopPhotosPageState();
}

class _DesktopPhotosPageState extends ConsumerState<DesktopPhotosPage> {
  static const Duration _photosGateTimeout = Duration(milliseconds: 400);

  late DesktopPhotosTab _tab = widget.initialTab;
  final ScrollController _photosScrollController = ScrollController();
  bool _loadingMorePhotos = false;
  final ValueNotifier<bool> _loadingMorePhotosNotifier = ValueNotifier<bool>(
    false,
  );
  bool _morePhotosCheckScheduled = false;
  Timer? _gateTimer;
  bool _gateReleased = false;
  bool _syncedInitialAmbientPhoto = false;
  int? _lastAmbientSessionEpoch;

  // 缓存按日分组、排序结果与格式化日期标签，确保翻页/选中/缩放时
  // `_SliverJustifiedPhotos._cachedLayout` 的 `identical` 校验 100% 命中。
  List<PhotoItem>? _cachedGroupSourcePhotos;
  Map<String, List<String>>? _cachedGroupOrders;
  String? _cachedGroupLocale;
  _PreparedPhotoLibraryGroups? _preparedGroups;

  /// 缩略行高：样例 `.zoom` 的 150–320，默认 210。
  double _density = 210;

  /// 选中的照片 id（样例 `sel: Set<string>`）。只在胶片流与收藏两档生效。
  final Set<String> _selection = <String>{};
  bool _selectionMode = false;
  String? _lastSelectedPhotoId;
  final GlobalKey<MediaImportButtonState> _mediaImportKey =
      GlobalKey<MediaImportButtonState>();
  bool _selectionBusy = false;
  bool _purgingTrash = false;
  final Set<String> _favoriteInFlightIds = <String>{};
  late String? _selectedAlbumId = widget.initialAlbumId;
  DateTime? _lastLoadMoreAttemptAt;
  final Map<String, _PhotoDayHoverState> _dayHoverStates =
      <String, _PhotoDayHoverState>{};

  static const Duration _loadMoreThrottle = Duration(milliseconds: 300);

  _PhotoDayHoverState _hoverStateForDay(String contextKey) =>
      _dayHoverStates.putIfAbsent(contextKey, _PhotoDayHoverState.new);

  bool _isAsyncSettled(AsyncValue<Object?> state) =>
      !(state.isLoading && !state.hasValue);

  @override
  void initState() {
    super.initState();
    _photosScrollController.addListener(_maybeLoadMorePhotos);
    HardwareKeyboard.instance.addHandler(_handlePageKey);
    // 统计眉标（photoDashboardProvider）与照片流（photoListProvider）共享 400ms 联合门控。
    final settled =
        _isAsyncSettled(ref.read(photoDashboardProvider)) &&
        _isAsyncSettled(ref.read(photoListProvider));
    if (settled) {
      _gateReleased = true;
    } else {
      _gateTimer = Timer(_photosGateTimeout, () {
        if (!mounted || _gateReleased) {
          return;
        }
        setState(() => _gateReleased = true);
      });
    }
  }

  @override
  void didUpdateWidget(covariant DesktopPhotosPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.sectionNavigationToken != oldWidget.sectionNavigationToken) {
      if (_tab != widget.initialTab ||
          _selectedAlbumId != widget.initialAlbumId) {
        setState(() {
          _tab = widget.initialTab;
          _selectedAlbumId = widget.initialAlbumId;
        });
      }
    }
  }

  @override
  void dispose() {
    _gateTimer?.cancel();
    for (final state in _dayHoverStates.values) {
      state.dispose();
    }
    _dayHoverStates.clear();
    HardwareKeyboard.instance.removeHandler(_handlePageKey);
    _loadingMorePhotosNotifier.dispose();
    _photosScrollController
      ..removeListener(_maybeLoadMorePhotos)
      ..dispose();
    super.dispose();
  }

  bool _handlePageKey(KeyEvent event) {
    if (!mounted || event is! KeyDownEvent) return false;
    if (_tab != DesktopPhotosTab.library &&
        _tab != DesktopPhotosTab.favorites) {
      return false;
    }
    if (!isDesktopWorkspaceKeyboardReady(context)) return false;

    final hardware = HardwareKeyboard.instance;
    final key = event.logicalKey;
    if ((hardware.isControlPressed || hardware.isMetaPressed) &&
        key == LogicalKeyboardKey.keyA) {
      final items = _visibleSelectablePhotos();
      if (items.isEmpty) return false;
      setState(() {
        _selectionMode = true;
        _selection
          ..clear()
          ..addAll(items.map((item) => item.id));
        _lastSelectedPhotoId = items.last.id;
      });
      _syncPhotoSelectionDetail();
      return true;
    }
    if (key == LogicalKeyboardKey.escape &&
        (_selection.isNotEmpty || _selectionMode)) {
      setState(() {
        _selection.clear();
        _selectionMode = false;
        _lastSelectedPhotoId = null;
      });
      ref.read(desktopShellProvider.notifier).clearDetail();
      return true;
    }
    if ((key == LogicalKeyboardKey.delete ||
            key == LogicalKeyboardKey.backspace) &&
        _selection.isNotEmpty &&
        !_selectionBusy) {
      unawaited(_deleteSelected());
      return true;
    }
    return false;
  }

  List<PhotoItem> _visibleSelectablePhotos() {
    final orders = ref.read(photoDisplayOrderProvider);
    if (_tab == DesktopPhotosTab.favorites) {
      final favs =
          ref.read(photoFavoritesProvider).asData?.value.items ??
          const <PhotoItem>[];
      return applyPhotoDisplayOrder(favs, orders['favorites']);
    }
    final items =
        ref.read(photoListProvider).asData?.value.items ?? const <PhotoItem>[];
    return applyPhotoLibraryDisplayOrder(items, orders);
  }

  void _maybeLoadMorePhotos() {
    if (!mounted ||
        _loadingMorePhotos ||
        !_photosScrollController.hasClients ||
        (_tab != DesktopPhotosTab.library &&
            _tab != DesktopPhotosTab.favorites &&
            _tab != DesktopPhotosTab.trash)) {
      return;
    }
    // 优先做纯数值距离判定，滚出底部 600px 阈值前零 Provider 查询与时间戳分配。
    if (_photosScrollController.position.extentAfter > 600) return;

    if (_tab == DesktopPhotosTab.trash) {
      final center = ref.read(photoCenterControllerProvider).asData?.value;
      if (center == null ||
          !center.hasMoreTrash ||
          center.isLoadingMoreTrash ||
          center.isLoadingTrash) {
        return;
      }
      final now = DateTime.now();
      final lastAttempt = _lastLoadMoreAttemptAt;
      if (lastAttempt != null &&
          now.difference(lastAttempt) < _loadMoreThrottle) {
        return;
      }
      _lastLoadMoreAttemptAt = now;
      _loadingMorePhotos = true;
      _loadingMorePhotosNotifier.value = true;
      unawaited(_loadMoreTrashPage());
      return;
    }

    final favorites = _tab == DesktopPhotosTab.favorites;
    final page =
        ref
            .read(favorites ? photoFavoritesProvider : photoListProvider)
            .asData
            ?.value;
    if (page == null || !page.hasMore) return;

    final now = DateTime.now();
    final lastAttempt = _lastLoadMoreAttemptAt;
    if (lastAttempt != null &&
        now.difference(lastAttempt) < _loadMoreThrottle) {
      return;
    }

    _lastLoadMoreAttemptAt = now;
    _loadingMorePhotos = true;
    _loadingMorePhotosNotifier.value = true;
    unawaited(_loadMorePhotoPage(favorites: favorites));
  }

  Future<void> _loadMoreTrashPage() async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref.read(photoCenterControllerProvider.notifier).loadMoreTrash();
    } on Object catch (error) {
      if (!mounted) return;
      showDesktopToast(
        context,
        failureToast(l10n, l10n.photosTabTrash, error),
        kind: DesktopToastKind.error,
      );
    } finally {
      _loadingMorePhotos = false;
      if (mounted) _loadingMorePhotosNotifier.value = false;
    }
  }

  Future<void> _loadMorePhotoPage({required bool favorites}) async {
    final l10n = AppLocalizations.of(context);
    try {
      if (favorites) {
        await ref.read(photoFavoritesProvider.notifier).loadMore();
      } else {
        await ref.read(photoListProvider.notifier).loadMore();
      }
    } on Object catch (error) {
      if (!mounted) return;
      showDesktopToast(
        context,
        failureToast(l10n, l10n.modulePhotosTitle, error),
        kind: DesktopToastKind.error,
      );
    } finally {
      _loadingMorePhotos = false;
      if (mounted) _loadingMorePhotosNotifier.value = false;
    }
  }

  _PreparedPhotoLibraryGroups _resolvePreparedGroups(
    List<PhotoItem> photos,
    Map<String, List<String>> orders,
    String locale,
  ) {
    final cached = _preparedGroups;
    if (cached != null &&
        identical(_cachedGroupSourcePhotos, photos) &&
        identical(_cachedGroupOrders, orders) &&
        _cachedGroupLocale == locale) {
      return cached;
    }
    final groups = _groupPhotosByDay(photos);
    final dateFormat = DateFormat.yMMMMd(locale);
    final entries = <_PreparedPhotoDayGroup>[];
    final browsePhotos = <PhotoItem>[];
    for (final entry in groups.entries) {
      final contextKey = photoOrderContextForDay(entry.key);
      final ordered = applyPhotoDisplayOrder(entry.value, orders[contextKey]);
      browsePhotos.addAll(ordered);
      final label = entry.key == null ? '—' : dateFormat.format(entry.key!);
      entries.add(
        _PreparedPhotoDayGroup(
          contextKey: contextKey,
          label: label,
          photos: ordered,
          hasCustomOrder: orders.containsKey(contextKey),
        ),
      );
    }
    final next = _PreparedPhotoLibraryGroups(
      days: entries,
      browsePhotos: List<PhotoItem>.unmodifiable(browsePhotos),
    );
    _cachedGroupSourcePhotos = photos;
    _cachedGroupOrders = orders;
    _cachedGroupLocale = locale;
    _preparedGroups = next;
    return next;
  }

  /// ScrollMetricsNotification 防重入锁，避免单帧内高频重复入队回调。
  void _checkForMorePhotosAfterFrame() {
    if (_morePhotosCheckScheduled || _loadingMorePhotos) return;
    _morePhotosCheckScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _morePhotosCheckScheduled = false;
      if (mounted) _maybeLoadMorePhotos();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sessionEpoch = ref.watch(sessionEpochProvider);
    if (_lastAmbientSessionEpoch != sessionEpoch) {
      if (_lastAmbientSessionEpoch != null) {
        unawaited(PhotoGridImagePipeline.instance.clearAllCaches());
      }
      _lastAmbientSessionEpoch = sessionEpoch;
      _syncedInitialAmbientPhoto = false;
    }
    final photoOrders = ref.watch(photoDisplayOrderProvider);
    final dashboardAsync = ref.watch(photoDashboardProvider);
    final dashboard = dashboardAsync.asData?.value;
    final pageAsync = ref.watch(photoListProvider);
    final page = pageAsync.asData?.value;
    if (!_syncedInitialAmbientPhoto && page != null && page.items.isNotEmpty) {
      final firstImage = page.items.where((item) => !item.isVideo).firstOrNull;
      if (firstImage != null) {
        _syncedInitialAmbientPhoto = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          ref
              .read(desktopAmbientHintProvider.notifier)
              .rememberPhotoId(firstImage.id);
        });
      }
    }
    // 按当前活跃 _tab 延迟订阅收藏、相册、地点与回收站，避免首屏并行拉取冗余接口。
    final favoritesAsync =
        _tab == DesktopPhotosTab.favorites
            ? ref.watch(photoFavoritesProvider)
            : null;
    final albumsAsync =
        _tab == DesktopPhotosTab.albums ? ref.watch(photoAlbumsProvider) : null;
    final favorites = favoritesAsync?.asData?.value;
    final albums = albumsAsync?.asData?.value;
    final locationGroupsAsync =
        _tab == DesktopPhotosTab.places
            ? ref.watch(photoLocationGroupsProvider)
            : null;
    final photoCenterAsync =
        _tab == DesktopPhotosTab.trash
            ? ref.watch(photoCenterControllerProvider)
            : null;

    final dashboardLoading =
        dashboardAsync.isLoading && !dashboardAsync.hasValue;
    final pageLoading = pageAsync.isLoading && !pageAsync.hasValue;
    if (!dashboardLoading && !pageLoading && !_gateReleased) {
      _gateReleased = true;
      _gateTimer?.cancel();
      _gateTimer = null;
    }
    final jointGated = !_gateReleased;
    final eyebrowLoading = jointGated || dashboardLoading;
    final libraryLoading = jointGated || (page == null && pageAsync.isLoading);

    final labels = <DesktopPhotosTab, String>{
      DesktopPhotosTab.library: l10n.desktopPhotosLibrary,
      DesktopPhotosTab.places: l10n.photosTabPlaces,
      DesktopPhotosTab.favorites: l10n.photosTabFavorites,
      DesktopPhotosTab.albums: l10n.photosTabAlbums,
      DesktopPhotosTab.trash: l10n.photosTabTrash,
    };

    final supportsSelection =
        _tab == DesktopPhotosTab.library || _tab == DesktopPhotosTab.favorites;
    final selectionActive = _selectionMode || _selection.isNotEmpty;

    return Stack(
      children: [
        Positioned.fill(
          child: NotificationListener<ScrollMetricsNotification>(
            onNotification: (notification) {
              if (notification.depth == 0) {
                _checkForMorePhotosAfterFrame();
              }
              return false;
            },
            child: DesktopSliverPage(
              controller: _photosScrollController,
              scrollStorageKey: const PageStorageKey<String>(
                'desktop-photos-scroll',
              ),
              topPadding: DesktopMetrics.pageTopPaddingCompact,
              // 照片墙每张卡片含解码纹理，适度收紧 cacheExtent 至 360px 避免高速滚轮并发解多屏图。
              scrollCacheExtent: const ScrollCacheExtent.pixels(360),
              slivers: [
                DesktopStickySliver(
                  child: DesktopPageHead(
                    title: l10n.modulePhotosTitle,
                    countLabel:
                        eyebrowLoading
                            ? null
                            : () {
                              final photosCount = dashboard?.totalPhotos ?? 0;
                              final videosCount = dashboard?.totalVideos ?? 0;
                              if (videosCount > 0) {
                                return l10n.desktopPhotosCount(
                                  photosCount,
                                  videosCount,
                                );
                              }
                              return photosCount > 0 ? '$photosCount' : null;
                            }(),
                    sticky: true,
                    actionsRightAlignedWhenWrapped: true,
                    actions: [
                      DesktopSeg<DesktopPhotosTab>(
                        options: DesktopPhotosTab.values,
                        value: _tab,
                        topZone: true,
                        labelOf: (value) => labels[value] ?? '',
                        onChanged: (value) {
                          setState(() {
                            _tab = value;
                            // 无论切到其他 Tab 还是重击「相册」，都退出当前相册详情。
                            _selectedAlbumId = null;
                            // 换分区时清空选中：样例的选中集只作用于当前列表。
                            _selection.clear();
                            _selectionMode = false;
                            _lastSelectedPhotoId = null;
                          });
                          if (_photosScrollController.hasClients &&
                              _photosScrollController.offset > 0) {
                            _photosScrollController.jumpTo(0);
                          }
                          ref.read(desktopShellProvider.notifier).clearDetail();
                          if (value == DesktopPhotosTab.library ||
                              value == DesktopPhotosTab.favorites) {
                            _checkForMorePhotosAfterFrame();
                          }
                          if (value == DesktopPhotosTab.trash) {
                            // 回收站按需取数：进入分区才请求，避免首屏多打一次。
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (mounted) {
                                ref
                                    .read(
                                      photoCenterControllerProvider.notifier,
                                    )
                                    .setFrameView(FrameView.trash);
                              }
                            });
                          }
                        },
                      ),
                    ],
                    secondaryActions: [
                      _importAction(context, l10n),
                      if (supportsSelection && selectionActive) ...[
                        () {
                          final pool =
                              _tab == DesktopPhotosTab.favorites
                                  ? (favorites?.items ?? const <PhotoItem>[])
                                  : (page?.items ?? const <PhotoItem>[]);
                          final allSelected =
                              pool.isNotEmpty &&
                              pool.every(
                                (item) => _selection.contains(item.id),
                              );
                          return DesktopButton(
                            label:
                                allSelected
                                    ? l10n.desktopFilesClear
                                    : l10n.filesSelectAll,
                            icon:
                                allSelected
                                    ? DesktopIcons.close
                                    : DesktopIcons.check,
                            variant: DesktopButtonVariant.ghost,
                            topZone: true,
                            onPressed:
                                pool.isEmpty
                                    ? null
                                    : () {
                                      setState(() {
                                        if (allSelected) {
                                          _selection.clear();
                                        } else {
                                          _selection
                                            ..clear()
                                            ..addAll(
                                              pool.map((item) => item.id),
                                            );
                                        }
                                      });
                                      _syncPhotoSelectionDetail();
                                    },
                          );
                        }(),
                      ],
                      if (supportsSelection)
                        DesktopButton(
                          label:
                              selectionActive
                                  ? l10n.photosDone
                                  : l10n.desktopPhotosSelect,
                          icon:
                              selectionActive
                                  ? DesktopIcons.close
                                  : DesktopIcons.check,
                          variant:
                              selectionActive
                                  ? DesktopButtonVariant.primary
                                  : DesktopButtonVariant.soft,
                          subtle: !selectionActive,
                          topZone: true,
                          onPressed: () {
                            setState(() {
                              if (selectionActive) {
                                _selection.clear();
                                _selectionMode = false;
                                _lastSelectedPhotoId = null;
                              } else {
                                _selectionMode = true;
                              }
                            });
                            if (selectionActive) {
                              ref
                                  .read(desktopShellProvider.notifier)
                                  .clearDetail();
                            }
                          },
                        ),
                    ],
                  ),
                ),
                if (_tab == DesktopPhotosTab.library)
                  ..._buildPhotoGroupSlivers(
                    context: context,
                    photos: page?.items ?? const <PhotoItem>[],
                    displayOrders: photoOrders,
                    preparedGroups:
                        (page?.items.isNotEmpty ?? false)
                            ? _resolvePreparedGroups(
                              page!.items,
                              photoOrders,
                              Localizations.localeOf(context).toString(),
                            )
                            : null,
                    loading: libraryLoading,
                    error:
                        page == null && pageAsync.hasError
                            ? errorReason(pageAsync.error!, l10n)
                            : null,
                    onRetry: () => ref.invalidate(photoListProvider),
                    firstHeaderTrailing: _DensitySlider(
                      value: _density,
                      onChanged: (value) => setState(() => _density = value),
                    ),
                    density: _density,
                    selection: _selection,
                    selectionMode: _selectionMode,
                    onActivate:
                        (photo, groupPhotos) => _activatePhoto(
                          photo,
                          groupPhotos,
                          source: PhotoBrowseSource.library,
                        ),
                    onToggleSelect: _toggleSelect,
                    onToggleFavorite:
                        (photo) => unawaited(_toggleSingleFavorite(photo)),
                    onSecondaryTap:
                        (photo, groupPhotos, globalPos) =>
                            _openPhotoContextMenu(
                              photo,
                              groupPhotos,
                              globalPos,
                              source: PhotoBrowseSource.library,
                            ),
                    onInspect:
                        (photo, groupPhotos) => _inspectPhoto(
                          photo,
                          groupPhotos,
                          source: PhotoBrowseSource.library,
                        ),
                    onSelectMany: (items) {
                      setState(() {
                        final ids = items.map((item) => item.id).toSet();
                        final dayIsSelected =
                            ids.isNotEmpty && ids.every(_selection.contains);
                        if (dayIsSelected) {
                          _selection.removeAll(ids);
                        } else {
                          _selection.addAll(ids);
                          if (items.isNotEmpty) {
                            _lastSelectedPhotoId = items.last.id;
                          }
                        }
                      });
                      _syncPhotoSelectionDetail();
                    },
                    onOrderChanged: _savePhotoOrder,
                    onResetOrder: _resetPhotoOrder,
                    hoverStateOf: _hoverStateForDay,
                  )
                else if (_tab == DesktopPhotosTab.favorites &&
                    favorites != null) ...[
                  if (favorites.items.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: DesktopEmpty(
                          icon: DesktopIcons.heart,
                          message: l10n.libraryEmptyFavoritesMessage,
                          large: true,
                        ),
                      ),
                    )
                  else ...[
                    if (photoOrders.containsKey('favorites'))
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: DesktopLink(
                              label: l10n.desktopPhotosResetOrder,
                              onPressed: () => _resetPhotoOrder('favorites'),
                            ),
                          ),
                        ),
                      ),
                    _SliverJustifiedPhotos(
                      photos: applyPhotoDisplayOrder(
                        favorites.items,
                        photoOrders['favorites'],
                      ),
                      targetHeight: 200,
                      selection: _selection,
                      selectionMode: _selectionMode,
                      onActivate:
                          (photo, favoritePhotos) => _activatePhoto(
                            photo,
                            favoritePhotos,
                            source: PhotoBrowseSource.favorites,
                          ),
                      onToggleSelect: _toggleSelect,
                      onToggleFavorite:
                          (photo) => unawaited(_toggleSingleFavorite(photo)),
                      onSecondaryTap:
                          (photo, favoritePhotos, globalPos) =>
                              _openPhotoContextMenu(
                                photo,
                                favoritePhotos,
                                globalPos,
                                source: PhotoBrowseSource.favorites,
                              ),
                      onInspect:
                          (photo, favoritePhotos) => _inspectPhoto(
                            photo,
                            favoritePhotos,
                            source: PhotoBrowseSource.favorites,
                          ),
                      orderContext: 'favorites',
                      onOrderChanged: _savePhotoOrder,
                    ),
                  ],
                ] else if (_tab == DesktopPhotosTab.places)
                  locationGroupsAsync!.hasError && !locationGroupsAsync.hasValue
                      ? SliverToBoxAdapter(
                        child: DesktopErrorView(
                          message: errorReason(
                            locationGroupsAsync.error!,
                            l10n,
                          ),
                          onRetry:
                              () => ref.invalidate(photoLocationGroupsProvider),
                        ),
                      )
                      : !locationGroupsAsync.hasValue
                      ? const SliverToBoxAdapter(
                        child: _PlacesLoadingSkeleton(),
                      )
                      : _PlacesSection(
                        groups:
                            locationGroupsAsync.asData?.value ??
                            const <PhotoGroup>[],
                        onOpen:
                            (photo, photos) => _openPhoto(
                              photo,
                              photos,
                              PhotoBrowseSource.locations,
                            ),
                        onToggleFavorite:
                            (photo) => unawaited(_toggleSingleFavorite(photo)),
                      )
                else if (_tab == DesktopPhotosTab.albums &&
                    _selectedAlbumId != null &&
                    !(albums == null && albumsAsync!.hasError))
                  _DesktopAlbumDetail(
                    albumId: _selectedAlbumId!,
                    onBack: () => setState(() => _selectedAlbumId = null),
                    onShare: _shareAlbum,
                    onDelete: _deleteAlbum,
                    onOpenPhoto: _openAlbumPhoto,
                    onOrderChanged: _savePhotoOrder,
                  )
                else if (_tab == DesktopPhotosTab.trash)
                  _TrashSection(
                    state: photoCenterAsync?.asData?.value,
                    loading:
                        photoCenterAsync?.isLoading == true ||
                        photoCenterAsync?.asData?.value.isLoadingTrash == true,
                    error:
                        photoCenterAsync?.hasError == true &&
                                !photoCenterAsync!.hasValue
                            ? errorReason(photoCenterAsync.error!, l10n)
                            : null,
                    onRetry:
                        () => ref.invalidate(photoCenterControllerProvider),
                    onRestore: _restorePhoto,
                    onPurge: _confirmPurgePhoto,
                    purging: _purgingTrash,
                    onPurgeAll: _confirmPurgeAllTrash,
                  )
                else
                  SliverToBoxAdapter(
                    child: switch (_tab) {
                      DesktopPhotosTab.favorites =>
                        favoritesAsync!.hasError
                            ? DesktopErrorView(
                              message: errorReason(favoritesAsync.error!, l10n),
                              onRetry:
                                  () => ref.invalidate(photoFavoritesProvider),
                            )
                            : const DesktopSkeletonPhotoGrid(
                              targetHeight: 200,
                              showGroupHeaders: false,
                            ),
                      DesktopPhotosTab.albums =>
                        albums == null && albumsAsync!.hasError
                            ? DesktopErrorView(
                              message: errorReason(albumsAsync.error!, l10n),
                              onRetry:
                                  () => ref.invalidate(photoAlbumsProvider),
                            )
                            : _AlbumShelf(
                              albums: albums ?? const <PhotoAlbum>[],
                              loading: albums == null && albumsAsync!.isLoading,
                              onOpen: _openAlbum,
                              onCreate: _createAlbum,
                            ),
                      _ => const SizedBox.shrink(),
                    },
                  ),
                SliverToBoxAdapter(
                  child: ValueListenableBuilder<bool>(
                    valueListenable: _loadingMorePhotosNotifier,
                    builder:
                        (context, loadingMore, _) =>
                            loadingMore
                                ? const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 22),
                                  child: Center(
                                    child: DesktopSpinner(
                                      size: 18,
                                      strokeWidth: 2,
                                    ),
                                  ),
                                )
                                : const SizedBox.shrink(),
                  ),
                ),
              ],
            ),
          ),
        ),
        // 样例 `.sel-bar`：底部居中浮层，不占页面流；空选中时滑下淡出。
        Positioned(
          left: 0,
          right: 0,
          bottom: DesktopMetrics.playerBarClearanceFor(
            MediaQuery.sizeOf(context).width,
          ),
          child: _PhotoSelectionOverlay(
            count: _selection.length,
            busy: _selectionBusy,
            onFavorite: _favoriteSelected,
            onAlbum: () => _addSelectedToAlbum(setState),
            onDownload: () => _downloadSelected(setState),
            onDelete: _deleteSelected,
            onClear: () {
              setState(() {
                _selection.clear();
                _selectionMode = false;
                _lastSelectedPhotoId = null;
              });
              ref.read(desktopShellProvider.notifier).clearDetail();
            },
          ),
        ),
      ],
    );
  }

  void _update(VoidCallback fn) => setState(fn);
}

/// 按拍摄日分组，同一天内保持服务端顺序。
Map<DateTime?, List<PhotoItem>> _groupPhotosByDay(List<PhotoItem> items) {
  final groups = <DateTime?, List<PhotoItem>>{};
  for (final item in items) {
    final taken = item.dateTaken ?? item.createdAt;
    final key =
        taken == null ? null : DateTime(taken.year, taken.month, taken.day);
    groups.putIfAbsent(key, () => <PhotoItem>[]).add(item);
  }
  return groups;
}

/// 单日分组悬停联动状态（由组头与同级 `_SliverJustifiedPhotos` 共享，
/// 拆平 `SliverMainAxisGroup` 后依然 100% 保持组头/照片行悬停联动）。
class _PhotoDayHoverState {
  final ValueNotifier<bool> hovered = ValueNotifier<bool>(false);
  int _depth = 0;

  void enter() {
    if (DesktopScrollMotion.isWheelScrolling) {
      return;
    }
    _depth += 1;
    if (!hovered.value) {
      hovered.value = true;
    }
  }

  void exit() {
    if (_depth > 0) {
      _depth -= 1;
    }
    if (_depth == 0 && hovered.value) {
      hovered.value = false;
    }
  }

  void dispose() {
    hovered.dispose();
  }
}

/// 将照片库拆分为扁平同级 Sliver 列表（移除 `SliverMainAxisGroup` 以避免 Windows
/// `ui::AXTree` 在分组 Sliver 边界产生语义断链），100% 保留按行虚拟化、FLIP 拖拽与悬停联动。
List<Widget> _buildPhotoGroupSlivers({
  required BuildContext context,
  required List<PhotoItem> photos,
  required Map<String, List<String>> displayOrders,
  _PreparedPhotoLibraryGroups? preparedGroups,
  required bool loading,
  required VoidCallback onRetry,
  String? error,
  required double density,
  required Set<String> selection,
  bool selectionMode = false,
  required void Function(PhotoItem photo, List<PhotoItem> photos) onActivate,
  required ValueChanged<PhotoItem> onToggleSelect,
  ValueChanged<PhotoItem>? onToggleFavorite,
  void Function(PhotoItem photo, List<PhotoItem> photos, Offset globalPosition)?
  onSecondaryTap,
  void Function(PhotoItem photo, List<PhotoItem> photos)? onInspect,
  required ValueChanged<List<PhotoItem>> onSelectMany,
  required _PhotoOrderChanged onOrderChanged,
  required Future<void> Function(String contextKey) onResetOrder,
  _PhotoDayHoverState Function(String contextKey)? hoverStateOf,
  Widget? firstHeaderTrailing,
}) {
  final l10n = AppLocalizations.of(context);
  if (error != null) {
    return <Widget>[
      SliverToBoxAdapter(
        child: DesktopErrorView(message: error, onRetry: onRetry),
      ),
    ];
  }
  if (loading || photos.isEmpty) {
    return <Widget>[
      SliverToBoxAdapter(
        child: DesktopSkeletonSwitcher(
          regionId: 'photos-library',
          hasData: photos.isNotEmpty,
          loading: loading,
          skeleton: DesktopSkeletonPhotoGrid(targetHeight: density),
          child: DesktopEmpty(
            icon: DesktopIcons.image,
            message: l10n.desktopHomeEmptyPhotos,
            description: l10n.desktopPhotosEmptyBody,
            large: true,
          ),
        ),
      ),
    ];
  }

  final resolved =
      preparedGroups ??
      () {
        final groups = _groupPhotosByDay(photos);
        final dateFormat = DateFormat.yMMMMd(
          Localizations.localeOf(context).toString(),
        );
        final days = <_PreparedPhotoDayGroup>[];
        final browse = <PhotoItem>[];
        for (final entry in groups.entries) {
          final contextKey = photoOrderContextForDay(entry.key);
          final ordered = applyPhotoDisplayOrder(
            entry.value,
            displayOrders[contextKey],
          );
          browse.addAll(ordered);
          days.add(
            _PreparedPhotoDayGroup(
              contextKey: contextKey,
              label: entry.key == null ? '—' : dateFormat.format(entry.key!),
              photos: ordered,
              hasCustomOrder: displayOrders.containsKey(contextKey),
            ),
          );
        }
        return _PreparedPhotoLibraryGroups(days: days, browsePhotos: browse);
      }();
  final browsePhotos = resolved.browsePhotos;

  return <Widget>[
    _SliverPhotoDayStream(
      days: resolved.days,
      browsePhotos: browsePhotos,
      targetHeight: density,
      selection: selection,
      selectionMode: selectionMode,
      firstHeaderTrailing: firstHeaderTrailing,
      onActivate: onActivate,
      onToggleSelect: onToggleSelect,
      onToggleFavorite: onToggleFavorite,
      onSecondaryTap: onSecondaryTap,
      onInspect: onInspect,
      onSelectMany: onSelectMany,
      onOrderChanged: onOrderChanged,
      onResetOrder: onResetOrder,
      hoverStateOf: hoverStateOf,
    ),
  ];
}

class _PhotoDayHeaderHost extends StatefulWidget {
  const _PhotoDayHeaderHost({
    required this.hoverState,
    required this.ownsHoverState,
    required this.label,
    required this.count,
    required this.selectedCount,
    required this.selectionActive,
    required this.onToggleDay,
    this.onReset,
    this.trailing,
  });

  final _PhotoDayHoverState hoverState;
  final bool ownsHoverState;
  final String label;
  final int count;
  final int selectedCount;
  final bool selectionActive;
  final VoidCallback onToggleDay;
  final VoidCallback? onReset;
  final Widget? trailing;

  @override
  State<_PhotoDayHeaderHost> createState() => _PhotoDayHeaderHostState();
}

class _PhotoDayHeaderHostState extends State<_PhotoDayHeaderHost> {
  @override
  void didUpdateWidget(covariant _PhotoDayHeaderHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ownsHoverState &&
        !identical(oldWidget.hoverState, widget.hoverState)) {
      oldWidget.hoverState.dispose();
    }
  }

  @override
  void dispose() {
    if (widget.ownsHoverState) {
      widget.hoverState.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.basic,
      onEnter: (_) => widget.hoverState.enter(),
      onExit: (_) => widget.hoverState.exit(),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: ValueListenableBuilder<bool>(
          valueListenable: widget.hoverState.hovered,
          builder:
              (context, hovered, _) => _GroupHead(
                label: widget.label,
                count: widget.count,
                selectedCount: widget.selectedCount,
                hovered: hovered,
                selectionActive: widget.selectionActive,
                onToggleDay: widget.onToggleDay,
                onReset: widget.onReset,
                trailing: widget.trailing,
              ),
        ),
      ),
    );
  }
}

class _GroupHead extends StatelessWidget {
  const _GroupHead({
    required this.label,
    required this.count,
    required this.selectedCount,
    required this.hovered,
    required this.selectionActive,
    required this.onToggleDay,
    this.onReset,
    this.trailing,
  });

  final String label;
  final int count;
  final int selectedCount;
  final bool hovered;
  final bool selectionActive;
  final VoidCallback onToggleDay;
  final VoidCallback? onReset;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final l10n = AppLocalizations.of(context);
    final allSelected = count > 0 && selectedCount == count;
    final partiallySelected = selectedCount > 0 && !allSelected;
    final selectionLabel =
        allSelected ? l10n.photosDeselectDay : l10n.photosSelectDay;
    // 样例 `.g-head`：22px 圆形日选择位于日期左侧，悬停整日区块任意照片、
    // 已有选择或开启多选开关时显现；右侧在悬停或有自定义排序时展示重置排序。
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        IgnorePointer(
          ignoring: !(hovered || selectionActive),
          child: AnimatedOpacity(
            opacity: hovered || selectionActive ? 1 : 0,
            duration: DesktopMotion.fast,
            alwaysIncludeSemantics: true,
            child: AnimatedScale(
              scale: hovered || selectionActive ? 1 : 0.8,
              duration: DesktopMotion.soft,
              child: IconButton(
                onPressed: onToggleDay,
                tooltip: selectionLabel,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 22,
                  height: 22,
                ),
                style: IconButton.styleFrom(
                  backgroundColor:
                      allSelected
                          ? skin.accent
                          : partiallySelected
                          ? skin.accentWash(0.3)
                          : Colors.transparent,
                  foregroundColor:
                      allSelected
                          ? skin.accentInk
                          : partiallySelected
                          ? tone.accent
                          : Colors.transparent,
                  side: BorderSide(
                    color:
                        allSelected || partiallySelected
                            ? tone.accent
                            : tone.text3,
                    width: 1.8,
                  ),
                  shape: const CircleBorder(),
                ),
                icon: const Icon(DesktopIcons.check, size: 12),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          label,
          style: DesktopType.displaySm(
            tone.text,
          ).copyWith(shadows: tone.textShadows),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            selectedCount > 0
                ? l10n.photosGroupSelectedCount(selectedCount, count)
                : l10n.photosItemCount(count),
            style: DesktopType.caption(
              tone.text3,
            ).copyWith(shadows: tone.textShadows),
          ),
        ),
        if (onReset != null) ...[
          IgnorePointer(
            ignoring: !(hovered || selectionActive),
            child: AnimatedOpacity(
              opacity: hovered || selectionActive ? 1 : 0,
              duration: DesktopMotion.fast,
              alwaysIncludeSemantics: true,
              child: DesktopLink(
                label: l10n.desktopPhotosResetOrder,
                color: tone.accent,
                shadows: tone.textShadows,
                onPressed: onReset,
              ),
            ),
          ),
          const SizedBox(width: 12),
        ],
        if (trailing != null) trailing!,
      ],
    );
  }
}

class _SizedPhoto {
  const _SizedPhoto({required this.photo, required this.ratio});

  final PhotoItem photo;
  final double ratio;
}

/// 样例 `.solo-note`：单张照片旁的拍摄信息块。
class _SoloNote extends StatelessWidget {
  const _SoloNote({required this.photo});

  final PhotoItem photo;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final camera = <String?>[
      photo.cameraMake,
      photo.cameraModel,
    ].whereType<String>().where((part) => part.trim().isNotEmpty).join(' ');
    final exposure = <String?>[
      photo.aperture,
      photo.shutterSpeed,
      photo.iso == null ? null : 'ISO ${photo.iso}',
    ].whereType<String>().where((part) => part.trim().isNotEmpty).join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l10n.desktopPhotosSingleCapture.toUpperCase(),
          style: DesktopType.eyebrow(
            tone.text3,
          ).copyWith(shadows: tone.textShadows),
        ),
        const SizedBox(height: 4),
        Text(
          photo.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: DesktopType.panelTitle(
            tone.text,
          ).copyWith(shadows: tone.textShadows),
        ),
        if (_placeLabel(photo) case final place?) ...[
          const SizedBox(height: 2),
          Text(
            place,
            style: DesktopType.dense(
              tone.text3,
            ).copyWith(shadows: tone.textShadows),
          ),
        ],
        if (camera.isNotEmpty || exposure.isNotEmpty) ...[
          const SizedBox(height: 12),
          if (camera.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 74,
                    child: Text(
                      l10n.desktopPhotosCamera,
                      style: DesktopType.secondary(
                        tone.text3,
                      ).copyWith(shadows: tone.textShadows),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      camera,
                      style: DesktopType.secondary(
                        tone.text2,
                      ).copyWith(shadows: tone.textShadows),
                    ),
                  ),
                ],
              ),
            ),
          if (exposure.isNotEmpty)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 74,
                  child: Text(
                    l10n.desktopPhotosExposure,
                    style: DesktopType.secondary(
                      tone.text3,
                    ).copyWith(shadows: tone.textShadows),
                  ),
                ),
                Expanded(
                  child: Text(
                    exposure,
                    style: DesktopType.secondary(
                      tone.text2,
                    ).copyWith(shadows: tone.textShadows),
                  ),
                ),
              ],
            ),
        ],
      ],
    );
  }
}

/// 样例照片的 `place`：`gpsLocation` 里第一个可读地名。
String? _placeLabel(PhotoItem photo) {
  final location = photo.gpsLocation;
  if (location == null || location.isEmpty) {
    return null;
  }
  for (final key in const ['name', 'displayName', 'locality', 'city']) {
    final value = location[key];
    if (value is String && value.isNotEmpty) {
      return value;
    }
  }
  return null;
}

/// 缩略图行高滑杆胶囊（样例 `.zoom`）：150–320，默认 210；
/// 采用与全站工具控件同源的 8 态 36px 光学玻璃/哑光胶囊，放置于图库首行右端。
class _DensitySlider extends StatelessWidget {
  const _DensitySlider({required this.value, required this.onChanged});

  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final style = DesktopControlSurfaceStyle.resolve(context, subtle: true);
    final radius = BorderRadius.circular(DesktopMetrics.radiusButton);
    final thumbColor = style.text;
    Widget capsule = Container(
      height: DesktopMetrics.searchBoxHeight,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: style.fill,
        borderRadius: radius,
        border: Border.all(color: style.border),
        boxShadow: style.surfaceShadows,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(DesktopIcons.zoomOut, size: 14, color: style.textMuted),
          const SizedBox(width: 10),
          SizedBox(
            width: 112,
            child: DesktopSlider(
              value: value,
              min: 150,
              max: 320,
              thumbAlwaysVisible: true,
              trackColor: style.textMuted.withValues(alpha: 0.28),
              fillColor: style.accent,
              thumbColor: thumbColor,
              onChanged: (next) => onChanged(next.clamp(150, 320)),
              keyboardStep: 1,
            ),
          ),
          const SizedBox(width: 10),
          Icon(DesktopIcons.zoomIn, size: 14, color: style.textMuted),
        ],
      ),
    );
    // 密度滑块位于 CustomScrollView 内部，严禁套 BackdropFilter，
    // 否则会迫使外层 BackdropGroup 在可见期间每滚动帧对整页滚动区重采样。
    return capsule;
  }
}

/// 缩略图（样例 `.ph`）：选中双内环，按压缩放整张 tile，悬停缩放内层图片。
class _PhotoTile extends StatelessWidget {
  const _PhotoTile({
    super.key,
    required this.photo,
    required this.height,
    this.cacheWidth,
    this.onTap,
    this.onToggleSelect,
    this.onToggleFavorite,
    this.onSecondaryTap,
    this.onInspect,
    this.selected = false,
    this.pressing = false,
    this.dragging = false,
    this.reordering = false,
    this.landed = false,
    this.selectionActive = false,
    this.showCaption = true,
    this.showFavorite = true,
    this.showSelectionControls = true,
  });

  final PhotoItem photo;
  final double height;
  final int? cacheWidth;
  final ValueChanged<PhotoItem>? onTap;
  final ValueChanged<PhotoItem>? onToggleSelect;
  final ValueChanged<PhotoItem>? onToggleFavorite;
  final void Function(PhotoItem photo, Offset globalPosition)? onSecondaryTap;
  final ValueChanged<PhotoItem>? onInspect;
  final bool selected;
  final bool pressing;
  final bool dragging;
  final bool reordering;
  final bool landed;

  /// 已有选中项或开启顶栏多选开关：所有缩略图的勾选圈一起显形。
  final bool selectionActive;
  final bool showCaption;
  final bool showFavorite;
  final bool showSelectionControls;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final radius = selected || dragging ? 12.0 : 10.0;
    return DesktopPhotoAnchor(
      photo: photo,
      borderRadius: radius,
      child: DesktopHover(
        builder: (context, hovered) {
          // 仅在交互/形变态开启外层 ClipRRect；静止滚动态切至 Clip.none 跳过 GPU 模板裁切通道，
          // 圆角由 PhotoGridImage 单次 drawRRect + ImageShader 直接绘出，同时保持树深恒定不卸载 GestureDetector。
          final needsTileClip =
              hovered || selected || dragging || pressing || reordering;
          final innerRadius = selected ? 9.0 : radius;
          final content = DecoratedBox(
            decoration: BoxDecoration(
              color:
                  selected
                      ? skin.accentWash(0.18)
                      : dragging
                      ? Color.lerp(skin.raise2, skin.accent, 0.16)
                      : skin.raise2,
              borderRadius: BorderRadius.circular(radius),
              border:
                  dragging
                      ? Border.all(
                        color: skin.accent.withValues(alpha: 0.5),
                        width: 1.5,
                      )
                      : null,
              boxShadow:
                  pressing
                      ? [
                        BoxShadow(
                          color: skin.accent.withValues(alpha: 0.7),
                          blurRadius: 0,
                          spreadRadius: 3,
                        ),
                      ]
                      : !selected && hovered && !dragging
                      ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.55),
                          offset: const Offset(0, 14),
                          blurRadius: 32,
                          spreadRadius: -14,
                        ),
                      ]
                      : const <BoxShadow>[],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              clipBehavior: needsTileClip ? Clip.antiAlias : Clip.none,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap == null ? null : () => onTap!(photo),
                onSecondaryTapUp:
                    onSecondaryTap == null
                        ? null
                        : (details) =>
                            onSecondaryTap!(photo, details.globalPosition),
                child: SizedBox(
                  height: height,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // 仅在长按提亮时挂载 ColorFiltered（避免常驻 GPU 离屏 saveLayer）；
                      // 网格缩略图直出单 Draw-Call PhotoGridImage，命中内存 LRU 0ms 渲染。
                      () {
                        Widget cover = PhotoGridImage(
                          photoId: photo.id,
                          contentVersion:
                              '${photo.fileNodeId}:${photo.edited ? 1 : 0}:${photo.fileSize}',
                          fallbackUrl: photo.coverUrl,
                          borderRadius: innerRadius,
                          placeholderColor: skin.raise2,
                          cacheWidth: cacheWidth,
                          scrollVelocityOf:
                              () => DesktopScrollMotion.wheelVelocityPxPerSec,
                          scrollActiveListenable:
                              DesktopScrollMotion.wheelScrollingListenable,
                          fallbackBuilder:
                              (context) => ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  innerRadius,
                                ),
                                child: DesktopCover(
                                  url: photo.coverUrl,
                                  kind: DesktopCoverKind.network,
                                  fallbackIcon: DesktopIcons.image,
                                  cacheKey: 'desktop-photo-${photo.id}',
                                  cacheWidth: cacheWidth,
                                ),
                              ),
                        );
                        if (pressing) {
                          cover = ColorFiltered(
                            colorFilter: ColorFilter.matrix(
                              desktopColorMatrix(brightness: 1.06),
                            ),
                            child: cover,
                          );
                        }
                        cover = _LazyPhotoScale(
                          scale:
                              pressing
                                  ? 1
                                  : dragging
                                  ? 1
                                  : selected
                                  ? (hovered ? 0.92 : 0.90)
                                  : reordering
                                  ? 0.97
                                  : hovered
                                  ? (selectionActive ? 1.03 : 1.05)
                                  : 1,
                          duration: DesktopMotion.of(
                            context,
                            pressing
                                ? DesktopMotion.photoReorderPressScale
                                : DesktopMotion.photoTileImageHover,
                          ),
                          curve:
                              pressing
                                  ? DesktopMotion.photoReorderPressCurve
                                  : DesktopMotion.ease,
                          child: cover,
                        );
                        if (!dragging) {
                          return cover;
                        }
                        return AnimatedOpacity(
                          opacity: 0.22,
                          duration: DesktopMotion.of(
                            context,
                            DesktopMotion.photoReorderSourceFade,
                          ),
                          alwaysIncludeSemantics: true,
                          child: cover,
                        );
                      }(),
                      if (!dragging && (selected || hovered))
                        Positioned.fill(
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient:
                                    selected
                                        ? LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            Color.lerp(
                                              Colors.black.withValues(
                                                alpha: 0.28,
                                              ),
                                              skin.accent,
                                              0.22,
                                            )!,
                                            Colors.transparent,
                                          ],
                                          stops: const [0, 0.38],
                                        )
                                        : const LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            Color(0x59000000),
                                            Colors.transparent,
                                            Colors.transparent,
                                            Color(0x80000000),
                                          ],
                                          stops: [0, 0.35, 0.65, 1],
                                        ),
                              ),
                            ),
                          ),
                        ),
                      if (showCaption && !dragging)
                        // 静止态 opacity=0 时 RenderOpacity 跳过绘制层分配，保留标题文本供辅助语义与单测查找。
                        Positioned(
                          left: 12,
                          right: 16,
                          bottom: 10,
                          child: Opacity(
                            opacity: hovered ? 1 : 0,
                            alwaysIncludeSemantics: true,
                            child: Text(
                              photo.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DesktopType.caption(Colors.white),
                            ),
                          ),
                        ),
                      if (showFavorite &&
                          !dragging &&
                          (photo.favorite ||
                              (hovered && onToggleFavorite != null)))
                        // 收藏红心（对齐原型 Photos.tsx:66-71 + polish.css:842）：
                        // 已收藏常驻 #ff3b52 红心，未收藏悬停显现空心白心，固定锚定右上角。
                        Positioned(
                          top: 10,
                          right: 10,
                          child: _PhotoFavoriteButton(
                            favorite: photo.favorite,
                            onTap:
                                onToggleFavorite == null
                                    ? null
                                    : () => onToggleFavorite!(photo),
                          ),
                        ),
                      if (selected && !dragging)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: CustomPaint(
                              key: ValueKey<String>(
                                'desktop-photo-selected-ring-${photo.id}',
                              ),
                              painter: _PhotoSelectionRingPainter(
                                accent: skin.accent,
                              ),
                            ),
                          ),
                        ),
                      if (showSelectionControls &&
                          !dragging &&
                          (hovered || selected || selectionActive))
                        Positioned(
                          top: 10,
                          left: 10,
                          child: _SelectCheck(
                            selected: selected,
                            visible: true,
                            onTap:
                                onToggleSelect == null
                                    ? null
                                    : () => onToggleSelect!(photo),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
          // 恒定树深：点击进入 90ms 长按预览态时绝不通过切换外层包装器卸载重建
          // GestureDetector 与 DesktopCover，避免首次点击手势被中途吞掉。
          final outerScale =
              pressing
                  ? (selected && selectionActive ? 0.955 : 0.975)
                  : landed
                  ? 0.985
                  : 1.0;
          return _LazyPhotoScale(
            scale: outerScale,
            duration: DesktopMotion.of(
              context,
              pressing
                  ? DesktopMotion.photoReorderPressScale
                  : DesktopMotion.soft,
            ),
            curve:
                pressing
                    ? DesktopMotion.photoReorderPressCurve
                    : DesktopMotion.riseCurve,
            child: content,
          );
        },
      ),
    );
  }
}

class _PhotoSelectionRingPainter extends CustomPainter {
  const _PhotoSelectionRingPainter({required this.accent});

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(12);
    final accentRect = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(accentRect.deflate(1.5), radius),
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(accentRect.deflate(5), radius),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_PhotoSelectionRingPainter oldDelegate) =>
      accent != oldDelegate.accent;
}

/// 缩略图左上角的勾选圈（样例 `.check`）：24 圆环，悬停/选中才显形，
/// 选中态换成主色实心并放大到 1.1。
class _SelectCheck extends StatelessWidget {
  const _SelectCheck({
    required this.selected,
    required this.visible,
    required this.onTap,
  });

  final bool selected;
  final bool visible;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    return AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: DesktopMotion.of(context, DesktopMotion.soft),
      alwaysIncludeSemantics: true,
      child: AnimatedScale(
        scale: selected ? 1.1 : 1,
        duration: DesktopMotion.of(context, DesktopMotion.soft),
        curve: DesktopMotion.spring,
        child: Semantics(
          button: true,
          selected: selected,
          label: l10n.desktopPhotosSelect,
          child: GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? skin.accent : const Color(0x26000000),
                border: Border.all(
                  color:
                      selected
                          ? skin.accent
                          : Colors.white.withValues(alpha: 0.85),
                  width: 1.8,
                ),
              ),
              child: Icon(
                DesktopIcons.check,
                size: 14,
                color: selected ? skin.accentInk : Colors.transparent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 底部居中的多选操作条（样例 `.sel-bar`）。
///
/// 退场动画完成后彻底卸载 `_PhotoSelectionBar`，消除空选中状态下常驻的
/// `BackdropFilter.grouped(sigma: 30)` 模糊开销。
class _PhotoSelectionOverlay extends StatefulWidget {
  const _PhotoSelectionOverlay({
    required this.count,
    required this.busy,
    required this.onFavorite,
    required this.onAlbum,
    required this.onDownload,
    required this.onDelete,
    required this.onClear,
  });

  final int count;
  final bool busy;
  final VoidCallback onFavorite;
  final VoidCallback onAlbum;
  final VoidCallback onDownload;
  final VoidCallback onDelete;
  final VoidCallback onClear;

  @override
  State<_PhotoSelectionOverlay> createState() => _PhotoSelectionOverlayState();
}

class _PhotoSelectionOverlayState extends State<_PhotoSelectionOverlay> {
  bool _mountedBar = false;

  @override
  void initState() {
    super.initState();
    _mountedBar = widget.count > 0;
  }

  @override
  void didUpdateWidget(covariant _PhotoSelectionOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.count > 0) {
      _mountedBar = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = widget.count > 0;
    if (!visible && !_mountedBar) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedSlide(
        // 操作条约 52px 高，0.58 的相对位移对应样例的 30px 入场距离。
        offset: visible ? Offset.zero : const Offset(0, 0.58),
        duration: DesktopMotion.of(context, DesktopMotion.pane),
        curve: DesktopMotion.spring,
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: DesktopMotion.of(context, DesktopMotion.pane),
          curve: DesktopMotion.ease,
          alwaysIncludeSemantics: true,
          onEnd: () {
            if (!mounted || widget.count > 0 || !_mountedBar) {
              return;
            }
            setState(() => _mountedBar = false);
          },
          child: Center(
            child: _PhotoSelectionBar(
              count: widget.count,
              busy: widget.busy,
              onFavorite: widget.onFavorite,
              onAlbum: widget.onAlbum,
              onDownload: widget.onDownload,
              onDelete: widget.onDelete,
              onClear: widget.onClear,
            ),
          ),
        ),
      ),
    );
  }
}

class _PhotoSelectionBar extends ConsumerWidget {
  const _PhotoSelectionBar({
    required this.count,
    required this.busy,
    required this.onFavorite,
    required this.onAlbum,
    required this.onDownload,
    required this.onDelete,
    required this.onClear,
  });

  final int count;
  final bool busy;
  final VoidCallback onFavorite;
  final VoidCallback onAlbum;
  final VoidCallback onDownload;
  final VoidCallback onDelete;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final solidSurface =
        LowPerfScope.isSolidSurface(context) ||
        LowPerfScope.disablesBlur(context);
    final bar = DesktopSurfaceContext(
      onCardSurface: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 8, 10, 8),
        decoration: BoxDecoration(
          color: solidSurface ? skin.panelSolid : skin.pop,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: skin.line2),
          boxShadow: skin.shadow,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.filesSelectedCount(count),
              style: DesktopType.denseStrong(
                skin.text,
              ).copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(width: 10),
            DesktopButton(
              label: l10n.photosFavorite,
              icon: DesktopIcons.heart,
              variant: DesktopButtonVariant.ghost,
              onPressed: busy ? null : onFavorite,
            ),
            const SizedBox(width: 4),
            DesktopButton(
              label: l10n.photosAddToAlbum,
              icon: DesktopIcons.album,
              variant: DesktopButtonVariant.ghost,
              onPressed: busy ? null : onAlbum,
            ),
            const SizedBox(width: 4),
            DesktopButton(
              label: l10n.photosDownload,
              icon: DesktopIcons.download,
              variant: DesktopButtonVariant.ghost,
              onPressed: busy ? null : onDownload,
            ),
            const SizedBox(width: 4),
            DesktopButton(
              label: l10n.photosDelete,
              icon: DesktopIcons.trash,
              variant: DesktopButtonVariant.ghost,
              onPressed: busy ? null : onDelete,
            ),
            const SizedBox(width: 4),
            DesktopIconButton(
              icon: DesktopIcons.close,
              tooltip: l10n.desktopPhotosClearSelection,
              onPressed: onClear,
            ),
          ],
        ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child:
          solidSurface
              ? bar
              : BackdropFilter.grouped(
                filterConfig: ImageFilterConfig(
                  ImageFilter.blur(sigmaX: 30, sigmaY: 30),
                ),
                child: bar,
              ),
    );
  }
}

/// 选中项的批量动作（加入相册、下载）。
///
/// 写成 part 里的 extension 而不是塞进 State：主页面的行数已经贴着源码
/// 棘轮（`source_size_baseline.dart`），动作逻辑又只依赖 `_selection` /
/// `ref` / `setState`，放这里语义一样、文件不再膨胀。
extension _PhotoSelectionActions on _DesktopPhotosPageState {
  /// 逐张下载选中照片（样例 `.sel-bar` 的 Download 动作）。
  ///
  /// 每张走系统保存对话框（桌面口径），用户取消即停并按已保存数量收尾。
  /// 列表数据未必带原图地址：`sourceUrl` 为空时直接提示先打开照片，
  /// 而不是拿缩略图地址糊一张降级图下来。
  Future<void> _downloadSelected(void Function(VoidCallback) setState) async {
    final l10n = AppLocalizations.of(context);
    final ids = _selection.toList(growable: false);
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
    final selectedPhotos = ids
        .map((id) => visible[id])
        .whereType<PhotoItem>()
        .toList(growable: false);
    if (selectedPhotos.isEmpty) {
      showDesktopToast(
        context,
        l10n.photosDownloadNeedsOriginal,
        kind: DesktopToastKind.warn,
        icon: DesktopIcons.download,
      );
      return;
    }
    setState(() => _selectionBusy = true);
    var saved = 0;
    final repo = ref.read(photoRepositoryProvider);
    try {
      for (final item in selectedPhotos) {
        if (!mounted) {
          return;
        }
        // 列表不再无条件预签 sourceUrl（或签名可能过期），下载前按需拉取新鲜单图详情。
        var downloadUrl = item.sourceUrl?.trim();
        var sizeBytes = item.fileSize;
        if (downloadUrl == null || downloadUrl.isEmpty) {
          final fresh = await repo.getPhoto(item.id);
          if (!mounted) return;
          downloadUrl = fresh.sourceUrl?.trim();
          sizeBytes = fresh.fileSize;
        }
        if (downloadUrl == null || downloadUrl.isEmpty) {
          continue;
        }
        final ext = item.format.isEmpty ? 'jpg' : item.format.toLowerCase();
        final name = '${item.title}.$ext';
        final path = await resolvePhotoExportPath(suggestedName: name);
        if (!mounted || path == null) {
          break;
        }
        await repo.downloadPhotoFile(
          url: downloadUrl,
          sizeBytes: sizeBytes,
          destinationPath: path,
        );
        if (!mounted) {
          return;
        }
        await deliverPhotoExport(path: path, fileName: name);
        saved++;
      }
      if (!mounted) {
        return;
      }
      if (saved > 0) {
        showDesktopToast(
          context,
          l10n.photosSavedCount(saved),
          icon: DesktopIcons.check,
        );
        setState(() {
          _selection.clear();
          _selectionMode = false;
          _lastSelectedPhotoId = null;
        });
        ref.read(desktopShellProvider.notifier).clearDetail();
      } else {
        showDesktopToast(
          context,
          l10n.photosDownloadNeedsOriginal,
          kind: DesktopToastKind.warn,
          icon: DesktopIcons.download,
        );
      }
    } on Object catch (error) {
      if (!mounted) {
        return;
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

class _PreparedPhotoDayGroup {
  const _PreparedPhotoDayGroup({
    required this.contextKey,
    required this.label,
    required this.photos,
    required this.hasCustomOrder,
  });

  final String contextKey;
  final String label;
  final List<PhotoItem> photos;
  final bool hasCustomOrder;
}

class _PreparedPhotoLibraryGroups {
  const _PreparedPhotoLibraryGroups({
    required this.days,
    required this.browsePhotos,
  });

  final List<_PreparedPhotoDayGroup> days;
  final List<PhotoItem> browsePhotos;
}
