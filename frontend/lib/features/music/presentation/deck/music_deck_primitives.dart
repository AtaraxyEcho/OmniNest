import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/feature/music_colors.dart';
import 'package:omninest/core/utils/image_decode_width.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/features/music/application/music_cover_artwork.dart';
import 'package:omninest/features/music/domain/music_playable_item.dart';
import 'package:omninest/app/theme/feature/music_chrome_colors.dart';

/// Music Deck 局部玻璃表面。
class MusicDeckGlass extends StatelessWidget {
  const MusicDeckGlass({
    required this.child,
    this.padding = EdgeInsets.zero,
    this.opacity = 0.18,
    this.blur = 12,
    this.borderRadius = 8,
    this.fillColor,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double opacity;
  final double blur;
  final double borderRadius;
  final Color? fillColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.musicColors;
    final light = Theme.of(context).brightness == Brightness.light;
    final resolvedFillColor = fillColor ?? colors.surfaceContainer;
    final fillAlpha =
        opacity < resolvedFillColor.a ? opacity : resolvedFillColor.a;
    final requestedOutlineAlpha = light ? 0.68 : 1.0;
    final outlineAlpha =
        requestedOutlineAlpha < colors.outline.a
            ? requestedOutlineAlpha
            : colors.outline.a;
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: MobileEnvBlur(
        sigma: blur,
        child: Material(
          color: resolvedFillColor.withValues(alpha: fillAlpha),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(borderRadius),
            side: BorderSide(
              color: colors.outline.withValues(alpha: outlineAlpha),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// 内联 `data:image/` 封面解码结果缓存：按 URI 复用 provider，数量按插入序
/// 淘汰，避免大列表滚动时反复同步 base64 解码。
final Map<String, MemoryImage> _dataImageProviders = <String, MemoryImage>{};
const int _dataImageProviderLimit = 64;

/// 统一处理本地和在线音乐封面。
class MusicDeckArtwork extends ConsumerWidget {
  const MusicDeckArtwork({
    required this.title,
    this.imageUrl,
    this.icon = Icons.music_note_rounded,
    this.borderRadius = 6,
    this.darkFallback = false,
    super.key,
  });

  final String title;
  final String? imageUrl;
  final IconData icon;
  final double borderRadius;
  final bool darkFallback;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.musicColors;
    return LayoutBuilder(
      builder: (context, constraints) {
        final image = _buildImage(context, constraints, ref);
        return ClipRRect(
          borderRadius: BorderRadius.circular(borderRadius),
          child: ColoredBox(
            color:
                darkFallback
                    ? MobileEnvPalette.dark.surfaceRaised
                    : colors.surfaceContainer,
            child:
                image ??
                _ArtworkFallback(icon: icon, size: 36, forceDark: darkFallback),
          ),
        );
      },
    );
  }

  Widget? _buildImage(
    BuildContext context,
    BoxConstraints constraints,
    WidgetRef ref,
  ) {
    final source = imageUrl?.trim();
    if (source == null || source.isEmpty) {
      return null;
    }
    final logicalWidth =
        constraints.maxWidth.isFinite ? constraints.maxWidth : 240.0;
    // 解码宽度按 64 向上量化：卡组宽度随窗口尺寸连续变化，逐像素跟随会为同一张
    // 封面产生大量内存解码键与磁盘缩放条目，并反复触发重解码。
    final cacheWidth = quantizedDecodeWidth(
      logicalWidth: logicalWidth,
      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      step: 64,
      min: 128,
      max: 1200,
    );
    if (source.startsWith('data:image/')) {
      final comma = source.indexOf(',');
      if (comma < 0) {
        return null;
      }
      // 内联封面此前每次 build 都重新 base64Decode 整段字符串：列表滚动会
      // 把同步解码反复压在 UI isolate 上。按 URI 复用解码后的 provider，
      // 缩放仍交给 Image 的 cacheWidth（不同尺寸各自解码一次）。
      var provider = _dataImageProviders[source];
      if (provider == null) {
        try {
          provider = MemoryImage(base64Decode(source.substring(comma + 1)));
        } on FormatException {
          return null;
        }
        if (_dataImageProviders.length >= _dataImageProviderLimit) {
          _dataImageProviders.remove(_dataImageProviders.keys.first);
        }
        _dataImageProviders[source] = provider;
      }
      return Image(
        // 缩放按尺寸包一层 ResizeImage：它的相等性按值比较，同一尺寸的
        // provider 仍然稳定，不会因此重新解码。
        image: ResizeImage(provider, width: cacheWidth),
        fit: BoxFit.cover,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
      );
    }
    // 本地封面走稳定鉴权 API 路径时使用专域缓存管理器（dio 拼 baseUrl
    // 并附带鉴权头）；CDN 地址与缓存未注入时保持默认路径。Web 端默认
    // HtmlImage 渲染会绕过 cacheManager 并把相对 URL 按页面 origin 解析，
    // 必须切到 HttpGet 走管理器下载，否则跨源部署下封面全部 404。
    final manager = ref.watch(musicCoverCacheManagerProvider(source));
    // 磁盘缩放宽度保持统一档位（1024），避免 Hero 从 40dp 迷你播放器飞向 360dp 详情封面期间
    // 每帧随约束变化生成不同 maxWidthDiskCache 键、触发重下并闪现空白音符占位；
    // 内存解码仍按 cacheWidth 精确裁剪以控制列表显存占用。
    return CachedNetworkImage(
      imageUrl: source,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      memCacheWidth: cacheWidth,
      maxWidthDiskCache: 1024,
      cacheManager: manager,
      imageRenderMethodForWeb: musicCoverRenderMethodForWeb(manager),
      useOldImageOnUrlChange: true,
      fadeInDuration: const Duration(milliseconds: 160),
      fadeOutDuration: const Duration(milliseconds: 80),
      filterQuality: FilterQuality.medium,
      placeholder:
          (context, url) =>
              _ArtworkFallback(icon: icon, size: 34, forceDark: darkFallback),
      errorWidget:
          (context, url, error) =>
              _ArtworkFallback(icon: icon, size: 34, forceDark: darkFallback),
    );
  }
}

/// 封面占位/加载失败的艺术兜底：对角渐变提亮深色场景，
/// 避免无封面歌单在玻璃叠层下呈现纯黑观感；在暗调 Hero 舞台中通过 `forceDark` 锁死暗色兜底避免浅色发白。
class _ArtworkFallback extends StatelessWidget {
  const _ArtworkFallback({
    required this.icon,
    required this.size,
    this.forceDark = false,
  });

  final IconData icon;
  final double size;
  final bool forceDark;

  @override
  Widget build(BuildContext context) {
    if (forceDark) {
      const dark = MobileEnvPalette.dark;
      return Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  dark.stage,
                  dark.surfaceRaised,
                  Color.lerp(dark.surfaceRaised, dark.accent, 0.22)!,
                ],
              ),
            ),
          ),
          Center(child: Icon(icon, color: dark.inkMuted, size: size)),
        ],
      );
    }
    final colors = context.musicColors;
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                colors.surfaceContainer,
                colors.surfaceContainerHigh,
                Color.lerp(colors.surfaceContainerHigh, colors.primary, 0.18)!,
              ],
            ),
          ),
        ),
        Center(
          child: Icon(
            icon,
            color: colors.onSurface.withValues(alpha: 0.78),
            size: size,
          ),
        ),
      ],
    );
  }
}

/// 音乐来源标签。
class MusicDeckSourceBadge extends StatelessWidget {
  const MusicDeckSourceBadge({
    required this.platform,
    this.overlay = false,
    super.key,
  });

  final MusicPlatform platform;
  final bool overlay;

  /// 常规徽章平台色：中性微底 + 平台色描边与文字的胶囊形态，
  /// 识别由平台色承担，文字不再铺实底色块。
  static Color badgeColor(MusicPlatform platform, bool light) {
    return switch (platform) {
      MusicPlatform.local =>
        light ? MusicChromeColors.rowSubLight : MusicChromeColors.rowSubDark,
      MusicPlatform.netease =>
        light ? MusicChromeColors.redDeep : MusicChromeColors.redMuted,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final light = Theme.of(context).brightness == Brightness.light;
    final colors = context.musicColors;
    final label = musicDeckSourceLabel(l10n, platform);
    final color = badgeColor(platform, light);
    // 覆盖在封面等影像上时沿用近实底表面 + 平台色文字描边。
    if (overlay) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerHigh.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: color.withValues(alpha: 0.46)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: AppTypography.labelSmall,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.onSurface.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: AppTypography.labelSmall,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// 返回音乐来源平台的国际化名称。
String musicDeckSourceLabel(AppLocalizations l10n, MusicPlatform platform) {
  return switch (platform) {
    MusicPlatform.local => l10n.musicDeckSourceLocal,
    MusicPlatform.netease => l10n.musicDeckSourceNetease,
  };
}
