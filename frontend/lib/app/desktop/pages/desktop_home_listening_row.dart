part of 'desktop_home_sections.dart';

/// 音乐专辑格（样例 `.album-row` + `.album`）。
class DesktopListeningRow extends ConsumerWidget {
  const DesktopListeningRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = DesktopSkin.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final l10n = AppLocalizations.of(context);
    final snapshotAsync = ref.watch(musicPortalSnapshotProvider);
    final snapshot = snapshotAsync.asData?.value;
    final tracks = snapshot?.recentTracks ?? const <MusicPortalTrack>[];
    if (snapshot == null && snapshotAsync.hasError) {
      return DesktopErrorView(
        message: errorReason(snapshotAsync.error!, l10n),
        onRetry: () => ref.invalidate(musicPortalSnapshotProvider),
        minHeightFactor: 0.22,
      );
    }
    final skeleton = LayoutBuilder(
      builder: (context, constraints) {
        const gap = 16.0;
        final count = constraints.maxWidth < 420 ? 3 : 4;
        final side = (constraints.maxWidth - gap * (count - 1)) / count;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (var index = 0; index < count; index++)
              SizedBox(
                width: side,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AspectRatio(
                      aspectRatio: 1,
                      child: DesktopSkeletonBox(radius: 14, index: index * 3),
                    ),
                    const SizedBox(height: 10),
                    FractionallySizedBox(
                      widthFactor: 0.72,
                      alignment: Alignment.centerLeft,
                      child: DesktopSkeletonBox(
                        height: 12,
                        index: index * 3 + 1,
                      ),
                    ),
                    const SizedBox(height: 5),
                    FractionallySizedBox(
                      widthFactor: 0.48,
                      alignment: Alignment.centerLeft,
                      child: DesktopSkeletonBox(
                        height: 10,
                        index: index * 3 + 2,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
    final content =
        tracks.isEmpty
            ? DesktopEmpty(
              message: l10n.desktopHomeEmptyMusic,
              icon: DesktopIcons.music,
              actionLabel: l10n.desktopOpenMusic,
              onAction: () => context.go(DesktopRoutes.music),
            )
            : LayoutBuilder(
              builder: (context, constraints) {
                const gap = 14.0;
                final count = constraints.maxWidth < 420 ? 3 : 4;
                final side = (constraints.maxWidth - gap * (count - 1)) / count;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final track in tracks.take(count))
                      SizedBox(
                        width: side,
                        child: DesktopHover(
                          builder:
                              (context, hovered) => GestureDetector(
                                onTap:
                                    () => ref
                                        .read(musicPortalActionsProvider)
                                        .playTrackById(track.id),
                                onSecondaryTap:
                                    () => ref
                                        .read(desktopShellProvider.notifier)
                                        .showDetail(
                                          DesktopDetailData(
                                            id: 'track:${track.id}',
                                            kind: 'track',
                                            title: track.title,
                                            subtitle:
                                                '${track.artistName} · ${track.albumTitle}',
                                            imageUrl: track.coverUrl,
                                            squareArt: true,
                                            factsLabel: l10n.desktopNavMusic,
                                            primary: DesktopDetailAction(
                                              label: l10n.desktopPlay,
                                              icon: DesktopIcons.play,
                                              onPressed:
                                                  (ctx, r) => r
                                                      .read(
                                                        musicPortalActionsProvider,
                                                      )
                                                      .playTrackById(track.id),
                                            ),
                                          ),
                                        ),
                                child: AnimatedContainer(
                                  duration: DesktopMotion.of(
                                    context,
                                    DesktopMotion.soft,
                                  ),
                                  curve: DesktopMotion.ease,
                                  transform: Matrix4.translationValues(
                                    0,
                                    hovered ? -3 : 0,
                                    0,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      AspectRatio(
                                        aspectRatio: 1,
                                        child: AnimatedContainer(
                                          duration: DesktopMotion.of(
                                            context,
                                            DesktopMotion.soft,
                                          ),
                                          curve: DesktopMotion.ease,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              7,
                                            ),
                                            boxShadow:
                                                hovered
                                                    ? [
                                                      BoxShadow(
                                                        color: Colors.black
                                                            .withValues(
                                                              alpha:
                                                                  skin.isDark
                                                                      ? 0.45
                                                                      : 0.18,
                                                            ),
                                                        blurRadius: 24,
                                                        offset: const Offset(
                                                          0,
                                                          10,
                                                        ),
                                                        spreadRadius: -8,
                                                      ),
                                                    ]
                                                    : null,
                                          ),
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              7,
                                            ),
                                            child: Stack(
                                              fit: StackFit.expand,
                                              children: [
                                                AnimatedScale(
                                                  scale: hovered ? 1.04 : 1.0,
                                                  duration: DesktopMotion.of(
                                                    context,
                                                    DesktopMotion.dock,
                                                  ),
                                                  curve: DesktopMotion.ease,
                                                  child: DesktopCover(
                                                    url:
                                                        track.listCoverUrl ??
                                                        track.coverUrl,
                                                    kind:
                                                        DesktopCoverKind.music,
                                                    fallbackIcon:
                                                        DesktopIcons.music,
                                                    cacheKey:
                                                        'desktop-home-${track.id}',
                                                    cacheWidth: 360,
                                                    cacheHeight: 360,
                                                  ),
                                                ),
                                                Positioned(
                                                  right: 8,
                                                  bottom: 8,
                                                  child: IgnorePointer(
                                                    ignoring: !hovered,
                                                    child: AnimatedOpacity(
                                                      duration:
                                                          DesktopMotion.of(
                                                            context,
                                                            DesktopMotion.fast,
                                                          ),
                                                      opacity: hovered ? 1 : 0,
                                                      alwaysIncludeSemantics:
                                                          true,
                                                      child: AnimatedScale(
                                                        duration:
                                                            DesktopMotion.of(
                                                              context,
                                                              DesktopMotion
                                                                  .soft,
                                                            ),
                                                        curve:
                                                            DesktopMotion
                                                                .spring,
                                                        scale:
                                                            hovered ? 1.0 : 0.8,
                                                        child: Container(
                                                          width: 34,
                                                          height: 34,
                                                          decoration:
                                                              BoxDecoration(
                                                                color:
                                                                    skin.accent,
                                                                shape:
                                                                    BoxShape
                                                                        .circle,
                                                              ),
                                                          child: Icon(
                                                            DesktopIcons.play,
                                                            size: 15,
                                                            color:
                                                                skin.accentInk,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        track.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: DesktopType.quietLink(
                                          tone.text,
                                        ).copyWith(
                                          fontWeight: FontWeight.w500,
                                          shadows: tone.textShadows,
                                        ),
                                      ),
                                      Text(
                                        track.artistName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: DesktopType.quietMicro(
                                          tone.text3,
                                        ).copyWith(shadows: tone.textShadows),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                        ),
                      ),
                  ],
                );
              },
            );
    return DesktopSkeletonSwitcher(
      regionId: 'home-listening-row',
      hasData: snapshot != null,
      loading: snapshot == null && snapshotAsync.isLoading,
      skeleton: skeleton,
      child: content,
    );
  }
}
