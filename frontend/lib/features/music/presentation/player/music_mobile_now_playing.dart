import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/music_chrome_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/theme/track_hue_color.dart';
import 'package:omninest/core/widgets/animated_switcher_semantics.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/music/application/music_audio_playback.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/application/music_local_preferences_controller.dart';
import 'package:omninest/features/music/application/music_playback_session.dart';
import 'package:omninest/features/music/application/music_visualizer_preset_controller.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/features/music/domain/music_playable_item.dart';
import 'package:omninest/features/music/domain/music_visualizer_preset.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_primitives.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_add_to_playlist_sheet.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_queue_sheet.dart';
import 'package:omninest/features/music/presentation/player/music_mobile_now_playing_gesture.dart';
import 'package:omninest/features/music/presentation/widgets/music_metadata_edit_mobile_sheet.dart';
import 'package:omninest/features/music/presentation/player/music_immersive_lyrics.dart';
import 'package:omninest/features/music/presentation/player/music_immersive_preset_editor.dart';
import 'package:omninest/features/music/presentation/player/music_immersive_style.dart';
import 'package:omninest/features/music/presentation/player/music_playback_settings_dialog.dart';
import 'package:omninest/features/music/presentation/theme/music_ambience_colors.dart';
import 'package:omninest/features/music/presentation/widgets/music_playback_controls.dart';

part 'music_mobile_now_playing_pages.dart';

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
    return Stack(
      fit: StackFit.expand,
      children: [
        _MobileCoverBackdrop(hue: track?.hue),
        const _MobileAuroraLayer(),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Column(
              children: [
                MusicMobileNowPlayingPullDetector(
                  pullController: _pullController,
                  allowDrag: true,
                  child: SizedBox(
                    height: 48,
                    child: Row(
                      children: [
                        _MobileHeaderButton(
                          tooltip:
                              MaterialLocalizations.of(
                                context,
                              ).backButtonTooltip,
                          vector: OmniIcons.chevronLeft,
                          onPressed: widget.onClose,
                        ),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                l10n.musicImmersiveEyebrow.toUpperCase(),
                                style: TextStyle(
                                  color: context.env.inkFaint,
                                  fontSize: AppTypography.labelNano,
                                  letterSpacing: 1.2,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                track?.albumTitle.isNotEmpty == true
                                    ? track!.albumTitle
                                    : (track?.title ??
                                        l10n.musicDeckNowPlaying),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: context.env.ink,
                                  fontSize: AppTypography.labelSmall,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        _MobileHeaderButton(
                          tooltip: l10n.musicNowPlayingMoreActions,
                          vector: OmniIcons.more,
                          onPressed:
                              () => _openActionsSheet(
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
                Expanded(
                  child: MusicMobileNowPlayingPullDetector(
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
                      children: [
                        _MobileCoverPage(
                          item: item,
                          track: track,
                          lyrics: lyrics,
                          player: session.player,
                          enabled: track != null,
                          isPlaying: center?.isPlaying == true,
                          playMode:
                              center?.playMode ?? MusicPlayMode.sequential,
                          onShowLyrics: () => _selectView(_musicLyricPage),
                          onToggleFavorite:
                              favoriteTarget == null
                                  ? null
                                  : () =>
                                      _toggleFavorite(context, favoriteTarget),
                          onRequestPlayMode:
                              (mode) => ref
                                  .read(musicCenterControllerProvider.notifier)
                                  .setPlayMode(mode),
                          onSeek:
                              (position) => ref
                                  .read(musicPlaybackSessionProvider.notifier)
                                  .seekTo(position),
                          onPrevious:
                              () =>
                                  ref
                                      .read(
                                        musicCenterControllerProvider.notifier,
                                      )
                                      .previousTrack(),
                          onNext:
                              () =>
                                  ref
                                      .read(
                                        musicCenterControllerProvider.notifier,
                                      )
                                      .nextTrack(),
                          onTogglePlayback:
                              () =>
                                  ref
                                      .read(
                                        musicCenterControllerProvider.notifier,
                                      )
                                      .togglePlayback(),
                          onOpenSettings:
                              () =>
                                  showMusicPlaybackSettingsDialog(context, ref),
                          onOpenQueue: () => showMusicDeckQueue(context),
                        ),
                        _MobileLyricsPage(
                          player: session.player,
                          track: track,
                          lyrics: lyrics,
                          lyricsLoadFailed: item?.lyricsLoadFailed ?? false,
                          lyricSettings: _mobileLyricSettings(
                            visual.lyrics,
                            context.env,
                          ),
                          scrollMode: lyricScrollMode,
                          translationEnabled: visual.lyrics.translationEnabled,
                          onToggleTranslation:
                              () => unawaited(_toggleLyricTranslation(visual)),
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
                                        musicCenterControllerProvider.notifier,
                                      )
                                      .togglePlayback(),
                          onPrevious:
                              () =>
                                  ref
                                      .read(
                                        musicCenterControllerProvider.notifier,
                                      )
                                      .previousTrack(),
                          onNext:
                              () =>
                                  ref
                                      .read(
                                        musicCenterControllerProvider.notifier,
                                      )
                                      .nextTrack(),
                          onSeek:
                              (position) => ref
                                  .read(musicPlaybackSessionProvider.notifier)
                                  .seekTo(position),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// 头部 ⋯ 动作面板：双语翻译开关、歌词样式、播放设置、歌单/专辑/歌手与元数据编辑。
  Future<void> _openActionsSheet({
    required PortalMusicVisualizerSettings visual,
    required bool lyricScrollMode,
    required MusicPlayableItem? item,
    required MusicTrack? track,
    required MusicCenterState? center,
  }) async {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final isLocal = item?.ref is LocalMusicRef;
    var translationEnabled = visual.lyrics.translationEnabled;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: env.modalScrim,
      builder: (sheetContext) {
        final maxH = MediaQuery.sizeOf(sheetContext).height * 0.78;
        return MobileSheetSemantics(
          child: SafeArea(
            top: false,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: 520, maxHeight: maxH),
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                  child: Material(
                    color: env.sheetSolid,
                    child: StatefulBuilder(
                      builder: (innerContext, setSheetState) {
                        return SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SizedBox(height: 10),
                              Center(
                                child: Container(
                                  width: 36,
                                  height: 4,
                                  decoration: BoxDecoration(
                                    color: env.line25,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ),
                              ListTile(
                                leading: Icon(
                                  Icons.translate_rounded,
                                  size: 20,
                                  color: env.ink,
                                ),
                                title: Text(
                                  l10n.musicVisualizerLyricTranslation,
                                  style: TextStyle(
                                    color: env.ink,
                                    fontSize: AppTypography.bodyMedium,
                                  ),
                                ),
                                trailing: Switch.adaptive(
                                  value: translationEnabled,
                                  activeThumbColor: env.accent,
                                  onChanged: (next) {
                                    setSheetState(
                                      () => translationEnabled = next,
                                    );
                                    unawaited(
                                      _setLyricTranslation(visual, next),
                                    );
                                  },
                                ),
                                onTap: () {
                                  final next = !translationEnabled;
                                  setSheetState(
                                    () => translationEnabled = next,
                                  );
                                  unawaited(_setLyricTranslation(visual, next));
                                },
                              ),
                              ListTile(
                                leading: Icon(
                                  Icons.tune_rounded,
                                  size: 20,
                                  color: env.ink,
                                ),
                                title: Text(
                                  l10n.musicVisualizerLyricStyle,
                                  style: TextStyle(
                                    color: env.ink,
                                    fontSize: AppTypography.bodyMedium,
                                  ),
                                ),
                                onTap: () {
                                  Navigator.of(sheetContext).pop();
                                  _openLyricStyle(
                                    visual: visual,
                                    lyricScrollMode: lyricScrollMode,
                                  );
                                },
                              ),
                              ListTile(
                                leading: Icon(
                                  Icons.equalizer_rounded,
                                  size: 20,
                                  color: env.ink,
                                ),
                                title: Text(
                                  l10n.musicPlaybackSettings,
                                  style: TextStyle(
                                    color: env.ink,
                                    fontSize: AppTypography.bodyMedium,
                                  ),
                                ),
                                onTap: () {
                                  Navigator.of(sheetContext).pop();
                                  showMusicPlaybackSettingsDialog(context, ref);
                                },
                              ),
                              if (item != null && isLocal)
                                ListTile(
                                  leading: Icon(
                                    Icons.playlist_add_rounded,
                                    size: 20,
                                    color: env.ink,
                                  ),
                                  title: Text(
                                    l10n.musicAddToPlaylist,
                                    style: TextStyle(
                                      color: env.ink,
                                      fontSize: AppTypography.bodyMedium,
                                    ),
                                  ),
                                  onTap: () {
                                    Navigator.of(sheetContext).pop();
                                    showMusicAddToPlaylistSheet(
                                      context,
                                      ref,
                                      item,
                                    );
                                  },
                                ),
                              if (track != null &&
                                  track.albumTitle.trim().isNotEmpty)
                                ListTile(
                                  leading: Icon(
                                    Icons.album_rounded,
                                    size: 20,
                                    color: env.ink,
                                  ),
                                  title: Text(
                                    '${l10n.musicNavAlbums} · ${track.albumTitle}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: env.ink,
                                      fontSize: AppTypography.bodyMedium,
                                    ),
                                  ),
                                  onTap: () {
                                    Navigator.of(sheetContext).pop();
                                    _openCurrentAlbum(center, track);
                                  },
                                ),
                              if (track != null &&
                                  track.artistName.trim().isNotEmpty)
                                ListTile(
                                  leading: Icon(
                                    Icons.person_rounded,
                                    size: 20,
                                    color: env.ink,
                                  ),
                                  title: Text(
                                    '${l10n.musicNavArtists} · ${track.artistName}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: env.ink,
                                      fontSize: AppTypography.bodyMedium,
                                    ),
                                  ),
                                  onTap: () {
                                    Navigator.of(sheetContext).pop();
                                    _openCurrentArtist(center, track);
                                  },
                                ),
                              if (track != null && isLocal)
                                ListTile(
                                  leading: Icon(
                                    Icons.edit_note_rounded,
                                    size: 20,
                                    color: env.ink,
                                  ),
                                  title: Text(
                                    l10n.musicEditMetadata,
                                    style: TextStyle(
                                      color: env.ink,
                                      fontSize: AppTypography.bodyMedium,
                                    ),
                                  ),
                                  onTap: () {
                                    Navigator.of(sheetContext).pop();
                                    unawaited(_openMetadataSheet(track.id));
                                  },
                                ),
                              const SizedBox(height: 8),
                            ],
                          ),
                        );
                      },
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

  void _openCurrentAlbum(MusicCenterState? center, MusicTrack track) {
    final album =
        center?.albums.where((a) => a.title == track.albumTitle).firstOrNull;
    if (album != null) {
      unawaited(
        ref.read(musicCenterControllerProvider.notifier).openAlbum(album),
      );
    }
    widget.onClose();
  }

  void _openCurrentArtist(MusicCenterState? center, MusicTrack track) {
    final artist =
        center?.artists.where((a) => a.name == track.artistName).firstOrNull;
    if (artist != null) {
      unawaited(
        ref.read(musicCenterControllerProvider.notifier).openArtist(artist),
      );
    }
    widget.onClose();
  }

  Future<void> _openMetadataSheet(String trackId) async {
    final l10n = AppLocalizations.of(context);
    final saved = await showMusicMetadataEditMobileSheet(
      context: context,
      trackId: trackId,
    );
    if (saved == true && mounted) {
      showOmniFeedback(
        context,
        l10n.musicMetadataSaved,
        severity: OmniFeedbackSeverity.success,
      );
    }
  }

  /// 打开歌词样式面板：移动端只展示歌词分区，形态开关写回设备级偏好，
  /// 改动即时预览，确认后写入跨端视觉设置。
  Future<void> _openLyricStyle({
    required PortalMusicVisualizerSettings visual,
    required bool lyricScrollMode,
  }) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder:
          (sheetContext) => MobileSheetSemantics(
            child: Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
              ),
              child: FractionallySizedBox(
                heightFactor: 0.78,
                child: MusicVisualEditorPanel(
                  key: const ValueKey('music-mobile-lyric-style'),
                  palette: MusicImmersivePalette.digital,
                  source: visual,
                  sections: const <MusicVisualEditorSection>{
                    MusicVisualEditorSection.mobileLyrics,
                  },
                  lyricScrollMode: lyricScrollMode,
                  onLyricScrollModeChanged:
                      (enabled) => ref
                          .read(musicLyricScrollModeProvider.notifier)
                          .setScrollMode(enabled),
                  onChanged: (next) => setState(() => _previewVisual = next),
                  onSave: (next) async {
                    await ref
                        .read(musicVisualizerPreferencesProvider.notifier)
                        .saveVisual(next);
                    if (sheetContext.mounted) {
                      Navigator.of(sheetContext).pop(true);
                    }
                  },
                  onClose: () => Navigator.of(sheetContext).pop(false),
                ),
              ),
            ),
          ),
    );
    if (!mounted || saved != true) {
      setState(() => _previewVisual = null);
    }
  }

  /// 翻到指定 pager 页：已在目标页时不重复动画（歌词页只此一个入口之一）。
  void _selectView(int index) {
    if (_selectedView == index) {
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

class _MobileCoverBackdrop extends StatelessWidget {
  const _MobileCoverBackdrop({required this.hue});

  final int? hue;

  @override
  Widget build(BuildContext context) {
    // 消费曲目色相 `track.hue` 做零依赖平滑色彩过渡；未提取时回落主题强调色，
    // 叠在纵向可读性渐变之上，不引入额外离屏模糊层。
    final hueColor = trackHueColor(hue, context.env.accent);
    return AnimatedContainer(
      duration: MotionToken.reduced(context, MotionToken.normal),
      curve: MotionToken.curve,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.alphaBlend(
              hueColor.withValues(alpha: 0.18),
              MusicChromeColors.scrimStart,
            ),
            MusicChromeColors.scrimEnd,
          ],
          stops: const [0.35, 1],
        ),
      ),
    );
  }
}

/// 播放页 aurora 光晕（原型 player-aurora 的双径向紫青光，45px 模糊）。
class _MobileAuroraLayer extends StatelessWidget {
  const _MobileAuroraLayer();

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      bottom: -60,
      child: IgnorePointer(
        child: SizedBox(
          height: 420,
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 45, sigmaY: 45),
            child: Stack(
              children: [
                Positioned(
                  left: -80,
                  right: 80,
                  top: 60,
                  bottom: 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment.center,
                        radius: 0.55,
                        colors: [MusicAmbienceColors.rose, Colors.transparent],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 80,
                  right: -80,
                  top: 100,
                  bottom: 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment.center,
                        radius: 0.5,
                        colors: [MusicAmbienceColors.teal, Colors.transparent],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
