import 'dart:async';
import 'package:flutter/services.dart';
import 'package:omninest/core/widgets/mobile_action_sheet.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/music_chrome_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/features/music/domain/music_playable_item.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_add_to_playlist_sheet.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_models.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_primitives.dart';
import 'package:omninest/features/music/presentation/widgets/music_metadata_edit_mobile_sheet.dart';

/// 托管态曲目来源标签（对齐原型 `Music.tsx:59` `<SourceTag>`：`Local` / `NetEase`）。
class MusicSourceTag extends StatelessWidget {
  const MusicSourceTag({required this.item, super.key});

  final MusicPlayableItem item;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final isLocal = item.ref is LocalMusicRef;
    final platformName =
        item.ref is OnlineMusicRef
            ? (item.ref as OnlineMusicRef).platform.apiValue
            : 'local';
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final label =
        isLocal
            ? (isZh ? '本地' : 'Local')
            : (platformName == 'netease'
                ? (isZh ? '网易云' : 'NetEase')
                : platformName.toUpperCase());
    // 对齐原型 detail.css:258-274 `.mu-src.online`：无描边珊瑚红柔和胶囊。
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color:
            isLocal
                ? env.surfaceTint
                : env.statusDanger.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: isLocal ? Border.all(color: env.line09) : null,
      ),
      child: Text(
        label,
        style: TextStyle(
          color: isLocal ? env.inkMuted : env.statusDanger,
          fontSize: AppTypography.labelNano,
          fontWeight: FontWeight.w600,
          height: 1.1,
        ),
      ),
    );
  }
}

/// 托管态曲目操作抽屉（对齐原型 `MetaSheets.tsx:101-116` `TrackMenu`：
/// `.m-hero` + `<SourceTag>` + 3 列 `.m-quick` 快捷瓦片 + `.m-rows` 分组卡片）。
Future<void> showMusicHostedTrackActionsSheet(
  BuildContext context,
  WidgetRef ref, {
  required MusicPlayableItem item,
  MusicCenterState? center,
  ValueChanged<MusicDeckSection>? onSectionChanged,
  ValueChanged<MusicDeckCollectionSelection>? onOpenCollection,
  VoidCallback? onDelete,
}) {
  final l10n = AppLocalizations.of(context);
  final env = context.env;
  final track = item.track;
  final isLocal = item.ref is LocalMusicRef;
  final isZh = Localizations.localeOf(context).languageCode == 'zh';

  final hero = Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: env.surfaceTint,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: env.line07),
    ),
    child: Row(
      children: [
        SizedBox.square(
          dimension: 56,
          child: MusicDeckArtwork(
            title: track.title,
            imageUrl: track.listCoverUrl,
            borderRadius: 14,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                track.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: AppTypography.serifFamily,
                  fontFamilyFallback: AppTypography.serifFamilyFallback,
                  color: env.ink,
                  fontSize: AppTypography.headlineSection,
                  fontWeight: FontWeight.w400,
                  height: 1.12,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                track.albumTitle.trim().isEmpty
                    ? track.artistName
                    : '${track.artistName} · ${track.albumTitle}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: env.inkMuted,
                  fontSize: AppTypography.labelSmall,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        MusicSourceTag(item: item),
      ],
    ),
  );

  final quickTiles = <MobileActionQuickTile>[
    MobileActionQuickTile(
      vector: OmniIcons.play,
      label: l10n.musicPlay,
      onTap: () {
        unawaited(
          ref.read(musicCenterControllerProvider.notifier).playItems([
            item,
          ], startIndex: 0),
        );
        if (MobileShellScope.isHosted(context)) {
          unawaited(context.push('/music/now-playing'));
        }
      },
    ),
    MobileActionQuickTile(
      vector: OmniIcons.queue,
      label: l10n.musicPlayNext,
      onTap: () {
        ref.read(musicCenterControllerProvider.notifier).enqueue(item);
        showOmniFeedback(
          context,
          isZh
              ? '已设为下一首播放：${track.title}'
              : '${l10n.musicPlayNextAdded}: ${track.title}',
          severity: OmniFeedbackSeverity.success,
        );
      },
    ),
    MobileActionQuickTile(
      vector: OmniIcons.heart,
      label:
          track.favorite
              ? l10n.photosBatchUnfavorite
              : l10n.photosBatchFavorite,
      active: track.favorite,
      activeColor: MusicChromeColors.favoriteHeart,
      enabled: isLocal,
      onTap: () {
        if (!isLocal) return;
        unawaited(
          ref
              .read(musicCenterControllerProvider.notifier)
              .toggleFavorite(track),
        );
      },
    ),
  ];

  final actions = <MobileActionItem>[
    if (isLocal)
      MobileActionItem(
        group: 0,
        vector: OmniIcons.plus,
        label: l10n.musicAddToPlaylist,
        showChevron: true,
        onTap: () => showMusicAddToPlaylistSheet(context, ref, item),
      ),
    if (track.albumTitle.trim().isNotEmpty && onOpenCollection != null)
      MobileActionItem(
        group: 0,
        vector: OmniIcons.music,
        label: l10n.musicNavAlbums,
        subtitle: track.albumTitle,
        showChevron: true,
        onTap:
            () => _openTrackAlbum(
              item: item,
              center: center,
              onSectionChanged: onSectionChanged,
              onOpenCollection: onOpenCollection,
            ),
      ),
    if (track.artistName.trim().isNotEmpty && onOpenCollection != null)
      MobileActionItem(
        group: 0,
        vector: OmniIcons.user,
        label: l10n.musicNavArtists,
        subtitle: track.artistName,
        showChevron: true,
        onTap:
            () => _openTrackArtist(
              item: item,
              center: center,
              onSectionChanged: onSectionChanged,
              onOpenCollection: onOpenCollection,
            ),
      ),
    MobileActionItem(
      group: 1,
      vector: OmniIcons.info,
      label: isZh ? '曲目详情' : 'Track info',
      subtitle: track.durationText,
      showChevron: true,
      onTap: () => unawaited(showMusicTrackInfoSheet(context, item: item)),
    ),
    if (isLocal)
      MobileActionItem(
        group: 1,
        vector: OmniIcons.edit,
        label: l10n.musicEditMetadata,
        showChevron: true,
        onTap: () {
          unawaited(() async {
            final saved = await showMusicMetadataEditMobileSheet(
              context: context,
              trackId: track.id,
              initialTrack: track,
            );
            if (saved == true && context.mounted) {
              showOmniFeedback(
                context,
                l10n.musicMetadataSaved,
                severity: OmniFeedbackSeverity.success,
              );
            }
          }());
        },
      ),
    MobileActionItem(
      group: 1,
      vector: OmniIcons.link,
      label: isZh ? '复制曲目信息' : 'Copy track info',
      onTap: () {
        unawaited(
          Clipboard.setData(
            ClipboardData(text: '${track.title} — ${track.artistName}'),
          ),
        );
        showOmniFeedback(
          context,
          isZh ? '已复制曲目信息' : 'Copied track info',
          severity: OmniFeedbackSeverity.success,
        );
      },
    ),
    if (onDelete != null && isLocal)
      MobileActionItem(
        group: 2,
        vector: OmniIcons.trash,
        label: l10n.musicDeleteLocalTrack,
        destructive: true,
        onTap: onDelete,
      ),
  ];

  return showMobileActionSheet(
    context,
    hero: hero,
    quickTiles: quickTiles,
    actions: actions,
  );
}

/// 曲目只读音频参数详情弹窗（对齐原型 `MetaSheets.tsx:120-129` `TrackInfoSheet`）。
Future<void> showMusicTrackInfoSheet(
  BuildContext context, {
  required MusicPlayableItem item,
}) {
  final ambience = MobileSheetAmbience.capture(context);
  final track = item.track;
  final isLocal = item.ref is LocalMusicRef;
  final isZh = Localizations.localeOf(context).languageCode == 'zh';
  final rows = <(String, String)>[
    (isZh ? '标题' : 'Title', track.title),
    (isZh ? '艺术家' : 'Artist', track.artistName),
    if (track.albumTitle.trim().isNotEmpty)
      (isZh ? '专辑' : 'Album', track.albumTitle),
    (
      isZh ? '来源' : 'Source',
      isLocal
          ? (isZh ? '本地曲库' : 'Local library')
          : (item.ref is OnlineMusicRef
              ? (item.ref as OnlineMusicRef).platform.apiValue.toUpperCase()
              : 'ONLINE'),
    ),
    (isZh ? '时长' : 'Duration', track.durationText),
    if (track.format.isNotEmpty)
      (isZh ? '编码格式' : 'Format', track.format.toUpperCase()),
    if (track.bitrate != null && track.bitrate! > 0)
      (isZh ? '码率' : 'Bitrate', '${track.bitrate} kbps'),
    if (track.sampleRate != null && track.sampleRate! > 0)
      (
        isZh ? '采样率' : 'Sample rate',
        '${(track.sampleRate! / 1000).toStringAsFixed(1)} kHz',
      ),
    if (track.fileSize != null && track.fileSize! > 0)
      (
        isZh ? '文件大小' : 'File size',
        '${(track.fileSize! / (1024 * 1024)).toStringAsFixed(1)} MB',
      ),
  ];
  final env = context.env;
  return showMobileModalSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: env.sheetSolid,
    builder: (sheetContext) {
      return MobileSheetSemantics(
        child: ambience.wrap(
          SafeArea(
            top: false,
            bottom: !isMobileTabletModal(sheetContext),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const MobileSheetDragHandle(),
                  MobileSheetTitleBar(
                    eyebrow: isZh ? '音频参数' : 'TRACK INFO',
                    title: track.title,
                    padding: const EdgeInsets.fromLTRB(0, 2, 0, 14),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: env.surfaceTint,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: env.line07),
                    ),
                    child: Column(
                      children: [
                        for (var i = 0; i < rows.length; i++) ...[
                          if (i > 0) Divider(height: 1, color: env.line07),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 88,
                                  child: Text(
                                    rows[i].$1,
                                    style: TextStyle(
                                      color: env.inkMuted,
                                      fontSize: AppTypography.labelSmall,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    rows[i].$2,
                                    textAlign: TextAlign.end,
                                    style: TextStyle(
                                      color: env.ink,
                                      fontSize: AppTypography.bodySmall,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

void _openTrackAlbum({
  required MusicPlayableItem item,
  required MusicCenterState? center,
  required ValueChanged<MusicDeckSection>? onSectionChanged,
  required ValueChanged<MusicDeckCollectionSelection> onOpenCollection,
}) {
  final track = item.track;
  if (item.ref is LocalMusicRef) {
    final album =
        center?.albums.where((a) => a.title == track.albumTitle).firstOrNull;
    if (album != null) {
      onOpenCollection(AlbumMusicDeckCollection(album));
      return;
    }
    onSectionChanged?.call(MusicDeckSection.library);
    return;
  }
  final ref = item.ref;
  if (ref is OnlineMusicRef) {
    final online = _onlineTrackFromPlayable(ref, track);
    onOpenCollection(
      OnlineAlbumMusicDeckCollection(
        platform: ref.platform,
        title: track.albumTitle,
        artistName: track.artistName,
        coverUrl: track.listCoverUrl ?? '',
        tracks: <OnlineTrack>[online],
      ),
    );
  }
}

void _openTrackArtist({
  required MusicPlayableItem item,
  required MusicCenterState? center,
  required ValueChanged<MusicDeckSection>? onSectionChanged,
  required ValueChanged<MusicDeckCollectionSelection> onOpenCollection,
}) {
  final track = item.track;
  if (item.ref is LocalMusicRef) {
    final artist =
        center?.artists.where((a) => a.name == track.artistName).firstOrNull;
    if (artist != null) {
      onOpenCollection(ArtistMusicDeckCollection(artist));
      return;
    }
    onSectionChanged?.call(MusicDeckSection.library);
    return;
  }
  final ref = item.ref;
  if (ref is OnlineMusicRef) {
    final online = _onlineTrackFromPlayable(ref, track);
    onOpenCollection(
      OnlineArtistMusicDeckCollection(
        platform: ref.platform,
        name: track.artistName,
        coverUrl: track.listCoverUrl ?? '',
        tracks: <OnlineTrack>[online],
      ),
    );
  }
}

OnlineTrack _onlineTrackFromPlayable(OnlineMusicRef ref, MusicTrack track) {
  return OnlineTrack(
    platform: ref.platform.apiValue,
    songId: ref.songId,
    title: track.title,
    artistName: track.artistName,
    albumTitle: track.albumTitle,
    coverUrl: track.coverUrl ?? '',
    thumbUrl: track.listCoverUrl ?? '',
    durationSeconds: track.durationSeconds,
  );
}
