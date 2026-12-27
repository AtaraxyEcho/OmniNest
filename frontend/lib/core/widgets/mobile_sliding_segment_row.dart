import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/core/theme/motion_token.dart';

/// 滑块层的可寻址键：用例与像素测量都靠它定位，不参与视觉表现。
const Key segmentPillKey = ValueKey<String>('omninest.mobile.segment-pill');

/// 分段导航的滑动胶囊行：单层胶囊在段间滑过，位置与宽度同时插值。
///
/// 段宽由标签内容自定（样例 `.segmented` 是 width:max-content），滑块因此必须
/// 先拿到各段真实宽度才能插值，按等分推算会在长标签上错位。宽度按**粗体**标签
/// 度量：段内文字选中时加粗，若按当前字重度量，切换瞬间段宽会跳、滑块跟着抖。
///
/// [page] 是连续档：页签与原生 PageView 同轴时传入页码，滑块跟手移动并在松手后
/// 吸附；为 null 时用隐式动画在段间补间。减弱动效下两者都直接落终态。
///
/// 本行只画"选中滑块 + 段本体"，容器底色与描边由调用点包在外面，这样限宽、
/// 吸顶与横向滚动的取舍仍归各模块页自己管。
class MobileSlidingSegmentRow extends StatelessWidget {
  const MobileSlidingSegmentRow({
    required this.labels,
    required this.selectedIndex,
    required this.onTap,
    required this.pill,
    required this.activeInk,
    required this.idleInk,
    this.page,
    this.gap = 4,
    this.containerPadding = 4,
    this.segmentHeight = 40,
    this.minimumSegmentWidth = 66,
    this.labelPadding = 14,
    this.labelSize = 12,
    this.cornerRadius = 12,
    this.equalSegmentWidth,
    this.idleItemDecoration,
    this.slideDuration,
    this.slideCurve,
    this.hoverColor,
    this.textShadows,
    this.splashless = false,
    this.underlineIndicator = false,
    this.underlineHeight = 2.5,
    super.key,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onTap;

  /// 滑块画法：底色、圆角、投影由调用点给（模块分段与媒体库分段的配方不同）。
  final BoxDecoration pill;
  final Color activeInk;
  final Color idleInk;

  /// 连续档的页码（可含小数），如 PageView 的当前偏移。
  final double? page;

  /// 段间隙：样例 `.segmented` 为 4。
  final double gap;

  /// 容器内衬：样例 `.segmented` 为 4。
  final double containerPadding;

  /// 段高：样例 `.segmented button` 为 40，媒体库分段按触控裁决取 48。
  final double segmentHeight;

  /// 段最小宽度：样例 `.segmented button` 为 66；媒体库分段按标签自定。
  final double minimumSegmentWidth;

  /// 标签左右内衬：样例 14，媒体库分段 16。
  final double labelPadding;
  final double labelSize;
  final double cornerRadius;

  /// 等分档：给定时六段一律取该宽度，不再按标签内容自定。
  ///
  /// 样例 `.segmented` 是 `width: max-content` + `min-width: 66`，手机上段数一多
  /// 就放不下（照片六段实测需要 431dp，可用只有 350dp），此时按内容带等分，
  /// 段宽低于样例的 66。只在调用点确认放不下之后才传值。
  final double? equalSegmentWidth;

  /// 可选未选中段独立底壳（对齐原型 `.mf-segs button:not(.on)` 独立圆角胶囊）。
  /// 绘制在滑块层之下，使滑动胶囊在独立芯片间平滑穿梭。
  final BoxDecoration? idleItemDecoration;

  /// 滑块与文字颜色同步使用的动画时长与曲线（避免滑块到位而文字变色滞后）。
  final Duration? slideDuration;
  final Curve? slideCurve;
  final Color? hoverColor;
  final List<Shadow>? textShadows;

  /// 平板端关闭生硬的 Material 圆形水波纹，改用柔和悬停与按压缩放。
  final bool splashless;

  /// 无外框编辑式底线滑条模式（平板一级 Tab 栏：滑块退为底缘圆头主题细线，精准贴合文字宽度）。
  final bool underlineIndicator;

  /// 底线滑条高度（默认 2.5px）。
  final double underlineHeight;

  /// 计算指定选中段中心在行内的横向偏移，供外层横向滚动容器自动居中（对齐原型 `kit.tsx:useInk`）。
  static double segmentCenterOffset({
    required BuildContext context,
    required List<String> labels,
    required int selectedIndex,
    double gap = 4,
    double containerPadding = 4,
    double minimumSegmentWidth = 66,
    double labelPadding = 14,
    double labelSize = 12,
    double? equalSegmentWidth,
  }) {
    if (labels.isEmpty) return 0;
    final textScaler = MediaQuery.textScalerOf(context);
    final clamped = selectedIndex.clamp(0, labels.length - 1);
    var cursor = containerPadding;
    for (var i = 0; i < labels.length; i++) {
      final width =
          equalSegmentWidth ??
          math.max(
            minimumSegmentWidth,
            _labelExtent(
                  context,
                  labels[i],
                  textScaler,
                  labelSize,
                ).ceilToDouble() +
                labelPadding * 2,
          );
      if (i == clamped) {
        return cursor + width / 2;
      }
      cursor += width + gap;
    }
    return cursor;
  }

  /// 该行按样例内容自适应时的固有宽度，供调用点判断要不要转等分档。
  static double naturalExtent({
    required BuildContext context,
    required List<String> labels,
    double gap = 4,
    double containerPadding = 4,
    double minimumSegmentWidth = 66,
    double labelPadding = 14,
    double labelSize = 12,
  }) {
    final textScaler = MediaQuery.textScalerOf(context);
    var extent = containerPadding * 2 + gap * (labels.length - 1);
    for (final label in labels) {
      extent += math.max(
        minimumSegmentWidth,
        _labelExtent(context, label, textScaler, labelSize).ceilToDouble() +
            labelPadding * 2,
      );
    }
    return extent;
  }

  @override
  Widget build(BuildContext context) {
    // 无段可排时不进入几何计算：`labels.length - 1` 为负会让 clamp 空区间抛错。
    if (labels.isEmpty) {
      return const SizedBox.shrink();
    }
    final textScaler = MediaQuery.textScalerOf(context);
    final forced = equalSegmentWidth;
    final labelWidths = <double>[
      for (final label in labels)
        _labelExtent(context, label, textScaler, labelSize).ceilToDouble(),
    ];
    final widths = <double>[
      if (forced != null)
        for (final _ in labels) forced
      else
        for (var i = 0; i < labels.length; i++)
          math.max(minimumSegmentWidth, labelWidths[i] + labelPadding * 2),
    ];

    final lefts = <double>[];
    var cursor = containerPadding;
    for (final width in widths) {
      lefts.add(cursor);
      cursor += width + gap;
    }

    final last = math.max(0, labels.length - 1);
    final target = selectedIndex.clamp(0, last);
    Rect rectFor(int index) =>
        underlineIndicator
            ? _underlineRect(index, lefts, widths, labelWidths)
            : _segmentRect(index, lefts, widths);
    final Rect pillRect;
    final continuous = page;
    if (continuous != null) {
      final offset = continuous.clamp(0.0, last.toDouble()).toDouble();
      final from = offset.floor().clamp(0, last);
      final to = math.min(from + 1, last);
      pillRect =
          Rect.lerp(rectFor(from), rectFor(to), offset - from) ??
          rectFor(target);
    } else {
      pillRect = rectFor(target);
    }

    final effectiveSlideDuration = MotionToken.reduced(
      context,
      slideDuration ?? MotionToken.pageSwitch,
    );
    final effectiveSlideCurve = slideCurve ?? MobileLayoutTokens.motionCurve;

    return Stack(
      children: [
        if (idleItemDecoration != null)
          Positioned.fill(
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Padding(
                  padding: EdgeInsets.all(containerPadding),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var index = 0; index < labels.length; index++) ...[
                        Container(
                          width: widths[index],
                          height: segmentHeight,
                          decoration: idleItemDecoration,
                        ),
                        if (index != last) SizedBox(width: gap),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        // 滑块在段之下：横向位置由页码或选中段决定，竖向固定在段带上。
        if (continuous != null)
          Positioned(
            key: segmentPillKey,
            left: pillRect.left,
            top: pillRect.top,
            width: pillRect.width,
            height: pillRect.height,
            child: _buildPill(),
          )
        else
          AnimatedPositioned(
            key: segmentPillKey,
            duration: effectiveSlideDuration,
            curve: effectiveSlideCurve,
            left: pillRect.left,
            top: pillRect.top,
            width: pillRect.width,
            height: pillRect.height,
            child: _buildPill(),
          ),
        // 段本体决定整行尺寸：父级可能是纵向列表（无界高度），因此不使用
        // stretch 交叉对齐，也不把行钉死在 Positioned.fill 上。
        Padding(
          padding: EdgeInsets.all(containerPadding),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var index = 0; index < labels.length; index++) ...[
                _MobileSegment(
                  label: labels[index],
                  width: widths[index],
                  height: segmentHeight,
                  selected: index == target,
                  activeInk: activeInk,
                  idleInk: idleInk,
                  labelSize: labelSize,
                  cornerRadius: cornerRadius,
                  colorDuration: effectiveSlideDuration,
                  colorCurve: effectiveSlideCurve,
                  hoverColor: hoverColor,
                  textShadows: textShadows,
                  splashless: splashless,
                  onTap: () => onTap(index),
                ),
                if (index != last) SizedBox(width: gap),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Rect _segmentRect(int index, List<double> lefts, List<double> widths) {
    return Rect.fromLTWH(
      lefts[index],
      containerPadding,
      widths[index],
      segmentHeight,
    );
  }

  Rect _underlineRect(
    int index,
    List<double> lefts,
    List<double> widths,
    List<double> labelWidths,
  ) {
    final barWidth = math
        .max(22.0, labelWidths[index] + 6.0)
        .clamp(0.0, widths[index]);
    final barLeft = lefts[index] + (widths[index] - barWidth) / 2.0;
    final barTop = containerPadding + segmentHeight - underlineHeight;
    return Rect.fromLTWH(barLeft, barTop, barWidth, underlineHeight);
  }

  Widget _buildPill() {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: DecoratedBox(decoration: pill, child: const SizedBox.shrink()),
      ),
    );
  }

  /// 用 TextPainter 量标签占位，与段内 Text 用同一套字号与字重（粗体），
  /// 量出来的宽度即段宽，滑块边界因此与真实排布一致。
  static double _labelExtent(
    BuildContext context,
    String label,
    TextScaler textScaler,
    double labelSize,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(fontSize: labelSize, fontWeight: FontWeight.w700),
      ),
      textDirection: Directionality.of(context),
      textScaler: textScaler,
      maxLines: 1,
    )..layout();
    final extent = painter.width;
    painter.dispose();
    return extent;
  }
}

/// 分段本体：只保留命中区与文字配色，选中底色归滑块层。
///
/// 否则滑块滑过来时会出现两层胶囊叠加，边界处露出一圈深色边。
class _MobileSegment extends StatefulWidget {
  const _MobileSegment({
    required this.label,
    required this.width,
    required this.height,
    required this.selected,
    required this.activeInk,
    required this.idleInk,
    required this.labelSize,
    required this.cornerRadius,
    required this.colorDuration,
    required this.colorCurve,
    required this.onTap,
    this.hoverColor,
    this.textShadows,
    this.splashless = false,
  });

  final String label;
  final double width;
  final double height;
  final bool selected;
  final Color activeInk;
  final Color idleInk;
  final double labelSize;
  final double cornerRadius;
  final Duration colorDuration;
  final Curve colorCurve;
  final Color? hoverColor;
  final List<Shadow>? textShadows;
  final bool splashless;
  final VoidCallback onTap;

  @override
  State<_MobileSegment> createState() => _MobileSegmentState();
}

class _MobileSegmentState extends State<_MobileSegment> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final fg = widget.selected || _hovered ? widget.activeInk : widget.idleInk;
    final pressDuration = MotionToken.reduced(context, MotionToken.fast);
    return Semantics(
      button: true,
      // 样例 `.segmented` 是 role="tablist"，选中态用 aria-selected 而非 aria-checked。
      selected: widget.selected,
      // 不另写 label：子级 Text 已提供名称，重复写会让合并节点的 label 变成 "y\ny"，
      // 读屏把段名播两遍。
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(widget.cornerRadius),
            hoverColor:
                widget.selected ? Colors.transparent : widget.hoverColor,
            splashFactory: widget.splashless ? NoSplash.splashFactory : null,
            highlightColor: widget.splashless ? Colors.transparent : null,
            onHover: (hovered) {
              if (_hovered != hovered) {
                setState(() => _hovered = hovered);
              }
            },
            onHighlightChanged: (pressed) {
              if (widget.splashless && _pressed != pressed) {
                setState(() => _pressed = pressed);
              }
            },
            onTap: widget.onTap,
            child: AnimatedScale(
              scale: widget.splashless && _pressed ? 0.97 : 1.0,
              duration: pressDuration,
              curve: MotionToken.curve,
              child: Center(
                child: AnimatedDefaultTextStyle(
                  duration: widget.colorDuration,
                  curve: MotionToken.curve,
                  style: TextStyle(
                    color: fg,
                    fontSize: widget.labelSize,
                    fontWeight:
                        widget.selected ? FontWeight.w600 : FontWeight.w500,
                    shadows: widget.textShadows,
                  ),
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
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
