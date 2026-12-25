import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/desktop/pages/desktop_reader_progress.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/desktop/widgets/desktop_error_view.dart';
import 'package:omninest/app/desktop/widgets/desktop_glass.dart';
import 'package:omninest/app/desktop/widgets/desktop_hover_preview.dart';
import 'package:omninest/app/desktop/widgets/desktop_skeleton.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/desktop/widgets/desktop_tilt.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/music/music_portal.dart';
import 'package:omninest/features/reader/reader_dashboard.dart';
import 'package:omninest/features/video/video_dashboard.dart';

part 'desktop_home_listening_row.dart';
part 'desktop_home_reading_card.dart';

/// 继续观看轨道（样例 `.rail` + `.wide-card`）。
class DesktopContinueRail extends ConsumerWidget {
  const DesktopContinueRail({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final dashboardAsync = ref.watch(movieDashboardProvider);
    final dashboard = dashboardAsync.asData?.value;
    if (dashboard == null && dashboardAsync.hasError) {
      return DesktopErrorView(
        message: errorReason(dashboardAsync.error!, l10n),
        onRetry: () => ref.invalidate(movieDashboardProvider),
        minHeightFactor: 0.22,
      );
    }
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final narrow = viewportWidth <= 700;
    final skeleton =
        narrow
            ? SizedBox(
              height: 260 * 9 / 16 + 16,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(bottom: 12, top: 4),
                itemCount: 3,
                separatorBuilder: (context, index) => const SizedBox(width: 19),
                itemBuilder:
                    (context, index) => SizedBox(
                      width: 260,
                      child: DesktopSkeletonBox(
                        height: 146,
                        radius: 8,
                        index: index,
                      ),
                    ),
              ),
            )
            : Row(
              children: [
                for (var index = 0; index < 3; index++) ...[
                  if (index > 0) const SizedBox(width: 19),
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: DesktopSkeletonBox(radius: 8, index: index),
                    ),
                  ),
                ],
              ],
            );
    final seenResume = <String>{};
    final resumeIds = <String>{};
    final resumeSeries = <String>{};
    final resumeMovies = <String>{};
    final resume = <MovieContinueWatching>[];
    for (final item
        in dashboard?.continueWatching ?? const <MovieContinueWatching>[]) {
      if (item.title.trim().isEmpty) continue;
      final sid = item.seriesId?.trim();
      final mid = item.movieId?.trim();
      final key =
          (sid != null && sid.isNotEmpty)
              ? 's:$sid'
              : (mid != null && mid.isNotEmpty)
              ? 'm:$mid'
              : 'v:${item.id}';
      if (!seenResume.add(key)) continue;
      resume.add(item);
      resumeIds.add(item.id);
      if (sid != null && sid.isNotEmpty) resumeSeries.add(sid);
      if (mid != null && mid.isNotEmpty) resumeMovies.add(mid);
    }
    final seenFresh = <String>{};
    final fresh = <MovieVideoItem>[];
    for (final item in dashboard?.recentlyAdded ?? const <MovieVideoItem>[]) {
      final status = item.metadataStatus.toUpperCase();
      if (status == 'FAILED' ||
          status == 'PENDING' ||
          item.title.trim().isEmpty) {
        continue;
      }
      final sid = item.seriesId?.trim();
      final mid = item.movieId?.trim();
      if (resumeIds.contains(item.id) ||
          (sid != null && resumeSeries.contains(sid)) ||
          (mid != null && resumeMovies.contains(mid))) {
        continue;
      }
      final key =
          (sid != null && sid.isNotEmpty)
              ? 's:$sid'
              : (mid != null && mid.isNotEmpty)
              ? 'm:$mid'
              : 'v:${item.id}';
      if (!seenFresh.add(key)) continue;
      fresh.add(item);
    }
    final Widget content;
    if (resume.isEmpty && fresh.isEmpty) {
      content = DesktopEmpty(
        message: l10n.desktopHomeEmptyContinue,
        icon: DesktopIcons.film,
        actionLabel: l10n.desktopAllMovies,
        onAction: () => context.go(DesktopRoutes.movies),
      );
    } else {
      final resumeItems = resume.take(3).toList(growable: false);
      final freshItems = fresh
          .take(math.max(0, 3 - resumeItems.length))
          .toList(growable: false);
      // 样例 `.home .rail`：宽屏三列网格（gap 19），700px 以下切横向滑动。
      final entries = <Widget>[
        for (var i = 0; i < resumeItems.length; i++)
          DesktopStagger(index: i, child: _ResumeCard(item: resumeItems[i])),
        for (var i = 0; i < freshItems.length; i++)
          DesktopStagger(
            index: resumeItems.length + i,
            child: _FreshCard(item: freshItems[i]),
          ),
      ];
      if (narrow) {
        content = SizedBox(
          height: 260 * 9 / 16 + 16,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(bottom: 12, top: 4),
            itemCount: entries.length,
            separatorBuilder: (context, index) => const SizedBox(width: 19),
            itemBuilder:
                (context, index) => SizedBox(width: 260, child: entries[index]),
          ),
        );
      } else {
        content = Row(
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 19),
              Expanded(
                child:
                    i < entries.length ? entries[i] : const SizedBox.shrink(),
              ),
            ],
          ],
        );
      }
    }
    return DesktopSkeletonSwitcher(
      regionId: 'home-continue-rail',
      hasData: dashboard != null,
      loading: dashboard == null && dashboardAsync.isLoading,
      skeleton: skeleton,
      child: content,
    );
  }
}

/// 首页独立的「最近入库」影视分区（对齐原型 `Home.tsx:86-98` New movies）。
class DesktopNewMoviesSection extends ConsumerWidget {
  const DesktopNewMoviesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final dashboard = ref.watch(movieDashboardProvider).asData?.value;
    if (dashboard == null) {
      return const SizedBox.shrink();
    }
    final resumeIds = <String>{};
    final resumeSeries = <String>{};
    for (final item in dashboard.continueWatching) {
      resumeIds.add(item.id);
      final sid = item.seriesId?.trim();
      if (sid != null && sid.isNotEmpty) resumeSeries.add(sid);
    }
    final seen = <String>{};
    final fresh = <MovieVideoItem>[];
    for (final item in dashboard.recentlyAdded) {
      final status = item.metadataStatus.toUpperCase();
      if (status == 'FAILED' ||
          status == 'PENDING' ||
          item.title.trim().isEmpty) {
        continue;
      }
      final sid = item.seriesId?.trim();
      if (resumeIds.contains(item.id) ||
          (sid != null && resumeSeries.contains(sid))) {
        continue;
      }
      final key = (sid != null && sid.isNotEmpty) ? 's:$sid' : 'v:${item.id}';
      if (!seen.add(key)) continue;
      fresh.add(item);
      if (fresh.length >= 6) break;
    }
    if (fresh.isEmpty) {
      return const SizedBox.shrink();
    }
    final narrow = MediaQuery.sizeOf(context).width < 700;
    final Widget rail;
    if (narrow) {
      rail = SizedBox(
        height: 260 * 9 / 16 + 16,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(bottom: 12, top: 4),
          itemCount: fresh.length,
          separatorBuilder: (_, _) => const SizedBox(width: 19),
          itemBuilder:
              (_, i) => SizedBox(
                width: 260,
                child: RepaintBoundary(child: _FreshCard(item: fresh[i])),
              ),
        ),
      );
    } else {
      final rows = <Widget>[];
      for (var start = 0; start < fresh.length; start += 3) {
        if (rows.isNotEmpty) rows.add(const SizedBox(height: 19));
        rows.add(
          Row(
            children: [
              for (var col = 0; col < 3; col++) ...[
                if (col > 0) const SizedBox(width: 19),
                Expanded(
                  child:
                      start + col < fresh.length
                          ? DesktopStagger(
                            index: start + col,
                            child: _FreshCard(item: fresh[start + col]),
                          )
                          : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        );
      }
      rail = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: rows,
      );
    }
    return DesktopSection(
      quiet: true,
      eyebrow: l10n.desktopRecentlyAdded,
      title: l10n.libraryNewMoviesTitle,
      actionLabel: l10n.desktopAllMovies,
      onAction: () => context.go(DesktopRoutes.movies),
      child: rail,
    );
  }
}

class _ResumeCard extends ConsumerWidget {
  const _ResumeCard({required this.item});

  final MovieContinueWatching item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final remaining = (100 - item.progressPercent).round().clamp(0, 100);
    void showQuickLook() {
      ref
          .read(desktopShellProvider.notifier)
          .showDetail(
            DesktopDetailData(
              id: 'film:${item.id}',
              kind: 'film',
              title: item.title,
              subtitle: item.mediaType ?? '',
              imageUrl: item.posterUrl,
              progress: item.progressPercent / 100,
              factsLabel: l10n.desktopOpenDetails,
              primary: DesktopDetailAction(
                label: l10n.desktopPlay,
                icon: DesktopIcons.play,
                onPressed:
                    (ctx, r) =>
                        desktopPush(ctx, DesktopRoutes.moviePlay(item.id)),
              ),
              secondary: DesktopDetailAction(
                label: l10n.desktopOpenDetails,
                icon: DesktopIcons.info,
                onPressed:
                    (ctx, r) => desktopPush(
                      ctx,
                      movieDetailRouteFromIds(
                        videoItemId: item.id,
                        seriesId: item.seriesId,
                      ),
                    ),
              ),
            ),
          );
    }

    return _WideCard(
      imageUrl: item.posterUrl,
      title: item.title,
      caption: l10n.desktopPercentLeft(remaining),
      progress: item.progressPercent / 100,
      videoItemId: item.id,
      seriesId: item.seriesId,
      durationSeconds: item.durationSeconds,
      positionSeconds: item.positionSeconds,
      onTap: showQuickLook,
      onPlay: () => context.push(DesktopRoutes.moviePlay(item.id)),
      onSecondaryTapDown:
          (details) => _openFilmMenu(
            context,
            ref,
            l10n,
            item.id,
            details.globalPosition,
            showQuickLook,
            seriesId: item.seriesId,
          ),
      playLabel: l10n.desktopPlayTitle(item.title),
      surface: skin,
    );
  }
}

class _FreshCard extends ConsumerWidget {
  const _FreshCard({required this.item});

  final MovieVideoItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final rawYear =
        item.releaseDate?.year.toString() ??
        item.metadata['year']?.toString().trim() ??
        '';
    final hasYear =
        item.metadataStatus.toUpperCase() != 'PENDING' && rawYear.isNotEmpty;
    final yearText = hasYear ? rawYear : '';
    final genresShort = item.genres.take(2).join(' / ');
    final captionParts = <String>[
      if (hasYear) yearText,
      if (genresShort.isNotEmpty) genresShort,
    ];
    final genresFull = item.genres.join(' / ');
    final runtimeText = item.runtimeText.trim();
    final subtitleParts = <String>[
      if (hasYear) yearText,
      if (runtimeText.isNotEmpty) runtimeText,
      if (genresFull.isNotEmpty) genresFull,
    ];
    void showQuickLook() {
      ref
          .read(desktopShellProvider.notifier)
          .showDetail(
            DesktopDetailData(
              id: 'film:${item.id}',
              kind: 'film',
              title: item.title,
              subtitle: subtitleParts.join(' · '),
              imageUrl: item.backdropImageUrl ?? item.posterImageUrl,
              badge:
                  item.rating != null
                      ? '★ ${item.rating!.toStringAsFixed(1)}'
                      : null,
              about: item.overview,
              chips: item.castMembers.map((e) => e.name).take(8).toList(),
              factsLabel: l10n.desktopOpenDetails,
              primary: DesktopDetailAction(
                label: l10n.desktopPlay,
                icon: DesktopIcons.play,
                onPressed:
                    (ctx, r) =>
                        desktopPush(ctx, DesktopRoutes.moviePlay(item.id)),
              ),
              secondary: DesktopDetailAction(
                label: l10n.desktopOpenDetails,
                icon: DesktopIcons.info,
                onPressed: (ctx, r) => desktopPush(ctx, movieDetailRoute(item)),
              ),
            ),
          );
    }

    return _WideCard(
      imageUrl: item.backdropImageUrl ?? item.posterImageUrl,
      title: item.title,
      caption: captionParts.join(' · '),
      badge: l10n.desktopHomeNewBadge,
      videoItemId: item.id,
      seriesId: item.seriesId,
      durationSeconds: item.runtimeSeconds,
      onTap: () => context.push(movieDetailRoute(item)),
      onPlay: () => context.push(DesktopRoutes.moviePlay(item.id)),
      onSecondaryTapDown:
          (details) => _openFilmMenu(
            context,
            ref,
            l10n,
            item.id,
            details.globalPosition,
            showQuickLook,
            seriesId: item.seriesId,
          ),
      playLabel: l10n.desktopPlayTitle(item.title),
      surface: DesktopSkin.of(context),
    );
  }
}

void _openFilmMenu(
  BuildContext context,
  WidgetRef ref,
  AppLocalizations l10n,
  String videoId,
  Offset position,
  VoidCallback showQuickLook, {
  String? seriesId,
}) {
  ref.read(desktopShellProvider.notifier).openMenu(position, [
    DesktopMenuItem(
      label: l10n.desktopPlay,
      icon: DesktopIcons.play,
      onPressed: () => desktopPush(context, DesktopRoutes.moviePlay(videoId)),
    ),
    DesktopMenuItem(
      label: l10n.desktopQuickLook,
      icon: DesktopIcons.panel,
      onPressed: showQuickLook,
    ),
    DesktopMenuItem(
      label: l10n.desktopOpenDetails,
      icon: DesktopIcons.info,
      onPressed:
          () => desktopPush(
            context,
            movieDetailRouteFromIds(videoItemId: videoId, seriesId: seriesId),
          ),
    ),
  ]);
}

class _WideCard extends StatelessWidget {
  const _WideCard({
    required this.imageUrl,
    required this.title,
    required this.caption,
    required this.onTap,
    required this.onPlay,
    required this.onSecondaryTapDown,
    required this.playLabel,
    required this.surface,
    this.progress,
    this.badge,
    this.videoItemId,
    this.seriesId,
    this.durationSeconds,
    this.positionSeconds,
  });

  final String? imageUrl, badge, videoItemId, seriesId;
  final String title, caption, playLabel;
  final VoidCallback onTap, onPlay;
  final GestureTapDownCallback onSecondaryTapDown;
  final DesktopSkin surface;
  final double? progress;
  final int? durationSeconds, positionSeconds;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(8);
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: DesktopTilt(
        radius: 8,
        child: DesktopHover(
          builder:
              (context, hovered) => GestureDetector(
                onTap: onTap,
                onSecondaryTapDown: onSecondaryTapDown,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(borderRadius: radius),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      DesktopCover(
                        url: imageUrl,
                        fallbackIcon: DesktopIcons.film,
                        cacheKey:
                            'desktop-home-wide-${videoItemId ?? seriesId ?? title}',
                        cacheWidth: 720,
                        cacheHeight: 405,
                        iconSize: 32,
                      ),
                      if (videoItemId != null || seriesId != null)
                        Positioned.fill(
                          child: DesktopHoverPreview(
                            active: hovered,
                            imageUrl: imageUrl,
                            videoItemId: videoItemId,
                            seriesId: seriesId,
                            durationSeconds: durationSeconds,
                            positionSeconds: positionSeconds,
                          ),
                        ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              DesktopPalette.stageBlack.withValues(alpha: 0.28),
                              DesktopPalette.stageBlack.withValues(alpha: 0.92),
                            ],
                            stops: const [0.34, 0.60, 1.0],
                          ),
                        ),
                      ),
                      if (badge != null && badge!.isNotEmpty)
                        Positioned(
                          left: 12,
                          top: 12,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.56),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.16),
                              ),
                            ),
                            child: Text(
                              badge!,
                              style: DesktopType.nano(DesktopPalette.onStage),
                            ),
                          ),
                        ),
                      Positioned(
                        left: 17,
                        right: 68,
                        bottom: 18,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DesktopType.posterTitle(
                                DesktopPalette.onStage,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              caption,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DesktopType.quietMicro(
                                DesktopPalette.onStage.withValues(alpha: 0.75),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        right: 14,
                        bottom: 16,
                        child: AnimatedOpacity(
                          duration: MotionToken.reduced(
                            context,
                            MotionToken.fast,
                          ),
                          curve: MotionToken.curve,
                          opacity: hovered ? 1 : 0,
                          alwaysIncludeSemantics: true,
                          child: DesktopHover(
                            builder:
                                (context, playHovered) => GestureDetector(
                                  onTap: onPlay,
                                  behavior: HitTestBehavior.opaque,
                                  child: Tooltip(
                                    message: playLabel,
                                    child: Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: surface.accent,
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(
                                              alpha: 0.5,
                                            ),
                                            blurRadius: 24,
                                            offset: const Offset(0, 10),
                                            spreadRadius: -6,
                                          ),
                                        ],
                                      ),
                                      child: Icon(
                                        DesktopIcons.play,
                                        size: playHovered ? 20 : 18,
                                        color: surface.accentInk,
                                      ),
                                    ),
                                  ),
                                ),
                          ),
                        ),
                      ),
                      if (progress != null && progress! > 0.01)
                        Positioned(
                          left: 17,
                          right: 17,
                          bottom: 10,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: SizedBox(
                              height: 2,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  ColoredBox(
                                    color: Colors.black.withValues(alpha: 0.42),
                                  ),
                                  FractionallySizedBox(
                                    alignment: Alignment.centerLeft,
                                    widthFactor: progress!.clamp(0.0, 1.0),
                                    child: ColoredBox(color: surface.accent),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
        ),
      ),
    );
  }
}
