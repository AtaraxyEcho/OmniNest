import 'dart:async' show Timer, unawaited;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:omninest/app/desktop/desktop_color_field.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_np_style.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/features/backdrop/backdrop_ui.dart';

// 面板逐值对齐样例 `npstyle.css` 与 `NpStyle.tsx`：这些字号属于视觉规格，
// 不是可换档的语义层级，集中登记避免散落裸数字。
const _npTitleSize = 16.0;
const _npHeadingSize = 11.0;
const _npLabelSize = 12.5;
const _npChipSize = 11.5;
const _npBadgeSize = 12.0;
const _npGlyphSize = 28.0;
const _npCaptionSize = 15.0;

/// Now Playing 外观全高右侧抽屉（对齐新版样例 `NpStyle.tsx` v4 与 `npstyle.css:162-186`）：
/// 宽 `clamp(380px, 30vw, 440px)`，无圆角，左侧 `1px` 细线，三段固定骨架
/// （顶部标题 + `Background / Lyrics` 双 Tab → 中部独立滚动区 → 底部常驻 Reset）。
class DesktopNpStylePanel extends ConsumerStatefulWidget {
  const DesktopNpStylePanel({required this.onClose, this.hueColor, super.key});

  final VoidCallback onClose;
  final Color? hueColor;

  static const _panel = Color(0xEB0C0F13);
  static const _footerBg = Color(0x990C0F13);
  static const _line = Color(0x18FFFFFF);
  static const _line2 = Color(0x28FFFFFF);
  static const _text = Color(0xFFF2F5F4);
  static const _muted = Color(0x99FFFFFF);

  /// `saturate(1.4)` 的 5×4 颜色矩阵。
  static const List<double> _saturate14 = <double>[
    1.3148,
    -0.286,
    -0.0288,
    0,
    0,
    -0.0852,
    1.114,
    -0.0288,
    0,
    0,
    -0.0852,
    -0.286,
    1.3712,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ];

  @override
  ConsumerState<DesktopNpStylePanel> createState() =>
      _DesktopNpStylePanelState();
}

class _DesktopNpStylePanelState extends ConsumerState<DesktopNpStylePanel> {
  int _tab = 0; // 0 = Background, 1 = Lyrics
  int _lyricTarget = 0; // 0 = Current line, 1 = Other lines

  /// 切换歌词颜料编辑目标（当前行 / 其他行），供拆分出的 part 调用。
  void _selectLyricTarget(int value) => setState(() => _lyricTarget = value);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final style = ref.watch(desktopNpStyleProvider);
    final controller = ref.read(desktopNpStyleProvider.notifier);
    final hue = widget.hueColor ?? skin.accent;

    final solidSurface = LowPerfScope.isSolidSurface(context);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final drawerWidth =
        screenWidth <= 440
            ? screenWidth
            : (screenWidth * 0.30).clamp(380.0, 440.0);

    final panelBody = DecoratedBox(
      decoration: BoxDecoration(
        color:
            solidSurface ? const Color(0xFF12171B) : DesktopNpStylePanel._panel,
        border: const Border(
          left: BorderSide(color: DesktopNpStylePanel._line2),
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0xBF000000),
            blurRadius: 70,
            spreadRadius: -20,
            offset: Offset(-12, 0),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 顶部标题栏
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 16, 14, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.desktopNpAppearance,
                    style: DesktopType.panelTitle(
                      DesktopNpStylePanel._text,
                    ).copyWith(
                      fontSize: _npTitleSize,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                DesktopIconButton(
                  icon: DesktopIcons.close,
                  size: 30,
                  iconSize: 16,
                  color: DesktopNpStylePanel._text,
                  onPressed: widget.onClose,
                ),
              ],
            ),
          ),
          // 固定 Background / Lyrics 双 Tab
          Container(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 14),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: DesktopNpStylePanel._line),
              ),
            ),
            child: _DarkSeg(
              labels: <String>[l10n.desktopNpBackground, l10n.desktopNpLyrics],
              index: _tab,
              keyPrefix: 'desktop-np-tab',
              onChanged: (value) => setState(() => _tab = value),
            ),
          ),
          // 中部独立滚动区（Lyrics Tab 顶部吸顶真实 3 行衬线动态预览）
          if (_tab == 1)
            Container(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    const Color(0xF70C0F13),
                    const Color(0xCC0C0F13),
                    const Color(0x000C0F13),
                  ],
                  stops: const <double>[0.0, 0.82, 1.0],
                ),
              ),
              child: _LyricLivePreview(style: style, hueColor: hue),
            ),
          Expanded(
            child: SingleChildScrollView(
              key: ValueKey<int>(_tab),
              padding: EdgeInsets.fromLTRB(22, _tab == 1 ? 6 : 16, 22, 24),
              child:
                  _tab == 0
                      ? _buildBackgroundTab(
                        context,
                        l10n: l10n,
                        hue: hue,
                        style: style,
                        controller: controller,
                      )
                      : _buildLyricsTab(
                        context,
                        l10n: l10n,
                        style: style,
                        controller: controller,
                      ),
            ),
          ),
          // 底部常驻 Reset to default
          Container(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 16),
            decoration: BoxDecoration(
              color:
                  solidSurface
                      ? const Color(0xFF12171B)
                      : DesktopNpStylePanel._footerBg,
              border: const Border(
                top: BorderSide(color: DesktopNpStylePanel._line),
              ),
            ),
            child: DesktopHover(
              builder:
                  (context, hovered) => MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: () => unawaited(controller.reset()),
                      behavior: HitTestBehavior.opaque,
                      child: AnimatedContainer(
                        duration: DesktopMotion.of(context, DesktopMotion.fast),
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(
                            alpha: hovered ? 0.16 : 0.10,
                          ),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: Colors.white.withValues(
                              alpha: hovered ? 0.22 : 0.10,
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              DesktopIcons.retry,
                              size: 14,
                              color: DesktopNpStylePanel._text,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              l10n.desktopNpReset,
                              style: DesktopType.dense(
                                DesktopNpStylePanel._text,
                              ).copyWith(fontSize: _npLabelSize),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
            ),
          ),
        ],
      ),
    );

    return SizedBox(
      width: drawerWidth,
      child: ClipRect(
        child:
            solidSurface
                ? panelBody
                : BackdropFilter.grouped(
                  filterConfig: ImageFilterConfig(
                    ImageFilter.compose(
                      outer: const ColorFilter.matrix(
                        DesktopNpStylePanel._saturate14,
                      ),
                      inner: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
                    ),
                  ),
                  child: panelBody,
                ),
      ),
    );
  }

  Widget _sectionHeading(String text) => Text(
    text.toUpperCase(),
    style: DesktopType.eyebrow(
      Colors.white.withValues(alpha: 0.50),
    ).copyWith(letterSpacing: 1.4, fontSize: _npHeadingSize),
  );

  Widget _fieldLabel(String text) => Text(
    text,
    style: DesktopType.caption(
      DesktopNpStylePanel._text,
    ).copyWith(fontSize: _npLabelSize),
  );

  Widget _toggleRow({
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: DesktopType.caption(
                DesktopNpStylePanel._text,
              ).copyWith(fontSize: _npLabelSize),
            ),
          ),
          _Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }

  Widget _sliderRow({
    required String label,
    required String readout,
    required double value,
    double min = 0,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    final skin = DesktopSkin.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: DesktopType.caption(
                  DesktopNpStylePanel._text,
                ).copyWith(fontSize: _npLabelSize),
              ),
            ),
            Text(
              readout,
              style: DesktopType.numeric(Colors.white.withValues(alpha: 0.55)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        DesktopSlider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          trackColor: Colors.white.withValues(alpha: 0.22),
          fillColor: skin.accent,
          thumbColor: Colors.white,
          thumbAlwaysVisible: true,
          onChanged: onChanged,
        ),
      ],
    );
  }

  String _presetLabel(AppLocalizations l10n, int index) => switch (index) {
    0 => l10n.desktopNpPresetAuto,
    1 => l10n.desktopNpPresetSunset,
    2 => l10n.desktopNpPresetOcean,
    3 => l10n.desktopNpPresetForest,
    4 => l10n.desktopNpPresetRose,
    _ => l10n.desktopNpPresetMono,
  };
}

extension _NpBackgroundTab on _DesktopNpStylePanelState {
  Widget _buildBackgroundTab(
    BuildContext context, {
    required AppLocalizations l10n,
    required Color hue,
    required DesktopNpStyle style,
    required DesktopNpStyleController controller,
  }) {
    final isDynamic =
        style.background == DesktopNpBackground.aurora ||
        style.background == DesktopNpBackground.spectrum ||
        style.background == DesktopNpBackground.library;
    final note = switch (style.background) {
      DesktopNpBackground.library => l10n.desktopNpBgNoteLibrary,
      _ when isDynamic => l10n.desktopNpBgNoteDynamic,
      _ => l10n.desktopNpBgNoteStatic,
    };

    final bgEntries = <MapEntry<DesktopNpBackground, String>>[
      MapEntry(DesktopNpBackground.aurora, l10n.desktopNpAurora),
      MapEntry(DesktopNpBackground.spectrum, l10n.desktopNpSpectrum),
      MapEntry(DesktopNpBackground.library, l10n.desktopNpLibrary),
      MapEntry(DesktopNpBackground.cover, l10n.desktopNpCover),
      MapEntry(DesktopNpBackground.gradient, l10n.desktopNpGradient),
      MapEntry(DesktopNpBackground.plain, l10n.desktopNpPlain),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 6 联风格预设
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < DesktopNpPreset.all.length; i++)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: i == DesktopNpPreset.all.length - 1 ? 0 : 8,
                  ),
                  child: DesktopHover(
                    cursor: SystemMouseCursors.click,
                    builder:
                        (context, hovered) => GestureDetector(
                          onTap: () {
                            final preset = DesktopNpPreset.all[i];
                            unawaited(controller.apply(preset.applyTo(style)));
                          },
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              AnimatedScale(
                                scale: hovered ? 1.05 : 1.0,
                                duration: DesktopMotion.of(
                                  context,
                                  DesktopMotion.fast,
                                ),
                                curve: DesktopMotion.spring,
                                child: AspectRatio(
                                  aspectRatio: 1,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(10),
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: <Color>[
                                          i == 0
                                              ? hue
                                              : DesktopNpPreset.all[i].top,
                                          DesktopNpPreset.all[i].bottom,
                                        ],
                                      ),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: hovered ? 0.36 : 0.18,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                _presetLabel(l10n, i),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: DesktopType.nano(
                                  hovered
                                      ? DesktopNpStylePanel._text
                                      : DesktopNpStylePanel._muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),
        _sectionHeading(l10n.desktopNpBackground),
        const SizedBox(height: 8),
        // 3×2 等宽网格
        for (var row = 0; row < 2; row++) ...[
          if (row > 0) const SizedBox(height: 6),
          Row(
            children: [
              for (var col = 0; col < 3; col++) ...[
                if (col > 0) const SizedBox(width: 6),
                Expanded(
                  child: _GridChoiceButton(
                    label: bgEntries[row * 3 + col].value,
                    selected: style.background == bgEntries[row * 3 + col].key,
                    onTap:
                        () => unawaited(
                          controller.apply(
                            style.copyWith(
                              background: bgEntries[row * 3 + col].key,
                            ),
                          ),
                        ),
                  ),
                ),
              ],
            ],
          ),
        ],
        const SizedBox(height: 8),
        Text(
          note,
          style: DesktopType.nano(
            Colors.white.withValues(alpha: 0.50),
          ).copyWith(height: 1.5),
        ),
        if (style.background == DesktopNpBackground.library) ...[
          const SizedBox(height: 12),
          _WallPicker(
            style: style,
            onSelect: (id) {
              // 严格只更新播放页的 `style.wallId`，不污染全局桌面壁纸。
              unawaited(controller.apply(style.copyWith(wallId: id)));
            },
          ),
        ],
        if (style.background == DesktopNpBackground.gradient) ...[
          const SizedBox(height: 14),
          _toggleRow(
            label: l10n.desktopNpFollowCoverColor,
            value: style.gradAuto,
            onChanged:
                (v) => unawaited(controller.apply(style.copyWith(gradAuto: v))),
          ),
          if (!style.gradAuto) ...[
            const SizedBox(height: 8),
            _fieldLabel(l10n.desktopNpTopColor),
            const SizedBox(height: 6),
            DesktopColorField(
              label: l10n.desktopNpTopColor,
              value: style.gradStart,
              swatches: const <Color>[
                Color(0xFFFF7E5F),
                Color(0xFF2193B0),
                Color(0xFF4F9D3A),
                Color(0xFFE0568A),
                Color(0xFF6F9A93),
                Color(0xFF3C4147),
              ],
              onChanged:
                  (c) =>
                      unawaited(controller.apply(style.copyWith(gradStart: c))),
            ),
            const SizedBox(height: 10),
            _fieldLabel(l10n.desktopNpBottomColor),
            const SizedBox(height: 6),
            DesktopColorField(
              label: l10n.desktopNpBottomColor,
              value: style.gradEnd,
              swatches: const <Color>[
                Color(0xFF3A1C71),
                Color(0xFF0B132B),
                Color(0xFF0A1A10),
                Color(0xFF240D2E),
                Color(0xFF0B1014),
                Color(0xFF080909),
              ],
              onChanged:
                  (c) =>
                      unawaited(controller.apply(style.copyWith(gradEnd: c))),
            ),
          ],
          const SizedBox(height: 10),
          _sliderRow(
            label: l10n.desktopNpGradientDirection,
            readout: '${style.gradAngle.round()}°',
            value: style.gradAngle,
            max: 360,
            onChanged:
                (v) => unawaited(
                  controller.apply(
                    style.copyWith(gradAngle: v.roundToDouble()),
                  ),
                ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _GridChoiceButton(
                  label: l10n.desktopNpDirectionTopToBottom,
                  selected: style.gradAngle.round() == 180,
                  height: 30,
                  onTap:
                      () => unawaited(
                        controller.apply(style.copyWith(gradAngle: 180)),
                      ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _GridChoiceButton(
                  label: l10n.desktopNpDirectionBottomToTop,
                  selected: style.gradAngle.round() == 0,
                  height: 30,
                  onTap:
                      () => unawaited(
                        controller.apply(style.copyWith(gradAngle: 0)),
                      ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _GridChoiceButton(
                  label: l10n.desktopNpDirectionDiagonal,
                  selected: style.gradAngle.round() == 135,
                  height: 30,
                  onTap:
                      () => unawaited(
                        controller.apply(style.copyWith(gradAngle: 135)),
                      ),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 22),
        _sectionHeading(l10n.desktopNpMask),
        const SizedBox(height: 8),
        _sliderRow(
          label: l10n.desktopNpDarkness,
          readout: '${style.mask.round()}%',
          value: style.mask,
          max: 80,
          onChanged:
              (v) => unawaited(
                controller.apply(style.copyWith(mask: v.roundToDouble())),
              ),
        ),
        const SizedBox(height: 8),
        _sliderRow(
          label: l10n.desktopNpBlur,
          readout: '${style.blur.round()}px',
          value: style.blur,
          max: 40,
          onChanged:
              (v) => unawaited(
                controller.apply(style.copyWith(blur: v.roundToDouble())),
              ),
        ),
      ],
    );
  }
}

extension _NpLyricsTab on _DesktopNpStylePanelState {
  Widget _buildLyricsTab(
    BuildContext context, {
    required AppLocalizations l10n,
    required DesktopNpStyle style,
    required DesktopNpStyleController controller,
  }) {
    final sizeLabels = <String>[
      l10n.desktopNpSizeSmall,
      l10n.desktopNpSizeMedium,
      l10n.desktopNpSizeLarge,
    ];
    final activeSizeIndex = desktopNpLyricScales
        .indexWhere((s) => (s - style.lyricScale).abs() < 0.01)
        .clamp(0, 2);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _toggleRow(
          label: l10n.desktopNpWordFill,
          value: style.wordFill,
          onChanged:
              (v) => unawaited(controller.apply(style.copyWith(wordFill: v))),
        ),
        const SizedBox(height: 10),
        // 5 联宽矩形颜料预设卡
        Row(
          children: [
            for (var i = 0; i < DesktopNpPaintPreset.all.length; i++)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: i == DesktopNpPaintPreset.all.length - 1 ? 0 : 8,
                  ),
                  child: GestureDetector(
                    onTap: () {
                      final preset = DesktopNpPaintPreset.all[i];
                      unawaited(
                        controller.apply(
                          style.copyWith(
                            fillAuto: false,
                            fillPaint: preset.paint,
                          ),
                        ),
                      );
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          height: 26,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            gradient:
                                DesktopNpPaintPreset.all[i].paint
                                    .toLinearGradient(),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.18),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          DesktopNpPaintPreset.all[i].name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: DesktopType.nano(DesktopNpStylePanel._muted),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        // Current line / Other lines 分目标切换
        _DarkSeg(
          labels: <String>[l10n.desktopNpCurrentLine, l10n.desktopNpOtherLines],
          index: _lyricTarget,
          small: true,
          onChanged: _selectLyricTarget,
        ),
        const SizedBox(height: 10),
        if (_lyricTarget == 0) ...[
          _toggleRow(
            label: l10n.desktopNpFollowCoverColor,
            value: style.fillAuto,
            onChanged:
                (v) => unawaited(controller.apply(style.copyWith(fillAuto: v))),
          ),
          if (!style.fillAuto) ...[
            const SizedBox(height: 8),
            _PaintEditor(
              paint: style.fillPaint,
              onChanged:
                  (paint) => unawaited(
                    controller.apply(style.copyWith(fillPaint: paint)),
                  ),
            ),
          ],
        ] else ...[
          _PaintEditor(
            paint: style.basePaint,
            onChanged:
                (paint) => unawaited(
                  controller.apply(style.copyWith(basePaint: paint)),
                ),
          ),
          const SizedBox(height: 10),
          _sliderRow(
            label: l10n.desktopNpOtherLinesOpacity,
            readout: '${style.baseOpacity}%',
            value: style.baseOpacity.toDouble(),
            min: 8,
            max: 100,
            onChanged:
                (v) => unawaited(
                  controller.apply(
                    style.copyWith(baseOpacity: v.round().clamp(8, 100)),
                  ),
                ),
          ),
        ],
        const SizedBox(height: 14),
        _fieldLabel(l10n.desktopNpSize),
        const SizedBox(height: 6),
        _DarkSeg(
          labels: sizeLabels,
          index: activeSizeIndex,
          small: true,
          onChanged:
              (idx) => unawaited(
                controller.apply(
                  style.copyWith(lyricScale: desktopNpLyricScales[idx]),
                ),
              ),
        ),
        const SizedBox(height: 12),
        _toggleRow(
          label: l10n.desktopNpGlow,
          value: style.glow,
          onChanged:
              (v) => unawaited(controller.apply(style.copyWith(glow: v))),
        ),
        const SizedBox(height: 10),
        _sliderRow(
          label: l10n.desktopNpTopBottomFade,
          readout: '${style.lyricFade}%',
          value: style.lyricFade.toDouble(),
          max: 40,
          onChanged:
              (v) => unawaited(
                controller.apply(
                  style.copyWith(lyricFade: v.round().clamp(0, 40)),
                ),
              ),
        ),
      ],
    );
  }
}

/// 吸顶真实 3 行衬线歌词动态预览（60ms 循环演示当前 `fillPaint`/`basePaint` 与逐字填充）。
class _LyricLivePreview extends StatefulWidget {
  const _LyricLivePreview({required this.style, required this.hueColor});

  final DesktopNpStyle style;
  final Color hueColor;

  @override
  State<_LyricLivePreview> createState() => _LyricLivePreviewState();
}

class _LyricLivePreviewState extends State<_LyricLivePreview> {
  Timer? _timer;
  final Stopwatch _watch = Stopwatch();
  double _frac = 0.0;

  @override
  void initState() {
    super.initState();
    _watch.start();
    _timer = Timer.periodic(const Duration(milliseconds: 60), (_) {
      if (!mounted) return;
      final cycle = (_watch.elapsedMilliseconds / 3600.0) % 1.25;
      final next = ((cycle / 1.25) * 1.1).clamp(0.0, 1.0);
      if ((next - _frac).abs() > 0.005) {
        setState(() => _frac = next);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _watch.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lines = <String>[
      l10n.desktopNpPreviewLine1,
      l10n.desktopNpPreviewLine2,
      l10n.desktopNpPreviewLine3,
    ];
    final style = widget.style;
    final fillPaint = style.effectiveFillPaint(widget.hueColor);
    final basePaint = style.basePaint;
    final baseOp = (style.baseOpacity / 100.0).clamp(0.08, 1.0);
    final baseTextStyle = DesktopType.sectionTitle(Colors.white).copyWith(
      fontSize: _npCaptionSize,
      height: 1.35,
      fontWeight: FontWeight.w500,
    );

    Widget paintedLine(String text, {required bool isCurrent}) {
      final baseLayer = ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (rect) => basePaint.createShader(rect, opacity: baseOp),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: baseTextStyle,
        ),
      );
      if (!isCurrent) return baseLayer;

      final glowColor = fillPaint.primaryColor.withValues(alpha: 0.55);
      final sungLayer = ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (rect) => fillPaint.createShader(rect),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: baseTextStyle.copyWith(
            shadows:
                style.glow
                    ? <Shadow>[Shadow(color: glowColor, blurRadius: 20)]
                    : null,
          ),
        ),
      );

      if (!style.wordFill) {
        return sungLayer;
      }

      final f = _frac.clamp(0.0, 1.0);
      return Stack(
        children: [
          baseLayer,
          ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (rect) {
              final edge = (f + 0.03).clamp(0.0, 1.0);
              return LinearGradient(
                colors: const <Color>[
                  Colors.white,
                  Colors.white,
                  Colors.transparent,
                  Colors.transparent,
                ],
                stops: <double>[0.0, f, edge, 1.0],
              ).createShader(rect);
            },
            child: sungLayer,
          ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.30),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: DesktopNpStylePanel._line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          paintedLine(lines[0], isCurrent: false),
          const SizedBox(height: 5),
          paintedLine(lines[1], isCurrent: true),
          const SizedBox(height: 5),
          paintedLine(lines[2], isCurrent: false),
        ],
      ),
    );
  }
}

/// 双区颜料编辑器（复刻样例 `PaintEditor`：整行统一 / 上下分区 + `Aa 歌词` 实时着色预览 + ZoneEditor）。
class _PaintEditor extends StatelessWidget {
  const _PaintEditor({required this.paint, required this.onChanged});

  final DesktopNpPaint paint;
  final ValueChanged<DesktopNpPaint> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _SplitModeCard(
                title: l10n.desktopNpWholeLine,
                subtitle: l10n.desktopNpWholeLineSubtitle,
                halves: false,
                selected: !paint.split,
                onTap:
                    () => onChanged(
                      paint.copyWith(split: false, bottom: paint.top),
                    ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SplitModeCard(
                title: l10n.desktopNpHalves,
                subtitle: l10n.desktopNpHalvesSubtitle,
                halves: true,
                selected: paint.split,
                onTap: () => onChanged(paint.copyWith(split: true)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        // `Aa 歌词` 实时着色预览
        Container(
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.30),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: DesktopNpStylePanel._line),
          ),
          child: ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (rect) => paint.createShader(rect),
            child: Text(
              'Aa 歌词',
              style: DesktopType.sectionTitle(Colors.white).copyWith(
                fontSize: _npGlyphSize,
                fontWeight: FontWeight.w600,
                height: 1.15,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (paint.split) ...[
          _ZoneEditor(
            label: l10n.desktopNpUpperHalf,
            zone: paint.top,
            onChanged: (top) => onChanged(paint.copyWith(top: top)),
          ),
          const SizedBox(height: 8),
          _ZoneEditor(
            label: l10n.desktopNpLowerHalf,
            zone: paint.bottom,
            onChanged: (bot) => onChanged(paint.copyWith(bottom: bot)),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.desktopNpSplitPos,
                  style: DesktopType.caption(DesktopNpStylePanel._text),
                ),
              ),
              Text(
                '${paint.splitPos}%',
                style: DesktopType.numeric(
                  Colors.white.withValues(alpha: 0.55),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          DesktopSlider(
            value: paint.splitPos.toDouble(),
            min: 10,
            max: 90,
            trackColor: Colors.white.withValues(alpha: 0.22),
            fillColor: skin.accent,
            thumbColor: Colors.white,
            thumbAlwaysVisible: true,
            onChanged:
                (v) => onChanged(
                  paint.copyWith(splitPos: v.round().clamp(10, 90)),
                ),
          ),
        ] else
          _ZoneEditor(
            label: l10n.desktopNpWholeLyric,
            zone: paint.top,
            onChanged:
                (top) => onChanged(paint.copyWith(top: top, bottom: top)),
          ),
      ],
    );
  }
}

class _ZoneEditor extends StatelessWidget {
  const _ZoneEditor({
    required this.label,
    required this.zone,
    required this.onChanged,
  });

  final String label;
  final DesktopNpZone zone;
  final ValueChanged<DesktopNpZone> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: DesktopNpStylePanel._line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: zone.toLinearGradient(),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.30),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: DesktopType.dense(
                  DesktopNpStylePanel._text,
                ).copyWith(fontSize: _npLabelSize),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _DarkSeg(
            labels: <String>[l10n.desktopNpSolid, l10n.desktopNpGradient],
            index: zone.gradient ? 1 : 0,
            small: true,
            onChanged: (idx) {
              final g = idx == 1;
              onChanged(
                zone.copyWith(gradient: g, end: g ? zone.end : zone.start),
              );
            },
          ),
          const SizedBox(height: 8),
          DesktopColorField(
            label:
                zone.gradient ? l10n.desktopNpStartColor : l10n.desktopNpColor,
            value: zone.start,
            onChanged:
                (c) => onChanged(
                  zone.copyWith(start: c, end: zone.gradient ? zone.end : c),
                ),
          ),
          if (zone.gradient) ...[
            const SizedBox(height: 8),
            DesktopColorField(
              label: l10n.desktopNpEndColor,
              value: zone.end,
              onChanged: (c) => onChanged(zone.copyWith(end: c)),
            ),
          ],
        ],
      ),
    );
  }
}

class _SplitModeCard extends StatelessWidget {
  const _SplitModeCard({
    required this.title,
    required this.subtitle,
    required this.halves,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool halves;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: DesktopMotion.of(context, DesktopMotion.fast),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: selected ? 0.16 : 0.07),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color:
                selected
                    ? Colors.white.withValues(alpha: 0.45)
                    : Colors.transparent,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color:
                      selected
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.65),
                  width: 1.5,
                ),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops:
                      halves ? const <double>[0.5, 0.5] : const <double>[0, 1],
                  colors: <Color>[
                    selected
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.65),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DesktopType.dense(
                      selected
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.80),
                    ).copyWith(
                      fontSize: _npBadgeSize,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DesktopType.nano(
                      Colors.white.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DarkSeg extends StatelessWidget {
  const _DarkSeg({
    required this.labels,
    required this.index,
    required this.onChanged,
    this.small = false,
    this.keyPrefix,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  final bool small;

  /// 段位可寻址前缀（仅测试与无障碍定位使用，避免同屏多组分段键冲突）。
  final String? keyPrefix;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                key:
                    keyPrefix == null
                        ? null
                        : ValueKey<String>('$keyPrefix-$i'),
                onTap: () => onChanged(i),
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: DesktopMotion.of(context, DesktopMotion.fast),
                  padding: EdgeInsets.symmetric(
                    vertical: small ? 5 : 7,
                    horizontal: 8,
                  ),
                  decoration: BoxDecoration(
                    color:
                        i == index
                            ? Colors.white.withValues(alpha: 0.20)
                            : Colors.transparent,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    labels[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: DesktopType.chip(
                      i == index
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.70),
                    ).copyWith(
                      fontSize: small ? 11.5 : 12.5,
                      fontWeight:
                          i == index ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _GridChoiceButton extends StatelessWidget {
  const _GridChoiceButton({
    required this.label,
    required this.selected,
    required this.onTap,
    this.height = 32,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: DesktopMotion.of(context, DesktopMotion.fast),
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: DesktopType.chip(
            selected ? const Color(0xFF0A0C0E) : const Color(0xCCFFFFFF),
          ).copyWith(
            fontSize: _npChipSize,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _Switch extends StatelessWidget {
  const _Switch({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: DesktopMotion.of(context, DesktopMotion.fast),
        width: 38,
        height: 22,
        padding: const EdgeInsets.all(3),
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        decoration: BoxDecoration(
          color: value ? Colors.white : Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: value ? const Color(0xFF0A0C0E) : Colors.white,
          ),
        ),
      ),
    );
  }
}

/// 4 列 16:10 壁纸库选择器（样例 `WallPicker`）：
/// 带动态视频标与选中对勾，点击仅写入 `style.wallId`，绝不污染全局桌面壁纸。
class _WallPicker extends ConsumerWidget {
  const _WallPicker({required this.style, required this.onSelect});

  final DesktopNpStyle style;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(appBackdropControllerProvider).asData?.value;
    final items = state?.backdrops ?? const <AppBackdropAsset>[];
    final current =
        items.where((asset) => asset.id == style.wallId).firstOrNull ??
        items.firstOrNull;
    final selectedId = current?.id;
    final totalCells = items.length + 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: totalCells,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: 16 / 10,
          ),
          itemBuilder: (context, index) {
            if (index == items.length) {
              return GestureDetector(
                onTap:
                    () => unawaited(
                      ref
                          .read(appBackdropControllerProvider.notifier)
                          .addBackdropFiles(),
                    ),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.28),
                      width: 1.2,
                    ),
                    color: Colors.white.withValues(alpha: 0.04),
                  ),
                  child: const Center(
                    child: Icon(
                      DesktopIcons.plus,
                      size: 18,
                      color: DesktopNpStylePanel._muted,
                    ),
                  ),
                ),
              );
            }
            final asset = items[index];
            final selected = asset.id == selectedId;
            final isAnimated =
                asset.mediaType == AppBackdropMediaType.video ||
                asset.mediaType == AppBackdropMediaType.gif;
            return GestureDetector(
              onTap: () => onSelect(asset.id),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(9),
                ),
                foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: selected ? Colors.white : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    BackdropTilePreview(backdrop: asset),
                    if (isAnimated)
                      Positioned(
                        left: 4,
                        bottom: 4,
                        child: Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.black.withValues(alpha: 0.65),
                          ),
                          child: const Icon(
                            DesktopIcons.play,
                            size: 9,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    if (selected)
                      Positioned(
                        right: 4,
                        top: 4,
                        child: Container(
                          width: 16,
                          height: 16,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                          ),
                          child: const Icon(
                            DesktopIcons.check,
                            size: 11,
                            color: Color(0xFF0A0C0E),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              l10n.desktopNpWallEmpty,
              style: DesktopType.caption(DesktopNpStylePanel._muted),
            ),
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                current?.title ?? '—',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DesktopType.caption(DesktopNpStylePanel._muted),
              ),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: () => desktopGo(context, DesktopRoutes.settings),
              child: Text(
                l10n.desktopNpManageLibrary,
                style: DesktopType.caption(DesktopNpStylePanel._text).copyWith(
                  decoration: TextDecoration.underline,
                  decorationColor: Colors.white54,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
