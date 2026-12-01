import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/log/dev_log.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_primitives.dart';

/// 移动端曲目元数据编辑底部抽屉。
///
/// 以 `showModalBottomSheet` + `MobileSheetSemantics` + `viewInsets.bottom` +
/// `context.env` 承接移动端曲目元数据编辑，独立于桌面锁顶文件
/// `music_metadata_edit_dialog.dart`。返回 `true` 表示已保存提交。
Future<bool?> showMusicMetadataEditMobileSheet({
  required BuildContext context,
  required String trackId,
  MusicTrack? initialTrack,
}) {
  final env = context.env;
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: env.modalScrim,
    builder: (sheetContext) {
      return MobileSheetSemantics(
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: MusicMetadataEditMobileSheet(
            trackId: trackId,
            initialTrack: initialTrack,
          ),
        ),
      );
    },
  );
}

/// 移动端曲目元数据编辑抽屉主体。
class MusicMetadataEditMobileSheet extends ConsumerStatefulWidget {
  const MusicMetadataEditMobileSheet({
    required this.trackId,
    this.initialTrack,
    super.key,
  });

  final String trackId;
  final MusicTrack? initialTrack;

  @override
  ConsumerState<MusicMetadataEditMobileSheet> createState() =>
      _MusicMetadataEditMobileSheetState();
}

class _MusicMetadataEditMobileSheetState
    extends ConsumerState<MusicMetadataEditMobileSheet> {
  MusicTrack? _fetchedTrack;
  bool _loading = false;
  String? _loadError;

  MusicTrack? _resolveTrack(AsyncValue<MusicCenterState> state) {
    final data = state.asData?.value;
    return data?.tracks.where((t) => t.id == widget.trackId).firstOrNull ??
        (data?.activeTrack?.id == widget.trackId ? data?.activeTrack : null) ??
        _fetchedTrack ??
        widget.initialTrack;
  }

  @override
  void initState() {
    super.initState();
    final resolved = _resolveTrack(ref.read(musicCenterControllerProvider));
    if (resolved == null) {
      _loading = true;
      unawaited(_loadMissingTrack());
    }
  }

  Future<void> _loadMissingTrack() async {
    try {
      final detail = await ref
          .read(musicCenterControllerProvider.notifier)
          .ensureTrackDetail(widget.trackId);
      if (!mounted) {
        return;
      }
      if (detail != null) {
        setState(() {
          _fetchedTrack = detail;
          _loading = false;
          _loadError = null;
        });
      } else {
        setState(() {
          _loading = false;
          _loadError =
              AppLocalizations.of(context).musicHistoryTrackUnavailable;
        });
      }
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      final l10n = AppLocalizations.of(context);
      setState(() {
        _loading = false;
        _loadError = failureToast(l10n, l10n.musicEditMetadata, error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(musicCenterControllerProvider);
    final track = _resolveTrack(state);
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final Widget body;
    if (track != null) {
      body = _MobileMetadataEditForm(track: track);
    } else if (_loading) {
      body = const SizedBox(height: 220, child: Center(child: AppLoading()));
    } else {
      body = Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline_rounded, size: 32, color: env.inkMuted),
            const SizedBox(height: 12),
            Text(
              _loadError ?? l10n.musicHistoryTrackUnavailable,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: env.ink,
                fontSize: AppTypography.bodyMedium,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: env.ink,
                  side: BorderSide(color: env.line15),
                ),
                child: Text(l10n.musicClose),
              ),
            ),
          ],
        ),
      );
    }
    return SafeArea(
      top: false,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 560,
            maxHeight: MediaQuery.sizeOf(context).height * 0.88,
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: Material(color: env.sheetSolid, child: body),
          ),
        ),
      ),
    );
  }
}

class _MobileMetadataEditForm extends ConsumerStatefulWidget {
  const _MobileMetadataEditForm({required this.track});

  final MusicTrack track;

  @override
  ConsumerState<_MobileMetadataEditForm> createState() =>
      _MobileMetadataEditFormState();
}

class _MobileMetadataEditFormState
    extends ConsumerState<_MobileMetadataEditForm> {
  late final TextEditingController _titleController;
  late final TextEditingController _artistController;
  late final TextEditingController _albumController;
  late final TextEditingController _genreController;
  late final TextEditingController _coverUrlController;
  late final TextEditingController _lyricsController;

  bool _saving = false;
  bool _lyricsEdited = false;
  bool _lyricsLoading = false;

  @override
  void initState() {
    super.initState();
    final track = widget.track;
    _titleController = TextEditingController(text: track.title);
    _artistController = TextEditingController(text: track.artistName);
    _albumController = TextEditingController(text: track.albumTitle);
    _genreController = TextEditingController(text: track.genre ?? '');
    _coverUrlController = TextEditingController(
      text: track.manualCoverUrl ?? track.coverUrl ?? '',
    );
    _lyricsController = TextEditingController(text: track.lyricsRaw ?? '');
    if (track.lyricsRaw?.isNotEmpty != true) {
      _lyricsLoading = true;
      unawaited(_loadTrackDetail());
    }
  }

  Future<void> _loadTrackDetail() async {
    try {
      await ref
          .read(musicCenterControllerProvider.notifier)
          .ensureTrackDetail(widget.track.id);
      if (!mounted || _lyricsEdited) {
        return;
      }
      final lyrics =
          ref
              .read(musicCenterControllerProvider)
              .asData
              ?.value
              .tracks
              .where((t) => t.id == widget.track.id)
              .firstOrNull
              ?.lyricsRaw ??
          '';
      _lyricsController.text = lyrics;
    } on Object catch (error) {
      if (kDebugMode) {
        devLog('移动端曲目详情补拉异常: trackId=${widget.track.id}, error=$error');
      }
    } finally {
      if (mounted) {
        setState(() => _lyricsLoading = false);
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _artistController.dispose();
    _albumController.dispose();
    _genreController.dispose();
    _coverUrlController.dispose();
    _lyricsController.dispose();
    super.dispose();
  }

  String _originalCoverUrl(MusicTrack track) =>
      track.manualCoverUrl ?? track.coverUrl ?? '';

  String? _blankToNull(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  bool _isHttpUrl(String value) {
    if (value.length > 2048) {
      return false;
    }
    final uri = Uri.tryParse(value);
    return uri != null &&
        (uri.scheme.toLowerCase() == 'http' ||
            uri.scheme.toLowerCase() == 'https') &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty;
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      showOmniFeedback(
        context,
        l10n.musicTitleRequired,
        severity: OmniFeedbackSeverity.error,
      );
      return;
    }
    final coverUrl = _coverUrlController.text.trim();
    final coverUrlChanged = coverUrl != _originalCoverUrl(widget.track);
    if (coverUrlChanged && coverUrl.isNotEmpty && !_isHttpUrl(coverUrl)) {
      showOmniFeedback(
        context,
        l10n.musicCoverUrlInvalid,
        severity: OmniFeedbackSeverity.error,
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(musicCenterControllerProvider.notifier)
          .updateTrackMetadata(
            trackId: widget.track.id,
            title: title,
            artistName: _blankToNull(_artistController.text),
            albumTitle: _blankToNull(_albumController.text),
            genre: _genreController.text.trim(),
            coverUrl: coverUrlChanged ? coverUrl : null,
            lyricsRaw: _lyricsEdited ? _lyricsController.text : null,
          );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on Object catch (error) {
      if (mounted) {
        showOmniFeedback(
          context,
          failureToast(l10n, l10n.musicEditMetadata, error),
          severity: OmniFeedbackSeverity.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _restoreOriginal() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _saving = true);
    try {
      final controller = ref.read(musicCenterControllerProvider.notifier);
      await controller.restoreTrackMetadata(widget.track.id);
      final restored = await controller.ensureTrackDetail(widget.track.id);
      if (!mounted) {
        return;
      }
      if (restored != null) {
        _titleController.text = restored.title;
        _artistController.text = restored.artistName;
        _albumController.text = restored.albumTitle;
        _genreController.text = restored.genre ?? '';
        _coverUrlController.text =
            restored.manualCoverUrl ?? restored.coverUrl ?? '';
        _lyricsController.text = restored.lyricsRaw ?? '';
        _lyricsEdited = false;
      }
      showOmniFeedback(
        context,
        l10n.musicMetadataRestored,
        severity: OmniFeedbackSeverity.success,
      );
    } on Object catch (error) {
      if (mounted) {
        showOmniFeedback(
          context,
          failureToast(l10n, l10n.musicRestoreOriginal, error),
          severity: OmniFeedbackSeverity.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 10),
        Container(
          width: 36,
          height: 4,
          decoration: BoxDecoration(
            color: env.line25,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 40,
                child: MusicDeckArtwork(
                  title: widget.track.title,
                  imageUrl: widget.track.listCoverUrl,
                  borderRadius: 8,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.musicEditMetadata,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: env.ink,
                        fontSize: AppTypography.titleMedium,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.track.qualityText,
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
              if (widget.track.hasManualOverride)
                TextButton(
                  onPressed: _saving ? null : _restoreOriginal,
                  style: TextButton.styleFrom(foregroundColor: env.inkMuted),
                  child: Text(l10n.musicRestoreOriginal),
                ),
              IconButton(
                tooltip: l10n.musicClose,
                onPressed: _saving ? null : () => Navigator.of(context).pop(),
                icon: Icon(Icons.close_rounded, color: env.inkMuted, size: 20),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: env.line10),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _EnvTextField(
                  controller: _titleController,
                  label: l10n.musicFieldTitle,
                  enabled: !_saving,
                ),
                const SizedBox(height: 12),
                _EnvTextField(
                  controller: _artistController,
                  label: l10n.musicFieldArtist,
                  enabled: !_saving,
                ),
                const SizedBox(height: 12),
                _EnvTextField(
                  controller: _albumController,
                  label: l10n.musicFieldAlbum,
                  enabled: !_saving,
                ),
                const SizedBox(height: 12),
                _EnvTextField(
                  controller: _genreController,
                  label: l10n.musicFieldGenre,
                  enabled: !_saving,
                ),
                const SizedBox(height: 12),
                _EnvTextField(
                  controller: _coverUrlController,
                  label: l10n.musicCoverImageUrl,
                  enabled: !_saving,
                  keyboardType: TextInputType.url,
                ),
                const SizedBox(height: 12),
                _EnvTextField(
                  controller: _lyricsController,
                  label: l10n.musicLyricsFile,
                  hintText: l10n.musicLyricsEditHint,
                  enabled: !_saving && !_lyricsLoading,
                  maxLines: 5,
                  minLines: 3,
                  onChanged: (_) => _lyricsEdited = true,
                ),
                const SizedBox(height: 10),
                Text(
                  l10n.musicMetadataScopeNote,
                  style: TextStyle(
                    color: env.inkFaint,
                    fontSize: AppTypography.labelSmall,
                  ),
                ),
              ],
            ),
          ),
        ),
        Divider(height: 1, color: env.line10),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _saving ? null : () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: env.ink,
                    side: BorderSide(color: env.line15),
                  ),
                  child: Text(l10n.musicCancel),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: env.accent,
                    foregroundColor: env.onAccent,
                  ),
                  child:
                      _saving
                          ? SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: env.onAccent,
                            ),
                          )
                          : Text(l10n.musicSave),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EnvTextField extends StatelessWidget {
  const _EnvTextField({
    required this.controller,
    required this.label,
    required this.enabled,
    this.hintText,
    this.keyboardType,
    this.maxLines = 1,
    this.minLines,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final bool enabled;
  final String? hintText;
  final TextInputType? keyboardType;
  final int maxLines;
  final int? minLines;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return TextField(
      controller: controller,
      enabled: enabled,
      keyboardType: keyboardType,
      maxLines: maxLines,
      minLines: minLines,
      onChanged: onChanged,
      style: TextStyle(color: env.ink, fontSize: AppTypography.bodyMedium),
      decoration: InputDecoration(
        labelText: label,
        hintText: hintText,
        labelStyle: TextStyle(
          color: env.inkMuted,
          fontSize: AppTypography.bodySmall,
        ),
        hintStyle: TextStyle(
          color: env.inkFaint,
          fontSize: AppTypography.bodySmall,
        ),
        filled: true,
        fillColor: env.surfaceRaised,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: env.line12),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: env.line12),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: env.accentInk),
        ),
      ),
    );
  }
}
