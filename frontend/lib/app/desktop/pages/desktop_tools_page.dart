import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/search/scoped_search_source.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/features/profile/application/profile_controller.dart';
import 'package:omninest/features/tasks/application/task_controller.dart';

/// 桌面端工具总入口页（对齐 `/tools` 深链，替代 MobileHostedRoute 回退）。
class DesktopToolsPage extends ConsumerWidget {
  const DesktopToolsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final taskSummary = ref.watch(activeTaskSummaryProvider).asData?.value;
    final capabilities = ref.watch(userCapabilitiesProvider);
    final isAdmin = ref.watch(isAdminProvider);
    final canManageMusicScan = capabilities.canManageMediaLibrary || isAdmin;

    final groups = <_DesktopToolGroup>[
      _DesktopToolGroup(
        label: l10n.toolsGroupFiles,
        items: <_DesktopToolItem>[
          _DesktopToolItem(
            icon: DesktopIcons.share,
            title: l10n.filesMyShares,
            detail: l10n.filesMySharesDesc,
            onTap: () => context.go('/files?section=myShares'),
          ),
        ],
      ),
      _DesktopToolGroup(
        label: l10n.toolsGroupMedia,
        items: <_DesktopToolItem>[
          _DesktopToolItem(
            icon: DesktopIcons.film,
            title: l10n.videoSectionCollections,
            detail: l10n.toolsVideoCollectionsDetail,
            onTap: () => unawaited(context.push('/video?section=collections')),
          ),
          _DesktopToolItem(
            icon: DesktopIcons.history,
            title: l10n.videoSectionHistory,
            detail: l10n.videoHistorySubtitle,
            onTap: () => unawaited(context.push('/video?section=history')),
          ),
          if (canManageMusicScan)
            _DesktopToolItem(
              icon: DesktopIcons.music,
              title: l10n.musicDeckLocalManagement,
              detail: l10n.toolsMusicScanDetail,
              onTap: () => unawaited(context.push('/music/scan')),
            ),
          _DesktopToolItem(
            icon: DesktopIcons.tasks,
            title: l10n.desktopBackgroundTasks,
            detail: l10n.desktopTasksSummary(
              taskSummary?.activeCount ?? 0,
              taskSummary?.failedCount ?? 0,
            ),
            onTap: () => unawaited(context.push('/tasks')),
          ),
        ],
      ),
      _DesktopToolGroup(
        label: l10n.toolsGroupPhotosReader,
        items: <_DesktopToolItem>[
          _DesktopToolItem(
            icon: DesktopIcons.album,
            title: l10n.photosGroupsTitle,
            detail: l10n.photosGroupsSubtitle,
            onTap: () => unawaited(context.push('/photos?section=albums')),
          ),
          _DesktopToolItem(
            icon: DesktopIcons.book,
            title: l10n.readerStatsTitle,
            detail: l10n.readerStatsActivity,
            onTap: () => unawaited(context.push('/reader/stats')),
          ),
          if (isAdmin)
            _DesktopToolItem(
              icon: DesktopIcons.settings,
              title: l10n.readerAdminModuleTitle,
              detail: l10n.readerAdminModuleSubtitle,
              onTap: () => unawaited(context.push('/reader/admin')),
            ),
        ],
      ),
    ];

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
              eyebrow: l10n.toolsIntroEyebrow,
              title: l10n.toolsTitle,
              subtitle: l10n.toolsSubtitle,
            ),
            for (final group in groups) ...[
              Padding(
                padding: const EdgeInsets.only(top: 16, bottom: 10),
                child: DesktopEyebrow(group.label),
              ),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 680 ? 2 : 1;
                  final itemWidth =
                      (constraints.maxWidth - (columns - 1) * 12) / columns;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final item in group.items)
                        SizedBox(
                          width: itemWidth,
                          child: _DesktopToolCard(item: item),
                        ),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DesktopToolGroup {
  const _DesktopToolGroup({required this.label, required this.items});

  final String label;
  final List<_DesktopToolItem> items;
}

class _DesktopToolItem {
  const _DesktopToolItem({
    required this.icon,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback onTap;
}

class _DesktopToolCard extends StatelessWidget {
  const _DesktopToolCard({required this.item});

  final _DesktopToolItem item;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return DesktopHover(
      builder: (context, hovered) {
        return GestureDetector(
          onTap: item.onTap,
          behavior: HitTestBehavior.opaque,
          child: DesktopCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: AnimatedContainer(
              duration: DesktopMotion.fast,
              curve: Curves.easeOut,
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: hovered ? skin.accentWash(0.14) : skin.raise2,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: hovered ? skin.accentWash(0.32) : skin.line,
                      ),
                    ),
                    child: Icon(
                      item.icon,
                      size: 18,
                      color: hovered ? skin.accent : skin.text2,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.medium(
                            skin.text,
                          ).copyWith(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.detail,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.dense(skin.text3),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    DesktopIcons.chevron,
                    size: 16,
                    color: hovered ? skin.text : skin.text3,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 桌面端 `/search` 深链落地页：自动唤起命令面板，同时提供清晰的 Quiet Space 启动面板。
class DesktopSearchRoutePage extends ConsumerStatefulWidget {
  const DesktopSearchRoutePage({this.initialScope, super.key});

  final ScopedSearchId? initialScope;

  @override
  ConsumerState<DesktopSearchRoutePage> createState() =>
      _DesktopSearchRoutePageState();
}

class _DesktopSearchRoutePageState
    extends ConsumerState<DesktopSearchRoutePage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(desktopShellProvider.notifier)
          .setCommandPalette(true, initialScope: widget.initialScope);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final scopes = <(String, IconData, String)>[
      (l10n.desktopNavFiles, DesktopIcons.folder, DesktopRoutes.files),
      (l10n.desktopNavMovies, DesktopIcons.film, DesktopRoutes.movies),
      (l10n.desktopNavMusic, DesktopIcons.music, DesktopRoutes.music),
      (l10n.desktopNavPhotos, DesktopIcons.image, DesktopRoutes.photos),
      (l10n.desktopNavReader, DesktopIcons.book, DesktopRoutes.reader),
    ];

    return DesktopScrollTopFade(
      child: SingleChildScrollView(
        child: DesktopPage(
          maxWidth: 840,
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
              eyebrow: l10n.desktopSearchScope,
              title: l10n.desktopSearchEverything,
            ),
            DesktopCard(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.desktopSearchPill,
                              style: DesktopType.panelTitle(skin.text),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              l10n.desktopPaletteHint,
                              style: DesktopType.dense(skin.text3),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      DesktopButton(
                        label: l10n.desktopSearchEverything,
                        icon: DesktopIcons.search,
                        variant: DesktopButtonVariant.primary,
                        onPressed:
                            () => ref
                                .read(desktopShellProvider.notifier)
                                .setCommandPalette(
                                  true,
                                  initialScope: widget.initialScope,
                                ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Divider(height: 1, color: skin.line),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final (label, icon, route) in scopes)
                        DesktopButton(
                          label: label,
                          icon: icon,
                          variant: DesktopButtonVariant.soft,
                          onPressed: () => context.go(route),
                        ),
                    ],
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
