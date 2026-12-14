part of 'series_detail_page.dart';

class _SeriesActionChip extends StatelessWidget {
  const _SeriesActionChip({
    required this.icon,
    required this.label,
    required this.busy,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return OutlinedButton.icon(
      onPressed: busy ? null : onTap,
      icon:
          busy
              ? SizedBox(
                width: 15,
                height: 15,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: env.accentInk,
                ),
              )
              : Icon(icon, size: 16),
      label: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: AppTypography.labelSmall),
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: env.accentInk,
        side: BorderSide(color: env.line12),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        visualDensity: VisualDensity.compact,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}

/// 剧集详情「文件与单集工具」及「字幕管理」页签。
class _SeriesFilesTab extends ConsumerStatefulWidget {
  const _SeriesFilesTab({required this.seriesId, required this.canEdit});

  final String seriesId;
  final bool canEdit;

  @override
  ConsumerState<_SeriesFilesTab> createState() => _SeriesFilesTabState();
}

class _SeriesFilesTabState extends ConsumerState<_SeriesFilesTab> {
  String? _busyEpisodeId;

  Future<void> _probeEpisode(MovieVideoItem episode) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busyEpisodeId = episode.id);
    try {
      await ref.read(movieDetailBackendActionsProvider).reprobe(episode.id);
      if (!mounted) {
        return;
      }
      ref.invalidate(movieSeriesEpisodesProvider(widget.seriesId));
      showMovieFeedback(context, l10n.desktopMoviesProbeDone);
    } on Object catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          movieErrorMessage(error, l10n),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busyEpisodeId = null);
      }
    }
  }

  Future<void> _exportEpisodeNfo(MovieVideoItem episode) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busyEpisodeId = episode.id);
    try {
      await ref.read(movieDetailBackendActionsProvider).exportNfo(episode.id);
      if (!mounted) {
        return;
      }
      showMovieFeedback(context, l10n.desktopMoviesNfoExported);
    } on Object catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          movieErrorMessage(error, l10n),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busyEpisodeId = null);
      }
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
      if (!mounted) {
        return;
      }
      ref.invalidate(activeTaskSummaryProvider);
      showMovieFeedback(context, l10n.videoPromoteQueued);
    } on Object catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          movieErrorMessage(error, l10n),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busyEpisodeId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final episodesAsync = ref.watch(
      movieSeriesEpisodesProvider(widget.seriesId),
    );
    final permissions =
        ref.watch(authSessionProvider).value?.user?.permissions ??
        const <String>{};

    return episodesAsync.when(
      loading: () => const Center(child: AppLoading()),
      error:
          (error, _) => Text(
            movieErrorMessage(error, l10n),
            style: TextStyle(
              fontSize: AppTypography.bodyMedium,
              color: env.statusDanger,
            ),
          ),
      data: (episodes) {
        if (episodes.isEmpty) {
          return Text(
            l10n.desktopSeriesFilesEmpty,
            style: TextStyle(
              fontSize: AppTypography.bodyMedium,
              color: env.inkMuted,
            ),
          );
        }
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: env.surfaceGlass,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: env.line10),
          ),
          child: Column(
            children: [
              for (var i = 0; i < episodes.length; i++) ...[
                if (i > 0) Divider(height: 1, color: env.line07),
                _SeriesFileEpisodeRow(
                  episode: episodes[i],
                  canEdit: widget.canEdit,
                  permissions: permissions,
                  busy: _busyEpisodeId == episodes[i].id,
                  anyBusy: _busyEpisodeId != null,
                  onProbe: () => unawaited(_probeEpisode(episodes[i])),
                  onExportNfo: () => unawaited(_exportEpisodeNfo(episodes[i])),
                  onPromote: () => unawaited(_promoteEpisode(episodes[i])),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _SeriesFileEpisodeRow extends StatelessWidget {
  const _SeriesFileEpisodeRow({
    required this.episode,
    required this.canEdit,
    required this.permissions,
    required this.busy,
    required this.anyBusy,
    required this.onProbe,
    required this.onExportNfo,
    required this.onPromote,
  });

  final MovieVideoItem episode;
  final bool canEdit;
  final Set<String> permissions;
  final bool busy;
  final bool anyBusy;
  final VoidCallback onProbe;
  final VoidCallback onExportNfo;
  final VoidCallback onPromote;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final parts = [
      if (episode.versionLabel?.isNotEmpty == true) episode.versionLabel!,
      if (episode.containerFormat?.isNotEmpty == true)
        episode.containerFormat!.toUpperCase(),
      if (episode.videoCodec?.isNotEmpty == true)
        episode.videoCodec!.toUpperCase(),
    ];
    final meta =
        parts.isEmpty
            ? l10n.desktopSeriesFileDetailsUnavailable
            : parts.join(' · ');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${l10n.videoEpisodeShortLabel(episode.seasonNumber ?? 0, episode.episodeNumber ?? 0)} · ${episode.title}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.bodyLarge,
                    fontWeight: FontWeight.w600,
                    color: env.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.bodySmall,
                    color: env.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          if (episode.isExternalSource) ...[
            const SizedBox(width: 8),
            MovieSourceBadge(
              storageSourceKind: episode.storageSourceKind,
              hideWhenManaged: true,
            ),
          ],
          if (!episode.available) ...[
            const SizedBox(width: 8),
            _SeriesBadge(
              label: l10n.videoEpisodeSourceUnavailable,
              foreground: env.statusDanger,
              background: StatusTintColors.dangerFill,
            ),
          ],
          if (canEdit || episode.isExternalSource) ...[
            const SizedBox(width: 4),
            if (busy)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Icon(
                  Icons.hourglass_top_rounded,
                  size: 18,
                  color: env.accentInk,
                ),
              )
            else ...[
              if (episode.isExternalSource)
                MobileEnvInlineIconButton(
                  tooltip: externalPromoteActionLabel(
                    l10n,
                    episode,
                    permissions,
                  ),
                  icon: Icons.cloud_download_outlined,
                  onTap: anyBusy ? () {} : onPromote,
                ),
              if (canEdit) ...[
                MobileEnvInlineIconButton(
                  tooltip: l10n.desktopMoviesReprobe,
                  icon: Icons.refresh_rounded,
                  onTap: anyBusy ? () {} : onProbe,
                ),
                MobileEnvInlineIconButton(
                  tooltip: l10n.desktopSeriesExportEpisodeNfo,
                  icon: Icons.download_outlined,
                  onTap: anyBusy ? () {} : onExportNfo,
                ),
              ],
            ],
          ],
        ],
      ),
    );
  }
}

class _SeriesSubtitlesTab extends ConsumerStatefulWidget {
  const _SeriesSubtitlesTab({required this.seriesId, required this.canEdit});

  final String seriesId;
  final bool canEdit;

  @override
  ConsumerState<_SeriesSubtitlesTab> createState() =>
      _SeriesSubtitlesTabState();
}

class _SeriesSubtitlesTabState extends ConsumerState<_SeriesSubtitlesTab> {
  String? _selectedEpisodeId;
  bool _uploading = false;
  String? _deletingTrackId;

  Future<void> _selectEpisodeSheet(List<MovieVideoItem> ordered) async {
    final ambience = MobileSheetAmbience.capture(context);
    final selected = await showMobileModalSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: context.env.modalScrim,
      builder: (sheetContext) {
        final l10n = AppLocalizations.of(context);
        final env = context.env;
        return ambience.wrap(
          MobileSheetSemantics(
            child: Align(
              alignment: Alignment.bottomCenter,
              heightFactor: 1.0,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 560,
                  maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.72,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: env.sheetSolid,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                    border: Border(top: BorderSide(color: env.line13)),
                  ),
                  child: SafeArea(
                    top: false,
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                      itemCount: ordered.length,
                      separatorBuilder:
                          (_, _) => Divider(height: 1, color: env.line07),
                      itemBuilder: (_, index) {
                        final item = ordered[index];
                        final active = item.id == _selectedEpisodeId;
                        return ListTile(
                          title: Text(
                            '${l10n.videoEpisodeShortLabel(item.seasonNumber ?? 0, item.episodeNumber ?? 0)} · ${item.title}',
                            style: TextStyle(
                              fontSize: AppTypography.bodyLarge,
                              fontWeight:
                                  active ? FontWeight.w700 : FontWeight.w500,
                              color: active ? env.accentInk : env.ink,
                            ),
                          ),
                          trailing:
                              active
                                  ? Icon(
                                    Icons.check_rounded,
                                    color: env.accentInk,
                                  )
                                  : null,
                          onTap: () => Navigator.of(sheetContext).pop(item.id),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
    if (selected != null && mounted) {
      setState(() => _selectedEpisodeId = selected);
    }
  }

  Future<void> _pickAndUpload(String episodeId) async {
    try {
      final l10n = AppLocalizations.of(context);
      final picked = await FilePick.pickFiles(
        allowedExtensions: const ['srt', 'vtt'],
      );
      final file = picked.singleOrNull;
      if (file == null || !mounted) {
        return;
      }
      final length = file.lengthSync();
      if (length != null && length > maxLocalSubtitleBytes) {
        showMovieFeedback(
          context,
          l10n.videoSubtitleFileTooLarge,
          isError: true,
        );
        return;
      }
      final bytes = await file.readBytes();
      if (!mounted || bytes.isEmpty) {
        return;
      }
      if (bytes.length > maxLocalSubtitleBytes) {
        showMovieFeedback(
          context,
          l10n.videoSubtitleFileTooLarge,
          isError: true,
        );
        return;
      }
      final language = await showVideoSubtitleLanguageSheet(
        context,
        fileName: file.name,
      );
      if (language == null || !mounted) {
        return;
      }
      final mime = switch (file.extension?.toLowerCase()) {
        'vtt' => 'text/vtt',
        'srt' => 'application/x-subrip',
        _ => 'text/plain',
      };
      setState(() => _uploading = true);
      try {
        await ref
            .read(movieCenterControllerProvider.notifier)
            .uploadSubtitle(
              videoItemId: episodeId,
              fileName: file.name,
              bytes: bytes,
              mimeType: mime,
              language: language,
            );
        if (!mounted) {
          return;
        }
        ref.invalidate(movieSubtitlesProvider(episodeId));
        showMovieFeedback(context, l10n.videoSubtitleUploaded);
      } on Object catch (error) {
        if (mounted) {
          showMovieFeedback(
            context,
            movieErrorMessage(error, l10n),
            isError: true,
          );
        }
      } finally {
        if (mounted) {
          setState(() => _uploading = false);
        }
      }
    } on Object catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          movieErrorMessage(error, AppLocalizations.of(context)),
          isError: true,
        );
      }
    }
  }

  Future<void> _deleteSubtitle(String episodeId, SubtitleTrack track) async {
    if (_deletingTrackId != null || track.embedded) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final confirmed = await showMobileConfirmSheet(
      context,
      title: l10n.desktopMoviesSubtitleRemoveConfirm,
      message: '${track.label}\n${l10n.desktopMoviesSubtitleRemoveConfirmHint}',
      confirmLabel: l10n.desktopMoviesSubtitleRemoveConfirm,
      destructive: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    setState(() => _deletingTrackId = track.id);
    try {
      await ref
          .read(movieCenterControllerProvider.notifier)
          .deleteSubtitle(videoItemId: episodeId, subtitleId: track.id);
      if (!mounted) {
        return;
      }
      ref.invalidate(movieSubtitlesProvider(episodeId));
      showMovieFeedback(context, l10n.videoSubtitleDeleted);
    } on Object catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          movieErrorMessage(error, l10n),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _deletingTrackId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final canManage =
        ref.watch(userCapabilitiesProvider).canManageMediaLibrary ||
        widget.canEdit;
    final episodesAsync = ref.watch(
      movieSeriesEpisodesProvider(widget.seriesId),
    );

    return episodesAsync.when(
      loading: () => const Center(child: AppLoading()),
      error:
          (error, _) => Text(
            movieErrorMessage(error, l10n),
            style: TextStyle(
              fontSize: AppTypography.bodyMedium,
              color: env.statusDanger,
            ),
          ),
      data: (items) {
        if (items.isEmpty) {
          return Text(
            l10n.desktopSeriesEpisodesEmpty,
            style: TextStyle(
              fontSize: AppTypography.bodyMedium,
              color: env.inkMuted,
            ),
          );
        }
        final ordered = [...items]..sort((a, b) {
          final season = (a.seasonNumber ?? 0).compareTo(b.seasonNumber ?? 0);
          return season != 0
              ? season
              : (a.episodeNumber ?? 0).compareTo(b.episodeNumber ?? 0);
        });
        final selectedItem =
            ordered
                .where((item) => item.id == _selectedEpisodeId)
                .firstOrNull ??
            ordered.first;
        final subtitlesAsync = ref.watch(
          movieSubtitlesProvider(selectedItem.id),
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: MobilePressable(
                    onTap: () => unawaited(_selectEpisodeSheet(ordered)),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: env.surfaceGlass,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: env.line10),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${l10n.videoEpisodeShortLabel(selectedItem.seasonNumber ?? 0, selectedItem.episodeNumber ?? 0)} · ${selectedItem.title}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: AppTypography.bodyMedium,
                                fontWeight: FontWeight.w600,
                                color: env.ink,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            Icons.expand_more_rounded,
                            size: 18,
                            color: env.inkMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (canManage) ...[
                  const SizedBox(width: 10),
                  _SeriesActionChip(
                    icon: Icons.subtitles_outlined,
                    label: l10n.videoDetailUploadSubtitle,
                    busy: _uploading,
                    onTap:
                        _uploading
                            ? null
                            : () => unawaited(_pickAndUpload(selectedItem.id)),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            subtitlesAsync.when(
              loading: () => const Center(child: AppLoading()),
              error:
                  (error, _) => Text(
                    movieErrorMessage(error, l10n),
                    style: TextStyle(
                      fontSize: AppTypography.bodyMedium,
                      color: env.statusDanger,
                    ),
                  ),
              data: (tracks) {
                if (tracks.isEmpty) {
                  return Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: env.surfaceGlass,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: env.line10),
                    ),
                    child: Text(
                      l10n.desktopSeriesNoSubtitles,
                      style: TextStyle(
                        fontSize: AppTypography.bodyMedium,
                        color: env.inkMuted,
                      ),
                    ),
                  );
                }
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: env.surfaceGlass,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: env.line10),
                  ),
                  child: Column(
                    children: [
                      for (var i = 0; i < tracks.length; i++) ...[
                        if (i > 0) Divider(height: 1, color: env.line07),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tracks[i].label,
                                      style: TextStyle(
                                        fontSize: AppTypography.bodyLarge,
                                        fontWeight: FontWeight.w600,
                                        color: env.ink,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${tracks[i].kind.toUpperCase()} · ${tracks[i].embedded ? l10n.videoRedesignSubtitleEmbedded : l10n.videoRedesignSubtitleExternal}',
                                      style: TextStyle(
                                        fontFamily: AppTypography.monoFamily,
                                        fontFamilyFallback:
                                            AppTypography.monoFamilyFallback,
                                        fontSize: AppTypography.bodySmall,
                                        color: env.inkMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (canManage && !tracks[i].embedded)
                                _deletingTrackId == tracks[i].id
                                    ? Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Icon(
                                        Icons.hourglass_top_rounded,
                                        size: 18,
                                        color: env.inkMuted,
                                      ),
                                    )
                                    : MobileEnvInlineIconButton(
                                      tooltip: l10n.videoDeleteSubtitleTooltip,
                                      icon: Icons.delete_outline_rounded,
                                      onTap:
                                          () => unawaited(
                                            _deleteSubtitle(
                                              selectedItem.id,
                                              tracks[i],
                                            ),
                                          ),
                                    ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }
}
