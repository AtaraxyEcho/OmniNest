import 'dart:async';
import 'dart:collection';
import 'dart:ui' show ImageFilter;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/session/session_epoch.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/animated_switcher_semantics.dart';
import 'package:omninest/features/video/domain/movie_playback_models.dart';
import 'package:omninest/features/video/video_dashboard.dart';

/// 悬停 800ms 后渐入视频关键帧轮播预览（含真实进度条与当前预览时间刻度）；
/// 仅在关键帧完成解码后才切入轮播，若影片关键帧尚未生成或提取失败则柔和退回海报缓推兜底。
class DesktopHoverPreview extends ConsumerStatefulWidget {
  const DesktopHoverPreview({
    required this.active,
    required this.imageUrl,
    this.videoItemId,
    this.seriesId,
    this.durationSeconds,
    this.positionSeconds,
    this.badgeLabel = 'PREVIEW',
    this.frameImageProviderBuilder,
    super.key,
  });

  final bool active;
  final String? imageUrl;
  final String? videoItemId;
  final String? seriesId;
  final int? durationSeconds;
  final int? positionSeconds;
  final String badgeLabel;

  /// 可选的关键帧图片提供器构造器，默认走 [NetworkImage]，便于测试注入本地或失败提供器。
  final ImageProvider Function(String url)? frameImageProviderBuilder;

  @override
  ConsumerState<DesktopHoverPreview> createState() =>
      _DesktopHoverPreviewState();
}

class _CachedPreviewEntry {
  const _CachedPreviewEntry({
    required this.frames,
    required this.cachedAt,
    required this.sessionEpoch,
  });

  final VideoPreviewFrames frames;
  final DateTime cachedAt;
  final int sessionEpoch;
}

class _DesktopHoverPreviewState extends ConsumerState<DesktopHoverPreview>
    with SingleTickerProviderStateMixin {
  static const Duration _cacheTtl = Duration(minutes: 5);
  static final LinkedHashMap<String, _CachedPreviewEntry> _framesCache =
      LinkedHashMap<String, _CachedPreviewEntry>();
  static int? _lastSessionEpoch;

  Timer? _delayTimer;
  Timer? _stopTimer;
  Timer? _cycleTimer;
  bool _previewing = false;
  int _loadGeneration = 0;
  VideoPreviewFrames? _previewFrames;
  String? _readyClipUrl;
  final List<VideoPreviewFrame> _readyFrames = <VideoPreviewFrame>[];
  int _frameIndex = 0;

  late final AnimationController _pan = AnimationController(
    vsync: this,
    duration: DesktopMotion.hoverPreviewPan,
  );

  String? get _cacheKey {
    final item = widget.videoItemId?.trim();
    if (item != null && item.isNotEmpty) {
      return 'item:$item';
    }
    final series = widget.seriesId?.trim();
    if (series != null && series.isNotEmpty) {
      return 'series:$series';
    }
    return null;
  }

  ImageProvider _imageProviderFor(String url) {
    final builder = widget.frameImageProviderBuilder;
    return builder != null ? builder(url) : NetworkImage(url);
  }

  @override
  void initState() {
    super.initState();
    if (widget.active) {
      _scheduleStart();
    }
  }

  @override
  void didUpdateWidget(DesktopHoverPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active != oldWidget.active ||
        widget.imageUrl != oldWidget.imageUrl ||
        widget.videoItemId != oldWidget.videoItemId ||
        widget.seriesId != oldWidget.seriesId) {
      if (widget.active) {
        _scheduleStart();
      } else {
        _stop();
      }
    }
  }

  void _scheduleStart() {
    _delayTimer?.cancel();
    _stopTimer?.cancel();
    _cycleTimer?.cancel();
    final hasTarget =
        _cacheKey != null ||
        (widget.imageUrl != null && widget.imageUrl!.isNotEmpty);
    if (!hasTarget) {
      return;
    }
    _delayTimer = Timer(DesktopMotion.hoverPreviewDelay, () {
      if (!mounted || !widget.active) {
        return;
      }
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        return;
      }
      setState(() {
        _previewing = true;
        _readyClipUrl = null;
        _readyFrames.clear();
        _frameIndex = 0;
      });
      _pan.forward(from: 0);
      _stopTimer = Timer(DesktopMotion.hoverPreviewPan, _stop);
      unawaited(_ensureKeyframesLoaded());
    });
  }

  Future<void> _ensureKeyframesLoaded({bool bypassCache = false}) async {
    final key = _cacheKey;
    if (key == null) {
      return;
    }
    final epoch = ref.read(sessionEpochProvider);
    if (_lastSessionEpoch != epoch) {
      _framesCache.clear();
      _lastSessionEpoch = epoch;
    }
    final generation = ++_loadGeneration;
    final now = DateTime.now();
    if (!bypassCache) {
      final cached = _framesCache[key];
      if (cached != null) {
        if (cached.sessionEpoch == epoch &&
            now.difference(cached.cachedAt) < _cacheTtl) {
          unawaited(
            _activatePreview(cached.frames, generation, fromCache: true),
          );
          return;
        }
        _framesCache.remove(key);
      }
    }
    try {
      final api = ref.read(movieApiProvider);
      final VideoPreviewFrames result;
      if (widget.videoItemId != null && widget.videoItemId!.isNotEmpty) {
        result = await api.itemPreviewFrames(widget.videoItemId!, count: 6);
      } else if (widget.seriesId != null && widget.seriesId!.isNotEmpty) {
        result = await api.seriesPreviewFrames(widget.seriesId!, count: 6);
      } else {
        return;
      }
      if (!mounted || generation != _loadGeneration || !widget.active) {
        return;
      }
      if (ref.read(sessionEpochProvider) != epoch) {
        return;
      }
      // 仅在预览动图已就绪时缓存并绑定会话代次与 TTL，防止签名令牌过期或换号残留。
      if (result.previewClipReady &&
          result.previewClipUrl != null &&
          result.previewClipUrl!.isNotEmpty) {
        _framesCache[key] = _CachedPreviewEntry(
          frames: result,
          cachedAt: DateTime.now(),
          sessionEpoch: epoch,
        );
        if (_framesCache.length > 64) {
          _framesCache.remove(_framesCache.keys.first);
        }
      }
      unawaited(_activatePreview(result, generation, fromCache: false));
    } catch (_) {
      // 关键帧提取或网络暂不可用时静默沿用静态图缓推预览，不打断卡片浏览。
    }
  }

  Future<void> _activatePreview(
    VideoPreviewFrames data,
    int generation, {
    required bool fromCache,
  }) async {
    if (!mounted || !_previewing || generation != _loadGeneration) {
      return;
    }
    _previewFrames = data;
    final clipUrl = data.previewClipUrl?.trim();
    if (data.previewClipReady && clipUrl != null && clipUrl.isNotEmpty) {
      final loaded = await _preloadFrame(clipUrl);
      if (!mounted || !_previewing || generation != _loadGeneration) {
        return;
      }
      if (loaded) {
        _cycleTimer?.cancel();
        _cycleTimer = null;
        setState(() {
          _readyClipUrl = clipUrl;
          _readyFrames.clear();
          _frameIndex = 0;
        });
        return;
      }
      if (fromCache) {
        // 缓存中的签名链接可能已过期：立即驱逐并重新拉取一次新令牌。
        final key = _cacheKey;
        if (key != null) {
          _framesCache.remove(key);
        }
        await _ensureKeyframesLoaded(bypassCache: true);
        return;
      }
    }
    await _activateFrames(data, generation);
  }

  Future<void> _activateFrames(VideoPreviewFrames data, int generation) async {
    if (!mounted ||
        !_previewing ||
        generation != _loadGeneration ||
        data.frames.isEmpty) {
      return;
    }
    final ordered = _orderFramesForStart(data.frames);
    _previewFrames = data;
    _readyFrames.clear();
    _frameIndex = 0;
    _cycleTimer?.cancel();
    _cycleTimer = null;

    // 逐帧预解码并校验可用性：只有真正解码成功的帧才进入轮播，
    // 避免 204/失败帧触发图片资源异常日志或出现黑屏闪烁。
    for (final frame in ordered) {
      if (!mounted || !_previewing || generation != _loadGeneration) {
        return;
      }
      final loaded = await _preloadFrame(frame.url);
      if (!mounted || !_previewing || generation != _loadGeneration) {
        return;
      }
      if (!loaded) {
        continue;
      }
      final wasEmpty = _readyFrames.isEmpty;
      _readyFrames.add(frame);
      if (wasEmpty) {
        setState(() {
          _frameIndex = 0;
        });
      }
      if (_readyFrames.length == 2 && _cycleTimer == null) {
        _startCycleTimer();
      }
    }
  }

  List<VideoPreviewFrame> _orderFramesForStart(List<VideoPreviewFrame> frames) {
    final valid = frames.where((frame) => frame.url.isNotEmpty).toList();
    if (valid.length <= 1) {
      return valid;
    }
    final startPos = widget.positionSeconds ?? 0;
    if (startPos <= 0) {
      return valid;
    }
    var initialIndex = 0;
    for (var i = 0; i < valid.length; i++) {
      if (valid[i].positionSeconds >= startPos) {
        initialIndex = i;
        break;
      }
    }
    if (initialIndex == 0) {
      return valid;
    }
    return <VideoPreviewFrame>[
      ...valid.sublist(initialIndex),
      ...valid.sublist(0, initialIndex),
    ];
  }

  Future<bool> _preloadFrame(String url) async {
    if (url.isEmpty || !mounted) {
      return false;
    }
    var failed = false;
    try {
      // 显式传入 onError，拦截 ImageStreamListener 的 FlutterError.reportError，
      // 避免服务端返回 204 或临时网络波动时在控制台刷屏报错。
      await precacheImage(
        _imageProviderFor(url),
        context,
        onError: (Object _, StackTrace? _) {
          failed = true;
        },
      );
    } catch (_) {
      failed = true;
    }
    return !failed && mounted;
  }

  void _startCycleTimer() {
    _cycleTimer?.cancel();
    _cycleTimer = Timer.periodic(DesktopMotion.hoverPreviewFrameCycle, (_) {
      if (!mounted || !_previewing || _readyFrames.length <= 1) {
        return;
      }
      setState(() {
        _frameIndex = (_frameIndex + 1) % _readyFrames.length;
      });
    });
  }

  void _stop() {
    _loadGeneration++;
    _delayTimer?.cancel();
    _delayTimer = null;
    _stopTimer?.cancel();
    _stopTimer = null;
    _cycleTimer?.cancel();
    _cycleTimer = null;
    _pan.stop();
    if (_previewing && mounted) {
      // 仅置位 `_previewing = false` 让外层 `AnimatedOpacity` 播放淡出退场；
      // 淡出结束回调 `onEnd` 再清理 `_readyClipUrl`/`_readyFrames` 释放缓存。
      setState(() => _previewing = false);
    } else {
      _readyClipUrl = null;
      _readyFrames.clear();
      _frameIndex = 0;
    }
  }

  @override
  void dispose() {
    _loadGeneration++;
    _delayTimer?.cancel();
    _stopTimer?.cancel();
    _cycleTimer?.cancel();
    _pan.dispose();
    super.dispose();
  }

  String _formatTimestamp(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final hours = safe ~/ 3600;
    final minutes = (safe % 3600) ~/ 60;
    final seconds = safe % 60;
    String two(int value) => value.toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:${two(minutes)}:${two(seconds)}';
    }
    return '${two(minutes)}:${two(seconds)}';
  }

  @override
  Widget build(BuildContext context) {
    final activeClipUrl = _readyClipUrl;
    final hasClip = activeClipUrl != null && activeClipUrl.isNotEmpty;
    final currentFrame =
        !hasClip && _readyFrames.isNotEmpty
            ? _readyFrames[_frameIndex % _readyFrames.length]
            : null;
    final source =
        hasClip
            ? activeClipUrl
            : (currentFrame != null && currentFrame.url.isNotEmpty
                ? currentFrame.url
                : widget.imageUrl);
    if (source == null || source.isEmpty) {
      return const SizedBox.shrink();
    }
    final skin = DesktopSkin.of(context);
    final effectiveDuration =
        (_previewFrames?.durationSeconds ?? 0) > 0
            ? _previewFrames!.durationSeconds
            : (widget.durationSeconds ?? 0);
    final frameFraction =
        currentFrame != null && effectiveDuration > 0
            ? (currentFrame.positionSeconds / effectiveDuration).clamp(0.0, 1.0)
            : null;
    final hasDynamicPreview = hasClip || currentFrame != null;
    final badgeText =
        hasClip
            ? (effectiveDuration > 0
                ? '${widget.badgeLabel.toUpperCase()} · ${_formatTimestamp(effectiveDuration)}'
                : widget.badgeLabel.toUpperCase())
            : (currentFrame != null
                ? (effectiveDuration > 0
                    ? '${_formatTimestamp(currentFrame.positionSeconds)} / ${_formatTimestamp(effectiveDuration)}'
                    : _formatTimestamp(currentFrame.positionSeconds))
                : widget.badgeLabel.toUpperCase());

    final showLayer = _previewing || hasClip || currentFrame != null;
    return IgnorePointer(
      child: AnimatedOpacity(
        duration: DesktopMotion.of(context, DesktopMotion.hoverPreviewFade),
        curve: DesktopMotion.ease,
        opacity: _previewing ? 1 : 0,
        alwaysIncludeSemantics: true,
        onEnd: () {
          if (!_previewing &&
              mounted &&
              (_readyClipUrl != null || _readyFrames.isNotEmpty)) {
            setState(() {
              _readyClipUrl = null;
              _readyFrames.clear();
              _frameIndex = 0;
            });
          }
        },
        child:
            showLayer
                ? RepaintBoundary(
                  child: ColoredBox(
                    color: Colors.black,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (hasClip)
                          Image(
                            key: ValueKey('clip:$activeClipUrl'),
                            image: _imageProviderFor(activeClipUrl),
                            fit: BoxFit.cover,
                            width: double.infinity,
                            height: double.infinity,
                            gaplessPlayback: true,
                            filterQuality: FilterQuality.medium,
                            errorBuilder:
                                (_, _, _) =>
                                    widget.imageUrl == null
                                        ? const SizedBox.expand()
                                        : DesktopCover(
                                          url: widget.imageUrl,
                                          fallbackIcon: DesktopIcons.film,
                                        ),
                          )
                        else
                          AnimatedBuilder(
                            animation: _pan,
                            builder: (context, child) {
                              final t = Curves.easeInOut.transform(_pan.value);
                              final hasKeyframe = currentFrame != null;
                              final scale =
                                  hasKeyframe
                                      ? 1.02 + 0.08 * t
                                      : 1.05 + 0.16 * t;
                              final dx = hasKeyframe ? -0.015 * t : -0.03 * t;
                              final dy = hasKeyframe ? -0.01 * t : -0.02 * t;
                              return FractionalTranslation(
                                translation: Offset(dx, dy),
                                child: Transform.scale(
                                  scale: scale,
                                  alignment: const Alignment(-0.4, -0.2),
                                  child: child,
                                ),
                              );
                            },
                            child:
                                currentFrame != null &&
                                        currentFrame.url.isNotEmpty
                                    ? AnimatedSwitcher(
                                      duration: DesktopMotion.of(
                                        context,
                                        DesktopMotion.hoverPreviewFade,
                                      ),
                                      switchInCurve: DesktopMotion.ease,
                                      switchOutCurve: DesktopMotion.ease,
                                      layoutBuilder:
                                          excludeExitingSemanticsStack,
                                      transitionBuilder:
                                          semanticsSafeFadeTransition,
                                      child: KeyedSubtree(
                                        key: ValueKey(currentFrame.url),
                                        child: Image(
                                          image: _imageProviderFor(
                                            currentFrame.url,
                                          ),
                                          fit: BoxFit.cover,
                                          width: double.infinity,
                                          height: double.infinity,
                                          gaplessPlayback: true,
                                          filterQuality: FilterQuality.medium,
                                          errorBuilder:
                                              (_, _, _) =>
                                                  widget.imageUrl == null
                                                      ? const SizedBox.expand()
                                                      : DesktopCover(
                                                        url: widget.imageUrl,
                                                        fallbackIcon:
                                                            DesktopIcons.film,
                                                      ),
                                        ),
                                      ),
                                    )
                                    : DesktopCover(
                                      url: source,
                                      fallbackIcon: DesktopIcons.film,
                                    ),
                          ),
                        Positioned(
                          top: 12,
                          right: 12,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(
                              DesktopMetrics.radiusPill,
                            ),
                            child: Builder(
                              builder: (context) {
                                final solid = LowPerfScope.disablesBlur(
                                  context,
                                );
                                final badge = Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  color:
                                      solid
                                          ? DesktopPalette.solidGlassFill
                                          : Colors.black.withValues(
                                            alpha: 0.56,
                                          ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (hasDynamicPreview) ...[
                                        Container(
                                          width: 6,
                                          height: 6,
                                          decoration: BoxDecoration(
                                            color: skin.accent,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                      ],
                                      Text(
                                        badgeText,
                                        style:
                                            hasDynamicPreview
                                                ? DesktopType.mono(
                                                  DesktopPalette.onStage,
                                                )
                                                : DesktopType.eyebrow(
                                                  DesktopPalette.onStage,
                                                ).copyWith(letterSpacing: 0.84),
                                      ),
                                    ],
                                  ),
                                );
                                if (solid) {
                                  return badge;
                                }
                                return BackdropFilter(
                                  filter: ImageFilter.blur(
                                    sigmaX: 8,
                                    sigmaY: 8,
                                  ),
                                  child: badge,
                                );
                              },
                            ),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          height: 3,
                          child: ColoredBox(
                            color: Colors.black.withValues(alpha: 0.35),
                            child:
                                frameFraction != null
                                    ? Align(
                                      alignment: Alignment.centerLeft,
                                      child: AnimatedFractionallySizedBox(
                                        duration: DesktopMotion.of(
                                          context,
                                          DesktopMotion.fast,
                                        ),
                                        curve: DesktopMotion.ease,
                                        widthFactor: frameFraction,
                                        child: ColoredBox(color: skin.accent),
                                      ),
                                    )
                                    : AnimatedBuilder(
                                      animation: _pan,
                                      builder:
                                          (context, _) => Align(
                                            alignment: Alignment.centerLeft,
                                            child: FractionallySizedBox(
                                              widthFactor: _pan.value.clamp(
                                                0.0,
                                                1.0,
                                              ),
                                              child: ColoredBox(
                                                color: skin.accent,
                                              ),
                                            ),
                                          ),
                                    ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                : const SizedBox.shrink(),
      ),
    );
  }
}
