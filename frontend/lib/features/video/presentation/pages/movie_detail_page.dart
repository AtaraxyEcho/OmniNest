import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/status_tint_colors.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/utils/file_size_formatter.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/mobile_sample_kit.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/tasks/application/task_controller.dart';
import 'package:omninest/features/video/application/movie_controller.dart';
import 'package:omninest/features/video/application/movie_detail_action_controller.dart';
import 'package:omninest/features/video/application/movie_detail_backend_actions.dart';
import 'package:omninest/features/video/application/movie_engagement_actions.dart';
import 'package:omninest/features/video/application/movie_watchlist_controller.dart';
import 'package:omninest/features/video/domain/movie_detail_routes.dart';
import 'package:omninest/features/video/domain/movie_models.dart';
import 'package:omninest/features/video/presentation/widgets/movie_detail_match_sheet.dart';
import 'package:omninest/features/video/presentation/widgets/movie_detail_metadata_sheet.dart';
import 'package:omninest/features/video/presentation/widgets/movie_detail_sheet.dart';
import 'package:omninest/features/video/presentation/widgets/movie_feedback.dart';
import 'package:omninest/features/video/presentation/widgets/movie_poster_image.dart';
import 'package:omninest/features/video/presentation/widgets/subtitle_file_decoder.dart';
import 'package:omninest/features/video/presentation/widgets/video_subtitle_language_sheet.dart';
import 'package:omninest/platform/file_pick.dart';

part 'movie_detail_page_sections.dart';
part 'movie_detail_page_tabs.dart';
part 'movie_detail_page_files.dart';
part 'movie_detail_page_subtitles.dart';

/// 影片/单条视频详情页（Living Glass 全极性适配）。
///
/// 采用 CustomScrollView + SliverAppBar(pinned: true) 折叠吸顶顶栏与背景视差，
/// 提供待看/已看开关、文件与转码、字幕上传/删除、8 字段元数据编辑与 TMDB 候选匹配。
class MovieDetailPage extends ConsumerWidget {
  const MovieDetailPage({required this.videoItemId, super.key});

  final String videoItemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(movieDetailProvider(videoItemId));
    return detail.when(
      loading:
          () => _DetailSurfaceScaffold(
            child: _MovieDetailSkeleton(
              onBack: () => exitDetailRoute(context, fallbackRoute: '/video'),
            ),
          ),
      error:
          (error, _) => _DetailSurfaceScaffold(
            child: _DetailErrorView(
              message: movieErrorMessage(error, AppLocalizations.of(context)),
              onBack: () => exitDetailRoute(context, fallbackRoute: '/video'),
              onRetry: () => ref.invalidate(movieDetailProvider(videoItemId)),
            ),
          ),
      data: (item) => _MovieDetailView(key: ValueKey(item.id), item: item),
    );
  }
}

class _DetailSurfaceScaffold extends StatelessWidget {
  const _DetailSurfaceScaffold({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final hosted = MobileShellScope.isHosted(context);
    final bg = context.env.stage.withValues(alpha: hosted ? 0.94 : 1.0);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ColoredBox(color: bg, child: child),
    );
  }
}

class _DetailErrorView extends StatelessWidget {
  const _DetailErrorView({
    required this.message,
    required this.onBack,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onBack;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: MobileGlassIconButton(
                tooltip: l10n.videoDetailBack,
                vector: OmniIcons.chevronLeft,
                onPressed: onBack,
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: AppTypography.bodyLarge,
                        color: env.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.tonalIcon(
                      onPressed: onRetry,
                      icon: Icon(
                        Icons.refresh_rounded,
                        size: 18,
                        color: env.accentInk,
                      ),
                      label: Text(
                        l10n.coreRetry,
                        style: TextStyle(color: env.ink),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: env.surfaceRaised,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: env.line12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MovieDetailView extends ConsumerStatefulWidget {
  const _MovieDetailView({required this.item, super.key});

  final MovieVideoItem item;

  @override
  ConsumerState<_MovieDetailView> createState() => _MovieDetailViewState();
}

class _MovieDetailViewState extends ConsumerState<_MovieDetailView> {
  bool _transcoding = false;
  bool _probing = false;
  bool _exporting = false;
  String? _deletingSubtitleId;

  Future<void> _toggleFavorite(bool current) async {
    final l10n = AppLocalizations.of(context);
    final actions = ref.read(movieDetailActionProvider.notifier);
    try {
      await actions.toggleFavorite(
        itemId: widget.item.id,
        current: current,
        apply:
            (next) => ref
                .read(movieCenterControllerProvider.notifier)
                .toggleFavorite(widget.item, favorite: next),
      );
      if (!mounted) {
        return;
      }
      ref.invalidate(videoFavoriteStatusProvider(widget.item.id));
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      showMovieFeedback(
        context,
        failureToast(l10n, l10n.videoFavorite, error),
        isError: true,
      );
    }
  }

  Future<void> _toggleWatchlist(MovieVideoItem item) async {
    final l10n = AppLocalizations.of(context);
    bool? added;
    try {
      final completed = await ref
          .read(movieDetailActionProvider.notifier)
          .engage(() async {
            added = await ref
                .read(movieWatchlistProvider.notifier)
                .toggle(item);
          });
      if (!mounted || !completed || added == null) {
        return;
      }
      showMovieFeedback(
        context,
        added!
            ? l10n.desktopMoviesAddedWatchlist
            : l10n.desktopMoviesRemovedWatchlist,
      );
    } on Object catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          failureToast(l10n, l10n.desktopMoviesWatchlist, error),
          isError: true,
        );
      }
    }
  }

  Future<void> _toggleWatched(
    MovieVideoItem item,
    MovieWatchHistory? history,
  ) async {
    final l10n = AppLocalizations.of(context);
    final watched = history?.completed ?? false;
    final historyDuration = history?.durationSeconds ?? 0;
    final durationSeconds =
        historyDuration > 0 ? historyDuration : (item.runtimeSeconds ?? 0);
    try {
      final completed = await ref
          .read(movieDetailActionProvider.notifier)
          .engage(
            () => ref
                .read(movieEngagementActionsProvider)
                .setWatched(
                  videoItemId: item.id,
                  watched: !watched,
                  durationSeconds: durationSeconds,
                ),
          );
      if (!mounted || !completed) {
        return;
      }
      ref.invalidate(movieItemHistoryProvider(item.id));
      ref.invalidate(movieDashboardProvider);
      ref.invalidate(movieCenterControllerProvider);
      showMovieFeedback(
        context,
        watched
            ? l10n.desktopMoviesMarkedUnwatched(item.title)
            : l10n.desktopMoviesMarkedWatched(item.title),
      );
    } on Object catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          failureToast(
            l10n,
            watched
                ? l10n.desktopMoviesMarkUnwatched
                : l10n.desktopMoviesMarkWatched,
            error,
          ),
          isError: true,
        );
      }
    }
  }

  Future<void> _queueTranscode(MovieVideoItem item) async {
    if (_transcoding) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() => _transcoding = true);
    try {
      await ref
          .read(movieSeriesBackendActionsProvider)
          .createTranscodeTask(item.id);
      if (!mounted) {
        return;
      }
      ref.invalidate(movieItemFilesProvider(item.id));
      ref.invalidate(activeTaskSummaryProvider);
      showMovieFeedback(
        context,
        l10n.desktopMoviesTranscodeQueued,
        actionLabel: l10n.adminTasksTitle,
        onAction: () => unawaited(context.push('/tasks')),
      );
    } on Object catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          failureToast(l10n, l10n.videoTranscode, error),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _transcoding = false);
      }
    }
  }

  Future<void> _reprobe(MovieVideoItem item) async {
    if (_probing) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() => _probing = true);
    try {
      await ref.read(movieDetailBackendActionsProvider).reprobe(item.id);
      if (!mounted) {
        return;
      }
      ref.invalidate(movieDetailProvider(item.id));
      ref.invalidate(movieItemFilesProvider(item.id));
      showMovieFeedback(context, l10n.desktopMoviesProbeDone);
    } on Object catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          failureToast(l10n, l10n.desktopMoviesReprobe, error),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _probing = false);
      }
    }
  }

  Future<void> _exportNfo(MovieVideoItem item) async {
    if (_exporting) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() => _exporting = true);
    try {
      final export = await ref
          .read(movieDetailBackendActionsProvider)
          .exportNfo(item.id);
      if (!mounted) {
        return;
      }
      ref.invalidate(movieDetailProvider(item.id));
      showMovieFeedback(
        context,
        export.exportPath.isEmpty
            ? l10n.desktopMoviesNfoExported
            : '${l10n.desktopMoviesNfoExported} · ${export.exportPath}',
      );
    } on Object catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          failureToast(l10n, l10n.desktopMoviesExportNfo, error),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _exporting = false);
      }
    }
  }

  Future<void> _pickAndUploadSubtitle() async {
    final l10n = AppLocalizations.of(context);
    try {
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
      if (!mounted) {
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
      final ext = file.extension;
      final mime = switch (ext) {
        'vtt' => 'text/vtt',
        'srt' => 'application/x-subrip',
        _ => 'text/plain',
      };
      try {
        await ref
            .read(movieDetailActionProvider.notifier)
            .upload(
              () => ref
                  .read(movieCenterControllerProvider.notifier)
                  .uploadSubtitle(
                    videoItemId: widget.item.id,
                    fileName: file.name,
                    bytes: bytes,
                    mimeType: mime,
                    language: language,
                  ),
            );
        if (!mounted) {
          return;
        }
        ref.invalidate(movieSubtitlesProvider(widget.item.id));
        showMovieFeedback(context, l10n.videoSubtitleUploaded);
      } on Object catch (error) {
        if (mounted) {
          showMovieFeedback(
            context,
            failureToast(l10n, l10n.videoDetailUploadSubtitle, error),
            isError: true,
          );
        }
      }
    } on Object catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          failureToast(l10n, l10n.videoDetailUploadSubtitle, error),
          isError: true,
        );
      }
    }
  }

  Future<void> _deleteSubtitle(SubtitleTrack track) async {
    if (_deletingSubtitleId != null || track.embedded) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final confirmed = await showMobileConfirmSheet(
      context,
      title: l10n.videoDeleteSubtitleTooltip,
      message: track.label,
      confirmLabel: l10n.videoDeleteSubtitleTooltip,
      destructive: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    setState(() => _deletingSubtitleId = track.id);
    try {
      await ref
          .read(movieCenterControllerProvider.notifier)
          .deleteSubtitle(videoItemId: widget.item.id, subtitleId: track.id);
      if (!mounted) {
        return;
      }
      ref.invalidate(movieSubtitlesProvider(widget.item.id));
      showMovieFeedback(context, l10n.videoSubtitleDeleted);
    } on Object catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          failureToast(l10n, l10n.videoDeleteSubtitleTooltip, error),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _deletingSubtitleId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final l10n = AppLocalizations.of(context);
    final canEdit = item.writable;
    final capabilities = ref.watch(userCapabilitiesProvider);
    final canWriteActivity = capabilities.canManageOwnActivity;
    final favoriteAsync = ref.watch(videoFavoriteStatusProvider(item.id));
    final actionState = ref.watch(movieDetailActionProvider);
    final favorited =
        actionState.favoriteOverrideFor(item.id) ??
        favoriteAsync.asData?.value ??
        false;
    final history = ref.watch(movieItemHistoryProvider(item.id)).asData?.value;
    final watchlisted = ref
        .watch(movieWatchlistProvider)
        .any((candidate) => candidate.id == item.id);
    final watched = history?.completed ?? false;
    final scraped =
        item.metadataStatus.toUpperCase() == 'MATCHED' ||
        item.metadataStatus.toUpperCase() == 'MANUAL';
    final dashboard =
        ref.watch(movieCenterControllerProvider).asData?.value.dashboard;
    final seenWorkKeys = <String>{};
    final related = <MovieVideoItem>[
      for (final candidate in [
        ...?dashboard?.recentlyAdded,
        ...?dashboard?.continueWatching.map(_resumeAsItem),
      ])
        if (candidate.id != item.id &&
            (candidate.seriesId == null ||
                candidate.seriesId != item.seriesId) &&
            (candidate.genres.any(item.genres.contains) ||
                candidate.mediaType == item.mediaType) &&
            seenWorkKeys.add(
              candidate.seriesId ?? candidate.movieId ?? candidate.id,
            ))
          candidate,
    ].take(6).toList(growable: false);

    return _DetailSurfaceScaffold(
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          _DetailSliverBackdropBar(
            title: item.title,
            backdropUrl: item.backdropImageUrl ?? item.posterImageUrl,
            backdropCacheKey: 'movie-backdrop:${item.id}',
            favorited: favorited,
            canEdit: canEdit && !actionState.saving,
            canManageActions: canEdit,
            onBack: () => exitDetailRoute(context, fallbackRoute: '/video'),
            onEdit: () => unawaited(showMovieMetadataSheet(context, item)),
            onToggleFavorite:
                canWriteActivity
                    ? () => unawaited(_toggleFavorite(favorited))
                    : null,
            onMore:
                canEdit
                    ? () => unawaited(
                      showMovieDetailActionsSheet(
                        context,
                        item: item,
                        canEdit: canEdit,
                        scraped: scraped,
                        onEdit:
                            () => unawaited(
                              showMovieMetadataSheet(context, item),
                            ),
                        onMatch:
                            () => unawaited(
                              showMovieMatchCandidatesSheet(context, item),
                            ),
                        onReprobe: () => unawaited(_reprobe(item)),
                        onExportNfo: () => unawaited(_exportNfo(item)),
                      ),
                    )
                    : null,
          ),
          SliverPadding(
            padding: EdgeInsets.only(
              top: 12,
              bottom: 36 + MediaQuery.paddingOf(context).bottom,
            ),
            sliver: SliverToBoxAdapter(
              child: MobileConstrainedContent(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: MobileShellScope.isHosted(context) ? 16 : 20,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _PosterIdentityBlock(
                        item: item,
                        watched: watched,
                        scraped: scraped,
                      ),
                      const SizedBox(height: 18),
                      _PlayAndEngagementStrip(
                        item: item,
                        history: history,
                        watched: watched,
                        watchlisted: watchlisted,
                        engaging: actionState.engaging,
                        onPlay: () => context.push(moviePlayRoute(item.id)),
                        onFromStart:
                            () => context.push(
                              moviePlayRoute(item.id, fromStart: true),
                            ),
                        onToggleWatchlist:
                            canWriteActivity
                                ? () => unawaited(_toggleWatchlist(item))
                                : null,
                        onToggleWatched:
                            canWriteActivity
                                ? () => unawaited(_toggleWatched(item, history))
                                : null,
                      ),
                      const SizedBox(height: 18),
                      _DetailMetricsStrip(item: item),
                      const SizedBox(height: 20),
                      _DetailToolsRow(
                        onFiles:
                            () => unawaited(
                              showMovieDetailManagementSheet(
                                context: context,
                                title: l10n.videoDetailTabFiles,
                                child: _FilesAndVersionsTab(
                                  item: item,
                                  transcoding: _transcoding,
                                  onTranscode:
                                      () => unawaited(_queueTranscode(item)),
                                ),
                              ),
                            ),
                        onSubtitles:
                            () => unawaited(
                              showMovieDetailManagementSheet(
                                context: context,
                                title: l10n.desktopSeriesSubtitles,
                                child: _SubtitlesTab(
                                  item: item,
                                  uploading: actionState.uploading,
                                  deletingTrackId: _deletingSubtitleId,
                                  onUpload: _pickAndUploadSubtitle,
                                  onDelete: _deleteSubtitle,
                                ),
                              ),
                            ),
                      ),
                      const SizedBox(height: 18),
                      _OverviewTab(
                        item: item,
                        canEdit: canEdit,
                        scraped: scraped,
                        probing: _probing,
                        exporting: _exporting,
                        onEdit:
                            () => unawaited(
                              showMovieMetadataSheet(context, item),
                            ),
                        onMatch:
                            () => unawaited(
                              showMovieMatchCandidatesSheet(context, item),
                            ),
                        onReprobe: () => unawaited(_reprobe(item)),
                        onExportNfo: () => unawaited(_exportNfo(item)),
                      ),
                      if (related.isNotEmpty) ...[
                        const SizedBox(height: 28),
                        _RelatedMoviesRail(
                          title: l10n.desktopMoviesMoreLikeThis,
                          items: related,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

MovieVideoItem _resumeAsItem(MovieContinueWatching entry) => MovieVideoItem(
  id: entry.id,
  fileNodeId: '',
  mediaType: entry.mediaType ?? '',
  title: entry.title,
  metadataStatus: '',
  nfoStatus: '',
  updatedAt: null,
  metadata: const {},
  posterUrl: entry.posterUrl,
);
