import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/widgets/metadata_match_modal.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/domain/music_models.dart';

/// 判断曲目是否为可进行本地元数据刮削的本地曲库曲目（排除 `online:...` 虚拟投影）。
bool isScrapeableLocalMusicTrack(MusicTrack track) {
  final id = track.id.trim();
  if (id.isEmpty || id.startsWith('online:') || id.contains(':')) {
    return false;
  }
  return true;
}

/// 打开单首曲目三端统一的在线元数据与歌词匹配工作台；应用成功返回 `true`。
///
/// 仅本地曲库曲目支持写入服务端元数据，若调用方误传入在线平台投影曲目则拦截并给出明确提示，
/// 避免把非 UUID 的 `online:...` 标识送往后端触发 400 参数校验失败。
Future<bool?> showMusicMetadataMatchModal({
  required BuildContext context,
  required MusicTrack track,
}) {
  if (!isScrapeableLocalMusicTrack(track)) {
    final l10n = AppLocalizations.of(context);
    if (DesktopShellScope.isHosted(context)) {
      showDesktopToast(
        context,
        l10n.musicOnlineTrackScrapeUnsupported,
        kind: DesktopToastKind.warn,
        icon: DesktopIcons.info,
      );
    } else {
      showOmniFeedback(
        context,
        l10n.musicOnlineTrackScrapeUnsupported,
        severity: OmniFeedbackSeverity.warning,
      );
    }
    return Future<bool?>.value(null);
  }
  return showMetadataMatchModal<bool>(
    context: context,
    builder: (_) => MusicMetadataMatchModal(track: track),
  );
}

/// 曲目在线刮削字段勾选状态，用于精确控制覆盖或补全哪些字段。
@immutable
class MusicScrapeFieldSelection {
  const MusicScrapeFieldSelection({
    this.cover = false,
    this.title = false,
    this.artist = false,
    this.album = false,
    this.releaseDate = false,
    this.genre = false,
    this.trackDisc = false,
    this.lyrics = false,
  });

  /// 按“缺什么补什么”的保守默认策略初始化勾选；将 `Unknown Artist/Album` 视为缺失。
  factory MusicScrapeFieldSelection.defaultsFor(
    MusicTrack track,
    MusicScrapeCandidate candidate, {
    MusicLyricsResult? lyrics,
  }) {
    final localHasCover = (track.coverUrl?.trim().isNotEmpty ?? false);
    final localArtistMissing = _isPlaceholderArtist(track.artistName);
    final localAlbumMissing = _isPlaceholderAlbum(track.albumTitle);
    final localLyricsMissing = (track.lyricsRaw?.trim().isEmpty ?? true);
    final candidateHasTrackDisc =
        candidate.trackNumber != null || candidate.discNumber != null;
    final localTrackDiscMissing =
        track.trackNumber == null && track.discNumber == null;
    return MusicScrapeFieldSelection(
      cover: _hasText(candidate.coverUrl) && !localHasCover,
      title: false,
      artist: !_isPlaceholderArtist(candidate.artistName) && localArtistMissing,
      album: !_isPlaceholderAlbum(candidate.albumTitle) && localAlbumMissing,
      releaseDate: candidate.releaseDate != null && track.releaseDate == null,
      genre: _hasText(candidate.genre) && !_hasText(track.genre),
      trackDisc: candidateHasTrackDisc && localTrackDiscMissing,
      lyrics:
          lyrics != null && _hasText(lyrics.bestLyrics) && localLyricsMissing,
    );
  }

  /// 全选当前候选提供的所有非空字段（含已命中的 LRCLIB 歌词）。
  factory MusicScrapeFieldSelection.allAvailable(
    MusicScrapeCandidate candidate, {
    MusicLyricsResult? lyrics,
  }) {
    return MusicScrapeFieldSelection(
      cover: _hasText(candidate.coverUrl),
      title: _hasText(candidate.title),
      artist: !_isPlaceholderArtist(candidate.artistName),
      album: !_isPlaceholderAlbum(candidate.albumTitle),
      releaseDate: candidate.releaseDate != null,
      genre: _hasText(candidate.genre),
      trackDisc: candidate.trackNumber != null || candidate.discNumber != null,
      lyrics: lyrics != null && _hasText(lyrics.bestLyrics),
    );
  }

  final bool cover;
  final bool title;
  final bool artist;
  final bool album;
  final bool releaseDate;
  final bool genre;
  final bool trackDisc;
  final bool lyrics;

  bool get hasAnySelected => selectedCount > 0;

  int get selectedCount =>
      (cover ? 1 : 0) +
      (title ? 1 : 0) +
      (artist ? 1 : 0) +
      (album ? 1 : 0) +
      (releaseDate ? 1 : 0) +
      (genre ? 1 : 0) +
      (trackDisc ? 1 : 0) +
      (lyrics ? 1 : 0);

  Set<String> toFieldSet(MusicScrapeCandidate candidate) {
    final fields = <String>{};
    if (cover) fields.add('cover');
    if (title) fields.add('title');
    if (artist) fields.add('artist');
    if (album) fields.add('album');
    if (releaseDate) fields.add('releaseDate');
    if (genre) fields.add('genre');
    if (trackDisc) {
      if (candidate.trackNumber != null) fields.add('trackNumber');
      if (candidate.discNumber != null) fields.add('discNumber');
    }
    if (lyrics) fields.add('lyrics');
    return fields;
  }

  MusicScrapeFieldSelection copyWith({
    bool? cover,
    bool? title,
    bool? artist,
    bool? album,
    bool? releaseDate,
    bool? genre,
    bool? trackDisc,
    bool? lyrics,
  }) {
    return MusicScrapeFieldSelection(
      cover: cover ?? this.cover,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      releaseDate: releaseDate ?? this.releaseDate,
      genre: genre ?? this.genre,
      trackDisc: trackDisc ?? this.trackDisc,
      lyrics: lyrics ?? this.lyrics,
    );
  }

  static bool _hasText(String? value) =>
      value != null && value.trim().isNotEmpty;

  static bool _isPlaceholderArtist(String? value) {
    if (value == null || value.trim().isEmpty) return true;
    final lower = value.trim().toLowerCase();
    return lower == 'unknown artist' || lower == '未知艺术家' || lower == '未知歌手';
  }

  static bool _isPlaceholderAlbum(String? value) {
    if (value == null || value.trim().isEmpty) return true;
    final lower = value.trim().toLowerCase();
    return lower == 'unknown album' || lower == '未知专辑';
  }
}

/// 音乐多源在线元数据与 LRCLIB 同步歌词匹配工作台。
///
/// 与 Reader / Video 共用 [MetadataMatchModalShell] 三端骨架：
/// - 桌面宽窗与平板横屏展示左候选轨 + 右字段级 Diff 检视器；
/// - 手机与窄窗走两步推入流，自动收起搜索栏释放字段核对空间；
/// - 选中候选后按 200ms 防抖与会话缓存自动异步查询 LRCLIB 同步歌词。
class MusicMetadataMatchModal extends ConsumerStatefulWidget {
  const MusicMetadataMatchModal({required this.track, super.key});

  final MusicTrack track;

  @override
  ConsumerState<MusicMetadataMatchModal> createState() =>
      _MusicMetadataMatchModalState();
}

class _MusicMetadataMatchModalState
    extends ConsumerState<MusicMetadataMatchModal> {
  static const String _allProviderKey = 'all';
  static const List<String> _providerFilters = <String>[
    _allProviderKey,
    'itunes',
    'musicbrainz',
  ];

  late final TextEditingController _queryController;
  late final TextEditingController _artistController;

  late MusicTrack _localTrack;
  String _providerFilter = _allProviderKey;
  int _compactStep = 0;
  bool _searching = false;
  bool _applying = false;
  bool _hasUserEditedSearch = false;
  bool _configRequired = false;
  String? _errorMessage;
  int _searchGeneration = 0;

  List<MusicScrapeCandidate> _candidates = const <MusicScrapeCandidate>[];
  MusicScrapeCandidate? _selectedCandidate;
  MusicScrapeFieldSelection _selection = const MusicScrapeFieldSelection();

  /// LRCLIB 异步歌词检索状态（防抖 + 代数守卫 + 会话内缓存）。
  final Map<String, MusicLyricsResult?> _lyricsCache =
      <String, MusicLyricsResult?>{};
  Timer? _lyricsDebounce;
  int _lyricsGeneration = 0;
  bool _lyricsLoading = false;
  bool _lyricsDisabled = false;
  MusicLyricsResult? _activeLyrics;
  bool _userToggledLyrics = false;
  bool _userToggledAnyField = false;

  @override
  void initState() {
    super.initState();
    _localTrack = widget.track;
    _queryController = TextEditingController(text: widget.track.title);
    _artistController = TextEditingController(
      text:
          MusicScrapeFieldSelection._isPlaceholderArtist(
                widget.track.artistName,
              )
              ? ''
              : widget.track.artistName,
    );
    _queryController.addListener(_markSearchEdited);
    _artistController.addListener(_markSearchEdited);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_hydrateLocalTrackDetail());
      unawaited(_runSearch(useServerGuess: true));
    });
  }

  void _markSearchEdited() {
    _hasUserEditedSearch = true;
  }

  @override
  void dispose() {
    _lyricsDebounce?.cancel();
    _queryController
      ..removeListener(_markSearchEdited)
      ..dispose();
    _artistController
      ..removeListener(_markSearchEdited)
      ..dispose();
    super.dispose();
  }

  /// 曲目列表投影不携带歌词正文，打开工作台时静默补拉完整曲目确保 Diff 准确识别“补全 / 覆盖”。
  Future<void> _hydrateLocalTrackDetail() async {
    try {
      final detailed = await ref
          .read(musicCenterControllerProvider.notifier)
          .ensureTrackDetail(widget.track.id);
      if (!mounted || detailed == null) return;
      setState(() {
        _localTrack = detailed;
        final candidate = _selectedCandidate;
        if (candidate != null) {
          if (!_userToggledAnyField) {
            _selection = MusicScrapeFieldSelection.defaultsFor(
              detailed,
              candidate,
              lyrics: _activeLyrics,
            );
          } else if (!_userToggledLyrics) {
            final hasLocalLyrics =
                detailed.lyricsRaw?.trim().isNotEmpty ?? false;
            if (hasLocalLyrics && _selection.lyrics) {
              _selection = _selection.copyWith(lyrics: false);
            }
          }
        }
      });
    } on Object {
      // 补拉失败不阻塞主检索，沿用传入曲目快照。
    }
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

  String _lyricsCacheKey(MusicScrapeCandidate candidate) {
    final duration = candidate.durationSeconds ?? _localTrack.durationSeconds;
    return '${candidate.title.trim().toLowerCase()}|'
        '${candidate.artistName.trim().toLowerCase()}|'
        '${candidate.albumTitle.trim().toLowerCase()}|'
        '${duration ?? 0}';
  }

  void _selectCandidate(
    MusicScrapeCandidate candidate, {
    bool openInspectorInCompact = false,
  }) {
    final key = _lyricsCacheKey(candidate);
    final hasCachedLyrics = _lyricsCache.containsKey(key);
    final cachedLyrics = hasCachedLyrics ? _lyricsCache[key] : null;
    setState(() {
      _selectedCandidate = candidate;
      _userToggledLyrics = false;
      _userToggledAnyField = false;
      _activeLyrics = cachedLyrics;
      _lyricsLoading = !hasCachedLyrics;
      _selection = MusicScrapeFieldSelection.defaultsFor(
        _localTrack,
        candidate,
        lyrics: cachedLyrics,
      );
      if (openInspectorInCompact) {
        _compactStep = 1;
      }
    });
    if (!hasCachedLyrics) {
      _scheduleLyricsLookup(candidate);
    } else {
      _lyricsDebounce?.cancel();
    }
  }

  void _scheduleLyricsLookup(MusicScrapeCandidate candidate) {
    _lyricsDebounce?.cancel();
    final generation = ++_lyricsGeneration;
    final key = _lyricsCacheKey(candidate);
    _lyricsDebounce = Timer(const Duration(milliseconds: 200), () {
      unawaited(_fetchLyricsForCandidate(candidate, key, generation));
    });
  }

  Future<void> _fetchLyricsForCandidate(
    MusicScrapeCandidate candidate,
    String cacheKey,
    int generation,
  ) async {
    try {
      final result = await ref
          .read(musicCenterControllerProvider.notifier)
          .searchLyrics(
            _localTrack,
            title: candidate.title,
            artist: candidate.artistName,
            album: candidate.albumTitle,
            durationSeconds:
                _localTrack.durationSeconds ?? candidate.durationSeconds,
          );
      _lyricsCache[cacheKey] = result;
      if (!mounted || generation != _lyricsGeneration) return;
      final localMissingLyrics =
          (_localTrack.lyricsRaw?.trim().isEmpty ?? true);
      final hasMatchedLyrics = result?.bestLyrics?.isNotEmpty ?? false;
      setState(() {
        _lyricsLoading = false;
        _lyricsDisabled = false;
        _activeLyrics = result;
        if (!_userToggledLyrics && hasMatchedLyrics && localMissingLyrics) {
          _selection = _selection.copyWith(lyrics: true);
        }
      });
    } on Object catch (error) {
      if (!mounted || generation != _lyricsGeneration) return;
      final disabled = isMediaProviderNotConfiguredError(error);
      setState(() {
        _lyricsLoading = false;
        _lyricsDisabled = disabled;
        _activeLyrics = null;
      });
    }
  }

  Future<void> _runSearch({bool? useServerGuess}) async {
    final generation = ++_searchGeneration;
    _lyricsDebounce?.cancel();
    setState(() {
      _searching = true;
      _errorMessage = null;
      _configRequired = false;
      _compactStep = 0;
    });
    try {
      final queryText = _queryController.text.trim();
      final artistText = _artistController.text.trim();
      final provider =
          _providerFilter == _allProviderKey ? null : _providerFilter;
      final serverGuess = useServerGuess ?? !_hasUserEditedSearch;
      final results = await ref
          .read(musicCenterControllerProvider.notifier)
          .scrapeCandidates(
            _localTrack,
            query: serverGuess ? null : (queryText.isEmpty ? null : queryText),
            artist:
                serverGuess ? null : (artistText.isEmpty ? null : artistText),
            provider: provider,
          );
      if (!mounted || generation != _searchGeneration) return;
      final first = results.isNotEmpty ? results.first : null;
      setState(() {
        _candidates = results;
        _searching = false;
      });
      if (first != null) {
        _selectCandidate(first);
      } else {
        setState(() {
          _selectedCandidate = null;
          _activeLyrics = null;
          _lyricsLoading = false;
          _selection = const MusicScrapeFieldSelection();
        });
      }
    } on Object catch (error) {
      if (!mounted || generation != _searchGeneration) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _candidates = const <MusicScrapeCandidate>[];
        _selectedCandidate = null;
        _activeLyrics = null;
        _lyricsLoading = false;
        _configRequired = isMediaProviderNotConfiguredError(error);
        _errorMessage = describeMetadataMatchError(error, l10n);
        _searching = false;
      });
    }
  }

  Future<Uint8List?> _fetchCoverPreview(String url) {
    return ref
        .read(musicCenterControllerProvider.notifier)
        .fetchScrapeCoverPreview(url);
  }

  Future<void> _applySelected() async {
    final candidate = _selectedCandidate;
    if (candidate == null || !_selection.hasAnySelected || _applying) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final isDesktop = DesktopShellScope.isHosted(context);
    final fields = _selection.toFieldSet(candidate);
    if (fields.isEmpty) {
      return;
    }
    setState(() {
      _applying = true;
      _errorMessage = null;
    });
    try {
      await ref
          .read(musicCenterControllerProvider.notifier)
          .applyScrapeCandidate(
            _localTrack,
            candidate,
            fields: fields,
            lyricsRaw: _selection.lyrics ? _activeLyrics?.bestLyrics : null,
          );
      if (!mounted) return;
      if (isDesktop) {
        showDesktopToast(
          context,
          l10n.musicScrapeApplied,
          kind: DesktopToastKind.success,
          icon: DesktopIcons.check,
        );
      } else {
        showOmniFeedback(
          context,
          l10n.musicScrapeApplied,
          severity: OmniFeedbackSeverity.success,
        );
      }
      closeMetadataMatchModal(context, true);
    } on Object catch (error) {
      if (!mounted) return;
      final msg = failureToast(l10n, l10n.musicScrapeApply, error);
      setState(() => _applying = false);
      if (isDesktop) {
        showDesktopToast(
          context,
          msg,
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      } else {
        showOmniFeedback(context, msg, severity: OmniFeedbackSeverity.error);
      }
    }
  }

  String _providerLabel(AppLocalizations l10n, String key) {
    return switch (key) {
      _allProviderKey => l10n.musicMatchAllProviders,
      'itunes' => 'iTunes',
      'musicbrainz' => 'MusicBrainz',
      _ => key,
    };
  }

  String _targetSummary() {
    final parts = <String>[
      _localTrack.title,
      if (!MusicScrapeFieldSelection._isPlaceholderArtist(
        _localTrack.artistName,
      ))
        _localTrack.artistName,
      if (_localTrack.format.isNotEmpty) _localTrack.format.toUpperCase(),
      if ((_localTrack.durationSeconds ?? 0) > 0) _localTrack.durationText,
    ];
    return parts.join(' · ');
  }

  int _availableFieldCount(MusicScrapeCandidate candidate) {
    var count = 0;
    if (MusicScrapeFieldSelection._hasText(candidate.coverUrl)) count++;
    if (MusicScrapeFieldSelection._hasText(candidate.title)) count++;
    if (!MusicScrapeFieldSelection._isPlaceholderArtist(candidate.artistName)) {
      count++;
    }
    if (!MusicScrapeFieldSelection._isPlaceholderAlbum(candidate.albumTitle)) {
      count++;
    }
    if (candidate.releaseDate != null) count++;
    if (MusicScrapeFieldSelection._hasText(candidate.genre)) count++;
    if (candidate.trackNumber != null || candidate.discNumber != null) count++;
    if (_activeLyrics?.bestLyrics?.isNotEmpty ?? false) count++;
    return count;
  }

  String _formatTrackDisc(int? trackNo, int? discNo) {
    final parts = <String>[
      if (discNo != null) 'Disc $discNo',
      if (trackNo != null) 'Track #$trackNo',
    ];
    return parts.join(' · ');
  }

  String _extractHostLabel(String url) {
    final uri = Uri.tryParse(url);
    return uri?.host.isNotEmpty == true ? uri!.host : url;
  }

  String _lyricsPreviewExcerpt(String raw) {
    final lines = raw
        .split(RegExp(r'\r?\n'))
        .map(
          (line) =>
              line.replaceAll(RegExp(r'\[\d+:\d+(?:[.:]\d+)?\]'), '').trim(),
        )
        .where((line) => line.isNotEmpty)
        .take(2)
        .toList(growable: false);
    return lines.join(' / ');
  }

  bool _isDurationClose(MusicScrapeCandidate candidate) {
    final local = _localTrack.durationSeconds;
    final remote = candidate.durationSeconds;
    if (local == null || remote == null || local <= 0 || remote <= 0) {
      return false;
    }
    return (local - remote).abs() <= 3;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final selected = _selectedCandidate;

    return MetadataMatchModalShell(
      title: l10n.musicMatchTitle,
      targetSummary: _targetSummary(),
      queryController: _queryController,
      searchHint: l10n.musicMatchSearchHint,
      auxField: MetadataMatchAuxFieldConfig(
        controller: _artistController,
        chipLabel: l10n.musicMatchAuxArtist,
        hintText: l10n.musicMatchArtistHint,
        inlineWidth: 184,
        maxLength: 120,
      ),
      providers: [
        for (final key in _providerFilters)
          MetadataMatchProviderOption(
            id: key,
            label: _providerLabel(l10n, key),
          ),
      ],
      selectedProviderId: _providerFilter,
      onProviderSelected: (key) {
        if (_providerFilter == key) return;
        setState(() => _providerFilter = key);
        unawaited(_runSearch());
      },
      searching: _searching,
      applying: _applying,
      candidateCount: _candidates.length,
      hasSelectedCandidate: selected != null,
      selectedIndex: _selectedIndex,
      onSearch: () => unawaited(_runSearch(useServerGuess: false)),
      onClose: () => closeMetadataMatchModal(context),
      onMoveSelection: (nextIndex) {
        if (nextIndex >= 0 && nextIndex < _candidates.length) {
          _selectCandidate(_candidates[nextIndex]);
        }
      },
      compactStep: _compactStep,
      onCompactStepChanged: (step) => setState(() => _compactStep = step),
      errorMessage: _errorMessage,
      configRequired: _configRequired,
      canOpenConfigCenter: canOpenMetadataConfigCenter(ref),
      onOpenConfigCenter: () => openMetadataConfigCenter(context),
      emptyTitle: l10n.musicMatchNoResultsHint,
      emptyIcon: DesktopIcons.music,
      searchingMessage: l10n.readerMatchMetadataSearching,
      footerHint: l10n.musicMatchFooterHint,
      applyLabel:
          _selection.selectedCount > 0
              ? '${l10n.readerMatchMetadataApply} (${_selection.selectedCount})'
              : l10n.readerMatchMetadataApply,
      canApply: selected != null && _selection.hasAnySelected && !_applying,
      onApply: () => unawaited(_applySelected()),
      candidateListBuilder:
          (ctx, palette, switchOnTap) =>
              _buildCandidateList(ctx, l10n, palette, switchOnTap: switchOnTap),
      inspectorBuilder:
          (ctx, palette, compact) =>
              _buildInspector(ctx, l10n, palette, compact: compact),
    );
  }

  Widget _buildCandidateList(
    BuildContext context,
    AppLocalizations l10n,
    MetadataMatchPalette palette, {
    required bool switchOnTap,
  }) {
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(
        palette.isDesktop ? 10 : 12,
        10,
        palette.isDesktop ? 10 : 12,
        14,
      ),
      itemCount: _candidates.length,
      separatorBuilder: (_, _) => const SizedBox(height: 5),
      itemBuilder: (context, index) {
        final candidate = _candidates[index];
        final isSelected =
            _selectedCandidate != null &&
            _selectedCandidate!.provider == candidate.provider &&
            _selectedCandidate!.externalId == candidate.externalId;
        final subtitleParts = <String>[
          if (!MusicScrapeFieldSelection._isPlaceholderArtist(
            candidate.artistName,
          ))
            candidate.artistName,
          if (!MusicScrapeFieldSelection._isPlaceholderAlbum(
            candidate.albumTitle,
          ))
            candidate.albumTitle,
        ];
        final metaParts = <String>[
          if (candidate.releaseText != null) candidate.releaseText!,
          if ((candidate.durationSeconds ?? 0) > 0) candidate.durationText,
          if (candidate.provider.isNotEmpty) candidate.provider,
        ];
        final score = candidate.score;
        return MetadataMatchCandidateTile(
          palette: palette,
          selected: isSelected,
          title: candidate.title,
          badgeText: score == null ? null : '$score%',
          badgeHighlight: (score ?? 0) >= 80,
          subtitle: subtitleParts.join(' · '),
          metaLine: metaParts.join(' · '),
          leading: MetadataMatchProxiedImage(
            seed: '${candidate.provider}:${candidate.externalId}',
            title: candidate.title,
            imageUrl: candidate.coverUrl,
            fetcher: _fetchCoverPreview,
            width: 48,
            height: 48,
            borderRadius: 8,
            isDark: palette.isDark,
            fallbackIcon: DesktopIcons.music,
          ),
          onTap:
              () => _selectCandidate(
                candidate,
                openInspectorInCompact: switchOnTap,
              ),
        );
      },
    );
  }

  Widget _buildInspector(
    BuildContext context,
    AppLocalizations l10n,
    MetadataMatchPalette palette, {
    required bool compact,
  }) {
    final candidate = _selectedCandidate;
    if (candidate == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(DesktopIcons.music, size: 30, color: palette.text3),
              const SizedBox(height: 12),
              Text(
                l10n.musicMatchSelectCandidateHint,
                textAlign: TextAlign.center,
                style: palette.captionStyle.copyWith(color: palette.text3),
              ),
            ],
          ),
        ),
      );
    }

    final padH = compact ? 16.0 : 24.0;
    final availableTotal = _availableFieldCount(candidate);
    final durationClose = _isDurationClose(candidate);
    final localHasCover = _localTrack.coverUrl?.trim().isNotEmpty ?? false;
    final localArtistEmpty = MusicScrapeFieldSelection._isPlaceholderArtist(
      _localTrack.artistName,
    );
    final localAlbumEmpty = MusicScrapeFieldSelection._isPlaceholderAlbum(
      _localTrack.albumTitle,
    );
    final localLyricsEmpty = _localTrack.lyricsRaw?.trim().isEmpty ?? true;
    final candidateTrackDisc = _formatTrackDisc(
      candidate.trackNumber,
      candidate.discNumber,
    );
    final localTrackDisc = _formatTrackDisc(
      _localTrack.trackNumber,
      _localTrack.discNumber,
    );

    return ListView(
      padding: EdgeInsets.fromLTRB(padH, compact ? 14 : 20, padH, 24),
      children: [
        // 顶部画册级曲目信息头（1:1 专辑封面 + 标题/艺人/专辑/时长贴合徽标）
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MetadataMatchProxiedImage(
              seed: '${candidate.provider}:${candidate.externalId}',
              title: candidate.title,
              imageUrl: candidate.coverUrl,
              fetcher: _fetchCoverPreview,
              width: compact ? 76 : 92,
              height: compact ? 76 : 92,
              borderRadius: 10,
              isDark: palette.isDark,
              fallbackIcon: DesktopIcons.music,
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
                  const SizedBox(height: 4),
                  Text(
                    candidate.artistName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: palette.bodyStyle.copyWith(color: palette.text2),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    [
                      if (!MusicScrapeFieldSelection._isPlaceholderAlbum(
                        candidate.albumTitle,
                      ))
                        candidate.albumTitle,
                      if (candidate.releaseText != null) candidate.releaseText!,
                      if (MusicScrapeFieldSelection._hasText(candidate.genre))
                        candidate.genre!,
                    ].join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: palette.captionStyle.copyWith(color: palette.text3),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _MetaTagPill(
                        palette: palette,
                        label:
                            candidate.score != null
                                ? '${candidate.provider} · ${candidate.score}%'
                                : candidate.provider,
                        highlight: (candidate.score ?? 0) >= 80,
                      ),
                      if ((candidate.durationSeconds ?? 0) > 0)
                        _MetaTagPill(
                          palette: palette,
                          label: candidate.durationText,
                          highlight: durationClose,
                        ),
                      if (candidateTrackDisc.isNotEmpty)
                        _MetaTagPill(
                          palette: palette,
                          label: candidateTrackDisc,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Divider(height: 1, color: palette.line),
        const SizedBox(height: 12),

        // 字段选择快捷条：已选 X / Y + 仅选空项 / 全选
        Row(
          children: [
            Text(
              l10n.readerMatchSelectedCount(
                _selection.selectedCount,
                availableTotal,
              ),
              style: palette.captionStyle.copyWith(
                color: palette.text2,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            _InlineTextAction(
              palette: palette,
              label: l10n.readerMatchSelectEmpty,
              onTap: () {
                setState(() {
                  _userToggledLyrics = true;
                  _userToggledAnyField = true;
                  _selection = MusicScrapeFieldSelection.defaultsFor(
                    _localTrack,
                    candidate,
                    lyrics: _activeLyrics,
                  );
                });
              },
            ),
            const SizedBox(width: 12),
            _InlineTextAction(
              palette: palette,
              label: l10n.readerMatchSelectAll,
              onTap: () {
                setState(() {
                  _userToggledLyrics = true;
                  _userToggledAnyField = true;
                  _selection = MusicScrapeFieldSelection.allAvailable(
                    candidate,
                    lyrics: _activeLyrics,
                  );
                });
              },
            ),
          ],
        ),
        const SizedBox(height: 8),

        if (MusicScrapeFieldSelection._hasText(candidate.coverUrl))
          MetadataMatchDiffFieldRow(
            palette: palette,
            label: l10n.musicMatchFieldCover,
            selected: _selection.cover,
            isFill: !localHasCover,
            fillLabel: l10n.readerMatchFieldFill,
            replaceLabel: l10n.readerMatchFieldReplace,
            candidatePreview: _extractHostLabel(candidate.coverUrl!),
            leadingMedia: MetadataMatchProxiedImage(
              seed: '${candidate.provider}:${candidate.externalId}:diff',
              title: candidate.title,
              imageUrl: candidate.coverUrl,
              fetcher: _fetchCoverPreview,
              width: 38,
              height: 38,
              borderRadius: 7,
              isDark: palette.isDark,
              fallbackIcon: DesktopIcons.music,
            ),
            onChanged:
                (value) => setState(() {
                  _userToggledAnyField = true;
                  _selection = _selection.copyWith(cover: value);
                }),
          ),

        if (MusicScrapeFieldSelection._hasText(candidate.title))
          MetadataMatchDiffFieldRow(
            palette: palette,
            label: l10n.musicFieldTitle,
            selected: _selection.title,
            isFill: _localTrack.title.trim().isEmpty,
            fillLabel: l10n.readerMatchFieldFill,
            replaceLabel: l10n.readerMatchFieldReplace,
            localPreview: l10n.metadataMatchLocalCurrent(_localTrack.title),
            candidatePreview: candidate.title,
            onChanged:
                (value) => setState(() {
                  _userToggledAnyField = true;
                  _selection = _selection.copyWith(title: value);
                }),
          ),

        if (!MusicScrapeFieldSelection._isPlaceholderArtist(
          candidate.artistName,
        ))
          MetadataMatchDiffFieldRow(
            palette: palette,
            label: l10n.musicFieldArtist,
            selected: _selection.artist,
            isFill: localArtistEmpty,
            fillLabel: l10n.readerMatchFieldFill,
            replaceLabel: l10n.readerMatchFieldReplace,
            localPreview:
                localArtistEmpty
                    ? null
                    : l10n.metadataMatchLocalCurrent(_localTrack.artistName),
            candidatePreview: candidate.artistName,
            onChanged:
                (value) => setState(() {
                  _userToggledAnyField = true;
                  _selection = _selection.copyWith(artist: value);
                }),
          ),

        if (!MusicScrapeFieldSelection._isPlaceholderAlbum(
          candidate.albumTitle,
        ))
          MetadataMatchDiffFieldRow(
            palette: palette,
            label: l10n.musicFieldAlbum,
            selected: _selection.album,
            isFill: localAlbumEmpty,
            fillLabel: l10n.readerMatchFieldFill,
            replaceLabel: l10n.readerMatchFieldReplace,
            localPreview:
                localAlbumEmpty
                    ? null
                    : l10n.metadataMatchLocalCurrent(_localTrack.albumTitle),
            candidatePreview: candidate.albumTitle,
            onChanged:
                (value) => setState(() {
                  _userToggledAnyField = true;
                  _selection = _selection.copyWith(album: value);
                }),
          ),

        if (candidate.releaseText != null)
          MetadataMatchDiffFieldRow(
            palette: palette,
            label: l10n.musicMatchFieldReleaseDate,
            selected: _selection.releaseDate,
            isFill: _localTrack.releaseDateText == null,
            fillLabel: l10n.readerMatchFieldFill,
            replaceLabel: l10n.readerMatchFieldReplace,
            localPreview:
                _localTrack.releaseDateText == null
                    ? null
                    : l10n.metadataMatchLocalCurrent(
                      _localTrack.releaseDateText!,
                    ),
            candidatePreview: candidate.releaseText!,
            mono: true,
            onChanged:
                (value) => setState(() {
                  _userToggledAnyField = true;
                  _selection = _selection.copyWith(releaseDate: value);
                }),
          ),

        if (MusicScrapeFieldSelection._hasText(candidate.genre))
          MetadataMatchDiffFieldRow(
            palette: palette,
            label: l10n.musicFieldGenre,
            selected: _selection.genre,
            isFill: !MusicScrapeFieldSelection._hasText(_localTrack.genre),
            fillLabel: l10n.readerMatchFieldFill,
            replaceLabel: l10n.readerMatchFieldReplace,
            localPreview:
                MusicScrapeFieldSelection._hasText(_localTrack.genre)
                    ? l10n.metadataMatchLocalCurrent(_localTrack.genre!)
                    : null,
            candidatePreview: candidate.genre!,
            onChanged:
                (value) => setState(() {
                  _userToggledAnyField = true;
                  _selection = _selection.copyWith(genre: value);
                }),
          ),

        if (candidateTrackDisc.isNotEmpty)
          MetadataMatchDiffFieldRow(
            palette: palette,
            label: l10n.musicMatchFieldTrackDisc,
            selected: _selection.trackDisc,
            isFill: localTrackDisc.isEmpty,
            fillLabel: l10n.readerMatchFieldFill,
            replaceLabel: l10n.readerMatchFieldReplace,
            localPreview:
                localTrackDisc.isEmpty
                    ? null
                    : l10n.metadataMatchLocalCurrent(localTrackDisc),
            candidatePreview: candidateTrackDisc,
            mono: true,
            onChanged:
                (value) => setState(() {
                  _userToggledAnyField = true;
                  _selection = _selection.copyWith(trackDisc: value);
                }),
          ),

        // LRCLIB 同步歌词区块（加载中 / 已匹配可勾选 / 未命中提示）
        if (_lyricsLoading)
          _LyricsStatusRow(
            palette: palette,
            label: l10n.musicMatchFieldLyrics,
            status: l10n.musicMatchLyricsLoading,
            loading: true,
          )
        else if (_activeLyrics?.bestLyrics?.isNotEmpty ?? false)
          MetadataMatchDiffFieldRow(
            palette: palette,
            label: l10n.musicMatchFieldLyrics,
            selected: _selection.lyrics,
            isFill: localLyricsEmpty,
            fillLabel: l10n.readerMatchFieldFill,
            replaceLabel: l10n.readerMatchFieldReplace,
            localPreview:
                localLyricsEmpty
                    ? null
                    : l10n.metadataMatchLocalCurrent(
                      _lyricsPreviewExcerpt(_localTrack.lyricsRaw!),
                    ),
            candidatePreview:
                '${_activeLyrics!.isSynced ? l10n.musicMatchLyricsSynced(_activeLyrics!.lineCount) : l10n.musicMatchLyricsPlain(_activeLyrics!.lineCount)}'
                ' · ${_lyricsPreviewExcerpt(_activeLyrics!.bestLyrics!)}',
            maxLines: 3,
            onChanged:
                (value) => setState(() {
                  _userToggledLyrics = true;
                  _userToggledAnyField = true;
                  _selection = _selection.copyWith(lyrics: value);
                }),
          )
        else
          _LyricsStatusRow(
            palette: palette,
            label: l10n.musicMatchFieldLyrics,
            status:
                _lyricsDisabled
                    ? l10n.musicMatchLyricsDisabled
                    : l10n.musicMatchLyricsNotFound,
            loading: false,
          ),
      ],
    );
  }
}

class _MetaTagPill extends StatelessWidget {
  const _MetaTagPill({
    required this.palette,
    required this.label,
    this.highlight = false,
  });

  final MetadataMatchPalette palette;
  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: highlight ? palette.accentSoft : palette.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: highlight ? palette.accentBorder : palette.line,
        ),
      ),
      child: Text(
        label,
        style: palette.nanoStyle.copyWith(
          color: highlight ? palette.accent : palette.text2,
          fontWeight: highlight ? FontWeight.w600 : FontWeight.w500,
        ),
      ),
    );
  }
}

class _InlineTextAction extends StatelessWidget {
  const _InlineTextAction({
    required this.palette,
    required this.label,
    required this.onTap,
  });

  final MetadataMatchPalette palette;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
            child: Text(
              label,
              style: palette.captionStyle.copyWith(
                color: palette.accent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LyricsStatusRow extends StatelessWidget {
  const _LyricsStatusRow({
    required this.palette,
    required this.label,
    required this.status,
    required this.loading,
  });

  final MetadataMatchPalette palette;
  final String label;
  final String status;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: Row(
        children: [
          Icon(
            loading ? Icons.hourglass_top_rounded : DesktopIcons.quote,
            size: 16,
            color: loading ? palette.accent : palette.text3,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: palette.rowTitleStyle.copyWith(color: palette.text2),
                ),
                const SizedBox(height: 2),
                Text(
                  status,
                  style: palette.nanoStyle.copyWith(color: palette.text3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
