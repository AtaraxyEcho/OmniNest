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

part 'music_deck_content_actions.dart';

part 'music_deck_content_support.dart';

part 'music_deck_local_management.dart';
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
    // 托管移动端曲库 → 歌曲视图（对齐原型 Music.tsx:135-144：搜索框 + 4 枚带计数来源/筛选芯片 + 计数排序条）。
    if (hosted && view == MusicDeckLibraryView.tracks) {
      final favoriteTracks =
          ref.watch(musicFavoriteTracksProvider).asData?.value ??
          const <MusicTrack>[];
      return MusicHostedLibraryTracksView(
        header: header,
        view: view,
        onViewChanged: onViewChanged,
        allItems: _libraryItems(center, platform, sources),
        favoriteItems: _favoriteItems(platform, sources, favoriteTracks),
        center: center,
        selection: selection,
        onOpenCollection: onOpenCollection,
        onToggleFavorite: _favoriteHandler(context, ref),
        onDelete: _deleteTrackHandler(context, ref),
        onEnqueue: _enqueueTrackHandler(context, ref),
        onAddToPlaylist: _addToPlaylistHandler(context, ref),
        sources: sources,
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
