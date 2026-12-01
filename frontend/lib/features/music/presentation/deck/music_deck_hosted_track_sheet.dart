import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/features/music/domain/music_playable_item.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_add_to_playlist_sheet.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_models.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_primitives.dart';
import 'package:omninest/features/music/presentation/widgets/music_metadata_edit_mobile_sheet.dart';

/// 托管态曲目操作底部抽屉：下一首播放、添加到歌单、查看专辑/歌手、编辑元数据。
Future<void> showMusicHostedTrackActionsSheet(
  BuildContext context,
  WidgetRef ref, {
  required MusicPlayableItem item,
  MusicCenterState? center,
  ValueChanged<MusicDeckSection>? onSectionChanged,
  ValueChanged<MusicDeckCollectionSelection>? onOpenCollection,
}) {
  final l10n = AppLocalizations.of(context);
  final env = context.env;
  final track = item.track;
  final isLocal = item.ref is LocalMusicRef;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: env.modalScrim,
    builder: (sheetContext) {
      return MobileSheetSemantics(
        child: SafeArea(
          top: false,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                child: Material(
                  color: env.sheetSolid,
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
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                        child: Row(
                          children: [
                            SizedBox.square(
                              dimension: 40,
                              child: MusicDeckArtwork(
                                title: track.title,
                                imageUrl: track.listCoverUrl,
                                borderRadius: 8,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    track.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: env.ink,
                                      fontSize: AppTypography.bodyMedium,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    track.artistName,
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
                          ],
                        ),
                      ),
                      Divider(height: 1, color: env.line10),
                      ListTile(
                        leading: Icon(
                          Icons.queue_music_rounded,
                          size: 20,
                          color: env.ink,
                        ),
                        title: Text(
                          l10n.musicPlayNext,
                          style: TextStyle(
                            color: env.ink,
                            fontSize: AppTypography.bodyMedium,
                          ),
                        ),
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          ref
                              .read(musicCenterControllerProvider.notifier)
                              .enqueue(item);
                          showOmniFeedback(context, l10n.musicPlayNextAdded);
                        },
                      ),
                      if (isLocal)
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
                            showMusicAddToPlaylistSheet(context, ref, item);
                          },
                        ),
                      if (track.albumTitle.trim().isNotEmpty &&
                          onOpenCollection != null)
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
                            _openTrackAlbum(
                              item: item,
                              center: center,
                              onSectionChanged: onSectionChanged,
                              onOpenCollection: onOpenCollection,
                            );
                          },
                        ),
                      if (track.artistName.trim().isNotEmpty &&
                          onOpenCollection != null)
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
                            _openTrackArtist(
                              item: item,
                              center: center,
                              onSectionChanged: onSectionChanged,
                              onOpenCollection: onOpenCollection,
                            );
                          },
                        ),
                      if (isLocal)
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
                            unawaited(() async {
                              final saved =
                                  await showMusicMetadataEditMobileSheet(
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
                      const SizedBox(height: 8),
                    ],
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
