import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/mobile_shell/mobile_account_sheet.dart';
import 'package:omninest/app/providers.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_chrome_tokens.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_glass_tokens.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/notifications/notification_ui.dart';

/// 移动端与平板端左侧导航轨（对齐原型 `tablet-v2.css:323-462`）：
///
/// - `slim == false`（平板 Visual System v2，`shortSide >= 700`）：
///   - 固定宽度 **`72px + safeLeft`**（`--tb-rail: 72px`）；
///   - 六项主导航（`Home / Movies / Music / Photos / Reader / Files`，当 `useSixItemNav == false` 时回退四项）；
///   - `48×30` 弹簧滑动粉彩强调胶囊（`--tb-btn-accent`）仅包裹当前图标舱，文字位于胶囊外；
///   - 底部仅保留 `34px` 账户头像（含在线点与未读徽标），不再放分割线与搜索钮（搜索已统一迁至 `TabletTopbar`）；
///   - 浅色玻璃态恒为透亮日光晶体，严禁随暗壁纸翻黑。
/// - `slim == true`（手机矮横屏 `height <= 480 && landscape`）：
///   - 沿用 64dp（实底 60dp）四项极简图标轨。
class MobileTabletRail extends ConsumerWidget {
  const MobileTabletRail({
    required this.selectedIndex,
    required this.onSelected,
    required this.slim,
    this.solidChrome = false,
    this.useSixItemNav = true,
    super.key,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool slim;
  final bool solidChrome;
  final bool useSixItemNav;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final isLight = env.brightness == Brightness.light;
    final lowPerf = LowPerfScope.isLowPerf(context);
    final highContrast = MediaQuery.highContrastOf(context);
    final noBlur = solidChrome || lowPerf || highContrast;
    final mediaPadding = MediaQuery.paddingOf(context);

    if (slim) {
      return _buildSlimPhoneRail(
        context,
        l10n: l10n,
        env: env,
        isLight: isLight,
        lowPerf: lowPerf,
        highContrast: highContrast,
        noBlur: noBlur,
        mediaPadding: mediaPadding,
      );
    }

    final accent = ref.watch(
      desktopAppearanceProvider.select((value) => value.accent),
    );
    final tb = TabletV2Tokens.of(
      context,
      accent: accent,
      solidOverride: solidChrome || highContrast,
    );
    final unread = ref.watch(unreadCountProvider);
    final items =
        useSixItemNav
            ? <({OmniIconsData icon, String label})>[
              (icon: OmniIcons.home, label: l10n.mobileNavHome),
              (icon: OmniIcons.film, label: l10n.moduleMoviesTitle),
              (icon: OmniIcons.music, label: l10n.moduleMusicTitle),
              (icon: OmniIcons.image, label: l10n.modulePhotosTitle),
              (icon: OmniIcons.book, label: l10n.mobileNavReader),
              (icon: OmniIcons.folder, label: l10n.mobileNavFiles),
            ]
            : <({OmniIconsData icon, String label})>[
              (icon: OmniIcons.home, label: l10n.mobileNavHome),
              (icon: OmniIcons.library, label: l10n.mobileNavLibrary),
              (icon: OmniIcons.book, label: l10n.mobileNavReader),
              (icon: OmniIcons.folder, label: l10n.mobileNavFiles),
            ];

    final railWidth = TabletV2Tokens.railWidth + mediaPadding.left;
    // 大字号无障碍缩放（1.3x–1.6x）下按比例增高单项高度并限制短标签上限 1.2x，
    // 防止 30px 图标舱 + 标签超出固定 50px 引发全部 6 项 2px 底部溢出。
    final clampedScale = MediaQuery.textScalerOf(
      context,
    ).scale(1.0).clamp(1.0, 1.2);
    final itemHeight = 50.0 + ((clampedScale - 1.0) * 14.0).ceilToDouble();
    const itemGap = 8.0;
    const navWidth = 56.0;
    final safeIndex = selectedIndex.clamp(0, items.length - 1);

    final navSection = SizedBox(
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
            top: 2.0 + safeIndex * (itemHeight + itemGap),
            left: 4.0,
            width: 48.0,
            height: 30.0,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: tb.btnAccent,
                  borderRadius: BorderRadius.circular(15),
                  boxShadow:
                      tb.isSolid
                          ? const <BoxShadow>[]
                          : const <BoxShadow>[
                            BoxShadow(
                              color: Color(0x3D000000),
                              blurRadius: 12,
                              spreadRadius: -4,
                              offset: Offset(0, 4),
                            ),
                          ],
                ),
              ),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const SizedBox(height: itemGap),
                _TabletV2RailNavButton(
                  icon: items[i].icon,
                  label: items[i].label,
                  selected: safeIndex == i,
                  width: navWidth,
                  height: itemHeight,
                  activeIconColor: tb.btnAccentInk,
                  activeLabelColor: tb.panelInk,
                  idleColor: tb.panelMuted,
                  hoverFillColor: tb.line,
                  onTap: () => onSelected(i),
                ),
              ],
            ],
          ),
        ],
      ),
    );

    final topPad = mediaPadding.top > 22.0 ? mediaPadding.top : 22.0;
    final bottomPad = mediaPadding.bottom > 18 ? mediaPadding.bottom : 18.0;

    final railColumn = Column(
      mainAxisAlignment: MainAxisAlignment.start,
      children: [
        _RailBrandLogo(
          accent: tb.progAccent,
          label: l10n.mobileNavHome,
          onTap: () => onSelected(0),
        ),
        const SizedBox(height: 20),
        navSection,
        const Spacer(),
        const SizedBox(height: 10),
        _RailAccountAvatarOnlyButton(
          label: l10n.accountSheetTitle,
          isLight: isLight,
          unreadCount: unread,
        ),
      ],
    );

    final surface = Container(
      key: const ValueKey('omninest.mobile.tablet-rail'),
      width: railWidth,
      decoration: tb.railDecoration(),
      child: Padding(
        padding: EdgeInsets.only(
          top: topPad,
          bottom: bottomPad,
          left: mediaPadding.left,
        ),
        child: LayoutBuilder(
          builder:
              (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(child: railColumn),
                ),
              ),
        ),
      ),
    );

    if (noBlur || tb.blurSigma <= 0) {
      return surface;
    }
    return ClipRect(
      child: MobileEnvBlur(
        sigma: tb.blurSigma,
        saturation: tb.blurSaturation,
        child: surface,
      ),
    );
  }

  Widget _buildSlimPhoneRail(
    BuildContext context, {
    required AppLocalizations l10n,
    required MobileEnvPalette env,
    required bool isLight,
    required bool lowPerf,
    required bool highContrast,
    required bool noBlur,
    required EdgeInsets mediaPadding,
  }) {
    final tokens = MobileGlassTokens.of(env.brightness);
    final backdrop = BackdropVisualScope.of(context);
    final lightOnDarkBackdrop =
        !solidChrome &&
        !highContrast &&
        isLight &&
        backdrop.shouldUseLightInkOnBody(env);
    final opaque =
        solidChrome || highContrast || (lowPerf && !lightOnDarkBackdrop);
    final items = [
      (icon: OmniIcons.home, label: l10n.mobileNavHome),
      (icon: OmniIcons.library, label: l10n.mobileNavLibrary),
      (icon: OmniIcons.book, label: l10n.mobileNavReader),
      (icon: OmniIcons.folder, label: l10n.mobileNavFiles),
    ];
    final railWidth = (opaque ? 60.0 : 64.0) + mediaPadding.left;
    final Color idleInk;
    if (opaque) {
      idleInk =
          isLight
              ? MobileChromeTokens.railLightMuted
              : MobileChromeTokens.railDarkMuted;
    } else if (lightOnDarkBackdrop) {
      idleInk = Colors.white.withValues(alpha: 0.74);
    } else if (isLight) {
      idleInk = MobileChromeTokens.railLightMuted;
    } else {
      idleInk = Colors.white.withValues(alpha: 0.62);
    }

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
            width: 0.5,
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
          right: BorderSide(color: tokens.solidBorder, width: 0.5),
        ),
      );
    } else {
      decoration = BoxDecoration(
        color: tokens.landscapeRailFill,
        border: Border(
          right: BorderSide(color: tokens.landscapeRailHairline, width: 0.5),
        ),
        boxShadow: <BoxShadow>[tokens.landscapeRailShadow],
      );
    }

    final topPad = mediaPadding.top > 6 ? mediaPadding.top : 6.0;
    final bottomPad = mediaPadding.bottom > 6 ? mediaPadding.bottom : 6.0;

    final surface = Container(
      key: const ValueKey('omninest.mobile.tablet-rail'),
      width: railWidth,
      decoration: decoration,
      child: Padding(
        padding: EdgeInsets.only(
          top: topPad,
          bottom: bottomPad,
          left: mediaPadding.left,
        ),
        child: Column(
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
        ),
      ),
    );
    if (noBlur) {
      return surface;
    }
    return ClipRect(
      child: MobileEnvBlur(sigma: 14, saturation: 1.22, child: surface),
    );
  }
}

/// 顶部三柱品牌锚点（对齐 `tablet-v2.css:342-350` `.rail-brand` + `.rail-logo`）。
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
          width: 44,
          height: 36,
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

class _TabletV2RailNavButton extends StatefulWidget {
  const _TabletV2RailNavButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.width,
    required this.height,
    required this.activeIconColor,
    required this.activeLabelColor,
    required this.idleColor,
    required this.hoverFillColor,
    required this.onTap,
  });

  final OmniIconsData icon;
  final String label;
  final bool selected;
  final double width;
  final double height;
  final Color activeIconColor;
  final Color activeLabelColor;
  final Color idleColor;
  final Color hoverFillColor;
  final VoidCallback onTap;

  @override
  State<_TabletV2RailNavButton> createState() => _TabletV2RailNavButtonState();
}

class _TabletV2RailNavButtonState extends State<_TabletV2RailNavButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final active = widget.selected;
    final fg = active || _hovered ? widget.activeLabelColor : widget.idleColor;
    return Tooltip(
      message: widget.label,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: MobilePressable(
          semanticLabel: widget.label,
          pressedScale: 0.93,
          onTap: widget.onTap,
          child: SizedBox(
            width: widget.width,
            height: widget.height,
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  AnimatedContainer(
                    duration: MotionToken.reduced(context, MotionToken.fast),
                    width: 48,
                    height: 30,
                    decoration: BoxDecoration(
                      color:
                          !active && _hovered
                              ? widget.hoverFillColor
                              : Colors.transparent,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Center(
                      child: OmniIcon(
                        icon: widget.icon,
                        size: 19,
                        color: active ? widget.activeIconColor : fg,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Flexible(
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.2,
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: fg,
                          fontSize: AppTypography.labelMicro,
                          fontWeight:
                              active ? FontWeight.w600 : FontWeight.w500,
                          height: 1.1,
                          letterSpacing: 0.1,
                        ),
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

/// 平板 v2 侧轨底部纯头像入口（34×34 头像 + 在线点 + 未读红点，无文字标签与搜索钮）。
class _RailAccountAvatarOnlyButton extends ConsumerWidget {
  const _RailAccountAvatarOnlyButton({
    required this.label,
    required this.isLight,
    required this.unreadCount,
  });

  final String label;
  final bool isLight;
  final int unreadCount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(appOnlineStatusProvider).asData?.value != false;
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
          width: 56,
          height: 44,
          child: Center(
            child: SizedBox(
              width: 34,
              height: 34,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Center(
                    child: MobileAccountAvatar(size: 34, interactive: false),
                  ),
                  Positioned(
                    right: -1,
                    bottom: -1,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color:
                            online
                                ? MobileChromeTokens.railOnlineDot
                                : context.env.white46,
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
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x4D000000),
                              blurRadius: 6,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Text(
                          unreadCount > 9 ? '9+' : '$unreadCount',
                          textScaler: TextScaler.noScaling,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: AppTypography.labelMicro,
                            fontWeight: FontWeight.w700,
                            height: 1,
                          ),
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
