import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/features/video/domain/series_play_target.dart';
import 'package:omninest/features/video/video_dashboard.dart';

/// 系列级（TV / Anime）匹配候选工作台：接入全站三端统一的沉浸画册匹配弹窗。
Future<void> showDesktopSeriesMatchDialog(
  BuildContext context,
  MovieSeries series,
) {
  return showVideoSeriesMatchModal(context, series);
}

/// 触发系列级批量重新探测。
Future<void> runDesktopSeriesProbe(
  BuildContext context,
  WidgetRef ref,
  MovieSeries series,
) async {
  final l10n = AppLocalizations.of(context);
  try {
    await ref.read(movieSeriesBackendActionsProvider).probeSeries(series.id);
    if (!context.mounted) return;
    ref.invalidate(movieSeriesDetailProvider(series.id));
    ref.invalidate(movieSeriesEpisodesProvider(series.id));
    showDesktopToast(
      context,
      l10n.desktopMoviesProbeDone,
      kind: DesktopToastKind.success,
      icon: DesktopIcons.check,
    );
  } on Object catch (error) {
    if (!context.mounted) return;
    showDesktopToast(
      context,
      failureToast(l10n, l10n.desktopMoviesReprobe, error),
      kind: DesktopToastKind.error,
      icon: DesktopIcons.info,
    );
  }
}

/// 导出系列级 `tvshow.nfo`。
Future<void> runDesktopSeriesExportNfo(
  BuildContext context,
  WidgetRef ref,
  MovieSeries series,
) async {
  final l10n = AppLocalizations.of(context);
  try {
    final export = await ref
        .read(movieSeriesBackendActionsProvider)
        .exportSeriesNfo(series.id);
    if (!context.mounted) return;
    ref.invalidate(movieSeriesDetailProvider(series.id));
    showDesktopToast(
      context,
      export.exportPath.isEmpty
          ? l10n.desktopMoviesNfoExported
          : '${l10n.desktopMoviesNfoExported} · ${export.exportPath}',
      kind: DesktopToastKind.success,
      icon: DesktopIcons.download,
    );
  } on Object catch (error) {
    if (!context.mounted) return;
    showDesktopToast(
      context,
      failureToast(l10n, l10n.desktopMoviesExportNfo, error),
      kind: DesktopToastKind.error,
      icon: DesktopIcons.info,
    );
  }
}

/// 单片卡片右键：重新探测。
Future<void> runDesktopMovieProbe(
  BuildContext context,
  WidgetRef ref,
  MovieVideoItem item,
) async {
  final l10n = AppLocalizations.of(context);
  try {
    await ref.read(movieDetailBackendActionsProvider).reprobe(item.id);
    if (!context.mounted) return;
    ref.invalidate(movieDetailProvider(item.id));
    showDesktopToast(
      context,
      l10n.desktopMoviesProbeDone,
      kind: DesktopToastKind.success,
      icon: DesktopIcons.check,
    );
  } on Object catch (error) {
    if (!context.mounted) return;
    showDesktopToast(
      context,
      failureToast(l10n, l10n.desktopMoviesReprobe, error),
      kind: DesktopToastKind.error,
      icon: DesktopIcons.info,
    );
  }
}

/// 单片卡片右键：导出 NFO。
Future<void> runDesktopMovieExportNfo(
  BuildContext context,
  WidgetRef ref,
  MovieVideoItem item,
) async {
  final l10n = AppLocalizations.of(context);
  try {
    final export = await ref
        .read(movieDetailBackendActionsProvider)
        .exportNfo(item.id);
    if (!context.mounted) return;
    ref.invalidate(movieDetailProvider(item.id));
    showDesktopToast(
      context,
      export.exportPath.isEmpty
          ? l10n.desktopMoviesNfoExported
          : '${l10n.desktopMoviesNfoExported} · ${export.exportPath}',
      kind: DesktopToastKind.success,
      icon: DesktopIcons.download,
    );
  } on Object catch (error) {
    if (!context.mounted) return;
    showDesktopToast(
      context,
      failureToast(l10n, l10n.desktopMoviesExportNfo, error),
      kind: DesktopToastKind.error,
      icon: DesktopIcons.info,
    );
  }
}

/// 系列卡片右键：按续播/下一集/首集意图立即播放。
Future<void> runDesktopSeriesPlay(
  BuildContext context,
  WidgetRef ref,
  MovieSeries series,
) async {
  final l10n = AppLocalizations.of(context);
  try {
    final intent = await ref.read(seriesPlayIntentProvider(series.id).future);
    if (!context.mounted) return;
    String? targetId = intent.videoItemId;
    if (intent.kind != SeriesPlayIntentKind.resume || targetId == null) {
      final episodes = await ref.read(
        movieSeriesEpisodesProvider(series.id).future,
      );
      if (!context.mounted) return;
      targetId = pickSeriesPlayEpisodeId(
        orderedEpisodes: sortEpisodesForPlay(episodes),
        afterVideoItemId:
            intent.kind == SeriesPlayIntentKind.nextEpisode
                ? intent.afterVideoItemId
                : null,
      );
    }
    if (targetId == null || targetId.isEmpty) {
      showDesktopToast(
        context,
        l10n.videoDetailNoPlayableEpisode,
        kind: DesktopToastKind.warn,
        icon: DesktopIcons.info,
      );
      return;
    }
    desktopPush(context, DesktopRoutes.moviePlay(targetId));
  } on Object catch (error) {
    if (!context.mounted) return;
    showDesktopToast(
      context,
      failureToast(l10n, l10n.videoPlay, error),
      kind: DesktopToastKind.error,
      icon: DesktopIcons.info,
    );
  }
}

/// 系列卡片右键：切换收藏状态。
Future<void> runDesktopSeriesToggleFavorite(
  BuildContext context,
  WidgetRef ref,
  MovieSeries series, {
  required bool currentFavorite,
}) async {
  final l10n = AppLocalizations.of(context);
  try {
    await ref
        .read(movieCenterControllerProvider.notifier)
        .setSeriesFavorite(series.id, favorite: !currentFavorite);
    if (!context.mounted) return;
    ref.invalidate(seriesFavoriteProvider(series.id));
    showDesktopToast(
      context,
      currentFavorite ? l10n.favoriteRemoved : l10n.favoriteAdded,
      kind: currentFavorite ? DesktopToastKind.info : DesktopToastKind.success,
      icon: currentFavorite ? DesktopIcons.heart : DesktopIcons.check,
    );
  } on Object catch (error) {
    if (!context.mounted) return;
    showDesktopToast(
      context,
      failureToast(l10n, l10n.videoFavorite, error),
      kind: DesktopToastKind.error,
      icon: DesktopIcons.info,
    );
  }
}

/// 剧集/番剧概览页动作行：编辑详情 / 匹配元数据 / 重新探测 / 导出 NFO。
class DesktopSeriesOverviewActions extends ConsumerStatefulWidget {
  const DesktopSeriesOverviewActions({
    required this.series,
    required this.onEdit,
    this.horizontal = false,
    super.key,
  });

  final MovieSeries series;
  final VoidCallback onEdit;

  /// 方案 A 全宽底部规格栏启用横向单行排布；窄容器自动折行。
  final bool horizontal;

  @override
  ConsumerState<DesktopSeriesOverviewActions> createState() =>
      _DesktopSeriesOverviewActionsState();
}

class _DesktopSeriesOverviewActionsState
    extends ConsumerState<DesktopSeriesOverviewActions> {
  bool _probing = false;
  bool _exporting = false;

  bool get _scraped {
    final status = widget.series.metadataStatus.toUpperCase();
    return status == 'MATCHED' || status == 'MANUAL';
  }

  Future<void> _probe() async {
    setState(() => _probing = true);
    try {
      await runDesktopSeriesProbe(context, ref, widget.series);
    } finally {
      if (mounted) setState(() => _probing = false);
    }
  }

  Future<void> _exportNfo() async {
    setState(() => _exporting = true);
    try {
      await runDesktopSeriesExportNfo(context, ref, widget.series);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final expand = !widget.horizontal;
    final buttons = <Widget>[
      DesktopButton(
        label: l10n.desktopMoviesEditDetails,
        icon: DesktopIcons.edit,
        variant: DesktopButtonVariant.soft,
        fullWidth: expand,
        onPressed: widget.onEdit,
      ),
      DesktopButton(
        label:
            _scraped
                ? l10n.desktopMoviesRematchMetadata
                : l10n.desktopMoviesMatchMetadata,
        icon: DesktopIcons.sparkle,
        variant: DesktopButtonVariant.soft,
        fullWidth: expand,
        onPressed:
            () =>
                unawaited(showDesktopSeriesMatchDialog(context, widget.series)),
      ),
      DesktopButton(
        label: l10n.desktopMoviesReprobe,
        icon: DesktopIcons.retry,
        variant: DesktopButtonVariant.soft,
        fullWidth: expand,
        busy: _probing,
        onPressed: _probing ? null : () => unawaited(_probe()),
      ),
      DesktopButton(
        label: l10n.desktopMoviesExportNfo,
        icon: DesktopIcons.download,
        variant: DesktopButtonVariant.soft,
        fullWidth: expand,
        busy: _exporting,
        onPressed: _exporting ? null : () => unawaited(_exportNfo()),
      ),
    ];
    if (widget.horizontal) {
      return Wrap(spacing: 8, runSpacing: 8, children: buttons);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 8.0;
        final twoCol = constraints.maxWidth >= 220;
        final itemWidth =
            twoCol ? (constraints.maxWidth - gap) / 2 : constraints.maxWidth;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final button in buttons)
              SizedBox(width: itemWidth, child: button),
          ],
        );
      },
    );
  }
}
