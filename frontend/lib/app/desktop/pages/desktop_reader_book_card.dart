part of 'desktop_reader_page.dart';

/// 书架卡片与它的右键菜单/侧栏详情入口：卡片本体与详情坞数据同住一处，
/// 避免阅读页主文件继续膨胀。
Future<void> _openBookReadingFromDock(
  BuildContext ctx,
  WidgetRef r,
  ReaderItem item,
) async {
  if (item.id.isEmpty) {
    return;
  }
  r
      .read(desktopAmbientHintProvider.notifier)
      .rememberReaderBook(
        item.coverUrl,
        DesktopPalette.bookToneFor(item.id).tone,
      );
  final encodedId = Uri.encodeComponent(item.id);
  if (item.isComic) {
    desktopPush(ctx, '/reader/comics/$encodedId/read');
    return;
  }
  if (item.itemType.toUpperCase() == 'PDF') {
    desktopPush(ctx, '/reader/pdfs/$encodedId/read');
    return;
  }
  try {
    final detail = await r
        .read(readerItemDetailProvider(item.id).future)
        .timeout(const Duration(milliseconds: 500));
    if (!ctx.mounted) {
      return;
    }
    final chapterId = detail.progress?.chapterId;
    if (chapterId == null || chapterId.isEmpty) {
      desktopPush(ctx, DesktopRoutes.bookDetail(item.id));
      return;
    }
    desktopPush(
      ctx,
      '/reader/items/$encodedId/chapters/${Uri.encodeComponent(chapterId)}',
    );
  } on Exception {
    if (ctx.mounted) {
      desktopPush(ctx, DesktopRoutes.bookDetail(item.id));
    }
  }
}

void _showBookQuickLook(WidgetRef ref, AppLocalizations l10n, ReaderItem item) {
  final progress = normalizeReaderProgressPercent(item.progressPercent);
  final hasCover = item.coverUrl != null && item.coverUrl!.trim().isNotEmpty;
  final paper = hasCover ? null : DesktopPalette.bookToneFor(item.id);
  final readingLabel =
      progress > 0 && progress < 90
          ? l10n.desktopReaderContinueAction
          : l10n.desktopStartReading;
  final facts = <MapEntry<String, String>>[
    if ((item.authorName ?? '').trim().isNotEmpty)
      MapEntry(l10n.desktopBookAuthor, item.authorName!.trim()),
    MapEntry(l10n.desktopBookFormat, item.itemType),
    MapEntry(l10n.desktopBookProgress, '${progress.round()}%'),
  ];
  ref
      .read(desktopShellProvider.notifier)
      .showDetail(
        DesktopDetailData(
          id: 'book:${item.id}',
          kind: 'book',
          title: item.title,
          subtitle: item.authorName ?? item.itemType,
          imageUrl: hasCover ? item.coverUrl : null,
          paperCover: paper,
          squareArt: true,
          about: item.description,
          progress: progress > 0 ? progress / 100 : null,
          chips: (item.genres ?? const <String>[]).take(6).toList(),
          chipsLabel: l10n.desktopBookTags,
          factsLabel: l10n.desktopBookDetails,
          facts: facts,
          primary: DesktopDetailAction(
            label: readingLabel,
            icon: DesktopIcons.book,
            onPressed:
                (ctx, r) => unawaited(_openBookReadingFromDock(ctx, r, item)),
          ),
          secondary: DesktopDetailAction(
            label: l10n.desktopReaderBookPage,
            icon: DesktopIcons.info,
            onPressed:
                (ctx, r) => desktopPush(ctx, DesktopRoutes.bookDetail(item.id)),
          ),
        ),
      );
}

Future<void> _markBookFinished(
  BuildContext context,
  WidgetRef ref,
  ReaderItem item,
) async {
  final l10n = AppLocalizations.of(context);
  try {
    await setReaderItemReadingStatus(
      ref,
      item: item,
      readingStatus: ReaderReadingStatus.completed,
    );
    if (!context.mounted) return;
    showDesktopToast(
      context,
      l10n.desktopFilterFinished,
      kind: DesktopToastKind.success,
      icon: DesktopIcons.check,
    );
  } on Object catch (error) {
    if (!context.mounted) return;
    showDesktopToast(
      context,
      failureToast(l10n, l10n.readerDetailProgress, error),
      kind: DesktopToastKind.error,
      icon: DesktopIcons.info,
    );
  }
}

void _openBookContextMenu({
  required BuildContext context,
  required WidgetRef ref,
  required ReaderItem item,
  required Offset position,
  required VoidCallback onOpen,
  required VoidCallback onRead,
}) {
  final l10n = AppLocalizations.of(context);
  final progress = normalizeReaderProgressPercent(item.progressPercent);
  final readLabel =
      progress > 0 && progress < 90
          ? l10n.desktopReaderContinueAction
          : l10n.desktopStartReading;
  ref.read(desktopShellProvider.notifier).openMenu(position, [
    DesktopMenuItem(
      label: readLabel,
      icon: DesktopIcons.book,
      onPressed: onRead,
    ),
    DesktopMenuItem(
      label: '加入书单...',
      icon: DesktopIcons.bookmark,
      onPressed: () {
        unawaited(
          showReaderCollectionPickerDialog(
            context,
            ref,
            itemIds: <String>[item.id],
            initialCollectionIds: item.collectionIds.toSet(),
            singleItemToggleMode: true,
          ),
        );
      },
    ),
    DesktopMenuItem(
      label: '设置阅读状态...',
      icon: DesktopIcons.check,
      onPressed: () {
        unawaited(showReaderStatusPickerDialog(context, ref, item: item));
      },
    ),
    DesktopMenuItem(
      label: l10n.readerDetailEditMeta,
      icon: DesktopIcons.edit,
      onPressed: () {
        unawaited(
          showDesktopDrawer<bool>(
            context,
            width: 480,
            builder: (_) => DesktopBookMetadataDrawer(item: item),
          ),
        );
      },
    ),
    DesktopMenuItem(
      label: l10n.readerDetailComplete,
      icon: DesktopIcons.check,
      onPressed: () => unawaited(_markBookFinished(context, ref, item)),
    ),
    const DesktopMenuItem.separator(),
    DesktopMenuItem(
      label: l10n.desktopQuickLook,
      icon: DesktopIcons.panel,
      onPressed: () => _showBookQuickLook(ref, l10n, item),
    ),
    DesktopMenuItem(
      label: l10n.desktopReaderBookPage,
      icon: DesktopIcons.info,
      onPressed: onOpen,
    ),
  ]);
}

class _BookCard extends ConsumerWidget {
  const _BookCard({
    required this.item,
    required this.volumeCount,
    required this.onTap,
    required this.onRead,
    this.selectionMode = false,
    this.selected = false,
    this.onToggleSelect,
  });

  final ReaderItem item;
  final int volumeCount;
  final VoidCallback onTap;
  final VoidCallback onRead;
  final bool selectionMode;
  final bool selected;
  final VoidCallback? onToggleSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = DesktopSkin.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final progress = normalizeReaderProgressPercent(item.progressPercent);
    return DesktopHover(
      builder: (context, hovered) {
        return AnimatedContainer(
          key: ValueKey<String>('desktop-reader-book-card-${item.id}'),
          duration: MotionToken.reduced(
            context,
            const Duration(milliseconds: 220),
          ),
          curve: Curves.easeOutCubic,
          transformAlignment: Alignment.center,
          transform:
              Matrix4.identity()
                ..translateByDouble(0.0, hovered ? -14.0 : 0.0, 0, 1)
                ..rotateZ(hovered ? -1.2 * math.pi / 180.0 : 0.0)
                ..scaleByDouble(
                  hovered ? 1.022 : 1.0,
                  hovered ? 1.022 : 1.0,
                  1.0,
                  1.0,
                ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                button: true,
                label: item.title,
                child: GestureDetector(
                  onTap:
                      selectionMode && onToggleSelect != null
                          ? onToggleSelect
                          : onTap,
                  onSecondaryTapDown:
                      (details) => _openBookContextMenu(
                        context: context,
                        ref: ref,
                        item: item,
                        position: details.globalPosition,
                        onOpen: onTap,
                        onRead: onRead,
                      ),
                  child: AspectRatio(
                    aspectRatio: 168 / 240,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _BookCover(item: item, hoveredOverride: hovered),
                        if (selectionMode ||
                            selected ||
                            (hovered && onToggleSelect != null))
                          Positioned(
                            top: 8,
                            right: 8,
                            child: GestureDetector(
                              onTap: onToggleSelect,
                              behavior: HitTestBehavior.opaque,
                              child: AnimatedContainer(
                                duration: DesktopMotion.of(
                                  context,
                                  DesktopMotion.fast,
                                ),
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color:
                                      selected
                                          ? skin.accent
                                          : Colors.black.withValues(
                                            alpha: 0.56,
                                          ),
                                  border: Border.all(
                                    color:
                                        selected
                                            ? skin.accent
                                            : Colors.white.withValues(
                                              alpha: 0.85,
                                            ),
                                    width: 1.5,
                                  ),
                                ),
                                child:
                                    selected
                                        ? Icon(
                                          DesktopIcons.check,
                                          size: 14,
                                          color: skin.accentInk,
                                        )
                                        : null,
                              ),
                            ),
                          ),
                        if (volumeCount > 1)
                          Positioned(
                            left: 8,
                            bottom: 8,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.72),
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                child: Text(
                                  AppLocalizations.of(
                                    context,
                                  ).readerSeriesVolumeCount(volumeCount),
                                  style: DesktopType.caption(Colors.white),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DesktopType.rowTitle(
                  tone.text,
                ).copyWith(shadows: tone.textShadows),
              ),
              const SizedBox(height: 2),
              Text(
                item.authorName ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DesktopType.caption(
                  tone.text3,
                ).copyWith(shadows: tone.textShadows),
              ),
              if (progress > 0) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: SizedBox(
                    height: 3,
                    child: LinearProgressIndicator(
                      value: progress / 100,
                      backgroundColor: skin.raise3,
                      valueColor: AlwaysStoppedAnimation<Color>(skin.accent),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// 总览页「书库」横向轨上限：保留约 3–4 屏横滑体验，超出后在轨尾衔接「查看全部」卡片。
const int _kReaderOverviewLibraryRailLimit = 30;

class _ShelfSection extends StatelessWidget {
  const _ShelfSection({
    required this.title,
    required this.items,
    required this.onOpen,
    required this.onRead,
    required this.onSeeAll,
    this.showAction = true,
    this.emptyMessage,
    this.foldSeries = false,
    this.horizontal = false,
    this.maxGroups,
    this.totalCount,
    this.hasMore = false,
    this.loadingMore = false,
    this.onLoadMore,
    this.railKey,
    this.seeAllCardKey,
  });

  final String title;
  final List<ReaderItem> items;
  final ValueChanged<ReaderItem> onOpen;
  final ValueChanged<ReaderItem> onRead;
  final VoidCallback onSeeAll;
  final bool showAction;
  final String? emptyMessage;
  final bool foldSeries;
  final bool horizontal;
  final int? maxGroups;
  final int? totalCount;
  final bool hasMore;
  final bool loadingMore;
  final VoidCallback? onLoadMore;
  final Key? railKey;
  final Key? seeAllCardKey;

  @override
  Widget build(BuildContext context) {
    return DesktopSection(
      title: title,
      actionLabel:
          showAction ? AppLocalizations.of(context).desktopSeeAll : null,
      onAction: showAction ? onSeeAll : null,
      child:
          items.isEmpty
              ? DesktopEmpty(
                small: true,
                icon: DesktopIcons.book,
                message:
                    emptyMessage ??
                    AppLocalizations.of(context).desktopReaderEmpty,
              )
              : _Shelf(
                items: items,
                onOpen: onOpen,
                onRead: onRead,
                onSeeAll: onSeeAll,
                foldSeries: foldSeries,
                horizontal: horizontal,
                maxGroups: maxGroups,
                totalCount: totalCount,
                hasMore: hasMore,
                loadingMore: loadingMore,
                onLoadMore: onLoadMore,
                railKey: railKey,
                seeAllCardKey: seeAllCardKey,
              ),
    );
  }
}

class _Shelf extends StatelessWidget {
  const _Shelf({
    required this.items,
    required this.onOpen,
    required this.onRead,
    this.onSeeAll,
    this.foldSeries = false,
    this.horizontal = false,
    this.maxGroups,
    this.totalCount,
    this.hasMore = false,
    this.loadingMore = false,
    this.onLoadMore,
    this.railKey,
    this.seeAllCardKey,
  });

  final List<ReaderItem> items;
  final ValueChanged<ReaderItem> onOpen;
  final ValueChanged<ReaderItem> onRead;
  final VoidCallback? onSeeAll;
  final bool foldSeries;
  final bool horizontal;
  final int? maxGroups;
  final int? totalCount;
  final bool hasMore;
  final bool loadingMore;
  final VoidCallback? onLoadMore;
  final Key? railKey;
  final Key? seeAllCardKey;

  @override
  Widget build(BuildContext context) {
    final groups =
        foldSeries
            ? groupReaderSeries(items)
            : [
              for (final item in items)
                ReaderSeriesGroup(item: item, volumes: <ReaderItem>[item]),
            ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final target = (MediaQuery.sizeOf(context).width * 0.12).clamp(
          150.0,
          190.0,
        );
        if (horizontal) {
          return _HorizontalBookRail(
            railKey: railKey,
            seeAllCardKey: seeAllCardKey,
            groups: groups,
            rawItemCount: items.length,
            itemWidth: target,
            maxGroups: maxGroups,
            totalCount: totalCount,
            hasMore: hasMore,
            loadingMore: loadingMore,
            onLoadMore: onLoadMore,
            onSeeAll: onSeeAll,
            onOpen: onOpen,
            onRead: onRead,
          );
        }
        final columns = ((constraints.maxWidth + 26) / (target + 26))
            .floor()
            .clamp(2, 8);
        final width = (constraints.maxWidth - (columns - 1) * 26) / columns;
        return Wrap(
          spacing: 26,
          runSpacing: 30,
          children: [
            for (var i = 0; i < groups.length; i++)
              SizedBox(
                width: width,
                child: DesktopStagger(
                  index: i,
                  child: _BookCard(
                    item: groups[i].item,
                    volumeCount: groups[i].volumes.length,
                    onTap: () => onOpen(groups[i].item),
                    onRead: () => onRead(groups[i].item),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// 书架/书库横向虚拟化书轨：支持无限续载或软上限截断 + 轨尾「查看全部」引导卡。
class _HorizontalBookRail extends StatefulWidget {
  const _HorizontalBookRail({
    required this.groups,
    required this.rawItemCount,
    required this.itemWidth,
    required this.hasMore,
    required this.loadingMore,
    required this.onLoadMore,
    required this.onOpen,
    required this.onRead,
    this.maxGroups,
    this.totalCount,
    this.onSeeAll,
    this.railKey,
    this.seeAllCardKey,
  });

  final Key? railKey;
  final Key? seeAllCardKey;
  final List<ReaderSeriesGroup> groups;
  final int rawItemCount;
  final double itemWidth;
  final int? maxGroups;
  final int? totalCount;
  final bool hasMore;
  final bool loadingMore;
  final VoidCallback? onLoadMore;
  final VoidCallback? onSeeAll;
  final ValueChanged<ReaderItem> onOpen;
  final ValueChanged<ReaderItem> onRead;

  bool get reachedLimit => maxGroups != null && groups.length >= maxGroups!;

  bool get canLoadMore => !reachedLimit && hasMore;

  bool get showSeeAllCard =>
      reachedLimit &&
      (groups.length > maxGroups! || hasMore) &&
      onSeeAll != null;

  @override
  State<_HorizontalBookRail> createState() => _HorizontalBookRailState();
}

class _HorizontalBookRailState extends State<_HorizontalBookRail> {
  final ScrollController _controller = ScrollController();
  int _lastPrefetchedRawCount = -1;

  @override
  void initState() {
    super.initState();
    _scheduleViewportFill();
  }

  @override
  void didUpdateWidget(covariant _HorizontalBookRail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rawItemCount != widget.rawItemCount ||
        oldWidget.hasMore != widget.hasMore ||
        oldWidget.maxGroups != widget.maxGroups ||
        (oldWidget.loadingMore && !widget.loadingMore)) {
      _scheduleViewportFill();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// 系列折叠可能把一整页压缩到不足视口宽度，此时无滚动条可拖，首帧补拉一页避免断流。
  void _scheduleViewportFill() {
    if (!widget.canLoadMore ||
        widget.loadingMore ||
        widget.onLoadMore == null ||
        widget.groups.isEmpty ||
        _lastPrefetchedRawCount == widget.rawItemCount) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !widget.canLoadMore ||
          widget.loadingMore ||
          widget.onLoadMore == null ||
          !_controller.hasClients ||
          _lastPrefetchedRawCount == widget.rawItemCount) {
        return;
      }
      final position = _controller.position;
      if (position.hasContentDimensions && position.maxScrollExtent <= 1) {
        _lastPrefetchedRawCount = widget.rawItemCount;
        widget.onLoadMore!.call();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final visibleGroups =
        widget.maxGroups != null && widget.groups.length > widget.maxGroups!
            ? widget.groups.take(widget.maxGroups!).toList(growable: false)
            : widget.groups;
    final showSpinner = widget.loadingMore && !widget.reachedLimit;
    final showSeeAll = widget.showSeeAllCard;
    final trailingCount = (showSpinner || showSeeAll) ? 1 : 0;
    final textScale = MediaQuery.textScalerOf(
      context,
    ).scale(1.0).clamp(1.0, 1.5);
    final coverHeight = widget.itemWidth * (240.0 / 168.0);
    // 顶部 16px 留给悬停上浮，底部留足书名/作者/进度条高度，避免横向 ListView 裁切。
    final railHeight = coverHeight + (72.0 * textScale).ceilToDouble() + 24.0;
    return DesktopHorizontalDragScope(
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification.metrics.axis == Axis.horizontal &&
              notification is ScrollUpdateNotification &&
              notification.metrics.extentAfter < 360 &&
              widget.canLoadMore &&
              !widget.loadingMore &&
              widget.onLoadMore != null) {
            widget.onLoadMore!.call();
          }
          return false;
        },
        child: SizedBox(
          height: railHeight,
          child: ListView.separated(
            key: widget.railKey,
            controller: _controller,
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            scrollCacheExtent: const ScrollCacheExtent.pixels(600),
            padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
            itemCount: visibleGroups.length + trailingCount,
            separatorBuilder: (_, _) => const SizedBox(width: 26),
            itemBuilder: (context, i) {
              if (i >= visibleGroups.length) {
                if (showSeeAll) {
                  return SizedBox(
                    width: widget.itemWidth,
                    child: _SeeAllBookRailCard(
                      key: widget.seeAllCardKey,
                      totalCount: widget.totalCount,
                      onTap: widget.onSeeAll!,
                    ),
                  );
                }
                return const SizedBox(
                  width: 64,
                  child: Center(child: DesktopSpinner(size: 20)),
                );
              }
              final group = visibleGroups[i];
              return SizedBox(
                width: widget.itemWidth,
                child: RepaintBoundary(
                  child: _BookCard(
                    item: group.item,
                    volumeCount: group.volumes.length,
                    onTap: () => widget.onOpen(group.item),
                    onRead: () => widget.onRead(group.item),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// 书库横向轨到达上限后的轨尾衔接卡片：保持与书籍封面同比例与基线对齐，引导进入完整书库。
class _SeeAllBookRailCard extends StatelessWidget {
  const _SeeAllBookRailCard({required this.onTap, this.totalCount, super.key});

  final int? totalCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    final radius = BorderRadius.circular(DesktopMetrics.radius);
    return DesktopHover(
      builder: (context, hovered) {
        return AnimatedContainer(
          duration: MotionToken.reduced(
            context,
            const Duration(milliseconds: 220),
          ),
          curve: Curves.easeOutCubic,
          transformAlignment: Alignment.center,
          transform: Matrix4.translationValues(0.0, hovered ? -8.0 : 0.0, 0.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                button: true,
                label: l10n.desktopSeeAll,
                child: GestureDetector(
                  onTap: onTap,
                  behavior: HitTestBehavior.opaque,
                  child: AspectRatio(
                    aspectRatio: 168 / 240,
                    child: DecoratedBox(
                      decoration: skin.cardDecorationFor(
                        solid: solidSurface,
                        backdropActive: backdropActive,
                        borderRadius: radius,
                      ),
                      child: DesktopSurfaceContext(
                        onCardSurface: true,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: skin.accent.withValues(
                                    alpha: hovered ? 0.24 : 0.14,
                                  ),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: skin.accent.withValues(alpha: 0.32),
                                  ),
                                ),
                                child: Center(
                                  child: Icon(
                                    DesktopIcons.chevron,
                                    size: 20,
                                    color: skin.accent,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                l10n.desktopSeeAll,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: DesktopType.rowTitle(skin.text),
                              ),
                              if (totalCount != null && totalCount! > 0) ...[
                                const SizedBox(height: 4),
                                Text(
                                  l10n.desktopReaderTitleCount(totalCount!),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: DesktopType.caption(skin.text3),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                l10n.readerNavLibrary,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DesktopType.rowTitle(
                  tone.text,
                ).copyWith(shadows: tone.textShadows),
              ),
              const SizedBox(height: 2),
              Text(
                l10n.readerGoToLibrary,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DesktopType.caption(
                  tone.text3,
                ).copyWith(shadows: tone.textShadows),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _BookCover extends StatelessWidget {
  const _BookCover({
    required this.item,
    this.large = false,
    this.hoveredOverride,
  });

  final ReaderItem item;
  final bool large;
  final bool? hoveredOverride;

  @override
  Widget build(BuildContext context) {
    return DesktopReaderBookCover(
      itemId: item.id,
      title: item.title,
      author: item.authorName ?? '',
      coverUrl: item.coverUrl,
      isComic: item.isDisplayedAsComic,
      readerType: item.readerType,
      volumeNumber: item.volumeNumber,
      large: large,
      hoveredOverride: hoveredOverride,
    );
  }
}

/// 继续阅读大卡（样例 `.continue`）：135° 强调色渐变 + 右上暖色柔光球 +
/// 3D 倾斜纸面封面 + 章节眉标 + 衬线书名 + 引文 + 进度条。
class _ContinueCard extends StatelessWidget {
  const _ContinueCard({
    required this.item,
    required this.availableWidth,
    required this.onContinue,
    required this.onOpen,
  });

  final ReaderItem item;
  final double availableWidth;
  final ValueChanged<ReaderItem> onContinue;
  final ValueChanged<ReaderItem> onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    final useGlass = !solidSurface && backdropActive;
    final progress = normalizeReaderProgressPercent(item.progressPercent);
    final radius = BorderRadius.circular(DesktopMetrics.radiusHero);
    final startTone = Color.lerp(skin.panelSolid, skin.accent, 0.14)!;
    final card = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: useGlass ? null : skin.shadow,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Container(
          decoration:
              useGlass
                  ? skin.cardDecorationFor(
                    solid: false,
                    backdropActive: true,
                    borderRadius: radius,
                  )
                  : BoxDecoration(
                    // 对齐样例 desktop.css:401 `.continue`：135° 强调色混入 panel-solid 到 panel。
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [startTone, skin.panel],
                    ),
                    borderRadius: radius,
                    border: Border.all(color: skin.line2),
                  ),
          child: DesktopSurfaceContext(
            onCardSurface: true,
            child: Stack(
              children: [
                // 样例 desktop.css:402 `.continue::before` 右上暖色柔光球。
                Positioned(
                  right: -60,
                  top: -60,
                  width: 300,
                  height: 300,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            skin.warm.withValues(alpha: 0.25),
                            skin.warm.withValues(alpha: 0.0),
                          ],
                          stops: const [0.0, 0.65],
                        ),
                      ),
                    ),
                  ),
                ),
                Center(
                  child: Builder(
                    builder: (context) {
                      final maxW = availableWidth;
                      final compact = maxW < 520;
                      final medium = !compact && maxW < 680;
                      final padH = compact ? 24.0 : (medium ? 30.0 : 44.0);
                      final padV = compact ? 24.0 : (medium ? 26.0 : 36.0);
                      final coverBoxWidth = medium ? 168.0 : 220.0;
                      final coverW = compact ? 150.0 : (medium ? 152.0 : 200.0);
                      final coverH = coverW * 1.5;
                      final gap = medium ? 26.0 : 44.0;
                      return Padding(
                        padding: EdgeInsets.fromLTRB(padH, padV, padH, padV),
                        child: DesktopHover(
                          builder: (context, hovered) {
                            final book = SizedBox(
                              width: coverW,
                              height: coverH,
                              child: DesktopBookTilt(
                                restY: -18,
                                restX: 3,
                                hoverY: -6,
                                hoverX: 0,
                                hoverLift: -6,
                                hoveredOverride: hovered,
                                child: _BookCover(
                                  item: item,
                                  large: true,
                                  hoveredOverride: hovered,
                                ),
                              ),
                            );
                            final copy = Column(
                              crossAxisAlignment:
                                  compact
                                      ? CrossAxisAlignment.center
                                      : CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  (item.currentChapterTitle == null
                                          ? l10n.desktopReaderContinue
                                          : '${l10n.desktopReaderContinue} · ${item.currentChapterTitle}')
                                      .toUpperCase(),
                                  textAlign:
                                      compact
                                          ? TextAlign.center
                                          : TextAlign.start,
                                  style: DesktopType.eyebrow(
                                    skin.isDark ? skin.text3 : skin.text2,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  item.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign:
                                      compact
                                          ? TextAlign.center
                                          : TextAlign.start,
                                  style: DesktopType.displayXl(
                                    skin.text,
                                    MediaQuery.sizeOf(context).width,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  item.authorName ?? '',
                                  textAlign:
                                      compact
                                          ? TextAlign.center
                                          : TextAlign.start,
                                  style: DesktopType.body(skin.text2),
                                ),
                                if ((item.description ?? '').isNotEmpty) ...[
                                  const SizedBox(height: 20),
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 520,
                                    ),
                                    child: Text(
                                      item.description!,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign:
                                          compact
                                              ? TextAlign.center
                                              : TextAlign.start,
                                      style: DesktopType.quote(skin.text),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 18),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Container(
                                        height: 6,
                                        decoration: BoxDecoration(
                                          color: skin.raise3,
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        alignment: Alignment.centerLeft,
                                        child: FractionallySizedBox(
                                          widthFactor: (progress / 100).clamp(
                                            0.0,
                                            1.0,
                                          ),
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: skin.accent,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Text(
                                      '${progress.round()}%',
                                      style: DesktopType.numeric(skin.text3),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 22),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 10,
                                  alignment:
                                      compact
                                          ? WrapAlignment.center
                                          : WrapAlignment.start,
                                  children: [
                                    DesktopButton(
                                      key: const ValueKey<String>(
                                        'desktop-reader-continue',
                                      ),
                                      label: l10n.desktopReaderContinueAction,
                                      icon: DesktopIcons.book,
                                      variant: DesktopButtonVariant.primary,
                                      large: true,
                                      onPressed: () => onContinue(item),
                                    ),
                                    DesktopButton(
                                      key: const ValueKey<String>(
                                        'desktop-reader-book-page',
                                      ),
                                      label: l10n.desktopReaderBookPage,
                                      icon: DesktopIcons.info,
                                      variant: DesktopButtonVariant.soft,
                                      large: true,
                                      onPressed: () => onOpen(item),
                                    ),
                                  ],
                                ),
                              ],
                            );
                            if (compact) {
                              return Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  book,
                                  const SizedBox(height: 22),
                                  copy,
                                ],
                              );
                            }
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                SizedBox(
                                  width: coverBoxWidth,
                                  child: Center(child: book),
                                ),
                                SizedBox(width: gap),
                                Expanded(child: copy),
                              ],
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return useGlass
        ? DesktopGlassSurface(
          borderRadius: radius,
          blur: 24,
          saturation: skin.isDark ? 1.24 : 1.3,
          child: card,
        )
        : card;
  }
}
