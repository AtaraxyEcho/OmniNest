part of 'desktop_movies_page.dart';

class _WideGrid extends StatelessWidget {
  const _WideGrid({required this.items});

  final List<MovieContinueWatching> items;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 22,
      runSpacing: 22,
      children: [
        for (var i = 0; i < items.length; i++)
          SizedBox(
            width: 380,
            child: DesktopStagger(index: i, child: _WideCard(item: items[i])),
          ),
      ],
    );
  }
}

/// History 沿用影片浏览的海报网格，观看进度压在海报底缘。
class _HistoryGrid extends StatelessWidget {
  const _HistoryGrid({required this.entries, required this.onClear});

  final List<MovieWatchHistory> entries;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DesktopSection(
      title: l10n.videoSectionHistory,
      actionLabel: entries.isEmpty ? null : l10n.videoClearHistory,
      onAction: entries.isEmpty ? null : onClear,
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth <= 0) {
            return const SizedBox.shrink();
          }
          final columns = _posterGridColumns(context, constraints.maxWidth);
          const gap = 22.0;
          final width = math.max(
            0.0,
            (constraints.maxWidth - gap * (columns - 1)) / columns,
          );
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (var index = 0; index < entries.length; index++)
                SizedBox(
                  width: width,
                  child: DesktopStagger(
                    index: index,
                    child: _HistoryPoster(entry: entries[index]),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _HistoryPoster extends ConsumerStatefulWidget {
  const _HistoryPoster({required this.entry});

  final MovieWatchHistory entry;

  @override
  ConsumerState<_HistoryPoster> createState() => _HistoryPosterState();
}

class _HistoryPosterState extends ConsumerState<_HistoryPoster> {
  bool _hovered = false;

  void _openContextMenu(BuildContext context, Offset position) {
    final entry = widget.entry;
    if (entry.videoItemId.isEmpty) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    ref.read(desktopShellProvider.notifier).openMenu(position, [
      DesktopMenuItem(
        label: l10n.desktopPlay,
        icon: DesktopIcons.play,
        onPressed:
            () => desktopPush(
              context,
              DesktopRoutes.moviePlay(entry.videoItemId),
            ),
      ),
      DesktopMenuItem(
        label: l10n.desktopOpenDetails,
        icon: DesktopIcons.info,
        onPressed:
            () => desktopPush(
              context,
              DesktopRoutes.movieDetail(entry.videoItemId),
            ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final progress = _historyProgress(entry);
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: DesktopTilt(
        onTap:
            entry.videoItemId.isEmpty
                ? null
                : () => desktopPush(
                  context,
                  DesktopRoutes.movieDetail(entry.videoItemId),
                ),
        onSecondaryTapDown:
            entry.videoItemId.isEmpty
                ? null
                : (details) =>
                    _openContextMenu(context, details.globalPosition),
        child: AspectRatio(
          aspectRatio: 2 / 3,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(DesktopMetrics.radiusCard),
            child: Stack(
              fit: StackFit.expand,
              children: [
                DesktopCover(
                  url: entry.posterUrl,
                  kind: DesktopCoverKind.network,
                  fallbackIcon: DesktopIcons.film,
                  cacheKey: 'desktop-history-${entry.id}',
                ),
                DesktopHoverPreview(
                  active: _hovered,
                  imageUrl: entry.posterUrl,
                ),
                const _PosterShade(),
                Positioned(
                  left: 14,
                  right: 66,
                  bottom: 16,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.posterTitle(Colors.white),
                      ),
                      if (entry.playedAt != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          l10n.videoLastPlayed(_shortDateTime(entry.playedAt!)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.secondary(
                            Colors.white.withValues(alpha: 0.78),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (entry.videoItemId.isNotEmpty)
                  Positioned(
                    right: 14,
                    bottom: 16,
                    child: _HoverCardPlay(
                      visible: _hovered,
                      label: l10n.desktopPlayTitle(entry.title),
                      onTap:
                          () => desktopPush(
                            context,
                            DesktopRoutes.moviePlay(entry.videoItemId),
                          ),
                    ),
                  ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 3,
                    backgroundColor: Colors.white.withValues(alpha: 0.22),
                    color: skin.accent,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

double _historyProgress(MovieWatchHistory entry) {
  if (entry.durationSeconds <= 0) {
    return 0;
  }
  return (entry.positionSeconds / entry.durationSeconds).clamp(0.0, 1.0);
}

class _SortRow extends StatelessWidget {
  const _SortRow({required this.sort, required this.onSort});

  final _MoviesSort sort;
  final ValueChanged<_MoviesSort> onSort;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final labels = <_MoviesSort, String>{
      _MoviesSort.recent: l10n.desktopSortRecent,
      _MoviesSort.rating: l10n.desktopSortRating,
      _MoviesSort.year: l10n.desktopSortYear,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        children: [
          Icon(DesktopIcons.sort, size: 15, color: skin.text3),
          const SizedBox(width: 6),
          for (final value in _MoviesSort.values) ...[
            DesktopChipButton(
              label: labels[value] ?? '',
              selected: sort == value,
              onTap: () => onSort(value),
            ),
            const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }
}

String _shortDateTime(DateTime value) {
  final local = value.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${local.year}-$month-$day $hour:$minute';
}
