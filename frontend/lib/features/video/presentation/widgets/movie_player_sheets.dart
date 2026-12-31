import 'dart:async';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/video_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/utils/status_labels.dart';
import 'package:omninest/features/video/domain/movie_models.dart'
    hide SubtitleTrack;
import 'package:omninest/features/video/presentation/widgets/movie_player_controls.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/theme/motion_token.dart';

/// 显示字幕选择面板。
void showSubtitleSheet({
  required BuildContext context,
  required PlaybackPlan plan,
  required int? activeSubtitleId,
  required List<SubtitleTrack> embeddedSubtitles,
  required SubtitleTrack? importedSubtitle,
  required void Function(PlaybackSubtitle) onSelect,
  required void Function(SubtitleTrack) onSelectEmbedded,
  required Future<void> Function() onImport,
  required VoidCallback onDisable,
  required VoidCallback onClosed,
  double subtitleScale = 1.0,
  ValueChanged<double>? onSubtitleScaleChanged,
  double subtitleOffsetSeconds = 0.0,
  ValueChanged<double>? onSubtitleOffsetChanged,
  String subtitleColor = 'white',
  ValueChanged<String>? onSubtitleColorChanged,
  double subtitleBgOpacity = 0.6,
  ValueChanged<double>? onSubtitleBgOpacityChanged,
}) {
  final l10n = AppLocalizations.of(context);
  final items = <Widget>[
    _PlayerChoiceTile(
      icon: Icons.subtitles_off_rounded,
      title: l10n.videoDisableSubtitles,
      selected: activeSubtitleId == null,
      onTap: (panelContext) {
        onDisable();
        Navigator.pop(panelContext);
      },
    ),
  ];
  if (importedSubtitle case final imported?) {
    items.add(
      _PlayerChoiceTile(
        icon: Icons.closed_caption_rounded,
        title: imported.title ?? l10n.videoImportedSubtitle,
        metadata: _TrackMetadata(
          language: imported.language ?? l10n.videoUnknown,
          source: l10n.videoLocalSubtitle,
        ),
        selected: activeSubtitleId == imported.id.hashCode,
        onTap: (panelContext) {
          onSelectEmbedded(imported);
          Navigator.pop(panelContext);
        },
      ),
    );
  }
  for (var index = 0; index < embeddedSubtitles.length; index++) {
    final subtitle = embeddedSubtitles[index];
    items.add(
      _PlayerChoiceTile(
        icon: Icons.subtitles_rounded,
        title: subtitle.title ?? l10n.videoSubtitleTrackNumber(index + 1),
        metadata: _TrackMetadata(
          language: subtitle.language ?? l10n.videoUnknown,
          source: subtitle.codec ?? l10n.videoUnknown,
        ),
        selected: activeSubtitleId == subtitle.id.hashCode,
        onTap: (panelContext) {
          onSelectEmbedded(subtitle);
          Navigator.pop(panelContext);
        },
      ),
    );
  }
  for (final subtitle in plan.subtitles) {
    items.add(
      _PlayerChoiceTile(
        icon: Icons.subtitles_rounded,
        title: subtitle.label,
        metadata: _TrackMetadata(
          language: subtitle.language,
          source: subtitle.isExternal ? l10n.videoExternal : l10n.videoEmbedded,
        ),
        selected: activeSubtitleId == subtitle.id.hashCode,
        onTap: (panelContext) {
          onSelect(subtitle);
          Navigator.pop(panelContext);
        },
      ),
    );
  }

  unawaited(
    _showPlayerPanel(
      context: context,
      title: l10n.videoSubtitleTrack,
      emptyMessage: items.length == 1 ? l10n.videoNoSubtitlesAvailable : null,
      headerAction: Builder(
        builder:
            (panelContext) => Tooltip(
              message: l10n.videoImportSubtitle,
              child: InkWell(
                onTap: () {
                  Navigator.pop(panelContext);
                  unawaited(onImport());
                },
                borderRadius: BorderRadius.circular(8),
                child: SizedBox.square(
                  dimension: 32,
                  child: Icon(
                    Icons.file_open_rounded,
                    size: 16,
                    color: context.videoColors.playerControlMuted,
                  ),
                ),
              ),
            ),
      ),
      footer:
          (onSubtitleScaleChanged == null &&
                  onSubtitleOffsetChanged == null &&
                  onSubtitleColorChanged == null &&
                  onSubtitleBgOpacityChanged == null)
              ? null
              : _SubtitleAppearanceFooter(
                initialScale: subtitleScale,
                onScaleChanged: onSubtitleScaleChanged,
                initialOffsetSeconds: subtitleOffsetSeconds,
                onOffsetChanged: onSubtitleOffsetChanged,
                initialColor: subtitleColor,
                onColorChanged: onSubtitleColorChanged,
                initialBgOpacity: subtitleBgOpacity,
                onBgOpacityChanged: onSubtitleBgOpacityChanged,
              ),
      items: items,
    ).whenComplete(onClosed),
  );
}

/// 显示音轨和 Web 兼容音频模式面板。
void showAudioSheet({
  required BuildContext context,
  required String audioMode,
  required String? audioCodec,
  required bool showStreamModes,
  required List<AudioTrack> audioTracks,
  required String? activeAudioTrackId,
  required void Function(String) onSwitch,
  required void Function(AudioTrack) onSelectTrack,
  required VoidCallback onClosed,
}) {
  final l10n = AppLocalizations.of(context);
  final items = <Widget>[];
  for (var index = 0; index < audioTracks.length; index++) {
    final track = audioTracks[index];
    items.add(
      _PlayerChoiceTile(
        icon: Icons.language_rounded,
        title: track.title ?? l10n.videoLanguageTrackNumber(index + 1),
        metadata: _TrackMetadata(
          language: track.language ?? l10n.videoUnknown,
          source: track.codec ?? l10n.videoUnknown,
        ),
        selected: activeAudioTrackId == track.id,
        onTap: (panelContext) {
          onSelectTrack(track);
          Navigator.pop(panelContext);
        },
      ),
    );
  }
  if (showStreamModes) {
    items.addAll([
      _PlayerChoiceTile(
        icon: Icons.cached_rounded,
        title: l10n.videoCompatibleAudioAac,
        description: l10n.videoCompatibleAudioDesc,
        selected: audioMode == 'cached',
        onTap: (panelContext) {
          onSwitch('cached');
          Navigator.pop(panelContext);
        },
      ),
      _PlayerChoiceTile(
        icon: Icons.high_quality_rounded,
        title: l10n.videoOriginalAudioLabel(audioCodec ?? l10n.videoUnknown),
        description: l10n.videoOriginalAudioDesc,
        selected: audioMode == 'original',
        onTap: (panelContext) {
          onSwitch('original');
          Navigator.pop(panelContext);
        },
      ),
    ]);
  }
  unawaited(
    _showPlayerPanel(
      context: context,
      title: l10n.coreLanguage,
      emptyMessage: items.isEmpty ? l10n.videoNoLanguages : null,
      items: items,
    ).whenComplete(onClosed),
  );
}

/// 显示播放速度面板。
void showSpeedSheet({
  required BuildContext context,
  required double currentSpeed,
  required List<double> speedOptions,
  required void Function(double) onSelect,
  required VoidCallback onClosed,
}) {
  final l10n = AppLocalizations.of(context);
  final items = [
    for (final speed in speedOptions)
      _PlayerChoiceTile(
        icon: Icons.speed_rounded,
        title: '${_formatSpeed(speed)}x',
        selected: speed == currentSpeed,
        onTap: (panelContext) {
          onSelect(speed);
          Navigator.pop(panelContext);
        },
      ),
  ];
  unawaited(
    _showPlayerPanel(
      context: context,
      title: l10n.videoPlaybackSpeed,
      items: items,
    ).whenComplete(onClosed),
  );
}

/// 显示画面比例面板。
void showAspectRatioSheet({
  required BuildContext context,
  required double? currentRatio,
  required bool isFill,
  required void Function(AspectRatioOption) onSelect,
  required VoidCallback onClosed,
}) {
  bool isSelected(AspectRatioOption option) {
    if (option.isFill) {
      return isFill;
    }
    if (isFill) {
      return false;
    }
    return option.ratio == null
        ? currentRatio == null
        : currentRatio == option.ratio;
  }

  final options = AspectRatioOption.options(context);
  final items = [
    for (final option in options)
      _PlayerChoiceTile(
        icon: option.icon,
        title: option.label,
        selected: isSelected(option),
        onTap: (panelContext) {
          onSelect(option);
          Navigator.pop(panelContext);
        },
      ),
  ];
  unawaited(
    _showPlayerPanel(
      context: context,
      title: AppLocalizations.of(context).videoAspectRatio,
      items: items,
    ).whenComplete(onClosed),
  );
}

/// 显示播放器设置入口。
void showSettingsSheet({
  required BuildContext context,
  required PlaybackPlan plan,
  required double playbackSpeed,
  required String currentRatioLabel,
  required String audioMode,
  required int? activeSubtitleId,
  required VoidCallback onSpeedTap,
  required VoidCallback onAspectRatioTap,
  required VoidCallback? onAudioTap,
  required VoidCallback onSubtitleTap,
  required VoidCallback onInfoTap,
  required VoidCallback onClosed,
  bool autoplayNextEpisode = true,
  ValueChanged<bool>? onAutoplayNextChanged,
}) {
  final l10n = AppLocalizations.of(context);
  final items = <Widget>[
    _PlayerNavigationTile(
      icon: Icons.speed_rounded,
      title: l10n.videoPlaybackSpeed,
      value: '${_formatSpeed(playbackSpeed)}x',
      onTap: (panelContext) {
        _closePanelThen(panelContext, onSpeedTap);
      },
    ),
    _PlayerNavigationTile(
      icon: Icons.aspect_ratio_rounded,
      title: l10n.videoAspectRatio,
      value: currentRatioLabel,
      onTap: (panelContext) {
        _closePanelThen(panelContext, onAspectRatioTap);
      },
    ),
  ];
  if (onAudioTap != null) {
    items.add(
      _PlayerNavigationTile(
        icon: Icons.language_rounded,
        title: l10n.coreLanguage,
        value:
            isWebPlatform && plan.hasAudioCache
                ? audioMode == 'cached'
                    ? l10n.videoCompatible
                    : l10n.videoOriginalAudio
                : l10n.videoSelectLanguage,
        onTap: (panelContext) {
          _closePanelThen(panelContext, onAudioTap);
        },
      ),
    );
  }
  items.addAll([
    _PlayerNavigationTile(
      icon: Icons.subtitles_rounded,
      title: l10n.videoSubtitleTrack,
      value:
          activeSubtitleId == null
              ? l10n.videoSubtitlesOff
              : l10n.videoSubtitlesOn,
      onTap: (panelContext) {
        _closePanelThen(panelContext, onSubtitleTap);
      },
    ),
    if (onAutoplayNextChanged != null)
      _PlayerToggleTile(
        icon: Icons.skip_next_rounded,
        title: l10n.videoAutoplayNext,
        initialValue: autoplayNextEpisode,
        onChanged: onAutoplayNextChanged,
      ),
    _PlayerNavigationTile(
      icon: Icons.info_outline_rounded,
      title: l10n.videoPlaybackInfo,
      onTap: (panelContext) {
        _closePanelThen(panelContext, onInfoTap);
      },
    ),
  ]);
  unawaited(
    _showPlayerPanel(
      context: context,
      title: l10n.videoPlaybackSettings,
      items: items,
    ).whenComplete(onClosed),
  );
}

/// 显示播放技术信息。
void showPlaybackInfo({
  required BuildContext context,
  required PlaybackPlan plan,
  required String audioMode,
  required String currentRatioLabel,
  required double volume,
  required bool isMuted,
  required VoidCallback onClosed,
}) {
  final l10n = AppLocalizations.of(context);
  final items = <Widget>[
    InfoRow(label: l10n.videoInfoMode, value: plan.mode),
    InfoRow(
      label: l10n.videoInfoStorageSource,
      value: storageSourceKindLabel(l10n, plan.storageSourceKind),
    ),
    InfoRow(label: l10n.videoInfoContainer, value: plan.container ?? '-'),
    InfoRow(label: l10n.videoInfoVideoCodec, value: plan.videoCodec ?? '-'),
    InfoRow(label: l10n.videoInfoAudioCodec, value: plan.audioCodec ?? '-'),
    if (isWebPlatform && plan.hasAudioCache)
      InfoRow(
        label: l10n.videoInfoAudioSource,
        value:
            audioMode == 'cached'
                ? l10n.videoCompatibleAudioAac
                : l10n.videoOriginalAudioLabel(
                  plan.audioCodec ?? l10n.videoUnknown,
                ),
      ),
    InfoRow(
      label: l10n.videoSubtitleTrack,
      value: l10n.videoInfoSubtitleCount(plan.subtitles.length),
    ),
    InfoRow(label: l10n.videoAspectRatio, value: currentRatioLabel),
    InfoRow(
      label: l10n.videoInfoVolume,
      value:
          isMuted
              ? l10n.videoVolumeMutedValue(volume.round())
              : l10n.videoVolumeValue(volume.round()),
    ),
  ];
  unawaited(
    _showPlayerPanel(
      context: context,
      title: l10n.videoPlaybackInfo,
      items: items,
    ).whenComplete(onClosed),
  );
}

Future<void> _showPlayerPanel({
  required BuildContext context,
  required String title,
  required List<Widget> items,
  Widget? headerAction,
  Widget? footer,
  String? emptyMessage,
}) async {
  final useBottomSheet =
      isMobilePlatform ||
      MobileShellScope.isHosted(context) ||
      MediaQuery.sizeOf(context).width < 700;
  final reducedMotion = MediaQuery.disableAnimationsOf(context);
  Widget builder(BuildContext panelContext) => _PlayerPanelFrame(
    title: title,
    items: items,
    headerAction: headerAction,
    footer: footer,
    emptyMessage: emptyMessage,
    bottomSheet: useBottomSheet,
  );

  if (useBottomSheet) {
    final darkEnv = MobileEnvPalette.dark;
    final darkSheetTheme = Theme.of(context).withEnvPalette(darkEnv);
    await showMobileModalSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      presentation: MobileSheetPresentation.sideDrawer,
      useSafeArea: false,
      backgroundColor: Colors.transparent,
      barrierColor: darkEnv.modalScrim.withValues(alpha: 0.34),
      builder:
          (panelContext) => Theme(
            data: darkSheetTheme,
            child: MobileSheetSemantics(child: builder(panelContext)),
          ),
    );
    return;
  }
  // 桌面端轻量贴底 Popover：无全屏暗遮罩（barrierColor: transparent），紧贴底栏上方弹出。
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.transparent,
    transitionDuration:
        reducedMotion ? Duration.zero : const Duration(milliseconds: 180),
    pageBuilder:
        (context, animation, secondaryAnimation) => SafeArea(
          child: Align(
            alignment: Alignment.bottomRight,
            child: Padding(
              padding: const EdgeInsets.only(right: 28, bottom: 84),
              child: builder(context),
            ),
          ),
        ),
    transitionBuilder:
        (context, animation, secondaryAnimation, child) => FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          ),
          alwaysIncludeSemantics: true,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1.0).animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
            ),
            alignment: Alignment.bottomRight,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.04),
                end: Offset.zero,
              ).animate(
                CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
              ),
              child: child,
            ),
          ),
        ),
  );
}

class _PlayerToggleTile extends StatefulWidget {
  const _PlayerToggleTile({
    required this.icon,
    required this.title,
    required this.initialValue,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final bool initialValue;
  final ValueChanged<bool> onChanged;

  @override
  State<_PlayerToggleTile> createState() => _PlayerToggleTileState();
}

class _PlayerToggleTileState extends State<_PlayerToggleTile> {
  late bool _value = widget.initialValue;

  @override
  Widget build(BuildContext context) {
    final colors = context.videoColors;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          final next = !_value;
          setState(() => _value = next);
          widget.onChanged(next);
        },
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(widget.icon, size: 18, color: colors.playerControlMuted),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.playerControlForeground,
                    fontSize: AppTypography.bodyMedium,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              AnimatedContainer(
                duration: MotionToken.reduced(
                  context,
                  const Duration(milliseconds: 140),
                ),
                width: 34,
                height: 20,
                padding: const EdgeInsets.all(2),
                alignment:
                    _value ? Alignment.centerRight : Alignment.centerLeft,
                decoration: BoxDecoration(
                  color:
                      _value
                          ? colors.playerControlForeground
                          : colors.playerControlHover,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color:
                        _value
                            ? colors.playerPanelSurface
                            : colors.playerControlMuted,
                    shape: BoxShape.circle,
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

class _SubtitleAppearanceFooter extends StatefulWidget {
  const _SubtitleAppearanceFooter({
    required this.initialScale,
    required this.onScaleChanged,
    required this.initialOffsetSeconds,
    required this.onOffsetChanged,
    required this.initialColor,
    required this.onColorChanged,
    required this.initialBgOpacity,
    required this.onBgOpacityChanged,
  });

  final double initialScale;
  final ValueChanged<double>? onScaleChanged;
  final double initialOffsetSeconds;
  final ValueChanged<double>? onOffsetChanged;
  final String initialColor;
  final ValueChanged<String>? onColorChanged;
  final double initialBgOpacity;
  final ValueChanged<double>? onBgOpacityChanged;

  @override
  State<_SubtitleAppearanceFooter> createState() =>
      _SubtitleAppearanceFooterState();
}

class _SubtitleAppearanceFooterState extends State<_SubtitleAppearanceFooter> {
  static const List<({String label, double scale})> _presets = [
    (label: 'S', scale: 0.85),
    (label: 'M', scale: 1.0),
    (label: 'L', scale: 1.2),
  ];

  late double _scale = widget.initialScale;
  late double _offset = widget.initialOffsetSeconds;
  late String _color = widget.initialColor;
  late double _bgOpacity = widget.initialBgOpacity;

  String _formatOffset(double seconds) {
    if (seconds.abs() < 0.05) return '0.0s';
    final prefix = seconds > 0 ? '+' : '';
    return '$prefix${seconds.toStringAsFixed(1)}s';
  }

  void _stepOffset(double delta) {
    final next = ((_offset + delta).clamp(-10.0, 10.0) * 10).round() / 10.0;
    setState(() => _offset = next);
    widget.onOffsetChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.videoColors;
    final l10n = AppLocalizations.of(context);
    final labelStyle = TextStyle(
      color: colors.playerControlMuted,
      fontSize: AppTypography.bodySmall,
      fontWeight: FontWeight.w600,
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: colors.playerControlMuted.withValues(alpha: 0.14),
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.onScaleChanged != null)
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.videoSubtitleSize,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: labelStyle,
                  ),
                ),
                const SizedBox(width: 8),
                for (final preset in _presets) ...[
                  if (preset != _presets.first) const SizedBox(width: 6),
                  _SubtitleOptionChip(
                    label: preset.label,
                    selected: (_scale - preset.scale).abs() < 0.05,
                    onTap: () {
                      setState(() => _scale = preset.scale);
                      widget.onScaleChanged!(preset.scale);
                    },
                  ),
                ],
              ],
            ),
          if (widget.onOffsetChanged != null) ...[
            if (widget.onScaleChanged != null) const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.videoSubtitleOffset,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: labelStyle,
                  ),
                ),
                const SizedBox(width: 8),
                _SubtitleOptionChip(
                  label: '-0.5s',
                  minWidth: 44,
                  selected: false,
                  onTap: () => _stepOffset(-0.5),
                ),
                const SizedBox(width: 6),
                Tooltip(
                  message: l10n.videoSubtitleOffsetReset,
                  child: _SubtitleOptionChip(
                    label: _formatOffset(_offset),
                    minWidth: 48,
                    selected: _offset.abs() >= 0.05,
                    onTap: () {
                      setState(() => _offset = 0.0);
                      widget.onOffsetChanged!(0.0);
                    },
                  ),
                ),
                const SizedBox(width: 6),
                _SubtitleOptionChip(
                  label: '+0.5s',
                  minWidth: 44,
                  selected: false,
                  onTap: () => _stepOffset(0.5),
                ),
              ],
            ),
          ],
          if (widget.onColorChanged != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.videoSubtitleColor,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: labelStyle,
                  ),
                ),
                const SizedBox(width: 8),
                _SubtitleOptionChip(
                  label: l10n.videoSubtitleColorWhite,
                  minWidth: 44,
                  selected: _color != 'yellow',
                  onTap: () {
                    setState(() => _color = 'white');
                    widget.onColorChanged!('white');
                  },
                ),
                const SizedBox(width: 6),
                _SubtitleOptionChip(
                  label: l10n.videoSubtitleColorYellow,
                  minWidth: 44,
                  selected: _color == 'yellow',
                  onTap: () {
                    setState(() => _color = 'yellow');
                    widget.onColorChanged!('yellow');
                  },
                ),
              ],
            ),
          ],
          if (widget.onBgOpacityChanged != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.videoSubtitleBackground,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: labelStyle,
                  ),
                ),
                const SizedBox(width: 8),
                for (final option in [
                  (label: l10n.videoSubtitleBgNone, value: 0.0),
                  (label: l10n.videoSubtitleBgTranslucent, value: 0.6),
                  (label: l10n.videoSubtitleBgSolid, value: 0.9),
                ]) ...[
                  if (option.value != 0.0) const SizedBox(width: 6),
                  _SubtitleOptionChip(
                    label: option.label,
                    minWidth: 42,
                    selected: (_bgOpacity - option.value).abs() < 0.15,
                    onTap: () {
                      setState(() => _bgOpacity = option.value);
                      widget.onBgOpacityChanged!(option.value);
                    },
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SubtitleOptionChip extends StatelessWidget {
  const _SubtitleOptionChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.minWidth = 34,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final double minWidth;

  @override
  Widget build(BuildContext context) {
    final colors = context.videoColors;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: MotionToken.reduced(
          context,
          const Duration(milliseconds: 140),
        ),
        constraints: BoxConstraints(minWidth: minWidth, minHeight: 28),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color:
              selected
                  ? colors.playerControlForeground
                  : colors.playerControlHover,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            color:
                selected
                    ? colors.playerPanelSurface
                    : colors.playerControlForeground,
            fontSize: AppTypography.bodySmall,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _PlayerPanelFrame extends StatelessWidget {
  const _PlayerPanelFrame({
    required this.title,
    required this.items,
    required this.bottomSheet,
    this.headerAction,
    this.footer,
    this.emptyMessage,
  });

  final String title;
  final List<Widget> items;
  final bool bottomSheet;
  final Widget? headerAction;
  final Widget? footer;
  final String? emptyMessage;

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final availableHeight =
        mediaQuery.size.height -
        mediaQuery.padding.vertical -
        mediaQuery.viewInsets.vertical;
    final isTablet = isMobileTabletModal(context);
    final sideDrawer = isMobileSideDrawer(context);
    final maxHeight = math.min(
      bottomSheet ? 640.0 : 440.0,
      availableHeight * (bottomSheet ? 0.82 : 0.65),
    );
    final colors = context.videoColors;
    final panelBody = SafeArea(
      top: false,
      bottom: bottomSheet && !isTablet,
      child: Column(
        mainAxisSize: sideDrawer ? MainAxisSize.max : MainAxisSize.min,
        children: [
          if (bottomSheet)
            const MobileSheetDragHandle(topMargin: 8, bottomMargin: 0),
          SizedBox(
            height: bottomSheet ? 56 : 46,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.playerControlForeground,
                        fontSize:
                            bottomSheet
                                ? AppTypography.titleMedium
                                : AppTypography.bodyLarge,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (headerAction != null) headerAction!,
                  Tooltip(
                    message: AppLocalizations.of(context).videoClose,
                    child: InkWell(
                      onTap: () => Navigator.pop(context),
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox.square(
                        dimension: bottomSheet ? 38 : 30,
                        child: Icon(
                          Icons.close_rounded,
                          size: bottomSheet ? 20 : 16,
                          color: colors.playerControlMuted,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Divider(
            height: 1,
            color: colors.playerControlMuted.withValues(alpha: 0.12),
          ),
          Flexible(
            child:
                emptyMessage != null
                    ? Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        emptyMessage!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: colors.playerControlMuted,
                          fontSize: AppTypography.bodyMedium,
                        ),
                      ),
                    )
                    : ListView.builder(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      itemCount: items.length,
                      itemBuilder: (context, index) => items[index],
                    ),
          ),
          if (footer != null) footer!,
        ],
      ),
    );
    if (bottomSheet) {
      if (sideDrawer) {
        return MobileModalGlassShell(forceDark: true, child: panelBody);
      }
      return Center(
        heightFactor: 1.0,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 540, maxHeight: maxHeight),
          child: MobileModalGlassShell(forceDark: true, child: panelBody),
        ),
      );
    }
    return Material(
      color: colors.playerPanelSurface.withValues(alpha: 0.94),
      elevation: 16,
      shadowColor: Colors.black.withValues(alpha: 0.65),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: colors.playerControlForeground.withValues(alpha: 0.12),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: 260,
          maxWidth: 310,
          maxHeight: maxHeight,
        ),
        child: panelBody,
      ),
    );
  }
}

class _PlayerChoiceTile extends StatelessWidget {
  const _PlayerChoiceTile({
    required this.icon,
    required this.title,
    required this.selected,
    required this.onTap,
    this.metadata,
    this.description,
  });

  final IconData icon;
  final String title;
  final bool selected;
  final void Function(BuildContext) onTap;
  final _TrackMetadata? metadata;
  final String? description;

  @override
  Widget build(BuildContext context) {
    final colors = context.videoColors;
    return InkWell(
      onTap: () => onTap(context),
      hoverColor: colors.playerControlForeground.withValues(alpha: 0.08),
      child: Container(
        constraints: const BoxConstraints(minHeight: 46),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        color:
            selected
                ? colors.playerControlForeground.withValues(alpha: 0.09)
                : Colors.transparent,
        child: Row(
          children: [
            Icon(
              selected ? Icons.check_rounded : icon,
              size: 18,
              color:
                  selected
                      ? colors.playerControlForeground
                      : colors.playerControlMuted,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color:
                          selected
                              ? colors.playerControlForeground
                              : colors.playerControlMuted,
                      fontSize: AppTypography.bodyMedium,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  if (metadata != null) ...[
                    const SizedBox(height: 2),
                    _TrackMetadataLine(metadata: metadata!),
                  ] else if (description != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      description!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.playerControlMuted.withValues(
                          alpha: 0.72,
                        ),
                        fontSize: AppTypography.labelSmall,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlayerNavigationTile extends StatelessWidget {
  const _PlayerNavigationTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.value,
  });

  final IconData icon;
  final String title;
  final String? value;
  final void Function(BuildContext) onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.videoColors;
    return InkWell(
      onTap: () => onTap(context),
      hoverColor: colors.playerControlForeground.withValues(alpha: 0.08),
      child: Container(
        constraints: const BoxConstraints(minHeight: 46),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Row(
          children: [
            Icon(icon, size: 18, color: colors.playerControlMuted),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.playerControlForeground,
                  fontSize: AppTypography.bodyMedium,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 150),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (value != null)
                    Flexible(
                      child: Text(
                        value!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.playerControlMuted,
                          fontSize: AppTypography.bodySmall,
                        ),
                      ),
                    ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: colors.playerControlMuted,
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

class _TrackMetadata {
  const _TrackMetadata({required this.language, required this.source});

  final String language;
  final String source;
}

class _TrackMetadataLine extends StatelessWidget {
  const _TrackMetadataLine({required this.metadata});

  final _TrackMetadata metadata;

  @override
  Widget build(BuildContext context) {
    final colors = context.videoColors;
    return Row(
      children: [
        Flexible(
          child: Text(
            metadata.language,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.playerControlMuted.withValues(alpha: 0.72),
              fontSize: AppTypography.bodySmall,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.playerControlHover,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Text(
                metadata.source,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.playerControlMuted,
                  // ignore: font_size_whitelist
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

String _formatSpeed(double speed) {
  return speed.toStringAsFixed(speed == speed.roundToDouble() ? 0 : 2);
}

void _closePanelThen(BuildContext context, VoidCallback action) {
  Navigator.pop(context);
  WidgetsBinding.instance.addPostFrameCallback((_) => action());
}
