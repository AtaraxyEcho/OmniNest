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
import 'package:omninest/app/navigation/photo_transition_registry.dart';

part 'photo_detail_page_image.dart';
part 'photo_detail_page_actions.dart';
part 'photo_detail_page_stage.dart';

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

    final safeBottom = MediaQuery.paddingOf(context).bottom;
    // 托管态（样例 photo-viewer）：横幅常驻、底部动作行在信息面板展开时
    // 让位；工位态保持原有顶栏 + 紧凑档底部行的留白口径。
    final actionsVisible = !_showInfo && (hosted || compact);
    // 对齐原型 photos.css:130-139：托管态舞台铺满全屏（零硬留白），顶底控栏以渐变浮在上方。
    final stagePadding =
        hosted ? EdgeInsets.zero : const EdgeInsets.fromLTRB(40, 56, 40, 24);
    final badgeBottom =
        hosted ? (actionsVisible ? 126.0 : 24.0) + safeBottom : 24 + safeBottom;
    final stageImageRadius = hosted ? 4.0 : 0.0;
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
                      hosted: hosted,
                      compact: compact,
                    );
                  },
                );
              },
            ),
          ),
          // 顶部横幅：托管态用样例玻璃横幅（地名 + N of M · 时间 + 幻灯片），
          // 工位态保留原半透明浮层；沉浸模式下随单击平滑显隐。
          Positioned(
            top: 0,
            left: 0,
            right: 0,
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
          // 沉浸模式下随单击平滑显隐。
          if (actionsVisible || (!_showInfo && _pages.length > 1))
            _buildViewerBottomChrome(
              context,
              photo: currentFresh,
              hosted: hosted,
              actionsVisible: actionsVisible,
              safeBottom: safeBottom,
              chromeAnim: chromeAnim,
            ),
          // 信息侧栏/抽屉必须叠在顶栏之上（对齐原型 `.modal-layer.raised` z=125 > viewer z=110），
          // 避免顶栏按钮浮在信息遮罩上方截获点击或遮挡顶部内容。
          if (_showInfo)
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
          // 分享侧栏：与幻灯片共用组件，scrim 在面板之下。
          // 面板必须常驻由 visible 驱动，条件挂载会让 AnimatedSlide 失去
          // 起止两态，表现为瞬间出现、瞬间消失。
          if (_showSharePanel)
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
