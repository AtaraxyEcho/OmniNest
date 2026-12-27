import 'package:omninest/features/reader/reader_debug_log.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'dart:async';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_thumb_image.dart';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/environment_providers.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/app/theme/app_theme_palette.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_accent.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_palette.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_info_panel.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_panel_host.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_motion_player.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_video_player.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_share_panel.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_viewer_chrome.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_dialogs.dart';
import 'package:omninest/app/theme/feature/photos_colors.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/navigation/navigation_extensions.dart';
import 'package:omninest/core/network/api_url_resolver.dart';
import 'package:omninest/core/services/app_image_cache_policy.dart';
import 'package:omninest/core/utils/image_decode_width.dart';
import 'package:omninest/features/photos/platform/photo_batch_web_download.dart';
import 'package:omninest/core/widgets/app_error_view.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/features/photos/application/photo_controller.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_detail_filmstrip.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_detail_mobile_gestures.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_hosted_chrome.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_viewer_flight.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_viewer_stage_layout.dart';
import 'package:omninest/app/navigation/photo_transition_registry.dart';

/// 桌面端信息侧栏宽度：与幻灯片信息面板及分享侧栏一致。
/// 照片详情/查看器页面
class PhotoDetailPage extends ConsumerWidget {
  const PhotoDetailPage({required this.photoId, super.key});

  final String photoId;

  /// 列表侧已持有的种子数据：浏览范围优先，其次中心列表/收藏/回收站，最后内存缓存。
  ///
  /// 使点击缩略图后立刻用已解码封面渲染查看器，不再阻塞在详情接口上。
  PhotoItem? _resolveSeedPhoto(WidgetRef ref, String photoId) {
    final scope = ref.read(photoBrowseScopeProvider);
    for (final photo in scope.photos) {
      if (photo.id == photoId) {
        return photo;
      }
    }
    final center = ref.read(photoCenterControllerProvider).asData?.value;
    if (center != null) {
      for (final photo in [
        ...center.photos,
        ...center.favorites,
        ...center.trashPhotos,
      ]) {
        if (photo.id == photoId) {
          return photo;
        }
      }
    }
    return ref.read(photoDetailMemoryCacheProvider).get(photoId);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final photoAsync = ref.watch(photoDetailProvider(photoId));
    final seed = _resolveSeedPhoto(ref, photoId);
    final photo = photoAsync.asData?.value ?? seed;
    final hosted = photosHostedForm(context);
    final inTransitionScope =
        PhotoViewerTransitionScope.maybeOf(context) != null;
    // 查看器为沉浸暗色场景（与幻灯片一致）：整页子树强制暗色主题并保留用户选择的强调色与表面模式。
    final appearanceAccent = ref.watch(
      desktopAppearanceProvider.select((value) => value.accent),
    );
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final darkEnv =
        context.env.brightness == Brightness.dark
            ? context.env
            : applyMobileEnvAccent(
              solidSurface ? MobileEnvPalette.darkSolid : MobileEnvPalette.dark,
              appearanceAccent,
            );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Theme(
        data: OmniNestTheme.from(AppThemePalette.dark).withEnvPalette(darkEnv),
        child: PhotoHostedScope(
          child: Scaffold(
            backgroundColor:
                inTransitionScope
                    ? Colors.transparent
                    : hosted
                    ? photoViewerHostedStageColor
                    : context.photosColors.surface,
            body:
                photo != null
                    ? Column(
                      children: [
                        if (photoAsync.hasError)
                          SafeArea(
                            bottom: false,
                            child: MaterialBanner(
                              content: Text(
                                errorReason(photoAsync.error!, l10n),
                              ),
                              actions: [
                                TextButton(
                                  onPressed:
                                      () => ref.invalidate(
                                        photoDetailProvider(photoId),
                                      ),
                                  child: Text(l10n.coreRetry),
                                ),
                              ],
                            ),
                          ),
                        Expanded(child: _PhotoDetailBody(photo: photo)),
                      ],
                    )
                    : photoAsync.when(
                      data: (resolved) => _PhotoDetailBody(photo: resolved),
                      error:
                          (error, stackTrace) => Column(
                            children: [
                              SafeArea(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: IconButton(
                                    tooltip:
                                        AppLocalizations.of(
                                          context,
                                        ).photosBackToPhotos,
                                    onPressed: () => context.popOrGo('/photos'),
                                    icon: const Icon(Icons.arrow_back_rounded),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: AppErrorView(
                                  message: errorReason(error, l10n),
                                  onRetry:
                                      () => ref.invalidate(
                                        photoDetailProvider(photoId),
                                      ),
                                ),
                              ),
                            ],
                          ),
                      loading: () => const AppLoading(),
                    ),
          ),
        ),
      ),
    );
  }
}

class _PhotoDetailBody extends ConsumerStatefulWidget {
  const _PhotoDetailBody({required this.photo});

  final PhotoItem photo;

  @override
  ConsumerState<_PhotoDetailBody> createState() => _PhotoDetailBodyState();
}

/// 中文语境下地点名优先取中文回写字段（与工位查看器口径一致）。
bool _prefersZhLocation(BuildContext context) {
  return Localizations.localeOf(context).languageCode == 'zh';
}

class _PhotoDetailBodyState extends ConsumerState<_PhotoDetailBody> {
  bool get _showInfo => ref.watch(photoInfoPanelVisibleProvider);
  List<PhotoItem> _pages = const <PhotoItem>[];
  late PageController _pageController;
  int _currentPage = 0;
  String? _currentPhotoId;

  /// 查看器生命周期内已移入回收站的照片 id；过滤掉 browseScope 中尚未同步的旧条目防止删图复活。
  final Set<String> _deletedIds = <String>{};

  // 浏览序列与居中列表引用不变时复用解析结果与索引表，避免每次重建都线性扫描。
  List<PhotoItem>? _cachedBrowsePhotos;
  List<PhotoItem>? _cachedCenterPhotos;
  String? _cachedAnchorId;
  Map<String, int> _pageIndexById = const {};

  /// 上次对齐 PageView 的照片 id；仅锚点变化时 jump，避免手势中抢页。
  String? _lastPageAnchorId;

  /// 动态照片长按预览中；松手复位。
  bool _motionHoldPlaying = false;

  /// 动态照片常驻播放开关；点按 LIVE 徽标切换，切页/点播放层复位。
  bool _motionPinnedPlaying = false;

  /// 分享侧栏开合；与幻灯片共用 PhotoSharePanel。
  bool _showSharePanel = false;

  /// 当前页是否处于缩放放大态（scale > 1.01）；为 true 时锁定外层 PageView 滚动。
  bool _isZoomed = false;

  /// 沉浸模式：单击画面切换顶底栏与胶片条显隐。
  bool _chromeVisible = true;

  /// 当前照片的快捷 90° 预览旋转次数（切页自动复位）。
  int _quarterTurns = 0;

  /// 防重入关闭锁：退出定位异步滚动期间屏蔽重复关闭。
  bool _closing = false;

  /// 各页手势舞台状态键，用于退出时读取当前下拉或缩放变换。
  final Map<String, GlobalKey<PhotoDetailGestureStageState>> _stageKeys = {};

  /// 从种子/位图解码拿到的真实宽高比，按 photoId 缓存。
  final Map<String, double> _decodedAspects = {};

  /// 进入飞行期间锁定的照片宽高比，避免详情接口晚到中途改写目标尺寸。
  final Map<String, double> _lockedFlightAspects = {};

  final Set<String> _locationBackfillAttempted = {};

  /// 已触发过详情预取的相邻页，避免往复翻页时重复请求。
  final Set<String> _detailPrefetchAttempted = {};

  /// 恢复全局 ImageCache 字节预算的闭包；查看器退出时必须执行。
  void Function()? _restoreImageCacheBudget;
  late final PhotoInfoPanelVisibleNotifier _infoPanelNotifier;

  @override
  void initState() {
    super.initState();
    _infoPanelNotifier = ref.read(photoInfoPanelVisibleProvider.notifier);
    _pages = _resolveInitialPages();
    final entryIndex = _pages.indexWhere((p) => p.id == widget.photo.id);
    _currentPage = entryIndex < 0 ? 0 : entryIndex;
    _currentPhotoId = _pages[_currentPage].id;
    PhotoTransitionRegistry.setCurrentViewerPhotoId(_currentPhotoId!);
    _pageController = PageController(initialPage: _currentPage);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _ensureImageCacheBudget();
      _backfillLocationIfNeeded(_pages[_currentPage]);
      _precacheNeighbors(_currentPage);
    });
  }

  @override
  void dispose() {
    _restoreImageCacheBudget?.call();
    _restoreImageCacheBudget = null;
    // 退出查看器时异步复位信息面板状态，避免下次打开任意照片直接弹出遮挡画面。
    final infoNotifier = _infoPanelNotifier;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      infoNotifier.close();
    });
    _pageController.dispose();
    super.dispose();
  }

  /// 跨 part 文件的状态更新入口：扩展成员不算 State 实例成员，不能直接调 setState。
  void _updateState(VoidCallback update) {
    if (mounted) {
      setState(update);
    }
  }

  GlobalKey<PhotoDetailGestureStageState> _stageKeyFor(String photoId) {
    return _stageKeys.putIfAbsent(
      photoId,
      () => GlobalKey<PhotoDetailGestureStageState>(
        debugLabel: 'photo-stage-$photoId',
      ),
    );
  }

  double? _resolveStageAspect({
    required PhotoItem photo,
    required int quarterTurns,
    required bool isInFlight,
  }) {
    if (isInFlight && quarterTurns == 0) {
      final locked = _lockedFlightAspects[photo.id];
      if (locked != null) return locked;
    }
    final computed = effectivePhotoAspectRatio(
      width: photo.width,
      height: photo.height,
      orientation: photo.orientation,
      quarterTurns: quarterTurns,
      decodedAspect: _decodedAspects[photo.id],
    );
    if (isInFlight && quarterTurns == 0 && computed != null) {
      _lockedFlightAspects[photo.id] = computed;
    }
    return computed;
  }

  void _recordDecodedAspect(
    String photoId,
    double aspect, {
    required bool isInFlight,
  }) {
    final prev = _decodedAspects[photoId];
    _decodedAspects[photoId] = aspect;
    if (isInFlight) return;
    if (prev == null || (prev - aspect).abs() >= 0.01) {
      _updateState(() {});
    }
  }

  /// 解析进入时的浏览序列：浏览范围优先，回退中心列表，最后退化为单张。
  List<PhotoItem> _resolveInitialPages() {
    final entry = widget.photo;
    final scope = ref.read(photoBrowseScopeProvider);
    if (scope.photos.isNotEmpty && scope.photos.any((p) => p.id == entry.id)) {
      return scope.photos;
    }
    final center =
        ref.read(photoCenterControllerProvider).asData?.value.photos ??
        const <PhotoItem>[];
    if (center.isNotEmpty && center.any((p) => p.id == entry.id)) {
      return center;
    }
    return [entry];
  }

  /// 序列变化（浏览范围/中心列表晚到）时保持当前照片位置并同步分页控制器。
  List<PhotoItem> _resolvePages(
    PhotoBrowseScope browseScope,
    List<PhotoItem> centerPhotos,
  ) {
    final anchorId = _currentPhotoId ?? widget.photo.id;
    final filteredScope =
        _deletedIds.isEmpty
            ? browseScope.photos
            : browseScope.photos
                .where((p) => !_deletedIds.contains(p.id))
                .toList(growable: false);
    if (filteredScope.isNotEmpty &&
        filteredScope.any((p) => p.id == anchorId || p.id == widget.photo.id)) {
      return filteredScope;
    }
    final filteredCenter =
        _deletedIds.isEmpty
            ? centerPhotos
            : centerPhotos
                .where((p) => !_deletedIds.contains(p.id))
                .toList(growable: false);
    if (filteredCenter.isNotEmpty &&
        filteredCenter.any(
          (p) => p.id == anchorId || p.id == widget.photo.id,
        )) {
      return filteredCenter;
    }
    if (_pages.isNotEmpty && _pages.any((p) => !_deletedIds.contains(p.id))) {
      return _pages
          .where((p) => !_deletedIds.contains(p.id))
          .toList(growable: false);
    }
    return [widget.photo];
  }

  void _backfillLocationIfNeeded(PhotoItem photo) {
    if (_locationBackfillAttempted.contains(photo.id)) return;
    _locationBackfillAttempted.add(photo.id);
    if (!photo.hasGps) return;
    final location = photo.gpsLocation;
    if (location != null && location.isNotEmpty) return;
    unawaited(_backfillGeocode(photo.id));
  }

  Future<void> _backfillGeocode(String photoId) async {
    try {
      await ref
          .read(photoCenterControllerProvider.notifier)
          .backfillGeocode(photoId);
      if (!mounted) return;
      ref.invalidate(photoDetailProvider(photoId));
    } on Exception catch (error) {
      if (!mounted) {
        return;
      }
      // 地点反查失败只影响元数据，提示保持通用文案；异常本身留给调试日志。
      readerDebugLog('照片地点反查失败: photoId=$photoId, error=$error');
      showOmniFeedback(
        context,
        AppLocalizations.of(context).photosGeocodeUnavailable,
      );
    }
  }

  /// 相邻页预取：原图/封面按渲染层同键预解码，签名 URL 缺失时预取详情补齐。
  ///
  /// 图片缓存键含 ResizeImage 解码宽度；裸 provider 预取只暖下载/磁盘缓存，
  /// 页面滑入时仍会现场解码。两层宽度须与渐进图层的分支一致：有原图时
  /// 封面按封面档解码，无原图回退时封面按原图档解码。
  void _precacheNeighbors(int index) {
    final widths = viewerDecodeWidths(context);
    for (final neighbor in [index - 1, index + 1]) {
      if (neighbor < 0 || neighbor >= _pages.length) {
        continue;
      }
      final item = _pages[neighbor];
      final sourceUrl = item.sourceUrl;
      final coverUrl = item.coverUrl;
      final hasSource = sourceUrl != null && sourceUrl.isNotEmpty;
      if (hasSource && !item.isVideo) {
        _precacheViewerImage(
          sourceUrl,
          cacheKey: item.sourceCacheKey,
          decodeWidth: widths.source,
        );
      }
      if (coverUrl != null && coverUrl.isNotEmpty) {
        _precacheViewerImage(
          coverUrl,
          cacheKey: item.coverCacheKey,
          decodeWidth: hasSource ? widths.cover : widths.source,
        );
      }
      if (!hasSource) {
        unawaited(_prefetchNeighborDetail(item.id));
      }
    }
  }

  /// 与渲染层同键预解码一张查看器图片，键不匹配的预取不会命中图片缓存。
  void _precacheViewerImage(
    String url, {
    required String cacheKey,
    required int decodeWidth,
  }) {
    precacheImage(
      ResizeImage(
        CachedNetworkImageProvider(url, cacheKey: cacheKey),
        width: decodeWidth,
      ),
      context,
      // 预取失败静默降级：页面可见时仍走常规加载与错误链路。
      onError: (_, _) {},
    );
  }

  /// 无签名原图 URL 的相邻页（首页最近/收藏条带路径）预取详情：
  /// 写入详情内存缓存并按匹配键预解码，页面滑入时经内存缓存种子直出。
  /// 失败静默降级为页面可见时的常规详情加载。
  Future<void> _prefetchNeighborDetail(String photoId) async {
    if (_detailPrefetchAttempted.contains(photoId)) {
      return;
    }
    _detailPrefetchAttempted.add(photoId);
    final widths = viewerDecodeWidths(context);
    final repository = ref.read(photoRepositoryProvider);
    final memoryCache = ref.read(photoDetailMemoryCacheProvider);
    try {
      final detail = await repository.getPhoto(photoId);
      memoryCache.put(detail);
      if (!mounted) {
        return;
      }
      if (detail.isVideo) {
        return;
      }
      final sourceUrl = detail.sourceUrl;
      if (sourceUrl == null || sourceUrl.isEmpty) {
        return;
      }
      _precacheViewerImage(
        sourceUrl,
        cacheKey: detail.sourceCacheKey,
        decodeWidth: widths.source,
      );
    } on Object {
      // 预取属尽力而为：任何失败都不影响相邻页可见后的常规加载。
    }
  }

  // ─── 幻灯片（设计稿 PhotoViewer 内嵌播放模式） ───

  /// 切换到指定页；相邻切换带滑动动画。
  void _goToPage(int index, {bool animate = true}) {
    if (!_pageController.hasClients) return;
    final target = index.clamp(0, _pages.length - 1);
    if (animate) {
      final duration = MotionToken.reduced(context, MotionToken.normal);
      if (duration == Duration.zero) {
        _pageController.jumpToPage(target);
      } else {
        _pageController.animateToPage(
          target,
          duration: duration,
          curve: MotionToken.curve,
        );
      }
    } else {
      _pageController.jumpToPage(target);
    }
  }

  /// 声明查看器解码工作集的缓存预算下限：当前页与两侧相邻预取共约
  /// 3 张原图档 + 3 张封面档位图（按正方形位图保守估算，另留 30% 余量）。
  /// 宽屏平板等档位下若超过平台预算，先抬预算再预取，避免预取互相驱逐、
  /// 回滑时重新解码。
  void _ensureImageCacheBudget() {
    final widths = viewerDecodeWidths(context);
    const bytesPerPixel = 4;
    const workingSetImages = 3;
    const margin = 1.3;
    final bytes =
        (widths.source * widths.source + widths.cover * widths.cover) *
        bytesPerPixel *
        workingSetImages *
        margin;
    _restoreImageCacheBudget = AppImageCachePolicy.ensureMinimumBytes(
      bytes.round(),
    );
  }

  void _setMotionHold(bool playing) {
    if (!mounted || _motionHoldPlaying == playing) return;
    if (playing) {
      // 长按进入动态照片给一次轻触反馈，与原生 Live Photo 一致。
      unawaited(HapticFeedback.lightImpact());
    }
    setState(() => _motionHoldPlaying = playing);
  }

  void _setMotionPinned(bool playing) {
    if (!mounted || _motionPinnedPlaying == playing) return;
    setState(() => _motionPinnedPlaying = playing);
  }

  void _toggleChrome() {
    if (!mounted) return;
    setState(() => _chromeVisible = !_chromeVisible);
  }

  void _setZoomed(bool zoomed) {
    if (!mounted || _isZoomed == zoomed) return;
    setState(() => _isZoomed = zoomed);
  }

  void _rotateCurrentPhoto() {
    if (!mounted) return;
    setState(() => _quarterTurns = (_quarterTurns + 1) % 4);
  }

  void _handleMotionPlayError() {
    if (!mounted) return;
    setState(() {
      _motionHoldPlaying = false;
      _motionPinnedPlaying = false;
    });
    showOmniFeedback(
      context,
      AppLocalizations.of(context).photosMotionPlayFailed,
      severity: OmniFeedbackSeverity.error,
    );
  }

  void _handlePhotoVideoPlayError() {
    if (!mounted) return;
    showOmniFeedback(
      context,
      AppLocalizations.of(context).filesCannotLoadVideo,
      severity: OmniFeedbackSeverity.error,
    );
  }

  /// 当前查看的照片：浏览序列中按下标取，并叠加详情数据的最新值。
  ///
  /// 供回调读取，使用 ref.read；build 内的响应式渲染由调用方另行 watch。
  PhotoItem get _current {
    final base = _pages[_currentPage.clamp(0, _pages.length - 1)];
    return ref.read(photoDetailProvider(base.id)).asData?.value ?? base;
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 700;
    final hosted = photosHostedForm(context);
    final l10n = AppLocalizations.of(context);
    // 响应式解析浏览序列：浏览范围或照片列表晚到时页面集合随之扩展，
    // 当前照片以 id 锚定，不因序列变化丢失位置。
    // 仅订阅 photos 列表本身，避免多选/分页等无关变更重建查看器。
    final browseScope = ref.watch(photoBrowseScopeProvider);
    final centerPhotos =
        ref.watch(
          photoCenterControllerProvider.select(
            (value) => value.asData?.value.photos,
          ),
        ) ??
        const <PhotoItem>[];
    final anchorId = _currentPhotoId ?? widget.photo.id;
    final List<PhotoItem> pages;
    if (identical(browseScope.photos, _cachedBrowsePhotos) &&
        identical(centerPhotos, _cachedCenterPhotos) &&
        anchorId == _cachedAnchorId) {
      pages = _pages;
    } else {
      pages = _resolvePages(browseScope, centerPhotos);
      _cachedBrowsePhotos = browseScope.photos;
      _cachedCenterPhotos = centerPhotos;
      _cachedAnchorId = anchorId;
      _pageIndexById = {for (var i = 0; i < pages.length; i++) pages[i].id: i};
    }
    _pages = pages;
    final index = _pageIndexById[anchorId] ?? -1;
    _currentPage = index < 0 ? 0 : index.clamp(0, pages.length - 1);
    final current = _pages[_currentPage];
    final currentFresh =
        ref.watch(photoDetailProvider(current.id)).asData?.value ?? current;
    // 仅在 id 锚点变化时对齐 PageView，避免手势翻页过程中被 post-frame 抢页。
    if (_lastPageAnchorId != anchorId) {
      _lastPageAnchorId = anchorId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_pageController.hasClients) return;
        if (_pageController.page?.round() != _currentPage) {
          _pageController.jumpToPage(_currentPage);
        }
      });
    }

    final viewportSize = MediaQuery.sizeOf(context);
    final safePadding = MediaQuery.paddingOf(context);
    final safeBottom = safePadding.bottom;
    final isTablet =
        hosted && ResponsiveBreakpoints.isTabletViewport(viewportSize);
    final tabletSideDrawer =
        hosted && isPhotoTabletSideDrawerLayout(viewportSize);
    final tabletPortraitDrawer = isTablet && !tabletSideDrawer;
    final anyPanelOpen = _showInfo || _showSharePanel;
    // 平板横屏展开右侧信息/分享抽屉时照片舞台向左平滑让位，底栏仍可交互；
    // 手机与平板竖屏底部抽屉展开时隐藏底栏，避免两层叠底。
    final actionsVisible =
        (hosted || compact) && (tabletSideDrawer || !anyPanelOpen);
    final stageLayout = PhotoViewerStageLayout.resolve(
      viewportSize: viewportSize,
      safePadding: safePadding,
      isDesktop: !hosted,
      isTablet: isTablet,
      chromeVisible: _chromeVisible,
      hasFilmstrip: _pages.length > 1,
      sidePanelOpen: tabletSideDrawer && anyPanelOpen,
      sidePanelWidth: photoTabletSideDrawerWidth(viewportSize.width),
      bottomPanelOpen: tabletPortraitDrawer && anyPanelOpen,
      bottomPanelHeight: viewportSize.height * 0.56,
    );
    final stagePadding = stageLayout.stagePadding;
    final badgeBottom =
        hosted ? (actionsVisible ? 126.0 : 24.0) + safeBottom : 24 + safeBottom;
    final stageImageRadius = stageLayout.imageRadius;
    final showStageShadow = stageLayout.showStageShadow;
    final date = currentFresh.dateTaken ?? currentFresh.createdAt;
    final viewerTitle =
        currentFresh.locationDisplay(preferZh: _prefersZhLocation(context)) ??
        currentFresh.title;
    final viewerSubtitle =
        date == null
            ? l10n.photosViewerPosition(_currentPage + 1, _pages.length)
            : l10n.photosViewerPositionTime(
              _currentPage + 1,
              _pages.length,
              viewerShortDate(date),
            );

    final isInFlight = PhotoViewerTransitionScope.isInFlightOf(context);
    final chromeAnim = PhotoViewerTransitionScope.chromeOpacityOf(context);

    Widget wrapChromeTransition(Widget chromeChild) {
      if (chromeAnim == null) return chromeChild;
      return FadeTransition(
        opacity: chromeAnim,
        alwaysIncludeSemantics: true,
        child: chromeChild,
      );
    }

    return PopScope<Object?>(
      canPop: !_showInfo && !_showSharePanel,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          return;
        }
        if (_showSharePanel) {
          setState(() => _showSharePanel = false);
          return;
        }
        if (_showInfo) {
          _infoPanelNotifier.close();
        }
      },
      child: Stack(
        children: [
          // 照片舞台：PageView 支持左右滑动切换（信息侧栏以覆盖层滑入，不挤压舞台）。
          // 放大态（scale > 1.01）或转场飞行期间锁定外层滚动，避免与手势冲突。
          Positioned.fill(
            child: PageView.builder(
              controller: _pageController,
              physics:
                  (_isZoomed || isInFlight)
                      ? const NeverScrollableScrollPhysics()
                      : null,
              itemCount: _pages.length,
              onPageChanged: (index) {
                final nextId = _pages[index].id;
                PhotoTransitionRegistry.setCurrentViewerPhotoId(nextId);
                setState(() {
                  _currentPage = index;
                  _currentPhotoId = nextId;
                  _lastPageAnchorId = nextId;
                  _motionHoldPlaying = false;
                  _motionPinnedPlaying = false;
                  _isZoomed = false;
                  _quarterTurns = 0;
                });
                _backfillLocationIfNeeded(_pages[index]);
                _precacheNeighbors(index);
              },
              itemBuilder: (context, index) {
                final base = _pages[index];
                return Consumer(
                  builder: (context, pageRef, _) {
                    // 首页条带等列表项缺签名原图 URL：用相邻页详情预取写入的
                    // 内存缓存作种子，原图可立即走磁盘缓存，不必等详情往返。
                    final seed =
                        pageRef
                            .watch(photoDetailMemoryCacheProvider)
                            .get(base.id) ??
                        base;
                    final item =
                        pageRef
                            .watch(photoDetailProvider(base.id))
                            .asData
                            ?.value ??
                        seed;
                    return _buildPhotoStage(
                      context,
                      item,
                      index,
                      _pages.length,
                      stagePadding: stagePadding,
                      badgeBottom: badgeBottom,
                      imageRadius: stageImageRadius,
                      showStageShadow: showStageShadow,
                      hosted: hosted,
                      compact: compact,
                      onStageTap:
                          tabletSideDrawer && anyPanelOpen
                              ? () {
                                if (_showSharePanel) {
                                  setState(() => _showSharePanel = false);
                                }
                                if (_showInfo) {
                                  _infoPanelNotifier.close();
                                }
                              }
                              : _toggleChrome,
                    );
                  },
                );
              },
            ),
          ),
          // 顶部横幅：平板横屏右侧抽屉展开时水平避让抽屉宽度，避免居中胶囊与右侧按钮被抽屉压住。
          AnimatedPositioned(
            duration: MotionToken.reduced(context, MotionToken.sheetEnter),
            curve: MotionToken.curve,
            top: 0,
            left: 0,
            right:
                tabletSideDrawer && anyPanelOpen
                    ? photoTabletSideDrawerWidth(viewportSize.width) + 14.0
                    : 0,
            child: wrapChromeTransition(
              IgnorePointer(
                ignoring: !_chromeVisible,
                child: AnimatedOpacity(
                  opacity: _chromeVisible ? 1 : 0,
                  duration: MotionToken.reduced(context, MotionToken.fast),
                  alwaysIncludeSemantics: true,
                  child:
                      hosted
                          ? PhotoViewerHostedHeader(
                            title: viewerTitle,
                            subtitle: viewerSubtitle,
                            onBack: () => unawaited(_closeViewer()),
                            onSlideshow: _launchSlideshow,
                          )
                          : PhotoViewerTopBar(
                            photo: currentFresh,
                            onClose: () => unawaited(_closeViewer()),
                            onToggleFavorite:
                                () => unawaited(
                                  _toggleViewerFavorite(currentFresh),
                                ),
                            onDelete: _confirmDelete,
                            onToggleInfo:
                                () =>
                                    ref
                                        .read(
                                          photoInfoPanelVisibleProvider
                                              .notifier,
                                        )
                                        .toggle(),
                            onAddToAlbum:
                                () => _showAddToAlbumDialog(context, ref),
                            onEdit: () {
                              context.push('/photos/${currentFresh.id}/edit');
                            },
                            onRotate: _rotateCurrentPhoto,
                            onSlideshow: _launchSlideshow,
                            onDownload: () => unawaited(_downloadPhoto()),
                            onShare: _openSharePanel,
                            showInfo: _showInfo,
                            compact: compact,
                            countText: '${_currentPage + 1} / ${_pages.length}',
                          ),
                ),
              ),
            ),
          ),
          // 底部胶片条与动作行：信息面板以底部 sheet 呈现时不渲染，避免两层叠底；
          // 平板横屏右侧抽屉展开时底栏同样收拢到左侧舞台居中，不与抽屉重叠。
          if (actionsVisible || (!anyPanelOpen && _pages.length > 1))
            _buildViewerBottomChrome(
              context,
              photo: currentFresh,
              hosted: hosted,
              actionsVisible: actionsVisible,
              safeBottom: safeBottom,
              rightInset:
                  tabletSideDrawer && anyPanelOpen
                      ? photoTabletSideDrawerWidth(viewportSize.width) + 14.0
                      : 0.0,
              chromeAnim: chromeAnim,
            ),
          // 信息侧栏/抽屉：平板横屏右侧抽屉不加整屏黑幕拦截（照片保持清晰且支持点击照片关闭），
          // 手机与非托管工位仍由底层透明幕布承接点击关闭。
          if (_showInfo && !tabletSideDrawer)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _infoPanelNotifier.close(),
              ),
            ),
          PhotoPanelHost(
            visible: _showInfo,
            onClose: () => _infoPanelNotifier.close(),
            child: PhotoInfoPanel(
              photo: currentFresh,
              onShare: _openSharePanel,
            ),
          ),
          // 分享侧栏：与幻灯片共用组件，面板常驻由 visible 驱动动画。
          if (_showSharePanel && !tabletSideDrawer)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _showSharePanel = false),
              ),
            ),
          PhotoSharePanel(
            visible: _showSharePanel,
            photo: currentFresh,
            onDone: () => setState(() => _showSharePanel = false),
          ),
        ],
      ),
    );
  }

  /// 打开分享侧栏；桌面端信息侧栏与其互斥。
  void _openSharePanel() {
    if (ref.read(photoInfoPanelVisibleProvider)) {
      ref.read(photoInfoPanelVisibleProvider.notifier).toggle();
    }
    setState(() => _showSharePanel = true);
  }
}

/// 查看器解码档位与渐进图层：从页面主文件拆出的图片流水线。
///
/// 拆出原因：预取键与渲染键必须逐参数一致，逻辑独立且体量足以单独成段，
/// 主文件保留页面编排与交互状态。

/// 查看器两层图片的解码宽度档位：预取与渲染共用，保证图片缓存键一致。
///
/// 原图层按屏宽 256 步进量化；封面层 128 步进、上限 1024。256 档位避免
/// 最大化/还原时屏宽连续变化反复重解码。
({int source, int cover}) viewerDecodeWidths(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  final dpr = MediaQuery.devicePixelRatioOf(context);
  return (
    source: quantizedDecodeWidth(
      logicalWidth: size.width,
      devicePixelRatio: dpr,
      step: 256,
      min: 512,
      max: 4096,
    ),
    cover: quantizedDecodeWidth(
      logicalWidth: size.width,
      devicePixelRatio: dpr,
      step: 128,
      min: 400,
      max: 1024,
    ),
  );
}

/// 查看器渐进图层：列表封面先亮，原图就绪后淡入覆盖。
///
/// 分页列表项已携带签名 sourceUrl；首页最近/收藏条带的列表项不含
/// sourceUrl，由相邻页详情预取与内存缓存种子补齐。原图按屏宽降采样
/// 解码，避免移动端整幅原图解码卡顿。
///
/// 种子（列表/内存缓存）可能携带已过期的预签名 URL；签名 URL 失败后按
/// 世代后缀重试并作废详情 provider 换取现签地址：CachedNetworkImage 的
/// provider 相等性只看 cacheKey，同 key 的 URL 轮换不会重载已失败的
/// 流，必须换 key 才能重试。
///
/// 解码宽度档位由 [viewerDecodeWidths] 统一提供，相邻页预取与渲染共用，
/// 保证图片缓存键一致，预取才能真正命中已解码位图。
class _ProgressivePhotoImage extends ConsumerStatefulWidget {
  const _ProgressivePhotoImage({
    required this.photo,
    this.seedProvider,
    this.deferSourceImage = false,
    this.onDecodedAspect,
  });

  final PhotoItem photo;

  /// 来源瓦片的同键缓存 ImageProvider，使进入第 0 帧即同步出图。
  final ImageProvider? seedProvider;

  /// 共享元素飞行期间延后挂载高清原图，避免飞行中解码大图或触发清晰度跳变。
  final bool deferSourceImage;

  /// 从已解码位图读取到真实宽高比后回调给舞台锁定几何。
  final ValueChanged<double>? onDecodedAspect;

  @override
  ConsumerState<_ProgressivePhotoImage> createState() =>
      _ProgressivePhotoImageState();
}

class _ProgressivePhotoImageState
    extends ConsumerState<_ProgressivePhotoImage> {
  static const int _maxRetryTicks = 2;

  /// 原图层异步就绪后的短淡入时长；仅异步加载播放，同步缓存命中不播。
  static const Duration _sourceFadeIn = Duration(milliseconds: 220);

  int _retryTick = 0;
  bool _recovering = false;
  ImageStream? _seedStream;
  ImageStreamListener? _seedListener;
  double? _reportedAspect;

  @override
  void initState() {
    super.initState();
    _resolveSeedAspect();
  }

  @override
  void didUpdateWidget(covariant _ProgressivePhotoImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.seedProvider != widget.seedProvider ||
        oldWidget.photo.id != widget.photo.id) {
      _detachSeedListener();
      _reportedAspect = null;
      _resolveSeedAspect();
    }
  }

  @override
  void dispose() {
    _detachSeedListener();
    super.dispose();
  }

  void _detachSeedListener() {
    if (_seedStream != null && _seedListener != null) {
      _seedStream!.removeListener(_seedListener!);
    }
    _seedStream = null;
    _seedListener = null;
  }

  void _resolveSeedAspect() {
    final provider = widget.seedProvider;
    final callback = widget.onDecodedAspect;
    if (provider == null || callback == null) return;
    final stream = provider.resolve(ImageConfiguration.empty);
    final listener = ImageStreamListener((info, synchronousCall) {
      final w = info.image.width;
      final h = info.image.height;
      if (w <= 0 || h <= 0) return;
      final aspect = w / h;
      if (_reportedAspect != null &&
          (_reportedAspect! - aspect).abs() < 0.005) {
        return;
      }
      _reportedAspect = aspect;
      if (synchronousCall) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onDecodedAspect?.call(aspect);
        });
      } else if (mounted) {
        widget.onDecodedAspect?.call(aspect);
      }
    }, onError: (_, _) {});
    _seedStream = stream;
    _seedListener = listener;
    stream.addListener(listener);
  }

  void _handleImageError() {
    if (_recovering || _retryTick >= _maxRetryTicks) {
      return;
    }
    // post-frame 触发，避免图片流回调（可发生于 build 期）中直接改状态。
    _recovering = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _retryTick++;
        _recovering = false;
      });
      // 作废详情取现签 URL；新 URL 配合世代后缀 cacheKey 才会真正重载。
      ref.invalidate(photoDetailProvider(widget.photo.id));
    });
  }

  @override
  Widget build(BuildContext context) {
    final photo = widget.photo;
    final retrySuffix = _retryTick > 0 ? ':r$_retryTick' : '';
    final coverUrl = photo.coverUrl;
    final sourceUrl = photo.sourceUrl;
    final widths = viewerDecodeWidths(context);
    final sourceDecodeWidth = widths.source;
    final coverDecodeWidth = widths.cover;

    final seedProvider = widget.seedProvider;
    final seedLayer =
        seedProvider == null
            ? null
            : Image(
              image: seedProvider,
              fit: BoxFit.contain,
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            );

    if (sourceUrl == null || sourceUrl.isEmpty) {
      if (coverUrl == null || coverUrl.isEmpty) {
        return seedLayer ?? const SizedBox.shrink();
      }
      if (seedLayer == null) {
        return _ViewerNetworkImage(
          imageUrl: coverUrl,
          cacheKey: '${photo.coverCacheKey}$retrySuffix',
          memCacheWidth: sourceDecodeWidth,
          fadeInDuration: _sourceFadeIn,
          onError: _handleImageError,
        );
      }
      return Stack(
        fit: StackFit.expand,
        children: [
          seedLayer,
          if (!widget.deferSourceImage)
            _ViewerNetworkImage(
              imageUrl: coverUrl,
              cacheKey: '${photo.coverCacheKey}$retrySuffix',
              memCacheWidth: sourceDecodeWidth,
              fadeInDuration: _sourceFadeIn,
              transparentWhilePending: true,
              hideError: true,
              onError: _handleImageError,
            ),
        ],
      );
    }

    final hasCover = coverUrl != null && coverUrl.isNotEmpty;
    final hasFallback = seedLayer != null || hasCover;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (seedLayer != null) seedLayer,
        if (hasCover)
          _ViewerNetworkImage(
            imageUrl: coverUrl,
            cacheKey: '${photo.coverCacheKey}$retrySuffix',
            memCacheWidth: coverDecodeWidth,
            transparentWhilePending: seedLayer != null,
            hideError: seedLayer != null,
            onError: _handleImageError,
          ),
        if (!widget.deferSourceImage)
          _ViewerNetworkImage(
            imageUrl: sourceUrl,
            cacheKey: '${photo.sourceCacheKey}$retrySuffix',
            memCacheWidth: sourceDecodeWidth,
            // 封面/种子已在底层：原图加载中不再叠 spinner，失败时保留底层；
            // 异步就绪后短淡入，把封面→原图的清晰度跳变柔化为交叉过渡
            //（预取命中的同步加载会被 octo 跳过淡入，仍单帧直出）。
            fadeInDuration: _sourceFadeIn,
            transparentWhilePending: hasFallback,
            hideError: hasFallback,
            onError: _handleImageError,
          ),
      ],
    );
  }
}

/// 查看器单层网络图：按给定解码宽降采样，可选透明等待与静默失败。
class _ViewerNetworkImage extends StatelessWidget {
  const _ViewerNetworkImage({
    required this.imageUrl,
    required this.cacheKey,
    required this.memCacheWidth,
    this.fadeInDuration = Duration.zero,
    this.transparentWhilePending = false,
    this.hideError = false,
    this.onError,
  });

  final String imageUrl;
  final String cacheKey;
  final int memCacheWidth;
  final Duration fadeInDuration;
  final bool transparentWhilePending;
  final bool hideError;
  final VoidCallback? onError;

  @override
  Widget build(BuildContext context) {
    return CachedNetworkImage(
      imageUrl: imageUrl,
      cacheKey: cacheKey,
      memCacheWidth: memCacheWidth,
      fit: BoxFit.contain,
      fadeInDuration: fadeInDuration,
      fadeOutDuration: Duration.zero,
      useOldImageOnUrlChange: true,
      errorListener: (_) {
        final callback = onError;
        if (callback != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) => callback());
        }
      },
      // 原型的查看器没有加载指示：封面已在底层铺好，原图异步就绪时
      // 直接交叉过渡。叠一个转圈会在点开瞬间抢走注意力，观感上像"卡住了"。
      placeholder: (context, url) => const SizedBox.shrink(),
      errorWidget:
          hideError
              ? (context, url, error) => const SizedBox.shrink()
              : (context, url, error) => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.broken_image_outlined,
                      color: context.photosColors.onSurfaceVariant.withValues(
                        alpha: 0.4,
                      ),
                      size: 48,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppLocalizations.of(context).photosImageLoadFailed,
                      style: TextStyle(
                        color: context.photosColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
    );
  }
}

/// LIVE 徽标：胶囊样式，激活时高亮，点按切换常驻播放。
class _MotionBadge extends StatelessWidget {
  const _MotionBadge({
    required this.active,
    required this.label,
    required this.tooltip,
    required this.onTap,
  });

  final bool active;
  final String label;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final background =
        active
            ? context.photosColors.primaryContainer
            : isDark
            ? Colors.black.withValues(alpha: 0.55)
            : Colors.white.withValues(alpha: 0.78);
    final foreground =
        active
            ? context.photosColors.onPrimaryContainer
            : isDark
            ? Colors.white.withValues(alpha: 0.92)
            : Colors.black.withValues(alpha: 0.78);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: background,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.motion_photos_on_rounded,
                  size: 16,
                  color: foreground,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    color: foreground,
                    fontSize: AppTypography.bodySmall,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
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

/// 观看器动作：下载原片、连播、关闭、删除、加入相册与收藏。
///
/// 这些流程只按当前页读状态，不参与 build 的响应式订阅，因此从页面主体拆出，
/// 避免下载与删除的分支继续把主文件堆成千行。
extension _PhotoDetailViewerActions on _PhotoDetailBodyState {
  // ─── 下载原片 ───

  Future<void> _downloadPhoto() async {
    final l10n = AppLocalizations.of(context);
    final photoId = _current.id;
    // 下载必须使用详情接口新签发的 sourceUrl：列表种子无 sourceUrl，
    // 内存缓存与会话内旧详情都可能持有已过期的预签名地址。
    final PhotoItem photo;
    try {
      ref.invalidate(photoDetailProvider(photoId));
      photo = await ref.read(photoDetailProvider(photoId).future);
    } on Exception catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.photosDownloadFailed, error),
        severity: OmniFeedbackSeverity.error,
      );
      return;
    }
    if (!mounted) return;
    final sourceUrl = photo.sourceUrl;
    if (sourceUrl == null || sourceUrl.isEmpty) {
      showOmniFeedback(context, l10n.photosDownloadSourceUnavailable);
      return;
    }
    final fileName = photo.downloadFileName;
    try {
      if (kIsWeb) {
        await downloadPhotoBatchInBrowser(url: sourceUrl, fileName: fileName);
        if (!mounted) {
          return;
        }
        showOmniFeedback(
          context,
          l10n.photosDownloadStarted,
          severity: OmniFeedbackSeverity.success,
        );
        return;
      }
      final exportResult = await ref
          .read(photoCenterControllerProvider.notifier)
          .savePhotoFileToDisk(
            url: sourceUrl,
            sizeBytes: photo.fileSize,
            suggestedName: fileName,
          );
      if (!mounted || exportResult is PhotoExportCancelled) return;
      final message = switch (exportResult) {
        PhotoExportSaved(:final path) => l10n.photosDownloadSaved(path),
        PhotoExportShared() => l10n.photosExportShared,
        PhotoExportCancelled() => null,
      };
      if (message != null) {
        showOmniFeedback(context, message);
      }
    } on Exception catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.photosDownloadFailed, error),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  /// 启动沉浸幻灯片页；关闭后按回传结果恢复查看器位置。
  Future<void> _launchSlideshow() async {
    final scope = ref.read(photoBrowseScopeProvider);
    final startIndex = _currentPage.clamp(
      0,
      _pages.isEmpty ? 0 : _pages.length - 1,
    );
    final startPhoto = _pages.isEmpty ? _current : _pages[startIndex];
    final result = await context.push<Object>(
      '/photos/slideshow',
      extra: {
        'photos': _pages,
        'initialIndex': startIndex,
        'initialPhotoId': startPhoto.id,
        'source': scope.source,
        'sourceKey': scope.sourceKey,
      },
    );
    if (!mounted || result is! Map) return;
    final restored = result['photoId'];
    if (restored is String && restored.isNotEmpty) {
      _updateState(() => _currentPhotoId = restored);
    }
  }

  /// 关闭查看器：先按当前页定位目标瓦片并记录起飞变换，再退出路由。
  Future<void> _closeViewer({PhotoStageDismissSnapshot? snapshot}) async {
    if (_closing || !mounted) return;
    _closing = true;
    final currentId = _current.id;
    final effectiveSnapshot =
        snapshot ??
        _stageKeys[currentId]?.currentState?.readSnapshot() ??
        const PhotoStageDismissSnapshot();
    final skipFlight =
        _quarterTurns % 4 != 0 || MediaQuery.disableAnimationsOf(context);
    await PhotoTransitionRegistry.prepareExit(
      currentPhotoId: currentId,
      skipFlight: skipFlight,
      startOffset: effectiveSnapshot.offset,
      startScale: effectiveSnapshot.scale,
      startBackdropAlpha: effectiveSnapshot.backdropAlpha,
    );
    if (!mounted) return;
    context.popOrGo('/photos');
  }

  Future<void> _confirmDelete() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showFrameConfirmDialog(
      context,
      title: l10n.photosMoveToTrashTitle,
      body: l10n.photosMoveToTrashBodyOne,
      confirmLabel: l10n.photosMoveToTrashAction,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    final deletedId = _current.id;
    final notifier = ref.read(photoCenterControllerProvider.notifier);
    // 删最后一张会立即退栈：预先捕获根 Navigator 上下文用于展示带「撤销」的反馈条。
    final feedbackContext = Navigator.of(context, rootNavigator: true).context;
    try {
      await notifier.movePhotoToTrash(deletedId);
      if (!mounted) return;
      _deletedIds.add(deletedId);
      if (feedbackContext.mounted) {
        showOmniFeedback(
          feedbackContext,
          l10n.photosTrashMoved,
          severity: OmniFeedbackSeverity.success,
          actionLabel: l10n.photosEditorUndo,
          onAction: () {
            _deletedIds.remove(deletedId);
            unawaited(notifier.restorePhotoFromTrash(deletedId));
          },
        );
      }
      if (_pages.length <= 1) {
        unawaited(_closeViewer());
      } else {
        final nextPages = _pages
            .where((item) => item.id != deletedId)
            .toList(growable: false);
        final nextIndex = _currentPage.clamp(0, nextPages.length - 1);
        final nextId = nextPages[nextIndex].id;
        _updateState(() {
          _pages = nextPages;
          _currentPage = nextIndex;
          _currentPhotoId = nextId;
          _cachedAnchorId = nextId;
          _pageIndexById = {
            for (var i = 0; i < nextPages.length; i++) nextPages[i].id: i,
          };
        });
        PhotoTransitionRegistry.setCurrentViewerPhotoId(nextId);
        if (_pageController.hasClients) {
          _pageController.jumpToPage(nextIndex);
        }
      }
    } on Exception catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        failureToast(
          AppLocalizations.of(context),
          AppLocalizations.of(context).photosDeleteFailed,
          error,
        ),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  Future<void> _showAddToAlbumDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final albums =
        (await ref
            .read(photoCenterControllerProvider.notifier)
            .listAlbumsPage(size: 100)).items;
    if (!context.mounted) return;

    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(photoCenterControllerProvider.notifier);
    final String? selected;
    if (MobileShellScope.isHosted(context)) {
      final ambience = MobileSheetAmbience.capture(context);
      final env = context.env;
      final isZh = Localizations.localeOf(context).languageCode == 'zh';
      selected = await showMobileModalSheet<String>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        presentation: MobileSheetPresentation.bottomSheet,
        useSafeArea: false,
        backgroundColor: Colors.transparent,
        barrierColor: env.modalScrim,
        builder: (sheetContext) {
          final maxH = MediaQuery.sizeOf(sheetContext).height * 0.72;
          return MobileSheetSemantics(
            child: ambience.wrap(
              MobileModalGlassShell(
                forceDark: true,
                child: SafeArea(
                  top: false,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: maxH),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const MobileSheetDragHandle(
                            topMargin: 0,
                            bottomMargin: 10,
                          ),
                          MobileSheetTitleBar(
                            eyebrow: isZh ? '1 张照片' : '1 photo',
                            title: l10n.photosSelectAlbum,
                            padding: const EdgeInsets.only(bottom: 12),
                          ),
                          InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () async {
                              final draft = await showFrameNewAlbumDialog(
                                sheetContext,
                              );
                              if (draft == null ||
                                  draft.$1.trim().isEmpty ||
                                  !sheetContext.mounted) {
                                return;
                              }
                              try {
                                final created = await notifier.createAlbum(
                                  name: draft.$1.trim(),
                                  description:
                                      draft.$2.trim().isEmpty
                                          ? null
                                          : draft.$2.trim(),
                                );
                                if (sheetContext.mounted) {
                                  Navigator.of(sheetContext).pop(created.id);
                                }
                              } on Exception catch (error) {
                                if (sheetContext.mounted) {
                                  showOmniFeedback(
                                    sheetContext,
                                    failureToast(
                                      l10n,
                                      l10n.photosNewAlbum,
                                      error,
                                    ),
                                    severity: OmniFeedbackSeverity.error,
                                  );
                                }
                              }
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Row(
                                children: [
                                  Container(
                                    width: 46,
                                    height: 46,
                                    decoration: BoxDecoration(
                                      color: env.accent.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    alignment: Alignment.center,
                                    child: OmniIcon(
                                      icon: OmniIcons.plus,
                                      size: 20,
                                      color: env.accentInk,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      l10n.photosNewAlbum,
                                      style: TextStyle(
                                        color: env.ink,
                                        fontSize: AppTypography.bodyMedium,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (albums.isNotEmpty) ...[
                            Divider(height: 16, color: env.line09),
                            Flexible(
                              child: ListView.separated(
                                shrinkWrap: true,
                                itemCount: albums.length,
                                separatorBuilder:
                                    (_, _) =>
                                        Divider(height: 1, color: env.line07),
                                itemBuilder: (_, index) {
                                  final album = albums[index];
                                  return InkWell(
                                    borderRadius: BorderRadius.circular(12),
                                    onTap:
                                        () => Navigator.of(
                                          sheetContext,
                                        ).pop(album.id),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 8,
                                      ),
                                      child: Row(
                                        children: [
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            child: SizedBox.square(
                                              dimension: 46,
                                              child:
                                                  album.coverUrl != null &&
                                                          album
                                                              .coverUrl!
                                                              .isNotEmpty
                                                      ? PhotoThumbImage(
                                                        imageUrl:
                                                            album.coverUrl!,
                                                      )
                                                      : ColoredBox(
                                                        color: env.surfaceTint,
                                                        child: Center(
                                                          child: OmniIcon(
                                                            icon:
                                                                OmniIcons.image,
                                                            size: 18,
                                                            color: env.inkMuted,
                                                          ),
                                                        ),
                                                      ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  album.name,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    color: env.ink,
                                                    fontSize:
                                                        AppTypography
                                                            .bodyMedium,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  l10n.photosAlbumPhotoCountLabel(
                                                    album.photoCount,
                                                  ),
                                                  style: TextStyle(
                                                    color: env.inkMuted,
                                                    fontSize:
                                                        AppTypography
                                                            .labelSmall,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );
    } else {
      selected = await showFrameChoiceDialog<String>(
        context,
        title: l10n.photosSelectAlbum,
        choices: [
          for (final album in albums)
            FrameChoice(
              value: album.id,
              title: album.name,
              subtitle: l10n.photosAlbumPhotoCountLabel(album.photoCount),
            ),
        ],
        emptyMessage: l10n.photosNoAlbumsCreateFirst,
      );
    }

    if (selected != null && context.mounted) {
      try {
        await ref
            .read(photoCenterControllerProvider.notifier)
            .addPhotosToAlbum(albumId: selected, photoIds: [_current.id]);
        if (context.mounted) {
          showOmniFeedback(
            context,
            AppLocalizations.of(context).photosAddedToAlbum,
            severity: OmniFeedbackSeverity.success,
          );
        }
      } on Exception catch (error) {
        if (context.mounted) {
          showOmniFeedback(
            context,
            failureToast(
              AppLocalizations.of(context),
              AppLocalizations.of(context).photosAddFailed,
              error,
            ),
            severity: OmniFeedbackSeverity.error,
          );
        }
      }
    }
  }

  /// 查看器收藏切换（头部与紧凑底部动作行共用）。
  Future<void> _toggleViewerFavorite(PhotoItem photo) async {
    // 无 activity:write 的角色：按钮保留但点击明确提示无权限。
    if (!ref.read(userCapabilitiesProvider).canManageOwnActivity) {
      if (mounted) {
        showOmniFeedback(
          context,
          AppLocalizations.of(context).errorForbidden,
          severity: OmniFeedbackSeverity.error,
        );
      }
      return;
    }
    try {
      final wasFavorite = photo.favorite;
      await ref
          .read(photoCenterControllerProvider.notifier)
          .toggleFavorite(photo.id, currentFavorite: photo.favorite);
      if (!mounted) return;
      showOmniFeedback(
        context,
        wasFavorite
            ? AppLocalizations.of(context).favoriteRemoved
            : AppLocalizations.of(context).favoriteAdded,
        severity: OmniFeedbackSeverity.success,
      );
      ref.invalidate(photoDetailProvider(photo.id));
    } on Exception catch (error) {
      if (mounted) {
        showOmniFeedback(
          context,
          failureToast(
            AppLocalizations.of(context),
            AppLocalizations.of(context).photosOperationFailed,
            error,
          ),
          severity: OmniFeedbackSeverity.error,
        );
      }
    }
  }
}

extension _PhotoDetailStage on _PhotoDetailBodyState {
  Widget _buildPhotoStage(
    BuildContext context,
    PhotoItem photo,
    int index,
    int total, {
    required EdgeInsets stagePadding,
    required double badgeBottom,
    required double imageRadius,
    required bool showStageShadow,
    required bool hosted,
    required bool compact,
    required VoidCallback onStageTap,
  }) {
    final imageUrl = photo.sourceUrl ?? photo.coverUrl;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final viewBackground =
        hosted
            ? photoViewerHostedStageColor
            : isDark
            ? FramePalette.viewerBg
            : context.photosColors.surfaceContainerLow;
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;
    final turns = index == _currentPage ? _quarterTurns : 0;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    Size? latestImageSize;
    final stageContent = AnimatedPadding(
      duration: MotionToken.reduced(context, MotionToken.pageSwitch),
      curve: MotionToken.curve,
      padding: stagePadding,
      child: Center(
        child: AnimatedScale(
          scale: _motionHoldPlaying ? 1.02 : 1.0,
          duration: MotionToken.reduced(context, MotionToken.pageSwitch),
          curve: MotionToken.curve,
          child:
              hasImage
                  ? photo.isVideo
                      ? ClipRRect(
                        borderRadius: BorderRadius.circular(imageRadius),
                        child: PhotoVideoPlayer(
                          key: ValueKey('photo-video-${photo.id}'),
                          url: resolveServerApiUrl(
                            ref.read(appEnvironmentProvider)?.apiBaseUrl ?? '',
                            imageUrl,
                          ),
                          onError: _handlePhotoVideoPlayError,
                        ),
                      )
                      : SizedBox.expand(
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final bounds = constraints.biggest;
                            final scope = PhotoViewerTransitionScope.maybeOf(
                              context,
                            );
                            final isInFlight = scope?.isInFlight ?? false;
                            final seedProvider =
                                scope != null &&
                                        scope.request.photoId == photo.id
                                    ? scope.request.seedProvider
                                    : null;
                            final imageAspect = _resolveStageAspect(
                              photo: photo,
                              quarterTurns: turns,
                              isInFlight: isInFlight,
                            );
                            final stageBounds = Rect.fromLTWH(
                              stagePadding.left,
                              stagePadding.top,
                              bounds.width,
                              bounds.height,
                            );
                            final destRect = resolvePhotoDisplayRect(
                              stageBounds: stageBounds,
                              aspectRatio: imageAspect,
                              naturalWidth: photo.width,
                              naturalHeight: photo.height,
                              quarterTurns: turns,
                              devicePixelRatio: dpr,
                              protectLowResUpscale: !compact,
                            );
                            latestImageSize = destRect.size;
                            final photoLayer = SizedBox(
                              width: destRect.width,
                              height: destRect.height,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(
                                    imageRadius,
                                  ),
                                  boxShadow:
                                      showStageShadow && imageAspect != null
                                          ? [
                                            BoxShadow(
                                              color: Colors.black.withValues(
                                                alpha: 0.42,
                                              ),
                                              blurRadius: 36,
                                              spreadRadius: -14,
                                              offset: const Offset(0, 16),
                                            ),
                                          ]
                                          : null,
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(
                                    imageRadius,
                                  ),
                                  child: RotatedBox(
                                    quarterTurns: turns,
                                    child: _ProgressivePhotoImage(
                                      photo: photo,
                                      seedProvider: seedProvider,
                                      deferSourceImage:
                                          isInFlight &&
                                          scope?.request.photoId == photo.id,
                                      onDecodedAspect:
                                          (aspect) => _recordDecodedAspect(
                                            photo.id,
                                            aspect,
                                            isInFlight: isInFlight,
                                          ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                            return Center(
                              child: PhotoFlightTarget(
                                photoId: photo.id,
                                destRect: destRect,
                                destRadius: imageRadius,
                                child: photoLayer,
                              ),
                            );
                          },
                        ),
                      )
                  : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.photo_outlined,
                        color: context.photosColors.onSurfaceVariant.withValues(
                          alpha: 0.4,
                        ),
                        size: 64,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        photo.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: context.photosColors.onSurfaceVariant,
                          fontSize: AppTypography.titleMedium,
                        ),
                      ),
                    ],
                  ),
        ),
      ),
    );

    final ambientUrl = photo.coverUrl ?? photo.sourceUrl;
    final showAmbient =
        hosted && !photo.isVideo && ambientUrl != null && ambientUrl.isNotEmpty;

    final ambientBackdrop =
        showAmbient
            ? RepaintBoundary(
              child: ColoredBox(
                color: viewBackground,
                child: ClipRect(
                  child: Transform.scale(
                    scale: 1.25,
                    // 使用 TileMode.clamp 消除 Impeller/Skia 边缘透明混合造成的顶/底硬裁缝隙，
                    // 并提高采样宽与 sigma 使平板端背景呈现柔滑氛围模糊（对齐 .mph-viewer-bg）。
                    child: ImageFiltered(
                      imageFilter: ImageFilter.blur(
                        sigmaX: 24,
                        sigmaY: 24,
                        tileMode: TileMode.clamp,
                      ),
                      child: ColorFiltered(
                        colorFilter: ColorFilter.mode(
                          Colors.black.withValues(alpha: 0.65),
                          BlendMode.darken,
                        ),
                        child: PhotoThumbImage(
                          imageUrl: ambientUrl,
                          cacheKey:
                              ambientUrl == photo.coverUrl
                                  ? photo.coverCacheKey
                                  : photo.sourceCacheKey,
                          memCacheWidth: 128,
                          filterQuality: FilterQuality.medium,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            )
            : null;

    return Stack(
      children: [
        Positioned.fill(
          child: PhotoDetailGestureStage(
            key: _stageKeyFor(photo.id),
            backgroundColor: showAmbient ? Colors.transparent : viewBackground,
            backdrop: ambientBackdrop,
            zoomEnabled: hasImage && !photo.isVideo,
            quarterTurns: turns,
            doubleTapScaleResolver:
                (stageSize) => resolvePhotoDoubleTapScale(
                  stageSize: stageSize,
                  imageSize: latestImageSize ?? stageSize,
                ),
            onTapStage: onStageTap,
            onDismiss:
                (snapshot) => unawaited(_closeViewer(snapshot: snapshot)),
            onZoomChanged: _setZoomed,
            onLongPressStart:
                photo.isMotionReady ? (_) => _setMotionHold(true) : null,
            onLongPressEnd:
                photo.isMotionReady ? (_) => _setMotionHold(false) : null,
            onLongPressCancel:
                photo.isMotionReady ? () => _setMotionHold(false) : null,
            child: stageContent,
          ),
        ),
        // 动态照片：运动视频播放层（长按或点按徽标触发），盖在照片上方、箭头之下。
        if (photo.isMotionReady && (_motionHoldPlaying || _motionPinnedPlaying))
          Positioned.fill(
            child: GestureDetector(
              onTap: () => _setMotionPinned(false),
              child: PhotoMotionPlayer(
                key: ValueKey('motion-${photo.id}'),
                url: photo.motionVideoUrl!,
                onError: _handleMotionPlayError,
              ),
            ),
          ),
        // LIVE 徽标：常驻播放开关。
        if (photo.isMotionReady)
          Positioned(
            left: hosted ? 16 : 24,
            bottom: badgeBottom,
            child: _MotionBadge(
              active: _motionPinnedPlaying,
              label: AppLocalizations.of(context).photosLiveBadge,
              tooltip: AppLocalizations.of(context).photosLiveBadgeTooltip,
              onTap: () => _setMotionPinned(!_motionPinnedPlaying),
            ),
          ),
        // 圆形翻页钮：移动端隐藏常驻左右箭头，桌面宽屏随顶底栏显隐。
        if (!hosted && !compact && _chromeVisible && index > 0)
          PhotoViewerArrowButton(
            icon: Icons.chevron_left_rounded,
            tooltip: AppLocalizations.of(context).photosPrevPhoto,
            alignRight: false,
            onTap: () => _goToPage(index - 1),
          ),
        if (!hosted && !compact && _chromeVisible && index < total - 1)
          PhotoViewerArrowButton(
            icon: Icons.chevron_right_rounded,
            tooltip: AppLocalizations.of(context).photosNextPhoto,
            alignRight: true,
            onTap: () => _goToPage(index + 1),
          ),
      ],
    );
  }

  /// 底部胶片条与动作行：统一复用托管/工位动作回调，精简主页面体积。
  Widget _buildViewerBottomChrome(
    BuildContext context, {
    required PhotoItem photo,
    required bool hosted,
    required bool actionsVisible,
    required double safeBottom,
    double rightInset = 0.0,
    Animation<double>? chromeAnim,
  }) {
    void onToggleFavorite() => unawaited(_toggleViewerFavorite(photo));
    void onDownload() => unawaited(_downloadPhoto());
    void onEdit() => context.push('/photos/${photo.id}/edit');
    void onAddToAlbum() => _showAddToAlbumDialog(context, ref);
    void onToggleInfo() =>
        ref.read(photoInfoPanelVisibleProvider.notifier).toggle();

    final content = IgnorePointer(
      ignoring: !_chromeVisible,
      child: AnimatedSlide(
        offset: _chromeVisible ? Offset.zero : const Offset(0, 0.12),
        duration: MotionToken.reduced(context, MotionToken.pageSwitch),
        curve: MotionToken.curve,
        child: AnimatedOpacity(
          opacity: _chromeVisible ? 1 : 0,
          duration: MotionToken.reduced(context, MotionToken.pageSwitch),
          alwaysIncludeSemantics: true,
          child: DecoratedBox(
            decoration:
                hosted
                    ? BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.82),
                        ],
                      ),
                    )
                    : const BoxDecoration(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_pages.length > 1)
                  Padding(
                    padding: EdgeInsets.only(
                      top: hosted ? 14 : 0,
                      bottom: actionsVisible ? 4 : safeBottom + 8,
                    ),
                    child: PhotoDetailFilmstrip(
                      photos: _pages,
                      currentIndex: _currentPage,
                      onSelect: (target) => _goToPage(target),
                    ),
                  ),
                if (actionsVisible)
                  hosted
                      ? PhotoViewerHostedActions(
                        photo: photo,
                        onToggleFavorite: onToggleFavorite,
                        onShare: _openSharePanel,
                        onDownload: onDownload,
                        onEdit: onEdit,
                        onRotate: _rotateCurrentPhoto,
                        onAddToAlbum: onAddToAlbum,
                        onToggleInfo: onToggleInfo,
                        onDelete: _confirmDelete,
                        showInfo: _showInfo,
                      )
                      : PhotoViewerBottomActions(
                        photo: photo,
                        onToggleFavorite: onToggleFavorite,
                        onShare: _openSharePanel,
                        onDownload: onDownload,
                        onEdit: onEdit,
                        onRotate: _rotateCurrentPhoto,
                        onAddToAlbum: onAddToAlbum,
                        onToggleInfo: onToggleInfo,
                        onDelete: _confirmDelete,
                        showInfo: _showInfo,
                      ),
              ],
            ),
          ),
        ),
      ),
    );
    return AnimatedPositioned(
      duration: MotionToken.reduced(context, MotionToken.sheetEnter),
      curve: MotionToken.curve,
      left: 0,
      right: rightInset,
      bottom: 0,
      child:
          chromeAnim == null
              ? content
              : FadeTransition(
                opacity: chromeAnim,
                alwaysIncludeSemantics: true,
                child: content,
              ),
    );
  }
}
