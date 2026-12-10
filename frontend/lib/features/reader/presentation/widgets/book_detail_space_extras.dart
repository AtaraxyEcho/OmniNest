part of 'book_detail_space.dart';

enum _BookDetailTab { about, chapters, notes }

/// 漫画系列卷（原型 `.rd-block.rd-vols`）：系列名 + 卷卡横排。
class _ComicSeriesVolumes extends StatelessWidget {
  const _ComicSeriesVolumes({required this.items, required this.currentId});

  final List<ReaderItem> items;
  final String currentId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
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
                      l10n.readerLabelSeries.toUpperCase(),
                      style: TextStyle(
                        color: env.inkMuted,
                        fontSize: AppTypography.labelMicro,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.5,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      items.first.seriesName ?? l10n.readerLabelSeries,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: env.ink,
                        fontFamily: AppTypography.serifFamily,
                        fontFamilyFallback: AppTypography.serifFamilyFallback,
                        fontSize: AppTypography.sectionHeadingLarge,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                l10n.readerSeriesVolumeCount(items.length),
                style: TextStyle(
                  color: env.inkMuted,
                  fontSize: AppTypography.labelSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 168,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final item = items[index];
                final progress = normalizeReaderProgressPercent(
                  item.progressPercent,
                );
                final status =
                    progress >= 90
                        ? l10n.readerStatsCompleted
                        : progress > 0
                        ? '${progress.round()}%'
                        : l10n.desktopFilterUnread;
                final isCurrent = item.id == currentId;
                return Semantics(
                  label: '${item.title}, $status',
                  button: true,
                  child: InkWell(
                    onTap: () => context.push('/reader/items/${item.id}'),
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      width: 84,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(
                                  color: isCurrent ? env.accentInk : env.line13,
                                  width: isCurrent ? 2 : 1,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: ReaderBookCover(
                                  item: item,
                                  size: ReaderCoverSize.small,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.volumeNumber == null
                                ? item.title
                                : l10n.readerDetailVolumeChip(
                                  item.volumeNumber!,
                                ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: env.ink,
                              fontSize: AppTypography.labelSmall,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            status,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: env.inkMuted,
                              fontSize: AppTypography.labelMicro,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// 相关推荐（原型 `.rd-block.rd-rel`）：同系列或同作者的其它书横排。
class _BookRelatedRail extends StatelessWidget {
  const _BookRelatedRail({required this.item, required this.related});

  final ReaderItem item;
  final List<ReaderItem> related;

  @override
  Widget build(BuildContext context) {
    if (related.isEmpty) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final hasSeries = item.seriesName?.trim().isNotEmpty == true;
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            (hasSeries
                    ? l10n.readerDetailRelatedSameSeries
                    : l10n.readerDetailRelatedSameAuthor)
                .toUpperCase(),
            style: TextStyle(
              color: env.inkMuted,
              fontSize: AppTypography.labelMicro,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            l10n.readerDetailYouMayAlsoLike,
            style: TextStyle(
              color: env.ink,
              fontFamily: AppTypography.serifFamily,
              fontFamilyFallback: AppTypography.serifFamilyFallback,
              fontSize: AppTypography.sectionHeadingLarge,
              fontWeight: FontWeight.w400,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 190,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: related.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final other = related[index];
                final volume = other.volumeNumber;
                final author = other.authorName?.trim();
                final meta = <String>[
                  if (volume != null) l10n.readerDetailVolumeChip(volume),
                  if (author != null && author.isNotEmpty) author,
                ].join(' · ');
                return SizedBox(
                  width: 104,
                  child: MobilePressable(
                    semanticLabel: other.title,
                    onTap: () => context.push('/reader/items/${other.id}'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: ReaderBookCover(
                              item: other,
                              size: ReaderCoverSize.small,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          other.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: env.ink,
                            fontSize: AppTypography.labelSmall,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (meta.isNotEmpty)
                          Text(
                            meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: env.inkMuted,
                              fontSize: AppTypography.labelMicro,
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// 平板横屏右侧页签（原型 `.rd-tabs`）。
class _BookDetailTabs extends StatelessWidget {
  const _BookDetailTabs({
    required this.selected,
    required this.showNotes,
    required this.comic,
    required this.onSelected,
  });

  final _BookDetailTab selected;
  final bool showNotes;
  final bool comic;
  final ValueChanged<_BookDetailTab> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final tabs = <(_BookDetailTab, String)>[
      (_BookDetailTab.about, l10n.bookDetailAbout),
      (
        _BookDetailTab.chapters,
        comic ? l10n.readerComicVolumesAndPages : l10n.bookDetailChapters,
      ),
      if (showNotes) (_BookDetailTab.notes, l10n.bookDetailNotesTitle),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: env.surfaceTint,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: env.line09),
        ),
        child: Row(
          children: [
            for (final (tab, label) in tabs)
              Expanded(
                child: Semantics(
                  selected: selected == tab,
                  button: true,
                  child: InkWell(
                    onTap: () => onSelected(tab),
                    borderRadius: BorderRadius.circular(10),
                    child: AnimatedContainer(
                      duration: MotionToken.reduced(context, MotionToken.fast),
                      constraints: const BoxConstraints(minHeight: 40),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        color:
                            selected == tab
                                ? env.segmentActiveBg
                                : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: selected == tab ? env.ink : env.inkMuted,
                          fontSize: AppTypography.bodyMedium,
                          fontWeight:
                              selected == tab
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
