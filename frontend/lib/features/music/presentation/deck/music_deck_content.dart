import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show FontFeature, ImageFilter, PathMetric;

import 'package:material_ui/material_ui.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/control_tokens.dart';
import 'package:omninest/app/theme/feature/music_colors.dart';
import 'package:omninest/app/theme/mobile_env_accent.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/mobile_action_sheet.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/mobile_sample_kit.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/workstation_dialog.dart';
import 'package:omninest/core/widgets/file_purge_confirmation.dart';
import 'package:omninest/features/files/presentation/widgets/media_import_button.dart';
import 'package:omninest/features/files/application/file_browser_controller.dart';
import 'package:omninest/features/files/application/media_import_service.dart'
    show MediaImportCompletionState;
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/application/music_daily_recommendation_controller.dart';
import 'package:omninest/features/music/application/music_scan_job_controller.dart';
import 'package:omninest/features/video/application/media_import_task_waiter.dart';
import 'package:omninest/features/music/application/music_artist_albums_controller.dart';
import 'package:omninest/features/music/application/music_selection_controller.dart';
import 'package:omninest/features/music/application/music_playback_session.dart';
import 'package:omninest/features/music/application/music_platform_library_controller.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/features/music/domain/music_playable_item.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_add_to_playlist_sheet.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_hosted_track_sheet.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_hosted_tracks_view.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_cover_grid.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_create_playlist_dialog.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_models.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_primitives.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_queue_sheet.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_track_list.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/animated_switcher_semantics.dart';
import 'package:omninest/features/music/presentation/widgets/music_metadata_edit_dialog.dart';
import 'package:omninest/features/music/presentation/widgets/music_metadata_edit_mobile_sheet.dart';
import 'package:omninest/features/music/presentation/widgets/music_playback_controls.dart';
import 'package:omninest/features/music/presentation/widgets/music_playing_bars.dart';
import 'package:omninest/app/theme/feature/music_chrome_colors.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';

part 'music_deck_content_support.dart';

part 'music_deck_content_sections.dart';

part 'music_deck_content_mobile_widgets.dart';

const int _homeContinueListeningLimit = 5;

/// Music Deck 主内容区。
class MusicDeckContent extends ConsumerWidget {
  const MusicDeckContent({
    required this.section,
    required this.libraryView,
    required this.sources,
    required this.collection,
    required this.onSectionChanged,
    required this.onLibraryViewChanged,
    required this.onOpenCollection,
    required this.onCloseCollection,
    super.key,
  });

  final MusicDeckSection section;
  final MusicDeckLibraryView libraryView;
  final Set<MusicPlatform> sources;
  final MusicDeckCollectionSelection? collection;
  final ValueChanged<MusicDeckSection> onSectionChanged;
  final ValueChanged<MusicDeckLibraryView> onLibraryViewChanged;
  final ValueChanged<MusicDeckCollectionSelection> onOpenCollection;
  final VoidCallback onCloseCollection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 仅订阅本分区会用到的中心状态切片，降低播放/收藏等无关变更的重建面。
    final center = ref.watch(
      musicCenterControllerProvider.select((async) => async.asData?.value),
    );
    final platform =
        ref.watch(musicPlatformLibraryProvider).asData?.value ??
        const MusicPlatformLibraryState();
    if (center == null) {
      return const AppLoading();
    }
    final selectedCollection = collection;
    final Widget body =
        selectedCollection != null
            ? _CollectionDetail(
              key: ValueKey<String>(
                _collectionSelectionKey(selectedCollection),
              ),
              selection: selectedCollection,
              center: center,
              platform: platform,
              onBack: onCloseCollection,
              onOpenCollection: onOpenCollection,
            )
            : switch (section) {
              MusicDeckSection.home => _HomeContent(
                key: const ValueKey<String>('section-home'),
                center: center,
                platform: platform,
                sources: sources,
                onSectionChanged: onSectionChanged,
                onOpenCollection: onOpenCollection,
                onLibraryViewChanged: onLibraryViewChanged,
              ),
              MusicDeckSection.library => _LibraryContent(
                key: const ValueKey<String>('section-library'),
                center: center,
                platform: platform,
                sources: sources,
                view: libraryView,
                onViewChanged: onLibraryViewChanged,
                onOpenCollection: onOpenCollection,
              ),
              MusicDeckSection.playlists => _PlaylistsContent(
                key: const ValueKey<String>('section-playlists'),
                center: center,
                platform: platform,
                sources: sources,
                onOpenCollection: onOpenCollection,
              ),
              MusicDeckSection.favorites => _TrackSection(
                key: const ValueKey<String>('section-favorites'),
                title: AppLocalizations.of(context).musicDeckFavorites,
                subtitle:
                    AppLocalizations.of(context).musicDeckFavoritesSubtitle,
                favoritesBanner: MobileShellScope.isHosted(context),
                // 收藏取服务端完整列表；按分区订阅，其他分区不为它多打一次请求。
                items: _favoriteItems(
                  platform,
                  sources,
                  ref.watch(musicFavoriteTracksProvider).asData?.value ??
                      const <MusicTrack>[],
                ),
                center: center,
                onSectionChanged: onSectionChanged,
                onOpenCollection: onOpenCollection,
              ),
              MusicDeckSection.recent => _TrackSection(
                key: const ValueKey<String>('section-recent'),
                title: AppLocalizations.of(context).musicDeckRecent,
                subtitle: AppLocalizations.of(context).musicDeckRecentSubtitle,
                items: _recentItems(center, sources),
                center: center,
                isRecentSection: true,
                onSectionChanged: onSectionChanged,
                onOpenCollection: onOpenCollection,
              ),
              MusicDeckSection.localManagement => _LocalManagementContent(
                key: const ValueKey<String>('section-localManagement'),
                center: center,
              ),
            };
    return AnimatedSwitcher(
      duration: MotionToken.reduced(context, MotionToken.pageSwitch),
      switchInCurve: MotionToken.curve,
      switchOutCurve: MotionToken.curveIn,
      layoutBuilder:
          (currentChild, previousChildren) => excludeExitingSemanticsStack(
            currentChild,
            previousChildren,
            fit: StackFit.expand,
          ),
      transitionBuilder: semanticsSafeFadeTransition,
      child: body,
    );
  }
}

class _HomeContent extends ConsumerWidget {
  const _HomeContent({
    required this.center,
    required this.platform,
    required this.sources,
    required this.onSectionChanged,
    required this.onOpenCollection,
    required this.onLibraryViewChanged,
    super.key,
  });

  final MusicCenterState center;
  final MusicPlatformLibraryState platform;
  final Set<MusicPlatform> sources;
  final ValueChanged<MusicDeckSection> onSectionChanged;
  final ValueChanged<MusicDeckCollectionSelection> onOpenCollection;
  final ValueChanged<MusicDeckLibraryView> onLibraryViewChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final dailyRecommendation = ref.watch(musicDailyRecommendationProvider);
    final dailySectionVisible =
        dailyRecommendation.isLoading ||
        dailyRecommendation.hasError ||
        dailyRecommendation.asData?.value != null;
    final recent = _recentItems(
      center,
      sources,
    ).take(_homeContinueListeningLimit).toList(growable: false);
    final covers = _playlistCoverItems(
      context,
      center,
      platform,
      sources,
      onOpenCollection,
    ).take(8).toList(growable: false);
    final hosted = MobileShellScope.isHosted(context);
    if (hosted) {
      return _hostedHomeBody(
        context,
        ref,
        l10n: l10n,
        center: center,
        covers: covers,
        recent: recent,
        sources: sources,
        dailyVisible: dailySectionVisible,
        onSectionChanged: onSectionChanged,
        onOpenCollection: onOpenCollection,
        onLibraryViewChanged: onLibraryViewChanged,
      );
    }
    // 桌面态卡片已带播放条避让，仅留小余量；紧凑态播放条在布局流内，保留完整避让。
    final compact = hosted || MediaQuery.sizeOf(context).width < 760;
    return SingleChildScrollView(
      padding: EdgeInsets.only(bottom: compact ? 112 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _NowPlayingFocusStrip(center: center),
          const SizedBox(height: 28),
          _SectionTitle(
            title: l10n.musicDeckContinueListening,
            actionLabel: l10n.musicViewAllSimple,
            onAction: () => onSectionChanged(MusicDeckSection.recent),
          ),
          const SizedBox(height: 10),
          if (recent.isEmpty)
            _InlineEmpty(message: l10n.musicDeckRecentEmpty)
          else
            SizedBox(
              // 条带不做无限滚动（滚动劫持）：截断 20 条，完整列表走历史页。
              height: (recent.length > 20 ? 20 : recent.length) * 66,
              child: MusicDeckTrackList(
                items: recent,
                scrollable: false,
                currentPlayableKey: center.currentItem?.playableKey,
                onPlay:
                    (index) => ref
                        .read(musicCenterControllerProvider.notifier)
                        .playItems(recent, startIndex: index),
                onToggleFavorite: _favoriteHandler(context, ref),
                onDelete: _deleteTrackHandler(context, ref),
                onEnqueue: _enqueueTrackHandler(context, ref),
                onAddToPlaylist: _addToPlaylistHandler(context, ref),
              ),
            ),
          const SizedBox(height: 28),
          if (dailySectionVisible) ...[
            _DailyRecommendationSection(
              recommendation: dailyRecommendation,
              onOpenCollection: onOpenCollection,
            ),
            const SizedBox(height: 28),
          ],
          _SectionTitle(
            title: l10n.musicDeckYourCollections,
            actionLabel: l10n.musicViewAllSimple,
            onAction: () => onSectionChanged(MusicDeckSection.playlists),
          ),
          const SizedBox(height: 12),
          if (covers.isEmpty)
            _InlineEmpty(message: l10n.musicPlaylistsEmptyHint)
          else
            MusicDeckCoverShelf(items: covers),
          if (platform.failures.isNotEmpty) ...[
            const SizedBox(height: 24),
            _PartialFailureBanner(
              message: l10n.musicDeckPartialSourceFailure,
              onRetry:
                  () =>
                      ref.read(musicPlatformLibraryProvider.notifier).refresh(),
            ),
          ],
        ],
      ),
    );
  }
}

class _DailyRecommendationSection extends ConsumerWidget {
  const _DailyRecommendationSection({
    required this.recommendation,
    required this.onOpenCollection,
  });

  final AsyncValue<DailyRecommendedTracks?> recommendation;
  final ValueChanged<MusicDeckCollectionSelection> onOpenCollection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final value = recommendation.asData?.value;
    final onOpenAll =
        value == null || value.tracks.isEmpty
            ? null
            : () =>
                onOpenCollection(DailyRecommendationMusicDeckCollection(value));
    final hosted = MobileShellScope.isHosted(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hosted)
          _MusicSectionHeader(
            eyebrow: l10n.musicDailyRecommendationTitle,
            title: l10n.musicDailyRecommendationSection,
            action:
                onOpenAll == null
                    ? null
                    : _MusicSectionAction(
                      label: l10n.musicViewAllSimple,
                      onTap: onOpenAll,
                    ),
          )
        else
          _SectionTitle(
            title: l10n.musicDailyRecommendationSection,
            actionLabel: onOpenAll == null ? null : l10n.musicViewAllSimple,
            onAction: onOpenAll,
          ),
        const SizedBox(height: 12),
        recommendation.when(
          data: (value) {
            if (value == null) {
              return const SizedBox.shrink();
            }
            if (value.tracks.isEmpty) {
              return _InlineEmpty(message: l10n.musicDailyRecommendationEmpty);
            }
            if (value.tracks.length < 2) {
              final item = MusicDeckCoverItem(
                id:
                    '${value.platform}:daily:${value.recommendationDate.toIso8601String()}',
                title: l10n.musicDailyRecommendationTitle,
                subtitle: l10n.musicDailyRecommendationTrackCount(
                  value.tracks.length,
                ),
                imageUrl: value.listCoverUrl,
                platform: MusicPlatform.netease,
                overlayPlatformBadge: true,
                icon: Icons.today_rounded,
                onTap:
                    () => onOpenCollection(
                      DailyRecommendationMusicDeckCollection(value),
                    ),
              );
              return MusicDeckCoverShelf(items: [item]);
            }
            final platform = MusicPlatform.fromApiValue(value.platform);
            // 队列载入全量推荐曲目（替换旧队列），卡片仅展示前 10 张。
            final playableItems = value.tracks
                .map(MusicPlayableItem.online)
                .toList(growable: false);
            final items = <MusicDeckCoverItem>[
              for (
                var index = 0;
                index < playableItems.length && index < 10;
                index++
              )
                MusicDeckCoverItem(
                  id:
                      '${value.platform}:daily:${value.recommendationDate.toIso8601String()}:${playableItems[index].playableKey}',
                  title: playableItems[index].track.title,
                  subtitle: playableItems[index].track.artistName,
                  imageUrl:
                      playableItems[index].track.listCoverUrl ??
                      playableItems[index].track.coverUrl,
                  platform: platform,
                  overlayPlatformBadge: true,
                  onTap: () {
                    unawaited(
                      ref
                          .read(musicCenterControllerProvider.notifier)
                          .playItems(playableItems, startIndex: index),
                    );
                    if (hosted) {
                      unawaited(context.push('/music/now-playing'));
                    }
                  },
                ),
            ];
            final shelfItemWidth =
                hosted &&
                        ResponsiveBreakpoints.isTabletViewport(
                          MediaQuery.sizeOf(context),
                        )
                    ? 164.0
                    : 142.0;
            return MusicDeckCoverShelf(items: items, itemWidth: shelfItemWidth);
          },
          error:
              (error, stackTrace) => _PartialFailureBanner(
                message: l10n.musicDailyRecommendationLoadFailed,
                onRetry:
                    () =>
                        ref
                            .read(musicDailyRecommendationProvider.notifier)
                            .retry(),
              ),
          loading: () => const _DailyRecommendationSkeleton(),
          // 不开启「reload 期间保留旧值」：isReloading 的唯一来源是会话世代
          // 变化（换号），此时必须显示骨架而非上一账号数据；同账号刷新
          // 走 invalidate（isRefreshing），默认 skipLoadingOnRefresh 已
          // 保证不闪骨架。
        ),
      ],
    );
  }
}

class _DailyRecommendationSkeleton extends StatelessWidget {
  const _DailyRecommendationSkeleton();

  @override
  Widget build(BuildContext context) {
    // 卡式槽位等数时保持版面即可：岛内已有内容与底部进度各自有动画，
    // 这里再画一个转圈就是同屏多份加载动画。
    return const SizedBox(
      width: 142,
      height: 196,
      child: MobileSkeletonBlock(height: 196, width: 142),
    );
  }
}

class _NowPlayingFocusStrip extends ConsumerWidget {
  const _NowPlayingFocusStrip({required this.center});

  final MusicCenterState center;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final track = center.activeTrack;
    return MusicDeckGlass(
      opacity: 0.16,
      blur: 10,
      padding: const EdgeInsets.all(16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 520;
          final coverSize = compact ? 82.0 : 116.0;
          return ConstrainedBox(
            constraints: BoxConstraints(minHeight: compact ? 96 : 142),
            child: Row(
              children: [
                SizedBox.square(
                  dimension: coverSize,
                  child: MusicDeckArtwork(
                    title: track?.title ?? '',
                    imageUrl: track?.listCoverUrl,
                  ),
                ),
                SizedBox(width: compact ? 13 : 20),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        center.currentItem == null
                            ? l10n.musicDeckLibraryReady
                            : l10n.musicDeckNowPlaying,
                        // 眉标用中性次级色；品牌青绿仅保留给交互与激活态，
                        // 避免大面积绿色文字主导页面。
                        style: TextStyle(
                          color: context.musicColors.onSurfaceVariant,
                          fontSize: AppTypography.labelSmall,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.2,
                        ),
                      ),
                      SizedBox(height: compact ? 4 : 7),
                      Text(
                        track?.title ?? l10n.musicDeckSelectTrack,
                        maxLines: compact ? 2 : 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.musicColors.onSurface,
                          fontSize: compact ? 17 : 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        track == null
                            ? l10n.musicDeckLibrarySummary(
                              center.tracks.length,
                              center.albums.length,
                            )
                            : '${track.artistName} · ${track.albumTitle}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.musicColors.onSurfaceVariant,
                          fontSize: compact ? 11 : 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                MusicPlaybackButton(
                  buttonSize:
                      compact
                          ? MusicPlaybackButtonSize.compact
                          : MusicPlaybackButtonSize.regular,
                  isPlaying: center.isPlaying,
                  tooltip: center.isPlaying ? l10n.musicPause : l10n.musicPlay,
                  onPressed:
                      track == null
                          ? null
                          : () =>
                              ref
                                  .read(musicCenterControllerProvider.notifier)
                                  .togglePlayback(),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _LibraryContent extends ConsumerWidget {
  const _LibraryContent({
    required this.center,
    required this.platform,
    required this.sources,
    required this.view,
    required this.onViewChanged,
    required this.onOpenCollection,
    super.key,
  });

  final MusicCenterState center;
  final MusicPlatformLibraryState platform;
  final Set<MusicPlatform> sources;
  final MusicDeckLibraryView view;
  final ValueChanged<MusicDeckLibraryView> onViewChanged;
  final ValueChanged<MusicDeckCollectionSelection> onOpenCollection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final hosted = MobileShellScope.isHosted(context);
    final selection = ref.watch(musicSelectionControllerProvider);
    final header =
        selection.selectionMode
            ? _MusicBatchActionBar(center: center, selection: selection)
            : _LibraryHeader(view: view, onViewChanged: onViewChanged);
    final tracksList = MusicDeckTrackList(
      items: _libraryItems(center, platform, sources),
      scrollable: !hosted,
      currentPlayableKey: center.currentItem?.playableKey,
      isPlaying: center.isPlaying,
      selectedIds: selection.selectionMode ? selection.selectedIds : null,
      onLongPress:
          selection.selectionMode
              ? null
              : (item) => ref
                  .read(musicSelectionControllerProvider.notifier)
                  .enterSelectionMode(item.track.id),
      onPlay: (index) {
        if (selection.selectionMode) {
          final item = _libraryItems(center, platform, sources)[index];
          ref
              .read(musicSelectionControllerProvider.notifier)
              .toggle(item.track.id);
          return;
        }
        final items = _libraryItems(center, platform, sources);
        ref
            .read(musicCenterControllerProvider.notifier)
            .playItems(
              items,
              startIndex: index,
              source: MusicQueueSource(
                kind: MusicQueueSourceKind.library,
                platforms: sources.map((item) => item.apiValue).toList(),
              ),
            );
      },
      onToggleFavorite: _favoriteHandler(context, ref),
      onDelete: _deleteTrackHandler(context, ref),
      onEnqueue: _enqueueTrackHandler(context, ref),
      onAddToPlaylist: _addToPlaylistHandler(context, ref),
      onMore:
          hosted
              ? (item) => unawaited(
                showMusicHostedTrackActionsSheet(
                  context,
                  ref,
                  item: item,
                  center: center,
                  onOpenCollection: onOpenCollection,
                  onDelete:
                      item.ref is LocalMusicRef
                          ? () => _deleteTrackHandler(context, ref)(item)
                          : null,
                ),
              )
              : null,
      onReachEnd:
          (center.hasMoreTracks ||
                  platform.hasMoreLikedTracks(
                    sources
                        .where((item) => item != MusicPlatform.local)
                        .map((item) => item.apiValue),
                  ))
              ? () {
                if (center.hasMoreTracks) {
                  ref
                      .read(musicCenterControllerProvider.notifier)
                      .loadMoreTracks();
                }
                ref
                    .read(musicPlatformLibraryProvider.notifier)
                    .loadMoreLikedTracks(
                      sources
                          .where((item) => item != MusicPlatform.local)
                          .map((item) => item.apiValue),
                    );
              }
              : null,
      footer:
          (center.tracksLoadingMore || platform.loadingMoreLiked)
              ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
              : null,
    );
    // 托管移动端曲库 → 歌曲视图：向视图传递当前所有可用来源的全集，由视图内的来源切换直接同步全局
    // `musicDeckSourceSelectionProvider`，避免顶栏筛选与曲目页筛选脱节。
    if (hosted && view == MusicDeckLibraryView.tracks) {
      final favoriteTracks =
          ref.watch(musicFavoriteTracksProvider).asData?.value ??
          const <MusicTrack>[];
      final availableSources = <MusicPlatform>{
        MusicPlatform.local,
        for (final status in platform.connectedStatuses)
          if (MusicPlatform.tryFromApiValue(status.platform) case final p?) p,
        for (final entry in platform.likedTracksByPlatform.entries)
          if (entry.value.items.isNotEmpty)
            if (MusicPlatform.tryFromApiValue(entry.key) case final p?) p,
      };
      return MusicHostedLibraryTracksView(
        header: header,
        view: view,
        onViewChanged: onViewChanged,
        allItems: _libraryItems(center, platform, availableSources),
        favoriteItems: _favoriteItems(
          platform,
          availableSources,
          favoriteTracks,
        ),
        center: center,
        selection: selection,
        onOpenCollection: onOpenCollection,
        onToggleFavorite: _favoriteHandler(context, ref),
        onDelete: _deleteTrackHandler(context, ref),
        onEnqueue: _enqueueTrackHandler(context, ref),
        onAddToPlaylist: _addToPlaylistHandler(context, ref),
        sources: sources,
        availableSources: availableSources,
        onReachEnd: tracksList.onReachEnd,
        footer: tracksList.footer,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        header,
        const SizedBox(height: 14),
        Expanded(
          child: switch (view) {
            MusicDeckLibraryView.tracks => tracksList,
            MusicDeckLibraryView.albums => MusicDeckCoverGrid(
              items: _albumCoverItems(
                center,
                platform,
                sources,
                onOpenCollection,
              ),
              emptyTitle: l10n.musicLibraryAlbumsEmptyTitle,
              emptyMessage: l10n.musicLibraryAlbumsEmptyMessage,
            ),
            MusicDeckLibraryView.genres => _GenresContent(
              center: center,
              platform: platform,
              sources: sources,
            ),
            MusicDeckLibraryView.artists => MusicDeckCoverGrid(
              items: _artistCoverItems(
                l10n,
                center,
                platform,
                sources,
                onOpenCollection,
              ),
              emptyTitle: l10n.musicLibraryArtistsEmptyTitle,
              emptyMessage: l10n.musicLibraryArtistsEmptyMessage,
            ),
          },
        ),
      ],
    );
  }
}

class _PlaylistsContent extends ConsumerWidget {
  const _PlaylistsContent({
    required this.center,
    required this.platform,
    required this.sources,
    required this.onOpenCollection,
    super.key,
  });

  final MusicCenterState center;
  final MusicPlatformLibraryState platform;
  final Set<MusicPlatform> sources;
  final ValueChanged<MusicDeckCollectionSelection> onOpenCollection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final hosted = MobileShellScope.isHosted(context);
    final canCreateLocal = sources.contains(MusicPlatform.local);
    final items = _playlistCoverItems(
      context,
      center,
      platform,
      sources,
      onOpenCollection,
      onEdit: (playlist) => _showEditPlaylistDialog(context, ref, playlist),
      onDelete: (playlist) => _confirmDeletePlaylist(context, ref, playlist),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!hosted) ...[
          _ContentHeader(
            title: l10n.musicDeckPlaylists,
            subtitle: l10n.musicDeckPlaylistsSubtitle,
            trailing:
                canCreateLocal
                    ? OutlinedButton.icon(
                      onPressed: () => _showCreatePlaylistDialog(context, ref),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: context.musicColors.onSurface,
                      ),
                      icon: const Icon(
                        Icons.add_rounded,
                        size: AppControlTokens.buttonIconSize,
                      ),
                      label: Text(l10n.musicCreatePlaylist),
                    )
                    : null,
          ),
          const SizedBox(height: 16),
        ],
        Expanded(
          child:
              (items.isEmpty && !(hosted && canCreateLocal))
                  ? _InlineEmpty(message: l10n.musicPlaylistsEmptyHint)
                  : MusicDeckCoverGrid(
                    items: items,
                    leadingTile:
                        (hosted && canCreateLocal)
                            ? _HostedNewPlaylistTile(
                              label: l10n.musicCreatePlaylist,
                              subtitle: l10n.musicNewPlaylistHint,
                              onTap:
                                  () => _showCreatePlaylistDialog(context, ref),
                            )
                            : null,
                  ),
        ),
      ],
    );
  }
}

/// 托管歌单网格首格的虚线「新建歌单」卡（对齐原型 `.mu-new`：
/// 正方形虚线框仅承载居中 `+` 图标，标题置于框下与相邻歌单封面标题齐平）。
class _HostedNewPlaylistTile extends StatelessWidget {
  const _HostedNewPlaylistTile({
    required this.label,
    required this.onTap,
    this.subtitle,
  });

  final String label;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          OmniHaptic.tap();
          onTap();
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Builder(
                builder: (context) {
                  final isTablet = ResponsiveBreakpoints.isTabletViewport(
                    MediaQuery.sizeOf(context),
                  );
                  final tb = isTablet ? TabletV2Tokens.of(context) : null;
                  final noBlur =
                      tb == null ||
                      tb.isSolid ||
                      LowPerfScope.disablesBlur(context);
                  final radius = isTablet ? 14.0 : 18.0;
                  final box = CustomPaint(
                    painter: _DashedRoundedBorderPainter(
                      color: tb?.line2 ?? env.line25,
                      radius: radius,
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: tb != null ? tb.panelColor : env.surfaceTint,
                        gradient: tb?.panelGradient,
                        borderRadius: BorderRadius.circular(radius),
                      ),
                      child: Center(
                        child: OmniIcon(
                          icon: OmniIcons.plus,
                          size: 24,
                          color: tb?.panelInk2 ?? env.inkMuted,
                        ),
                      ),
                    ),
                  );
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(radius),
                    child:
                        noBlur
                            ? box
                            : MobileEnvBlur(
                              sigma: tb.blurSigma,
                              saturation: tb.blurSaturation,
                              child: box,
                            ),
                  );
                },
              ),
            ),
            const SizedBox(height: 9),
            Builder(
              builder: (context) {
                final isTablet = ResponsiveBreakpoints.isTabletViewport(
                  MediaQuery.sizeOf(context),
                );
                final tb = isTablet ? TabletV2Tokens.of(context) : null;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: tb?.canvasInk ?? env.ink,
                        fontSize: AppTypography.bodySmall,
                        fontWeight: FontWeight.w600,
                        shadows: tb?.canvasShadows,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tb?.canvasMuted ?? env.inkMuted,
                          fontSize: AppTypography.labelFloor,
                          shadows: tb?.canvasShadows,
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _DashedRoundedBorderPainter extends CustomPainter {
  const _DashedRoundedBorderPainter({
    required this.color,
    required this.radius,
  });

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    final paint =
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2;
    const dash = 6.0;
    const gap = 5.0;
    for (final PathMetric metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = math.min(distance + dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRoundedBorderPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.radius != radius;
  }
}

String _collectionSelectionKey(MusicDeckCollectionSelection selection) {
  return switch (selection) {
    LocalMusicDeckCollection(:final playlist) => 'local-pl-${playlist.id}',
    OnlineMusicDeckCollection(:final playlist) =>
      'online-pl-${playlist.platform}-${playlist.playlistId}',
    DailyRecommendationMusicDeckCollection(:final recommendation) =>
      'daily-${recommendation.platform}-${recommendation.recommendationDate.toIso8601String()}',
    AlbumMusicDeckCollection(:final album) => 'album-${album.id}',
    ArtistMusicDeckCollection(:final artist) => 'artist-${artist.id}',
    OnlineAlbumMusicDeckCollection(:final platform, :final title) =>
      'online-album-${platform.apiValue}-$title',
    OnlineArtistMusicDeckCollection(:final platform, :final name) =>
      'online-artist-${platform.apiValue}-$name',
  };
}

/// 曲库批量操作条：全选、加入歌单、下一首播放与退出多选。
class _MusicBatchActionBar extends ConsumerWidget {
  const _MusicBatchActionBar({required this.center, required this.selection});

  final MusicCenterState center;
  final MusicSelectionState selection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final hosted = MobileShellScope.isHosted(context);
    final env = context.env;
    final colors = context.musicColors;
    final notifier = ref.read(musicSelectionControllerProvider.notifier);
    final bgColor =
        hosted
            ? env.surfaceTint
            : colors.surfaceContainerHigh.withValues(alpha: 0.5);
    final borderColor =
        hosted ? env.line10 : colors.outline.withValues(alpha: 0.4);
    final inkColor = hosted ? env.ink : colors.onSurface;
    final actionStyle =
        hosted ? TextButton.styleFrom(foregroundColor: env.accentInk) : null;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(hosted ? 14 : 8),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Text(
            l10n.musicSelectionCount(selection.selectedIds.length),
            style: TextStyle(
              color: inkColor,
              fontSize: AppTypography.bodyMedium,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              reverse: true,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    style: actionStyle,
                    onPressed:
                        () => notifier.selectAll(
                          center.tracks.map((track) => track.id),
                        ),
                    child: Text(l10n.musicSelectionSelectAll),
                  ),
                  TextButton(
                    style: actionStyle,
                    onPressed:
                        selection.hasSelection
                            ? () => _addToPlaylist(context, ref)
                            : null,
                    child: Text(l10n.musicAddToPlaylist),
                  ),
                  TextButton(
                    style: actionStyle,
                    onPressed:
                        selection.hasSelection
                            ? () => _enqueue(context, ref)
                            : null,
                    child: Text(l10n.musicPlayNext),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: l10n.musicSelectionExit,
            onPressed: notifier.exitSelectionMode,
            icon: Icon(Icons.close_rounded, size: 18, color: inkColor),
          ),
        ],
      ),
    );
  }

  Future<void> _addToPlaylist(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final playlist = await _showPlaylistPicker(context, ref);
    if (playlist == null || !context.mounted) {
      return;
    }
    final notifier = ref.read(musicSelectionControllerProvider.notifier);
    final results = await notifier.addSelectedToPlaylist(
      playlist,
      center.tracks,
    );
    if (!context.mounted) {
      return;
    }
    final success = results.where((item) => item.success).length;
    final failedTitles =
        results
            .where((item) => !item.success)
            .map((item) => item.title)
            .toList();
    final failed = failedTitles.length;
    final text =
        failed == 0
            ? l10n.musicBatchAddedToPlaylist(success, playlist.name)
            : '${l10n.musicBatchPartial(success, failed)}'
                ' · ${l10n.musicBatchFailedTitles(failedTitles.join(', '))}';
    showOmniFeedback(context, text);
  }

  Future<void> _enqueue(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(musicSelectionControllerProvider.notifier);
    final results = notifier.enqueueSelected(center.tracks);
    notifier.exitSelectionMode();
    if (!context.mounted) {
      return;
    }
    final success = results.where((item) => item.success).length;
    showOmniFeedback(context, l10n.musicBatchEnqueued(success));
  }

  Future<MusicPlaylist?> _showPlaylistPicker(
    BuildContext context,
    WidgetRef ref,
  ) async {
    MusicPlaylist? selected;
    final ambience = MobileSheetAmbience.capture(context);
    final l10n = AppLocalizations.of(context);
    await showMobileModalSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      presentation: MobileSheetPresentation.bottomSheet,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final playlists = center.playlists;
        return MobileSheetSemantics(
          child: ambience.wrap(
            Builder(
              builder: (ctx) {
                final env = ctx.env;
                return MobileModalGlassShell(
                  child: SafeArea(
                    top: false,
                    bottom: !isMobileTabletModal(ctx),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.sizeOf(ctx).height * 0.65,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const MobileSheetDragHandle(
                            topMargin: 10,
                            bottomMargin: 4,
                          ),
                          MobileSheetTitleBar(
                            eyebrow: l10n.moduleMusicTitle,
                            title: l10n.musicAddToPlaylist,
                          ),
                          Divider(height: 1, color: env.line09),
                          Flexible(
                            child: ListView.separated(
                              shrinkWrap: true,
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              itemCount: playlists.length,
                              separatorBuilder:
                                  (_, _) => Divider(
                                    height: 1,
                                    indent: 20,
                                    endIndent: 20,
                                    color: env.line07,
                                  ),
                              itemBuilder: (context, index) {
                                final playlist = playlists[index];
                                return ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                  ),
                                  title: Text(
                                    playlist.name,
                                    style: TextStyle(
                                      color: env.ink,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Text(
                                    l10n.musicDeckTrackCount(
                                      playlist.trackCount,
                                    ),
                                    style: TextStyle(
                                      color: env.inkMuted,
                                      fontSize: AppTypography.labelSmall,
                                    ),
                                  ),
                                  onTap: () {
                                    selected = playlist;
                                    Navigator.of(sheetContext).pop();
                                  },
                                );
                              },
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
        );
      },
    );
    return selected;
  }
}

/// 艺人详情页的专辑横向封面架，进入详情时按需加载。
class _ArtistAlbumsShelf extends ConsumerStatefulWidget {
  const _ArtistAlbumsShelf({required this.artistId, required this.onOpenAlbum});

  final String artistId;
  final ValueChanged<MusicAlbum> onOpenAlbum;

  @override
  ConsumerState<_ArtistAlbumsShelf> createState() => _ArtistAlbumsShelfState();
}

class _ArtistAlbumsShelfState extends ConsumerState<_ArtistAlbumsShelf> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref
            .read(musicArtistAlbumsControllerProvider.notifier)
            .ensureLoaded(widget.artistId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(musicArtistAlbumsControllerProvider);
    final albums = state.albumsByArtist[widget.artistId];
    if (albums == null || albums.isEmpty) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final items = [
      for (final album in albums)
        MusicDeckCoverItem(
          id: album.id,
          title: album.title,
          subtitle: l10n.musicDeckTrackCount(album.trackCount),
          imageUrl: album.listCoverUrl,
          icon: Icons.album_rounded,
          onTap: () => widget.onOpenAlbum(album),
        ),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: MusicDeckCoverShelf(items: items),
    );
  }
}

/// 流派浏览：客户端聚合本地曲目 genre → 计数，点按流派过滤曲目。
class _GenresContent extends ConsumerStatefulWidget {
  const _GenresContent({
    required this.center,
    required this.platform,
    required this.sources,
  });

  final MusicCenterState center;
  final MusicPlatformLibraryState platform;
  final Set<MusicPlatform> sources;

  @override
  ConsumerState<_GenresContent> createState() => _GenresContentState();
}

class _GenresContentState extends ConsumerState<_GenresContent> {
  String? _selectedGenre;
  List<MusicTrack>? _groupedTracks;
  Map<String, List<MusicTrack>>? _groupedByGenre;

  /// 按曲目列表身份缓存分组：中心状态每次发布都是新实例，但 `tracks` 列表
  /// 通常原样传递，列表未变时不再整表重分组。
  Map<String, List<MusicTrack>> _groupByGenre(List<MusicTrack> tracks) {
    final cached = _groupedByGenre;
    if (cached != null && identical(_groupedTracks, tracks)) {
      return cached;
    }
    final result = <String, List<MusicTrack>>{};
    for (final track in tracks) {
      final genre = track.genre?.trim();
      if (genre == null || genre.isEmpty) {
        continue;
      }
      result.putIfAbsent(genre, () => []).add(track);
    }
    _groupedTracks = tracks;
    _groupedByGenre = result;
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final byGenre = _groupByGenre(widget.center.tracks);
    final genres = byGenre.keys.toList()..sort();
    if (genres.isEmpty) {
      return _InlineEmpty(message: l10n.musicGenresEmpty);
    }
    final selectedGenre =
        _selectedGenre != null && genres.contains(_selectedGenre)
            ? _selectedGenre!
            : null;
    final filteredTracks =
        selectedGenre == null ? <MusicTrack>[] : byGenre[selectedGenre]!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            children: [
              for (final genre in genres)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text('$genre (${byGenre[genre]!.length})'),
                    selected: selectedGenre == genre,
                    onSelected: (selected) {
                      setState(() {
                        _selectedGenre = selected ? genre : null;
                      });
                    },
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child:
              selectedGenre == null
                  ? Center(
                    child: Text(
                      l10n.musicGenresPickHint,
                      style: TextStyle(
                        color: context.musicColors.onSurfaceVariant,
                      ),
                    ),
                  )
                  : MusicDeckTrackList(
                    items: filteredTracks
                        .map(MusicPlayableItem.local)
                        .toList(growable: false),
                    currentPlayableKey: widget.center.currentItem?.playableKey,
                    onPlay:
                        (index) => ref
                            .read(musicCenterControllerProvider.notifier)
                            .playItems(
                              filteredTracks
                                  .map(MusicPlayableItem.local)
                                  .toList(growable: false),
                              startIndex: index,
                            ),
                    onToggleFavorite: _favoriteHandler(context, ref),
                    onDelete: _deleteTrackHandler(context, ref),
                    onEnqueue: _enqueueTrackHandler(context, ref),
                    onAddToPlaylist: _addToPlaylistHandler(context, ref),
                  ),
        ),
      ],
    );
  }
}

/// 本地资源分区：导入、刮削、扫描入口与曲目行的编辑/删除动作。
class _LocalManagementContent extends ConsumerWidget {
  const _LocalManagementContent({required this.center, super.key});

  final MusicCenterState center;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scanJob = ref.watch(musicScanJobControllerProvider);
    final activeScan = scanJob.job ?? center.lastScanJob;
    final scanRunning = scanJob.polling;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ContentHeader(
          title: l10n.musicDeckLocalManagement,
          subtitle: l10n.musicLocalManagementSubtitle,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 三个操作按钮统一为描边样式 + 中性前景，
              // 不使用主题 primary（模块语境下为绿色）。
              MediaImportButton(
                subsystemDirectory: 'Music',
                allowSharedSpace: true,
                acceptedExtensions: const [
                  'mp3',
                  'flac',
                  'aac',
                  'm4a',
                  'ogg',
                  'opus',
                  'wav',
                  'wma',
                  'ape',
                  'aiff',
                  'aif',
                  'alac',
                ],
                onImportComplete: () async {
                  // 上传完成后立即扫描，把新文件导入曲库并刷新列表。
                  await ref
                      .read(musicScanJobControllerProvider.notifier)
                      .startScan();
                  if (!context.mounted) {
                    return;
                  }
                  await ref
                      .read(musicCenterControllerProvider.notifier)
                      .refresh();
                },
                onImportCompleteWithOptions: (
                  result, {
                  required matchMetadata,
                }) async {
                  final waiter = ref.read(mediaImportTaskWaiterProvider);
                  for (final imported in result.imported) {
                    final taskId = imported.mediaAutoImportTaskId;
                    if (taskId == null || taskId.isEmpty) continue;
                    await waiter.waitForTerminal(taskId);
                    if (!context.mounted) return null;
                  }
                  if (!context.mounted) return null;
                  await ref
                      .read(musicScanJobControllerProvider.notifier)
                      .startScan();
                  if (!context.mounted) return null;
                  await ref
                      .read(musicCenterControllerProvider.notifier)
                      .refresh();
                  return MediaImportCompletionState.completed;
                },
                onExistingFilesPicked: ({
                  required fileNodeIds,
                  required spaceType,
                  required matchMetadata,
                }) async {
                  final tasks = await ref
                      .read(fileBrowserControllerProvider.notifier)
                      .requestMediaImports(
                        fileNodeIds: fileNodeIds,
                        mediaType: 'MUSIC',
                      );
                  if (!context.mounted) return null;
                  final waiter = ref.read(mediaImportTaskWaiterProvider);
                  for (final task in tasks) {
                    await waiter.waitForTerminal(task.taskId);
                    if (!context.mounted) return null;
                  }
                  if (!context.mounted) return null;
                  await ref
                      .read(musicCenterControllerProvider.notifier)
                      .refresh();
                  return MediaImportCompletionState.completed;
                },
                style: ImportButtonStyle.outlinedButton,
                color: context.musicColors.onSurface,
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: () => _confirmScrapeLibrary(context, ref),
                style: OutlinedButton.styleFrom(
                  foregroundColor: context.musicColors.onSurface,
                ),
                icon: const Icon(
                  Icons.travel_explore_rounded,
                  size: AppControlTokens.buttonIconSize,
                ),
                label: Text(l10n.musicScrapeLibrary),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed:
                    scanRunning ? null : () => _confirmStartScan(context, ref),
                style: OutlinedButton.styleFrom(
                  foregroundColor: context.musicColors.onSurface,
                ),
                icon: const Icon(
                  Icons.radar_rounded,
                  size: AppControlTokens.buttonIconSize,
                ),
                label: Text(l10n.musicStartScan),
              ),
            ],
          ),
        ),
        if (activeScan != null) ...[
          const SizedBox(height: 12),
          Text(
            l10n.musicScanStatus(
              activeScan.id,
              activeScan.status,
              activeScan.progress,
              activeScan.scannedFiles,
            ),
            style: TextStyle(
              color: context.musicColors.onSurfaceVariant,
              fontSize: AppTypography.bodySmall,
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: activeScan.progress > 0 ? activeScan.progress / 100 : null,
              minHeight: 4,
            ),
          ),
          if (activeScan.message != null && activeScan.message!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              activeScan.message!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.musicColors.onSurfaceVariant,
                fontSize: AppTypography.bodySmall,
              ),
            ),
          ],
          if (scanJob.timedOut)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                l10n.musicScanPollTimeout,
                style: TextStyle(
                  color: context.musicColors.onSurfaceVariant,
                  fontSize: AppTypography.bodySmall,
                ),
              ),
            ),
        ],
        const SizedBox(height: 16),
        Expanded(
          child:
              center.tracks.isEmpty
                  ? _InlineEmpty(message: l10n.musicNoMetadataHint)
                  : ListView.separated(
                    itemCount: center.tracks.length,
                    separatorBuilder:
                        (context, index) => Divider(
                          color: context.musicColors.outline,
                          height: 1,
                        ),
                    itemBuilder: (context, index) {
                      final track = center.tracks[index];
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        leading: SizedBox.square(
                          dimension: 44,
                          child: MusicDeckArtwork(
                            title: track.title,
                            imageUrl: track.listCoverUrl,
                          ),
                        ),
                        title: Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.musicColors.onSurface,
                          ),
                        ),
                        subtitle: Text(
                          '${track.artistName} · ${track.albumTitle}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.musicColors.onSurfaceVariant,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: l10n.musicEditMetadata,
                              onPressed: () => _editMetadata(context, track),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            IconButton(
                              tooltip: l10n.musicDeleteLocalTrack,
                              onPressed:
                                  () => _deleteTrackHandler(context, ref)(
                                    MusicPlayableItem.local(track),
                                  ),
                              icon: Icon(
                                Icons.delete_outline_rounded,
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
        ),
      ],
    );
  }

  /// 打开元数据编辑弹窗；保存成功后给一次全局瞬时成功反馈。
  Future<void> _editMetadata(BuildContext context, MusicTrack track) async {
    final saved =
        MobileShellScope.isHosted(context)
            ? await showMusicMetadataEditMobileSheet(
              context: context,
              trackId: track.id,
              initialTrack: track,
            )
            : await showMusicMetadataEditDialog(
              context: context,
              trackId: track.id,
            );
    if (saved != true || !context.mounted) {
      return;
    }
    showOmniFeedback(
      context,
      AppLocalizations.of(context).musicMetadataSaved,
      severity: OmniFeedbackSeverity.success,
    );
  }
}
