import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/widgets/metadata_match_modal.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/video/application/movie_controller.dart';
import 'package:omninest/features/video/application/movie_detail_backend_actions.dart';
import 'package:omninest/features/video/application/movie_providers.dart';
import 'package:omninest/features/video/domain/movie_models.dart';
import 'package:omninest/features/video/presentation/widgets/movie_feedback.dart';

/// 打开单部影片多端统一的在线刮削匹配工作台；入队成功返回 `true`。
Future<bool?> showVideoMovieMatchModal(
  BuildContext context,
  MovieVideoItem item,
) {
  return showMetadataMatchModal<bool>(
    context: context,
    builder: (_) => VideoMetadataMatchModal.movie(item: item),
  );
}

/// 打开剧集/番剧多端统一的在线刮削匹配工作台；入队成功返回 `true`。
Future<bool?> showVideoSeriesMatchModal(
  BuildContext context,
  MovieSeries series,
) {
  return showMetadataMatchModal<bool>(
    context: context,
    builder: (_) => VideoMetadataMatchModal.series(series: series),
  );
}

/// 影视/剧集在线刮削匹配工作台（与 Reader 在线书目匹配共享同一套三端沉浸画册外壳）。
///
/// 左侧检索轨支持按自定义片名、发行年份与提供器重新检索候选；
/// 右侧贯通式影院检视器展示经服务端安全代理的 16:9 背景剧照、2:3 海报、
/// 本地映射对照、类型标签与剧情简介，确认后提交后台异步刮削任务。
class VideoMetadataMatchModal extends ConsumerStatefulWidget {
  const VideoMetadataMatchModal.movie({required MovieVideoItem item, super.key})
    : movieItem = item,
      series = null;

  const VideoMetadataMatchModal.series({
    required MovieSeries this.series,
    super.key,
  }) : movieItem = null;

  final MovieVideoItem? movieItem;
  final MovieSeries? series;

  bool get isSeries => series != null;

  @override
  ConsumerState<VideoMetadataMatchModal> createState() =>
      _VideoMetadataMatchModalState();
}

class _VideoMetadataMatchModalState
    extends ConsumerState<VideoMetadataMatchModal> {
  static const String _allProviderKey = 'ALL';
  static const List<String> _providerFilters = <String>[
    _allProviderKey,
    'TMDB',
  ];

  late final TextEditingController _queryController;
  late final TextEditingController _yearController;

  String _providerFilter = _allProviderKey;
  int _compactStep = 0;
  bool _searching = false;
  bool _applying = false;
  bool _hasUserEditedSearch = false;
  bool _configRequired = false;
  String? _errorMessage;
  int _searchGeneration = 0;

  List<VideoScrapeCandidate> _candidates = const <VideoScrapeCandidate>[];
  VideoScrapeCandidate? _selectedCandidate;

  String get _initialTitle =>
      widget.isSeries ? widget.series!.title : widget.movieItem!.title;

  int? get _initialYear =>
      widget.isSeries
          ? widget.series!.firstAirDate?.year
          : widget.movieItem!.releaseDate?.year;

  String get _targetSummary {
    final year = _initialYear;
    final kind =
        widget.isSeries
            ? (widget.series!.seriesType.isEmpty
                ? 'SERIES'
                : widget.series!.seriesType.toUpperCase())
            : (widget.movieItem!.mediaType.isEmpty
                ? 'MOVIE'
                : widget.movieItem!.mediaType.toUpperCase());
    return year == null
        ? '$_initialTitle · $kind'
        : '$_initialTitle ($year) · $kind';
  }

  @override
  void initState() {
    super.initState();
    _queryController = TextEditingController(text: _initialTitle);
    _yearController = TextEditingController(
      text: _initialYear == null ? '' : '${_initialYear!}',
    );
    _queryController.addListener(_markSearchEdited);
    _yearController.addListener(_markSearchEdited);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_runSearch(useServerGuess: true));
      }
    });
  }

  void _markSearchEdited() {
    _hasUserEditedSearch = true;
  }

  @override
  void dispose() {
    _queryController
      ..removeListener(_markSearchEdited)
      ..dispose();
    _yearController
      ..removeListener(_markSearchEdited)
      ..dispose();
    super.dispose();
  }

  int get _selectedIndex {
    final selected = _selectedCandidate;
    if (selected == null) return -1;
    return _candidates.indexWhere(
      (c) =>
          c.provider == selected.provider &&
          c.externalId == selected.externalId,
    );
  }

  int? _parseYearInput() {
    final text = _yearController.text.trim();
    if (text.isEmpty) return null;
    final parsed = int.tryParse(text);
    if (parsed == null || parsed < 1880 || parsed > 2150) {
      return null;
    }
    return parsed;
  }

  Future<void> _runSearch({bool? useServerGuess}) async {
    final generation = ++_searchGeneration;
    setState(() {
      _searching = true;
      _errorMessage = null;
      _configRequired = false;
      _compactStep = 0;
    });
    try {
      final queryText = _queryController.text.trim();
      final year = _parseYearInput();
      final provider =
          _providerFilter == _allProviderKey ? null : _providerFilter;
      // 首次打开或首次网络失败重试（用户尚未改过搜索条件）沿用服务端文件名解析推导，
      // 避免把未清洗的原始文件名覆盖进自定义查询参数。
      final serverGuess = useServerGuess ?? !_hasUserEditedSearch;
      final effectiveQuery =
          serverGuess ? null : (queryText.isEmpty ? null : queryText);
      final effectiveYear = serverGuess ? null : year;
      final List<VideoScrapeCandidate> results;
      if (widget.isSeries) {
        results = await ref
            .read(movieSeriesBackendActionsProvider)
            .searchSeriesCandidates(
              seriesId: widget.series!.id,
              query: effectiveQuery,
              year: effectiveYear,
              provider: provider,
            );
      } else {
        results = await ref
            .read(movieDetailBackendActionsProvider)
            .searchCandidates(
              fileNodeId: widget.movieItem!.fileNodeId,
              query: effectiveQuery,
              year: effectiveYear,
              provider: provider,
            );
      }
      if (!mounted || generation != _searchGeneration) return;
      setState(() {
        _candidates = results;
        _selectedCandidate = results.isNotEmpty ? results.first : null;
        _searching = false;
      });
    } on Object catch (error) {
      if (!mounted || generation != _searchGeneration) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _candidates = const <VideoScrapeCandidate>[];
        _selectedCandidate = null;
        _configRequired = isMediaProviderNotConfiguredError(error);
        _errorMessage = describeMetadataMatchError(error, l10n);
        _searching = false;
      });
    }
  }

  Future<Uint8List?> _fetchPreviewImage(String url) {
    if (widget.isSeries) {
      return ref
          .read(movieSeriesBackendActionsProvider)
          .fetchScrapeImagePreview(url);
    }
    return ref
        .read(movieDetailBackendActionsProvider)
        .fetchScrapeImagePreview(url);
  }

  Future<void> _confirmApply() async {
    final candidate = _selectedCandidate;
    if (candidate == null || _applying) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final isDesktop = DesktopShellScope.isHosted(context);
    setState(() {
      _applying = true;
      _errorMessage = null;
    });
    try {
      if (widget.isSeries) {
        await ref
            .read(movieSeriesBackendActionsProvider)
            .matchSeriesCandidate(
              seriesId: widget.series!.id,
              provider: candidate.provider,
              externalId: candidate.externalId,
            );
        if (!mounted) return;
        ref.invalidate(movieSeriesDetailProvider(widget.series!.id));
      } else {
        await ref
            .read(movieDetailBackendActionsProvider)
            .matchCandidate(
              fileNodeId: widget.movieItem!.fileNodeId,
              provider: candidate.provider,
              externalId: candidate.externalId,
            );
        if (!mounted) return;
        ref.invalidate(movieDetailProvider(widget.movieItem!.id));
      }
      if (isDesktop) {
        showDesktopToast(
          context,
          l10n.desktopMoviesMatchQueued,
          icon: DesktopIcons.sparkle,
        );
      } else {
        showMovieFeedback(context, l10n.desktopMoviesMatchQueued);
      }
      closeMetadataMatchModal(context, true);
    } on Object catch (error) {
      if (!mounted) return;
      final message = describeUserFacingError(error, l10n: l10n).displayMessage;
      setState(() {
        _errorMessage = message;
        _applying = false;
      });
    }
  }

  String _providerLabel(AppLocalizations l10n, String provider) {
    return switch (provider.toUpperCase()) {
      _allProviderKey || '' => l10n.videoMatchAllProviders,
      'TMDB' => 'TMDB',
      _ => provider,
    };
  }

  String? _formatRuntime(int? minutes) {
    if (minutes == null || minutes <= 0) return null;
    final hours = minutes ~/ 60;
    final remainder = minutes % 60;
    if (hours == 0) return '${remainder}m';
    if (remainder == 0) return '${hours}h';
    return '${hours}h ${remainder}m';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final selected = _selectedCandidate;

    return MetadataMatchModalShell(
      title:
          widget.isSeries
              ? l10n.videoMatchTitleSeries
              : l10n.videoMatchTitleMovie,
      targetSummary: _targetSummary,
      queryController: _queryController,
      searchHint: l10n.videoMatchSearchHint,
      auxField: MetadataMatchAuxFieldConfig(
        controller: _yearController,
        chipLabel: l10n.metadataMatchAuxYear,
        hintText: l10n.metadataMatchYearHint,
        inlineWidth: 124,
        keyboardType: TextInputType.number,
        maxLength: 4,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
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
      hasSelectedCandidate: selected != null,
      selectedIndex: _selectedIndex,
      compactStep: _compactStep,
      onCompactStepChanged: (step) => setState(() => _compactStep = step),
      onMoveSelection: (nextIndex) {
        if (nextIndex < 0 || nextIndex >= _candidates.length) return;
        setState(() => _selectedCandidate = _candidates[nextIndex]);
      },
      onSearch: () => unawaited(_runSearch()),
      onClose: () => closeMetadataMatchModal(context, false),
      errorMessage: _errorMessage,
      configRequired: _configRequired,
      canOpenConfigCenter: canOpenMetadataConfigCenter(ref),
      onOpenConfigCenter: () => openMetadataConfigCenter(context),
      emptyTitle: l10n.videoMatchNoResultsHint,
      emptyIcon: widget.isSeries ? Icons.tv_outlined : DesktopIcons.film,
      searchingMessage: l10n.desktopMoviesMatchLoading,
      footerHint: l10n.videoMatchFooterHint,
      applyLabel: l10n.videoMatchConfirmScrape,
      canApply: !_applying && !_searching && selected != null,
      onApply: () => unawaited(_confirmApply()),
      candidateListBuilder: (context, palette, switchOnTap) {
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 14),
          itemCount: _candidates.length,
          separatorBuilder: (_, _) => const SizedBox(height: 4),
          itemBuilder: (context, index) {
            final candidate = _candidates[index];
            final isSelected =
                _selectedCandidate?.provider == candidate.provider &&
                _selectedCandidate?.externalId == candidate.externalId;
            final subParts = <String>[
              if (candidate.year != null) '${candidate.year}',
              if (candidate.originalTitle != null &&
                  candidate.originalTitle!.trim().isNotEmpty &&
                  candidate.originalTitle!.trim() != candidate.title.trim())
                candidate.originalTitle!.trim(),
            ];
            final metaParts = <String>[
              if (candidate.provider.isNotEmpty) candidate.provider,
              if (candidate.externalId.isNotEmpty) '#${candidate.externalId}',
              if (_formatRuntime(candidate.runtimeMinutes) != null)
                _formatRuntime(candidate.runtimeMinutes)!,
            ];
            return MetadataMatchCandidateTile(
              palette: palette,
              selected: isSelected,
              title: candidate.title,
              badgeText:
                  candidate.voteAverage != null && candidate.voteAverage! > 0
                      ? '★ ${candidate.voteAverage!.toStringAsFixed(1)}'
                      : null,
              badgeHighlight: (candidate.voteAverage ?? 0) >= 7.5,
              subtitle: subParts.isEmpty ? null : subParts.join(' · '),
              metaLine: metaParts.isEmpty ? null : metaParts.join(' · '),
              leading: MetadataMatchProxiedImage(
                seed: '${candidate.provider}:${candidate.externalId}',
                title: candidate.title,
                imageUrl: candidate.posterUrl,
                fetcher: _fetchPreviewImage,
                width: 44,
                height: 64,
                isDark: palette.isDark,
                fallbackIcon:
                    widget.isSeries ? Icons.tv_outlined : DesktopIcons.film,
              ),
              onTap: () {
                setState(() {
                  _selectedCandidate = candidate;
                  if (switchOnTap) {
                    _compactStep = 1;
                  }
                });
              },
            );
          },
        );
      },
      inspectorBuilder: (context, palette, compact) {
        return _buildCinemaInspector(
          context,
          l10n,
          palette,
          selected,
          compact: compact,
        );
      },
    );
  }

  Widget _buildCinemaInspector(
    BuildContext context,
    AppLocalizations l10n,
    MetadataMatchPalette palette,
    VideoScrapeCandidate? candidate, {
    required bool compact,
  }) {
    if (candidate == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            l10n.videoMatchSelectCandidateHint,
            textAlign: TextAlign.center,
            style: palette.captionStyle.copyWith(color: palette.text3),
          ),
        ),
      );
    }

    final seed = '${candidate.provider}:${candidate.externalId}';
    final tone = DesktopPalette.bookToneFor(seed);
    final runtimeLabel = _formatRuntime(candidate.runtimeMinutes);
    final heroSubParts = <String>[
      if (candidate.originalTitle != null &&
          candidate.originalTitle!.trim().isNotEmpty &&
          candidate.originalTitle!.trim() != candidate.title.trim())
        candidate.originalTitle!.trim(),
      if (candidate.year != null) '${candidate.year}',
      if (runtimeLabel != null) runtimeLabel,
      if (candidate.contentRating != null &&
          candidate.contentRating!.trim().isNotEmpty)
        candidate.contentRating!.trim(),
    ];
    final targetDisplay =
        candidate.year != null
            ? '${candidate.title} (${candidate.year})'
            : candidate.title;
    final scopeLabels = <String>[
      l10n.videoMatchScopePosters,
      l10n.videoMatchScopeCast,
      l10n.videoMatchScopeRatings,
      if (widget.isSeries) l10n.videoMatchScopeEpisodes,
    ];

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        // 16:9 沉浸剧照 Hero：有 backdropUrl 时代理渲染剧照并压暗底部融合，无剧照时采用柔和色调渐变。
        SizedBox(
          height: compact ? 168 : 196,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (candidate.backdropUrl != null &&
                  candidate.backdropUrl!.trim().isNotEmpty)
                MetadataMatchProxiedImage(
                  seed: '$seed:backdrop',
                  title: candidate.title,
                  imageUrl: candidate.backdropUrl,
                  fetcher: _fetchPreviewImage,
                  width: null,
                  height: null,
                  isDark: true,
                  borderRadius: 0,
                )
              else
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color.lerp(tone.tone, Colors.black, 0.25)!,
                        Color.lerp(tone.tone, Colors.black, 0.68)!,
                      ],
                    ),
                  ),
                ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.16),
                      Colors.black.withValues(alpha: 0.84),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    MetadataMatchProxiedImage(
                      seed: seed,
                      title: candidate.title,
                      imageUrl: candidate.posterUrl,
                      fetcher: _fetchPreviewImage,
                      width: compact ? 64 : 76,
                      height: compact ? 96 : 114,
                      isDark: true,
                      fallbackIcon:
                          widget.isSeries
                              ? Icons.tv_outlined
                              : DesktopIcons.film,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              if (candidate.provider.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '${candidate.provider} #${candidate.externalId}',
                                    style: palette.monoStyle.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              if (candidate.voteAverage != null &&
                                  candidate.voteAverage! > 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: palette.accent,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '★ ${candidate.voteAverage!.toStringAsFixed(1)}',
                                    style: palette.monoStyle.copyWith(
                                      color: palette.accentInk,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            candidate.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: palette.heroTitleStyle.copyWith(
                              color: Colors.white,
                            ),
                          ),
                          if (heroSubParts.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              heroSubParts.join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: palette.captionStyle.copyWith(
                                color: Colors.white.withValues(alpha: 0.78),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 本地条目 → 目标候选映射对照卡
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: palette.line),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.videoMatchCompareHeading,
                            style: palette.nanoStyle,
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                _initialTitle,
                                style: palette.captionStyle.copyWith(
                                  color: palette.text3,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                              Text(
                                '→',
                                style: palette.captionStyle.copyWith(
                                  color: palette.accent,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(targetDisplay, style: palette.rowTitleStyle),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (candidate.imdbId != null &&
                        candidate.imdbId!.trim().isNotEmpty) ...[
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: palette.accentSoft,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          candidate.imdbId!,
                          style: palette.monoStyle.copyWith(
                            color: palette.accent,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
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
              ],
              if (candidate.genres.isNotEmpty) ...[
                const SizedBox(height: 14),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final genre in candidate.genres)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: palette.line),
                        ),
                        child: Text(
                          genre,
                          style: palette.nanoStyle.copyWith(
                            color: palette.text2,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              if (candidate.tagline != null &&
                  candidate.tagline!.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  '“${candidate.tagline!.trim()}”',
                  style: palette.captionStyle.copyWith(
                    color: palette.text3,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
              if (candidate.overview != null &&
                  candidate.overview!.trim().isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  l10n.videoMatchOverviewHeading,
                  style: palette.nanoStyle.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(candidate.overview!.trim(), style: palette.bodyStyle),
              ],
              const SizedBox(height: 16),
              Divider(height: 1, color: palette.line),
              const SizedBox(height: 12),
              Wrap(
                spacing: 14,
                runSpacing: 6,
                children: [
                  for (final scope in scopeLabels)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          DesktopIcons.check,
                          size: 13,
                          color: palette.accent,
                        ),
                        const SizedBox(width: 5),
                        Text(scope, style: palette.nanoStyle),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
