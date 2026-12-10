import 'package:material_ui/material_ui.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/features/music/domain/music_playable_item.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_primitives.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';

/// 弹出歌单选择抽屉，把曲目加入所选歌单或先新建歌单。
Future<void> showMusicAddToPlaylistSheet(
  BuildContext context,
  WidgetRef ref,
  MusicPlayableItem item,
) {
  final ambience = MobileSheetAmbience.capture(context);
  return showMobileModalSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder:
        (sheetContext) => MobileSheetSemantics(
          child: ambience.wrap(
            MusicDeckAddToPlaylistSheet(
              item: item,
              onDismissed: () => Navigator.of(sheetContext).maybePop(),
            ),
          ),
        ),
  );
}

class MusicDeckAddToPlaylistSheet extends ConsumerWidget {
  const MusicDeckAddToPlaylistSheet({
    required this.item,
    required this.onDismissed,
    super.key,
  });

  final MusicPlayableItem item;
  final VoidCallback onDismissed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final size = MediaQuery.sizeOf(context);
    final isTablet = isMobileTabletModal(context);
    final playlists =
        ref.watch(musicCenterControllerProvider).asData?.value.playlists ??
        const <MusicPlaylist>[];
    final sheetRadius =
        isTablet
            ? BorderRadius.circular(32)
            : const BorderRadius.vertical(top: Radius.circular(28));
    return ClipRRect(
      borderRadius: sheetRadius,
      child: Material(
        color: env.sheetSolid,
        child: SafeArea(
          top: false,
          bottom: !isTablet,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: size.height * 0.72),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const MobileSheetDragHandle(topMargin: 10, bottomMargin: 4),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    isTablet ? 20 : 10,
                    16,
                    12,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              item.track.title.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: env.accentInk,
                                fontSize: AppTypography.labelMicro,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.4,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              l10n.musicAddToPlaylist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: env.ink,
                                fontFamily: AppTypography.serifFamily,
                                fontFamilyFallback:
                                    AppTypography.serifFamilyFallback,
                                // ignore: font_size_whitelist
                                fontSize: isTablet ? 26 : 21,
                                height: 1.1,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      MobileGlassIconButton(
                        tooltip: l10n.musicClose,
                        vector: OmniIcons.close,
                        onPressed: onDismissed,
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: env.line09),
                Flexible(
                  // 歌单数量随用户数据增长，必须惰性构建，避免弹窗一次性实例化全部条目。
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    itemCount: playlists.length + 1,
                    separatorBuilder:
                        (_, _) => Divider(
                          height: 1,
                          indent: 20,
                          endIndent: 20,
                          color: env.line07,
                        ),
                    itemBuilder: (context, index) {
                      if (index == playlists.length) {
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 4,
                          ),
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: env.surfaceTint,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            alignment: Alignment.center,
                            child: OmniIcon(
                              icon: OmniIcons.plus,
                              size: 18,
                              color: env.accentInk,
                            ),
                          ),
                          title: Text(
                            l10n.musicCreatePlaylist,
                            style: TextStyle(
                              color: env.accentInk,
                              fontSize: AppTypography.bodyMedium,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          onTap: () => _createAndAdd(context, ref),
                        );
                      }
                      final playlist = playlists[index];
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 4,
                        ),
                        leading: SizedBox.square(
                          dimension: 40,
                          child: MusicDeckArtwork(
                            title: playlist.name,
                            imageUrl: playlist.listCoverUrl,
                            borderRadius: 10,
                          ),
                        ),
                        title: Text(
                          playlist.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: env.ink,
                            fontSize: AppTypography.bodyMedium,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          l10n.musicDeckTrackCount(playlist.trackCount),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: env.inkMuted,
                            fontSize: AppTypography.labelSmall,
                          ),
                        ),
                        onTap: () => _addToExisting(context, ref, playlist),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _addToExisting(
    BuildContext context,
    WidgetRef ref,
    MusicPlaylist playlist,
  ) async {
    onDismissed();
    await _addAndReport(context, ref, playlist);
  }

  Future<void> _createAndAdd(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final ctrl = TextEditingController();
    final name = await showMobileModalSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: env.sheetSolid,
      builder: (sheetCtx) {
        final sEnv = sheetCtx.env;
        return MobileSheetSemantics(
          child: SafeArea(
            top: false,
            bottom: !isMobileTabletModal(sheetCtx),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                0,
                20,
                20 + MediaQuery.viewInsetsOf(sheetCtx).bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const MobileSheetDragHandle(),
                  MobileSheetTitleBar(
                    eyebrow: l10n.moduleMusicTitle,
                    title: l10n.musicCreatePlaylist,
                    padding: const EdgeInsets.fromLTRB(0, 2, 0, 12),
                  ),
                  TextField(
                    controller: ctrl,
                    autofocus: true,
                    maxLength: 60,
                    style: TextStyle(color: sEnv.ink),
                    decoration: InputDecoration(
                      hintText: l10n.musicPlaylistNamePlaceholder,
                      hintStyle: TextStyle(color: sEnv.inkMuted),
                      filled: true,
                      fillColor: sEnv.surfaceTint,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: sEnv.line10),
                      ),
                    ),
                    onSubmitted: (v) {
                      if (v.trim().isNotEmpty) {
                        Navigator.of(sheetCtx).pop(v.trim());
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () {
                      final trimmed = ctrl.text.trim();
                      if (trimmed.isNotEmpty) {
                        Navigator.of(sheetCtx).pop(trimmed);
                      }
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: sEnv.accent,
                      foregroundColor: sEnv.onAccent,
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(l10n.musicCreatePlaylist),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    ctrl.dispose();
    if (name == null || name.isEmpty) {
      return;
    }
    try {
      final playlist = await ref
          .read(musicCenterControllerProvider.notifier)
          .createPlaylist(name: name);
      if (playlist != null && context.mounted) {
        await _addAndReport(context, ref, playlist);
      }
    } on Exception catch (error) {
      if (context.mounted) {
        _reportFailure(context, error);
      }
    }
  }

  Future<void> _addAndReport(
    BuildContext context,
    WidgetRef ref,
    MusicPlaylist playlist,
  ) async {
    try {
      await ref
          .read(musicCenterControllerProvider.notifier)
          .addTrackToPlaylist(playlist, item.track);
      if (context.mounted) {
        showOmniFeedback(
          context,
          AppLocalizations.of(context).musicAddToPlaylistSuccess(playlist.name),
          severity: OmniFeedbackSeverity.success,
        );
      }
    } on Exception catch (error) {
      if (context.mounted) {
        _reportFailure(context, error);
      }
    }
  }

  void _reportFailure(BuildContext context, Object error) {
    if (context.mounted) {
      showOmniFeedback(
        context,
        AppLocalizations.of(context).musicAddToPlaylistFailed,
        severity: OmniFeedbackSeverity.error,
      );
    }
  }
}
