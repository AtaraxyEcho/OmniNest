part of 'desktop_reader_page.dart';

/// 继续阅读大卡（样例 `.continue`）：135° 强调色渐变 + 右上暖色柔光球 +
/// 3D 倾斜纸面封面 + 章节眉标 + 衬线书名 + 引文 + 进度条。
class _ContinueCard extends StatelessWidget {
  const _ContinueCard({
    required this.item,
    required this.availableWidth,
    required this.onContinue,
    required this.onOpen,
  });

  final ReaderItem item;
  final double availableWidth;
  final ValueChanged<ReaderItem> onContinue;
  final ValueChanged<ReaderItem> onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    final useLightGlass = !solidSurface && !skin.isDark && backdropActive;
    final progress = normalizeReaderProgressPercent(item.progressPercent);
    final radius = BorderRadius.circular(DesktopMetrics.radiusHero);
    final startTone = Color.lerp(skin.panelSolid, skin.accent, 0.14)!;
    final card = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: useLightGlass ? null : skin.shadow,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Container(
          decoration:
              useLightGlass
                  ? skin.cardDecorationFor(
                    solid: false,
                    backdropActive: true,
                    borderRadius: radius,
                  )
                  : BoxDecoration(
                    // 对齐样例 desktop.css:401 `.continue`：135° 强调色混入 panel-solid 到 panel。
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [startTone, skin.panel],
                    ),
                    borderRadius: radius,
                    border: Border.all(color: skin.line2),
                  ),
          child: DesktopSurfaceContext(
            onCardSurface: true,
            child: Stack(
              children: [
                // 样例 desktop.css:402 `.continue::before` 右上暖色柔光球。
                Positioned(
                  right: -60,
                  top: -60,
                  width: 300,
                  height: 300,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            skin.warm.withValues(alpha: 0.25),
                            skin.warm.withValues(alpha: 0.0),
                          ],
                          stops: const [0.0, 0.65],
                        ),
                      ),
                    ),
                  ),
                ),
                Center(
                  child: Builder(
                    builder: (context) {
                      final maxW = availableWidth;
                      final compact = maxW < 520;
                      final medium = !compact && maxW < 680;
                      final padH = compact ? 24.0 : (medium ? 30.0 : 44.0);
                      final padV = compact ? 24.0 : (medium ? 26.0 : 36.0);
                      final coverBoxWidth = medium ? 168.0 : 220.0;
                      final coverW = compact ? 150.0 : (medium ? 152.0 : 200.0);
                      final coverH = coverW * 1.5;
                      final gap = medium ? 26.0 : 44.0;
                      return Padding(
                        padding: EdgeInsets.fromLTRB(padH, padV, padH, padV),
                        child: DesktopHover(
                          builder: (context, hovered) {
                            final book = SizedBox(
                              width: coverW,
                              height: coverH,
                              child: DesktopBookTilt(
                                restY: -18,
                                restX: 3,
                                hoverY: -6,
                                hoverX: 0,
                                hoverLift: -6,
                                hoveredOverride: hovered,
                                child: _BookCover(
                                  item: item,
                                  large: true,
                                  hoveredOverride: hovered,
                                ),
                              ),
                            );
                            final copy = Column(
                              crossAxisAlignment:
                                  compact
                                      ? CrossAxisAlignment.center
                                      : CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  (item.currentChapterTitle == null
                                          ? l10n.desktopReaderContinue
                                          : '${l10n.desktopReaderContinue} · ${item.currentChapterTitle}')
                                      .toUpperCase(),
                                  textAlign:
                                      compact
                                          ? TextAlign.center
                                          : TextAlign.start,
                                  style: DesktopType.eyebrow(
                                    skin.isDark ? skin.text3 : skin.text2,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  item.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign:
                                      compact
                                          ? TextAlign.center
                                          : TextAlign.start,
                                  style: DesktopType.displayXl(
                                    skin.text,
                                    MediaQuery.sizeOf(context).width,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  item.authorName ?? '',
                                  textAlign:
                                      compact
                                          ? TextAlign.center
                                          : TextAlign.start,
                                  style: DesktopType.body(skin.text2),
                                ),
                                if ((item.description ?? '').isNotEmpty) ...[
                                  const SizedBox(height: 20),
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 520,
                                    ),
                                    child: Text(
                                      item.description!,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign:
                                          compact
                                              ? TextAlign.center
                                              : TextAlign.start,
                                      style: DesktopType.quote(skin.text),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 18),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Container(
                                        height: 6,
                                        decoration: BoxDecoration(
                                          color: skin.raise3,
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        alignment: Alignment.centerLeft,
                                        child: FractionallySizedBox(
                                          widthFactor: (progress / 100).clamp(
                                            0.0,
                                            1.0,
                                          ),
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: skin.accent,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Text(
                                      '${progress.round()}%',
                                      style: DesktopType.numeric(skin.text3),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 22),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 10,
                                  alignment:
                                      compact
                                          ? WrapAlignment.center
                                          : WrapAlignment.start,
                                  children: [
                                    DesktopButton(
                                      key: const ValueKey<String>(
                                        'desktop-reader-continue',
                                      ),
                                      label: l10n.desktopReaderContinueAction,
                                      icon: DesktopIcons.book,
                                      variant: DesktopButtonVariant.primary,
                                      large: true,
                                      onPressed: () => onContinue(item),
                                    ),
                                    DesktopButton(
                                      key: const ValueKey<String>(
                                        'desktop-reader-book-page',
                                      ),
                                      label: l10n.desktopReaderBookPage,
                                      icon: DesktopIcons.info,
                                      variant: DesktopButtonVariant.soft,
                                      large: true,
                                      onPressed: () => onOpen(item),
                                    ),
                                  ],
                                ),
                              ],
                            );
                            if (compact) {
                              return Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  book,
                                  const SizedBox(height: 22),
                                  copy,
                                ],
                              );
                            }
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                SizedBox(
                                  width: coverBoxWidth,
                                  child: Center(child: book),
                                ),
                                SizedBox(width: gap),
                                Expanded(child: copy),
                              ],
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return useLightGlass
        ? DesktopGlassSurface(
          borderRadius: radius,
          blur: 24,
          saturation: 1.3,
          child: card,
        )
        : card;
  }
}
