part of 'book_detail_space.dart';

/// 书籍身份排（原型 `.rd-hero`）：书封 + 标题 + 作者 + 胶囊行。
class _BookIdentity extends StatelessWidget {
  const _BookIdentity({
    required this.item,
    required this.chapterCount,
    required this.comicPageCount,
    this.pageCount,
    required this.volumeCount,
    required this.readingDirection,
    required this.progress,
    required this.isCompleted,
    required this.centeredHero,
    required this.compactLandscape,
    required this.tabletLandscape,
  });

  final int chapterCount;
  final int? comicPageCount;
  final int? pageCount;
  final int volumeCount;
  final String? readingDirection;
  final double progress;
  final bool isCompleted;
  final bool centeredHero;
  final bool compactLandscape;
  final bool tabletLandscape;
  final ReaderItem item;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final coverWidth =
        compactLandscape
            ? 96.0
            : tabletLandscape
            ? 190.0
            : centeredHero
            ? 150.0
            : 190.0;
    final coverHeight = coverWidth * 1.5;
    final coverWidget = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.horizontal(
          left: Radius.circular(3),
          right: Radius.circular(9),
        ),
        boxShadow: [
          BoxShadow(color: env.readerCoverSpine, offset: const Offset(-5, 0)),
          const BoxShadow(
            color: Colors.black45,
            blurRadius: 30,
            offset: Offset(0, 14),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.horizontal(
          left: Radius.circular(3),
          right: Radius.circular(9),
        ),
        child: SizedBox(
          width: coverWidth,
          height: coverHeight,
          child: ReaderBookCover(item: item, size: ReaderCoverSize.large),
        ),
      ),
    );

    final titleStyle = TextStyle(
      color: env.ink,
      fontFamily: AppTypography.serifFamily,
      fontFamilyFallback: AppTypography.serifFamilyFallback,
      fontSize:
          compactLandscape
              ? AppTypography.titleLarge
              : AppTypography.headlineLarge,
      height: 1.04,
      fontWeight: FontWeight.w400,
    );
    final author = item.authorName;
    final chips = _BookChips(
      item: item,
      chapterCount: chapterCount,
      comicPageCount: comicPageCount,
      pageCount: pageCount,
      volumeCount: volumeCount,
      readingDirection: readingDirection,
      progress: progress,
      isCompleted: isCompleted,
      centered: centeredHero,
    );

    return centeredHero
        ? Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            coverWidget,
            const SizedBox(height: 14),
            Text(
              item.title,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: titleStyle,
            ),
            if (author != null && author.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Text(
                  author,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: env.inkMuted,
                    fontSize: AppTypography.bodyMedium,
                  ),
                ),
              ),
            const SizedBox(height: 10),
            chips,
          ],
        )
        : Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            coverWidget,
            const SizedBox(width: 24),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    item.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: titleStyle,
                  ),
                  if (author != null && author.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Text(
                        author,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: env.inkMuted,
                          fontSize: AppTypography.bodyMedium,
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  chips,
                ],
              ),
            ),
          ],
        );
  }
}

/// 书籍详情页全幅环境光晕背板（位于顶层 Stack 底部，彻底消除双栏竖向裁切缝）。
class _BookDetailAmbientBackdrop extends StatelessWidget {
  const _BookDetailAmbientBackdrop({required this.item});

  final ReaderItem item;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    if (item.hasCover) {
      return RepaintBoundary(
        child: IgnorePointer(
          child: ClipRect(
            child: Opacity(
              opacity: env.brightness == Brightness.light ? 0.20 : 0.34,
              alwaysIncludeSemantics: true,
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(
                  sigmaX: 32,
                  sigmaY: 32,
                  tileMode: TileMode.clamp,
                ),
                child: ShaderMask(
                  shaderCallback:
                      (rect) => const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.black, Colors.transparent],
                        stops: [0.25, 1.0],
                      ).createShader(rect),
                  blendMode: BlendMode.dstIn,
                  child: AuthCoverImage(
                    itemId: item.id,
                    coverUrl: item.coverUrl,
                    thumbnailWidth: 320,
                    fit: BoxFit.cover,
                    fallback: const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -0.5),
            radius: 1.0,
            colors: [
              env.readerCoverBg.withValues(
                alpha: env.brightness == Brightness.light ? 0.22 : 0.16,
              ),
              Colors.transparent,
            ],
          ),
        ),
      ),
    );
  }
}

/// 身份胶囊行（原型 `.rd-chips`）：类型/卷号/页数/卷数/阅读方向 + 状态胶囊。
class _BookChips extends StatelessWidget {
  const _BookChips({
    required this.item,
    required this.chapterCount,
    required this.comicPageCount,
    this.pageCount,
    required this.volumeCount,
    required this.readingDirection,
    required this.progress,
    required this.isCompleted,
    required this.centered,
  });

  final ReaderItem item;
  final int chapterCount;
  final int? comicPageCount;
  final int? pageCount;
  final int volumeCount;
  final String? readingDirection;
  final double progress;
  final bool isCompleted;

  /// 居中英雄排的胶囊跟随标题居中，行布局时靠左。
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final labels = <String>[];
    if (item.isDisplayedAsComic) {
      labels.add(
        item.readerType == 'MANGA'
            ? l10n.desktopBookTypeManga
            : l10n.desktopBookTypeComic,
      );
      final volume = item.volumeNumber;
      if (volume != null) {
        labels.add(l10n.readerDetailVolumeChip(volume));
      }
      if (comicPageCount != null && comicPageCount! > 0) {
        labels.add(l10n.readerPageCount(comicPageCount!));
      }
      if (volumeCount > 1) {
        labels.add(l10n.readerSeriesVolumeCount(volumeCount));
      }
      final direction = readingDirection?.toUpperCase();
      if (direction == 'RTL') {
        labels.add(l10n.readerDetailDirectionRtl);
      } else if (direction == 'LTR') {
        labels.add(l10n.readerDetailDirectionLtr);
      }
    } else {
      final totalPages = pageCount ?? comicPageCount;
      if (totalPages != null && totalPages > 0) {
        labels.add(l10n.readerPageCount(totalPages));
      }
      if (chapterCount > 0) {
        labels.add(l10n.bookDetailChapterCount(chapterCount));
      }
    }
    final isLight = env.brightness == Brightness.light;
    final statusColor =
        isCompleted || progress >= 0.90
            ? (isLight ? env.accentInk : ReaderSpaceColors.statusFinished)
            : progress > 0
            ? env.accentInk
            : env.inkMuted;
    final statusLabel =
        isCompleted || progress >= 0.90
            ? l10n.readerStatsCompleted
            : progress > 0
            ? l10n.readerStatsInProgress
            : l10n.desktopFilterUnread;

    Widget chip(String label, {Color? foreground}) {
      return Container(
        constraints: const BoxConstraints(minHeight: 26),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: env.surfaceTint,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: env.line09),
        ),
        child: Center(
          widthFactor: 1,
          child: Text(
            label,
            style: TextStyle(
              color: foreground ?? env.inkMuted,
              fontSize: AppTypography.labelSmall,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      alignment: centered ? WrapAlignment.center : WrapAlignment.start,
      children: [
        for (final label in labels) chip(label),
        chip(statusLabel, foreground: statusColor),
      ],
    );
  }
}

/// 阅读进度卡（原型 `.rd-prog`）：4px 进度条 + 位置小字；平板舞台内去外框限宽 430px。
class _BookProgress extends StatelessWidget {
  const _BookProgress({
    required this.percent,
    required this.positionLabel,
    this.borderlessTablet = false,
  });

  final double percent;
  final String positionLabel;
  final bool borderlessTablet;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final tokens = borderlessTablet ? TabletV2Tokens.of(context) : null;
    final pct = (percent.clamp(0.0, 1.0) * 100).round();
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: percent.clamp(0, 1),
            minHeight: 4,
            color: tokens?.progAccent ?? env.accentInk,
            backgroundColor: tokens?.line2 ?? env.line10,
          ),
        ),
        const SizedBox(height: 8),
        Text.rich(
          TextSpan(
            children: [
              if (positionLabel.isNotEmpty) TextSpan(text: '$positionLabel · '),
              TextSpan(
                text: '$pct%',
                style: TextStyle(
                  color: tokens?.panelInk ?? env.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: tokens?.panelMuted ?? env.inkMuted,
            fontSize: AppTypography.bodySmall,
          ),
        ),
      ],
    );
    if (borderlessTablet) {
      return Padding(
        padding: const EdgeInsets.only(top: 20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: content,
        ),
      );
    }
    return Container(
      margin: const EdgeInsets.only(top: 14, bottom: 20),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: env.surfaceTint,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: env.line07),
      ),
      child: content,
    );
  }
}

/// 关于本书（原型 `.rd-block`）：衬线简介 + 展开更多 + 标签。
class _BookAbout extends StatelessWidget {
  const _BookAbout({
    required this.description,
    required this.tags,
    required this.expanded,
    required this.onToggle,
    this.tabletEditorial = false,
  });

  final String description;
  final List<String> tags;
  final bool expanded;
  final VoidCallback onToggle;
  final bool tabletEditorial;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.bookDetailAbout.toUpperCase(),
            style: TextStyle(
              color: env.inkMuted,
              fontSize: AppTypography.labelMicro,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          AnimatedSize(
            duration: MotionToken.resolve(context, MotionToken.normal),
            curve: MotionToken.curve,
            alignment: Alignment.topLeft,
            child: Text(
              description,
              key: ValueKey(tabletEditorial || expanded),
              maxLines: tabletEditorial || expanded ? null : 4,
              overflow:
                  tabletEditorial || expanded
                      ? TextOverflow.visible
                      : TextOverflow.ellipsis,
              style:
                  tabletEditorial
                      ? TextStyle(
                        color: env.ink.withValues(alpha: 0.90),
                        fontSize: AppTypography.bodyLarge,
                        height: 1.72,
                        letterSpacing: 0.1,
                      )
                      : TextStyle(
                        color: env.inkMuted,
                        fontFamily: AppTypography.serifFamily,
                        fontFamilyFallback: AppTypography.serifFamilyFallback,
                        fontSize: AppTypography.titleMedium,
                        height: 1.5,
                      ),
            ),
          ),
          if (!tabletEditorial) ...[
            const SizedBox(height: 7),
            TextButton(
              onPressed: onToggle,
              style: TextButton.styleFrom(
                foregroundColor: env.accentInk,
                minimumSize: const Size(48, 34),
                padding: EdgeInsets.zero,
                alignment: Alignment.centerLeft,
                textStyle: const TextStyle(fontSize: AppTypography.labelSmall),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    expanded
                        ? l10n.bookDetailShowLess
                        : l10n.bookDetailShowMore,
                  ),
                  const OmniIcon(icon: OmniIcons.chevron, size: 16),
                ],
              ),
            ),
          ],
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final tag in tags)
                  Container(
                    constraints: const BoxConstraints(minHeight: 24),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: env.surfaceTint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      tag,
                      style: TextStyle(
                        color: env.inkMuted,
                        fontSize: AppTypography.labelSmall,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// 原型 `.rd-facts`：手机为 2×2 信息格；平板 14B 为右侧垂直发丝线 `DETAILS` 卡。
class _BookFactsGrid extends StatelessWidget {
  const _BookFactsGrid({
    required this.item,
    required this.pageCount,
    required this.progress,
    required this.isCompleted,
    this.tabletVerticalCard = false,
  });

  final ReaderItem item;
  final int? pageCount;
  final double progress;
  final bool isCompleted;
  final bool tabletVerticalCard;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final formatLabel = switch (item.readerType) {
      'MANGA' => l10n.desktopBookTypeManga,
      'COMIC' => l10n.desktopBookTypeComic,
      _ => l10n.desktopBookTypeBook,
    };
    final statusLabel =
        isCompleted || progress >= 0.90
            ? l10n.readerStatsCompleted
            : progress > 0
            ? l10n.readerStatsInProgress
            : l10n.desktopFilterUnread;
    final pages =
        pageCount == null || pageCount! <= 0
            ? '—'
            : l10n.readerPageCount(pageCount!);
    final facts = <(String, String)>[
      (
        l10n.desktopBookAuthor,
        item.authorName?.trim().isNotEmpty == true
            ? item.authorName!.trim()
            : '—',
      ),
      (l10n.readerDetailFilePages, pages),
      (l10n.desktopBookFormat, formatLabel),
      (l10n.bookDetailStatusLabel, statusLabel),
    ];

    Widget cell((String, String) entry) {
      final (label, value) = entry;
      return Container(
        color: env.surfaceTint,
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: env.inkMuted,
                fontSize: AppTypography.labelSmall,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: env.ink,
                fontSize: AppTypography.bodyMedium,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    if (tabletVerticalCard) {
      final tokens = TabletV2Tokens.of(context);
      return Container(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 12),
        decoration: BoxDecoration(
          color:
              tokens.isLight && !tokens.isSolid
                  ? Colors.white.withValues(alpha: 0.86)
                  : tokens.panelColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: tokens.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                l10n.bookDetailHeader.toUpperCase(),
                style: TextStyle(
                  color: tokens.panelMuted,
                  fontSize: AppTypography.labelMicro,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                ),
              ),
            ),
            for (final entry in facts)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 11),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: tokens.line)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      entry.$1,
                      style: TextStyle(
                        color: tokens.panelMuted,
                        fontSize: AppTypography.bodySmall,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        entry.$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          color: tokens.panelInk,
                          fontSize: AppTypography.bodyMedium,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: ColoredBox(
          color: env.line07,
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(child: cell(facts[0])),
                  const SizedBox(width: 1),
                  Expanded(child: cell(facts[1])),
                ],
              ),
              const SizedBox(height: 1),
              Row(
                children: [
                  Expanded(child: cell(facts[2])),
                  const SizedBox(width: 1),
                  Expanded(child: cell(facts[3])),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 个人笔记、高亮与书签（原型 `.rd-block` 笔记段；平板 14B 为 `.rd-notes-card` 圆角侧卡）。
class _BookNotesPreview extends ConsumerStatefulWidget {
  const _BookNotesPreview({
    required this.itemId,
    required this.item,
    required this.chapters,
    required this.onJump,
    this.tabletCard = false,
  });

  final String itemId;
  final ReaderItem item;
  final List<ReaderChapter> chapters;
  final void Function(String chapterId, int charOffset) onJump;
  final bool tabletCard;

  @override
  ConsumerState<_BookNotesPreview> createState() => _BookNotesPreviewState();
}

class _BookNotesPreviewState extends ConsumerState<_BookNotesPreview> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final annotations =
        ref.watch(readerItemAnnotationsProvider(widget.itemId)).asData?.value ??
        const <ReaderAnnotation>[];
    final bookmarks =
        ref.watch(readerItemBookmarksProvider(widget.itemId)).asData?.value ??
        const <ReaderBookmark>[];
    final totalCount = annotations.length + bookmarks.length;
    final l10n = AppLocalizations.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final env = context.env;
    final tabletCard = widget.tabletCard;
    final tokens = tabletCard ? TabletV2Tokens.of(context) : null;
    final chapterTitles = <String, String>{
      for (final chapter in widget.chapters) chapter.id: chapter.title,
    };
    final visibleAnnotations =
        _expanded ? annotations : annotations.take(3).toList(growable: false);
    final remainingPreviewSlots =
        _expanded
            ? bookmarks.length
            : math.max(0, 3 - visibleAnnotations.length);
    final visibleBookmarks =
        _expanded
            ? bookmarks
            : bookmarks.take(remainingPreviewSlots).toList(growable: false);
    final hasOverflow = totalCount > 3;

    final inner = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.bookDetailNotesTitle.toUpperCase(),
                    style: TextStyle(
                      color: tokens?.panelMuted ?? env.inkMuted,
                      fontSize: AppTypography.labelMicro,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.4,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    l10n.readerDetailHighlights,
                    style: TextStyle(
                      color: tokens?.panelInk ?? env.ink,
                      fontFamily: AppTypography.serifFamily,
                      fontFamilyFallback: AppTypography.serifFamilyFallback,
                      fontSize:
                          tabletCard
                              ? AppTypography.loginOtpDigit
                              : AppTypography.sectionHeadingLarge,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
            if (tabletCard && tokens != null)
              Container(
                constraints: const BoxConstraints(minWidth: 26, minHeight: 24),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: tokens.selFill,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: tokens.line),
                ),
                alignment: Alignment.center,
                child: Text(
                  '$totalCount',
                  style: TextStyle(
                    color: tokens.panelInk2,
                    fontSize: AppTypography.labelSmall,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              )
            else
              Text(
                '$totalCount',
                style: TextStyle(
                  color: env.inkMuted,
                  fontSize: AppTypography.labelSmall,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (totalCount == 0)
          tabletCard && tokens != null
              ? Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 16,
                ),
                decoration: BoxDecoration(
                  color: tokens.panelInk.withValues(alpha: 0.03),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: tokens.line2),
                ),
                child: Text(
                  l10n.bookDetailNotesEmpty,
                  style: TextStyle(
                    color: tokens.panelMuted,
                    fontSize: AppTypography.pageScrollHeadSubtitle,
                    height: 1.55,
                  ),
                ),
              )
              : Text(
                l10n.bookDetailNotesEmpty,
                style: TextStyle(
                  color: env.inkMuted,
                  fontSize: AppTypography.bodyMedium,
                  height: 1.5,
                ),
              ),
        for (final note in visibleAnnotations)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _NoteRow(
              note: note,
              chapterTitle:
                  note.chapterId == null ? null : chapterTitles[note.chapterId],
              onJump: widget.onJump,
            ),
          ),
        for (final bm in visibleBookmarks)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: MobilePressable(
              semanticLabel: bm.chapterTitle ?? l10n.desktopBookBookmark,
              onTap:
                  bm.chapterId == null
                      ? null
                      : () => widget.onJump(bm.chapterId!, bm.charOffset),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: env.surfaceTint,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: env.line07),
                ),
                child: Row(
                  children: [
                    OmniIcon(
                      icon: OmniIcons.bookmark,
                      size: 14,
                      filled: true,
                      color: env.accentInk,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        bm.chapterTitle ??
                            (bm.chapterId != null
                                ? chapterTitles[bm.chapterId!]
                                : null) ??
                            l10n.desktopBookBookmark,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: env.ink,
                          fontSize: AppTypography.bodySmall,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${normalizeReaderProgressPercent(bm.progressPercent).round()}%',
                      style: TextStyle(
                        color: env.inkMuted,
                        fontSize: AppTypography.labelMicro,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (totalCount > 0)
          Wrap(
            spacing: 16,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (hasOverflow)
                MobilePressable(
                  semanticLabel:
                      _expanded
                          ? l10n.bookDetailShowLess
                          : l10n.bookDetailShowMore,
                  onTap: () => setState(() => _expanded = !_expanded),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 40),
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _expanded
                          ? l10n.bookDetailShowLess
                          : (isZh
                              ? '展开全部 ($totalCount)'
                              : 'Show all ($totalCount)'),
                      style: TextStyle(
                        color: tokens?.accText ?? env.accentInk,
                        fontSize: AppTypography.bodySmall,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              MobilePressable(
                semanticLabel: l10n.readerDetailExportNotes,
                onTap:
                    () => _exportNotes(
                      context,
                      annotations: annotations,
                      bookmarks: bookmarks,
                      chapterTitles: chapterTitles,
                    ),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 40),
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      OmniIcon(
                        icon: OmniIcons.download,
                        size: 16,
                        color: tokens?.accText ?? env.accentInk,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        l10n.readerDetailExportNotes,
                        style: TextStyle(
                          color: tokens?.accText ?? env.accentInk,
                          fontSize: AppTypography.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
      ],
    );
    if (tabletCard && tokens != null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
        decoration: BoxDecoration(
          color:
              tokens.isLight && !tokens.isSolid
                  ? Colors.white.withValues(alpha: 0.86)
                  : tokens.panelColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: tokens.line),
        ),
        child: inner,
      );
    }
    return Padding(padding: const EdgeInsets.only(bottom: 22), child: inner);
  }

  Future<void> _exportNotes(
    BuildContext context, {
    required List<ReaderAnnotation> annotations,
    required List<ReaderBookmark> bookmarks,
    required Map<String, String> chapterTitles,
  }) async {
    final l10n = AppLocalizations.of(context);
    final author = widget.item.authorName?.trim();
    final buffer =
        StringBuffer()
          ..writeln(
            author == null || author.isEmpty
                ? '# ${widget.item.title}'
                : '# ${widget.item.title} — $author',
          )
          ..writeln();
    for (final note in annotations) {
      final chapter =
          note.chapterId == null ? null : chapterTitles[note.chapterId];
      if (chapter != null && chapter.isNotEmpty) {
        buffer.writeln('## $chapter');
      }
      final quote = note.highlightText?.trim();
      if (quote != null && quote.isNotEmpty) {
        buffer.writeln('> $quote');
      }
      final body = note.note?.trim();
      if (body != null && body.isNotEmpty) {
        buffer.writeln(body);
      }
      buffer.writeln();
    }
    for (final bm in bookmarks) {
      final title =
          bm.chapterTitle ??
          (bm.chapterId == null ? null : chapterTitles[bm.chapterId]) ??
          l10n.desktopBookBookmark;
      final pct = normalizeReaderProgressPercent(bm.progressPercent).round();
      buffer.writeln('- $title ($pct%)');
      final body = bm.note?.trim();
      if (body != null && body.isNotEmpty) {
        buffer.writeln('  $body');
      }
    }
    final safeName = '${widget.item.title}-notes.md'.replaceAll(
      RegExp(r'[<>:"/\\|?*\x00-\x1F]'),
      '_',
    );
    try {
      final saved = await saveReaderNotesText(
        suggestedName: safeName,
        content: buffer.toString(),
      );
      if (!context.mounted || saved == null) {
        return;
      }
      showReaderSnackBar(context, l10n.readerDetailNotesExported);
    } on Object catch (error) {
      if (!context.mounted) {
        return;
      }
      showReaderSnackBar(
        context,
        describeUserFacingError(error, l10n: l10n).displayMessage,
      );
    }
  }
}

/// 单条笔记（原型 `.rd-hl`）：左侧色条 + 跳转主体 + 复制。
class _NoteRow extends StatelessWidget {
  const _NoteRow({
    required this.note,
    required this.chapterTitle,
    required this.onJump,
  });

  static const int _quoteLimit = 110;

  final ReaderAnnotation note;
  final String? chapterTitle;
  final void Function(String chapterId, int charOffset) onJump;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final quote = note.highlightText?.trim() ?? '';
    final body = note.note?.trim() ?? '';
    final shown =
        quote.length > _quoteLimit
            ? '${quote.substring(0, _quoteLimit)}…'
            : quote;
    final chapterId = note.chapterId;
    return Container(
      decoration: BoxDecoration(
        color: env.surfaceTint,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(4),
          bottomLeft: Radius.circular(4),
          topRight: Radius.circular(12),
          bottomRight: Radius.circular(12),
        ),
        border: Border(
          left: BorderSide(color: _parseHexColor(note.color), width: 3),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: MobilePressable(
              semanticLabel: shown.isNotEmpty ? shown : body,
              onTap:
                  chapterId == null
                      ? null
                      : () => onJump(chapterId, note.startOffset),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (shown.isNotEmpty)
                      Text(
                        '“$shown”',
                        style: TextStyle(
                          color: env.ink,
                          fontFamily: AppTypography.serifFamily,
                          fontFamilyFallback: AppTypography.serifFamilyFallback,
                          fontSize: AppTypography.bodyMedium,
                          height: 1.45,
                        ),
                      ),
                    if (body.isNotEmpty)
                      Padding(
                        padding: EdgeInsets.only(top: shown.isEmpty ? 0 : 4),
                        child: Text(
                          body,
                          style: TextStyle(
                            color: env.inkMuted,
                            fontSize: AppTypography.bodySmall,
                            height: 1.45,
                          ),
                        ),
                      ),
                    if (chapterTitle != null && chapterTitle!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          chapterTitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: env.inkMuted,
                            fontSize: AppTypography.labelMicro,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          MobilePressable(
            semanticLabel: l10n.readerCopy,
            onTap: () => _copy(context, shown.isNotEmpty ? quote : body),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Center(
                child: Text(
                  l10n.readerCopy,
                  style: TextStyle(
                    color: env.inkMuted,
                    fontSize: AppTypography.labelSmall,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _copy(BuildContext context, String text) async {
    if (text.isEmpty) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final copied = await copyTextToClipboard(text);
    if (!context.mounted) {
      return;
    }
    showReaderSnackBar(
      context,
      copied ? l10n.readerDetailCopied : l10n.clipboardCopyFailed,
    );
  }
}

/// 批注颜色以 `#RRGGBB` 文本落库，展示时按原值着色；解析失败退回强调色。
Color _parseHexColor(String value) {
  final hex = value.replaceAll('#', '').trim();
  final parsed =
      hex.length == 6 || hex.length == 8 ? int.tryParse(hex, radix: 16) : null;
  if (parsed == null) {
    return ReaderSpaceColors.favoriteCoral;
  }
  if (hex.length == 8) {
    return Color.fromARGB(
      (parsed >> 24) & 0xFF,
      (parsed >> 16) & 0xFF,
      (parsed >> 8) & 0xFF,
      parsed & 0xFF,
    );
  }
  return Color.fromARGB(
    0xFF,
    (parsed >> 16) & 0xFF,
    (parsed >> 8) & 0xFF,
    parsed & 0xFF,
  );
}
