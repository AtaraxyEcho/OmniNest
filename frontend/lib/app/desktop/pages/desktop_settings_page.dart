import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:desktop_drop/desktop_drop.dart';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:omninest/app/appearance/application/appearance_controller.dart';
import 'package:omninest/app/appearance/application/font_scale_controller.dart';
import 'package:omninest/app/desktop/desktop_backdrop_scope.dart';
import 'package:omninest/app/desktop/desktop_brand.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop/widgets/desktop_error_view.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
import 'package:omninest/app/desktop/widgets/desktop_focus_outline.dart';
import 'package:omninest/app/desktop/widgets/desktop_glass.dart';
import 'package:omninest/app/desktop/widgets/desktop_select.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/desktop/widgets/desktop_skeleton.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/app/environment_providers.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/locale/application/locale_controller.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/config/file_size_thresholds.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/core/version/app_version_api.dart';
import 'package:omninest/core/version/app_version_controller.dart';
import 'package:omninest/core/utils/file_size_formatter.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/core/window/desktop_close_action.dart';
import 'package:omninest/core/window/desktop_close_behavior_controller.dart';
import 'package:omninest/features/backdrop/backdrop_ui.dart';
import 'package:omninest/features/files/file_dashboard.dart';
import 'package:omninest/features/notifications/application/notification_preferences_controller.dart';
import 'package:omninest/features/notifications/domain/notification_preferences.dart';
import 'package:omninest/features/profile/application/profile_controller.dart';
import 'package:omninest/features/profile/domain/user_session.dart';
import 'package:omninest/features/profile/presentation/widgets/profile_two_factor_card.dart';
import 'package:omninest/features/music/application/music_scan_job_controller.dart';
import 'package:omninest/features/music/music_portal.dart';
import 'package:omninest/features/portal/portal_weather.dart';
import 'package:omninest/features/portal/application/weather_provider.dart'
    show weatherApiProvider;
import 'package:omninest/features/portal/data/weather_api.dart'
    show WeatherCitySuggestion;
import 'package:omninest/platform/browser_file_drop_target.dart';
import 'package:omninest/platform/file_pick.dart';

part 'desktop_settings_backdrop.dart';
part 'desktop_settings_backdrop_library.dart';
part 'desktop_settings_more.dart';
part 'desktop_settings_notifications.dart';
part 'desktop_settings_weather.dart';
part 'desktop_settings_storage.dart';
part 'desktop_settings_controls.dart';
part 'desktop_settings_sections.dart';

/// 桌面设置页（样例 `Settings.tsx`）。
///
/// 分区顺序与样例逐项一致：Profile · Appearance · Backdrop library ·
/// Notifications · Security · Storage · Connected services · About & updates。
enum DesktopSettingsSection {
  profile,
  appearance,
  backdrop,
  notifications,
  security,
  storage,
  services,
  about,
}

class DesktopSettingsPage extends ConsumerStatefulWidget {
  const DesktopSettingsPage({this.initialSection, super.key});

  final String? initialSection;

  @override
  ConsumerState<DesktopSettingsPage> createState() =>
      _DesktopSettingsPageState();
}

class _DesktopSettingsPageState extends ConsumerState<DesktopSettingsPage> {
  static DesktopSettingsSection _parseSection(String? raw) => switch (raw) {
    'storage' || 'storageStats' => DesktopSettingsSection.storage,
    'profile' || 'account' => DesktopSettingsSection.profile,
    'backdrop' || 'wallpaper' => DesktopSettingsSection.backdrop,
    'notifications' => DesktopSettingsSection.notifications,
    'security' || 'sessions' => DesktopSettingsSection.security,
    'services' || 'connected' => DesktopSettingsSection.services,
    'about' || 'update' => DesktopSettingsSection.about,
    'appearance' || 'theme' => DesktopSettingsSection.appearance,
    _ => DesktopSettingsSection.profile,
  };

  late DesktopSettingsSection _section = _parseSection(widget.initialSection);

  void _selectSection(DesktopSettingsSection next) {
    if (_section != next) {
      setState(() => _section = next);
    }
    if (GoRouter.maybeOf(context) != null) {
      desktopGo(context, '/profile?section=${next.name}');
    }
  }

  @override
  void didUpdateWidget(covariant DesktopSettingsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSection != widget.initialSection &&
        widget.initialSection != null) {
      final next = _parseSection(widget.initialSection);
      if (next != _section) {
        setState(() => _section = next);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final user = ref.watch(authSessionProvider).asData?.value.user;
    final name =
        (user?.displayName?.trim().isNotEmpty ?? false)
            ? user!.displayName!.trim()
            : (user?.username ?? '');

    final labels = <DesktopSettingsSection, String>{
      DesktopSettingsSection.appearance: l10n.desktopAppearance,
      DesktopSettingsSection.profile: l10n.desktopAccount,
      DesktopSettingsSection.backdrop: l10n.desktopBackdropLibrary,
      DesktopSettingsSection.notifications: l10n.settingsNotification,
      DesktopSettingsSection.security: l10n.desktopSecuritySessions,
      DesktopSettingsSection.services: l10n.desktopConnectedServices,
      DesktopSettingsSection.storage: l10n.desktopStorage,
      DesktopSettingsSection.about: l10n.settingsAbout,
    };
    final icons = <DesktopSettingsSection, IconData>{
      DesktopSettingsSection.appearance: DesktopIcons.sparkle,
      DesktopSettingsSection.profile: DesktopIcons.user,
      DesktopSettingsSection.backdrop: DesktopIcons.wallpaper,
      DesktopSettingsSection.notifications: DesktopIcons.bell,
      DesktopSettingsSection.security: DesktopIcons.shield,
      DesktopSettingsSection.services: DesktopIcons.link,
      DesktopSettingsSection.storage: DesktopIcons.cloud,
      DesktopSettingsSection.about: DesktopIcons.info,
    };

    final width = MediaQuery.sizeOf(context).width;
    final horizontal = (width * 0.035).clamp(
      DesktopMetrics.pageHorizontalMin,
      DesktopMetrics.pageHorizontalMax,
    );
    final header = DesktopPageHead(
      eyebrow:
          '${name.isEmpty ? l10n.desktopAccount : name} · ${l10n.desktopOwner}'
              .toUpperCase(),
      title: l10n.desktopNavSettings,
      // 样例 `Settings.tsx:39` 的 PageHead 只有眉标 + 标题，没有副标题。
    );
    final sectionContent = KeyedSubtree(
      key: ValueKey<DesktopSettingsSection>(_section),
      child: DesktopRise(
        child: switch (_section) {
          DesktopSettingsSection.appearance => const _AppearanceSection(),
          DesktopSettingsSection.backdrop => const _BackdropSection(),
          DesktopSettingsSection.profile => _ProfileSection(
            name: name,
            email: user?.email ?? '',
            role: user?.role ?? '',
            avatarUrl: user?.avatarUrl,
            skin: skin,
          ),
          DesktopSettingsSection.notifications => const _NotificationsSection(),
          DesktopSettingsSection.security => const _SecuritySection(),
          DesktopSettingsSection.services => const _ServicesSection(),
          DesktopSettingsSection.storage => const _StorageSection(),
          DesktopSettingsSection.about => const _AboutSection(),
        },
      ),
    );

    final backdropLive = ref.watch(
      appBackdropControllerProvider.select((async) {
        final value = async.asData?.value;
        return value != null &&
            value.settings.enabled &&
            (value.selectedBackdropId ?? '').trim().isNotEmpty;
      }),
    );

    final pageMaxWidth =
        DesktopPageWidthScope.isSidebarSlim(context)
            ? DesktopMetrics.pageMaxWidthSlim
            : DesktopMetrics.pageMaxWidth;
    // 在页面根兜底吸收页边距与导航栏下方空白点击，避免独立挂载时穿透到 ModalBarrier。
    // 对齐原型 `.page`（1570/1706）+ 左侧齐边 `.set-layout`（max-width 1120），与首页/管理台共用左基准线。
    return MetaData(
      behavior: HitTestBehavior.opaque,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: pageMaxWidth),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              horizontal,
              DesktopMetrics.pageTopPaddingCompact,
              horizontal,
              0,
            ),
            child: Align(
              alignment: Alignment.topLeft,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: DesktopMetrics.settingsMaxWidthFor(width),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final narrow = constraints.maxWidth < 900;
                    if (narrow) {
                      return SingleChildScrollView(
                        padding: const EdgeInsets.only(
                          bottom: DesktopMetrics.playerBarClearance,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            header,
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final section
                                    in DesktopSettingsSection.values)
                                  _NavRow(
                                    label: labels[section] ?? '',
                                    icon: icons[section]!,
                                    active: _section == section,
                                    compactPill: true,
                                    liveDot:
                                        section ==
                                            DesktopSettingsSection.backdrop &&
                                        backdropLive,
                                    onTap: () => _selectSection(section),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            sectionContent,
                          ],
                        ),
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        header,
                        Expanded(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 220,
                                child: SingleChildScrollView(
                                  padding: const EdgeInsets.only(
                                    bottom: DesktopMetrics.playerBarClearance,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      for (final section
                                          in DesktopSettingsSection.values)
                                        _NavRow(
                                          label: labels[section] ?? '',
                                          icon: icons[section]!,
                                          active: _section == section,
                                          liveDot:
                                              section ==
                                                  DesktopSettingsSection
                                                      .backdrop &&
                                              backdropLive,
                                          onTap: () => _selectSection(section),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 40),
                              Expanded(
                                child: SingleChildScrollView(
                                  padding: const EdgeInsets.only(
                                    bottom: DesktopMetrics.playerBarClearance,
                                  ),
                                  child: Align(
                                    alignment: Alignment.topLeft,
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 720,
                                      ),
                                      child: sectionContent,
                                    ),
                                  ),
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
            ),
          ),
        ),
      ),
    );
  }
}

class _AppearanceSection extends ConsumerWidget {
  const _AppearanceSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final appearance = ref.watch(desktopAppearanceProvider);
    final controller = ref.read(desktopAppearanceProvider.notifier);
    final themeMode = ref.watch(appearanceControllerProvider);
    final locale = ref.watch(localeControllerProvider);
    final fontScale = ref.watch(fontScaleControllerProvider);
    final closeAction =
        isDesktopPlatform
            ? ref.watch(desktopCloseBehaviorProvider).asData?.value
            : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Card(
          title: l10n.desktopTheme,
          child: Row(
            children: [
              for (final (mode, label) in <(ThemeMode, String)>[
                (ThemeMode.dark, l10n.desktopThemeDark),
                (ThemeMode.light, l10n.desktopThemeLight),
                (ThemeMode.system, l10n.desktopThemeSystem),
              ]) ...[
                Expanded(
                  child: _ThemeCard(
                    mode: mode,
                    label: label,
                    selected: themeMode == mode,
                    onTap:
                        () => ref
                            .read(appearanceControllerProvider.notifier)
                            .setThemeMode(mode),
                  ),
                ),
                if (mode != ThemeMode.system) const SizedBox(width: 12),
              ],
            ],
          ),
        ),
        _Card(
          title: l10n.desktopAccent,
          subtitle: l10n.desktopAccentHint,
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final accent in DesktopAccent.values)
                _AccentSwatch(
                  accent: accent,
                  label: _accentLabel(l10n, accent),
                  selected: appearance.accent == accent,
                  onTap: () => controller.setAccent(accent),
                ),
            ],
          ),
        ),
        _Card(
          title: l10n.desktopLanguageAndText,
          child: Column(
            children: [
              _SettingsPreferenceRow(
                title: l10n.desktopLanguage,
                hint: l10n.desktopLanguageHint,
                child: DesktopSeg<String>(
                  options: const ['en', 'zh'],
                  value: locale,
                  small: true,
                  labelOf:
                      (code) =>
                          code == 'zh'
                              ? l10n.desktopLanguageChinese
                              : l10n.settingsLanguageEnglish,
                  onChanged:
                      (code) => _updateDesktopLanguage(context, ref, code),
                ),
              ),
              _SettingsPreferenceRow(
                title: l10n.desktopTextSize,
                hint: l10n.desktopTextSizeHint,
                // 样例 Settings.tsx:61：离散四档分段选择器，避免拖拽过程中排版跳动干扰指针。
                child: DesktopSeg<int>(
                  options: const [90, 100, 110, 120],
                  value: _nearestTextScalePercent(fontScale.percent ?? 100),
                  small: true,
                  labelOf:
                      (percent) => switch (percent) {
                        90 => l10n.fontScaleCompact,
                        110 => l10n.fontScaleComfortable,
                        120 => l10n.fontScaleLarge,
                        _ => l10n.fontScaleStandard,
                      },
                  onChanged:
                      (percent) => ref
                          .read(fontScaleControllerProvider.notifier)
                          .setPreset(FontScalePreset.fromPercent(percent)),
                ),
              ),
            ],
          ),
        ),
        _Card(
          title: l10n.desktopAtmosphere,
          child: Column(
            children: [
              _SettingsPreferenceRow(
                first: true,
                title: l10n.mobileChromeSurfaceLabel,
                hint: l10n.mobileChromeSurfaceHint,
                child: DesktopSeg<bool>(
                  options: const [false, true],
                  value: appearance.mobileChromeSolid,
                  small: true,
                  labelOf:
                      (solid) =>
                          solid
                              ? l10n.mobileChromeSurfaceSolid
                              : l10n.mobileChromeSurfaceGlass,
                  onChanged: controller.setMobileChromeSolid,
                ),
              ),
              _SettingsPreferenceRow(
                title: l10n.desktopReduceMotion,
                hint: l10n.desktopReduceMotionHint,
                child: DesktopToggle(
                  value: appearance.reduceMotion,
                  onChanged: controller.setReduceMotion,
                  label: l10n.desktopReduceMotion,
                ),
              ),
              _SettingsPreferenceRow(
                title: l10n.desktopCompactDensity,
                hint: l10n.desktopCompactHint,
                child: DesktopToggle(
                  value: appearance.compact,
                  onChanged: controller.setCompact,
                  label: l10n.desktopCompactDensity,
                ),
              ),
              if (isDesktopPlatform)
                _SettingsPreferenceRow(
                  title: l10n.desktopCloseBehaviorTitle,
                  hint: l10n.desktopCloseDialogBody,
                  child: DesktopSeg<String>(
                    options: const ['ask', 'minimize', 'exit'],
                    value: switch (closeAction) {
                      DesktopCloseAction.minimizeToTray => 'minimize',
                      DesktopCloseAction.exitApp => 'exit',
                      null => 'ask',
                    },
                    small: true,
                    labelOf:
                        (option) => switch (option) {
                          'minimize' => l10n.desktopCloseDialogMinimize,
                          'exit' => l10n.desktopCloseBehaviorExit,
                          _ => l10n.desktopCloseBehaviorAsk,
                        },
                    onChanged: (option) {
                      final next = switch (option) {
                        'minimize' => DesktopCloseAction.minimizeToTray,
                        'exit' => DesktopCloseAction.exitApp,
                        _ => null,
                      };
                      unawaited(
                        ref
                            .read(desktopCloseBehaviorProvider.notifier)
                            .setAction(next),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
        const _WeatherSettingsCard(),
      ],
    );
  }

  String _accentLabel(AppLocalizations l10n, DesktopAccent accent) {
    return switch (accent) {
      DesktopAccent.sage => l10n.desktopAccentSage,
      DesktopAccent.mist => l10n.desktopAccentMist,
      DesktopAccent.copper => l10n.desktopAccentCopper,
      DesktopAccent.iris => l10n.desktopAccentIris,
    };
  }
}

int _nearestTextScalePercent(int current) {
  const options = [90, 100, 110, 120];
  var best = options.first;
  for (final option in options) {
    if ((option - current).abs() < (best - current).abs()) {
      best = option;
    }
  }
  return best;
}

class _SettingsPreferenceRow extends ConsumerWidget {
  const _SettingsPreferenceRow({
    required this.title,
    required this.hint,
    required this.child,
    this.first = false,
  });

  final String title;
  final String hint;
  final Widget child;
  final bool first;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = DesktopSkin.of(context);
    final compact = ref.watch(
      desktopAppearanceProvider.select((appearance) => appearance.compact),
    );
    return AnimatedContainer(
      duration: DesktopMotion.of(context, DesktopMotion.soft),
      curve: DesktopMotion.ease,
      padding: EdgeInsets.symmetric(vertical: compact ? 8 : 12),
      decoration:
          first
              ? null
              : BoxDecoration(
                border: Border(top: BorderSide(color: skin.line)),
              ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: DesktopType.bodyStrong(skin.text)),
                const SizedBox(height: 2),
                Text(hint, style: DesktopType.secondary(skin.text3)),
              ],
            ),
          ),
          const SizedBox(width: 20),
          child,
        ],
      ),
    );
  }
}

Future<void> _updateDesktopLanguage(
  BuildContext context,
  WidgetRef ref,
  String code,
) async {
  try {
    await ref.read(localeControllerProvider.notifier).setLanguage(code);
    if (!context.mounted) return;
    showDesktopToast(
      context,
      AppLocalizations.of(context).desktopLanguageChanged,
      icon: DesktopIcons.check,
    );
  } on Object catch (error) {
    if (!context.mounted) return;
    final l10n = AppLocalizations.of(context);
    showDesktopToast(
      context,
      failureToast(l10n, l10n.desktopLanguage, error),
      kind: DesktopToastKind.error,
      icon: DesktopIcons.info,
    );
  }
}

class _ThemeCard extends StatelessWidget {
  const _ThemeCard({
    required this.mode,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final ThemeMode mode;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final dark =
        mode == ThemeMode.dark ||
        (mode == ThemeMode.system &&
            MediaQuery.platformBrightnessOf(context) == Brightness.dark);
    final preview = dark ? DesktopPalette.bgDark : DesktopPalette.bgLight;
    final line =
        dark
            ? Colors.white.withValues(alpha: 0.14)
            : Colors.black.withValues(alpha: 0.12);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: DesktopFocusOutline(
        radius: 16,
        onActivate: onTap,
        child: DesktopHover(
          builder:
              (context, hovered) => GestureDetector(
                onTap: onTap,
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: DesktopMotion.of(context, DesktopMotion.fast),
                  transform: Matrix4.translationValues(0, hovered ? -3 : 0, 0),
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
                  decoration: BoxDecoration(
                    color: selected ? skin.raise2 : skin.raise,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: selected ? skin.accent : skin.line,
                      width: selected ? DesktopMetrics.hairlineStrong : 1,
                    ),
                    boxShadow:
                        selected
                            ? [
                              BoxShadow(
                                color: skin.accentWash(0.16),
                                blurRadius: 0,
                                spreadRadius: 4,
                              ),
                            ]
                            : null,
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _ThemePreview(
                            background: preview,
                            line: line,
                            accent: skin.accent,
                            dark: dark,
                            system: mode == ThemeMode.system,
                          ),
                          const SizedBox(height: 10),
                          Padding(
                            padding: const EdgeInsets.only(left: 4),
                            child: Text(
                              label,
                              style: DesktopType.bodyStrong(skin.text),
                            ),
                          ),
                        ],
                      ),
                      if (selected)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              color: skin.accent,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              DesktopIcons.check,
                              size: 12,
                              color: skin.accentInk,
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
}

class _ThemePreview extends StatelessWidget {
  const _ThemePreview({
    required this.background,
    required this.line,
    required this.accent,
    required this.dark,
    this.system = false,
  });

  final Color background;
  final Color line;
  final Color accent;
  final bool dark;
  final bool system;

  Widget _block(Color color) => DecoratedBox(
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(6),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final muted =
        system
            ? const Color(0xFF7B8580).withValues(alpha: 0.28)
            : line.withValues(alpha: dark ? 0.25 : 0.35);
    return SizedBox(
      height: 84,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Stack(
          children: [
            if (system)
              const Positioned.fill(
                child: CustomPaint(
                  painter: _SystemThemeSplitPainter(
                    darkColor: Color(0xFF0D1114),
                    lightColor: Color(0xFFECEEE9),
                  ),
                ),
              )
            else
              Positioned.fill(child: ColoredBox(color: background)),
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(width: 22, child: _block(muted)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            height: 20,
                            child: _block(
                              accent.withValues(alpha: dark ? 0.52 : 0.35),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Expanded(child: _block(muted)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    SizedBox(width: 24, child: _block(muted)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SystemThemeSplitPainter extends CustomPainter {
  const _SystemThemeSplitPainter({
    required this.darkColor,
    required this.lightColor,
  });

  final Color darkColor;
  final Color lightColor;

  @override
  void paint(Canvas canvas, Size size) {
    final darkPaint = Paint()..color = darkColor;
    final lightPaint = Paint()..color = lightColor;
    canvas.drawRect(Offset.zero & size, darkPaint);
    final lightPath =
        Path()
          ..moveTo(size.width, 0)
          ..lineTo(size.width, size.height)
          ..lineTo(0, size.height)
          ..close();
    canvas.drawPath(lightPath, lightPaint);
  }

  @override
  bool shouldRepaint(_SystemThemeSplitPainter oldDelegate) =>
      oldDelegate.darkColor != darkColor ||
      oldDelegate.lightColor != lightColor;
}
