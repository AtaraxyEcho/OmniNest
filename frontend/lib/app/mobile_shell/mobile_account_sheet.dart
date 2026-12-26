import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/appearance/application/appearance_controller.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/locale/application/locale_controller.dart';
import 'package:omninest/app/mobile_shell/mobile_environment_scope.dart';
import 'package:omninest/app/providers.dart';
import 'package:omninest/app/theme/app_theme_palette.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/utils/image_decode_width.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/backdrop/application/app_backdrop_controller.dart';
import 'package:omninest/features/notifications/application/notification_controller.dart';
import 'package:omninest/features/files/application/file_browser_controller.dart';
import 'package:omninest/features/files/application/media_import_queue_controller.dart';
import 'package:omninest/features/profile/application/profile_controller.dart';
import 'package:omninest/features/tasks/application/task_controller.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';

/// 汇总当前未读通知数与运行中后台任务数，供顶栏头像角标与账户面板行共享。
///
/// [includeLocalQueues] 为 false 时（顶栏头像）仅监听通知与后端任务摘要，
/// 避免首页冷启动触发文件列表拉取或污染仅桩住通知/任务的测试；
/// 账户面板展开后再按需纳入本地导入与上传队列。
({int unread, int running, int failed}) _watchShellActivityCounts(
  WidgetRef ref, {
  bool includeLocalQueues = false,
}) {
  final unread = ref.watch(unreadCountProvider);
  final summary = ref.watch(activeTaskSummaryProvider).asData?.value;
  final localRunning =
      includeLocalQueues
          ? ref
                  .watch(mediaImportQueueProvider)
                  .where((task) => task.isActive)
                  .length +
              (ref
                      .watch(fileBrowserControllerProvider)
                      .asData
                      ?.value
                      .uploadQueueBadgeCount ??
                  0)
          : 0;
  final running = (summary?.activeCount ?? 0) + localRunning;
  return (unread: unread, running: running, failed: summary?.failedCount ?? 0);
}

String _accountInitials(String name) {
  final parts =
      name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) {
    return parts.first.characters.take(2).toString().toUpperCase();
  }
  return '${parts.first.characters.first}${parts[1].characters.first}'
      .toUpperCase();
}

/// 顶栏 / 侧轨账户头像：点击打开承载低频系统能力的账户面板。
class MobileAccountAvatar extends ConsumerWidget {
  const MobileAccountAvatar({
    this.size = 43,
    this.interactive = true,
    super.key,
  });

  final double size;
  final bool interactive;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(userDisplayNameProvider);
    final avatarUrl = ref.watch(userAvatarUrlProvider);
    final online = ref.watch(appOnlineStatusProvider).asData?.value != false;
    final initials = _accountInitials(name);
    final dotSize = size <= 32 ? 8.0 : 10.0;
    final boxSize = size <= 32 ? size : 46.0;
    final avatar = SizedBox(
      width: boxSize,
      height: boxSize,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Align(
            child: ClipOval(
              child: SizedBox(
                width: size,
                height: size,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: context.env.avatarBg),
                    if (avatarUrl != null && avatarUrl.isNotEmpty)
                      Image.network(
                        avatarUrl,
                        fit: BoxFit.cover,
                        cacheWidth: quantizedDecodeWidth(
                          logicalWidth: size,
                          devicePixelRatio: MediaQuery.devicePixelRatioOf(
                            context,
                          ),
                        ),
                        cacheHeight: quantizedDecodeWidth(
                          logicalWidth: size,
                          devicePixelRatio: MediaQuery.devicePixelRatioOf(
                            context,
                          ),
                        ),
                        errorBuilder:
                            (_, _, _) => _initials(
                              context,
                              initials,
                              size <= 32 ? 12 : 14,
                            ),
                      )
                    else
                      _initials(context, initials, size <= 32 ? 12 : 14),
                  ],
                ),
              ),
            ),
          ),
          if (size > 32)
            Positioned(
              right: 2,
              bottom: 2,
              child: Container(
                width: dotSize,
                height: dotSize,
                decoration: BoxDecoration(
                  color: online ? context.env.accent : context.env.white46,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: context.env.surfaceRaised,
                    width: 2,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    if (!interactive) {
      return avatar;
    }
    return Tooltip(
      message: AppLocalizations.of(context).accountSheetTitle,
      child: MobilePressable(
        semanticLabel: AppLocalizations.of(context).accountSheetTitle,
        pressedScale: 0.94,
        onTap: () => showOmniAccountSheet(context),
        child: avatar,
      ),
    );
  }

  Widget _initials(BuildContext context, String initials, double fontSize) {
    return Center(
      child: Text(
        initials,
        style: TextStyle(
          color: context.env.avatarFg,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// 打开账户面板：头像菜单承载通知、设备、视觉环境与设置等系统能力。
///
/// 面板内容高度封顶 85% 视口并可滚动：矮屏与放大字号下不再溢出。
/// 减弱动效时进出即时完成（noAnimation），面板终态呈现不变。
/// 显式包一层非摄影面 `MobileEnvironmentScope(photographic: false)`，防止从
/// Home 摄影面顶栏打开时继承 `lightPhotographic` 导致浅色模式下白底白字。
Future<void> showOmniAccountSheet(BuildContext ownerContext) {
  return showMobileModalSheet<void>(
    context: ownerContext,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    sheetAnimationStyle:
        MotionToken.prefersReduced(ownerContext)
            ? AnimationStyle.noAnimation
            : null,
    builder: (context) => _AccountSheetHost(ownerContext: ownerContext),
  );
}

class _AccountSheetHost extends StatefulWidget {
  const _AccountSheetHost({required this.ownerContext});

  final BuildContext ownerContext;

  @override
  State<_AccountSheetHost> createState() => _AccountSheetHostState();
}

class _AccountSheetHostState extends State<_AccountSheetHost> {
  Brightness? _brightnessOverride;

  void _onThemeModeSelected(ThemeMode mode) {
    final next = switch (mode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system => MediaQuery.platformBrightnessOf(context),
    };
    if (_brightnessOverride != next) {
      setState(() => _brightnessOverride = next);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BackdropVisualScope(
      data: BackdropVisualData.inactive,
      child: MobileEnvironmentScope(
        photographic: false,
        brightness: _brightnessOverride,
        child: MobileSheetSemantics(
          child: _OmniAccountSheet(
            ownerContext: widget.ownerContext,
            onThemeModeSelected: _onThemeModeSelected,
          ),
        ),
      ),
    );
  }
}

class _OmniAccountSheet extends ConsumerWidget {
  const _OmniAccountSheet({
    required this.ownerContext,
    required this.onThemeModeSelected,
  });

  final BuildContext ownerContext;
  final ValueChanged<ThemeMode> onThemeModeSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final size = MediaQuery.sizeOf(context);
    final isTablet = isMobileTabletModal(context);
    final shortLandscape = size.height <= 480 && size.width > size.height;
    final maxHeight =
        isTablet
            ? (size.height - 56.0).clamp(240.0, 880.0)
            : size.height * (shortLandscape ? 0.94 : 0.85);
    final sheetMaxWidth =
        isTablet ? 560.0 : (size.width >= 600 ? 520.0 : double.infinity);
    final radius =
        isTablet
            ? BorderRadius.circular(20)
            : const BorderRadius.vertical(top: Radius.circular(28));
    return Align(
      alignment: isTablet ? Alignment.center : Alignment.bottomCenter,
      heightFactor: 1.0,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: maxHeight,
          maxWidth: sheetMaxWidth,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: [
              BoxShadow(
                color: context.env.sheetGlow,
                blurRadius: 50,
                offset: Offset(0, isTablet ? 20 : -20),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: MobileEnvBlur(
              sigma: 30,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color:
                      LowPerfScope.isSolidSurface(context)
                          ? context.env.sheetSolid
                          : (context.env.brightness == Brightness.light
                              ? MobileSurfaceTokens.g3SheetLight
                              : MobileSurfaceTokens.g3SheetDark),
                  borderRadius: radius,
                  border:
                      isTablet
                          ? Border.all(color: context.env.line13)
                          : Border(top: BorderSide(color: context.env.line13)),
                ),
                child: SafeArea(
                  top: false,
                  bottom: !isTablet,
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      isTablet ? 26 : 16,
                      isTablet ? 22 : 10,
                      isTablet ? 26 : 16,
                      isTablet ? 24 : 14,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!isTablet) const _SheetHandle(),
                        _AccountSheetHeader(isTablet: isTablet),
                        const _AccountProfileRow(),
                        _AccountQuickThemeRow(
                          onThemeModeSelected: onThemeModeSelected,
                        ),
                        const _AccountQuickSurfaceRow(),
                        const _AccountQuickLanguageRow(),
                        const _AccountStatusRow(),
                        _AccountNavRows(ownerContext: ownerContext),
                      ],
                    ),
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

/// 自绘拖拽把手（40×5，对齐原型 detail.css:348），替代 Material 默认把手。
class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 40,
        height: 5,
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: context.env.line25,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    );
  }
}

/// 账户面板顶部标题栏（对齐原型 App.tsx:592 + kit.tsx:189：Serif 标题 + 48×48 关闭钮）。
class _AccountSheetHeader extends StatelessWidget {
  const _AccountSheetHeader({required this.isTablet});

  final bool isTablet;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              l10n.accountSheetTitle,
              style: TextStyle(
                fontFamily: AppTypography.serifFamily,
                fontFamilyFallback: AppTypography.serifFamilyFallback,
                color: context.env.ink,
                // ignore: font_size_whitelist
                fontSize: isTablet ? 28 : 24,
                fontWeight: FontWeight.w400,
                height: 1.12,
              ),
            ),
          ),
          MobileGlassIconButton(
            vector: OmniIcons.close,
            tooltip: l10n.coreClose,
            size: isTablet ? 40 : 36,
            iconSize: 18,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

class _AccountProfileRow extends ConsumerWidget {
  const _AccountProfileRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider);
    final name = ref.watch(userDisplayNameProvider);
    final email = profile?.email ?? '';
    final avatarUrl = ref.watch(userAvatarUrlProvider);
    final initials = _accountInitials(name);
    return MobilePressable(
      semanticLabel: name,
      onTap:
          () => _closeAnd(
            context,
            (router) => router.push('/profile?section=account'),
          ),
      child: Container(
        constraints: const BoxConstraints(minHeight: 65),
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            ClipOval(
              child: SizedBox(
                width: 52,
                height: 52,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: context.env.avatarBg),
                    if (avatarUrl != null && avatarUrl.isNotEmpty)
                      Image.network(
                        avatarUrl,
                        fit: BoxFit.cover,
                        cacheWidth: quantizedDecodeWidth(
                          logicalWidth: 52,
                          devicePixelRatio: MediaQuery.devicePixelRatioOf(
                            context,
                          ),
                        ),
                        cacheHeight: quantizedDecodeWidth(
                          logicalWidth: 52,
                          devicePixelRatio: MediaQuery.devicePixelRatioOf(
                            context,
                          ),
                        ),
                        errorBuilder:
                            (_, _, _) => _initials(context, initials, 16),
                      )
                    else
                      _initials(context, initials, 16),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.env.ink,
                      fontSize: AppTypography.titleMedium,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (email.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.env.inkMuted,
                          fontSize: AppTypography.labelMicro,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox.square(
              dimension: 43,
              child: Center(
                child: OmniIcon(
                  icon: OmniIcons.chevron,
                  size: 18,
                  color: context.env.inkMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _initials(BuildContext context, String initials, double fontSize) {
    return Center(
      child: Text(
        initials,
        style: TextStyle(
          color: context.env.avatarFg,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// 账户面板顶部三态主题快切（Auto / Light / Dark，对齐原型 AccountSheet）。
class _AccountQuickThemeRow extends ConsumerWidget {
  const _AccountQuickThemeRow({required this.onThemeModeSelected});

  final ValueChanged<ThemeMode> onThemeModeSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final current = ref.watch(appearanceControllerProvider);
    // 对齐原型 `App.tsx:597`：深色 / 浅色 / 跟随系统（Dark / Light / System）。
    final items = <(ThemeMode, String)>[
      (ThemeMode.dark, l10n.settingsThemeDark),
      (ThemeMode.light, l10n.settingsThemeLight),
      (ThemeMode.system, l10n.settingsThemeSystem),
    ];
    return _AccountQuickSegmentedRow<ThemeMode>(
      icon: OmniIcons.sun,
      label: l10n.profileThemeLabel,
      current: current,
      items: items,
      onSelected: (mode) {
        OmniHaptic.tap();
        onThemeModeSelected(mode);
        ref.read(appearanceControllerProvider.notifier).setThemeMode(mode);
      },
    );
  }
}

class _AccountQuickSurfaceRow extends ConsumerWidget {
  const _AccountQuickSurfaceRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final solid = ref.watch(
      desktopAppearanceProvider.select((value) => value.mobileChromeSolid),
    );
    return _AccountQuickSegmentedRow<bool>(
      icon: OmniIcons.sliders,
      label: l10n.mobileChromeSurfaceLabel,
      current: solid,
      items: <(bool, String)>[
        (false, l10n.mobileChromeSurfaceGlass),
        (true, l10n.mobileChromeSurfaceSolid),
      ],
      onSelected: (value) {
        OmniHaptic.tap();
        unawaited(
          ref
              .read(desktopAppearanceProvider.notifier)
              .setMobileChromeSolid(value),
        );
      },
    );
  }
}

class _AccountQuickLanguageRow extends ConsumerWidget {
  const _AccountQuickLanguageRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final languageCode = ref.watch(localeControllerProvider);
    return _AccountQuickSegmentedRow<String>(
      icon: OmniIcons.globe,
      label: l10n.profileLanguageLabel,
      current: languageCode,
      items: const <(String, String)>[('en', 'English'), ('zh', '简体中文')],
      onSelected: (value) {
        OmniHaptic.tap();
        unawaited(
          ref.read(localeControllerProvider.notifier).setLanguage(value),
        );
      },
    );
  }
}

class _AccountQuickSegmentedRow<T> extends StatelessWidget {
  const _AccountQuickSegmentedRow({
    required this.icon,
    required this.label,
    required this.current,
    required this.items,
    required this.onSelected,
  });

  final OmniIconsData icon;
  final String label;
  final T current;
  final List<(T, String)> items;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final width = MediaQuery.sizeOf(context).width;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final narrow = width <= 380;
    final stackVertical = textScale > 1.25 || (narrow && textScale > 1.1);
    final pillHorizontalPadding = narrow ? 9.0 : 12.0;
    final labelHeader = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        OmniIcon(icon: icon, size: 18, color: env.accentInk),
        const SizedBox(width: 9),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: env.ink,
              fontSize: AppTypography.bodyMedium,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
    final segmentedControl = DecoratedBox(
      decoration: BoxDecoration(
        color: solidSurface ? env.segmentBg : env.line07,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var index = 0; index < items.length; index++) ...[
              if (index > 0) const SizedBox(width: 2),
              MobilePressable(
                semanticLabel: items[index].$2,
                pressedScale: 0.96,
                onTap: () => onSelected(items[index].$1),
                child: AnimatedContainer(
                  duration: MotionToken.reduced(context, MotionToken.fast),
                  curve: MotionToken.easeOutMobile,
                  constraints: const BoxConstraints(minHeight: 32),
                  padding: EdgeInsets.symmetric(
                    horizontal: pillHorizontalPadding,
                    vertical: 6,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color:
                        current == items[index].$1
                            ? (LowPerfScope.isSolidSurface(context)
                                ? (env.brightness == Brightness.light
                                    ? MobileSurfaceTokens.segSelectedLightSolid
                                    : MobileSurfaceTokens.segSelectedDarkSolid)
                                : (env.brightness == Brightness.light
                                    ? MobileSurfaceTokens.segSelectedLightGlass
                                    : MobileSurfaceTokens.segSelectedDarkGlass))
                            : Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    items[index].$2,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color:
                          current == items[index].$1 ? env.ink : env.inkMuted,
                      fontSize: AppTypography.bodySmall,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
    // 对齐原型 `index.css:927-932` & `surface.css:129-134`：
    // Solid 模式下卡片用 surfaceRaised（暗 #242426 / 浅 #FFFFFF），轨道用 segmentBg（暗 #121214 / 浅 #E5E5EA）。
    return Container(
      margin: const EdgeInsets.only(top: 13),
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      decoration: BoxDecoration(
        color:
            solidSurface
                ? env.surfaceRaised
                : (env.brightness == Brightness.light
                    ? env.surfaceGlass
                    : env.surfaceTint),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color:
              solidSurface || env.brightness == Brightness.light
                  ? env.line09
                  : env.line07,
        ),
      ),
      child:
          stackVertical
              ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  labelHeader,
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: segmentedControl,
                    ),
                  ),
                ],
              )
              : Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(child: labelHeader),
                  const SizedBox(width: 12),
                  segmentedControl,
                ],
              ),
    );
  }
}

class _AccountStatusRow extends ConsumerWidget {
  const _AccountStatusRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final online = ref.watch(appOnlineStatusProvider).asData?.value != false;
    final counts = _watchShellActivityCounts(ref, includeLocalQueues: true);
    final hasAttention = online && counts.failed > 0;
    final dotColor =
        !online
            ? env.white46
            : hasAttention
            ? env.statusWarning
            : env.accent;
    final tintColor =
        hasAttention
            ? env.statusWarning.withValues(alpha: 0.12)
            : env.accentInk.withValues(alpha: 0.07);
    final statusLabel =
        !online
            ? l10n.accountStatusOffline
            : hasAttention
            ? l10n.accountStatusTasksAttention(counts.failed)
            : l10n.accountStatusHealthy;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 13),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
      decoration: BoxDecoration(
        color: tintColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Flexible(
            flex: 3,
            child: Text(
              statusLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: env.ink,
                fontSize: AppTypography.labelMicro,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: Text(
              online
                  ? l10n.accountStatusSyncNote
                  : l10n.accountStatusOfflineNote,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: env.inkMuted,
                fontSize: AppTypography.labelMicro,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountNavRows extends ConsumerWidget {
  const _AccountNavRows({required this.ownerContext});

  final BuildContext ownerContext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final counts = _watchShellActivityCounts(ref, includeLocalQueues: true);
    final unread = counts.unread;
    final running = counts.running;
    final role = ref.watch(authSessionProvider).value?.user?.role ?? 'MEMBER';
    final isAdmin = role == 'ADMIN' || role == 'SUPER_ADMIN';
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    var backdropSubtitle =
        isZh ? '壁纸与环境氛围' : l10n.accountEntryEnvironmentDefault;
    if (ref.exists(appBackdropControllerProvider)) {
      final bd = ref.watch(appBackdropControllerProvider).asData?.value;
      if (bd != null && bd.settings.enabled) {
        final title = bd.selectedBackdrop?.title.trim() ?? '';
        backdropSubtitle =
            title.isNotEmpty
                ? (isZh ? '当前壁纸 · $title' : 'Active · $title')
                : l10n.desktopBackdropUseOn;
      }
    }
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.env.line13)),
      ),
      child: Column(
        children: [
          _AccountSheetRow(
            icon: OmniIcons.bell,
            label: l10n.accountEntryNotifications,
            subtitle:
                unread > 0
                    ? l10n.accountEntryNotificationsSub(unread)
                    : l10n.accountEntryNotificationsNone,
            badge: unread > 0 ? (unread > 99 ? '99+' : '$unread') : null,
            onTap:
                () => _closeAnd(
                  context,
                  (router) => router.push('/notifications'),
                ),
          ),
          _AccountSheetRow(
            icon: OmniIcons.clock,
            label: l10n.desktopBackgroundTasks,
            subtitle:
                running > 0 || counts.failed > 0
                    ? l10n.desktopTasksSummary(running, counts.failed)
                    : l10n.desktopNothingRunning,
            badge:
                counts.failed > 0
                    ? (counts.failed > 99 ? '99+' : '${counts.failed}')
                    : null,
            dangerBadge: counts.failed > 0,
            onTap: () => _closeAnd(context, (router) => router.push('/tasks')),
          ),
          if (isAdmin)
            _AccountSheetRow(
              icon: OmniIcons.shield,
              label: l10n.desktopNavAdmin,
              subtitle: l10n.portalAdminSubtitle,
              onTap:
                  () => _closeAnd(context, (router) => router.push('/admin')),
            ),
          _AccountSheetRow(
            icon: OmniIcons.image,
            label: l10n.desktopBackdropLibrary,
            subtitle: backdropSubtitle,
            onTap:
                () => _closeAnd(
                  context,
                  (router) => router.push('/profile?section=backdrop'),
                ),
          ),
          _AccountSheetRow(
            icon: OmniIcons.settings,
            label: l10n.accountEntrySettings,
            subtitle: l10n.accountEntrySettingsSub,
            showDivider: false,
            onTap:
                () => _closeAnd(context, (router) => router.push('/profile')),
          ),
        ],
      ),
    );
  }
}

/// 关闭账户面板，等它真正退场后再发起跳转。
///
/// 同帧 pop + push 会让两条路由动画并发：整屏玻璃模糊与两层内容同帧重绘，
/// 而推入页按背景策略是透明表面（见 `RouteEnvironmentSurface`），于是正在
/// 下滑的面板和它的遮罩会从新页面底下透出来。串行化后同一时刻只有一条动画。
///
/// 跳转句柄收 `GoRouter` 而不是沿用面板的 `BuildContext`：面板 pop 之后该
/// context 即失效，延迟执行再走 context 就是跨生命周期访问。看门狗定时器
/// 保证跳转不会被丢掉——兜住任何不再派发 `dismissed` 的退场路径。
void _closeAnd(
  BuildContext sheetContext,
  void Function(GoRouter router) action,
) {
  // 只弹面板自身（modal 路由）；根导航 pop 会炸掉最后一页。
  final router = GoRouter.of(sheetContext);
  final navigator = Navigator.of(sheetContext);
  final animation = ModalRoute.of(sheetContext)?.animation;
  if (animation == null) {
    navigator.pop();
    action(router);
    return;
  }

  var dispatched = false;
  late Timer watchdog;
  late void Function(AnimationStatus) onStatus;

  void dispatch() {
    if (dispatched) {
      return;
    }
    dispatched = true;
    watchdog.cancel();
    animation.removeStatusListener(onStatus);
    action(router);
  }

  onStatus = (status) {
    if (status == AnimationStatus.dismissed) {
      dispatch();
    }
  };
  watchdog = Timer(_sheetDismissWatchdog, dispatch);
  animation.addStatusListener(onStatus);
  navigator.pop();
}

/// 面板退场约 250ms，留一档冗余；超过这个时间还没收到退场事件就照常跳转。
const Duration _sheetDismissWatchdog = Duration(milliseconds: 400);

class _AccountSheetRow extends StatelessWidget {
  const _AccountSheetRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.subtitle,
    this.badge,
    this.dangerBadge = false,
    this.showDivider = true,
  });

  final OmniIconsData icon;
  final String label;

  /// 行副标题（真实数据：未读数 / 设备数 / 壁纸名 / 设置域）。
  final String? subtitle;
  final VoidCallback onTap;

  /// 行尾数量徽标（如未读通知数）。
  final String? badge;

  /// 失败任务等告警徽标使用危险色，对齐原型 `.acc-row .b.bad`。
  final bool dangerBadge;

  /// 是否绘制底部分割线（末行对齐原型 `detail.css:416` 去掉底线）。
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return MobilePressable(
      semanticLabel: label,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 61),
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration:
            showDivider
                ? BoxDecoration(
                  border: Border(bottom: BorderSide(color: context.env.line07)),
                )
                : null,
        child: Row(
          children: [
            Builder(
              builder: (context) {
                final env = context.env;
                final solidSurface = LowPerfScope.isSolidSurface(context);
                final isLight = env.brightness == Brightness.light;
                final wellBg =
                    solidSurface
                        ? (isLight ? env.surfaceGlass : env.surfaceTint)
                        : env.settingIconBg;
                return Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: wellBg,
                    borderRadius: BorderRadius.circular(12),
                    border:
                        solidSurface && isLight
                            ? Border.all(color: env.line09)
                            : null,
                  ),
                  child: Center(
                    child: OmniIcon(
                      icon: icon,
                      size: 20,
                      color: isLight ? env.accentInk : env.accent,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.env.ink,
                      fontSize: AppTypography.bodyMedium,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.env.inkMuted,
                          fontSize: AppTypography.labelSmall,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (badge != null) ...[
              const SizedBox(width: 11),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 19, minHeight: 19),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color:
                        dangerBadge
                            ? context.env.statusDanger
                            : context.env.accent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badge!,
                    style: TextStyle(
                      color:
                          dangerBadge &&
                                  context.env.brightness == Brightness.light
                              ? AppThemePalette.light.onError
                              : context.env.onAccent,
                      fontSize: AppTypography.labelMicro,
                      fontWeight: FontWeight.w700,
                      height: 1.0,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(width: 11),
            OmniIcon(
              icon: OmniIcons.chevron,
              size: 18,
              color: context.env.inkMuted,
            ),
          ],
        ),
      ),
    );
  }
}
