import 'dart:ui';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/desktop/widgets/desktop_detail_kit.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/animated_switcher_semantics.dart';
import 'package:omninest/features/video/domain/video_editorial_metadata.dart';

/// 影视刊头元信息条目（替代冗余的独立五格 MetaStrip）。
class DesktopCinemaFact {
  const DesktopCinemaFact(this.text, {this.highlight = false, this.onTap});

  final String text;
  final bool highlight;
  final VoidCallback? onTap;
}

/// 演职员肖像卡数据模型（电影与剧集详情共用）。
class DesktopCinemaPerson {
  const DesktopCinemaPerson({
    required this.name,
    required this.role,
    this.imageUrl,
    this.isCrew = false,
  });

  final String name;
  final String role;
  final String? imageUrl;
  final bool isCrew;
}

/// 影院级沉浸剧照顶幕（方案 A）。
///
/// 摒弃带硬边框的盒子感与右下角歪斜海报：
/// - 有横版剧照时，16:9 剧照全宽舒展呈现，左侧柔和渐暗护航排版，底部羽化自然融入画布；
/// - 缺少横版剧照时，以海报柔焦氛围铺底，并在左侧配一张摆正的 2:3 竖海报，杜绝「海报叠海报」违和感。
class DesktopCinemaHero extends StatelessWidget {
  const DesktopCinemaHero({
    required this.title,
    required this.backLabel,
    required this.onBack,
    required this.actions,
    this.backdropUrl,
    this.posterUrl,
    this.badges = const <Widget>[],
    this.tagline,
    this.facts = const <DesktopCinemaFact>[],
    this.progress,
    this.progressLabel,
    super.key,
  });

  final String title;
  final String backLabel;
  final VoidCallback onBack;
  final List<Widget> actions;
  final String? backdropUrl;
  final String? posterUrl;
  final List<Widget> badges;
  final String? tagline;
  final List<DesktopCinemaFact> facts;
  final double? progress;
  final String? progressLabel;

  @override
  Widget build(BuildContext context) {
    final viewport = MediaQuery.sizeOf(context);
    final hasTrueBackdrop =
        backdropUrl != null &&
        backdropUrl!.trim().isNotEmpty &&
        backdropUrl!.trim() != posterUrl?.trim();
    final heroHeight = (viewport.height * 0.50).clamp(380.0, 520.0);
    final leftInset = (viewport.width * 0.032).clamp(24.0, 48.0);
    final bottomInset = (viewport.height * 0.042).clamp(28.0, 46.0);
    final lowPerf = LowPerfScope.disablesBlur(context);

    final effectiveBgUrl =
        hasTrueBackdrop ? backdropUrl!.trim() : posterUrl?.trim();

    return ClipRRect(
      borderRadius: BorderRadius.circular(DesktopMetrics.radiusHero),
      child: SizedBox(
        height: heroHeight,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final showUprightPoster =
                !hasTrueBackdrop &&
                posterUrl != null &&
                posterUrl!.trim().isNotEmpty &&
                constraints.maxWidth >= 700;
            final copyMaxWidth =
                showUprightPoster
                    ? (constraints.maxWidth - 240).clamp(300.0, 680.0)
                    : (constraints.maxWidth * 0.66).clamp(320.0, 720.0);

            Widget backgroundLayer;
            if (effectiveBgUrl != null && effectiveBgUrl.isNotEmpty) {
              backgroundLayer = DesktopImage(
                url: effectiveBgUrl,
                cacheWidth: (viewport.width * 1.5).round().clamp(1280, 2400),
              );
              if (!hasTrueBackdrop && !lowPerf) {
                backgroundLayer = ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                  child: Transform.scale(scale: 1.08, child: backgroundLayer),
                );
              }
            } else {
              backgroundLayer = ColoredBox(
                color: DesktopPalette.stageBlack.withValues(alpha: 0.82),
              );
            }

            // 底部边缘柔和羽化，消除硬切割盒底感，让剧照自然融入下方的动态壁纸或实底画布。
            final featheredBackdrop = ShaderMask(
              shaderCallback:
                  (bounds) => LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white,
                      Colors.white,
                      Colors.white.withValues(alpha: 0.85),
                      Colors.white.withValues(alpha: 0.0),
                    ],
                    stops: const [0.0, 0.72, 0.90, 1.0],
                  ).createShader(bounds),
              blendMode: BlendMode.dstIn,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Positioned.fill(child: backgroundLayer),
                  // 左侧电影感渐变暗幕，保障高对比排字同时右侧保留宽幅剧照通透感。
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerRight,
                          end: Alignment.centerLeft,
                          colors: [
                            DesktopPalette.stageBlack.withValues(alpha: 0.04),
                            DesktopPalette.stageBlack.withValues(alpha: 0.32),
                            DesktopPalette.stageBlack.withValues(alpha: 0.80),
                          ],
                          stops: const [0.0, 0.48, 1.0],
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            DesktopPalette.stageBlack.withValues(alpha: 0.35),
                            DesktopPalette.stageBlack.withValues(alpha: 0.0),
                            DesktopPalette.stageBlack.withValues(alpha: 0.80),
                          ],
                          stops: const [0.0, 0.34, 1.0],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );

            final copyColumn = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (badges.isNotEmpty) ...[
                  Wrap(spacing: 6, runSpacing: 6, children: badges),
                  const SizedBox(height: 12),
                ],
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: DesktopType.displayXl(Colors.white, viewport.width),
                ),
                if ((tagline ?? '').trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    tagline!.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: DesktopType.quote(
                      Colors.white.withValues(alpha: 0.84),
                    ).copyWith(fontSize: DesktopType.sizePanelTitle),
                  ),
                ],
                if (facts.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _CinemaFactsLine(facts: facts),
                ],
                if (progress != null && progress! > 0.02) ...[
                  const SizedBox(height: 14),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 380),
                    child: DesktopProgress(
                      fraction: progress!.clamp(0.0, 1.0),
                      large: true,
                      darkStage: true,
                      label: progressLabel,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: actions,
                ),
              ],
            );

            return Stack(
              fit: StackFit.expand,
              children: [
                Positioned.fill(child: featheredBackdrop),
                Positioned(
                  left: leftInset,
                  top: 20,
                  child: DesktopButton(
                    label: backLabel,
                    icon: DesktopIcons.left,
                    variant: DesktopButtonVariant.glass,
                    onPressed: onBack,
                  ),
                ),
                Positioned(
                  left: leftInset,
                  right: leftInset,
                  bottom: bottomInset,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (showUprightPoster) ...[
                        _UprightPosterCard(url: posterUrl!.trim()),
                        const SizedBox(width: 26),
                      ],
                      Flexible(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: copyMaxWidth),
                          child: copyColumn,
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
  }
}

class _UprightPosterCard extends StatelessWidget {
  const _UprightPosterCard({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
        boxShadow: [
          BoxShadow(
            color: DesktopPalette.stageBlack.withValues(alpha: 0.6),
            blurRadius: 32,
            offset: const Offset(0, 16),
            spreadRadius: -10,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: 152,
          height: 228,
          child: DesktopImage(url: url, cacheWidth: 420),
        ),
      ),
    );
  }
}

class _CinemaFactsLine extends StatelessWidget {
  const _CinemaFactsLine({required this.facts});

  final List<DesktopCinemaFact> facts;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (var i = 0; i < facts.length; i++) {
      final fact = facts[i];
      if (i > 0) {
        children.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              '·',
              style: DesktopType.body(Colors.white.withValues(alpha: 0.45)),
            ),
          ),
        );
      }
      final label = Text(
        fact.text,
        style:
            fact.highlight
                ? DesktopType.bodyStrong(
                  DesktopPalette.warn,
                ).copyWith(fontFeatures: const [FontFeature.tabularFigures()])
                : DesktopType.body(
                  Colors.white.withValues(alpha: 0.88),
                ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
      );
      if (fact.onTap != null) {
        children.add(
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: fact.onTap,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: Colors.white.withValues(alpha: 0.35),
                    ),
                  ),
                ),
                child: label,
              ),
            ),
          ),
        );
      } else {
        children.add(label);
      }
    }
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: 4,
      children: children,
    );
  }
}

/// 支持桌面鼠标点击长按拖拽 + 悬停左右翻页箭头的横向滚动容器。
///
/// Flutter Windows 桌面端默认不启用鼠标拖拽滚动，通过自定义 `ScrollBehavior`
/// 放开 `PointerDeviceKind.mouse` 并配合抓手光标与边缘翻页钮，让分集轨、演职员轨
/// 既能按住左键丝滑拖拽，也能点击单步平滑翻页。
class DesktopDraggableHorizontalScroll extends StatefulWidget {
  const DesktopDraggableHorizontalScroll({
    required this.child,
    this.scrollStep = 360,
    this.padding = EdgeInsets.zero,
    this.arrowTopOffset,
    this.arrowSize = 32,
    super.key,
  });

  final Widget child;
  final double scrollStep;
  final EdgeInsetsGeometry padding;

  /// 当提供时，左右翻页按钮固定在该垂直偏移处（例如精准对齐头像行或剧照缩略图中心），
  /// 避免默认整高居中时遮挡下方人名或集标题。
  final double? arrowTopOffset;
  final double arrowSize;

  @override
  State<DesktopDraggableHorizontalScroll> createState() =>
      _DesktopDraggableHorizontalScrollState();
}

class _DesktopDraggableHorizontalScrollState
    extends State<DesktopDraggableHorizontalScroll> {
  final ScrollController _controller = ScrollController();
  bool _hovered = false;
  bool _dragging = false;
  bool _canScrollLeft = false;
  bool _canScrollRight = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_syncExtent);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncExtent());
  }

  @override
  void didUpdateWidget(covariant DesktopDraggableHorizontalScroll oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncExtent());
  }

  @override
  void dispose() {
    _controller.removeListener(_syncExtent);
    _controller.dispose();
    super.dispose();
  }

  void _syncExtent() {
    if (!mounted || !_controller.hasClients) return;
    final pos = _controller.position;
    final left = pos.pixels > 2;
    final right = pos.pixels < pos.maxScrollExtent - 2;
    if (left != _canScrollLeft || right != _canScrollRight) {
      setState(() {
        _canScrollLeft = left;
        _canScrollRight = right;
      });
    }
  }

  void _nudge(double delta) {
    if (!_controller.hasClients) return;
    final pos = _controller.position;
    final target = (pos.pixels + delta).clamp(0.0, pos.maxScrollExtent);
    _controller.animateTo(
      target,
      duration: DesktopMotion.of(context, DesktopMotion.routeFade),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final showArrows = _hovered && !_dragging;
    return MouseRegion(
      cursor: _dragging ? SystemMouseCursors.grabbing : SystemMouseCursors.grab,
      onEnter: (_) {
        _syncExtent();
        if (!_hovered) setState(() => _hovered = true);
      },
      onExit: (_) {
        if (_hovered) setState(() => _hovered = false);
      },
      child: Listener(
        onPointerDown: (_) {
          if (!_dragging) setState(() => _dragging = true);
        },
        onPointerUp: (_) {
          if (_dragging) setState(() => _dragging = false);
        },
        onPointerCancel: (_) {
          if (_dragging) setState(() => _dragging = false);
        },
        child: NotificationListener<ScrollMetricsNotification>(
          onNotification: (_) {
            _syncExtent();
            return false;
          },
          child: Stack(
            children: [
              ScrollConfiguration(
                behavior: const _MouseDragScrollBehavior(),
                child: SingleChildScrollView(
                  controller: _controller,
                  scrollDirection: Axis.horizontal,
                  padding: widget.padding,
                  physics: const ClampingScrollPhysics(),
                  child: widget.child,
                ),
              ),
              if (_canScrollLeft)
                _buildArrowOverlay(
                  left: 6,
                  show: showArrows,
                  icon: DesktopIcons.left,
                  onTap: () => _nudge(-widget.scrollStep),
                ),
              if (_canScrollRight)
                _buildArrowOverlay(
                  right: 6,
                  show: showArrows,
                  icon: DesktopIcons.chevron,
                  onTap: () => _nudge(widget.scrollStep),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildArrowOverlay({
    double? left,
    double? right,
    required bool show,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    final button = IgnorePointer(
      ignoring: !show,
      child: AnimatedOpacity(
        opacity: show ? 1.0 : 0.0,
        duration: DesktopMotion.of(context, DesktopMotion.fast),
        alwaysIncludeSemantics: true,
        child: _RailScrollArrow(
          icon: icon,
          size: widget.arrowSize,
          onTap: onTap,
        ),
      ),
    );
    if (widget.arrowTopOffset != null) {
      return Positioned(
        left: left,
        right: right,
        top: widget.arrowTopOffset,
        child: button,
      );
    }
    return Positioned(
      left: left,
      right: right,
      top: 0,
      bottom: 0,
      child: Center(child: button),
    );
  }
}

class _MouseDragScrollBehavior extends MaterialScrollBehavior {
  const _MouseDragScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
    PointerDeviceKind.unknown,
  };
}

class _RailScrollArrow extends StatelessWidget {
  const _RailScrollArrow({
    required this.icon,
    required this.onTap,
    this.size = 32,
  });

  final IconData icon;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return DesktopHover(
      cursor: SystemMouseCursors.click,
      builder:
          (context, hovered) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color:
                    hovered
                        ? skin.pop
                        : skin.pop.withValues(alpha: skin.isDark ? 0.88 : 0.94),
                border: Border.all(color: hovered ? skin.accent : skin.line2),
                boxShadow: [
                  BoxShadow(
                    color: DesktopPalette.stageBlack.withValues(alpha: 0.24),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(icon, size: size * 0.52, color: skin.text),
            ),
          ),
    );
  }
}

/// 简介区顶部编辑级副信息行（原名斜体 + 制作公司 · 国家地区 + 完结/上映状态）。
///
/// 与顶部剧照刊头及右侧纯技术规格卡零重复，负责承载作品的「档案与出版背景」。
class DesktopCinemaEditorialMetaLine extends StatelessWidget {
  const DesktopCinemaEditorialMetaLine({
    required this.editorial,
    this.originalTitle,
    super.key,
  });

  final VideoEditorialMeta editorial;
  final String? originalTitle;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final orig = (originalTitle ?? '').trim();
    final segments = editorial.archiveSegments;
    final status = editorial.statusLabel?.trim() ?? '';
    if (orig.isEmpty && segments.isEmpty && status.isEmpty) {
      return const SizedBox.shrink();
    }

    final children = <Widget>[];
    void addDot() {
      if (children.isEmpty) return;
      children.add(
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text('·', style: DesktopType.caption(skin.text3)),
        ),
      );
    }

    if (orig.isNotEmpty) {
      children.add(
        Text(
          orig,
          style: DesktopType.quote(
            skin.text2,
          ).copyWith(fontSize: DesktopType.sizeCaption),
        ),
      );
    }
    for (final segment in segments) {
      addDot();
      children.add(Text(segment, style: DesktopType.caption(skin.text2)));
    }
    if (status.isNotEmpty) {
      addDot();
      final tone = switch (editorial.statusTone) {
        VideoStatusTone.active => skin.accent,
        VideoStatusTone.completed => skin.text2,
        VideoStatusTone.neutral => skin.text3,
      };
      children.add(
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color:
                editorial.statusTone == VideoStatusTone.active
                    ? skin.accentWash(0.14)
                    : skin.raise2,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color:
                  editorial.statusTone == VideoStatusTone.active
                      ? skin.accent.withValues(alpha: 0.36)
                      : skin.line,
            ),
          ),
          child: Text(status, style: DesktopType.nano(tone)),
        ),
      );
    }

    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: 6,
      children: children,
    );
  }
}

/// 观影 / 追更进度横幅（仅在存在真实观看进度或已看完时展示）。
class DesktopCinemaWatchBanner extends StatelessWidget {
  const DesktopCinemaWatchBanner({
    required this.label,
    required this.fraction,
    this.sublabel,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String label;
  final double fraction;
  final String? sublabel;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final clamped = fraction.clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: skin.raise,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: skin.line),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.rowTitle(skin.text),
                      ),
                    ),
                    if ((sublabel ?? '').trim().isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Text(
                        sublabel!.trim(),
                        style: DesktopType.caption(skin.text3),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    height: 4,
                    color: skin.line2,
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: clamped,
                      child: ColoredBox(color: skin.accent),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(width: 14),
            DesktopButton(
              label: actionLabel!,
              icon: DesktopIcons.play,
              variant: DesktopButtonVariant.soft,
              onPressed: onAction,
            ),
          ],
        ],
      ),
    );
  }
}

/// 主创团队按职衔归并网格（用于窄屏折行兜底）。
class DesktopCinemaCrewGrid extends StatelessWidget {
  const DesktopCinemaCrewGrid({required this.groups, super.key});

  final List<VideoCrewRoleGroup> groups;

  @override
  Widget build(BuildContext context) {
    if (groups.isEmpty) return const SizedBox.shrink();
    final skin = DesktopSkin.of(context);
    final preferZh = Localizations.localeOf(
      context,
    ).languageCode.toLowerCase().startsWith('zh');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: skin.raise,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: skin.line),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 540 ? 2 : 1;
          const gap = 14.0;
          final cellWidth =
              (constraints.maxWidth - gap * (columns - 1)) / columns;
          return Wrap(
            spacing: gap,
            runSpacing: 12,
            children: [
              for (final group in groups)
                SizedBox(
                  width: cellWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        group.roleLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.nano(skin.text3),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _formatCrewGroupNames(group, preferZh: preferZh),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.rowTitle(skin.text),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

String _formatCrewGroupNames(
  VideoCrewRoleGroup group, {
  required bool preferZh,
}) {
  final joined = group.names.join(' · ');
  if (group.overflowCount > 0) {
    return preferZh ? '$joined 等' : '$joined +${group.overflowCount}';
  }
  return joined;
}

/// 影院级横向演职员肖像画廊（替代旧版 38px 参差横条）。
///
/// 同名演职员自动合并身份标签，默认优先展示有真实肖像照的成员；
/// 支持鼠标按住横向拖拽与边缘翻页。
class DesktopCinemaCastRail extends StatelessWidget {
  const DesktopCinemaCastRail({
    required this.people,
    this.sortPortraitsFirst = true,
    super.key,
  });

  final List<DesktopCinemaPerson> people;
  final bool sortPortraitsFirst;

  static List<DesktopCinemaPerson> mergeDuplicates(
    List<DesktopCinemaPerson> source,
  ) {
    final merged = <DesktopCinemaPerson>[];
    final indexByName = <String, int>{};
    for (final person in source) {
      final key = person.name.trim().toLowerCase();
      if (key.isEmpty) continue;
      final existingIndex = indexByName[key];
      if (existingIndex == null) {
        indexByName[key] = merged.length;
        merged.add(person);
      } else {
        final prev = merged[existingIndex];
        final prevRoles = prev.role.split(' · ');
        final nextRole = person.role.trim();
        final combinedRole =
            (nextRole.isEmpty || prevRoles.contains(nextRole))
                ? prev.role
                : '${prev.role} · $nextRole';
        merged[existingIndex] = DesktopCinemaPerson(
          name: prev.name,
          role: combinedRole,
          imageUrl:
              (prev.imageUrl != null && prev.imageUrl!.trim().isNotEmpty)
                  ? prev.imageUrl
                  : person.imageUrl,
          isCrew: prev.isCrew || person.isCrew,
        );
      }
    }
    return merged;
  }

  @override
  Widget build(BuildContext context) {
    final deduped = mergeDuplicates(people);
    final ordered =
        sortPortraitsFirst
            ? sortCastWithPortraitsFirst(deduped, (person) => person.imageUrl)
            : deduped;
    // 预留顶部 10px 与两侧 6px 缓冲，确保悬停放大 1.05 倍与光晕描边完整呈现不被裁切；
    // 左右翻页钮定位于 10 + 82/2 - 32/2 = 35px，精准对齐头像圆心且不遮挡下方姓名。
    return SizedBox(
      height: 158,
      child: DesktopDraggableHorizontalScroll(
        scrollStep: 320,
        padding: const EdgeInsets.fromLTRB(6, 10, 6, 4),
        arrowTopOffset: 35,
        arrowSize: 32,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < ordered.length; i++) ...[
              if (i > 0) const SizedBox(width: 14),
              _PortraitPersonCard(person: ordered[i]),
            ],
          ],
        ),
      ),
    );
  }
}

class _PortraitPersonCard extends StatelessWidget {
  const _PortraitPersonCard({required this.person});

  final DesktopCinemaPerson person;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return DesktopHover(
      builder:
          (context, hovered) => SizedBox(
            width: 102,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedScale(
                  scale: hovered ? 1.05 : 1.0,
                  duration: DesktopMotion.of(context, DesktopMotion.fast),
                  curve: DesktopMotion.ease,
                  child: AnimatedContainer(
                    duration: DesktopMotion.of(context, DesktopMotion.fast),
                    width: 82,
                    height: 82,
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color:
                            hovered
                                ? skin.accent.withValues(alpha: 0.85)
                                : skin.line2,
                        width: hovered ? 1.6 : 1.2,
                      ),
                      boxShadow:
                          hovered
                              ? [
                                BoxShadow(
                                  color: skin.accent.withValues(alpha: 0.22),
                                  blurRadius: 12,
                                  spreadRadius: 1,
                                ),
                              ]
                              : const [],
                    ),
                    child: ClipOval(
                      child: DesktopCover(
                        url: person.imageUrl,
                        cacheKey:
                            'desktop-cast-${person.name}-${person.imageUrl ?? ''}',
                        cacheWidth: 180,
                        cacheHeight: 180,
                        fallback: Container(
                          alignment: Alignment.center,
                          color:
                              person.isCrew
                                  ? skin.raise2
                                  : skin.accentWash(0.16),
                          child: Text(
                            _personInitials(person.name),
                            style: DesktopType.panelTitle(
                              person.isCrew ? skin.text2 : skin.accent,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  person.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: DesktopType.rowTitle(skin.text),
                ),
                const SizedBox(height: 2),
                Text(
                  person.role,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: DesktopType.caption(
                    person.isCrew ? skin.accent : skin.text3,
                  ),
                ),
              ],
            ),
          ),
    );
  }
}

String _personInitials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty);
  final initials = parts.take(2).map((part) => part.characters.first).join();
  return initials.isEmpty ? '·' : initials.toUpperCase();
}

/// 简介主卡右侧紧凑主创侧栏（按职衔归并，杜绝多人同职时的重复标签刷屏）。
///
/// 仅在存在核心主创时渲染于简介卡内部右侧，与剧情正文自然平齐。
class DesktopCinemaCrewSidebar extends StatelessWidget {
  const DesktopCinemaCrewSidebar({
    required this.title,
    required this.groups,
    super.key,
  });

  final String title;
  final List<VideoCrewRoleGroup> groups;

  @override
  Widget build(BuildContext context) {
    if (groups.isEmpty) return const SizedBox.shrink();
    final skin = DesktopSkin.of(context);
    final preferZh = Localizations.localeOf(
      context,
    ).languageCode.toLowerCase().startsWith('zh');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title.toUpperCase(), style: DesktopType.eyebrow(skin.text3)),
        const SizedBox(height: 12),
        for (var i = 0; i < groups.length; i++) ...[
          if (i > 0) const SizedBox(height: 11),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              SizedBox(
                width: 60,
                child: Text(
                  groups[i].roleLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DesktopType.caption(skin.text3),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _formatCrewGroupNames(groups[i], preferZh: preferZh),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DesktopType.rowTitle(skin.text),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// 剧照 / 场景预览条目模型。
class DesktopCinemaGalleryItem {
  const DesktopCinemaGalleryItem({required this.url, this.timestampLabel});

  final String url;
  final String? timestampLabel;
}

/// 全宽 16:9 剧照与场景预览横向画廊（支持点击放大灯箱浏览与鼠标拖拽滚动）。
class DesktopCinemaGalleryRail extends StatelessWidget {
  const DesktopCinemaGalleryRail({required this.items, super.key});

  final List<DesktopCinemaGalleryItem> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 146,
      child: DesktopDraggableHorizontalScroll(
        scrollStep: 520,
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
        arrowTopOffset: 56,
        arrowSize: 34,
        child: Row(
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(width: 14),
              _GalleryStillCard(
                item: items[i],
                onTap: () => _openLightbox(context, i),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _openLightbox(BuildContext context, int initialIndex) {
    showDesktopDialog<void>(
      context,
      builder:
          (dialogContext) => SizedBox.expand(
            child: Material(
              type: MaterialType.transparency,
              child: _GalleryLightbox(
                items: items,
                initialIndex: initialIndex,
                onClose: () => closeDesktopModal(dialogContext),
              ),
            ),
          ),
    );
  }
}

class _GalleryStillCard extends StatelessWidget {
  const _GalleryStillCard({required this.item, required this.onTap});

  final DesktopCinemaGalleryItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return DesktopHover(
      cursor: SystemMouseCursors.click,
      builder:
          (context, hovered) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              width: 248,
              height: 140,
              decoration: BoxDecoration(
                color: skin.raise,
                borderRadius: BorderRadius.circular(12),
              ),
              // 边框置于 foregroundDecoration，避免铺满全卡的剧照像素把悬停描边盖住。
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color:
                      hovered ? skin.accent.withValues(alpha: 0.85) : skin.line,
                  width: hovered ? 1.5 : 1.0,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Positioned.fill(
                    child: AnimatedScale(
                      scale: hovered ? 1.04 : 1.0,
                      duration: DesktopMotion.of(
                        context,
                        DesktopMotion.cardSlide,
                      ),
                      curve: DesktopMotion.ease,
                      child: DesktopCover(
                        url: item.url,
                        fallbackIcon: DesktopIcons.film,
                        cacheKey: 'desktop-cinema-still:${item.url}',
                        cacheWidth: 640,
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: IgnorePointer(
                      child: AnimatedOpacity(
                        opacity: hovered ? 1.0 : 0.0,
                        duration: DesktopMotion.of(context, DesktopMotion.fast),
                        alwaysIncludeSemantics: true,
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: DesktopPalette.stageBlack.withValues(
                              alpha: 0.62,
                            ),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: const Icon(
                            DesktopIcons.expand,
                            size: 14,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if ((item.timestampLabel ?? '').isNotEmpty)
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: DesktopPalette.stageBlack.withValues(
                            alpha: 0.68,
                          ),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          item.timestampLabel!,
                          style: DesktopType.nano(Colors.white),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
    );
  }
}

/// 沉浸式全窗影院剧照查看器（对齐照片查看器质感：无厚重实色弹窗壳、
/// 悬浮极简顶栏、居中影院画幅、左右边缘透明切换钮与底部缩略胶片条）。
class _GalleryLightbox extends StatefulWidget {
  const _GalleryLightbox({
    required this.items,
    required this.initialIndex,
    required this.onClose,
  });

  final List<DesktopCinemaGalleryItem> items;
  final int initialIndex;
  final VoidCallback onClose;

  @override
  State<_GalleryLightbox> createState() => _GalleryLightboxState();
}

class _GalleryLightboxState extends State<_GalleryLightbox> {
  late int _index = widget.initialIndex.clamp(0, widget.items.length - 1);

  void _step(int delta) {
    final next = _index + delta;
    if (next < 0 || next >= widget.items.length) return;
    setState(() => _index = next);
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final current = widget.items[_index];
    final hasPrev = _index > 0;
    final hasNext = _index < widget.items.length - 1;
    final showFilmstrip = widget.items.length > 1;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _step(-1),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _step(1),
        const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
      },
      child: Focus(
        autofocus: true,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 深色影院半透明幕布：叠加在已模糊的真实页面上，点击空白区即关闭。
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onClose,
                child: ColoredBox(
                  color: DesktopPalette.stageBlack.withValues(alpha: 0.72),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(28, 22, 28, 22),
                child: Column(
                  children: [
                    // 悬浮极简顶栏：左计数与时间点胶囊，右圆形毛玻璃关闭钮。
                    Row(
                      children: [
                        _LightboxGlassPill(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${_index + 1} / ${widget.items.length}',
                                style: DesktopType.caption(Colors.white),
                              ),
                              if ((current.timestampLabel ?? '')
                                  .isNotEmpty) ...[
                                Container(
                                  width: 3,
                                  height: 3,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.white.withValues(alpha: 0.45),
                                  ),
                                ),
                                Text(
                                  current.timestampLabel!,
                                  style: DesktopType.caption(
                                    Colors.white.withValues(alpha: 0.80),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const Spacer(),
                        _LightboxCircleButton(
                          icon: DesktopIcons.close,
                          size: 38,
                          onTap: widget.onClose,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // 居中影院大画幅舞台：左右边缘放翻页钮，绝不盖住画面主体。
                    Expanded(
                      child: Row(
                        children: [
                          SizedBox(
                            width: 56,
                            child: Center(
                              child:
                                  hasPrev
                                      ? _LightboxCircleButton(
                                        icon: DesktopIcons.left,
                                        size: 44,
                                        onTap: () => _step(-1),
                                      )
                                      : const SizedBox.shrink(),
                            ),
                          ),
                          Expanded(
                            child: Center(
                              child: GestureDetector(
                                onTap: () {},
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 1280,
                                  ),
                                  child: AspectRatio(
                                    aspectRatio: 16 / 9,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: DesktopPalette.stageBlack,
                                        borderRadius: BorderRadius.circular(14),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(
                                              alpha: 0.58,
                                            ),
                                            blurRadius: 52,
                                            spreadRadius: -12,
                                            offset: const Offset(0, 24),
                                          ),
                                        ],
                                      ),
                                      foregroundDecoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: Colors.white.withValues(
                                            alpha: 0.14,
                                          ),
                                        ),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: AnimatedSwitcher(
                                        duration: DesktopMotion.of(
                                          context,
                                          DesktopMotion.fast,
                                        ),
                                        layoutBuilder:
                                            excludeExitingSemanticsStack,
                                        child: SizedBox.expand(
                                          key: ValueKey(current.url),
                                          child: DesktopCover(
                                            url: current.url,
                                            fit: BoxFit.contain,
                                            fallbackIcon: DesktopIcons.film,
                                            iconSize: 44,
                                            cacheKey:
                                                'desktop-cinema-still:${current.url}',
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 56,
                            child: Center(
                              child:
                                  hasNext
                                      ? _LightboxCircleButton(
                                        icon: DesktopIcons.chevron,
                                        size: 44,
                                        onTap: () => _step(1),
                                      )
                                      : const SizedBox.shrink(),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (showFilmstrip) ...[
                      const SizedBox(height: 18),
                      Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: DesktopPalette.stageBlack.withValues(
                              alpha: 0.56,
                            ),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.12),
                            ),
                          ),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (
                                  var i = 0;
                                  i < widget.items.length;
                                  i++
                                ) ...[
                                  if (i > 0) const SizedBox(width: 8),
                                  _LightboxFilmstripThumb(
                                    item: widget.items[i],
                                    selected: i == _index,
                                    accent: skin.accent,
                                    onTap: () => setState(() => _index = i),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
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

class _LightboxGlassPill extends StatelessWidget {
  const _LightboxGlassPill({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: DesktopPalette.stageBlack.withValues(alpha: 0.56),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: child,
    );
  }
}

class _LightboxCircleButton extends StatelessWidget {
  const _LightboxCircleButton({
    required this.icon,
    required this.size,
    required this.onTap,
  });

  final IconData icon;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DesktopHover(
      cursor: SystemMouseCursors.click,
      builder:
          (context, hovered) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: hovered ? 0.20 : 0.10),
                border: Border.all(
                  color: Colors.white.withValues(alpha: hovered ? 0.34 : 0.16),
                ),
              ),
              child: Icon(icon, size: size * 0.48, color: Colors.white),
            ),
          ),
    );
  }
}

class _LightboxFilmstripThumb extends StatelessWidget {
  const _LightboxFilmstripThumb({
    required this.item,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final DesktopCinemaGalleryItem item;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DesktopHover(
      cursor: SystemMouseCursors.click,
      builder:
          (context, hovered) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: AnimatedOpacity(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              opacity: selected ? 1.0 : (hovered ? 0.90 : 0.56),
              alwaysIncludeSemantics: true,
              child: AnimatedContainer(
                duration: DesktopMotion.of(context, DesktopMotion.fast),
                width: 76,
                height: 44,
                decoration: BoxDecoration(
                  color: DesktopPalette.stageBlack,
                  borderRadius: BorderRadius.circular(7),
                ),
                foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color:
                        selected
                            ? accent
                            : Colors.white.withValues(
                              alpha: hovered ? 0.38 : 0.14,
                            ),
                    width: selected ? 1.8 : 1.0,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: DesktopCover(
                  url: item.url,
                  fallbackIcon: DesktopIcons.film,
                  iconSize: 16,
                  cacheKey: 'desktop-cinema-still:${item.url}',
                  cacheWidth: 240,
                ),
              ),
            ),
          ),
    );
  }
}

/// 底部横向「媒体与规格」网格单元模型（Apple TV+ / Infuse 风格信息档案）。
class DesktopCinemaSpecCell {
  const DesktopCinemaSpecCell({
    required this.label,
    required this.value,
    this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback? onTap;
}

/// 全宽横向「媒体与规格」档案面板（替代旧版细长右侧边栏）。
///
/// 顶部展示专业技术徽章，主体按视口宽自动排列为 2~4 列均匀规格单元格，
/// 底部可选附带水平排布的管理动作栏，彻底消除左右栏高度差。
class DesktopCinemaSpecsGrid extends StatelessWidget {
  const DesktopCinemaSpecsGrid({
    required this.title,
    required this.badges,
    required this.cells,
    this.manageLabel,
    this.manageActions,
    super.key,
  });

  final String title;
  final List<Widget> badges;
  final List<DesktopCinemaSpecCell> cells;
  final String? manageLabel;
  final Widget? manageActions;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return DesktopDetailPanel(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(title.toUpperCase(), style: DesktopType.eyebrow(skin.text3)),
              for (final badge in badges) badge,
            ],
          ),
          if (cells.isNotEmpty) ...[
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns =
                    constraints.maxWidth >= 860
                        ? 4
                        : constraints.maxWidth >= 560
                        ? 3
                        : 2;
                const gap = 12.0;
                final cellWidth =
                    (constraints.maxWidth - gap * (columns - 1)) / columns;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final cell in cells)
                      SizedBox(
                        width: cellWidth,
                        child: _SpecGridTile(cell: cell),
                      ),
                  ],
                );
              },
            ),
          ],
          if (manageActions != null) ...[
            const SizedBox(height: 18),
            Divider(height: 1, color: skin.line),
            const SizedBox(height: 14),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if ((manageLabel ?? '').isNotEmpty)
                  Text(
                    manageLabel!.toUpperCase(),
                    style: DesktopType.eyebrow(skin.text3),
                  ),
                manageActions!,
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SpecGridTile extends StatelessWidget {
  const _SpecGridTile({required this.cell});

  final DesktopCinemaSpecCell cell;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final clickable = cell.onTap != null;
    Widget buildBox(bool hovered) {
      return AnimatedContainer(
        duration: DesktopMotion.of(context, DesktopMotion.fast),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: clickable && hovered ? skin.raise2 : skin.raise,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color:
                clickable && hovered
                    ? skin.accent.withValues(alpha: 0.48)
                    : skin.line,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              cell.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DesktopType.nano(skin.text3),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text(
                    cell.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DesktopType.dense(
                      clickable ? skin.accent : skin.text,
                    ),
                  ),
                ),
                if (clickable) ...[
                  const SizedBox(width: 4),
                  Icon(DesktopIcons.chevron, size: 14, color: skin.accent),
                ],
              ],
            ),
          ],
        ),
      );
    }

    if (!clickable) return buildBox(false);
    return DesktopHover(
      cursor: SystemMouseCursors.click,
      builder:
          (context, hovered) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: cell.onTap,
            child: buildBox(hovered),
          ),
    );
  }
}

/// 预览帧秒数格式化为 `MM:SS`（超过一小时为 `H:MM:SS`）。
String formatPreviewTimestamp(int seconds) {
  final safe = seconds < 0 ? 0 : seconds;
  final h = safe ~/ 3600;
  final m = (safe % 3600) ~/ 60;
  final s = safe % 60;
  final mm = m.toString().padLeft(2, '0');
  final ss = s.toString().padLeft(2, '0');
  return h > 0 ? '$h:$mm:$ss' : '$mm:$ss';
}
