import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/feature/photos_chrome_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_viewer_stage_layout.dart';

/// 照片详情/幻灯片信息与分享面板的宿主。
///
/// - 桌面/非托管宽屏（≥[photoPanelCompactBreakpoint]）：右侧贴边侧滑栏；
/// - 托管平板横屏（宽 ≥ 820 且横屏）：右侧悬浮玻璃抽屉（不遮挡左侧照片，支持右滑关闭）；
/// - 托管平板竖屏与手机：底部玻璃抽屉（支持下拉关闭，平板竖屏限高 56% 保留上方画面）。
class PhotoPanelHost extends StatelessWidget {
  const PhotoPanelHost({
    required this.visible,
    required this.onClose,
    required this.child,
    this.width = photoInfoPanelWidth,
    this.desktopStyle = false,
    super.key,
  });

  final bool visible;

  /// 关闭面板的回调：点击外部区域、侧滑或下拉超过阈值时触发。
  final VoidCallback onClose;

  final Widget child;
  final double width;
  final bool desktopStyle;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final hosted = !desktopStyle && MobileShellScope.isHosted(context);
    final isTablet = hosted && ResponsiveBreakpoints.isTabletViewport(size);
    final tabletSideDrawer = isTablet && isPhotoTabletSideDrawerLayout(size);
    final solidSurface = LowPerfScope.isSolidSurface(context);

    if (tabletSideDrawer) {
      final drawerWidth = photoTabletSideDrawerWidth(size.width);
      final safe = MediaQuery.paddingOf(context);
      final topInset = math.max(safe.top, 12.0) + 8.0;
      final bottomInset = math.max(safe.bottom, 12.0) + 8.0;
      return Positioned(
        top: topInset,
        right: 14,
        bottom: bottomInset,
        width: drawerWidth,
        child: IgnorePointer(
          ignoring: !visible,
          child: AnimatedSlide(
            offset: visible ? Offset.zero : const Offset(1.08, 0),
            duration: MotionToken.reduced(context, MotionToken.sheetEnter),
            curve: MotionToken.curve,
            child: AnimatedOpacity(
              opacity: visible ? 1 : 0,
              duration: MotionToken.reduced(context, MotionToken.pageSwitch),
              alwaysIncludeSemantics: true,
              child: GestureDetector(
                onHorizontalDragEnd: (details) {
                  if ((details.primaryVelocity ?? 0) > 260) {
                    onClose();
                  }
                },
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child:
                      visible
                          ? MobileEnvBlur(
                            sigma: solidSurface ? 0 : 28,
                            saturation: 1.45,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                child,
                                if (!solidSurface)
                                  const Positioned.fill(
                                    child: IgnorePointer(
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            stops: [0.0, 0.36, 1.0],
                                            colors: [
                                              PhotosChromeColors
                                                  .tabletDrawerSheen,
                                              Colors.transparent,
                                              Colors.transparent,
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                Positioned(
                                  top: 15,
                                  right: 15,
                                  child: MobileGlassIconButton(
                                    tooltip:
                                        MaterialLocalizations.of(
                                          context,
                                        ).closeButtonTooltip,
                                    vector: OmniIcons.close,
                                    size: 34,
                                    iconSize: 15,
                                    onPressed: onClose,
                                  ),
                                ),
                              ],
                            ),
                          )
                          : const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (isTablet || size.width < photoPanelCompactBreakpoint) {
      final maxBottomHeight =
          isTablet
              ? math.max(280.0, size.height * 0.56)
              : math.max(240.0, size.height * 0.8);
      final sheet = ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: isTablet ? 600.0 : double.infinity,
          maxHeight: maxBottomHeight,
        ),
        // 底部安全区由面板装饰内侧的 SafeArea 处理，避免手势区空白。
        child:
            !visible
                ? const SizedBox.shrink()
                : desktopStyle
                ? child
                : ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                  child: MobileEnvBlur(
                    sigma: solidSurface ? 0 : 24,
                    saturation: 1.38,
                    child: Stack(
                      children: [
                        child,
                        Positioned(
                          top: 8,
                          left: 0,
                          right: 0,
                          child: Center(
                            child: Container(
                              width: 40,
                              height: 5,
                              decoration: BoxDecoration(
                                color: MobileEnvPalette.dark.line25,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 12,
                          right: 12,
                          child: MobileGlassIconButton(
                            tooltip:
                                MaterialLocalizations.of(
                                  context,
                                ).closeButtonTooltip,
                            vector: OmniIcons.close,
                            size: isTablet ? 38 : null,
                            iconSize: isTablet ? 17 : 18,
                            onPressed: onClose,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
      );
      return Positioned.fill(
        child: IgnorePointer(
          ignoring: !visible,
          child: Stack(
            children: [
              if (!desktopStyle)
                Positioned.fill(
                  child: AnimatedOpacity(
                    opacity: visible ? 1 : 0,
                    duration: MotionToken.reduced(
                      context,
                      MotionToken.pageSwitch,
                    ),
                    alwaysIncludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onClose,
                      child: ColoredBox(
                        color: Colors.black.withValues(
                          alpha: isTablet ? 0.28 : 0.45,
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: AnimatedSlide(
                  offset: visible ? Offset.zero : const Offset(0, 1),
                  duration: MotionToken.reduced(
                    context,
                    const Duration(milliseconds: 320),
                  ),
                  curve: Curves.easeOutCubic,
                  child: GestureDetector(
                    onVerticalDragEnd: (details) {
                      if (details.primaryVelocity != null &&
                          details.primaryVelocity! > 240) {
                        onClose();
                      }
                    },
                    child: isTablet ? Center(child: sheet) : sheet,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Positioned(
      top: 0,
      right: 0,
      bottom: 0,
      width: width,
      child: AnimatedSlide(
        offset: visible ? Offset.zero : const Offset(1, 0),
        duration:
            desktopStyle
                ? DesktopMotion.of(context, DesktopMotion.drawer)
                : MotionToken.normal,
        curve: desktopStyle ? DesktopMotion.drawerCurve : Curves.easeOutCubic,
        child: child,
      ),
    );
  }
}

/// 信息面板宽度；分享抽屉另按原型使用 [photoSharePanelWidth]。
const double photoInfoPanelWidth = 320;

/// `polish.css` 桌面抽屉的参考宽度。
const double photoSharePanelWidth = 330;

/// 面板切换到紧凑底部形态的宽度断点，与详情页 compact 判定一致。
const double photoPanelCompactBreakpoint = 700;

/// 面板容器装饰按桌面主题或移动/平板 Photos 抽屉形态分支，避免跨端串色。
BoxDecoration photoPanelContainerDecoration(
  BuildContext context, {
  bool desktopStyle = false,
}) {
  final size = MediaQuery.sizeOf(context);
  final compact = size.width < photoPanelCompactBreakpoint;
  final hosted = !desktopStyle && MobileShellScope.isHosted(context);
  final isTablet = hosted && ResponsiveBreakpoints.isTabletViewport(size);
  final tabletSideDrawer = isTablet && isPhotoTabletSideDrawerLayout(size);
  final solidSurface = LowPerfScope.isSolidSurface(context);
  final darkSheet =
      context.env.brightness == Brightness.dark
          ? context.env
          : (solidSurface ? MobileEnvPalette.darkSolid : MobileEnvPalette.dark);
  final sheetColor =
      solidSurface
          ? darkSheet.sheetSolid
          : darkSheet.sheetSolid.withValues(alpha: 0.84);
  if (tabletSideDrawer) {
    return BoxDecoration(
      color:
          solidSurface
              ? PhotosChromeColors.tabletDrawerSolidFill
              : PhotosChromeColors.tabletDrawerGlassFill,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: PhotosChromeColors.tabletDrawerRim),
      boxShadow: const [
        BoxShadow(
          color: DesktopPalette.drawerShadow,
          blurRadius: 42,
          offset: Offset(-8, 12),
          spreadRadius: -14,
        ),
      ],
    );
  }
  if ((isTablet || compact) && !desktopStyle) {
    return BoxDecoration(
      color: sheetColor,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      border: Border(top: BorderSide(color: darkSheet.line15)),
    );
  }
  if (desktopStyle) {
    final skin = DesktopSkin.of(context);
    if (compact) {
      return BoxDecoration(
        color: skin.panelSolid,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        border: Border(top: BorderSide(color: skin.line2)),
        boxShadow: const [
          BoxShadow(
            color: DesktopPalette.drawerShadow,
            blurRadius: 70,
            offset: Offset(0, -20),
            spreadRadius: -20,
          ),
        ],
      );
    }
    return BoxDecoration(
      color: skin.panelSolid,
      borderRadius: const BorderRadius.horizontal(left: Radius.circular(22)),
      border: Border(left: BorderSide(color: skin.line2)),
      boxShadow: const [
        BoxShadow(
          color: DesktopPalette.drawerShadow,
          blurRadius: 70,
          offset: Offset(-30, 0),
          spreadRadius: -20,
        ),
      ],
    );
  }
  return const BoxDecoration(
    color: PhotosChromeColors.panelFill,
    border: Border(left: BorderSide(color: PhotosChromeColors.white12)),
  );
}
