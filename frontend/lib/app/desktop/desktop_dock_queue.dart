part of 'desktop_dock.dart';

class _QueueBody extends ConsumerStatefulWidget {
  const _QueueBody({required this.chrome});

  final DesktopChromeGlassStyle chrome;

  @override
  ConsumerState<_QueueBody> createState() => _QueueBodyState();
}

class _QueueBodyState extends ConsumerState<_QueueBody> {
  final Set<String> _leavingKeys = <String>{};

  Future<void> _removeWithExit(String playableKey) async {
    if (_leavingKeys.contains(playableKey)) {
      return;
    }
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduced) {
      ref
          .read(musicCenterControllerProvider.notifier)
          .removeFromQueue(playableKey);
      return;
    }
    setState(() => _leavingKeys.add(playableKey));
    await Future<void>.delayed(DesktopMotion.queueRowLeave);
    if (!mounted) {
      return;
    }
    setState(() => _leavingKeys.remove(playableKey));
    ref
        .read(musicCenterControllerProvider.notifier)
        .removeFromQueue(playableKey);
  }

  @override
  Widget build(BuildContext context) {
    final chrome = widget.chrome;
    final l10n = AppLocalizations.of(context);
    final dockShadows =
        chrome.useGlass && chrome.lightInkOnDarkBackdrop
            ? DesktopCanvasTextTone.of(context).textShadows
            : null;
    final center = ref.watch(musicCenterControllerProvider).asData?.value;
    final queue = center?.playbackItems ?? const <MusicPlayableItem>[];
    final activeIndex = center?.playbackIndex ?? -1;
    final isPlaying = center?.isPlaying ?? false;
    final controller = ref.read(musicCenterControllerProvider.notifier);

    if (queue.isEmpty) {
      return DesktopEmpty(
        small: true,
        message: l10n.desktopDockQueueEmpty,
        icon: DesktopIcons.queue,
        actionLabel: l10n.desktopOpenMusic,
        onAction: () => desktopGo(context, DesktopRoutes.music),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: DesktopEyebrow(
                l10n.desktopDockNowPlaying,
                color: chrome.text3,
                shadows: dockShadows,
              ),
            ),
            if (queue.length > 1)
              DesktopLink(
                label: l10n.desktopDockClear,
                color: chrome.accent,
                shadows: dockShadows,
                trailing: false,
                onPressed: () async {
                  final confirmed = await showDesktopConfirm(
                    context,
                    title: l10n.musicQueueClear,
                    message: l10n.desktopDockQueueClearConfirm,
                    confirmLabel: l10n.desktopDockClear,
                    cancelLabel: l10n.desktopCancel,
                    destructive: true,
                  );
                  if (!confirmed || !context.mounted) {
                    return;
                  }
                  controller.clearQueue();
                  showDesktopToast(
                    context,
                    l10n.desktopToastQueueCleared,
                    icon: DesktopIcons.check,
                  );
                },
              ),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ReorderableListView.builder(
            padding: const EdgeInsets.only(bottom: 10),
            buildDefaultDragHandles: false,
            itemCount: queue.length,
            onReorderItem: (oldIndex, adjustedIndex) {
              final rawIndex =
                  adjustedIndex >= oldIndex ? adjustedIndex + 1 : adjustedIndex;
              controller.reorderQueue(oldIndex, rawIndex);
            },
            proxyDecorator:
                (child, index, animation) => Material(
                  color: Colors.transparent,
                  child: Opacity(
                    opacity: 0.85,
                    alwaysIncludeSemantics: true,
                    child: child,
                  ),
                ),
            itemBuilder: (context, index) {
              final item = queue[index];
              final track = item.track;
              final isCurrent = index == activeIndex;
              final leaving = _leavingKeys.contains(item.ref.playableKey);
              return ReorderableDelayedDragStartListener(
                key: ValueKey('desktop-queue-$index-${item.ref.playableKey}'),
                index: index,
                child: IgnorePointer(
                  ignoring: leaving,
                  child: AnimatedContainer(
                    duration: DesktopMotion.of(
                      context,
                      DesktopMotion.queueRowLeave,
                    ),
                    curve: DesktopMotion.ease,
                    transform: Matrix4.translationValues(
                      leaving ? 28 : 0,
                      0,
                      0,
                    ),
                    child: AnimatedOpacity(
                      duration: DesktopMotion.of(
                        context,
                        DesktopMotion.queueRowLeave,
                      ),
                      curve: DesktopMotion.ease,
                      opacity: leaving ? 0 : 1,
                      alwaysIncludeSemantics: true,
                      child: DesktopHover(
                        builder:
                            (context, hovered) => GestureDetector(
                              onTap: () => controller.playQueueIndex(index),
                              behavior: HitTestBehavior.opaque,
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 2),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      isCurrent
                                          ? chrome.accent.withValues(
                                            alpha: 0.14,
                                          )
                                          : hovered
                                          ? chrome.raise
                                          : chrome.raise.withValues(alpha: 0),
                                  borderRadius: BorderRadius.circular(
                                    DesktopMetrics.radiusButton,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      DesktopIcons.list,
                                      size: 14,
                                      color:
                                          hovered
                                              ? chrome.text3
                                              : chrome.text3.withValues(
                                                alpha: 0,
                                              ),
                                    ),
                                    const SizedBox(width: 10),
                                    SizedBox(
                                      width: 38,
                                      height: 38,
                                      child: DesktopCover(
                                        url:
                                            track.listCoverUrl ??
                                            track.coverUrl,
                                        kind: DesktopCoverKind.music,
                                        fallbackIcon: DesktopIcons.music,
                                        borderRadius: BorderRadius.circular(7),
                                        cacheKey: 'desktop-queue-${track.id}',
                                        iconSize: 16,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            track.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: DesktopType.denseStrong(
                                              isCurrent
                                                  ? chrome.accent
                                                  : chrome.text,
                                            ).copyWith(shadows: dockShadows),
                                          ),
                                          Text(
                                            track.artistName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: DesktopType.caption(
                                              chrome.text3,
                                            ).copyWith(shadows: dockShadows),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (isCurrent)
                                      isPlaying
                                          ? DesktopEqualizer(
                                            color: chrome.accent,
                                          )
                                          : Icon(
                                            DesktopIcons.play,
                                            size: 13,
                                            color: chrome.accent,
                                          )
                                    else
                                      AnimatedOpacity(
                                        duration: DesktopMotion.of(
                                          context,
                                          DesktopMotion.fast,
                                        ),
                                        opacity: hovered ? 1 : 0,
                                        alwaysIncludeSemantics: true,
                                        child: DesktopIconButton(
                                          icon: DesktopIcons.close,
                                          color: chrome.text3,
                                          size:
                                              DesktopMetrics
                                                  .iconButtonSmallSize,
                                          iconSize: 13,
                                          tooltip: l10n.desktopBookRemove,
                                          onPressed:
                                              () => _removeWithExit(
                                                item.ref.playableKey,
                                              ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: Text(
            l10n.desktopQueueHint,
            style: DesktopType.caption(
              chrome.text3,
            ).copyWith(shadows: dockShadows),
          ),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: EdgeInsets.only(
            bottom: DesktopMetrics.playerBarClearanceFor(
              MediaQuery.sizeOf(context).width,
            ),
          ),
          child: Center(
            child: DesktopLink(
              label: l10n.desktopOpenNowPlaying,
              color: chrome.accent,
              shadows: dockShadows,
              onPressed: () => desktopPush(context, DesktopRoutes.nowPlaying),
            ),
          ),
        ),
      ],
    );
  }
}
