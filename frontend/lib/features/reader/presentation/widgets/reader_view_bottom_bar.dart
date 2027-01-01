import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/widgets/app_slider.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_control_layout.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_reading_palette.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';

/// 阅读器底部导航、进度和工具控制栏。
///
/// [sampleChrome] 为移动端阅读器稿的页脚皮肤：进度行（3px 轨道 + 百分比）在上，
/// 五槽玻璃控制条（上一章 / 目录 / Aa 显示 / 书签 / 下一章）在下；默认
/// false 维持工位实底皮肤。
class ReaderViewBottomBar extends StatelessWidget {
  const ReaderViewBottomBar({
    required this.settings,
    required this.progress,
    required this.isPageMode,
    required this.onPrevious,
    required this.onNext,
    required this.onShowContents,
    required this.onShowSettings,
    required this.onToggleImmersive,
    this.onAddBookmark,
    this.onPreviousChapter,
    this.onNextChapter,
    this.onProgressSeek,
    this.chapterIndex,
    this.chapterCount,
    this.chapterTitle,
    this.currentPage,
    this.totalPages,
    this.isSpread,
    this.remainingMinutes,
    this.bookTitle,
    this.sampleChrome = false,
    this.desktopPrototypeChrome = false,
    super.key,
  });

  final ReaderViewSettings settings;
  final double progress;
  final bool isPageMode;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onShowContents;
  final VoidCallback onShowSettings;
  final VoidCallback onToggleImmersive;

  /// 书签开关：样例把第五槽给书签（顶栏只留返回、书名与更多三件）。
  /// 为空时该槽按稿子的 `:disabled` 呈现，不悄悄换成别的动作。
  final VoidCallback? onAddBookmark;

  /// 样例条的首末槽按稿子走章节（`changeChapter(±1)`），不是翻页。
  /// 到章首/章末时由本控件按 [chapterIndex]/[chapterCount] 置空。
  final VoidCallback? onPreviousChapter;
  final VoidCallback? onNextChapter;
  final ValueChanged<double>? onProgressSeek;

  /// 当前章序号（1-based）；与 [chapterCount] 同时提供时展示章节位置。
  final int? chapterIndex;
  final int? chapterCount;
  final String? chapterTitle;
  final int? currentPage;
  final int? totalPages;

  /// 是否处于双页/双栏渲染（由 ReaderViewportMetrics 统一给出，含 3D 图书与平面双栏）。
  final bool? isSpread;

  /// 基于真实剩余字符数估算的剩余阅读时长（分钟）。
  final int? remainingMinutes;

  /// 书名：移动端页脚在进度行上方居中展示，避免顶栏与刘海区争抢空间。
  final String? bookTitle;

  /// 样例 ReaderFocus 页脚皮肤（移动壳层玻璃 chrome）。
  final bool sampleChrome;
  final bool desktopPrototypeChrome;

  @override
  Widget build(BuildContext context) {
    if (sampleChrome) {
      return _ReaderSampleBottomBar(bar: this);
    }
    if (desktopPrototypeChrome) {
      return _ReaderDesktopBottomBar(bar: this);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final layout = ReaderControlLayout.resolve(
          viewport: Size(
            constraints.maxWidth,
            MediaQuery.sizeOf(context).height,
          ),
          fontSize: settings.fontSize,
          textScale: MediaQuery.textScalerOf(context).scale(1),
        );
        return ColoredBox(
          color: settings.controlSurfaceColor.withValues(alpha: 0.98),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ReaderProgressSlider(
                  settings: settings,
                  progress: progress,
                  onSeekEnd: onProgressSeek,
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    layout.density == ReaderControlDensity.compact ? 8 : 16,
                    2,
                    layout.density == ReaderControlDensity.compact ? 8 : 16,
                    6,
                  ),
                  child: switch (layout.density) {
                    ReaderControlDensity.compact => _buildCompact(context),
                    ReaderControlDensity.medium => _buildMedium(context),
                    ReaderControlDensity.expanded => _buildExpanded(context),
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCompact(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      key: const Key('readerControlsCompact'),
      children: [
        _ReaderDockButton(
          settings: settings,
          icon: Icons.chevron_left_rounded,
          tooltip: l10n.readerPreviousPage,
          onPressed: onPrevious,
          size: 48,
        ),
        _ReaderDockButton(
          settings: settings,
          icon: Icons.chevron_right_rounded,
          tooltip: l10n.readerNextPage,
          onPressed: onNext,
          size: 48,
        ),
        Expanded(child: _progressLabel(context)),
        _ReaderDockButton(
          settings: settings,
          icon: Icons.text_format_rounded,
          tooltip: l10n.readerSettingsTitle,
          onPressed: onShowSettings,
          size: 48,
        ),
        _ReaderDockButton(
          settings: settings,
          icon: Icons.toc_rounded,
          tooltip: l10n.readerTableOfContents,
          onPressed: onShowContents,
          size: 48,
        ),
      ],
    );
  }

  Widget _buildMedium(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      key: const Key('readerControlsMedium'),
      children: [
        _ReaderDockButton(
          settings: settings,
          icon: Icons.chevron_left_rounded,
          tooltip: l10n.readerPreviousPage,
          onPressed: onPrevious,
        ),
        _ReaderDockButton(
          settings: settings,
          icon: Icons.chevron_right_rounded,
          tooltip: l10n.readerNextPage,
          onPressed: onNext,
        ),
        const SizedBox(width: 8),
        Expanded(child: _progressLabel(context)),
        _ReaderDockButton(
          settings: settings,
          icon: Icons.text_format_rounded,
          tooltip: l10n.readerSettingsTitle,
          onPressed: onShowSettings,
        ),
        _ReaderDockButton(
          settings: settings,
          icon: Icons.toc_rounded,
          tooltip: l10n.readerTableOfContents,
          onPressed: onShowContents,
        ),
      ],
    );
  }

  Widget _buildExpanded(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      key: const Key('readerControlsExpanded'),
      children: [
        _ReaderDockButton(
          settings: settings,
          icon: Icons.chevron_left_rounded,
          tooltip: l10n.readerPreviousPage,
          onPressed: onPrevious,
        ),
        _ReaderDockButton(
          settings: settings,
          icon: Icons.chevron_right_rounded,
          tooltip: l10n.readerNextPage,
          onPressed: onNext,
        ),
        const SizedBox(width: 12),
        Expanded(child: _progressLabel(context)),
        _ReaderDockButton(
          settings: settings,
          icon: Icons.text_format_rounded,
          tooltip: l10n.readerSettingsTitle,
          onPressed: onShowSettings,
        ),
        _ReaderDockButton(
          settings: settings,
          icon:
              settings.immersiveMode
                  ? Icons.visibility_rounded
                  : Icons.visibility_off_rounded,
          tooltip: l10n.readerImmersiveMode,
          selected: settings.immersiveMode,
          onPressed: onToggleImmersive,
        ),
        _ReaderDockButton(
          settings: settings,
          icon: Icons.toc_rounded,
          tooltip: l10n.readerTableOfContents,
          onPressed: onShowContents,
        ),
      ],
    );
  }

  Widget _progressLabel(BuildContext context) {
    final percent = (progress.clamp(0.0, 1.0) * 100).round();
    final l10n = AppLocalizations.of(context);
    final current = chapterIndex;
    final total = chapterCount;
    final text =
        (current != null &&
                total != null &&
                total > 0 &&
                current >= 1 &&
                current <= total)
            ? l10n.readerBookChapterPosition(current, total, percent)
            : l10n.readerReadingProgress(percent);
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: settings.onSurfaceVariantColor,
        fontSize: AppTypography.bodySmall,
        fontWeight: FontWeight.w600,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

/// 桌面原型 `.bk-foot`：进度说明、可拖动总进度与百分比。
class _ReaderDesktopBottomBar extends StatefulWidget {
  const _ReaderDesktopBottomBar({required this.bar});

  final ReaderViewBottomBar bar;

  @override
  State<_ReaderDesktopBottomBar> createState() =>
      _ReaderDesktopBottomBarState();
}

class _ReaderDesktopBottomBarState extends State<_ReaderDesktopBottomBar> {
  double? _scrubProgress;

  @override
  Widget build(BuildContext context) {
    final bar = widget.bar;
    final l10n = AppLocalizations.of(context);
    final effectiveProgress = (_scrubProgress ?? bar.progress).clamp(0.0, 1.0);
    final progress = (effectiveProgress * 100).round();
    final viewport = MediaQuery.sizeOf(context);
    final useBookDesk = bar.settings.usesBookDeskFor(viewport);
    final pageCount = bar.totalPages;
    final page = bar.currentPage;
    final isSpread =
        bar.isSpread ??
        (bar.isPageMode && useBookDesk && viewport.width >= 960);
    final positionLabel =
        bar.isPageMode && page != null && pageCount != null && pageCount > 0
            ? (isSpread && page + 1 < pageCount
                ? l10n.readerPageRange(
                  page + 1,
                  math.min(pageCount, page + 2),
                  pageCount,
                )
                : l10n.readerPageOf(page + 1, pageCount))
            : bar.chapterIndex != null && bar.chapterCount != null
            ? l10n.readerChapterPosition(bar.chapterIndex!, bar.chapterCount!)
            : l10n.readerReadingProgress(progress);
    final minsLeft =
        bar.remainingMinutes ??
        (bar.isPageMode && page != null && pageCount != null && pageCount > 0
            ? math.max(1, ((pageCount - page - 1) * 0.8).round())
            : null);
    final textColor =
        useBookDesk
            ? bar.settings.bookDeskTextColor.withValues(alpha: 0.62)
            : bar.settings.onSurfaceVariantColor;

    return SafeArea(
      top: false,
      child: DecoratedBox(
        decoration:
            useBookDesk
                ? const BoxDecoration()
                : BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      bar.settings.surfaceColor.withValues(alpha: 0),
                      bar.settings.surfaceColor.withValues(alpha: 0.94),
                    ],
                    stops: const [0, 0.6],
                  ),
                ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(40, 12, 40, 18),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Row(
                children: [
                  SizedBox(
                    width: 132,
                    child: Text(
                      positionLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: textColor,
                        fontSize: AppTypography.bodySmall,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _ReaderProgressSlider(
                      settings: bar.settings,
                      progress: effectiveProgress,
                      onScrub: (v) => setState(() => _scrubProgress = v),
                      onSeekEnd: (v) {
                        setState(() => _scrubProgress = null);
                        bar.onProgressSeek?.call(v);
                      },
                    ),
                  ),
                  const SizedBox(width: 16),
                  SizedBox(
                    width: minsLeft != null ? 116 : 56,
                    child: Text(
                      minsLeft != null
                          ? '${l10n.readerProgressPercent(progress)} · ${l10n.readerMinutesLeft(minsLeft)}'
                          : l10n.readerProgressPercent(progress),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: textColor,
                        fontSize: AppTypography.bodySmall,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReaderProgressSlider extends StatefulWidget {
  const _ReaderProgressSlider({
    required this.settings,
    required this.progress,
    required this.onSeekEnd,
    this.onScrub,
  });

  final ReaderViewSettings settings;
  final double progress;
  final ValueChanged<double>? onSeekEnd;
  final ValueChanged<double>? onScrub;

  @override
  State<_ReaderProgressSlider> createState() => _ReaderProgressSliderState();
}

class _ReaderProgressSliderState extends State<_ReaderProgressSlider> {
  double? _dragValue;

  @override
  Widget build(BuildContext context) {
    final darkDesk =
        widget.settings.isDark ||
        widget.settings.usesBookDeskFor(MediaQuery.sizeOf(context));
    final activeAccent =
        darkDesk
            ? ReaderReadingPalette.dark.accent
            : widget.settings.accentColor;
    return SizedBox(
      height: 24,
      child: SliderTheme(
        data: SliderThemeData(
          trackHeight: 3,
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
          overlayShape: const RoundSliderOverlayShape(overlayRadius: 11),
          activeTrackColor: activeAccent,
          inactiveTrackColor:
              darkDesk
                  ? Colors.white.withValues(alpha: 0.20)
                  : widget.settings.onSurfaceColor.withValues(alpha: 0.24),
          thumbColor: activeAccent,
          overlayColor: activeAccent.withValues(alpha: 0.16),
          activeTickMarkColor: Colors.transparent,
          inactiveTickMarkColor: Colors.transparent,
        ),
        child: AppSlider(
          value: (_dragValue ?? widget.progress).clamp(0.0, 1.0),
          onChanged:
              widget.onSeekEnd == null
                  ? null
                  : (value) {
                    setState(() => _dragValue = value);
                    widget.onScrub?.call(value);
                  },
          onChangeEnd:
              widget.onSeekEnd == null
                  ? null
                  : (value) {
                    setState(() => _dragValue = null);
                    widget.onSeekEnd!(value);
                  },
        ),
      ),
    );
  }
}

class _ReaderDockButton extends StatelessWidget {
  const _ReaderDockButton({
    required this.settings,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.selected = false,
    this.size = 44,
  });

  final ReaderViewSettings settings;
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool selected;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      constraints: BoxConstraints.tightFor(width: size, height: size),
      style: IconButton.styleFrom(
        foregroundColor:
            selected ? settings.accentColor : settings.onSurfaceVariantColor,
        backgroundColor:
            selected
                ? settings.accentColor.withValues(alpha: 0.12)
                : Colors.transparent,
        shape: const CircleBorder(),
      ),
      icon: Icon(icon, size: 22),
    );
  }
}

/// 样例 `.mr-read footer`：严格三段式 ——
/// 「章节名 + 百分比」一行、3px 进度轨、书名一行；没有操作条。
///
/// 稿子把书名、章节与百分比全部收进底栏，顶栏只留返回 + 三圆钮；此前多出的
/// 五槽玻璃动作条（上一章/目录/Aa/书签/下一章）与原型不一致，已移除：
/// 目录、笔记、排版入口在顶栏，章节前后翻由滑动/点击边缘承担，书签迁入
/// 笔记面板的书签页签。
class _ReaderSampleBottomBar extends StatelessWidget {
  const _ReaderSampleBottomBar({required this.bar});

  final ReaderViewBottomBar bar;

  @override
  Widget build(BuildContext context) {
    final settings = bar.settings;
    final percent = (bar.progress.clamp(0.0, 1.0) * 100).round();
    final hasChapters = bar.chapterIndex != null && bar.chapterCount != null;
    final chapterLabel =
        hasChapters
            ? l10nChapterLabel(context, bar.chapterIndex!, bar.chapterCount!)
            : null;
    final viewport = MediaQuery.sizeOf(context);
    final deskMode = settings.usesBookDeskFor(viewport);
    final footerBg =
        deskMode ? Colors.black.withValues(alpha: 0.56) : settings.surfaceColor;
    // 平板 BookFlip 仿真书桌外侧为深色桌面，浅色/护眼主题下底栏文字与轨道必须改用
    // bookDeskTextColor，避免深墨压深桌对比度过低不可读。
    final primaryInk =
        deskMode ? settings.bookDeskTextColor : settings.onSurfaceColor;
    final secondaryInk =
        deskMode
            ? settings.bookDeskTextColor.withValues(alpha: 0.78)
            : settings.onSurfaceVariantColor;
    final trackBg =
        deskMode
            ? settings.bookDeskTextColor.withValues(alpha: 0.22)
            : settings.onSurfaceColor.withValues(alpha: 0.13);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [footerBg.withValues(alpha: 0), footerBg],
          stops: const [0.0, 0.3],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Builder(
          builder: (context) {
            final viewport = MediaQuery.sizeOf(context);
            final shortLandscape =
                viewport.height <= 480 && viewport.width > viewport.height;
            final chapterDisplay =
                (bar.chapterTitle?.trim().isNotEmpty == true)
                    ? bar.chapterTitle!.trim()
                    : (chapterLabel ??
                        (bar.bookTitle?.isNotEmpty == true
                            ? bar.bookTitle!
                            : ''));
            return Padding(
              // 稿子 `.mr-read footer` + `reader.css:420-426`：手机矮横屏收为单行横向布局并隐藏书名副行。
              padding: EdgeInsets.fromLTRB(
                20,
                shortLandscape ? 6 : 8,
                20,
                shortLandscape ? 8 : 16,
              ),
              child:
                  shortLandscape
                      ? Row(
                        children: [
                          Flexible(
                            flex: 2,
                            child: Text(
                              chapterDisplay,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: primaryInk,
                                fontSize: AppTypography.bodySmall,
                                fontWeight: FontWeight.w600,
                                height: 1.2,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 3,
                            child: _ReaderSampleProgressTrack(
                              settings: settings,
                              progress: bar.progress,
                              trackColor: trackBg,
                              onSeek: bar.onProgressSeek,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            '$percent%',
                            style: TextStyle(
                              color: secondaryInk,
                              fontSize: AppTypography.bodySmall,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      )
                      : Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // `.mr-meta`：章节名（左，600 称重、单行省略）+ 百分比
                          // （右，60% 不透明、等宽数字）。
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  chapterDisplay,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: primaryInk,
                                    fontSize: AppTypography.bodySmall,
                                    fontWeight: FontWeight.w600,
                                    height: 1.2,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                '$percent%',
                                style: TextStyle(
                                  color: secondaryInk,
                                  fontSize: AppTypography.bodySmall,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          _ReaderSampleProgressTrack(
                            settings: settings,
                            progress: bar.progress,
                            trackColor: trackBg,
                            fillColor:
                                deskMode
                                    ? ReaderReadingPalette.dark.accent
                                    : null,
                            onSeek: bar.onProgressSeek,
                          ),
                          // `.mr-sub`：书名，10px、60% 不透明、紧贴进度轨。
                          if (bar.bookTitle != null &&
                              bar.bookTitle!.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              bar.bookTitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: secondaryInk.withValues(
                                  alpha: deskMode ? 0.72 : 0.6,
                                ),
                                fontSize: AppTypography.labelMicro,
                                height: 1.2,
                              ),
                            ),
                          ],
                        ],
                      ),
            );
          },
        ),
      ),
    );
  }
}

/// 章节位置文案：稿子 `chapters[ch]` 只显示章节名，序号由调用方组合，
/// 这里给「第 N / M 章」的紧凑口径，避免纯数字在页脚失去语义。
String l10nChapterLabel(BuildContext context, int index, int total) {
  return AppLocalizations.of(context).readerChapterPosition(index, total);
}

/// 样例 `.progress-track`：3px 纤细轨道，传入 [onSeek] 时升级为可拖拽/点按跳转滑条。
class _ReaderSampleProgressTrack extends StatefulWidget {
  const _ReaderSampleProgressTrack({
    required this.settings,
    required this.progress,
    this.trackColor,
    this.fillColor,
    this.onSeek,
  });

  final ReaderViewSettings settings;
  final double progress;
  final Color? trackColor;
  final Color? fillColor;
  final ValueChanged<double>? onSeek;

  @override
  State<_ReaderSampleProgressTrack> createState() =>
      _ReaderSampleProgressTrackState();
}

class _ReaderSampleProgressTrackState
    extends State<_ReaderSampleProgressTrack> {
  double? _draggingValue;

  @override
  Widget build(BuildContext context) {
    final effectiveFill = widget.fillColor ?? widget.settings.accentColor;
    final effectiveTrack =
        widget.trackColor ??
        widget.settings.onSurfaceColor.withValues(alpha: 0.13);
    final value = (_draggingValue ?? widget.progress).clamp(0.0, 1.0);

    if (widget.onSeek == null) {
      return SizedBox(
        height: 3,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: effectiveTrack,
            borderRadius: BorderRadius.circular(4),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              return Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: constraints.maxWidth * value,
                  decoration: BoxDecoration(
                    color: effectiveFill,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              );
            },
          ),
        ),
      );
    }

    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 3,
        activeTrackColor: effectiveFill,
        inactiveTrackColor: effectiveTrack,
        thumbColor: effectiveFill,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
        trackShape: const RoundedRectSliderTrackShape(),
      ),
      child: SizedBox(
        height: 22,
        child: AppSlider(
          value: value,
          activeColor: effectiveFill,
          inactiveColor: effectiveTrack,
          onChanged: (next) => setState(() => _draggingValue = next),
          onChangeEnd: (next) {
            setState(() => _draggingValue = null);
            widget.onSeek?.call(next.clamp(0.0, 1.0));
          },
        ),
      ),
    );
  }
}
