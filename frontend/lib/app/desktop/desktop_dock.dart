import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop/widgets/desktop_glass.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/desktop/widgets/desktop_visualizer.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/music/music_portal.dart';

/// 右侧播放队列坞（严格对齐原型 `.dock`：Queue-only，280/304/344/372px）。
///
/// 关闭时宽度滑收至 0，动画期间隔离语义、指针与焦点，动画结束后卸载内部
/// `BackdropFilter(26)` 与子树以消除 GPU 浪费与 Windows `AXTree` 报错。
class DesktopDock extends ConsumerStatefulWidget {
  const DesktopDock({super.key});

  @override
  ConsumerState<DesktopDock> createState() => _DesktopDockState();
}

class _DesktopDockState extends ConsumerState<DesktopDock>
    with SingleTickerProviderStateMixin {
  late bool _mountedContent;
  late final AnimationController _contentSlide;
  Timer? _contentDelayTimer;
  bool? _lastOpen;

  @override
  void initState() {
    super.initState();
    _mountedContent = ref.read(desktopShellProvider.select((s) => s.dockOpen));
    _lastOpen = _mountedContent;
    _contentSlide = AnimationController(
      vsync: this,
      duration: DesktopMotion.dockContentSlide,
      value: _mountedContent ? 1 : 0,
    );
  }

  void _syncContentAnimation(BuildContext context, bool open) {
    if (_lastOpen == open) {
      return;
    }
    _lastOpen = open;
    _contentDelayTimer?.cancel();
    _contentDelayTimer = null;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _contentSlide.value = open ? 1 : 0;
      return;
    }
    if (open) {
      _contentSlide.value = 0;
      _contentDelayTimer = Timer(DesktopMotion.dockContentDelay, () {
        if (mounted && _lastOpen == true) {
          _contentSlide.forward();
        }
      });
    } else {
      _contentSlide.reverse();
    }
  }

  @override
  void dispose() {
    _contentDelayTimer?.cancel();
    _contentSlide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dockOpen = ref.watch(desktopShellProvider.select((s) => s.dockOpen));
    final queueCount = ref.watch(
      musicCenterControllerProvider.select(
        (async) => async.asData?.value.playbackItems.length ?? 0,
      ),
    );
    final controller = ref.read(desktopShellProvider.notifier);

    final dockWidth = DesktopMetrics.dockWidthFor(
      MediaQuery.sizeOf(context).width,
    );
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final chrome = DesktopChromeGlassStyle.resolve(
      context,
      solidSurface: solidSurface,
      backdropActive: backdropActive,
      isDock: true,
    );

    if (dockOpen && !_mountedContent) {
      _mountedContent = true;
    }
    // 同帧驱动内容滑入/淡出，消除 post-frame 晚一帧脱节。
    _syncContentAnimation(context, dockOpen);

    final innerContent =
        _mountedContent
            ? ClipRect(
              child: OverflowBox(
                alignment: Alignment.centerLeft,
                minWidth: dockWidth,
                maxWidth: dockWidth,
                child: AnimatedBuilder(
                  animation: _contentSlide,
                  builder: (context, child) {
                    final raw = _contentSlide.value.clamp(0.0, 1.0);
                    final closing =
                        _contentSlide.status == AnimationStatus.reverse;
                    // 展开 500ms 缓出滑入 + 前 350ms 淡入；关闭立即 0..350ms 缓出淡出 + 500ms 缓出滑出。
                    final t =
                        closing
                            ? DesktopMotion.ease.flipped.transform(raw)
                            : DesktopMotion.ease.transform(raw);
                    final fadeRaw =
                        closing
                            ? ((raw - 150 / 500) / (350 / 500)).clamp(0.0, 1.0)
                            : (raw / (350 / 500)).clamp(0.0, 1.0);
                    final fadeT =
                        closing
                            ? DesktopMotion.ease.flipped
                                .transform(fadeRaw)
                                .clamp(0.0, 1.0)
                            : DesktopMotion.ease
                                .transform(fadeRaw)
                                .clamp(0.0, 1.0);
                    return Opacity(
                      opacity: fadeT,
                      alwaysIncludeSemantics: true,
                      child: Transform.translate(
                        offset: Offset(28 * (1 - t), 0),
                        child: child,
                      ),
                    );
                  },
                  child: DesktopSurfaceContext(
                    // 深色主题叠加亮壁纸时 Dock 使用亮白玻璃，不可用 onCardSurface=true 否则内部
                    // 会回退成暗主题白字印在亮白玻璃上；仅在非玻璃或匹配当前主题极性时锁定。
                    onCardSurface:
                        !chrome.useGlass ||
                        (DesktopSkin.of(context).isDark ==
                            chrome.lightInkOnDarkBackdrop),
                    child: DragTarget<List<MusicPlayableItem>>(
                      onWillAcceptWithDetails:
                          (details) => details.data.isNotEmpty,
                      onAcceptWithDetails: (details) {
                        ref
                            .read(musicCenterControllerProvider.notifier)
                            .enqueueItems(details.data, playNext: false);
                        showDesktopToast(
                          context,
                          l10n.musicAddToQueue,
                          icon: DesktopIcons.queue,
                        );
                      },
                      builder: (context, candidateData, _) {
                        final dropActive = candidateData.isNotEmpty;
                        final dockTextShadows =
                            chrome.useGlass && chrome.lightInkOnDarkBackdrop
                                ? DesktopCanvasTextTone.of(context).textShadows
                                : null;
                        return AnimatedContainer(
                          duration: DesktopMotion.of(
                            context,
                            DesktopMotion.fast,
                          ),
                          width: dockWidth,
                          decoration:
                              dropActive
                                  ? BoxDecoration(
                                    color: chrome.accent.withValues(
                                      alpha: 0.12,
                                    ),
                                    border: Border.all(
                                      color: chrome.accent,
                                      width: 1.5,
                                    ),
                                  )
                                  : null,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      l10n.desktopDockQueue,
                                      style: DesktopType.panelTitle(
                                        chrome.text,
                                      ).copyWith(shadows: dockTextShadows),
                                    ),
                                    if (queueCount > 0) ...[
                                      const SizedBox(width: 8),
                                      DesktopChip(
                                        '$queueCount',
                                        tone:
                                            chrome.lightInkOnDarkBackdrop
                                                ? chrome.text2
                                                : null,
                                      ),
                                    ],
                                    const Spacer(),
                                    if (queueCount > 1) ...[
                                      DesktopLink(
                                        label: l10n.desktopDockClear,
                                        color: chrome.accent,
                                        shadows: dockTextShadows,
                                        trailing: false,
                                        onPressed: () async {
                                          final confirmed =
                                              await showDesktopConfirm(
                                                context,
                                                title: l10n.musicQueueClear,
                                                message:
                                                    l10n.desktopDockQueueClearConfirm,
                                                confirmLabel:
                                                    l10n.desktopDockClear,
                                                cancelLabel: l10n.desktopCancel,
                                                destructive: true,
                                              );
                                          if (!confirmed || !context.mounted) {
                                            return;
                                          }
                                          ref
                                              .read(
                                                musicCenterControllerProvider
                                                    .notifier,
                                              )
                                              .clearQueue();
                                          showDesktopToast(
                                            context,
                                            l10n.desktopToastQueueCleared,
                                            icon: DesktopIcons.check,
                                          );
                                        },
                                      ),
                                      const SizedBox(width: 4),
                                    ],
                                    DesktopIconButton(
                                      icon: DesktopIcons.close,
                                      color: chrome.text2,
                                      tooltip: l10n.desktopClosePanel,
                                      onPressed:
                                          () => controller.setDock(false),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Expanded(child: _QueueBody(chrome: chrome)),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            )
            : const Offstage(offstage: true, child: SizedBox.shrink());

    final dockBox = AnimatedContainer(
      duration: DesktopMotion.of(context, DesktopMotion.dock),
      curve: DesktopMotion.ease,
      width: dockOpen ? dockWidth : 0,
      onEnd: () {
        if (!mounted) {
          return;
        }
        final isOpen = ref.read(desktopShellProvider.select((s) => s.dockOpen));
        if (!isOpen && _mountedContent) {
          setState(() => _mountedContent = false);
        }
      },
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        // 对齐 legible.css:294-399 & surface.css:19-20：
        // 玻璃开壁纸时采用 145° 通透水晶渐变 + 1px 内嵌高光边；实底/无壁纸回退不透明 bg。
        color: !_mountedContent ? null : chrome.solidColor,
        gradient: !_mountedContent ? null : chrome.gradient,
        border:
            dockOpen
                ? Border(
                  left: BorderSide(
                    color: chrome.edgeLine,
                    width: DesktopMetrics.hairline,
                  ),
                )
                : null,
      ),
      child:
          _mountedContent && chrome.useGlass
              ? BackdropFilter.grouped(
                filterConfig: ImageFilterConfig(
                  desktopGlassFilter(
                    blur: chrome.blur,
                    saturation: chrome.saturation,
                  ),
                ),
                child: RepaintBoundary(child: innerContent),
              )
              : innerContent,
    );

    return ExcludeSemantics(
      excluding: !dockOpen,
      child: IgnorePointer(
        ignoring: !dockOpen,
        child: FocusScope(canRequestFocus: dockOpen, child: dockBox),
      ),
    );
  }
}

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

    return ReorderableListView.builder(
      padding: const EdgeInsets.only(bottom: 12),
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
              opacity: 0.88,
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
          key: ValueKey('desktop-queue-${item.ref.playableKey}-$index'),
          index: index,
          child: IgnorePointer(
            ignoring: leaving,
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.queueRowLeave),
              curve: DesktopMotion.ease,
              transform: Matrix4.translationValues(leaving ? 28 : 0, 0, 0),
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
                                    ? chrome.accent.withValues(alpha: 0.16)
                                    : hovered
                                    ? chrome.raise
                                    : chrome.raise.withValues(alpha: 0),
                            borderRadius: BorderRadius.circular(
                              DesktopMetrics.radiusButton,
                            ),
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 38,
                                height: 38,
                                child: DesktopCover(
                                  url: track.listCoverUrl ?? track.coverUrl,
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
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      track.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: DesktopType.denseStrong(
                                        isCurrent ? chrome.accent : chrome.text,
                                      ).copyWith(shadows: dockShadows),
                                    ),
                                    Text(
                                      track.artistName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: DesktopType.caption(
                                        chrome.text2,
                                      ).copyWith(shadows: dockShadows),
                                    ),
                                  ],
                                ),
                              ),
                              if (isCurrent)
                                isPlaying
                                    ? DesktopEqualizer(color: chrome.accent)
                                    : Icon(
                                      DesktopIcons.play,
                                      size: 13,
                                      color: chrome.accent,
                                    )
                              else
                                IgnorePointer(
                                  ignoring: !hovered,
                                  child: AnimatedOpacity(
                                    duration: DesktopMotion.of(
                                      context,
                                      DesktopMotion.fast,
                                    ),
                                    opacity: hovered ? 1 : 0,
                                    alwaysIncludeSemantics: true,
                                    child: DesktopIconButton(
                                      icon: DesktopIcons.close,
                                      color: chrome.text2,
                                      size: DesktopMetrics.iconButtonSmallSize,
                                      iconSize: 13,
                                      tooltip: l10n.desktopBookRemove,
                                      onPressed:
                                          () => _removeWithExit(
                                            item.ref.playableKey,
                                          ),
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
    );
  }
}
