import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_viewer_stage_layout.dart';

/// 幻灯片端形态分类：桌面、平板、手机各自匹配对应的安全留白与比例裁切阈值。
enum SlideshowDeviceForm { desktop, tablet, phone }

/// 幻灯片单帧构图策略（参照 Apple Photos Memories / Google Photos / Lightroom 主流方案）：
/// - [fullBleedCover]：同方向且画幅接近屏幕比例、分辨率充足时满屏沉浸铺满（消除 3:2 / 4:3 / 16:9 间的尴尬细黑边）；
/// - [framedContain]：跨方向（如横屏平板播竖图、竖屏手机播横图）、超宽全景或低分辨率小图时，
///   在柔和色网背景之上以圆角画廊相框完整展陈，绝不粗暴裁切主体。
enum SlideshowFramePresentation { fullBleedCover, framedContain }

/// 幻灯片单帧几何布局解析结果。
@immutable
class SlideshowFrameLayout {
  const SlideshowFrameLayout({
    required this.presentation,
    required this.stagePadding,
    required this.frameRadius,
    required this.showFrameChrome,
    required this.kenBurnsScaleStart,
    required this.kenBurnsScaleDelta,
    required this.kenBurnsPanFraction,
    this.targetFrameRect,
  });

  final SlideshowFramePresentation presentation;
  final EdgeInsets stagePadding;
  final double frameRadius;
  final bool showFrameChrome;
  final double kenBurnsScaleStart;
  final double kenBurnsScaleDelta;
  final double kenBurnsPanFraction;

  /// [framedContain] 模式下画廊相框在视口内的精确展示矩形（含低清小图 2.0× 防糊上限）。
  final Rect? targetFrameRect;

  /// 根据当前视口尺寸与宿主形态判定幻灯片三端归属。
  static SlideshowDeviceForm resolveDeviceForm({
    required Size viewportSize,
    required bool hosted,
  }) {
    if (!hosted) return SlideshowDeviceForm.desktop;
    if (ResponsiveBreakpoints.isTabletViewport(viewportSize)) {
      return SlideshowDeviceForm.tablet;
    }
    return SlideshowDeviceForm.phone;
  }

  /// 按三端设备形态、照片原始像素与安全区，解析主流自适应幻灯片构图。
  ///
  /// [knownOriginalResolution] 标记传入的 [naturalWidth]/[naturalHeight] 是否来自
  /// 照片原始元数据或高清 preview 档；当仅来自缩略图（如列表元数据缺宽高且仍在首帧
  /// thumbnail 档）时，仅取其长宽比计算构图，不按缩略图像素误判为低清小图导致画面缩小跳变。
  factory SlideshowFrameLayout.resolve({
    required Size viewportSize,
    required EdgeInsets safePadding,
    required SlideshowDeviceForm deviceForm,
    int? naturalWidth,
    int? naturalHeight,
    double devicePixelRatio = 1.0,
    bool hostedCaptionOverlay = false,
    bool knownOriginalResolution = true,
  }) {
    if (viewportSize.isEmpty ||
        naturalWidth == null ||
        naturalHeight == null ||
        naturalWidth <= 0 ||
        naturalHeight <= 0) {
      return const SlideshowFrameLayout(
        presentation: SlideshowFramePresentation.framedContain,
        stagePadding: EdgeInsets.zero,
        frameRadius: 0.0,
        showFrameChrome: false,
        kenBurnsScaleStart: 1.015,
        kenBurnsScaleDelta: 0.045,
        kenBurnsPanFraction: 0.006,
      );
    }

    final photoAspect = naturalWidth / naturalHeight;
    final viewportAspect = viewportSize.width / viewportSize.height;
    final ratioDelta = math.max(
      photoAspect / viewportAspect,
      viewportAspect / photoAspect,
    );
    final sameOrientation =
        (photoAspect >= 0.98 && viewportAspect >= 1.0) ||
        (photoAspect <= 1.02 && viewportAspect <= 1.0);

    // 防止低分辨率小图（如表情包/缩略图）被强行拉伸为满屏 cover 导致严重糊化；
    // 仅在确知原图真实分辨率时触发降档，避免缩略图降采样宽度被误判成低清小图。
    final dpr = devicePixelRatio.clamp(1.0, 4.0);
    final longestSide = math.max(naturalWidth, naturalHeight);
    final hasSufficientRes =
        !knownOriginalResolution ||
        (longestSide >= 640 &&
            (naturalWidth >= viewportSize.width * dpr * 0.38 ||
                naturalHeight >= viewportSize.height * dpr * 0.38));

    // 三端主流满屏比例容差：
    // - 桌面（16:9 / 16:10 / 21:9）：1.28（3:2 / 16:10 贴合 16:9；超宽屏不强裁 4:3）；
    // - 平板（16:10 / 4:3）：1.38（4:3 / 3:2 / 16:9 同向照片均自然满铺，竖图则切优雅画廊相框）；
    // - 手机（9:19.5 / 9:16）：1.48（3:4 / 9:16 竖图顺滑满铺，横图则完整画框居中）。
    final coverTolerance = switch (deviceForm) {
      SlideshowDeviceForm.desktop => 1.28,
      SlideshowDeviceForm.tablet => 1.38,
      SlideshowDeviceForm.phone => 1.48,
    };

    if (sameOrientation && ratioDelta <= coverTolerance && hasSufficientRes) {
      return const SlideshowFrameLayout(
        presentation: SlideshowFramePresentation.fullBleedCover,
        stagePadding: EdgeInsets.zero,
        frameRadius: 0.0,
        showFrameChrome: false,
        kenBurnsScaleStart: 1.015,
        kenBurnsScaleDelta: 0.055,
        kenBurnsPanFraction: 0.008,
      );
    }

    final EdgeInsets stagePadding;
    final double frameRadius;
    switch (deviceForm) {
      case SlideshowDeviceForm.desktop:
        final horiz = (viewportSize.width * 0.075).clamp(48.0, 120.0);
        final top = (viewportSize.height * 0.08).clamp(48.0, 84.0);
        final bottom = (viewportSize.height * 0.10).clamp(64.0, 108.0);
        stagePadding = EdgeInsets.fromLTRB(horiz, top, horiz, bottom);
        frameRadius = 10.0;
      case SlideshowDeviceForm.tablet:
        final isLandscape = viewportSize.width > viewportSize.height;
        if (isLandscape) {
          final horiz = (viewportSize.width * 0.055).clamp(36.0, 72.0);
          final top = math.max(
            safePadding.top + 24.0,
            viewportSize.height * 0.055,
          );
          final bottom =
              hostedCaptionOverlay
                  ? safePadding.bottom + 156.0
                  : math.max(
                    safePadding.bottom + 48.0,
                    viewportSize.height * 0.08,
                  );
          stagePadding = EdgeInsets.fromLTRB(horiz, top, horiz, bottom);
        } else {
          final top = safePadding.top + 40.0;
          final bottom =
              hostedCaptionOverlay
                  ? safePadding.bottom + 172.0
                  : safePadding.bottom + 64.0;
          stagePadding = EdgeInsets.fromLTRB(28.0, top, 28.0, bottom);
        }
        frameRadius = 14.0;
      case SlideshowDeviceForm.phone:
        final shortLandscape =
            viewportSize.height <= 480.0 &&
            viewportSize.width > viewportSize.height;
        if (shortLandscape) {
          stagePadding = EdgeInsets.fromLTRB(
            32.0,
            16.0,
            32.0,
            hostedCaptionOverlay
                ? safePadding.bottom + 92.0
                : safePadding.bottom + 24.0,
          );
          frameRadius = 10.0;
        } else {
          stagePadding = EdgeInsets.fromLTRB(
            16.0,
            safePadding.top + 56.0,
            16.0,
            hostedCaptionOverlay
                ? safePadding.bottom + 168.0
                : safePadding.bottom + 48.0,
          );
          frameRadius = 12.0;
        }
    }

    final stageW = math.max(
      0.0,
      viewportSize.width - stagePadding.left - stagePadding.right,
    );
    final stageH = math.max(
      0.0,
      viewportSize.height - stagePadding.top - stagePadding.bottom,
    );
    final stageBounds = Rect.fromLTWH(
      stagePadding.left,
      stagePadding.top,
      stageW,
      stageH,
    );
    final targetRect = resolvePhotoDisplayRect(
      stageBounds: stageBounds,
      aspectRatio: photoAspect,
      naturalWidth: knownOriginalResolution ? naturalWidth : null,
      naturalHeight: knownOriginalResolution ? naturalHeight : null,
      devicePixelRatio: dpr,
      protectLowResUpscale:
          knownOriginalResolution && deviceForm != SlideshowDeviceForm.phone,
    );

    return SlideshowFrameLayout(
      presentation: SlideshowFramePresentation.framedContain,
      stagePadding: stagePadding,
      frameRadius: frameRadius,
      showFrameChrome: true,
      kenBurnsScaleStart: 1.0,
      kenBurnsScaleDelta: 0.042,
      kenBurnsPanFraction: 0.006,
      targetFrameRect: targetRect,
    );
  }
}
