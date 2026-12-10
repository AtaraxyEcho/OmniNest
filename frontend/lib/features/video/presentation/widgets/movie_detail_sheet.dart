import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';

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
    final expandedHeight = landscapeCompact ? media.size.height * 0.6 : 430.0;
    final wide = media.size.width >= 700;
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
      leadingWidth: wide ? 80 : 68,
      leading: leading,
      actions: actions,
      flexibleSpace: LayoutBuilder(
        builder: (context, constraints) {
          final top = media.padding.top;
          final collapsed =
              (expandedHeight + top - constraints.biggest.height) >= 200.0;
          final titleBar = Container(
            height: top + 60,
            padding: EdgeInsets.only(
              top: top,
              left: wide ? sideInset + 52 : 72,
              right: wide ? sideInset + 52 : 72,
            ),
            alignment: Alignment.center,
            child: AnimatedOpacity(
              opacity: collapsed ? 1.0 : 0.0,
              duration: MotionToken.reduced(context, MotionToken.fast),
              curve: MotionToken.curve,
              alwaysIncludeSemantics: true,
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
                    scrolled: collapsed,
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
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: env.modalScrim,
    builder:
        (sheetContext) => MobileSheetSemantics(
          child: ambience.wrap(
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 560,
                maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.82,
              ),
              child: Material(
                color: env.sheetSolid,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 12, 8),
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
}
