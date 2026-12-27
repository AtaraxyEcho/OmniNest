import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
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
    super.key,
  });

  final Widget child;
  final double scrollStep;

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
                  physics: const ClampingScrollPhysics(),
                  child: widget.child,
                ),
              ),
              if (_canScrollLeft)
                Positioned(
                  left: 4,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: IgnorePointer(
                      ignoring: !showArrows,
                      child: AnimatedOpacity(
                        opacity: showArrows ? 1.0 : 0.0,
                        duration: DesktopMotion.of(context, DesktopMotion.fast),
                        alwaysIncludeSemantics: true,
                        child: _RailScrollArrow(
                          icon: DesktopIcons.left,
                          onTap: () => _nudge(-widget.scrollStep),
                        ),
                      ),
                    ),
                  ),
                ),
              if (_canScrollRight)
                Positioned(
                  right: 4,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: IgnorePointer(
                      ignoring: !showArrows,
                      child: AnimatedOpacity(
                        opacity: showArrows ? 1.0 : 0.0,
                        duration: DesktopMotion.of(context, DesktopMotion.fast),
                        alwaysIncludeSemantics: true,
                        child: _RailScrollArrow(
                          icon: DesktopIcons.chevron,
                          onTap: () => _nudge(widget.scrollStep),
                        ),
                      ),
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
  const _RailScrollArrow({required this.icon, required this.onTap});

  final IconData icon;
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
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color:
                    hovered
                        ? skin.pop
                        : skin.pop.withValues(alpha: skin.isDark ? 0.86 : 0.92),
                border: Border.all(color: hovered ? skin.accent : skin.line2),
                boxShadow: [
                  BoxShadow(
                    color: DesktopPalette.stageBlack.withValues(alpha: 0.24),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(icon, size: 18, color: skin.text),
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

/// 主创团队精简排版网格（导演 / 编剧 / 原作 / 音乐 / 执行制片）。
///
/// 独立置于演员肖像画廊下方，以干净的 2~3 列印刷体呈现主创职衔与姓名，
/// 彻底避免无头像幕后人员用灰色字母圆圈挤占演员画廊首屏。
class DesktopCinemaCrewGrid extends StatelessWidget {
  const DesktopCinemaCrewGrid({required this.credits, super.key});

  final List<VideoCreditItem> credits;

  @override
  Widget build(BuildContext context) {
    if (credits.isEmpty) return const SizedBox.shrink();
    final skin = DesktopSkin.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: skin.raise,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: skin.line),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns =
              constraints.maxWidth >= 520
                  ? 3
                  : constraints.maxWidth >= 320
                  ? 2
                  : 1;
          const gap = 14.0;
          final cellWidth =
              (constraints.maxWidth - gap * (columns - 1)) / columns;
          return Wrap(
            spacing: gap,
            runSpacing: 12,
            children: [
              for (final credit in credits)
                SizedBox(
                  width: cellWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        credit.roleLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.nano(skin.text3),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        credit.name,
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
    return SizedBox(
      height: 146,
      child: DesktopDraggableHorizontalScroll(
        scrollStep: 320,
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
                  scale: hovered ? 1.04 : 1.0,
                  duration: DesktopMotion.of(context, DesktopMotion.fast),
                  curve: DesktopMotion.ease,
                  child: Container(
                    width: 82,
                    height: 82,
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color:
                            hovered
                                ? skin.accent.withValues(alpha: 0.72)
                                : skin.line2,
                        width: 1.2,
                      ),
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
