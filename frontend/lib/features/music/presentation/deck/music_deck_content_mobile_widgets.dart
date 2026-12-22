part of 'music_deck_content.dart';

/// 原型 `.mx-sect-head`：10px 眉标 + 24px 衬线标题 + 右端弱动作。
class _MusicSectionHeader extends StatelessWidget {
  const _MusicSectionHeader({
    required this.eyebrow,
    required this.title,
    this.action,
  });

  final String eyebrow;
  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          eyebrow.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: context.env.groupLabelInk,
            fontSize: AppTypography.labelMicro,
            height: 1.45,
            letterSpacing: 1.4,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: AppTypography.serifFamily,
                  fontFamilyFallback: AppTypography.serifFamilyFallback,
                  color: context.env.ink,
                  fontSize: AppTypography.headlineSmall,
                  height: 1.1,
                ),
              ),
            ),
            if (action != null) ...[const SizedBox(width: 8), action!],
          ],
        ),
      ],
    );
  }
}

class _MusicSectionAction extends StatelessWidget {
  const _MusicSectionAction({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Material(
      color: env.line07,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: env.ink,
                  fontSize: AppTypography.labelSmall,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 2),
              OmniIcon(icon: OmniIcons.chevron, size: 14, color: env.ink),
            ],
          ),
        ),
      ),
    );
  }
}

/// 原型 `.mu-album.mu-new`：虚线框 + 加号 + New playlist / 说明。
class _MusicNewPlaylistCard extends StatelessWidget {
  const _MusicNewPlaylistCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final dim = MediaQuery.sizeOf(context).width >= 700 ? 172.0 : 132.0;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        width: dim,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox.square(
              dimension: dim,
              child: CustomPaint(
                painter: _MusicDashedRRectPainter(
                  color: env.line25,
                  radius: 16,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    color: env.surfaceTint,
                  ),
                  alignment: Alignment.center,
                  child: OmniIcon(
                    icon: OmniIcons.plus,
                    size: 26,
                    color: env.inkMuted,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 9),
            Text(
              l10n.musicCreatePlaylist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: env.ink,
                fontSize: AppTypography.bodySmall,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              l10n.musicNewPlaylistHint,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: env.inkMuted,
                fontSize: AppTypography.labelFloor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 原型 `.mu-album`：140×140 r16 方封面 + 12px 标题 / 10px 副题。
class _MusicAlbumRailCard extends StatelessWidget {
  const _MusicAlbumRailCard({
    super.key,
    required this.imageUrl,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final String? imageUrl;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final dim = MediaQuery.sizeOf(context).width >= 700 ? 172.0 : 132.0;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        width: dim,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox.square(
              dimension: dim,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    MusicDeckArtwork(
                      title: title,
                      imageUrl: imageUrl,
                      borderRadius: 0,
                    ),
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.24),
                            ],
                            stops: const [0.45, 1],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 9),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.env.ink,
                // ignore: font_size_whitelist
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.env.inkMuted,
                fontSize: AppTypography.labelSmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 原型 `.mu-row`：50×50 r12 封面（当前曲目叠均衡器）+ 13/11 文案 + 时长 + 更多。
class _MusicUpNextRow extends StatelessWidget {
  const _MusicUpNextRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.duration,
    required this.isCurrent,
    required this.isPlaying,
    required this.onTap,
    required this.onMore,
  });

  final String title;
  final String subtitle;
  final String? imageUrl;
  final String duration;
  final bool isCurrent;
  final bool isPlaying;
  final VoidCallback onTap;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isCurrent ? env.surfaceTint : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        hoverColor: env.surfaceTint,
        highlightColor: env.surfaceTint,
        splashColor: env.surfaceTint,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 4, 6),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 50,
                child: Stack(
                  children: [
                    MusicDeckArtwork(
                      title: title,
                      imageUrl: imageUrl,
                      borderRadius: 12,
                    ),
                    if (isCurrent)
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.all(Radius.circular(12)),
                          ),
                          child: Center(
                            child: MusicPlayingBars(
                              size: 16,
                              barWidth: 3,
                              color: env.accent,
                              active: isPlaying,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color:
                            isCurrent
                                ? (env.brightness == Brightness.light
                                    ? env.accentInk
                                    : env.accent)
                                : env.ink,
                        fontSize: AppTypography.bodyMedium,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: env.inkMuted,
                        fontSize: AppTypography.labelSmall,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                duration,
                style: TextStyle(
                  color: env.inkMuted,
                  fontSize: AppTypography.labelSmall,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 4),
              SizedBox.square(
                dimension: 36,
                child: IconButton(
                  tooltip: AppLocalizations.of(context).coreMore,
                  onPressed: onMore,
                  padding: EdgeInsets.zero,
                  splashRadius: 18,
                  constraints: const BoxConstraints.tightFor(
                    width: 36,
                    height: 36,
                  ),
                  icon: OmniIcon(
                    icon: OmniIcons.more,
                    size: 18,
                    color: env.inkMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 托管「我喜欢」分区粉红渐变横幅卡（对齐原型 `.mu-fav-head`）。
class _HostedFavoritesBanner extends StatelessWidget {
  const _HostedFavoritesBanner({
    required this.title,
    required this.countLabel,
    required this.playLabel,
    required this.onPlay,
  });

  final String title;
  final String countLabel;
  final String playLabel;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                MusicChromeColors.favoriteBannerStart,
                env.brightness == Brightness.light
                    ? env.ink.withValues(alpha: 0.05)
                    : Colors.white.withValues(alpha: 0.05),
              ],
            ),
            border: Border.all(color: env.line09),
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      MusicChromeColors.favoriteBadgeStart,
                      MusicChromeColors.favoriteBadgeEnd,
                    ],
                  ),
                ),
                alignment: Alignment.center,
                child: const OmniIcon(
                  icon: OmniIcons.heart,
                  size: 22,
                  filled: true,
                  // polarity-stable
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: env.ink,
                        fontFamily: AppTypography.serifFamily,
                        fontFamilyFallback: AppTypography.serifFamilyFallback,
                        // ignore: font_size_whitelist
                        fontSize: 22,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      countLabel,
                      style: TextStyle(
                        color: env.inkMuted,
                        fontSize: AppTypography.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Semantics(
                button: true,
                enabled: onPlay != null,
                label: playLabel,
                child: Material(
                  color: onPlay != null ? env.accent : env.surfaceRaised,
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap:
                        onPlay == null
                            ? null
                            : () {
                              OmniHaptic.tap();
                              onPlay!();
                            },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          OmniIcon(
                            icon: OmniIcons.play,
                            size: 13,
                            filled: true,
                            color:
                                onPlay != null
                                    ? env.onAccentDeep
                                    : env.inkMuted,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            playLabel,
                            style: TextStyle(
                              color:
                                  onPlay != null
                                      ? env.onAccentDeep
                                      : env.inkMuted,
                              fontSize: AppTypography.bodySmall,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MusicDashedRRectPainter extends CustomPainter {
  const _MusicDashedRRectPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4;
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final next = (distance + 5.5).clamp(0.0, metric.length).toDouble();
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += 10;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MusicDashedRRectPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
