import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/desktop/desktop_backdrop_contrast.dart';
import 'package:omninest/app/desktop/desktop_backdrop_scope.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/app_slider.dart';
import 'package:omninest/core/widgets/mobile_appearance_options.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/features/backdrop/application/app_backdrop_controller.dart';
import 'package:omninest/features/backdrop/domain/app_backdrop.dart';

/// 移动端与移动环境抽屉共用的显示控制，所有写入复用桌面设置控制器。
class MobileBackdropControls extends ConsumerWidget {
  const MobileBackdropControls({
    this.showEnableToggle = true,
    this.wrapInCard = false,
    super.key,
  });

  /// 背景库页已在顶部预览卡片承载主开关时设为 false，避免重复开关。
  final bool showEnableToggle;

  /// 为 true 时以原型 `.m-card` 圆角卡片和发丝线包裹全部呈现项。
  final bool wrapInCard;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final settings = ref.watch(
      appBackdropControllerProvider.select(
        (async) => async.asData?.value.settings,
      ),
    );
    if (settings == null) return const SizedBox.shrink();
    final controller = ref.read(appBackdropControllerProvider.notifier);
    final scope = ref.watch(desktopBackdropScopeProvider);
    final contrast = ref.watch(desktopBackdropAdaptiveContrastProvider);
    final effectiveFit =
        settings.fit == AppBackdropFit.contain
            ? AppBackdropFit.contain
            : AppBackdropFit.cover;
    final rows = <Widget>[
      if (showEnableToggle)
        _MobileBackdropToggle(
          icon: Icons.wallpaper_rounded,
          label: l10n.portalLocalBackdropEnable,
          subtitle:
              settings.enabled
                  ? l10n.desktopBackdropUseOn
                  : l10n.desktopBackdropUseOff,
          value: settings.enabled,
          onChanged: controller.setEnabled,
        ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.desktopBackdropApplyTo,
              style: TextStyle(
                color: env.ink,
                fontSize: AppTypography.titleSmall,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.desktopBackdropApplyDesc,
              style: TextStyle(
                color: env.inkMuted,
                fontSize: AppTypography.bodySmall,
              ),
            ),
            const SizedBox(height: 10),
            MobileAppearanceOptions<DesktopBackdropScope>(
              columns: 2,
              values: DesktopBackdropScope.values,
              selected: scope,
              semanticLabel: l10n.desktopBackdropApplyTo,
              labelBuilder:
                  (value) =>
                      value == DesktopBackdropScope.everywhere
                          ? l10n.desktopBackdropEverywhere
                          : l10n.desktopBackdropHomeMusic,
              onSelected:
                  (value) => unawaited(
                    ref
                        .read(desktopBackdropScopeProvider.notifier)
                        .select(value),
                  ),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _MobileBackdropLabel(l10n.portalLocalBackdropFit),
            const SizedBox(height: 8),
            // 对齐原型 Backdrop.tsx：移动端仅保留「填充 / 适应」两档。
            MobileAppearanceOptions<AppBackdropFit>(
              columns: 2,
              values: const [AppBackdropFit.cover, AppBackdropFit.contain],
              selected: effectiveFit,
              semanticLabel: l10n.portalLocalBackdropFit,
              labelBuilder:
                  (value) => switch (value) {
                    AppBackdropFit.cover => l10n.portalLocalBackdropFitCover,
                    AppBackdropFit.contain =>
                      l10n.portalLocalBackdropFitContain,
                    AppBackdropFit.fill => l10n.portalLocalBackdropFitCover,
                  },
              onSelected: (value) => unawaited(controller.setFit(value)),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _MobileBackdropLabel(l10n.portalLocalBackdropAlignment),
            const SizedBox(height: 8),
            MobileAppearanceOptions<AppBackdropAlignment>(
              columns: 3,
              values: AppBackdropAlignment.values,
              selected: settings.alignment,
              semanticLabel: l10n.portalLocalBackdropAlignment,
              labelBuilder:
                  (value) => switch (value) {
                    AppBackdropAlignment.top =>
                      l10n.portalLocalBackdropAlignTop,
                    AppBackdropAlignment.center =>
                      l10n.portalLocalBackdropAlignCenter,
                    AppBackdropAlignment.bottom =>
                      l10n.portalLocalBackdropAlignBottom,
                  },
              onSelected: (value) => unawaited(controller.setAlignment(value)),
            ),
          ],
        ),
      ),
      _MobileBackdropSlider(
        label: l10n.portalLocalBackdropDim,
        value: settings.dimAmount * 100,
        max: 85,
        valueLabel: '${(settings.dimAmount * 100).round()}%',
        onChanged: (value) => unawaited(controller.setDimAmount(value / 100)),
      ),
      _MobileBackdropToggle(
        icon: Icons.contrast_rounded,
        label: l10n.desktopSettingsAdaptiveContrast,
        subtitle: l10n.desktopSettingsAdaptiveContrastDesc,
        value: contrast,
        onChanged:
            ref
                .read(desktopBackdropAdaptiveContrastProvider.notifier)
                .setEnabled,
      ),
      _MobileBackdropSlider(
        label: l10n.portalLocalBackdropBlur,
        value: settings.blurAmount,
        max: 24,
        valueLabel: '${settings.blurAmount.round()}px',
        onChanged: controller.setBlurAmount,
      ),
      _MobileBackdropToggle(
        icon: settings.videoMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
        label:
            Localizations.localeOf(context).languageCode == 'zh'
                ? '视频背景声音'
                : 'Video backdrop sound',
        subtitle: '',
        value: !settings.videoMuted,
        onChanged: (soundOn) => unawaited(controller.setVideoMuted(!soundOn)),
      ),
      _MobileBackdropToggle(
        icon: Icons.devices_other_rounded,
        label: l10n.portalLocalBackdropSeparateDevices,
        subtitle: l10n.portalLocalBackdropSeparateDevicesHint,
        value: settings.separateDeviceBackdrops,
        onChanged: controller.setDeviceSeparation,
      ),
      InkWell(
        onTap: () => unawaited(_reset(context, ref)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.restart_alt_rounded, size: 18, color: env.accentInk),
              const SizedBox(width: 8),
              Text(
                l10n.desktopBackdropReset,
                style: TextStyle(
                  color: env.accentInk,
                  fontSize: AppTypography.titleSmall,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    ];

    if (wrapInCard) {
      return MobileSettingsGroupCard(
        title: l10n.desktopBackdropPresentation,
        children: rows,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.desktopBackdropPresentation,
          style: TextStyle(
            color: env.ink,
            fontSize: AppTypography.titleMedium,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        ...rows,
      ],
    );
  }

  Future<void> _reset(BuildContext context, WidgetRef ref) async {
    final controller = ref.read(appBackdropControllerProvider.notifier);
    final scope = ref.read(desktopBackdropScopeProvider.notifier);
    final contrast = ref.read(desktopBackdropAdaptiveContrastProvider.notifier);
    final l10n = AppLocalizations.of(context);
    await controller.setFit(AppBackdropFit.cover);
    await controller.setAlignment(AppBackdropAlignment.center);
    await controller.setDimAmount(AppBackdropSettings.defaultDimAmount);
    await controller.setBlurAmount(0);
    await controller.setVideoMuted(true);
    await scope.select(DesktopBackdropScope.everywhere);
    await contrast.setEnabled(true);
    if (context.mounted) {
      showOmniFeedback(context, l10n.desktopBackdropResetDone);
    }
  }
}

class _MobileBackdropLabel extends StatelessWidget {
  const _MobileBackdropLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Text(
    label,
    style: TextStyle(
      color: context.env.inkMuted,
      fontSize: AppTypography.bodySmall,
      fontWeight: FontWeight.w600,
    ),
  );
}

class _MobileBackdropToggle extends StatelessWidget {
  const _MobileBackdropToggle({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    child: Row(
      children: [
        Icon(icon, size: 20, color: context.env.accentInk),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: context.env.ink,
                  fontSize: AppTypography.titleSmall,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (subtitle.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: context.env.inkMuted,
                    fontSize: AppTypography.bodySmall,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 10),
        MobileEnvSwitch(value: value, onChanged: onChanged),
      ],
    ),
  );
}

class _MobileBackdropSlider extends StatelessWidget {
  const _MobileBackdropSlider({
    required this.label,
    required this.value,
    required this.max,
    required this.valueLabel,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double max;
  final String valueLabel;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: _MobileBackdropLabel(label)),
            Text(
              valueLabel,
              style: TextStyle(
                color: context.env.inkMuted,
                fontSize: AppTypography.bodySmall,
              ),
            ),
          ],
        ),
        AppSlider(
          value: value.clamp(0, max),
          max: max,
          label: valueLabel,
          activeColor: context.env.accent,
          onChanged: onChanged,
        ),
      ],
    ),
  );
}
