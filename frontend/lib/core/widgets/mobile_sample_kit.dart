import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/utils/image_decode_width.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/omni_icons.dart';

part 'mobile_sample_kit_continue.dart';

/// 样例内容组件族使用的固定色：影像压色与媒体占位，两极性同值。
const Color _mediaPlaceholder = Color(0xFF222626);
const Color _mediaFadeEnd = Color(0x66000000);
const Color _playButtonFill = Color(0xFFF6F6F1);
const Color _playButtonInk = Color(0xFF141A18);
const Color _nowHeroShade = Color(0xFF090D0C);
const Color _nowHeroLightShade = Color(0xFF0A100D);
const Color _onArtworkBadgeFill = Color(0x8C090D0C);
// polarity-stable：压在封面影像上的发丝描边，对比由图片本身提供。
const Color _onArtworkHairline = Color(0x29FFFFFF);
// polarity-stable：压在封面影像上的徽标字与图标，对比由图片本身提供。
const Color _onArtworkIcon = Color(0xCCFFFFFF);

/// 对齐原型 `music.css:20` `saturate(1.3)` 的 Rec.709 色彩饱和度矩阵。
const List<double> _nowHeroSaturateMatrix = <double>[
  1.23622,
  -0.21456,
  -0.02166,
  0,
  0,
  -0.06378,
  1.08544,
  -0.02166,
  0,
  0,
  -0.06378,
  -0.21456,
  1.27834,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
];

/// 样例内容组件族（Extension index.css 逐值移植）：海报轨/专辑卡/
/// 编号行/照片马赛克/NOW PLAYING 卡。供托管模块页（音乐/照片/影视）
/// 的 hosted 内容面统一使用；桌面与非托管路径不经过本族。
///
/// 放置在 core 层的另一原因：字号棘轮只扫描 lib/features，样例的
/// 12/9/15px 微字号在此按原值落位，与样例像素对齐。

/// 样例 `.mx-rail`：横向滚动、gap 12、右出血 20、藏滚动条。
///
/// [height] 缺省沿用海报轨的 243；专辑/宽幅轨必须按自身内容高度传入，
/// 否则轨道下方会挂一截空白（样例的轨道是内容自撑，没有固定高度）。
class SampleRail extends StatelessWidget {
  const SampleRail({required this.children, this.height, super.key});

  final List<Widget> children;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final isTablet = MediaQuery.sizeOf(context).shortestSide >= 700;
    final resolvedHeight = height ?? (isTablet ? 302.0 : 243.0);
    return SizedBox(
      height: resolvedHeight,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(right: 20),
        itemCount: children.length,
        separatorBuilder: (_, _) => SizedBox(width: isTablet ? 16 : 12),
        itemBuilder: (_, index) => children[index],
      ),
    );
  }
}

/// 样例 .poster：136×187 圆角 17 海报卡 + 40% 起渐变 + 可选播放圆钮
/// （35px 白 90%）与 3px 进度条 + 标题 12 / 副题 9；徽标槽给剧集用。
class SamplePosterCard extends StatelessWidget {
  const SamplePosterCard({
    required this.imageUrl,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.onPlay,
    this.progress,
    this.badge,
    this.topRightAction,
    super.key,
  });

  final String? imageUrl;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final VoidCallback? onPlay;

  /// 0-1 续播进度；null 不渲染进度条。
  final double? progress;

  /// 左上角徽标（样例 series-badge：玻璃胶囊 mono 7px）。
  final Widget? badge;

  /// 右上角快捷动作钮（对齐原型 tablet.css:76 `.mx-row-more` 40px 磨砂圆钮）。
  final Widget? topRightAction;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final isLight = env.brightness == Brightness.light;
    final isTablet = MediaQuery.sizeOf(context).shortestSide >= 700;
    final posterRadius = isTablet ? 20.0 : 16.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final hasFiniteWidth =
            constraints.hasBoundedWidth && constraints.maxWidth.isFinite;
        final cardWidth =
            hasFiniteWidth ? constraints.maxWidth : (isTablet ? 164.0 : 128.0);
        // 若父容器限定了高度（如固定高横向轨道），优先保证 2:3 封面不超出剩余空间，杜绝 RenderFlex 溢出。
        final hasFiniteHeight =
            constraints.hasBoundedHeight && constraints.maxHeight.isFinite;
        final textScale = MediaQuery.textScalerOf(context).scale(1.0);
        final captionReserve =
            (46.0 * textScale.clamp(1.0, 1.6)).ceilToDouble();
        final naturalPosterHeight = cardWidth * 1.5;
        final posterHeight =
            hasFiniteHeight
                ? naturalPosterHeight.clamp(
                  80.0,
                  (constraints.maxHeight - captionReserve).clamp(
                    80.0,
                    double.infinity,
                  ),
                )
                : naturalPosterHeight;
        return InkWell(
          onTap: onTap,
          child: SizedBox(
            width: cardWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: cardWidth,
                  height: posterHeight,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(posterRadius),
                      boxShadow:
                          isLight
                              ? [
                                BoxShadow(
                                  color: env.cardGlow,
                                  blurRadius: 16,
                                  spreadRadius: -10,
                                  offset: const Offset(0, 6),
                                ),
                                BoxShadow(
                                  color: env.line07,
                                  blurRadius: 2,
                                  offset: const Offset(0, 1),
                                ),
                              ]
                              : null,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(posterRadius),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (imageUrl != null && imageUrl!.isNotEmpty)
                            _SampleNetworkImage(url: imageUrl!)
                          else
                            const ColoredBox(color: _mediaPlaceholder),
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Colors.transparent, _mediaFadeEnd],
                                stops: [0.4, 1],
                              ),
                            ),
                          ),
                          if (badge != null)
                            Positioned(left: 8, top: 8, child: badge!),
                          if (topRightAction != null)
                            Positioned(
                              right: 8,
                              top: 8,
                              child: topRightAction!,
                            ),
                          if (onPlay != null)
                            Positioned(
                              left: 9,
                              bottom: 11,
                              child: _SamplePlayCircle(onTap: onPlay!),
                            ),
                          if (progress != null)
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: _SampleProgress(value: progress!),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 9),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: BackdropVisualScope.of(context).floatingInk(env),
                    shadows: BackdropVisualScope.of(
                      context,
                    ).floatingShadows(env),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.labelFloor,
                    color: BackdropVisualScope.of(
                      context,
                    ).floatingMutedInk(env),
                    shadows: BackdropVisualScope.of(
                      context,
                    ).floatingShadows(env),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 样例 `.mx-play`：白 92% 圆钮 + 深色实心播放三角。
///
/// 媒体库与首页所有封面的播放角标统一走这一枚：海报 30、宽幅续看 32，
/// 图标一律实心填充（样例写的是 `fill`，描边三角在 30px 上读不出方向）。
class _SamplePlayCircle extends StatelessWidget {
  const _SamplePlayCircle({
    required this.onTap,
    this.size = 30,
    this.iconSize = 14,
  });

  final VoidCallback onTap;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final label = AppLocalizations.of(context).corePlay;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: size,
            height: size,
            decoration: const BoxDecoration(
              color: _playButtonFill,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.only(left: 1.5),
                child: OmniIcon(
                  icon: OmniIcons.play,
                  size: iconSize,
                  color: _playButtonInk,
                  filled: true,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 样例 .poster i / .mx-bar：3px 进度条（发丝底 + 强调色填充）。
class _SampleProgress extends StatelessWidget {
  const _SampleProgress({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 3,
      color: context.env.line15,
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: value.clamp(0.0, 1.0),
        child: Container(color: context.env.accent),
      ),
    );
  }
}

/// 样例 .album：145×145 圆角 17（阴影 0 12 25 黑 22%）+ 首卡酸绿播放
/// 覆盖钮（38px 圆）+ 标题 12 / 副题 9。
class SampleAlbumCard extends StatelessWidget {
  const SampleAlbumCard({
    required this.imageUrl,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.onPlay,
    this.showPlayOverlay = false,
    this.imageBuilder,
    this.titleFontSize = 13,
    this.artToTitleGap = 9,
    this.size = 132,
    super.key,
  });

  final String? imageUrl;
  final double size;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final VoidCallback? onPlay;
  final bool showPlayOverlay;

  /// 标题字号：样例 `.mu-album strong` 为 13px，`.lb-album strong` 为 12px。
  final double titleFontSize;

  /// 封面与标题的间距：`.mu-album` 为 9px，`.lb-album` 为 8px。
  final double artToTitleGap;

  /// 鉴权封面构造器：站内音乐封面要带 Bearer 才能取到，缺省走通用网络图。
  final Widget Function(String url)? imageBuilder;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        width: size,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: size,
              child: Stack(
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: SizedBox(
                        width: size,
                        height: size,
                        child: _SampleCoverBody(
                          imageUrl: imageUrl,
                          imageBuilder: imageBuilder,
                        ),
                      ),
                    ),
                  ),
                  // 样例 `.mx-scrim`：封面整幅压一层底部渐深，角标与文字才读得出来。
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          gradient: const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Color(0x0F000000),
                              Color(0x00000000),
                              Color(0x8C000000),
                            ],
                            stops: [0, 0.38, 1],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (showPlayOverlay && onPlay != null)
                    Positioned(
                      left: 9,
                      bottom: 11,
                      child: _SamplePlayCircle(onTap: onPlay!),
                    ),
                ],
              ),
            ),
            SizedBox(height: artToTitleGap),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: titleFontSize,
                fontWeight: FontWeight.w600,
                color: BackdropVisualScope.of(context).floatingInk(context.env),
                shadows: BackdropVisualScope.of(
                  context,
                ).floatingShadows(context.env),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppTypography.labelSmall,
                color: BackdropVisualScope.of(
                  context,
                ).floatingMutedInk(context.env),
                shadows: BackdropVisualScope.of(
                  context,
                ).floatingShadows(context.env),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 样例 .reader-list 发丝线行：可选 mono 编号（9px 白 35%）+ 衬线标题
/// 15px + 副题 9px + 尾部动作槽；行高压 64、底部 1px 白 7% 线。
class SampleSerifRow extends StatelessWidget {
  const SampleSerifRow({
    required this.title,
    required this.subtitle,
    this.number,
    this.imageUrl,
    this.trailing,
    this.onTap,
    super.key,
  });

  final String title;
  final String subtitle;
  final String? number;
  final String? imageUrl;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: context.env.line07)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              if (imageUrl != null && imageUrl!.isNotEmpty) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(11),
                  child: SizedBox(
                    width: 46,
                    height: 46,
                    child: _SampleNetworkImage(url: imageUrl!),
                  ),
                ),
                const SizedBox(width: 12),
              ] else if (number != null) ...[
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 22),
                  child: Text(
                    number!,
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      fontSize: AppTypography.labelFloor,
                      fontWeight: FontWeight.w700,
                      color: context.env.ink40,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppTypography.serifFamily,
                        fontFamilyFallback: AppTypography.serifFamilyFallback,
                        fontSize: 15,
                        color: context.env.ink,
                      ),
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppTypography.labelFloor,
                          color: context.env.inkMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 10), trailing!],
            ],
          ),
        ),
      ),
    );
  }
}

/// 样例 .album-grid：三列方形照片网格（r16 整体裁切、5px 缝），月份
/// 分组的时间线/全部图片视图使用。
class SamplePhotoGrid extends StatelessWidget {
  const SamplePhotoGrid({required this.tiles, super.key});

  final List<SamplePhotoTile> tiles;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 5,
          crossAxisSpacing: 5,
        ),
        itemCount: tiles.length,
        itemBuilder: (context, index) {
          final tile = tiles[index];
          return InkWell(
            onTap:
                tile.onTapWithContext == null
                    ? tile.onTap
                    : () => tile.onTapWithContext!(context),
            child: SizedBox.expand(
              child: _SampleCoverBody(imageUrl: tile.imageUrl),
            ),
          );
        },
      ),
    );
  }
}

/// 组件库共用封面占位体：网络图失败/缺图时给深灰占位。
class _SampleCoverBody extends StatelessWidget {
  const _SampleCoverBody({this.imageUrl, this.imageBuilder});

  final String? imageUrl;

  /// 鉴权封面构造器；缺省走通用网络图。
  final Widget Function(String url)? imageBuilder;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    if (url == null || url.isEmpty) {
      return const ColoredBox(color: _mediaPlaceholder);
    }
    final builder = imageBuilder;
    if (builder != null) {
      return builder(url);
    }
    return _SampleNetworkImage(url: url);
  }
}

/// [SamplePhotoGrid] 的瓦片。
class SamplePhotoTile {
  const SamplePhotoTile({
    required this.imageUrl,
    this.onTap,
    this.onTapWithContext,
  });

  final String? imageUrl;
  final VoidCallback? onTap;
  final ValueChanged<BuildContext>? onTapWithContext;
}

/// 样例 .music-hero（NOW PLAYING 卡）：92 高玻璃卡 + 68 封面 + 眉标 +
/// 19px 标题 + 11px 副题 + 细进度线。
class SampleNowPlayingCard extends StatelessWidget {
  const SampleNowPlayingCard({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.progressText,
    this.artworkBuilder,
    this.progress = 0,
    this.isPlaying = false,
    this.onTogglePlay,
    this.onTap,
    super.key,
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final String? imageUrl;
  final String progressText;

  /// 可选鉴权封面构建器：供音乐等需要 Bearer/Dio 缓存管理器的模块传入封面组件。
  final WidgetBuilder? artworkBuilder;
  final double progress;
  final bool isPlaying;
  final VoidCallback? onTogglePlay;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final photo = MobileEnvPalette.dark;
    final isLight = env.brightness == Brightness.light;
    final hasImage =
        artworkBuilder != null || (imageUrl != null && imageUrl!.isNotEmpty);
    Widget buildCover() =>
        artworkBuilder != null
            ? artworkBuilder!(context)
            : _SampleNetworkImage(url: imageUrl!);
    // 对齐原型 `Library.tsx:108-117` + `music.css:19-28,72-73` `.mu-now`：
    // 176dp 高、28dp 圆角、-20dp 溢出模糊饱和封面底 + `.mx-scrim.strong` 四段渐变 +
    // 底部 18dp 锚定 84×84 封面与 26px Serif 标题 + 52×52 实白播放键 + 3dp 通栏进度条。
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color:
                isLight ? env.heroGlow : Colors.black.withValues(alpha: 0.30),
            blurRadius: isLight ? 40 : 44,
            spreadRadius: isLight ? -20 : 0,
            offset: const Offset(0, 20),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Material(
          color: photo.stage,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              // 收紧高度至 132dp 并垂直居中，消除实机截图中深色封面时顶部 40% 大片空白。
              height: 132,
              child: Stack(
                children: [
                  if (hasImage && !LowPerfScope.disablesBlur(context))
                    Positioned(
                      left: -20,
                      right: -20,
                      top: -20,
                      bottom: -20,
                      child: ImageFiltered(
                        imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                        child: ColorFiltered(
                          colorFilter: const ColorFilter.matrix(
                            _nowHeroSaturateMatrix,
                          ),
                          child: buildCover(),
                        ),
                      ),
                    ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          stops:
                              isLight
                                  ? const [0.0, 0.45, 0.78, 1.0]
                                  : const [0.0, 0.42, 0.78, 1.0],
                          colors:
                              isLight
                                  ? [
                                    _nowHeroLightShade.withValues(alpha: 0.80),
                                    _nowHeroLightShade.withValues(alpha: 0.35),
                                    _nowHeroLightShade.withValues(alpha: 0.0),
                                    _nowHeroLightShade.withValues(alpha: 0.0),
                                  ]
                                  : [
                                    _nowHeroShade.withValues(alpha: 0.94),
                                    _nowHeroShade.withValues(alpha: 0.55),
                                    _nowHeroShade.withValues(alpha: 0.08),
                                    _nowHeroShade.withValues(alpha: 0.28),
                                  ],
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Center(
                        child: Row(
                          children: [
                            DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(18),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.40),
                                    blurRadius: 24,
                                    offset: const Offset(0, 10),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(18),
                                child: SizedBox(
                                  width: 84,
                                  height: 84,
                                  child:
                                      hasImage
                                          ? buildCover()
                                          : const ColoredBox(
                                            color: _mediaPlaceholder,
                                          ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    eyebrow.toUpperCase(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: AppTypography.labelMicro,
                                      letterSpacing: 1.4,
                                      fontWeight: FontWeight.w700,
                                      color: photo.accent,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: AppTypography.serifFamily,
                                      fontFamilyFallback:
                                          AppTypography.serifFamilyFallback,
                                      // ignore: font_size_whitelist
                                      fontSize: 26,
                                      fontWeight: FontWeight.w400,
                                      height: 1.05,
                                      color: photo.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: AppTypography.bodySmall,
                                      color: photo.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (onTogglePlay != null) ...[
                              const SizedBox(width: 12),
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: onTogglePlay,
                                child: Container(
                                  width: 52,
                                  height: 52,
                                  decoration: const BoxDecoration(
                                    color: _playButtonFill,
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: OmniIcon(
                                    icon:
                                        isPlaying
                                            ? OmniIcons.pause
                                            : OmniIcons.play,
                                    size: 22,
                                    filled: true,
                                    color: _playButtonInk,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 3,
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: photo.line15),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: progress.clamp(0.0, 1.0),
                          child: DecoratedBox(
                            decoration: BoxDecoration(color: photo.accent),
                          ),
                        ),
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

/// 样例 `.feature-hero`：次级分区页的身份块。54×54 r17 图标舱 + 衬线 24 标题
/// + 9px 说明，压在 115° 渐变、r21、酸绿 16% 描边的面板上（`.feature-hero` 的
/// min-height 104 / padding 14 / margin 2 0 17）。
class SampleFeatureHero extends StatelessWidget {
  const SampleFeatureHero({
    required this.icon,
    required this.title,
    required this.detail,
    this.trailing,
    super.key,
  });

  final OmniIconsData icon;
  final String title;
  final String detail;

  /// 尾部状态位；无真实状态时不占位（样例的 HEALTHY/READY 是写死的演示值）。
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Container(
      constraints: const BoxConstraints(minHeight: 104),
      margin: const EdgeInsets.only(top: 2, bottom: 17),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        // 样例 background: linear-gradient(115deg, start, end)。
        gradient: LinearGradient(
          begin: const Alignment(-0.9, -0.42),
          end: const Alignment(0.9, 0.42),
          colors: [env.featureHeroStart, env.featureHeroEnd],
        ),
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: env.featureHeroLine),
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: env.featureHeroIconBg,
              borderRadius: BorderRadius.circular(17),
            ),
            child: OmniIcon(icon: icon, size: 25, color: env.accentInk),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTypography.serifFamily,
                    fontFamilyFallback: AppTypography.serifFamilyFallback,
                    fontSize: AppTypography.headlineSmall,
                    color: env.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  detail,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.labelNano,
                    color: env.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 13), trailing!],
        ],
      ),
    );
  }
}

/// 样例组件共用网络封面。
///
/// 统一走磁盘缓存并按布局宽度限制解码尺寸：样例组件铺满照片网格与横滑轨，
/// 直接 `Image.network` 全尺寸解码原图会造成掉帧；保留完整 URL 作为缓存键，
/// 签名轮换时才会重新加载，同一 URL 的重复构建仍命中缓存。
class _SampleNetworkImage extends StatelessWidget {
  const _SampleNetworkImage({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final logicalWidth =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 240.0;
        return CachedNetworkImage(
          imageUrl: url,
          fit: BoxFit.cover,
          // 布局约束随窗口连续变化：严格跟随会反复换解码键、重复解码，
          // 统一量化到离散档位后同一视觉区间共用已解码位图。
          memCacheWidth: quantizedDecodeWidth(
            logicalWidth: logicalWidth,
            devicePixelRatio: devicePixelRatio,
          ),
          errorWidget: (_, _, _) => const ColoredBox(color: _mediaPlaceholder),
        );
      },
    );
  }
}

/// 样例 .photo-mosaic：1.45fr 1fr 1fr 三列 × 两行 120、gap 5、圆角 19；
/// 首格跨两行特写、第四格跨两列；tiles 恰为 4 张，多余由调用方截断。
class SamplePhotoMosaic extends StatelessWidget {
  const SamplePhotoMosaic({required this.tiles, super.key});

  /// 恰取 4 条：(url, overlay 可选如 +N, onTap)。
  final List<({String? url, Widget? overlay, VoidCallback? onTap})> tiles;

  @override
  Widget build(BuildContext context) {
    final list = tiles.take(4).toList();
    Widget tile(int index, {double? width, double? height}) {
      final data = list.length > index ? list[index] : null;
      return InkWell(
        onTap: data?.onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (data?.url != null && data!.url!.isNotEmpty)
              _SampleNetworkImage(url: data.url!)
            else
              const ColoredBox(color: _mediaPlaceholder),
            if (data?.overlay != null) Positioned.fill(child: data!.overlay!),
          ],
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(19),
      child: LayoutBuilder(
        builder: (context, constraints) {
          const gap = 5.0;
          const rowHeight = 120.0;
          // 1.45fr : 2fr 用 flex 表达并交给布局引擎分配：手算宽度在
          // 浮点累加下会溢出数像素（Row overflowed 5px 的根因）。
          return SizedBox(
            height: rowHeight * 2 + gap,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 145,
                  child: SizedBox(height: rowHeight * 2 + gap, child: tile(0)),
                ),
                const SizedBox(width: gap),
                Expanded(
                  flex: 200,
                  child: Column(
                    children: [
                      SizedBox(
                        height: rowHeight,
                        child: Row(
                          children: [
                            Expanded(child: tile(1)),
                            const SizedBox(width: gap),
                            Expanded(child: tile(2)),
                          ],
                        ),
                      ),
                      const SizedBox(height: gap),
                      SizedBox(height: rowHeight, child: tile(3)),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// 样例 .series-badge：左上角深半透胶囊 mono 徽标（7px 语义档·字距 1），
/// 位于滚动网格每张海报上，避免嵌入 BackdropFilter 引发逐卡片 GPU 模糊回读。
class SampleSeriesBadge extends StatelessWidget {
  const SampleSeriesBadge({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: _onArtworkBadgeFill,
        borderRadius: BorderRadius.circular(7),
        // polarity-stable：压在影像上，对比由图片本身提供，两极性同值
        border: Border.all(color: _onArtworkHairline),
      ),
      child: Text(
        label.toUpperCase(),
        style: const TextStyle(
          fontSize: AppTypography.labelFloor,
          letterSpacing: 0.8,
          fontWeight: FontWeight.w700,
          // polarity-stable：压在影像上，对比由图片本身提供，两极性同值
          color: _onArtworkIcon,
        ),
      ),
    );
  }
}
