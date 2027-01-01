import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/utils/fullscreen_helper.dart' as fs;
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/window/window_chrome_controller.dart';
import 'package:omninest/features/photos/application/photo_controller.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/features/photos/platform/photo_batch_web_download.dart';
import 'package:omninest/features/photos/presentation/pages/photo_slideshow_image_cache.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_info_panel.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_panel_host.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_share_panel.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_slideshow_chrome.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_slideshow_overlays.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_slideshow_stage_layout.dart';
import 'package:omninest/core/log/dev_log.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';

/// 幻灯片页面阶段：首图解码中 / 可播放 / 首图加载失败。
enum SlideshowPhase { loading, ready, failed }

const _transitionDuration = Duration(milliseconds: 900);
const _idleHideDuration = Duration(seconds: 3);
const _transitionCurve = Curves.easeInOutCubic;

/// 入场扩缩时长：轻微推近，内容本身不做压暗/淡入。
const _entryDuration = Duration(milliseconds: 220);

/// preview 高清档升级前，等待原生吸附落定的上限。
///
/// 吸附与首图上屏并行；大图纹理上传很重，等吸附落定再升级，避免与
/// 交换链重建抢光栅预算。超时兜底，不阻塞用户已看到的画面。
const _previewUpgradeChromeSettle = Duration(milliseconds: 400);

/// Fullscreen immersive slideshow (design: Photos Management UI Design).
///
/// Black full-bleed photos, dual-layer crossfade, segmented progress, collapsible
/// thumb strip, info panel, keyboard and fullscreen. Chrome auto-hides after
/// 3s idle; canvas tap toggles chrome. Entry is content-first: the first frame
/// paints as soon as the route settles and the native immersive snap runs in
/// parallel. No dim/black overlay — any hold or full-screen mask brings back
/// the multi-second freeze.
class PhotoSlideshowPage extends ConsumerStatefulWidget {
  const PhotoSlideshowPage({
    required this.photos,
    required this.source,
    this.sourceKey,
    this.initialIndex = 0,
    this.initialPhotoId,
    super.key,
  });

  final List<PhotoItem> photos;
  final PhotoBrowseSource source;
  final String? sourceKey;
  final int initialIndex;

  /// 起播照片 id：列表扩展/重排时按 id 锚定，避免下标错位播错张。
  final String? initialPhotoId;

  @override
  ConsumerState<PhotoSlideshowPage> createState() => _PhotoSlideshowPageState();
}

class _PhotoSlideshowPageState extends ConsumerState<PhotoSlideshowPage>
    with TickerProviderStateMixin {
  late List<PhotoItem> _photos;
  late int _current;
  bool _isPlaying = true;
  int _intervalSeconds = 5;
  bool _controlsVisible = true;
  bool _thumbnailsVisible = true;
  bool _showInfo = false;
  bool _showShare = false;
  Timer? _idleTimer;
  late AnimationController _progressController;
  late AnimationController _transitionController;
  late Animation<double> _transitionFade;
  WindowChromeLease? _windowChromeLease;

  /// 入场扩缩动画结束信号：preview 大图原位升级等待它，避免大图首绘的
  /// 纹理上传与原生吸附恢复期争抢光栅预算；页面销毁时兜底置位以释放等待方。
  final Completer<void> _entrySettled = Completer<void>();

  /// 画面开始对用户可见（入场扩缩启动）。
  ///
  /// 自动播放计时从此刻起算：此前启动的 forward 会在停帧期间按墙钟补算，
  /// 导致用户看到首帧时已经跳到下一张。
  final Completer<void> _presentationVisible = Completer<void>();

  /// 起播锚点照片 id（优先于下标）。
  String? _anchorPhotoId;

  /// 单次幂等退出锁，防止连点「完成」或系统返回手势触发重复 pop / 反复进出。
  bool _exiting = false;

  /// 入场自绘扩缩：原生窗口一步吸附，丝滑过渡由内容层轻微缩放承担。
  late final AnimationController _entryController;
  late final Animation<double> _entryScale;
  late final Animation<double> _entryFade;

  /// 解码位图缓存：位图本体归 ImageCache 所有（live 保活），本页持窗口引用。
  late final SlideshowImageCache _imageCache = SlideshowImageCache();

  /// 当前显示帧（照片 + 解码位图）；就绪门控保证有图照片动画开始时 image 非空。
  SlideFrame? _currentFrame;

  /// 交叉过渡期间的离场帧；动画完成置 null。
  SlideFrame? _leavingFrame;

  /// TRANSITIONING 阶段：交叉动画进行中。
  bool _transitioning = false;

  /// 切换等待中：目标位图解码期间保持当前帧并忽略重复触发。
  bool _awaitingTarget = false;

  /// 等待期间的最终导航目标：当前加载完成后链式推进（快速连点不丢操作）。
  int? _pendingTarget;

  /// 页面阶段：loading（首图解码中）/ ready（可播放）/ failed（首图加载失败）。
  SlideshowPhase _phase = SlideshowPhase.loading;

  /// 首图加载只启动一次（预热链与 bootstrap 可能同时触发）。
  bool _initialLoadStarted = false;

  @override
  void initState() {
    super.initState();
    _photos = List.unmodifiable(widget.photos);
    _current =
        widget.photos.isEmpty
            ? 0
            : widget.initialIndex.clamp(0, _photos.length - 1);
    _anchorPhotoId =
        widget.initialPhotoId ??
        (widget.photos.isEmpty ? null : widget.photos[_current].id);
    // 按 id 锚定起播张，防止传入下标与后续列表扩展错位。
    _resolveAnchorIndex();
    // 立即建立首图 ±1 保活窗口，避免首图 obtain 完成时因窗口为空被提前释放位图。
    _imageCache.updateWindow(_photos, _current);
    // 进度条经 ValueListenableBuilder 局部刷新，避免 30ms tick 触发整页重建。
    _progressController = AnimationController(
      vsync: this,
      duration: Duration(seconds: _intervalSeconds),
    )..addStatusListener(_onProgressStatus);
    // 交叉过渡控制器常驻：动画只更新层属性，层位图引用跨切换稳定；
    // 完成清理由过渡自身的 completed 状态驱动，与动画时序严格同步，不依赖 Timer。
    _transitionController = AnimationController(
      vsync: this,
      duration: _transitionDuration,
    )..addStatusListener(_onTransitionStatus);
    _transitionFade = CurvedAnimation(
      parent: _transitionController,
      curve: _transitionCurve,
    );
    _entryController = AnimationController(
      vsync: this,
      duration: _entryDuration,
    )..addStatusListener(_onEntryStatus);
    final entryCurve = CurvedAnimation(
      parent: _entryController,
      curve: Curves.easeOutCubic,
    );
    // 不从 opacity 0 淡入：避免与原生吸附丢帧叠成黑屏/闪烁。
    _entryScale = Tween<double>(begin: 0.985, end: 1).animate(entryCurve);
    _entryFade = const AlwaysStoppedAnimation<double>(1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_bootstrapSlideshow());
    });
  }

  /// 内容优先进场：路由过渡一结束立即呈现，原生沉浸吸附并行申请。
  ///
  /// 不做压暗/黑场遮罩：任何全屏遮罩或 `await applied` 都会把启动
  /// 拉回秒级卡顿黑屏。吸附丢掉的若干帧远好于长时间黑场。
  Future<void> _bootstrapSlideshow() async {
    if (_photos.isEmpty || _exiting) {
      return;
    }
    // 首图解码与路由过渡并行，不再双发 _prewarmInitialImage 制造竞争。
    unawaited(_loadInitialImage());
    if (!await _waitForRouteTransition()) {
      return;
    }
    if (!mounted || _exiting) {
      return;
    }
    // 过渡完成即呈现：loading 有柔和色网，ready 有首图。
    if (!_presentationVisible.isCompleted) {
      _presentationVisible.complete();
    }
    _entryController.forward();
    // 沉浸租约与内容展示并行，不阻塞首帧；WindowChromeController 内部区分原生桌面与移动端。
    _windowChromeLease = ref
        .read(windowChromeControllerProvider.notifier)
        .acquireImmersive(owner: 'photos.slideshow');
  }

  /// 等待路由入场过渡完成（completed）。
  ///
  /// 过渡期内页面被退出（动画走向 dismissed）时返回 false，调用方放弃
  /// 沉浸租约申请；页面本身随即销毁，不会出现租约悬挂。
  Future<bool> _waitForRouteTransition() {
    final animation = ModalRoute.of(context)?.animation;
    if (animation == null || animation.isCompleted) {
      return Future<bool>.value(true);
    }
    if (animation.isDismissed) {
      return Future<bool>.value(false);
    }
    final completer = Completer<bool>();
    late final AnimationStatusListener listener;
    listener = (AnimationStatus status) {
      if (completer.isCompleted) {
        return;
      }
      if (status == AnimationStatus.completed) {
        completer.complete(true);
      } else if (status == AnimationStatus.dismissed) {
        completer.complete(false);
      }
    };
    animation.addStatusListener(listener);
    return completer.future.whenComplete(() {
      animation.removeStatusListener(listener);
    });
  }

  /// 幂等退出幻灯片：立即停止所有定时器与动画，绕开 `PopScope(canPop: false)` 折返，
  /// 并同步回传当前照片 ID 给查看器。
  void _exitSlideshow() {
    if (_exiting || !mounted) {
      return;
    }
    _exiting = true;
    _idleTimer?.cancel();
    _progressController.stop();
    _transitionController.stop();
    final result =
        _photos.isEmpty
            ? null
            : <String, String>{'photoId': _photos[_current].id};
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop(result);
    }
  }

  void _onProgressStatus(AnimationStatus status) {
    // 入场/吸附未完成或正在退出时不自动切图；仅单张照片时无需循环切图。
    if (status == AnimationStatus.completed &&
        !_exiting &&
        _photos.length > 1 &&
        _presentationVisible.isCompleted) {
      _goNext();
    }
  }

  /// 入场扩缩动画结束即置位 [_entrySettled]，放行 preview 大图原位升级。
  void _onEntryStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_entrySettled.isCompleted) {
      _entrySettled.complete();
    }
  }

  /// 过渡动画到达终点（completed）时同步清理离场层并恢复静止态。
  void _onTransitionStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && _transitioning) {
      _onTransitionCompleted();
    }
  }

  /// 交叉动画完成：清除离场层、背景跟进新图、窗口整理并预热邻居、
  /// 消化等待期间记录的最终导航目标。
  void _onTransitionCompleted() {
    setState(() {
      _leavingFrame = null;
      _transitioning = false;
    });
    // 归零必须放在状态切换之后：控制器 notifier 会立即驱动图层重建，
    // 若此时 _transitioning 仍为 true，入场层会以 opacity=0 渲染出一帧黑屏。
    _transitionController.reset();
    _imageCache.updateWindow(_photos, _current);
    _preloadNeighbors();
    final pending = _pendingTarget;
    _pendingTarget = null;
    if (pending != null && pending != _current) {
      unawaited(_goTo(pending));
    }
  }

  @override
  void dispose() {
    _idleTimer?.cancel();
    _progressController.dispose();
    _transitionController.dispose();
    // 入场结束信号兜底置位，释放仍在等待 preview 升级的异步链。
    if (!_entrySettled.isCompleted) {
      _entrySettled.complete();
    }
    if (!_presentationVisible.isCompleted) {
      _presentationVisible.complete();
    }
    _entryController.dispose();
    _windowChromeLease?.release();
    // 位图本体归 ImageCache 所有（live 保活），页面销毁不 dispose；
    // 窗口引用随 State 释放，后台完成的解码因 _disposed 守卫不再写回。
    _imageCache.dispose();
    super.dispose();
  }

  PhotoItem get _currentPhoto => _photos[_current];

  /// 跨 part 文件的状态更新入口：扩展成员不算 State 实例成员，不能直接调 setState。
  void _updateState(VoidCallback update) {
    if (mounted) {
      setState(update);
    }
  }

  /// 首图加载：成功进入 ready；失败进入 failed（UI 提供重试）；无图照片按占位层就绪。
  ///
  /// 与原生吸附解耦：缩略图就绪即上屏，避免用户在黑场/吸附链上干等。
  /// 进度条在入场扩缩结束后才启动，保证「可见后再计时」。
  Future<void> _loadInitialImage() async {
    if (_initialLoadStarted && _phase != SlideshowPhase.failed) {
      return;
    }
    _initialLoadStarted = true;
    if (!_hasImage(_photos[_current])) {
      setState(() {
        _phase = SlideshowPhase.ready;
      });
      unawaited(_startProgressWhenPresented());
      return;
    }
    final photo = _photos[_current];
    final peeked = _imageCache.peek(
      SlideshowImageCache.keyFor(photo.id, ImageQuality.thumbnail),
    );
    if (peeked != null) {
      setState(() {
        _imageCache.retain(
          SlideshowImageCache.keyFor(photo.id, ImageQuality.thumbnail),
          peeked,
        );
        _currentFrame = SlideFrame(photo, peeked);
        _phase = SlideshowPhase.ready;
      });
      unawaited(_startProgressWhenPresented());
      unawaited(_upgradeCurrentImage());
      return;
    }
    try {
      final image = await _imageCache.obtain(
        photo,
        ImageQuality.thumbnail,
        context,
        pinInWindow: true,
      );
      if (!mounted || _exiting) return;
      // 以发起加载时的 photo 为准，避免 await 期间列表扩展/重锚导致写错帧。
      setState(() {
        if (image != null) {
          _imageCache.retain(
            SlideshowImageCache.keyFor(photo.id, ImageQuality.thumbnail),
            image,
          );
          _currentFrame = SlideFrame(photo, image);
          _phase = SlideshowPhase.ready;
        } else {
          _phase = SlideshowPhase.failed;
        }
      });
      if (image != null) {
        unawaited(_startProgressWhenPresented());
        // 首图先以缩略图档立即显示，preview 高清档后台解码完成后原位替换。
        unawaited(_upgradeCurrentImage());
      }
    } catch (error, stackTrace) {
      devLog('Initial slideshow image failed: $error');
      devLogStack(stackTrace: stackTrace);

      if (!mounted) return;
      setState(() => _phase = SlideshowPhase.failed);
    }
  }

  /// 画面开始可见后再启动自动播放计时。
  ///
  /// 启动期原生吸附/大图解码会停帧，AnimationController 按墙钟补算，
  /// 若在不可见阶段就 forward，用户看到首帧时进度可能已走完并跳到下一张。
  Future<void> _startProgressWhenPresented() async {
    await _presentationVisible.future;
    if (!mounted || _phase != SlideshowPhase.ready) {
      return;
    }
    if (!_isPlaying) {
      return;
    }
    _progressController.forward(from: 0);
    // 入场扩缩落定后再预热邻居，避免与首图/preview 解码抢光栅预算。
    unawaited(() async {
      await _entrySettled.future;
      if (mounted) {
        _preloadNeighbors();
      }
    }());
  }

  /// 首图加载失败后的重试入口。
  Future<void> _retryInitialLoad() async {
    if (_phase != SlideshowPhase.failed) return;
    setState(() => _phase = SlideshowPhase.loading);
    _initialLoadStarted = false;
    await _loadInitialImage();
  }

  /// 当前帧为缩略图档时，后台解码 preview 档并原位替换（渐进升级）。
  ///
  /// 必须等入场扩缩落定后再启动 preview 解码：该档解码宽绑定显示器物理
  /// 像素且首绘纹理上传很重，放在启动路径上会把 UI 冻住数秒。
  /// 解码期间可能已切到其他照片，回写前按照片 id 校验，避免旧图覆盖新帧。
  Future<void> _upgradeCurrentImage() async {
    await _entrySettled.future;
    if (!mounted) return;
    // 与原生吸附错峰：大图纹理上传等交换链重建落定后再做，避免进场后
    // 数秒光栅卡顿。超时兜底，不把升级无限期挂起。
    if (isDesktopPlatform) {
      try {
        await ref
            .read(windowChromeControllerProvider.notifier)
            .applied
            .timeout(_previewUpgradeChromeSettle, onTimeout: () {});
      } on Exception catch (error) {
        devLog('Window chrome settle wait failed: $error');
      }
    }
    if (!mounted) return;
    final photo = _currentPhoto;
    if (!_hasImage(photo) || _exiting) return;
    final image = await _imageCache.obtain(
      photo,
      ImageQuality.preview,
      context,
      pinInWindow: true,
    );
    if (!mounted || _exiting || image == null) return;
    final frame = _currentFrame;
    if (frame == null || frame.photo.id != photo.id) return;
    if (identical(frame.image, image)) return;
    _imageCache.retain(
      SlideshowImageCache.keyFor(photo.id, ImageQuality.preview),
      image,
    );
    if (!mounted || _exiting || _currentFrame?.photo.id != photo.id) return;
    setState(() {
      if (_currentFrame?.photo.id == photo.id) {
        _currentFrame = SlideFrame(photo, image, isPreviewQuality: true);
      }
    });
  }

  /// 当前缓存窗口由 SlideshowImageCache 内部管理（current ± radius）。

  /// 将 [_current] 对齐到 [_anchorPhotoId]；找不到时保持原下标。
  void _resolveAnchorIndex() {
    final anchorId = _anchorPhotoId;
    if (anchorId == null || _photos.isEmpty) {
      return;
    }
    final index = _photos.indexWhere((p) => p.id == anchorId);
    if (index >= 0) {
      _current = index;
    }
  }

  /// 播放集合随来源类型实时扩展：库/收藏跟随分页控制器，影集/标签为全量查询。
  /// 地点/时间线为进入时锁定的子集，不做全库回退替换。
  ///
  /// 扩展列表时必须按照片 id 重锚 [_current]：传入子集的下标与全量列表
  /// 不是对齐关系，直接沿用会把起播张换成另一张（常表现为「一进来就第二张」）。
  /// 锚点不在新列表时不扩展，避免起播张被顶掉。
  void _ensurePlaylist() {
    final sourceKey = widget.sourceKey;
    final List<PhotoItem>? live = switch (widget.source) {
      PhotoBrowseSource.library =>
        ref.read(photoCenterControllerProvider).asData?.value.photos,
      PhotoBrowseSource.favorites =>
        ref.read(photoCenterControllerProvider).asData?.value.favorites,
      PhotoBrowseSource.album =>
        sourceKey == null
            ? null
            : ref
                .read(photoAlbumDetailProvider(sourceKey))
                .asData
                ?.value
                .photos,
      PhotoBrowseSource.tag =>
        sourceKey == null
            ? null
            : ref.read(photosByTagProvider(sourceKey)).asData?.value.items,
      PhotoBrowseSource.locations || PhotoBrowseSource.timeline => null,
    };
    if (live == null || live.length <= _photos.length) {
      return;
    }
    final anchorId = _anchorPhotoId;
    if (anchorId != null && !live.any((p) => p.id == anchorId)) {
      return;
    }
    _photos = live;
    _resolveAnchorIndex();
  }

  bool _hasImage(PhotoItem item) =>
      (item.sourceUrl ?? item.coverUrl)?.isNotEmpty == true;

  /// 预加载优先级：下一张 > 上一张（窗口半径内的后台预热）。
  void _preloadNeighbors() {
    if (_photos.length < 2 || _exiting) return;
    for (final offset in const [1, -1]) {
      final index =
          ((_current + offset) % _photos.length + _photos.length) %
          _photos.length;
      if (!_hasImage(_photos[index])) continue;
      unawaited(() async {
        final image = await _imageCache.obtain(
          _photos[index],
          ImageQuality.thumbnail,
          context,
        );
        if (image != null) {
          _imageCache.retain(
            SlideshowImageCache.keyFor(
              _photos[index].id,
              ImageQuality.thumbnail,
            ),
            image,
          );
        }
      }());
    }
  }

  Future<void> _goTo(int index) async {
    if (_exiting || _phase != SlideshowPhase.ready || _photos.isEmpty) {
      return;
    }
    final target = ((index % _photos.length) + _photos.length) % _photos.length;
    if (_transitioning || _awaitingTarget) {
      // 过渡或解码期间连点/快滑：记录最终目标并在本轮完成后链式推进，不丢操作也不并发竞态。
      _pendingTarget = target;
      return;
    }
    if (target == _current) return;
    // 切换等待期间冻结进度条：解码耗时超过剩余间隔时，
    // 进度完成回调不会再触发新一轮导航造成连续跳转。
    _progressController.stop();
    // 提前把目标张与当前离场张共同纳入保活窗口，确保过渡期间两张位图都不被提前释放。
    _imageCache.updateWindow(
      _photos,
      target,
      extraKeepIds: <String>{
        if (_currentFrame != null) _currentFrame!.photo.id,
      },
    );
    // 无图照片（元数据条目）：无需位图，直接切换到占位层。
    if (!_hasImage(_photos[target])) {
      setState(() {
        _current = target;
        _transitioning = true;
      });
      if (_isPlaying && _presentationVisible.isCompleted) {
        _progressController.forward(from: 0);
      }
      unawaited(_transitionController.forward(from: 0));
      return;
    }
    setState(() => _awaitingTarget = true);

    try {
      // 先取封面档（1024px）秒显，preview 原图档等当前帧升级链路后台替换。
      final targetPhoto = _photos[target];
      var quality = ImageQuality.thumbnail;
      var image = await _imageCache.obtain(
        targetPhoto,
        quality,
        context,
        pinInWindow: true,
      );
      if (!mounted || _exiting) return;
      if (image == null && _hasImage(targetPhoto)) {
        quality = ImageQuality.preview;
        image = await _imageCache.obtain(
          targetPhoto,
          quality,
          context,
          pinInWindow: true,
        );
      }

      if (!mounted || _exiting) return;

      if (image == null) {
        // 加载失败（网络错误等）：保持当前图，允许用户重试；
        // 自动播放中重启进度计时，避免单张失败打断整个循环。
        setState(() {
          _awaitingTarget = false;
          _pendingTarget = null;
        });
        if (_isPlaying && _presentationVisible.isCompleted) {
          _progressController.forward(from: 0);
        }
        return;
      }

      // TRANSITIONING：位图已就绪，动画只做合成，不触碰图片来源。
      _imageCache.retain(
        SlideshowImageCache.keyFor(targetPhoto.id, quality),
        image,
      );
      setState(() {
        // 保存旧帧用于离场动画；更新当前显示帧。
        _leavingFrame = _currentFrame;
        _currentFrame = SlideFrame(
          _photos[target],
          image,
          isPreviewQuality: quality == ImageQuality.preview,
        );

        _current = target;
        _awaitingTarget = false;
        _transitioning = true;
      });

      if (_isPlaying && _presentationVisible.isCompleted) {
        _progressController.forward(from: 0);
      }
      unawaited(_transitionController.forward(from: 0));
      if (quality == ImageQuality.thumbnail) {
        unawaited(_upgradeCurrentImage());
      }
    } catch (error, stackTrace) {
      devLog('Slideshow transition failed: $error');
      devLogStack(stackTrace: stackTrace);

      if (!mounted || _exiting) return;

      setState(() => _awaitingTarget = false);
      if (_isPlaying && _presentationVisible.isCompleted) {
        _progressController.forward(from: 0);
      }
    }
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    _resetIdle();
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.space) {
      _goNext();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      _goPrev();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyP) {
      _togglePlay();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyI) {
      setState(() {
        _showInfo = !_showInfo;
        if (_showInfo) _showShare = false;
      });
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      if (_showInfo || _showShare) {
        setState(() {
          _showInfo = false;
          _showShare = false;
        });
        return KeyEventResult.handled;
      }
      // 面板均未展开时 Esc 退出幻灯片，回传当前照片 ID 以便查看器同步位置。
      _exitSlideshow();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    _ensurePlaylist();
    if (_photos.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: TextButton(
            onPressed: _exitSlideshow,
            child: Text(AppLocalizations.of(context).photosDone),
          ),
        ),
      );
    }
    final photo = _currentPhoto;
    final showControls = _controlsVisible;
    final appearance = ref.watch(desktopAppearanceProvider);
    final darkEnv = MobileEnvPalette.resolveFor(
      brightness: Brightness.dark,
      accent: appearance.accent,
      solidSurface: appearance.mobileChromeSolid,
    );
    final darkTheme = OmniNestTheme.dark().withEnvPalette(darkEnv);
    return PopScope<Object?>(
      // 拦截系统返回手势/按键，经幂等 _exitSlideshow 同步回传当前 photoId 给查看器。
      canPop: _exiting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _exitSlideshow();
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Theme(
          data: darkTheme,
          child: Scaffold(
            backgroundColor: Colors.black,
            body: Builder(
              builder:
                  (stageContext) => Focus(
                    autofocus: true,
                    onKeyEvent: _onKeyEvent,
                    child: MouseRegion(
                      cursor:
                          _controlsVisible
                              ? MouseCursor.defer
                              : SystemMouseCursors.none,
                      onHover: (_) => _resetIdle(),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap:
                            () =>
                                MobileShellScope.isHosted(stageContext)
                                    ? _togglePlay()
                                    : _toggleControls(),
                        onHorizontalDragEnd: _onHorizontalDragEnd,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            FadeTransition(
                              opacity: _entryFade,
                              alwaysIncludeSemantics: true,
                              child: ScaleTransition(
                                scale: _entryScale,
                                child: _buildStage(
                                  stageContext,
                                  photo,
                                  showControls,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 幻灯片的用户动作面：切歌式导航、手势滑动、播放/暂停、chrome 显隐与全屏切换，
/// 以及收藏切换与原片下载。
///
/// 这些成员只读当前照片与能力判定、写的是交互态，不参与动画与预加载的状态机，
/// 因此从页面主体拆出；状态更新统一走 `_updateState`。
extension _PhotoSlideshowPageActions on _PhotoSlideshowPageState {
  Future<void> _toggleFavorite(PhotoItem photo) async {
    // 无 activity:write 的角色：按钮保留但点击明确提示无权限。
    if (!ref.read(userCapabilitiesProvider).canManageOwnActivity) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        AppLocalizations.of(context).errorForbidden,
        severity: OmniFeedbackSeverity.error,
      );
      return;
    }
    final wasFavorite = photo.favorite;
    try {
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
      if (!mounted) return;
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

  Future<void> _downloadPhoto(PhotoItem photo) async {
    // 幻灯片可能停留较长时间，下载前优先刷新详情以获取未过期的原图签名地址。
    PhotoItem effectivePhoto = photo;
    try {
      final fresh = await ref.refresh(photoDetailProvider(photo.id).future);
      if (!mounted) return;
      effectivePhoto = fresh;
    } on Object {
      // 刷新失败时回退使用当前快照里的签名地址，不中断下载尝试。
    }
    final sourceUrl = effectivePhoto.sourceUrl;
    if (sourceUrl == null || sourceUrl.isEmpty) return;
    try {
      if (kIsWeb) {
        // 与详情页同口径：等浏览器下载真的发起再反馈，
        // unawaited 会让外层 catch 看不见拒绝，用户点了没动静。
        await downloadPhotoBatchInBrowser(
          url: sourceUrl,
          fileName: effectivePhoto.downloadFileName,
        );
        if (!mounted) {
          return;
        }
        showOmniFeedback(
          context,
          AppLocalizations.of(context).photosDownloadStarted,
          severity: OmniFeedbackSeverity.success,
        );
        return;
      }
      final exportResult = await ref
          .read(photoCenterControllerProvider.notifier)
          .savePhotoFileToDisk(
            url: sourceUrl,
            sizeBytes: effectivePhoto.fileSize,
            suggestedName: effectivePhoto.downloadFileName,
          );
      if (!mounted || exportResult is PhotoExportCancelled) return;
      final l10n = AppLocalizations.of(context);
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
        failureToast(
          AppLocalizations.of(context),
          AppLocalizations.of(context).photosDownloadFailed,
          error,
        ),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  void _goNext() => unawaited(_goTo(_current + 1));

  void _goPrev() => unawaited(_goTo(_current - 1));

  /// 横向滑动切换：负速度为左滑（下一张），正速度为右滑（上一张）。
  void _onHorizontalDragEnd(DragEndDetails details) {
    _resetIdle();
    if (_photos.length < 2) return;
    final velocity = details.primaryVelocity ?? 0;
    if (velocity.abs() < 280) return;
    if (velocity < 0) {
      _goNext();
    } else {
      _goPrev();
    }
  }

  void _selectInterval(int seconds) {
    if (!SlideshowBottomArea.intervals.contains(seconds) ||
        seconds == _intervalSeconds) {
      return;
    }
    _updateState(() {
      _intervalSeconds = seconds;
      _progressController.duration = Duration(seconds: seconds);
      if (_isPlaying &&
          _phase == SlideshowPhase.ready &&
          _presentationVisible.isCompleted) {
        _progressController.forward(from: 0);
      }
    });
  }

  void _togglePlay() {
    _updateState(() {
      _isPlaying = !_isPlaying;
      if (_isPlaying) {
        if (_presentationVisible.isCompleted) {
          // 暂停恢复时从冻结位置续播，避免进度条归零重跑。
          if (_progressController.value >= 0.999) {
            _progressController.forward(from: 0);
          } else {
            _progressController.forward();
          }
        }
      } else {
        _progressController.stop();
        _idleTimer?.cancel();
      }
      _controlsVisible = true;
    });
    if (_isPlaying) {
      _scheduleIdleHide();
    }
  }

  void _resetIdle() {
    if (!mounted) return;
    // MouseRegion.onHover fires on every pointer move (Web/desktop). Only
    // rebuild when chrome was hidden; always setState would repaint the
    // whole page and stall the segmented progress bar.
    if (!_controlsVisible) {
      _updateState(() => _controlsVisible = true);
    }
    _scheduleIdleHide();
  }

  /// Toggle chrome on canvas tap: hide when shown, show + resume idle timer when hidden.
  ///
  /// Allowed while paused so the user can stay immersive; tap again to restore.
  void _toggleControls() {
    if (!mounted) return;
    _idleTimer?.cancel();
    if (_controlsVisible) {
      _updateState(() => _controlsVisible = false);
      return;
    }
    _resetIdle();
  }

  void _scheduleIdleHide() {
    _idleTimer?.cancel();
    _idleTimer = Timer(_idleHideDuration, () {
      if (!mounted) return;
      if (_isPlaying) _updateState(() => _controlsVisible = false);
    });
  }

  void _toggleFullscreen() {
    if (kIsWeb) {
      fs.toggleFullscreen();
      return;
    }
    ref.read(windowChromeControllerProvider.notifier).toggleFullscreen();
  }
}

/// 幻灯片画面层：照片舞台与右侧信息面板。

/// 扩展成员不算 State 实例成员，改状态必须走 _updateState，不能直接调 setState。
extension _PhotoSlideshowPageChrome on _PhotoSlideshowPageState {
  /// 舞台内容（照片层、控件与面板）：由 build 挂入场扩缩之下。
  Widget _buildStage(BuildContext context, PhotoItem photo, bool showControls) {
    if (MobileShellScope.isHosted(context)) {
      return _buildHostedSlideshowStage(context, photo);
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        switch (_phase) {
          SlideshowPhase.loading => SlideshowLoadingStage(photo: photo),
          SlideshowPhase.failed => SlideshowErrorRetry(
            onRetry: () => unawaited(_retryInitialLoad()),
          ),
          SlideshowPhase.ready => Stack(
            fit: StackFit.expand,
            children: [
              SlideshowBackdropLayers(
                transition: _transitionFade,
                transitioning: _transitioning,
                leavingFrame: _leavingFrame,
                enteringFrame: _currentFrame,
              ),
              SlideshowSlideLayers(
                transition: _transitionFade,
                transitioning: _transitioning,
                leavingFrame: _leavingFrame,
                enteringFrame: _currentFrame,
                intervalSeconds: _intervalSeconds,
                isPlaying: _isPlaying,
                deviceForm: SlideshowDeviceForm.desktop,
                hostedCaptionOverlay: false,
              ),
            ],
          ),
        },
        SlideshowGradients(visible: showControls),
        PhotoSlideshowTopBar(
          photo: photo,
          current: _current,
          total: _photos.length,
          visible: showControls,
          showInfo: _showInfo,
          showShare: _showShare,
          onClose: _exitSlideshow,
          onToggleFavorite: () => _toggleFavorite(photo),
          onToggleShare:
              () => _updateState(() {
                _showShare = !_showShare;
                if (_showShare) _showInfo = false;
              }),
          onDownload: () => unawaited(_downloadPhoto(photo)),
          onToggleInfo: () => _updateState(() => _showInfo = !_showInfo),
          onFullscreen: _toggleFullscreen,
        ),
        if (_photos.length > 1) ...[
          SlideshowArrow(right: false, visible: showControls, onTap: _goPrev),
          SlideshowArrow(right: true, visible: showControls, onTap: _goNext),
        ],
        SlideshowBottomArea(
          photo: photo,
          visible: showControls,
          isPlaying: _isPlaying,
          intervalSeconds: _intervalSeconds,
          onIntervalSelected: _selectInterval,
          thumbnailsVisible: _thumbnailsVisible,
          onTogglePlay: _togglePlay,
          onToggleThumbnails:
              () =>
                  _updateState(() => _thumbnailsVisible = !_thumbnailsVisible),
          segments: SlideshowSegments(
            count: _photos.length,
            current: _current,
            isPlaying: _isPlaying,
            progress: _progressController,
            onTap: (index) => unawaited(_goTo(index)),
          ),
          thumbnailStrip: SlideshowThumbnailStrip(
            photos: _photos,
            current: _current,
            onTap: (index) => unawaited(_goTo(index)),
          ),
        ),
        // 面板 scrim 在侧栏之下（zIndex 语义），点击空白处同时收起。
        if (_showInfo || _showShare)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap:
                  () => _updateState(() {
                    _showInfo = false;
                    _showShare = false;
                  }),
            ),
          ),
        _buildInfoPanel(context, photo),
        PhotoSharePanel(
          visible: _showShare,
          photo: photo,
          onDone:
              () => _updateState(() {
                _showShare = false;
              }),
        ),
      ],
    );
  }

  // ─── Info 面板 ───

  Widget _buildInfoPanel(BuildContext context, PhotoItem photo) {
    return PhotoPanelHost(
      visible: _showInfo,
      onClose: () => _updateState(() => _showInfo = false),
      child: PhotoInfoPanel(
        photo: photo,
        onShare:
            () => _updateState(() {
              _showInfo = false;
              _showShare = true;
            }),
      ),
    );
  }

  /// 移动端 Living-Glass 幻灯片舞台（`.mph-ss`）：居中输入字幕 + 顶部 2.6s 提示 +
  /// 底部 3 列控制坞（间隔 / 播放暂停 / 退出）与 `env.accent` 线性进度条。
  Widget _buildHostedSlideshowStage(BuildContext context, PhotoItem photo) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final preferZh = Localizations.localeOf(context).languageCode == 'zh';
    final safeTop = MediaQuery.paddingOf(context).top;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final size = MediaQuery.sizeOf(context);
    final width = size.width;
    final isTablet = size.shortestSide >= 700;
    final baseIndexText =
        '${(_current + 1).toString().padLeft(2, '0')} — '
        '${_photos.length.toString().padLeft(2, '0')}';
    final indexText =
        _isPlaying
            ? baseIndexText
            : '$baseIndexText · ${preferZh ? '已暂停' : 'Paused'}';
    final location = photo.locationDisplay(preferZh: preferZh);
    final captionTitle =
        (location != null && location.isNotEmpty) ? location : photo.title;
    final date = photo.dateTaken ?? photo.createdAt;
    final dateText =
        date == null
            ? null
            : '${date.year}-${date.month.toString().padLeft(2, '0')}-'
                '${date.day.toString().padLeft(2, '0')}';

    return OmniFeedbackBottomClearance(
      bottom: (size.height <= 480 ? 64.0 : 88.0) + safeBottom,
      child: Stack(
        fit: StackFit.expand,
        children: [
          switch (_phase) {
            SlideshowPhase.loading => SlideshowLoadingStage(photo: photo),
            SlideshowPhase.failed => SlideshowErrorRetry(
              onRetry: () => unawaited(_retryInitialLoad()),
            ),
            SlideshowPhase.ready => Stack(
              fit: StackFit.expand,
              children: [
                SlideshowBackdropLayers(
                  transition: _transitionFade,
                  transitioning: _transitioning,
                  leavingFrame: _leavingFrame,
                  enteringFrame: _currentFrame,
                ),
                SlideshowSlideLayers(
                  transition: _transitionFade,
                  transitioning: _transitioning,
                  leavingFrame: _leavingFrame,
                  enteringFrame: _currentFrame,
                  intervalSeconds: _intervalSeconds,
                  isPlaying: _isPlaying,
                  deviceForm: SlideshowFrameLayout.resolveDeviceForm(
                    viewportSize: size,
                    hosted: true,
                  ),
                  hostedCaptionOverlay: true,
                ),
              ],
            ),
          },
          Positioned(
            left: 24,
            right: 24,
            bottom:
                (MediaQuery.sizeOf(context).height <= 480 ? 56 : 84) +
                safeBottom,
            child: IgnorePointer(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    indexText,
                    style: const TextStyle(
                      fontSize: AppTypography.labelMicro,
                      letterSpacing: 1.6,
                      fontWeight: FontWeight.w700,
                      color: Colors.white70,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    captionTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: AppTypography.serifFamily,
                      fontFamilyFallback: AppTypography.serifFamilyFallback,
                      // ignore: font_size_whitelist
                      fontSize:
                          MediaQuery.sizeOf(context).height <= 480 ? 26 : 34,
                      height: 1.0,
                      // polarity-stable
                      color: Colors.white,
                      shadows: [
                        Shadow(
                          color: Colors.black.withValues(alpha: 0.8),
                          blurRadius: 16,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                  if (dateText != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      dateText,
                      style: TextStyle(
                        fontSize: AppTypography.bodySmall,
                        color: Colors.white.withValues(alpha: 0.74),
                        shadows: [
                          Shadow(
                            color: Colors.black.withValues(alpha: 0.8),
                            blurRadius: 8,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Positioned(
            top: safeTop + 20,
            left: 0,
            right: 0,
            child: Center(
              child: IgnorePointer(
                child: _HostedSlideshowHintPill(
                  label:
                      Localizations.localeOf(context).languageCode == 'zh'
                          ? '幻灯片已开始 · 点按暂停'
                          : 'Slideshow started · tap to pause',
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {},
              child: Container(
                padding: EdgeInsets.only(bottom: safeBottom),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      env.stage.withValues(alpha: 0.92),
                    ],
                    stops: const [0.0, 0.4],
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Center(
                      child: Container(
                        width:
                            isTablet
                                ? 520.0.clamp(0.0, width - 48)
                                : double.infinity,
                        height: 2,
                        margin: const EdgeInsets.symmetric(horizontal: 20),
                        decoration: BoxDecoration(
                          color: env.line25,
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: AnimatedBuilder(
                          animation: _progressController,
                          builder:
                              (context, _) => Align(
                                alignment: Alignment.centerLeft,
                                child: FractionallySizedBox(
                                  widthFactor: _progressController.value.clamp(
                                    0.0,
                                    1.0,
                                  ),
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: env.accent,
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                ),
                              ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: Row(
                          children: [
                            Expanded(
                              child: _HostedDockBtn(
                                icon: OmniIcons.clock,
                                label: '${_intervalSeconds}s',
                                onTap: () {
                                  const intervals =
                                      SlideshowBottomArea.intervals;
                                  final nextIndex =
                                      (intervals.indexOf(_intervalSeconds) +
                                          1) %
                                      intervals.length;
                                  final nextSeconds = intervals[nextIndex];
                                  _selectInterval(nextSeconds);
                                  final isZh =
                                      Localizations.localeOf(
                                        context,
                                      ).languageCode ==
                                      'zh';
                                  showOmniFeedback(
                                    context,
                                    isZh
                                        ? '切换间隔：$nextSeconds 秒'
                                        : 'Slide interval: ${nextSeconds}s',
                                  );
                                },
                              ),
                            ),
                            Expanded(
                              child: _HostedDockBtn(
                                icon:
                                    _isPlaying
                                        ? OmniIcons.pause
                                        : OmniIcons.play,
                                label:
                                    _isPlaying
                                        ? l10n.photosPause
                                        : l10n.photosPlay,
                                onTap: _togglePlay,
                              ),
                            ),
                            Expanded(
                              child: _HostedDockBtn(
                                icon: OmniIcons.close,
                                label: l10n.photosDone,
                                onTap: _exitSlideshow,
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
          ),
        ],
      ),
    );
  }
}

class _HostedDockBtn extends StatelessWidget {
  const _HostedDockBtn({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final OmniIconsData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          height: 46,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OmniIcon(
                icon: icon,
                size: 16,
                color: env.ink,
                filled: icon == OmniIcons.play,
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.bodySmall,
                    fontWeight: FontWeight.w600,
                    color: env.ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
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

/// 幻灯片启动提示胶囊：展示约 2.3 秒后按 `MotionToken.normal` 淡出。
class _HostedSlideshowHintPill extends StatefulWidget {
  const _HostedSlideshowHintPill({required this.label});

  final String label;

  @override
  State<_HostedSlideshowHintPill> createState() =>
      _HostedSlideshowHintPillState();
}

class _HostedSlideshowHintPillState extends State<_HostedSlideshowHintPill> {
  bool _visible = true;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    _hideTimer = Timer(const Duration(milliseconds: 2300), () {
      if (mounted) {
        setState(() => _visible = false);
      }
    });
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return AnimatedOpacity(
      opacity: _visible ? 1.0 : 0.0,
      duration: MotionToken.resolve(context, MotionToken.normal),
      alwaysIncludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: env.stage.withValues(alpha: 0.70),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: env.line15),
        ),
        child: Text(
          widget.label,
          style: TextStyle(
            fontSize: AppTypography.bodySmall,
            fontWeight: FontWeight.w600,
            color: env.ink,
          ),
        ),
      ),
    );
  }
}
