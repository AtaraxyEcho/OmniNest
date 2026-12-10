import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/config/file_size_thresholds.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/features/video/application/movie_controller.dart';
import 'package:omninest/features/video/domain/movie_models.dart';
import 'package:omninest/features/video/presentation/widgets/movie_detail_poster_field.dart';
export 'package:omninest/features/video/presentation/widgets/series_detail_match_sheet.dart';
import 'package:omninest/features/video/presentation/widgets/movie_feedback.dart';
import 'package:omninest/platform/file_pick.dart';

/// 移动端剧集 8 字段元数据编辑底部面板。
Future<bool?> showSeriesMetadataSheet(
  BuildContext context, {
  required MovieSeries series,
  required List<MovieCastMember> cast,
}) {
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
        MobileSheetSemantics(
          child: _SeriesMetadataSheetBody(series: series, cast: cast),
        ),
      );
    },
  );
}

/// 剧集详情“更多操作”底部玻璃动作面板。
Future<void> showSeriesDetailActionsSheet(
  BuildContext context, {
  required bool canEdit,
  required bool scraped,
  required VoidCallback onEditDetails,
  required VoidCallback onMatch,
  required VoidCallback onReprobe,
  required VoidCallback onExportNfo,
  required VoidCallback onFiles,
  required VoidCallback onSubtitles,
}) {
  final ambience = MobileSheetAmbience.capture(context);
  return showMobileModalSheet<void>(
    context: context,
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    barrierColor: context.env.modalScrim,
    builder: (sheetContext) {
      final l10n = AppLocalizations.of(context);
      final env = context.env;
      return ambience.wrap(
        MobileSheetSemantics(
          child: Container(
            decoration: BoxDecoration(
              color: env.sheetSolid,
              borderRadius: mobileSheetBorderRadius(sheetContext),
              border:
                  isMobileTabletModal(sheetContext)
                      ? Border.all(color: env.line13)
                      : Border(top: BorderSide(color: env.line13)),
            ),
            child: SafeArea(
              top: false,
              bottom: !isMobileTabletModal(sheetContext),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                // 条目增多后必须可滚：原型 `.m-sheet` 限高、`m-sheet-body` 可滚，
                // 否则矮屏上靠后的条目点不到。
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const MobileSheetDragHandle(
                        topMargin: 0,
                        bottomMargin: 12,
                      ),
                      // 原型剧集详情页是单列滚动，没有「文件 / 字幕」这一行 chip；
                      // 这两个管理入口按「以原型为准」收进本面板，功能不删只改入口。
                      MobileSettingsTile(
                        icon: Icons.folder_outlined,
                        title: l10n.desktopSeriesFiles,
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          onFiles();
                        },
                      ),
                      MobileSettingsTile(
                        icon: Icons.subtitles_outlined,
                        title: l10n.desktopSeriesSubtitles,
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          onSubtitles();
                        },
                      ),
                      if (canEdit) ...[
                        MobileSettingsTile(
                          icon: Icons.edit_outlined,
                          title: l10n.desktopMoviesEditDetails,
                          onTap: () {
                            Navigator.of(sheetContext).pop();
                            onEditDetails();
                          },
                        ),
                        MobileSettingsTile(
                          icon: Icons.auto_awesome_outlined,
                          title:
                              scraped
                                  ? l10n.desktopMoviesRematchMetadata
                                  : l10n.desktopMoviesMatchMetadata,
                          onTap: () {
                            Navigator.of(sheetContext).pop();
                            onMatch();
                          },
                        ),
                        MobileSettingsTile(
                          icon: Icons.refresh_rounded,
                          title: l10n.desktopMoviesReprobe,
                          onTap: () {
                            Navigator.of(sheetContext).pop();
                            onReprobe();
                          },
                        ),
                        MobileSettingsTile(
                          icon: Icons.download_outlined,
                          title: l10n.desktopMoviesExportNfo,
                          onTap: () {
                            Navigator.of(sheetContext).pop();
                            onExportNfo();
                          },
                        ),
                      ],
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

class _SeriesMetadataSheetBody extends ConsumerStatefulWidget {
  const _SeriesMetadataSheetBody({required this.series, required this.cast});

  final MovieSeries series;
  final List<MovieCastMember> cast;

  @override
  ConsumerState<_SeriesMetadataSheetBody> createState() =>
      _SeriesMetadataSheetBodyState();
}

class _SeriesMetadataSheetBodyState
    extends ConsumerState<_SeriesMetadataSheetBody> {
  static const List<String> _posterExtensions = <String>[
    'jpg',
    'jpeg',
    'png',
    'webp',
    'gif',
  ];

  late final TextEditingController _title;
  late final TextEditingController _genre;
  late final TextEditingController _year;
  late final TextEditingController _runtime;
  late final TextEditingController _rating;
  late final TextEditingController _cast;
  late final TextEditingController _posterUrl;
  late final String _initialPosterUrl;
  late final TextEditingController _overview;

  PickedVideoPoster? _pickedPoster;
  bool _clearPoster = false;
  bool _pickingPoster = false;
  bool _saving = false;
  String? _posterError;

  bool get _canRestoreOriginal =>
      widget.series.metadata['manualMetadataOriginal'] is Map;

  @override
  void initState() {
    super.initState();
    final s = widget.series;
    _title = TextEditingController(text: s.title);
    _genre = TextEditingController(text: s.genres.join(', '));
    _year = TextEditingController(text: s.firstAirDate?.year.toString() ?? '');
    _runtime = TextEditingController(
      text: (s.metadata['manualRuntime'] ?? '').toString(),
    );
    _rating = TextEditingController(text: s.rating?.toStringAsFixed(1) ?? '');
    _cast = TextEditingController(
      text: widget.cast.map((member) => member.name).join(', '),
    );
    _posterUrl = TextEditingController(text: _initialExternalPosterUrl(s));
    _initialPosterUrl = _posterUrl.text;
    _overview = TextEditingController(text: s.overview ?? '');
  }

  @override
  void dispose() {
    _title.dispose();
    _genre.dispose();
    _year.dispose();
    _runtime.dispose();
    _rating.dispose();
    _cast.dispose();
    _posterUrl.dispose();
    _overview.dispose();
    super.dispose();
  }

  static String _initialExternalPosterUrl(MovieSeries series) {
    final manual = series.metadata['manualPosterUrl']?.toString().trim();
    if (manual != null && manual.isNotEmpty) {
      return manual;
    }
    final fallback = series.posterUrl?.trim();
    if (series.posterFileId == null &&
        fallback != null &&
        _isHttpUrl(fallback)) {
      return fallback;
    }
    return '';
  }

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

  List<String> _split(String value) => value
      .split(',')
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty)
      .toList(growable: false);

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
    if (!_canSave || _saving) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final posterUrl = _posterUrl.text.trim();
    if (_pickedPoster == null &&
        !_clearPoster &&
        posterUrl.isNotEmpty &&
        !_isHttpUrl(posterUrl)) {
      setState(() => _posterError = l10n.videoMetaPosterUrlInvalid);
      return;
    }
    final yearText = _year.text.trim();
    final year = yearText.isEmpty ? null : int.tryParse(yearText);
    final ratingText = _rating.text.trim();
    final rating = ratingText.isEmpty ? null : double.tryParse(ratingText);

    setState(() {
      _posterError = null;
      _saving = true;
    });
    try {
      final posterUrlChanged = posterUrl != _initialPosterUrl.trim();
      await ref
          .read(movieCenterControllerProvider.notifier)
          .updateSeriesMetadata(
            seriesId: widget.series.id,
            title: _title.text.trim(),
            overview: _overview.text.trim(),
            seriesType: widget.series.seriesType,
            firstAirDate:
                year == null ? null : DateTime(year, DateTime.january, 1),
            rating: rating,
            genres: _split(_genre.text),
            cast: _split(_cast.text),
            runtime: _runtime.text.trim(),
            posterUrl:
                !_clearPoster && _pickedPoster == null && posterUrlChanged
                    ? posterUrl
                    : null,
            posterBytes: _pickedPoster?.bytes,
            posterFileName: _pickedPoster?.fileName,
            clearPoster: _clearPoster && _pickedPoster == null,
          );
      if (!mounted) {
        return;
      }
      ref.invalidate(movieSeriesDetailProvider(widget.series.id));
      showMovieFeedback(context, l10n.videoMetadataSaved);
      Navigator.of(context).pop(true);
    } on Object catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          failureToast(l10n, l10n.videoDetailSave, error),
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
          .read(movieCenterControllerProvider.notifier)
          .updateSeriesMetadata(
            seriesId: widget.series.id,
            title:
                _title.text.trim().isEmpty
                    ? widget.series.title
                    : _title.text.trim(),
            restoreOriginal: true,
          );
      if (!mounted) {
        return;
      }
      ref.invalidate(movieSeriesDetailProvider(widget.series.id));
      showMovieFeedback(context, l10n.readerMetadataRestored);
      Navigator.of(context).pop(true);
    } on Object catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          failureToast(l10n, l10n.videoDetailSave, error),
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

    return PopScope(
      canPop: !_saving,
      child: Padding(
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
                ),
                child: SafeArea(
                  top: false,
                  bottom: !isMobileTabletModal(context),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const MobileSheetDragHandle(
                        topMargin: 10,
                        bottomMargin: 8,
                      ),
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
                                      : () async {
                                        final dirty =
                                            _pickedPoster != null ||
                                            _clearPoster ||
                                            _title.text.trim() !=
                                                widget.series.title ||
                                            _posterUrl.text.trim() !=
                                                _initialPosterUrl;
                                        if (dirty) {
                                          final isZh =
                                              Localizations.localeOf(
                                                context,
                                              ).languageCode ==
                                              'zh';
                                          final discard =
                                              await showMobileConfirmSheet(
                                                context,
                                                title:
                                                    isZh
                                                        ? '放弃未保存的修改？'
                                                        : 'Discard unsaved changes?',
                                                message:
                                                    isZh
                                                        ? '当前编辑的元数据尚未保存，离开后修改将会丢失。'
                                                        : 'Your metadata edits have not been saved yet.',
                                                confirmLabel:
                                                    isZh ? '放弃' : 'Discard',
                                                destructive: true,
                                              );
                                          if (!discard || !context.mounted) {
                                            return;
                                          }
                                        }
                                        Navigator.of(context).pop(false);
                                      },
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
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              VideoPosterPickerSection(
                                previewUrl: widget.series.posterImageUrl,
                                cacheKey:
                                    'movie-series-poster:${widget.series.id}',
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
                              const SizedBox(height: 16),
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
                                      hintText: '48m',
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
                                icon: const Icon(
                                  Icons.restore_rounded,
                                  size: 16,
                                ),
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
                                        : () =>
                                            Navigator.of(context).pop(false),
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
                                onPressed:
                                    (_saving || !_canSave) ? null : _save,
                                style: FilledButton.styleFrom(
                                  backgroundColor: env.actionFill,
                                  foregroundColor: env.actionFillInk,
                                  minimumSize: const Size.fromHeight(46),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: Text(
                                  _saving ? '…' : l10n.videoDetailSave,
                                ),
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
      ),
    );
  }
}
