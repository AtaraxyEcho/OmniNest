import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/utils/file_size_formatter.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/mobile_sample_kit.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/features/tasks/application/task_controller.dart';
import 'package:omninest/features/video/application/movie_controller.dart';
import 'package:omninest/features/video/application/movie_detail_action_controller.dart';
import 'package:omninest/features/video/application/movie_detail_backend_actions.dart';
import 'package:omninest/features/video/application/movie_engagement_actions.dart';
import 'package:omninest/features/video/application/movie_watchlist_controller.dart';
import 'package:omninest/features/video/domain/movie_detail_routes.dart';
import 'package:omninest/features/video/domain/movie_models.dart';
import 'package:omninest/features/video/presentation/theme/movie_redesign_theme.dart';
import 'package:omninest/features/video/presentation/widgets/movie_detail_match_sheet.dart';
import 'package:omninest/features/video/presentation/widgets/movie_detail_metadata_sheet.dart';
import 'package:omninest/features/video/presentation/widgets/movie_detail_sheet.dart';
import 'package:omninest/features/video/presentation/widgets/video_detail_action_sheets.dart';
import 'package:omninest/features/video/presentation/widgets/video_detail_tablet_layout.dart';
import 'package:omninest/features/video/presentation/widgets/movie_feedback.dart';
import 'package:omninest/features/video/presentation/widgets/movie_poster_image.dart';
import 'package:omninest/features/video/presentation/widgets/movie_source_badge.dart';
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
    return Scaffold(
      backgroundColor: Colors.transparent,
      body:
          hosted
              ? MobilePageSurface(child: child)
              : ColoredBox(color: context.env.stage, child: child),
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
  bool _promoting = false;
  bool _probing = false;
  bool _exporting = false;
  String? _deletingSubtitleId;

  /// 详情页固定从顶部进入。
  ///
  /// 不挂控制器时 `CustomScrollView` 走 PrimaryScrollController + PageStorage，
  /// 同一路由再次进入会把上次的滚动偏移恢复回来——从海报轨点进详情时
  /// 看到的是页面中段而不是封面。
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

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
      try {
        final _ = await ref.refresh(
          videoFavoriteStatusProvider(widget.item.id).future,
        );
        if (mounted) {
          actions.clearFavoriteOverride();
        }
      } on Object {
        // 服务端已写入成功，仅刷新查询失败时保留当前乐观覆盖。
      }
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

  Future<void> _promoteExternal(MovieVideoItem item) async {
    if (_promoting) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final permissions =
        ref.read(authSessionProvider).value?.user?.permissions ??
        const <String>{};
    final mode = resolveExternalPromoteMode(item, permissions);
    setState(() => _promoting = true);
    try {
      await ref
          .read(movieDetailBackendActionsProvider)
          .promoteExternalVideo(item.id, mode: mode);
      if (!mounted) {
        return;
      }
      ref.invalidate(activeTaskSummaryProvider);
      showMovieFeedback(
        context,
        l10n.videoPromoteQueued,
        actionLabel: l10n.adminTasksTitle,
        onAction: () => unawaited(context.push('/tasks')),
      );
    } on Object catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          failureToast(
            l10n,
            externalPromoteActionLabel(l10n, item, permissions),
            error,
          ),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _promoting = false);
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
      await ref.read(movieDetailBackendActionsProvider).exportNfo(item.id);
      if (!mounted) {
        return;
      }
      ref.invalidate(movieDetailProvider(item.id));
      showMovieFeedback(context, l10n.desktopMoviesNfoExported);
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

  Future<void> _removeFromHistory(MovieWatchHistory history) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(movieCenterControllerProvider.notifier)
          .deleteHistoryItem(history);
      if (!mounted) {
        return;
      }
      ref.invalidate(movieItemHistoryProvider(widget.item.id));
      ref.invalidate(movieDashboardProvider);
      showMovieFeedback(context, l10n.desktopMoviesRemovedFromHistory);
    } on Object catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          failureToast(l10n, l10n.videoRemoveHistoryEntry, error),
          isError: true,
        );
      }
    }
  }

  String _detailLink(String path) {
    final uri = Uri.base;
    final origin =
        uri.scheme == 'http' || uri.scheme == 'https' ? uri.origin : '';
    final detailSegment = uri.path.indexOf('/video/');
    final basePath =
        detailSegment < 0 ? '' : uri.path.substring(0, detailSegment);
    return '$origin$basePath$path';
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
      title: l10n.desktopMoviesSubtitleRemoveConfirm,
      message: '${track.label}\n${l10n.desktopMoviesSubtitleRemoveConfirmHint}',
      confirmLabel: l10n.desktopMoviesSubtitleRemoveConfirm,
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
    final subtitlesAsync = ref.watch(movieSubtitlesProvider(item.id));
    final filesAsync = ref.watch(movieItemFilesProvider(item.id));
    final files = filesAsync.asData?.value.files ?? const <MovieVideoFile>[];
    final primaryFile = files.where((file) => file.primary).firstOrNull;
    final watchlisted = ref
        .watch(movieWatchlistProvider)
        .any((candidate) => candidate.id == item.id);
    final watched = history?.completed ?? false;
    final scraped =
        item.metadataStatus.toUpperCase() == 'MATCHED' ||
        item.metadataStatus.toUpperCase() == 'MANUAL';
    final mediaManager = capabilities.canManageMediaLibrary || item.writable;
    final progressPercent =
        (history?.progressPercent ?? 0).clamp(0, 100).toInt();
    final resumable =
        history != null &&
        !history.completed &&
        progressPercent > 0 &&
        progressPercent < 100;
    final hasHistoryProgress =
        history != null && !history.completed && history.positionSeconds > 0;
    final primaryVideoSpec = <String>[
      if ((primaryFile?.videoCodec ?? item.videoCodec)?.trim().isNotEmpty ==
          true)
        (primaryFile?.videoCodec ?? item.videoCodec)!.trim(),
      if ((primaryFile?.resolutionHeight ?? item.resolutionHeight) != null)
        '${primaryFile?.resolutionHeight ?? item.resolutionHeight}p',
    ].join(' · ');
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

    void openFiles() {
      unawaited(
        showMovieDetailManagementSheet(
          context: context,
          title: l10n.videoDetailTabFiles,
          child: _FilesAndVersionsTab(
            item: item,
            onTranscode: () => _queueTranscode(item),
            onPromote: () => _promoteExternal(item),
          ),
        ),
      );
    }

    void openSubtitles() {
      unawaited(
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
      );
    }

    void openManage() {
      unawaited(
        showVideoManageSheet(
          context,
          title: l10n.desktopMoviesManageMedia,
          eyebrow: item.title,
          rows: [
            if (canEdit)
              VideoManageSheetRow(
                label: l10n.desktopMoviesEditDetails,
                state: l10n.desktopMoviesManageEditState,
                icon: OmniIcons.edit,
                onPressed:
                    () => unawaited(showMovieMetadataSheet(context, item)),
              ),
            if (capabilities.canManageMediaLibrary)
              VideoManageSheetRow(
                label:
                    scraped
                        ? l10n.desktopMoviesRematchMetadata
                        : l10n.desktopMoviesMatchMetadata,
                state:
                    scraped
                        ? l10n.desktopMoviesManageMatched
                        : l10n.desktopMoviesManageNotMatched,
                icon: OmniIcons.sparkle,
                onPressed:
                    () =>
                        unawaited(showMovieMatchCandidatesSheet(context, item)),
              ),
            if (mediaManager)
              VideoManageSheetRow(
                label: l10n.desktopMoviesReprobe,
                state:
                    primaryVideoSpec.isEmpty
                        ? l10n.desktopMoviesFileUnavailable
                        : primaryVideoSpec,
                icon: OmniIcons.refresh,
                onPressed: () => unawaited(_reprobe(item)),
              ),
            if (mediaManager)
              VideoManageSheetRow(
                label: l10n.desktopSeriesSubtitles,
                state:
                    subtitlesAsync.asData == null
                        ? '—'
                        : l10n.desktopMoviesManageSubtitlesState(
                          subtitlesAsync.asData!.value.length,
                        ),
                icon: OmniIcons.captions,
                onPressed: openSubtitles,
              ),
            VideoManageSheetRow(
              label: l10n.videoDetailTabFiles,
              state:
                  filesAsync.asData == null
                      ? '—'
                      : l10n.desktopMoviesManageFilesState(files.length),
              icon: OmniIcons.folder,
              onPressed: openFiles,
            ),
            if (canEdit)
              VideoManageSheetRow(
                label: l10n.desktopMoviesExportNfo,
                state: l10n.desktopMoviesManageExportNfoState,
                icon: OmniIcons.download,
                onPressed: () => unawaited(_exportNfo(item)),
              ),
            if (item.isExternalSource)
              VideoManageSheetRow(
                label: externalPromoteActionLabel(
                  l10n,
                  item,
                  ref.read(authSessionProvider).value?.user?.permissions ??
                      const <String>{},
                ),
                state: l10n.videoExternalTranscodeHint,
                icon: OmniIcons.download,
                onPressed: () => unawaited(_promoteExternal(item)),
              )
            else if (capabilities.canManageMediaLibrary)
              VideoManageSheetRow(
                label: l10n.videoTranscode,
                state:
                    filesAsync.asData?.value.transcodingEnabled == true
                        ? l10n.desktopMoviesManageTranscodeOn
                        : l10n.desktopMoviesTranscodingDisabledDescription,
                icon: OmniIcons.rotate,
                onPressed: () {
                  if (filesAsync.asData?.value.transcodingEnabled == true) {
                    unawaited(_queueTranscode(item));
                  } else {
                    showMovieFeedback(
                      context,
                      l10n.desktopMoviesTranscodeAdminManaged,
                    );
                  }
                },
              ),
          ],
        ),
      );
    }

    void openMore() {
      final actions = <VideoDetailSheetAction>[
        if (canWriteActivity)
          VideoDetailSheetAction(
            label:
                watched
                    ? l10n.desktopMoviesMarkUnwatched
                    : l10n.desktopMoviesMarkWatched,
            icon: watched ? OmniIcons.eye : OmniIcons.check,
            onPressed: () => unawaited(_toggleWatched(item, history)),
          ),
        VideoDetailSheetAction(
          label: l10n.desktopMoviesManageMedia,
          icon: OmniIcons.sparkle,
          onPressed: openManage,
        ),
        VideoDetailSheetAction(
          label: l10n.desktopMoviesCopyLink,
          icon: OmniIcons.link,
          onPressed: () {
            final url = _detailLink('/video/${Uri.encodeComponent(item.id)}');
            unawaited(Clipboard.setData(ClipboardData(text: url)));
            showMovieFeedback(context, l10n.filesCopiedClipboard);
          },
        ),
        if (canWriteActivity && hasHistoryProgress)
          VideoDetailSheetAction(
            label: l10n.videoRemoveHistoryEntry,
            icon: OmniIcons.trash,
            danger: true,
            onPressed: () => unawaited(_removeFromHistory(history)),
          ),
      ];
      unawaited(
        showVideoDetailMoreSheet(
          context,
          title: item.title,
          eyebrow: item.mediaType,
          actions: actions,
        ),
      );
    }

    final viewport = MediaQuery.sizeOf(context);
    final isTablet = ResponsiveBreakpoints.isTabletViewport(viewport);
    final isWideTablet = isTablet && viewport.width >= 900;
    final topInfoColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PosterIdentityBlock(item: item),
        const SizedBox(height: 18),
        _PlayAndEngagementStrip(
          watchlisted: watchlisted,
          favorited: favorited,
          engaging: actionState.engaging,
          primaryLabel:
              resumable
                  ? l10n.desktopMoviesResumeAt(progressPercent)
                  : l10n.videoDetailPlay,
          onPlay: () => context.push(moviePlayRoute(item.id)),
          onMore: openMore,
          onToggleWatchlist:
              canWriteActivity ? () => unawaited(_toggleWatchlist(item)) : null,
          onToggleFavorite:
              canWriteActivity
                  ? () => unawaited(_toggleFavorite(favorited))
                  : null,
        ),
        _MovieIssueBanner(
          item: item,
          onMatch:
              () => unawaited(showMovieMatchCandidatesSheet(context, item)),
          onAddSubtitle: openSubtitles,
        ),
        _MovieResumeStrip(
          item: item,
          history: history,
          onFromStart:
              () => context.push(moviePlayRoute(item.id, fromStart: true)),
        ),
      ],
    );
    final runtimeMinutes = (item.runtimeSeconds ?? 0) ~/ 60;
    final runtimeLabel =
        runtimeMinutes > 0
            ? (runtimeMinutes >= 60
                ? '${runtimeMinutes ~/ 60}h ${runtimeMinutes % 60}m'
                : '${runtimeMinutes}m')
            : '—';
    final yearValue =
        item.releaseDate?.year.toString() ??
        (item.year.isEmpty ? '—' : item.year);
    final genreValue = item.genres.isEmpty ? '—' : item.genres.first;
    final ratingValue =
        item.rating != null ? '★ ${item.rating!.toStringAsFixed(1)}' : '—';
    final sideDetailsCard = VideoDetailTabletSideDetailsCard(
      eyebrow: l10n.videoDetailTabOverview,
      entries: <(String, String)>[
        (l10n.videoYear, yearValue),
        (l10n.videoDuration, runtimeLabel),
        (l10n.videoGenre, genreValue),
        (l10n.videoRating, ratingValue),
        if (primaryVideoSpec.isNotEmpty)
          (l10n.desktopBookFormat, primaryVideoSpec),
      ],
    );
    // 对齐原型 Movies.tsx + tablet-v2.css 14A：平板宽屏采用 1.55fr : 320px 双栏编辑正文 + 6 列相似推荐。
    final bodySections = <Widget>[
      if (isWideTablet)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 155,
              child: _OverviewTab(item: item, tabletEditorial: true),
            ),
            const SizedBox(width: 44),
            SizedBox(width: 320, child: sideDetailsCard),
          ],
        )
      else if (isTablet) ...[
        _OverviewTab(item: item, tabletEditorial: true),
        const SizedBox(height: 24),
        sideDetailsCard,
      ] else
        _OverviewTab(item: item, factsStrip: _DetailMetricsStrip(item: item)),
      if (related.isNotEmpty) ...[
        const SizedBox(height: 36),
        _RelatedMoviesRail(
          title: l10n.desktopMoviesMoreLikeThis,
          items: related,
        ),
      ],
    ];

    if (isTablet) {
      return _DetailSurfaceScaffold(
        child: VideoDetailTabletShell(
          scrollController: _scrollController,
          title: item.title,
          posterHeroTag: 'movie-poster-${item.id}',
          backdropUrl: item.backdropImageUrl ?? item.posterImageUrl,
          backdropCacheKey: 'movie-backdrop:${item.id}',
          posterUrl: item.posterImageUrl ?? item.backdropImageUrl,
          posterCacheKey: 'movie-poster:${item.id}',
          canEdit: canEdit && !actionState.saving,
          onBack: () => exitDetailRoute(context, fallbackRoute: '/video'),
          onEdit: () => unawaited(showMovieMetadataSheet(context, item)),
          rightColumn: topInfoColumn,
          bodyChildren: bodySections,
        ),
      );
    }

    return _DetailSurfaceScaffold(
      child: CustomScrollView(
        controller: _scrollController,
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          _DetailSliverBackdropBar(
            title: item.title,
            posterHeroTag: 'movie-poster-${item.id}',
            backdropUrl: item.backdropImageUrl ?? item.posterImageUrl,
            backdropCacheKey: 'movie-backdrop:${item.id}',
            canEdit: canEdit && !actionState.saving,
            onBack: () => exitDetailRoute(context, fallbackRoute: '/video'),
            onEdit: () => unawaited(showMovieMetadataSheet(context, item)),
          ),
          SliverPadding(
            padding: EdgeInsets.only(
              top: 12,
              bottom: 36 + MediaQuery.paddingOf(context).bottom,
            ),
            sliver: SliverToBoxAdapter(
              child: MobileConstrainedContent(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      topInfoColumn,
                      const SizedBox(height: 12),
                      ...bodySections,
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
  seriesId: entry.seriesId,
  posterUrl: entry.posterUrl,
);
