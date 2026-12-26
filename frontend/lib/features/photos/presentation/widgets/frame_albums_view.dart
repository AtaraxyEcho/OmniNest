import 'dart:async' show unawaited;
import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/infinite_scroll.dart';
import 'package:omninest/core/widgets/mobile_action_sheet.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/features/photos/domain/photo_album.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_palette.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_thumb_image.dart';

/// Frame 影集视图：桌面保持衬线网格；移动端托管态渲染原型 `.mph-albums` 1:1 叠层卡。
class FrameAlbumsView extends StatelessWidget {
  const FrameAlbumsView({
    required this.albums,
    required this.onOpenAlbum,
    required this.onDeleteAlbum,
    required this.onCreateAlbum,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.onLoadMore,
    super.key,
  });

  final List<PhotoAlbum> albums;
  final ValueChanged<PhotoAlbum> onOpenAlbum;
  final ValueChanged<PhotoAlbum> onDeleteAlbum;
  final VoidCallback onCreateAlbum;

  /// 滚动加载三件套：hasMore 与加载门闩由 controller 状态承载。
  final bool hasMore;
  final bool isLoadingMore;
  final VoidCallback? onLoadMore;

  @override
  Widget build(BuildContext context) {
    if (MobileShellScope.isHosted(context)) {
      return _buildHostedAlbums(context);
    }
    final l10n = AppLocalizations.of(context);
    final colors = context.frameColors;
    return InfiniteScrollTrigger(
      enabled: hasMore && !isLoadingMore && onLoadMore != null,
      onLoadMore: onLoadMore ?? () {},
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverLayoutBuilder(
            builder: (context, constraints) {
              final padding = _paddingFor(constraints.crossAxisExtent);
              final columns = _columnCountFor(constraints.crossAxisExtent);
              return SliverPadding(
                padding: EdgeInsets.all(padding),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      if (index == 0) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  l10n.photosAlbums,
                                  style: TextStyle(
                                    fontFamily: FramePalette.serifFamily,
                                    fontFamilyFallback:
                                        FramePalette.serifFallback,
                                    color: colors.ink,
                                    fontSize: AppTypography.headlineSmall,
                                  ),
                                ),
                                const Spacer(),
                                _NewAlbumButton(onTap: onCreateAlbum),
                              ],
                            ),
                            const SizedBox(height: 24),
                            if (albums.isEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  l10n.photosNoAlbums,
                                  style: TextStyle(
                                    color: colors.muted,
                                    fontSize: AppTypography.bodyMedium,
                                  ),
                                ),
                              ),
                          ],
                        );
                      }
                      final rowStart = (index - 1) * columns;
                      if (rowStart >= albums.length) {
                        return null;
                      }
                      final rowEnd = (rowStart + columns).clamp(
                        0,
                        albums.length,
                      );
                      final row = albums.sublist(rowStart, rowEnd);
                      // 行内均分宽度对齐原 Wrap 网格的列宽计算。
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 20),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (var i = 0; i < row.length; i++) ...[
                              if (i > 0) const SizedBox(width: 16),
                              Expanded(
                                child: _FrameAlbumCard(
                                  album: row[i],
                                  onOpen: () => onOpenAlbum(row[i]),
                                  onLongPress: () {
                                    HapticFeedback.mediumImpact();
                                    onDeleteAlbum(row[i]);
                                  },
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                    childCount: 1 + ((albums.length + columns - 1) ~/ columns),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  /// 移动端 Living-Glass 相册网格（`.mph-albums`）：1:1 叠层封面 + 末尾虚线新建格。
  Widget _buildHostedAlbums(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return InfiniteScrollTrigger(
      enabled: hasMore && !isLoadingMore && onLoadMore != null,
      onLoadMore: onLoadMore ?? () {},
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width =
              constraints.maxWidth.isFinite ? constraints.maxWidth : 390.0;
          final isTablet = MediaQuery.sizeOf(context).shortestSide >= 700;
          final hPad = isTablet ? TabletV2Tokens.gutterFor(width) : 20.0;
          final crossSpacing = isTablet ? 20.0 : 14.0;
          final mainSpacing = isTablet ? 26.0 : 18.0;
          final columns =
              isTablet
                  ? ((width - hPad * 2) / 210).floor().clamp(3, 6)
                  : (width >= 600 ? 3 : 2);
          final tileWidth = math.max(
            80.0,
            (width - hPad * 2 - (columns - 1) * crossSpacing) / columns,
          );
          final textScaler = MediaQuery.textScalerOf(context);
          final footerHeight =
              14.0 +
              textScaler.scale(
                AppTypography.bodyMedium * 1.35 +
                    AppTypography.labelMicro * 1.35,
              );
          return GridView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 96 + safeBottom),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: crossSpacing,
              mainAxisSpacing: mainSpacing,
              mainAxisExtent: tileWidth + footerHeight,
            ),
            itemCount: albums.length + 1,
            itemBuilder: (context, index) {
              if (index == albums.length) {
                return _HostedNewAlbumTile(
                  label: l10n.photosNewAlbum,
                  onTap: () {
                    OmniHaptic.tap();
                    onCreateAlbum();
                  },
                );
              }
              final album = albums[index];
              return _HostedStackedAlbumCard(
                album: album,
                onOpen: () => onOpenAlbum(album),
                onLongPress: () {
                  OmniHaptic.tap();
                  unawaited(
                    showMobileActionSheet(
                      context,
                      title: album.name,
                      subtitle: l10n.photosAlbumPhotoCountLabel(
                        album.photoCount,
                      ),
                      actions: [
                        MobileActionItem(
                          label:
                              Localizations.localeOf(context).languageCode ==
                                      'zh'
                                  ? '打开相册'
                                  : 'Open album',
                          vector: OmniIcons.image,
                          onTap: () => onOpenAlbum(album),
                        ),
                        MobileActionItem(
                          label: l10n.photosDelete,
                          vector: OmniIcons.trash,
                          destructive: true,
                          onTap: () => onDeleteAlbum(album),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  double _paddingFor(double width) => width > 768 ? 24.0 : 16.0;

  int _columnCountFor(double width) {
    if (width >= 1024) return 4;
    if (width >= 768) return 3;
    return 2;
  }
}

/// 托管态 1:1 叠层相册卡（`.mph-album .stack`）：两层上偏移背卡 + r18 主封面。
class _HostedStackedAlbumCard extends StatelessWidget {
  const _HostedStackedAlbumCard({
    required this.album,
    required this.onOpen,
    required this.onLongPress,
  });

  final PhotoAlbum album;
  final VoidCallback onOpen;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final isLight = env.brightness == Brightness.light;
    return MobilePressable(
      semanticLabel: album.name,
      onTap: onOpen,
      onLongPress: onLongPress,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: Transform.translate(
                    offset: const Offset(0, -6),
                    child: Transform.scale(
                      scale: 0.90,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: env.line10,
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: Transform.translate(
                    offset: const Offset(0, -3),
                    child: Transform.scale(
                      scale: 0.95,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: env.line15,
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color:
                              isLight
                                  ? env.cardGlow
                                  : Colors.black.withValues(alpha: 0.30),
                          blurRadius: 24,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: ColoredBox(
                        color: env.surfaceRaised,
                        child:
                            album.hasCover
                                ? PhotoThumbImage(imageUrl: album.coverUrl!)
                                : Center(
                                  child: OmniIcon(
                                    icon: OmniIcons.image,
                                    size: 28,
                                    color: env.inkFaint,
                                  ),
                                ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Builder(
            builder: (context) {
              final isTablet = ResponsiveBreakpoints.isTabletViewport(
                MediaQuery.sizeOf(context),
              );
              final tb = isTablet ? TabletV2Tokens.of(context) : null;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    album.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tb?.canvasInk ?? env.ink,
                      fontSize: AppTypography.bodyMedium,
                      fontWeight: FontWeight.w600,
                      shadows: tb?.canvasShadows,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.photosAlbumPhotoCountLabel(album.photoCount),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tb?.canvasMuted ?? env.inkMuted,
                      fontSize: AppTypography.labelMicro,
                      shadows: tb?.canvasShadows,
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// 托管相册网格末格虚线新建卡（`.mph-album.new`）。
class _HostedNewAlbumTile extends StatelessWidget {
  const _HostedNewAlbumTile({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    final tb = isTablet ? TabletV2Tokens.of(context) : null;
    final noBlur =
        tb == null || tb.isSolid || LowPerfScope.disablesBlur(context);
    final tileBox = CustomPaint(
      painter: _AlbumDashedBorderPainter(
        color: tb?.line2 ?? env.line25,
        radius: 18,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: tb?.panelColor,
          gradient: tb?.panelGradient,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Center(
          child: OmniIcon(
            icon: OmniIcons.plus,
            size: 24,
            color: tb?.panelInk2 ?? env.inkMuted,
          ),
        ),
      ),
    );
    return MobilePressable(
      semanticLabel: label,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child:
                  noBlur
                      ? tileBox
                      : MobileEnvBlur(
                        sigma: tb.blurSigma,
                        saturation: tb.blurSaturation,
                        child: tileBox,
                      ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: tb?.canvasInk ?? env.ink,
              fontSize: AppTypography.bodyMedium,
              fontWeight: FontWeight.w600,
              shadows: tb?.canvasShadows,
            ),
          ),
        ],
      ),
    );
  }
}

class _AlbumDashedBorderPainter extends CustomPainter {
  const _AlbumDashedBorderPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    final paint =
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5;
    for (final PathMetric metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = math.min(distance + 6.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += 11.0;
      }
    }
  }

  @override
  bool shouldRepaint(_AlbumDashedBorderPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.radius != radius;
  }
}

/// 新建影集按钮：黑底白字圆角 8，加号 15px。
class _NewAlbumButton extends StatelessWidget {
  const _NewAlbumButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.frameColors;
    return Semantics(
      button: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: colors.btnBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add_rounded, size: 15, color: colors.onBtn),
                const SizedBox(width: 8),
                Text(
                  AppLocalizations.of(context).photosNewAlbum,
                  style: TextStyle(
                    color: colors.onBtn,
                    fontSize: AppTypography.bodyLarge,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Frame 相册封面卡：1.4 封面 + 名称 + 计数与创建日期。
class _FrameAlbumCard extends StatefulWidget {
  const _FrameAlbumCard({
    required this.album,
    required this.onOpen,
    required this.onLongPress,
  });

  final PhotoAlbum album;
  final VoidCallback onOpen;
  final VoidCallback onLongPress;

  @override
  State<_FrameAlbumCard> createState() => _FrameAlbumCardState();
}

class _FrameAlbumCardState extends State<_FrameAlbumCard> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final album = widget.album;
    final created = album.createdAt;
    final meta = l10n.photosAlbumPhotoCountLabel(album.photoCount);
    final metaText =
        created == null
            ? meta
            : '$meta · ${DateFormat.yMMMMd(Localizations.localeOf(context).toString()).format(created)}';

    return Semantics(
      button: true,
      label: album.name,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovering = true),
        onExit: (_) => setState(() => _hovering = false),
        child: GestureDetector(
          onTap: widget.onOpen,
          onLongPress: widget.onLongPress,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: AspectRatio(
                  aspectRatio: 1.4,
                  child: Container(
                    color: context.frameColors.card,
                    child: AnimatedScale(
                      scale: _hovering ? 1.05 : 1,
                      duration:
                          MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 300),
                      child:
                          album.hasCover
                              ? PhotoThumbImage(
                                imageUrl: album.coverUrl!,
                                fadeInDuration: const Duration(
                                  milliseconds: 500,
                                ),
                                fadeOutDuration: const Duration(
                                  milliseconds: 1000,
                                ),
                              )
                              : const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                album.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color:
                      _hovering
                          ? context.frameColors.accent
                          : context.frameColors.ink,
                  fontSize: AppTypography.bodyLarge,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                metaText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.frameColors.muted,
                  fontSize: AppTypography.bodySmall,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
