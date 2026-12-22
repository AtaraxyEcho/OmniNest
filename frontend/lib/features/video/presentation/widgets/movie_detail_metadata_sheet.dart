import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/config/file_size_thresholds.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/features/video/application/movie_controller.dart';
import 'package:omninest/features/video/application/movie_metadata_commands.dart';
import 'package:omninest/features/video/domain/movie_models.dart';
import 'package:omninest/features/video/presentation/widgets/movie_detail_poster_field.dart';
import 'package:omninest/features/video/presentation/widgets/movie_feedback.dart';
import 'package:omninest/platform/file_pick.dart';

/// 移动端影视 8 字段元数据编辑底部面板。
///
/// 与桌面详情抽屉共享提交契约：标题、年份、时长、类型、评分、演员、简介、
/// 海报上传/清空/外链，并在服务端保留 `manualMetadataOriginal` 时提供恢复原始元数据。
Future<bool?> showMovieMetadataSheet(
  BuildContext context,
  MovieVideoItem item,
) {
  final ambience = MobileSheetAmbience.capture(context);
  return showMobileModalSheet<bool>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    sheetSize: MobileSheetSize.wide,
    backgroundColor: Colors.transparent,
    barrierColor: context.env.modalScrim,
    builder: (sheetContext) {
      return ambience.wrap(
        MobileSheetSemantics(child: _MovieMetadataSheetBody(item: item)),
      );
    },
  );
}

class _MovieMetadataSheetBody extends ConsumerStatefulWidget {
  const _MovieMetadataSheetBody({required this.item});

  final MovieVideoItem item;

  @override
  ConsumerState<_MovieMetadataSheetBody> createState() =>
      _MovieMetadataSheetBodyState();
}

class _MovieMetadataSheetBodyState
    extends ConsumerState<_MovieMetadataSheetBody> {
  static const List<String> _posterExtensions = <String>[
    'jpg',
    'jpeg',
    'png',
    'webp',
    'gif',
  ];

  late final TextEditingController _title;
  late final TextEditingController _year;
  late final TextEditingController _runtime;
  late final TextEditingController _genre;
  late final TextEditingController _rating;
  late final TextEditingController _cast;
  late final TextEditingController _overview;
  late final TextEditingController _posterUrl;
  late final String _initialPosterUrl;

  PickedVideoPoster? _pickedPoster;
  bool _clearPoster = false;
  bool _pickingPoster = false;
  bool _saving = false;
  String? _posterError;

  bool get _canRestoreOriginal =>
      widget.item.metadata['manualMetadataOriginal'] is Map;

  bool get _isDirty {
    final item = widget.item;
    final initialYear = item.releaseDate?.year.toString() ?? '';
    final initialRuntime =
        item.runtimeSeconds != null && item.runtimeSeconds! > 0
            ? _formatRuntime(item.runtimeSeconds!)
            : '';
    final initialGenre = item.genres.join(', ');
    final initialRating = item.rating?.toStringAsFixed(1) ?? '';
    final initialCast = item.castMembers
        .map((member) => member.name)
        .join(', ');
    final initialOverview = item.overview ?? '';
    return _pickedPoster != null ||
        _clearPoster ||
        _title.text.trim() != item.title ||
        _year.text.trim() != initialYear ||
        _runtime.text.trim() != initialRuntime ||
        _genre.text.trim() != initialGenre ||
        _rating.text.trim() != initialRating ||
        _cast.text.trim() != initialCast ||
        _overview.text.trim() != initialOverview ||
        _posterUrl.text.trim() != _initialPosterUrl;
  }

  Future<void> _handleClose() async {
    if (_saving) return;
    if (_isDirty) {
      final isZh = Localizations.localeOf(context).languageCode == 'zh';
      final discard = await showMobileConfirmSheet(
        context,
        title: isZh ? '放弃未保存的修改？' : 'Discard unsaved changes?',
        message:
            isZh
                ? '当前编辑的元数据尚未保存，离开后修改将会丢失。'
                : 'Your metadata edits have not been saved yet.',
        confirmLabel: isZh ? '放弃' : 'Discard',
        destructive: true,
      );
      if (!discard || !mounted) return;
    }
    Navigator.of(context).pop(false);
  }

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _title = TextEditingController(text: item.title);
    _year = TextEditingController(
      text: item.releaseDate?.year.toString() ?? '',
    );
    _runtime = TextEditingController(
      text:
          item.runtimeSeconds != null && item.runtimeSeconds! > 0
              ? _formatRuntime(item.runtimeSeconds!)
              : '',
    );
    _genre = TextEditingController(text: item.genres.join(', '));
    _rating = TextEditingController(
      text: item.rating?.toStringAsFixed(1) ?? '',
    );
    _cast = TextEditingController(
      text: item.castMembers.map((member) => member.name).join(', '),
    );
    _overview = TextEditingController(text: item.overview ?? '');

    final storedPosterUrl = item.metadata['manualPosterUrl']?.toString().trim();
    final externalPosterUrl =
        item.posterFileId == null &&
                item.posterImageUrl != null &&
                _isHttpUrl(item.posterImageUrl!.trim())
            ? item.posterImageUrl!.trim()
            : null;
    _posterUrl = TextEditingController(
      text:
          (storedPosterUrl != null && storedPosterUrl.isNotEmpty)
              ? storedPosterUrl
              : (externalPosterUrl ?? ''),
    );
    _initialPosterUrl = _posterUrl.text;
  }

  @override
  void dispose() {
    _title.dispose();
    _year.dispose();
    _runtime.dispose();
    _genre.dispose();
    _rating.dispose();
    _cast.dispose();
    _overview.dispose();
    _posterUrl.dispose();
    super.dispose();
  }

  bool get _yearValid {
    final text = _year.text.trim();
    return text.isEmpty || RegExp(r'^\d{4}$').hasMatch(text);
  }

  bool get _ratingValid {
    final text = _rating.text.trim();
    if (text.isEmpty) {
      return true;
    }
    final parsed = double.tryParse(text);
    return parsed != null && parsed.isFinite && parsed >= 0 && parsed <= 10;
  }

  bool get _canSave =>
      _title.text.trim().isNotEmpty && _yearValid && _ratingValid;

  Future<void> _pickPoster() async {
    if (_pickingPoster || _saving) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() {
      _pickingPoster = true;
      _posterError = null;
    });
    try {
      final files = await FilePick.pickImages();
      if (!mounted || files.isEmpty) {
        return;
      }
      final file = files.first;
      final fileName = file.name.trim();
      final dot = fileName.lastIndexOf('.');
      final ext =
          dot >= 0 && dot < fileName.length - 1
              ? fileName.substring(dot + 1).toLowerCase()
              : '';
      if (!_posterExtensions.contains(ext)) {
        setState(() => _posterError = 'JPG / PNG / WebP / GIF');
        return;
      }
      final bytes = await file.readBytes();
      if (!mounted) {
        return;
      }
      if (bytes.isEmpty) {
        setState(() => _posterError = l10n.musicCoverReadFailed);
        return;
      }
      if (bytes.length > FileSizeThresholds.readerCoverMaxBytes) {
        final maxMb =
            (FileSizeThresholds.readerCoverMaxBytes / (1024 * 1024)).round();
        setState(() => _posterError = '${maxMb}MB');
        return;
      }
      setState(() {
        _pickedPoster = PickedVideoPoster(
          bytes: bytes,
          fileName: fileName.isEmpty ? 'poster.$ext' : fileName,
        );
        _clearPoster = false;
        _posterError = null;
      });
    } on Object catch (error) {
      if (mounted) {
        setState(() => _posterError = movieErrorMessage(error, l10n));
      }
    } finally {
      if (mounted) {
        setState(() => _pickingPoster = false);
      }
    }
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final title = _title.text.trim();
    if (!_canSave || _saving) {
      return;
    }
    final yearText = _year.text.trim();
    final year = yearText.isEmpty ? null : int.tryParse(yearText);
    final runtimeText = _runtime.text.trim();
    final runtimeSeconds = _parseRuntime(runtimeText);
    final ratingText = _rating.text.trim();
    final rating = ratingText.isEmpty ? null : double.tryParse(ratingText);
    final posterUrl = _posterUrl.text.trim();

    if (runtimeText.isNotEmpty && runtimeSeconds == null) {
      showMovieFeedback(context, l10n.videoMetaRuntimeInvalid, isError: true);
      return;
    }
    if (_pickedPoster == null &&
        !_clearPoster &&
        posterUrl.isNotEmpty &&
        !_isHttpUrl(posterUrl)) {
      setState(() => _posterError = l10n.videoMetaPosterUrlInvalid);
      return;
    }

    setState(() {
      _posterError = null;
      _saving = true;
    });
    try {
      final commands = ref.read(movieMetadataCommandsProvider);
      String? uploadedPosterFileId;
      if (_pickedPoster != null) {
        uploadedPosterFileId = await commands.uploadPoster(
          bytes: _pickedPoster!.bytes,
          fileName: _pickedPoster!.fileName,
        );
      }
      final shouldClearPoster = _clearPoster && uploadedPosterFileId == null;
      final posterUrlChanged = posterUrl != _initialPosterUrl.trim();
      await commands.updateMetadata(
        videoItemId: widget.item.id,
        title: title,
        originalTitle: widget.item.originalTitle,
        releaseDate: year != null ? DateTime(year) : widget.item.releaseDate,
        overview: _overview.text.trim(),
        posterFileId:
            shouldClearPoster
                ? null
                : (uploadedPosterFileId ?? widget.item.posterFileId),
        backdropFileId: widget.item.backdropFileId,
        runtimeSeconds:
            runtimeText.isEmpty
                ? null
                : (runtimeSeconds ?? widget.item.runtimeSeconds),
        clearRuntime: runtimeText.isEmpty,
        clearPoster: shouldClearPoster,
        genres: _splitCommaSeparated(_genre.text),
        rating: rating,
        cast: _splitCommaSeparated(_cast.text),
        posterUrl:
            !shouldClearPoster &&
                    uploadedPosterFileId == null &&
                    posterUrlChanged
                ? posterUrl
                : null,
        metadataStatus: 'MANUAL',
      );
      if (!mounted) {
        return;
      }
      ref.invalidate(movieDetailProvider(widget.item.id));
      unawaited(
        ref.read(movieCenterControllerProvider.notifier).refreshForRealtime(),
      );
      showMovieFeedback(context, l10n.videoMetadataSaved);
      Navigator.of(context).pop(true);
    } on Object catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          movieErrorMessage(error, l10n),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _restoreOriginal() async {
    if (_saving || !_canRestoreOriginal) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() => _saving = true);
    try {
      await ref
          .read(movieMetadataCommandsProvider)
          .updateMetadata(
            videoItemId: widget.item.id,
            title:
                _title.text.trim().isEmpty
                    ? widget.item.title
                    : _title.text.trim(),
            restoreOriginal: true,
          );
      if (!mounted) {
        return;
      }
      ref.invalidate(movieDetailProvider(widget.item.id));
      unawaited(
        ref.read(movieCenterControllerProvider.notifier).refreshForRealtime(),
      );
      showMovieFeedback(context, l10n.readerMetadataRestored);
      Navigator.of(context).pop(true);
    } on Object catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          movieErrorMessage(error, l10n),
          isError: true,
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
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.90;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1.0,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 620, maxHeight: maxHeight),
          child: ClipRRect(
            borderRadius: mobileSheetBorderRadius(context),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: env.sheetSolid,
                borderRadius: mobileSheetBorderRadius(context),
                border:
                    isMobileTabletModal(context)
                        ? Border.all(color: env.line13)
                        : Border(top: BorderSide(color: env.line13)),
                boxShadow: [
                  BoxShadow(
                    color: env.sheetGlow,
                    blurRadius: 48,
                    offset: const Offset(0, -16),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                bottom: !isMobileTabletModal(context),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const MobileSheetDragHandle(topMargin: 10, bottomMargin: 8),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.videoMetaEyebrow.toUpperCase(),
                                  style: TextStyle(
                                    fontFamily: AppTypography.monoFamily,
                                    fontFamilyFallback:
                                        AppTypography.monoFamilyFallback,
                                    fontSize: AppTypography.labelNano,
                                    letterSpacing: 1.5,
                                    fontWeight: FontWeight.w700,
                                    color: env.groupLabelInk,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  l10n.videoMetaEditDetails,
                                  style: TextStyle(
                                    fontFamily: AppTypography.serifFamily,
                                    fontFamilyFallback:
                                        AppTypography.serifFamilyFallback,
                                    fontSize: AppTypography.titleLarge,
                                    color: env.ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton(
                            tooltip: l10n.coreClose,
                            onPressed:
                                _saving
                                    ? null
                                    : () => unawaited(_handleClose()),
                            style: IconButton.styleFrom(
                              backgroundColor: env.surfaceTint,
                              foregroundColor: env.ink,
                              minimumSize: const Size.square(36),
                              shape: const CircleBorder(),
                            ),
                            icon: const Icon(Icons.close_rounded, size: 18),
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: env.line09),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                        child: MobileMetaForm(
                          coverAside: VideoPosterPickerSection(
                            previewUrl: widget.item.posterImageUrl,
                            cacheKey: 'movie-poster:${widget.item.id}',
                            pickedPoster: _pickedPoster,
                            cleared: _clearPoster,
                            picking: _pickingPoster,
                            enabled: !_saving,
                            urlController: _posterUrl,
                            posterError: _posterError,
                            onPick: _pickPoster,
                            onClear: () {
                              setState(() {
                                _pickedPoster = null;
                                _clearPoster = true;
                                _posterError = null;
                              });
                            },
                            onUrlChanged: (_) {
                              setState(() {
                                _pickedPoster = null;
                                _clearPoster = false;
                                _posterError = null;
                              });
                            },
                          ),
                          fields: [
                            VideoMetadataSheetField(
                              controller: _title,
                              label: l10n.videoMetaFieldTitle,
                              errorText:
                                  _title.text.trim().isEmpty
                                      ? l10n.videoTitleRequired
                                      : null,
                              onChanged: (_) => setState(() {}),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: VideoMetadataSheetField(
                                    controller: _year,
                                    label: l10n.videoMetaFieldYear,
                                    hintText: '2024',
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                    ],
                                    maxLength: 4,
                                    errorText: _yearValid ? null : 'YYYY',
                                    onChanged: (_) => setState(() {}),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: VideoMetadataSheetField(
                                    controller: _runtime,
                                    label: l10n.videoMetaFieldRuntime,
                                    hintText: '2h 14m',
                                    onChanged: (_) => setState(() {}),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: VideoMetadataSheetField(
                                    controller: _rating,
                                    label: l10n.videoMetaFieldRating,
                                    hintText: '8.0',
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    errorText:
                                        _ratingValid ? null : '0.0 - 10.0',
                                    onChanged: (_) => setState(() {}),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            VideoMetadataSheetField(
                              controller: _genre,
                              label: l10n.videoMetaFieldGenre,
                              hintText: l10n.videoMetaCommaSeparated,
                            ),
                            const SizedBox(height: 12),
                            VideoMetadataSheetField(
                              controller: _cast,
                              label: l10n.videoMetaFieldCast,
                              hintText: l10n.videoMetaCommaSeparated,
                            ),
                            const SizedBox(height: 12),
                            VideoMetadataSheetField(
                              controller: _overview,
                              label: l10n.videoMetaFieldSynopsis,
                              maxLines: 4,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              l10n.videoMetadataScopeNote,
                              style: TextStyle(
                                fontSize: AppTypography.bodySmall,
                                color: env.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Divider(height: 1, color: env.line09),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                      child: Row(
                        children: [
                          if (_canRestoreOriginal) ...[
                            TextButton.icon(
                              onPressed: _saving ? null : _restoreOriginal,
                              style: TextButton.styleFrom(
                                foregroundColor: env.accentInk,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 10,
                                ),
                              ),
                              icon: const Icon(Icons.restore_rounded, size: 16),
                              label: Text(
                                l10n.readerRestoreOriginalMetadata,
                                style: const TextStyle(
                                  fontSize: AppTypography.labelSmall,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: OutlinedButton(
                              onPressed:
                                  _saving
                                      ? null
                                      : () => unawaited(_handleClose()),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: env.ink,
                                side: BorderSide(color: env.line15),
                                minimumSize: const Size.fromHeight(46),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: Text(l10n.coreCancel),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: FilledButton(
                              onPressed: (_saving || !_canSave) ? null : _save,
                              style: FilledButton.styleFrom(
                                backgroundColor: env.actionFill,
                                foregroundColor: env.actionFillInk,
                                minimumSize: const Size.fromHeight(46),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: Text(_saving ? '…' : l10n.coreSave),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _formatRuntime(int runtimeSeconds) {
    final minutes = (runtimeSeconds / 60).round();
    final hours = minutes ~/ 60;
    final remainder = minutes % 60;
    return hours == 0 ? '${remainder}m' : '${hours}h ${remainder}m';
  }

  static int? _parseRuntime(String input) {
    final value = input.trim().toLowerCase();
    if (value.isEmpty) {
      return null;
    }
    final match = RegExp(
      r'^(?:(\d+)\s*h)?\s*(?:(\d+)\s*m)?$',
    ).firstMatch(value);
    if (match != null && (match.group(1) != null || match.group(2) != null)) {
      final hours = int.tryParse(match.group(1) ?? '0') ?? 0;
      final minutes = int.tryParse(match.group(2) ?? '0') ?? 0;
      final totalMinutes = hours * 60 + minutes;
      return totalMinutes > 0 ? totalMinutes * 60 : null;
    }
    final minutes = int.tryParse(value);
    return minutes == null || minutes <= 0 ? null : minutes * 60;
  }

  static List<String> _splitCommaSeparated(String value) =>
      value
          .split(',')
          .map((part) => part.trim())
          .where((part) => part.isNotEmpty)
          .toSet()
          .toList();

  static bool _isHttpUrl(String value) {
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
}
