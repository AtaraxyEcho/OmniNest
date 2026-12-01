part of 'movie_detail_page.dart';

/// 影片详情页管理入口：文件与字幕在详情内 BottomSheet 展开。
class _DetailToolsRow extends StatelessWidget {
  const _DetailToolsRow({required this.onFiles, required this.onSubtitles});

  final VoidCallback onFiles;
  final VoidCallback onSubtitles;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _ActionChipButton(
            icon: Icons.folder_open_rounded,
            label: l10n.videoDetailTabFiles,
            onTap: onFiles,
          ),
          _ActionChipButton(
            icon: Icons.subtitles_rounded,
            label: l10n.desktopSeriesSubtitles,
            onTap: onSubtitles,
          ),
        ],
      ),
    );
  }
}

class _OverviewTab extends StatefulWidget {
  const _OverviewTab({
    required this.item,
    required this.canEdit,
    required this.scraped,
    required this.probing,
    required this.exporting,
    required this.onEdit,
    required this.onMatch,
    required this.onReprobe,
    required this.onExportNfo,
  });

  final MovieVideoItem item;
  final bool canEdit;
  final bool scraped;
  final bool probing;
  final bool exporting;
  final VoidCallback onEdit;
  final VoidCallback onMatch;
  final VoidCallback onReprobe;
  final VoidCallback onExportNfo;

  @override
  State<_OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<_OverviewTab> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final item = widget.item;
    final overview = (item.overview ?? '').trim();
    final synopsis =
        overview.isNotEmpty
            ? overview
            : (widget.scraped
                ? l10n.desktopMoviesNoOverview
                : l10n.desktopMoviesNoMetadataHint);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MobileEnvSectionHeader(title: l10n.videoOverviewLabel),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final style = TextStyle(
              fontSize: AppTypography.bodyLarge,
              height: 1.6,
              color: env.inkMuted,
            );
            final painter = TextPainter(
              text: TextSpan(text: synopsis, style: style),
              maxLines: 4,
              textDirection: Directionality.of(context),
              textScaler: MediaQuery.textScalerOf(context),
            )..layout(maxWidth: constraints.maxWidth);
            final canExpand = widget.scraped && painter.didExceedMaxLines;
            return Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: env.surfaceGlass,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: env.line10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    synopsis,
                    maxLines: _expanded ? null : 4,
                    overflow:
                        _expanded
                            ? TextOverflow.visible
                            : TextOverflow.ellipsis,
                    style: style,
                  ),
                  if (canExpand) ...[
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () => setState(() => _expanded = !_expanded),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          _expanded
                              ? l10n.desktopMoviesShowLess
                              : l10n.desktopMoviesReadMore,
                          style: TextStyle(
                            fontSize: AppTypography.bodySmall,
                            fontWeight: FontWeight.w600,
                            color: env.accentInk,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
        if (widget.canEdit) ...[
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _ActionChipButton(
                icon: Icons.edit_outlined,
                label: l10n.desktopMoviesEditDetails,
                onTap: widget.onEdit,
              ),
              _ActionChipButton(
                icon: Icons.auto_awesome_outlined,
                label:
                    widget.scraped
                        ? l10n.desktopMoviesRematchMetadata
                        : l10n.desktopMoviesMatchMetadata,
                onTap: widget.onMatch,
              ),
              _ActionChipButton(
                icon: Icons.refresh_rounded,
                label: l10n.desktopMoviesReprobe,
                busy: widget.probing,
                onTap: widget.probing ? null : widget.onReprobe,
              ),
              _ActionChipButton(
                icon: Icons.download_outlined,
                label: l10n.desktopMoviesExportNfo,
                busy: widget.exporting,
                onTap: widget.exporting ? null : widget.onExportNfo,
              ),
            ],
          ),
        ],
        const SizedBox(height: 22),
        MobileEnvSectionHeader(title: l10n.desktopMoviesCastCrew),
        const SizedBox(height: 10),
        _CastAndCrewGrid(item: item),
        const SizedBox(height: 22),
        MobileEnvSectionHeader(title: l10n.desktopBookDetails),
        const SizedBox(height: 10),
        _TechSpecCard(item: item),
      ],
    );
  }
}

class _ActionChipButton extends StatelessWidget {
  const _ActionChipButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.busy = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Material(
      color: env.surfaceGlass,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: env.line10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                busy ? Icons.hourglass_top_rounded : icon,
                size: 15,
                color: env.accentInk,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: AppTypography.bodySmall,
                  fontWeight: FontWeight.w600,
                  color: env.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CastAndCrewGrid extends StatelessWidget {
  const _CastAndCrewGrid({required this.item});

  final MovieVideoItem item;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final director =
        item.crewMembers
            .where(
              (member) => '${member.job} ${member.department}'
                  .toLowerCase()
                  .contains('director'),
            )
            .firstOrNull;
    final writer =
        item.crewMembers.where((member) {
          final text = '${member.job} ${member.department}'.toLowerCase();
          return text.contains('writer') || text.contains('screenplay');
        }).firstOrNull;

    final entries = <(String, String, String?)>[
      for (var i = 0; i < item.castMembers.length && i < 8; i++)
        (
          item.castMembers[i].name,
          item.castMembers[i].character?.trim().isNotEmpty == true
              ? item.castMembers[i].character!.trim()
              : (i == 0
                  ? l10n.desktopMoviesLead
                  : l10n.desktopMoviesCastMember),
          item.castMembers[i].profilePath,
        ),
      if (director != null && director.name.trim().isNotEmpty)
        (director.name, l10n.desktopMoviesDirector, director.profilePath),
      if (writer != null && writer.name.trim().isNotEmpty)
        (writer.name, l10n.desktopMoviesWriter, writer.profilePath),
    ];

    if (entries.isEmpty) {
      return Text(
        l10n.desktopMoviesNoCastCrew,
        style: TextStyle(
          fontSize: AppTypography.bodyMedium,
          color: env.inkMuted,
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 560 ? 3 : 2;
        const gap = 10.0;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final entry in entries)
              Container(
                width: width,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: env.surfaceGlass,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: env.line10),
                ),
                child: Row(
                  children: [
                    _CastAvatar(name: entry.$1, profileUrl: entry.$3),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.$1,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppTypography.bodyMedium,
                              fontWeight: FontWeight.w600,
                              color: env.ink,
                            ),
                          ),
                          Text(
                            entry.$2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppTypography.bodySmall,
                              color: env.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _TechSpecCard extends ConsumerWidget {
  const _TechSpecCard({required this.item});

  final MovieVideoItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final resolution =
        item.resolutionWidth != null && item.resolutionHeight != null
            ? '${item.resolutionWidth}×${item.resolutionHeight}'
            : null;
    final videoSpec = [
      if ((item.videoCodec ?? '').trim().isNotEmpty) item.videoCodec!.trim(),
      if (resolution != null) resolution,
      if ((item.containerFormat ?? '').trim().isNotEmpty)
        item.containerFormat!.trim(),
    ].join(' · ');
    final studio = (item.metadata['studio'] ?? '').toString().trim();
    final libraryName = (item.librarySourceName ?? '').trim();
    final visibilityLabel = switch (item.libraryVisibility) {
      'PUBLIC' || 'MEMBERS' => l10n.videoLibraryVisibilityMembers,
      'SELECTED' => l10n.videoLibraryVisibilitySelected,
      _ => l10n.videoLibraryVisibilityPrivate,
    };
    final subtitles = ref.watch(movieSubtitlesProvider(item.id)).asData?.value;

    final rows = <(String, String)>[
      (l10n.videoStudio, studio.isEmpty ? '—' : studio),
      (
        l10n.desktopMoviesDetailLibrary,
        libraryName.isEmpty ? l10n.filesLocalLibrary : libraryName,
      ),
      (l10n.desktopMoviesDetailVisibility, visibilityLabel),
      (l10n.videoVideo, videoSpec.isEmpty ? '—' : videoSpec),
      (
        l10n.videoAudio,
        (item.audioCodec ?? '').trim().isEmpty ? '—' : item.audioCodec!.trim(),
      ),
      (l10n.videoSubtitles, subtitles == null ? '—' : '${subtitles.length}'),
      (
        l10n.readerDetailAdded,
        item.updatedAt == null ? '—' : _formatSpecDate(item.updatedAt!),
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: env.surfaceGlass,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: env.line10),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 16, color: env.line07),
            Row(
              children: [
                SizedBox(
                  width: 96,
                  child: Text(
                    rows[i].$1,
                    style: TextStyle(
                      fontSize: AppTypography.bodySmall,
                      color: env.inkMuted,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    rows[i].$2,
                    textAlign: TextAlign.end,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppTypography.bodyMedium,
                      fontWeight: FontWeight.w500,
                      color: env.ink,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  static String _formatSpecDate(DateTime value) {
    final local = value.toLocal();
    String two(int part) => part.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)}';
  }
}

/// 影片详情加载态静态结构化骨架屏（无转圈指示器）。
class _MovieDetailSkeleton extends StatelessWidget {
  const _MovieDetailSkeleton({required this.onBack});

  final VoidCallback onBack;

  Widget _box(
    MobileEnvPalette env, {
    double? width,
    required double height,
    double radius = 12,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: env.surfaceRaised,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 36),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 210,
              color: env.surfaceRaised,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              alignment: Alignment.topLeft,
              child: MobileGlassIconButton(
                tooltip: l10n.videoDetailBack,
                vector: OmniIcons.chevronLeft,
                onPressed: onBack,
              ),
            ),
            MobileConstrainedContent(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _box(env, width: 108, height: 154, radius: 16),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _box(env, width: 96, height: 18, radius: 8),
                              const SizedBox(height: 10),
                              _box(env, height: 26, radius: 10),
                              const SizedBox(height: 8),
                              _box(env, width: 160, height: 16, radius: 8),
                              const SizedBox(height: 12),
                              _box(env, width: 120, height: 16, radius: 8),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    _box(env, height: 48, radius: 14),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(child: _box(env, height: 44, radius: 13)),
                        const SizedBox(width: 10),
                        Expanded(child: _box(env, height: 44, radius: 13)),
                      ],
                    ),
                    const SizedBox(height: 18),
                    _box(env, height: 72, radius: 18),
                    const SizedBox(height: 18),
                    _box(env, height: 112, radius: 18),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
