import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/pages/desktop_reader_progress.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/desktop/widgets/desktop_detail_kit.dart';
import 'package:omninest/app/desktop/widgets/desktop_error_view.dart';
import 'package:omninest/app/desktop/widgets/desktop_skeleton.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_collection_dialogs.dart';
import 'package:omninest/features/reader/reader_dashboard.dart';

/// 桌面端统一系列详情页（支持多卷图书与漫画系列聚合视图、一键续读下一卷与批量操作）。
class DesktopReaderSeriesPage extends ConsumerStatefulWidget {
  const DesktopReaderSeriesPage({required this.seriesKey, super.key});

  final String seriesKey;

  @override
  ConsumerState<DesktopReaderSeriesPage> createState() =>
      _DesktopReaderSeriesPageState();
}

class _DesktopReaderSeriesPageState
    extends ConsumerState<DesktopReaderSeriesPage> {
  bool _gridMode = true;
  bool _batchBusy = false;

  Future<void> _addAllToCollection(ReaderSeriesDetail detail) async {
    final ids = detail.volumes.map((e) => e.id).toList(growable: false);
    if (ids.isEmpty) return;
    final changed = await showReaderCollectionPickerDialog(
      context,
      ref,
      itemIds: ids,
    );
    if (!mounted || !changed) return;
    showDesktopToast(
      context,
      '已将系列 ${ids.length} 卷加入书单',
      kind: DesktopToastKind.success,
      icon: DesktopIcons.check,
    );
  }

  Future<void> _markAllCompleted(ReaderSeriesDetail detail) async {
    if (_batchBusy || detail.volumes.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _batchBusy = true);
    try {
      final result = await ref
          .read(readerOrganizationActionsProvider)
          .executeBatch(
            action: ReaderBatchAction.setStatus,
            itemIds: detail.volumes.map((e) => e.id).toList(growable: false),
            readingStatus: ReaderReadingStatus.completed,
          );
      if (!mounted) return;
      ref.invalidate(readerSeriesDetailProvider(widget.seriesKey));
      showDesktopToast(
        context,
        '已将 ${result.succeededIds.length} 卷标为已读完',
        kind: DesktopToastKind.success,
        icon: DesktopIcons.check,
      );
    } on Object catch (error) {
      if (!mounted) return;
      showDesktopToast(
        context,
        errorReason(error, l10n),
        kind: DesktopToastKind.error,
      );
    } finally {
      if (mounted) setState(() => _batchBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final detailAsync = ref.watch(readerSeriesDetailProvider(widget.seriesKey));
    final pageMaxWidth = DesktopMetrics.bookDetailMaxWidthFor(
      MediaQuery.sizeOf(context).width,
    );

    return detailAsync.when(
      loading:
          () => SingleChildScrollView(
            child: DesktopPage(
              maxWidth: pageMaxWidth,
              topPadding: DesktopMetrics.pageTopPaddingCompact,
              staggerChildren: false,
              children: const [
                DesktopSkeletonBox(
                  height: 280,
                  radius: DesktopMetrics.radiusHero,
                  index: 0,
                ),
                SizedBox(height: 20),
                DesktopSkeletonRows(count: 4, avatar: false),
              ],
            ),
          ),
      error:
          (error, _) => DesktopErrorView(
            message: failureToast(
              l10n,
              isZh ? '无法加载系列详情' : 'Failed to load series',
              error,
            ),
            onBack:
                () => exitDetailRoute(
                  context,
                  fallbackRoute: DesktopRoutes.reader,
                ),
            onRetry:
                () => ref.invalidate(
                  readerSeriesDetailProvider(widget.seriesKey),
                ),
          ),
      data: (detail) {
        final nextVol = detail.nextVolume;
        final pct = (detail.aggregateProgress * 100).round();
        final toneColor =
            DesktopPalette.bookToneFor(
              detail.volumes.isNotEmpty
                  ? detail.volumes.first.id
                  : detail.seriesKey,
            ).tone;
        final nextLabel =
            nextVol == null
                ? (isZh ? '暂无分卷' : 'No volumes')
                : (nextVol.volumeNumber != null
                    ? (isZh
                        ? '继续阅读 · 第 ${nextVol.volumeNumber} 卷'
                        : 'Continue · Vol. ${nextVol.volumeNumber}')
                    : (isZh ? '继续阅读下一卷' : 'Continue Next Volume'));
        final kindLabel =
            detail.contentKind.toUpperCase() == 'COMIC'
                ? l10n.desktopBookTypeComic
                : l10n.desktopBookTypeBook;

        return DesktopScrollTopFade(
          child: SingleChildScrollView(
            child: DesktopPage(
              maxWidth: pageMaxWidth,
              topPadding: DesktopMetrics.pageTopPaddingCompact,
              staggerChildren: false,
              children: [
                DesktopDetailBackBar(
                  label: l10n.desktopReaderLibrary,
                  onBack:
                      () => exitDetailRoute(
                        context,
                        fallbackRoute: DesktopRoutes.reader,
                      ),
                ),
                DesktopDetailHeroSurface(
                  tintColor: toneColor,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 38,
                    vertical: 34,
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final stacked = constraints.maxWidth < 760;
                      return Flex(
                        direction: stacked ? Axis.vertical : Axis.horizontal,
                        crossAxisAlignment:
                            stacked
                                ? CrossAxisAlignment.start
                                : CrossAxisAlignment.center,
                        children: [
                          _SeriesStackedCovers(volumes: detail.volumes),
                          SizedBox(
                            width: stacked ? 0 : 38,
                            height: stacked ? 24 : 0,
                          ),
                          Flexible(
                            fit: FlexFit.loose,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    DesktopChip(
                                      isZh
                                          ? '系列 · $kindLabel'
                                          : 'SERIES · $kindLabel',
                                      solid: true,
                                    ),
                                    DesktopChip(
                                      isZh
                                          ? '共 ${detail.volumeCount} 卷'
                                          : '${detail.volumeCount} volumes',
                                    ),
                                    DesktopChip(
                                      isZh
                                          ? '已完读 ${detail.completedVolumeCount} 卷'
                                          : '${detail.completedVolumeCount} finished',
                                      tone:
                                          detail.completedVolumeCount >=
                                                      detail.volumeCount &&
                                                  detail.volumeCount > 0
                                              ? skin.ok
                                              : skin.accent,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  detail.seriesName,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: DesktopType.displayXl(
                                    skin.text,
                                    MediaQuery.sizeOf(context).width,
                                  ),
                                ),
                                if (detail.authorName != null &&
                                    detail.authorName!.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    detail.authorName!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: DesktopType.medium(skin.text2),
                                  ),
                                ],
                                const SizedBox(height: 18),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 440,
                                  ),
                                  child: DesktopProgress(
                                    fraction: detail.aggregateProgress,
                                    large: true,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  isZh
                                      ? '系列总进度 $pct% · 已读完 ${detail.completedVolumeCount} / ${detail.volumeCount} 卷'
                                      : 'Series progress $pct% · ${detail.completedVolumeCount} / ${detail.volumeCount} completed',
                                  style: DesktopType.caption(
                                    skin.text3,
                                  ).copyWith(
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 22),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 10,
                                  children: [
                                    DesktopButton(
                                      label: nextLabel,
                                      icon: DesktopIcons.book,
                                      variant: DesktopButtonVariant.primary,
                                      large: true,
                                      onPressed:
                                          nextVol == null
                                              ? null
                                              : () => desktopPush(
                                                context,
                                                DesktopRoutes.bookDetail(
                                                  nextVol.id,
                                                ),
                                              ),
                                    ),
                                    DesktopButton(
                                      label:
                                          isZh
                                              ? '全部加入书单'
                                              : 'Add all to collection',
                                      icon: DesktopIcons.list,
                                      variant: DesktopButtonVariant.soft,
                                      large: true,
                                      onPressed:
                                          detail.volumes.isEmpty
                                              ? null
                                              : () => unawaited(
                                                _addAllToCollection(detail),
                                              ),
                                    ),
                                    DesktopButton(
                                      label:
                                          isZh
                                              ? '全部标为已读完'
                                              : 'Mark all finished',
                                      icon: DesktopIcons.check,
                                      variant: DesktopButtonVariant.ghost,
                                      large: true,
                                      onPressed:
                                          _batchBusy || detail.volumes.isEmpty
                                              ? null
                                              : () => unawaited(
                                                _markAllCompleted(detail),
                                              ),
                                    ),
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
                const SizedBox(height: 20),
                DesktopDetailMetaStrip(
                  cells: [
                    DesktopDetailMetaCell(
                      eyebrow: isZh ? '总卷数' : 'VOLUMES',
                      value: '${detail.volumeCount}',
                      subtext: kindLabel,
                    ),
                    DesktopDetailMetaCell(
                      eyebrow: isZh ? '已读完' : 'FINISHED',
                      value:
                          '${detail.completedVolumeCount} / ${detail.volumeCount}',
                      subtext: '$pct%',
                    ),
                    DesktopDetailMetaCell(
                      eyebrow: isZh ? '下一卷' : 'UP NEXT',
                      value:
                          nextVol?.volumeNumber != null
                              ? (isZh
                                  ? '第 ${nextVol!.volumeNumber} 卷'
                                  : 'Vol. ${nextVol!.volumeNumber}')
                              : (nextVol?.title ?? '—'),
                      onTap:
                          nextVol == null
                              ? null
                              : () => desktopPush(
                                context,
                                DesktopRoutes.bookDetail(nextVol.id),
                              ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                DesktopDetailPanel(
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Text(
                            isZh ? '分卷目录' : 'Volumes',
                            style: DesktopType.panelTitle(skin.text),
                          ),
                          const SizedBox(width: 8),
                          DesktopChip('${detail.volumes.length}'),
                          const Spacer(),
                          DesktopSeg<bool>(
                            options: const [true, false],
                            value: _gridMode,
                            labelOf:
                                (grid) =>
                                    grid
                                        ? (isZh ? '网格' : 'Grid')
                                        : (isZh ? '列表' : 'List'),
                            onChanged: (v) => setState(() => _gridMode = v),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (detail.volumes.isEmpty)
                        DesktopEmpty(
                          icon: DesktopIcons.book,
                          message: isZh ? '该系列暂无分卷' : 'No volumes in series',
                          actionLabel: null,
                        )
                      else if (_gridMode)
                        LayoutBuilder(
                          builder: (context, constraints) {
                            const gap = 16.0;
                            final cols = (constraints.maxWidth / 172)
                                .floor()
                                .clamp(2, 6);
                            final width =
                                (constraints.maxWidth - gap * (cols - 1)) /
                                cols;
                            return Wrap(
                              spacing: gap,
                              runSpacing: 20,
                              children: [
                                for (final volume in detail.volumes)
                                  SizedBox(
                                    width: width,
                                    child: _SeriesVolumeGridCard(
                                      item: volume,
                                      isNext: nextVol?.id == volume.id,
                                    ),
                                  ),
                              ],
                            );
                          },
                        )
                      else
                        Column(
                          children: [
                            for (var i = 0; i < detail.volumes.length; i++) ...[
                              if (i > 0) Divider(height: 1, color: skin.line),
                              _SeriesVolumeListRow(
                                item: detail.volumes[i],
                                index: i,
                                isNext: nextVol?.id == detail.volumes[i].id,
                              ),
                            ],
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SeriesStackedCovers extends StatelessWidget {
  const _SeriesStackedCovers({required this.volumes});

  final List<ReaderItem> volumes;

  @override
  Widget build(BuildContext context) {
    final preview = volumes.take(3).toList(growable: false);
    if (preview.isEmpty) {
      return const SizedBox(width: 170, height: 240);
    }
    if (preview.length == 1) {
      final item = preview.first;
      return SizedBox(
        width: 168,
        height: 240,
        child: DesktopReaderBookCover(
          itemId: item.id,
          title: item.title,
          author: item.authorName ?? '',
          coverUrl: item.coverUrl,
          isComic: item.isDisplayedAsComic,
          readerType: item.readerType,
          volumeNumber: item.volumeNumber,
        ),
      );
    }
    return SizedBox(
      width: 210,
      height: 248,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = preview.length - 1; i >= 0; i--)
            Positioned(
              left: i * 20.0,
              top: i * 8.0,
              child: SizedBox(
                width: 164,
                height: 230,
                child: DesktopReaderBookCover(
                  itemId: preview[i].id,
                  title: preview[i].title,
                  author: preview[i].authorName ?? '',
                  coverUrl: preview[i].coverUrl,
                  isComic: preview[i].isDisplayedAsComic,
                  readerType: preview[i].readerType,
                  volumeNumber: preview[i].volumeNumber,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SeriesVolumeGridCard extends StatelessWidget {
  const _SeriesVolumeGridCard({required this.item, required this.isNext});

  final ReaderItem item;
  final bool isNext;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final percent = normalizeReaderProgressPercent(item.progressPercent);
    final finished = item.isCompleted;
    return DesktopHover(
      cursor: SystemMouseCursors.click,
      builder:
          (context, hovered) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap:
                () => desktopPush(context, DesktopRoutes.bookDetail(item.id)),
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: hovered ? skin.raise2 : skin.raise,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color:
                      isNext ? skin.accent : (hovered ? skin.line2 : skin.line),
                  width: isNext ? 1.4 : 1.0,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AspectRatio(
                    aspectRatio: 0.70,
                    child: DesktopReaderBookCover(
                      itemId: item.id,
                      title: item.title,
                      author: item.authorName ?? '',
                      coverUrl: item.coverUrl,
                      isComic: item.isDisplayedAsComic,
                      readerType: item.readerType,
                      volumeNumber: item.volumeNumber,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (item.volumeNumber != null)
                        DesktopChip(
                          isZh
                              ? '第 ${item.volumeNumber} 卷'
                              : 'Vol. ${item.volumeNumber}',
                          tone: isNext ? skin.accent : null,
                        ),
                      if (isNext)
                        DesktopChip(
                          isZh ? '下一卷' : 'Next',
                          tone: skin.accent,
                          solid: true,
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: DesktopType.rowTitle(
                      hovered ? skin.accent : skin.text,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: DesktopProgress(
                          fraction: (percent / 100.0).clamp(0.0, 1.0),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        finished
                            ? (isZh ? '已读完' : 'Done')
                            : '${percent.round()}%',
                        style: DesktopType.nano(
                          finished ? skin.ok : skin.text3,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
    );
  }
}

class _SeriesVolumeListRow extends StatelessWidget {
  const _SeriesVolumeListRow({
    required this.item,
    required this.index,
    required this.isNext,
  });

  final ReaderItem item;
  final int index;
  final bool isNext;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final percent = normalizeReaderProgressPercent(item.progressPercent);
    final finished = item.isCompleted;
    return DesktopHover(
      cursor: SystemMouseCursors.click,
      builder:
          (context, hovered) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap:
                () => desktopPush(context, DesktopRoutes.bookDetail(item.id)),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
              decoration: BoxDecoration(
                color: hovered ? skin.raise2 : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    child: Text(
                      item.volumeNumber != null
                          ? '#${item.volumeNumber}'
                          : '#${index + 1}',
                      style: DesktopType.mono(
                        isNext ? skin.accent : skin.text3,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 40,
                    height: 56,
                    child: DesktopReaderBookCover(
                      itemId: item.id,
                      title: item.title,
                      author: item.authorName ?? '',
                      coverUrl: item.coverUrl,
                      isComic: item.isDisplayedAsComic,
                      readerType: item.readerType,
                      volumeNumber: item.volumeNumber,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: DesktopType.rowTitle(
                                  hovered ? skin.accent : skin.text,
                                ),
                              ),
                            ),
                            if (isNext) ...[
                              const SizedBox(width: 8),
                              DesktopChip(
                                isZh ? '建议续读' : 'Up next',
                                tone: skin.accent,
                                solid: true,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          [
                            item.itemType,
                            if (item.authorName?.isNotEmpty == true)
                              item.authorName!,
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.caption(skin.text3),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  SizedBox(
                    width: 110,
                    child: DesktopProgress(
                      fraction: (percent / 100.0).clamp(0.0, 1.0),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 52,
                    child: Text(
                      finished
                          ? (isZh ? '已读完' : 'Done')
                          : '${percent.round()}%',
                      textAlign: TextAlign.right,
                      style: DesktopType.mono(finished ? skin.ok : skin.text2),
                    ),
                  ),
                ],
              ),
            ),
          ),
    );
  }
}
