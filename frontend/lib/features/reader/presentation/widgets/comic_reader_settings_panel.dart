import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/core/widgets/app_slider.dart';
import 'package:omninest/features/reader/application/reader_preferences_controller.dart';
import 'package:omninest/features/reader/domain/comic_reader_display_settings.dart';
import 'package:omninest/features/reader/presentation/widgets/comic_reader_view.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_reading_palette.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';
import 'package:omninest/platform/platform_capabilities.dart';

/// 漫画阅读器显示设置面板：采用与电子书 `Aa` 抽屉同源的编辑感卡片与凹槽浮起分段语言，
/// 按「画布外观 → 阅读与方向 → 画面适配与操控 → 视觉舒适与控制」四区紧凑编排，
/// 完整支持浅色纸底 / 深色影院 / 跟随应用三档独立外观与移动/桌面全能力。
class ComicReaderSettingsPanel extends ConsumerWidget {
  const ComicReaderSettingsPanel({
    required this.displaySettings,
    required this.themeSettings,
    required this.onChanged,
    required this.volumeKeyPaging,
    required this.onVolumeKeyPagingChanged,
    this.palette,
    this.pageModeEnabled,
    this.mobile = false,
    this.effectiveRtl,
    this.zoomScale,
    this.onZoomIn,
    this.onZoomOut,
    this.onResetZoom,
    this.quarterTurns,
    this.onRotatePage,
    super.key,
  });

  final ComicReaderDisplaySettings displaySettings;
  final ReaderViewSettings themeSettings;
  final ReaderReadingPalette? palette;
  final ValueChanged<ComicReaderDisplaySettings> onChanged;
  final bool volumeKeyPaging;
  final ValueChanged<bool> onVolumeKeyPagingChanged;

  /// 是否提供翻页模式；null 时跟随平台能力（桌面 Web 与原生支持，手机 Web 不支持）。
  final bool? pageModeEnabled;

  /// 移动壳层：开关换成样例 .env-switch 胶囊（见 [ReaderToggleSwitch]）。
  final bool mobile;

  /// 当前生效的 RTL 状态（含清单默认推导）；为空时取 `displaySettings.rtlOverride ?? false`。
  final bool? effectiveRtl;

  /// 可选缩放倍率与回调；未显式传入时自动联动宿主 `ComicReaderViewState`。
  final double? zoomScale;
  final VoidCallback? onZoomIn;
  final VoidCallback? onZoomOut;
  final VoidCallback? onResetZoom;

  /// 当前页旋转步数与旋转回调；未显式传入时自动联动宿主 `ComicReaderViewState`。
  final int? quarterTurns;
  final VoidCallback? onRotatePage;

  Future<void> _savePreferencePatch(
    WidgetRef ref,
    ComicReaderViewState? hostState,
    Map<String, dynamic> patch,
  ) async {
    if (hostState != null) {
      await hostState.savePreferencePatch(patch);
      return;
    }
    final Map<String, dynamic> current =
        ref.read(readerPreferencesProvider).asData?.value ??
        await ref.read(readerPreferencesProvider.future);
    await ref
        .read(readerPreferencesProvider.notifier)
        .save(
          mergeComicReaderPreferences(
            current: current,
            appliedDisplaySettings: displaySettings,
            patch: patch,
          ),
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final size = MediaQuery.sizeOf(context);
    final supportsSpread = ComicReaderDisplaySettings.supportsSpreadViewport(
      viewportWidth: size.width,
      viewportHeight: size.height,
    );

    final activePalette = palette ?? themeSettings.palette;
    final colors = ReaderPanelColors.resolve(context, activePalette);
    final isLightPanel =
        !colors.isDarkGlass && activePalette.surface.computeLuminance() > 0.35;
    final showPageMode = pageModeEnabled ?? supportsPageMode;
    final isRtl = effectiveRtl ?? displaySettings.rtlOverride ?? false;
    final isPaged = displaySettings.readingMode != 'scroll';
    final effectiveMode =
        !supportsSpread && displaySettings.readingMode == 'book'
            ? 'page'
            : displaySettings.readingMode;
    final effectiveDualPage = displaySettings.resolveDualPage(
      viewportWidth: size.width,
      viewportHeight: size.height,
    );

    final prefsMap = ref.watch(readerPreferencesProvider).asData?.value;
    final comfortSettings =
        prefsMap != null && prefsMap.isNotEmpty
            ? ReaderViewSettings.fromJson(prefsMap)
            : themeSettings;
    final hostState = context.findAncestorStateOfType<ComicReaderViewState>();
    final effectiveZoom =
        isPaged ? (zoomScale ?? hostState?.currentZoomScale ?? 1.0) : 1.0;
    final handleZoomOut = isPaged ? (onZoomOut ?? hostState?.zoomOut) : null;
    final handleZoomIn = isPaged ? (onZoomIn ?? hostState?.zoomIn) : null;
    final handleResetZoom =
        isPaged ? (onResetZoom ?? hostState?.resetZoom) : null;
    final effectiveTurns =
        (quarterTurns ?? hostState?.currentPageQuarterTurns ?? 0) % 4;
    final handleRotatePage = onRotatePage ?? hostState?.rotateCurrentPage;

    final sliderTheme = SliderThemeData(
      trackHeight: 4,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 15),
      activeTrackColor: colors.accent,
      inactiveTrackColor: colors.onSurface.withValues(alpha: 0.14),
      thumbColor: colors.accent,
      overlayColor: colors.accent.withValues(alpha: 0.18),
      activeTickMarkColor: Colors.transparent,
      inactiveTickMarkColor: Colors.transparent,
    );

    final gestureHint =
        effectiveMode == 'book'
            ? l10n.readerComicBookHint
            : isPaged
            ? l10n.readerComicSwipeHint
            : l10n.readerComicScrollHint;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        2,
        20,
        16 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── 1. 画布外观（3 格视觉预览卡：跟随应用 / 浅色纸底 / 深色影院） ──
          _ComicSection(
            first: true,
            colors: colors,
            label: l10n.readerComicCanvasTheme,
            value: switch (displaySettings.canvasTheme) {
              'light' => l10n.readerComicThemeLight,
              'dark' => l10n.readerComicThemeDark,
              _ => l10n.readerComicThemeAuto,
            },
            child: _CanvasThemePicker(
              selectedId: displaySettings.canvasTheme,
              colors: colors,
              onSelected:
                  (id) => onChanged(displaySettings.copyWith(canvasTheme: id)),
            ),
          ),

          // ── 2. 阅读模式与方向 ──
          _ComicSection(
            colors: colors,
            label: l10n.readerReadingMode,
            value:
                isRtl
                    ? l10n.readerComicDirectionRtl
                    : l10n.readerComicDirectionLtr,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showPageMode) ...[
                  _ComicSegmented<String>(
                    value: effectiveMode,
                    colors: colors,
                    isLightPanel: isLightPanel,
                    options: [
                      if (supportsSpread)
                        (
                          'book',
                          l10n.readerModeBook,
                          Icons.auto_stories_outlined,
                        ),
                      ('page', l10n.readerModeSwipe, Icons.swap_horiz_rounded),
                      (
                        'scroll',
                        l10n.readerModeScroll,
                        Icons.view_stream_outlined,
                      ),
                    ],
                    onSelected:
                        (m) =>
                            onChanged(displaySettings.copyWith(readingMode: m)),
                  ),
                  const SizedBox(height: 8),
                ],
                _ComicSegmented<bool>(
                  value: isRtl,
                  colors: colors,
                  isLightPanel: isLightPanel,
                  options: [
                    (false, l10n.readerComicDirectionLtr, null),
                    (true, l10n.readerComicDirectionRtl, null),
                  ],
                  onSelected:
                      (rtl) =>
                          onChanged(displaySettings.copyWith(rtlOverride: rtl)),
                ),
                if (showPageMode && isPaged && supportsSpread) ...[
                  const SizedBox(height: 10),
                  _ToggleRow(
                    icon: Icons.menu_book_outlined,
                    title: l10n.readerComicDualPage,
                    subtitle: l10n.readerComicDualPageHint,
                    value: effectiveDualPage,
                    colors: colors,
                    settings: themeSettings,
                    mobile: mobile,
                    onChanged:
                        (value) => onChanged(
                          displaySettings.copyWith(
                            dualPage: value,
                            dualPageOverride: value,
                          ),
                        ),
                  ),
                  if (effectiveDualPage) ...[
                    const SizedBox(height: 6),
                    _ToggleRow(
                      icon: Icons.compare_arrows_rounded,
                      title:
                          Localizations.localeOf(context).languageCode == 'zh'
                              ? '双页封面偏移 (+1)'
                              : 'Shift spread (+1)',
                      subtitle:
                          Localizations.localeOf(context).languageCode == 'zh'
                              ? '无封面或双扉页漫画对齐左右跨页'
                              : 'Align pairs for coverless manga',
                      value: displaySettings.coverOffset,
                      colors: colors,
                      settings: themeSettings,
                      mobile: mobile,
                      onChanged:
                          (value) => onChanged(
                            displaySettings.copyWith(coverOffset: value),
                          ),
                    ),
                  ],
                ],
              ],
            ),
          ),

          // ── 3. 画面适配与操控（4 档适应 + 缩放与旋转并排） ──
          _ComicSection(
            colors: colors,
            label:
                isPaged
                    ? l10n.readerComicImageFit
                    : l10n.readerComicPageGap(displaySettings.pageGap.round()),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showPageMode && isPaged) ...[
                  // 对齐原型 comic.css:144-148 `.cmx-fit-grid`：2×2 网格让 4 档适配文案
                  // 在 352-360dp 平板侧栏内始终完整显示不截断。
                  _ComicFitGrid(
                    value: displaySettings.imageFit,
                    colors: colors,
                    isLightPanel: isLightPanel,
                    options: [
                      ('contain', l10n.readerComicFitContain),
                      ('fitWidth', l10n.readerComicFitWidth),
                      ('fitHeight', l10n.readerComicFitHeight),
                      ('original', l10n.readerComicFitOriginal),
                    ],
                    onSelected:
                        (fit) =>
                            onChanged(displaySettings.copyWith(imageFit: fit)),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: _ZoomStepperCard(
                          zoomScale: effectiveZoom,
                          colors: colors,
                          isLightPanel: isLightPanel,
                          onZoomOut: handleZoomOut,
                          onResetZoom: handleResetZoom,
                          onZoomIn: handleZoomIn,
                        ),
                      ),
                      if (handleRotatePage != null) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: _RotateActionCard(
                            title: l10n.readerComicRotatePage,
                            turns: effectiveTurns,
                            colors: colors,
                            onTap: handleRotatePage,
                          ),
                        ),
                      ],
                    ],
                  ),
                ] else ...[
                  if (supportsSpread) ...[
                    _ToggleRow(
                      icon: Icons.fit_screen_outlined,
                      title: l10n.readerComicFullWidth,
                      subtitle: l10n.readerComicFullWidthHint,
                      value: displaySettings.fullWidth,
                      colors: colors,
                      settings: themeSettings,
                      mobile: mobile,
                      onChanged:
                          (value) => onChanged(
                            displaySettings.copyWith(fullWidth: value),
                          ),
                    ),
                    if (!displaySettings.fullWidth) ...[
                      const SizedBox(height: 8),
                      _CompactSliderRow(
                        icon: Icons.width_normal_rounded,
                        label: l10n.readerComicContentWidth(
                          displaySettings.contentWidth.round(),
                        ),
                        valueLabel: '${displaySettings.contentWidth.round()}px',
                        value: displaySettings.contentWidth,
                        min: 480,
                        max: 1440,
                        divisions: 12,
                        sliderTheme: sliderTheme,
                        colors: colors,
                        onChanged:
                            (v) => onChanged(
                              displaySettings.copyWith(contentWidth: v),
                            ),
                      ),
                    ],
                    const SizedBox(height: 6),
                  ],
                  _CompactSliderRow(
                    icon: Icons.view_day_outlined,
                    label: l10n.readerComicPageGap(
                      displaySettings.pageGap.round(),
                    ),
                    valueLabel: '${displaySettings.pageGap.round()}px',
                    value: displaySettings.pageGap,
                    min: 0,
                    max: 24,
                    divisions: 12,
                    sliderTheme: sliderTheme,
                    colors: colors,
                    onChanged:
                        (v) => onChanged(displaySettings.copyWith(pageGap: v)),
                  ),
                  if (handleRotatePage != null) ...[
                    const SizedBox(height: 8),
                    _RotateActionCard(
                      title: l10n.readerComicRotatePage,
                      turns: effectiveTurns,
                      colors: colors,
                      onTap: handleRotatePage,
                    ),
                  ],
                ],
              ],
            ),
          ),

          // ── 4. 视觉舒适与控制 ──
          _ComicSection(
            colors: colors,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _CompactSliderRow(
                  icon: Icons.light_mode_outlined,
                  label: l10n.readerBrightness,
                  valueLabel: '${comfortSettings.brightness}%',
                  value: comfortSettings.brightness.clamp(30, 100).toDouble(),
                  min: 30,
                  max: 100,
                  divisions: 14,
                  sliderTheme: sliderTheme,
                  colors: colors,
                  onChanged:
                      (v) => unawaited(
                        _savePreferencePatch(ref, hostState, {
                          'brightness': v.round(),
                        }),
                      ),
                ),
                const SizedBox(height: 6),
                _CompactSliderRow(
                  icon: Icons.wb_twilight_rounded,
                  label: l10n.readerWarmth,
                  valueLabel: '${comfortSettings.warmth}%',
                  value: comfortSettings.warmth.clamp(0, 60).toDouble(),
                  min: 0,
                  max: 60,
                  divisions: 12,
                  sliderTheme: sliderTheme,
                  colors: colors,
                  onChanged:
                      (v) => unawaited(
                        _savePreferencePatch(ref, hostState, {
                          'warmth': v.round(),
                        }),
                      ),
                ),
                if (PlatformCapabilities.current()
                    .supportsVolumeKeyPageTurn) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Divider(height: 1, color: colors.line),
                  ),
                  _ToggleRow(
                    icon: Icons.volume_up_rounded,
                    title: l10n.readerVolumeKeyPaging,
                    value: volumeKeyPaging,
                    colors: colors,
                    settings: themeSettings,
                    mobile: mobile,
                    onChanged: onVolumeKeyPagingChanged,
                  ),
                ],
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: colors.cardSurface,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: colors.line),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Icon(
                          Icons.touch_app_outlined,
                          size: 14,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          gestureHint,
                          style: TextStyle(
                            color: colors.onSurfaceVariant,
                            fontSize: AppTypography.labelSmall,
                            height: 1.38,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ComicSection extends StatelessWidget {
  const _ComicSection({
    required this.colors,
    required this.child,
    this.label,
    this.value,
    this.first = false,
  });

  final ReaderPanelColors colors;
  final Widget child;
  final String? label;
  final String? value;
  final bool first;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration:
          first
              ? null
              : BoxDecoration(
                border: Border(top: BorderSide(color: colors.line)),
              ),
      padding: EdgeInsets.fromLTRB(0, first ? 4 : 11, 0, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (label != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label!,
                      style: TextStyle(
                        color: colors.onSurface,
                        fontSize: AppTypography.labelSmall,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (value != null)
                    Text(
                      value!,
                      style: TextStyle(
                        color: colors.accent,
                        fontSize: AppTypography.labelMicro,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                ],
              ),
            ),
          child,
        ],
      ),
    );
  }
}

/// 同源电子书 `Aa` 抽屉的高级凹槽浮起分段条（告别廉价荧光色块）。
class _ComicSegmented<T> extends StatelessWidget {
  const _ComicSegmented({
    required this.value,
    required this.colors,
    required this.isLightPanel,
    required this.options,
    required this.onSelected,
    this.dense = false,
  });

  final T value;
  final ReaderPanelColors colors;
  final bool isLightPanel;
  final List<(T, String, IconData?)> options;
  final ValueChanged<T> onSelected;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.controlFill,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const SizedBox(width: 3),
            Expanded(
              child: _ComicSegmentItem(
                label: options[i].$2,
                icon: options[i].$3,
                selected: value == options[i].$1,
                colors: colors,
                isLightPanel: isLightPanel,
                dense: dense,
                onTap: () => onSelected(options[i].$1),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ComicSegmentItem extends StatelessWidget {
  const _ComicSegmentItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.colors,
    required this.isLightPanel,
    required this.dense,
    required this.onTap,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final ReaderPanelColors colors;
  final bool isLightPanel;
  final bool dense;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: MotionToken.reduced(context, MotionToken.fast),
          constraints: const BoxConstraints(minHeight: 35),
          padding: EdgeInsets.symmetric(horizontal: dense ? 4 : 8, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? colors.controlActiveFill : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: selected ? Border.all(color: colors.line) : null,
            boxShadow:
                selected && isLightPanel
                    ? [
                      BoxShadow(
                        color: colors.onSurface.withValues(alpha: 0.06),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ]
                    : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 14,
                  color: selected ? colors.accent : colors.onSurfaceVariant,
                ),
                const SizedBox(width: 5),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color:
                        selected ? colors.onSurface : colors.onSurfaceVariant,
                    fontSize:
                        dense
                            ? AppTypography.labelNano
                            : AppTypography.labelMicro,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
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

class _ZoomStepperCard extends StatelessWidget {
  const _ZoomStepperCard({
    required this.zoomScale,
    required this.colors,
    required this.isLightPanel,
    required this.onZoomOut,
    required this.onResetZoom,
    required this.onZoomIn,
  });

  final double zoomScale;
  final ReaderPanelColors colors;
  final bool isLightPanel;
  final VoidCallback? onZoomOut;
  final VoidCallback? onResetZoom;
  final VoidCallback? onZoomIn;

  @override
  Widget build(BuildContext context) {
    final percent = (zoomScale * 100).round();
    final enabled = onZoomIn != null && onZoomOut != null;
    final zoomed = zoomScale > 1.02;
    return Container(
      height: 40,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.controlFill,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        children: [
          _StepperIconBtn(
            icon: Icons.remove_rounded,
            color: colors.onSurface,
            onTap: enabled && zoomScale > 1.01 ? onZoomOut : null,
          ),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: enabled ? onResetZoom : null,
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: zoomed ? colors.controlActiveFill : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  border: zoomed ? Border.all(color: colors.line) : null,
                  boxShadow:
                      zoomed && isLightPanel
                          ? [
                            BoxShadow(
                              color: colors.onSurface.withValues(alpha: 0.05),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                          ]
                          : null,
                ),
                child: Text(
                  '$percent%',
                  style: TextStyle(
                    color: zoomed ? colors.accent : colors.onSurface,
                    fontSize: AppTypography.bodySmall,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ),
          _StepperIconBtn(
            icon: Icons.add_rounded,
            color: colors.onSurface,
            onTap: enabled && zoomScale < 3.95 ? onZoomIn : null,
          ),
        ],
      ),
    );
  }
}

class _StepperIconBtn extends StatelessWidget {
  const _StepperIconBtn({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: 34,
        height: 34,
        child: Icon(
          icon,
          size: 16,
          color:
              onTap == null
                  ? color.withValues(alpha: 0.28)
                  : color.withValues(alpha: 0.86),
        ),
      ),
    );
  }
}

class _RotateActionCard extends StatelessWidget {
  const _RotateActionCard({
    required this.title,
    required this.turns,
    required this.colors,
    required this.onTap,
  });

  final String title;
  final int turns;
  final ReaderPanelColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final active = turns != 0;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: MotionToken.reduced(context, MotionToken.fast),
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: active ? colors.accentSoft : colors.controlFill,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color:
                active
                    ? colors.accent.withValues(alpha: 0.45)
                    : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.rotate_right_rounded,
              size: 16,
              color: active ? colors.accent : colors.onSurface,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                active ? '${turns * 90}°' : title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: active ? colors.accent : colors.onSurface,
                  fontSize: AppTypography.labelMicro,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactSliderRow extends StatelessWidget {
  const _CompactSliderRow({
    required this.icon,
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.sliderTheme,
    required this.colors,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final SliderThemeData sliderTheme;
  final ReaderPanelColors colors;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Icon(icon, size: 15, color: colors.onSurfaceVariant),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: colors.onSurface,
                  fontSize: AppTypography.labelSmall,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              valueLabel,
              style: TextStyle(
                color: colors.accent,
                fontSize: AppTypography.labelMicro,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        SizedBox(
          height: 32,
          child: SliderTheme(
            data: sliderTheme,
            child: AppSlider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              divisions: divisions,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.colors,
    required this.settings,
    required this.mobile,
    required this.onChanged,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ReaderPanelColors colors;
  final ReaderViewSettings settings;
  final bool mobile;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!value),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Row(
          children: [
            Icon(icon, size: 18, color: colors.onSurfaceVariant),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: colors.onSurface,
                      fontSize: AppTypography.bodyMedium,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: AppTypography.labelSmall,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            ReaderToggleSwitch(
              settings: settings,
              mobile: mobile,
              value: value,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

/// 2×2 画面适配网格（原型 comic.css:144-148 `.cmx-fit-grid`），
/// 避免 4 项中文/英文适配标签在 352–360dp 侧栏单行挤压省略。
class _ComicFitGrid extends StatelessWidget {
  const _ComicFitGrid({
    required this.value,
    required this.colors,
    required this.isLightPanel,
    required this.options,
    required this.onSelected,
  });

  final String value;
  final ReaderPanelColors colors;
  final bool isLightPanel;
  final List<(String, String)> options;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final trackFill =
        isLightPanel
            ? colors.onSurface.withValues(alpha: 0.065)
            : Colors.white.withValues(alpha: 0.06);
    final activeFill =
        isLightPanel
            ? colors.cardSurface
            : Colors.white.withValues(alpha: 0.16);
    final activeBorder =
        isLightPanel
            ? colors.accent.withValues(alpha: 0.55)
            : Colors.white.withValues(alpha: 0.22);

    Widget buildCell((String, String) item) {
      final (id, label) = item;
      final selected = value == id;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onSelected(id),
            child: AnimatedContainer(
              duration: MotionToken.reduced(context, MotionToken.fast),
              curve: MotionToken.curve,
              height: 36,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: selected ? activeFill : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: selected ? activeBorder : Colors.transparent,
                ),
                boxShadow:
                    selected && isLightPanel
                        ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.07),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ]
                        : null,
              ),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color:
                      selected
                          ? (isLightPanel ? colors.accent : colors.onSurface)
                          : colors.onSurfaceVariant,
                  fontSize: AppTypography.labelSmall,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: trackFill,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: colors.line),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              buildCell(options[0]),
              const SizedBox(width: 4),
              buildCell(options[1]),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              buildCell(options[2]),
              const SizedBox(width: 4),
              buildCell(options[3]),
            ],
          ),
        ],
      ),
    );
  }
}

/// 漫画画布外观 3 格视觉预览卡（跟随应用 / 浅色纸底 / 深色影院）。
class _CanvasThemePicker extends StatelessWidget {
  const _CanvasThemePicker({
    required this.selectedId,
    required this.colors,
    required this.onSelected,
  });

  final String selectedId;
  final ReaderPanelColors colors;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final options = <(String, String)>[
      ('auto', l10n.readerComicThemeAuto),
      ('light', l10n.readerComicThemeLight),
      ('dark', l10n.readerComicThemeDark),
    ];
    return Row(
      children: [
        for (var i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: _CanvasThemeCard(
              id: options[i].$1,
              label: options[i].$2,
              selected: selectedId == options[i].$1,
              colors: colors,
              onTap: () => onSelected(options[i].$1),
            ),
          ),
        ],
      ],
    );
  }
}

class _CanvasThemeCard extends StatelessWidget {
  const _CanvasThemeCard({
    required this.id,
    required this.label,
    required this.selected,
    required this.colors,
    required this.onTap,
  });

  final String id;
  final String label;
  final bool selected;
  final ReaderPanelColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final lightBg = ReaderReadingPalette.comicLight.surface;
    final lightInk = ReaderReadingPalette.comicLight.onSurface;
    final darkBg = ReaderReadingPalette.dark.surface;
    final darkInk = ReaderReadingPalette.dark.onSurface;

    Widget buildPreview() {
      if (id == 'auto') {
        return ClipRRect(
          borderRadius: BorderRadius.circular(11),
          child: Row(
            children: [
              Expanded(
                child: ColoredBox(
                  color: lightBg,
                  child: Center(
                    child: _MiniMangaPanelGlyph(
                      frameColor: lightInk.withValues(alpha: 0.22),
                      fillColor: lightInk.withValues(alpha: 0.08),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: ColoredBox(
                  color: darkBg,
                  child: Center(
                    child: _MiniMangaPanelGlyph(
                      frameColor: darkInk.withValues(alpha: 0.28),
                      fillColor: darkInk.withValues(alpha: 0.10),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      }
      final isLight = id == 'light';
      final bg = isLight ? lightBg : darkBg;
      final ink = isLight ? lightInk : darkInk;
      return ColoredBox(
        color: bg,
        child: Center(
          child: _MiniMangaPanelGlyph(
            frameColor: ink.withValues(alpha: isLight ? 0.24 : 0.30),
            fillColor: ink.withValues(alpha: isLight ? 0.07 : 0.10),
            doublePanel: true,
          ),
        ),
      );
    }

    return Semantics(
      label: label,
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnimatedContainer(
              duration: MotionToken.reduced(context, MotionToken.fast),
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: selected ? colors.accent : colors.line,
                  width: selected ? 2 : 1,
                ),
                boxShadow:
                    selected
                        ? [
                          BoxShadow(
                            color: colors.accentSoft,
                            spreadRadius: 2.5,
                          ),
                        ]
                        : null,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: buildPreview(),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: selected ? colors.accent : colors.onSurfaceVariant,
                fontSize: AppTypography.labelSmall,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 漫画分格小缩略图徽章，用于在外观预览卡中直观区分漫画纸底与深色影院。
class _MiniMangaPanelGlyph extends StatelessWidget {
  const _MiniMangaPanelGlyph({
    required this.frameColor,
    required this.fillColor,
    this.doublePanel = false,
  });

  final Color frameColor;
  final Color fillColor;
  final bool doublePanel;

  @override
  Widget build(BuildContext context) {
    final width = doublePanel ? 34.0 : 18.0;
    return Container(
      width: width,
      height: 24,
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: frameColor, width: 1),
      ),
      child: Column(
        children: [
          Expanded(
            flex: 3,
            child: Row(
              children: [
                Expanded(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(color: frameColor, width: 0.8),
                      borderRadius: BorderRadius.circular(1.5),
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
                if (doublePanel) ...[
                  const SizedBox(width: 2),
                  Expanded(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(color: frameColor, width: 0.8),
                        borderRadius: BorderRadius.circular(1.5),
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 2),
          Expanded(
            flex: 2,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: frameColor, width: 0.8),
                borderRadius: BorderRadius.circular(1.5),
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ],
      ),
    );
  }
}
