import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_np_style.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/features/music/music_portal.dart'
    show LyricScrollController;

/// 双语对照副行字号（样例译文按原文 `0.62×` 呈现，11.5 是 18.5px 原文的对齐值）。
const _translationSize = 11.5;

/// 桌面端歌词行外边距与内边距的纵向固定高度（margin 4×2 + padding 8×2）。
const double _desktopRowVerticalChrome = 24.0;

/// 桌面播放页歌词组件：
/// - `ListView.builder` 虚拟化渲染 + 逐行预测量缓存（仅挂载视口内可见行）；
/// - 单一 VSync `Ticker` 单调时钟 + 低频漂移校准，消除 60Hz 双重驱动锯齿；
/// - 物理弹簧速度连续换句跟随 + 离散鼠标滚轮平滑阻尼 + 零竞态用户打断；
/// - 上下 `style.lyricFade%` 渐隐与隐藏滚动条；
/// - 单行 `RepaintBoundary` + 仅对 `1 <= d <= 3` 近邻行施加 `ImageFiltered(d * 0.7)` 景深模糊；
/// - 纯色逐字填充零 `ShaderMask` 单层绘制，渐变/分色支持可视行切片按词级/行宽权重扫过；
/// - 悬停非当前行去模糊并浮现 `▶ mm:ss` 跳转胶囊，点击精准 `seekTo`；
/// - 无歌词空态提供「编辑详情与歌词」入口按钮。
class DesktopNowPlayingLyrics extends StatefulWidget {
  const DesktopNowPlayingLyrics({
    required this.lines,
    required this.plainLines,
    required this.position,
    required this.positionStream,
    required this.duration,
    required this.playing,
    required this.style,
    required this.hueColor,
    required this.showTranslation,
    required this.onSeek,
    this.playbackSpeed = 1.0,
    this.onEdit,
    super.key,
  });

  final List<MusicLyricLine> lines;
  final List<String> plainLines;
  final Duration position;
  final Stream<Duration> positionStream;
  final Duration duration;
  final bool playing;
  final DesktopNpStyle style;
  final Color hueColor;
  final bool showTranslation;
  final ValueChanged<Duration> onSeek;
  final double playbackSpeed;
  final VoidCallback? onEdit;

  @override
  State<DesktopNowPlayingLyrics> createState() =>
      _DesktopNowPlayingLyricsState();
}

class _DesktopNowPlayingLyricsState extends State<DesktopNowPlayingLyrics>
    with SingleTickerProviderStateMixin {
  late final LyricScrollController _scrollController = LyricScrollController(
    smoothWheelScroll: true,
    onUserScrollInterrupt: _onUserScroll,
  );
  final ValueNotifier<double> _activeLineProgress = ValueNotifier<double>(0.0);

  /// 手动浏览状态用 ValueNotifier 局部驱动「回到当前」胶囊，
  /// 避免滚轮/拖拽起手第一帧触发整列歌词 rebuild。
  final ValueNotifier<bool> _userScrolling = ValueNotifier<bool>(false);

  StreamSubscription<Duration>? _positionSub;
  late final Ticker _ticker;
  final Stopwatch _sampleWatch = Stopwatch();

  Duration _samplePosition = Duration.zero;
  int _activeIndex = -1;
  Timer? _resumeFollowTimer;

  // 逐行排版高度缓存：使 ListView.builder 无需挂载离屏行即可精确居中任意行。
  Object? _metricsKey;
  Object? _lastLayoutFollowKey;
  List<double> _lineHeights = const <double>[];
  List<double> _lineOffsets = const <double>[];
  double _viewportHeight = 0.0;
  double _padY = 64.0;
  bool _hasCompletedInitialFollow = false;

  static bool _lyricLinesEqual(List<MusicLyricLine> a, List<MusicLyricLine> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final left = a[i];
      final right = b[i];
      if (left.position != right.position ||
          left.text != right.text ||
          left.translation != right.translation) {
        return false;
      }
    }
    return true;
  }

  @override
  void initState() {
    super.initState();
    _samplePosition = widget.position;
    _sampleWatch.start();
    _ticker = createTicker(_onTick);
    _subscribeStream();
    _syncPosition(
      _samplePosition,
      scrollIfChanged: false,
      allowSetState: false,
    );
    _syncTicker();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _activeIndex >= 0) {
        _hasCompletedInitialFollow = true;
        _scrollToIndex(_activeIndex, animate: false);
      }
    });
  }

  @override
  void didUpdateWidget(DesktopNowPlayingLyrics oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.positionStream != widget.positionStream) {
      _subscribeStream();
    }
    if (!_lyricLinesEqual(oldWidget.lines, widget.lines)) {
      _metricsKey = null;
      _lineHeights = const <double>[];
      _lineOffsets = const <double>[];
      _hasCompletedInitialFollow = false;
      _userScrolling.value = false;
      _resumeFollowTimer?.cancel();
      _scrollController.resetWheelTarget();
      _samplePosition = widget.position;
      _sampleWatch
        ..reset()
        ..start();
      _syncPosition(
        _samplePosition,
        scrollIfChanged: false,
        allowSetState: false,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (widget.lines.isEmpty) {
          if (_scrollController.hasClients) {
            _scrollController.jumpTo(0);
          }
        } else if (_activeIndex >= 0) {
          _hasCompletedInitialFollow = true;
          _scrollToIndex(_activeIndex, animate: false);
        }
      });
    } else if (widget.lines.isEmpty &&
        !identical(oldWidget.plainLines, widget.plainLines)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scrollController.hasClients) {
          _scrollController.jumpTo(0);
        }
      });
    } else if (oldWidget.position != widget.position &&
        (widget.position - _currentInterpolatedPosition()).abs() >
            const Duration(milliseconds: 220)) {
      // 外部进度条拖动或快捷键 seek：立即退出手动浏览态并平滑跟到目标句。
      _resumeFollowTimer?.cancel();
      _scrollController.resetWheelTarget();
      _userScrolling.value = false;
      _samplePosition = widget.position;
      _sampleWatch
        ..reset()
        ..start();
      _syncPosition(
        _samplePosition,
        scrollIfChanged: true,
        allowSetState: false,
      );
      if (_activeIndex >= 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_userScrolling.value && _activeIndex >= 0) {
            _scrollToIndex(_activeIndex, animate: true);
          }
        });
      }
    }
    if (oldWidget.playing != widget.playing ||
        oldWidget.playbackSpeed != widget.playbackSpeed) {
      _samplePosition = _currentInterpolatedPosition();
      _sampleWatch
        ..reset()
        ..start();
      _syncTicker();
    }
  }

  void _subscribeStream() {
    _positionSub?.cancel();
    _positionSub = widget.positionStream.listen((pos) {
      if (!mounted) return;
      final predicted = _currentInterpolatedPosition();
      final driftMs = (pos - predicted).inMilliseconds;
      // 播放中由 VSync Ticker 单一驱动；位置流仅在漂移超过 45ms、向后 seek 或
      // 未启动 Ticker 时重锚时钟，消除 60Hz 流与刷新率拍频抖动。
      if (!widget.playing || !_ticker.isActive || driftMs.abs() > 45) {
        _samplePosition = pos;
        _sampleWatch
          ..reset()
          ..start();
        _syncPosition(pos, scrollIfChanged: true);
      }
    });
  }

  void _syncTicker() {
    final shouldTick = widget.playing && widget.lines.isNotEmpty;
    if (shouldTick && !_ticker.isActive) {
      _ticker.start();
    } else if (!shouldTick && _ticker.isActive) {
      _ticker.stop();
    }
  }

  Duration _currentInterpolatedPosition() {
    if (!widget.playing) return _samplePosition;
    final speed = widget.playbackSpeed.clamp(0.5, 2.0);
    final scaledUs = (_sampleWatch.elapsedMicroseconds * speed).round();
    final next = _samplePosition + Duration(microseconds: scaledUs);
    if (widget.duration > Duration.zero && next > widget.duration) {
      return widget.duration;
    }
    return next;
  }

  void _onTick(Duration _) {
    if (!mounted || widget.lines.isEmpty) return;
    _syncPosition(_currentInterpolatedPosition(), scrollIfChanged: true);
  }

  void _syncPosition(
    Duration pos, {
    required bool scrollIfChanged,
    bool allowSetState = true,
  }) {
    final lines = widget.lines;
    if (lines.isEmpty) {
      if (_activeIndex != -1) {
        if (allowSetState && mounted) {
          setState(() => _activeIndex = -1);
        } else {
          _activeIndex = -1;
        }
      }
      _activeLineProgress.value = 0.0;
      return;
    }

    final index = _binarySearchActiveIndex(lines, pos);
    if (index >= 0) {
      final line = lines[index];
      final nextPos =
          index + 1 < lines.length
              ? lines[index + 1].position
              : (widget.duration > line.position
                  ? widget.duration
                  : line.position + const Duration(seconds: 4));
      final span = nextPos - line.position;
      final within = pos - line.position;
      final frac = line.progressAt(within, lineSpan: span);
      if ((frac - _activeLineProgress.value).abs() > 0.002) {
        _activeLineProgress.value = frac;
      }
    } else {
      _activeLineProgress.value = 0.0;
    }

    if (index != _activeIndex) {
      if (allowSetState && mounted) {
        setState(() => _activeIndex = index);
      } else {
        _activeIndex = index;
      }
      if (scrollIfChanged && !_userScrolling.value && index >= 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_userScrolling.value && _activeIndex == index) {
            _scrollToIndex(index, animate: _hasCompletedInitialFollow);
            _hasCompletedInitialFollow = true;
          }
        });
      }
    }
  }

  int _binarySearchActiveIndex(List<MusicLyricLine> lines, Duration pos) {
    if (lines.isEmpty || pos < lines.first.position) {
      return -1;
    }
    var low = 0;
    var high = lines.length - 1;
    var result = 0;
    while (low <= high) {
      final mid = (low + high) >> 1;
      if (lines[mid].position <= pos) {
        result = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    return result;
  }

  /// 复用单个 [TextPainter] 预计算每行真实高度与前缀和，供虚拟化列表精确居中。
  void _syncLineMetrics({
    required List<MusicLyricLine> lines,
    required double maxWidth,
    required double lyricSize,
    required bool showTranslation,
    required TextStyle ambientStyle,
    required TextDirection textDirection,
    required TextScaler textScaler,
  }) {
    final textWidth = math.max(1.0, maxWidth - 20.0);
    final key = (
      lines: lines,
      widthBucket: textWidth.round(),
      sizeBucket: (lyricSize * 10).round(),
      showTranslation: showTranslation,
      ambientStyle: ambientStyle,
      textScaler: textScaler,
      textDirection: textDirection,
    );
    if (key == _metricsKey && _lineHeights.length == lines.length) {
      return;
    }
    final mainStyle = ambientStyle.merge(
      DesktopType.sectionTitle(Colors.white).copyWith(
        fontSize: lyricSize,
        height: 1.28,
        fontWeight: FontWeight.w600,
      ),
    );
    final transStyle = ambientStyle.merge(
      DesktopType.dense(
        Colors.white,
      ).copyWith(fontSize: lyricSize * 0.62, height: 1.35),
    );

    final heights = List<double>.filled(lines.length, 0.0);
    final offsets = List<double>.filled(lines.length, 0.0);
    final painter = TextPainter(
      textDirection: textDirection,
      textScaler: textScaler,
    );
    var cursor = 0.0;
    try {
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        painter
          ..text = TextSpan(text: line.text, style: mainStyle)
          ..layout(maxWidth: textWidth);
        var h = painter.height;
        if (showTranslation && line.hasTranslation) {
          painter
            ..text = TextSpan(text: line.translation!, style: transStyle)
            ..layout(maxWidth: textWidth);
          h += 5.0 + painter.height;
        }
        // 额外 2px 吸收不同缩放因子下的字形行盒取整误差，确保锁定行高不溢出。
        final rowHeight = (h + _desktopRowVerticalChrome + 2.0).ceilToDouble();
        offsets[i] = cursor;
        heights[i] = rowHeight;
        cursor += rowHeight;
      }
    } finally {
      painter.dispose();
    }
    _metricsKey = key;
    _lineHeights = heights;
    _lineOffsets = offsets;
  }

  void _scrollToIndex(int index, {required bool animate}) {
    if (!_scrollController.hasClients) return;
    if (index < 0 || index >= _lineOffsets.length) return;
    final lineCenter = _padY + _lineOffsets[index] + _lineHeights[index] / 2;
    final viewportCenter = _viewportHeight * 0.44;
    final targetOffset =
        (lineCenter - viewportCenter)
            .clamp(
              _scrollController.position.minScrollExtent,
              _scrollController.position.maxScrollExtent,
            )
            .toDouble();
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _scrollController.scrollToTarget(
      targetOffset,
      animate: animate && !reduceMotion,
    );
  }

  void _onUserScroll() {
    if (!_userScrolling.value) {
      _userScrolling.value = true;
    }
    _scheduleResumeFollow();
  }

  void _scheduleResumeFollow() {
    _resumeFollowTimer?.cancel();
    _resumeFollowTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      _userScrolling.value = false;
      if (_activeIndex >= 0) {
        _scrollToIndex(_activeIndex, animate: true);
      }
    });
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification is UserScrollNotification &&
        !_scrollController.isProgrammaticFollowing &&
        notification.direction != ScrollDirection.idle) {
      if (!_userScrolling.value) {
        _userScrolling.value = true;
      }
      _resumeFollowTimer?.cancel();
    } else if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      if (!_userScrolling.value) {
        _userScrolling.value = true;
      }
      _resumeFollowTimer?.cancel();
    } else if (notification is ScrollUpdateNotification) {
      if (notification.dragDetails != null && !_userScrolling.value) {
        _userScrolling.value = true;
      }
      if (_userScrolling.value) {
        _resumeFollowTimer?.cancel();
      }
    } else if (notification is ScrollEndNotification) {
      if (_userScrolling.value) {
        _scheduleResumeFollow();
      }
    }
    return false;
  }

  void _jumpBackToCurrent() {
    _resumeFollowTimer?.cancel();
    _scrollController.resetWheelTarget();
    _userScrolling.value = false;
    if (_activeIndex >= 0) {
      _scrollToIndex(_activeIndex, animate: true);
    }
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    _resumeFollowTimer?.cancel();
    _ticker.dispose();
    _scrollController.dispose();
    _activeLineProgress.dispose();
    _userScrolling.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final timed = widget.lines;
    final plain = widget.plainLines;
    if (timed.isEmpty && plain.isEmpty) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                DesktopIcons.music,
                size: 32,
                color: Colors.white.withValues(alpha: 0.35),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.musicNoLyrics,
                textAlign: TextAlign.center,
                style: DesktopType.medium(Colors.white.withValues(alpha: 0.82)),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.desktopMusicEmptyLyricsHint,
                textAlign: TextAlign.center,
                style: DesktopType.dense(Colors.white.withValues(alpha: 0.52)),
              ),
              if (widget.onEdit != null) ...[
                const SizedBox(height: 16),
                DesktopButton(
                  key: const ValueKey('desktop-np-lyrics-edit'),
                  label: l10n.musicEditDetailsLyrics,
                  icon: DesktopIcons.edit,
                  variant: DesktopButtonVariant.glass,
                  foregroundOverride: Colors.white,
                  onPressed: widget.onEdit,
                ),
              ],
            ],
          ),
        ),
      );
    }

    final style = widget.style;
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final lyricSize =
        (viewportWidth * 0.024).clamp(24.0, 36.0) * style.lyricScale;
    final fadeFrac = (style.lyricFade / 100.0).clamp(0.0, 0.45);
    final fillPaint = style.effectiveFillPaint(widget.hueColor);
    final baseOp = (style.baseOpacity / 100.0).clamp(0.08, 1.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final padY = (constraints.maxHeight * 0.36).clamp(64.0, 220.0);
        _viewportHeight = constraints.maxHeight;
        _padY = padY;

        Widget listContent;
        if (timed.isEmpty) {
          listContent = ListView.builder(
            controller: _scrollController,
            padding: EdgeInsets.symmetric(vertical: padY * 0.4),
            itemCount: plain.length,
            itemBuilder: (context, index) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: ShaderMask(
                  blendMode: BlendMode.srcIn,
                  shaderCallback:
                      (rect) =>
                          style.basePaint.createShader(rect, opacity: 0.78),
                  child: Text(
                    plain[index],
                    style: DesktopType.sectionTitle(
                      Colors.white,
                    ).copyWith(fontSize: lyricSize, height: 1.32),
                  ),
                ),
              );
            },
          );
        } else {
          _syncLineMetrics(
            lines: timed,
            maxWidth: constraints.maxWidth,
            lyricSize: lyricSize,
            showTranslation: widget.showTranslation,
            ambientStyle: DefaultTextStyle.of(context).style,
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          );
          final layoutKey = (_metricsKey, constraints.maxHeight.round());
          if (_hasCompletedInitialFollow &&
              !_userScrolling.value &&
              _activeIndex >= 0 &&
              _lastLayoutFollowKey != null &&
              _lastLayoutFollowKey != layoutKey) {
            final targetIdx = _activeIndex;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted &&
                  !_userScrolling.value &&
                  _activeIndex == targetIdx) {
                _scrollToIndex(targetIdx, animate: false);
              }
            });
          }
          _lastLayoutFollowKey = layoutKey;
          listContent = NotificationListener<ScrollNotification>(
            onNotification: _handleScrollNotification,
            child: ListView.builder(
              controller: _scrollController,
              padding: EdgeInsets.symmetric(vertical: padY),
              itemCount: timed.length,
              itemBuilder: (context, index) {
                final rowHeight =
                    index < _lineHeights.length ? _lineHeights[index] : 0.0;
                return ConstrainedBox(
                  constraints: BoxConstraints(minHeight: rowHeight),
                  child: RepaintBoundary(
                    key: ValueKey<String>('desktop-lyric-row-$index'),
                    child: _LyricRowItem(
                      line: timed[index],
                      isCurrent: index == _activeIndex,
                      distance:
                          _activeIndex < 0 ? 0 : (index - _activeIndex).abs(),
                      lyricSize: lyricSize,
                      style: style,
                      fillPaint: fillPaint,
                      baseOpacity: baseOp,
                      showTranslation: widget.showTranslation,
                      activeProgress: _activeLineProgress,
                      userScrolling: _userScrolling,
                      onSeek: () {
                        final targetPos = timed[index].position;
                        _resumeFollowTimer?.cancel();
                        _scrollController.resetWheelTarget();
                        _userScrolling.value = false;
                        _samplePosition = targetPos;
                        _sampleWatch
                          ..reset()
                          ..start();
                        _syncPosition(targetPos, scrollIfChanged: false);
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) {
                            _scrollToIndex(index, animate: true);
                          }
                        });
                        widget.onSeek(targetPos);
                      },
                    ),
                  ),
                );
              },
            ),
          );
        }

        final masked =
            fadeFrac > 0.005
                ? ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (rect) {
                    return LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: const <Color>[
                        Colors.transparent,
                        Colors.white,
                        Colors.white,
                        Colors.transparent,
                      ],
                      stops: <double>[0.0, fadeFrac, 1.0 - fadeFrac, 1.0],
                    ).createShader(rect);
                  },
                  child: listContent,
                )
                : listContent;

        return Stack(
          fit: StackFit.expand,
          children: [
            ScrollConfiguration(
              behavior: ScrollConfiguration.of(
                context,
              ).copyWith(scrollbars: false),
              child: masked,
            ),
            if (timed.isNotEmpty)
              Positioned(
                right: 8,
                bottom: 14,
                child: ValueListenableBuilder<bool>(
                  valueListenable: _userScrolling,
                  builder: (context, userScrolling, _) {
                    if (!userScrolling || _activeIndex < 0) {
                      return const SizedBox.shrink();
                    }
                    return GestureDetector(
                      onTap: _jumpBackToCurrent,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xCC12161B),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.22),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.45),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              DesktopIcons.play,
                              size: 13,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              l10n.desktopMusicCurrentLyric,
                              style: DesktopType.chip(Colors.white),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}

/// 折行可视切片的排版度量：文本子串、实测字形像素宽与词级时长权重。
class _DesktopVisualLineMetrics {
  const _DesktopVisualLineMetrics({
    required this.segments,
    required this.widths,
    required this.consumedWidths,
    required this.totalWidth,
    required this.timeWeights,
    required this.consumedTimes,
    required this.totalTime,
  });

  final List<String> segments;
  final List<double> widths;
  final List<double> consumedWidths;
  final double totalWidth;
  final List<double>? timeWeights;
  final List<double>? consumedTimes;
  final double totalTime;
}

class _VisualLineWordFillText extends StatefulWidget {
  const _VisualLineWordFillText({
    required this.text,
    required this.words,
    required this.textStyle,
    required this.progress,
    required this.wordFill,
    required this.fillPaint,
    required this.basePaint,
    required this.baseOpacity,
    required this.glow,
  });

  final String text;
  final List<MusicLyricWord> words;
  final TextStyle textStyle;
  final double progress;
  final bool wordFill;
  final DesktopNpPaint fillPaint;
  final DesktopNpPaint basePaint;
  final double baseOpacity;
  final bool glow;

  @override
  State<_VisualLineWordFillText> createState() =>
      _VisualLineWordFillTextState();
}

class _VisualLineWordFillTextState extends State<_VisualLineWordFillText> {
  _DesktopVisualLineMetrics? _cached;
  String? _cachedText;
  int? _cachedWordsIdentity;
  TextStyle? _cachedStyle;
  double? _cachedMaxWidth;
  TextDirection? _cachedTextDirection;
  TextScaler? _cachedTextScaler;

  _DesktopVisualLineMetrics _resolveMetrics({
    required String text,
    required List<MusicLyricWord> words,
    required TextStyle style,
    required double maxWidth,
    required TextDirection textDirection,
    required TextScaler textScaler,
  }) {
    final wordsId = identityHashCode(words);
    final cached = _cached;
    if (cached != null &&
        _cachedText == text &&
        _cachedWordsIdentity == wordsId &&
        _cachedStyle == style &&
        _cachedMaxWidth == maxWidth &&
        _cachedTextDirection == textDirection &&
        _cachedTextScaler == textScaler) {
      return cached;
    }
    final next = _measureVisualLines(
      text: text,
      words: words,
      style: style,
      maxWidth: maxWidth,
      textDirection: textDirection,
      textScaler: textScaler,
    );
    _cached = next;
    _cachedText = text;
    _cachedWordsIdentity = wordsId;
    _cachedStyle = style;
    _cachedMaxWidth = maxWidth;
    _cachedTextDirection = textDirection;
    _cachedTextScaler = textScaler;
    return next;
  }

  bool get _isSolidFill =>
      !widget.fillPaint.split && !widget.fillPaint.top.gradient;

  bool get _isSolidBase =>
      !widget.basePaint.split && !widget.basePaint.top.gradient;

  @override
  Widget build(BuildContext context) {
    final glowShadows =
        widget.glow
            ? <Shadow>[
              Shadow(
                color: widget.fillPaint.primaryColor.withValues(alpha: 0.55),
                blurRadius: 24,
              ),
            ]
            : null;

    if (!widget.wordFill) {
      if (_isSolidFill) {
        return Text(
          widget.text,
          style: widget.textStyle.copyWith(
            color: widget.fillPaint.primaryColor,
            shadows: glowShadows,
          ),
        );
      }
      final masked = ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (rect) => widget.fillPaint.createShader(rect),
        child: Text(widget.text, style: widget.textStyle),
      );
      if (glowShadows == null) {
        return masked;
      }
      return Stack(
        children: [
          IgnorePointer(
            child: Text(
              widget.text,
              style: widget.textStyle.copyWith(
                color: Colors.transparent,
                shadows: glowShadows,
              ),
            ),
          ),
          masked,
        ],
      );
    }

    final solidPair = _isSolidFill && _isSolidBase;
    final solidFillColor = widget.fillPaint.primaryColor;
    final solidBaseColor = widget.basePaint.primaryColor.withValues(
      alpha: widget.basePaint.primaryColor.a * widget.baseOpacity,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final metrics = _resolveMetrics(
          text: widget.text,
          words: widget.words,
          style: widget.textStyle,
          maxWidth: maxWidth,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        );
        final progress = widget.progress.clamp(0.0, 1.0);
        final timeWeights = metrics.timeWeights;
        final consumedTimes = metrics.consumedTimes;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < metrics.segments.length; i++)
              Builder(
                builder: (context) {
                  final segment = metrics.segments[i];
                  final segWidth = metrics.widths[i];
                  final double lineFrac;
                  if (timeWeights != null &&
                      consumedTimes != null &&
                      timeWeights[i] > 0) {
                    final elapsed = (progress * metrics.totalTime -
                            consumedTimes[i])
                        .clamp(0.0, timeWeights[i]);
                    lineFrac = elapsed / timeWeights[i];
                  } else if (segWidth > 0 && metrics.totalWidth > 0) {
                    final consumed = (progress * metrics.totalWidth -
                            metrics.consumedWidths[i])
                        .clamp(0.0, segWidth);
                    lineFrac = consumed / segWidth;
                  } else {
                    lineFrac = progress;
                  }

                  // 默认纯色方案：单次 Text 前景 Paint 着色，零 ShaderMask 离屏 saveLayer。
                  if (solidPair) {
                    if (lineFrac <= 0.001) {
                      return Text(
                        segment,
                        style: widget.textStyle.copyWith(color: solidBaseColor),
                        maxLines: 1,
                      );
                    }
                    if (lineFrac >= 0.999) {
                      return Text(
                        segment,
                        style: widget.textStyle.copyWith(
                          color: solidFillColor,
                          shadows: glowShadows,
                        ),
                        maxLines: 1,
                      );
                    }
                    final softEdge = (lineFrac + 0.025).clamp(0.0, 1.0);
                    final shaderWidth = math.max(segWidth, 1.0);
                    final shaderRect = Rect.fromLTWH(
                      0,
                      0,
                      shaderWidth,
                      (widget.textStyle.fontSize ?? 28) * 1.4,
                    );
                    final sweepPaint =
                        Paint()
                          ..shader = LinearGradient(
                            colors: <Color>[
                              solidFillColor,
                              solidFillColor,
                              solidBaseColor,
                              solidBaseColor,
                            ],
                            stops: <double>[0.0, lineFrac, softEdge, 1.0],
                          ).createShader(shaderRect);
                    final sweepText = Text(
                      segment,
                      style: widget.textStyle.copyWith(foreground: sweepPaint),
                      maxLines: 1,
                    );
                    if (glowShadows == null) {
                      return sweepText;
                    }
                    // 仅对已唱区域用 ClipRect（GPU scissor 裁剪，零 saveLayer）绘制外发光，
                    // 防止未唱暗字在 lineFrac 刚越过 0.001 时瞬间整行爆亮。
                    return Stack(
                      children: [
                        IgnorePointer(
                          child: ClipRect(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              widthFactor: lineFrac,
                              child: Text(
                                segment,
                                style: widget.textStyle.copyWith(
                                  color: Colors.transparent,
                                  shadows: glowShadows,
                                ),
                                maxLines: 1,
                              ),
                            ),
                          ),
                        ),
                        sweepText,
                      ],
                    );
                  }

                  final Widget baseLayer =
                      _isSolidBase
                          ? Text(
                            segment,
                            style: widget.textStyle.copyWith(
                              color: solidBaseColor,
                            ),
                            maxLines: 1,
                          )
                          : ShaderMask(
                            blendMode: BlendMode.srcIn,
                            shaderCallback:
                                (rect) => widget.basePaint.createShader(
                                  rect,
                                  opacity: widget.baseOpacity,
                                ),
                            child: Text(
                              segment,
                              style: widget.textStyle,
                              maxLines: 1,
                            ),
                          );

                  if (lineFrac <= 0.001) {
                    return baseLayer;
                  }

                  final Widget sungLayer =
                      _isSolidFill
                          ? Text(
                            segment,
                            style: widget.textStyle.copyWith(
                              color: solidFillColor,
                              shadows: glowShadows,
                            ),
                            maxLines: 1,
                          )
                          : ShaderMask(
                            blendMode: BlendMode.srcIn,
                            shaderCallback:
                                (rect) => widget.fillPaint.createShader(rect),
                            child: Text(
                              segment,
                              style: widget.textStyle.copyWith(
                                shadows: glowShadows,
                              ),
                              maxLines: 1,
                            ),
                          );

                  if (lineFrac >= 0.999) {
                    return sungLayer;
                  }

                  final softEdge = (lineFrac + 0.025).clamp(0.0, 1.0);
                  return Stack(
                    children: [
                      baseLayer,
                      ShaderMask(
                        blendMode: BlendMode.dstIn,
                        shaderCallback: (rect) {
                          return LinearGradient(
                            colors: const <Color>[
                              Colors.white,
                              Colors.white,
                              Colors.transparent,
                              Colors.transparent,
                            ],
                            stops: <double>[0.0, lineFrac, softEdge, 1.0],
                          ).createShader(rect);
                        },
                        child: sungLayer,
                      ),
                    ],
                  );
                },
              ),
          ],
        );
      },
    );
  }

  _DesktopVisualLineMetrics _measureVisualLines({
    required String text,
    required List<MusicLyricWord> words,
    required TextStyle style,
    required double maxWidth,
    required TextDirection textDirection,
    required TextScaler textScaler,
  }) {
    if (text.isEmpty || !maxWidth.isFinite || maxWidth <= 0) {
      return _DesktopVisualLineMetrics(
        segments: <String>[text],
        widths: const <double>[1.0],
        consumedWidths: const <double>[0.0],
        totalWidth: 1.0,
        timeWeights: null,
        consumedTimes: null,
        totalTime: 0.0,
      );
    }
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: textDirection,
      textScaler: textScaler,
    );
    try {
      painter.layout(maxWidth: maxWidth);
      final metrics = painter.computeLineMetrics();
      final segments = <String>[];
      final widths = <double>[];
      final rawRanges = <(int, int)>[];
      if (metrics.length <= 1) {
        segments.add(text);
        widths.add(
          metrics.isEmpty ? painter.width : math.max(metrics.first.width, 1.0),
        );
        rawRanges.add((0, text.length));
      } else {
        var start = 0;
        for (var i = 0; i < metrics.length; i++) {
          final metric = metrics[i];
          final y = metric.baseline - metric.ascent * 0.5;
          final endOffset =
              i == metrics.length - 1
                  ? text.length
                  : painter
                      .getPositionForOffset(Offset(maxWidth, y))
                      .offset
                      .clamp(start, text.length);
          if (endOffset > start) {
            final slice = text.substring(start, endOffset).trimRight();
            if (slice.isNotEmpty) {
              segments.add(slice);
              widths.add(math.max(metric.width, 1.0));
              rawRanges.add((start, endOffset));
            }
            start = endOffset;
          }
        }
        if (start < text.length) {
          final tail = text.substring(start).trim();
          if (tail.isNotEmpty) {
            segments.add(tail);
            widths.add(math.max(metrics.last.width, 1.0));
            rawRanges.add((start, text.length));
          }
        }
      }
      if (segments.isEmpty) {
        segments.add(text);
        widths.add(math.max(painter.width, 1.0));
        rawRanges.add((0, text.length));
      }

      final consumedWidths = <double>[];
      var totalWidth = 0.0;
      for (final w in widths) {
        consumedWidths.add(totalWidth);
        totalWidth += w;
      }

      // 有词级时间轴时按词元重叠占比分配各可视行时长权重。
      List<double>? timeWeights;
      List<double>? consumedTimes;
      var totalTime = 0.0;
      if (words.isNotEmpty && segments.length > 1) {
        final weights = List<double>.filled(segments.length, 0.0);
        var matchedTime = 0.0;
        var cursor = 0;
        for (final word in words) {
          if (word.isBlank) continue;
          final ms = word.duration.inMilliseconds.toDouble();
          totalTime += ms;
          final idx = text.indexOf(word.text, cursor);
          if (idx < 0) continue;
          final len = math.max(word.text.length, 1);
          cursor = idx + len;
          matchedTime += ms;
          for (var k = 0; k < rawRanges.length; k++) {
            final (rStart, rEnd) = rawRanges[k];
            final overlap = math.min(idx + len, rEnd) - math.max(idx, rStart);
            if (overlap > 0) {
              weights[k] += ms * overlap / len;
            }
          }
        }
        if (matchedTime > 0 && matchedTime * 2 >= totalTime) {
          if (matchedTime < totalTime) {
            final scale = totalTime / matchedTime;
            for (var k = 0; k < weights.length; k++) {
              weights[k] *= scale;
            }
          }
          timeWeights = weights;
          consumedTimes = <double>[];
          var acc = 0.0;
          for (final w in weights) {
            consumedTimes.add(acc);
            acc += w;
          }
        } else {
          totalTime = 0.0;
        }
      }

      return _DesktopVisualLineMetrics(
        segments: segments,
        widths: widths,
        consumedWidths: consumedWidths,
        totalWidth: totalWidth,
        timeWeights: timeWeights,
        consumedTimes: consumedTimes,
        totalTime: totalTime,
      );
    } finally {
      painter.dispose();
    }
  }
}

class _LyricRowItem extends StatelessWidget {
  const _LyricRowItem({
    required this.line,
    required this.isCurrent,
    required this.distance,
    required this.lyricSize,
    required this.style,
    required this.fillPaint,
    required this.baseOpacity,
    required this.showTranslation,
    required this.activeProgress,
    required this.userScrolling,
    required this.onSeek,
  });

  final MusicLyricLine line;
  final bool isCurrent;
  final int distance;
  final double lyricSize;
  final DesktopNpStyle style;
  final DesktopNpPaint fillPaint;
  final double baseOpacity;
  final bool showTranslation;
  final ValueNotifier<double> activeProgress;
  final ValueNotifier<bool> userScrolling;
  final VoidCallback onSeek;

  @override
  Widget build(BuildContext context) {
    // 统一使用 w600 字重，避免当前行/非当前行切换时临界宽度句子重新折行导致整列跳动。
    final textStyle = DesktopType.sectionTitle(
      Colors.white,
    ).copyWith(fontSize: lyricSize, height: 1.28, fontWeight: FontWeight.w600);
    final plainSolidBase =
        !style.basePaint.split && !style.basePaint.top.gradient;

    return DesktopHover(
      cursor: SystemMouseCursors.click,
      builder: (context, isHovered) {
        final effectiveBaseOp =
            isHovered
                ? (baseOpacity + 0.35).clamp(0.45, 0.92)
                : (distance >= 4
                    ? (baseOpacity * 0.45).clamp(0.08, 1.0)
                    : baseOpacity);

        Widget lyricBody;
        if (isCurrent) {
          lyricBody = ValueListenableBuilder<double>(
            valueListenable: activeProgress,
            builder: (context, progress, _) {
              return _VisualLineWordFillText(
                text: line.text,
                words: line.words,
                textStyle: textStyle,
                progress: style.wordFill ? progress : 1.0,
                wordFill: style.wordFill,
                fillPaint: fillPaint,
                basePaint: style.basePaint,
                baseOpacity: baseOpacity,
                glow: style.glow,
              );
            },
          );
        } else if (plainSolidBase) {
          // 纯色非当前行直接绘制带透明度文本，跳过逐行 ShaderMask 离屏合成层。
          lyricBody = Text(
            line.text,
            style: textStyle.copyWith(
              color: style.basePaint.top.start.withValues(
                alpha: style.basePaint.top.start.a * effectiveBaseOp,
              ),
            ),
          );
        } else {
          lyricBody = ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback:
                (rect) => style.basePaint.createShader(
                  rect,
                  opacity: effectiveBaseOp,
                ),
            child: Text(line.text, style: textStyle),
          );
        }

        Widget content = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            lyricBody,
            if (showTranslation && line.hasTranslation) ...[
              const SizedBox(height: 5),
              Text(
                line.translation!,
                style: DesktopType.dense(
                  Colors.white.withValues(
                    alpha: isCurrent ? 0.78 : (isHovered ? 0.62 : 0.34),
                  ),
                ).copyWith(fontSize: lyricSize * 0.62, height: 1.35),
              ),
            ],
          ],
        );

        // 仅对紧邻当前行的 1..3 档施加景深模糊；手动滚动浏览期间暂停模糊使所有歌词清晰可读。
        final blurSigma =
            (!isCurrent && !isHovered && distance >= 1 && distance <= 3)
                ? (distance * 0.7).clamp(0.0, 2.1)
                : 0.0;
        if (blurSigma > 0) {
          content = ValueListenableBuilder<bool>(
            valueListenable: userScrolling,
            builder: (context, browsing, child) {
              if (browsing) {
                return child!;
              }
              return ImageFiltered(
                imageFilter: ImageFilter.blur(
                  sigmaX: blurSigma,
                  sigmaY: blurSigma,
                ),
                child: child,
              );
            },
            child: content,
          );
        }

        // 当前行轻度放大 1.06×（左对齐原点）。
        content = AnimatedScale(
          scale: isCurrent ? 1.06 : 1.0,
          alignment: Alignment.centerLeft,
          duration: DesktopMotion.of(context, DesktopMotion.lyricLineScale),
          curve: DesktopMotion.ease,
          child: content,
        );

        return GestureDetector(
          onTap: onSeek,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: DesktopMotion.of(context, DesktopMotion.fast),
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color:
                  isHovered && !isCurrent
                      ? Colors.white.withValues(alpha: 0.06)
                      : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                content,
                // 悬停跳转胶囊以 Stack 浮层贴右显示，避免挤压正文宽度导致悬停时折行抖动。
                if (isHovered && !isCurrent)
                  Positioned(
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xCC12161B),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            DesktopIcons.play,
                            size: 11,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _formatTimestamp(line.position),
                            style: DesktopType.numeric(
                              Colors.white,
                            ).copyWith(fontSize: _translationSize),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _formatTimestamp(Duration value) {
    final totalSec = value.inSeconds < 0 ? 0 : value.inSeconds;
    final minutes = (totalSec ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSec % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}
