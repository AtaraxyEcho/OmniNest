import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/desktop/widgets/desktop_glass.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';

/// 桌面详情页统一返回栏：采用 36px 高磨砂玻璃胶囊返回钮（而非易隐身的 12px 裸字链接），
/// 无论亮色还是暗色壁纸下均保持高辨识度与舒适点击热区，并支持右侧挂载轻辅助动作。
class DesktopDetailBackBar extends StatelessWidget {
  const DesktopDetailBackBar({
    required this.label,
    required this.onBack,
    this.trailing,
    this.bottomSpacing = 16,
    super.key,
  });

  final String label;
  final VoidCallback onBack;
  final Widget? trailing;
  final double bottomSpacing;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    const pillRadius = BorderRadius.all(Radius.circular(999));

    return Padding(
      padding: EdgeInsets.only(bottom: bottomSpacing),
      child: Row(
        children: [
          DesktopHover(
            cursor: SystemMouseCursors.click,
            builder: (context, hovered) {
              final fill =
                  solidSurface
                      ? (hovered ? skin.raise2 : skin.panelSolid)
                      : skin.isDark
                      ? DesktopPalette.cardBaseDark.withValues(
                        alpha: hovered ? 0.78 : 0.62,
                      )
                      : backdropActive
                      ? Colors.white.withValues(alpha: hovered ? 0.88 : 0.76)
                      : (hovered ? skin.raise2 : skin.panelSolid);
              final border =
                  hovered
                      ? skin.accentWash(0.45)
                      : (skin.isDark
                          ? Colors.white.withValues(alpha: 0.14)
                          : skin.line2);
              final ink =
                  skin.isDark
                      ? DesktopPalette.textDark
                      : DesktopPalette.textLight;
              final pill = AnimatedContainer(
                duration: DesktopMotion.of(context, DesktopMotion.fast),
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: pillRadius,
                  border: Border.all(color: border),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: skin.isDark ? 0.24 : 0.08,
                      ),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(DesktopIcons.left, size: 15, color: ink),
                    const SizedBox(width: 6),
                    Text(label, style: DesktopType.denseStrong(ink)),
                  ],
                ),
              );
              return Semantics(
                button: true,
                label: label,
                child: GestureDetector(
                  onTap: onBack,
                  behavior: HitTestBehavior.opaque,
                  child:
                      backdropActive && !solidSurface
                          ? DesktopGlassSurface(
                            borderRadius: pillRadius,
                            blur: 14,
                            saturation: skin.isDark ? 1.24 : 1.3,
                            child: pill,
                          )
                          : pill,
                ),
              );
            },
          ),
          if (trailing != null) ...[const Spacer(), trailing!],
        ],
      ),
    );
  }
}

/// 桌面虚拟化列表统一磨砂承载容器：利用 `DecoratedSliver` + `SliverMainAxisGroup`
/// 为 `SliverFixedExtentList` / `SliverReorderableList` 提供半透明磨砂背板与内边距，
/// 在不破坏 O(1) Sliver 虚拟化滚动的前提下彻底解决高光/浅色壁纸下曲目表文字隐身问题。
class DesktopDetailSliverPanel extends StatelessWidget {
  const DesktopDetailSliverPanel({
    required this.slivers,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    this.radius = DesktopMetrics.radiusCard,
    super.key,
  });

  final List<Widget> slivers;
  final EdgeInsetsGeometry padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    final borderRadius = BorderRadius.circular(radius);
    final decoration =
        !solidSurface && backdropActive && skin.isDark
            ? BoxDecoration(
              // 深墨高对比锚定：即便右侧贴着纯白/高光壁纸，时长与专辑次级字也能清晰锐利。
              color: DesktopPalette.panelSolidDark.withValues(alpha: 0.80),
              borderRadius: borderRadius,
              border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x4D000000),
                  blurRadius: 28,
                  spreadRadius: -14,
                  offset: Offset(0, 14),
                ),
              ],
            )
            : skin.cardDecorationFor(
              solid: solidSurface,
              backdropActive: backdropActive,
              borderRadius: borderRadius,
            );
    return DesktopSurfaceContext(
      onCardSurface: true,
      child: DecoratedSliver(
        decoration: decoration,
        sliver: SliverPadding(
          padding: padding,
          sliver: SliverMainAxisGroup(slivers: slivers),
        ),
      ),
    );
  }
}

/// 桌面详情页统一内容面板容器：严格跟随 8 态主题与 Glass/Solid 材质，
/// 永远铺满父级可用宽度并包裹 `DesktopSurfaceContext(onCardSurface: true)`，
/// 消除详情页内各标签页出现的生硬不透明白块或宽度塌缩。
class DesktopDetailPanel extends StatelessWidget {
  const DesktopDetailPanel({
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.radius = DesktopMetrics.radiusCard,
    this.blur = 20,
    this.enableBlur = true,
    this.clipBehavior = Clip.antiAlias,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double blur;

  /// 小面积密集卡片（如音乐最近听过 6 格）可关闭独立 BackdropFilter，避免单帧多 Pass 模糊。
  final bool enableBlur;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final disablesBlur = LowPerfScope.disablesBlur(context);
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    final borderRadius = BorderRadius.circular(radius);
    final decoration =
        !disablesBlur && backdropActive && skin.isDark
            ? BoxDecoration(
              color: DesktopPalette.panelSolidDark.withValues(alpha: 0.78),
              borderRadius: borderRadius,
              border: Border.all(color: Colors.white.withValues(alpha: 0.11)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x45000000),
                  blurRadius: 26,
                  spreadRadius: -14,
                  offset: Offset(0, 12),
                ),
              ],
            )
            : skin.cardDecorationFor(
              solid: disablesBlur,
              backdropActive: backdropActive,
              borderRadius: borderRadius,
            );
    final box = SizedBox(
      width: double.infinity,
      child: DesktopSurfaceContext(
        onCardSurface: true,
        child: Container(
          padding: padding,
          clipBehavior: clipBehavior,
          decoration: decoration,
          child: child,
        ),
      ),
    );
    if (enableBlur && backdropActive && !disablesBlur) {
      return DesktopGlassSurface(
        borderRadius: borderRadius,
        blur: blur,
        // 单 Pass blur，避免叠加 ColorFilter.matrix 的第二层离屏合成。
        saturation: 1.0,
        child: box,
      );
    }
    return box;
  }
}

/// 桌面详情页统一编辑感英雄卡底座：带柔和封面氛围晕染、深墨高对比渐层与 24px 圆角，
/// 彻底避免亮色壁纸下泛灰发雾，并可选在宽屏右侧承载元信息摘要避免右半屏空洞。
class DesktopDetailHeroSurface extends StatelessWidget {
  const DesktopDetailHeroSurface({
    required this.child,
    required this.tintColor,
    this.padding = const EdgeInsets.symmetric(horizontal: 36, vertical: 32),
    this.backdropCoverUrl,
    this.backdropCacheKey,
    this.backdropCoverKind = DesktopCoverKind.music,
    super.key,
  });

  final Widget child;
  final Color tintColor;
  final EdgeInsetsGeometry padding;
  final String? backdropCoverUrl;
  final String? backdropCacheKey;
  final DesktopCoverKind backdropCoverKind;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final disablesBlur = LowPerfScope.disablesBlur(context);
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    final useGlassHero = backdropActive && !disablesBlur;
    final heroRadius = BorderRadius.circular(DesktopMetrics.radiusHero);
    final solidStart =
        Color.lerp(skin.panelSolid, tintColor, skin.isDark ? 0.24 : 0.20)!;
    final coverUrl = backdropCoverUrl?.trim();
    final hasBackdropCover = coverUrl != null && coverUrl.isNotEmpty;

    final surface = SizedBox(
      width: double.infinity,
      child: DesktopSurfaceContext(
        onCardSurface: true,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color:
                useGlassHero
                    ? (skin.isDark
                        ? DesktopPalette.panelSolidDark.withValues(alpha: 0.78)
                        : Colors.white.withValues(alpha: 0.82))
                    : skin.panelSolid,
            borderRadius: heroRadius,
            boxShadow:
                useGlassHero
                    ? const [
                      BoxShadow(
                        color: Color(0x52000000),
                        blurRadius: 34,
                        spreadRadius: -14,
                        offset: Offset(0, 16),
                      ),
                    ]
                    : skin.shadow,
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: heroRadius,
            border: Border.all(
              color:
                  useGlassHero
                      ? (skin.isDark
                          ? Colors.white.withValues(alpha: 0.14)
                          : Colors.white.withValues(alpha: 0.62))
                      : skin.line2,
            ),
          ),
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              if (hasBackdropCover && !disablesBlur)
                Positioned.fill(
                  child: IgnorePointer(
                    child: RepaintBoundary(
                      child: Opacity(
                        opacity: skin.isDark ? 0.30 : 0.16,
                        alwaysIncludeSemantics: true,
                        child: ImageFiltered(
                          imageFilter: desktopGlassFilter(blur: 14),
                          child: Transform.scale(
                            scale: 1.08,
                            child: DesktopCover(
                              url: coverUrl,
                              kind: backdropCoverKind,
                              cacheKey:
                                  backdropCacheKey ??
                                  'desktop-detail-hero-bg-$coverUrl',
                              cacheWidth: 96,
                              cacheHeight: 96,
                              fallback: const SizedBox.shrink(),
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors:
                            useGlassHero
                                ? (skin.isDark
                                    ? [
                                      Color.lerp(
                                        DesktopPalette.panelSolidDark,
                                        tintColor,
                                        0.26,
                                      )!.withValues(alpha: 0.82),
                                      DesktopPalette.panelSolidDark.withValues(
                                        alpha: 0.72,
                                      ),
                                      DesktopPalette.panelSolidDark.withValues(
                                        alpha: 0.86,
                                      ),
                                    ]
                                    : [
                                      Color.lerp(
                                        Colors.white,
                                        tintColor,
                                        0.16,
                                      )!.withValues(alpha: 0.86),
                                      Colors.white.withValues(alpha: 0.78),
                                    ])
                                : [solidStart, skin.panelSolid],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(padding: padding, child: child),
            ],
          ),
        ),
      ),
    );
    // 当英雄卡已有模糊封面氛围底与高不透明度渐变蒙层时，避免再叠加外层全卡 BackdropFilter 双重模糊。
    if (useGlassHero && !hasBackdropCover) {
      return DesktopGlassSurface(
        borderRadius: heroRadius,
        blur: 18,
        saturation: 1.0,
        child: surface,
      );
    }
    return surface;
  }
}

/// 统一元数据条单个指标格子数据模型。
@immutable
class DesktopDetailMetaCell {
  const DesktopDetailMetaCell({
    required this.eyebrow,
    required this.value,
    this.subtext = '',
    this.onTap,
  });

  final String eyebrow;
  final String value;
  final String subtext;
  final VoidCallback? onTap;
}

/// 桌面详情页统一指标条：宽屏用 `IntrinsicHeight` 保证竖向发丝分隔线贯通全高，
/// 窄屏用平衡分列避免出现孤立缺角，全面适配 Glass / Solid 材质。
class DesktopDetailMetaStrip extends StatelessWidget {
  const DesktopDetailMetaStrip({required this.cells, super.key});

  final List<DesktopDetailMetaCell> cells;

  @override
  Widget build(BuildContext context) {
    if (cells.isEmpty) {
      return const SizedBox.shrink();
    }
    final skin = DesktopSkin.of(context);
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    final radius = BorderRadius.circular(DesktopMetrics.radiusCard);

    final body = DesktopSurfaceContext(
      onCardSurface: true,
      child: Container(
        decoration: skin.cardDecorationFor(
          solid: solidSurface,
          backdropActive: backdropActive,
          borderRadius: radius,
        ),
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 760;
            if (!compact) {
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < cells.length; i++)
                      Expanded(
                        child: _MetaCellTile(
                          cell: cells[i],
                          leftBorder: i > 0,
                          topBorder: false,
                        ),
                      ),
                  ],
                ),
              );
            }
            // 窄容器按两行均衡分列（例如 5 格分为 3 + 2 并各自拉满行宽），杜绝尾部缺口。
            final firstRowCount =
                cells.length <= 2 ? cells.length : (cells.length + 1) ~/ 2;
            final firstRow = cells.sublist(0, firstRowCount);
            final secondRow = cells.sublist(firstRowCount);
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < firstRow.length; i++)
                        Expanded(
                          child: _MetaCellTile(
                            cell: firstRow[i],
                            leftBorder: i > 0,
                            topBorder: false,
                          ),
                        ),
                    ],
                  ),
                ),
                if (secondRow.isNotEmpty)
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < secondRow.length; i++)
                          Expanded(
                            child: _MetaCellTile(
                              cell: secondRow[i],
                              leftBorder: i > 0,
                              topBorder: true,
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
    if (backdropActive && !solidSurface) {
      return DesktopGlassSurface(borderRadius: radius, child: body);
    }
    return body;
  }
}

class _MetaCellTile extends StatelessWidget {
  const _MetaCellTile({
    required this.cell,
    required this.leftBorder,
    required this.topBorder,
  });

  final DesktopDetailMetaCell cell;
  final bool leftBorder;
  final bool topBorder;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    Widget buildInner(bool hovered) {
      return AnimatedContainer(
        duration: DesktopMotion.of(context, DesktopMotion.fast),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          color:
              cell.onTap != null && hovered ? skin.raise : Colors.transparent,
          border: Border(
            left: leftBorder ? BorderSide(color: skin.line) : BorderSide.none,
            top: topBorder ? BorderSide(color: skin.line) : BorderSide.none,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    cell.eyebrow.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DesktopType.eyebrow(skin.text3),
                  ),
                ),
                if (cell.onTap != null)
                  Icon(DesktopIcons.chevron, size: 12, color: skin.accent),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              cell.value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DesktopType.sectionTitle(
                skin.text,
              ).copyWith(letterSpacing: -0.24),
            ),
            if (cell.subtext.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                cell.subtext,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DesktopType.caption(
                  cell.onTap != null ? skin.accent : skin.text3,
                ),
              ),
            ],
          ],
        ),
      );
    }

    if (cell.onTap == null) {
      return buildInner(false);
    }
    return DesktopHover(
      builder:
          (context, hovered) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: cell.onTap,
            child: buildInner(hovered),
          ),
    );
  }
}

/// 桌面详情页统一规格信息表（封装在玻璃/实底面板内，彻底消除裸字在复杂壁纸下对比度飘忽）。
class DesktopDetailSpecCard extends StatelessWidget {
  const DesktopDetailSpecCard({
    required this.title,
    required this.rows,
    this.labelWidth = 104,
    this.footer,
    super.key,
  });

  final String title;
  final List<(String, String)> rows;
  final double labelWidth;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return DesktopDetailPanel(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title.toUpperCase(), style: DesktopType.eyebrow(skin.text3)),
          const SizedBox(height: 12),
          for (var i = 0; i < rows.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                border:
                    i == 0 ? null : Border(top: BorderSide(color: skin.line)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: labelWidth,
                    child: Text(
                      rows[i].$1,
                      style: DesktopType.caption(skin.text3),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      rows[i].$2,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: DesktopType.dense(
                        skin.text,
                      ).copyWith(fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
          if (footer != null) ...[const SizedBox(height: 12), footer!],
        ],
      ),
    );
  }
}
