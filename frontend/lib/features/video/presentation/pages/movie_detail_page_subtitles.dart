part of 'movie_detail_page.dart';

/// 影片详情页字幕管理页签：轨道列表、上传 `.srt`/`.vtt` 语言选择器、外挂字幕删除与演员头像。
class _SubtitlesTab extends ConsumerWidget {
  const _SubtitlesTab({
    required this.item,
    required this.uploading,
    required this.deletingTrackId,
    required this.onUpload,
    required this.onDelete,
  });

  final MovieVideoItem item;
  final bool uploading;
  final String? deletingTrackId;
  final VoidCallback onUpload;
  final Future<void> Function(SubtitleTrack track) onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final canManage =
        ref.watch(userCapabilitiesProvider).canManageMediaLibrary ||
        item.writable;
    final tracksAsync = ref.watch(movieSubtitlesProvider(item.id));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (canManage) ...[
          Align(
            alignment: Alignment.centerRight,
            child: _ActionChipButton(
              icon: Icons.subtitles_outlined,
              label: l10n.videoDetailUploadSubtitle,
              busy: uploading,
              onTap: uploading ? null : onUpload,
            ),
          ),
          const SizedBox(height: 12),
        ],
        tracksAsync.when(
          loading: () => const Center(child: AppLoading()),
          error:
              (error, _) => Text(
                movieErrorMessage(error, l10n),
                style: TextStyle(
                  fontSize: AppTypography.bodyMedium,
                  color: env.statusDanger,
                ),
              ),
          data: (tracks) {
            if (tracks.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: env.surfaceGlass,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: env.line10),
                ),
                child: Text(
                  l10n.videoRedesignNoSubtitles,
                  style: TextStyle(
                    fontSize: AppTypography.bodyMedium,
                    color: env.inkMuted,
                  ),
                ),
              );
            }
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: env.surfaceGlass,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: env.line10),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < tracks.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: env.line07),
                    _SubtitleTrackRow(
                      track: tracks[i],
                      canDelete: canManage && !tracks[i].embedded,
                      deleting: deletingTrackId == tracks[i].id,
                      onDelete: () => unawaited(onDelete(tracks[i])),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _SubtitleTrackRow extends StatelessWidget {
  const _SubtitleTrackRow({
    required this.track,
    required this.canDelete,
    required this.deleting,
    required this.onDelete,
  });

  final SubtitleTrack track;
  final bool canDelete;
  final bool deleting;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final format = _formatOf(track.url) ?? track.kind.toUpperCase();
    final meta = [
      if (format.isNotEmpty) format,
      track.embedded
          ? l10n.videoRedesignSubtitleEmbedded
          : l10n.videoRedesignSubtitleExternal,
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
                  track.label,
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
          if (canDelete) ...[
            const SizedBox(width: 8),
            deleting
                ? Padding(
                  padding: const EdgeInsets.all(14),
                  child: Icon(
                    Icons.hourglass_top_rounded,
                    size: 18,
                    color: env.inkMuted,
                  ),
                )
                : MobileEnvInlineIconButton(
                  tooltip: l10n.videoDeleteSubtitleTooltip,
                  icon: Icons.delete_outline_rounded,
                  onTap: onDelete,
                ),
          ],
        ],
      ),
    );
  }

  static String? _formatOf(String? url) {
    if (url == null) {
      return null;
    }
    return RegExp(
      r'\.(vtt|srt|ass|ssa|ttml|sub)(?:\?|$)',
    ).firstMatch(url)?.group(1)?.toUpperCase();
  }
}

class _CastAvatar extends StatelessWidget {
  const _CastAvatar({required this.name, this.profileUrl, this.size = 40.0});

  final String name;
  final String? profileUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final url = profileUrl;
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: env.surfaceRaised,
        border: Border.all(color: env.line10),
      ),
      child:
          url != null && url.isNotEmpty
              ? MoviePosterImage(
                imageUrl: url,
                cacheKey: 'cast-$name',
                cacheWidth: 96,
                fallback: _CastInitials(name: name),
              )
              : _CastInitials(name: name),
    );
  }
}

class _CastInitials extends StatelessWidget {
  const _CastInitials({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final initial = name.isNotEmpty ? name.characters.first.toUpperCase() : '?';
    return Center(
      child: Text(
        initial,
        style: TextStyle(
          fontFamily: AppTypography.serifFamily,
          fontFamilyFallback: AppTypography.serifFamilyFallback,
          // ignore: font_size_whitelist
          fontSize: 20,
          fontWeight: FontWeight.w400,
          color: env.accentInk,
        ),
      ),
    );
  }
}
