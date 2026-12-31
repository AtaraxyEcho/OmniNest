import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/workstation_dialog.dart';
import 'package:omninest/features/video/application/movie_controller.dart';
import 'package:omninest/features/video/application/movie_metadata_commands.dart';
import 'package:omninest/features/video/domain/movie_library_models.dart';
import 'package:omninest/features/video/presentation/widgets/movie_feedback.dart';
import 'package:omninest/features/video/presentation/widgets/movie_poster_image.dart';

/// 从右侧滑出的元数据编辑抽屉（Living Glass 环境色系与圆角控件）。
///
/// 保存走元数据 API 并保留 poster/backdrop/状态等未编辑字段；
/// 保存成功后失效详情缓存并静默刷新中心数据。
Future<void> showMovieMetadataEditor(
  BuildContext context,
  MovieVideoItem item,
) async {
  final l10n = AppLocalizations.of(context);
  final env = context.env;
  await showWorkstationGeneralDialog<void>(
    context: context,
    barrierLabel: l10n.videoDetailEdit,
    barrierColor: env.modalScrim,
    transitionDuration: MotionToken.resolve(context, MotionToken.pageSwitch),
    pageBuilder:
        (dialogContext, animation, secondaryAnimation) => Align(
          alignment: Alignment.centerRight,
          child: MovieMetadataEditPanel(item: item),
        ),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: MotionToken.curve,
      );
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(1, 0),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      );
    },
  );
}

/// 右侧元数据编辑面板：影片字段与参考稿一致，剧集保留独立可写字段。
class MovieMetadataEditPanel extends ConsumerStatefulWidget {
  const MovieMetadataEditPanel({required this.item, super.key});

  final MovieVideoItem item;

  @override
  ConsumerState<MovieMetadataEditPanel> createState() =>
      _MovieMetadataEditPanelState();
}

class _MovieMetadataEditPanelState
    extends ConsumerState<MovieMetadataEditPanel> {
  static const BorderRadius _fieldRadius = BorderRadius.all(
    Radius.circular(12),
  );
  static const BorderRadius _buttonRadius = BorderRadius.all(
    Radius.circular(12),
  );

  late final TextEditingController _titleController;
  late final TextEditingController _originalTitleController;
  late final TextEditingController _yearController;
  late final TextEditingController _runtimeController;
  late final TextEditingController _overviewController;
  late final TextEditingController _genreController;
  late final TextEditingController _ratingController;
  late final TextEditingController _castController;
  late final TextEditingController _posterUrlController;
  bool _saving = false;

  bool _hydrated = false;
  bool _userEdited = false;

  bool get _isMovie => widget.item.movieId != null;
  bool get _canRestoreOriginal =>
      widget.item.metadata['manualMetadataOriginal'] is Map;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _titleController = TextEditingController(text: item.title);
    _originalTitleController = TextEditingController(
      text: item.originalTitle ?? '',
    );
    _yearController = TextEditingController(
      text: item.releaseDate?.year.toString() ?? '',
    );
    _runtimeController = TextEditingController(
      text:
          item.runtimeSeconds != null && item.runtimeSeconds! > 0
              ? _formatRuntime(item.runtimeSeconds!)
              : '',
    );
    _overviewController = TextEditingController(text: item.overview ?? '');
    _genreController = TextEditingController(text: item.genres.join(', '));
    _ratingController = TextEditingController(
      text: item.rating?.toStringAsFixed(1) ?? '',
    );
    _castController = TextEditingController(
      text: item.castMembers.map((member) => member.name).join(', '),
    );
    _posterUrlController = TextEditingController(
      text: item.metadata['manualPosterUrl']?.toString() ?? '',
    );
    // 列表 DTO 不含简介等字段：打开后拉取完整详情回填（用户已输入则不覆盖）。
    _hydrateFromDetail();
  }

  Future<void> _hydrateFromDetail() async {
    try {
      final detail = await ref.read(movieDetailProvider(widget.item.id).future);
      if (!mounted || _userEdited || _hydrated) {
        return;
      }
      setState(() {
        _hydrated = true;
        if (_titleController.text.isEmpty) {
          _titleController.text = detail.title;
        }
        if (_originalTitleController.text.isEmpty &&
            detail.originalTitle != null) {
          _originalTitleController.text = detail.originalTitle!;
        }
        if (_yearController.text.isEmpty && detail.releaseDate != null) {
          _yearController.text = detail.releaseDate!.year.toString();
        }
        if (_runtimeController.text.isEmpty &&
            detail.runtimeSeconds != null &&
            detail.runtimeSeconds! > 0) {
          _runtimeController.text = _formatRuntime(detail.runtimeSeconds!);
        }
        if (_overviewController.text.isEmpty && detail.overview != null) {
          _overviewController.text = detail.overview!;
        }
        if (_genreController.text.isEmpty && detail.genres.isNotEmpty) {
          _genreController.text = detail.genres.join(', ');
        }
        if (_ratingController.text.isEmpty && detail.rating != null) {
          _ratingController.text = detail.rating!.toStringAsFixed(1);
        }
        if (_castController.text.isEmpty && detail.castMembers.isNotEmpty) {
          _castController.text = detail.castMembers
              .map((member) => member.name)
              .join(', ');
        }
        if (_posterUrlController.text.isEmpty) {
          _posterUrlController.text =
              detail.metadata['manualPosterUrl']?.toString() ?? '';
        }
      });
    } on Exception {
      // 回填失败保持列表级数据，用户仍可手动编辑。
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _originalTitleController.dispose();
    _yearController.dispose();
    _runtimeController.dispose();
    _overviewController.dispose();
    _genreController.dispose();
    _ratingController.dispose();
    _castController.dispose();
    _posterUrlController.dispose();
    super.dispose();
  }

  void _markEdited() {
    if (!_userEdited) {
      _userEdited = true;
    }
    setState(() {});
  }

  Future<void> _save() async {
    final item = widget.item;
    final title = _titleController.text.trim();
    final yearText = _yearController.text.trim();
    final year = yearText.isEmpty ? null : int.tryParse(yearText);
    final ratingText = _ratingController.text.trim();
    final rating = ratingText.isEmpty ? null : double.tryParse(ratingText);
    final runtimeSeconds = _parseRuntime(_runtimeController.text);
    final yearValid =
        yearText.isEmpty || (yearText.length == 4 && year != null);
    final ratingValid =
        ratingText.isEmpty ||
        (rating != null && rating.isFinite && rating >= 0 && rating <= 10);
    if (title.isEmpty ||
        _saving ||
        (_isMovie &&
            (!yearValid ||
                !ratingValid ||
                (_runtimeController.text.trim().isNotEmpty &&
                    runtimeSeconds == null)))) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() => _saving = true);
    try {
      final preservedReleaseDate =
          year == null
              ? null
              : (item.releaseDate?.year == year
                  ? item.releaseDate
                  : DateTime(year));
      final posterUrlText = _posterUrlController.text.trim();
      final hadManualPoster =
          (item.metadata['manualPosterUrl']?.toString() ?? '')
              .trim()
              .isNotEmpty;
      final shouldClearPoster =
          _isMovie && posterUrlText.isEmpty && hadManualPoster;
      await ref
          .read(movieMetadataCommandsProvider)
          .updateMetadata(
            videoItemId: item.id,
            title: title,
            originalTitle:
                _originalTitleController.text.trim().isEmpty
                    ? item.originalTitle
                    : _originalTitleController.text.trim(),
            releaseDate: preservedReleaseDate,
            overview: _overviewController.text.trim(),
            posterFileId: shouldClearPoster ? null : item.posterFileId,
            backdropFileId: item.backdropFileId,
            runtimeSeconds:
                _isMovie && _runtimeController.text.trim().isEmpty
                    ? null
                    : runtimeSeconds ?? item.runtimeSeconds,
            clearRuntime: _isMovie && _runtimeController.text.trim().isEmpty,
            clearPoster: shouldClearPoster,
            genres:
                _isMovie ? _splitCommaSeparated(_genreController.text) : null,
            rating: _isMovie ? rating : null,
            cast: _isMovie ? _splitCommaSeparated(_castController.text) : null,
            posterUrl:
                _isMovie && !shouldClearPoster && posterUrlText.isNotEmpty
                    ? posterUrlText
                    : null,
            metadataStatus: item.metadataStatus,
          );
      if (!mounted) {
        return;
      }
      ref.invalidate(movieDetailProvider(item.id));
      unawaited(
        ref.read(movieCenterControllerProvider.notifier).refreshForRealtime(),
      );
      showMovieFeedback(context, l10n.videoMetadataSaved);
      Navigator.of(context).pop();
    } on Exception catch (error) {
      if (!mounted) {
        return;
      }
      showMovieFeedback(
        context,
        failureToast(l10n, l10n.videoDetailSave, error),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _restoreOriginal() async {
    if (_saving) {
      return;
    }
    final item = widget.item;
    final l10n = AppLocalizations.of(context);
    setState(() => _saving = true);
    try {
      await ref
          .read(movieMetadataCommandsProvider)
          .updateMetadata(
            videoItemId: item.id,
            title:
                _titleController.text.trim().isEmpty
                    ? item.title
                    : _titleController.text.trim(),
            restoreOriginal: true,
          );
      if (!mounted) {
        return;
      }
      ref.invalidate(movieDetailProvider(item.id));
      unawaited(
        ref.read(movieCenterControllerProvider.notifier).refreshForRealtime(),
      );
      showMovieFeedback(context, l10n.readerMetadataRestored);
      Navigator.of(context).pop();
    } on Exception catch (error) {
      if (!mounted) {
        return;
      }
      showMovieFeedback(
        context,
        failureToast(l10n, l10n.readerRestoreOriginalMetadata, error),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  static String _formatRuntime(int runtimeSeconds) {
    final minutes = (runtimeSeconds / 60).round();
    final hours = minutes ~/ 60;
    final remainder = minutes % 60;
    if (hours == 0) {
      return '${remainder}m';
    }
    return '${hours}h ${remainder}m';
  }

  static int? _parseRuntime(String input) {
    final value = input.trim().toLowerCase();
    if (value.isEmpty) {
      return null;
    }
    final pattern = RegExp(r'^(?:(\d+)\s*h)?\s*(?:(\d+)\s*m)?$');
    final match = pattern.firstMatch(value);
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

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final panelWidth =
        MediaQuery.sizeOf(context).width.clamp(0, 520).toDouble();
    final yearText = _yearController.text.trim();
    final parsedYear = yearText.isEmpty ? null : int.tryParse(yearText);
    final ratingText = _ratingController.text.trim();
    final parsedRating =
        ratingText.isEmpty ? null : double.tryParse(ratingText);
    final runtimeValid =
        _runtimeController.text.trim().isEmpty ||
        _parseRuntime(_runtimeController.text) != null;
    final yearValid =
        yearText.isEmpty || (yearText.length == 4 && parsedYear != null);
    final ratingValid =
        ratingText.isEmpty ||
        (parsedRating != null &&
            parsedRating.isFinite &&
            parsedRating >= 0 &&
            parsedRating <= 10);
    final canSave =
        _titleController.text.trim().isNotEmpty &&
        (!_isMovie || (yearValid && ratingValid && runtimeValid));
    return SizedBox(
      width: panelWidth,
      height: double.infinity,
      child: MobileModalGlassShell(
        borderRadius: const BorderRadius.horizontal(left: Radius.circular(24)),
        child: SafeArea(
          left: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 12, 12),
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
                              fontSize: AppTypography.labelSmall,
                              fontWeight: FontWeight.w700,
                              color: env.groupLabelInk,
                              letterSpacing: 1.5,
                            ),
                          ),
                          const SizedBox(height: 3),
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
                    IconButton(
                      tooltip: l10n.videoClose,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: env.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, thickness: 1, color: env.line09),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_isMovie) ...[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: SizedBox(
                                width: 92,
                                height: 132,
                                child: MoviePosterImage(
                                  imageUrl:
                                      _posterUrlController.text
                                              .trim()
                                              .isNotEmpty
                                          ? _posterUrlController.text.trim()
                                          : widget.item.posterImageUrl,
                                  cacheKey: 'movie-poster:${widget.item.id}',
                                  cacheWidth: MoviePosterImage.decodeWidth(
                                    context,
                                    92,
                                    cap: 276,
                                  ),
                                  fallback: ColoredBox(
                                    color: env.surfaceRaised,
                                    child: Icon(
                                      Icons.movie_outlined,
                                      color: env.inkMuted,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _fieldLabel(env, l10n.videoMetaFieldTitle),
                                  const SizedBox(height: 4),
                                  _drawerTextField(
                                    env,
                                    controller: _titleController,
                                    onChanged: (_) => _markEdited(),
                                  ),
                                  const SizedBox(height: 12),
                                  _fieldLabel(env, l10n.videoMetaFieldGenre),
                                  const SizedBox(height: 4),
                                  _drawerTextField(
                                    env,
                                    controller: _genreController,
                                    onChanged: (_) => _markEdited(),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _labeledField(
                                env,
                                l10n.videoMetaFieldYear,
                                _yearController,
                                onChanged: (_) => _markEdited(),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _labeledField(
                                env,
                                l10n.videoMetaFieldRuntime,
                                _runtimeController,
                                onChanged: (_) => _markEdited(),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _labeledField(
                                env,
                                l10n.videoMetaFieldRating,
                                _ratingController,
                                onChanged: (_) => _markEdited(),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _labeledField(
                          env,
                          l10n.videoMetaFieldCast,
                          _castController,
                          onChanged: (_) => _markEdited(),
                        ),
                        const SizedBox(height: 14),
                        _labeledField(
                          env,
                          l10n.videoMetaFieldPosterUrl,
                          _posterUrlController,
                          onChanged: (_) => _markEdited(),
                        ),
                      ] else ...[
                        _fieldLabel(env, l10n.videoSourceName),
                        const SizedBox(height: 4),
                        _drawerTextField(
                          env,
                          controller: _titleController,
                          onChanged: (_) => _markEdited(),
                        ),
                        const SizedBox(height: 14),
                        _fieldLabel(env, l10n.videoMetaFieldOriginalTitle),
                        const SizedBox(height: 4),
                        _drawerTextField(
                          env,
                          controller: _originalTitleController,
                          onChanged: (_) => _markEdited(),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _labeledField(
                                env,
                                l10n.videoMetaFieldYear,
                                _yearController,
                                onChanged: (_) => _markEdited(),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _labeledField(
                                env,
                                l10n.videoMetaFieldRuntimeMinutes,
                                _runtimeController,
                                onChanged: (_) => _markEdited(),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 14),
                      _fieldLabel(env, l10n.videoMetaFieldOverview),
                      const SizedBox(height: 4),
                      TextField(
                        controller: _overviewController,
                        maxLines: 5,
                        cursorColor: env.accentInk,
                        onChanged: (_) => _markEdited(),
                        style: TextStyle(
                          fontSize: AppTypography.bodyLarge,
                          color: env.ink,
                          height: 1.6,
                        ),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: env.surfaceRaised,
                          enabledBorder: OutlineInputBorder(
                            borderRadius: _fieldRadius,
                            borderSide: BorderSide(color: env.line12),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: _fieldRadius,
                            borderSide: BorderSide(color: env.accentInk),
                          ),
                          contentPadding: const EdgeInsets.all(12),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Divider(height: 1, thickness: 1, color: env.line09),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                child: Row(
                  children: [
                    if (_canRestoreOriginal)
                      TextButton.icon(
                        onPressed:
                            _saving
                                ? null
                                : () => unawaited(_restoreOriginal()),
                        icon: const Icon(Icons.undo_rounded, size: 16),
                        label: Text(l10n.readerRestoreOriginalMetadata),
                        style: TextButton.styleFrom(
                          foregroundColor: env.accentInk,
                        ),
                      ),
                    const Spacer(),
                    OutlinedButton(
                      onPressed:
                          _saving ? null : () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: env.ink,
                        side: BorderSide(color: env.line15),
                        shape: const RoundedRectangleBorder(
                          borderRadius: _buttonRadius,
                        ),
                      ),
                      child: Text(l10n.videoCancel),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed:
                          _saving || !canSave ? null : () => unawaited(_save()),
                      style: FilledButton.styleFrom(
                        backgroundColor: env.actionFill,
                        foregroundColor: env.actionFillInk,
                        shape: const RoundedRectangleBorder(
                          borderRadius: _buttonRadius,
                        ),
                      ),
                      child: Text(_saving ? '…' : l10n.videoDetailSave),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _labeledField(
    MobileEnvPalette env,
    String label,
    TextEditingController controller, {
    ValueChanged<String>? onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel(env, label),
        const SizedBox(height: 4),
        _drawerTextField(env, controller: controller, onChanged: onChanged),
      ],
    );
  }

  Widget _fieldLabel(MobileEnvPalette env, String label) {
    return Text(
      label.toUpperCase(),
      style: TextStyle(
        fontFamily: AppTypography.monoFamily,
        fontFamilyFallback: AppTypography.monoFamilyFallback,
        fontSize: AppTypography.labelNano,
        fontWeight: FontWeight.w700,
        color: env.groupLabelInk,
        letterSpacing: 1,
      ),
    );
  }

  Widget _drawerTextField(
    MobileEnvPalette env, {
    required TextEditingController controller,
    ValueChanged<String>? onChanged,
  }) {
    return TextField(
      controller: controller,
      cursorColor: env.accentInk,
      onChanged: onChanged,
      style: TextStyle(fontSize: AppTypography.bodyLarge, color: env.ink),
      decoration: InputDecoration(
        filled: true,
        fillColor: env.surfaceRaised,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: _fieldRadius,
          borderSide: BorderSide(color: env.line12),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: _fieldRadius,
          borderSide: BorderSide(color: env.accentInk),
        ),
      ),
    );
  }
}
