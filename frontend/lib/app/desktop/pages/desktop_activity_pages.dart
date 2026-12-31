import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_panels.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/core/utils/route_exit.dart';

/// 桌面端通知中心全页视图（对齐 `/notifications` 深链与桌面统一壳层）。
class DesktopNotificationsPage extends StatelessWidget {
  const DesktopNotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DesktopScrollTopFade(
      child: SingleChildScrollView(
        child: DesktopPage(
          maxWidth: 980,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: DesktopLink(
                  label: l10n.desktopNavHome,
                  icon: DesktopIcons.left,
                  trailing: false,
                  onPressed:
                      () => exitDetailRoute(
                        context,
                        fallbackRoute: DesktopRoutes.home,
                      ),
                ),
              ),
            ),
            DesktopPageHead(
              eyebrow: l10n.desktopActivity,
              title: l10n.desktopNotifications,
            ),
            const DesktopCard(
              padding: EdgeInsets.all(8),
              child: SizedBox(height: 580, child: NotificationsPanel()),
            ),
          ],
        ),
      ),
    );
  }
}

/// 桌面端后台任务中心全页视图（对齐 `/tasks` 深链与桌面统一壳层）。
class DesktopTasksPage extends StatelessWidget {
  const DesktopTasksPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DesktopScrollTopFade(
      child: SingleChildScrollView(
        child: DesktopPage(
          maxWidth: 980,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: DesktopLink(
                  label: l10n.desktopNavHome,
                  icon: DesktopIcons.left,
                  trailing: false,
                  onPressed:
                      () => exitDetailRoute(
                        context,
                        fallbackRoute: DesktopRoutes.home,
                      ),
                ),
              ),
            ),
            DesktopPageHead(
              eyebrow: l10n.desktopActivity,
              title: l10n.adminTasksTitle,
            ),
            const DesktopCard(
              padding: EdgeInsets.all(8),
              child: SizedBox(height: 580, child: TasksPanel()),
            ),
          ],
        ),
      ),
    );
  }
}
