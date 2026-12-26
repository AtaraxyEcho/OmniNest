import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';

/// 详情头图上方暗色半透玻璃圆钮（对齐原型 media.css:64 `.mx-bar-top:not(.solid) .icon-button`）：
/// 无论浅色或深色主题，头图之上始终保持暗透底 + 白色图标以确保对比度。
class MovieDetailHeroScrimButton extends StatelessWidget {
  const MovieDetailHeroScrimButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.iconSize = 20,
    super.key,
  });

  final String tooltip;
  final OmniIconsData icon;
  final VoidCallback onPressed;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: MobilePressable(
        semanticLabel: tooltip,
        pressedScale: 0.90,
        onTap: onPressed,
        child: ClipOval(
          child: MobileEnvBlur(
            sigma: 14,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: MobileEnvPalette.dark.stage.withValues(alpha: 0.48),
                shape: BoxShape.circle,
                border: Border.all(color: MobileEnvPalette.dark.line15),
              ),
              alignment: Alignment.center,
              child: OmniIcon(
                icon: icon,
                size: iconSize,
                color: MobileEnvPalette.dark.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 详情页共享可折叠视差头图 SliverAppBar（样例 .mx-back + .mx-bar-top）：
/// 上卷超过 200px 后顶栏切为毛玻璃底并淡入居中标题。
class MovieDetailSliverHeader extends StatelessWidget {
  const MovieDetailSliverHeader({
    required this.title,
    required this.leading,
    required this.actions,
    required this.background,
    super.key,
  });

  final String title;
  final Widget leading;
  final List<Widget> actions;
  final Widget background;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final media = MediaQuery.of(context);
    final landscapeCompact =
        media.size.height <= 520 && media.size.width > media.size.height;
    // 对齐原型 media.css:58-66：正文起始于 y=280px 衔接头图底缘渐变，避免下方出现大段空白。
    final expandedHeight = landscapeCompact ? media.size.height * 0.5 : 292.0;
    final wide = media.size.shortestSide >= 700;
    final sideInset =
        wide ? (media.padding.left > 28 ? media.padding.left : 28.0) : 12.0;
    return SliverAppBar(
      pinned: true,
      stretch: true,
      expandedHeight: expandedHeight,
      toolbarHeight: 60,
      elevation: 0,
      scrolledUnderElevation: 0,
      automaticallyImplyLeading: false,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle:
          env.brightness == Brightness.light
              ? SystemUiOverlayStyle.dark
              : SystemUiOverlayStyle.light,
      leadingWidth: wide ? 80 : 68,
      leading: leading,
      actions: actions,
      flexibleSpace: LayoutBuilder(
        builder: (context, constraints) {
          final top = media.padding.top;
          final collapseOffset = (expandedHeight +
                  top -
                  constraints.biggest.height)
              .clamp(0.0, expandedHeight);
          final barProgress = MobileScrolledBarChrome.ramp(
            collapseOffset,
            start: 110,
            end: 196,
          );
          final titleRaw = MobileScrolledBarChrome.ramp(
            collapseOffset,
            start: 152,
            end: 216,
          );
          final titleOpacity = Curves.easeOut.transform(titleRaw);
          final titleDy =
              MotionToken.prefersReduced(context)
                  ? 0.0
                  : (1.0 - Curves.easeOutCubic.transform(titleRaw)) * 6.0;
          final titleBar = Container(
            height: top + 60,
            padding: EdgeInsets.only(
              top: top,
              left: wide ? sideInset + 52 : 72,
              right: wide ? sideInset + 52 : 72,
            ),
            alignment: Alignment.center,
            child: Opacity(
              opacity: titleOpacity,
              alwaysIncludeSemantics: true,
              child: Transform.translate(
                offset: Offset(0, titleDy),
                child: ExcludeSemantics(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppTypography.bodyMedium,
                      fontWeight: FontWeight.w600,
                      color: env.ink,
                    ),
                  ),
                ),
              ),
            ),
          );
          return Stack(
            fit: StackFit.expand,
            children: [
              FlexibleSpaceBar(
                collapseMode: CollapseMode.parallax,
                stretchModes: const <StretchMode>[StretchMode.zoomBackground],
                background: background,
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: top + 60,
                child: IgnorePointer(
                  child: MobileScrolledBarChrome(
                    scrolled: barProgress > 0.5,
                    scrollProgress: barProgress,
                    child: titleBar,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

Future<void> showMovieDetailManagementSheet({
  required BuildContext context,
  required String title,
  required Widget child,
}) {
  final ambience = MobileSheetAmbience.capture(context);
  final env = context.env;
  return showMobileModalSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: false,
    backgroundColor: Colors.transparent,
    barrierColor: env.modalScrim,
    builder: (sheetContext) {
      final isTablet = isMobileTabletModal(sheetContext);
      return MobileSheetSemantics(
        child: ambience.wrap(
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 560,
              maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.82,
            ),
            child: Container(
              decoration: BoxDecoration(
                color: env.sheetSolid,
                borderRadius: mobileSheetBorderRadius(sheetContext),
                border: isTablet ? Border.all(color: env.line13) : null,
              ),
              clipBehavior: Clip.antiAlias,
              child: Material(
                color: Colors.transparent,
                child: SafeArea(
                  top: false,
                  bottom: !isTablet,
                  child: Column(
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          20,
                          isTablet ? 14 : 8,
                          12,
                          8,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                title,
                                style: TextStyle(
                                  color: env.ink,
                                  fontSize: AppTypography.titleMedium,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: AppLocalizations.of(context).coreClose,
                              onPressed: () => Navigator.of(sheetContext).pop(),
                              icon: const Icon(Icons.close_rounded),
                            ),
                          ],
                        ),
                      ),
                      Divider(height: 1, color: env.line07),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                          child: child,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
