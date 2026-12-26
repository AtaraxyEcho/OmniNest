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

part 'desktop_now_playing_lyric_fill.dart';
part 'desktop_now_playing_lyric_row.dart';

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
