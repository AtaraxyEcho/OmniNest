import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:omninest/app/appearance/application/appearance_controller.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/appearance/application/font_scale_controller.dart';
import 'package:omninest/app/appearance/application/haptics_provider.dart';
import 'package:omninest/app/environment_providers.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/locale/application/locale_controller.dart';
import 'package:omninest/app/module_entry_refresh_listener.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/config/file_size_thresholds.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/server/server_config_controller.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/utils/file_size_formatter.dart';
import 'package:omninest/core/utils/image_decode_width.dart';
import 'package:omninest/core/version/app_version_api.dart';
import 'package:omninest/core/version/app_version_controller.dart';
import 'package:omninest/core/widgets/animated_switcher_semantics.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/mobile_appearance_options.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_state_view.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/features/backdrop/backdrop_ui.dart';
import 'package:omninest/features/files/file_dashboard.dart';
import 'package:omninest/features/music/application/music_scan_job_controller.dart';
import 'package:omninest/features/music/music_portal.dart';
import 'package:omninest/features/notifications/application/notification_preferences_controller.dart';
import 'package:omninest/features/notifications/application/notification_type_controller.dart';
import 'package:omninest/features/notifications/domain/notification_preferences.dart';
import 'package:omninest/features/notifications/notification_ui.dart';
import 'package:omninest/features/profile/application/mobile_settings_controllers.dart';
import 'package:omninest/features/profile/application/profile_controller.dart';
import 'package:omninest/features/profile/domain/user_session.dart';
import 'package:omninest/features/profile/presentation/widgets/profile_edit_dialog.dart';
import 'package:omninest/features/profile/presentation/widgets/profile_two_factor_backup_codes_dialog.dart';
import 'package:omninest/features/profile/presentation/widgets/profile_two_factor_card.dart';
import 'package:omninest/features/portal/application/weather_preferences_controller.dart';
import 'package:omninest/features/portal/application/weather_provider.dart';
import 'package:omninest/features/portal/portal_ui.dart';
import 'package:omninest/platform/file_pick.dart';

part 'profile_mobile_view.dart';
part 'profile_mobile_account.dart';
part 'profile_mobile_appearance.dart';
part 'profile_mobile_sections.dart';
part 'profile_mobile_settings.dart';
part 'profile_mobile_backdrop.dart';

/// 个人中心移动内容入口；宽屏路由由 DesktopSettingsPage 独立承接。
class ProfilePage extends StatelessWidget {
  const ProfilePage({this.initialSection, super.key});

  final String? initialSection;

  @override
  Widget build(BuildContext context) {
    return ProfileMobileView(initialSection: initialSection);
  }
}

/// 环境输入框：校验由外层 Form 承载，计数文案关闭以保留移动端单行密度。
class _PmTextField extends StatelessWidget {
  const _PmTextField({
    required this.label,
    required this.controller,
    this.focusNode,
    this.keyboardType,
    this.textInputAction,
    this.autofocus = false,
    this.maxLength,
    this.validator,
    this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final FocusNode? focusNode;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool autofocus;
  final int? maxLength;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: AppTypography.labelNano,
            letterSpacing: 1.2,
            fontWeight: FontWeight.w700,
            color: context.env.inkFaint,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          focusNode: focusNode,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          autofocus: autofocus,
          maxLength: maxLength,
          validator: validator,
          onChanged: onChanged,
          textAlignVertical: TextAlignVertical.center,
          style: TextStyle(
            fontSize: AppTypography.bodyMedium,
            color: context.env.ink,
          ),
          decoration: InputDecoration(
            isCollapsed: true,
            constraints: const BoxConstraints(),
            counterText: '',
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 13,
              vertical: 12,
            ),
            filled: true,
            fillColor: context.env.line07,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: context.env.line09),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: context.env.line09),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: context.env.accentInk, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}

/// 天气：共享位置偏好、防抖城市建议、设备定位、实时刷新与温标。
class _PmWeatherSection extends ConsumerStatefulWidget {
  const _PmWeatherSection({this.embedded = false});

  final bool embedded;

  @override
  ConsumerState<_PmWeatherSection> createState() => _PmWeatherSectionState();
}

class _PmWeatherSectionState extends ConsumerState<_PmWeatherSection> {
  final _city = TextEditingController();
  final _cityFocus = FocusNode();
  bool _dirty = false;
  bool _saving = false;
  bool _showSuggestions = false;

  @override
  void initState() {
    super.initState();
    _city.text = ref.read(weatherLocationProvider).asData?.value ?? '';
  }

  @override
  void dispose() {
    _city.dispose();
    _cityFocus.dispose();
    super.dispose();
  }

  void _onCityChanged(String value) {
    final language = Localizations.localeOf(context).languageCode;
    final hasQuery = value.trim().length >= 2;
    setState(() {
      _dirty = true;
      _showSuggestions = hasQuery;
    });
    if (hasQuery) {
      ref.read(mobileWeatherSearchProvider.notifier).search(value, language);
    } else {
      ref.read(mobileWeatherSearchProvider.notifier).clear();
    }
  }

  void _selectSuggestion(WeatherCitySuggestion city) {
    _city.text = city.name;
    _city.selection = TextSelection.collapsed(offset: city.name.length);
    _cityFocus.unfocus();
    ref.read(mobileWeatherSearchProvider.notifier).clear();
    setState(() {
      _dirty = false;
      _showSuggestions = false;
    });
    // 选定候选城市后立即保存，避免用户误以为已生效却漏点保存按钮（对齐 Settings.tsx:177）。
    unawaited(_save(city.name));
  }

  Future<void> _save(String? value) async {
    if (_saving) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _saving = true;
      _showSuggestions = false;
    });
    ref.read(mobileWeatherSearchProvider.notifier).clear();
    try {
      await ref.read(weatherLocationProvider.notifier).save(value);
      if (!mounted) return;
      ref.invalidate(realtimeWeatherProvider);
      ref.invalidate(userLocationProvider);
      setState(() {
        _dirty = false;
        _city.text = value ?? '';
      });
      showOmniFeedback(context, l10n.weatherSettingsSaved);
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.weatherSettingsSaveLocation, error),
        severity: OmniFeedbackSeverity.error,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final location = ref.watch(weatherLocationProvider);
    final weather = ref.watch(realtimeWeatherProvider);
    final fahrenheit = ref.watch(
      desktopAppearanceProvider.select((value) => value.weatherFahrenheit),
    );
    final suggestions = ref.watch(mobileWeatherSearchProvider);
    ref.listen(weatherLocationProvider, (previous, next) {
      final value = next.asData?.value;
      if (!_dirty && !_cityFocus.hasFocus && next.hasValue) {
        _city.text = value ?? '';
      }
    });
    final children = <Widget>[
      if (!widget.embedded) _PmGroupLabel(l10n.weatherSettingsTitle),
      _PmTextField(
        label: l10n.weatherSettingsLocation,
        controller: _city,
        focusNode: _cityFocus,
        keyboardType: TextInputType.text,
        textInputAction: TextInputAction.search,
        maxLength: 120,
        onChanged: _onCityChanged,
        validator:
            (value) =>
                value?.trim().isEmpty == true
                    ? l10n.weatherSettingsLocationHint
                    : null,
      ),
      if (_showSuggestions && _city.text.trim().length >= 2) ...[
        const SizedBox(height: 8),
        suggestions.when(
          loading:
              () => Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  l10n.weatherCitySearching,
                  style: TextStyle(
                    fontSize: AppTypography.labelMicro,
                    color: context.env.inkMuted,
                  ),
                ),
              ),
          error:
              (_, _) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  l10n.weatherCitySearchOffline,
                  style: TextStyle(
                    fontSize: AppTypography.labelMicro,
                    color: context.env.statusDanger,
                  ),
                ),
              ),
          data:
              (cities) =>
                  cities.isEmpty
                      ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          l10n.weatherCityNoMatches,
                          style: TextStyle(
                            fontSize: AppTypography.labelMicro,
                            color: context.env.inkMuted,
                          ),
                        ),
                      )
                      : Container(
                        decoration: BoxDecoration(
                          color: context.env.surfaceTint,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: context.env.line09),
                        ),
                        child: Column(
                          children: [
                            for (final city in cities)
                              InkWell(
                                onTap: () => _selectSuggestion(city),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 13,
                                    vertical: 12,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.location_on_outlined,
                                        size: 17,
                                        color: context.env.inkMuted,
                                      ),
                                      const SizedBox(width: 9),
                                      Expanded(
                                        child: Text(
                                          city.name,
                                          style: TextStyle(
                                            fontSize: AppTypography.labelSmall,
                                            color: context.env.ink,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
        ),
      ],
      const SizedBox(height: 14),
      LayoutBuilder(
        builder: (context, constraints) {
          final saveBtn = _PmPrimaryButton(
            label: l10n.weatherSettingsSaveLocation,
            onPressed:
                _saving || !_dirty
                    ? null
                    : () => unawaited(_save(_city.text.trim())),
          );
          final deviceBtn = _PmSecondaryButton(
            label: l10n.weatherSettingsUseDevice,
            onPressed: _saving ? null : () => unawaited(_save(null)),
          );
          if (constraints.maxWidth >= 420) {
            return Row(
              children: [
                Expanded(child: saveBtn),
                const SizedBox(width: 10),
                Expanded(child: deviceBtn),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [saveBtn, const SizedBox(height: 8), deviceBtn],
          );
        },
      ),
      const SizedBox(height: 16),
      _PmGroupLabel(l10n.desktopSettingsUnits),
      MobileAppearanceOptions<bool>(
        values: const [false, true],
        selected: fahrenheit,
        semanticLabel: l10n.desktopSettingsUnits,
        labelBuilder: (value) => value ? '°F' : '°C',
        onSelected:
            (value) => unawaited(
              ref
                  .read(desktopAppearanceProvider.notifier)
                  .setWeatherFahrenheit(value),
            ),
      ),
      const SizedBox(height: 16),
      _PmWeatherStatus(
        weather: weather,
        fahrenheit: fahrenheit,
        onRefresh:
            weather.isLoading
                ? null
                : () {
                  OmniHaptic.tap();
                  ref.invalidate(userLocationProvider);
                  ref.invalidate(realtimeWeatherProvider);
                },
      ),
      if (location.hasError)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(
            l10n.profileWeatherCitySaveFailed(
              errorReason(location.error!, l10n),
            ),
            style: TextStyle(
              fontSize: AppTypography.labelMicro,
              color: context.env.statusDanger,
            ),
          ),
        ),
    ];
    if (widget.embedded) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      );
    }
    final hPad = _pmSectionHPad(context);
    return ListView(
      padding: EdgeInsets.fromLTRB(
        hPad,
        8,
        hPad,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: children,
    );
  }
}

class _PmWeatherStatus extends StatelessWidget {
  const _PmWeatherStatus({
    required this.weather,
    required this.fahrenheit,
    this.onRefresh,
  });

  final AsyncValue<WeatherData> weather;
  final bool fahrenheit;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final value = weather.asData?.value;
    final status = switch (value?.status) {
      WeatherData.statusDisabled => l10n.weatherStatusDisabled,
      WeatherData.statusLocationNotFound => l10n.weatherStatusLocationMissing,
      WeatherData.statusUpstreamError => l10n.weatherStatusUpstreamFailed,
      _ when weather.hasError => l10n.weatherStatusUpstreamFailed,
      _ when weather.isLoading => l10n.weatherSettingsLoading,
      _ when value?.isDegraded == true => l10n.weatherStatusUpstreamFailed,
      _ => null,
    };
    final temperature =
        value == null
            ? null
            : formatWeatherTempValue(value.temp, fahrenheit: fahrenheit);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.env.line07,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.env.line09),
      ),
      child: Row(
        children: [
          Icon(
            value?.weatherIcon ?? Icons.cloud_outlined,
            size: 28,
            color: context.env.accentInk,
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.weatherSettingsCurrentConditions,
                  style: TextStyle(
                    fontSize: AppTypography.labelMedium,
                    fontWeight: FontWeight.w600,
                    color: context.env.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  status ??
                      '${value?.locationName ?? ''} · ${value?.text ?? ''}',
                  style: TextStyle(
                    fontSize: AppTypography.labelNano,
                    color: context.env.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          if (temperature != null && value?.isDegraded == false) ...[
            Text(
              '$temperature°${fahrenheit ? 'F' : 'C'}',
              style: TextStyle(
                fontSize: AppTypography.headlineSection,
                fontWeight: FontWeight.w500,
                color: context.env.ink,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 10),
          ],
          if (onRefresh != null)
            Tooltip(
              message: l10n.desktopWeatherRefresh,
              child: MobilePressable(
                semanticLabel: l10n.desktopWeatherRefresh,
                onTap: onRefresh,
                child: Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: context.env.surfaceTint,
                    shape: BoxShape.circle,
                    border: Border.all(color: context.env.line10),
                  ),
                  child: OmniIcon(
                    icon: OmniIcons.refresh,
                    size: 16,
                    color: context.env.inkMuted,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 重复文件清理底部面板：分页展示重复组、标注原件默认不勾选、安全移入回收站。
Future<bool?> _showMobileDuplicatesSheet(BuildContext context) {
  final ambience = MobileSheetAmbience.capture(context);
  return showMobileModalSheet<bool>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    presentation: MobileSheetPresentation.sideDrawer,
    sheetSize: MobileSheetSize.standard,
    backgroundColor: Colors.transparent,
    builder:
        (_) => ambience.wrap(
          const MobileSheetSemantics(child: _PmDuplicatesSheet()),
        ),
  );
}

class _PmDuplicatesSheet extends ConsumerStatefulWidget {
  const _PmDuplicatesSheet();

  @override
  ConsumerState<_PmDuplicatesSheet> createState() => _PmDuplicatesSheetState();
}

class _PmDuplicatesSheetState extends ConsumerState<_PmDuplicatesSheet> {
  final List<FileDuplicateGroup> _groups = <FileDuplicateGroup>[];
  final Set<String> _selectedIds = <String>{};
  int _page = 0;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  bool _trashing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_loadPage(0, reset: true));
  }

  Future<void> _loadPage(int page, {required bool reset}) async {
    if (reset) {
      setState(() {
        _loading = true;
        _error = null;
      });
    } else {
      if (_loadingMore || !_hasMore) return;
      setState(() => _loadingMore = true);
    }
    try {
      final result = await ref
          .read(mobileDuplicateScanProvider)
          .listGroups(page: page, size: 20);
      if (!mounted) return;
      setState(() {
        if (reset) {
          _groups
            ..clear()
            ..addAll(result.items);
          _selectedIds.clear();
        } else {
          _groups.addAll(result.items);
        }
        _page = result.page;
        _hasMore = result.hasMore;
        _loading = false;
        _loadingMore = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _error = errorReason(error, l10n);
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  void _toggleItem(FileDuplicateGroup group, FileDuplicateItem item) {
    final l10n = AppLocalizations.of(context);
    if (_selectedIds.contains(item.id)) {
      setState(() => _selectedIds.remove(item.id));
      return;
    }
    final selectedInGroup =
        group.items.where((entry) => _selectedIds.contains(entry.id)).length;
    if (selectedInGroup + 1 >= group.items.length) {
      showOmniFeedback(
        context,
        l10n.filesDuplicateMustKeepOne,
        severity: OmniFeedbackSeverity.warning,
      );
      return;
    }
    setState(() => _selectedIds.add(item.id));
  }

  Future<void> _trashSelected() async {
    if (_trashing || _selectedIds.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final ids = _selectedIds.toList(growable: false);
    final confirmed = await showMobileConfirmSheet(
      context,
      title: l10n.filesDuplicateMoveToTrash,
      message: l10n.filesDuplicateTrashConfirmMessage(ids.length),
      confirmLabel: l10n.filesDuplicateMoveToTrash,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _trashing = true);
    try {
      final results = await ref
          .read(mobileDuplicateScanProvider)
          .trashDuplicates(ids);
      if (!mounted) return;
      ref.invalidate(fileStorageStatsProvider);
      final failed = results.where((r) => !r.isSuccess).toList(growable: false);
      if (failed.isNotEmpty) {
        final firstMessage = failed
            .map((r) => r.message?.trim() ?? '')
            .firstWhere((m) => m.isNotEmpty, orElse: () => '');
        showOmniFeedback(
          context,
          firstMessage.isNotEmpty
              ? firstMessage
              : l10n.filesDuplicateMustKeepOne,
          severity: OmniFeedbackSeverity.warning,
        );
        await _loadPage(0, reset: true);
        return;
      }
      showOmniFeedback(
        context,
        l10n.filesDuplicateMoveToTrash,
        severity: OmniFeedbackSeverity.success,
      );
      Navigator.of(context).pop(true);
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.filesDuplicateMoveToTrash, error),
        severity: OmniFeedbackSeverity.error,
      );
    } finally {
      if (mounted) {
        setState(() => _trashing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.82;
    final isTablet = isMobileTabletModal(context);
    final sideDrawer = isMobileSideDrawer(context);
    final shell = MobileModalGlassShell(
      child: SafeArea(
        top: false,
        bottom: !isTablet,
        child: Column(
          mainAxisSize: sideDrawer ? MainAxisSize.max : MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!isTablet)
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: MobileSheetDragHandle(topMargin: 0, bottomMargin: 4),
              ),
            MobileSheetTitleBar(
              title: l10n.filesDuplicateGroupsTitle,
              padding: EdgeInsets.fromLTRB(20, isTablet ? 18 : 6, 16, 10),
              onClose: () => Navigator.of(context).pop(false),
            ),
            Flexible(child: _buildBody(env, l10n)),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
              child: _PmPrimaryButton(
                label:
                    _selectedIds.isEmpty
                        ? l10n.filesDuplicateMoveToTrash
                        : '${l10n.filesDuplicateMoveToTrash} (${_selectedIds.length})',
                onPressed:
                    _trashing || _selectedIds.isEmpty
                        ? null
                        : () => unawaited(_trashSelected()),
              ),
            ),
          ],
        ),
      ),
    );
    if (sideDrawer) {
      return shell;
    }
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: shell,
    );
  }

  Widget _buildBody(MobileEnvPalette env, AppLocalizations l10n) {
    if (_loading) {
      return ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        children: const [
          MobileSkeletonBlock(height: 86),
          SizedBox(height: 12),
          MobileSkeletonBlock(height: 86),
        ],
      );
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _error!,
              style: TextStyle(
                fontSize: AppTypography.labelSmall,
                color: env.statusDanger,
              ),
            ),
            const SizedBox(height: 12),
            _PmSecondaryButton(
              label: l10n.coreRetry,
              onPressed: () => unawaited(_loadPage(0, reset: true)),
            ),
          ],
        ),
      );
    }
    if (_groups.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
        child: Center(
          child: Text(
            l10n.desktopStorageDuplicateScanNone,
            style: TextStyle(
              fontSize: AppTypography.labelSmall,
              color: env.inkMuted,
            ),
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      itemCount: _groups.length + (_hasMore ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        if (index == _groups.length) {
          return _PmSecondaryButton(
            label: _loadingMore ? l10n.photosLoading : l10n.filesLoadMoreAction,
            onPressed:
                _loadingMore
                    ? null
                    : () => unawaited(_loadPage(_page + 1, reset: false)),
          );
        }
        return _buildGroupCard(env, l10n, _groups[index]);
      },
    );
  }

  Widget _buildGroupCard(
    MobileEnvPalette env,
    AppLocalizations l10n,
    FileDuplicateGroup group,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: env.line07,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: env.line09),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.filesDuplicateGroupSummary(
              group.fileCount,
              formatFileSize(group.reclaimableBytes),
            ),
            style: TextStyle(
              fontSize: AppTypography.labelSmall,
              fontWeight: FontWeight.w700,
              color: env.accentInk,
            ),
          ),
          const SizedBox(height: 8),
          for (final item in group.items)
            _buildItemTile(env, l10n, group, item),
        ],
      ),
    );
  }

  Widget _buildItemTile(
    MobileEnvPalette env,
    AppLocalizations l10n,
    FileDuplicateGroup group,
    FileDuplicateItem item,
  ) {
    final checked = _selectedIds.contains(item.id);
    return InkWell(
      onTap: () => _toggleItem(group, item),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Checkbox(
              value: checked,
              onChanged: (_) => _toggleItem(group, item),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: AppTypography.labelSmall,
                            fontWeight: FontWeight.w600,
                            color: env.ink,
                          ),
                        ),
                      ),
                      if (item.recommendedKeep) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: env.accentInk.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            l10n.filesDuplicateKeepOriginal,
                            style: TextStyle(
                              fontSize: AppTypography.labelNano,
                              fontWeight: FontWeight.w700,
                              color: env.accentInk,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${item.path} · ${formatFileSize(item.sizeBytes)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppTypography.labelNano,
                      color: env.inkMuted,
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
