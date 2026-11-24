import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/features/music/music_portal.dart';

/// 桌面端曲目加入歌单抽屉（样例 `Music.tsx::PlaylistPicker`）。
///
/// 支持点选已有歌单直接加入，也支持输入名称一键新建歌单并把当前曲目作为首曲写入。
Future<void> showDesktopMusicPlaylistPickerDrawer({
  required BuildContext context,
  required MusicTrack track,
}) {
  return showDesktopDrawer<void>(
    context,
    width: 440,
    builder: (_) => _DesktopMusicPlaylistPickerDrawer(track: track),
  );
}

/// 从当前歌单移除曲目并弹出可撤销提示（样例 `Music.tsx:76`）。
Future<void> removeDesktopTrackFromSelectedPlaylist({
  required BuildContext context,
  required WidgetRef ref,
  required MusicPlaylist playlist,
  required MusicTrack track,
}) async {
  final l10n = AppLocalizations.of(context);
  final controller = ref.read(musicCenterControllerProvider.notifier);
  try {
    await controller.removeTrackFromSelectedPlaylist(track);
    if (!context.mounted) return;
    showDesktopToast(
      context,
      l10n.musicRemoveFromPlaylistSuccess,
      icon: DesktopIcons.trash,
      actionLabel: l10n.desktopUndo,
      onAction: () => unawaited(controller.addTrackToPlaylist(playlist, track)),
    );
  } on Object catch (error) {
    if (!context.mounted) return;
    showDesktopToast(
      context,
      failureToast(l10n, l10n.musicRemoveFromPlaylist, error),
      kind: DesktopToastKind.error,
      icon: DesktopIcons.info,
    );
  }
}

class _DesktopMusicPlaylistPickerDrawer extends ConsumerStatefulWidget {
  const _DesktopMusicPlaylistPickerDrawer({required this.track});

  final MusicTrack track;

  @override
  ConsumerState<_DesktopMusicPlaylistPickerDrawer> createState() =>
      _DesktopMusicPlaylistPickerDrawerState();
}

class _DesktopMusicPlaylistPickerDrawerState
    extends ConsumerState<_DesktopMusicPlaylistPickerDrawer> {
  final TextEditingController _newName = TextEditingController();
  bool _busy = false;
  String? _addingId;

  @override
  void dispose() {
    _newName.dispose();
    super.dispose();
  }

  Future<void> _addTo(MusicPlaylist playlist) async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _addingId = playlist.id;
    });
    try {
      await ref
          .read(musicCenterControllerProvider.notifier)
          .addTrackToPlaylist(playlist, widget.track);
      if (!mounted) return;
      showDesktopToast(
        context,
        l10n.musicAddToPlaylistSuccess(playlist.name),
        icon: DesktopIcons.check,
      );
      closeDesktopModal(context);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _addingId = null;
      });
      showDesktopToast(
        context,
        failureToast(l10n, l10n.musicAddToPlaylist, error),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    }
  }

  Future<void> _createAndAdd(Set<String> takenNames) async {
    final name = _newName.text.trim();
    if (name.isEmpty || _busy || takenNames.contains(name.toLowerCase())) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      final controller = ref.read(musicCenterControllerProvider.notifier);
      final created = await controller.createPlaylist(name: name);
      if (created != null) {
        await controller.addTrackToPlaylist(created, widget.track);
      }
      if (!mounted) return;
      showDesktopToast(
        context,
        l10n.musicAddToPlaylistSuccess(created?.name ?? name),
        icon: DesktopIcons.check,
      );
      closeDesktopModal(context);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      showDesktopToast(
        context,
        failureToast(l10n, l10n.musicCreatePlaylist, error),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final playlists =
        ref.watch(musicCenterControllerProvider).asData?.value.playlists ??
        const <MusicPlaylist>[];
    final takenNames = playlists.map((item) => item.name.toLowerCase()).toSet();
    final trimmed = _newName.text.trim();
    final duplicate =
        trimmed.isNotEmpty && takenNames.contains(trimmed.toLowerCase());
    final canCreate = trimmed.isNotEmpty && !duplicate && !_busy;

    return DesktopDrawerFrame(
      eyebrow: l10n.musicDeckPlaylists,
      title: l10n.musicAddToPlaylist,
      footer: DesktopButton(
        label: l10n.filesCancel,
        onPressed: () => closeDesktopModal(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: skin.raise,
              borderRadius: BorderRadius.circular(DesktopMetrics.radiusSmall),
              border: Border.all(color: skin.line),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 40,
                  height: 40,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: DesktopCover(
                      url: widget.track.listCoverUrl ?? widget.track.coverUrl,
                      kind: DesktopCoverKind.music,
                      fallbackIcon: DesktopIcons.music,
                      iconSize: 16,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.rowTitle(skin.text),
                      ),
                      Text(
                        widget.track.artistName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.caption(skin.text3),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: DesktopTextField(
                  controller: _newName,
                  label: l10n.musicCreatePlaylist,
                  hint: l10n.musicPlaylistName,
                  maxLength: 48,
                  error: duplicate ? l10n.musicPlaylistNameDuplicate : null,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => unawaited(_createAndAdd(takenNames)),
                ),
              ),
              const SizedBox(width: 8),
              DesktopButton(
                label: l10n.musicCreate,
                icon: DesktopIcons.plus,
                variant: DesktopButtonVariant.primary,
                busy: _busy && _addingId == null,
                onPressed:
                    canCreate
                        ? () => unawaited(_createAndAdd(takenNames))
                        : null,
              ),
            ],
          ),
          if (duplicate) ...[
            const SizedBox(height: 6),
            Text(
              l10n.musicPlaylistNameDuplicate,
              style: DesktopType.caption(skin.bad),
            ),
          ],
          const SizedBox(height: 20),
          if (playlists.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Text(
                  l10n.musicPlaylistEmptyHint,
                  style: DesktopType.caption(skin.text3),
                ),
              ),
            )
          else
            for (final playlist in playlists)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: DesktopHover(
                  builder:
                      (context, hovered) => GestureDetector(
                        onTap: _busy ? null : () => unawaited(_addTo(playlist)),
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: hovered ? skin.raise2 : skin.raise,
                            borderRadius: BorderRadius.circular(
                              DesktopMetrics.radiusSmall,
                            ),
                            border: Border.all(color: skin.line),
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 38,
                                height: 38,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: DesktopCover(
                                    url: playlist.listCoverUrl,
                                    kind: DesktopCoverKind.music,
                                    fallbackIcon: DesktopIcons.queue,
                                    iconSize: 16,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      playlist.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: DesktopType.rowTitle(skin.text),
                                    ),
                                    Text(
                                      l10n.musicDeckTrackCount(
                                        playlist.trackCount,
                                      ),
                                      style: DesktopType.caption(skin.text3),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                _addingId == playlist.id
                                    ? DesktopIcons.check
                                    : DesktopIcons.plus,
                                size: 16,
                                color: skin.accent,
                              ),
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
