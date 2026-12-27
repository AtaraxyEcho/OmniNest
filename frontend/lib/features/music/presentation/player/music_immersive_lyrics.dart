import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/features/music/application/music_audio_playback.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/features/music/domain/music_visualizer_preset.dart';
import 'package:omninest/features/music/presentation/player/music_immersive_layout_spec.dart';
import 'package:omninest/features/music/presentation/player/music_immersive_style.dart';
import 'package:omninest/features/music/presentation/player/music_lyric_scroll_controller.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/theme/motion_token.dart';

part 'music_immersive_lyric_line.dart';

/// 歌词区顶部/底部的渐隐高度（视口高度比例，并做上下限保护）。
const double _edgeFadeHeightRatio = 0.16;
const double _edgeFadeMinHeight = 18;
const double _edgeFadeMaxHeight = 76;

/// 逐行渐变遮罩的行数上限：超长歌词只保留纯色，避免大量离屏图层。
const int _gradientLineLimit = 300;

/// PageUp/PageDown 的跳转行数。
const int _pageStep = 5;

/// 歌词行菜单的动作值：复制歌词、歌词延后与提前。
const String _lineMenuCopy = 'copy';
const String _lineMenuDelayLater = 'delayLater';
const String _lineMenuAdvanceEarlier = 'advanceEarlier';

/// 在读行时间参考的显示格式：样例 `formatTimeDec` 的 `mm:ss.d`（十分之一秒）。
/// 分钟数不取模，与样例一致（超过 60 分钟仍读作 60+）。
String _formatLyricStamp(Duration position) {
  final minutes = position.inMinutes.toString().padLeft(2, '0');
  final seconds = position.inSeconds.remainder(60).toString().padLeft(2, '0');
  final deciseconds = (position.inMilliseconds % 1000) ~/ 100;
  return '$minutes:$seconds.$deciseconds';
}

/// 显示当前歌词及相邻歌词，并以固定周期驱动当前行呼吸效果。
class MusicImmersiveLyrics extends StatefulWidget {
  const MusicImmersiveLyrics({
    required this.palette,
    required this.player,
    required this.track,
    required this.lyrics,
    required this.scale,
    required this.textAlign,
    required this.blockAnchor,
    required this.onTogglePlayback,
    required this.onPrevious,
    required this.onNext,
    required this.onSeek,
    this.lyricSettings,
    this.lyricSpec,
    this.scrollMode = true,
    this.fontFamily,
    this.fontFamilyFallback,
    this.trackOffsetMs,
    this.onAdjustLyricOffset,
    this.lyricsLoadFailed = false,
    this.lineWidthFactor = 1.0,
    super.key,
  });

  final MusicImmersivePalette palette;
  final MusicAudioPlayback player;

  /// 进度跳转必须经播放会话（`MusicPlaybackSessionController.seekTo`）：
  /// 直接对播放器 seek 会被切歌加载完成时的归零覆盖。
  final Future<void> Function(Duration position) onSeek;
  final MusicTrack? track;
  final List<MusicLyricLine> lyrics;
  final double scale;
  final PortalLyricVisualSettings? lyricSettings;

  /// 复刻参数（桌面沉浸舞台传入）：非 null 时字号、行距、上下渐隐与在读行
  final MusicLyricSpec? lyricSpec;

  /// 曲目级歌词延迟覆盖（设备本地，毫秒）：非 null 时优先于
  final int? trackOffsetMs;

  /// 歌词延迟微调回调（±100ms，由菜单触发）：宿主写入曲目级设备本地覆盖。
  final void Function(int deltaMs)? onAdjustLyricOffset;

  /// 滚动歌词形态在居中锚点下的文本排列：桌面沉浸舞台传 [TextAlign.left]，
  final TextAlign textAlign;

  /// 文字块锚点（随"歌词位置"设置取 centerLeft/center/centerRight）：
  final Alignment blockAnchor;

  /// 滚动歌词模式（设备级偏好，非跨端同步的视觉设置）：
  final bool scrollMode;

  /// 歌词字体族：留空跟随应用默认字体。移动播放页的整屏歌词按样例用衬线体
  /// （与在读行的放大强调色共同构成歌词页身份）；排版度量与渲染共用同一
  /// 字体族，避免实测块宽与行槽对不上。
  final String? fontFamily;

  /// 字体回退族（与 [fontFamily] 同源）：衬线体不含中日韩字形，中文歌词
  /// 必须回退到内置衬线中文字体，否则缺字形。
  final List<String>? fontFamilyFallback;

  /// 文字测量宽度相对歌词视口的比例；移动原型为 94%，为在读行放大留边。
  final double lineWidthFactor;

  /// 歌词补拉失败标记：空歌词时区分「加载失败」与「暂无歌词」。
  final bool lyricsLoadFailed;
  final VoidCallback onTogglePlayback;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  State<MusicImmersiveLyrics> createState() => _MusicImmersiveLyricsState();
}

class _MusicImmersiveLyricsState extends State<MusicImmersiveLyrics>
    with TickerProviderStateMixin {
  /// 扩展方法使用的状态更新入口：mounted 检查后调用 setState。
  void _updateState(VoidCallback update) {
    if (mounted) {
      setState(update);
    }
  }

  StreamSubscription<Duration>? _positionSubscription;
  int _activeIndex = 0;
  int? _hoveredIndex;

  /// 滚动模式资源：物理弹簧列表控制器与「手动滚动暂停跟随」状态。
  late final LyricScrollController _scrollController = LyricScrollController(
    onUserScrollInterrupt: _pauseFollow,
  );
  bool _userScrolling = false;
  Timer? _followResumeTimer;
  static const Duration _followResumeDelay = Duration(seconds: 3);

  /// 自由滚动浏览期间准星命中的歌词行下标：以 ValueNotifier 驱动准星层局部重绘，
  /// 避免手指滑动与惯性滑行期间每帧 setState 重建整列歌词。
  final ValueNotifier<int?> _guideLineIndex = ValueNotifier<int?>(null);

  /// 上一次触发自动跟随的定位指纹，避免 build() 期间无条件重复调度跟随滚动。
  int _lastFollowedIndex = -1;
  Object? _lastFollowGeometryKey;
  bool _hasCompletedInitialFollow = false;

  Duration _lastKnownPosition = Duration.zero;

  /// 词表是否含翻译行：行高预留据此决定（避免每帧扫描词表）。
  bool _hasTranslation = false;

  /// 逐字填充动画：0..1 的填充比例。由 vsync 控制器连续推进，仅在漂移超阈值或
  /// 切行/词段切换时重锚，消除 60Hz 定时器的反复 stop/restart 抖动。
  late final AnimationController _fillController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1),
  );
  bool _fillActive = false;
  int _fillLineIndex = -1;
  double _fillTarget = 0.0;

  /// 排版度量器：实测整块宽度与最大折行数（含缓存），见 layout part。
  final _MusicLyricsLayout _layout = _MusicLyricsLayout();

  /// 滚动跟随几何：行槽高度、首端留白与焦点锚点（由每次构建写入）。
  double _slotHeight = 0;
  double _leadPadding = 0;
  double _focusAnchor = 0.5;
  bool _useVariableHeights = false;

  @override
  void initState() {
    super.initState();
    _lastKnownPosition = widget.player.state.position;
    _activeIndex = _activeLyricIndex(_lastKnownPosition);
    _syncExtraLyrics();
    _syncFill(_lastKnownPosition, forceReanchor: true, allowSetState: false);
    _bindPositionStream();
  }

  @override
  void didUpdateWidget(covariant MusicImmersiveLyrics oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.player, widget.player)) {
      _bindPositionStream();
    }
    final oldSettings =
        oldWidget.lyricSettings ?? PortalLyricVisualSettings.defaults;
    final settings = widget.lyricSettings ?? PortalLyricVisualSettings.defaults;
    if (oldWidget.track?.id != widget.track?.id ||
        _lyricsChanged(oldWidget.lyrics, widget.lyrics)) {
      _activeIndex = _activeLyricIndex(widget.player.state.position);
      _hoveredIndex = null;
      _userScrolling = false;
      _followResumeTimer?.cancel();
      _guideLineIndex.value = null;
      _lastFollowedIndex = -1;
      _hasCompletedInitialFollow = false;
      _fillLineIndex = -1;
      _syncExtraLyrics();
      // 曲目或词表变化后旧填充数据全部失效，等待下一次位置事件重锚。
      if (_fillController.isAnimating) {
        _fillController.stop();
      }
      _syncFill(widget.player.state.position, forceReanchor: true);
      return;
    }
    // 生效延迟变化（曲目级覆盖或全局校准）后当前行可能落到别的行上，
    if (_effectiveOffsetMs(
          oldSettings,
          trackOffsetMs: oldWidget.trackOffsetMs,
        ) !=
        _effectiveOffsetMs(settings, trackOffsetMs: widget.trackOffsetMs)) {
      _activeIndex = _activeLyricIndex(widget.player.state.position);
      _syncFill(widget.player.state.position, forceReanchor: true);
      return;
    }
    _syncFill(widget.player.state.position);
  }

  /// 词表是否含译文行（行高预留与附加行渲染据此决定）。
  void _syncExtraLyrics() {
    var hasTranslation = false;
    for (final line in widget.lyrics) {
      final translation = line.translation?.trim();
      if (translation != null && translation.isNotEmpty) {
        hasTranslation = true;
        break;
      }
    }
    _hasTranslation = hasTranslation;
  }

  /// 每行除原文外需要渲染的附加行数（当前只有译文）。
  int _extraLineCount(PortalLyricVisualSettings settings) {
    return settings.translationEnabled && _hasTranslation ? 1 : 0;
  }

  @override
  void dispose() {
    _positionSubscription?.cancel();
    _followResumeTimer?.cancel();
    _guideLineIndex.dispose();
    _scrollController.dispose();
    _fillController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.track;
    if (track == null) {
      return Center(
        child: Text(
          AppLocalizations.of(context).musicNotPlaying,
          style: TextStyle(
            color: widget.palette.muted,
            fontSize: AppTypography.titleLarge * widget.scale,
          ),
        ),
      );
    }
    if (widget.lyrics.isEmpty) {
      final emptyLabel =
          widget.lyricsLoadFailed
              ? AppLocalizations.of(context).musicLyricsLoadFailed
              : AppLocalizations.of(context).musicNoLyrics;
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              track.title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: widget.palette.text,
                fontSize: AppTypography.displaySmall * widget.scale,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 8 * widget.scale),
            Text(
              emptyLabel,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: widget.palette.muted,
                fontSize: AppTypography.bodyLarge * widget.scale,
              ),
            ),
          ],
        ),
      );
    }
    final settings = widget.lyricSettings ?? PortalLyricVisualSettings.defaults;
    final spec = widget.lyricSpec;
    return Semantics(
      container: true,
      // 读屏用户只关心当前句：整个歌词区的语义收敛为一个节点，
      label: AppLocalizations.of(context).musicLyricSemanticsCurrent(
        widget.lyrics[_activeIndex.clamp(0, widget.lyrics.length - 1)].text,
      ),
      child: Focus(
        autofocus: false,
        onKeyEvent: (node, event) => _handleKeyEvent(event),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final availableHeight = math.max(1.0, constraints.maxHeight);
            // 排版度量必须先于行槽高度：行槽要按折行数预留。
            _layout.syncMetrics(
              lyrics: widget.lyrics,
              availableWidth:
                  constraints.maxWidth *
                  widget.lineWidthFactor.clamp(0.5, 1.0).toDouble(),
              scrollMode: widget.scrollMode,
              fontSizePx: settings.fontSizePx,
              currentFontSizePx: settings.currentFontSizePx,
              textDirection: Directionality.of(context),
              ambientStyle: DefaultTextStyle.of(context).style,
              textScaler: MediaQuery.textScalerOf(context),
              fontFamily: widget.fontFamily,
              fontFamilyFallback: widget.fontFamilyFallback,
              spec: spec,
              extraLineCount: _extraLineCount(settings),
            );
            // 行高由内容决定（基准文字行高 + 行距间隙），"行数"只属于
            final slotHeight = _layout.contentSlotHeight(
              settings,
              scrollMode: widget.scrollMode,
              extraLineCount: _extraLineCount(settings),
              spec: spec,
            );
            if (widget.scrollMode) {
              return _buildScrollLyrics(
                availableHeight: availableHeight,
                slotHeight: slotHeight,
                settings: settings,
              );
            }
            // 多行歌词形态：行数即每页行数，行高仍由内容决定，页内垂直居中。
            final requestedLines =
                (spec?.fixedWindowLines ?? 0) > 0
                    ? spec!.fixedWindowLines
                    : settings.visibleLines.clamp(1, 9).toInt();
            // 极矮窗口容不下单个行槽时，把行槽钳制到可用高度以内：
            // 行内容（文字盒）仍远小于行槽，只是留白被压缩，不会溢出。
            final effectiveSlot = math.min(slotHeight, availableHeight);
            final maxLinesByHeight = math.max(
              1,
              (availableHeight / effectiveSlot).floor(),
            );
            final resolvedVisibleLines =
                math.min(requestedLines, maxLinesByHeight).clamp(1, 9).toInt();
            return ExcludeSemantics(
              child: _LyricEdgeFade(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (
                        var offset = 0;
                        offset < resolvedVisibleLines;
                        offset++
                      )
                        _buildSlot(
                          _activeIndex - resolvedVisibleLines ~/ 2 + offset,
                          effectiveSlot,
                          settings,
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// 三端一致的滚动歌词：连续列表呈现全部歌词，当前行跟随焦点位；
  Widget _buildScrollLyrics({
    required double availableHeight,
    required double slotHeight,
    required PortalLyricVisualSettings settings,
  }) {
    final variableHeights =
        (widget.lyricSpec?.mobilePrototypeStyle ?? false) &&
        _layout.hasVariableHeights(widget.lyrics.length);
    // 首尾留白等于"焦点位到边缘的距离"：首行与末行同样能滚到焦点位。
    final anchor = settings.focusAnchor.clamp(0.35, 0.65).toDouble();
    final firstHeight =
        variableHeights ? _layout.slotHeightAt(0, slotHeight) : slotHeight;
    final lastHeight =
        variableHeights
            ? _layout.slotHeightAt(widget.lyrics.length - 1, slotHeight)
            : slotHeight;
    final leadPadding = math.max(
      8.0,
      availableHeight * anchor - firstHeight / 2,
    );
    final tailPadding = math.max(
      8.0,
      availableHeight * (1.0 - anchor) - lastHeight / 2,
    );
    _slotHeight = slotHeight;
    _leadPadding = leadPadding;
    _focusAnchor = anchor;
    _useVariableHeights = variableHeights;

    final geometryKey = (
      availableHeight.round(),
      slotHeight.round(),
      (anchor * 100).round(),
      variableHeights,
      widget.lyrics.length,
    );
    if (!_userScrolling &&
        (_lastFollowedIndex != _activeIndex ||
            _lastFollowGeometryKey != geometryKey)) {
      final isInitial = !_hasCompletedInitialFollow;
      _lastFollowedIndex = _activeIndex;
      _lastFollowGeometryKey = geometryKey;
      _scheduleFollowActive(animate: !isInitial);
    }
    return Stack(
      children: [
        // 渐隐遮罩只作用于歌词列表：准星与回到当前按钮放在遮罩之外，不被压淡。
        _LyricEdgeFade(
          mask: widget.lyricSpec?.mask,
          child: ExcludeSemantics(
            // 滚动列表每帧增删行节点，会让 Windows 辅助功能桥持续报
            child: NotificationListener<ScrollNotification>(
              onNotification:
                  (notification) => _handleScrollNotification(
                    notification,
                    slotHeight: slotHeight,
                    leadPadding: leadPadding,
                    anchor: anchor,
                  ),
              child: ScrollConfiguration(
                // 样例歌词滚动区是 `.no-scrollbar`：滚动条会压在最左/最右行的
                // 文字上，三端统一隐藏，滚动仍可用（滚轮、拖拽、键盘）。
                behavior: ScrollConfiguration.of(
                  context,
                ).copyWith(scrollbars: false),
                child: ListView.builder(
                  controller: _scrollController,
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  padding: EdgeInsets.only(
                    top: leadPadding,
                    bottom: tailPadding,
                  ),
                  itemCount: widget.lyrics.length,
                  // 移动端/平板端按行自然高度排版，其余形态保持等高 extent。
                  itemExtent: variableHeights ? null : slotHeight,
                  itemBuilder: (context, index) {
                    final height =
                        variableHeights
                            ? _layout.slotHeightAt(index, slotHeight)
                            : slotHeight;
                    return _buildSlot(index, height, settings);
                  },
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: (availableHeight * anchor - 20).clamp(
            8.0,
            math.max(8.0, availableHeight - 48),
          ),
          child: IgnorePointer(
            ignoring: !_userScrolling,
            child: AnimatedOpacity(
              opacity: _userScrolling ? 1.0 : 0.0,
              duration: MotionToken.reduced(
                context,
                MotionToken.lyricScrollGuide,
              ),
              curve: MotionToken.curve,
              alwaysIncludeSemantics: true,
              child: ValueListenableBuilder<int?>(
                valueListenable: _guideLineIndex,
                builder: (context, guideIndex, _) {
                  if (!_userScrolling ||
                      guideIndex == null ||
                      guideIndex < 0 ||
                      guideIndex >= widget.lyrics.length) {
                    return const SizedBox.shrink();
                  }
                  return _LyricScrollGuide(
                    palette: widget.palette,
                    timestamp: _formatGuideClock(
                      widget.lyrics[guideIndex].position,
                    ),
                    onSeek: () => _seekFromGuide(guideIndex),
                  );
                },
              ),
            ),
          ),
        ),
        if (_userScrolling)
          Positioned(
            right: 8,
            bottom: 20,
            child: _BackToCurrentButton(
              palette: widget.palette,
              tooltip: AppLocalizations.of(context).musicLyricBackToCurrent,
              onTap: _backToCurrent,
            ),
          ),
      ],
    );
  }

  Widget _buildSlot(
    int index,
    double height,
    PortalLyricVisualSettings settings,
  ) {
    if (index < 0 || index >= widget.lyrics.length) {
      return SizedBox(height: height);
    }
    final active = index == _activeIndex;
    final blockWidth = _layout.blockWidth;
    final line = widget.lyrics[index];
    final spec = widget.lyricSpec;
    final lyricLine = _MusicLyricLine(
      key: ValueKey<String>('music-lyric-${widget.track?.id}-$index'),
      line: line,
      active: active,
      hovered: index == _hoveredIndex,
      scale: widget.scale,
      spec: spec,
      fontFamily: widget.fontFamily,
      fontFamilyFallback: widget.fontFamilyFallback,
      // 在读行时间参考行的强调色（样例 text-primary）。
      accentColor: widget.palette.accent,
      // 与在读行的行号差：复刻形态据此取样例的不透明度档位。
      relativeIndex: index - _activeIndex,
      fontSize: _layout.lineFontSize(
        settings,
        active: false,
        scrollMode: widget.scrollMode,
        spec: spec,
      ),
      activeFontSize: _layout.lineFontSize(
        settings,
        active: true,
        scrollMode: widget.scrollMode,
        spec: spec,
      ),
      settings: settings,
      textAlign: widget.scrollMode ? _effectiveTextAlign : TextAlign.center,
      scrollMode: widget.scrollMode,
      // 自由滚动浏览态暂停景深模糊，保证滑屏查阅远行歌词清晰可读。
      browsing: _userScrolling,
      // 自由滚动期不再通过全列表 setState 改写预览行，由居中准星层局部展示。
      preview: false,
      // 复刻形态的在读行自带样例底衬，不再叠加焦点带。
      focusBand:
          spec == null &&
          widget.scrollMode &&
          settings.focusBandEnabled &&
          index == _activeIndex,
      // 超长歌词关闭逐行渐变遮罩，避免大量离屏图层。
      gradientAllowed: widget.lyrics.length <= _gradientLineLimit,
      // 逐字填充：滚动形态、开关开启且在读行可估算进度（词级数据或按
      // 行时长估算）时推进；数据缺失时由渲染层按行时长线性回退。
      fillAnimation:
          active
              ? _fillAnimationFor(line, settings, _lineDurationFor(index))
              : null,
      // 非居中锚点（居左/居右）时各行按同一块宽度渲染，共享同一侧基线。
      blockWidth: blockWidth,
      blockAnchor: widget.blockAnchor,
      onEnter: () => setState(() => _hoveredIndex = index),
      onExit: () {
        if (_hoveredIndex == index) {
          setState(() => _hoveredIndex = null);
        }
      },
      onTap: () => _seekTo(index),
      onMenu: (position) => _showLineMenu(index, position),
    );
    // 行状态切换（在读 ⇆ 非当前句）必须原地更新：Key 严禁包含 `$active`，
    // 否则每次换句都会销毁并重建 `_MusicLyricLineState`、清空排版缓存并造成
    // 换句瞬间掉帧与硬切闪烁。滚动模式下每行用 RepaintBoundary 隔离重绘。
    final lineContent = KeyedSubtree(
      key: ValueKey<String>('music-lyric-slot-${widget.track?.id}-$index'),
      child: widget.scrollMode ? RepaintBoundary(child: lyricLine) : lyricLine,
    );
    // 行槽高度已包含内容裕量与行距；极矮窗口下由 multiline 分支把行槽
    // 钳制到可用高度以内，保证不产生 RenderFlex 溢出。
    return SizedBox(height: height, child: lineContent);
  }
}

/// 歌词行填充排版缓存载体与焦点带。
/// 折行填充的逐行度量：可视行子串、行盒几何与行宽权重。
///
/// [cacheKey] 覆盖文本、样式与宽度约束，命中时跳过重新排版。
class _FillLineLayout {
  const _FillLineLayout({
    required this.cacheKey,
    required this.lines,
    required this.tops,
    required this.heights,
    required this.widths,
    required this.consumed,
    required this.totalWidth,
    required this.widest,
    required this.timeWeights,
    required this.totalTime,
    required this.consumedTime,
  });

  final Object cacheKey;

  /// 每个可视行的裁剪后子串。
  final List<String> lines;

  /// 每行行盒相对首行顶部的纵向偏移。
  final List<double> tops;

  /// 每行行盒高度（strut 强制一致）。
  final List<double> heights;

  /// 每行实测字形宽度。
  final List<double> widths;

  /// 每行之前所有行的字形宽度累计，用于把整段填充比例换算到本行。
  final List<double> consumed;

  /// 全部可视行的字形宽度合计。
  final double totalWidth;

  /// 最宽可视行的宽度（行盒宽度）。
  final double widest;

  /// 每个可视行的词级时长权重（毫秒）；无词级数据或匹配失败时为 null，
  /// 行间衔接回退按行宽加权。
  final List<double>? timeWeights;

  /// 词级时长权重合计（毫秒）；[timeWeights] 为 null 时为 0。
  final double totalTime;

  /// 每行之前所有行的词级时长累计（毫秒）；[timeWeights] 为 null 时为 null。
  final List<double>? consumedTime;
}

/// 焦点带：在读行背后的一层低强度横向提亮，向两端淡出。
class _LyricFocusBand extends StatelessWidget {
  const _LyricFocusBand();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: <Color>[
                kMusicLyricFadeClearWhite,
                Colors.white.withValues(alpha: 0.07),
                Colors.white.withValues(alpha: 0.07),
                kMusicLyricFadeClearWhite,
              ],
              stops: const <double>[0, 0.18, 0.82, 1],
            ),
          ),
        ),
      ),
    );
  }
}

/// 字号下限/上限（px）：px 即最终字号，不再乘设备 scale。
const double _minLyricFontSizePx = 12;
const double _maxLyricFontSizePx = 48;

/// 行内文本行高倍数：三端一致，不随设置变化。
const double _lyricLineHeight = 1.18;

/// 翻译行字号比例、行高倍数与与原文的间距。
const double _translationFontScale = 0.62;
const double _translationLineHeight = 1.2;
const double _translationGap = 4;

/// 歌词排版度量器：实测整块宽度、最大折行数并缓存，行槽高度据此预留。
///
/// 桌面滚动歌词要求"文字居左、整块居中"：各行必须按同一宽度渲染才能共享
/// 同一侧基线，而列表是懒加载的（无法用 IntrinsicWidth 跨行测量），只能实测
/// 最宽一行。折行数用于行槽高度——行槽等高，必须按最坏一行预留。
/// 度量按词表实例 + 字号 + 可用宽度为缓存键，曲目或设置变化才重算。
class _MusicLyricsLayout {
  Object? _metricsKey;
  double? _blockWidthValue;
  int _maxTextLines = 1;
  int _maxTranslationLines = 1;
  List<double> _lineSlotHeights = const <double>[];
  List<double> _lineOffsets = const <double>[];

  /// 统一块宽：滚动形态返回实测值（含 1px 舍入保护），其余返回 null
  /// （各行按内容收窄）。
  double? get blockWidth => _blockWidthValue;

  /// 全部歌词按基准字号渲染时的最大折行数（含测量上限截断）。
  int get maxTextLines => _maxTextLines;

  /// 译文行的最大折行数。
  int get maxTranslationLines => _maxTranslationLines;

  /// 当前是否已为词表计算逐行自适应行高表。
  bool hasVariableHeights(int count) =>
      _lineSlotHeights.length == count && _lineOffsets.length == count;

  /// 第 [index] 行的自适应行槽高度；无逐行表时回落 [fallback]。
  double slotHeightAt(int index, double fallback) {
    if (index < 0 || index >= _lineSlotHeights.length) {
      return fallback;
    }
    return _lineSlotHeights[index];
  }

  /// 第 [index] 行相对首行顶部的累计纵向偏移。
  double offsetAt(int index) {
    if (index < 0 || index >= _lineOffsets.length) {
      return 0.0;
    }
    return _lineOffsets[index];
  }

  /// 在逐行高度表中按焦点偏移 [focusOffset] 二分定位行下标。
  int indexAtOffset(double focusOffset, int count) {
    if (count <= 0 || _lineOffsets.length != count) {
      return 0;
    }
    if (focusOffset <= 0) {
      return 0;
    }
    var low = 0;
    var high = count - 1;
    var result = 0;
    while (low <= high) {
      final mid = (low + high) >> 1;
      if (_lineOffsets[mid] <= focusOffset) {
        result = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    return result;
  }

  /// 测量词表排版：整块宽度、逐行宽度与最大折行数，命中缓存时跳过。
  void syncMetrics({
    required List<MusicLyricLine> lyrics,
    required double availableWidth,
    required bool scrollMode,
    required int fontSizePx,
    required int currentFontSizePx,
    required TextDirection textDirection,
    required TextStyle ambientStyle,
    required TextScaler textScaler,
    String? fontFamily,
    List<String>? fontFamilyFallback,
    MusicLyricSpec? spec,
    int extraLineCount = 0,
  }) {
    if (!availableWidth.isFinite || availableWidth <= 0) {
      return;
    }
    // 滚动歌词按统一块宽渲染：居中时块居中、居左/居右时贴对应边缘，
    // 三种锚点下各行都共享同一侧基线（居中锚点的文本仍按宿主排列）。
    // 回退族拼串入键：List 的相等按实例，直接进键会让缓存每次构建都失效。
    final key = (
      lyrics: lyrics,
      availableWidth: availableWidth,
      scrollMode: scrollMode,
      fontSizePx: fontSizePx,
      currentFontSizePx: currentFontSizePx,
      ambientStyle: ambientStyle,
      textScaler: textScaler,
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback?.join(','),
      spec: spec,
      extraLineCount: extraLineCount,
    );
    if (key == _metricsKey) {
      return;
    }
    final baseFont =
        spec?.fontSize ??
        _fontPx(
          fontSizePx,
          currentFontSizePx,
          active: false,
          scrollMode: scrollMode,
        );
    final activeFont =
        spec?.activeFontSize ??
        _fontPx(
          fontSizePx,
          currentFontSizePx,
          active: true,
          scrollMode: scrollMode,
        );
    final baseHeight = spec?.lineHeight ?? _lyricLineHeight;
    final activeHeight = spec?.activeLineHeight ?? _lyricLineHeight;
    final translationFont =
        spec?.translationFontSize ?? baseFont * _translationFontScale;
    final translationHeight =
        spec?.translationLineHeight ?? _translationLineHeight;
    final computePerLineHeights =
        scrollMode && (spec?.mobilePrototypeStyle ?? false);
    final perLineHeights =
        computePerLineHeights
            ? List<double>.filled(lyrics.length, 0.0)
            : const <double>[];
    final perLineOffsets =
        computePerLineHeights
            ? List<double>.filled(lyrics.length, 0.0)
            : const <double>[];

    // 复用单个 TextPainter 降低切歌/转屏首帧对象分配开销。
    final painter = TextPainter(
      maxLines: 3,
      textDirection: textDirection,
      textScaler: textScaler,
    );
    final baseTextStyle = ambientStyle.merge(
      TextStyle(
        fontSize: baseFont,
        height: baseHeight,
        fontWeight: spec?.fontWeight ?? FontWeight.w800,
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
      ),
    );
    final mediumTextStyle =
        spec == null
            ? ambientStyle.merge(
              TextStyle(
                fontSize: baseFont,
                height: baseHeight,
                fontWeight: FontWeight.w500,
                fontFamily: fontFamily,
                fontFamilyFallback: fontFamilyFallback,
              ),
            )
            : null;
    final activeTextStyle =
        activeFont != baseFont
            ? ambientStyle.merge(
              TextStyle(
                fontSize: activeFont,
                height: activeHeight,
                fontWeight: spec?.activeFontWeight ?? FontWeight.w800,
                fontFamily: fontFamily,
                fontFamilyFallback: fontFamilyFallback,
              ),
            )
            : null;
    final translationTextStyle = ambientStyle.merge(
      TextStyle(
        fontSize: translationFont,
        height: translationHeight,
        fontWeight: spec?.translationFontWeight ?? FontWeight.w600,
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
      ),
    );

    var widest = 0.0;
    var maxLines = 1;
    var maxTranslationLineCount = 1;
    var runningOffset = 0.0;
    try {
      for (var i = 0; i < lyrics.length; i++) {
        final line = lyrics[i];
        var mainWidth = 0.0;
        var lineMainLines = 1;

        painter.maxLines = 3;
        final m1 = _measureWithPainter(
          painter,
          line.text,
          baseTextStyle,
          availableWidth,
        );
        mainWidth = math.max(mainWidth, m1.$1);
        lineMainLines = math.max(lineMainLines, m1.$2);

        if (mediumTextStyle != null) {
          final m2 = _measureWithPainter(
            painter,
            line.text,
            mediumTextStyle,
            availableWidth,
          );
          mainWidth = math.max(mainWidth, m2.$1);
          lineMainLines = math.max(lineMainLines, m2.$2);
        }
        if (activeTextStyle != null) {
          final m3 = _measureWithPainter(
            painter,
            line.text,
            activeTextStyle,
            availableWidth,
          );
          mainWidth = math.max(mainWidth, m3.$1);
          lineMainLines = math.max(lineMainLines, m3.$2);
        }
        maxLines = math.max(maxLines, lineMainLines);

        final translation = line.translation?.trim();
        var translationWidth = 0.0;
        var lineTransLines = 0;
        if (translation != null && translation.isNotEmpty) {
          // 与渲染层 `_MusicImmersiveLyricPaint` 译文 `maxLines: 2` 保持一致。
          painter.maxLines = 2;
          final measured = _measureWithPainter(
            painter,
            translation,
            translationTextStyle,
            availableWidth,
          );
          translationWidth = measured.$1;
          lineTransLines = measured.$2;
          maxTranslationLineCount = math.max(
            maxTranslationLineCount,
            lineTransLines,
          );
        }
        widest = math.max(widest, math.max(mainWidth, translationWidth));

        if (computePerLineHeights && spec != null) {
          final mainBox = math.max(
            spec.activeFontSize * spec.activeLineHeight * lineMainLines,
            spec.fontSize * spec.lineHeight * lineMainLines,
          );
          final hasTransForLine = extraLineCount > 0 && lineTransLines > 0;
          final transBox =
              hasTransForLine
                  ? math.max(
                        spec.activeTranslationFontSize *
                            spec.activeTranslationLineHeight *
                            lineTransLines,
                        spec.translationFontSize *
                            spec.translationLineHeight *
                            lineTransLines,
                      ) +
                      math.max(spec.activeTranslationGap, spec.translationGap)
                  : 0.0;
          final height =
              (mainBox +
                      transBox +
                      spec.activeAuxGap +
                      spec.activeAuxReserve +
                      spec.lineGap +
                      2)
                  .clamp(24.0, 480.0)
                  .toDouble();
          perLineOffsets[i] = runningOffset;
          perLineHeights[i] = height;
          runningOffset += height;
        }
      }
    } finally {
      painter.dispose();
    }
    // +1 为舍入保护：文字宽度与容器宽度相等时，浮点误差会让最后一字折行。
    // 在读行的时间参考行比短句宽，块宽按下限抬升，否则 meta 行溢出行块。
    final auxMinBlockWidth = spec?.activeAuxMinBlockWidth ?? 0;
    _metricsKey = key;
    _maxTextLines = maxLines;
    _maxTranslationLines = maxTranslationLineCount;
    _lineSlotHeights = perLineHeights;
    _lineOffsets = perLineOffsets;
    _blockWidthValue =
        !scrollMode || widest <= 0
            ? null
            : math.min(
              math.max(widest + 1, auxMinBlockWidth),
              math.max(availableWidth, auxMinBlockWidth),
            );
  }

  /// 行高 = 内容高度（在读行与翻译行中较高者）+ 行距空隙，并做上下限保护。
  /// [extraLineCount] 为每行需预留的附加行数（当前只有译文）。
  double contentSlotHeight(
    PortalLyricVisualSettings settings, {
    required bool scrollMode,
    required int extraLineCount,
    MusicLyricSpec? spec,
  }) {
    // 复刻形态：行高与行距完全取自样例，但按实测折行数预留高度，避免
    // 长句折行后溢出行槽。
    if (spec != null) {
      final mainLines = math.max(1, _maxTextLines);
      final mainBox = math.max(
        spec.activeFontSize * spec.activeLineHeight * mainLines,
        spec.fontSize * spec.lineHeight * mainLines,
      );
      final transLines = math.max(1, _maxTranslationLines);
      final translationBox =
          extraLineCount > 0
              ? math.max(
                spec.activeTranslationFontSize *
                    spec.activeTranslationLineHeight *
                    transLines,
                spec.translationFontSize *
                    spec.translationLineHeight *
                    transLines,
              )
              : 0.0;
      // 逐字填充遮罩的墨迹边距由行内容向外溢出（歌词行 Stack 不裁剪），
      // 不占用行槽高度，避免行距被撑大。
      // 在读行的时间标签只有读行才有，但行槽等高，必须整列预留。
      // 末尾 2px 余量吸收小数缩放下文字行盒取整与 strut 推导高度的差，
      // 否则会在读行底部溢出亚像素（RenderFlex overflowed by 0.48px）。
      return (mainBox +
              translationBox +
              spec.activeAuxGap +
              spec.activeAuxReserve +
              spec.lineGap +
              2)
          .clamp(24.0, 480.0)
          .toDouble();
    }
    final baseFont = lineFontSize(
      settings,
      active: false,
      scrollMode: scrollMode,
    );
    final activeFont = lineFontSize(
      settings,
      active: true,
      scrollMode: scrollMode,
    );
    // 附加行按实测折行数预留同样的高度与间距。
    final transLines = math.max(1, _maxTranslationLines);
    double extraReserve(double font) =>
        extraLineCount *
        transLines *
        (font * _translationFontScale * _translationLineHeight +
            _translationGap);
    // 折行数取最坏一行：行槽等高，长句折行后不能压到相邻行。
    final mainLines = math.max(1, _maxTextLines);
    final content = math.max(
      activeFont * _lyricLineHeight * mainLines + extraReserve(activeFont),
      baseFont * _lyricLineHeight * mainLines + extraReserve(baseFont),
    );
    // 逐字填充遮罩的墨迹边距由行内容向外溢出（歌词行 Stack 不裁剪），
    // 不占用行槽高度；另加 2px 余量吸收 strut 与字体真实行高的亚像素差。
    // 行距 1.0 = 行间保留一个字高的空隙；只作用于空隙，不放大整行高度。
    final gap = baseFont * settings.lineSpacing;
    return (content + gap + 2).clamp(24.0, 320.0).toDouble();
  }

  /// 单行字号：px 即最终字号；多行形态的在读行用独立 px。
  /// 传入复刻参数时完全按样例字号取值。
  double lineFontSize(
    PortalLyricVisualSettings settings, {
    required bool active,
    required bool scrollMode,
    MusicLyricSpec? spec,
  }) {
    if (spec != null) {
      return active ? spec.activeFontSize : spec.fontSize;
    }
    return _fontPx(
      settings.fontSizePx,
      settings.currentFontSizePx,
      active: active,
      scrollMode: scrollMode,
    );
  }

  static double _fontPx(
    int fontSizePx,
    int currentFontSizePx, {
    required bool active,
    required bool scrollMode,
  }) {
    // 字号以 px 为准（用户看到的即最终字号）：滚动形态所有行同号，
    // 多行形态在读行用独立 px。
    if (!active || scrollMode) {
      return fontSizePx.toDouble().clamp(
        _minLyricFontSizePx,
        _maxLyricFontSizePx,
      );
    }
    return currentFontSizePx.toDouble().clamp(
      _minLyricFontSizePx,
      _maxLyricFontSizePx,
    );
  }

  /// 复用单个 [TextPainter] 测量文本，返回（真实最宽可视行宽, 折行数）。
  (double, int) _measureWithPainter(
    TextPainter painter,
    String text,
    TextStyle style,
    double maxWidth,
  ) {
    painter
      ..text = TextSpan(text: text, style: style)
      ..layout(maxWidth: maxWidth);
    final metrics = painter.computeLineMetrics();
    var width = 0.0;
    for (final metric in metrics) {
      width = math.max(width, metric.width);
    }
    return (width, math.max(1, metrics.length));
  }
}

/// 滚动跟随、自由惯性浏览（居中准星）与回到当前行。
extension _MusicImmersiveLyricFollow on _MusicImmersiveLyricsState {
  /// 滚动通知处理：
  /// - 用户拖拽/滚轮/触控板触发非 idle 的 [UserScrollNotification] 或带 dragDetails 的
  ///   [ScrollStartNotification] 时，立即暂停自动跟随并开启自由浏览模式；
  /// - 拖动与惯性滑行期间仅通过 [_guideLineIndex]（ValueNotifier）更新居中准星时间戳，
  ///   不触发整列歌词 `setState`，且松手惯性停稳后**绝不强制 seek 或倒弹**；
  /// - 停稳后启动 3s 自动回弹倒计时，用户可点任意行、点准星播放钮或点「回到当前播放」。
  bool _handleScrollNotification(
    ScrollNotification notification, {
    required double slotHeight,
    required double leadPadding,
    required double anchor,
  }) {
    if (notification is UserScrollNotification &&
        notification.direction != ScrollDirection.idle) {
      _pauseFollow();
      _syncGuideIndex(
        notification.metrics,
        slotHeight: slotHeight,
        leadPadding: leadPadding,
        anchor: anchor,
      );
    } else if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _pauseFollow();
      _syncGuideIndex(
        notification.metrics,
        slotHeight: slotHeight,
        leadPadding: leadPadding,
        anchor: anchor,
      );
    } else if (notification is ScrollUpdateNotification) {
      if (notification.dragDetails != null) {
        _pauseFollow();
      }
      if (_userScrolling) {
        _followResumeTimer?.cancel();
        _syncGuideIndex(
          notification.metrics,
          slotHeight: slotHeight,
          leadPadding: leadPadding,
          anchor: anchor,
        );
      }
    } else if (notification is ScrollEndNotification) {
      if (_userScrolling) {
        _syncGuideIndex(
          notification.metrics,
          slotHeight: slotHeight,
          leadPadding: leadPadding,
          anchor: anchor,
        );
        _resumeFollowAfterDelay();
      }
    }
    return false;
  }

  void _syncGuideIndex(
    ScrollMetrics metrics, {
    required double slotHeight,
    required double leadPadding,
    required double anchor,
  }) {
    final next = _indexAtAnchor(
      metrics,
      slotHeight: slotHeight,
      leadPadding: leadPadding,
      anchor: anchor,
    );
    if (_guideLineIndex.value != next) {
      _guideLineIndex.value = next;
    }
  }

  /// 焦点位命中的歌词行下标（支持等高与逐行自适应变高两种模式）。
  int _indexAtAnchor(
    ScrollMetrics metrics, {
    required double slotHeight,
    required double leadPadding,
    required double anchor,
  }) {
    if (widget.lyrics.isEmpty) {
      return 0;
    }
    final focusOffset =
        metrics.pixels - leadPadding + metrics.viewportDimension * anchor;
    if (_useVariableHeights) {
      return _layout.indexAtOffset(focusOffset, widget.lyrics.length);
    }
    if (slotHeight <= 0) {
      return _activeIndex;
    }
    final index = (focusOffset / slotHeight).floor();
    return index.clamp(0, widget.lyrics.length - 1);
  }

  /// 焦点行的滚动目标偏移。
  double _followTarget(ScrollPosition position) {
    final anchor = _focusAnchor;
    final double lineCenter;
    if (_useVariableHeights) {
      final lineHeight = _layout.slotHeightAt(_activeIndex, _slotHeight);
      lineCenter =
          _leadPadding + _layout.offsetAt(_activeIndex) + lineHeight / 2;
    } else {
      lineCenter = _leadPadding + _activeIndex * _slotHeight + _slotHeight / 2;
    }
    final target = lineCenter - position.viewportDimension * anchor;
    return target
        .clamp(position.minScrollExtent, position.maxScrollExtent)
        .toDouble();
  }

  /// 跟随当前行：把活动行以速度连续的物理弹簧滚到焦点位。
  void _scheduleFollowActive({bool animate = true}) {
    if (_userScrolling) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients || _userScrolling) {
        return;
      }
      _hasCompletedInitialFollow = true;
      _followNow(_followTarget(_scrollController.position), animate: animate);
    });
  }

  /// 执行一次速度连续的弹簧跟随滚动：无需排队等待上一段停止。
  void _followNow(double target, {bool animate = true}) {
    if (!_scrollController.hasClients) {
      return;
    }
    final shouldAnimate = animate && !MotionToken.prefersReduced(context);
    _scrollController.scrollToTarget(target, animate: shouldAnimate);
  }

  /// 生效的文本排列：块锚点非居中时由锚点决定（居左→左对齐、居右→右对齐）。
  TextAlign get _effectiveTextAlign {
    if (widget.blockAnchor == Alignment.centerLeft) {
      return TextAlign.left;
    }
    if (widget.blockAnchor == Alignment.centerRight) {
      return TextAlign.right;
    }
    return widget.textAlign;
  }

  void _pauseFollow() {
    _followResumeTimer?.cancel();
    if (_scrollController.hasClients) {
      _syncGuideIndex(
        _scrollController.position,
        slotHeight: _slotHeight,
        leadPadding: _leadPadding,
        anchor: _focusAnchor,
      );
    }
    if (!_userScrolling) {
      _updateState(() => _userScrolling = true);
    }
    // 边界零位移滚轮不会派发 ScrollEndNotification，预挂 3s 自动恢复定时兜底；
    // 若后续产生滚动更新或拖拽，ScrollUpdateNotification 会取消并在 ScrollEnd 重置。
    _resumeFollowAfterDelay();
  }

  void _resumeFollowAfterDelay() {
    _followResumeTimer?.cancel();
    _followResumeTimer = Timer(
      _MusicImmersiveLyricsState._followResumeDelay,
      () {
        if (!mounted) {
          return;
        }
        _guideLineIndex.value = null;
        _updateState(() => _userScrolling = false);
        _lastFollowedIndex = _activeIndex;
        if (_scrollController.hasClients) {
          _followNow(_followTarget(_scrollController.position));
        }
      },
    );
  }

  /// 点击准星播放按钮跳转到准星所指行并恢复平滑跟随。
  void _seekFromGuide(int index) {
    _followResumeTimer?.cancel();
    _guideLineIndex.value = null;
    if (_userScrolling) {
      _updateState(() => _userScrolling = false);
    }
    _seekTo(index);
  }

  /// 回到当前播放：恢复跟随并把当前行以弹簧平滑滚回焦点位。
  void _backToCurrent() {
    _followResumeTimer?.cancel();
    _guideLineIndex.value = null;
    _updateState(() => _userScrolling = false);
    _lastFollowedIndex = _activeIndex;
    if (_scrollController.hasClients) {
      _followNow(_followTarget(_scrollController.position));
    }
  }
}

/// 播放位置流绑定、在读行判定与逐字填充同步。
extension _MusicImmersiveLyricPosition on _MusicImmersiveLyricsState {
  void _bindPositionStream() {
    _positionSubscription?.cancel();
    _positionSubscription = widget.player.stream.position.listen(
      _handlePosition,
    );
  }

  void _handlePosition(Duration position) {
    if (!mounted) {
      return;
    }
    _lastKnownPosition = position;
    final nextIndex = _activeLyricIndex(position);
    final lineChanged = nextIndex != _activeIndex;
    if (lineChanged) {
      _updateState(() => _activeIndex = nextIndex);
    }
    _syncFill(position, forceReanchor: lineChanged);
  }

  /// 当前行逐字填充动画：填充开关开启、播放中且当前行可估算进度（词级
  /// 数据，或无词级数据时按行时长线性估算）；滚动与居中（多行窗口）形态
  /// 均支持填充。
  Animation<double>? _fillAnimationFor(
    MusicLyricLine line,
    PortalLyricVisualSettings settings,
    Duration? lineDuration,
  ) {
    if (!settings.wordFillEnabled ||
        !_fillActive ||
        (line.words.isEmpty && lineDuration == null)) {
      return null;
    }
    return _fillController.view;
  }

  /// 指定行的可填充时长：下一行起始与当前行起始之差；末行用音频时长兜底。
  Duration? _lineDurationFor(int index) {
    if (index < 0 || index >= widget.lyrics.length) {
      return null;
    }
    final position = widget.lyrics[index].position;
    if (index + 1 < widget.lyrics.length) {
      final duration = widget.lyrics[index + 1].position - position;
      return duration > Duration.zero ? duration : null;
    }
    final trackDuration = widget.player.state.duration;
    final duration = trackDuration - position;
    return duration > Duration.zero ? duration : null;
  }

  /// 按播放位置重锚逐字填充：优先按词级时间轴推进（已完成词时长 / 总演唱
  /// 时长），无词级数据时按字符数估算的演唱时长推进；两种路径都只将补间
  /// 推进到下一个变化点，唱完后停在满格，不把间奏算进填充。
  ///
  /// 常规播放期间若 vsync 动画正在向同一目标推进且漂移在 1.5% 以内，不中断
  /// 动画，避免 16ms 定时器与 60/90/120Hz 刷新率拍频抖动。
  void _syncFill(
    Duration position, {
    bool forceReanchor = false,
    bool allowSetState = true,
  }) {
    if (widget.lyrics.isEmpty) {
      // 位置流在无歌词（未加载曲目 / 纯音乐）时同样到达，此时无填充对象。
      return;
    }
    final activeIndex = _activeIndex.clamp(0, widget.lyrics.length - 1);
    final line = widget.lyrics[activeIndex];
    final settings = widget.lyricSettings ?? PortalLyricVisualSettings.defaults;
    final lineSpan = _lineDurationFor(activeIndex);
    final supportsFill =
        settings.wordFillEnabled && (line.words.isNotEmpty || lineSpan != null);
    if (!supportsFill || !widget.player.state.playing) {
      if (_fillController.isAnimating) {
        _fillController.stop();
      }
      if (_fillActive) {
        if (allowSetState) {
          _updateState(() => _fillActive = false);
        } else {
          _fillActive = false;
        }
      }
      return;
    }
    final effective =
        position -
        Duration(
          milliseconds: _effectiveOffsetMs(
            settings,
            trackOffsetMs: widget.trackOffsetMs,
          ),
        );
    final withinLine = effective - line.position;
    final state = line.fillStateAt(withinLine);
    double fraction;
    double target;
    Duration remaining;
    if (state != null) {
      fraction = state.fraction;
      target = state.nextFraction;
      remaining = state.toNextFraction;
    } else {
      // 无词级数据（或整行只有空白词元）：按估算演唱时长推进。
      final vocal = line.estimatedVocalSpan(lineSpan ?? Duration.zero);
      final elapsedMs = withinLine.inMilliseconds;
      final vocalMs = vocal.inMilliseconds;
      fraction =
          elapsedMs <= 0
              ? 0.0
              : vocalMs <= 0
              ? 1.0
              : (elapsedMs / vocalMs).clamp(0.0, 1.0).toDouble();
      target = 1.0;
      // 行首之前不预推进度：补间时长夹到演唱窗口，避免整行提前起算。
      remaining =
          withinLine <= Duration.zero ? Duration.zero : vocal - withinLine;
      if (remaining < Duration.zero) {
        remaining = Duration.zero;
      }
    }
    final wasInactive = !_fillActive;
    if (wasInactive) {
      if (allowSetState) {
        _updateState(() => _fillActive = true);
      } else {
        _fillActive = true;
      }
    }
    final sameLineAndTarget =
        !forceReanchor &&
        !wasInactive &&
        _fillLineIndex == activeIndex &&
        (_fillTarget - target).abs() < 0.0005;
    if (sameLineAndTarget &&
        _fillController.isAnimating &&
        (_fillController.value - fraction).abs() < 0.015) {
      return;
    }
    _fillLineIndex = activeIndex;
    _fillTarget = target;
    if (_fillController.isAnimating) {
      _fillController.stop();
    }
    _fillController.value = fraction;
    if (remaining > Duration.zero && target > fraction) {
      // 按播放器实时倍速缩放补间时长，避免 0.5x~2.0x 下逐字扫光周期性漂移跳变。
      final speed = widget.player.state.speed.clamp(0.5, 2.0);
      final scaledMs = (remaining.inMilliseconds / speed).round();
      if (scaledMs > 0) {
        _fillController.animateTo(
          target,
          duration: Duration(milliseconds: scaledMs),
          curve: Curves.linear,
        );
      } else {
        _fillController.value = target;
      }
    }
  }

  /// 生效的歌词延迟（毫秒）：曲目级覆盖优先，其次全局视觉设置。
  int _effectiveOffsetMs(
    PortalLyricVisualSettings settings, {
    required int? trackOffsetMs,
  }) {
    return trackOffsetMs ?? settings.offsetMs;
  }

  /// 当前行下标：先应用歌词延迟校准，再二分定位。
  int _activeLyricIndex(Duration position) {
    if (widget.lyrics.isEmpty) {
      return 0;
    }
    final settings = widget.lyricSettings ?? PortalLyricVisualSettings.defaults;
    final effective =
        position -
        Duration(
          milliseconds: _effectiveOffsetMs(
            settings,
            trackOffsetMs: widget.trackOffsetMs,
          ),
        );
    var low = 0;
    var high = widget.lyrics.length - 1;
    var candidate = 0;
    while (low <= high) {
      final middle = (low + high) >> 1;
      if (widget.lyrics[middle].position <= effective) {
        candidate = middle;
        low = middle + 1;
      } else {
        high = middle - 1;
      }
    }
    return candidate;
  }

  bool _lyricsChanged(
    List<MusicLyricLine> previous,
    List<MusicLyricLine> next,
  ) {
    if (identical(previous, next)) {
      return false;
    }
    if (previous.length != next.length) {
      return true;
    }
    for (var index = 0; index < previous.length; index++) {
      if (previous[index].position != next[index].position ||
          previous[index].text != next[index].text) {
        return true;
      }
    }
    return false;
  }

  void _seekTo(int index) {
    if (index < 0 || index >= widget.lyrics.length) {
      return;
    }
    final settings = widget.lyricSettings ?? PortalLyricVisualSettings.defaults;
    // 行选中与逐字填充都按 `position - offset` 判定，跳转必须加回同一个延迟，
    // 否则校准过延迟后点任意一行都会落到与在读行相差 offset 的时刻：播放后
    // 立刻跳到上一行或下一行，用户读作"延迟没生效"。
    var target =
        widget.lyrics[index].position +
        Duration(
          milliseconds: _effectiveOffsetMs(
            settings,
            trackOffsetMs: widget.trackOffsetMs,
          ),
        );
    if (target < Duration.zero) {
      target = Duration.zero;
    }
    _followResumeTimer?.cancel();
    _guideLineIndex.value = null;
    if (_activeIndex != index || _userScrolling) {
      _updateState(() {
        _activeIndex = index;
        _userScrolling = false;
      });
    } else if (_scrollController.hasClients) {
      _followNow(_followTarget(_scrollController.position));
    }
    unawaited(widget.onSeek(target));
  }
}

/// 键盘快捷键与歌词行菜单。
extension _MusicImmersiveLyricInteraction on _MusicImmersiveLyricsState {
  KeyEventResult _handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }
    final last = widget.lyrics.length - 1;
    if (event.logicalKey == LogicalKeyboardKey.space) {
      widget.onTogglePlayback();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      widget.onPrevious();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
      widget.onNext();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      _seekTo((_activeIndex - 1).clamp(0, last));
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      _seekTo((_activeIndex + 1).clamp(0, last));
      return KeyEventResult.handled;
    }
    // Home/End 跳首末句，PageUp/PageDown 按页（±5 句）跳转。
    if (event.logicalKey == LogicalKeyboardKey.home) {
      _seekTo(0);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.end) {
      _seekTo(last);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.pageUp) {
      _seekTo((_activeIndex - _pageStep).clamp(0, last));
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.pageDown) {
      _seekTo((_activeIndex + _pageStep).clamp(0, last));
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// 长按/右键行菜单：复制该行歌词与歌词延迟微调（±0.1s，写入曲目级覆盖），
  Future<void> _showLineMenu(int index, Offset globalPosition) async {
    if (index < 0 || index >= widget.lyrics.length) {
      return;
    }
    final overlay = Overlay.maybeOf(context)?.context.findRenderObject();
    if (overlay is! RenderBox) {
      return;
    }
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    if (l10n == null) {
      return;
    }
    final position = RelativeRect.fromRect(
      Rect.fromPoints(globalPosition, globalPosition),
      Offset.zero & overlay.size,
    );
    final action = await showMenu<String>(
      context: context,
      position: position,
      items: [
        PopupMenuItem(
          value: _lineMenuCopy,
          child: Text(l10n.musicLyricCopyLine),
        ),
        PopupMenuItem(
          value: _lineMenuDelayLater,
          child: Text(l10n.musicLyricDelayLater),
        ),
        PopupMenuItem(
          value: _lineMenuAdvanceEarlier,
          child: Text(l10n.musicLyricAdvanceEarlier),
        ),
      ],
    );
    if (!mounted || action == null) {
      return;
    }
    switch (action) {
      case _lineMenuCopy:
        _copyLine(index);
      case _lineMenuDelayLater:
        widget.onAdjustLyricOffset?.call(100);
      case _lineMenuAdvanceEarlier:
        widget.onAdjustLyricOffset?.call(-100);
    }
  }

  /// 复制一行歌词到剪贴板并给出全局反馈。
  void _copyLine(int index) {
    if (index < 0 || index >= widget.lyrics.length) {
      return;
    }
    unawaited(
      Clipboard.setData(ClipboardData(text: widget.lyrics[index].text)),
    );
    // 复制反馈用宿主提供的本地化文案；没有本地化委派的宿主（部分测试）
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    if (l10n == null) {
      return;
    }
    showOmniFeedback(
      context,
      l10n.musicLyricCopied,
      severity: OmniFeedbackSeverity.success,
      duration: const Duration(seconds: 2),
    );
  }
}

/// 自由浏览时间准星显示格式：`mm:ss`。
String _formatGuideClock(Duration position) {
  final totalSeconds = position.inSeconds < 0 ? 0 : position.inSeconds;
  final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
  final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

/// 自由滚动浏览期间的居中时间准星线：左细线 + 右侧可点按 `▶ mm:ss` 跳转胶囊。
///
/// 细线部分透传手势不阻挡继续滑屏，仅右侧胶囊响应点击立即 seek 到准星行。
class _LyricScrollGuide extends StatelessWidget {
  const _LyricScrollGuide({
    required this.palette,
    required this.timestamp,
    required this.onSeek,
  });

  final MusicImmersivePalette palette;
  final String timestamp;
  final VoidCallback onSeek;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: IgnorePointer(
              child: Container(
                height: 1,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: <Color>[
                      palette.text.withValues(alpha: 0.0),
                      palette.text.withValues(alpha: 0.22),
                      palette.text.withValues(alpha: 0.28),
                    ],
                    stops: const <double>[0.0, 0.25, 1.0],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            button: true,
            label: '${AppLocalizations.of(context).musicPlay} $timestamp',
            child: Material(
              color: palette.surfaceStrong,
              borderRadius: BorderRadius.circular(999),
              child: InkWell(
                key: const ValueKey<String>('music-lyric-scroll-guide-seek'),
                borderRadius: BorderRadius.circular(999),
                onTap: onSeek,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 36),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.play_arrow_rounded,
                          size: 16,
                          color: palette.accent,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          timestamp,
                          style: TextStyle(
                            color: palette.text.withValues(alpha: 0.90),
                            fontSize: AppTypography.bodySmall,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const <ui.FontFeature>[
                              ui.FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "回到当前播放"按钮：手动滚动暂停跟随后浮出，点击恢复跟随并滚回焦点行。
class _BackToCurrentButton extends StatelessWidget {
  const _BackToCurrentButton({
    required this.palette,
    required this.tooltip,
    required this.onTap,
  });

  final MusicImmersivePalette palette;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        // 子级 Text(tooltip) 已提供名称，重复写会让按钮名播两遍。
        child: Material(
          color: palette.surfaceStrong,
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.my_location_rounded,
                    size: 15,
                    color: palette.text.withValues(alpha: 0.86),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    tooltip,
                    style: TextStyle(
                      color: palette.text.withValues(alpha: 0.86),
                      fontSize: AppTypography.bodySmall,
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

/// 歌词区顶部/底部的渐隐遮罩。
class _LyricEdgeFade extends StatelessWidget {
  const _LyricEdgeFade({required this.child, this.mask});

  final Widget child;

  /// 复刻形态的渐隐区间（视口高度比例，起点与终点）：样例三布局各自不同，
  final (double, double)? mask;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        if (!height.isFinite || height <= 0) {
          return child;
        }
        final resolvedMask = mask;
        final double stop;
        final double end;
        if (resolvedMask != null) {
          stop = resolvedMask.$1.clamp(0.0, 0.5).toDouble();
          end = resolvedMask.$2.clamp(0.5, 1.0).toDouble();
        } else {
          final extent =
              (height * _edgeFadeHeightRatio)
                  .clamp(_edgeFadeMinHeight, _edgeFadeMaxHeight)
                  .toDouble();
          stop = (extent / height).clamp(0.0, 0.45).toDouble();
          end = 1 - stop;
        }
        return ShaderMask(
          key: const ValueKey('music-lyric-edge-fade'),
          blendMode: BlendMode.dstIn,
          shaderCallback:
              (bounds) => LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: const <Color>[
                  kMusicLyricFadeClearWhite,
                  kMusicLyricActiveTextColor,
                  kMusicLyricActiveTextColor,
                  kMusicLyricFadeClearWhite,
                ],
                stops: <double>[0, stop, end, 1],
              ).createShader(bounds),
          child: child,
        );
      },
    );
  }
}

/// 歌词行整行着色渲染。
extension _MusicImmersiveLyricPaint on _MusicLyricLineState {
  /// 按指定画法渲染整行：上下渐变经逐行重复着色器作用，折行的每一行
  /// 与译文行各自完整走一遍渐变，不共享渐变区间。
  Widget _buildPaintedLine(
    double fontSize, {
    required bool active,
    required bool hasTranslation,
  }) {
    final resolved = _resolveColors(active: active);
    final spec = widget.spec;
    final textStyle = TextStyle(
      // 渐变用 srcIn 遮罩替换文字色，文字本体保持不透明白。
      color: resolved.gradient ? Colors.white : resolved.main.first,
      fontFamily: widget.fontFamily,
      fontFamilyFallback: widget.fontFamilyFallback,
      fontSize: fontSize,
      height:
          spec == null
              ? _lyricLineHeight
              : (active ? spec.activeLineHeight : spec.lineHeight),
      fontWeight:
          spec == null
              ? (active ? FontWeight.w800 : FontWeight.w500)
              : (active ? spec.activeFontWeight : spec.fontWeight),
      // 样例在读原文带白色外发光 `drop-shadow-[0_0_24px_rgba(255,255,255,A)]`。
      shadows:
          spec != null && active && spec.activeLineGlowAlpha > 0
              ? <Shadow>[
                Shadow(
                  color:
                      spec.activeLineGlowColor?.withValues(
                        alpha: spec.activeLineGlowAlpha,
                      ) ??
                      Colors.white.withValues(alpha: spec.activeLineGlowAlpha),
                  blurRadius: spec.activeLineGlowBlur,
                ),
              ]
              : null,
    );
    Widget paint(
      Widget child, {
      Key? maskKey,
      List<Color>? colors,
      required TextStyle style,
    }) {
      if (!resolved.gradient) {
        return child;
      }
      final lineHeight = (style.fontSize ?? 14) * (style.height ?? 1.2);
      return ShaderMask(
        // 每行文本各自一个遮罩，键必须唯一（同一 Column 的兄弟节点不允许重键）。
        key: maskKey ?? const ValueKey('music-lyric-text-gradient'),
        blendMode: BlendMode.srcIn,
        shaderCallback: (bounds) {
          // 上下渐变按可视行重复：折行的每一行与译文行各自完整走一遍
          // 渐变，而不是整块文本共用一个渐变区间。
          final raw = bounds.height / lineHeight;
          final lines = math.max(1, raw.round());
          final period = bounds.height / lines;
          return ui.Gradient.linear(
            bounds.topLeft,
            bounds.topLeft + Offset(0, period),
            colors ?? resolved.main,
            null,
            TileMode.repeated,
          );
        },
        child: child,
      );
    }

    final text = Text(
      widget.line.text,
      key: active ? const ValueKey('music-lyric-active') : null,
      maxLines: 3,
      overflow: TextOverflow.visible,
      textAlign: widget.textAlign,
      strutStyle: _strutFor(textStyle),
      style: textStyle,
    );
    final fillEnabled = widget.fillAnimation != null && active;
    final mainChild =
        fillEnabled
            ? _buildFilledText(
              text,
              fillKey: const ValueKey('music-lyric-word-fill'),
              layeredKey: const ValueKey('music-lyric-word-fill-layered'),
              activePaint: (gradient: resolved.gradient, colors: resolved.main),
              inactivePaint: _fillInactivePaint(),
            )
            : paint(text, style: textStyle);

    final auxRow = _buildAuxRow();
    // 原文与译文共用同一侧基线：左对齐按起始边，居中按中心，右对齐按末端。
    final crossAxisAlignment =
        widget.textAlign == TextAlign.center
            ? CrossAxisAlignment.center
            : widget.textAlign == TextAlign.right
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start;
    final translation =
        widget.settings.translationEnabled ? _translationText : null;
    if (translation == null) {
      if (auxRow == null) {
        return mainChild;
      }
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: crossAxisAlignment,
        children: [mainChild, auxRow],
      );
    }
    final extraStyle = textStyle.copyWith(
      // 译文单独取色：样例原文与译文是两级色。
      color: resolved.gradient ? Colors.white : resolved.translation.first,
      fontSize:
          spec == null
              ? fontSize * _translationFontScale
              : (active
                  ? spec.activeTranslationFontSize
                  : spec.translationFontSize),
      fontWeight:
          spec == null
              ? (active ? FontWeight.w600 : FontWeight.w400)
              : (active
                  ? spec.activeTranslationFontWeight
                  : spec.translationFontWeight),
      height:
          spec == null
              ? _translationLineHeight
              : (active
                  ? spec.activeTranslationLineHeight
                  : spec.translationLineHeight),
      // 外发光只属于在读原文，译文不带。
      shadows: null,
    );
    final translationText = Text(
      translation,
      key: active ? const ValueKey('music-lyric-translation') : null,
      maxLines: 2,
      overflow: TextOverflow.visible,
      textAlign: widget.textAlign,
      strutStyle: _strutFor(extraStyle),
      style: extraStyle,
    );
    // 译文不做逐字填充：主流方案仅原文参与卡拉OK推进，译文跟随在读行
    // 整行切换读色（在读色 / 非当前句色，含上下渐变画法）。
    final translationChild = paint(
      translationText,
      maskKey: const ValueKey('music-lyric-translation-gradient'),
      colors: resolved.translation,
      style: extraStyle,
    );
    // 原文与译文共用同一侧基线：交叉轴对齐方式与上面一致。
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: crossAxisAlignment,
      children: [
        mainChild,
        SizedBox(
          // 复刻形态下译文间距必须取样例值，否则行槽高度与内容对不上。
          height:
              spec == null
                  ? _translationGap
                  : (active ? spec.activeTranslationGap : spec.translationGap),
        ),
        translationChild,
        if (auxRow != null) auxRow,
      ],
    );
  }

  /// 在读行下方的时间标签（样例 `lyric-meta` 的胶囊部分）：波形图标 + 本行
  /// 起始时间。整行已挂跳转手势，标签不再挂二次手势，点击由整行的 `onTap`
  /// （跳回本句起点）承接。
  Widget? _buildAuxRow() {
    final spec = widget.spec;
    if (spec == null || !widget.active || spec.activeAuxReserve <= 0) {
      return null;
    }
    final scale = widget.scale;
    final accent = widget.accentColor ?? spec.activeTextColor;
    final height = spec.activeAuxReserve;
    final stampStyle = TextStyle(
      color: accent,
      fontSize: spec.activeAuxFontSize,
      height: 1.1,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.6 * scale,
    );
    return Padding(
      padding: EdgeInsets.only(top: spec.activeAuxGap),
      child: SizedBox(
        height: height,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecoratedBox(
              key: const ValueKey('music-lyric-aux-pill'),
              decoration: BoxDecoration(
                color: kMusicLyricAuxPillFill,
                borderRadius: BorderRadius.circular(height / 2),
                border: Border.all(
                  color: Colors.white.withValues(
                    alpha: kMusicLyricAuxPillBorderAlpha,
                  ),
                ),
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 9 * scale),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.graphic_eq,
                      size: spec.activeAuxIconSize,
                      color: accent.withValues(alpha: 0.85),
                    ),
                    SizedBox(width: 5 * scale),
                    Text(
                      _formatLyricStamp(widget.line.position),
                      style: stampStyle,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 歌词逐字填充：折行度量、可视行切片与纵向渐变。
extension _MusicImmersiveLyricFill on _MusicLyricLineState {
  /// 逐字填充的单行渲染：已唱部分用读色、未唱部分用非当前句色。
  ///
  /// 渐变与填充都以"可视行"为单位：原文折行后按排版度量切分为逐行渲染，
  /// 每个可视行各自套完整的上下渐变，填充按词级时长在各可视行间衔接
  /// （第一行唱完第二行立刻开始，无词级数据回退按行宽加权），不再整块
  /// 文本共用一道渐变与一道填充边界。
  /// 遮罩内为文字加上下墨迹边距，使遮罩矩形覆盖 y / g 等下伸字形；
  /// 在读/非当前句两层使用同一墨迹边距与样式，且每层只包一次边距，
  /// 字形完全对齐。行状态切换为原地更新（无 AnimatedSwitcher 交叉
  /// 淡化），不会出现双份叠字。
  Widget _buildFilledText(
    Text text, {
    required Key fillKey,
    required Key layeredKey,
    required ({bool gradient, List<Color> colors}) activePaint,
    required ({bool gradient, List<Color> colors}) inactivePaint,
  }) {
    final data = text.data ?? '';
    if (data.isEmpty) {
      return const SizedBox.shrink();
    }
    final baseStyle = text.style!;
    final inkPad = (baseStyle.fontSize ?? 14) * 0.14;
    // 行号后缀键从基础键的字符串值派生：直接插值 Key 对象会混入其
    // toString 的类型与哈希片段，导致测试无法按可预期键名定位。
    final fillKeyBase = fillKey is ValueKey<String> ? fillKey.value : 'fill';
    final layeredKeyBase =
        layeredKey is ValueKey<String> ? layeredKey.value : 'layered';
    return LayoutBuilder(
      builder: (context, constraints) {
        final layout = _resolveFillLines(
          context,
          data,
          DefaultTextStyle.of(context).style,
          baseStyle,
          text.strutStyle,
          text.textAlign ?? TextAlign.start,
          text.maxLines ?? 1,
          constraints.maxWidth,
          widget.line.words,
        );
        // 行盒实际宽度：上游紧约束（块宽/槽宽）会覆盖 SizedBox 的收缩宽度，
        // 填充边界必须按真实渲染盒宽换算，否则非整块宽的行会被等比压缩。
        final boxWidth =
            constraints.hasTightWidth
                ? constraints.maxWidth
                : math.max(layout.widest, 0.0);
        return SizedBox(
          width: layout.widest,
          height: 2 * inkPad + layout.tops.last + layout.heights.last,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (var index = 0; index < layout.lines.length; index++)
                Positioned(
                  top: layout.tops[index],
                  left: 0,
                  right: 0,
                  height: layout.heights[index] + 2 * inkPad,
                  child: _buildFilledLineSlice(
                    index: index,
                    lineText: layout.lines[index],
                    baseStyle: baseStyle,
                    strutStyle: text.strutStyle,
                    textAlign: text.textAlign ?? TextAlign.start,
                    inkPad: inkPad,
                    lineHeight: layout.heights[index],
                    boxWidth: boxWidth,
                    glyphWidth: layout.widths[index],
                    consumedBefore: layout.consumed[index],
                    totalGlyphWidth: layout.totalWidth,
                    timeWeight: layout.timeWeights?[index],
                    timeConsumedBefore: layout.consumedTime?[index],
                    totalTimeWeight: layout.totalTime,
                    fillKey:
                        index == 0
                            ? fillKey
                            : ValueKey<String>('$fillKeyBase-$index'),
                    layeredKey:
                        index == 0
                            ? layeredKey
                            : ValueKey<String>('$layeredKeyBase-$index'),
                    activePaint: activePaint,
                    inactivePaint: inactivePaint,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  /// 用与真实排版相同的输入度量原文折行：可视行子串、行盒位置与行宽。
  ///
  /// 度量样式必须与环境 DefaultTextStyle 合并（字体族等继承属性影响折行），
  /// 行宽按裁剪后的子串实测（行尾空白不参与）。有词级数据时把每个词的
  /// 时长按字符重叠比例拆分到所在可视行，行间衔接按词级时长加权；词级数据
  /// 覆盖不足或完全缺失时回退按行宽加权。
  _FillLineLayout _resolveFillLines(
    BuildContext context,
    String text,
    TextStyle ambientStyle,
    TextStyle style,
    StrutStyle? strutStyle,
    TextAlign textAlign,
    int maxLines,
    double maxWidth,
    List<MusicLyricWord> words,
  ) {
    final scaler = MediaQuery.textScalerOf(context);
    final effectiveStyle = ambientStyle.merge(style);
    final cacheKey = Object.hash(
      text,
      maxWidth,
      effectiveStyle.fontSize,
      effectiveStyle.height,
      effectiveStyle.fontWeight,
      effectiveStyle.fontFamily,
      scaler.toString(),
      maxLines,
      identityHashCode(words),
    );
    final cached = _fillLineLayoutCache;
    if (cached != null && cached.cacheKey == cacheKey) {
      return cached;
    }
    final direction = Directionality.of(context);
    final painter = TextPainter(
      text: TextSpan(text: text, style: effectiveStyle),
      textAlign: textAlign,
      textDirection: direction,
      textScaler: scaler,
      strutStyle: strutStyle,
      maxLines: maxLines,
    )..layout(maxWidth: maxWidth);
    final metrics = painter.computeLineMetrics();
    final lines = <String>[];
    final tops = <double>[];
    final heights = <double>[];
    final widths = <double>[];
    final rawRanges = <(int, int)>[];
    var start = 0;
    var top = 0.0;
    for (final metric in metrics) {
      if (start >= text.length) {
        break;
      }
      final range = painter.getLineBoundary(TextPosition(offset: start));
      final end = range.end.clamp(start + 1, text.length);
      final piece = text.substring(start, end).trim();
      final rangeStart = start;
      start = end;
      if (piece.isEmpty) {
        continue;
      }
      final piecePainter = TextPainter(
        text: TextSpan(text: piece, style: effectiveStyle),
        textDirection: direction,
        textScaler: scaler,
        strutStyle: strutStyle,
      )..layout();
      lines.add(piece);
      tops.add(top);
      heights.add(metric.height);
      widths.add(piecePainter.width);
      rawRanges.add((rangeStart, end));
      top += metric.height;
      piecePainter.dispose();
    }
    painter.dispose();
    final widest = widths.fold(0.0, math.max);
    final consumed = <double>[];
    var sum = 0.0;
    for (final width in widths) {
      consumed.add(sum);
      sum += width;
    }
    // 词级时长权重：词元按其字符区间与可视行区间的重叠占比拆分时长。整段记给
    // 起始可视行会让跨行的次行在被唱时锁在 0%，等权重轮到它时整块跳变。
    // 个别词与行文本对不上（标点、空白差异）只丢该词自身的归属，其余行仍按时间
    // 加权；只有匹配到的时长不足总演唱时长一半时才整体回退行宽加权。
    List<double>? timeWeights;
    var totalTime = 0.0;
    if (words.isNotEmpty) {
      final weights = List<double>.filled(lines.length, 0.0);
      var matchedTime = 0.0;
      var cursor = 0;
      for (final word in words) {
        // 空白词元只承载句末静默与词间空隙（`yrc` 用它表达间奏），不计入
        // 演唱时长：否则该行填充会拖着间奏慢慢爬，唱完了还没填满。
        if (word.isBlank) {
          continue;
        }
        final durationMs = word.duration.inMilliseconds.toDouble();
        totalTime += durationMs;
        final index = text.indexOf(word.text, cursor);
        if (index < 0) {
          continue;
        }
        final wordLength = math.max(word.text.length, 1);
        cursor = index + wordLength;
        matchedTime += durationMs;
        for (var k = 0; k < rawRanges.length; k++) {
          final (rangeStart, rangeEnd) = rawRanges[k];
          final overlap =
              math.min(index + wordLength, rangeEnd) -
              math.max(index, rangeStart);
          if (overlap > 0) {
            weights[k] += durationMs * overlap / wordLength;
          }
        }
      }
      if (matchedTime > 0 && matchedTime * 2 >= totalTime) {
        // 失配词的时长仍留在 totalTime 里（与 fillStateAt 的口径一致），按比例
        // 摊回各可视行，否则权重之和小于总时长，行尾永远填不满。
        if (matchedTime < totalTime) {
          final scale = totalTime / matchedTime;
          for (var k = 0; k < weights.length; k++) {
            weights[k] *= scale;
          }
        }
        timeWeights = weights;
      } else {
        totalTime = 0;
      }
    }
    final consumedTime = <double>[];
    if (timeWeights != null) {
      var timeSum = 0.0;
      for (final weight in timeWeights) {
        consumedTime.add(timeSum);
        timeSum += weight;
      }
    }
    final layout = _FillLineLayout(
      cacheKey: cacheKey,
      lines: lines,
      tops: tops,
      heights: heights,
      widths: widths,
      consumed: consumed,
      totalWidth: sum,
      widest: widest,
      timeWeights: timeWeights,
      totalTime: totalTime,
      consumedTime: timeWeights == null ? null : consumedTime,
    );
    _fillLineLayoutCache = layout;
    return layout;
  }

  /// 单个可视行的填充渲染：底层整行非当前句色、顶层在读色按该行边界
  /// 裁切；上下渐变在该行行盒内完整走一遍。字形起点按实际渲染盒宽与
  /// 文本排列推导。
  Widget _buildFilledLineSlice({
    required int index,
    required String lineText,
    required TextStyle baseStyle,
    required StrutStyle? strutStyle,
    required TextAlign textAlign,
    required double inkPad,
    required double lineHeight,
    required double boxWidth,
    required double glyphWidth,
    required double consumedBefore,
    required double totalGlyphWidth,
    required double? timeWeight,
    required double? timeConsumedBefore,
    required double totalTimeWeight,
    required Key fillKey,
    required Key layeredKey,
    required ({bool gradient, List<Color> colors}) activePaint,
    required ({bool gradient, List<Color> colors}) inactivePaint,
  }) {
    final solidPair = !activePaint.gradient && !inactivePaint.gradient;
    final inkPadding = EdgeInsets.symmetric(vertical: inkPad);
    double glyphLeft;
    if (textAlign == TextAlign.center) {
      glyphLeft = (boxWidth - glyphWidth) / 2;
    } else if (textAlign == TextAlign.right || textAlign == TextAlign.end) {
      glyphLeft = boxWidth - glyphWidth;
    } else {
      glyphLeft = 0;
    }
    glyphLeft = math.max(0.0, glyphLeft);
    final activeLineText = Text(
      lineText,
      key: index == 0 ? const ValueKey('music-lyric-active') : null,
      maxLines: 1,
      overflow: TextOverflow.visible,
      textAlign: textAlign,
      strutStyle: strutStyle,
      style: baseStyle.copyWith(
        color: activePaint.gradient ? Colors.white : activePaint.colors.first,
      ),
    );
    final inactiveLineText = Text(
      lineText,
      maxLines: 1,
      overflow: TextOverflow.visible,
      textAlign: textAlign,
      strutStyle: strutStyle,
      style: baseStyle.copyWith(
        color:
            inactivePaint.gradient ? Colors.white : inactivePaint.colors.first,
      ),
    );
    Widget fillMask(Widget child) {
      return AnimatedBuilder(
        animation: widget.fillAnimation!,
        builder: (context, child) {
          final fraction = widget.fillAnimation!.value.clamp(0.0, 1.0);
          // 行间衔接按词级时长加权：整段已唱时长扣减前面各行后得到本行
          // 局部进度，保证次行在演唱到达时立刻开始点亮；无词级数据时
          // 回退按行宽加权。边界换算到行盒坐标。
          final double progress;
          if (timeWeight != null && timeWeight > 0) {
            final consumedTime = (fraction * totalTimeWeight -
                    timeConsumedBefore!)
                .clamp(0.0, timeWeight);
            progress = consumedTime / timeWeight;
          } else {
            // 无时长（整行无词级数据，或本可视行的词元全部失配）时按行宽兜底，
            // 锁在 0% 会让这一行唱完了仍停在非当前句色。
            final consumed = (fraction * totalGlyphWidth - consumedBefore)
                .clamp(0.0, glyphWidth);
            progress = glyphWidth <= 0 ? 0.0 : consumed / glyphWidth;
          }
          final boundary =
              (glyphLeft + progress * glyphWidth) / math.max(boxWidth, 1);
          // 纯色组合：单层 srcIn 遮罩直接替换颜色——左在读色、右非当前句色
          final maskColors =
              solidPair
                  ? <Color>[
                    activePaint.colors.first,
                    activePaint.colors.first,
                    inactivePaint.colors.first,
                    inactivePaint.colors.first,
                  ]
                  : const <Color>[
                    Colors.white,
                    Colors.white,
                    kMusicLyricFadeClear,
                    kMusicLyricFadeClear,
                  ];
          return ShaderMask(
            // 单层与双层模式分别挂键，便于测试区分填充的画法分支。
            key: solidPair ? fillKey : layeredKey,
            blendMode: solidPair ? BlendMode.srcIn : BlendMode.dstIn,
            shaderCallback:
                (bounds) => LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: maskColors,
                  stops: <double>[0.0, boundary, boundary, 1.0],
                ).createShader(bounds),
            // 墨迹边距由调用方包一次：此处再包会与双层分支的内层边距叠加，
            // 在读层整体下移一个边距，两层字形错位形成"叠字"。
            child: child,
          );
        },
        child: child,
      );
    }

    if (solidPair) {
      // 单层横向遮罩：左在读色、右非当前句色；文字只包一次墨迹边距。
      return fillMask(
        _paintLineVertical(
          Padding(padding: inkPadding, child: activeLineText),
          activePaint,
          inkPad,
          lineHeight,
        ),
      );
    }
    // 双层叠加：底层整行非当前句色，顶层在读色按边界裁切；两层使用同一
    // 墨迹边距，保证字形完全对齐。expand 使两层铺满行盒：填充边界按行盒
    // 宽度换算，若让文字收缩排布，非最宽行的遮罩箱体变窄会压缩边界位置。
    return Stack(
      fit: StackFit.expand,
      children: [
        _paintLineVertical(
          Padding(padding: inkPadding, child: inactiveLineText),
          inactivePaint,
          inkPad,
          lineHeight,
        ),
        fillMask(
          _paintLineVertical(
            Padding(padding: inkPadding, child: activeLineText),
            activePaint,
            inkPad,
            lineHeight,
          ),
        ),
      ],
    );
  }

  /// 逐字填充的未唱色：复刻形态优先取用户非当前句色，通用形态取用户
  /// 非当前句色，默认双色回落样例常量。
  ({bool gradient, List<Color> colors}) _fillInactivePaint() {
    final spec = widget.spec;
    if (spec == null) {
      final legacy = _resolveColors(active: false);
      return (gradient: legacy.gradient, colors: legacy.main);
    }
    final inactiveOverride = _paintOverride(widget.settings.inactivePaint);
    if (inactiveOverride != null) {
      return (
        gradient: inactiveOverride.isGradient && widget.gradientAllowed,
        colors: <Color>[
          for (final value in inactiveOverride.colors) Color(value),
        ],
      );
    }
    return (gradient: false, colors: <Color>[spec.textColor]);
  }

  /// 逐行上下渐变：渐变只在该可视行的行盒内走完一遍，[textTop] 为行内
  /// 文字区距行盒顶部的墨迹边距，[textHeight] 为行盒高。
  Widget _paintLineVertical(
    Widget child,
    ({bool gradient, List<Color> colors}) resolved,
    double textTop,
    double textHeight,
  ) {
    if (!resolved.gradient) {
      return child;
    }
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback:
          (bounds) => ui.Gradient.linear(
            Offset(bounds.left, bounds.top + textTop),
            Offset(bounds.left, bounds.top + textTop + textHeight),
            resolved.colors,
            null,
            TileMode.clamp,
          ),
      child: child,
    );
  }

  String? get _translationText {
    final translation = widget.line.translation?.trim();
    return translation == null || translation.isEmpty ? null : translation;
  }

  /// 在读行的底衬色带；居中布局不做底衬时返回 null。
  /// 样例的左侧竖向强调条已整体移除：在纯音乐等短歌词下它读起来只是一根
  /// 与内容无关的白线，而在多行下它与底衬色带表达同一件事实（当前行）。
  BoxDecoration? get _activeLineDecoration {
    final spec = widget.spec;
    if (spec == null) {
      return null;
    }
    final background =
        widget.settings.activeLineBackgroundEnabled
            ? spec.activeLineBackgroundColor
            : null;
    if (background == null) {
      return null;
    }
    return BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(spec.activeLineRadius),
    );
  }

  /// 该行的两种颜色画法（原文与译文各一组）。
  ///
  /// 复刻形态优先消费用户双色（在读色/非当前句色）：默认纯白视为未改色，
  /// 回落样例常量，保证"恢复默认 = 样例色"；改色后保留样例的按距离
  /// 不透明度档位（颜色 × 档位相乘）。
  ({bool gradient, List<Color> main, List<Color> translation}) _resolveColors({
    required bool active,
  }) {
    final spec = widget.spec;
    if (spec == null) {
      final legacy = _resolveLineColors(active: active);
      return (
        gradient: legacy.gradient,
        main: legacy.colors,
        translation: legacy.colors,
      );
    }
    final blockOpacity =
        active ? 1.0 : musicLyricLineOpacity(spec, widget.relativeIndex);
    final translationExtra =
        active ? 1.0 : spec.translationAlpha(widget.relativeIndex);
    // 非在读行不再靠缩放给反馈，改用明度：拖动预览比普通悬停更亮。
    final hoverLift =
        widget.active
            ? 0.0
            : widget.preview
            ? 0.45
            : (widget.hovered ? 0.34 : 0.0);
    Color dim(Color base, double extra) {
      final dimmed = base.withValues(alpha: base.a * blockOpacity * extra);
      return hoverLift > 0 ? Color.lerp(dimmed, base, hoverLift)! : dimmed;
    }

    if (active) {
      final override = _paintOverride(widget.settings.currentPaint);
      if (override != null) {
        return (
          gradient: override.isGradient && widget.gradientAllowed,
          main: <Color>[
            for (final value in override.colors) dim(Color(value), 1),
          ],
          translation: <Color>[
            for (final value in override.colors) dim(Color(value), 1),
          ],
        );
      }
      return (
        gradient: false,
        main: <Color>[dim(spec.activeTextColor, 1)],
        translation: <Color>[dim(spec.activeTranslationColor, 1)],
      );
    }
    final inactiveOverride = _paintOverride(widget.settings.inactivePaint);
    if (inactiveOverride != null) {
      return (
        gradient: inactiveOverride.isGradient && widget.gradientAllowed,
        main: <Color>[
          for (final value in inactiveOverride.colors) dim(Color(value), 1),
        ],
        translation: <Color>[
          for (final value in inactiveOverride.colors)
            dim(Color(value), translationExtra),
        ],
      );
    }
    return (
      gradient: false,
      main: <Color>[dim(spec.textColor, 1)],
      translation: <Color>[dim(spec.translationColor, translationExtra)],
    );
  }

  /// 用户改过色时返回该画法，默认纯白视为未改色返回 null。
  LyricPaint? _paintOverride(LyricPaint paint) {
    return paint == _MusicLyricLineState._defaultPaint ? null : paint;
  }

  /// 通用色板（非复刻形态）：在读行用在读色（满亮），其余行（已唱与未唱）
  ({bool gradient, List<Color> colors}) _resolveLineColors({
    required bool active,
  }) {
    final settings = widget.settings;
    final paint = active ? settings.currentPaint : settings.inactivePaint;
    final opacity = active ? 1.0 : settings.inactiveOpacity.clamp(0.0, 1.0);
    final hoverLift = !widget.active && widget.hovered ? 0.34 : 0.0;
    Color resolve(int value) {
      final base = Color(value);
      final dimmed = base.withValues(alpha: base.a * opacity);
      return hoverLift > 0 ? Color.lerp(dimmed, base, hoverLift)! : dimmed;
    }

    return (
      gradient: paint.isGradient && widget.gradientAllowed,
      colors: paint.colors.map(resolve).toList(growable: false),
    );
  }
}
