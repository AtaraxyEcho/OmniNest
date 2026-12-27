import 'dart:ui' as ui show Image;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/desktop_ambient_mesh.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_slideshow_interval_button.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_thumb_image.dart';
import 'package:omninest/app/theme/feature/photos_chrome_colors.dart';

/// 幻灯片帧：页面上的一层画面（照片 + 已解码位图）。
///
/// 背景模糊层直接使用 [photo] 的 coverUrl，前景用 [image] 的解码位图。
class SlideFrame {
  const SlideFrame(this.photo, this.image);

  final PhotoItem photo;
  final ui.Image? image;
}

/// 单张氛围背景：复用 `DesktopAmbientMeshCache`（`4×3` 矢量色网 + 暗罩），
/// 彻底消除 `memCacheWidth: 96` 裸拉伸马赛克，同时零 `ImageFilter.blur`、
/// 零 Windows 光栅线程卡顿。
class SlideshowBlurredCover extends StatelessWidget {
  const SlideshowBlurredCover({required this.photo, super.key});

  final PhotoItem photo;

  @override
  Widget build(BuildContext context) {
    final thumb = photo.coverUrl;
    if (thumb == null || thumb.isEmpty) {
      return const ColoredBox(color: Colors.black);
    }
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          DesktopAmbientMeshSurface(
            source: thumb,
            imageProvider: CachedNetworkImageProvider(
              thumb,
              cacheKey: photo.coverCacheKey,
            ),
            cacheKey: photo.coverCacheKey,
            fallbackColor: Colors.black,
            saturation: 1.45,
            brightness: 0.95,
          ),
          ColoredBox(color: Colors.black.withValues(alpha: 0.35)),
        ],
      ),
    );
  }
}

/// 背景双层模糊：与前景同一过渡控制器同步交叉（Apple Photos 式氛围同步）。
///
/// 纯装饰背景层外包 [ExcludeSemantics]，避免 Windows AXTree 桥接异常。
class SlideshowBackdropLayers extends StatelessWidget {
  const SlideshowBackdropLayers({
    required this.transition,
    required this.transitioning,
    this.leavingFrame,
    this.enteringFrame,
    super.key,
  });

  final Animation<double> transition;
  final bool transitioning;
  final SlideFrame? leavingFrame;
  final SlideFrame? enteringFrame;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: transition,
        builder: (context, _) {
          final t = transition.value;
          final leaving = transitioning ? leavingFrame : null;
          final entering = enteringFrame;
          if (entering == null) return const SizedBox.shrink();
          return Stack(
            fit: StackFit.expand,
            children: [
              if (leaving != null)
                Positioned.fill(
                  child: Opacity(
                    opacity: (1 - t).clamp(0.0, 1.0),
                    alwaysIncludeSemantics: true,
                    child: SlideshowBlurredCover(photo: leaving.photo),
                  ),
                ),
              Positioned.fill(
                child: Opacity(
                  // 过渡控制器在静止态停在 0，入场层不透明度必须按过渡态门控，
                  // 否则首图与切换完成后都会以 opacity 0 渲染成黑屏。
                  opacity: transitioning ? t.clamp(0.0, 1.0) : 1.0,
                  alwaysIncludeSemantics: true,
                  child: SlideshowBlurredCover(photo: entering.photo),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 前景双层：离场位图淡出 + 当前位图淡入，每张均带 7.2s 匀速柔和电影级 Ken Burns
/// （`1.015 → 1.070` + `±0.8%` 极轻平移，`Curves.linear`）。
class SlideshowSlideLayers extends StatelessWidget {
  const SlideshowSlideLayers({
    required this.transition,
    required this.transitioning,
    this.leavingFrame,
    this.enteringFrame,
    this.intervalSeconds = 5,
    this.isPlaying = true,
    super.key,
  });

  final Animation<double> transition;
  final bool transitioning;
  final SlideFrame? leavingFrame;
  final SlideFrame? enteringFrame;
  final int intervalSeconds;
  final bool isPlaying;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: transition,
      builder: (context, _) {
        final t = transition.value;
        final leaving = transitioning ? leavingFrame : null;
        final entering = enteringFrame;
        if (entering == null) return const SizedBox.shrink();
        return Stack(
          fit: StackFit.expand,
          children: [
            if (leaving != null && leaving.image != null)
              Positioned.fill(
                key: ValueKey<String>('kb-slide-${leaving.photo.id}'),
                child: ExcludeSemantics(
                  child: _KenBurnsSlideLayer(
                    photoId: leaving.photo.id,
                    image: leaving.image,
                    opacity: (1 - t).clamp(0.0, 1.0),
                    intervalSeconds: intervalSeconds,
                    isPlaying: isPlaying,
                  ),
                ),
              ),
            Positioned.fill(
              key: ValueKey<String>('kb-slide-${entering.photo.id}'),
              child: _KenBurnsSlideLayer(
                photoId: entering.photo.id,
                image: entering.image,
                // 过渡控制器在静止态停在 0：入场层不透明度必须按过渡态门控，
                // 否则首图与切换完成后都会以 opacity 0 渲染成黑屏。
                opacity: transitioning ? t.clamp(0.0, 1.0) : 1.0,
                intervalSeconds: intervalSeconds,
                isPlaying: isPlaying,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// 单张满铺幻灯片 7.2s 匀速 Ken Burns 层：`1.015 → 1.070` + `±0.8%` 极轻平移。
class _KenBurnsSlideLayer extends StatefulWidget {
  const _KenBurnsSlideLayer({
    required this.photoId,
    required this.image,
    required this.opacity,
    this.intervalSeconds = 5,
    this.isPlaying = true,
  });

  final String photoId;
  final ui.Image? image;
  final double opacity;
  final int intervalSeconds;
  final bool isPlaying;

  @override
  State<_KenBurnsSlideLayer> createState() => _KenBurnsSlideLayerState();
}

class _KenBurnsSlideLayerState extends State<_KenBurnsSlideLayer>
    with SingleTickerProviderStateMixin {
  static const double _scaleStart = 1.015;
  static const double _scaleDelta = 0.055; // 1.015 → 1.070
  static const double _panFraction = 0.008; // ±0.8%

  Duration get _kenBurnsDuration =>
      Duration(milliseconds: widget.intervalSeconds * 1000 + 1600);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _kenBurnsDuration,
  );
  bool _disableAnimations = false;

  void _syncKenBurnsPlayback() {
    if (_disableAnimations) {
      _controller.stop();
      _controller.value = 0;
      return;
    }
    if (!widget.isPlaying) {
      if (_controller.isAnimating) {
        _controller.stop();
      }
      return;
    }
    if (!_controller.isAnimating && !_controller.isCompleted) {
      _controller.forward();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _syncKenBurnsPlayback();
  }

  @override
  void didUpdateWidget(covariant _KenBurnsSlideLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.intervalSeconds != widget.intervalSeconds) {
      _controller.duration = _kenBurnsDuration;
      if (!_disableAnimations && widget.isPlaying && _controller.isAnimating) {
        _controller.forward(from: _controller.value);
      }
    }
    if (oldWidget.photoId != widget.photoId) {
      if (_disableAnimations) {
        _controller.value = 0;
      } else if (widget.isPlaying) {
        _controller.forward(from: 0);
      } else {
        _controller.value = 0;
      }
      return;
    }
    if (oldWidget.isPlaying != widget.isPlaying) {
      _syncKenBurnsPlayback();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hash = widget.photoId.hashCode;
    final dirX = hash.isEven ? 1.0 : -1.0;
    final dirY = (hash >> 1).isEven ? 1.0 : -1.0;
    final resolved =
        widget.image != null
            ? RawImage(
              image: widget.image,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
            )
            : const ColoredBox(color: Colors.black);
    final layerChild = RepaintBoundary(child: SizedBox.expand(child: resolved));

    return LayoutBuilder(
      builder: (context, constraints) {
        final width =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 0.0;
        final height =
            constraints.maxHeight.isFinite ? constraints.maxHeight : 0.0;
        return AnimatedBuilder(
          animation: _controller,
          child: layerChild,
          builder: (context, child) {
            final t =
                _disableAnimations
                    ? 0.0
                    : Curves.linear.transform(_controller.value);
            final scale =
                _disableAnimations ? 1.0 : _scaleStart + _scaleDelta * t;
            final pan =
                _disableAnimations ? 0.0 : (t * 2.0 - 1.0) * _panFraction;
            final tx = dirX * pan * width;
            final ty = dirY * pan * height;
            final matrix =
                Matrix4.identity()
                  ..translateByDouble(tx, ty, 0.0, 1.0)
                  ..scaleByDouble(scale, scale, 1.0, 1.0);
            return Transform(
              alignment: Alignment.center,
              filterQuality: FilterQuality.medium,
              transform: matrix,
              child: Opacity(
                opacity: widget.opacity.clamp(0.0, 1.0),
                alwaysIncludeSemantics: true,
                child: child,
              ),
            );
          },
        );
      },
    );
  }
}

/// 首屏加载层：有封面时以 `4×3` 矢量色网打底（与 ready 背景层同键同观感），
/// 消除进场期间的内容真空；仅无封面照片回退黑底小型 spinner。
class SlideshowLoadingStage extends StatelessWidget {
  const SlideshowLoadingStage({required this.photo, super.key});

  final PhotoItem photo;

  @override
  Widget build(BuildContext context) {
    final cover = photo.coverUrl;
    final hasCover = cover != null && cover.isNotEmpty;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (hasCover)
          SlideshowBlurredCover(photo: photo)
        else
          const ColoredBox(color: Colors.black),
        // Spinner only when there is no cover to show under it.
        if (!hasCover)
          const Center(
            child: SizedBox.square(
              dimension: 28,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: PhotosChromeColors.white40,
              ),
            ),
          ),
      ],
    );
  }
}

/// 上下渐变遮罩：控件隐藏时底部渐变减淡、顶部渐变收起。
///
/// 纯装饰暗纱外包 [ExcludeSemantics] 并补齐 [alwaysIncludeSemantics]。
class SlideshowGradients extends StatelessWidget {
  const SlideshowGradients({required this.visible, super.key});

  final bool visible;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: IgnorePointer(
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedOpacity(
              opacity: visible ? 1 : 0.4,
              duration: MotionToken.normal,
              alwaysIncludeSemantics: true,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment(0, -0.4),
                    colors: [
                      PhotosChromeColors.scrimB8,
                      PhotosChromeColors.scrim2E,
                      Colors.transparent,
                    ],
                    stops: [0, 0.35, 0.6],
                  ),
                ),
              ),
            ),
            AnimatedOpacity(
              opacity: visible ? 1 : 0,
              duration: MotionToken.normal,
              alwaysIncludeSemantics: true,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment(0, 0.3),
                    colors: [PhotosChromeColors.scrim80, Colors.transparent],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 左右切换箭头：隐藏时淡出并横向微移，指针事件同步关闭。
class SlideshowArrow extends StatelessWidget {
  const SlideshowArrow({
    required this.right,
    required this.visible,
    required this.onTap,
    super.key,
  });

  final bool right;
  final bool visible;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Positioned(
      left: right ? null : 20,
      right: right ? 20 : null,
      top: 0,
      bottom: 0,
      child: Center(
        child: IgnorePointer(
          ignoring: !visible,
          child: AnimatedOpacity(
            opacity: visible ? 1 : 0,
            duration: MotionToken.reduced(context, MotionToken.pageSwitch),
            // 语义子树常驻：opacity 归零默认摘除语义，会触发 Windows 桥更新失败。
            alwaysIncludeSemantics: true,
            child: AnimatedSlide(
              offset: visible ? Offset.zero : Offset(right ? 0.08 : -0.08, 0),
              duration: MotionToken.reduced(context, MotionToken.pageSwitch),
              curve: Curves.ease,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: onTap,
                  child: Tooltip(
                    message:
                        right ? l10n.photosNextPhoto : l10n.photosPrevPhoto,
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0),
                      ),
                      child: Icon(
                        right
                            ? Icons.chevron_right_rounded
                            : Icons.chevron_left_rounded,
                        size: 28,
                        color: Colors.white.withValues(alpha: 0.70),
                      ),
                    ),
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

/// 首图加载失败的居中重试层。
class SlideshowErrorRetry extends StatelessWidget {
  const SlideshowErrorRetry({required this.onRetry, super.key});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 44,
            color: PhotosChromeColors.white40,
          ),
          const SizedBox(height: 12),
          Text(
            l10n.photosImageLoadFailed,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.65),
              fontSize: AppTypography.bodyLarge,
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: Text(l10n.coreRetry),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white.withValues(alpha: 0.85),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.20)),
            ),
          ),
        ],
      ),
    );
  }
}

/// 分段进度条：仅当前段跟随 [progress] 逐帧刷新，其余段为静态。
class SlideshowSegments extends StatelessWidget {
  const SlideshowSegments({
    required this.count,
    required this.current,
    required this.isPlaying,
    required this.progress,
    required this.onTap,
    super.key,
  });

  final int count;
  final int current;
  final bool isPlaying;
  final ValueListenable<double> progress;
  final void Function(int index) onTap;

  /// 单格可点准所需宽度（含每格 4dp 间隙）与格数上下限。
  static const double _tickSlotWidth = 36;
  static const int _minTicks = 4;
  static const int _maxTicks = 12;

  /// 可逐格展示的相册上限：格数再多就点不准，也看不清。
  static int maxTickCount(double width) {
    if (!width.isFinite) {
      return _maxTicks;
    }
    return ((width + 4) / _tickSlotWidth).floor().clamp(_minTicks, _maxTicks);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (count > maxTickCount(constraints.maxWidth)) {
          return _buildTrack(context);
        }
        return SizedBox(
          height: 2,
          child: Row(
            children: [
              for (var i = 0; i < count; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onTap(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: RepaintBoundary(
                        // 隔离绘制：进度 tick 的重绘不传播到页面根。
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          // 仅当前段跟随进度逐帧刷新；其余段为静态，避免照片多时每 30ms 重建全部段。
                          child:
                              i == current
                                  ? ValueListenableBuilder<double>(
                                    valueListenable: progress,
                                    builder:
                                        (context, value, _) => _buildSegmentBar(
                                          _valueFor(i, value),
                                        ),
                                  )
                                  : _buildSegmentBar(_valueFor(i, 0)),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  /// 大相册形态：单条整体进度 + 序号，精确跳转交给缩略图条。
  Widget _buildTrack(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 2,
            child: ValueListenableBuilder<double>(
              valueListenable: progress,
              builder:
                  (context, value, _) => ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: _buildSegmentBar(
                      count == 0
                          ? 0
                          : ((current + (isPlaying ? value : 0)) / count).clamp(
                            0.0,
                            1.0,
                          ),
                    ),
                  ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          l10n.photosSlideshowPosition(current + 1, count),
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.55),
            fontSize: AppTypography.labelSmall,
            letterSpacing: 0.06,
          ),
        ),
      ],
    );
  }

  Widget _buildSegmentBar(double value) {
    return LinearProgressIndicator(
      value: value,
      minHeight: 2,
      backgroundColor: Colors.white.withValues(alpha: 0.20),
      valueColor: const AlwaysStoppedAnimation<Color>(
        PhotosChromeColors.whiteE6,
      ),
    );
  }

  double _valueFor(int index, double value) {
    if (index < current) return 1;
    if (index > current) return 0;
    return isPlaying ? value : 0;
  }
}

/// 底部缩略图条：当前项高亮，其余降不透明度。
class SlideshowThumbnailStrip extends StatelessWidget {
  const SlideshowThumbnailStrip({
    required this.photos,
    required this.current,
    required this.onTap,
    super.key,
  });

  final List<PhotoItem> photos;
  final int current;
  final void Function(int index) onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 64,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: photos.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final selected = index == current;
          final photo = photos[index];
          final thumb = photo.coverUrl;
          return Opacity(
            opacity: selected ? 1 : 0.45,
            alwaysIncludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onTap(index),
              child: Container(
                width: 72,
                height: 48,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color:
                        selected
                            ? Colors.white.withValues(alpha: 0.90)
                            : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child:
                      thumb != null && thumb.isNotEmpty
                          ? CachedNetworkImage(
                            imageUrl: thumb,
                            // 稳定缓存键（照片 id，忽略短签名参数轮换）：
                            // 否则每次令牌刷新都会产生整套重复缓存条目，
                            // 快速挤爆 Web 端内存图片缓存预算。
                            cacheKey: 'slideshow-thumb:${photo.id}',
                            // 按 72px 瓦片实际尺寸解码：全分辨率封面在宽屏下
                            // 一屏可见数十张，解码与纹理上传会阻塞光栅线程数
                            // 百毫秒（曾把进场吸附的黑窗拉到一秒）。
                            memCacheWidth: thumbnailDecodeWidth(
                              72,
                              MediaQuery.devicePixelRatioOf(context),
                            ),
                            fit: BoxFit.cover,
                            fadeInDuration: Duration.zero,
                            errorWidget:
                                (context, url, error) => ColoredBox(
                                  color: Colors.white.withValues(alpha: 0.08),
                                ),
                          )
                          : ColoredBox(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 底部区容器：元信息 + 播放/暂停 + 分段进度 + 缩略图条开关 + 缩略图条。
///
/// [segments] 与 [thumbnailStrip] 由页面构建后按槽位嵌入，
/// 保持进度与图片缓存等可变状态仍归页面所有。
class SlideshowBottomArea extends StatelessWidget {
  static const intervals = SlideshowIntervalButton.intervals;

  const SlideshowBottomArea({
    required this.photo,
    required this.visible,
    required this.isPlaying,
    required this.intervalSeconds,
    required this.onIntervalSelected,
    required this.thumbnailsVisible,
    required this.onTogglePlay,
    required this.onToggleThumbnails,
    required this.segments,
    required this.thumbnailStrip,
    super.key,
  });

  final PhotoItem photo;
  final bool visible;
  final bool isPlaying;
  final int intervalSeconds;
  final ValueChanged<int> onIntervalSelected;
  final bool thumbnailsVisible;
  final VoidCallback onTogglePlay;
  final VoidCallback onToggleThumbnails;
  final Widget segments;
  final Widget thumbnailStrip;

  @override
  Widget build(BuildContext context) {
    final preferZh = Localizations.localeOf(context).languageCode == 'zh';
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: IgnorePointer(
        ignoring: !visible,
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: MotionToken.reduced(context, MotionToken.pageSwitch),
          // 语义子树常驻：opacity 归零默认摘除语义，会触发 Windows 桥更新失败。
          alwaysIncludeSemantics: true,
          child: AnimatedSlide(
            offset: visible ? Offset.zero : const Offset(0, 0.12),
            duration: MotionToken.reduced(context, MotionToken.pageSwitch),
            curve: MotionToken.curve,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                24,
                0,
                24,
                24 + MediaQuery.paddingOf(context).bottom,
              ),
              child: Center(
                child: ConstrainedBox(
                  // 对齐原型 photos.css:209：平板幻灯片底控条居中限宽 520px。
                  constraints: BoxConstraints(
                    maxWidth:
                        MediaQuery.sizeOf(context).shortestSide >= 700
                            ? 520
                            : double.infinity,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        photo.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: AppTypography.headlineSmall,
                          fontWeight: FontWeight.w300,
                          letterSpacing: -0.01,
                        ),
                      ),
                      Text(
                        _metaLine(photo, preferZh),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.45),
                          fontSize: AppTypography.bodySmall,
                          letterSpacing: 0.06,
                          fontWeight: FontWeight.w300,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          IconButton(
                            tooltip:
                                isPlaying
                                    ? AppLocalizations.of(context).photosPause
                                    : AppLocalizations.of(context).photosPlay,
                            onPressed: onTogglePlay,
                            icon: Icon(
                              isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: Colors.white.withValues(alpha: 0.80),
                              size: 22,
                            ),
                          ),
                          SlideshowIntervalButton(
                            intervalSeconds: intervalSeconds,
                            onSelected: onIntervalSelected,
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: segments),
                          const SizedBox(width: 12),
                          TextButton(
                            onPressed: onToggleThumbnails,
                            child: Text(
                              thumbnailsVisible
                                  ? AppLocalizations.of(context).photosStripHide
                                  : AppLocalizations.of(
                                    context,
                                  ).photosStripShow,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.50),
                                fontSize: AppTypography.labelSmall,
                                letterSpacing: 0.08,
                              ),
                            ),
                          ),
                        ],
                      ),
                      AnimatedSize(
                        duration: MotionToken.reduced(
                          context,
                          MotionToken.pageSwitch,
                        ),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.bottomCenter,
                        child:
                            thumbnailsVisible
                                ? thumbnailStrip
                                : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _metaLine(PhotoItem photo, bool preferZh) {
    final location = photo.locationDisplay(preferZh: preferZh);
    final date = photo.dateTaken ?? photo.createdAt;
    final dateText =
        date == null
            ? null
            : '${date.year}-${date.month.toString().padLeft(2, '0')}-'
                '${date.day.toString().padLeft(2, '0')}';
    return [location, dateText].whereType<String>().join(' · ');
  }
}
