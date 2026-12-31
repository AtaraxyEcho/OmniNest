import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/widgets/metadata_match_modal.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';

/// 打开单本图书多源在线刮削匹配工作台；应用成功返回 `true`。
///
/// 通过 [showMetadataMatchModal] 统一接入三端原生承载形态：
/// 桌面端走全窗口玻璃弹窗，平板端走居中玻璃大窗，手机端走贴底两步玻璃抽屉。
Future<bool?> showReaderMetadataScrapeDialog(
  BuildContext context,
  ReaderItem item,
) {
  return showMetadataMatchModal<bool>(
    context: context,
    builder: (dialogContext) => ReaderMetadataScrapeDialog(item: item),
  );
}

/// 刮削字段勾选集合，用于控制哪些候选字段覆盖或补全到本地条目。
class ReaderScrapeFieldSelection {
  const ReaderScrapeFieldSelection({
    this.title = false,
    this.author = false,
    this.description = false,
    this.publisher = false,
    this.language = false,
    this.releaseDate = false,
    this.rating = false,
    this.genres = false,
    this.isbn = false,
    this.series = false,
    this.cover = false,
  });

  /// 按“缺什么补什么”的默认安全策略生成初始勾选：
  /// 已有本地书名/封面默认不勾选，避免误覆盖用户满意的本地数据；
  /// 本地语言为 `und` / `unknown` 视为缺失并允许补全。
  factory ReaderScrapeFieldSelection.defaultsFor(
    ReaderItem item,
    ReaderScrapeCandidate candidate,
  ) {
    bool isBlank(String? value) => value == null || value.trim().isEmpty;
    final localLang = (item.language ?? '').trim().toLowerCase();
    final langMissing =
        localLang.isEmpty || localLang == 'und' || localLang == 'unknown';
    return ReaderScrapeFieldSelection(
      title: false,
      author: !isBlank(candidate.authorName) && isBlank(item.authorName),
      description: !isBlank(candidate.description) && isBlank(item.description),
      publisher: !isBlank(candidate.publisher) && isBlank(item.publisher),
      language: !isBlank(candidate.language) && langMissing,
      releaseDate: !isBlank(candidate.releaseDate) && item.releaseDate == null,
      rating: candidate.rating != null && item.rating == null,
      genres:
          candidate.genres.isNotEmpty &&
          (item.genres == null || item.genres!.isEmpty),
      isbn: !isBlank(candidate.isbn) && isBlank(item.isbn),
      series:
          (!isBlank(candidate.seriesName) || candidate.volumeNumber != null) &&
          isBlank(item.seriesName),
      cover: !isBlank(candidate.coverUrl) && !item.hasCover,
    );
  }

  /// 全选候选提供的所有非空字段。
  factory ReaderScrapeFieldSelection.allAvailable(
    ReaderScrapeCandidate candidate,
  ) {
    bool hasText(String? value) => value != null && value.trim().isNotEmpty;
    return ReaderScrapeFieldSelection(
      title: hasText(candidate.title),
      author: hasText(candidate.authorName),
      description: hasText(candidate.description),
      publisher: hasText(candidate.publisher),
      language: hasText(candidate.language),
      releaseDate: hasText(candidate.releaseDate),
      rating: candidate.rating != null,
      genres: candidate.genres.isNotEmpty,
      isbn: hasText(candidate.isbn),
      series: hasText(candidate.seriesName) || candidate.volumeNumber != null,
      cover: hasText(candidate.coverUrl),
    );
  }

  final bool title;
  final bool author;
  final bool description;
  final bool publisher;
  final bool language;
  final bool releaseDate;
  final bool rating;
  final bool genres;
  final bool isbn;
  final bool series;
  final bool cover;

  bool get hasAnySelected => selectedCount > 0;

  int get selectedCount =>
      (title ? 1 : 0) +
      (author ? 1 : 0) +
      (description ? 1 : 0) +
      (publisher ? 1 : 0) +
      (language ? 1 : 0) +
      (releaseDate ? 1 : 0) +
      (rating ? 1 : 0) +
      (genres ? 1 : 0) +
      (isbn ? 1 : 0) +
      (series ? 1 : 0) +
      (cover ? 1 : 0);

  ReaderScrapeFieldSelection copyWith({
    bool? title,
    bool? author,
    bool? description,
    bool? publisher,
    bool? language,
    bool? releaseDate,
    bool? rating,
    bool? genres,
    bool? isbn,
    bool? series,
    bool? cover,
  }) {
    return ReaderScrapeFieldSelection(
      title: title ?? this.title,
      author: author ?? this.author,
      description: description ?? this.description,
      publisher: publisher ?? this.publisher,
      language: language ?? this.language,
      releaseDate: releaseDate ?? this.releaseDate,
      rating: rating ?? this.rating,
      genres: genres ?? this.genres,
      isbn: isbn ?? this.isbn,
      series: series ?? this.series,
      cover: cover ?? this.cover,
    );
  }
}

/// 图书/漫画多源在线书目匹配工作台：
/// - 桌面宽窗 & 平板横屏：左侧专属黄金宽检索轨（复合搜索槽 + 可折叠 ISBN 胶囊 + 候选流）
///   + 右侧贯通式书目编辑头与本地→候选 Diff 字段勾选；
/// - 手机 & 平板竖屏：两步推入流，进入字段页自动收起搜索栏释放完整视野。
class ReaderMetadataScrapeDialog extends ConsumerStatefulWidget {
  const ReaderMetadataScrapeDialog({required this.item, super.key});

  final ReaderItem item;

  @override
  ConsumerState<ReaderMetadataScrapeDialog> createState() =>
      _ReaderMetadataScrapeDialogState();
}

class _ReaderMetadataScrapeDialogState
    extends ConsumerState<ReaderMetadataScrapeDialog> {
  static const String _allProviderKey = 'ALL';
  static const List<String> _providerFilters = <String>[
    _allProviderKey,
    'BANGUMI',
    'GOOGLE_BOOKS',
    'OPEN_LIBRARY',
    'CUSTOM',
  ];

  late final TextEditingController _queryController;
  late final TextEditingController _isbnController;

  String _providerFilter = _allProviderKey;
  int _compactStep = 0;
  bool _searching = false;
  bool _applying = false;
  bool _configRequired = false;
  String? _errorMessage;
  int _searchGeneration = 0;

  List<ReaderScrapeCandidate> _candidates = const <ReaderScrapeCandidate>[];
  ReaderScrapeCandidate? _selectedCandidate;
  ReaderScrapeFieldSelection _selection = const ReaderScrapeFieldSelection();

  @override
  void initState() {
    super.initState();
    _queryController = TextEditingController(text: widget.item.title);
    _isbnController = TextEditingController(text: widget.item.isbn ?? '');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_runSearch());
      }
    });
  }

  @override
  void dispose() {
    _queryController.dispose();
    _isbnController.dispose();
    super.dispose();
  }

  int get _selectedIndex {
    final selected = _selectedCandidate;
    if (selected == null) return -1;
    return _candidates.indexWhere(
      (c) =>
          c.provider == selected.provider &&
          c.externalId == selected.externalId &&
          c.title == selected.title,
    );
  }

  Future<void> _runSearch() async {
    final generation = ++_searchGeneration;
    setState(() {
      _searching = true;
      _errorMessage = null;
      _configRequired = false;
      _compactStep = 0;
    });
    try {
      final results = await ref
          .read(readerCenterControllerProvider.notifier)
          .searchScrapeCandidates(
            widget.item.id,
            query: _queryController.text.trim(),
            isbn: _isbnController.text.trim(),
            provider:
                _providerFilter == _allProviderKey ? null : _providerFilter,
          );
      if (!mounted || generation != _searchGeneration) return;
      final first = results.isNotEmpty ? results.first : null;
      setState(() {
        _candidates = results;
        _selectedCandidate = first;
        _selection =
            first == null
                ? const ReaderScrapeFieldSelection()
                : ReaderScrapeFieldSelection.defaultsFor(widget.item, first);
        _searching = false;
      });
    } on Object catch (error) {
      if (!mounted || generation != _searchGeneration) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _candidates = const <ReaderScrapeCandidate>[];
        _selectedCandidate = null;
        _selection = const ReaderScrapeFieldSelection();
        _configRequired = isMediaProviderNotConfiguredError(error);
        _errorMessage = describeMetadataMatchError(error, l10n);
        _searching = false;
      });
    }
  }

  void _selectCandidate(
    ReaderScrapeCandidate candidate, {
    required bool switchToInspector,
  }) {
    setState(() {
      _selectedCandidate = candidate;
      _selection = ReaderScrapeFieldSelection.defaultsFor(
        widget.item,
        candidate,
      );
      if (switchToInspector) {
        _compactStep = 1;
      }
    });
  }

  Future<void> _applySelected() async {
    final candidate = _selectedCandidate;
    if (candidate == null || !_selection.hasAnySelected || _applying) {
      return;
    }
    setState(() {
      _applying = true;
      _errorMessage = null;
    });
    try {
      await ref
          .read(readerCenterControllerProvider.notifier)
          .applyScrapeCandidate(
            itemId: widget.item.id,
            candidate: candidate,
            applyTitle: _selection.title,
            applyAuthor: _selection.author,
            applyDescription: _selection.description,
            applyPublisher: _selection.publisher,
            applyLanguage: _selection.language,
            applyReleaseDate: _selection.releaseDate,
            applyRating: _selection.rating,
            applyGenres: _selection.genres,
            applyIsbn: _selection.isbn,
            applySeries: _selection.series,
            applyCover: _selection.cover,
          );
      if (!mounted) return;
      closeMetadataMatchModal(context, true);
    } on Object catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _errorMessage =
            describeUserFacingError(error, l10n: l10n).displayMessage;
        _applying = false;
      });
    }
  }

  String _providerLabel(AppLocalizations l10n, String provider) {
    return switch (provider.toUpperCase()) {
      _allProviderKey || '' => l10n.readerMatchMetadataAllProviders,
      'BANGUMI' => 'Bangumi',
      'GOOGLE_BOOKS' => 'Google Books',
      'OPEN_LIBRARY' => 'Open Library',
      'CUSTOM' => l10n.readerMatchMetadataProviderCustom,
      _ => provider,
    };
  }

  /// 按“核心身份（封面 / 书名 / 作者）→ 内容描述 → 出版元数据”顺序组装字段勾选行，
  /// 并为所有「覆盖」字段提供本地原值对比文案。
  List<_ReaderFieldOption> _buildFieldOptions(
    AppLocalizations l10n,
    ReaderScrapeCandidate candidate,
  ) {
    final item = widget.item;
    bool isBlank(String? value) => value == null || value.trim().isEmpty;
    final localLang = (item.language ?? '').trim().toLowerCase();
    final langMissing =
        localLang.isEmpty || localLang == 'und' || localLang == 'unknown';
    final localSeriesText = [
      if (!isBlank(item.seriesName)) item.seriesName!,
      if (item.volumeNumber != null) '#${item.volumeNumber}',
    ].join(' ');

    return <_ReaderFieldOption>[
      if (candidate.coverUrl != null)
        _ReaderFieldOption(
          label: l10n.readerMatchMetadataCover,
          selected: _selection.cover,
          isFill: !item.hasCover,
          coverUrl: candidate.coverUrl!,
          previewText: _shortUrlHost(candidate.coverUrl!),
          onChanged:
              (next) =>
                  setState(() => _selection = _selection.copyWith(cover: next)),
        ),
      if (candidate.title.trim().isNotEmpty)
        _ReaderFieldOption(
          label: _cleanFieldLabel(l10n.readerLabelTitle),
          selected: _selection.title,
          isFill: isBlank(item.title),
          localPreview:
              isBlank(item.title)
                  ? null
                  : l10n.metadataMatchLocalCurrent(item.title),
          previewText: candidate.title,
          onChanged:
              (next) =>
                  setState(() => _selection = _selection.copyWith(title: next)),
        ),
      if (candidate.authorName != null)
        _ReaderFieldOption(
          label: _cleanFieldLabel(l10n.readerLabelAuthor),
          selected: _selection.author,
          isFill: isBlank(item.authorName),
          localPreview:
              isBlank(item.authorName)
                  ? null
                  : l10n.metadataMatchLocalCurrent(item.authorName!),
          previewText: candidate.authorName!,
          onChanged:
              (next) => setState(
                () => _selection = _selection.copyWith(author: next),
              ),
        ),
      if (candidate.description != null)
        _ReaderFieldOption(
          label: _cleanFieldLabel(l10n.readerLabelDescription),
          selected: _selection.description,
          isFill: isBlank(item.description),
          localPreview:
              isBlank(item.description)
                  ? null
                  : l10n.metadataMatchLocalCurrent(item.description!),
          previewText: candidate.description!,
          maxLines: 4,
          onChanged:
              (next) => setState(
                () => _selection = _selection.copyWith(description: next),
              ),
        ),
      if (candidate.genres.isNotEmpty)
        _ReaderFieldOption(
          label: _cleanFieldLabel(l10n.readerLabelGenres),
          selected: _selection.genres,
          isFill: item.genres == null || item.genres!.isEmpty,
          localPreview:
              (item.genres == null || item.genres!.isEmpty)
                  ? null
                  : l10n.metadataMatchLocalCurrent(item.genres!.join(' · ')),
          chips: candidate.genres,
          onChanged:
              (next) => setState(
                () => _selection = _selection.copyWith(genres: next),
              ),
        ),
      if (candidate.publisher != null)
        _ReaderFieldOption(
          label: _cleanFieldLabel(l10n.readerLabelPublisher),
          selected: _selection.publisher,
          isFill: isBlank(item.publisher),
          localPreview:
              isBlank(item.publisher)
                  ? null
                  : l10n.metadataMatchLocalCurrent(item.publisher!),
          previewText: candidate.publisher!,
          onChanged:
              (next) => setState(
                () => _selection = _selection.copyWith(publisher: next),
              ),
        ),
      if (candidate.releaseDate != null)
        _ReaderFieldOption(
          label: _cleanFieldLabel(l10n.readerLabelReleaseDate),
          selected: _selection.releaseDate,
          isFill: item.releaseDate == null,
          localPreview:
              item.releaseDate == null
                  ? null
                  : l10n.metadataMatchLocalCurrent(
                    item.releaseDate!.toIso8601String().substring(0, 10),
                  ),
          previewText: candidate.releaseDate!,
          mono: true,
          onChanged:
              (next) => setState(
                () => _selection = _selection.copyWith(releaseDate: next),
              ),
        ),
      if (candidate.seriesName != null || candidate.volumeNumber != null)
        _ReaderFieldOption(
          label: _cleanFieldLabel(l10n.readerLabelSeries),
          selected: _selection.series,
          isFill: isBlank(item.seriesName),
          localPreview:
              localSeriesText.isEmpty
                  ? null
                  : l10n.metadataMatchLocalCurrent(localSeriesText),
          previewText: [
            if (candidate.seriesName != null) candidate.seriesName!,
            if (candidate.volumeNumber != null) '#${candidate.volumeNumber}',
          ].join(' '),
          onChanged:
              (next) => setState(
                () => _selection = _selection.copyWith(series: next),
              ),
        ),
      if (candidate.language != null)
        _ReaderFieldOption(
          label: _cleanFieldLabel(l10n.readerDetailLanguage),
          selected: _selection.language,
          isFill: langMissing,
          localPreview:
              langMissing
                  ? null
                  : l10n.metadataMatchLocalCurrent(
                    _formatLanguageLabel(item.language!),
                  ),
          previewText: _formatLanguageLabel(candidate.language!),
          onChanged:
              (next) => setState(
                () => _selection = _selection.copyWith(language: next),
              ),
        ),
      if (candidate.isbn != null)
        _ReaderFieldOption(
          label: 'ISBN',
          selected: _selection.isbn,
          isFill: isBlank(item.isbn),
          localPreview:
              isBlank(item.isbn)
                  ? null
                  : l10n.metadataMatchLocalCurrent(item.isbn!),
          previewText: candidate.isbn!,
          mono: true,
          onChanged:
              (next) =>
                  setState(() => _selection = _selection.copyWith(isbn: next)),
        ),
      if (candidate.rating != null)
        _ReaderFieldOption(
          label: _cleanFieldLabel(l10n.readerLabelRating),
          selected: _selection.rating,
          isFill: item.rating == null,
          localPreview:
              item.rating == null
                  ? null
                  : l10n.metadataMatchLocalCurrent(
                    item.rating!.toStringAsFixed(1),
                  ),
          previewText: candidate.rating!.toStringAsFixed(1),
          mono: true,
          onChanged:
              (next) => setState(
                () => _selection = _selection.copyWith(rating: next),
              ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final selectedCandidate = _selectedCandidate;
    final fieldOptions =
        selectedCandidate == null
            ? const <_ReaderFieldOption>[]
            : _buildFieldOptions(l10n, selectedCandidate);
    final selectedFieldCount = fieldOptions.where((r) => r.selected).length;
    final applyLabel =
        selectedFieldCount > 0
            ? '${l10n.readerMatchMetadataApply} ($selectedFieldCount)'
            : l10n.readerMatchMetadataApply;
    final canApply =
        !_applying &&
        !_searching &&
        selectedCandidate != null &&
        _selection.hasAnySelected;

    return MetadataMatchModalShell(
      title: l10n.readerMatchMetadataTitle,
      targetSummary:
          '${widget.item.title} · ${widget.item.itemType.toUpperCase()}',
      queryController: _queryController,
      searchHint: l10n.readerMatchMetadataSearchHint,
      auxField: MetadataMatchAuxFieldConfig(
        controller: _isbnController,
        chipLabel: l10n.metadataMatchAuxIsbn,
        hintText: l10n.readerMatchMetadataIsbnHint,
        inlineWidth: 206,
      ),
      providers: [
        for (final provider in _providerFilters)
          MetadataMatchProviderOption(
            id: provider,
            label: _providerLabel(l10n, provider),
          ),
      ],
      selectedProviderId: _providerFilter,
      onProviderSelected: (provider) {
        if (_providerFilter == provider) return;
        setState(() => _providerFilter = provider);
        unawaited(_runSearch());
      },
      searching: _searching,
      applying: _applying,
      candidateCount: _candidates.length,
      hasSelectedCandidate: selectedCandidate != null,
      selectedIndex: _selectedIndex,
      compactStep: _compactStep,
      onCompactStepChanged: (step) => setState(() => _compactStep = step),
      onMoveSelection: (nextIndex) {
        if (nextIndex < 0 || nextIndex >= _candidates.length) return;
        _selectCandidate(_candidates[nextIndex], switchToInspector: false);
      },
      onSearch: () => unawaited(_runSearch()),
      onClose: () => closeMetadataMatchModal(context, false),
      errorMessage: _errorMessage,
      configRequired: _configRequired,
      canOpenConfigCenter: canOpenMetadataConfigCenter(ref),
      onOpenConfigCenter: () => openMetadataConfigCenter(context),
      emptyTitle: l10n.readerMatchMetadataNoResults,
      emptyIcon: DesktopIcons.book,
      searchingMessage: l10n.readerMatchMetadataSearching,
      footerHint: l10n.readerMatchFooterHint,
      applyLabel: applyLabel,
      canApply: canApply,
      onApply: () => unawaited(_applySelected()),
      candidateListBuilder: (context, palette, switchOnTap) {
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 14),
          itemCount: _candidates.length,
          separatorBuilder: (_, _) => const SizedBox(height: 4),
          itemBuilder: (context, index) {
            final candidate = _candidates[index];
            final isSelected =
                _selectedCandidate?.provider == candidate.provider &&
                _selectedCandidate?.externalId == candidate.externalId &&
                _selectedCandidate?.title == candidate.title;
            final providerLabel = _providerLabel(l10n, candidate.provider);
            final subParts = <String>[
              if (candidate.authorName != null) candidate.authorName!,
              if (candidate.releaseDate != null) candidate.releaseDate!,
              providerLabel,
            ];
            return MetadataMatchCandidateTile(
              palette: palette,
              selected: isSelected,
              title: candidate.title,
              badgeText: '${candidate.matchScore}%',
              badgeHighlight: candidate.matchScore >= 85,
              subtitle: subParts.join(' · '),
              metaLine: candidate.description ?? candidate.publisher,
              leading: MetadataMatchProxiedImage(
                seed: '${candidate.provider}:${candidate.externalId}',
                title: candidate.title,
                imageUrl: candidate.coverUrl,
                fetcher:
                    (url) => ref
                        .read(readerCenterControllerProvider.notifier)
                        .fetchScrapeCoverPreview(url),
                width: 44,
                height: 62,
                isDark: palette.isDark,
                bookSpineStyle: true,
              ),
              onTap:
                  () => _selectCandidate(
                    candidate,
                    switchToInspector: switchOnTap,
                  ),
            );
          },
        );
      },
      inspectorBuilder: (context, palette, compact) {
        return _buildInspectorPane(
          context,
          l10n,
          palette,
          selectedCandidate,
          fieldOptions,
          selectedFieldCount,
          compact: compact,
        );
      },
    );
  }

  Widget _buildInspectorPane(
    BuildContext context,
    AppLocalizations l10n,
    MetadataMatchPalette palette,
    ReaderScrapeCandidate? candidate,
    List<_ReaderFieldOption> rows,
    int selectedCount, {
    required bool compact,
  }) {
    if (candidate == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            l10n.readerMatchMetadataSelectCandidateHint,
            textAlign: TextAlign.center,
            style: palette.captionStyle.copyWith(color: palette.text3),
          ),
        ),
      );
    }

    final providerLabel = _providerLabel(l10n, candidate.provider);
    final tone = DesktopPalette.bookToneFor(
      '${candidate.provider}:${candidate.externalId}',
    );
    final highScore = candidate.matchScore >= 85;
    final metaParts = <String>[
      if (candidate.publisher != null) candidate.publisher!,
      if (candidate.releaseDate != null) candidate.releaseDate!,
      if (candidate.rating != null) '★ ${candidate.rating!.toStringAsFixed(1)}',
    ];

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        // 顶部柔和书封色晕聚焦头：与左侧候选流严格齐平，营造干净的画册质感。
        Container(
          padding: EdgeInsets.fromLTRB(20, compact ? 16 : 20, 20, 18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                tone.tone.withValues(alpha: palette.isDark ? 0.22 : 0.14),
                Colors.transparent,
              ],
            ),
            border: Border(bottom: BorderSide(color: palette.line)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MetadataMatchProxiedImage(
                seed: '${candidate.provider}:${candidate.externalId}',
                title: candidate.title,
                imageUrl: candidate.coverUrl,
                fetcher:
                    (url) => ref
                        .read(readerCenterControllerProvider.notifier)
                        .fetchScrapeCoverPreview(url),
                width: compact ? 56 : 66,
                height: compact ? 82 : 96,
                isDark: palette.isDark,
                bookSpineStyle: true,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      candidate.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: palette.heroTitleStyle,
                    ),
                    if (candidate.authorName != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        candidate.authorName!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: palette.bodyStyle,
                      ),
                    ],
                    if (metaParts.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        metaParts.join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: palette.captionStyle.copyWith(
                          color: palette.text3,
                        ),
                      ),
                    ],
                    const SizedBox(height: 9),
                    Wrap(
                      spacing: 6,
                      runSpacing: 5,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color:
                                highScore
                                    ? palette.accentSoft
                                    : palette.surface,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '$providerLabel · ${l10n.readerMatchMetadataScore(candidate.matchScore)}',
                            style: palette.monoStyle.copyWith(
                              color: highScore ? palette.accent : palette.text2,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (candidate.isbn != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: palette.surface,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'ISBN ${candidate.isbn!}',
                              style: palette.monoStyle.copyWith(
                                color: palette.text3,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
          child: Row(
            children: [
              Text(
                l10n.readerMatchSelectedCount(selectedCount, rows.length),
                style: palette.captionStyle.copyWith(
                  color: selectedCount > 0 ? palette.accent : palette.text3,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const Spacer(),
              _QuickActionLink(
                label: l10n.readerMatchSelectEmpty,
                color: palette.accent,
                style: palette.captionStyle,
                onTap:
                    () => setState(() {
                      _selection = ReaderScrapeFieldSelection.defaultsFor(
                        widget.item,
                        candidate,
                      );
                    }),
              ),
              const SizedBox(width: 14),
              _QuickActionLink(
                label: l10n.readerMatchSelectAll,
                color: palette.text2,
                style: palette.captionStyle,
                onTap:
                    () => setState(() {
                      _selection = ReaderScrapeFieldSelection.allAvailable(
                        candidate,
                      );
                    }),
              ),
            ],
          ),
        ),
        if (_errorMessage != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: palette.dangerSoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: palette.danger.withValues(alpha: 0.30),
                ),
              ),
              child: Text(
                _errorMessage!,
                style: palette.captionStyle.copyWith(color: palette.danger),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    indent: 38,
                    endIndent: 8,
                    color: palette.line,
                  ),
                MetadataMatchDiffFieldRow(
                  palette: palette,
                  label: rows[i].label,
                  selected: rows[i].selected,
                  isFill: rows[i].isFill,
                  fillLabel: l10n.readerMatchFieldFill,
                  replaceLabel: l10n.readerMatchFieldReplace,
                  localPreview: rows[i].localPreview,
                  candidatePreview: rows[i].previewText,
                  chips: rows[i].chips,
                  maxLines: rows[i].maxLines,
                  mono: rows[i].mono,
                  leadingMedia:
                      rows[i].coverUrl == null
                          ? null
                          : MetadataMatchProxiedImage(
                            seed: rows[i].coverUrl!,
                            title: rows[i].label,
                            imageUrl: rows[i].coverUrl!,
                            fetcher:
                                (url) => ref
                                    .read(
                                      readerCenterControllerProvider.notifier,
                                    )
                                    .fetchScrapeCoverPreview(url),
                            width: 26,
                            height: 36,
                            isDark: palette.isDark,
                            bookSpineStyle: true,
                          ),
                  onChanged: rows[i].onChanged,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  static String _cleanFieldLabel(String raw) {
    return raw.replaceAll(RegExp(r'\s*[（(][^）)]*[）)]\s*$'), '').trim();
  }

  static String _formatLanguageLabel(String raw) {
    final lower = raw.trim().toLowerCase();
    if (lower == 'zh-cn' || lower == 'zh-hans' || lower == 'zh-sg') {
      return '简体中文 ($raw)';
    }
    if (lower == 'zh-tw' || lower == 'zh-hk' || lower == 'zh-hant') {
      return '繁體中文 ($raw)';
    }
    if (lower == 'zh') return '中文';
    if (lower == 'en' || lower.startsWith('en-')) return 'English ($raw)';
    if (lower == 'ja' || lower.startsWith('ja-')) return '日本語 ($raw)';
    if (lower == 'ko' || lower.startsWith('ko-')) return '한국어 ($raw)';
    return raw;
  }

  static String _shortUrlHost(String url) {
    final uri = Uri.tryParse(url);
    if (uri != null && uri.host.isNotEmpty) {
      return uri.host;
    }
    return url;
  }
}

class _QuickActionLink extends StatelessWidget {
  const _QuickActionLink({
    required this.label,
    required this.color,
    required this.style,
    required this.onTap,
  });

  final String label;
  final Color color;
  final TextStyle style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(
            label,
            style: style.copyWith(color: color, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}

class _ReaderFieldOption {
  const _ReaderFieldOption({
    required this.label,
    required this.selected,
    required this.isFill,
    required this.onChanged,
    this.localPreview,
    this.previewText,
    this.chips,
    this.coverUrl,
    this.maxLines = 2,
    this.mono = false,
  });

  final String label;
  final bool selected;
  final bool isFill;
  final ValueChanged<bool> onChanged;
  final String? localPreview;
  final String? previewText;
  final List<String>? chips;
  final String? coverUrl;
  final int maxLines;
  final bool mono;
}
