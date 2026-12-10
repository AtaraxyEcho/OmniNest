import 'dart:async';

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
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';

/// 移动端壳层左侧玻璃导航轨（对齐原型 `.tablet-rail` 与 `liquid.css:1056-1077` 手机横屏侧轨）。
///
/// - `slim == false`（平板 `>= 700dp`）：宽 `96/100dp + safeLeft`，四空间 `72×66 / 74×68`
///   胶囊按钮 + 底部 Search 与 Account 入口，矮横屏平板（`height <= 560`）支持纵向滚动防溢出；
/// - `slim == true`（手机矮横屏 `height <= 480 && landscape`）：贴边宽 `64dp + safeLeft`，
///   四空间 `48×40` 图标钮均匀分布（Search 与 Account 悬浮在顶栏右侧）；
/// - 实底、系统高对比度或低性能模式自动去模糊落不透明表面。
class MobileTabletRail extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final tokens = MobileGlassTokens.of(env.brightness);
    final lowPerf = LowPerfScope.isLowPerf(context);
    final highContrast = MediaQuery.highContrastOf(context);
    final opaque = solidChrome || lowPerf || highContrast;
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
    // 对齐 liquid.css:1060 `calc(64px + env(safe-area-inset-left))`：安全区叠加在外宽，
    // 保证横屏刘海/挖孔不挤压图标命中区。
    final railWidth = baseWidth + mediaPadding.left;
    final compactHeight = !slim && viewport.height <= 560;
    final railColumn = Column(
      mainAxisAlignment:
          slim ? MainAxisAlignment.spaceEvenly : MainAxisAlignment.start,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          _RailDestinationButton(
            icon: items[i].icon,
            label: items[i].label,
            selected: selectedIndex == i,
            slim: slim,
            solidChrome: opaque,
            compactHeight: compactHeight,
            onTap: () => onSelected(i),
          ),
          if (!slim) const SizedBox(height: 4),
        ],
        if (!slim) ...[
          if (compactHeight) const SizedBox(height: 12) else const Spacer(),
          _RailDestinationButton(
            icon: OmniIcons.search,
            label: l10n.searchTitle,
            selected: false,
            slim: false,
            solidChrome: opaque,
            compactHeight: compactHeight,
            onTap: () => unawaited(context.push('/search')),
          ),
          const SizedBox(height: 6),
          _RailAccountButton(
            label: l10n.accountSheetTitle,
            compactHeight: compactHeight,
          ),
        ],
      ],
    );

    final Color backgroundColor;
    final Color borderColor;
    if (solidChrome) {
      backgroundColor = MobileChromeTokens.surface(
        brightness: env.brightness,
        miniPlayer: false,
      );
      borderColor = MobileChromeTokens.line(env.brightness);
    } else if (lowPerf || highContrast) {
      backgroundColor = tokens.solidFill;
      borderColor = tokens.solidBorder;
    } else if (slim) {
      backgroundColor = tokens.landscapeRailFill;
      borderColor = tokens.landscapeRailHairline;
    } else {
      backgroundColor = env.stage.withValues(alpha: 0.72);
      borderColor = env.line09;
    }

    final topPad =
        slim
            ? (mediaPadding.top > 6 ? mediaPadding.top : 6.0)
            : (mediaPadding.top > (compactHeight ? 12 : 24)
                ? mediaPadding.top
                : (compactHeight ? 12.0 : 24.0));
    final bottomPad =
        slim
            ? (mediaPadding.bottom > 6 ? mediaPadding.bottom : 6.0)
            : (mediaPadding.bottom > 22 ? mediaPadding.bottom : 22.0);

    final surface = Container(
      key: const ValueKey('omninest.mobile.tablet-rail'),
      width: railWidth,
      decoration: BoxDecoration(
        color: backgroundColor,
        border: Border(
          right: BorderSide(color: borderColor, width: slim ? 0.5 : 1.0),
        ),
        boxShadow:
            slim && !opaque ? <BoxShadow>[tokens.landscapeRailShadow] : null,
      ),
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
    if (opaque) {
      return surface;
    }
    return ClipRect(
      child: MobileEnvBlur(
        sigma: slim ? 24 : 26,
        saturation: slim ? 1.4 : 1.0,
        child: surface,
      ),
    );
  }
}

class _RailDestinationButton extends StatelessWidget {
  const _RailDestinationButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.slim,
    required this.solidChrome,
    required this.compactHeight,
    required this.onTap,
  });

  final OmniIconsData icon;
  final String label;
  final bool selected;
  final bool slim;
  final bool solidChrome;
  final bool compactHeight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final isLight = env.brightness == Brightness.light;
    final tokens = MobileGlassTokens.of(env.brightness);
    final idleInk =
        slim && !solidChrome
            ? tokens.landscapeRailIdleInk
            : (isLight ? const Color(0x99121814) : const Color(0x99FFFFFF));
    final activeInk = tokens.landscapeRailActiveInk;
    final fg = selected ? activeInk : idleInk;
    final wide =
        MediaQuery.sizeOf(context).width >= ResponsiveBreakpoints.tabletRail;
    // 对齐 foundation.css:190（手机横屏 48×40）及平板两档（72×66 / 74×68）。
    final buttonWidth = slim ? 48.0 : (wide ? 74.0 : 72.0);
    final buttonHeight =
        slim ? 40.0 : (compactHeight ? 52.0 : (wide ? 68.0 : 66.0));
    return Tooltip(
      message: label,
      child: MobilePressable(
        semanticLabel: label,
        pressedScale: 0.94,
        onTap: onTap,
        child: AnimatedContainer(
          duration: MotionToken.reduced(context, MotionToken.fast),
          curve: MotionToken.easeOutMobile,
          width: buttonWidth,
          height: buttonHeight,
          decoration: BoxDecoration(
            color: selected ? env.accent : Colors.transparent,
            borderRadius: BorderRadius.circular(slim ? 14 : 18),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OmniIcon(icon: icon, size: 22, color: fg),
              if (!slim) ...[
                const SizedBox(height: 5),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fg,
                    fontSize: AppTypography.labelSmall,
                    fontWeight: FontWeight.w400,
                    height: 1.1,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RailAccountButton extends StatelessWidget {
  const _RailAccountButton({required this.label, required this.compactHeight});

  final String label;
  final bool compactHeight;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final isLight = env.brightness == Brightness.light;
    final idleInk = isLight ? const Color(0x99121814) : const Color(0x99FFFFFF);
    final wide =
        MediaQuery.sizeOf(context).width >= ResponsiveBreakpoints.tabletRail;
    return Tooltip(
      message: label,
      child: MobilePressable(
        semanticLabel: label,
        pressedScale: 0.94,
        onTap: () => showOmniAccountSheet(context),
        child: SizedBox(
          width: wide ? 74 : 72,
          height: compactHeight ? 52 : (wide ? 68 : 66),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const MobileAccountAvatar(size: 30, interactive: false),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: idleInk,
                  fontSize: AppTypography.labelSmall,
                  fontWeight: FontWeight.w400,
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
