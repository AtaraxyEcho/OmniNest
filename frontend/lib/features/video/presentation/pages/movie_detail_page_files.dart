part of 'movie_detail_page.dart';

/// 影片详情页文件信息、转码入口、播放版本与相似影片推荐。
class _FilesAndVersionsTab extends ConsumerStatefulWidget {
  const _FilesAndVersionsTab({
    required this.item,
    required this.onTranscode,
    required this.onPromote,
  });

  final MovieVideoItem item;
  final Future<void> Function() onTranscode;
  final Future<void> Function() onPromote;

  @override
  ConsumerState<_FilesAndVersionsTab> createState() =>
      _FilesAndVersionsTabState();
}

class _FilesAndVersionsTabState extends ConsumerState<_FilesAndVersionsTab> {
  bool _transcoding = false;
  bool _promoting = false;

  Future<void> _handleTranscode() async {
    if (_transcoding) {
      return;
    }
    setState(() => _transcoding = true);
    try {
      await widget.onTranscode();
    } finally {
      if (mounted) {
        setState(() => _transcoding = false);
      }
    }
  }

  Future<void> _handlePromote() async {
    if (_promoting) {
      return;
    }
    setState(() => _promoting = true);
    try {
      await widget.onPromote();
    } finally {
      if (mounted) {
        setState(() => _promoting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final permissions =
        ref.watch(authSessionProvider).value?.user?.permissions ??
        const <String>{};
    final filesAsync = ref.watch(movieItemFilesProvider(item.id));
    final versionsAsync = ref.watch(movieVersionsProvider(item.id));
    final versions = versionsAsync.asData?.value ?? const <MovieVideoItem>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              Text(
                l10n.videoInfoStorageSource,
                style: TextStyle(
                  fontSize: AppTypography.labelSmall,
                  color: env.inkMuted,
                ),
              ),
              const SizedBox(width: 8),
              MovieSourceBadge(storageSourceKind: item.storageSourceKind),
            ],
          ),
        ),
        filesAsync.when(
          loading: () => const Center(child: AppLoading()),
          error:
              (error, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    movieErrorMessage(error, l10n),
                    style: TextStyle(
                      fontSize: AppTypography.bodyMedium,
                      color: env.statusDanger,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _ActionChipButton(
                    icon: Icons.refresh_rounded,
                    label: l10n.commonRetry,
                    onTap:
                        () => ref.invalidate(movieItemFilesProvider(item.id)),
                  ),
                ],
              ),
          data: (result) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (result.files.isEmpty)
                  Text(
                    l10n.desktopSeriesFilesEmpty,
                    style: TextStyle(
                      fontSize: AppTypography.bodyMedium,
                      color: env.inkMuted,
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: env.surfaceGlass,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: env.line10),
                    ),
                    child: Column(
                      children: [
                        for (var i = 0; i < result.files.length; i++) ...[
                          if (i > 0) Divider(height: 1, color: env.line07),
                          _FileRow(file: result.files[i]),
                        ],
                      ],
                    ),
                  ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: env.surfaceGlass,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: env.line10),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.isExternalSource
                                  ? l10n.videoInfoStorageSource
                                  : l10n.desktopMoviesTranscoding,
                              style: TextStyle(
                                fontSize: AppTypography.titleSmall,
                                fontWeight: FontWeight.w600,
                                color: env.ink,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              item.isExternalSource
                                  ? l10n.videoExternalTranscodeHint
                                  : result.transcodingEnabled
                                  ? l10n
                                      .desktopMoviesTranscodingEnabledDescription
                                  : l10n
                                      .desktopMoviesTranscodingDisabledDescription,
                              style: TextStyle(
                                fontSize: AppTypography.bodySmall,
                                color: env.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      if (item.isExternalSource)
                        FilledButton.tonal(
                          onPressed: _promoting ? null : _handlePromote,
                          style: FilledButton.styleFrom(
                            backgroundColor: env.actionFill,
                            foregroundColor: env.actionFillInk,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            _promoting
                                ? '…'
                                : externalPromoteActionLabel(
                                  l10n,
                                  item,
                                  permissions,
                                ),
                          ),
                        )
                      else if (result.transcodingEnabled)
                        FilledButton.tonal(
                          onPressed: _transcoding ? null : _handleTranscode,
                          style: FilledButton.styleFrom(
                            backgroundColor: env.actionFill,
                            foregroundColor: env.actionFillInk,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(_transcoding ? '…' : l10n.videoTranscode),
                        )
                      else
                        Text(
                          l10n.desktopMoviesTranscodeAdminManaged,
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            fontSize: AppTypography.labelSmall,
                            fontWeight: FontWeight.w600,
                            color: env.inkMuted,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
        if (versions.length > 1) ...[
          const SizedBox(height: 20),
          MobileEnvSectionHeader(title: l10n.videoDetailTabVersions),
          const SizedBox(height: 10),
          for (final version in versions)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _VersionTile(
                version: version,
                isActive: version.id == item.id,
                onPlay: () {
                  final router = GoRouter.of(context);
                  final route = moviePlayRoute(version.id);
                  Navigator.of(context).pop();
                  router.push(route);
                },
              ),
            ),
        ],
      ],
    );
  }
}

class _FileRow extends StatelessWidget {
  const _FileRow({required this.file});

  final MovieVideoFile file;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final resolution =
        file.resolutionWidth != null && file.resolutionHeight != null
            ? '${file.resolutionWidth}×${file.resolutionHeight}'
            : null;
    final details = [
      file.primary
          ? l10n.desktopMoviesPrimaryFile
          : l10n.desktopMoviesAlternateFile,
      if ((file.videoCodec ?? '').trim().isNotEmpty) file.videoCodec!.trim(),
      if ((file.audioCodec ?? '').trim().isNotEmpty) file.audioCodec!.trim(),
      if (resolution != null) resolution,
      if ((file.containerFormat ?? '').trim().isNotEmpty)
        file.containerFormat!.trim(),
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  file.fileName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.bodyLarge,
                    fontWeight: FontWeight.w600,
                    color: env.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  details,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.bodySmall,
                    color: env.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatFileSize(file.sizeBytes),
                style: TextStyle(
                  fontFamily: AppTypography.monoFamily,
                  fontFamilyFallback: AppTypography.monoFamilyFallback,
                  fontSize: AppTypography.bodySmall,
                  color: env.ink,
                ),
              ),
              if (file.primary) ...[
                const SizedBox(height: 4),
                _MetaBadge(
                  label: l10n.desktopMoviesPrimaryFile,
                  foreground: env.accentInk,
                  background: env.accentInk.withValues(alpha: 0.12),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _VersionTile extends StatelessWidget {
  const _VersionTile({
    required this.version,
    required this.isActive,
    required this.onPlay,
  });

  final MovieVideoItem version;
  final bool isActive;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final label = version.versionLabel ?? l10n.videoRedesignOriginalVersion;
    final meta = [
      if (version.videoCodec != null && version.videoCodec!.trim().isNotEmpty)
        version.videoCodec!.trim().toUpperCase(),
      if (version.containerFormat != null &&
          version.containerFormat!.trim().isNotEmpty)
        version.containerFormat!.trim().toLowerCase(),
      if (version.resolutionHeight != null && version.resolutionHeight! > 0)
        '${version.resolutionHeight}p',
    ].join(' · ');

    return MobilePressable(
      onTap: onPlay,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color:
              isActive
                  ? env.accentInk.withValues(alpha: 0.10)
                  : env.surfaceGlass,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color:
                isActive ? env.accentInk.withValues(alpha: 0.45) : env.line10,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: AppTypography.bodyLarge,
                      fontWeight: FontWeight.w600,
                      color: env.ink,
                    ),
                  ),
                  if (meta.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      meta,
                      style: TextStyle(
                        fontFamily: AppTypography.monoFamily,
                        fontFamilyFallback: AppTypography.monoFamilyFallback,
                        fontSize: AppTypography.bodySmall,
                        color: env.inkMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Icon(
              Icons.play_circle_outline_rounded,
              size: 22,
              color: isActive ? env.accentInk : env.inkMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _RelatedMoviesRail extends StatelessWidget {
  const _RelatedMoviesRail({required this.title, required this.items});

  final String title;
  final List<MovieVideoItem> items;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.desktopMoviesYouMayAlsoLike.toUpperCase(),
          style: TextStyle(
            fontSize: AppTypography.labelSmall,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.4,
            color: env.inkMuted,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          title,
          style: TextStyle(
            fontFamily: AppTypography.serifFamily,
            fontFamilyFallback: AppTypography.serifFamilyFallback,
            fontSize: AppTypography.sectionHeadingLarge,
            color: env.ink,
          ),
        ),
        const SizedBox(height: 12),
        SampleRail(
          children: [
            for (final candidate in items)
              SamplePosterCard(
                imageUrl: candidate.posterImageUrl,
                title: candidate.title,
                subtitle: [
                  if (candidate.releaseDate != null)
                    '${candidate.releaseDate!.year}',
                  if (candidate.genres.isNotEmpty) candidate.genres.first,
                ].join(' · '),
                onTap: () => context.push(movieDetailRoute(candidate)),
              ),
          ],
        ),
      ],
    );
  }
}
