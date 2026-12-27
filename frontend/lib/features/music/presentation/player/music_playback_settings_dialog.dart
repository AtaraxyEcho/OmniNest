import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/music_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/application/music_local_preferences_controller.dart';
import 'package:omninest/features/music/application/music_playback_session.dart';
import 'package:omninest/features/music/application/music_sleep_timer_controller.dart';
import 'package:omninest/features/music/application/music_platform_library_controller.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_primitives.dart';
import 'package:omninest/core/widgets/app_slider.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';

/// 弹出播放设置底部抽屉：定时关闭、播放倍速与在线音质。
Future<void> showMusicPlaybackSettingsDialog(
  BuildContext context,
  WidgetRef ref, {
  VoidCallback? onManageSources,
}) {
  final ambience = MobileSheetAmbience.capture(context);
  return showMobileModalSheet<void>(
    context: context,
    isScrollControlled: true,
    presentation: MobileSheetPresentation.sideDrawer,
    backgroundColor: Colors.transparent,
    builder:
        (context) => ambience.wrap(
          MobileSheetSemantics(
            child: MusicPlaybackSettingsSheet(onManageSources: onManageSources),
          ),
        ),
  );
}

/// 后端约定的在线音质等级从高到低的排序。
const Map<String, int> _musicQualityOrder = <String, int>{
  'jymaster': 0,
  'jyeffect': 1,
  'sky': 2,
  'dolby': 3,
  'hires': 4,
  'lossless': 5,
  'exhigh': 6,
  'higher': 7,
  'standard': 8,
};

const List<String> _fallbackQualityLevels = <String>[
  'hires',
  'lossless',
  'exhigh',
  'higher',
  'standard',
];

String musicQualityLabel(AppLocalizations l10n, String level) {
  return switch (level) {
    'jymaster' => l10n.musicQualityJymaster,
    'jyeffect' => l10n.musicQualityJyeffect,
    'sky' => l10n.musicQualitySky,
    'dolby' => l10n.musicQualityDolby,
    'hires' => l10n.musicQualityHires,
    'lossless' => l10n.musicQualityLossless,
    'exhigh' => l10n.musicQualityExhigh,
    'higher' => l10n.musicQualityHigher,
    'standard' => l10n.musicQualityStandard,
    _ => level,
  };
}

const List<Duration> _sleepPresets = <Duration>[
  Duration(minutes: 15),
  Duration(minutes: 30),
  Duration(minutes: 60),
  Duration(minutes: 90),
];

const List<double> _speedPresets = <double>[0.75, 1.0, 1.25, 1.5, 2.0];

class MusicPlaybackSettingsSheet extends ConsumerStatefulWidget {
  const MusicPlaybackSettingsSheet({this.onManageSources, super.key});

  /// 音乐模块页头把音源/账号管理折叠进播放设置，保持样例只有两颗顶栏按钮。
  final VoidCallback? onManageSources;

  @override
  ConsumerState<MusicPlaybackSettingsSheet> createState() =>
      _MusicPlaybackSettingsSheetState();
}

class _MusicPlaybackSettingsSheetState
    extends ConsumerState<MusicPlaybackSettingsSheet> {
  double _speed = 1.0;
  bool _speedLoading = true;

  @override
  void initState() {
    super.initState();
    ref
        .read(musicLocalPreferencesControllerProvider.notifier)
        .loadPlaybackSpeed()
        .then((value) {
          if (mounted) {
            setState(() {
              _speed = value;
              _speedLoading = false;
            });
          }
        });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hosted = MobileShellScope.isHosted(context);
    final env = context.env;
    final colors = context.musicColors;
    final ink = hosted ? env.ink : colors.onSurface;
    final muted = hosted ? env.inkMuted : colors.onSurfaceVariant;
    final outline = hosted ? env.line09 : colors.outline;
    final timer = ref.watch(musicSleepTimerControllerProvider);
    final currentQuality =
        ref.watch(musicLocalPreferencesControllerProvider).asData?.value ??
        'exhigh';
    final availableQualities = _availableQualities();
    final qualityLevels = _sortedQualityLevels(availableQualities);
    final sheetBody = Column(
      mainAxisSize: hosted ? MainAxisSize.min : MainAxisSize.max,
      children: [
        if (hosted) ...[
          const MobileSheetDragHandle(topMargin: 10, bottomMargin: 2),
          MobileSheetTitleBar(
            eyebrow: l10n.moduleMusicTitle,
            title: l10n.musicPlaybackSettings,
            padding: const EdgeInsets.fromLTRB(20, 4, 14, 4),
          ),
        ] else ...[
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 2),
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: muted.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 12, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.musicPlaybackSettings,
                    style: TextStyle(
                      color: ink,
                      fontSize: AppTypography.titleMedium,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.musicClose,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, size: 19),
                ),
              ],
            ),
          ),
        ],
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Divider(color: outline, height: 1),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (hosted) _HostedPlaybackCoreControls(),
                _SettingsSection(
                  icon: Icons.nightlight_round,
                  title: l10n.musicSleepTimer,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _SettingsChip(
                            label: l10n.musicSleepOffShort,
                            selected:
                                timer.remaining == null &&
                                !timer.stopAfterCurrentTrack,
                            onTap:
                                () =>
                                    ref
                                        .read(
                                          musicSleepTimerControllerProvider
                                              .notifier,
                                        )
                                        .cancel(),
                          ),
                          for (final preset in _sleepPresets)
                            _SettingsChip(
                              label: l10n.musicSleepMinutes(preset.inMinutes),
                              // 定时开始 1 秒后 remaining 即变为 29m59s（inMinutes=29），
                              // 改用向上取整分钟区间匹配避免激活态 1 秒后失亮。
                              selected:
                                  timer.remaining != null &&
                                  ((timer.remaining!.inSeconds + 59) ~/ 60) ==
                                      preset.inMinutes,
                              onTap:
                                  () => ref
                                      .read(
                                        musicSleepTimerControllerProvider
                                            .notifier,
                                      )
                                      .start(preset),
                            ),
                          _SettingsChip(
                            label: l10n.musicSleepAfterCurrentTrack,
                            selected: timer.stopAfterCurrentTrack,
                            onTap:
                                () =>
                                    ref
                                        .read(
                                          musicSleepTimerControllerProvider
                                              .notifier,
                                        )
                                        .toggleStopAfterCurrentTrack(),
                          ),
                        ],
                      ),
                      if (timer.remaining != null) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Icon(Icons.timer_rounded, size: 15, color: muted),
                            const SizedBox(width: 6),
                            Text(
                              l10n.musicSleepRemaining(
                                timer.remaining!.inMinutes,
                                timer.remaining!.inSeconds % 60,
                              ),
                              style: TextStyle(
                                color: muted,
                                fontSize: AppTypography.bodySmall,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const Spacer(),
                            TextButton(
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                              onPressed:
                                  () =>
                                      ref
                                          .read(
                                            musicSleepTimerControllerProvider
                                                .notifier,
                                          )
                                          .cancel(),
                              child: Text(l10n.musicSleepOff),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                _SettingsSection(
                  icon: Icons.speed_rounded,
                  title: l10n.musicPlaybackSpeed,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_speedLoading)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final preset in _speedPresets)
                              _SettingsChip(
                                label: '${_formatSpeed(preset)}x',
                                selected: (_speed - preset).abs() < 0.001,
                                onTap: () {
                                  ref
                                      .read(
                                        musicLocalPreferencesControllerProvider
                                            .notifier,
                                      )
                                      .setPlaybackSpeed(preset);
                                  setState(() => _speed = preset);
                                },
                              ),
                          ],
                        ),
                      const SizedBox(height: 10),
                      Text(
                        l10n.musicSpeedApplyHint,
                        style: TextStyle(
                          color: muted,
                          fontSize: AppTypography.labelSmall,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                _SettingsSection(
                  icon: Icons.high_quality_rounded,
                  title: l10n.musicQualityTitle,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.musicQualityHint,
                        style: TextStyle(
                          color: muted,
                          fontSize: AppTypography.labelSmall,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final level in qualityLevels)
                            _SettingsChip(
                              label: musicQualityLabel(l10n, level),
                              selected: level == currentQuality,
                              onTap:
                                  availableQualities.isEmpty ||
                                          availableQualities.contains(level)
                                      ? () => ref
                                          .read(
                                            musicLocalPreferencesControllerProvider
                                                .notifier,
                                          )
                                          .setOnlineQuality(level)
                                      : () {},
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (widget.onManageSources != null) ...[
          Divider(color: outline, height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
              leading: OmniIcon(icon: OmniIcons.cloud, size: 20, color: ink),
              title: Text(
                l10n.musicSourcesAndAccounts,
                style: TextStyle(
                  color: ink,
                  fontSize: AppTypography.bodyMedium,
                  fontWeight: FontWeight.w500,
                ),
              ),
              trailing: OmniIcon(
                icon: OmniIcons.chevron,
                size: 18,
                color: muted,
              ),
              onTap: () {
                Navigator.of(context).pop();
                widget.onManageSources!();
              },
            ),
          ),
        ],
      ],
    );

    if (hosted) {
      if (isMobileSideDrawer(context)) {
        return MobileModalGlassShell(child: sheetBody);
      }
      final maxH = MediaQuery.sizeOf(context).height * 0.78;
      if (isMobileTabletModal(context)) {
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxH),
          child: MobileModalGlassShell(child: sheetBody),
        );
      }
      return Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1.0,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 540, maxHeight: maxH),
          child: MobileModalGlassShell(
            child: SafeArea(top: false, child: sheetBody),
          ),
        ),
      );
    }

    return FractionallySizedBox(
      heightFactor: 0.62,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: MusicDeckGlass(
            opacity: 0.42,
            blur: 20,
            borderRadius: 14,
            padding: EdgeInsets.zero,
            child: sheetBody,
          ),
        ),
      ),
    );
  }

  /// 已连接平台能力位的并集；为空时回退到全档位（后端有降级探测兜底）。
  Set<String> _availableQualities() {
    final connected =
        ref
            .read(musicPlatformLibraryProvider)
            .asData
            ?.value
            .connectedStatuses ??
        const [];
    return <String>{
      for (final status in connected) ...status.capabilities.qualityLevels,
    };
  }

  List<String> _sortedQualityLevels(Set<String> available) {
    final levels =
        available.isEmpty
            ? List<String>.of(_fallbackQualityLevels)
            : available.toList();
    levels.sort(
      (a, b) =>
          (_musicQualityOrder[a] ?? 99).compareTo(_musicQualityOrder[b] ?? 99),
    );
    return levels;
  }

  String _formatSpeed(double speed) {
    return speed == speed.roundToDouble()
        ? speed.toInt().toString()
        : speed.toStringAsFixed(2);
  }
}

/// 设置分区：带图标的标题与内容。
class _SettingsSection extends StatelessWidget {
  const _SettingsSection({
    required this.icon,
    required this.title,
    required this.child,
  });

  final IconData icon;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final hosted = MobileShellScope.isHosted(context);
    final env = context.env;
    final colors = context.musicColors;
    final ink = hosted ? env.ink : colors.onSurface;
    final muted = hosted ? env.inkMuted : colors.onSurfaceVariant;
    if (hosted) {
      // 托管玻璃抽屉采用发丝线 + 轻量眉标分组，消除「弹窗框套卡片框再套芯片框」的三层冗余描边。
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: TextStyle(
              color: env.inkMuted,
              fontSize: AppTypography.labelFloor,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: muted),
            const SizedBox(width: 7),
            Text(
              title,
              style: TextStyle(
                color: ink,
                fontSize: AppTypography.bodyMedium,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        child,
      ],
    );
  }
}

/// 设置选项圆角标签，替代默认 ChoiceChip 的密集描边风格。
class _SettingsChip extends StatelessWidget {
  const _SettingsChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hosted = MobileShellScope.isHosted(context);
    final env = context.env;
    final colors = context.musicColors;
    final bg =
        hosted
            ? (selected ? env.accent : env.surfaceTint)
            : (selected
                ? colors.primary.withValues(alpha: 0.18)
                : colors.surfaceContainerHigh.withValues(alpha: 0.45));
    final borderColor =
        hosted
            ? (selected ? Colors.transparent : env.line09)
            : (selected
                ? colors.primary.withValues(alpha: 0.65)
                : colors.outline.withValues(alpha: 0.35));
    final fg =
        hosted
            ? (selected ? env.onAccent : env.ink)
            : (selected ? colors.primary : colors.onSurface);
    return InkWell(
      borderRadius: BorderRadius.circular(hosted ? 999 : 9),
      onTap: () {
        OmniHaptic.tap();
        onTap();
      },
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: hosted ? 16 : 13,
          vertical: hosted ? 9 : 7,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(hosted ? 999 : 9),
          border: Border.all(color: borderColor),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: fg,
            fontSize: AppTypography.bodySmall,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

/// 托管态播放设置补齐原型核心控制组：播放顺序 / 音量与静音 / 壁纸库入口（App.tsx:905-937）。
class _HostedPlaybackCoreControls extends ConsumerStatefulWidget {
  const _HostedPlaybackCoreControls();

  @override
  ConsumerState<_HostedPlaybackCoreControls> createState() =>
      _HostedPlaybackCoreControlsState();
}

class _HostedPlaybackCoreControlsState
    extends ConsumerState<_HostedPlaybackCoreControls> {
  double? _localVolume;
  double _lastNonZeroVolume = 80.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final center = ref.watch(musicCenterControllerProvider).asData?.value;
    final controller = ref.read(musicCenterControllerProvider.notifier);
    final player = ref.watch(musicPlaybackSessionProvider).player;
    final playMode = center?.playMode ?? MusicPlayMode.sequential;
    final volumePct =
        (_localVolume ?? player.state.volume).clamp(0.0, 100.0).toDouble();
    final muted = volumePct <= 1.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SettingsSection(
          icon: Icons.repeat_rounded,
          title: isZh ? '播放顺序' : 'Play order',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _SettingsChip(
                label: isZh ? '顺序播放' : 'Order',
                selected: playMode == MusicPlayMode.sequential,
                onTap: () => controller.setPlayMode(MusicPlayMode.sequential),
              ),
              _SettingsChip(
                label: isZh ? '列表循环' : 'Loop all',
                selected: playMode == MusicPlayMode.repeatAll,
                onTap: () => controller.setPlayMode(MusicPlayMode.repeatAll),
              ),
              _SettingsChip(
                label: isZh ? '随机播放' : 'Shuffle',
                selected: playMode == MusicPlayMode.shuffle,
                onTap: () => controller.setPlayMode(MusicPlayMode.shuffle),
              ),
              _SettingsChip(
                label: isZh ? '单曲循环' : 'Repeat one',
                selected: playMode == MusicPlayMode.repeatOne,
                onTap: () => controller.setPlayMode(MusicPlayMode.repeatOne),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _SettingsSection(
          icon: muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
          title:
              isZh
                  ? '音量 · ${volumePct.round()}%'
                  : 'Volume · ${volumePct.round()}%',
          child: Row(
            children: [
              MobileGlassIconButton(
                tooltip:
                    isZh
                        ? (muted ? '取消静音' : '静音')
                        : (muted ? 'Unmute' : 'Mute'),
                icon:
                    muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                iconSize: 18,
                onPressed: () {
                  final double next;
                  if (muted) {
                    next = _lastNonZeroVolume > 0 ? _lastNonZeroVolume : 80.0;
                  } else {
                    _lastNonZeroVolume = volumePct > 0 ? volumePct : 80.0;
                    next = 0.0;
                  }
                  setState(() => _localVolume = next);
                  player.setVolume(next);
                },
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppSlider(
                  value: volumePct / 100.0,
                  activeColor: env.accent,
                  inactiveColor: env.line15,
                  onChanged: (value) {
                    final next = value * 100.0;
                    setState(() => _localVolume = next);
                    player.setVolume(next);
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Divider(color: env.line09, height: 1),
        const SizedBox(height: 12),
        MobileFeatureListRow(
          icon: OmniIcons.image,
          title: l10n.desktopBackdropLibrary,
          detail: isZh ? '背景与动态氛围' : 'Wallpapers & ambience',
          showChevron: true,
          onTap: () {
            Navigator.of(context).pop();
            context.push('/profile?section=backdrop');
          },
        ),
        const SizedBox(height: 12),
        Divider(color: env.line09, height: 1),
        const SizedBox(height: 18),
      ],
    );
  }
}
