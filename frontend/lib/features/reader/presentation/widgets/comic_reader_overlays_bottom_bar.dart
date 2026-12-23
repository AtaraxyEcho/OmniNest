part of 'comic_reader_overlays.dart';

/// 漫画阅读器的统一底部控制栏（对齐 `.bk-foot` 单行居中样式，RTL 自动反转进度条，
/// 支持拖动进度条实时预览页码区间与百分比，双页显示 `Pages X–Y of TOTAL`）。
class ComicReaderBottomBar extends StatefulWidget {
  const ComicReaderBottomBar({
    required this.currentPageIndex,
    required this.totalPages,
    required this.isPageMode,
    required this.settings,
    required this.onPrevious,
    required this.onNext,
    required this.onSeek,
    required this.onShowContents,
    this.onSwitchReadingMode,
    this.visible = true,
    this.isLightCanvas = false,
    this.isRtl = false,
    this.isDualPage = false,
    this.visibleEndPageIndex,
    this.resolvePreviewPageRange,
    this.previewThumbnailBuilder,
    this.zoomScale = 1.0,
    this.onResetZoom,
    this.onHoverChanged,
    super.key,
  });

  final int currentPageIndex;
  final int totalPages;
  final bool isPageMode;
  final ReaderViewSettings settings;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final ValueChanged<int> onSeek;
  final VoidCallback onShowContents;
  final VoidCallback? onSwitchReadingMode;

  /// 控件条显隐：子树常驻语义树，隐藏时仅淡出并屏蔽指针。
  final bool visible;

  /// 漫画画布是否为浅色纸底模式（控制底栏渐变、按钮与进度文字极性）。
  final bool isLightCanvas;

  /// RTL 日漫模式：自动反转进度条方向（`TextDirection.rtl`）。
  final bool isRtl;

  /// 双页模式：显示 `Pages X–Y of TOTAL`。
  final bool isDualPage;

  /// 当前跨页可见末页索引（0-based）。
  final int? visibleEndPageIndex;

  /// 拖动预览页码解析为所在跨页槽的起止页索引，保持与静止态双页区间口径完全一致。
  final ({int start, int end}) Function(int pageIndex)? resolvePreviewPageRange;

  /// 拖动进度条气泡中的 72px 页面缩略图构造器（对齐原型 Comic.tsx:125, comic.css:31-33）。
  final Widget Function(int pageIndex)? previewThumbnailBuilder;

  /// 当前缩放倍率（> 1.02 时展示可点击复位徽标）。
  final double zoomScale;
  final VoidCallback? onResetZoom;
  final ValueChanged<bool>? onHoverChanged;

  @override
  State<ComicReaderBottomBar> createState() => _ComicReaderBottomBarState();
}

class _ComicReaderBottomBarState extends State<ComicReaderBottomBar> {
  int? _previewPageIndex;

  @override
  void didUpdateWidget(ComicReaderBottomBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.totalPages != widget.totalPages) {
      _previewPageIndex = null;
    }
  }

  void _handlePreviewChanged(int? pageIndex) {
    if (_previewPageIndex != pageIndex) {
      setState(() => _previewPageIndex = pageIndex);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final totalPages = widget.totalPages;
    final maxPage = totalPages <= 1 ? 1.0 : (totalPages - 1).toDouble();
    final settings = widget.settings;
    final lightPalette = ReaderReadingPalette.comicLight;
    final isLightCanvas = widget.isLightCanvas;
    final barForeground =
        isLightCanvas ? lightPalette.onSurface : settings.bookDeskTextColor;
    final textColor =
        isLightCanvas
            ? lightPalette.onSurfaceVariant
            : settings.bookDeskTextColor.withValues(alpha: 0.82);
    final barAccent =
        isLightCanvas ? lightPalette.accent : ReaderReadingPalette.dark.accent;
    final isPreviewing = _previewPageIndex != null;
    final clampedRaw =
        (_previewPageIndex ?? widget.currentPageIndex)
            .clamp(0, math.max(0, totalPages - 1))
            .toInt();
    final int displayStartIndex;
    final int displayEndIndex;
    if (isPreviewing) {
      final range = widget.resolvePreviewPageRange?.call(clampedRaw);
      displayStartIndex =
          (range?.start ?? clampedRaw)
              .clamp(0, math.max(0, totalPages - 1))
              .toInt();
      displayEndIndex =
          math
              .max(displayStartIndex, range?.end ?? clampedRaw)
              .clamp(0, math.max(0, totalPages - 1))
              .toInt();
    } else {
      displayStartIndex = clampedRaw;
      displayEndIndex =
          math
              .max(
                displayStartIndex,
                widget.visibleEndPageIndex ?? displayStartIndex,
              )
              .clamp(0, math.max(0, totalPages - 1))
              .toInt();
    }
    final showDualRange =
        (isPreviewing
            ? widget.resolvePreviewPageRange != null
            : widget.isDualPage) &&
        displayEndIndex > displayStartIndex;
    final pageLabel =
        totalPages <= 0
            ? '0 / 0'
            : (showDualRange
                ? l10n.readerPageRange(
                  displayStartIndex + 1,
                  math.min(totalPages, displayEndIndex + 1),
                  totalPages,
                )
                : l10n.readerPageOf(displayStartIndex + 1, totalPages));
    final percent =
        totalPages <= 0
            ? 0
            : (((displayEndIndex + 1) / totalPages).clamp(0.0, 1.0) * 100)
                .round();

    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: IgnorePointer(
        ignoring: !widget.visible,
        child: MouseRegion(
          onEnter: (_) => widget.onHoverChanged?.call(true),
          onExit: (_) => widget.onHoverChanged?.call(false),
          child: AnimatedContainer(
            duration: MotionToken.reduced(context, MotionToken.pageSwitch),
            curve: Curves.easeOutCubic,
            transform: Matrix4.translationValues(0, widget.visible ? 0 : 8, 0),
            child: AnimatedOpacity(
              opacity: widget.visible ? 1 : 0,
              duration: MotionToken.reduced(context, MotionToken.pageSwitch),
              curve: Curves.easeOutCubic,
              alwaysIncludeSemantics: true,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors:
                        isLightCanvas
                            ? [
                              lightPalette.surface.withValues(alpha: 0),
                              lightPalette.surface.withValues(alpha: 0.96),
                            ]
                            : [
                              Colors.black.withValues(alpha: 0),
                              Colors.black.withValues(alpha: 0.86),
                            ],
                    stops: const [0, 0.58],
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final viewport = MediaQuery.sizeOf(context);
                      final shortLandscape =
                          viewport.height <= 480 &&
                          viewport.width > viewport.height;
                      final layout = ReaderControlLayout.resolve(
                        viewport: Size(constraints.maxWidth, viewport.height),
                        fontSize: AppTypography.titleMedium,
                      );
                      final compact =
                          layout.density == ReaderControlDensity.compact;

                      final scrubFrac =
                          totalPages <= 1
                              ? 0.0
                              : (clampedRaw / (totalPages - 1)).clamp(0.0, 1.0);
                      final bubbleFrac =
                          widget.isRtl ? 1.0 - scrubFrac : scrubFrac;
                      final compactLabel =
                          totalPages <= 0
                              ? '0 / 0'
                              : (showDualRange
                                  ? '${displayStartIndex + 1}–${displayEndIndex + 1} / $totalPages'
                                  : '${displayStartIndex + 1} / $totalPages');

                      Widget buildPreviewBubble() {
                        final thumb = widget.previewThumbnailBuilder?.call(
                          displayStartIndex,
                        );
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Align(
                            alignment: Alignment(
                              (bubbleFrac * 2 - 1).clamp(-0.85, 0.85),
                              0,
                            ),
                            child: IgnorePointer(
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.90),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.16),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.45,
                                      ),
                                      blurRadius: 18,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (thumb != null) ...[
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: SizedBox(
                                          width: 72,
                                          height: 100,
                                          child: thumb,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                    ],
                                    Text(
                                      compactLabel,
                                      style: TextStyle(
                                        color: settings.bookDeskTextColor,
                                        fontSize: AppTypography.labelSmall,
                                        fontWeight: FontWeight.w600,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }

                      if (!compact) {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(40, 10, 40, 18),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 900),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (isPreviewing && totalPages > 0)
                                    buildPreviewBubble(),
                                  Row(
                                    children: [
                                      SizedBox(
                                        width: 152,
                                        child: Text(
                                          pageLabel,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: textColor,
                                            fontSize: AppTypography.bodySmall,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Directionality(
                                          textDirection:
                                              widget.isRtl
                                                  ? TextDirection.rtl
                                                  : TextDirection.ltr,
                                          child: _ComicPageSlider(
                                            currentPageIndex: displayEndIndex,
                                            totalPages: totalPages,
                                            maxPage: maxPage,
                                            settings: settings,
                                            isLightCanvas: isLightCanvas,
                                            onPreviewChanged:
                                                _handlePreviewChanged,
                                            onSeek: widget.onSeek,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      if (widget.zoomScale > 1.02 &&
                                          widget.onResetZoom != null) ...[
                                        GestureDetector(
                                          onTap: widget.onResetZoom,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: barAccent.withValues(
                                                alpha: 0.16,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              '${(widget.zoomScale * 100).round()}%',
                                              style: TextStyle(
                                                color: barAccent,
                                                fontSize:
                                                    AppTypography.bodySmall,
                                                fontWeight: FontWeight.w600,
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                      ],
                                      SizedBox(
                                        width: 78,
                                        child: Text(
                                          widget.isRtl
                                              ? '${l10n.readerProgressPercent(percent)} · RTL'
                                              : l10n.readerProgressPercent(
                                                percent,
                                              ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.right,
                                          style: TextStyle(
                                            color: textColor,
                                            fontSize: AppTypography.bodySmall,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }

                      // 手机紧凑态对齐原型单行 `.cmx-bar`：[目录] [进度条] [页码]，
                      // 拖动进度条时在滑块上方浮现带 72px 缩略图的 `.cmx-bubble` 预览气泡。
                      return Padding(
                        padding: EdgeInsets.fromLTRB(
                          12,
                          shortLandscape ? 6 : 10,
                          16,
                          shortLandscape ? 6 : 10,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isPreviewing && totalPages > 0)
                              buildPreviewBubble(),
                            Row(
                              children: [
                                _ComicControlButton(
                                  icon: Icons.toc_rounded,
                                  tooltip: l10n.readerTableOfContents,
                                  settings: settings,
                                  isLightCanvas: isLightCanvas,
                                  onPressed: widget.onShowContents,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Directionality(
                                    textDirection:
                                        widget.isRtl
                                            ? TextDirection.rtl
                                            : TextDirection.ltr,
                                    child: _ComicPageSlider(
                                      currentPageIndex: displayEndIndex,
                                      totalPages: totalPages,
                                      maxPage: maxPage,
                                      settings: settings,
                                      isLightCanvas: isLightCanvas,
                                      onPreviewChanged: _handlePreviewChanged,
                                      onSeek: widget.onSeek,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                if (widget.zoomScale > 1.02 &&
                                    widget.onResetZoom != null) ...[
                                  GestureDetector(
                                    onTap: widget.onResetZoom,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: barAccent.withValues(
                                          alpha: 0.16,
                                        ),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: barAccent.withValues(
                                            alpha: 0.32,
                                          ),
                                        ),
                                      ),
                                      child: Text(
                                        '${(widget.zoomScale * 100).round()}%',
                                        style: TextStyle(
                                          color: barAccent,
                                          fontSize: AppTypography.labelMicro,
                                          fontWeight: FontWeight.w700,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                Text(
                                  '$compactLabel · $percent%',
                                  maxLines: 1,
                                  style: TextStyle(
                                    color: barForeground,
                                    fontSize: AppTypography.labelSmall,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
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

class _ComicPageSlider extends StatefulWidget {
  const _ComicPageSlider({
    required this.currentPageIndex,
    required this.totalPages,
    required this.maxPage,
    required this.settings,
    required this.onSeek,
    this.isLightCanvas = false,
    this.onPreviewChanged,
  });

  final int currentPageIndex;
  final int totalPages;
  final double maxPage;
  final ReaderViewSettings settings;
  final bool isLightCanvas;
  final ValueChanged<int> onSeek;
  final ValueChanged<int?>? onPreviewChanged;

  @override
  State<_ComicPageSlider> createState() => _ComicPageSliderState();
}

class _ComicPageSliderState extends State<_ComicPageSlider> {
  double? _dragValue;

  @override
  Widget build(BuildContext context) {
    final lightPalette = ReaderReadingPalette.comicLight;
    final activeAccent =
        widget.isLightCanvas
            ? lightPalette.accent
            : ReaderReadingPalette.dark.accent;
    final trackInactive =
        widget.isLightCanvas
            ? lightPalette.onSurface.withValues(alpha: 0.16)
            : Colors.white.withValues(alpha: 0.28);
    final thumbColor = widget.isLightCanvas ? activeAccent : Colors.white;
    return SizedBox(
      height: 28,
      child: SliderTheme(
        data: SliderThemeData(
          trackHeight: 3.5,
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6.5),
          overlayShape: const RoundSliderOverlayShape(overlayRadius: 13),
          activeTrackColor: activeAccent,
          inactiveTrackColor: trackInactive,
          thumbColor: thumbColor,
          overlayColor: activeAccent.withValues(alpha: 0.20),
          activeTickMarkColor: Colors.transparent,
          inactiveTickMarkColor: Colors.transparent,
        ),
        child: AppSlider(
          value: (_dragValue ?? widget.currentPageIndex.toDouble()).clamp(
            0,
            widget.maxPage,
          ),
          min: 0,
          max: widget.maxPage,
          divisions: widget.totalPages > 1 ? widget.totalPages - 1 : null,
          onChanged:
              widget.totalPages > 1
                  ? (value) {
                    setState(() => _dragValue = value);
                    widget.onPreviewChanged?.call(value.round());
                  }
                  : null,
          onChangeEnd:
              widget.totalPages > 1
                  ? (value) {
                    setState(() => _dragValue = null);
                    widget.onPreviewChanged?.call(null);
                    widget.onSeek(value.round());
                  }
                  : null,
        ),
      ),
    );
  }
}

/// 控件隐藏时显示的低干扰页码。
class ComicPageIndicator extends StatelessWidget {
  const ComicPageIndicator({
    required this.currentPageIndex,
    required this.totalPages,
    this.visible = true,
    this.visibleEndPageIndex,
    this.isLightCanvas = false,
    super.key,
  });

  final int currentPageIndex;
  final int totalPages;

  /// 页码显隐：与控件条互斥，子树常驻语义树。
  final bool visible;
  final int? visibleEndPageIndex;
  final bool isLightCanvas;

  @override
  Widget build(BuildContext context) {
    final lightPalette = ReaderReadingPalette.comicLight;
    final endIndex = math.max(
      currentPageIndex,
      visibleEndPageIndex ?? currentPageIndex,
    );
    final label =
        totalPages <= 0
            ? '0 / 0'
            : (endIndex > currentPageIndex
                ? '${currentPageIndex + 1}–${endIndex + 1} / $totalPages'
                : '${currentPageIndex + 1} / $totalPages');
    return Positioned(
      bottom: MediaQuery.paddingOf(context).bottom + 10,
      left: 0,
      right: 0,
      child: IgnorePointer(
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: MotionToken.reduced(context, MotionToken.fast),
          alwaysIncludeSemantics: true,
          child: Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color:
                    isLightCanvas
                        ? lightPalette.elevated.withValues(alpha: 0.88)
                        : Colors.black.withValues(alpha: 0.56),
                border: Border.all(
                  color:
                      isLightCanvas
                          ? lightPalette.line
                          : Colors.white.withValues(alpha: 0.14),
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    color:
                        isLightCanvas ? lightPalette.onSurface : Colors.white,
                    fontSize: AppTypography.bodySmall,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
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
