import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/control_tokens.dart';
import 'package:omninest/app/theme/feature/music_backdrop_theme.dart';
import 'package:omninest/app/theme/feature/music_colors.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/config/file_size_thresholds.dart';
import 'package:omninest/core/widgets/workstation_dialog.dart';
import 'package:omninest/core/log/dev_log.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/utils/text_file_decoder.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_primitives.dart';
import 'package:omninest/platform/file_pick.dart';

/// 打开音乐曲目元数据编辑弹窗。
///
/// 返回 true 表示已保存提交；中途取消或关闭返回 null/false。
Future<bool?> showMusicMetadataEditDialog({
  required BuildContext context,
  required String trackId,
}) {
  return showWorkstationDialog<bool>(
    context: context,
    builder: (dialogContext) => MusicMetadataEditDialog(trackId: trackId),
  );
}

/// 音乐曲目元数据编辑弹窗。
///
/// 视觉取向为极简编辑器：封面主视觉 + 发丝分割线 + 下划线表单，
/// 不使用厚重卡片堆叠，操作集中在底部动作条；反馈一律内联呈现，
/// 不再经 ScaffoldMessenger 弹 SnackBar。
class MusicMetadataEditDialog extends ConsumerWidget {
  const MusicMetadataEditDialog({required this.trackId, super.key});

  final String trackId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(musicCenterControllerProvider);
    final track =
        state.asData?.value.tracks.where((t) => t.id == trackId).firstOrNull;
    if (track == null) {
      return const _MetadataEditLoadingDialog();
    }
    return Theme(
      data: MusicBackdropTheme.withNeutralTextButtons(Theme.of(context)),
      child: _MetadataEditForm(track: track),
    );
  }
}

/// 曲目尚未在列表状态中就位时的占位弹窗壳。
class _MetadataEditLoadingDialog extends StatelessWidget {
  const _MetadataEditLoadingDialog();

  @override
  Widget build(BuildContext context) {
    final colors = context.musicColors;
    return AlertDialog(
      backgroundColor: colors.surfaceContainer,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: colors.outline),
      ),
      content: const SizedBox(
        width: 640,
        height: 220,
        child: Center(child: AppLoading()),
      ),
    );
  }
}

class _MetadataEditForm extends ConsumerStatefulWidget {
  const _MetadataEditForm({required this.track});

  final MusicTrack track;

  @override
  ConsumerState<_MetadataEditForm> createState() => _MetadataEditFormState();
}

class _MetadataEditFormState extends ConsumerState<_MetadataEditForm> {
  int _filePickGeneration = 0;
  int _scrapeGeneration = 0;
  late final TextEditingController _titleController;
  late final TextEditingController _artistController;
  late final TextEditingController _albumController;
  late final TextEditingController _coverUrlController;
  late final TextEditingController _genreController;
  late final TextEditingController _lyricsController;
  bool _saving = false;
  bool _scrapeLoading = false;
  bool _lyricsSearching = false;
  List<MusicScrapeCandidate>? _scrapeCandidates;
  String? _coverFileName;
  List<int>? _coverBytes;
  bool _clearCover = false;
  String? _lyricsFileName;
  String? _lyricsContent;

  /// 列表投影不带歌词：打开编辑弹窗时补拉完整曲目，完成后关闭加载态。
  bool _lyricsDetailPending = false;

  /// 弹窗内联反馈：空为无反馈；[_statusIsError] 区分错误与成功文案。
  String? _statusMessage;
  bool _statusIsError = false;

  @override
  void initState() {
    super.initState();
    final track = widget.track;
    _titleController = TextEditingController(text: track.title);
    _artistController = TextEditingController(text: track.artistName);
    _albumController = TextEditingController(text: track.albumTitle);
    _coverUrlController = TextEditingController(
      text: track.manualCoverUrl ?? track.coverUrl ?? '',
    )..addListener(_onCoverUrlChanged);
    _genreController = TextEditingController(text: track.genre ?? '');
    _lyricsController = TextEditingController(text: track.lyricsRaw ?? '');
    if (track.lyricsRaw?.isNotEmpty != true) {
      _lyricsDetailPending = true;
      unawaited(_loadTrackDetail());
    }
  }

  @override
  void didUpdateWidget(_MetadataEditForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.track.lyricsRaw != widget.track.lyricsRaw &&
        _lyricsContent == null) {
      _lyricsController.text = widget.track.lyricsRaw ?? '';
    }
  }

  Future<void> _loadTrackDetail() async {
    try {
      await ref
          .read(musicCenterControllerProvider.notifier)
          .ensureTrackDetail(widget.track.id);
      if (!mounted || _lyricsContent != null) {
        return;
      }
      final lyrics =
          ref
              .read(musicCenterControllerProvider)
              .asData
              ?.value
              .tracks
              .where((track) => track.id == widget.track.id)
              .firstOrNull
              ?.lyricsRaw ??
          '';
      _lyricsController.text = lyrics;
    } on Object catch (error) {
      // Exception 已由中心控制器消化为 errorMessage；此处仅兜住 Error 类，
      // 避免 unawaited 调用把异常抛进全局 Zone。
      if (kDebugMode) {
        devLog('曲目详情补拉异常: trackId=${widget.track.id}, error=$error');
      }
    } finally {
      if (mounted) {
        setState(() => _lyricsDetailPending = false);
      }
    }
  }

  @override
  void dispose() {
    _filePickGeneration++;
    _titleController.dispose();
    _artistController.dispose();
    _albumController.dispose();
    _coverUrlController
      ..removeListener(_onCoverUrlChanged)
      ..dispose();
    _genreController.dispose();
    _lyricsController.dispose();
    super.dispose();
  }

  void _setStatus(String message, {bool error = false}) {
    if (!mounted) {
      return;
    }
    setState(() {
      _statusMessage = message;
      _statusIsError = error;
    });
  }

  void _clearStatus() {
    if (_statusMessage == null) {
      return;
    }
    setState(() => _statusMessage = null);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.musicColors;
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      backgroundColor: colors.surfaceContainer,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: colors.outline),
      ),
      titlePadding: const EdgeInsets.fromLTRB(24, 22, 16, 0),
      title: Row(
        children: [
          Icon(Icons.edit_note_rounded, color: colors.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              l10n.musicEditMetadata,
              style: TextStyle(
                color: colors.onSurface,
                fontSize: AppTypography.titleLarge,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          TextButton.icon(
            onPressed: _scrapeLoading ? null : _matchOnline,
            icon:
                _scrapeLoading
                    ? const SizedBox.square(
                      dimension: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                    : const Icon(Icons.travel_explore_rounded, size: 18),
            label: Text(l10n.musicScrapeMatch),
            style: TextButton.styleFrom(
              foregroundColor: colors.onSurfaceVariant,
            ),
          ),
          IconButton(
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            icon: Icon(
              Icons.close_rounded,
              size: 20,
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
      scrollable: true,
      content: SizedBox(
        width: 640,
        child: _EditorBody(
          track: widget.track,
          titleController: _titleController,
          artistController: _artistController,
          albumController: _albumController,
          coverUrlController: _coverUrlController,
          genreController: _genreController,
          lyricsController: _lyricsController,
          coverBytes: _coverBytes,
          coverFileName: _coverFileName,
          clearCover: _clearCover,
          lyricsFileName: _lyricsFileName,
          existingLyrics: widget.track.lyricsRaw,
          pendingLyrics: _lyricsContent,
          onLyricsChanged: (value) => setState(() => _lyricsContent = value),
          lyricsDetailPending: _lyricsDetailPending,
          onPickCover: () => unawaited(_pickCover()),
          onRemoveCover: _removeCover,
          onPickLyrics: () => unawaited(_pickLyrics()),
          onClearLyrics: _clearLyrics,
          onSearchLyrics: _lyricsSearching ? null : _searchLyrics,
          searchingLyrics: _lyricsSearching,
          scrapeCandidates: _scrapeCandidates,
          scrapeLoading: _scrapeLoading,
          onApplyCandidate: _applyCandidate,
          statusMessage: _statusMessage,
          statusIsError: _statusIsError,
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(24, 4, 24, 22),
      actions: [
        if (widget.track.hasManualOverride)
          TextButton.icon(
            onPressed: _saving ? null : _restoreOriginal,
            icon: const Icon(Icons.undo_rounded, size: 18),
            label: Text(l10n.musicRestoreOriginal),
          ),
        OutlinedButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          style: OutlinedButton.styleFrom(
            minimumSize: Size(88, AppControlTokens.buttonHeight),
            padding: AppControlTokens.buttonPadding,
          ),
          child: Text(l10n.musicCancel),
        ),
        const SizedBox(width: 12),
        FilledButton(
          onPressed: _saving ? null : _save,
          style: FilledButton.styleFrom(
            minimumSize: Size(96, AppControlTokens.buttonHeight),
            padding: AppControlTokens.buttonPadding,
          ),
          child:
              _saving
                  ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                  : Text(l10n.musicSave),
        ),
      ],
    );
  }

  Future<void> _save() async {
    _clearStatus();
    final l10n = AppLocalizations.of(context);
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      _setStatus(l10n.musicTitleRequired, error: true);
      return;
    }
    final coverUrl = _coverUrlController.text.trim();
    final coverUrlChanged = coverUrl != _originalCoverUrl(widget.track).trim();
    if (coverUrlChanged && coverUrl.isNotEmpty && !_isHttpUrl(coverUrl)) {
      _setStatus(l10n.musicCoverUrlInvalid, error: true);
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
            coverUrl: coverUrlChanged ? coverUrl : null,
            genre: _genreController.text.trim(),
            lyricsRaw: _lyricsContent,
            coverBytes: _coverBytes,
            coverFileName: _coverFileName,
            clearCover: _clearCover,
          );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (mounted) {
        _setStatus(l10n.musicSaveFailed(errorReason(error, l10n)), error: true);
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  String _originalCoverUrl(MusicTrack track) =>
      track.manualCoverUrl ?? track.coverUrl ?? '';

  bool _isHttpUrl(String value) {
    if (value.length > 2048) return false;
    final uri = Uri.tryParse(value);
    return uri != null &&
        (uri.scheme.toLowerCase() == 'http' ||
            uri.scheme.toLowerCase() == 'https') &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty;
  }

  void _onCoverUrlChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _restoreOriginal() async {
    _clearStatus();
    setState(() => _saving = true);
    try {
      final controller = ref.read(musicCenterControllerProvider.notifier);
      await controller.restoreTrackMetadata(widget.track.id);
      final restored = await controller.ensureTrackDetail(widget.track.id);
      if (!mounted) return;
      if (restored != null) {
        _titleController.text = restored.title;
        _artistController.text = restored.artistName;
        _albumController.text = restored.albumTitle;
        _coverUrlController.text =
            restored.manualCoverUrl ?? restored.coverUrl ?? '';
        _genreController.text = restored.genre ?? '';
        _lyricsController.text = restored.lyricsRaw ?? '';
        _lyricsContent = restored.lyricsRaw;
        _coverBytes = null;
        _coverFileName = null;
        _clearCover = false;
      }
      _setStatus(AppLocalizations.of(context).musicMetadataRestored);
    } on Object catch (error) {
      if (mounted) {
        _setStatus(
          AppLocalizations.of(
            context,
          ).musicSaveFailed(errorReason(error, AppLocalizations.of(context))),
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _searchLyrics() async {
    _clearStatus();
    final l10n = AppLocalizations.of(context);
    setState(() => _lyricsSearching = true);
    MusicLyricsResult? result;
    Object? failure;
    try {
      result = await ref
          .read(musicCenterControllerProvider.notifier)
          .searchLyrics(widget.track);
    } on Object catch (error) {
      failure = error;
    }
    if (!mounted) {
      return;
    }
    setState(() => _lyricsSearching = false);
    if (failure != null) {
      final friendly =
          describeUserFacingError(failure, l10n: l10n).displayMessage;
      _setStatus(l10n.musicSaveFailed(friendly), error: true);
      return;
    }
    final lyrics = result?.bestLyrics;
    if (lyrics == null) {
      _setStatus(l10n.musicLyricsNoResult);
      return;
    }
    final confirmed = await showWorkstationDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final l10n = AppLocalizations.of(dialogContext);
        final candidate = result!;
        final preview = candidate.bestLyrics ?? '';
        final colors = dialogContext.musicColors;
        return AlertDialog(
          backgroundColor: colors.surfaceContainer,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(color: colors.outline),
          ),
          title: Text(l10n.musicLyricsSearch),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${candidate.trackName ?? widget.track.title} — ${candidate.artistName ?? widget.track.artistName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(dialogContext).textTheme.titleSmall,
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: SingleChildScrollView(
                    child: Text(
                      preview,
                      style: Theme.of(dialogContext).textTheme.bodySmall
                          ?.copyWith(fontFamily: AppTypography.monoFamily),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.musicCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.musicLyricsApply),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) {
      return;
    }
    setState(() => _lyricsSearching = true);
    try {
      final updated = await ref
          .read(musicCenterControllerProvider.notifier)
          .applyLyrics(widget.track, lyrics);
      if (!mounted) {
        return;
      }
      setState(() {
        _lyricsContent = lyrics;
        _lyricsFileName = l10n.musicLyricsOnlineSource;
        _lyricsController.text = lyrics;
      });
      _setStatus(l10n.musicLyricsApplied(updated.title));
    } on Object catch (error) {
      if (mounted) {
        _setStatus(l10n.musicSaveFailed(errorReason(error, l10n)), error: true);
      }
    } finally {
      if (mounted) {
        setState(() => _lyricsSearching = false);
      }
    }
  }

  Future<void> _matchOnline() async {
    _clearStatus();
    final generation = ++_scrapeGeneration;
    setState(() {
      _scrapeLoading = true;
      _scrapeCandidates = null;
    });
    try {
      final candidates = await ref
          .read(musicCenterControllerProvider.notifier)
          .scrapeCandidates(widget.track);
      if (!mounted || generation != _scrapeGeneration) {
        return;
      }
      setState(() => _scrapeCandidates = candidates);
    } on Object catch (error) {
      if (!mounted || generation != _scrapeGeneration) {
        return;
      }
      setState(() => _scrapeCandidates = const <MusicScrapeCandidate>[]);
      _setStatus(
        AppLocalizations.of(
          context,
        ).musicSaveFailed(errorReason(error, AppLocalizations.of(context))),
        error: true,
      );
    } finally {
      if (mounted && generation == _scrapeGeneration) {
        setState(() => _scrapeLoading = false);
      }
    }
  }

  Future<void> _applyCandidate(MusicScrapeCandidate candidate) async {
    _clearStatus();
    final generation = ++_scrapeGeneration;
    setState(() => _scrapeLoading = true);
    try {
      await ref
          .read(musicCenterControllerProvider.notifier)
          .applyScrapeCandidate(widget.track, candidate);
      if (!mounted) {
        return;
      }
      final updated =
          ref
              .read(musicCenterControllerProvider)
              .asData
              ?.value
              .tracks
              .where((t) => t.id == widget.track.id)
              .firstOrNull;
      if (updated != null) {
        _titleController.text = updated.title;
        _artistController.text = updated.artistName;
        _albumController.text = updated.albumTitle;
        _genreController.text = updated.genre ?? '';
      }
      _setStatus(AppLocalizations.of(context).musicScrapeApplied);
    } on Object catch (error) {
      if (mounted) {
        _setStatus(
          AppLocalizations.of(
            context,
          ).musicSaveFailed(errorReason(error, AppLocalizations.of(context))),
          error: true,
        );
      }
    } finally {
      if (mounted && generation == _scrapeGeneration) {
        setState(() => _scrapeLoading = false);
      }
    }
  }

  String? _blankToNull(String text) {
    final trimmed = text.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<void> _pickCover() async {
    final generation = ++_filePickGeneration;
    try {
      final result = await FilePick.pickImages();
      if (!mounted || generation != _filePickGeneration) {
        return;
      }
      if (result.isNotEmpty) {
        final file = result.first;
        final length = await file.length();
        if (!mounted || generation != _filePickGeneration) {
          return;
        }
        if (length != null && length > FileSizeThresholds.musicCoverMaxBytes) {
          _setStatus(
            AppLocalizations.of(context).musicPlaylistCoverTooLarge,
            error: true,
          );
          return;
        }
        final bytes = await file.readBytes();
        if (!mounted || generation != _filePickGeneration) {
          return;
        }
        setState(() {
          _coverFileName = file.name;
          _coverBytes = bytes;
          _clearCover = false;
          _coverUrlController.clear();
        });
      }
    } on Object catch (error) {
      // 两个选择动作都挂在 VoidCallback 上，异常没人接就会落进全局 Zone；只能内联回报。
      devLog('音乐封面读取异常: error=$error');
      if (!mounted) {
        return;
      }
      _setStatus(
        AppLocalizations.of(context).musicCoverReadFailed,
        error: true,
      );
    }
  }

  /// 清除本地待传封面；否则标记保存时显式清空服务端封面。
  void _removeCover() {
    setState(() {
      if (_coverBytes != null) {
        _coverBytes = null;
        _coverFileName = null;
        return;
      }
      _clearCover = true;
      _coverUrlController.clear();
    });
  }

  /// 清空歌词：以空字符串提交，后端会同时清空原文与译文。
  void _clearLyrics() {
    setState(() {
      _lyricsContent = '';
      _lyricsFileName = null;
      _lyricsController.clear();
    });
  }

  Future<void> _pickLyrics() async {
    final generation = ++_filePickGeneration;
    try {
      final result = await FilePick.pickFiles(
        allowedExtensions: const ['lrc', 'txt', 'srt', 'vtt'],
      );
      if (!mounted || generation != _filePickGeneration) {
        return;
      }
      if (result.isNotEmpty) {
        final file = result.first;
        final length = await file.length();
        if (!mounted || generation != _filePickGeneration) {
          return;
        }
        if (length != null && length > FileSizeThresholds.musicLyricsMaxBytes) {
          _setStatus(
            AppLocalizations.of(context).musicLyricsTooLarge,
            error: true,
          );
          return;
        }
        final bytes = await file.readBytes();
        if (!mounted || generation != _filePickGeneration) {
          return;
        }
        setState(() {
          _lyricsFileName = file.name;
          _lyricsContent = bytes.isEmpty ? null : decodeTextFileBytes(bytes);
          _lyricsController.text = _lyricsContent ?? '';
        });
      }
    } on Object catch (error) {
      // 歌词文件经常是 GBK/ANSI 中文编码，严格 UTF-8 解码会抛异常；统一走容错解码，
      // 仍然读不出来时内联回报，而不是把异常丢给全局 Zone。
      devLog('歌词文件读取异常: error=$error');
      if (!mounted) {
        return;
      }
      _setStatus(
        AppLocalizations.of(context).musicLyricsReadFailed,
        error: true,
      );
    }
  }
}

class _EditorBody extends StatelessWidget {
  const _EditorBody({
    required this.track,
    required this.titleController,
    required this.artistController,
    required this.albumController,
    required this.coverUrlController,
    required this.genreController,
    required this.lyricsController,
    required this.coverBytes,
    required this.coverFileName,
    required this.clearCover,
    required this.lyricsFileName,
    required this.existingLyrics,
    required this.pendingLyrics,
    required this.onLyricsChanged,
    required this.lyricsDetailPending,
    required this.onPickCover,
    required this.onRemoveCover,
    required this.onPickLyrics,
    required this.onClearLyrics,
    required this.onSearchLyrics,
    required this.searchingLyrics,
    required this.scrapeCandidates,
    required this.scrapeLoading,
    required this.onApplyCandidate,
    required this.statusMessage,
    required this.statusIsError,
  });

  final MusicTrack track;
  final TextEditingController titleController;
  final TextEditingController artistController;
  final TextEditingController albumController;
  final TextEditingController coverUrlController;
  final TextEditingController genreController;
  final TextEditingController lyricsController;
  final List<int>? coverBytes;
  final String? coverFileName;
  final bool clearCover;
  final String? lyricsFileName;
  final String? existingLyrics;
  final String? pendingLyrics;
  final ValueChanged<String> onLyricsChanged;
  final bool lyricsDetailPending;
  final VoidCallback onPickCover;
  final VoidCallback onRemoveCover;
  final VoidCallback onPickLyrics;
  final VoidCallback onClearLyrics;
  final VoidCallback? onSearchLyrics;
  final bool searchingLyrics;
  final List<MusicScrapeCandidate>? scrapeCandidates;
  final bool scrapeLoading;
  final ValueChanged<MusicScrapeCandidate> onApplyCandidate;
  final String? statusMessage;
  final bool statusIsError;

  @override
  Widget build(BuildContext context) {
    final coverPanel = _CoverPanel(
      track: track,
      coverUrl: coverUrlController.text,
      previewBytes: coverBytes,
      pendingFileName: coverFileName,
      clearCover: clearCover,
      onPickCover: onPickCover,
      onRemoveCover: onRemoveCover,
    );
    final formPanel = _FormFields(
      titleController: titleController,
      artistController: artistController,
      albumController: albumController,
      coverUrlController: coverUrlController,
      genreController: genreController,
    );
    final lyricsSection = _LyricsSection(
      lyricsFileName: lyricsFileName,
      existingLyrics: existingLyrics,
      pendingLyrics: pendingLyrics,
      lyricsController: lyricsController,
      onChanged: onLyricsChanged,
      detailPending: lyricsDetailPending,
      onPickLyrics: onPickLyrics,
      onClearLyrics: onClearLyrics,
      onSearchLyrics: onSearchLyrics,
      searchingLyrics: searchingLyrics,
    );

    final candidatesSection =
        scrapeCandidates == null
            ? null
            : _ScrapeCandidates(
              candidates: scrapeCandidates!,
              applying: scrapeLoading,
              onApply: onApplyCandidate,
            );

    // AlertDialog(scrollable) 会按 intrinsic 测量内容，LayoutBuilder 无法
    // 参与；窄屏切栈改用屏幕宽度判据（与歌单编辑弹窗同约定）。640 内容宽
    // 加弹窗默认内边距后，760 以下必被收窄，此时退化为纵向堆叠。
    final compact = MediaQuery.sizeOf(context).width < 760;
    final topSection =
        compact
            ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: coverPanel),
                const SizedBox(height: 24),
                formPanel,
              ],
            )
            : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 232, child: coverPanel),
                const SizedBox(width: 28),
                Expanded(child: formPanel),
              ],
            );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        topSection,
        const SizedBox(height: 24),
        lyricsSection,
        const SizedBox(height: 18),
        Text(
          AppLocalizations.of(context).musicMetadataScopeNote,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: context.musicColors.onSurfaceVariant,
          ),
        ),
        if (candidatesSection != null) ...[
          const SizedBox(height: 24),
          candidatesSection,
        ],
        if (statusMessage != null) ...[
          const SizedBox(height: 18),
          _InlineStatus(message: statusMessage!, error: statusIsError),
        ],
      ],
    );
  }
}

/// 弹窗内联反馈行：成功与错误共用同一形态，靠前景色区分。
class _InlineStatus extends StatelessWidget {
  const _InlineStatus({required this.message, required this.error});

  final String message;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final colors = context.musicColors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          error ? Icons.error_outline_rounded : Icons.check_circle_outline,
          size: 16,
          color: error ? colors.danger : colors.primary,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: error ? colors.danger : colors.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

/// 元数据编辑弹窗的分区组件：封面面板、表单字段、歌词区与刮削候选
/// （自编辑弹窗主体拆出以控制单文件规模）。

class _CoverPanel extends StatefulWidget {
  const _CoverPanel({
    required this.track,
    required this.coverUrl,
    required this.previewBytes,
    required this.pendingFileName,
    required this.clearCover,
    required this.onPickCover,
    required this.onRemoveCover,
  });

  final MusicTrack track;
  final String coverUrl;
  final List<int>? previewBytes;
  final String? pendingFileName;
  final bool clearCover;
  final VoidCallback onPickCover;
  final VoidCallback onRemoveCover;

  @override
  State<_CoverPanel> createState() => _CoverPanelState();
}

class _CoverPanelState extends State<_CoverPanel> {
  bool _hovering = false;
  List<int>? _previewSource;
  Uint8List? _previewBytes;

  @override
  void initState() {
    super.initState();
    _syncPreviewBytes();
  }

  @override
  void didUpdateWidget(covariant _CoverPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.previewBytes, widget.previewBytes)) {
      _syncPreviewBytes();
    }
  }

  /// 封面字节按来源实例转换一次：每次 build 都 `Uint8List.fromList`
  /// 会把整张封面再深拷贝一份，而弹窗里任意状态变化都会重建子树。
  void _syncPreviewBytes() {
    final source = widget.previewBytes;
    if (source == null) {
      _previewSource = null;
      _previewBytes = null;
      return;
    }
    if (identical(source, _previewSource)) {
      return;
    }
    _previewSource = source;
    _previewBytes = source is Uint8List ? source : Uint8List.fromList(source);
  }

  bool get _hasPendingSelection => widget.previewBytes != null;

  bool get _hasCoverToClear =>
      _hasPendingSelection ||
      (!widget.clearCover &&
          (widget.coverUrl.trim().isNotEmpty ||
              widget.track.coverUrl?.isNotEmpty == true));

  @override
  Widget build(BuildContext context) {
    final colors = context.musicColors;
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final showRemoteCover =
        widget.previewBytes == null &&
        !widget.clearCover &&
        widget.coverUrl.trim().isNotEmpty;
    final preview = _previewBytes;
    return Column(
      children: [
        Semantics(
          button: true,
          label: l10n.musicCoverPick,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _hovering = true),
            onExit: (_) => setState(() => _hovering = false),
            child: InkWell(
              onTap: widget.onPickCover,
              borderRadius: BorderRadius.circular(12),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: colors.shadow.withValues(alpha: 0.18),
                          blurRadius: 24,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox.square(
                        dimension: 220,
                        child:
                            preview != null
                                ? Image.memory(
                                  preview,
                                  fit: BoxFit.cover,
                                  // 220dp 显示位按设备像素比解码：不传 cacheWidth
                                  // 会把原图（常见 3000px+）整张解成位图常驻缓存。
                                  cacheWidth:
                                      (220 *
                                              MediaQuery.devicePixelRatioOf(
                                                context,
                                              ))
                                          .ceil(),
                                )
                                : MusicDeckArtwork(
                                  title: widget.track.title,
                                  imageUrl:
                                      showRemoteCover
                                          ? widget.coverUrl.trim()
                                          : null,
                                  borderRadius: 12,
                                  icon: Icons.album_rounded,
                                ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedOpacity(
                        opacity: _hovering ? 1 : 0,
                        duration: const Duration(milliseconds: 160),
                        alwaysIncludeSemantics: true,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            color: colors.overlay.withValues(alpha: 0.36),
                          ),
                          child: Icon(
                            Icons.photo_camera_outlined,
                            color: scheme.onPrimary.withValues(alpha: 0.92),
                            size: 28,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          widget.pendingFileName ??
              (widget.clearCover ? l10n.musicCoverRemove : l10n.musicCoverPick),
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        if (_hasCoverToClear) ...[
          const SizedBox(height: 4),
          TextButton(
            onPressed: widget.onRemoveCover,
            child: Text(
              _hasPendingSelection ? l10n.musicCancel : l10n.musicCoverRemove,
            ),
          ),
        ],
        const SizedBox(height: 6),
        Text(
          widget.track.qualityText,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: colors.onSurfaceVariant,
            letterSpacing: 0.4,
          ),
        ),
      ],
    );
  }
}

class _FormFields extends StatelessWidget {
  const _FormFields({
    required this.titleController,
    required this.artistController,
    required this.albumController,
    required this.coverUrlController,
    required this.genreController,
  });

  final TextEditingController titleController;
  final TextEditingController artistController;
  final TextEditingController albumController;
  final TextEditingController coverUrlController;
  final TextEditingController genreController;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _UnderlineField(
          label: l10n.musicFieldTitle,
          controller: titleController,
          required: true,
        ),
        const SizedBox(height: 22),
        _UnderlineField(
          label: l10n.musicFieldArtist,
          controller: artistController,
        ),
        const SizedBox(height: 22),
        _UnderlineField(
          label: l10n.musicFieldAlbum,
          controller: albumController,
        ),
        const SizedBox(height: 22),
        _UnderlineField(
          label: l10n.musicCoverImageUrl,
          controller: coverUrlController,
          keyboardType: TextInputType.url,
        ),
        const SizedBox(height: 22),
        _UnderlineField(
          label: l10n.musicFieldGenre,
          controller: genreController,
        ),
      ],
    );
  }
}

class _UnderlineField extends StatelessWidget {
  const _UnderlineField({
    required this.label,
    required this.controller,
    this.required = false,
    this.keyboardType,
  });

  final String label;
  final TextEditingController controller;
  final bool required;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    final colors = context.musicColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          required ? '$label *' : label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: colors.onSurfaceVariant,
            letterSpacing: 0.6,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          style: Theme.of(
            context,
          ).textTheme.bodyLarge?.copyWith(color: colors.onSurface, height: 1.4),
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.only(bottom: 10, top: 4),
            border: _underline(colors.outline),
            enabledBorder: _underline(colors.outline),
            focusedBorder: _underline(colors.primary, width: 1.5),
            errorBorder: _underline(colors.danger),
            focusedErrorBorder: _underline(colors.danger, width: 1.5),
          ),
        ),
      ],
    );
  }

  OutlineInputBorder _underline(Color color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.zero,
      borderSide: BorderSide(color: color, width: width),
    );
  }
}

class _LyricsSection extends StatelessWidget {
  const _LyricsSection({
    required this.lyricsFileName,
    required this.lyricsController,
    required this.existingLyrics,
    required this.pendingLyrics,
    required this.onChanged,
    required this.detailPending,
    required this.onPickLyrics,
    required this.onClearLyrics,
    required this.onSearchLyrics,
    required this.searchingLyrics,
  });

  final String? lyricsFileName;
  final TextEditingController lyricsController;
  final String? existingLyrics;
  final String? pendingLyrics;
  final ValueChanged<String> onChanged;
  final bool detailPending;
  final VoidCallback onPickLyrics;
  final VoidCallback onClearLyrics;
  final VoidCallback? onSearchLyrics;
  final bool searchingLyrics;

  @override
  Widget build(BuildContext context) {
    final colors = context.musicColors;
    final l10n = AppLocalizations.of(context);
    final previewSource = pendingLyrics ?? existingLyrics;
    final preview = previewSource?.trim() ?? '';
    final cleared = pendingLyrics == '';
    final status =
        cleared
            ? l10n.musicNoLyrics
            : pendingLyrics != null
            ? lyricsFileName ?? l10n.musicLyricsEdited
            : preview.isNotEmpty
            ? l10n.musicLyricsExisting
            : l10n.musicNoLyrics;
    final canClear = !cleared && preview.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.musicLyricsFile,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              onPressed: onPickLyrics,
              icon: const Icon(Icons.lyrics_rounded, size: 18),
              label: Text(lyricsFileName ?? l10n.musicLyricsPick),
              style: OutlinedButton.styleFrom(
                minimumSize: Size(0, AppControlTokens.buttonHeight),
                padding: AppControlTokens.buttonPadding,
              ),
            ),
            OutlinedButton.icon(
              onPressed: onSearchLyrics,
              icon:
                  searchingLyrics
                      ? const SizedBox.square(
                        dimension: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                      : const Icon(Icons.travel_explore_rounded, size: 18),
              label: Text(l10n.musicLyricsSearch),
              style: OutlinedButton.styleFrom(
                minimumSize: Size(0, AppControlTokens.buttonHeight),
                padding: AppControlTokens.buttonPadding,
              ),
            ),
            if (canClear)
              TextButton(
                onPressed: onClearLyrics,
                child: Text(l10n.musicLyricsClear),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Text(
                status,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (detailPending)
              const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: lyricsController,
          onChanged: onChanged,
          minLines: 6,
          maxLines: 10,
          keyboardType: TextInputType.multiline,
          textAlignVertical: TextAlignVertical.top,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontFamily: AppTypography.monoFamily,
            height: 1.55,
            color: colors.onSurface,
          ),
          decoration: InputDecoration(
            hintText: l10n.musicLyricsEditHint,
            filled: true,
            fillColor: colors.fieldFill.withValues(alpha: 0.55),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: colors.fieldBorder),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: colors.fieldBorder),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: colors.primary),
            ),
          ),
        ),
      ],
    );
  }
}

class _ScrapeCandidates extends StatelessWidget {
  const _ScrapeCandidates({
    required this.candidates,
    required this.applying,
    required this.onApply,
  });

  final List<MusicScrapeCandidate> candidates;
  final bool applying;
  final ValueChanged<MusicScrapeCandidate> onApply;

  @override
  Widget build(BuildContext context) {
    final colors = context.musicColors;
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.musicScrapeCandidatesTitle,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
        ),
        const SizedBox(height: 12),
        if (candidates.isEmpty)
          Text(
            l10n.musicScrapeNoCandidates,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
          )
        else
          for (final candidate in candidates)
            _ScrapeCandidateRow(
              candidate: candidate,
              applying: applying,
              onApply: () => onApply(candidate),
            ),
      ],
    );
  }
}

class _ScrapeCandidateRow extends StatelessWidget {
  const _ScrapeCandidateRow({
    required this.candidate,
    required this.applying,
    required this.onApply,
  });

  final MusicScrapeCandidate candidate;
  final bool applying;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    final colors = context.musicColors;
    final l10n = AppLocalizations.of(context);
    final chips = <String>[
      if (candidate.releaseDate != null)
        '${candidate.releaseDate!.year}-${candidate.releaseDate!.month.toString().padLeft(2, '0')}-${candidate.releaseDate!.day.toString().padLeft(2, '0')}',
      if (candidate.durationSeconds != null)
        _formatDuration(candidate.durationSeconds!),
      if (candidate.trackNumber != null) '#${candidate.trackNumber}',
      if (candidate.coverUrl != null) l10n.musicCoverImage,
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: applying ? null : onApply,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        candidate.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${candidate.artistName} · ${candidate.albumTitle}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      if (chips.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final chip in chips)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.fieldFill,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: colors.fieldBorder),
                                ),
                                child: Text(
                                  chip,
                                  style: Theme.of(
                                    context,
                                  ).textTheme.labelSmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton.tonal(
                  onPressed: applying ? null : onApply,
                  style: FilledButton.styleFrom(
                    minimumSize: Size(0, AppControlTokens.buttonHeight),
                    padding: AppControlTokens.buttonPadding,
                  ),
                  child: Text(l10n.musicScrapeApply),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatDuration(int seconds) {
    final minutes = seconds ~/ 60;
    final rest = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${rest.toString().padLeft(2, '0')}';
  }
}
