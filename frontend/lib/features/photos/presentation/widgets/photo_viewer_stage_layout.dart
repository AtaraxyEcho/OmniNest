import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_viewer_flight.dart';

/// 平板横屏查看器右侧浮岛抽屉（信息/分享）是否启用。
bool isPhotoTabletSideDrawerLayout(Size viewportSize) {
  return ResponsiveBreakpoints.isTabletViewport(viewportSize) &&
      viewportSize.width >= 820 &&
      viewportSize.width > viewportSize.height;
}

/// 平板横屏查看器右侧信息/分享抽屉宽度（按屏宽自适应，避免过窄折行或过宽压迫画面）。
double photoTabletSideDrawerWidth(double viewportWidth) {
  return (viewportWidth * 0.30).clamp(340.0, 388.0).toDouble();
}

/// 照片查看器三端统一舞台布局结果：浏览态展陈留白、沉浸态满幅、抽屉展开态让位。
@immutable
class PhotoViewerStageLayout {
  const PhotoViewerStageLayout({
    required this.stagePadding,
    required this.imageRadius,
    required this.showStageShadow,
  });

  final EdgeInsets stagePadding;
  final double imageRadius;
  final bool showStageShadow;

  /// 根据设备形态、屏幕尺寸、控栏显隐、胶片条与信息抽屉状态计算舞台内边距与圆角。
  ///
  /// 对齐 Apple Photos / Google Photos / Immich 策略：
  /// - 沉浸态或幻灯片自动隐藏控栏时归零留白与圆角，纯黑全幅看图；
  /// - 浏览态为顶底浮层与胶片条让出安全展示区，避免控栏压图和 3% 尴尬细黑边；
  /// - 平板横屏/桌面端展开右侧抽屉时同步缩进右侧边距，照片完整可见不被遮挡。
  factory PhotoViewerStageLayout.resolve({
    required Size viewportSize,
    required EdgeInsets safePadding,
    required bool isDesktop,
    required bool isTablet,
    required bool chromeVisible,
    bool slideshowActive = false,
    bool hasFilmstrip = false,
    bool sidePanelOpen = false,
    double sidePanelWidth = 360.0,
    bool bottomPanelOpen = false,
    double bottomPanelHeight = 0.0,
  }) {
    final immersive = !chromeVisible || slideshowActive;
    if (immersive && !sidePanelOpen && !bottomPanelOpen) {
      return const PhotoViewerStageLayout(
        stagePadding: EdgeInsets.zero,
        imageRadius: 0.0,
        showStageShadow: false,
      );
    }

    if (isDesktop) {
      final compact = viewportSize.width <= 760;
      final left = compact ? 16.0 : 88.0;
      final top = compact ? 64.0 : 68.0;
      final bottom = hasFilmstrip ? (compact ? 92.0 : 102.0) : 32.0;
      final right = sidePanelOpen && !compact ? sidePanelWidth + 24.0 : left;
      return PhotoViewerStageLayout(
        stagePadding: EdgeInsets.fromLTRB(left, top, right, bottom),
        imageRadius: 4.0,
        showStageShadow: false,
      );
    }

    if (isTablet) {
      final sideDrawerLayout = isPhotoTabletSideDrawerLayout(viewportSize);
      final top =
          math.max(safePadding.top, 16.0) + (sideDrawerLayout ? 64.0 : 60.0);
      if (sideDrawerLayout) {
        final sideInset = (viewportSize.width * 0.045).clamp(40.0, 64.0);
        final bottom =
            safePadding.bottom +
            (chromeVisible ? (hasFilmstrip ? 138.0 : 84.0) : 24.0);
        final right = sidePanelOpen ? sidePanelWidth + 24.0 : sideInset;
        return PhotoViewerStageLayout(
          stagePadding: EdgeInsets.fromLTRB(sideInset, top, right, bottom),
          imageRadius: 8.0,
          showStageShadow: true,
        );
      }
      final bottom =
          bottomPanelOpen
              ? bottomPanelHeight + 16.0
              : safePadding.bottom + (hasFilmstrip ? 132.0 : 80.0);
      return PhotoViewerStageLayout(
        stagePadding: EdgeInsets.fromLTRB(24.0, top, 24.0, bottom),
        imageRadius: 6.0,
        showStageShadow: true,
      );
    }

    // 手机端水平保满宽以利用有限宽度，垂直方向为顶栏与底部胶片/动作行留出安全区。
    final top = safePadding.top + 56.0;
    final bottom =
        bottomPanelOpen
            ? math.min(bottomPanelHeight, viewportSize.height * 0.45)
            : safePadding.bottom + (hasFilmstrip ? 124.0 : 74.0);
    return PhotoViewerStageLayout(
      stagePadding: EdgeInsets.fromLTRB(0.0, top, 0.0, bottom),
      imageRadius: 0.0,
      showStageShadow: false,
    );
  }
}

/// 在安全舞台内按原图比例计算展示矩形，并在桌面/平板端对低分辨率小图做防糊放大保护。
///
/// 始终坚持 `BoxFit.contain`（绝不静默裁切用户原图）；当图片固有分辨率远小于舞台时，
/// 最多放大至原始逻辑像素的 2.0×（同时不小于 300dp 视觉保底），避免表情包或缩略图糊满全屏。
Rect resolvePhotoDisplayRect({
  required Rect stageBounds,
  required double? aspectRatio,
  int? naturalWidth,
  int? naturalHeight,
  int quarterTurns = 0,
  double devicePixelRatio = 1.0,
  bool protectLowResUpscale = false,
}) {
  final contain = photoStageImageRect(stageBounds, aspectRatio);
  if (!protectLowResUpscale ||
      stageBounds.isEmpty ||
      naturalWidth == null ||
      naturalHeight == null ||
      naturalWidth <= 0 ||
      naturalHeight <= 0) {
    return contain;
  }
  final effectiveDpr = devicePixelRatio.clamp(1.0, 4.0);
  var rawW = quarterTurns.isOdd ? naturalHeight : naturalWidth;
  var rawH = quarterTurns.isOdd ? naturalWidth : naturalHeight;
  // 若元数据未按 EXIF 交换宽高但已解码位图比例方向相反，自动对齐方向避免误限错轴。
  if (aspectRatio != null &&
      aspectRatio.isFinite &&
      aspectRatio > 0 &&
      rawW != rawH &&
      (rawW > rawH) != (aspectRatio > 1.0)) {
    final swap = rawW;
    rawW = rawH;
    rawH = swap;
  }
  final logicalW = rawW / effectiveDpr;
  final logicalH = rawH / effectiveDpr;
  const maxUpscaleFactor = 2.0;
  final minFloor = math.min(
    300.0,
    math.min(stageBounds.width, stageBounds.height),
  );
  final maxW = math.max(logicalW * maxUpscaleFactor, minFloor);
  final maxH = math.max(logicalH * maxUpscaleFactor, minFloor);
  if (contain.width <= maxW && contain.height <= maxH) {
    return contain;
  }
  final scale = math.min(maxW / contain.width, maxH / contain.height);
  if (!scale.isFinite || scale <= 0 || scale >= 1.0) {
    return contain;
  }
  final nextW = contain.width * scale;
  final nextH = contain.height * scale;
  return Rect.fromCenter(
    center: stageBounds.center,
    width: nextW,
    height: nextH,
  );
}

/// 智能双击缩放倍率（Fit ↔ Fill / 2.4× 细节检视）：
///
/// 当原图与舞台宽高比差异明显（如横屏平板看竖图、手机看全景图或超长截图）时，
/// 首次双击直接缩放到短边铺满舞台（Fill），否则按 2.4× 细节检视倍率放大。
double resolvePhotoDoubleTapScale({
  required Size stageSize,
  required Size imageSize,
  double defaultInspectScale = 2.4,
}) {
  if (stageSize.isEmpty || imageSize.isEmpty) {
    return defaultInspectScale;
  }
  final coverScale = math.max(
    stageSize.width / imageSize.width,
    stageSize.height / imageSize.height,
  );
  if (coverScale.isFinite && coverScale >= 1.35 && coverScale <= 3.6) {
    return coverScale;
  }
  return defaultInspectScale;
}
