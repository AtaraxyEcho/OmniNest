import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/music_chrome_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/theme/track_hue_color.dart';
import 'package:omninest/core/widgets/animated_switcher_semantics.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/backdrop/application/app_backdrop_controller.dart';
import 'package:omninest/features/backdrop/domain/app_backdrop.dart';
import 'package:omninest/features/backdrop/backdrop_ui.dart'
    show BackdropTilePreview;
import 'package:omninest/features/music/application/music_audio_playback.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/application/music_local_preferences_controller.dart';
import 'package:omninest/features/music/application/music_playback_session.dart';
import 'package:omninest/features/music/application/music_visualizer_preset_controller.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/features/music/domain/music_playable_item.dart';
import 'package:omninest/features/music/domain/music_visualizer_preset.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_primitives.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_queue_sheet.dart';
import 'package:omninest/features/music/presentation/player/music_mobile_now_playing_gesture.dart';
import 'package:omninest/features/music/presentation/player/music_immersive_layout_spec.dart';
import 'package:omninest/features/music/presentation/player/music_immersive_lyrics.dart';
import 'package:omninest/features/music/presentation/player/music_appearance_sheet.dart';
import 'package:omninest/features/music/presentation/player/music_immersive_style.dart';
import 'package:omninest/features/music/presentation/player/music_playback_settings_dialog.dart';
import 'package:omninest/features/music/presentation/theme/music_ambience_colors.dart';
import 'package:omninest/features/music/presentation/widgets/music_lyrics_sheet.dart';
import 'package:omninest/features/music/presentation/widgets/music_playback_controls.dart';

part 'music_mobile_now_playing_controls.dart';
part 'music_mobile_now_playing_pages.dart';
part 'music_mobile_now_playing_backdrop.dart';

/// 样例播放页的第一页索引（封面页）。
const int _musicCoverPage = 0;

/// 样例播放页的第二页索引（整屏歌词页）。
const int _musicLyricPage = 1;

/// 移动端音乐播放详情页。
///
/// 主区是两页横滑 pager：第一页封面 + 曲名 + 进度 + 五控制行 + 底部工具行，
/// 第二页整屏歌词。头部只有返回 / 标题 / ⋯，翻页只靠横滑（原型已删除
/// 头部歌词钮、队列钮与页码点）。
class MusicMobileNowPlaying extends ConsumerStatefulWidget {
  const MusicMobileNowPlaying({required this.onClose, super.key});

  final VoidCallback onClose;

  @override
  ConsumerState<MusicMobileNowPlaying> createState() =>
      _MusicMobileNowPlayingState();
}

class _MusicMobileNowPlayingState extends ConsumerState<MusicMobileNowPlaying> {
  late final PageController _pageController;

  /// 当前 pager 页：只用于 `_selectView` 的幂等判断（封面点按跳歌词）。
  int _selectedView = _musicCoverPage;

  /// 平板横屏双栏右列当前标签：false 显示同步歌词，true 显示播放队列。
  bool _tabletRightQueue = false;

  /// 歌词样式面板的即时预览（未保存前只作用于当前播放页）。
  PortalMusicVisualizerSettings? _previewVisual;

  /// 跟手下拉收起控制器：实时驱动 `MobileNowPlayingTransitionScope` 路由动画。
  late final MusicMobileNowPlayingPullController _pullController =
      MusicMobileNowPlayingPullController(onClose: widget.onClose);

  /// 歌词列表是否位于顶部：仅在顶部允许列表区域跟手下拉收起，避免抢占歌词滚动。
  bool _lyricsAtTop = true;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _selectedView);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final center = ref.watch(musicCenterControllerProvider).asData?.value;
    final session = ref.watch(musicPlaybackSessionProvider);
    final preferences =
        ref.watch(musicVisualizerPreferencesProvider).asData?.value ??
        const PortalMusicVisualizerPreferences();
    final visual = _previewVisual ?? preferences.visual;
    final backdropAssets =
        visual.mobileBackdropStyle == PortalMobileBackdropStyle.library
            ? ref
                    .watch(appBackdropControllerProvider)
                    .asData
                    ?.value
                    .backdrops ??
                const <AppBackdropAsset>[]
            : const <AppBackdropAsset>[];
    AppBackdropAsset? selectedBackdrop;
    AppBackdropAsset? firstStaticBackdrop;
    for (final asset in backdropAssets) {
      if (!asset.isSelectable || asset.mediaType == AppBackdropMediaType.live) {
        continue;
      }
      firstStaticBackdrop ??= asset;
      if (asset.id == visual.mobileBackdropAssetId) {
        selectedBackdrop = asset;
        break;
      }
    }
    selectedBackdrop ??= firstStaticBackdrop;
    // 歌词形态是设备级偏好：移动端同样可切换（两种形态都文本居中）。
    final lyricScrollMode =
        ref.watch(musicLyricScrollModeProvider).asData?.value ??
        kMusicLyricScrollModeDefault;
    final item = center?.currentItem;
    final track = item?.track ?? center?.activeTrack;
    // 曲目级歌词延迟覆盖（设备本地）：仅在解析完成后生效，未设置时退回全局校准。
    final trackOffsetMs =
        track == null
            ? null
            : ref.watch(musicTrackLyricOffsetProvider(track.id)).asData?.value;
    final lyrics = track?.lyricLines ?? const <MusicLyricLine>[];
    // 收藏只对"本地曲目 + 有自有活动写权限"开放；先收敛成可空曲目，
    // 让回调里的非空使用只依赖一处判据。
    final favoriteTarget =
        track != null &&
                item?.ref is LocalMusicRef &&
                ref.watch(userCapabilitiesProvider).canManageOwnActivity
            ? track
            : null;
    final allowBodyPull = _selectedView != _musicLyricPage || _lyricsAtTop;
    // 播放详情页按原型恒为深色沉浸摄影面，同时继承用户选择的 Accent 与 Solid 材质档。
    final userAccent = ref.watch(
      desktopAppearanceProvider.select((value) => value.accent),
    );
    final immersiveEnv = MobileEnvPalette.resolveFor(
      brightness: Brightness.dark,
      accent: userAccent,
      solidSurface: LowPerfScope.isSolidSurface(context),
    );
    final darkBase = ThemeData.dark(useMaterial3: true);
    final immersiveTheme = darkBase
        .copyWith(
          colorScheme: darkBase.colorScheme.copyWith(
            primary: immersiveEnv.accent,
            onPrimary: immersiveEnv.onAccent,
            surface: immersiveEnv.sheetSolid,
            onSurface: immersiveEnv.ink,
            onSurfaceVariant: immersiveEnv.inkMuted,
          ),
          textTheme: Theme.of(context).textTheme.apply(
            bodyColor: immersiveEnv.ink,
            displayColor: immersiveEnv.ink,
          ),
        )
        .withEnvPalette(immersiveEnv);

    return Theme(
      data: immersiveTheme,
      child: Builder(
        builder:
            (darkContext) => AnnotatedRegion<SystemUiOverlayStyle>(
              value: const SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: Colors.transparent,
                systemNavigationBarDividerColor: Colors.transparent,
                statusBarIconBrightness: Brightness.light,
                statusBarBrightness: Brightness.dark,
                systemNavigationBarIconBrightness: Brightness.light,
                systemNavigationBarContrastEnforced: false,
                systemStatusBarContrastEnforced: false,
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _MobileCoverBackdrop(
                    hue: track?.hue,
                    coverUrl: track?.coverUrl,
                    title: track?.title,
                    style: visual.mobileBackdropStyle,
                    preset: visual.mobileBackdropPreset,
                    selectedBackdrop: selectedBackdrop,
                    blur: visual.mobileBackdropBlur,
                    darkness: visual.mobileBackdropDarkness,
                    settings: visual,
                  ),
                  if (visual.mobileBackdropStyle ==
                      PortalMobileBackdropStyle.ambient)
                    const _MobileAuroraLayer(intensity: 1),
                  SafeArea(
                    top: false,
                    child: Column(
                      children: [
                        MusicMobileNowPlayingPullDetector(
                          pullController: _pullController,
                          allowDrag: true,
                          child: Padding(
                            // 原型 nowplaying.css:27 `padding: max(14px, env(safe-area-inset-top)) 14px 0`。
                            padding: EdgeInsets.fromLTRB(
                              14,
                              math.max(
                                14.0,
                                MediaQuery.paddingOf(darkContext).top,
                              ),
                              14,
                              0,
                            ),
                            child: SizedBox(
                              height: 50,
                              child: Row(
                                children: [
                                  _MobileHeaderButton(
                                    tooltip:
                                        MaterialLocalizations.of(
                                          darkContext,
                                        ).closeButtonTooltip,
                                    vector: OmniIcons.down,
                                    onPressed: widget.onClose,
                                  ),
                                  const Spacer(),
                                  _MobileHeaderButton(
                                    tooltip: l10n.musicNowPlayingMoreActions,
                                    vector: OmniIcons.more,
                                    onPressed:
                                        () => _openActionsSheet(
                                          sheetHostContext: darkContext,
                                          visual: visual,
                                          lyricScrollMode: lyricScrollMode,
                                          item: item,
                                          track: track,
                                          center: center,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Builder(
                            builder: (bodyContext) {
                              final vp = MediaQuery.sizeOf(bodyContext);
                              final tabletSplitStage =
                                  ResponsiveBreakpoints.isTabletViewport(vp) &&
                                  vp.width > vp.height;
                              final coverPage = Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: tabletSplitStage ? 18 : 26,
                                ),
                                child: _MobileCoverPage(
                                  item: item,
                                  track: track,
                                  lyrics: lyrics,
                                  player: session.player,
                                  enabled: track != null,
                                  isPlaying: center?.isPlaying == true,
                                  playMode:
                                      center?.playMode ??
                                      MusicPlayMode.sequential,
                                  isTabletSplitStage: tabletSplitStage,
                                  onShowLyrics:
                                      () => _selectView(_musicLyricPage),
                                  onToggleFavorite:
                                      favoriteTarget == null
                                          ? null
                                          : () => _toggleFavorite(
                                            darkContext,
                                            favoriteTarget,
                                          ),
                                  onRequestPlayMode:
                                      (mode) => ref
                                          .read(
                                            musicCenterControllerProvider
                                                .notifier,
                                          )
                                          .setPlayMode(mode),
                                  onSeek:
                                      (position) => ref
                                          .read(
                                            musicPlaybackSessionProvider
                                                .notifier,
                                          )
                                          .seekTo(position),
                                  onPrevious:
                                      () =>
                                          ref
                                              .read(
                                                musicCenterControllerProvider
                                                    .notifier,
                                              )
                                              .previousTrack(),
                                  onNext:
                                      () =>
                                          ref
                                              .read(
                                                musicCenterControllerProvider
                                                    .notifier,
                                              )
                                              .nextTrack(),
                                  onTogglePlayback:
                                      () =>
                                          ref
                                              .read(
                                                musicCenterControllerProvider
                                                    .notifier,
                                              )
                                              .togglePlayback(),
                                  onOpenSettings:
                                      () => showMusicPlaybackSettingsDialog(
                                        darkContext,
                                        ref,
                                      ),
                                  onOpenQueue:
                                      () => showMusicDeckQueue(darkContext),
                                ),
                              );
                              final lyricsPage = Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: tabletSplitStage ? 18 : 26,
                                ),
                                child: _MobileLyricsPage(
                                  item: item,
                                  player: session.player,
                                  track: track,
                                  lyrics: lyrics,
                                  isTabletSplitStage: tabletSplitStage,
                                  lyricsLoadFailed:
                                      item?.lyricsLoadFailed ?? false,
                                  lyricSettings: _mobileLyricSettings(
                                    visual.lyrics,
                                    followCoverColor: trackHueColor(
                                      track?.hue,
                                      darkContext.env.accentInk,
                                    ),
                                  ),
                                  scrollMode: lyricScrollMode,
                                  translationEnabled:
                                      visual.lyrics.translationEnabled,
                                  onBackToCover:
                                      () => _selectView(_musicCoverPage),
                                  onToggleFavorite:
                                      favoriteTarget == null
                                          ? null
                                          : () => _toggleFavorite(
                                            darkContext,
                                            favoriteTarget,
                                          ),
                                  onToggleTranslation:
                                      () => unawaited(
                                        _toggleLyricTranslation(visual),
                                      ),
                                  onScrollAtTopChanged: (atTop) {
                                    if (_lyricsAtTop != atTop && mounted) {
                                      setState(() => _lyricsAtTop = atTop);
                                    }
                                  },
                                  trackOffsetMs: trackOffsetMs,
                                  onAdjustLyricOffset: _adjustTrackLyricOffset,
                                  onTogglePlayback:
                                      () =>
                                          ref
                                              .read(
                                                musicCenterControllerProvider
                                                    .notifier,
                                              )
                                              .togglePlayback(),
                                  onPrevious:
                                      () =>
                                          ref
                                              .read(
                                                musicCenterControllerProvider
                                                    .notifier,
                                              )
                                              .previousTrack(),
                                  onNext:
                                      () =>
                                          ref
                                              .read(
                                                musicCenterControllerProvider
                                                    .notifier,
                                              )
                                              .nextTrack(),
                                  onSeek:
                                      (position) => ref
                                          .read(
                                            musicPlaybackSessionProvider
                                                .notifier,
                                          )
                                          .seekTo(position),
                                  lyricSpec: _mobileLyricSpec(
                                    visual,
                                    darkContext.env.accent,
                                  ),
                                  enabled: track != null,
                                  isPlaying: center?.isPlaying == true,
                                  playMode:
                                      center?.playMode ??
                                      MusicPlayMode.sequential,
                                  onRequestPlayMode:
                                      (mode) => ref
                                          .read(
                                            musicCenterControllerProvider
                                                .notifier,
                                          )
                                          .setPlayMode(mode),
                                  onOpenQueue:
                                      () => showMusicDeckQueue(darkContext),
                                ),
                              );
                              if (tabletSplitStage) {
                                // 平板 v2 横屏全屏播放器采用真双栏舞台（左封面播控 | 右同步歌词/队列切换）。
                                final queueItems =
                                    center?.playbackItems ??
                                    const <MusicPlayableItem>[];
                                final currentKey =
                                    center?.currentItem?.playableKey;
                                final rightPane = Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        18,
                                        0,
                                        18,
                                        12,
                                      ),
                                      child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: MobileSegmentedControl<bool>(
                                          values: const <bool>[false, true],
                                          selected: _tabletRightQueue,
                                          tabletFloatingPills: false,
                                          labelBuilder:
                                              (isQueue) =>
                                                  isQueue
                                                      ? l10n.musicQueueTitle
                                                      : l10n.musicLyricsSheetTitle,
                                          onSelected:
                                              (value) => setState(
                                                () =>
                                                    _tabletRightQueue = value,
                                              ),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child:
                                          _tabletRightQueue
                                              ? (queueItems.isEmpty
                                                  ? Center(
                                                    child: Text(
                                                      l10n.musicQueueEmpty,
                                                      style: TextStyle(
                                                        color:
                                                            darkContext
                                                                .env
                                                                .inkMuted,
                                                        fontSize:
                                                            AppTypography
                                                                .bodyMedium,
                                                      ),
                                                    ),
                                                  )
                                                  : ListView.builder(
                                                    padding:
                                                        const EdgeInsets.fromLTRB(
                                                          18,
                                                          0,
                                                          18,
                                                          24,
                                                        ),
                                                    itemCount:
                                                        queueItems.length,
                                                    itemBuilder: (ctx, idx) {
                                                      final qItem =
                                                          queueItems[idx];
                                                      final isCur =
                                                          qItem.playableKey ==
                                                          currentKey;
                                                      return ListTile(
                                                        dense: true,
                                                        shape: RoundedRectangleBorder(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                12,
                                                              ),
                                                        ),
                                                        tileColor:
                                                            isCur
                                                                ? darkContext
                                                                    .env
                                                                    .ink
                                                                    .withValues(
                                                                      alpha:
                                                                          0.10,
                                                                    )
                                                                : Colors
                                                                    .transparent,
                                                        leading: SizedBox.square(
                                                          dimension: 40,
                                                          child: MusicDeckArtwork(
                                                            title:
                                                                qItem
                                                                    .track
                                                                    .title,
                                                            imageUrl:
                                                                qItem
                                                                    .track
                                                                    .listCoverUrl ??
                                                                qItem
                                                                    .track
                                                                    .coverUrl,
                                                            borderRadius: 8,
                                                          ),
                                                        ),
                                                        title: Text(
                                                          qItem.track.title,
                                                          maxLines: 1,
                                                          overflow:
                                                              TextOverflow
                                                                  .ellipsis,
                                                          style: TextStyle(
                                                            color:
                                                                isCur
                                                                    ? darkContext
                                                                        .env
                                                                        .accent
                                                                    : darkContext
                                                                        .env
                                                                        .ink,
                                                            fontSize:
                                                                AppTypography
                                                                    .bodyMedium,
                                                            fontWeight:
                                                                isCur
                                                                    ? FontWeight
                                                                        .w700
                                                                    : FontWeight
                                                                        .w500,
                                                          ),
                                                        ),
                                                        subtitle: Text(
                                                          qItem
                                                              .track
                                                              .artistName,
                                                          maxLines: 1,
                                                          overflow:
                                                              TextOverflow
                                                                  .ellipsis,
                                                          style: TextStyle(
                                                            color:
                                                                darkContext
                                                                    .env
                                                                    .inkMuted,
                                                            fontSize:
                                                                AppTypography
                                                                    .labelSmall,
                                                          ),
                                                        ),
                                                        onTap: () {
                                                          OmniHaptic.tap();
                                                          ref
                                                              .read(
                                                                musicCenterControllerProvider
                                                                    .notifier,
                                                              )
                                                              .playQueueIndex(
                                                                idx,
                                                              );
                                                        },
                                                      );
                                                    },
                                                  ))
                                              : lyricsPage,
                                    ),
                                  ],
                                );
                                return Center(
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 1180,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 24,
                                      ),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Expanded(
                                            flex: 10,
                                            child:
                                                MusicMobileNowPlayingPullDetector(
                                                  pullController:
                                                      _pullController,
                                                  allowDrag: true,
                                                  child: coverPage,
                                                ),
                                          ),
                                          const SizedBox(width: 24),
                                          Expanded(flex: 11, child: rightPane),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }
                              return MusicMobileNowPlayingPullDetector(
                                pullController: _pullController,
                                allowDrag: allowBodyPull,
                                child: PageView(
                                  controller: _pageController,
                                  onPageChanged: (index) {
                                    setState(() {
                                      _selectedView = index;
                                      if (index != _musicLyricPage) {
                                        _lyricsAtTop = true;
                                      }
                                    });
                                  },
                                  children: [coverPage, lyricsPage],
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
      ),
    );
  }

  /// 头部 ⋯ 动作面板：曲目头信息 + 原型 2×3 动作网格。
  Future<void> _openActionsSheet({
    required BuildContext sheetHostContext,
    required PortalMusicVisualizerSettings visual,
    required bool lyricScrollMode,
    required MusicPlayableItem? item,
    required MusicTrack? track,
    required MusicCenterState? center,
  }) async {
    final l10n = AppLocalizations.of(sheetHostContext);
    final env = sheetHostContext.env;
    final theme = Theme.of(sheetHostContext);
    await showMobileModalSheet<void>(
      context: sheetHostContext,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: true,
      enableDrag: true,
      builder: (sheetContext) {
        final maxH = MediaQuery.sizeOf(sheetContext).height * 0.78;
        final liked = track?.favorite == true;
        final queueCount = center?.playbackItems.length ?? 0;
        final tiles = <Widget>[
          _NowPlayingGridTile(
            vector: OmniIcons.sparkle,
            label: l10n.musicNpActionAppearance,
            hint: l10n.musicNpSheetAppearanceHint,
            onTap: () {
              OmniHaptic.tap();
              Navigator.of(sheetContext).pop();
              unawaited(
                _openLyricStyle(
                  sheetHostContext: sheetHostContext,
                  visual: visual,
                  lyricScrollMode: lyricScrollMode,
                  followCoverColor: trackHueColor(track?.hue, env.accentInk),
                  coverUrl: track?.coverUrl,
                  coverTitle: track?.title,
                ),
              );
            },
          ),
          if (track != null && center?.currentItem?.ref is LocalMusicRef)
            _NowPlayingGridTile(
              vector: OmniIcons.edit,
              label: l10n.musicLyricsSheetTitle,
              hint: l10n.musicNpSheetLyricsEditHint,
              onTap: () {
                OmniHaptic.tap();
                Navigator.of(sheetContext).pop();
                unawaited(showMusicLyricsSheet(sheetHostContext, track: track));
              },
            ),
          _NowPlayingGridTile(
            vector: OmniIcons.settings,
            label: l10n.musicPlaybackSettings,
            hint: l10n.musicNpSheetPlaybackHint,
            onTap: () {
              OmniHaptic.tap();
              Navigator.of(sheetContext).pop();
              unawaited(showMusicPlaybackSettingsDialog(sheetHostContext, ref));
            },
          ),
          _NowPlayingGridTile(
            vector: OmniIcons.queue,
            label: l10n.musicNpActionQueue,
            hint: l10n.musicNpSheetQueueHint(queueCount),
            onTap: () {
              OmniHaptic.tap();
              Navigator.of(sheetContext).pop();
              unawaited(showMusicDeckQueue(sheetHostContext));
            },
          ),
          if (track != null && center?.currentItem?.ref is LocalMusicRef)
            _NowPlayingGridTile(
              vector: OmniIcons.heart,
              label: liked ? l10n.musicUnfavorite : l10n.musicFavorite,
              hint: l10n.musicNpSheetFavoriteHint,
              onTap: () {
                OmniHaptic.tap();
                Navigator.of(sheetContext).pop();
                unawaited(_toggleFavorite(sheetHostContext, track));
              },
            ),
          if (track != null)
            _NowPlayingGridTile(
              vector: OmniIcons.share,
              label: l10n.musicNpSheetShare,
              hint: l10n.musicNpSheetShareHint,
              onTap: () {
                OmniHaptic.tap();
                Navigator.of(sheetContext).pop();
                unawaited(_shareTrack(sheetHostContext, track));
              },
            ),
        ];

        final isTablet = isMobileTabletModal(sheetContext);
        return Theme(
          data: theme,
          child: MobileSheetSemantics(
            child: Align(
              alignment: isTablet ? Alignment.center : Alignment.bottomCenter,
              heightFactor: 1.0,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: isTablet ? 560 : 520,
                  maxHeight: maxH,
                ),
                child: ClipRRect(
                  borderRadius: mobileSheetBorderRadius(sheetContext),
                  child: Material(
                    color: env.sheetSolid,
                    child: SafeArea(
                      top: false,
                      bottom: !isTablet,
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const MobileSheetDragHandle(
                              topMargin: 10,
                              bottomMargin: 0,
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          (track?.artistName ?? '')
                                              .toUpperCase(),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: env.accentInk,
                                            fontSize: AppTypography.labelMicro,
                                            letterSpacing: 1.4,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          track?.title ?? l10n.musicNotPlaying,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontFamily:
                                                AppTypography.serifFamily,
                                            fontFamilyFallback:
                                                AppTypography
                                                    .serifFamilyFallback,
                                            color: env.ink,
                                            // ignore: font_size_whitelist
                                            fontSize: 22,
                                            height: 1.1,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  MobileGlassIconButton(
                                    tooltip: l10n.musicClose,
                                    vector: OmniIcons.close,
                                    onPressed:
                                        () => Navigator.of(sheetContext).pop(),
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                              // 原型 `.np-acts`：2 列圆角磁贴，min-height 108，
                              // 行高随副标题自然增长。
                              child: LayoutBuilder(
                                builder: (context, constraints) {
                                  final tileWidth =
                                      (constraints.maxWidth - 10) / 2;
                                  return Wrap(
                                    spacing: 10,
                                    runSpacing: 10,
                                    children: [
                                      for (final tile in tiles)
                                        SizedBox(width: tileWidth, child: tile),
                                    ],
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _shareTrack(BuildContext hostContext, MusicTrack track) async {
    final l10n = AppLocalizations.of(hostContext);
    final summary =
        track.artistName.trim().isEmpty
            ? track.title
            : '${track.title} — ${track.artistName}';
    await Clipboard.setData(ClipboardData(text: summary));
    if (!hostContext.mounted) {
      return;
    }
    showOmniFeedback(
      hostContext,
      l10n.filesCopiedClipboard,
      severity: OmniFeedbackSeverity.success,
    );
  }

  Future<void> _toggleLyricTranslation(PortalMusicVisualizerSettings visual) {
    return _setLyricTranslation(visual, !visual.lyrics.translationEnabled);
  }

  Future<void> _setLyricTranslation(
    PortalMusicVisualizerSettings visual,
    bool enabled,
  ) async {
    final next = visual.copyWith(
      lyrics: visual.lyrics.copyWith(translationEnabled: enabled),
    );
    try {
      await ref
          .read(musicVisualizerPreferencesProvider.notifier)
          .saveVisual(next);
    } on Exception catch (error) {
      if (!mounted) {
        return;
      }
      final l10n = AppLocalizations.of(context);
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.musicVisualizerLyricTranslation, error),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  /// 打开原型 NpStyleSheet 形态的外观抽屉：预览 / 背景 / 歌词三块实时生效。
  Future<void> _openLyricStyle({
    required BuildContext sheetHostContext,
    required PortalMusicVisualizerSettings visual,
    required bool lyricScrollMode,
    required Color followCoverColor,
    String? coverUrl,
    String? coverTitle,
  }) async {
    // 歌词形态仍由设备偏好控制，外观抽屉只负责视觉样式。
    assert(lyricScrollMode == true || lyricScrollMode == false);
    try {
      await showMusicAppearanceSheet(
        sheetHostContext,
        visual: visual,
        followCoverColor: followCoverColor,
        coverUrl: coverUrl,
        coverTitle: coverTitle,
        onChanged: (next) {
          if (mounted) {
            setState(() => _previewVisual = next);
          }
        },
      );
    } finally {
      if (mounted && _previewVisual != null) {
        setState(() => _previewVisual = null);
      }
    }
  }

  /// 翻到指定 pager 页：已在目标页或平板双栏未挂载 PageView 时安全跳过。
  void _selectView(int index) {
    if (_selectedView == index || !_pageController.hasClients) {
      return;
    }
    setState(() => _selectedView = index);
    final duration = MotionToken.reduced(context, MotionToken.pageSwitch);
    if (duration == Duration.zero) {
      _pageController.jumpToPage(index);
      return;
    }
    unawaited(
      _pageController.animateToPage(
        index,
        duration: duration,
        curve: MotionToken.curve,
      ),
    );
  }

  /// 调整当前曲目的歌词延迟（行菜单触发）：写入曲目级设备本地覆盖。
  void _adjustTrackLyricOffset(int deltaMs) {
    if (!mounted) {
      return;
    }
    final track =
        ref.read(musicCenterControllerProvider).asData?.value.currentTrack;
    if (track == null) {
      return;
    }
    unawaited(
      ref
          .read(musicTrackLyricOffsetProvider(track.id).notifier)
          .adjust(deltaMs),
    );
  }

  Future<void> _toggleFavorite(BuildContext context, MusicTrack track) async {
    final wasFavorite = track.favorite;
    try {
      await ref
          .read(musicCenterControllerProvider.notifier)
          .toggleFavorite(track);
      if (context.mounted) {
        showOmniFeedback(
          context,
          wasFavorite
              ? AppLocalizations.of(context).favoriteRemoved
              : AppLocalizations.of(context).favoriteAdded,
          severity: OmniFeedbackSeverity.success,
        );
      }
    } on Exception catch (error) {
      if (!context.mounted) {
        return;
      }
      final l10n = AppLocalizations.of(context);
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.musicFavoriteToggleFailed, error),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }
}
