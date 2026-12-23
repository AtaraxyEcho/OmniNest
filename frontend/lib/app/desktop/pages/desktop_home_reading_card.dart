part of 'desktop_home_sections.dart';

/// 在读卡（样例 `.reading-card`）。
class DesktopReadingCard extends ConsumerWidget {
  const DesktopReadingCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final dashboardAsync = ref.watch(readerDashboardProvider);
    final dashboard = dashboardAsync.asData?.value;
    final book =
        (dashboard?.continueReading.isNotEmpty ?? false)
            ? dashboard!.continueReading.first
            : (dashboard?.recentItems.isNotEmpty ?? false)
            ? dashboard!.recentItems.first
            : null;
    if (book == null && dashboardAsync.hasError) {
      return DesktopErrorView(
        message: errorReason(dashboardAsync.error!, l10n),
        onRetry: () => ref.invalidate(readerDashboardProvider),
        minHeightFactor: 0.22,
      );
    }
    final skeleton = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: skin.panel,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: skin.line),
      ),
      child: const Row(
        children: [
          SizedBox(
            width: 79,
            child: AspectRatio(
              aspectRatio: 2 / 3,
              child: DesktopSkeletonBox(radius: 5),
            ),
          ),
          SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                DesktopSkeletonBox(width: 100, height: 9),
                SizedBox(height: 8),
                DesktopSkeletonBox(width: 190, height: 22),
                SizedBox(height: 6),
                DesktopSkeletonBox(width: 110, height: 11),
                SizedBox(height: 12),
                DesktopSkeletonBox(height: 4, radius: 2),
                SizedBox(height: 14),
                DesktopSkeletonBox(width: 96, height: 28),
              ],
            ),
          ),
        ],
      ),
    );
    final Widget content;
    if (book == null) {
      content = DesktopEmpty(
        message: l10n.desktopHomeEmptyBook,
        icon: DesktopIcons.book,
        actionLabel: l10n.desktopOpenReader,
        onAction: () => context.go(DesktopRoutes.reader),
      );
    } else {
      final progress = normalizeReaderProgressFraction(book.progressPercent);
      final tone = DesktopPalette.bookToneFor(book.id);
      final solidSurface = LowPerfScope.isSolidSurface(context);
      final backdropActive = DesktopShellScope.isBackdropActive(context);
      final cardRadius = BorderRadius.circular(DesktopMetrics.radiusCard);
      final cardBody = DesktopHover(
        cursor: SystemMouseCursors.click,
        builder:
            (context, hovered) => GestureDetector(
              onTap: () => context.push(DesktopRoutes.bookDetail(book.id)),
              behavior: HitTestBehavior.opaque,
              child: DesktopSurfaceContext(
                onCardSurface: true,
                child: AnimatedContainer(
                  duration: MotionToken.reduced(context, MotionToken.normal),
                  curve: MotionToken.curve,
                  transform: Matrix4.translationValues(0, hovered ? -3 : 0, 0),
                  padding: const EdgeInsets.all(18),
                  decoration:
                      (!solidSurface && !skin.isDark && backdropActive)
                          ? skin
                              .cardDecorationFor(
                                solid: false,
                                backdropActive: true,
                                borderRadius: cardRadius,
                              )
                              .copyWith(
                                border: Border.all(
                                  color:
                                      hovered
                                          ? Colors.white.withValues(alpha: 0.78)
                                          : Colors.white.withValues(
                                            alpha: 0.46,
                                          ),
                                ),
                                boxShadow:
                                    hovered
                                        ? [
                                          BoxShadow(
                                            color: const Color(
                                              0xFF0A120E,
                                            ).withValues(alpha: 0.24),
                                            blurRadius: 28,
                                            offset: const Offset(0, 14),
                                            spreadRadius: -14,
                                          ),
                                        ]
                                        : null,
                              )
                          : BoxDecoration(
                            color:
                                hovered
                                    ? Color.lerp(
                                      skin.cardSurfaceFor(solid: solidSurface),
                                      skin.accent,
                                      0.03,
                                    )!
                                    : skin.cardSurfaceFor(solid: solidSurface),
                            borderRadius: cardRadius,
                            border: Border.all(
                              color: hovered ? skin.line2 : skin.line,
                            ),
                            boxShadow:
                                hovered
                                    ? [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: skin.isDark ? 0.35 : 0.10,
                                        ),
                                        blurRadius: 24,
                                        offset: const Offset(0, 12),
                                        spreadRadius: -10,
                                      ),
                                    ]
                                    : null,
                          ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      AnimatedContainer(
                        duration: DesktopMotion.of(context, DesktopMotion.soft),
                        curve: DesktopMotion.spring,
                        transform: Matrix4.translationValues(
                          0,
                          hovered ? -2 : 0,
                          0,
                        ),
                        width: 92,
                        child: AspectRatio(
                          aspectRatio: 2 / 3,
                          child:
                              book.hasCover
                                  ? DesktopCover(
                                    url: book.coverUrl,
                                    kind: DesktopCoverKind.reader,
                                    readerItemId: book.id,
                                    fallbackIcon: DesktopIcons.book,
                                    borderRadius: const BorderRadius.horizontal(
                                      left: Radius.circular(2),
                                      right: Radius.circular(5),
                                    ),
                                  )
                                  : DesktopPaperCover(
                                    title: book.title,
                                    author: book.authorName ?? '',
                                    tone: tone.tone,
                                    ink: tone.ink,
                                    compact: true,
                                  ),
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if ((book.currentChapterTitle ?? '').isNotEmpty)
                              Text(
                                l10n
                                    .desktopChapterLabel(
                                      book.currentChapterTitle!,
                                    )
                                    .toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: DesktopType.quietMicro(skin.text3),
                              ),
                            Padding(
                              padding: const EdgeInsets.only(top: 5),
                              child: Text(
                                book.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: DesktopType.quietCardTitle(skin.text),
                              ),
                            ),
                            if ((book.authorName ?? '').isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  book.authorName!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: DesktopType.quietLink(skin.text2),
                                ),
                              ),
                            Padding(
                              padding: const EdgeInsets.only(
                                top: 12,
                                bottom: 14,
                              ),
                              child: DesktopProgress(
                                fraction: progress,
                                label: l10n.desktopProgressPercent(
                                  (progress * 100).round(),
                                ),
                              ),
                            ),
                            DesktopButton(
                              label: l10n.desktopContinue,
                              icon: DesktopIcons.book,
                              variant: DesktopButtonVariant.soft,
                              onPressed:
                                  () => context.push(
                                    DesktopRoutes.bookDetail(book.id),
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
      );
      content =
          (!solidSurface && !skin.isDark && backdropActive)
              ? DesktopGlassSurface(
                borderRadius: cardRadius,
                blur: 22,
                saturation: 1.3,
                child: cardBody,
              )
              : cardBody;
    }
    return DesktopSkeletonSwitcher(
      regionId: 'home-reading-card',
      hasData: dashboard != null,
      loading: book == null && dashboardAsync.isLoading,
      skeleton: skeleton,
      child: content,
    );
  }
}
