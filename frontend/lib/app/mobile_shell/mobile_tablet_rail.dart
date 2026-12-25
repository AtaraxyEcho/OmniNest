import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/mobile_shell/mobile_account_sheet.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_chrome_tokens.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_glass_tokens.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/features/notifications/notification_ui.dart';

/// 移动端壳层左侧导航轨（严格对齐 `tablet.css:248-350`、`glass.css:392-480`、`surface.css:114-120`）。
///
/// - `slim == false`（平板 `shortSide >= 700`）：宽 `96/100dp + safeLeft`，顶部三柱品牌锚点
///   `.rail-logo`、中部四空间共享弹簧滑块 `.rail-glider`（380ms overshoot）、底部 34px 分割线 +
///   Search + 带在线绿点与未读红点的 Account 入口；
/// - `slim == true`（手机矮横屏 `height <= 480 && landscape`）：贴边宽 `64dp + safeLeft`，
///   四空间 `48×40` 图标钮均匀分布；
/// - 实底 / 低性能 / 高对比度模式严格去模糊并落入纯中性 Apple/iOS 色阶。
class MobileTabletRail extends ConsumerWidget {
  const MobileTabletRail({
    required this.selectedIndex,
    required this.onSelected,
    required this.slim,
    this.solidChrome = false,
    super.key,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool slim;
  final bool solidChrome;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final isLight = env.brightness == Brightness.light;
    final tokens = MobileGlassTokens.of(env.brightness);
    final lowPerf = LowPerfScope.isLowPerf(context);
    final highContrast = MediaQuery.highContrastOf(context);
    final noBlur = solidChrome || lowPerf || highContrast;
    final backdrop = BackdropVisualScope.of(context);
    final lightOnDarkBackdrop =
        !solidChrome &&
        !highContrast &&
        isLight &&
        backdrop.shouldUseLightInkOnBody(env);
    final opaque =
        solidChrome || highContrast || (lowPerf && !lightOnDarkBackdrop);
    final unread = ref.watch(unreadCountProvider);

    final items = [
      (icon: OmniIcons.home, label: l10n.mobileNavHome),
      (icon: OmniIcons.library, label: l10n.mobileNavLibrary),
      (icon: OmniIcons.book, label: l10n.mobileNavReader),
      (icon: OmniIcons.folder, label: l10n.mobileNavFiles),
    ];
    final viewport = MediaQuery.sizeOf(context);
    final mediaPadding = MediaQuery.paddingOf(context);
    final baseWidth =
        slim
            ? (opaque ? 60.0 : 64.0)
            : (ResponsiveBreakpoints.showsTabletRail(viewport.width)
                ? 100.0
                : 96.0);
    final railWidth = baseWidth + mediaPadding.left;
    final compactHeight = !slim && viewport.height <= 560;
    final itemHeight = compactHeight ? 52.0 : 62.0;
    const itemGap = 6.0;
    final navWidth = slim ? 48.0 : 74.0;

    final Color activeInk;
    final Color idleInk;
    final Color gliderFill;
    final Color gliderBorder;
    if (opaque) {
      activeInk =
          isLight
              ? MobileChromeTokens.railLightInk
              : MobileChromeTokens.railDarkInk;
      idleInk =
          isLight
              ? MobileChromeTokens.railLightMuted
              : MobileChromeTokens.railDarkMuted;
      gliderFill =
          isLight
              ? MobileChromeTokens.railSolidGliderLight
              : MobileChromeTokens.railSolidGliderDark;
      gliderBorder = MobileChromeTokens.line(env.brightness);
    } else if (lightOnDarkBackdrop) {
      activeInk = Colors.white;
      idleInk = Colors.white.withValues(alpha: 0.74);
      gliderFill = Colors.white.withValues(alpha: 0.22);
      gliderBorder = Colors.white.withValues(alpha: 0.34);
    } else if (isLight) {
      activeInk = MobileChromeTokens.railLightInk;
      idleInk = MobileChromeTokens.railLightMuted;
      gliderFill = Colors.white.withValues(alpha: 0.72);
      gliderBorder = Colors.white.withValues(alpha: 0.88);
    } else {
      activeInk = MobileChromeTokens.railDarkInk;
      idleInk = Colors.white.withValues(alpha: 0.62);
      gliderFill = Colors.white.withValues(alpha: 0.14);
      gliderBorder = Colors.white.withValues(alpha: 0.22);
    }

    final Widget navSection =
        slim
            ? Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (var i = 0; i < items.length; i++)
                  _SlimRailButton(
                    icon: items[i].icon,
                    label: items[i].label,
                    selected: selectedIndex == i,
                    activeInk: tokens.landscapeRailActiveInk,
                    idleInk:
                        (opaque || lightOnDarkBackdrop)
                            ? idleInk
                            : tokens.landscapeRailIdleInk,
                    activeFill: env.accent,
                    onTap: () => onSelected(i),
                  ),
              ],
            )
            : SizedBox(
              width: navWidth,
              height: items.length * itemHeight + (items.length - 1) * itemGap,
              child: Stack(
                children: [
                  AnimatedPositioned(
                    key: const ValueKey('omninest.mobile.tablet-rail-glider'),
                    duration: MotionToken.reduced(
                      context,
                      MotionToken.tabletRailGlider,
                    ),
                    curve: MotionToken.tabletRailCurve,
                    top:
                        selectedIndex.clamp(0, items.length - 1) *
                        (itemHeight + itemGap),
                    left: 0,
                    right: 0,
                    height: itemHeight,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: gliderFill,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: gliderBorder),
                        ),
                      ),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < items.length; i++) ...[
                        if (i > 0) const SizedBox(height: itemGap),
                        _TabletRailNavButton(
                          icon: items[i].icon,
                          label: items[i].label,
                          selected: selectedIndex == i,
                          width: navWidth,
                          height: itemHeight,
                          color: selectedIndex == i ? activeInk : idleInk,
                          onTap: () => onSelected(i),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            );

    final railColumn = Column(
      mainAxisAlignment:
          slim ? MainAxisAlignment.spaceEvenly : MainAxisAlignment.start,
      children: [
        if (!slim) ...[
          _RailBrandLogo(
            accent: lightOnDarkBackdrop ? Colors.white : env.accent,
            label: l10n.mobileNavHome,
            onTap: () => onSelected(0),
          ),
          SizedBox(height: compactHeight ? 10 : 18),
        ],
        if (slim) Expanded(child: navSection) else navSection,
        if (!slim) ...[
          if (compactHeight) const SizedBox(height: 12) else const Spacer(),
          Container(
            width: 34,
            height: 1,
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: idleInk.withValues(alpha: 0.24),
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          _TabletRailNavButton(
            icon: OmniIcons.search,
            label: l10n.searchTitle,
            selected: false,
            width: navWidth,
            height: compactHeight ? 48 : 58,
            color: idleInk,
            onTap: () => unawaited(context.push('/search')),
          ),
          const SizedBox(height: 4),
          _RailAccountButton(
            label: l10n.accountSheetTitle,
            width: navWidth,
            height: compactHeight ? 48 : 58,
            ink: idleInk,
            isLight: isLight && !lightOnDarkBackdrop,
            unreadCount: unread,
          ),
        ],
      ],
    );

    final BoxDecoration decoration;
    if (solidChrome) {
      decoration = BoxDecoration(
        color:
            isLight
                ? MobileChromeTokens.railSolidLight
                : MobileChromeTokens.railSolidDark,
        border: Border(
          right: BorderSide(
            color: MobileChromeTokens.line(env.brightness),
            width: slim ? 0.5 : 1.0,
          ),
        ),
      );
    } else if (lightOnDarkBackdrop) {
      decoration = BoxDecoration(
        color:
            lowPerf
                ? MobileChromeTokens.railSolidDark.withValues(alpha: 0.86)
                : null,
        gradient:
            lowPerf
                ? null
                : const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    MobileChromeTokens.railGlassOnDarkBgTop,
                    MobileChromeTokens.railGlassOnDarkBgBottom,
                  ],
                ),
        border: Border(
          right: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
        ),
      );
    } else if (lowPerf || highContrast) {
      decoration = BoxDecoration(
        color: tokens.solidFill,
        border: Border(
          right: BorderSide(color: tokens.solidBorder, width: slim ? 0.5 : 1.0),
        ),
      );
    } else if (slim) {
      decoration = BoxDecoration(
        color: tokens.landscapeRailFill,
        border: Border(
          right: BorderSide(color: tokens.landscapeRailHairline, width: 0.5),
        ),
        boxShadow: <BoxShadow>[tokens.landscapeRailShadow],
      );
    } else if (isLight) {
      decoration = BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            MobileChromeTokens.railGlassLightTop,
            MobileChromeTokens.railGlassLightBottom,
          ],
        ),
        border: Border(
          right: BorderSide(color: Colors.white.withValues(alpha: 0.64)),
        ),
      );
    } else {
      decoration = BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            MobileChromeTokens.railGlassDarkTop,
            MobileChromeTokens.railGlassDarkBottom,
          ],
        ),
        border: Border(
          right: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
        ),
      );
    }

    final topPad =
        slim
            ? (mediaPadding.top > 6 ? mediaPadding.top : 6.0)
            : (compactHeight
                ? (mediaPadding.top > 12 ? mediaPadding.top : 12.0)
                : (mediaPadding.top > 20 ? mediaPadding.top : 20.0));
    final bottomPad =
        slim
            ? (mediaPadding.bottom > 6 ? mediaPadding.bottom : 6.0)
            : (compactHeight
                ? (mediaPadding.bottom > 12 ? mediaPadding.bottom : 12.0)
                : (mediaPadding.bottom > 20 ? mediaPadding.bottom : 20.0));

    final surface = Container(
      key: const ValueKey('omninest.mobile.tablet-rail'),
      width: railWidth,
      decoration: decoration,
      child: Padding(
        padding: EdgeInsets.only(
          top: topPad,
          bottom: bottomPad,
          left: mediaPadding.left + (slim ? 0 : 10),
          right: slim ? 0 : 10,
        ),
        child:
            compactHeight
                ? SingleChildScrollView(child: railColumn)
                : railColumn,
      ),
    );
    if (noBlur) {
      return surface;
    }
    return ClipRect(
      child: MobileEnvBlur(
        // 对齐原型 glass.css:393-431：侧轨保持 14px / 1.22 清透模糊，避免 26px 过糊。
        sigma: 14,
        saturation: 1.22,
        child: surface,
      ),
    );
  }
}

/// 顶部三柱品牌锚点（对齐 `tablet.css:257-279` `.rail-brand` + `.rail-logo`）。
class _RailBrandLogo extends StatelessWidget {
  const _RailBrandLogo({
    required this.accent,
    required this.label,
    required this.onTap,
  });

  final Color accent;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: MobilePressable(
        semanticLabel: label,
        pressedScale: 0.90,
        onTap: onTap,
        child: SizedBox(
          width: 46,
          height: 42,
          child: Center(
            child: SizedBox(
              height: 18,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _brandBar(10, accent.withValues(alpha: 0.72)),
                  const SizedBox(width: 3),
                  _brandBar(18, accent),
                  const SizedBox(width: 3),
                  _brandBar(13, accent.withValues(alpha: 0.88)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _brandBar(double height, Color color) => Container(
    width: 3.5,
    height: height,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(99),
    ),
  );
}

class _TabletRailNavButton extends StatelessWidget {
  const _TabletRailNavButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.width,
    required this.height,
    required this.color,
    required this.onTap,
  });

  final OmniIconsData icon;
  final String label;
  final bool selected;
  final double width;
  final double height;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: MobilePressable(
        semanticLabel: label,
        pressedScale: 0.93,
        onTap: onTap,
        child: SizedBox(
          width: width,
          height: height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                duration: MotionToken.reduced(context, MotionToken.fast),
                curve: MotionToken.tabletRailCurve,
                scale: selected ? 1.06 : 1.0,
                child: OmniIcon(icon: icon, size: 22, color: color),
              ),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: AppTypography.labelSmall,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SlimRailButton extends StatelessWidget {
  const _SlimRailButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.activeInk,
    required this.idleInk,
    required this.activeFill,
    required this.onTap,
  });

  final OmniIconsData icon;
  final String label;
  final bool selected;
  final Color activeInk;
  final Color idleInk;
  final Color activeFill;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? activeInk : idleInk;
    return Tooltip(
      message: label,
      child: MobilePressable(
        semanticLabel: label,
        pressedScale: 0.94,
        onTap: onTap,
        child: AnimatedContainer(
          duration: MotionToken.reduced(context, MotionToken.fast),
          curve: MotionToken.easeOutMobile,
          width: 48,
          height: 44,
          decoration: BoxDecoration(
            color: selected ? activeFill : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Center(child: OmniIcon(icon: icon, size: 22, color: fg)),
        ),
      ),
    );
  }
}

class _RailAccountButton extends StatelessWidget {
  const _RailAccountButton({
    required this.label,
    required this.width,
    required this.height,
    required this.ink,
    required this.isLight,
    required this.unreadCount,
  });

  final String label;
  final double width;
  final double height;
  final Color ink;
  final bool isLight;
  final int unreadCount;

  @override
  Widget build(BuildContext context) {
    final ringColor =
        isLight
            ? MobileChromeTokens.railOnlineRingLight
            : MobileChromeTokens.railOnlineRingDark;
    return Tooltip(
      message: label,
      child: MobilePressable(
        semanticLabel: label,
        pressedScale: 0.93,
        onTap: () => showOmniAccountSheet(context),
        child: SizedBox(
          width: width,
          height: height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 32,
                height: 32,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Center(
                      child: MobileAccountAvatar(size: 32, interactive: false),
                    ),
                    Positioned(
                      right: -1,
                      bottom: -1,
                      child: Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: MobileChromeTokens.railOnlineDot,
                          shape: BoxShape.circle,
                          border: Border.all(color: ringColor, width: 2),
                        ),
                      ),
                    ),
                    if (unreadCount > 0)
                      Positioned(
                        top: -4,
                        right: -6,
                        child: Container(
                          constraints: const BoxConstraints(minWidth: 16),
                          height: 16,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: MobileChromeTokens.railUnreadBadgeBg,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            unreadCount > 99 ? '99+' : '$unreadCount',
                            textScaler: TextScaler.noScaling,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: AppTypography.labelSmall,
                              fontWeight: FontWeight.w700,
                              height: 1,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: ink,
                  fontSize: AppTypography.labelSmall,
                  fontWeight: FontWeight.w500,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
