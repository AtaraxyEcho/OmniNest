part of 'admin_operations_pages.dart';

class _DesktopUnavailableMediaPanel extends ConsumerStatefulWidget {
  const _DesktopUnavailableMediaPanel({this.embedded = false});

  final bool embedded;

  @override
  ConsumerState<_DesktopUnavailableMediaPanel> createState() =>
      _DesktopUnavailableMediaPanelState();
}

class _DesktopUnavailableMediaPanelState
    extends ConsumerState<_DesktopUnavailableMediaPanel> {
  int _page = 0;
  final int _size = 20;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final query = (page: _page, size: _size);
    final pageAsync = ref.watch(adminUnavailableMediaProvider(query));
    final refreshAction = DesktopButton.iconOnly(
      icon: DesktopIcons.retry,
      tooltip: l10n.adminRefresh,
      onPressed: () => ref.invalidate(adminUnavailableMediaProvider(query)),
    );
    final body = pageAsync.when(
      loading: () => const DesktopSkeletonRows(count: 4),
      error:
          (error, _) => DesktopErrorView(
            message: describeUserFacingError(error, l10n: l10n).displayMessage,
            onRetry: () => ref.invalidate(adminUnavailableMediaProvider(query)),
            minHeightFactor: 0.15,
          ),
      data:
          (page) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (page.items.isEmpty)
                _DesktopMaintenanceEmpty(
                  message: l10n.adminMaintenanceUnavailableEmpty,
                )
              else ...[
                LayoutBuilder(
                  builder: (context, constraints) {
                    final tableWidth =
                        constraints.maxWidth < 680
                            ? 680.0
                            : constraints.maxWidth;
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: tableWidth,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      l10n.adminMaintenanceUnavailableName
                                          .toUpperCase(),
                                      style: DesktopType.eyebrow(skin.text3),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 170,
                                    child: Text(
                                      l10n.adminMaintenanceUnavailableSource
                                          .toUpperCase(),
                                      style: DesktopType.eyebrow(skin.text3),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 110,
                                    child: Text(
                                      l10n.adminMaintenanceUnavailableStatus
                                          .toUpperCase(),
                                      style: DesktopType.eyebrow(skin.text3),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 140,
                                    child: Text(
                                      l10n.adminMaintenanceUnavailableSince
                                          .toUpperCase(),
                                      style: DesktopType.eyebrow(skin.text3),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 84,
                                    child: Text(
                                      l10n.adminMaintenanceUnavailableConfirmations
                                          .toUpperCase(),
                                      textAlign: TextAlign.right,
                                      style: DesktopType.eyebrow(skin.text3),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            for (var i = 0; i < page.items.length; i++)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  border: Border(
                                    top: BorderSide(color: skin.line),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      flex: 3,
                                      child: Text(
                                        page.items[i].title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: DesktopType.rowTitle(skin.text),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    SizedBox(
                                      width: 170,
                                      child: Text(
                                        page.items[i].librarySourceId,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: DesktopType.mono(skin.text2),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    SizedBox(
                                      width: 110,
                                      child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: DesktopChip(
                                          page.items[i].availabilityStatus,
                                          tone: skin.bad,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    SizedBox(
                                      width: 140,
                                      child: Text(
                                        _maintenanceDate(
                                          context,
                                          page.items[i].missingSince,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: DesktopType.numeric(skin.text3),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    SizedBox(
                                      width: 84,
                                      child: Text(
                                        '${page.items[i].missingConfirmations}',
                                        textAlign: TextAlign.right,
                                        style: DesktopType.numeric(skin.text2),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                AdminPager(
                  page: page.page,
                  totalPages: page.totalPages,
                  totalItems: page.totalElements,
                  pageSize: page.size,
                  summary: l10n.adminMaintenanceUnavailableTitle,
                  onPageChanged: (value) => setState(() => _page = value),
                ),
              ],
            ],
          ),
    );
    if (widget.embedded) {
      return _EmbeddedSection(
        title: l10n.adminMaintenanceUnavailableTitle,
        subtitle: l10n.adminMaintenanceUnavailableSubtitle,
        count: pageAsync.asData?.value.totalElements,
        action: refreshAction,
        child: body,
      );
    }
    return AdminCard(
      title: l10n.adminMaintenanceUnavailableTitle,
      subtitle: l10n.adminMaintenanceUnavailableSubtitle,
      count: pageAsync.asData?.value.totalElements,
      action: refreshAction,
      child: body,
    );
  }
}

class _DesktopShareAuditPanel extends ConsumerStatefulWidget {
  const _DesktopShareAuditPanel({this.embedded = false});

  final bool embedded;

  @override
  ConsumerState<_DesktopShareAuditPanel> createState() =>
      _DesktopShareAuditPanelState();
}

class _DesktopShareAuditPanelState
    extends ConsumerState<_DesktopShareAuditPanel> {
  int _page = 0;
  final int _size = 20;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final query = (page: _page, size: _size);
    final pageAsync = ref.watch(adminShareLinksProvider(query));
    final refreshAction = DesktopButton.iconOnly(
      icon: DesktopIcons.retry,
      tooltip: l10n.adminRefresh,
      onPressed: () => ref.invalidate(adminShareLinksProvider(query)),
    );
    final body = pageAsync.when(
      loading: () => const DesktopSkeletonRows(count: 4),
      error:
          (error, _) => DesktopErrorView(
            message: describeUserFacingError(error, l10n: l10n).displayMessage,
            onRetry: () => ref.invalidate(adminShareLinksProvider(query)),
            minHeightFactor: 0.15,
          ),
      data:
          (page) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (page.items.isEmpty)
                _DesktopMaintenanceEmpty(
                  message: l10n.adminMaintenanceSharesEmpty,
                )
              else ...[
                LayoutBuilder(
                  builder: (context, constraints) {
                    final tableWidth =
                        constraints.maxWidth < 740
                            ? 740.0
                            : constraints.maxWidth;
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: tableWidth,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      l10n.adminMaintenanceSharesResource
                                          .toUpperCase(),
                                      style: DesktopType.eyebrow(skin.text3),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 130,
                                    child: Text(
                                      l10n.adminMaintenanceSharesOwner
                                          .toUpperCase(),
                                      style: DesktopType.eyebrow(skin.text3),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 100,
                                    child: Text(
                                      l10n.adminMaintenanceSharesStatus
                                          .toUpperCase(),
                                      style: DesktopType.eyebrow(skin.text3),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 84,
                                    child: Text(
                                      l10n.adminMaintenanceSharesAccess
                                          .toUpperCase(),
                                      textAlign: TextAlign.right,
                                      style: DesktopType.eyebrow(skin.text3),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 130,
                                    child: Text(
                                      l10n.adminMaintenanceSharesCreated
                                          .toUpperCase(),
                                      style: DesktopType.eyebrow(skin.text3),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 130,
                                    child: Text(
                                      l10n.adminMaintenanceSharesExpires
                                          .toUpperCase(),
                                      style: DesktopType.eyebrow(skin.text3),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            for (var i = 0; i < page.items.length; i++)
                              Builder(
                                builder: (context) {
                                  final item = page.items[i];
                                  final chipTone = switch (item.status) {
                                    'ACTIVE' => skin.ok,
                                    'EXPIRED' => skin.bad,
                                    _ => skin.text3,
                                  };
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      border: Border(
                                        top: BorderSide(color: skin.line),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          flex: 3,
                                          child: Text(
                                            item.resourceName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: DesktopType.rowTitle(
                                              skin.text,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        SizedBox(
                                          width: 130,
                                          child: Text(
                                            item.ownerUsername,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: DesktopType.caption(
                                              skin.text2,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        SizedBox(
                                          width: 100,
                                          child: Align(
                                            alignment: Alignment.centerLeft,
                                            child: DesktopChip(
                                              _shareStatusLabel(
                                                l10n,
                                                item.status,
                                              ),
                                              tone: chipTone,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        SizedBox(
                                          width: 84,
                                          child: Text(
                                            item.maxAccessCount == null
                                                ? '${item.accessCount}'
                                                : '${item.accessCount}/${item.maxAccessCount}',
                                            textAlign: TextAlign.right,
                                            style: DesktopType.numeric(
                                              skin.text2,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        SizedBox(
                                          width: 130,
                                          child: Text(
                                            _maintenanceDate(
                                              context,
                                              item.createdAt,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: DesktopType.numeric(
                                              skin.text3,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        SizedBox(
                                          width: 130,
                                          child: Text(
                                            _maintenanceDate(
                                              context,
                                              item.expiresAt,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: DesktopType.numeric(
                                              skin.text3,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                AdminPager(
                  page: page.page,
                  totalPages: page.totalPages,
                  totalItems: page.totalElements,
                  pageSize: page.size,
                  summary: l10n.adminMaintenanceSharesTitle,
                  onPageChanged: (value) => setState(() => _page = value),
                ),
              ],
            ],
          ),
    );
    if (widget.embedded) {
      return _EmbeddedSection(
        title: l10n.adminMaintenanceSharesTitle,
        subtitle: l10n.adminMaintenanceSharesSubtitle,
        count: pageAsync.asData?.value.totalElements,
        action: refreshAction,
        first: true,
        child: body,
      );
    }
    return AdminCard(
      title: l10n.adminMaintenanceSharesTitle,
      subtitle: l10n.adminMaintenanceSharesSubtitle,
      count: pageAsync.asData?.value.totalElements,
      action: refreshAction,
      child: body,
    );
  }
}

class _DesktopMaintenanceEmpty extends StatelessWidget {
  const _DesktopMaintenanceEmpty({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(DesktopIcons.check, size: 22, color: skin.ok),
          const SizedBox(height: 10),
          Text(message, style: DesktopType.caption(skin.text3)),
        ],
      ),
    );
  }
}
