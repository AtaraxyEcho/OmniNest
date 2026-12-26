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

class MusicDeckAddToPlaylistSheet extends ConsumerStatefulWidget {
  const MusicDeckAddToPlaylistSheet({
    required this.item,
    required this.onDismissed,
    super.key,
  });

  final MusicPlayableItem item;
  final VoidCallback onDismissed;

  @override
  ConsumerState<MusicDeckAddToPlaylistSheet> createState() =>
      _MusicDeckAddToPlaylistSheetState();
}

class _MusicDeckAddToPlaylistSheetState
    extends ConsumerState<MusicDeckAddToPlaylistSheet> {
  bool _submitting = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final size = MediaQuery.sizeOf(context);
    final isTablet = isMobileTabletModal(context);
    final playlists =
        ref.watch(musicCenterControllerProvider).asData?.value.playlists ??
        const <MusicPlaylist>[];
    final sheetRadius = mobileSheetBorderRadius(context);
    return Container(
      decoration: BoxDecoration(
        color: env.sheetSolid,
        borderRadius: sheetRadius,
        border: isTablet ? Border.all(color: env.line13) : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: SafeArea(
          top: false,
          bottom: !isTablet,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: size.height * 0.72),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!isTablet)
                  const MobileSheetDragHandle(topMargin: 10, bottomMargin: 4),
                Padding(
                  padding: EdgeInsets.fromLTRB(20, isTablet ? 20 : 10, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.item.track.title.toUpperCase(),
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
                        onPressed: widget.onDismissed,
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
                          enabled: !_submitting,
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
                          onTap:
                              _submitting
                                  ? null
                                  : () => _createAndAdd(playlists),
                        );
                      }
                      final playlist = playlists[index];
                      return ListTile(
                        enabled: !_submitting,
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
                        onTap:
                            _submitting ? null : () => _addToExisting(playlist),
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

  Future<void> _addToExisting(MusicPlaylist playlist) async {
    if (_submitting) {
      return;
    }
    setState(() => _submitting = true);
    try {
      final added = await _addAndReport(playlist);
      if (added && mounted) {
        widget.onDismissed();
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _createAndAdd(List<MusicPlaylist> playlists) async {
    if (_submitting) {
      return;
    }
    final ambience = MobileSheetAmbience.capture(context);
    final env = context.env;
    final existingNames =
        playlists.map((item) => item.name.trim().toLowerCase()).toSet();
    final name = await showMobileModalSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: env.sheetSolid,
      builder:
          (sheetCtx) => MobileSheetSemantics(
            child: ambience.wrap(
              _CreatePlaylistNameSheet(existingNames: existingNames),
            ),
          ),
    );
    if (name == null || name.isEmpty || !mounted) {
      return;
    }
    setState(() => _submitting = true);
    try {
      final playlist = await ref
          .read(musicCenterControllerProvider.notifier)
          .createPlaylist(name: name);
      if (playlist != null && mounted) {
        final added = await _addAndReport(playlist);
        if (added && mounted) {
          widget.onDismissed();
        }
      }
    } on Exception catch (error) {
      if (mounted) {
        _reportFailure(error);
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<bool> _addAndReport(MusicPlaylist playlist) async {
    try {
      await ref
          .read(musicCenterControllerProvider.notifier)
          .addTrackToPlaylist(playlist, widget.item.track);
      if (mounted) {
        showOmniFeedback(
          context,
          AppLocalizations.of(context).musicAddToPlaylistSuccess(playlist.name),
          severity: OmniFeedbackSeverity.success,
        );
      }
      return true;
    } on Exception catch (error) {
      if (mounted) {
        _reportFailure(error);
      }
      return false;
    }
  }

  void _reportFailure(Object error) {
    if (mounted) {
      showOmniFeedback(
        context,
        AppLocalizations.of(context).musicAddToPlaylistFailed,
        severity: OmniFeedbackSeverity.error,
      );
    }
  }
}

/// 独立持有 [TextEditingController] 的新建歌单底部抽屉，确保控制器随退场动画结束后再释放。
class _CreatePlaylistNameSheet extends StatefulWidget {
  const _CreatePlaylistNameSheet({required this.existingNames});

  final Set<String> existingNames;

  @override
  State<_CreatePlaylistNameSheet> createState() =>
      _CreatePlaylistNameSheetState();
}

class _CreatePlaylistNameSheetState extends State<_CreatePlaylistNameSheet> {
  final TextEditingController _controller = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _controller.text.trim();
    final l10n = AppLocalizations.of(context);
    if (trimmed.isEmpty) {
      setState(() => _errorText = l10n.musicPlaylistNameRequired);
      return;
    }
    if (widget.existingNames.contains(trimmed.toLowerCase())) {
      setState(() => _errorText = l10n.musicPlaylistNameDuplicate);
      return;
    }
    Navigator.of(context).pop(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sEnv = context.env;
    return SafeArea(
      top: false,
      bottom: !isMobileTabletModal(context),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            20 + MediaQuery.viewInsetsOf(context).bottom,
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
                controller: _controller,
                autofocus: true,
                maxLength: 60,
                style: TextStyle(color: sEnv.ink),
                onChanged: (_) {
                  if (_errorText != null) {
                    setState(() => _errorText = null);
                  }
                },
                decoration: InputDecoration(
                  hintText: l10n.musicPlaylistNamePlaceholder,
                  hintStyle: TextStyle(color: sEnv.inkMuted),
                  errorText: _errorText,
                  filled: true,
                  fillColor: sEnv.surfaceTint,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: sEnv.line10),
                  ),
                ),
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _submit,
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
  }
}
