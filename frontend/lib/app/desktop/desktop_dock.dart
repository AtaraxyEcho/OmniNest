import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_player_bar.dart'
    show formatDesktopClock;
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
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/utils/file_size_formatter.dart';
import 'package:omninest/core/widgets/animated_switcher_semantics.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/files/file_dashboard.dart';
import 'package:omninest/features/music/music_portal.dart';
import 'package:omninest/features/photos/photo_dashboard.dart';
import 'package:omninest/platform/file_pick.dart';

part 'desktop_dock_overview.dart';
part 'desktop_dock_queue.dart';

/// 右侧详情坞（样例 `.dock`）：348px，两个页签「详情 / 队列」。
///
/// 关闭时宽度滑收至 0，动画期间隔离语义、指针与焦点，动画结束后卸载内部
/// `BackdropFilter(26)` 与 348px 子树以消除 GPU 浪费与 Windows `AXTree` 报错。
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
    final dockTab = ref.watch(desktopShellProvider.select((s) => s.dockTab));
    final detail = ref.watch(desktopShellProvider.select((s) => s.detail));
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
                  child: SizedBox(
                    width: dockWidth,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              DesktopSeg<DesktopDockTab>(
                                options: DesktopDockTab.values,
                                value: dockTab,
                                small: true,
                                labelOf:
                                    (tab) =>
                                        tab == DesktopDockTab.details
                                            ? l10n.desktopDockDetails
                                            : l10n.desktopDockQueue,
                                onChanged: controller.setDockTab,
                              ),
                              DesktopIconButton(
                                icon: DesktopIcons.close,
                                tooltip: l10n.desktopClosePanel,
                                onPressed: () => controller.setDock(false),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Expanded(
                            child:
                                dockTab == DesktopDockTab.details
                                    ? SingleChildScrollView(
                                      padding: const EdgeInsets.only(
                                        bottom:
                                            DesktopMetrics.playerBarClearance,
                                      ),
                                      child: _DetailsBody(detail: detail),
                                    )
                                    : const _QueueBody(),
                          ),
                        ],
                      ),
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
        border: Border(
          left: BorderSide(
            color: chrome.edgeLine,
            width: dockOpen ? DesktopMetrics.hairline : 0,
          ),
        ),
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
                child: innerContent,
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

class _DetailsBody extends ConsumerWidget {
  const _DetailsBody({required this.detail});

  final DesktopDetailData? detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final data = detail;

    final Widget content;
    if (data == null) {
      content = const _ContextualOverviewBody(
        key: ValueKey('dock-detail-overview'),
      );
    } else {
      final radius = BorderRadius.circular(14);
      final previewUrl = data.effectivePreviewUrl;
      final defaultFallbackIcon =
          data.fallbackIcon ??
          switch (data.kind) {
            'track' => DesktopIcons.music,
            'book' => DesktopIcons.book,
            'photo' => DesktopIcons.image,
            'file' => data.isFolder ? DesktopIcons.folder : DesktopIcons.file,
            _ => DesktopIcons.film,
          };

      Widget art;
      if (data.customPreview != null) {
        art = data.customPreview!;
      } else if (data.paperCover != null) {
        art = DesktopPaperCover(
          title: data.title,
          author: data.subtitle ?? '',
          tone: data.paperCover!.tone,
          ink: data.paperCover!.ink,
          compact: true,
        );
      } else if (previewUrl != null &&
          data.thumbnailHeaders != null &&
          data.thumbnailHeaders!.isNotEmpty) {
        art = Image.network(
          previewUrl,
          headers: data.thumbnailHeaders,
          fit: BoxFit.cover,
          errorBuilder:
              (_, _, _) => ColoredBox(
                color: skin.raise2,
                child: Center(
                  child: Icon(
                    defaultFallbackIcon,
                    size: 40,
                    color: skin.accent,
                  ),
                ),
              ),
        );
      } else if (previewUrl == null && data.kind == 'file') {
        art = ColoredBox(
          color: skin.raise2,
          child: Center(
            child: Icon(defaultFallbackIcon, size: 44, color: skin.accent),
          ),
        );
      } else {
        art = DesktopCover(
          url: previewUrl,
          kind:
              data.kind == 'track'
                  ? DesktopCoverKind.music
                  : DesktopCoverKind.network,
          fallbackIcon: defaultFallbackIcon,
          iconSize: 40,
        );
      }

      final hasActions =
          data.primary != null ||
          data.secondary != null ||
          data.extraActions.isNotEmpty;

      content = KeyedSubtree(
        key: ValueKey(data.effectiveId),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.center,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: data.squareArt ? 240 : 348,
                ),
                child: AspectRatio(
                  aspectRatio: data.squareArt ? 1 : 16 / 10,
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      borderRadius: radius,
                      boxShadow: data.kind == 'file' ? null : skin.shadow,
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        art,
                        if (data.badge != null)
                          Positioned(
                            left: 10,
                            top: 10,
                            child: DesktopChip(data.badge!),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              data.title,
              style:
                  data.fallbackIcon == DesktopIcons.folder ||
                          data.fallbackIcon == DesktopIcons.file
                      ? DesktopType.displaySm(skin.text)
                      : DesktopType.display(skin.text),
            ),
            if (data.subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 14),
                child: Text(
                  data.subtitle!,
                  style: DesktopType.dense(skin.text2),
                ),
              ),
            if (hasActions)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (data.primary != null)
                      DesktopButton(
                        label: data.primary!.label,
                        icon: data.primary!.icon,
                        variant:
                            data.primary!.danger
                                ? DesktopButtonVariant.danger
                                : DesktopButtonVariant.primary,
                        onPressed: () => data.primary!.onPressed(context, ref),
                      ),
                    if (data.secondary != null)
                      DesktopButton(
                        label: data.secondary!.label,
                        icon: data.secondary!.icon,
                        variant:
                            data.secondary!.danger
                                ? DesktopButtonVariant.danger
                                : DesktopButtonVariant.soft,
                        onPressed:
                            () => data.secondary!.onPressed(context, ref),
                      ),
                    for (final action in data.extraActions)
                      DesktopButton(
                        label: action.label,
                        icon: action.icon,
                        variant:
                            action.danger
                                ? DesktopButtonVariant.danger
                                : DesktopButtonVariant.ghost,
                        onPressed: () => action.onPressed(context, ref),
                      ),
                  ],
                ),
              ),
            if (data.progress != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: DesktopProgress(
                  fraction: data.progress!,
                  label: l10n.desktopProgressPercent(
                    (data.progress! * 100).round(),
                  ),
                ),
              ),
            if (data.about != null && data.about!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(
                  data.about!,
                  style: DesktopType.dense(skin.text2).copyWith(height: 1.6),
                ),
              ),
            if (data.chips.isNotEmpty) ...[
              DesktopEyebrow(data.chipsLabel ?? l10n.desktopCast),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [for (final chip in data.chips) DesktopChip(chip)],
              ),
              const SizedBox(height: 14),
            ],
            if (data.facts.isNotEmpty) ...[
              DesktopEyebrow(data.factsLabel ?? l10n.desktopFileSection),
              DesktopKeyValues(entries: data.facts),
            ],
            if (data.extraSection != null) ...[
              const SizedBox(height: 16),
              data.extraSection!,
            ],
          ],
        ),
      );
    }

    return AnimatedSwitcher(
      duration: DesktopMotion.of(context, DesktopMotion.pane),
      switchInCurve: DesktopMotion.ease,
      switchOutCurve: DesktopMotion.easeOutExit.flipped,
      layoutBuilder: excludeExitingSemanticsStack,
      transitionBuilder:
          (child, animation) => FadeTransition(
            opacity: animation,
            alwaysIncludeSemantics: true,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.02),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          ),
      child: content,
    );
  }
}

/// 方案 C 零空态上下文概览：当未选中具体条目时，根据当前路由实时渲染
/// 对应模块的目录/图库/正在播放/快捷导航概览，彻底消灭空屏。
