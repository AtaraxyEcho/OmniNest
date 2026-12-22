import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart'
    show
        FilteringTextInputFormatter,
        LengthLimitingTextInputFormatter,
        TextInputFormatter;
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/widgets/app_dropdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/platform/file_pick.dart';
import 'package:omninest/app/theme/control_tokens.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/log/dev_log.dart';
import 'package:omninest/core/widgets/app_error_view.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/confirm_action_dialog.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/config/file_size_thresholds.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/application/reader_image_provider.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/pages/reader_cover_file_picker_dialog.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_book_cover.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_cover_image.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_snack_bar.dart';

part 'reader_metadata_edit_cover.dart';

/// 阅读详情内部的元数据编辑面板。
Future<void> showReaderMetadataSheet(BuildContext context, String itemId) {
  final ambience = MobileSheetAmbience.capture(context);
  return showMobileModalSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    sheetSize: MobileSheetSize.wide,
    useSafeArea: false,
    backgroundColor: Colors.transparent,
    barrierColor: context.env.modalScrim,
    builder:
        (sheetContext) => MobileSheetSemantics(
          child: ambience.wrap(ReaderMetadataEditPage(itemId: itemId)),
        ),
  );
}

class ReaderMetadataEditPage extends ConsumerStatefulWidget {
  const ReaderMetadataEditPage({required this.itemId, super.key});

  final String itemId;

  @override
  ConsumerState<ReaderMetadataEditPage> createState() =>
      _ReaderMetadataEditPageState();
}

class _ReaderMetadataEditPageState
    extends ConsumerState<ReaderMetadataEditPage> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _titleCtrl;
  late TextEditingController _authorCtrl;
  late TextEditingController _descriptionCtrl;
  late TextEditingController _publisherCtrl;
  late TextEditingController _releaseDateCtrl;
  late TextEditingController _ratingCtrl;
  late TextEditingController _genresCtrl;
  late TextEditingController _isbnCtrl;
  late TextEditingController _seriesCtrl;
  late TextEditingController _volumeCtrl;
  late TextEditingController _coverImageUrlCtrl;
  String _readerType = 'BOOK';
  String _serialStatus = 'UNKNOWN';
  bool _saving = false;
  bool _allowPop = false;

  /// 表单只在首次拿到详情时回填一次。在 `build` 里无条件回填会让用户清空
  /// 任一字段后，任何一次 `setState`（切下拉框、点保存）都把旧值顶回去。
  bool _formInitialized = false;

  static const _serialStatuses = ['UNKNOWN', 'ONGOING', 'COMPLETED'];
  static const _readerTypes = ['BOOK', 'COMIC', 'MANGA'];

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController();
    _authorCtrl = TextEditingController();
    _descriptionCtrl = TextEditingController();
    _publisherCtrl = TextEditingController();
    _releaseDateCtrl = TextEditingController();
    _ratingCtrl = TextEditingController();
    _genresCtrl = TextEditingController();
    _isbnCtrl = TextEditingController();
    _seriesCtrl = TextEditingController();
    _volumeCtrl = TextEditingController();
    _coverImageUrlCtrl = TextEditingController();
    for (final controller in _textControllers) {
      controller.addListener(_onFieldChanged);
    }
    unawaited(_seedFormFromDetail());
  }

  List<TextEditingController> get _textControllers => [
    _titleCtrl,
    _authorCtrl,
    _descriptionCtrl,
    _publisherCtrl,
    _releaseDateCtrl,
    _ratingCtrl,
    _genresCtrl,
    _isbnCtrl,
    _seriesCtrl,
    _volumeCtrl,
    _coverImageUrlCtrl,
  ];

  void _onFieldChanged() {
    if (!_formInitialized || !mounted) return;
    setState(() {});
  }

  /// 首次拿到详情后回填一次表单；正文渲染只读状态，不在 build 中写控制器。
  Future<void> _seedFormFromDetail() async {
    try {
      final detail = await ref.read(
        readerItemDetailProvider(widget.itemId).future,
      );
      if (!mounted) {
        return;
      }
      setState(() => _initForm(detail.item));
    } on Exception catch (e) {
      // 详情请求失败时 build 已经渲染 AppErrorView，这里只留痕，不重复提示。
      devLog('元数据编辑页表单回填失败: ${describeUserFacingError(e).displayMessage}');
    }
  }

  @override
  void dispose() {
    for (final controller in _textControllers) {
      controller.removeListener(_onFieldChanged);
      controller.dispose();
    }
    super.dispose();
  }

  void _initForm(ReaderItem item) {
    if (_formInitialized) {
      return;
    }
    _formInitialized = true;
    _titleCtrl.text = item.title;
    _authorCtrl.text = item.authorName ?? '';
    _descriptionCtrl.text = item.description ?? '';
    _publisherCtrl.text = item.publisher ?? '';
    _releaseDateCtrl.text =
        item.releaseDate?.toIso8601String().split('T').first ?? '';
    _ratingCtrl.text = item.rating?.toString() ?? '';
    _genresCtrl.text = item.genres?.join(', ') ?? '';
    _isbnCtrl.text = item.isbn ?? '';
    _readerType = item.readerType;
    _seriesCtrl.text = item.seriesName ?? '';
    _volumeCtrl.text = item.volumeNumber?.toString() ?? '';
    _coverImageUrlCtrl.text = item.coverImageUrl ?? '';
    if (item.serialStatus != null) {
      _serialStatus = item.serialStatus!;
    }
  }

  Map<String, dynamic> _buildUpdatePayload(ReaderItem original) {
    final fields = <String, dynamic>{};
    if (_titleCtrl.text.trim() != original.title) {
      fields['title'] = _titleCtrl.text.trim();
    }
    if (_authorCtrl.text.trim() != (original.authorName ?? '')) {
      fields['authorName'] = _authorCtrl.text.trim();
    }
    if (_descriptionCtrl.text.trim() != (original.description ?? '')) {
      fields['description'] = _descriptionCtrl.text.trim();
    }
    if (_publisherCtrl.text.trim() != (original.publisher ?? '')) {
      fields['publisher'] = _publisherCtrl.text.trim();
    }
    if (_releaseDateCtrl.text.trim() !=
        (original.releaseDate?.toIso8601String().split('T').first ?? '')) {
      if (_releaseDateCtrl.text.trim().isEmpty &&
          original.releaseDate != null) {
        fields['clearReleaseDate'] = true;
      } else if (_releaseDateCtrl.text.trim().isNotEmpty) {
        fields['releaseDate'] = _releaseDateCtrl.text.trim();
      }
    }
    final ratingText = _ratingCtrl.text.trim();
    final newRating = ratingText.isEmpty ? null : double.tryParse(ratingText);
    if (ratingText.isEmpty && original.rating != null) {
      fields['clearRating'] = true;
    } else if (newRating != original.rating) {
      fields['rating'] = newRating;
    }
    final genresList =
        _genresCtrl.text
            .split(',')
            .map((g) => g.trim())
            .where((g) => g.isNotEmpty)
            .toList();
    if (genresList.join(',') != (original.genres?.join(',') ?? '')) {
      fields['genres'] = genresList;
    }
    if (_serialStatus != (original.serialStatus ?? 'UNKNOWN')) {
      fields['serialStatus'] = _serialStatus;
    }
    final isbn = _isbnCtrl.text.trim();
    if (isbn != (original.isbn ?? '')) {
      fields['isbn'] = isbn;
    }
    if (_readerType != original.readerType) {
      fields['readerType'] = _readerType;
    }
    if (_seriesCtrl.text.trim() != (original.seriesName ?? '')) {
      fields['seriesName'] = _seriesCtrl.text.trim();
    }
    final volumeText = _volumeCtrl.text.trim();
    if (volumeText.isEmpty && original.volumeNumber != null) {
      fields['clearVolumeNumber'] = true;
    } else if (volumeText.isNotEmpty &&
        int.tryParse(volumeText) != original.volumeNumber) {
      fields['volumeNumber'] = int.parse(volumeText);
    }
    final coverImageUrl = _coverImageUrlCtrl.text.trim();
    if (coverImageUrl != (original.coverImageUrl ?? '')) {
      fields['coverImageUrl'] = coverImageUrl;
    }
    return fields;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final detailAsync = ref.read(readerItemDetailProvider(widget.itemId));
    final detail = detailAsync.asData?.value;
    if (detail == null) return;

    final payload = _buildUpdatePayload(detail.item);
    if (payload.isEmpty) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        showReaderSnackBar(context, l10n.readerNoChanges);
      }
      return;
    }

    setState(() => _saving = true);
    try {
      await ref
          .read(readerCenterControllerProvider.notifier)
          .updateItemMetadata(itemId: widget.itemId, fields: payload);
      if (!mounted) return;
      ref.invalidate(readerItemDetailProvider(widget.itemId));
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        showReaderSnackBar(context, l10n.readerMetadataSaved);
        // 移动端弹窗保存后立即关闭，避免卡在表单内（对齐 MetaSheets.tsx:30）。
        if (MobileShellScope.isHosted(context) &&
            Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      }
    } on Exception catch (e) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        showReaderSnackBar(
          context,
          l10n.readerSaveFailed(
            describeUserFacingError(e, l10n: l10n).displayMessage,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _restoreOriginal() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(readerCenterControllerProvider.notifier)
          .updateItemMetadata(
            itemId: widget.itemId,
            fields: const {'restoreOriginal': true},
          );
      if (!mounted) return;
      _formInitialized = false;
      ref.invalidate(readerItemDetailProvider(widget.itemId));
      await _seedFormFromDetail();
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      showReaderSnackBar(context, l10n.readerMetadataRestored);
    } on Exception catch (e) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        showReaderSnackBar(
          context,
          l10n.readerSaveFailed(
            describeUserFacingError(e, l10n: l10n).displayMessage,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  bool _hasUnsavedChanges(ReaderItem? original) {
    if (!_formInitialized || original == null) return false;
    return _buildUpdatePayload(original).isNotEmpty;
  }

  Future<void> _handleCloseRequest() async {
    final original =
        ref.read(readerItemDetailProvider(widget.itemId)).asData?.value.item;
    if (!_hasUnsavedChanges(original)) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    final l10n = AppLocalizations.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final confirmed = await confirmDestructiveAction(
      context,
      title: isZh ? '放弃未保存的更改？' : 'Discard unsaved changes?',
      message:
          isZh
              ? '当前编辑的元数据尚未保存，退出后将丢失。'
              : 'Your metadata edits have not been saved.',
      confirmLabel: l10n.desktopConfigDiscard,
    );
    if (!confirmed || !mounted) return;
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(readerItemDetailProvider(widget.itemId));
    final original = detailAsync.asData?.value.item;
    final body = detailAsync.when(
      data: _buildForm,
      error:
          (e, _) => AppErrorView(
            message:
                describeUserFacingError(
                  e,
                  l10n: AppLocalizations.of(context),
                ).displayMessage,
          ),
      loading: () => const AppLoading(),
    );
    return PopScope(
      canPop: _allowPop || !_hasUnsavedChanges(original),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_handleCloseRequest());
      },
      child: ClipRRect(
        borderRadius: mobileSheetBorderRadius(context),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: context.env.sheetSolid,
            borderRadius: mobileSheetBorderRadius(context),
            border: Border(top: BorderSide(color: context.env.line13)),
          ),
          child: SafeArea(
            top: false,
            bottom: !isMobileTabletModal(context),
            child: SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.90,
              child: Column(
                children: [
                  const MobileSheetDragHandle(topMargin: 10, bottomMargin: 8),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 16, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppLocalizations.of(
                                  context,
                                ).videoMetaEyebrow.toUpperCase(),
                                style: TextStyle(
                                  fontFamily: AppTypography.monoFamily,
                                  fontFamilyFallback:
                                      AppTypography.monoFamilyFallback,
                                  fontSize: AppTypography.labelNano,
                                  letterSpacing: 1.5,
                                  fontWeight: FontWeight.w700,
                                  color: context.env.groupLabelInk,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                AppLocalizations.of(
                                  context,
                                ).videoMetaEditDetails,
                                style: TextStyle(
                                  fontFamily: AppTypography.serifFamily,
                                  fontFamilyFallback:
                                      AppTypography.serifFamilyFallback,
                                  color: context.env.ink,
                                  fontSize: AppTypography.titleLarge,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          tooltip: AppLocalizations.of(context).coreClose,
                          onPressed: () => unawaited(_handleCloseRequest()),
                          style: IconButton.styleFrom(
                            backgroundColor: context.env.surfaceTint,
                            foregroundColor: context.env.ink,
                            minimumSize: const Size.square(36),
                            shape: const CircleBorder(),
                          ),
                          icon: const Icon(Icons.close_rounded, size: 18),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: context.env.line09),
                  Expanded(child: body),
                  Divider(height: 1, color: context.env.line09),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                    child: Row(
                      children: [
                        if (original?.hasManualMetadataOverride == true) ...[
                          TextButton.icon(
                            onPressed: _saving ? null : _restoreOriginal,
                            style: TextButton.styleFrom(
                              foregroundColor: context.env.accentInk,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 10,
                              ),
                            ),
                            icon: const Icon(Icons.restore_rounded, size: 16),
                            label: Text(
                              AppLocalizations.of(
                                context,
                              ).readerRestoreOriginalMetadata,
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
                                    : () => unawaited(_handleCloseRequest()),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: context.env.ink,
                              side: BorderSide(color: context.env.line15),
                              minimumSize: const Size.fromHeight(46),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: Text(
                              AppLocalizations.of(context).coreCancel,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: ValueListenableBuilder<TextEditingValue>(
                            valueListenable: _titleCtrl,
                            builder: (context, titleValue, _) {
                              final canSave =
                                  !_saving && titleValue.text.trim().isNotEmpty;
                              return FilledButton(
                                onPressed: canSave ? _save : null,
                                style: FilledButton.styleFrom(
                                  backgroundColor: context.env.actionFill,
                                  foregroundColor: context.env.actionFillInk,
                                  minimumSize: const Size.fromHeight(46),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: Text(
                                  _saving
                                      ? '…'
                                      : AppLocalizations.of(context).readerSave,
                                ),
                              );
                            },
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
    );
  }

  Widget _buildForm(ReaderItemDetail detail) {
    final l10n = AppLocalizations.of(context);
    final item = detail.item;
    return Form(
      key: _formKey,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          24,
          20,
          24,
          40 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child:
                MobileShellScope.isHosted(context)
                    ? MobileMetaForm(
                      coverAside: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildCoverSection(item),
                          const SizedBox(height: 12),
                          _buildTextField(
                            controller: _coverImageUrlCtrl,
                            label: l10n.readerLabelCoverUrl,
                            validator: _validateCoverImageUrl,
                          ),
                        ],
                      ),
                      fields: [
                        // 移动端托管抽屉按原型 `MetaSheets.tsx` `BookMetaSheet` 渲染完整核心字段（含类型与封面链接）。
                        _buildReaderTypeDropdown(),
                        const SizedBox(height: 12),
                        _buildTextField(
                          controller: _titleCtrl,
                          label: l10n.readerLabelTitle,
                          required: true,
                        ),
                        const SizedBox(height: 12),
                        _buildTextField(
                          controller: _authorCtrl,
                          label: l10n.readerLabelAuthor,
                        ),
                        const SizedBox(height: 12),
                        MobileMetaRow(
                          children: [
                            _buildTextField(
                              controller: _seriesCtrl,
                              label: l10n.readerLabelSeries,
                            ),
                            _buildTextField(
                              controller: _volumeCtrl,
                              label: l10n.readerLabelVolume,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(3),
                              ],
                              validator: _validateVolume,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _buildTextField(
                          controller: _genresCtrl,
                          label: l10n.readerLabelGenres,
                        ),
                        const SizedBox(height: 12),
                        _buildTextField(
                          controller: _descriptionCtrl,
                          label: l10n.readerLabelDescription,
                          maxLines: 4,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          l10n.videoMetadataScopeNote,
                          style: TextStyle(
                            fontSize: AppTypography.bodySmall,
                            color: context.env.inkMuted,
                          ),
                        ),
                      ],
                    )
                    : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildCoverSection(item),
                        const SizedBox(height: 32),
                        _buildReaderTypeDropdown(),
                        const SizedBox(height: 16),
                        _buildFieldPair(
                          first: _buildTextField(
                            controller: _seriesCtrl,
                            label: l10n.readerLabelSeries,
                          ),
                          second: _buildTextField(
                            controller: _volumeCtrl,
                            label: l10n.readerLabelVolume,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(3),
                            ],
                            validator: _validateVolume,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _buildTextField(
                          controller: _titleCtrl,
                          label: l10n.readerLabelTitle,
                          required: true,
                        ),
                        const SizedBox(height: 16),
                        _buildTextField(
                          controller: _authorCtrl,
                          label: l10n.readerLabelAuthor,
                        ),
                        const SizedBox(height: 16),
                        _buildTextField(
                          controller: _descriptionCtrl,
                          label: l10n.readerLabelDescription,
                          maxLines: 5,
                        ),
                        const SizedBox(height: 16),
                        _buildFieldPair(
                          first: _buildTextField(
                            controller: _publisherCtrl,
                            label: l10n.readerLabelPublisher,
                          ),
                          second: _buildTextField(
                            controller: _releaseDateCtrl,
                            label: l10n.readerLabelReleaseDate,
                            validator: _validateReleaseDate,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _buildFieldPair(
                          first: _buildTextField(
                            controller: _ratingCtrl,
                            label: l10n.readerLabelRating,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            validator: _validateRating,
                          ),
                          second: _buildSerialStatusDropdown(),
                        ),
                        const SizedBox(height: 16),
                        _buildTextField(
                          controller: _genresCtrl,
                          label: l10n.readerLabelGenres,
                        ),
                        const SizedBox(height: 16),
                        _buildTextField(controller: _isbnCtrl, label: 'ISBN'),
                        const SizedBox(height: 16),
                        _buildTextField(
                          controller: _coverImageUrlCtrl,
                          label: l10n.readerLabelCoverUrl,
                          validator: _validateCoverImageUrl,
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 6, left: 14),
                          child: Text(
                            l10n.readerLabelCoverUrlHint,
                            style: TextStyle(
                              color: context.env.inkMuted,
                              fontSize: AppTypography.bodySmall,
                            ),
                          ),
                        ),
                      ],
                    ),
          ),
        ),
      ),
    );
  }

  /// 双列表单字段组：窄屏（可用宽 <420 或大字号）改纵向堆叠，
  /// 判定阈值对齐漫画详情页先例。
  Widget _buildFieldPair({required Widget first, required Widget second}) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow =
            constraints.maxWidth < 420 ||
            MediaQuery.textScalerOf(context).scale(1) > 1.4;
        if (narrow) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [first, const SizedBox(height: 16), second],
          );
        }
        return Row(
          children: [
            Expanded(child: first),
            const SizedBox(width: 16),
            Expanded(child: second),
          ],
        );
      },
    );
  }

  /// 评分允许留空（不评分），一旦填写就必须是 0~10 的数字。
  /// 不校验时 `double.tryParse` 对 "abc" 返回 null，保存会把原有评分静默清空。
  String? _validateRating(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return null;
    }
    final parsed = double.tryParse(text);
    if (parsed == null || parsed < 0 || parsed > 10) {
      return AppLocalizations.of(context).readerInvalidRating;
    }
    return null;
  }

  /// 出版日期按后端解析口径要求 YYYY-MM-DD，非法串在提交前拦下。
  String? _validateReleaseDate(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return null;
    }
    if (!_releaseDatePattern.hasMatch(text)) {
      return AppLocalizations.of(context).readerInvalidReleaseDate;
    }
    return null;
  }

  static final RegExp _releaseDatePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    bool required = false,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String? value)? validator,
    List<TextInputFormatter>? inputFormatters,
  }) {
    final env = context.env;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 6),
          child: Text(
            label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppTypography.labelNano,
              letterSpacing: 1.3,
              fontWeight: FontWeight.w700,
              color: env.groupLabelInk,
            ),
          ),
        ),
        TextFormField(
          controller: controller,
          maxLines: maxLines,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          style: TextStyle(color: env.ink, fontSize: AppTypography.bodyMedium),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: env.surfaceTint,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: BorderSide(color: env.line10),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: BorderSide(color: env.line10),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: BorderSide(color: env.accentInk, width: 1.5),
            ),
            contentPadding: EdgeInsets.symmetric(
              horizontal: 13,
              vertical: AppControlTokens.fieldVerticalPadding,
            ),
          ),
          validator: (value) {
            if (required && (value == null || value.trim().isEmpty)) {
              return AppLocalizations.of(context).readerFieldRequired(label);
            }
            return validator?.call(value);
          },
        ),
      ],
    );
  }

  Widget _buildReaderTypeDropdown() {
    final l10n = AppLocalizations.of(context);
    return AppDropdown<String>(
      value: _readerType,
      label: l10n.readerLabelType,
      items: [
        for (final type in _readerTypes)
          AppDropdownItem(
            value: type,
            label: switch (type) {
              'COMIC' => l10n.readerTypeComic,
              'MANGA' => l10n.readerTypeManga,
              _ => l10n.readerTypeBook,
            },
          ),
      ],
      onChanged: (value) {
        if (value != null) setState(() => _readerType = value);
      },
    );
  }

  String? _validateVolume(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    final parsed = int.tryParse(text);
    if (parsed == null || parsed < 1 || parsed > 999) {
      return AppLocalizations.of(context).readerVolumeNumberInvalid;
    }
    return null;
  }

  String? _validateCoverImageUrl(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    final uri = Uri.tryParse(text);
    if (uri == null ||
        uri.host.isEmpty ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.userInfo.isNotEmpty) {
      return AppLocalizations.of(context).readerInvalidCoverUrl;
    }
    return null;
  }

  Widget _buildSerialStatusDropdown() {
    final l10n = AppLocalizations.of(context);
    return AppDropdown<String>(
      value: _serialStatus,
      label: l10n.readerLabelSerialStatus,
      items: [
        for (final s in _serialStatuses)
          AppDropdownItem(
            value: s,
            label: switch (s) {
              'ONGOING' => l10n.readerStatusOngoing,
              'COMPLETED' => l10n.readerStatusCompleted,
              _ => l10n.readerStatusUnknown,
            },
          ),
      ],
      onChanged: (v) {
        if (v != null) setState(() => _serialStatus = v);
      },
    );
  }
}
