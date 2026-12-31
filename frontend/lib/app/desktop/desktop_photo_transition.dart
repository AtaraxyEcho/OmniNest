import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_workspace_keep_alive.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/core/utils/image_decode_width.dart';
import 'package:omninest/features/photos/photo_dashboard.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_viewer_stage_layout.dart';

/// 照片卡片在窗口坐标系中的实时锚点快照，供查看器进出过渡展开/收起。
@immutable
class DesktopPhotoAnchorSnapshot {
  const DesktopPhotoAnchorSnapshot({
    required this.rect,
    required this.coverUrl,
    required this.aspectRatio,
    required this.borderRadius,
    this.naturalWidth,
    this.naturalHeight,
    this.tileCacheWidth,
    this.preciseAspectRatio = true,
  });

  final Rect rect;
  final String? coverUrl;
  final double aspectRatio;
  final double borderRadius;
  final int? naturalWidth;
  final int? naturalHeight;

  /// 与照片墙网格缩略图一致的量化解码宽度，保证进场首帧 100% 命中 ImageCache 零解码卡顿。
  final int? tileCacheWidth;

  /// 比例是否来自真实像素（已解码位图或元数据）。
  ///
  /// 三个来源都拿不到时只能按卡片矩形估算，那种比例与舞台最终的 contain 框
  /// 必然对不上；此时宁可退回居中淡入，也不做一次落地会二次跳变的飞行。
  final bool preciseAspectRatio;
}

/// 照片查看器当前舞台状态快照，供退出过渡时定位当前图片并缩回对应卡片。
@immutable
class DesktopPhotoViewerStageSnapshot {
  const DesktopPhotoViewerStageSnapshot({
    required this.photoId,
    required this.coverUrl,
    required this.aspectRatio,
    required this.infoOpen,
    required this.canFlyBack,
    this.imageKey,
    this.stageHighResReady = false,
  });

  final String photoId;
  final String? coverUrl;
  final double? aspectRatio;
  final bool infoOpen;
  final bool canFlyBack;
  final GlobalKey? imageKey;
  final bool stageHighResReady;
}

class _PhotoAnchorEntry {
  _PhotoAnchorEntry({
    required this.photoId,
    required this.context,
    required this.coverUrl,
    required this.aspectRatio,
    required this.naturalWidth,
    required this.naturalHeight,
    required this.borderRadius,
  });

  String photoId;
  final BuildContext context;
  String? coverUrl;
  double? aspectRatio;
  int? naturalWidth;
  int? naturalHeight;
  double borderRadius;
}

/// 桌面端照片墙与全窗查看器之间的跨 Navigator 锚点注册表。
///
/// 桌面端工作区位于内层 `ShellRoute` Navigator，而 `/photos/:photoId` 推在
/// 根 Navigator 上以保持照片墙零卸载与滚动位置不丢失；Flutter 原生 `Hero`
/// 无法跨 Navigator 飞行，因此通过本注册表在进出过渡期间读取源卡片与舞台的
/// 实时全局矩形，实现「点击放大展开、退出缩回原图」的共享元素过渡。
class DesktopPhotoTransitionRegistry {
  DesktopPhotoTransitionRegistry._();

  static final DesktopPhotoTransitionRegistry instance =
      DesktopPhotoTransitionRegistry._();

  final Map<String, List<_PhotoAnchorEntry>> _anchors =
      <String, List<_PhotoAnchorEntry>>{};
  final Set<Object> _settledOpaqueViewers = <Object>{};
  final ValueNotifier<bool> _opaqueViewerSettled = ValueNotifier<bool>(false);
  Object? _viewerOwner;
  DesktopPhotoViewerStageSnapshot? _viewerStage;

  DesktopPhotoViewerStageSnapshot? get viewerStage => _viewerStage;

  /// 全屏照片查看器已完成进场并完全不透明覆盖窗口时为 true；
  /// 供底层桌面工作区跳过离屏重绘（保留布局与锚点坐标），退场首帧立即恢复。
  ValueListenable<bool> get opaqueViewerSettledListenable =>
      _opaqueViewerSettled;

  void _setViewerOpaqueSettled(Object owner, bool settled) {
    final changed =
        settled
            ? _settledOpaqueViewers.add(owner)
            : _settledOpaqueViewers.remove(owner);
    if (!changed) {
      return;
    }
    final next = _settledOpaqueViewers.isNotEmpty;
    if (_opaqueViewerSettled.value != next) {
      _opaqueViewerSettled.value = next;
    }
  }

  void _register(_PhotoAnchorEntry entry) {
    final bucket = _anchors.putIfAbsent(
      entry.photoId,
      () => <_PhotoAnchorEntry>[],
    );
    if (!bucket.contains(entry)) {
      bucket.add(entry);
    }
  }

  void _unregister(_PhotoAnchorEntry entry) {
    final bucket = _anchors[entry.photoId];
    if (bucket == null) return;
    bucket.remove(entry);
    if (bucket.isEmpty) {
      _anchors.remove(entry.photoId);
    }
  }

  /// 查询指定照片在当前视口内可见的源卡片全局矩形。
  DesktopPhotoAnchorSnapshot? resolveAnchor(String photoId, {Rect? viewport}) {
    final bucket = _anchors[photoId];
    if (bucket == null || bucket.isEmpty) {
      return null;
    }
    for (var i = bucket.length - 1; i >= 0; i--) {
      final entry = bucket[i];
      if (!entry.context.mounted ||
          !DesktopWorkspaceActiveScope.isActive(entry.context)) {
        continue;
      }
      final renderObject = entry.context.findRenderObject();
      if (renderObject is! RenderBox ||
          !renderObject.attached ||
          !renderObject.hasSize ||
          renderObject.size.isEmpty) {
        continue;
      }
      final tileRect =
          renderObject.localToGlobal(Offset.zero) & renderObject.size;
      if (!tileRect.isFinite || tileRect.width < 4 || tileRect.height < 4) {
        continue;
      }
      if (viewport != null && !tileRect.overlaps(viewport)) {
        continue;
      }
      // 位置与比例都优先取卡片上已解码的位图：`localToGlobal` 会带上悬停
      // 放大/按压缩放，取位图自身矩形才能让飞行第一帧与用户看到的卡片
      // 完全重合；位图比例也含 EXIF 旋转，比元数据可靠。
      final cover = _probeDecodedCover(renderObject);
      final rect = cover?.rect ?? tileRect;
      final metaRatio =
          (entry.aspectRatio != null && entry.aspectRatio! > 0)
              ? entry.aspectRatio
              : null;
      final ratio =
          cover?.aspectRatio ?? metaRatio ?? (rect.width / rect.height);
      final dpr = MediaQuery.maybeDevicePixelRatioOf(entry.context) ?? 1.0;
      // 兜底位图必须与网格当时用的解码宽度一致才能命中 ImageCache：
      // 网格约束的是卡片布局宽度（scale: 1, max: 1024），不是悬停放大后的矩形。
      final tileCacheWidth = quantizedDecodeWidth(
        logicalWidth: renderObject.size.width,
        devicePixelRatio: dpr,
        step: 128,
        min: 128,
        max: 640,
        scale: 1,
      );
      return DesktopPhotoAnchorSnapshot(
        rect: rect,
        coverUrl: entry.coverUrl,
        aspectRatio: ratio,
        borderRadius: entry.borderRadius,
        naturalWidth: entry.naturalWidth,
        naturalHeight: entry.naturalHeight,
        tileCacheWidth: tileCacheWidth,
        preciseAspectRatio: cover != null || metaRatio != null,
      );
    }
    return null;
  }

  /// 由查看器同步当前正在展示的照片与舞台状态，保证翻页后退出也能缩回当前照片。
  void updateViewerStage(
    Object owner,
    DesktopPhotoViewerStageSnapshot snapshot,
  ) {
    _viewerOwner = owner;
    _viewerStage = snapshot;
  }

  /// 查看器卸载时释放自身登记的舞台快照。
  void clearViewerStage(Object owner) {
    if (identical(_viewerOwner, owner)) {
      _viewerOwner = null;
      _viewerStage = null;
    }
  }

  /// 读取查看器舞台图片的实时全局矩形，保证退出动画从像素对齐的位置起步。
  Rect? resolveViewerImageRect() {
    final key = _viewerStage?.imageKey;
    final context = key?.currentContext;
    if (context == null || !context.mounted) {
      return null;
    }
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox ||
        !renderObject.attached ||
        !renderObject.hasSize ||
        renderObject.size.isEmpty) {
      return null;
    }
    final rect = renderObject.localToGlobal(Offset.zero) & renderObject.size;
    if (!rect.isFinite || rect.width < 4 || rect.height < 4) {
      return null;
    }
    return rect;
  }

  /// 按与 `_ViewerStage` 完全同源的 [PhotoViewerStageLayout.resolve] 与
  /// [resolvePhotoDisplayRect] 规则推算目标落点矩形，确保落地交接零像素跳变。
  static Rect computeViewerTargetRect(
    Size viewportSize, {
    required double aspectRatio,
    required bool infoOpen,
    EdgeInsets safePadding = EdgeInsets.zero,
    bool hasFilmstrip = true,
    int? naturalWidth,
    int? naturalHeight,
    double devicePixelRatio = 1.0,
  }) {
    final stageLayout = PhotoViewerStageLayout.resolve(
      viewportSize: viewportSize,
      safePadding: safePadding,
      isDesktop: true,
      isTablet: false,
      chromeVisible: true,
      slideshowActive: false,
      hasFilmstrip: hasFilmstrip,
      sidePanelOpen: infoOpen,
      sidePanelWidth: 326.0,
    );
    final stageRect = stageLayout.stagePadding.deflateRect(
      Offset.zero & viewportSize,
    );
    if (stageRect.width <= 0 || stageRect.height <= 0) {
      return Offset.zero & viewportSize;
    }
    final safeRatio =
        aspectRatio.isFinite && aspectRatio > 0 ? aspectRatio : 1.0;
    final displayRect = resolvePhotoDisplayRect(
      stageBounds: Offset.zero & stageRect.size,
      aspectRatio: safeRatio,
      naturalWidth: naturalWidth,
      naturalHeight: naturalHeight,
      devicePixelRatio: devicePixelRatio,
      protectLowResUpscale: true,
    );
    return displayRect.shift(stageRect.topLeft);
  }

  @visibleForTesting
  void reset() {
    _anchors.clear();
    _viewerOwner = null;
    _viewerStage = null;
  }
}

/// 照片墙卡片锚点包装：挂载期间向 [DesktopPhotoTransitionRegistry] 登记当前卡片。
class DesktopPhotoAnchor extends StatefulWidget {
  const DesktopPhotoAnchor({
    required this.photo,
    required this.borderRadius,
    required this.child,
    super.key,
  });

  final PhotoItem photo;
  final double borderRadius;
  final Widget child;

  @override
  State<DesktopPhotoAnchor> createState() => _DesktopPhotoAnchorState();
}

class _DesktopPhotoAnchorState extends State<DesktopPhotoAnchor> {
  _PhotoAnchorEntry? _entry;

  double? _aspectRatioOf(PhotoItem photo) {
    final width = photo.width;
    final height = photo.height;
    if (width != null && height != null && width > 0 && height > 0) {
      return width / height;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    final entry = _PhotoAnchorEntry(
      photoId: widget.photo.id,
      context: context,
      coverUrl: widget.photo.coverUrl,
      aspectRatio: _aspectRatioOf(widget.photo),
      naturalWidth: widget.photo.width,
      naturalHeight: widget.photo.height,
      borderRadius: widget.borderRadius,
    );
    _entry = entry;
    DesktopPhotoTransitionRegistry.instance._register(entry);
  }

  @override
  void didUpdateWidget(covariant DesktopPhotoAnchor oldWidget) {
    super.didUpdateWidget(oldWidget);
    final entry = _entry;
    if (entry == null) return;
    if (oldWidget.photo.id != widget.photo.id) {
      DesktopPhotoTransitionRegistry.instance._unregister(entry);
      entry.photoId = widget.photo.id;
      DesktopPhotoTransitionRegistry.instance._register(entry);
    }
    entry
      ..coverUrl = widget.photo.coverUrl
      ..aspectRatio = _aspectRatioOf(widget.photo)
      ..naturalWidth = widget.photo.width
      ..naturalHeight = widget.photo.height
      ..borderRadius = widget.borderRadius;
  }

  @override
  void dispose() {
    final entry = _entry;
    if (entry != null) {
      DesktopPhotoTransitionRegistry.instance._unregister(entry);
      _entry = null;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// 过渡飞行状态作用域：通过稳定的 [Animation] 引用传递背景与控件透明度，
/// 整个 520ms 进场 / 440ms 退场期间仅在起止状态切换时触发两次重建，
/// 彻底消除每帧重建整棵 `DesktopPhotoViewerPage` 与全屏 `Opacity` 离屏合成的卡顿。
class DesktopPhotoTransitionFlightScope extends InheritedWidget {
  const DesktopPhotoTransitionFlightScope({
    required this.hideStageImage,
    required this.isInFlight,
    this.backdropOpacity = kAlwaysCompleteAnimation,
    this.chromeOpacity = kAlwaysCompleteAnimation,
    this.tileCachePhotoId,
    this.tileCacheWidth,
    this.landingPhotoId,
    this.landingAspectRatio,
    this.stageCachePhotoId,
    this.stageCacheWidth,
    required super.child,
    super.key,
  });

  final bool hideStageImage;
  final bool isInFlight;
  final Animation<double> backdropOpacity;
  final Animation<double> chromeOpacity;
  final String? tileCachePhotoId;
  final int? tileCacheWidth;

  /// 刚落地那张照片的 id 与飞行落点比例。
  ///
  /// 舞台若拿不到 `PhotoItem.width/height`，只能等高清图解码后由 intrinsic
  /// 尺寸决定大小；飞行落点却是按网格卡片比例算的，落地瞬间就会出现
  /// 「先按卡片比例、约 1 秒后跳成真实比例」的二段跳。这里把落点比例留给
  /// 舞台，让落地框从一开始就与飞行终点几何一致。
  final String? landingPhotoId;
  final double? landingAspectRatio;

  /// 飞行卡与舞台共用的解码宽度（同一张照片）。
  ///
  /// 样例里从卡片起飞的就是最终那张 `<img>`：全程保持终态清晰度，落地不换图。
  /// 这里让飞行卡与舞台的 `DesktopCover` 传同一个量化解码宽度，命中同一份
  /// ImageCache 位图，落地只交接几何、不交接像素。
  final String? stageCachePhotoId;
  final int? stageCacheWidth;

  static DesktopPhotoTransitionFlightScope? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<
          DesktopPhotoTransitionFlightScope
        >();
  }

  /// 指定照片的飞行落点比例；不是同一张照片时返回 null。
  static double? landingAspectOf(BuildContext context, String photoId) {
    final scope = maybeOf(context);
    if (scope == null || scope.landingPhotoId != photoId) {
      return null;
    }
    return scope.landingAspectRatio;
  }

  static bool shouldHideStageImage(BuildContext context) =>
      maybeOf(context)?.hideStageImage ?? false;

  static bool isInFlightOf(BuildContext context) =>
      maybeOf(context)?.isInFlight ?? false;

  static Animation<double> backdropOpacityOf(BuildContext context) =>
      maybeOf(context)?.backdropOpacity ?? kAlwaysCompleteAnimation;

  static Animation<double> chromeOpacityOf(BuildContext context) =>
      maybeOf(context)?.chromeOpacity ?? kAlwaysCompleteAnimation;

  static int? warmTileCacheWidthFor(BuildContext context, String photoId) {
    final scope = maybeOf(context);
    if (scope == null || scope.tileCachePhotoId != photoId) {
      return null;
    }
    return scope.tileCacheWidth;
  }

  /// 指定照片飞行卡与舞台共用的解码宽度；不是同一张照片时返回 null。
  static int? stageCacheWidthFor(BuildContext context, String photoId) {
    final scope = maybeOf(context);
    if (scope == null || scope.stageCachePhotoId != photoId) {
      return null;
    }
    return scope.stageCacheWidth;
  }

  @override
  bool updateShouldNotify(DesktopPhotoTransitionFlightScope oldWidget) =>
      oldWidget.hideStageImage != hideStageImage ||
      oldWidget.isInFlight != isInFlight ||
      oldWidget.backdropOpacity != backdropOpacity ||
      oldWidget.chromeOpacity != chromeOpacity ||
      oldWidget.tileCachePhotoId != tileCachePhotoId ||
      oldWidget.tileCacheWidth != tileCacheWidth ||
      oldWidget.landingPhotoId != landingPhotoId ||
      oldWidget.landingAspectRatio != landingAspectRatio ||
      oldWidget.stageCachePhotoId != stageCachePhotoId ||
      oldWidget.stageCacheWidth != stageCacheWidth;
}

/// 由路由主进度派生的轻量透明度动画，不持有独立 Ticker，仅在渲染层驱动淡入淡出。
class _DerivedOpacityAnimation extends Animation<double>
    with AnimationWithParentMixin<double> {
  _DerivedOpacityAnimation({required this.parent, required this.evaluate});

  @override
  final Animation<double> parent;
  final double Function(double rawT, bool isReverse) evaluate;

  @override
  double get value {
    final rawT = parent.value.clamp(0.0, 1.0);
    final status = parent.status;
    if (status == AnimationStatus.completed) return 1.0;
    if (status == AnimationStatus.dismissed) return 0.0;
    final isReverse = status == AnimationStatus.reverse;
    return evaluate(rawT, isReverse).clamp(0.0, 1.0);
  }
}

/// 桌面照片查看器进出过渡包装：有源卡片锚点时从源矩形放大展开、退出缩回原卡片；
/// 无源锚点（直达深链、查看器翻页至屏外或缩放/旋转状态）时回退为居中缩放淡入淡出。
class DesktopPhotoViewerTransition extends StatefulWidget {
  const DesktopPhotoViewerTransition({
    required this.initialPhotoId,
    required this.animation,
    required this.child,
    super.key,
  });

  final String initialPhotoId;
  final Animation<double> animation;
  final Widget child;

  @override
  State<DesktopPhotoViewerTransition> createState() =>
      _DesktopPhotoViewerTransitionState();
}

class _DesktopPhotoViewerTransitionState
    extends State<DesktopPhotoViewerTransition> {
  static const double _fallbackMinScale = 0.88;

  AnimationStatus? _latchedStatus;
  DesktopPhotoAnchorSnapshot? _flightSource;
  Rect? _flightTarget;
  String? _flightPhotoId;
  String? _flightCoverUrl;
  int? _flightCacheWidth;
  int? _flightFallbackCacheWidth;
  String? _lastTileCachePhotoId;
  int? _lastTileCacheWidth;
  String? _lastLandingPhotoId;
  double? _lastLandingAspectRatio;
  String? _lastStageCachePhotoId;
  int? _lastStageCacheWidth;

  late Animation<double> _backdropAnimation;
  late Animation<double> _chromeAnimation;
  late Animation<double> _fallbackOpacityAnimation;
  late Animation<double> _fallbackScaleAnimation;

  @override
  void initState() {
    super.initState();
    _bindAnimations(widget.animation);
    widget.animation.addStatusListener(_handleAnimationStatus);
    _syncOpaqueOcclusion(widget.animation.status, deferSettle: true);
  }

  @override
  void didUpdateWidget(covariant DesktopPhotoViewerTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      oldWidget.animation.removeStatusListener(_handleAnimationStatus);
      _bindAnimations(widget.animation);
      widget.animation.addStatusListener(_handleAnimationStatus);
      _syncOpaqueOcclusion(widget.animation.status, deferSettle: true);
    }
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_handleAnimationStatus);
    DesktopPhotoTransitionRegistry.instance._setViewerOpaqueSettled(
      this,
      false,
    );
    super.dispose();
  }

  void _syncOpaqueOcclusion(
    AnimationStatus status, {
    required bool deferSettle,
  }) {
    if (status == AnimationStatus.completed) {
      if (deferSettle) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && widget.animation.status == AnimationStatus.completed) {
            DesktopPhotoTransitionRegistry.instance._setViewerOpaqueSettled(
              this,
              true,
            );
          }
        });
      } else {
        DesktopPhotoTransitionRegistry.instance._setViewerOpaqueSettled(
          this,
          true,
        );
      }
      return;
    }
    DesktopPhotoTransitionRegistry.instance._setViewerOpaqueSettled(
      this,
      false,
    );
  }

  void _bindAnimations(Animation<double> parent) {
    // 样例 desktop.css:347 + motion.css:79-81：
    // - 入场：背景 350ms（前 67%）平稳暗下，顶栏/箭头在 22%..94% 柔顺浮现；
    // - 退场：顶栏/胶片条/模糊底在 300ms（rawT 1.0 → 0.32）先行散去，背景 440ms 随图收束。
    _backdropAnimation = _DerivedOpacityAnimation(
      parent: parent,
      evaluate:
          (rawT, isReverse) =>
              isReverse
                  ? Curves.easeOut.transform(rawT)
                  : Curves.easeOut.transform((rawT / 0.67).clamp(0.0, 1.0)),
    );
    _chromeAnimation = _DerivedOpacityAnimation(
      parent: parent,
      evaluate:
          (rawT, isReverse) =>
              isReverse
                  ? Curves.easeOut.transform(
                    ((rawT - 0.32) / 0.68).clamp(0.0, 1.0),
                  )
                  : Curves.easeOut.transform(
                    ((rawT - 0.22) / 0.72).clamp(0.0, 1.0),
                  ),
    );
    _fallbackOpacityAnimation = _DerivedOpacityAnimation(
      parent: parent,
      evaluate:
          (rawT, isReverse) =>
              isReverse
                  ? (1.0 - DesktopMotion.skeletonCurve.transform(1.0 - rawT))
                  : DesktopMotion.ease.transform(rawT),
    );
    _fallbackScaleAnimation = Tween<double>(
      begin: _fallbackMinScale,
      end: 1.0,
    ).animate(_fallbackOpacityAnimation);
  }

  void _handleAnimationStatus(AnimationStatus status) {
    if (!mounted) return;
    _syncOpaqueOcclusion(status, deferSettle: false);
    setState(() {});
  }

  bool _resolveInitialHasFilmstrip(BuildContext context, String photoId) {
    try {
      final container = ProviderScope.containerOf(context, listen: false);
      final browseScope = container.read(photoBrowseScopeProvider);
      if (browseScope.contains(photoId)) {
        return browseScope.photos.length > 1;
      }
      final items =
          container.read(photoListProvider).asData?.value.items ??
          const <PhotoItem>[];
      return items.length > 1;
    } on Object {
      return true;
    }
  }

  void _syncFlightPlan(
    Size viewportSize,
    EdgeInsets safePadding,
    double devicePixelRatio,
  ) {
    final status = widget.animation.status;
    if (status == AnimationStatus.completed ||
        status == AnimationStatus.dismissed) {
      _latchedStatus = status;
      _flightSource = null;
      _flightTarget = null;
      _flightPhotoId = null;
      _flightCoverUrl = null;
      _flightCacheWidth = null;
      return;
    }
    if (_latchedStatus == status) {
      return;
    }
    _latchedStatus = status;
    final viewport = Offset.zero & viewportSize;
    final registry = DesktopPhotoTransitionRegistry.instance;

    if (status == AnimationStatus.forward) {
      final anchor = registry.resolveAnchor(
        widget.initialPhotoId,
        viewport: viewport,
      );
      final coverUrl = anchor?.coverUrl;
      // 比例只是按卡片估的（位图未解码、元数据也缺）就不飞：落点注定与
      // 舞台最终尺寸对不上，宁可退回居中淡入，也不要一次落地就跳的动画。
      if (anchor != null &&
          anchor.preciseAspectRatio &&
          coverUrl != null &&
          coverUrl.isNotEmpty) {
        _flightSource = anchor;
        _flightPhotoId = widget.initialPhotoId;
        _flightCoverUrl = coverUrl;
        _lastTileCachePhotoId = widget.initialPhotoId;
        _lastTileCacheWidth = anchor.tileCacheWidth;
        final landing = DesktopPhotoTransitionRegistry.computeViewerTargetRect(
          viewportSize,
          aspectRatio: anchor.aspectRatio,
          infoOpen: false,
          safePadding: safePadding,
          hasFilmstrip: _resolveInitialHasFilmstrip(
            context,
            widget.initialPhotoId,
          ),
          naturalWidth: anchor.naturalWidth,
          naturalHeight: anchor.naturalHeight,
          devicePixelRatio: devicePixelRatio,
        );
        _flightTarget = landing;
        // 飞行阶段就用终态解码宽度：起飞后几十毫秒内高清位图接上，落地时
        // 舞台命中同一份 ImageCache，不再出现「模糊 → 突然变清晰」。
        _flightCacheWidth = _decodeWidthFor(landing, devicePixelRatio);
        _flightFallbackCacheWidth = anchor.tileCacheWidth;
        _lastLandingPhotoId = widget.initialPhotoId;
        _lastLandingAspectRatio = landing.width / landing.height;
        _lastStageCachePhotoId = widget.initialPhotoId;
        _lastStageCacheWidth = _flightCacheWidth;
      } else {
        _clearFlightPlan();
      }
      return;
    }

    if (status == AnimationStatus.reverse) {
      final stage = registry.viewerStage;
      if (stage != null && !stage.canFlyBack) {
        _clearFlightPlan();
        return;
      }
      final targetPhotoId = stage?.photoId ?? widget.initialPhotoId;
      final anchor = registry.resolveAnchor(targetPhotoId, viewport: viewport);
      final coverUrl = stage?.coverUrl ?? anchor?.coverUrl;
      if (anchor != null && coverUrl != null && coverUrl.isNotEmpty) {
        final targetRect =
            registry.resolveViewerImageRect() ??
            DesktopPhotoTransitionRegistry.computeViewerTargetRect(
              viewportSize,
              aspectRatio: stage?.aspectRatio ?? anchor.aspectRatio,
              infoOpen: stage?.infoOpen ?? false,
              safePadding: safePadding,
              hasFilmstrip: _resolveInitialHasFilmstrip(context, targetPhotoId),
              naturalWidth: anchor.naturalWidth,
              naturalHeight: anchor.naturalHeight,
              devicePixelRatio: devicePixelRatio,
            );
        _flightSource = anchor;
        _flightPhotoId = targetPhotoId;
        _flightCoverUrl = coverUrl;
        _flightTarget = targetRect;
        _flightFallbackCacheWidth = anchor.tileCacheWidth;
        _lastLandingPhotoId = targetPhotoId;
        _lastLandingAspectRatio = targetRect.width / targetRect.height;
        // 若舞台已完成高清解码则复用舞台的量化宽度，否则复用卡片已缓存的位图，
        // 确保退场首帧同样 100% 命中 ImageCache 零解码顿挫。
        _flightCacheWidth =
            (stage?.stageHighResReady ?? false)
                ? _decodeWidthFor(targetRect, devicePixelRatio)
                : anchor.tileCacheWidth;
        _lastStageCachePhotoId = targetPhotoId;
        _lastStageCacheWidth = _flightCacheWidth;
      } else {
        _clearFlightPlan();
      }
    }
  }

  /// 飞行卡与舞台共用的量化解码宽度：按落点显示宽度超采样一档。
  ///
  /// 与 `PortalMediaThumbnail` 保持同一套量化参数，窗口缩放时同一视觉档位
  /// 复用同一份位图；上限 2400 避免 4K 窗口把原图整幅解到内存里。
  static int _decodeWidthFor(Rect rect, double devicePixelRatio) =>
      quantizedDecodeWidth(
        logicalWidth: rect.width,
        devicePixelRatio: devicePixelRatio,
        step: 128,
        min: 256,
        max: 2400,
        scale: 2,
      );

  void _clearFlightPlan() {
    _flightSource = null;
    _flightTarget = null;
    _flightPhotoId = null;
    _flightCoverUrl = null;
    _flightCacheWidth = null;
    _flightFallbackCacheWidth = null;
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return widget.child;
    }
    final viewportSize = MediaQuery.sizeOf(context);
    final safePadding = MediaQuery.paddingOf(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    _syncFlightPlan(viewportSize, safePadding, dpr);

    final status = widget.animation.status;
    final isInFlight =
        status == AnimationStatus.forward || status == AnimationStatus.reverse;
    if (!isInFlight) {
      return DesktopPhotoTransitionFlightScope(
        hideStageImage: false,
        isInFlight: false,
        backdropOpacity: kAlwaysCompleteAnimation,
        chromeOpacity: kAlwaysCompleteAnimation,
        tileCachePhotoId: _lastTileCachePhotoId,
        tileCacheWidth: _lastTileCacheWidth,
        landingPhotoId: _lastLandingPhotoId,
        landingAspectRatio: _lastLandingAspectRatio,
        stageCachePhotoId: _lastStageCachePhotoId,
        stageCacheWidth: _lastStageCacheWidth,
        child: widget.child,
      );
    }

    final source = _flightSource;
    final target = _flightTarget;
    final coverUrl = _flightCoverUrl;
    final photoId = _flightPhotoId;
    if (source == null ||
        target == null ||
        coverUrl == null ||
        photoId == null) {
      return DesktopPhotoTransitionFlightScope(
        hideStageImage: false,
        isInFlight: true,
        backdropOpacity: _backdropAnimation,
        chromeOpacity: _chromeAnimation,
        child: FadeTransition(
          opacity: _fallbackOpacityAnimation,
          alwaysIncludeSemantics: true,
          child: ScaleTransition(
            scale: _fallbackScaleAnimation,
            alignment: Alignment.center,
            child: widget.child,
          ),
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        DesktopPhotoTransitionFlightScope(
          hideStageImage: true,
          isInFlight: true,
          backdropOpacity: _backdropAnimation,
          chromeOpacity: _chromeAnimation,
          tileCachePhotoId: _lastTileCachePhotoId,
          tileCacheWidth: _lastTileCacheWidth,
          landingPhotoId: _lastLandingPhotoId,
          landingAspectRatio: _lastLandingAspectRatio,
          stageCachePhotoId: _lastStageCachePhotoId,
          stageCacheWidth: _lastStageCacheWidth,
          child: widget.child,
        ),
        _PhotoFlightCard(
          animation: widget.animation,
          isReverse: status == AnimationStatus.reverse,
          source: source,
          target: target,
          photoId: photoId,
          coverUrl: coverUrl,
          cacheWidth: _flightCacheWidth,
          fallbackCacheWidth: _flightFallbackCacheWidth,
        ),
      ],
    );
  }
}

/// 取子树中第一张已解码位图的真实比例与它在窗口中的矩形。
///
/// 样例 `Photos.tsx:246` 用 `naturalWidth/naturalHeight` 计算舞台尺寸，
/// 数据里的 ratio 只是网格排版的提示值；`getBoundingClientRect()` 取到的
/// 又是带 hover/active 变换后的可见矩形。两点都对齐，飞行第一帧才能与
/// 用户看到的那张卡片严丝合缝。
({double aspectRatio, Rect rect})? _probeDecodedCover(RenderObject root) {
  ({double aspectRatio, Rect rect})? found;
  void visit(RenderObject node) {
    if (found != null) {
      return;
    }
    if (node is RenderImage &&
        node.attached &&
        node.hasSize &&
        !node.size.isEmpty) {
      final image = node.image;
      if (image != null && image.width > 0 && image.height > 0) {
        found = (
          aspectRatio: image.width / image.height,
          rect: node.localToGlobal(Offset.zero) & node.size,
        );
        return;
      }
    }
    if (node is PhotoDecodedImageHost &&
        node is RenderBox &&
        node.attached &&
        node.hasSize &&
        !node.size.isEmpty) {
      final image = (node as PhotoDecodedImageHost).decodedImage;
      if (image != null && image.width > 0 && image.height > 0) {
        found = (
          aspectRatio: image.width / image.height,
          rect: node.localToGlobal(Offset.zero) & node.size,
        );
        return;
      }
    }
    node.visitChildren(visit);
  }

  visit(root);
  return found;
}

/// 飞行图层与圆角裁剪器。
///
/// 复用主库的运动曲线、锚点快照与封面组件，独立成 part 只为把
/// desktop_photo_transition.dart 压回源码行数棘轮以内。

/// 样例 `Photos.tsx:278` `clipPath: inset(vy vx round r)` 的硬件加速圆角矩形裁剪器：
/// 使用 `CustomClipper<RRect>` + `ClipRRect` 走 Skia/Impeller 快速路径，
/// 飞行图固定按目标尺寸布局一次，逐帧仅更新 GPU 矩阵与圆角裁剪，零重排零路径光栅化。
class _FlipInsetClipper extends CustomClipper<RRect> {
  const _FlipInsetClipper({
    required this.vx,
    required this.vy,
    required this.radius,
  });

  final double vx;
  final double vy;
  final double radius;

  @override
  RRect getClip(Size size) {
    final left = vx.clamp(0.0, size.width / 2);
    final top = vy.clamp(0.0, size.height / 2);
    final rect = Rect.fromLTRB(
      left,
      top,
      math.max(left, size.width - left),
      math.max(top, size.height - top),
    );
    return RRect.fromRectAndRadius(rect, Radius.circular(radius));
  }

  @override
  bool shouldReclip(_FlipInsetClipper oldClipper) =>
      oldClipper.vx != vx || oldClipper.vy != vy || oldClipper.radius != radius;
}

/// 独立飞行层：仅包裹单张照片的 GPU `Transform` + `ClipRRect`，
/// `RepaintBoundary(child: DesktopCover)` 经 `AnimatedBuilder.child` 缓存，
/// 全程零子树重建、零二次解码、零离屏全屏合成。
class _PhotoFlightCard extends StatelessWidget {
  const _PhotoFlightCard({
    required this.animation,
    required this.isReverse,
    required this.source,
    required this.target,
    required this.photoId,
    required this.coverUrl,
    required this.cacheWidth,
    this.fallbackCacheWidth,
  });

  final Animation<double> animation;
  final bool isReverse;
  final DesktopPhotoAnchorSnapshot source;
  final Rect target;
  final String photoId;
  final String coverUrl;

  /// 与舞台共用的终态解码宽度：起飞即按终态清晰度渲染，落地不换像素。
  final int? cacheWidth;

  /// 终态位图就绪前的兜底：网格里已经解码好的位图，命中 ImageCache 零等待。
  final int? fallbackCacheWidth;

  @override
  Widget build(BuildContext context) {
    // 样例 Photos.tsx:273-286 精确 FLIP 参数（只需在起飞前算一次）。
    final coverScale = math.max(
      source.rect.width / math.max(1.0, target.width),
      source.rect.height / math.max(1.0, target.height),
    );
    final startVx = math.max(
      0.0,
      (target.width - source.rect.width / coverScale) / 2.0,
    );
    final startVy = math.max(
      0.0,
      (target.height - source.rect.height / coverScale) / 2.0,
    );
    final startTx = source.rect.center.dx - target.center.dx;
    final startTy = source.rect.center.dy - target.center.dy;
    final startRadius = source.borderRadius / math.max(0.05, coverScale);
    const double endRadius = 4.0;

    // 兜底层优先零拷贝承接 PhotoGridImagePipeline 中已在屏幕上的网格位图，
    // 未命中时再退回 ImageCache 网格宽度图，保证起飞第一帧与卡片像素无缝衔接。
    const blank = ColoredBox(color: DesktopPalette.stageBlack);
    final legacyWarm =
        fallbackCacheWidth == null
            ? blank
            : DesktopCover(
              url: coverUrl,
              kind: DesktopCoverKind.network,
              fit: BoxFit.cover,
              fallback: blank,
              fallbackIcon: DesktopIcons.image,
              cacheKey: 'desktop-photo-$photoId',
              cacheWidth: fallbackCacheWidth,
            );
    final warm = WarmPhotoGridSnapshot(
      photoId: photoId,
      fit: BoxFit.cover,
      fallback: legacyWarm,
    );
    final staticPhoto = RepaintBoundary(
      key: const ValueKey<String>('desktop-photo-flight-card'),
      child: DesktopCover(
        url: coverUrl,
        kind: DesktopCoverKind.network,
        fit: BoxFit.cover,
        fallback: warm,
        fallbackIcon: DesktopIcons.image,
        cacheKey: 'desktop-photo-$photoId',
        cacheWidth: cacheWidth,
      ),
    );

    return Positioned.fromRect(
      rect: target,
      child: ExcludeSemantics(
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: animation,
            child: staticPhoto,
            builder: (context, child) {
              final rawT = animation.value.clamp(0.0, 1.0);
              // 样例 Photos.tsx:286,301：入场 cubic-bezier(.22,.8,.24,1)，
              // 退场 cubic-bezier(.4,0,.2,1) 柔和收束回网格卡片。
              final curvedT =
                  isReverse
                      ? (1.0 -
                              DesktopMotion.skeletonCurve.transform(1.0 - rawT))
                          .clamp(0.0, 1.0)
                      : DesktopMotion.ease.transform(rawT).clamp(0.0, 1.0);
              final curTx = ui.lerpDouble(startTx, 0.0, curvedT)!;
              final curTy = ui.lerpDouble(startTy, 0.0, curvedT)!;
              final curScale = ui.lerpDouble(coverScale, 1.0, curvedT)!;
              final curVx = ui.lerpDouble(startVx, 0.0, curvedT)!;
              final curVy = ui.lerpDouble(startVy, 0.0, curvedT)!;
              final curRadius = ui.lerpDouble(startRadius, endRadius, curvedT)!;
              final matrix = Matrix4.translationValues(curTx, curTy, 0.0)
                ..scaleByDouble(curScale, curScale, 1.0, 1.0);

              return Transform(
                alignment: Alignment.center,
                filterQuality: FilterQuality.medium,
                transform: matrix,
                child: ClipRRect(
                  clipper: _FlipInsetClipper(
                    vx: curVx,
                    vy: curVy,
                    radius: curRadius,
                  ),
                  child: child,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
