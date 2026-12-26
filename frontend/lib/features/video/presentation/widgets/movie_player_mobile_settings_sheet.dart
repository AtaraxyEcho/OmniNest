import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/video_colors.dart';
import 'package:omninest/app/theme/mobile_env_accent.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/video/domain/movie_models.dart'
    hide SubtitleTrack;
import 'package:omninest/features/video/presentation/widgets/movie_player_controls.dart';

/// 移动端单张合并播放器设置面板（倍速网格 / 画面比例 / 音轨 / 字幕与字号 / 静音 / 技术信息）。
void showMergedMobileSettingsSheet({
  required BuildContext context,
  required PlaybackPlan plan,
  required double playbackSpeed,
  required List<double> speedOptions,
  required double? currentRatio,
  required bool isFill,
  required String currentRatioLabel,
  required String audioMode,
  required int? activeSubtitleId,
  required double subtitleScale,
  required bool isMuted,
  required void Function(double) onSelectSpeed,
  required void Function(AspectRatioOption) onSelectAspectRatio,
  required VoidCallback? onAudioTap,
  required VoidCallback onSubtitleTap,
  required ValueChanged<double> onSubtitleScaleChanged,
  required VoidCallback onToggleMute,
  required VoidCallback onInfoTap,
  required VoidCallback onClosed,
}) {
  final l10n = AppLocalizations.of(context);
  final aspectOptions = AspectRatioOption.options(context);
  final ambience = MobileSheetAmbience.capture(context);
  unawaited(
    showMobileModalSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      sheetSize: MobileSheetSize.wide,
      useSafeArea: false,
      backgroundColor: Colors.transparent,
      builder:
          (sheetContext) => MobileSheetSemantics(
            child: ambience.wrap(
              _MergedMobileSettingsSheet(
                plan: plan,
                l10n: l10n,
                initialSpeed: playbackSpeed,
                speedOptions: speedOptions,
                initialRatio: currentRatio,
                initialFill: isFill,
                aspectOptions: aspectOptions,
                audioMode: audioMode,
                activeSubtitleId: activeSubtitleId,
                subtitleScale: subtitleScale,
                initialMuted: isMuted,
                onSelectSpeed: onSelectSpeed,
                onSelectAspectRatio: onSelectAspectRatio,
                onAudioTap: onAudioTap,
                onSubtitleTap: onSubtitleTap,
                onSubtitleScaleChanged: onSubtitleScaleChanged,
                onToggleMute: onToggleMute,
                onInfoTap: onInfoTap,
              ),
            ),
          ),
    ).whenComplete(onClosed),
  );
}

class _MergedMobileSettingsSheet extends ConsumerStatefulWidget {
  const _MergedMobileSettingsSheet({
    required this.plan,
    required this.l10n,
    required this.initialSpeed,
    required this.speedOptions,
    required this.initialRatio,
    required this.initialFill,
    required this.aspectOptions,
    required this.audioMode,
    required this.activeSubtitleId,
    required this.subtitleScale,
    required this.initialMuted,
    required this.onSelectSpeed,
    required this.onSelectAspectRatio,
    required this.onAudioTap,
    required this.onSubtitleTap,
    required this.onSubtitleScaleChanged,
    required this.onToggleMute,
    required this.onInfoTap,
  });

  final PlaybackPlan plan;
  final AppLocalizations l10n;
  final double initialSpeed;
  final List<double> speedOptions;
  final double? initialRatio;
  final bool initialFill;
  final List<AspectRatioOption> aspectOptions;
  final String audioMode;
  final int? activeSubtitleId;
  final double subtitleScale;
  final bool initialMuted;
  final void Function(double) onSelectSpeed;
  final void Function(AspectRatioOption) onSelectAspectRatio;
  final VoidCallback? onAudioTap;
  final VoidCallback onSubtitleTap;
  final ValueChanged<double> onSubtitleScaleChanged;
  final VoidCallback onToggleMute;
  final VoidCallback onInfoTap;

  @override
  ConsumerState<_MergedMobileSettingsSheet> createState() =>
      _MergedMobileSettingsSheetState();
}

class _MergedMobileSettingsSheetState
    extends ConsumerState<_MergedMobileSettingsSheet> {
  static const List<({String label, double scale})> _sizePresets = [
    (label: 'S', scale: 0.85),
    (label: 'M', scale: 1.0),
    (label: 'L', scale: 1.2),
  ];

  late double _speed = widget.initialSpeed;
  late double? _ratio = widget.initialRatio;
  late bool _fill = widget.initialFill;
  late bool _muted = widget.initialMuted;
  late double _subScale = widget.subtitleScale;

  bool _isAspectSelected(AspectRatioOption option) {
    if (option.isFill) return _fill;
    if (_fill) return false;
    return option.ratio == null ? _ratio == null : _ratio == option.ratio;
  }

  String _formatSpeed(double speed) {
    return speed.toStringAsFixed(speed == speed.roundToDouble() ? 0 : 2);
  }

  void _closeThen(BuildContext ctx, VoidCallback action) {
    Navigator.pop(ctx);
    WidgetsBinding.instance.addPostFrameCallback((_) => action());
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.videoColors;
    final appearanceAccent = ref.watch(
      desktopAppearanceProvider.select((value) => value.accent),
    );
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final sheetPalette = applyMobileEnvAccent(
      solidSurface ? MobileEnvPalette.darkSolid : MobileEnvPalette.dark,
      appearanceAccent,
    );
    final accent = sheetPalette.accent;
    final l10n = widget.l10n;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.72;

    Widget sectionTitle(String label) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          color: sheetPalette.inkMuted,
          fontSize: AppTypography.labelMicro,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.3,
        ),
      ),
    );

    Widget gridButton({
      required String label,
      required bool selected,
      required VoidCallback onTap,
    }) {
      return Material(
        color:
            selected
                ? accent.withValues(alpha: 0.14)
                : sheetPalette.surfaceTint,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(13),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: selected ? accent : sheetPalette.line09,
              ),
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: selected ? accent : sheetPalette.ink,
                fontSize: AppTypography.bodyMedium,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      );
    }

    final isTablet = isMobileTabletModal(context);
    return Material(
      color: sheetPalette.sheetSolid,
      shape: RoundedRectangleBorder(
        borderRadius: mobileSheetBorderRadius(context),
        side: BorderSide(color: sheetPalette.line09),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!isTablet)
              const MobileSheetDragHandle(topMargin: 10, bottomMargin: 0)
            else
              const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.videoPlay.toUpperCase(),
                          style: TextStyle(
                            color: sheetPalette.inkMuted,
                            fontSize: AppTypography.labelNano,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.4,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.videoPlaybackSettings,
                          style: TextStyle(
                            color: sheetPalette.ink,
                            fontFamily: AppTypography.serifFamily,
                            fontFamilyFallback:
                                AppTypography.serifFamilyFallback,
                            fontSize: AppTypography.headlineSmall,
                            height: 1.15,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: OmniIcon(
                      icon: OmniIcons.close,
                      size: 18,
                      color: sheetPalette.inkMuted,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  18,
                  4,
                  18,
                  16 + MediaQuery.paddingOf(context).bottom,
                ),
                child: Builder(
                  builder: (innerContext) {
                    final isWideSheet =
                        isMobileTabletModal(innerContext) &&
                        MediaQuery.sizeOf(innerContext).width >= 680;
                    final gridDelegate =
                        SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          mainAxisExtent: MobileLayoutTokens.scaleHeight(
                            innerContext,
                            44.0,
                          ),
                        );
                    final speedSection = Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        sectionTitle(l10n.videoPlaybackSpeed),
                        GridView(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate: gridDelegate,
                          children: [
                            for (final speed in widget.speedOptions)
                              gridButton(
                                label: '${_formatSpeed(speed)}x',
                                selected: (_speed - speed).abs() < 0.01,
                                onTap: () {
                                  setState(() => _speed = speed);
                                  widget.onSelectSpeed(speed);
                                },
                              ),
                          ],
                        ),
                      ],
                    );
                    final aspectSection = Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        sectionTitle(l10n.videoAspectRatio),
                        // 360dp 窄屏 5 枚比例钮挤单行会截断文字，改 3 列网格保持宽敞可读。
                        GridView(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate: gridDelegate,
                          children: [
                            for (final option in widget.aspectOptions)
                              gridButton(
                                label: option.label,
                                selected: _isAspectSelected(option),
                                onTap: () {
                                  setState(() {
                                    _ratio = option.ratio;
                                    _fill = option.isFill;
                                  });
                                  widget.onSelectAspectRatio(option);
                                },
                              ),
                          ],
                        ),
                      ],
                    );
                    final subtitleSection = Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        sectionTitle(l10n.videoSubtitle),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            Icons.subtitles_rounded,
                            color: sheetPalette.inkMuted,
                          ),
                          title: Text(
                            l10n.videoSubtitleTrack,
                            style: TextStyle(color: sheetPalette.ink),
                          ),
                          trailing: Text(
                            widget.activeSubtitleId == null
                                ? l10n.videoSubtitlesOff
                                : l10n.videoSubtitlesOn,
                            style: TextStyle(
                              color:
                                  widget.activeSubtitleId == null
                                      ? sheetPalette.inkMuted
                                      : accent,
                            ),
                          ),
                          onTap:
                              () => _closeThen(context, widget.onSubtitleTap),
                        ),
                        Row(
                          children: [
                            Text(
                              Localizations.localeOf(context).languageCode ==
                                      'zh'
                                  ? '字幕大小'
                                  : 'Subtitle size',
                              style: TextStyle(
                                color: sheetPalette.inkMuted,
                                fontSize: AppTypography.bodySmall,
                              ),
                            ),
                            const Spacer(),
                            for (final preset in _sizePresets) ...[
                              if (preset != _sizePresets.first)
                                const SizedBox(width: 6),
                              SizedBox(
                                width: 44,
                                height: 36,
                                child: gridButton(
                                  label: preset.label,
                                  selected:
                                      (_subScale - preset.scale).abs() < 0.05,
                                  onTap: () {
                                    setState(() => _subScale = preset.scale);
                                    widget.onSubtitleScaleChanged(preset.scale);
                                  },
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    );
                    final audioSection = Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (widget.onAudioTap != null) ...[
                          sectionTitle(l10n.coreLanguage),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: OmniIcon(
                              icon: OmniIcons.audio,
                              size: 20,
                              color: sheetPalette.inkMuted,
                            ),
                            title: Text(
                              l10n.coreLanguage,
                              style: TextStyle(color: sheetPalette.ink),
                            ),
                            trailing: Text(
                              isWebPlatform && widget.plan.hasAudioCache
                                  ? (widget.audioMode == 'cached'
                                      ? l10n.videoCompatible
                                      : l10n.videoOriginalAudio)
                                  : l10n.videoSelectLanguage,
                              style: TextStyle(color: sheetPalette.inkMuted),
                            ),
                            onTap:
                                () => _closeThen(context, widget.onAudioTap!),
                          ),
                          const SizedBox(height: 8),
                        ],
                        sectionTitle(l10n.videoAudio),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            _muted
                                ? Icons.volume_off_rounded
                                : Icons.volume_up_rounded,
                            color: _muted ? accent : sheetPalette.inkMuted,
                          ),
                          title: Text(
                            l10n.videoMuteToggle,
                            style: TextStyle(color: sheetPalette.ink),
                          ),
                          trailing: MobilePillSwitch(
                            value: _muted,
                            onChanged: (_) {
                              setState(() => _muted = !_muted);
                              widget.onToggleMute();
                            },
                            trackOn: accent,
                            trackOff: sheetPalette.line15,
                            knobOn: sheetPalette.onButtonInk,
                            knobOff: sheetPalette.ink,
                          ),
                        ),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: OmniIcon(
                            icon: OmniIcons.info,
                            size: 20,
                            color: sheetPalette.inkMuted,
                          ),
                          title: Text(
                            l10n.videoPlaybackInfo,
                            style: TextStyle(color: sheetPalette.ink),
                          ),
                          trailing: OmniIcon(
                            icon: OmniIcons.chevron,
                            size: 16,
                            color: colors.playerControlMuted,
                          ),
                          onTap: () => _closeThen(context, widget.onInfoTap),
                        ),
                      ],
                    );
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (isWideSheet) ...[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: speedSection),
                              const SizedBox(width: 24),
                              Expanded(child: aspectSection),
                            ],
                          ),
                          const SizedBox(height: 20),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: subtitleSection),
                              const SizedBox(width: 24),
                              Expanded(child: audioSection),
                            ],
                          ),
                        ] else ...[
                          speedSection,
                          const SizedBox(height: 18),
                          aspectSection,
                          const SizedBox(height: 18),
                          subtitleSection,
                          const SizedBox(height: 16),
                          audioSection,
                        ],
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
