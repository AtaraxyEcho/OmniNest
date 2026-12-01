part of 'admin_shell.dart';

/// 根路由平板外壳：触控分组轨 + 连续内容区，不复用桌面悬停轨或六格底栏。
class _TabletAdminShell extends ConsumerWidget {
  const _TabletAdminShell({
    required this.section,
    required this.onSectionChanged,
    required this.child,
  });

  final AdminSection section;
  final ValueChanged<AdminSection> onSectionChanged;
  final Widget child;

  static const _railWidth = 208.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final permissions =
        ref.watch(authSessionProvider).value?.user?.permissions ??
        const <String>{};
    final primary = AdminSection.visiblePrimary(permissions);
    return MobileEnvironmentScope(
      child: Builder(
        builder: (envContext) {
          final env = envContext.env;
          return Scaffold(
            backgroundColor: env.stageSolid,
            body: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SafeArea(
                  right: false,
                  child: SizedBox(
                    key: const ValueKey<String>('admin-tablet-navigation'),
                    width: _railWidth,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: env.navGlass,
                        border: Border(right: BorderSide(color: env.line13)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const _TabletRailHeader(),
                          Expanded(
                            child: ListView(
                              padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    10,
                                    8,
                                    10,
                                    12,
                                  ),
                                  child: Text(
                                    AppLocalizations.of(
                                      envContext,
                                    ).adminConsole,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: env.groupLabelInk,
                                      fontSize: AppTypography.labelSmall,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                for (final item in primary)
                                  _TabletGroupItem(
                                    section: item,
                                    selected: item.group == section.group,
                                    onTap: () => onSectionChanged(item),
                                  ),
                              ],
                            ),
                          ),
                          const _TabletStorageStatus(),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _TabletAdminTopBar(section: section),
                      Expanded(
                        child: SafeArea(
                          top: false,
                          child: MobileConstrainedContent(
                            child: _AdminShellBody(
                              section: section,
                              isWide: false,
                              isUltraWide: false,
                              bottomClearance: 24,
                              child: child,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TabletRailHeader extends StatelessWidget {
  const _TabletRailHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.env.line07)),
      ),
      child: Row(
        children: [
          const BrandLogo.sidebar(),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              AppLocalizations.of(context).adminShellTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.env.ink,
                fontSize: AppTypography.titleSmall,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabletStorageStatus extends ConsumerWidget {
  const _TabletStorageStatus();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final storage =
        ref.watch(adminConsoleControllerProvider).asData?.value.storage;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: env.line07)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.adminStorageOverview,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: env.groupLabelInk,
              fontSize: AppTypography.labelSmall,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            storage == null ? '—' : formatFileSize(storage.usedBytes),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: env.ink,
              fontSize: AppTypography.titleSmall,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            storage == null
                ? '—'
                : l10n.adminStorageFileCount(storage.fileCount),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: env.inkMuted,
              fontSize: AppTypography.labelMicro,
            ),
          ),
        ],
      ),
    );
  }
}

class _TabletGroupItem extends StatelessWidget {
  const _TabletGroupItem({
    required this.section,
    required this.selected,
    required this.onTap,
  });

  final AdminSection section;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Semantics(
        key: ValueKey<String>('admin-tablet-group-${section.group.name}'),
        button: true,
        selected: selected,
        child: Material(
          color: selected ? env.surfaceTint : Colors.transparent,
          borderRadius: BorderRadius.circular(MobileLayoutTokens.radius),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(MobileLayoutTokens.radius),
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(MobileLayoutTokens.radius),
                border: Border.all(
                  color:
                      selected
                          ? env.accentInk.withValues(alpha: 0.24)
                          : Colors.transparent,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _iconFor(section),
                    size: 22,
                    color: selected ? env.accentInk : env.inkMuted,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _sectionGroupLabel(
                        AppLocalizations.of(context),
                        section.group,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected ? env.ink : env.inkMuted,
                        fontSize: AppTypography.bodyMedium,
                        height: 1.25,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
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

class _TabletAdminTopBar extends ConsumerWidget {
  const _TabletAdminTopBar({required this.section});

  final AdminSection section;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return WorkbenchTopBar(
      surfaceColor: context.env.navGlass,
      borderColor: context.env.line13,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          key: const ValueKey<String>('admin-tablet-top-bar'),
          children: [
            IconButton(
              onPressed: () => _backToPortal(context),
              icon: const Icon(Icons.arrow_back_rounded),
              tooltip: l10n.profileBackTooltip,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                _sectionTitle(l10n, section),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.env.ink,
                  fontSize: AppTypography.titleSmall,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            DesktopChromeOnly(child: NotificationIcon(size: 20)),
            DesktopChromeOnly(child: UserAvatarMenu()),
            IconButton(
              onPressed: () => _showTabletSearch(context),
              icon: const Icon(Icons.search_rounded),
              tooltip: l10n.adminSearchHint,
            ),
            IconButton(
              onPressed: () => _showTabletSections(context),
              icon: const Icon(Icons.menu_rounded),
              tooltip: l10n.adminOpenMenu,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showTabletSearch(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final ambience = MobileSheetAmbience.capture(context);
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: context.env.modalScrim,
      builder:
          (sheetContext) => MobileSheetSemantics(
            child: ambience.wrap(
              Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
                ),
                child: Builder(
                  builder: (innerContext) {
                    final env = innerContext.env;
                    return ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: 520,
                        maxHeight:
                            MediaQuery.sizeOf(sheetContext).height * 0.72,
                      ),
                      child: Material(
                        color: env.sheetSolid,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(28),
                        ),
                        child: SafeArea(
                          top: false,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  8,
                                  12,
                                  8,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        l10n.adminSearchHint,
                                        style: TextStyle(
                                          color: env.ink,
                                          fontSize: AppTypography.titleMedium,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: l10n.coreClose,
                                      onPressed:
                                          () =>
                                              Navigator.of(sheetContext).pop(),
                                      icon: const Icon(Icons.close_rounded),
                                    ),
                                  ],
                                ),
                              ),
                              Divider(height: 1, color: env.line07),
                              const Padding(
                                padding: EdgeInsets.all(16),
                                child: _AdminSearchField(autofocus: true),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
    );
  }

  Future<void> _showTabletSections(BuildContext context) {
    final ambience = MobileSheetAmbience.capture(context);
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: context.env.modalScrim,
      builder:
          (sheetContext) => MobileSheetSemantics(
            child: ambience.wrap(_MobileAdminSectionSheet(selected: section)),
          ),
    );
  }
}
