import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/music_chrome_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/widgets/app_slider.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/backdrop/application/app_backdrop_controller.dart';
import 'package:omninest/features/backdrop/domain/app_backdrop.dart';
import 'package:omninest/features/backdrop/backdrop_ui.dart'
    show BackdropTilePreview;
import 'package:omninest/features/music/application/music_visualizer_preset_controller.dart';
import 'package:omninest/features/music/domain/music_visualizer_preset.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_primitives.dart';
import 'package:omninest/features/music/presentation/player/music_immersive_style.dart';
import 'package:omninest/features/music/presentation/player/music_visual_color_picker.dart';

part 'music_appearance_sheet_widgets.dart';

/// 原型 NpStyleSheet：移动播放页的外观抽屉（预览 + 背景/歌词双标签）。
Future<void> showMusicAppearanceSheet(
  BuildContext context, {
  required PortalMusicVisualizerSettings visual,
  required Color followCoverColor,
  String? coverUrl,
  String? coverTitle,
  int initialTab = 0,
  required ValueChanged<PortalMusicVisualizerSettings> onChanged,
}) {
  // 捕获深色 NowPlaying 的环境极性，避免浅色模式下弹出亮白外观抽屉破坏沉浸舞台。
  final ambience = MobileSheetAmbience.capture(context);
  return showMobileModalSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    isDismissible: true,
    enableDrag: true,
    builder:
        (sheetContext) => ambience.wrap(
          MobileSheetSemantics(
            child: MusicAppearanceSheet(
              visual: visual,
              followCoverColor: followCoverColor,
              coverUrl: coverUrl,
              coverTitle: coverTitle,
              initialTab: initialTab,
              onChanged: onChanged,
            ),
          ),
        ),
  );
}

class MusicAppearanceSheet extends ConsumerStatefulWidget {
  const MusicAppearanceSheet({
    required this.visual,
    required this.followCoverColor,
    this.coverUrl,
    this.coverTitle,
    this.initialTab = 0,
    required this.onChanged,
    super.key,
  });

  final PortalMusicVisualizerSettings visual;
  final Color followCoverColor;
  final String? coverUrl;
  final String? coverTitle;
  final int initialTab;
  final ValueChanged<PortalMusicVisualizerSettings> onChanged;

  @override
  ConsumerState<MusicAppearanceSheet> createState() =>
      _MusicAppearanceSheetState();
}

class _MusicAppearanceSheetState extends ConsumerState<MusicAppearanceSheet> {
  late PortalMusicVisualizerSettings _draft = widget.visual;
  late int _tabIndex = widget.initialTab.clamp(0, 1);
  int _colourTarget = 0;

  void _update(PortalMusicVisualizerSettings next) {
    if (!mounted) {
      return;
    }
    setState(() => _draft = next);
    widget.onChanged(next);
    unawaited(() async {
      try {
        await ref
            .read(musicVisualizerPreferencesProvider.notifier)
            .saveVisual(next);
      } on Exception {
        // 保存失败不打断预览；控制器自身会写入失败状态。
      }
    }());
  }

  void _updateLyrics(PortalLyricVisualSettings lyrics) {
    _update(_draft.copyWith(lyrics: lyrics));
  }

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final backdropAssets =
        ref
            .watch(appBackdropControllerProvider)
            .asData
            ?.value
            .backdrops
            .where(
              (asset) =>
                  asset.isSelectable &&
                  asset.mediaType != AppBackdropMediaType.live,
            )
            .toList(growable: false) ??
        const <AppBackdropAsset>[];
    final selectedBackdrop = _selectedBackdrop(backdropAssets);
    final isTablet = isMobileTabletModal(context);
    return Align(
      alignment: isTablet ? Alignment.center : Alignment.bottomCenter,
      heightFactor: 1.0,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: isTablet ? 560 : 520,
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: env.sheetSolid,
            borderRadius: mobileSheetBorderRadius(context),
            border: isTablet ? Border.all(color: env.line13) : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            color: Colors.transparent,
            child: SafeArea(
              top: false,
              bottom: !isTablet,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!isTablet)
                    const MobileSheetDragHandle(topMargin: 10, bottomMargin: 0),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 16, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.musicNowPlayingEyebrow.toUpperCase(),
                                style: TextStyle(
                                  color: env.accentInk,
                                  fontSize: AppTypography.labelMicro,
                                  letterSpacing: 1.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                l10n.musicNpSheetAppearanceTitle,
                                style: TextStyle(
                                  fontFamily: AppTypography.serifFamily,
                                  fontFamilyFallback:
                                      AppTypography.serifFamilyFallback,
                                  color: env.ink,
                                  // ignore: font_size_whitelist
                                  fontSize: 24,
                                  height: 1.1,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox.square(
                          dimension: 48,
                          child: Semantics(
                            button: true,
                            label: l10n.musicClose,
                            child: IconButton(
                              onPressed: () => Navigator.of(context).pop(),
                              style: IconButton.styleFrom(
                                backgroundColor: env.ink.withValues(
                                  alpha: 0.12,
                                ),
                                shape: const CircleBorder(),
                                side: BorderSide(color: env.line10),
                                minimumSize: const Size.square(48),
                              ),
                              icon: OmniIcon(
                                icon: OmniIcons.close,
                                size: 20,
                                color: env.ink,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    child: _buildPreview(context, selectedBackdrop),
                  ),
                  // 原型 `.ap-tabs`：背景 / 歌词双下划线标签，避免单页堆叠过长。
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border(bottom: BorderSide(color: env.line09)),
                      ),
                      child: Row(
                        children: [
                          _AppearanceTabButton(
                            label: l10n.musicNpTabBackground,
                            active: _tabIndex == 0,
                            onTap: () {
                              OmniHaptic.tap();
                              setState(() => _tabIndex = 0);
                            },
                          ),
                          const SizedBox(width: 24),
                          _AppearanceTabButton(
                            label: l10n.musicNpTabLyrics,
                            active: _tabIndex == 1,
                            onTap: () {
                              OmniHaptic.tap();
                              setState(() => _tabIndex = 1);
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                      child:
                          _tabIndex == 0
                              ? _buildBackground(context, backdropAssets)
                              : _buildLyrics(context),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
                    child: SizedBox(
                      height: 46,
                      child: OutlinedButton(
                        onPressed: () {
                          final defaults = PortalMusicVisualizerSettings(
                            lyrics: PortalLyricVisualSettings.defaults,
                            player: PortalGlassPlayerSettings.defaults,
                          );
                          _update(defaults);
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: env.ink,
                          side: BorderSide(color: env.line12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: Text(l10n.musicNpResetDefault),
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

  AppBackdropAsset? _selectedBackdrop(List<AppBackdropAsset> assets) {
    final selectedId = _draft.mobileBackdropAssetId;
    if (selectedId == null) {
      return null;
    }
    for (final asset in assets) {
      if (asset.id == selectedId) {
        return asset;
      }
    }
    return null;
  }

  Widget _buildPreview(
    BuildContext context,
    AppBackdropAsset? selectedBackdrop,
  ) {
    final env = context.env;
    final style = _draft.mobileBackdropStyle;
    return Container(
      height: 120,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: env.line12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: _blurPreview(_buildPreviewBackdrop(selectedBackdrop)),
          ),
          if (style == PortalMobileBackdropStyle.blurCover)
            const Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        MusicChromeColors.coverScrimStart,
                        MusicChromeColors.coverScrimEnd,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (style == PortalMobileBackdropStyle.ambient)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(-0.4, -0.2),
                      radius: 0.9,
                      colors: [
                        env.accent.withValues(alpha: 0.5),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (_draft.mobileBackdropDarkness > 0)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black.withValues(
                  alpha: _draft.mobileBackdropDarkness,
                ),
              ),
            ),
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: _buildPreviewLyrics(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewBackdrop(AppBackdropAsset? selectedBackdrop) {
    final style = _draft.mobileBackdropStyle;
    switch (style) {
      case PortalMobileBackdropStyle.ambient:
      case PortalMobileBackdropStyle.plain:
        return ColoredBox(color: MobileEnvPalette.dark.stageSolid);
      case PortalMobileBackdropStyle.gradient:
        final rad = (_draft.mobileGradientAngle - 90.0) * math.pi / 180.0;
        final dx = math.cos(rad);
        final dy = math.sin(rad);
        final gradColors =
            _draft.mobileGradientFollowCover
                ? <Color>[
                  Color.alphaBlend(
                    widget.followCoverColor.withValues(alpha: 0.48),
                    MobileEnvPalette.dark.stageSolid,
                  ),
                  Color.alphaBlend(
                    widget.followCoverColor.withValues(alpha: 0.14),
                    MobileEnvPalette.dark.stageSolid,
                  ),
                ]
                : <Color>[
                  Color(_draft.mobileGradientTopColor),
                  Color(_draft.mobileGradientBottomColor),
                ];
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(-dx, -dy),
              end: Alignment(dx, dy),
              colors: gradColors,
            ),
          ),
        );
      case PortalMobileBackdropStyle.blurCover:
        final coverUrl = widget.coverUrl;
        if (coverUrl == null || coverUrl.trim().isEmpty) {
          return ColoredBox(color: MobileEnvPalette.dark.stageSolid);
        }
        return MusicDeckArtwork(
          title: widget.coverTitle ?? '',
          imageUrl: coverUrl,
          borderRadius: 0,
        );
      case PortalMobileBackdropStyle.library:
        if (selectedBackdrop == null) {
          return ColoredBox(color: MobileEnvPalette.dark.stageSolid);
        }
        return BackdropTilePreview(
          backdrop: selectedBackdrop,
          maxDecodeWidth: 960,
        );
    }
  }

  Widget _buildPreviewLyrics(BuildContext context) {
    final lyrics = _draft.lyrics;
    final defaults = PortalLyricVisualSettings.defaults;
    final currentPaint =
        lyrics.currentPaint == defaults.currentPaint
            ? LyricPaint.solid(widget.followCoverColor.toARGB32())
            : lyrics.currentPaint;
    final l10n = AppLocalizations.of(context);
    final previewBefore = l10n.musicNpPreviewLineBefore;
    final previewLine = l10n.musicNpPreviewLine;
    final previewAfter = l10n.musicNpPreviewLineAfter;
    final inactiveFontSize =
        AppTypography.bodySmall * (lyrics.fontSizePx / defaults.fontSizePx);
    final currentFontSize =
        AppTypography.headlineSmall * (lyrics.currentFontSizePx / 36);
    final glowColor = Color(currentPaint.primary);

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _previewLyricLine(
          previewBefore,
          paint: lyrics.inactivePaint,
          opacity: lyrics.inactiveOpacity,
          fontSize: inactiveFontSize,
        ),
        const SizedBox(height: 4),
        if (lyrics.wordFillEnabled)
          LayoutBuilder(
            builder: (context, constraints) {
              final lineWidth = constraints.maxWidth;
              return SizedBox(
                width: lineWidth,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    _previewLyricLine(
                      previewLine,
                      paint: lyrics.inactivePaint,
                      opacity: lyrics.inactiveOpacity,
                      fontSize: currentFontSize,
                    ),
                    Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: lineWidth * 0.55,
                      child: ClipRect(
                        child: OverflowBox(
                          alignment: Alignment.centerLeft,
                          minWidth: lineWidth,
                          maxWidth: lineWidth,
                          child: _previewLyricLine(
                            previewLine,
                            paint: currentPaint,
                            fontSize: currentFontSize,
                            glowColor: lyrics.glowEnabled ? glowColor : null,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          )
        else
          _previewLyricLine(
            previewLine,
            paint: currentPaint,
            fontSize: currentFontSize,
            glowColor: lyrics.glowEnabled ? glowColor : null,
          ),
        const SizedBox(height: 4),
        _previewLyricLine(
          previewAfter,
          paint: lyrics.inactivePaint,
          opacity: lyrics.inactiveOpacity,
          fontSize: inactiveFontSize,
        ),
      ],
    );
  }

  Widget _previewLyricLine(
    String text, {
    required LyricPaint paint,
    required double fontSize,
    double opacity = 1,
    Color? glowColor,
  }) {
    final colors = paint.colors
        .map((value) => Color(value))
        .toList(growable: false);
    final solid = colors.isEmpty ? Colors.white : colors.first;
    final shaderColors = colors.length >= 2 ? colors : <Color>[solid, solid];
    return Opacity(
      opacity: opacity.clamp(0.0, 1.0).toDouble(),
      alwaysIncludeSemantics: true,
      child: ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback:
            (bounds) => LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: shaderColors,
            ).createShader(bounds),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: AppTypography.serifFamily,
            fontFamilyFallback: AppTypography.serifFamilyFallback,
            color: Colors.white,
            fontSize: fontSize,
            fontWeight: FontWeight.w500,
            height: 1.3,
            shadows:
                glowColor == null
                    ? null
                    : [
                      Shadow(
                        color: glowColor.withValues(alpha: 0.55),
                        blurRadius: 16,
                      ),
                    ],
          ),
        ),
      ),
    );
  }

  Widget _blurPreview(Widget child) {
    final sigma = _draft.mobileBackdropBlur.clamp(0.0, 12.0);
    if (sigma <= 0) {
      return child;
    }
    return ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
      child: child,
    );
  }

  String _resolvedActivePreset() {
    final preset = _draft.mobileBackdropPreset ?? 'auto';
    if (preset == 'auto') {
      final matchesAuto =
          _draft.mobileBackdropStyle == PortalMobileBackdropStyle.ambient &&
          _draft.mobileGradientFollowCover;
      return matchesAuto ? 'auto' : '';
    }
    final palette = kMusicBackdropPresetColors[preset];
    if (palette == null) {
      return '';
    }
    final matchesNamed =
        _draft.mobileBackdropStyle == PortalMobileBackdropStyle.gradient &&
        !_draft.mobileGradientFollowCover &&
        _draft.mobileGradientTopColor == palette.$1 &&
        _draft.mobileGradientBottomColor == palette.$2;
    return matchesNamed ? preset : '';
  }

  Widget _buildBackground(
    BuildContext context,
    List<AppBackdropAsset> backdropAssets,
  ) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PresetStrip(
          selected: _resolvedActivePreset(),
          onSelected: (name) {
            // 原型预设切换同步重置非活动歌词透明度至 0.32，Auto 同步清零遮罩/模糊并跟随封面色；
            // 具名预设同时同步在读歌词高光色（对齐原型 NowPlaying.tsx:40-44）。
            final presetLyricColor = kMusicBackdropPresetLyricColors[name];
            final nextLyrics = _draft.lyrics.copyWith(
              inactiveOpacity: 0.32,
              currentPaint:
                  name == 'auto'
                      ? PortalLyricVisualSettings.defaults.currentPaint
                      : presetLyricColor != null
                      ? LyricPaint.solid(presetLyricColor)
                      : _draft.lyrics.currentPaint,
            );
            final presetPalette = kMusicBackdropPresetColors[name];
            _update(
              _draft.copyWith(
                preset: name,
                lyrics: nextLyrics,
                mobileBackdropStyle:
                    name == 'auto'
                        ? PortalMobileBackdropStyle.ambient
                        : PortalMobileBackdropStyle.gradient,
                mobileBackdropDarkness:
                    name == 'auto' ? 0 : _draft.mobileBackdropDarkness,
                mobileBackdropBlur:
                    name == 'auto' ? 0 : _draft.mobileBackdropBlur,
                mobileGradientFollowCover: name == 'auto',
                mobileGradientTopColor:
                    name != 'auto' && presetPalette != null
                        ? presetPalette.$1
                        : _draft.mobileGradientTopColor,
                mobileGradientBottomColor:
                    name != 'auto' && presetPalette != null
                        ? presetPalette.$2
                        : _draft.mobileGradientBottomColor,
                mobileGradientAngle:
                    name == 'auto' ? 180.0 : _draft.mobileGradientAngle,
              ),
            );
          },
        ),
        const SizedBox(height: 14),
        _PillSeg<String>(
          title: l10n.musicBackdropStyle,
          options: const [
            'aurora',
            'gradient',
            'blurCover',
            'library',
            'plain',
          ],
          labels: [
            l10n.musicBackdropAmbientGlow,
            l10n.musicBackdropAlbumGradient,
            l10n.musicBackdropBlurCover,
            l10n.musicBackdropWallpaperLibrary,
            l10n.musicBackdropPlain,
          ],
          selected: switch (_draft.mobileBackdropStyle) {
            PortalMobileBackdropStyle.ambient => 'aurora',
            PortalMobileBackdropStyle.gradient => 'gradient',
            PortalMobileBackdropStyle.blurCover => 'blurCover',
            PortalMobileBackdropStyle.library => 'library',
            PortalMobileBackdropStyle.plain => 'plain',
          },
          onSelected:
              (value) => _update(
                _draft.copyWith(
                  mobileBackdropStyle: switch (value) {
                    'aurora' => PortalMobileBackdropStyle.ambient,
                    'gradient' => PortalMobileBackdropStyle.gradient,
                    'blurCover' => PortalMobileBackdropStyle.blurCover,
                    'library' => PortalMobileBackdropStyle.library,
                    _ => PortalMobileBackdropStyle.plain,
                  },
                ),
              ),
        ),
        if (_draft.mobileBackdropStyle == PortalMobileBackdropStyle.gradient)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: _buildGradientControls(context),
          ),
        if (_draft.mobileBackdropStyle == PortalMobileBackdropStyle.library)
          _buildBackdropLibrary(context, backdropAssets),
        const SizedBox(height: 16),
        _Group(
          title: l10n.musicNpMask,
          children: [
            _SliderRow(
              label: l10n.musicBackdropDarkness,
              value: (_draft.mobileBackdropDarkness * 100).round(),
              max: 80,
              unit: '%',
              onChanged:
                  (value) => _update(
                    _draft.copyWith(mobileBackdropDarkness: value / 100),
                  ),
            ),
            _SliderRow(
              label: l10n.musicBackdropBlurRadius,
              value: _draft.mobileBackdropBlur.round(),
              max: 40,
              unit: 'px',
              onChanged:
                  (value) => _update(
                    _draft.copyWith(mobileBackdropBlur: value.toDouble()),
                  ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildGradientControls(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isZh = l10n.localeName.startsWith('zh');
    return _Group(
      title: isZh ? '渐变参数' : 'GRADIENT',
      children: [
        _ToggleRow(
          label: l10n.musicNpFollowCover,
          value: _draft.mobileGradientFollowCover,
          onChanged:
              (follow) =>
                  _update(_draft.copyWith(mobileGradientFollowCover: follow)),
        ),
        if (!_draft.mobileGradientFollowCover) ...[
          _GradientColorRow(
            label: isZh ? '顶部色' : 'Top colour',
            selectedColor: _draft.mobileGradientTopColor,
            onSelected:
                (color) => _update(
                  _draft.copyWith(
                    mobileGradientFollowCover: false,
                    mobileGradientTopColor: color,
                  ),
                ),
          ),
          _GradientColorRow(
            label: isZh ? '底部色' : 'Bottom colour',
            selectedColor: _draft.mobileGradientBottomColor,
            onSelected:
                (color) => _update(
                  _draft.copyWith(
                    mobileGradientFollowCover: false,
                    mobileGradientBottomColor: color,
                  ),
                ),
          ),
        ],
        _SliderRow(
          label: isZh ? '渐变角度' : 'Angle',
          value: _draft.mobileGradientAngle.round().clamp(0, 360),
          min: 0,
          max: 360,
          unit: '°',
          onChanged:
              (angle) => _update(
                _draft.copyWith(mobileGradientAngle: angle.toDouble()),
              ),
        ),
      ],
    );
  }

  Widget _buildBackdropLibrary(
    BuildContext context,
    List<AppBackdropAsset> backdropAssets,
  ) {
    if (backdropAssets.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(
          AppLocalizations.of(context).portalLocalBackdropEmpty,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: context.env.inkMuted,
            fontSize: AppTypography.bodySmall,
          ),
        ),
      );
    }
    final env = context.env;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 4,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
        ),
        itemCount: backdropAssets.length,
        itemBuilder: (context, index) {
          final backdrop = backdropAssets[index];
          final selected = backdrop.id == _draft.mobileBackdropAssetId;
          return Semantics(
            button: true,
            selected: selected,
            label: backdrop.title,
            child: Tooltip(
              message: backdrop.title,
              child: InkWell(
                borderRadius: BorderRadius.circular(13),
                onTap: () {
                  OmniHaptic.tap();
                  _update(
                    _draft.copyWith(
                      mobileBackdropStyle: PortalMobileBackdropStyle.library,
                      mobileBackdropAssetId: backdrop.id,
                    ),
                  );
                },
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: selected ? env.accent : env.line12,
                      width: selected ? 2 : 1,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: BackdropTilePreview(
                        backdrop: backdrop,
                        maxDecodeWidth: 360,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildLyrics(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lyrics = _draft.lyrics;
    final defaultLyrics = PortalLyricVisualSettings.defaults;
    final sizeIndex =
        lyrics.fontSizePx <= 15
            ? 0
            : lyrics.fontSizePx >= 23
            ? 2
            : 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Group(
          children: [
            _ToggleRow(
              label: l10n.musicVisualizerLyricKaraokeFill,
              value: lyrics.wordFillEnabled,
              onChanged:
                  (value) =>
                      _updateLyrics(lyrics.copyWith(wordFillEnabled: value)),
            ),
            _ToggleRow(
              label: l10n.musicVisualizerLyricGlow,
              value: lyrics.glowEnabled,
              onChanged:
                  (value) => _updateLyrics(lyrics.copyWith(glowEnabled: value)),
            ),
            _PillSeg<int>(
              title: l10n.musicNpSize,
              options: const [0, 1, 2],
              labels: [
                l10n.musicNpSizeSmall,
                l10n.musicNpSizeMedium,
                l10n.musicNpSizeLarge,
              ],
              selected: sizeIndex,
              onSelected: (index) {
                final base = switch (index) {
                  0 => 15,
                  2 => 23,
                  _ => 18,
                };
                _updateLyrics(
                  lyrics.copyWith(
                    fontSizePx: base,
                    currentFontSizePx: (base * 30 / 18).round(),
                  ),
                );
              },
            ),
            _SliderRow(
              label: l10n.musicNpFade,
              value: lyrics.fadePercent,
              max: 40,
              unit: '%',
              onChanged:
                  (value) => _updateLyrics(lyrics.copyWith(fadePercent: value)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _PillSeg<int>(
          title: l10n.musicNpColourFor,
          options: const [0, 1],
          labels: [l10n.musicNpCurrentLine, l10n.musicNpOtherLines],
          selected: _colourTarget,
          onSelected: (value) => setState(() => _colourTarget = value),
        ),
        const SizedBox(height: 12),
        _Group(
          children: [
            if (_colourTarget == 0) ...[
              _ToggleRow(
                label: l10n.musicNpFollowCover,
                value: lyrics.currentPaint == defaultLyrics.currentPaint,
                onChanged:
                    (follow) => _updateLyrics(
                      lyrics.copyWith(
                        currentPaint:
                            follow
                                ? defaultLyrics.currentPaint
                                : LyricPaint.solid(
                                  widget.followCoverColor.toARGB32(),
                                ),
                      ),
                    ),
              ),
              if (lyrics.currentPaint != defaultLyrics.currentPaint)
                _ColourRow(
                  label: l10n.desktopNpColor,
                  selected: lyrics.currentPaint,
                  defaultValue: defaultLyrics.currentPaint,
                  onSelected:
                      (paint) =>
                          _updateLyrics(lyrics.copyWith(currentPaint: paint)),
                ),
            ] else ...[
              _ColourRow(
                label: l10n.desktopNpColor,
                selected: lyrics.inactivePaint,
                defaultValue: defaultLyrics.inactivePaint,
                onSelected:
                    (paint) =>
                        _updateLyrics(lyrics.copyWith(inactivePaint: paint)),
              ),
            ],
            if (_colourTarget == 1)
              _SliderRow(
                label: l10n.musicNpOtherOpacity,
                value: (lyrics.inactiveOpacity * 100).round().clamp(8, 100),
                min: 8,
                max: 100,
                unit: '%',
                onChanged:
                    (value) => _updateLyrics(
                      lyrics.copyWith(inactiveOpacity: value / 100),
                    ),
              ),
          ],
        ),
      ],
    );
  }
}
