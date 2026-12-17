part of 'desktop_command_palette.dart';

class _ScopeRow extends StatelessWidget {
  const _ScopeRow({
    required this.scope,
    required this.labelOf,
    required this.onChanged,
  });

  final DesktopPaletteScope scope;
  final String Function(DesktopPaletteScope) labelOf;
  final ValueChanged<DesktopPaletteScope> onChanged;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Semantics(
          // 样例 `Shell.tsx:381`：scope 行是 tablist，每颗是带 aria-selected
          // 的 tab，读屏才知道这是一组互斥筛选。
          container: true,
          explicitChildNodes: true,
          child: Row(
            children: [
              for (final value in DesktopPaletteScope.values)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Semantics(
                    button: true,
                    selected: value == scope,
                    inMutuallyExclusiveGroup: true,
                    child: DesktopHover(
                      builder:
                          (context, hovered) => GestureDetector(
                            onTap: () => onChanged(value),
                            behavior: HitTestBehavior.opaque,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    value == scope
                                        ? skin.accent
                                        : hovered
                                        ? skin.raise
                                        : skin.raise.withValues(alpha: 0),
                                borderRadius: BorderRadius.circular(
                                  DesktopMetrics.radiusPill,
                                ),
                              ),
                              child: Text(
                                labelOf(value),
                                style: DesktopType.caption(
                                  value == scope ? skin.accentInk : skin.text2,
                                ).copyWith(
                                  fontWeight:
                                      value == scope
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                ),
                              ),
                            ),
                          ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 将后端全局搜索结果（`searchResultsProvider`）转换为命令面板条目，
/// 并与本地最近缓存按 `id` 去重，确保全库影片/曲目/照片/书籍/文件可搜可达。
List<_Command> _remoteSearchCommands(
  BuildContext context,
  WidgetRef ref,
  AppLocalizations l10n,
  Set<String> existingIds,
  List<SearchResult> remoteResults,
) {
  final commands = <_Command>[];
  for (final item in remoteResults) {
    final normalizedType = item.type.toLowerCase();
    final mapped = switch (normalizedType) {
      'movie' || 'video' || 'episode' => (
        id: 'movie-${item.id}',
        group: l10n.desktopScopeMovies,
        icon: DesktopIcons.film,
        coverKind: DesktopCoverKind.network,
        readerItemId: null as String?,
        run:
            () => desktopPush(
              context,
              (item.seriesId != null && item.seriesId!.isNotEmpty)
                  ? DesktopRoutes.seriesDetail(item.seriesId!)
                  : DesktopRoutes.movieDetail(item.id),
            ),
      ),
      'series' => (
        id: 'series-${item.id}',
        group: l10n.desktopScopeMovies,
        icon: DesktopIcons.film,
        coverKind: DesktopCoverKind.network,
        readerItemId: null as String?,
        run: () => desktopPush(context, DesktopRoutes.seriesDetail(item.id)),
      ),
      'music' || 'track' || 'audio' => (
        id: 'track-${item.id}',
        group: l10n.desktopScopeMusic,
        icon: DesktopIcons.music,
        coverKind: DesktopCoverKind.music,
        readerItemId: null as String?,
        run: () => ref.read(musicPortalActionsProvider).playTrackById(item.id),
      ),
      'photo' || 'image' => (
        id: 'photo-${item.id}',
        group: l10n.desktopScopePhotos,
        icon: DesktopIcons.image,
        coverKind: DesktopCoverKind.network,
        readerItemId: null as String?,
        run: () => desktopPush(context, DesktopRoutes.photoDetail(item.id)),
      ),
      'book' || 'reader' || 'comic' => (
        id: 'book-${item.id}',
        group: l10n.desktopScopeReader,
        icon: DesktopIcons.book,
        coverKind: DesktopCoverKind.reader,
        readerItemId: item.id,
        run: () => desktopPush(context, DesktopRoutes.bookDetail(item.id)),
      ),
      'file' || 'folder' => (
        id: 'file-${item.id}',
        group: l10n.desktopScopeFiles,
        icon:
            normalizedType == 'folder'
                ? DesktopIcons.folder
                : DesktopIcons.list2,
        coverKind: DesktopCoverKind.network,
        readerItemId: null as String?,
        run:
            () =>
                normalizedType == 'folder'
                    ? desktopGo(
                      context,
                      DesktopRoutes.filesFolder(item.id, name: item.title),
                    )
                    : desktopPush(context, DesktopRoutes.filePreview(item.id)),
      ),
      _ => null,
    };
    if (mapped == null || !existingIds.add(mapped.id)) {
      continue;
    }
    commands.add(
      _Command(
        id: mapped.id,
        group: mapped.group,
        label: item.title,
        hint: item.subtitle.isNotEmpty ? item.subtitle : null,
        icon: mapped.icon,
        imageUrl:
            (item.thumbnailUrl != null && item.thumbnailUrl!.isNotEmpty)
                ? item.thumbnailUrl
                : null,
        coverKind: mapped.coverKind,
        readerItemId: mapped.readerItemId,
        fromRemoteSearch: true,
        run: mapped.run,
      ),
    );
  }
  return commands;
}
