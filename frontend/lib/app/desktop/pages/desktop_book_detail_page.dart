import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:omninest/app/desktop/desktop_ambient_hints.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/pages/desktop_reader_progress.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_glass.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/desktop/widgets/desktop_skeleton.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/reader/application/reader_controller.dart'
    show readerApiProvider;
import 'package:omninest/features/reader/application/reader_favorite_provider.dart';
import 'package:omninest/features/reader/reader_dashboard.dart';

import 'desktop_book_detail_sections.dart';
import 'desktop_book_related_rail.dart';

/// 桌面书籍详情（样例 `BookDetail`）：26 圆角英雄区 + 五格统计条 +
/// 概览/章节两页。章节列表来自客户端解析，阅读进度按服务端 progress 标记。
class DesktopBookDetailPage extends ConsumerStatefulWidget {
  const DesktopBookDetailPage({required this.itemId, super.key});

  final String itemId;

  @override
  ConsumerState<DesktopBookDetailPage> createState() =>
      _DesktopBookDetailPageState();
}

class _DesktopBookDetailPageState extends ConsumerState<DesktopBookDetailPage> {
  String? _lastSyncedAmbientKey;

  @override
  void didUpdateWidget(covariant DesktopBookDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemId != widget.itemId) {
      _lastSyncedAmbientKey = null;
    }
  }

  void _syncAmbientBook(ReaderItem item) {
    final coverUrl = item.coverUrl?.trim();
    final effectiveCover =
        (coverUrl != null && coverUrl.isNotEmpty) ? coverUrl : null;
    final key = '${item.id}|${effectiveCover ?? ''}';
    if (_lastSyncedAmbientKey == key) {
      return;
    }
    _lastSyncedAmbientKey = key;
    final fallbackTone = DesktopPalette.bookToneFor(item.id).tone;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(desktopAmbientHintProvider.notifier)
          .rememberReaderBook(effectiveCover, fallbackTone);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final itemId = widget.itemId;
    final detail = ref.watch(readerItemDetailProvider(itemId));
    // 章节清单走 parsedBookProvider（GET /text/manifest），与移动端书详同源。
    // detail.chapters 只在后端将来补字段或测试桩注入时才非空。
    final bookAsync = ref.watch(parsedBookProvider(itemId));
    final stats = ref.watch(readerStatsProvider).asData?.value;

    return detail.when(
      loading:
          () => SingleChildScrollView(
            child: DesktopPage(
              topPadding: DesktopMetrics.pageTopPaddingCompact,
              staggerChildren: false,
              children: const [
                SizedBox(height: 6),
                DesktopSkeletonBox(
                  height: 310,
                  radius: DesktopMetrics.radiusHero,
                  index: 0,
                ),
                SizedBox(height: 22),
                DesktopSkeletonBox(height: 82, radius: 16, index: 1),
                SizedBox(height: 22),
                DesktopSkeletonBox(
                  width: 260,
                  height: 38,
                  radius: 10,
                  index: 2,
                ),
                SizedBox(height: 20),
                DesktopSkeletonRows(count: 5, avatar: false),
              ],
            ),
          ),
      error:
          (error, _) => Center(
            child: Text(
              failureToast(l10n, l10n.readerChapterLoadFailed, error),
              style: DesktopType.body(skin.text3),
            ),
          ),
      data: (value) {
        final item = value.item;
        _syncAmbientBook(item);
        final progress = value.progress;
        final percent = normalizeReaderProgressPercent(
          progress?.progressPercent ?? item.progressPercent,
        );
        final parsed = bookAsync.asData?.value.chapters;
        final chapters =
            value.chapters.isNotEmpty
                ? value.chapters
                : <ReaderChapter>[
                  if (parsed != null)
                    for (var i = 0; i < parsed.length; i++)
                      ReaderChapter.fromParsed(i, parsed[i]),
                ];
        final chaptersLoading = chapters.isEmpty && bookAsync.isLoading;
        final chaptersError = chapters.isEmpty && bookAsync.hasError;
        final currentIndex = chapters.indexWhere(
          (chapter) => chapter.id == progress?.chapterId,
        );
        final hasProgress = percent > 0;
        final formatLabel =
            item.isComic
                ? '${item.readerType == 'MANGA' ? 'MANGA' : 'COMIC'} · ${item.itemType}'
                : item.itemType;
        final progressLabel =
            chapters.isEmpty
                ? l10n.readerProgressPercent(percent.round())
                : l10n.readerChapterPosition(
                  (currentIndex < 0 ? 0 : currentIndex) + 1,
                  chapters.length,
                );
        final canOpenReader =
            item.isComic ||
            item.itemType.toUpperCase() == 'PDF' ||
            chapters.isNotEmpty;
        final bookTone = DesktopPalette.bookToneFor(item.id).tone;
        final solidSurface = LowPerfScope.isSolidSurface(context);
        final backdropActive = DesktopShellScope.isBackdropActive(context);
        final useGlassHero = backdropActive && !solidSurface;
        final tone =
            Color.lerp(skin.panelSolid, bookTone, skin.isDark ? 0.24 : 0.30)!;
        final heroRadius = BorderRadius.circular(DesktopMetrics.radiusHero);
        final heroContent = Container(
          clipBehavior: Clip.antiAlias,
          // 样例 `.bp-hero { padding: 36px 44px; gap: 40px }`，壁纸 Glass 态走书色调半透磨砂（legible.css:119-152）。
          padding: const EdgeInsets.symmetric(horizontal: 44, vertical: 36),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors:
                  useGlassHero
                      ? (skin.isDark
                          ? [
                            Color.lerp(
                              DesktopPalette.panelSolidDark,
                              bookTone,
                              0.32,
                            )!.withValues(alpha: 0.62),
                            DesktopPalette.panelSolidDark.withValues(
                              alpha: 0.54,
                            ),
                          ]
                          : [
                            Color.lerp(
                              Colors.white,
                              bookTone,
                              0.22,
                            )!.withValues(alpha: 0.78),
                            Colors.white.withValues(alpha: 0.68),
                          ])
                      : [tone, skin.panelSolid],
            ),
            borderRadius: heroRadius,
            boxShadow: useGlassHero ? null : skin.shadow,
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: heroRadius,
            border: Border.all(
              color:
                  useGlassHero
                      ? (skin.isDark
                          ? Colors.white.withValues(alpha: 0.14)
                          : Colors.white.withValues(alpha: 0.52))
                      : skin.line2,
            ),
          ),
          child: DesktopSurfaceContext(
            onCardSurface: true,
            child: LayoutBuilder(
              builder: (context, heroConstraints) {
                final stacked = heroConstraints.maxWidth < 860;
                return Flex(
                  direction: stacked ? Axis.vertical : Axis.horizontal,
                  crossAxisAlignment:
                      stacked
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.center,
                  children: [
                    // 样例 `.bp-cover`：200×300，静止 -14deg，hover 收到 -4deg。
                    DesktopBookTilt(child: _BookCover(item: item, large: true)),
                    SizedBox(width: stacked ? 0 : 40, height: stacked ? 24 : 0),
                    Flexible(
                      fit: FlexFit.loose,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              DesktopChip(formatLabel, solid: true),
                              if (item.rating != null)
                                DesktopChip(
                                  '★ ${item.rating!.toStringAsFixed(1)}',
                                ),
                              if (percent >= 90)
                                DesktopChip(l10n.readerStatusCompleted),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            item.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: DesktopType.displayXl(
                              skin.text,
                              MediaQuery.sizeOf(context).width,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.authorName ?? '',
                            style: DesktopType.medium(skin.text2),
                          ),
                          const SizedBox(height: 18),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 420),
                            child: _ProgressBar(value: percent / 100),
                          ),
                          const SizedBox(height: 6),
                          _HeroDurationLine(
                            progressLabel: progressLabel,
                            percent: percent,
                            chaptersCount: chapters.length,
                            isComic: item.isComic,
                            totalMinutesThisWeek: stats?.totalMinutesThisWeek,
                          ),
                          const SizedBox(height: 22),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              DesktopButton(
                                label:
                                    hasProgress
                                        ? l10n.readerContinueReading
                                        : l10n.readerStartReading,
                                icon: DesktopIcons.book,
                                variant: DesktopButtonVariant.primary,
                                large: true,
                                onPressed:
                                    !canOpenReader
                                        ? null
                                        : () => _openReading(
                                          context,
                                          item,
                                          itemId,
                                          chapters,
                                          progress,
                                          resume: hasProgress,
                                        ),
                              ),
                              if (hasProgress)
                                DesktopButton(
                                  label: l10n.desktopMoviesFromStart,
                                  icon: DesktopIcons.retry,
                                  variant: DesktopButtonVariant.soft,
                                  large: true,
                                  onPressed:
                                      !canOpenReader
                                          ? null
                                          : () => _openReading(
                                            context,
                                            item,
                                            itemId,
                                            chapters,
                                            null,
                                            resume: false,
                                          ),
                                ),
                              _DesktopBookShelfButton(item: item),
                              _DesktopBookReadToggleButton(
                                item: item,
                                isCompleted: percent >= 90,
                                chapters: chapters,
                              ),
                              if (item.fileNodeId != null &&
                                  item.fileNodeId!.isNotEmpty)
                                _DesktopBookFavoriteButton(item: item),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );

        final canvasTone = DesktopCanvasTextTone.of(context);
        return DesktopSliverPage(
          maxWidth: DesktopMetrics.bookDetailMaxWidthFor(
            MediaQuery.sizeOf(context).width,
          ),
          topPadding: DesktopMetrics.pageTopPaddingCompact,
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: DesktopLink(
                      label: l10n.desktopReaderLibrary,
                      icon: DesktopIcons.left,
                      color:
                          canvasTone.onDarkBackdrop ? canvasTone.accent : null,
                      shadows: canvasTone.textShadows,
                      trailing: false,
                      onPressed:
                          () => exitDetailRoute(
                            context,
                            fallbackRoute: '/reader',
                          ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (useGlassHero)
                    DesktopGlassSurface(
                      borderRadius: heroRadius,
                      blur: 24,
                      saturation: 1.45,
                      child: heroContent,
                    )
                  else
                    heroContent,
                  const SizedBox(height: 24),
                  _MetaStrip(
                    percent: percent,
                    chapters: chapters.length,
                    currentIndex: currentIndex,
                    item: item,
                  ),
                  const SizedBox(height: 22),
                ],
              ),
            ),
            DesktopBookDetailTabs(
              item: item,
              chapters: chapters,
              progress: progress,
              chaptersLoading: chaptersLoading,
              chaptersError: chaptersError,
              onRetryChapters: () => ref.invalidate(parsedBookProvider(itemId)),
              onOpenChapter:
                  (chapter) => _openReading(
                    context,
                    item,
                    itemId,
                    chapters,
                    progress,
                    resume: false,
                    chapter: chapter,
                  ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 28),
                child: DesktopBookRelatedRail(item: item),
              ),
            ),
          ],
        );
      },
    );
  }

  void _openReading(
    BuildContext context,
    ReaderItem item,
    String itemId,
    List<ReaderChapter> chapters,
    ReaderProgress? progress, {
    required bool resume,
    ReaderChapter? chapter,
  }) {
    final encodedId = Uri.encodeComponent(itemId);
    final suffix = resume ? '' : '?fromStart=1';
    if (item.isComic) {
      desktopPush(context, '/reader/comics/$encodedId/read$suffix');
      return;
    }
    if (item.itemType.toUpperCase() == 'PDF') {
      desktopPush(context, '/reader/pdfs/$encodedId/read$suffix');
      return;
    }
    _openChapter(
      context,
      itemId,
      chapters,
      progress,
      resume: resume,
      chapter: chapter,
    );
  }

  void _openChapter(
    BuildContext context,
    String itemId,
    List<ReaderChapter> chapters,
    ReaderProgress? progress, {
    required bool resume,
    ReaderChapter? chapter,
  }) {
    final current =
        chapter ??
        chapters
            .where((entry) => entry.id == progress?.chapterId)
            .firstOrNull ??
        chapters.first;
    final query = <String, String>{};
    if (resume && (progress?.charOffset ?? 0) > 0) {
      query['entry'] = 'offset';
      query['offset'] = '${progress!.charOffset}';
    } else if (!resume) {
      query['entry'] = 'chapter';
    }
    final suffix = query.isEmpty ? '' : '?${Uri(queryParameters: query).query}';
    desktopPush(
      context,
      '/reader/items/${Uri.encodeComponent(itemId)}/chapters/'
      '${Uri.encodeComponent(current.id)}$suffix',
    );
  }
}

class _BookCover extends StatelessWidget {
  const _BookCover({required this.item, this.large = false});

  final ReaderItem item;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: large ? 200 : 120,
      height: large ? 300 : 180,
      child: DesktopReaderBookCover(
        itemId: item.id,
        title: item.title,
        author: item.authorName ?? '',
        coverUrl: item.coverUrl,
        isComic: item.isDisplayedAsComic,
        readerType: item.readerType,
        volumeNumber: item.volumeNumber,
        large: large,
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        height: 6,
        child: Stack(
          children: [
            Positioned.fill(child: ColoredBox(color: skin.raise3)),
            Positioned.fill(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: value.clamp(0.0, 1.0),
                  child: ColoredBox(color: skin.accent),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetaStrip extends StatelessWidget {
  const _MetaStrip({
    required this.percent,
    required this.chapters,
    required this.currentIndex,
    required this.item,
  });

  final double percent;
  final int chapters;
  final int currentIndex;
  final ReaderItem item;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final progressMeta =
        chapters == 0
            ? l10n.readerProgressPercent(percent.round())
            : l10n.readerChapterPosition(
              (currentIndex < 0 ? 0 : currentIndex) + 1,
              chapters,
            );
    final cells = <(String, String, String)>[
      (l10n.desktopBookProgress, '${percent.round()}%', progressMeta),
      (l10n.desktopBookChapters, '$chapters', ''),
      (l10n.videoRating, item.rating?.toStringAsFixed(1) ?? '—', ''),
      (
        l10n.desktopBookAdded,
        item.createdAt == null ? '—' : _shortDate(item.createdAt!),
        '',
      ),
      (l10n.desktopBookFormat, item.itemType, item.contentKind),
    ];
    final radius = BorderRadius.circular(DesktopMetrics.radiusCard);
    final narrow = MediaQuery.sizeOf(context).width <= 1180;
    Widget buildCell(
      int i, {
      required bool leftBorder,
      required bool topBorder,
    }) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          border: Border(
            left: leftBorder ? BorderSide(color: skin.line) : BorderSide.none,
            top: topBorder ? BorderSide(color: skin.line) : BorderSide.none,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              cells[i].$1.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DesktopType.eyebrow(skin.text3),
            ),
            const SizedBox(height: 2),
            Text(
              cells[i].$2,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DesktopType.sectionTitle(skin.text),
            ),
            if (cells[i].$3.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                cells[i].$3,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DesktopType.caption(skin.text3),
              ),
            ],
          ],
        ),
      );
    }

    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    final stripCard = DesktopSurfaceContext(
      onCardSurface: true,
      child: Container(
        decoration: skin.cardDecorationFor(
          solid: solidSurface,
          backdropActive: backdropActive,
          borderRadius: radius,
        ),
        clipBehavior: Clip.antiAlias,
        child:
            narrow
                ? LayoutBuilder(
                  builder: (context, constraints) {
                    final cellWidth = constraints.maxWidth / 3;
                    return Wrap(
                      children: [
                        for (var i = 0; i < cells.length; i++)
                          SizedBox(
                            width: cellWidth,
                            child: buildCell(
                              i,
                              leftBorder: i % 3 != 0,
                              topBorder: i >= 3,
                            ),
                          ),
                      ],
                    );
                  },
                )
                : Row(
                  children: [
                    for (var i = 0; i < cells.length; i++)
                      Expanded(
                        child: buildCell(
                          i,
                          leftBorder: i > 0,
                          topBorder: false,
                        ),
                      ),
                  ],
                ),
      ),
    );
    if (backdropActive && !solidSurface) {
      return DesktopGlassSurface(borderRadius: radius, child: stripCard);
    }
    return stripCard;
  }
}

/// 详情英雄区的书架收藏动作：使用真实 `addedToBookshelf` 状态，避免把
/// 原型的局部收藏按钮做成只在当前窗口生效的假状态。
class _DesktopBookShelfButton extends ConsumerStatefulWidget {
  const _DesktopBookShelfButton({required this.item});

  final ReaderItem item;

  @override
  ConsumerState<_DesktopBookShelfButton> createState() =>
      _DesktopBookShelfButtonState();
}

class _DesktopBookShelfButtonState
    extends ConsumerState<_DesktopBookShelfButton> {
  bool _busy = false;

  Future<void> _toggle() async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    final l10n = AppLocalizations.of(context);
    try {
      final result = await ref
          .read(readerCenterControllerProvider.notifier)
          .setBookshelf(
            widget.item.id,
            onBookshelf: !widget.item.addedToBookshelf,
          );
      if (!mounted) {
        return;
      }
      ref.invalidate(readerItemDetailProvider(widget.item.id));
      showDesktopToast(
        context,
        result.addedToBookshelf
            ? l10n.readerAddedToBookshelf
            : l10n.readerRemovedFromBookshelf,
        kind: DesktopToastKind.success,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          errorReason(error, l10n),
          kind: DesktopToastKind.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final added = widget.item.addedToBookshelf;
    return DesktopButton.iconOnly(
      icon: added ? DesktopIcons.bookmarkFilled : DesktopIcons.bookmark,
      variant: DesktopButtonVariant.soft,
      large: true,
      active: added,
      foregroundOverride: added ? DesktopSkin.of(context).accent : null,
      onPressed: _busy ? null : _toggle,
      tooltip:
          added ? l10n.readerRemoveFromBookshelf : l10n.readerAddToBookshelf,
    );
  }
}

String _shortDate(DateTime value) {
  final local = value.toLocal();
  String two(int part) => part.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)}';
}

class _HeroDurationLine extends StatelessWidget {
  const _HeroDurationLine({
    required this.progressLabel,
    required this.percent,
    required this.chaptersCount,
    required this.isComic,
    required this.totalMinutesThisWeek,
  });

  final String progressLabel;
  final double percent;
  final int chaptersCount;
  final bool isComic;
  final int? totalMinutesThisWeek;

  String _formatMinutes(int minutes, AppLocalizations l10n) {
    if (minutes <= 0) {
      return l10n.desktopBookUnderOneMinute;
    }
    final hours = minutes ~/ 60;
    final rem = minutes % 60;
    if (hours == 0) {
      return l10n.desktopBookMinutesOnly(rem);
    }
    if (rem == 0) {
      return l10n.desktopBookHoursOnly(hours);
    }
    return l10n.desktopBookHoursMinutes(hours, rem);
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final estimatedTotalMinutes =
        chaptersCount > 0
            ? chaptersCount * (isComic ? 6 : 14)
            : (isComic ? 45 : 120);
    final remainingMinutes =
        (estimatedTotalMinutes * (1.0 - (percent / 100.0).clamp(0.0, 1.0)))
            .round();
    final remainingLabel =
        percent >= 99.5
            ? l10n.desktopBookFinished
            : l10n.desktopBookRemainingTime(
              _formatMinutes(remainingMinutes, l10n),
            );
    final cumulativeMinutes = totalMinutesThisWeek;
    final cumulativeLabel =
        cumulativeMinutes != null && cumulativeMinutes > 0
            ? l10n.desktopBookWeeklyTotal(
              _formatMinutes(cumulativeMinutes, l10n),
            )
            : null;
    final parts = <String>[
      progressLabel,
      remainingLabel,
      if (cumulativeLabel != null) cumulativeLabel,
    ];
    return Text(parts.join(' · '), style: DesktopType.caption(skin.text3));
  }
}

/// 详情英雄区已读/未读一键切换按钮。
class _DesktopBookReadToggleButton extends ConsumerStatefulWidget {
  const _DesktopBookReadToggleButton({
    required this.item,
    required this.isCompleted,
    required this.chapters,
  });

  final ReaderItem item;
  final bool isCompleted;
  final List<ReaderChapter> chapters;

  @override
  ConsumerState<_DesktopBookReadToggleButton> createState() =>
      _DesktopBookReadToggleButtonState();
}

class _DesktopBookReadToggleButtonState
    extends ConsumerState<_DesktopBookReadToggleButton> {
  bool _busy = false;

  Future<void> _toggleReadStatus() async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    final l10n = AppLocalizations.of(context);
    final markAsRead = !widget.isCompleted;
    try {
      await ref
          .read(readerApiProvider)
          .updateProgress(
            itemId: widget.item.id,
            progressPercent: markAsRead ? 1.0 : 0.0,
            chapterId:
                widget.chapters.isEmpty
                    ? null
                    : (markAsRead
                        ? widget.chapters.last.id
                        : widget.chapters.first.id),
            clientUpdatedAt: DateTime.now().toUtc(),
          );
      if (!mounted) {
        return;
      }
      ref.invalidate(readerItemDetailProvider(widget.item.id));
      ref.invalidate(readerCenterControllerProvider);
      showDesktopToast(
        context,
        markAsRead ? l10n.desktopBookMarkedRead : l10n.desktopBookMarkedUnread,
        kind: DesktopToastKind.success,
        icon: DesktopIcons.check,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          errorReason(error, l10n),
          kind: DesktopToastKind.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final completed = widget.isCompleted;
    return DesktopButton(
      label: completed ? l10n.desktopBookMarkUnread : l10n.desktopBookMarkRead,
      icon: completed ? DesktopIcons.undo : DesktopIcons.check,
      variant: DesktopButtonVariant.soft,
      large: true,
      busy: _busy,
      onPressed: _busy ? null : _toggleReadStatus,
    );
  }
}

class _DesktopBookFavoriteButton extends ConsumerStatefulWidget {
  const _DesktopBookFavoriteButton({required this.item});

  final ReaderItem item;

  @override
  ConsumerState<_DesktopBookFavoriteButton> createState() =>
      _DesktopBookFavoriteButtonState();
}

class _DesktopBookFavoriteButtonState
    extends ConsumerState<_DesktopBookFavoriteButton> {
  bool _busy = false;

  Future<void> _toggle(bool current) async {
    final fileNodeId = widget.item.fileNodeId;
    if (_busy || fileNodeId == null || fileNodeId.isEmpty) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await setReaderItemFavorited(
        ref,
        itemId: widget.item.id,
        fileNodeId: fileNodeId,
        favorited: !current,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          errorReason(error, l10n),
          kind: DesktopToastKind.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final favorited =
        ref.watch(readerItemFavoriteProvider(widget.item.id)).asData?.value ??
        false;
    return DesktopIconButton(
      icon: favorited ? DesktopIcons.heartFilled : DesktopIcons.heart,
      size: 40,
      iconSize: 18,
      color: favorited ? skin.liked : skin.text2,
      tooltip: l10n.filesFavorites,
      onPressed: _busy ? null : () => unawaited(_toggle(favorited)),
    );
  }
}
