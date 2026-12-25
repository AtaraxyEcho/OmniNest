import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/music_backdrop_theme.dart';
import 'package:omninest/app/theme/feature/music_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/errors/user_facing_error_l10n.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/env_empty_state.dart';
import 'package:omninest/core/widgets/mobile_action_sheet.dart';
import 'package:omninest/core/widgets/mobile_sample_kit.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/application/music_history_controller.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/features/music/domain/music_playable_item.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_hosted_track_sheet.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_primitives.dart';

/// 音乐播放历史页面，按日期分组展示并支持触底加载。
class MusicHistoryPage extends ConsumerStatefulWidget {
  const MusicHistoryPage({super.key});

  @override
  ConsumerState<MusicHistoryPage> createState() => _MusicHistoryPageState();
}

class _MusicHistoryPageState extends ConsumerState<MusicHistoryPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      unawaited(ref.read(musicHistoryControllerProvider.notifier).refresh());
    });
  }

  Future<void> _confirmClearHistory(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final confirmed = await showMobileConfirmSheet(
      context,
      title: isZh ? '清空听歌历史' : 'Clear listening history',
      message:
          isZh
              ? '清空当前显示的播放记录？可随时撤销或重新刷新。'
              : 'Clear displayed listening history? You can undo right away.',
      confirmLabel: l10n.coreClear,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    final snapshot =
        ref
            .read(musicHistoryControllerProvider.notifier)
            .clearDisplayedHistory();
    if (!context.mounted) return;
    showOmniFeedback(
      context,
      isZh ? '已清空听歌历史' : 'Listening history cleared',
      actionLabel: snapshot == null ? null : l10n.desktopUndo,
      onAction:
          snapshot == null
              ? null
              : () => ref
                  .read(musicHistoryControllerProvider.notifier)
                  .restoreHistorySnapshot(snapshot),
    );
  }

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(musicHistoryControllerProvider);
    final l10n = AppLocalizations.of(context);
    if (MobileShellScope.isHosted(context)) {
      final isZh = Localizations.localeOf(context).languageCode == 'zh';
      return MobilePageSurface(
        backdropOpacity: 0.92,
        child: Material(
          type: MaterialType.transparency,
          child: history.when(
            loading: () => const AppLoading(),
            error:
                (error, stackTrace) => _hostedHistoryFailure(
                  context,
                  userFacingErrorText(error, l10n: l10n),
                  l10n,
                ),
            data: (state) {
              if (state.errorMessage != null) {
                return _hostedHistoryFailure(
                  context,
                  l10n.localizeStoredError(state.errorMessage!),
                  l10n,
                );
              }
              return MobileOverlayScaffold(
                title: l10n.musicHistoryTitle,
                subtitle: l10n.musicDeckTrackCount(_historyEntryCount(state)),
                onBack: () => Navigator.of(context).maybePop(),
                actions: [
                  MobileGlassIconButton(
                    tooltip: l10n.desktopNavSettings,
                    vector: OmniIcons.settings,
                    onPressed:
                        () => unawaited(
                          showMobileActionSheet(
                            context,
                            title: l10n.musicHistoryTitle,
                            actions: [
                              MobileActionItem(
                                vector: OmniIcons.refresh,
                                label: l10n.coreRetry,
                                onTap:
                                    () => unawaited(
                                      ref
                                          .read(
                                            musicHistoryControllerProvider
                                                .notifier,
                                          )
                                          .refresh(),
                                    ),
                              ),
                              if (state.groups.isNotEmpty)
                                MobileActionItem(
                                  vector: OmniIcons.trash,
                                  label:
                                      isZh
                                          ? '清空听歌历史'
                                          : 'Clear listening history',
                                  destructive: true,
                                  onTap:
                                      () => unawaited(
                                        _confirmClearHistory(context),
                                      ),
                                ),
                            ],
                          ),
                        ),
                  ),
                ],
                bodyBuilder:
                    (context, topInset) => MobileConstrainedContent(
                      maxWidth: 1120,
                      child:
                          state.groups.isEmpty
                              ? ListView(
                                padding: EdgeInsets.only(top: topInset),
                                children: [
                                  EnvEmptyState(
                                    icon: OmniIcons.clock,
                                    title: l10n.musicHistoryEmpty,
                                  ),
                                ],
                              )
                              : _HistoryList(
                                state: state,
                                topPadding: topInset,
                              ),
                    ),
              );
            },
          ),
        ),
      );
    }
    return Theme(
      data: MusicBackdropTheme.withNeutralTextButtons(Theme.of(context)),
      child: Scaffold(
        backgroundColor: context.musicColors.surface,
        body: history.when(
          loading: () => const AppLoading(),
          error:
              (error, stackTrace) => _HistoryFailure(
                message: userFacingErrorText(error, l10n: l10n),
              ),
          data: (state) {
            if (state.errorMessage != null) {
              return _HistoryFailure(
                message: l10n.localizeStoredError(state.errorMessage!),
              );
            }
            return Column(
              children: [
                _HistoryHeader(
                  title: l10n.musicHistoryTitle,
                  onBack: () => Navigator.of(context).maybePop(),
                ),
                Expanded(
                  child:
                      state.groups.isEmpty
                          ? Center(
                            child: Text(
                              l10n.musicHistoryEmpty,
                              style: TextStyle(
                                color: context.musicColors.onSurfaceVariant,
                              ),
                            ),
                          )
                          : _HistoryList(state: state),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  int _historyEntryCount(MusicHistoryState state) {
    return state.groups.fold<int>(
      0,
      (total, group) => total + group.entries.length,
    );
  }

  /// 托管态失败面：与空态同族的环境空态 + 重试行动（样例 .empty-action）。
  Widget _hostedHistoryFailure(
    BuildContext context,
    String message,
    AppLocalizations l10n,
  ) {
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        EnvEmptyState(
          icon: OmniIcons.clock,
          title: l10n.musicHistoryTitle,
          message: message,
          actionLabel: l10n.coreRetry,
          onAction:
              () => unawaited(
                ref.read(musicHistoryControllerProvider.notifier).refresh(),
              ),
        ),
      ],
    );
  }
}

class _HistoryList extends ConsumerStatefulWidget {
  const _HistoryList({required this.state, this.topPadding = 0});

  final MusicHistoryState state;
  final double topPadding;

  @override
  ConsumerState<_HistoryList> createState() => _HistoryListState();
}

class _HistoryListState extends ConsumerState<_HistoryList> {
  final ScrollController _scrollController = ScrollController();

  /// 上次触发补齐时的已加载条数：同一批数据只能触发一次，避免 build 空转。
  int? _lastFillLoadedCount;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    _scheduleMaybeFill();
  }

  @override
  void didUpdateWidget(covariant _HistoryList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state.loadedCount != widget.state.loadedCount ||
        oldWidget.state.hasMore != widget.state.hasMore) {
      _scheduleMaybeFill();
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) {
      return;
    }
    final position = _scrollController.position;
    if (position.maxScrollExtent - position.pixels <= 480) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(musicHistoryControllerProvider.notifier).loadMore();
      });
    }
  }

  /// 内容不足一屏时主动补齐下一页，保证触底加载可达。
  ///
  /// 只在首次挂载或 loadedCount 变化时调度一次；服务端返回空页时控制器会
  /// 把 hasMore 收敛为 false，避免 build → postFrame → loadMore 的空转循环。
  void _scheduleMaybeFill() {
    final state = widget.state;
    if (!state.hasMore || state.loadingMore) {
      return;
    }
    if (_lastFillLoadedCount == state.loadedCount) {
      return;
    }
    _lastFillLoadedCount = state.loadedCount;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) {
        return;
      }
      final position = _scrollController.position;
      if (position.maxScrollExtent < position.viewportDimension) {
        ref.read(musicHistoryControllerProvider.notifier).loadMore();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final l10n = AppLocalizations.of(context);
    final hosted = MobileShellScope.isHosted(context);

    final flatItems = <Object>[
      for (final group in state.groups) ...[group, ...group.entries],
    ];
    final hasFooter = state.loadingMore || state.hasMore;
    // 使用 ListView.builder 虚拟化历史条目，避免长历史列表一次性构建全部行。
    return ListView.builder(
      controller: _scrollController,
      padding: EdgeInsets.only(
        top: widget.topPadding,
        bottom: hosted ? 96 + MediaQuery.paddingOf(context).bottom : 48,
      ),
      itemCount: flatItems.length + (hasFooter ? 1 : 0),
      itemBuilder: (context, index) {
        if (hasFooter && index == flatItems.length) {
          if (state.loadingMore) {
            return Padding(
              padding: EdgeInsets.symmetric(vertical: hosted ? 20 : 16),
              child: Center(
                child: SizedBox.square(
                  dimension: hosted ? 22 : 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: hosted ? context.env.inkMuted : null,
                  ),
                ),
              ),
            );
          }
          return Padding(
            padding: EdgeInsets.symmetric(vertical: hosted ? 16 : 8),
            child: Center(
              child: TextButton(
                onPressed:
                    () =>
                        ref
                            .read(musicHistoryControllerProvider.notifier)
                            .loadMore(),
                style:
                    hosted
                        ? TextButton.styleFrom(
                          foregroundColor: context.env.inkMuted,
                          minimumSize: const Size(0, 38),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        )
                        : null,
                child: Text(l10n.musicHistoryLoadMore),
              ),
            ),
          );
        }
        final item = flatItems[index];
        if (item is MusicHistoryDayGroup) {
          if (hosted) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 2),
              child: MobileEnvSectionHeader(title: _dayLabel(context, item)),
            );
          }
          return Padding(
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 6),
            child: Text(
              _dayLabel(context, item),
              style: TextStyle(
                color: context.musicColors.onSurface,
                fontSize: AppTypography.titleMedium,
                fontWeight: FontWeight.w700,
              ),
            ),
          );
        }
        final entry = item as MusicPlayHistoryEntry;
        if (hosted) {
          return SampleSerifRow(
            number: _historyEntryTime(entry),
            title: entry.title,
            subtitle: entry.artistName,
            onTap: () => _playEntry(context, ref, entry),
            trailing: IconButton(
              tooltip: l10n.coreMore,
              visualDensity: VisualDensity.compact,
              onPressed: () => unawaited(_openHostedEntryActions(entry)),
              icon: OmniIcon(
                icon: OmniIcons.more,
                size: 19,
                color: context.env.inkFaint,
              ),
            ),
          );
        }
        return _HistoryRow(
          entry: entry,
          onPlay: () => _playEntry(context, ref, entry),
        );
      },
    );
  }

  String _dayLabel(BuildContext context, MusicHistoryDayGroup group) {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(
      group.dayKey.year,
      group.dayKey.month,
      group.dayKey.day,
    );
    final diffDays = today.difference(day).inDays;
    if (diffDays == 0) {
      return l10n.musicHistoryToday;
    }
    if (diffDays == 1) {
      return l10n.musicHistoryYesterday;
    }
    final label =
        '${group.dayKey.year}-${group.dayKey.month.toString().padLeft(2, '0')}-${group.dayKey.day.toString().padLeft(2, '0')}';
    return label;
  }

  Future<void> _openHostedEntryActions(MusicPlayHistoryEntry entry) async {
    final l10n = AppLocalizations.of(context);
    final key = entry.playableKey;
    MusicPlayableItem? item;
    if (key.startsWith('local:')) {
      final trackId = key.substring('local:'.length);
      final center = ref.read(musicCenterControllerProvider).asData?.value;
      var track = center?.tracks.where((t) => t.id == trackId).firstOrNull;
      if (track == null) {
        try {
          track = await ref
              .read(musicHistoryControllerProvider.notifier)
              .trackDetail(trackId);
        } on Exception catch (error) {
          if (!mounted) {
            return;
          }
          showOmniFeedback(
            context,
            failureToast(l10n, l10n.musicHistoryTitle, error),
            severity: OmniFeedbackSeverity.error,
          );
          return;
        }
      }
      if (track != null) {
        item = MusicPlayableItem.local(track);
      }
    } else {
      final segments = key.split(':');
      if (segments.length == 3) {
        item = MusicPlayableItem.online(
          OnlineTrack(
            platform: segments[1],
            songId: segments[2],
            title: entry.title,
            artistName: entry.artistName,
            albumTitle: entry.albumTitle ?? '',
            coverUrl: entry.coverUrl ?? '',
          ),
        );
      }
    }
    if (!mounted) {
      return;
    }
    if (item == null) {
      showOmniFeedback(context, l10n.musicHistoryTrackUnavailable);
      return;
    }
    await showMusicHostedTrackActionsSheet(
      context,
      ref,
      item: item,
      center: ref.read(musicCenterControllerProvider).asData?.value,
    );
  }

  Future<void> _playTrackById(String trackId) async {
    final l10n = AppLocalizations.of(context);
    final track = await ref
        .read(musicHistoryControllerProvider.notifier)
        .trackDetail(trackId);
    if (!mounted) {
      return;
    }
    if (track == null) {
      showOmniFeedback(context, l10n.musicHistoryTrackUnavailable);
      return;
    }
    ref.read(musicCenterControllerProvider.notifier).playTrack(track);
    if (MobileShellScope.isHosted(context)) {
      context.push('/music/now-playing');
    }
  }

  void _playEntry(
    BuildContext context,
    WidgetRef ref,
    MusicPlayHistoryEntry entry,
  ) {
    final hosted = MobileShellScope.isHosted(context);
    final key = entry.playableKey;
    if (key.startsWith('local:')) {
      final trackId = key.substring('local:'.length);
      final center = ref.read(musicCenterControllerProvider).asData?.value;
      final track = center?.tracks.where((t) => t.id == trackId).firstOrNull;
      if (track != null) {
        if (context.mounted) {
          ref.read(musicCenterControllerProvider.notifier).playTrack(track);
          if (hosted) {
            context.push('/music/now-playing');
          }
        }
        return;
      }
      // 历史条目可以指向还没加载到本页的曲目：按 ID 回取详情再播，
      // 只在已加载列表里找会让第二页之后的记录点了没反应。
      unawaited(_playTrackById(trackId));
      return;
    }
    // 在线曲目缺少平台凭据快照，从可播放对象构造兜底卡片。
    final segments = key.split(':');
    if (segments.length == 3) {
      final online = OnlineTrack(
        platform: segments[1],
        songId: segments[2],
        title: entry.title,
        artistName: entry.artistName,
        albumTitle: entry.albumTitle ?? '',
        coverUrl: entry.coverUrl ?? '',
      );
      ref.read(musicCenterControllerProvider.notifier).playOnlineTrack(online);
      if (hosted) {
        context.push('/music/now-playing');
      }
    }
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.entry, required this.onPlay});

  final MusicPlayHistoryEntry entry;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final colors = context.musicColors;
    final time = _historyEntryTime(entry);
    final isLocal = entry.playableKey.startsWith('local:');
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
      leading: SizedBox.square(
        dimension: 44,
        child: MusicDeckArtwork(
          title: entry.title,
          imageUrl: entry.listCoverUrl,
        ),
      ),
      title: Text(
        entry.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: colors.onSurface),
      ),
      subtitle: Text(
        entry.artistName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: colors.onSurfaceVariant),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isLocal ||
              MusicPlatform.values.any(
                (platform) => platform.apiValue == entry.platform,
              ))
            MusicDeckSourceBadge(
              platform:
                  isLocal
                      ? MusicPlatform.local
                      : MusicPlatform.fromApiValue(entry.platform ?? ''),
            ),
          const SizedBox(width: 12),
          Text(
            time,
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: AppTypography.labelSmall,
            ),
          ),
        ],
      ),
      onTap: onPlay,
    );
  }
}

class _HistoryHeader extends StatelessWidget {
  const _HistoryHeader({required this.title, required this.onBack});

  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 24, 16, 8),
      child: Row(
        children: [
          IconButton(
            // 返回钮只有字形，样例每个图标钮都带 aria-label：tooltip 同时
            // 供悬停提示与读屏播报。
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: onBack,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryFailure extends StatelessWidget {
  const _HistoryFailure({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.musicColors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// 播放时刻的 24 小时短标签（托管行与工位行同源）。
String _historyEntryTime(MusicPlayHistoryEntry entry) {
  final hour = entry.playedAt.hour.toString().padLeft(2, '0');
  final minute = entry.playedAt.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}
