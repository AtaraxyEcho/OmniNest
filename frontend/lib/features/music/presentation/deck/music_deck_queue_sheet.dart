import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/music_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/domain/music_playable_item.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_primitives.dart';
import 'package:omninest/features/music/presentation/player/music_playback_settings_dialog.dart';
import 'package:omninest/features/music/presentation/widgets/music_playing_bars.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/log/dev_log.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';

/// 显示当前播放队列的响应式抽屉。
Future<void> showMusicDeckQueue(BuildContext context) {
  final ambience = MobileSheetAmbience.capture(context);
  return showMobileModalSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder:
        (context) => ambience.wrap(
          const MobileSheetSemantics(child: MusicDeckQueueSheet()),
        ),
  );
}

class MusicDeckQueueSheet extends ConsumerStatefulWidget {
  const MusicDeckQueueSheet({super.key});

  @override
  ConsumerState<MusicDeckQueueSheet> createState() =>
      _MusicDeckQueueSheetState();
}

class _MusicDeckQueueSheetState extends ConsumerState<MusicDeckQueueSheet> {
  final ScrollController _scrollController = ScrollController();

  /// 队列行固定高度与列表顶部内边距：自动滚动定位与列表共用同一组常量。
  static const double _rowExtent = 62;
  static const double _listTopPadding = 6;

  /// 是否已执行过"滚动到当前播放行"：每次打开面板只定位一次。
  bool _scrolledToCurrent = false;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// 打开面板后把当前播放行滚动到可视区中央；无当前曲目时不滚动。
  void _scrollToCurrentRow(
    List<MusicPlayableItem> items,
    MusicCenterState? music,
  ) {
    if (_scrolledToCurrent || items.isEmpty) {
      return;
    }
    final currentKey = music?.currentItem?.playableKey;
    final index = items.indexWhere((item) => item.playableKey == currentKey);
    if (index < 0) {
      return;
    }
    _scrolledToCurrent = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) {
        return;
      }
      final position = _scrollController.position;
      final rowExtent = MobileLayoutTokens.scaleHeight(context, _rowExtent);
      final target =
          _listTopPadding +
          index * rowExtent +
          rowExtent / 2 -
          position.viewportDimension / 2;
      _scrollController.jumpTo(
        target
            .clamp(position.minScrollExtent, position.maxScrollExtent)
            .toDouble(),
      );
    });
  }

  /// 队列行的"下一首播放"：把该行移动到当前曲目之后并向用户给出明确反馈。
  void _playNext(MusicPlayableItem item) {
    OmniHaptic.tap();
    ref
        .read(musicCenterControllerProvider.notifier)
        .moveToPlayNext(item.playableKey);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    showOmniFeedback(
      context,
      isZh
          ? '已设为下一首播放：${item.track.title}'
          : 'Playing next: ${item.track.title}',
      severity: OmniFeedbackSeverity.success,
    );
  }

  /// 来源副标题：命名来源显示名称，library 显示固定文案，transient 不显示。
  String _queueSourceLabel(BuildContext context, MusicCenterState? music) {
    final source = music?.queueSource;
    if (source == null || source.kind == MusicQueueSourceKind.transient) {
      return '';
    }
    if (source.kind == MusicQueueSourceKind.library) {
      return AppLocalizations.of(context).musicQueueSourceLibrary;
    }
    return source.title ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final music = ref.watch(musicCenterControllerProvider).asData?.value;
    final allItems = music?.playbackItems ?? const [];
    final hosted = MobileShellScope.isHosted(context);
    final currentKey = music?.currentItem?.playableKey;
    final currentIdx =
        currentKey == null
            ? -1
            : allItems.indexWhere((e) => e.playableKey == currentKey);
    // 托管态对齐原型 `Music.tsx` `UP NEXT`：仅展示当前曲之后的待播序列；
    // 播到最后一首时待播队列为空，不再回退显示已播过的全部历史。
    final List<MusicPlayableItem> items;
    final int queueOffset;
    if (hosted && currentIdx >= 0) {
      queueOffset = currentIdx + 1;
      items =
          queueOffset < allItems.length
              ? allItems.sublist(queueOffset)
              : const <MusicPlayableItem>[];
    } else {
      queueOffset = 0;
      items = allItems;
    }
    final sourceLabel = _queueSourceLabel(context, music);
    final countLabel = AppLocalizations.of(
      context,
    ).musicDeckTrackCount(items.length);
    final env = context.env;
    final colors = context.musicColors;
    final ink = hosted ? env.ink : colors.onSurface;
    final muted = hosted ? env.inkMuted : colors.onSurfaceVariant;
    final outline = hosted ? env.line09 : colors.outline;
    _scrollToCurrentRow(items, music);
    final sheetBody = Column(
      mainAxisSize: items.isEmpty ? MainAxisSize.min : MainAxisSize.max,
      children: [
        // 拖拽把手：平板居中弹窗隐藏，手机保持 40×5。
        if (hosted)
          const MobileSheetDragHandle(topMargin: 10, bottomMargin: 2)
        else
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 2),
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: muted.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            hosted ? 10 : 6,
            hosted ? 16 : 12,
            0,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (hosted) ...[
                      Text(
                        (sourceLabel.isEmpty
                                ? AppLocalizations.of(context).musicPlayNext
                                : sourceLabel)
                            .toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: env.accentInk,
                          fontSize: AppTypography.labelMicro,
                          letterSpacing: 1.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${AppLocalizations.of(context).musicQueueTitle} · ${items.length}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppTypography.serifFamily,
                          fontFamilyFallback: AppTypography.serifFamilyFallback,
                          color: ink,
                          fontSize: AppTypography.headlineSection,
                          height: 1.12,
                        ),
                      ),
                    ] else ...[
                      Text(
                        AppLocalizations.of(context).musicQueueTitle,
                        style: TextStyle(
                          color: ink,
                          fontSize: AppTypography.titleMedium,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        sourceLabel.isEmpty
                            ? countLabel
                            : '$sourceLabel · $countLabel',
                        style: TextStyle(
                          color: muted,
                          fontSize: AppTypography.labelSmall,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (!hosted) ...[
                IconButton(
                  tooltip: AppLocalizations.of(context).musicPlaybackSettings,
                  visualDensity: VisualDensity.compact,
                  onPressed:
                      () => showMusicPlaybackSettingsDialog(context, ref),
                  icon: Icon(Icons.equalizer_rounded, size: 19, color: muted),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: ink,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed:
                      items.isEmpty
                          ? null
                          : () =>
                              ref
                                  .read(musicCenterControllerProvider.notifier)
                                  .clearQueue(),
                  icon: const Icon(Icons.delete_sweep_rounded, size: 16),
                  label: Text(
                    AppLocalizations.of(context).musicQueueClear,
                    style: const TextStyle(fontSize: AppTypography.bodySmall),
                  ),
                ),
                const SizedBox(width: 4),
              ],
              if (hosted)
                MobileGlassIconButton(
                  tooltip: AppLocalizations.of(context).musicClose,
                  vector: OmniIcons.close,
                  onPressed: () => Navigator.of(context).pop(),
                )
              else
                IconButton(
                  tooltip: AppLocalizations.of(context).musicClose,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, size: 19),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Divider(color: outline, height: 1),
        ),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 44),
            child: Center(
              child: Text(
                AppLocalizations.of(context).musicQueueEmpty,
                style: TextStyle(
                  color: muted,
                  fontSize: AppTypography.bodyMedium,
                ),
              ),
            ),
          )
        else
          Expanded(
            child: ReorderableListView.builder(
              scrollController: _scrollController,
              itemExtent: MobileLayoutTokens.scaleHeight(context, _rowExtent),
              padding: const EdgeInsets.fromLTRB(12, _listTopPadding, 12, 16),
              buildDefaultDragHandles: false,
              onReorderStart: (_) => OmniHaptic.select(),
              proxyDecorator: (child, _, _) {
                return Material(
                  color: Colors.transparent,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: hosted ? env.sheetSolid : colors.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: (hosted ? env.accent : colors.primary)
                            .withValues(alpha: 0.45),
                      ),
                    ),
                    child: child,
                  ),
                );
              },
              onReorderItem: (oldIndex, adjustedIndex) {
                devLog('[QueueSheet] onReorderItem($oldIndex,$adjustedIndex)');
                // reorderQueue 沿用旧版 onReorder 的原始索引约定，
                // 后移时把已调整索引补回一位。
                final rawIndex =
                    adjustedIndex >= oldIndex
                        ? adjustedIndex + 1
                        : adjustedIndex;
                ref
                    .read(musicCenterControllerProvider.notifier)
                    .reorderQueue(
                      oldIndex + queueOffset,
                      rawIndex + queueOffset,
                    );
              },
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                final selected =
                    item.playableKey == music?.currentItem?.playableKey;
                return ReorderableDelayedDragStartListener(
                  key: ValueKey<String>(item.playableKey),
                  index: index,
                  child: _MusicQueueRow(
                    item: item,
                    index: index,
                    selected: selected,
                    // 行点击按队列内跳播处理，不重置队列与来源。
                    onTap:
                        () => ref
                            .read(musicCenterControllerProvider.notifier)
                            .playQueueIndex(index + queueOffset),
                    onPlayNext: selected ? null : () => _playNext(item),
                    onDismissed:
                        () => ref
                            .read(musicCenterControllerProvider.notifier)
                            .removeFromQueue(item.playableKey),
                  ),
                );
              },
            ),
          ),
        if (hosted && items.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: SizedBox(
              width: double.infinity,
              height: 46,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: ink,
                  backgroundColor: env.surfaceTint,
                  side: BorderSide(color: env.line10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed:
                    () =>
                        ref
                            .read(musicCenterControllerProvider.notifier)
                            .clearQueue(),
                child: Text(
                  AppLocalizations.of(context).musicQueueClear,
                  style: const TextStyle(
                    fontSize: AppTypography.bodyMedium,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
      ],
    );

    if (hosted) {
      final size = MediaQuery.sizeOf(context);
      final tabletModal = isMobileTabletModal(context);
      final maxH = size.height * 0.78;
      if (tabletModal) {
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxH),
          child: Container(
            decoration: BoxDecoration(
              color: env.sheetSolid,
              borderRadius: mobileSheetBorderRadius(context),
              border: Border.all(color: env.line13),
            ),
            clipBehavior: Clip.antiAlias,
            child: BackdropVisualScope(
              data: BackdropVisualData.inactive,
              child: Material(color: Colors.transparent, child: sheetBody),
            ),
          ),
        );
      }
      return Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1.0,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 520, maxHeight: maxH),
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            child: Material(
              color: env.sheetSolid,
              child: SafeArea(top: false, child: sheetBody),
            ),
          ),
        ),
      );
    }

    return FractionallySizedBox(
      heightFactor: 0.72,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: MusicDeckGlass(
            opacity: 0.42,
            blur: 20,
            borderRadius: 14,
            padding: EdgeInsets.zero,
            child: sheetBody,
          ),
        ),
      ),
    );
  }
}

class _MusicQueueRow extends StatelessWidget {
  const _MusicQueueRow({
    required this.item,
    required this.index,
    required this.selected,
    required this.onTap,
    required this.onPlayNext,
    required this.onDismissed,
  });

  final MusicPlayableItem item;
  final int index;
  final bool selected;
  final VoidCallback onTap;

  /// "下一首播放"回调：当前播放行为 null（按钮置灰）。
  final VoidCallback? onPlayNext;
  final VoidCallback onDismissed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hosted = MobileShellScope.isHosted(context);
    final env = context.env;
    final colors = context.musicColors;
    final ink = hosted ? env.ink : colors.onSurface;
    final muted = hosted ? env.inkMuted : colors.onSurfaceVariant;
    final accent = hosted ? env.accentInk : colors.primary;
    return Dismissible(
      key: ValueKey<String>('queue-dismiss-${item.playableKey}'),
      direction: DismissDirection.endToStart,
      background: _MusicQueueDismissBackground(
        color: Theme.of(context).colorScheme.errorContainer,
        iconColor: Theme.of(context).colorScheme.onErrorContainer,
      ),
      onDismissed: (_) => onDismissed(),
      child: ListTile(
        selected: selected,
        // 与曲目行一致：播放中不用背景条，改用动态竖条 + 主色标题。
        selectedTileColor: Colors.transparent,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        onTap: onTap,
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hosted) ...[
              SizedBox(
                width: 22,
                child: Text(
                  '${index + 1}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: selected ? accent : muted,
                    fontSize: AppTypography.labelSmall,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            SizedBox.square(
              dimension: hosted ? 44 : 42,
              child: MusicDeckArtwork(
                title: item.track.title,
                imageUrl: item.track.listCoverUrl,
                borderRadius: hosted ? 10 : 6,
              ),
            ),
          ],
        ),
        title: Text(
          item.track.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: selected ? accent : ink,
            fontSize: AppTypography.bodyMedium,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(
            item.track.artistName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: muted, fontSize: AppTypography.labelSmall),
          ),
        ),
        trailing:
            hosted
                ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (selected)
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: SizedBox(
                          width: 16,
                          child: MusicPlayingBars(
                            color: accent,
                            size: 14,
                            active: true,
                          ),
                        ),
                      ),
                    // 下一首播放（窄屏 <380dp 折叠避免挤压标题）+ 移除按钮（×）；排序采用长按行体拖拽，避免额外拖拽按钮干扰观感。
                    if (!selected &&
                        onPlayNext != null &&
                        MediaQuery.sizeOf(context).width >= 380)
                      IconButton(
                        tooltip: l10n.musicPlayNext,
                        visualDensity: VisualDensity.compact,
                        onPressed: onPlayNext,
                        icon: OmniIcon(
                          icon: OmniIcons.queue,
                          size: 17,
                          color: muted,
                        ),
                      ),
                    IconButton(
                      tooltip: l10n.coreDelete,
                      visualDensity: VisualDensity.compact,
                      onPressed: onDismissed,
                      icon: OmniIcon(
                        icon: OmniIcons.close,
                        size: 16,
                        color: muted,
                      ),
                    ),
                  ],
                )
                : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (selected)
                      SizedBox(
                        width: 16,
                        child: MusicPlayingBars(
                          color: accent,
                          size: 14,
                          active: true,
                        ),
                      ),
                    // 下一首播放：把该行移动到当前曲目之后（当前行置灰）。
                    IconButton(
                      tooltip: l10n.musicPlayNext,
                      visualDensity: VisualDensity.compact,
                      onPressed: onPlayNext,
                      icon: OmniIcon(
                        icon: OmniIcons.queue,
                        size: 18,
                        color:
                            onPlayNext == null
                                ? muted.withValues(alpha: 0.30)
                                : muted.withValues(alpha: 0.75),
                      ),
                    ),
                  ],
                ),
      ),
    );
  }
}

class _MusicQueueDismissBackground extends StatelessWidget {
  const _MusicQueueDismissBackground({
    required this.color,
    required this.iconColor,
  });

  final Color color;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        width: 64,
        margin: const EdgeInsets.only(right: 8),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(Icons.delete_outline_rounded, size: 20, color: iconColor),
      ),
    );
  }
}
