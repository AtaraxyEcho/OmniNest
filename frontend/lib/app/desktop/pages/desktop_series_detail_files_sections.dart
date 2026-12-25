part of 'desktop_series_detail_page.dart';

class _FilesTab extends ConsumerStatefulWidget {
  const _FilesTab({required this.seriesId});

  final String seriesId;

  @override
  ConsumerState<_FilesTab> createState() => _FilesTabState();
}

class _FilesTabState extends ConsumerState<_FilesTab> {
  String? _busyEpisodeId;

  Future<void> _probeEpisode(MovieVideoItem episode) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busyEpisodeId = episode.id);
    try {
      await ref.read(movieApiProvider).probeItem(episode.id);
      if (!mounted) return;
      ref.invalidate(movieSeriesEpisodesProvider(widget.seriesId));
      showDesktopToast(
        context,
        l10n.desktopMoviesProbeDone,
        kind: DesktopToastKind.success,
        icon: DesktopIcons.check,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.desktopMoviesReprobe, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    } finally {
      if (mounted) setState(() => _busyEpisodeId = null);
    }
  }

  Future<void> _exportEpisodeNfo(MovieVideoItem episode) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busyEpisodeId = episode.id);
    try {
      final result = await ref.read(movieApiProvider).exportNfo(episode.id);
      if (!mounted) return;
      showDesktopToast(
        context,
        result.exportPath.isNotEmpty
            ? '${l10n.desktopMoviesExportNfo}: ${result.exportPath}'
            : l10n.desktopMoviesExportNfo,
        kind: DesktopToastKind.success,
        icon: DesktopIcons.check,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.desktopMoviesExportNfo, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    } finally {
      if (mounted) setState(() => _busyEpisodeId = null);
    }
  }

  Future<void> _promoteEpisode(MovieVideoItem episode) async {
    final l10n = AppLocalizations.of(context);
    final permissions =
        ref.read(authSessionProvider).value?.user?.permissions ??
        const <String>{};
    final mode = resolveExternalPromoteMode(episode, permissions);
    setState(() => _busyEpisodeId = episode.id);
    try {
      await ref
          .read(movieDetailBackendActionsProvider)
          .promoteExternalVideo(episode.id, mode: mode);
      if (!mounted) return;
      ref.invalidate(activeTaskSummaryProvider);
      showDesktopToast(
        context,
        l10n.videoPromoteQueued,
        kind: DesktopToastKind.success,
        icon: DesktopIcons.check,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(
            l10n,
            externalPromoteActionLabel(l10n, episode, permissions),
            error,
          ),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    } finally {
      if (mounted) setState(() => _busyEpisodeId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final state = ref.watch(movieSeriesEpisodesProvider(widget.seriesId));
    final permissions =
        ref.watch(authSessionProvider).value?.user?.permissions ??
        const <String>{};
    return state.when(
      loading:
          () => const SliverToBoxAdapter(
            child: DesktopSkeletonRows(count: 4, avatar: false),
          ),
      error:
          (error, _) => SliverToBoxAdapter(
            child: Text(
              failureToast(l10n, l10n.desktopSeriesFiles, error),
              style: DesktopType.caption(skin.bad),
            ),
          ),
      data: (episodes) {
        if (episodes.isEmpty) {
          return SliverToBoxAdapter(
            child: DesktopEmpty(
              icon: DesktopIcons.folder,
              message: l10n.desktopSeriesFilesEmpty,
              actionLabel: null,
            ),
          );
        }
        return SliverList.builder(
          itemCount: episodes.length,
          itemBuilder: (context, i) {
            return RepaintBoundary(
              child: Align(
                alignment: Alignment.topLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 860),
                  child: Padding(
                    padding: EdgeInsets.only(
                      bottom: i == episodes.length - 1 ? 0 : 8,
                    ),
                    child: _SeriesFileRow(
                      episode: episodes[i],
                      permissions: permissions,
                      busy: _busyEpisodeId == episodes[i].id,
                      anyBusy: _busyEpisodeId != null,
                      onProbe: () => unawaited(_probeEpisode(episodes[i])),
                      onExportNfo:
                          () => unawaited(_exportEpisodeNfo(episodes[i])),
                      onPromote: () => unawaited(_promoteEpisode(episodes[i])),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
