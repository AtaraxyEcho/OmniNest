import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_control_layout.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';

/// 阅读器唯一几何事实源：测量、分页、恢复、渲染四处统一从此处取值。
///
/// 由 [_ReaderViewPageState] 在 `LayoutBuilder` 中缓存为 `lastViewportMetrics`，
/// `computePageWidth()` 与 `computePageHeight()` 优先读缓存，杜绝在 `dispose()`
/// 期间访问 defunct Element 的 `MediaQuery` 引发断言崩溃。
@immutable
class ReaderViewportMetrics {
  const ReaderViewportMetrics({
    required this.viewportSize,
    required this.isSpread,
    required this.usesBookSpreadShell,
    required this.frameSize,
    required this.halfWidth,
    required this.pageInsets,
    required this.pageWidth,
    required this.pageHeight,
    required this.folioBottom,
    required this.scrollColumnMaxWidth,
    required this.scrollHorizontalPadding,
    required this.textScale,
    this.flatSpreadGutter = 0.0,
  });

  final Size viewportSize;

  /// 是否以双页并排渲染（含 3D 图书双页与滑动/淡入平面双栏）。
  final bool isSpread;

  /// 是否套用 3D 精装书壳与深色书桌背景（仅 `pageTurnMode == 'cover'` 宽屏启用）。
  final bool usesBookSpreadShell;
  final Size frameSize;
  final double halfWidth;
  final EdgeInsets? pageInsets;
  final double pageWidth;
  final double pageHeight;
  final double folioBottom;
  final double scrollColumnMaxWidth;
  final double scrollHorizontalPadding;
  final double textScale;

  /// 平面双栏模式中缝宽度（非平面双栏为 0）。
  final double flatSpreadGutter;

  /// 页边旁批轨道所需的最小单侧留白（像素），渲染层与分页层共用同一阈值。
  static const double marginSidenoteMinWidth = 220.0;

  /// 当前视口与分栏形态是否具备足够右侧留白以排布 Tufte 页边旁批。
  ///
  /// 双栏（3D 图书或平面双栏）、手机端及桌面窄窗留白不足时恒为 false，
  /// 此时「页边旁批」模式自动无损回落为段间夹批，避免批注隐身。
  bool get supportsMarginSidenotes {
    if (isSpread) return false;
    final rightMargin = (viewportSize.width - pageWidth) * 0.5;
    return rightMargin >= marginSidenoteMinWidth;
  }

  /// 当前视口下是否实际以段间夹批形式呈现正文批注（含窄窗/双栏从旁批自动回落）。
  bool usesInterlinearAnnotations(ReaderViewSettings settings) {
    if (settings.isInterlinearAnnotationMode) return true;
    if (settings.isMarginAnnotationMode && !supportsMarginSidenotes) {
      return true;
    }
    return false;
  }

  /// 是否向当前设备开放「页边旁批」选项（手机端永远无足够页边留白，直接隐藏）。
  static bool allowsMarginAnnotationOption({
    required Size viewportSize,
    required bool mobileDevice,
  }) {
    if (viewportSize.shortestSide < 600.0) return false;
    if (mobileDevice && viewportSize.shortestSide < 700.0) return false;
    return true;
  }

  /// 双页模式强制偶数页对齐（偶左奇右，对齐样例 `ReaderView.tsx:100`）。
  int alignPageIndex(int index) {
    if (index <= 0) return 0;
    return isSpread ? index - (index % 2) : index;
  }

  /// 是否向当前设备/视口开放「单栏 / 双栏」设置项。
  ///
  /// 手机端（短边 < 600dp，或移动平台上非平板形态 `< 700dp`）以及不支持翻页的
  /// 手机端 Web 一律不开放双栏选项；仅桌面端、桌面端 Web 与大屏平板开放。
  static bool allowsDoubleColumnOption({
    required Size viewportSize,
    required bool mobileDevice,
    required bool supportsPageMode,
  }) {
    if (!supportsPageMode) return false;
    if (viewportSize.shortestSide < 600.0) return false;
    if (mobileDevice && viewportSize.shortestSide < 700.0) return false;
    return true;
  }

  static ReaderViewportMetrics resolve({
    required Size viewportSize,
    required ReaderViewSettings settings,
    required double textScale,
    EdgeInsets safePadding = EdgeInsets.zero,
    bool? mobileDevice,
  }) {
    final isMobile = mobileDevice ?? isMobilePlatform;
    final isPageMode = settings.readingMode == 'page';
    final w = viewportSize.width;
    final h = viewportSize.height;

    // 有效单字宽（em-based）：遵循 Readium CSS / WCAG 1.4.8 规范，
    // 随字号与系统缩放同比放宽版心，杜绝大字号在大屏上退化成窄条。
    final em =
        settings.fontSize *
        textScale *
        (1.0 + ReaderViewSettings.bodyLetterSpacingScale);

    // 自由缩放窗口连续安全护边：窄窗/分屏优先保证内容占比，宽屏预留悬停箭头位。
    final double minSidePad;
    if (w < 600.0) {
      minSidePad = (w * 0.06).clamp(20.0, 32.0);
    } else if (w < 1000.0) {
      minSidePad = 32.0 + ((w - 600.0) / 400.0) * 24.0;
    } else {
      minSidePad = math.max(64.0, w * 0.055);
    }
    final availableSingleW = math.max(80.0, w - minSidePad * 2);

    // 三档版心（默认 standard 为黄金宽单栏：~38 CJK 字/行，上限 1080px）。
    final (targetEm, absMaxCol, desktopFloor) = switch (settings.marginPreset) {
      'narrow' => (44.0, 1260.0, 820.0),
      'wide' => (31.0, 860.0, 620.0),
      _ => (38.0, 1080.0, 760.0),
    };
    final emCol = (em * targetEm).clamp(480.0, absMaxCol);
    final floorCol =
        w >= 1000.0 ? math.min(availableSingleW, desktopFloor) : 0.0;
    final singleColW = math.min(availableSingleW, math.max(emCol, floorCol));

    // 3D 图书模式（cover）：平板及以上且未显式强切单栏时双页摊开。
    final isBookSpread =
        isPageMode &&
        settings.pageTurnMode == 'cover' &&
        viewportSize.shortestSide >= 600;

    // 滑动/淡入平面双栏：默认宽单栏，严禁向手机端开放；仅在平板/桌面大屏且用户选「双栏」、
    // 单半栏至少容纳 18 个汉字时启用；窗口缩窄或字号极大时无损自动回落宽单栏。
    const flatGutter = 64.0;
    final candidateSpreadW = math.min(w - minSidePad * 2, 1880.0);
    final candidateHalfColW = (candidateSpreadW - flatGutter) / 2.0;
    final doubleColumnMinShortestSide = isMobile ? 700.0 : 600.0;
    final isFlatSpread =
        isPageMode &&
        !isBookSpread &&
        settings.columnMode == 'double' &&
        w >= 1040.0 &&
        viewportSize.shortestSide >= doubleColumnMinShortestSide &&
        candidateHalfColW >= math.max(260.0, em * 18.0);

    final isSpread = isBookSpread || isFlatSpread;
    final frameSize =
        isBookSpread ? _resolveSpreadFrame(viewportSize) : viewportSize;
    final halfWidth = isSpread ? frameSize.width / 2.0 : frameSize.width;

    final controlLayout = ReaderControlLayout.resolve(
      viewport: viewportSize,
      fontSize: settings.fontSize,
      textScale: textScale,
    );

    final marginScale = switch (settings.marginPreset) {
      'narrow' => 0.85,
      'wide' => 1.20,
      _ => 1.0,
    };

    // 滚动模式与翻页单栏共享同一份 em-based 黄金版心宽度。
    final scrollHPad =
        w < 720.0 ? (controlLayout.horizontalPadding * marginScale) : 32.0;
    final scrollMaxW = singleColW + scrollHPad * 2;

    EdgeInsets? pageInsets;
    double folioBottom;
    if (isBookSpread) {
      final topPad = (frameSize.height * 0.055).clamp(36.0, 58.0);
      final bottomPad = (frameSize.height * 0.055).clamp(38.0, 60.0);
      final sidePad = (halfWidth * 0.08 * marginScale).clamp(24.0, 72.0);
      pageInsets = EdgeInsets.only(
        left: sidePad,
        right: sidePad,
        top: topPad,
        bottom: bottomPad,
      );
      folioBottom = (bottomPad * 0.34).clamp(12.0, 22.0);
    } else if (isFlatSpread) {
      final topPad = (h * 0.055).clamp(44.0, 68.0);
      final bottomPad = (h * 0.048).clamp(38.0, 56.0);
      final outerSidePad = math.max(minSidePad, (w - candidateSpreadW) / 2.0);
      final innerHalfGutter = flatGutter / 2.0;
      // 平面双栏左右叶对称：内距按均分半宽留足中缝与外护边，测量与渲染共享同一 pageWidth。
      final hEach = (outerSidePad + innerHalfGutter) / 2.0;
      pageInsets = EdgeInsets.only(
        left: hEach,
        right: hEach,
        top: topPad,
        bottom: bottomPad,
      );
      folioBottom = 14.0;
    } else if (isPageMode && w >= 900.0) {
      final hPad = math.max(minSidePad, (frameSize.width - singleColW) / 2.0);
      final topPad = (frameSize.height * 0.055).clamp(44.0, 68.0);
      final bottomPad = (frameSize.height * 0.048).clamp(38.0, 56.0);
      pageInsets = EdgeInsets.only(
        left: hPad,
        right: hPad,
        top: topPad,
        bottom: bottomPad,
      );
      folioBottom = 14.0;
    } else if (isPageMode) {
      final hPad =
          w >= 600.0
              ? math.max(minSidePad, (frameSize.width - singleColW) / 2.0)
              : (controlLayout.horizontalPadding * marginScale).clamp(
                18.0,
                40.0,
              );
      pageInsets = EdgeInsets.fromLTRB(
        hPad,
        math.max(24.0, safePadding.top + 16),
        hPad,
        math.max(36.0, safePadding.bottom + 24),
      );
      folioBottom = 14.0;
    } else {
      folioBottom = 14.0;
    }

    final scrollContentOuterW = math.min(scrollMaxW, w);
    final pageWidth =
        isPageMode
            ? math.max(80.0, halfWidth - (pageInsets?.horizontal ?? 0.0))
            : math.max(80.0, scrollContentOuterW - scrollHPad * 2);

    // 页码 folio 落在底部安全内边距内，不再额外扣减 24px，显著提升大屏与矮窗纵向利用率。
    final pageHeight = math.max(
      1.0,
      frameSize.height - (pageInsets?.vertical ?? 0.0),
    );

    return ReaderViewportMetrics(
      viewportSize: viewportSize,
      isSpread: isSpread,
      usesBookSpreadShell: isBookSpread,
      frameSize: frameSize,
      halfWidth: halfWidth,
      pageInsets: pageInsets,
      pageWidth: pageWidth,
      pageHeight: pageHeight,
      folioBottom: folioBottom,
      scrollColumnMaxWidth: scrollMaxW,
      scrollHorizontalPadding: scrollHPad,
      textScale: textScale,
      flatSpreadGutter: isFlatSpread ? flatGutter : 0.0,
    );
  }

  static Size _resolveSpreadFrame(Size viewport) {
    // 双侧保留悬浮翻页箭头区，2K/4K 大屏高度上限放宽至 1320px 以匹配宽屏比例。
    final horizontalPad = viewport.width >= 960 ? 128.0 : 124.0;
    final maxW = math.max(320.0, viewport.width - horizontalPad);
    final maxH = math.max(320.0, viewport.height - 112.0);
    final ratio = (maxW / maxH).clamp(1.05, 1.48);
    final h = math.min(1320.0, math.min(maxH, maxW / ratio));
    return Size(h * ratio, h);
  }
}
