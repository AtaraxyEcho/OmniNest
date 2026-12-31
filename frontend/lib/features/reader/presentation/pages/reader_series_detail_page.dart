import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/pages/desktop_reader_progress.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/reader_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/core/widgets/app_error_view.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_book_cover.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_collection_dialogs.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_page_scaffold.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_snack_bar.dart';
import 'package:omninest/features/reader/reader_dashboard.dart';

/// 移动与平板端统一系列详情页（支持多卷聚合进度、一键续读下一卷与批量归入书单/标为已读完）。
class ReaderSeriesDetailPage extends ConsumerStatefulWidget {
  const ReaderSeriesDetailPage({required this.seriesKey, super.key});

  final String seriesKey;

  @override
  ConsumerState<ReaderSeriesDetailPage> createState() =>
      _ReaderSeriesDetailPageState();
}

class _ReaderSeriesDetailPageState
    extends ConsumerState<ReaderSeriesDetailPage> {
  bool _busy = false;

  Future<void> _addAllToCollection(ReaderSeriesDetail detail) async {
    final ids = detail.volumes.map((e) => e.id).toList(growable: false);
    if (ids.isEmpty) return;
    final changed = await showReaderCollectionPickerDialog(
      context,
      ref,
      itemIds: ids,
    );
    if (!mounted || !changed) return;
    showReaderSnackBar(context, '已将系列 ${ids.length} 卷加入书单');
  }

  Future<void> _markAllCompleted(ReaderSeriesDetail detail) async {
    if (_busy || detail.volumes.isEmpty) return;
    setState(() => _busy = true);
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
      showReaderSnackBar(context, '已将 ${result.succeededIds.length} 卷标为已读完');
    } on Object catch (error) {
      if (!mounted) return;
      showReaderSnackBar(context, userFacingErrorText(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hosted = MobileShellScope.isHosted(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final detailAsync = ref.watch(readerSeriesDetailProvider(widget.seriesKey));
    final fallbackTitle = decodeReaderSeriesKey(widget.seriesKey);
    final title = detailAsync.asData?.value.seriesName ?? fallbackTitle;

    return ReaderPageScaffold(
      target: ReaderPageTarget.library,
      hostedSurface: true,
      enablePopGuard: false,
      onRefresh: () async {
        ref.invalidate(readerSeriesDetailProvider(widget.seriesKey));
      },
      header:
          hosted
              ? MobileModuleHeader(
                title: title.isNotEmpty ? title : (isZh ? '系列详情' : 'Series'),
                subtitle: isZh ? '系列合集' : 'Series Collection',
                onBack:
                    () => exitDetailRoute(context, fallbackRoute: '/reader'),
              )
              : null,
      headerPadding: hosted ? EdgeInsets.zero : null,
      child: detailAsync.when(
        loading: () => const SizedBox(height: 180, child: AppLoading()),
        error:
            (error, _) => AppErrorView(
              message: userFacingErrorText(
                error,
                l10n: AppLocalizations.of(context),
              ),
              onRetry:
                  () => ref.invalidate(
                    readerSeriesDetailProvider(widget.seriesKey),
                  ),
            ),
        data: (detail) => _buildBody(context, detail, hosted, isZh),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    ReaderSeriesDetail detail,
    bool hosted,
    bool isZh,
  ) {
    final rc = context.readerColors;
    final ink = hosted ? context.env.ink : rc.onSurface;
    final muted = hosted ? context.env.inkMuted : rc.onSurfaceVariant;
    final accent = hosted ? context.env.accentInk : rc.reading;
    final surface = hosted ? context.env.segmentBg : rc.surfaceContainerLow;
    final border = hosted ? context.env.line13 : rc.outlineVariant;
    final nextVol = detail.nextVolume;
    final pct = (detail.aggregateProgress * 100).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (detail.volumes.isNotEmpty)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 82,
                        height: 116,
                        child: ReaderBookCover(
                          item: detail.volumes.first,
                          size: ReaderCoverSize.large,
                        ),
                      ),
                    ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          detail.seriesName,
                          style: TextStyle(
                            color: ink,
                            fontSize: AppTypography.titleLarge,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (detail.authorName != null &&
                            detail.authorName!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            detail.authorName!,
                            style: TextStyle(
                              color: muted,
                              fontSize: AppTypography.bodySmall,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Text(
                          isZh
                              ? '共 ${detail.volumeCount} 卷 · 已完读 ${detail.completedVolumeCount} 卷 · 总进度 $pct%'
                              : '${detail.volumeCount} vols · ${detail.completedVolumeCount} done · $pct%',
                          style: TextStyle(
                            color: accent,
                            fontSize: AppTypography.labelSmall,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: SizedBox(
                            height: 5,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                ColoredBox(color: border),
                                FractionallySizedBox(
                                  alignment: Alignment.centerLeft,
                                  widthFactor: detail.aggregateProgress,
                                  child: ColoredBox(color: accent),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed:
                        nextVol == null
                            ? null
                            : () => context.push('/reader/items/${nextVol.id}'),
                    icon: const Icon(Icons.menu_book_rounded, size: 17),
                    label: Text(
                      nextVol?.volumeNumber != null
                          ? (isZh
                              ? '继续第 ${nextVol!.volumeNumber} 卷'
                              : 'Continue Vol. ${nextVol!.volumeNumber}')
                          : (isZh ? '继续阅读' : 'Continue'),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed:
                        detail.volumes.isEmpty
                            ? null
                            : () => unawaited(_addAllToCollection(detail)),
                    icon: const Icon(
                      Icons.collections_bookmark_outlined,
                      size: 16,
                    ),
                    label: Text(isZh ? '加入书单' : 'Collections'),
                  ),
                  OutlinedButton.icon(
                    onPressed:
                        _busy || detail.volumes.isEmpty
                            ? null
                            : () => unawaited(_markAllCompleted(detail)),
                    icon: const Icon(Icons.done_all_rounded, size: 16),
                    label: Text(isZh ? '全部已读' : 'Mark all read'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(
          (isZh
                  ? '分卷列表（${detail.volumes.length}）'
                  : 'VOLUMES (${detail.volumes.length})')
              .toUpperCase(),
          style: TextStyle(
            color: muted,
            fontSize: AppTypography.labelMicro,
            letterSpacing: 1.8,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < detail.volumes.length; i++)
          _MobileSeriesVolumeTile(
            item: detail.volumes[i],
            index: i,
            isNext: nextVol?.id == detail.volumes[i].id,
            ink: ink,
            muted: muted,
            accent: accent,
            border: border,
            surface: surface,
            isZh: isZh,
          ),
      ],
    );
  }
}

class _MobileSeriesVolumeTile extends StatelessWidget {
  const _MobileSeriesVolumeTile({
    required this.item,
    required this.index,
    required this.isNext,
    required this.ink,
    required this.muted,
    required this.accent,
    required this.border,
    required this.surface,
    required this.isZh,
  });

  final ReaderItem item;
  final int index;
  final bool isNext;
  final Color ink;
  final Color muted;
  final Color accent;
  final Color border;
  final Color surface;
  final bool isZh;

  @override
  Widget build(BuildContext context) {
    final percent = normalizeReaderProgressPercent(item.progressPercent);
    final finished = item.isCompleted;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => context.push('/reader/items/${item.id}'),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isNext ? accent : border,
              width: isNext ? 1.3 : 1.0,
            ),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 48,
                  height: 68,
                  child: ReaderBookCover(
                    item: item,
                    size: ReaderCoverSize.small,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          item.volumeNumber != null
                              ? (isZh
                                  ? '第 ${item.volumeNumber} 卷'
                                  : 'Vol. ${item.volumeNumber}')
                              : '#${index + 1}',
                          style: TextStyle(
                            color: isNext ? accent : muted,
                            fontSize: AppTypography.labelSmall,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (isNext) ...[
                          const SizedBox(width: 6),
                          Text(
                            isZh ? '· 下一卷' : '· Up next',
                            style: TextStyle(
                              color: accent,
                              fontSize: AppTypography.labelSmall,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: ink,
                        fontSize: AppTypography.bodyMedium,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: SizedBox(
                              height: 3.5,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  ColoredBox(color: border),
                                  FractionallySizedBox(
                                    alignment: Alignment.centerLeft,
                                    widthFactor: (percent / 100.0).clamp(
                                      0.0,
                                      1.0,
                                    ),
                                    child: ColoredBox(color: accent),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          finished
                              ? (isZh ? '已读完' : 'Done')
                              : '${percent.round()}%',
                          style: TextStyle(
                            color: finished ? accent : muted,
                            fontSize: AppTypography.labelSmall,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(Icons.chevron_right_rounded, size: 18, color: muted),
            ],
          ),
        ),
      ),
    );
  }
}
