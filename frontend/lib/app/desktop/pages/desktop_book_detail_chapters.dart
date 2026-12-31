import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/pages/desktop_reader_progress.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_detail_kit.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/features/reader/reader_dashboard.dart';

// ─────────────────────────────────────────────────────────────────────────────
// 共享章节目录原语（供书籍章节树与漫画目录树/卡片共用，保持桌面端一致的视觉语言）
// ─────────────────────────────────────────────────────────────────────────────

/// 统一章节目录顶部工具栏：标题、计数、进度摘要、定位当前、搜索过滤、正/倒序、
/// 展开/收起与可选视图切换控件，并在底部绘制 2px 整体进度发丝条。
class DesktopChapterToolbar extends StatelessWidget {
  const DesktopChapterToolbar({
    required this.title,
    required this.countLabel,
    required this.searchController,
    required this.searchQuery,
    required this.onSearchChanged,
    required this.descending,
    required this.onToggleSort,
    this.summaryLabel,
    this.progressFraction,
    this.showSearch = true,
    this.hasHierarchy = false,
    this.allExpanded = true,
    this.onExpandAll,
    this.onCollapseAll,
    this.onJumpToCurrent,
    this.trailingControl,
    super.key,
  });

  final String title;
  final String countLabel;
  final String? summaryLabel;
  final double? progressFraction;
  final TextEditingController searchController;
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final bool showSearch;
  final bool descending;
  final VoidCallback onToggleSort;
  final bool hasHierarchy;
  final bool allExpanded;
  final VoidCallback? onExpandAll;
  final VoidCallback? onCollapseAll;
  final VoidCallback? onJumpToCurrent;
  final Widget? trailingControl;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final clampedProgress = progressFraction?.clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 16, 13),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 840;
              final titleCluster = Wrap(
                spacing: 10,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(title, style: DesktopType.panelTitle(skin.text)),
                  DesktopChip(countLabel),
                  if (summaryLabel != null && summaryLabel!.isNotEmpty)
                    Text(
                      summaryLabel!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.caption(skin.text3),
                    ),
                ],
              );

              final actionsCluster = Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: narrow ? WrapAlignment.start : WrapAlignment.end,
                children: [
                  if (showSearch)
                    _DesktopChapterSearchBox(
                      controller: searchController,
                      query: searchQuery,
                      hint: l10n.readerFilterChaptersHint,
                      width: narrow ? 200 : 196,
                      onChanged: onSearchChanged,
                    ),
                  if (onJumpToCurrent != null)
                    DesktopButton(
                      label: l10n.desktopBookChaptersJumpCurrent,
                      icon: DesktopIcons.bookmark,
                      variant: DesktopButtonVariant.soft,
                      subtle: true,
                      onPressed: onJumpToCurrent,
                    ),
                  DesktopButton(
                    label:
                        descending
                            ? l10n.desktopBookChaptersSortDesc
                            : l10n.desktopBookChaptersSortAsc,
                    icon: DesktopIcons.sort,
                    variant: DesktopButtonVariant.soft,
                    subtle: true,
                    onPressed: onToggleSort,
                  ),
                  if (hasHierarchy &&
                      onExpandAll != null &&
                      onCollapseAll != null)
                    DesktopButton(
                      label:
                          allExpanded
                              ? l10n.readerComicCollapseAll
                              : l10n.readerComicExpandAll,
                      icon:
                          allExpanded
                              ? DesktopIcons.chevUp
                              : DesktopIcons.chevDown,
                      variant: DesktopButtonVariant.ghost,
                      onPressed: allExpanded ? onCollapseAll : onExpandAll,
                    ),
                  if (trailingControl != null) trailingControl!,
                ],
              );

              if (narrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    titleCluster,
                    const SizedBox(height: 12),
                    actionsCluster,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: titleCluster),
                  const SizedBox(width: 14),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth * 0.64,
                    ),
                    child: actionsCluster,
                  ),
                ],
              );
            },
          ),
        ),
        if (clampedProgress != null && clampedProgress > 0)
          SizedBox(
            height: 2,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: skin.line),
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: clampedProgress,
                  child: ColoredBox(color: skin.accent),
                ),
              ],
            ),
          )
        else
          Divider(height: 1, color: skin.line),
      ],
    );
  }
}

class _DesktopChapterSearchBox extends StatefulWidget {
  const _DesktopChapterSearchBox({
    required this.controller,
    required this.query,
    required this.hint,
    required this.width,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String query;
  final String hint;
  final double width;
  final ValueChanged<String> onChanged;

  @override
  State<_DesktopChapterSearchBox> createState() =>
      _DesktopChapterSearchBoxState();
}

class _DesktopChapterSearchBoxState extends State<_DesktopChapterSearchBox> {
  final FocusNode _focusNode = FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_handleFocus);
  }

  void _handleFocus() {
    if (mounted && _focused != _focusNode.hasFocus) {
      setState(() => _focused = _focusNode.hasFocus);
    }
  }

  @override
  void dispose() {
    _focusNode
      ..removeListener(_handleFocus)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return AnimatedContainer(
      duration: DesktopMotion.of(context, DesktopMotion.fast),
      curve: DesktopMotion.ease,
      width: _focused ? widget.width + 32 : widget.width,
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: _focused ? skin.raise2 : skin.raise,
        borderRadius: BorderRadius.circular(DesktopMetrics.radiusPill),
        border: Border.all(
          color: _focused ? skin.accent.withValues(alpha: 0.65) : skin.line,
        ),
      ),
      child: Row(
        children: [
          Icon(
            DesktopIcons.search,
            size: 13,
            color: _focused ? skin.text2 : skin.text3,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: TextField(
              controller: widget.controller,
              focusNode: _focusNode,
              style: DesktopType.dense(skin.text),
              cursorColor: skin.accent,
              textAlignVertical: TextAlignVertical.center,
              decoration: InputDecoration(
                isCollapsed: true,
                isDense: true,
                constraints: const BoxConstraints(),
                filled: false,
                fillColor: Colors.transparent,
                hoverColor: Colors.transparent,
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                hintText: widget.hint,
                hintStyle: DesktopType.caption(skin.text3),
              ),
              onChanged: widget.onChanged,
            ),
          ),
          if (widget.query.isNotEmpty)
            GestureDetector(
              onTap: () {
                widget.controller.clear();
                widget.onChanged('');
              },
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Icon(DesktopIcons.close, size: 13, color: skin.text3),
              ),
            ),
        ],
      ),
    );
  }
}

/// 丝滑折叠/展开容器：以 `Curves.easeOutCubic` 驱动高度裁切、柔缓淡入与微幅位移，
/// 收起完成后直接卸载子树（零布局开销），完全展开后直出子组件（零离屏层开销），
/// 并严格遵循系统减动效与 Windows 无障碍语义闸门（`alwaysIncludeSemantics: true`）。
class DesktopSmoothCollapsible extends StatefulWidget {
  const DesktopSmoothCollapsible({
    required this.expanded,
    required this.child,
    super.key,
  });

  final bool expanded;
  final Widget child;

  @override
  State<DesktopSmoothCollapsible> createState() =>
      _DesktopSmoothCollapsibleState();
}

class _DesktopSmoothCollapsibleState extends State<DesktopSmoothCollapsible>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    value: widget.expanded ? 1.0 : 0.0,
    duration: DesktopMotion.soft,
  );
  late final Animation<double> _sizeAnim = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInOutCubic,
  );
  late final Animation<double> _fadeAnim = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.15, 1.0, curve: Curves.easeOut),
    reverseCurve: const Interval(0.0, 0.75, curve: Curves.easeIn),
  );

  @override
  void didUpdateWidget(covariant DesktopSmoothCollapsible oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.expanded != widget.expanded) {
      final duration = DesktopMotion.of(context, DesktopMotion.soft);
      if (duration == Duration.zero) {
        _controller.value = widget.expanded ? 1.0 : 0.0;
      } else {
        _controller.duration = duration;
        if (widget.expanded) {
          _controller.forward();
        } else {
          _controller.reverse();
        }
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        if (_controller.isDismissed) {
          return const SizedBox.shrink();
        }
        if (_controller.isCompleted) {
          return child!;
        }
        final factor = _sizeAnim.value.clamp(0.0, 1.0);
        final opacity = _fadeAnim.value.clamp(0.0, 1.0);
        return ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: factor,
            child: Opacity(
              opacity: opacity,
              alwaysIncludeSemantics: true,
              child: Transform.translate(
                offset: Offset(0, -6.0 * (1.0 - opacity)),
                child: child,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 折叠展开小徽标：极简无框柔化圆角命中区 + 居中平滑旋转箭头，
/// 悬停或激活时给出克制底色反馈，避免传统文件树式的方框生硬感。
class DesktopTreeDisclosureBadge extends StatelessWidget {
  const DesktopTreeDisclosureBadge({
    required this.expanded,
    required this.active,
    required this.hovered,
    super.key,
  });

  final bool expanded;
  final bool active;
  final bool hovered;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return AnimatedContainer(
      duration: DesktopMotion.of(context, DesktopMotion.fast),
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color:
            active
                ? skin.accentWash(skin.isDark ? 0.18 : 0.14)
                : hovered
                ? skin.raise2
                : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
      ),
      child: AnimatedRotation(
        turns: expanded ? 0.25 : 0.0,
        duration: DesktopMotion.of(context, DesktopMotion.soft),
        curve: Curves.easeOutCubic,
        child: Icon(
          DesktopIcons.chevron,
          size: 14,
          color:
              active
                  ? skin.accent
                  : hovered
                  ? skin.text
                  : skin.text3,
        ),
      ),
    );
  }
}

/// 树形父子层级引导线：在 `depth >= 1` 的子节点左侧绘制克制的细竖向对齐轨，
/// 摒弃旧式终端折角横枝与散点，让目录呈现现代编辑感层次。
class DesktopChapterTreeGuides extends StatelessWidget {
  const DesktopChapterTreeGuides({
    required this.depth,
    required this.child,
    this.ancestorContinuations = const <bool>[],
    this.isLastSibling = false,
    this.stepWidth = 22.0,
    super.key,
  });

  final int depth;

  /// 各祖先层级是否仍有后续同级兄弟（用于决定竖线是否贯通到底）。
  final List<bool> ancestorContinuations;
  final bool isLastSibling;
  final double stepWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (depth <= 0) {
      return child;
    }
    final skin = DesktopSkin.of(context);
    final leadingWidth = depth * stepWidth;
    return CustomPaint(
      painter: _TreeGuidesPainter(
        depth: depth,
        ancestorContinuations: ancestorContinuations,
        isLastSibling: isLastSibling,
        stepWidth: stepWidth,
        color: skin.line2.withValues(alpha: skin.isDark ? 0.34 : 0.46),
      ),
      child: Padding(
        padding: EdgeInsets.only(left: leadingWidth),
        child: child,
      ),
    );
  }
}

class _TreeGuidesPainter extends CustomPainter {
  const _TreeGuidesPainter({
    required this.depth,
    required this.ancestorContinuations,
    required this.isLastSibling,
    required this.stepWidth,
    required this.color,
  });

  final int depth;
  final List<bool> ancestorContinuations;
  final bool isLastSibling;
  final double stepWidth;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (depth <= 0 || size.isEmpty) {
      return;
    }
    final paint =
        Paint()
          ..color = color
          ..strokeWidth = 1.0
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;

    // 绘制前置祖先层级的连续竖轨
    for (var level = 0; level < depth - 1; level++) {
      final continues =
          level < ancestorContinuations.length
              ? ancestorContinuations[level]
              : true;
      if (!continues) {
        continue;
      }
      final x = (level + 0.5) * stepWidth;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }

    // 当前层级仅绘制极细连续竖向缩进轨，末行留出 6px 柔和收口，无折角横枝干扰视线
    final railX = (depth - 0.5) * stepWidth;
    final endY = isLastSibling ? math.max(0.0, size.height - 6.0) : size.height;
    if (endY > 0) {
      canvas.drawLine(Offset(railX, 0), Offset(railX, endY), paint);
    }
  }

  @override
  bool shouldRepaint(_TreeGuidesPainter oldDelegate) =>
      oldDelegate.depth != depth ||
      oldDelegate.isLastSibling != isLastSibling ||
      oldDelegate.stepWidth != stepWidth ||
      oldDelegate.color != color ||
      oldDelegate.ancestorContinuations.length != ancestorContinuations.length;
}

/// 精简章节阅读微进度条（3px 高圆角条）。
class DesktopChapterProgressBar extends StatelessWidget {
  const DesktopChapterProgressBar({
    required this.fraction,
    this.width = 52,
    super.key,
  });

  final double fraction;
  final double width;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final clamped = fraction.clamp(0.0, 1.0);
    return Container(
      width: width,
      height: 3,
      decoration: BoxDecoration(
        color: skin.raise2,
        borderRadius: BorderRadius.circular(99),
      ),
      clipBehavior: Clip.antiAlias,
      child: Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: clamped,
          child: ColoredBox(color: skin.accent),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 书籍层级章节树模型与渲染组件
// ─────────────────────────────────────────────────────────────────────────────

/// 书籍章节树节点：将扁平带 `level` 的 `ReaderChapter` 列表还原为真正的父子结构，
/// 支持同级安全倒序、跨折叠搜索与子树进度聚合。
class DesktopBookChapterNode {
  DesktopBookChapterNode({
    required this.chapter,
    required this.originalIndex,
    required this.depth,
  });

  final ReaderChapter chapter;
  final int originalIndex;
  final int depth;
  final List<DesktopBookChapterNode> children = <DesktopBookChapterNode>[];

  bool get hasChildren => children.isNotEmpty;

  /// 子树内所有后代章节数（不含自身）。
  int descendantCount = 0;

  /// 子树内最小与最大原始下标（含自身），用于快速统计本卷/本部已读进度。
  int minIndex = 0;
  int maxIndex = 0;
}

/// 扁平化后的书籍目录可见行。
class DesktopBookChapterFlatRow {
  const DesktopBookChapterFlatRow({
    required this.node,
    required this.ancestorContinuations,
    required this.isLastSibling,
    required this.isExpanded,
    required this.forcedExpandedBySearch,
  });

  final DesktopBookChapterNode node;
  final List<bool> ancestorContinuations;
  final bool isLastSibling;
  final bool isExpanded;
  final bool forcedExpandedBySearch;
}

/// 书籍目录树构造与查询器：支持父子折叠、保序反转（同级反转不拆散父子归属）与全树搜索。
class DesktopBookChapterTree {
  DesktopBookChapterTree._({
    required this.roots,
    required this.parentIds,
    required this.ancestorsById,
    required this.totalCount,
  });

  final List<DesktopBookChapterNode> roots;
  final Set<String> parentIds;
  final Map<String, List<String>> ancestorsById;
  final int totalCount;

  bool get hasHierarchy => parentIds.isNotEmpty;

  factory DesktopBookChapterTree.build(List<ReaderChapter> chapters) {
    if (chapters.isEmpty) {
      return DesktopBookChapterTree._(
        roots: const <DesktopBookChapterNode>[],
        parentIds: const <String>{},
        ancestorsById: const <String, List<String>>{},
        totalCount: 0,
      );
    }
    var minLevel = chapters.first.level;
    for (final chapter in chapters) {
      if (chapter.level < minLevel) {
        minLevel = chapter.level;
      }
    }

    final roots = <DesktopBookChapterNode>[];
    final stack = <DesktopBookChapterNode>[];
    final rawLevelStack = <int>[];
    final ancestorsById = <String, List<String>>{};

    for (var i = 0; i < chapters.length; i++) {
      final chapter = chapters[i];
      final normalizedLevel = math.max(0, chapter.level - minLevel);
      while (rawLevelStack.isNotEmpty &&
          rawLevelStack.last >= normalizedLevel) {
        rawLevelStack.removeLast();
        stack.removeLast();
      }
      final depth = stack.length;
      final node = DesktopBookChapterNode(
        chapter: chapter,
        originalIndex: i,
        depth: depth,
      );
      ancestorsById[chapter.id] = [
        for (final ancestor in stack) ancestor.chapter.id,
      ];
      if (stack.isEmpty) {
        roots.add(node);
      } else {
        stack.last.children.add(node);
      }
      stack.add(node);
      rawLevelStack.add(normalizedLevel);
    }

    final parentIds = <String>{};
    void computeStats(DesktopBookChapterNode node) {
      var count = 0;
      var minIdx = node.originalIndex;
      var maxIdx = node.originalIndex;
      if (node.children.isNotEmpty) {
        parentIds.add(node.chapter.id);
      }
      for (final child in node.children) {
        computeStats(child);
        count += 1 + child.descendantCount;
        if (child.minIndex < minIdx) minIdx = child.minIndex;
        if (child.maxIndex > maxIdx) maxIdx = child.maxIndex;
      }
      node
        ..descendantCount = count
        ..minIndex = minIdx
        ..maxIndex = maxIdx;
    }

    for (final root in roots) {
      computeStats(root);
    }

    return DesktopBookChapterTree._(
      roots: roots,
      parentIds: parentIds,
      ancestorsById: ancestorsById,
      totalCount: chapters.length,
    );
  }

  /// 生成可见扁平行：
  /// - `descending == true` 时在每一层同级内反转顺序，保持父节点始终统领其子章节。
  /// - `query` 非空时穿透折叠态检索全树，自动保留命中节点的祖先链以维持上下文。
  List<DesktopBookChapterFlatRow> flatten({
    required Set<String> collapsedIds,
    required bool descending,
    required String query,
  }) {
    final trimmed = query.trim().toLowerCase();
    final searching = trimmed.isNotEmpty;

    bool matchesSubtree(DesktopBookChapterNode node) {
      if (!searching) return true;
      if (node.chapter.title.toLowerCase().contains(trimmed)) {
        return true;
      }
      for (final child in node.children) {
        if (matchesSubtree(child)) {
          return true;
        }
      }
      return false;
    }

    final rows = <DesktopBookChapterFlatRow>[];

    void walk(
      List<DesktopBookChapterNode> siblings,
      List<bool> ancestorContinuations,
    ) {
      final filtered =
          searching
              ? siblings.where(matchesSubtree).toList(growable: false)
              : siblings;
      final ordered =
          descending ? filtered.reversed.toList(growable: false) : filtered;
      for (var i = 0; i < ordered.length; i++) {
        final node = ordered[i];
        final isLast = i == ordered.length - 1;
        final expanded =
            node.hasChildren &&
            (searching || !collapsedIds.contains(node.chapter.id));
        rows.add(
          DesktopBookChapterFlatRow(
            node: node,
            ancestorContinuations: ancestorContinuations,
            isLastSibling: isLast,
            isExpanded: expanded,
            forcedExpandedBySearch: searching && node.hasChildren,
          ),
        );
        if (expanded) {
          final nextContinuations =
              node.depth == 0
                  ? const <bool>[]
                  : <bool>[...ancestorContinuations, !isLast];
          walk(node.children, nextContinuations);
        }
      }
    }

    walk(roots, const <bool>[]);
    return rows;
  }

  /// 计算某父节点子树内的已读数量（按当前章索引估算，不含父节点自身若仅作卷头计数）。
  ({int read, int total, bool containsCurrent}) subtreeProgress(
    DesktopBookChapterNode node, {
    required int currentIndex,
    required bool completed,
  }) {
    if (!node.hasChildren) {
      final isRead =
          completed || (currentIndex >= 0 && node.originalIndex < currentIndex);
      return (
        read: isRead ? 1 : 0,
        total: 1,
        containsCurrent: currentIndex == node.originalIndex,
      );
    }
    var read = 0;
    var total = 0;
    var containsCurrent = node.originalIndex == currentIndex;
    void visit(DesktopBookChapterNode cur) {
      for (final child in cur.children) {
        if (child.originalIndex == currentIndex) {
          containsCurrent = true;
        }
        if (child.hasChildren) {
          visit(child);
        } else {
          total += 1;
          if (completed ||
              (currentIndex >= 0 && child.originalIndex < currentIndex)) {
            read += 1;
          }
        }
      }
    }

    visit(node);
    return (read: read, total: total, containsCurrent: containsCurrent);
  }
}

/// 桌面书籍详情「章节」页签：支持多级父子目录树（卷/部/章/节）、树形引导线、
/// 搜索过滤、保层级正倒序切换、当前阅读定位与超长目录分段展开。
class DesktopBookChaptersSection extends StatefulWidget {
  const DesktopBookChaptersSection({
    required this.chapters,
    required this.currentChapterId,
    required this.progressPercent,
    required this.onOpenChapter,
    super.key,
  });

  final List<ReaderChapter> chapters;
  final String? currentChapterId;
  final double progressPercent;
  final ValueChanged<ReaderChapter> onOpenChapter;

  @override
  State<DesktopBookChaptersSection> createState() =>
      _DesktopBookChaptersSectionState();
}

class _DesktopBookChaptersSectionState
    extends State<DesktopBookChaptersSection> {
  static const int _initialVisibleCap = 120;
  static const int _visibleStep = 120;

  late DesktopBookChapterTree _tree;
  final Set<String> _collapsedIds = <String>{};
  final TextEditingController _searchController = TextEditingController();
  final GlobalKey _currentRowKey = GlobalKey();
  String _query = '';
  bool _descending = false;
  int _visibleLimit = _initialVisibleCap;

  @override
  void initState() {
    super.initState();
    _rebuildTree(resetCollapse: true);
  }

  @override
  void didUpdateWidget(covariant DesktopBookChaptersSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.chapters, widget.chapters) ||
        oldWidget.chapters.length != widget.chapters.length) {
      _rebuildTree(resetCollapse: oldWidget.chapters.isEmpty);
    } else if (oldWidget.currentChapterId != widget.currentChapterId) {
      _expandAncestorsOf(widget.currentChapterId);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _rebuildTree({required bool resetCollapse}) {
    _tree = DesktopBookChapterTree.build(widget.chapters);
    if (resetCollapse) {
      _collapsedIds.clear();
      // 超长多卷书籍默认仅展开当前阅读所在卷（或首卷），避免一次铺开上千行拖慢布局。
      if (_tree.hasHierarchy &&
          _tree.totalCount > 60 &&
          _tree.parentIds.length > 5) {
        _collapsedIds.addAll(_tree.parentIds);
        if (widget.currentChapterId != null &&
            _tree.ancestorsById.containsKey(widget.currentChapterId)) {
          _expandAncestorsOf(widget.currentChapterId);
        } else if (_tree.roots.isNotEmpty) {
          _collapsedIds.remove(_tree.roots.first.chapter.id);
        }
      }
    } else {
      _collapsedIds.removeWhere((id) => !_tree.parentIds.contains(id));
      _expandAncestorsOf(widget.currentChapterId);
    }
  }

  void _expandAncestorsOf(String? chapterId) {
    if (chapterId == null || chapterId.isEmpty) {
      return;
    }
    final ancestors = _tree.ancestorsById[chapterId];
    if (ancestors != null) {
      _collapsedIds.removeAll(ancestors);
    }
  }

  void _toggleCollapse(String id) {
    setState(() {
      if (!_collapsedIds.remove(id)) {
        _collapsedIds.add(id);
      }
    });
  }

  void _jumpToCurrent(List<DesktopBookChapterFlatRow> allRows) {
    final currentId = widget.currentChapterId;
    if (currentId == null || currentId.isEmpty) return;
    setState(() {
      if (_query.isNotEmpty) {
        _query = '';
        _searchController.clear();
      }
      _expandAncestorsOf(currentId);
      final refreshed = _tree.flatten(
        collapsedIds: _collapsedIds,
        descending: _descending,
        query: '',
      );
      final idx = refreshed.indexWhere((r) => r.node.chapter.id == currentId);
      if (idx >= 0 && idx + 12 > _visibleLimit) {
        _visibleLimit = idx + 30;
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _currentRowKey.currentContext;
      if (ctx != null && mounted) {
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.35,
          duration: DesktopMotion.of(context, DesktopMotion.soft),
          curve: DesktopMotion.ease,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final chapters = widget.chapters;
    final currentIndex = chapters.indexWhere(
      (chapter) => chapter.id == widget.currentChapterId,
    );
    final normalizedPercent = normalizeReaderProgressPercent(
      widget.progressPercent,
    );
    final completed = normalizedPercent >= 99.5;
    final readCount =
        completed ? chapters.length : (currentIndex >= 0 ? currentIndex : 0);
    final allExpanded = _collapsedIds.isEmpty;
    final searching = _query.trim().isNotEmpty;

    final Widget body;
    if (_tree.hasHierarchy) {
      final branches = _buildTreeBranches(
        siblings: _tree.roots,
        ancestorContinuations: const <bool>[],
        currentIndex: currentIndex,
        completed: completed,
        searching: searching,
        trimmedQuery: _query.trim().toLowerCase(),
        isTopLevel: true,
      );
      body =
          branches.isEmpty
              ? Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 38,
                  horizontal: 24,
                ),
                child: DesktopEmpty(
                  icon: DesktopIcons.search,
                  message: l10n.desktopBookChaptersNoMatches,
                  actionLabel: null,
                ),
              )
              : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: branches,
              );
    } else {
      final allRows = _tree.flatten(
        collapsedIds: _collapsedIds,
        descending: _descending,
        query: _query,
      );
      final visibleRows =
          allRows.length > _visibleLimit
              ? allRows.sublist(0, _visibleLimit)
              : allRows;
      final remaining = allRows.length - visibleRows.length;
      body =
          visibleRows.isEmpty
              ? Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 38,
                  horizontal: 24,
                ),
                child: DesktopEmpty(
                  icon: DesktopIcons.search,
                  message: l10n.desktopBookChaptersNoMatches,
                  actionLabel: null,
                ),
              )
              : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < visibleRows.length; i++)
                    _buildLeafRow(
                      row: visibleRows[i],
                      first: i == 0,
                      currentIndex: currentIndex,
                      completed: completed,
                    ),
                  if (remaining > 0) ...[
                    Divider(height: 1, color: skin.line),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 14,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          DesktopButton(
                            label: l10n.desktopBookChaptersShowMore(remaining),
                            icon: DesktopIcons.chevDown,
                            variant: DesktopButtonVariant.soft,
                            onPressed:
                                () => setState(() {
                                  _visibleLimit = math.min(
                                    allRows.length,
                                    _visibleLimit + _visibleStep,
                                  );
                                }),
                          ),
                          if (remaining > _visibleStep) ...[
                            const SizedBox(width: 10),
                            DesktopButton(
                              label: l10n.readerDetailShowAllChapters,
                              variant: DesktopButtonVariant.ghost,
                              onPressed:
                                  () => setState(() {
                                    _visibleLimit = allRows.length;
                                  }),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              );
    }

    return DesktopDetailPanel(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DesktopChapterToolbar(
            title: l10n.bookDetailChapters,
            countLabel: l10n.bookDetailChapterCount(chapters.length),
            summaryLabel:
                readCount > 0 || currentIndex >= 0
                    ? l10n.desktopBookChaptersReadSummary(
                      readCount,
                      chapters.length,
                    )
                    : null,
            progressFraction:
                normalizedPercent > 0 ? normalizedPercent / 100.0 : null,
            searchController: _searchController,
            searchQuery: _query,
            showSearch: chapters.length >= 6 || _query.isNotEmpty,
            onSearchChanged:
                (value) => setState(() {
                  _query = value;
                  _visibleLimit = _initialVisibleCap;
                }),
            descending: _descending,
            onToggleSort: () => setState(() => _descending = !_descending),
            hasHierarchy: _tree.hasHierarchy,
            allExpanded: allExpanded,
            onExpandAll: () => setState(_collapsedIds.clear),
            onCollapseAll:
                () => setState(() {
                  _collapsedIds
                    ..clear()
                    ..addAll(_tree.parentIds);
                }),
            onJumpToCurrent:
                currentIndex >= 0 ? () => _jumpToCurrent(const []) : null,
          ),
          body,
        ],
      ),
    );
  }

  bool _matchesSubtree(DesktopBookChapterNode node, String trimmedQuery) {
    if (trimmedQuery.isEmpty) return true;
    if (node.chapter.title.toLowerCase().contains(trimmedQuery)) {
      return true;
    }
    for (final child in node.children) {
      if (_matchesSubtree(child, trimmedQuery)) {
        return true;
      }
    }
    return false;
  }

  List<Widget> _buildTreeBranches({
    required List<DesktopBookChapterNode> siblings,
    required List<bool> ancestorContinuations,
    required int currentIndex,
    required bool completed,
    required bool searching,
    required String trimmedQuery,
    required bool isTopLevel,
  }) {
    final filtered =
        searching
            ? siblings
                .where((node) => _matchesSubtree(node, trimmedQuery))
                .toList(growable: false)
            : siblings;
    final ordered =
        _descending ? filtered.reversed.toList(growable: false) : filtered;
    final widgets = <Widget>[];
    for (var i = 0; i < ordered.length; i++) {
      final node = ordered[i];
      final isLast = i == ordered.length - 1;
      final isExpanded =
          node.hasChildren &&
          (searching || !_collapsedIds.contains(node.chapter.id));
      final row = DesktopBookChapterFlatRow(
        node: node,
        ancestorContinuations: ancestorContinuations,
        isLastSibling: isLast,
        isExpanded: isExpanded,
        forcedExpandedBySearch: searching && node.hasChildren,
      );
      final isFirst = isTopLevel && i == 0;
      if (!node.hasChildren) {
        widgets.add(
          _buildLeafRow(
            row: row,
            first: isFirst,
            currentIndex: currentIndex,
            completed: completed,
          ),
        );
      } else {
        final stats = _tree.subtreeProgress(
          node,
          currentIndex: currentIndex,
          completed: completed,
        );
        final isCurrent = node.originalIndex == currentIndex;
        final nextContinuations =
            node.depth == 0
                ? const <bool>[]
                : <bool>[...ancestorContinuations, !isLast];
        final childWidgets = _buildTreeBranches(
          siblings: node.children,
          ancestorContinuations: nextContinuations,
          currentIndex: currentIndex,
          completed: completed,
          searching: searching,
          trimmedQuery: trimmedQuery,
          isTopLevel: false,
        );
        widgets.add(
          Column(
            key: ValueKey('book-branch-${node.chapter.id}'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              RepaintBoundary(
                child: KeyedSubtree(
                  key:
                      isCurrent
                          ? _currentRowKey
                          : ValueKey('book-grp-${node.chapter.id}'),
                  child: _BookParentChapterRow(
                    row: row,
                    first: isFirst,
                    isCurrent: isCurrent,
                    readCount: stats.read,
                    totalCount: stats.total,
                    containsCurrent: stats.containsCurrent,
                    onToggle: () => _toggleCollapse(node.chapter.id),
                    onOpen: () => widget.onOpenChapter(node.chapter),
                  ),
                ),
              ),
              DesktopSmoothCollapsible(
                expanded: isExpanded,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: childWidgets,
                  ),
                ),
              ),
            ],
          ),
        );
      }
    }
    return widgets;
  }

  Widget _buildLeafRow({
    required DesktopBookChapterFlatRow row,
    required bool first,
    required int currentIndex,
    required bool completed,
  }) {
    final node = row.node;
    final chapter = node.chapter;
    final isCurrent = node.originalIndex == currentIndex;
    final isRead =
        completed || (currentIndex >= 0 && node.originalIndex < currentIndex);
    return RepaintBoundary(
      child: KeyedSubtree(
        key: isCurrent ? _currentRowKey : ValueKey('book-ch-${chapter.id}'),
        child: _BookLeafChapterRow(
          row: row,
          first: first,
          current: isCurrent,
          read: isRead,
          hasHierarchy: _tree.hasHierarchy,
          onTap: () => widget.onOpenChapter(chapter),
        ),
      ),
    );
  }
}

/// 书籍父级章节行（卷 / 部 / 篇）：作为可折叠分组头，展示子章节数量与阅读进度，
/// 同时保留右侧「从此处开始阅读」入口以便访问卷首导言正文。
class _BookParentChapterRow extends StatelessWidget {
  const _BookParentChapterRow({
    required this.row,
    required this.first,
    required this.isCurrent,
    required this.readCount,
    required this.totalCount,
    required this.containsCurrent,
    required this.onToggle,
    required this.onOpen,
  });

  final DesktopBookChapterFlatRow row;
  final bool first;
  final bool isCurrent;
  final int readCount;
  final int totalCount;
  final bool containsCurrent;
  final VoidCallback onToggle;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final node = row.node;
    final depth = node.depth;
    final isTopGroup = depth == 0;
    final showCollapsedCurrentCue = !row.isExpanded && containsCurrent;
    final progress = totalCount > 0 ? readCount / totalCount : 0.0;
    final allRead = totalCount > 0 && readCount >= totalCount;

    return DesktopHover(
      builder:
          (context, hovered) => GestureDetector(
            onTap: onToggle,
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              decoration: BoxDecoration(
                // 父节点保持透明融入面板底面，仅在父节点本身即为在读章节时使用在读柔底，
                // 避免与在读章节产生视觉混淆。
                color:
                    isCurrent
                        ? skin.accentWash(skin.isDark ? 0.14 : 0.10)
                        : hovered
                        ? skin.raise
                        : Colors.transparent,
                border:
                    first
                        ? null
                        : Border(
                          top: BorderSide(
                            color:
                                isTopGroup
                                    ? skin.line2.withValues(
                                      alpha: skin.isDark ? 0.50 : 0.60,
                                    )
                                    : skin.line,
                          ),
                        ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: DesktopChapterTreeGuides(
                  depth: depth,
                  ancestorContinuations: row.ancestorContinuations,
                  isLastSibling: row.isLastSibling,
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      vertical: isTopGroup ? 13 : 10,
                    ),
                    child: Row(
                      children: [
                        // 顶层父级与顶层叶章节保持同一 36px 左槽宽，让全部顶层标题严丝合缝对齐同一纵轴。
                        SizedBox(
                          width: isTopGroup ? 36 : 28,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: DesktopTreeDisclosureBadge(
                              expanded: row.isExpanded,
                              active: isCurrent,
                              hovered: hovered,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            node.chapter.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: (isTopGroup
                                    ? DesktopType.bodyStrong(
                                      isCurrent ? skin.accent : skin.text,
                                    )
                                    : DesktopType.denseStrong(
                                      isCurrent ? skin.accent : skin.text,
                                    ))
                                .copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                        if (isCurrent) ...[
                          const SizedBox(width: 10),
                          DesktopChip(
                            l10n.readerDetailReadingChapter,
                            solid: true,
                          ),
                        ] else if (showCollapsedCurrentCue) ...[
                          const SizedBox(width: 10),
                          DesktopChip(l10n.readerDetailReadingChapter),
                        ] else if (allRead) ...[
                          const SizedBox(width: 10),
                          Icon(DesktopIcons.check, size: 14, color: skin.text3),
                        ],
                        if (totalCount > 0) ...[
                          const SizedBox(width: 10),
                          if (readCount > 0 && !allRead) ...[
                            DesktopChapterProgressBar(
                              fraction: progress,
                              width: 44,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '$readCount/$totalCount',
                              style: DesktopType.numeric(skin.text3),
                            ),
                          ] else
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: skin.raise,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                l10n.desktopBookChaptersSubCount(
                                  node.descendantCount,
                                ),
                                style: DesktopType.nano(skin.text3).copyWith(
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                        ],
                        const SizedBox(width: 6),
                        AnimatedOpacity(
                          opacity: hovered || isCurrent ? 1.0 : 0.0,
                          alwaysIncludeSemantics: true,
                          duration: DesktopMotion.of(
                            context,
                            DesktopMotion.fast,
                          ),
                          child: DesktopIconButton(
                            icon: DesktopIcons.play,
                            size: 28,
                            iconSize: 14,
                            tooltip: l10n.desktopBookChaptersStartHere,
                            onPressed: onOpen,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
    );
  }
}

/// 书籍叶章节行：顶层展示双位衬线序号，子层绘制树形连接线，
/// 当前阅读章节配左侧强调竖条与阅读中胶囊，已读章节轻度弱化并附完成对勾。
class _BookLeafChapterRow extends StatelessWidget {
  const _BookLeafChapterRow({
    required this.row,
    required this.first,
    required this.current,
    required this.read,
    required this.hasHierarchy,
    required this.onTap,
  });

  final DesktopBookChapterFlatRow row;
  final bool first;
  final bool current;
  final bool read;
  final bool hasHierarchy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final node = row.node;
    final chapter = node.chapter;
    final dimmed = read && !current;
    final isNested = node.depth > 0;
    final indexLabel = (node.originalIndex + 1).toString().padLeft(2, '0');

    return DesktopHover(
      builder:
          (context, hovered) => GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child:
                isNested
                    ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: DesktopChapterTreeGuides(
                        depth: node.depth,
                        ancestorContinuations: row.ancestorContinuations,
                        isLastSibling: row.isLastSibling,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(8, 2, 0, 2),
                          child: AnimatedContainer(
                            duration: DesktopMotion.of(
                              context,
                              DesktopMotion.fast,
                            ),
                            curve: DesktopMotion.ease,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  current
                                      ? skin.accentWash(
                                        skin.isDark ? 0.14 : 0.10,
                                      )
                                      : hovered
                                      ? skin.raise
                                      : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 26,
                                  child:
                                      current
                                          ? Align(
                                            alignment: Alignment.centerLeft,
                                            child: Container(
                                              width: 6,
                                              height: 6,
                                              decoration: BoxDecoration(
                                                color: skin.accent,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                          )
                                          : Text(
                                            indexLabel,
                                            style: DesktopType.nano(
                                              dimmed
                                                  ? skin.text3.withValues(
                                                    alpha: 0.55,
                                                  )
                                                  : skin.text3,
                                            ).copyWith(
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                ),
                                Expanded(
                                  child: Text(
                                    chapter.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: DesktopType.dense(
                                      current
                                          ? skin.accent
                                          : dimmed
                                          ? skin.text3
                                          : skin.text2,
                                    ).copyWith(
                                      fontWeight:
                                          current
                                              ? FontWeight.w600
                                              : FontWeight.w400,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                if (current)
                                  DesktopChip(
                                    l10n.readerDetailReadingChapter,
                                    solid: true,
                                  )
                                else if (read)
                                  Icon(
                                    DesktopIcons.check,
                                    size: 13,
                                    color: skin.text3,
                                  )
                                else if (chapter.pageCount != null &&
                                    chapter.pageCount! > 0)
                                  Text(
                                    l10n.bookDetailChapterPages(
                                      chapter.pageCount!,
                                    ),
                                    style: DesktopType.numeric(skin.text3),
                                  ),
                                if (hovered && !current) ...[
                                  const SizedBox(width: 8),
                                  Icon(
                                    DesktopIcons.chevron,
                                    size: 14,
                                    color: skin.accent,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    )
                    : AnimatedContainer(
                      duration: DesktopMotion.of(context, DesktopMotion.fast),
                      decoration: BoxDecoration(
                        color:
                            current
                                ? skin.accentWash(skin.isDark ? 0.14 : 0.10)
                                : hovered
                                ? skin.raise
                                : Colors.transparent,
                        border:
                            first
                                ? null
                                : Border(top: BorderSide(color: skin.line)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 13,
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 36,
                              child: Text(
                                indexLabel,
                                style: DesktopType.chapterRowTitle(
                                  current
                                      ? skin.accent
                                      : dimmed
                                      ? skin.text3.withValues(alpha: 0.65)
                                      : skin.text3,
                                ).copyWith(
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                chapter.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: (hasHierarchy
                                        ? DesktopType.bodyStrong(
                                          current
                                              ? skin.accent
                                              : dimmed
                                              ? skin.text3
                                              : skin.text,
                                        )
                                        : DesktopType.dense(
                                          current
                                              ? skin.accent
                                              : dimmed
                                              ? skin.text3
                                              : skin.text,
                                        ))
                                    .copyWith(
                                      fontWeight:
                                          current
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                    ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            if (current)
                              DesktopChip(
                                l10n.readerDetailReadingChapter,
                                solid: true,
                              )
                            else if (read)
                              Icon(
                                DesktopIcons.check,
                                size: 14,
                                color: skin.text3,
                              )
                            else if (chapter.pageCount != null &&
                                chapter.pageCount! > 0)
                              Text(
                                l10n.bookDetailChapterPages(chapter.pageCount!),
                                style: DesktopType.numeric(skin.text3),
                              ),
                            if (hovered && !current) ...[
                              const SizedBox(width: 8),
                              Icon(
                                DesktopIcons.chevron,
                                size: 14,
                                color: skin.accent,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
          ),
    );
  }
}
