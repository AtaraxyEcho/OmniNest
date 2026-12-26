part of 'music_deck_shell.dart';

/// 样例 Music 页头右端的 + 导入钮：沿用统一媒体导入流程，导入完成后
/// 先触发曲库扫描再刷新音乐中心，外观与其余 48px 玻璃圆钮一致。
class _MusicImportGlassButton extends ConsumerWidget {
  const _MusicImportGlassButton({this.onRegisterTrigger});

  final ValueChanged<VoidCallback?>? onRegisterTrigger;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return MediaImportButton(
      subsystemDirectory: 'Music',
      allowSharedSpace: true,
      acceptedExtensions: const [
        'mp3',
        'flac',
        'aac',
        'm4a',
        'ogg',
        'opus',
        'wav',
        'wma',
        'ape',
        'aiff',
        'aif',
        'alac',
      ],
      onImportComplete: () async {
        await ref.read(musicScanJobControllerProvider.notifier).startScan();
        if (context.mounted) {
          await ref.read(musicCenterControllerProvider.notifier).refresh();
        }
      },
      onImportCompleteWithOptions:
          (result, {required matchMetadata}) =>
              _completeMobileMusicImport(context, ref, result),
      onExistingFilesPicked:
          ({
            required fileNodeIds,
            required spaceType,
            required matchMetadata,
          }) => _importExistingMusicFiles(context, ref, fileNodeIds),
      buttonBuilder: (buttonContext, {required onPressed, required busy}) {
        onRegisterTrigger?.call(busy ? null : onPressed);
        if (MobileShellScope.isTabletEmbedded(buttonContext)) {
          return TabletTopbarActionButton(
            tooltip: l10n.filesImport,
            icon: OmniIcons.plus,
            onTap: busy ? () {} : () => onPressed?.call(),
          );
        }
        return MobileGlassIconButton(
          tooltip: l10n.filesImport,
          vector: OmniIcons.plus,
          iconSize: 20,
          onPressed: busy ? () {} : () => onPressed?.call(),
        );
      },
    );
  }
}

class _WideNowPanel extends ConsumerWidget {
  const _WideNowPanel({required this.platform});

  final List<MusicPlatformStatus> platform;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.musicColors;
    final center = ref.watch(musicCenterControllerProvider).asData?.value;
    final track = center?.activeTrack;
    final statuses = platform;
    return MusicDeckGlass(
      opacity: 0.16,
      blur: 10,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppLocalizations.of(context).musicDeckNowPlaying,
            style: TextStyle(
              color: colors.onSurface,
              fontSize: AppTypography.bodyLarge,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          AspectRatio(
            aspectRatio: 1,
            child: MusicDeckArtwork(
              title: track?.title ?? '',
              imageUrl: track?.coverUrl,
            ),
          ),
          const SizedBox(height: 13),
          Text(
            track?.title ?? AppLocalizations.of(context).musicNotPlaying,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.onSurface,
              fontSize: AppTypography.bodyLarge,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            track?.artistName ??
                AppLocalizations.of(context).musicDeckSelectTrack,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: AppTypography.labelSmall,
            ),
          ),
          const Spacer(),
          Text(
            AppLocalizations.of(context).musicDeckConnectedSources,
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: AppTypography.labelSmall,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              const MusicDeckSourceBadge(platform: MusicPlatform.local),
              for (final status in statuses)
                MusicDeckSourceBadge(
                  platform: MusicPlatform.fromApiValue(status.platform),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 托管态音乐主页顶栏「更多」底部抽屉：补齐本地导入、扫库、平台账号管理与音源筛选。
class _HostedMusicMoreSheet extends ConsumerWidget {
  const _HostedMusicMoreSheet({
    required this.onToggleSource,
    required this.onImport,
    required this.onOpenScan,
    required this.onOpenAccounts,
  });

  final ValueChanged<MusicPlatform> onToggleSource;
  final VoidCallback onImport;
  final VoidCallback onOpenScan;
  final VoidCallback onOpenAccounts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final statuses =
        ref
            .watch(musicPlatformLibraryProvider)
            .asData
            ?.value
            .connectedStatuses ??
        const <MusicPlatformStatus>[];
    final availableSources = <MusicPlatform>[
      MusicPlatform.local,
      for (final status in statuses)
        MusicPlatform.fromApiValue(status.platform),
    ];
    final selectedSources = ref.watch(musicDeckSourceSelectionProvider);
    final isTablet = isMobileTabletModal(context);
    return Align(
      alignment: isTablet ? Alignment.center : Alignment.bottomCenter,
      heightFactor: 1.0,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: ClipRRect(
          borderRadius: mobileSheetBorderRadius(context),
          child: Material(
            color: env.sheetSolid,
            child: SafeArea(
              top: false,
              bottom: !isTablet,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const MobileSheetDragHandle(topMargin: 10, bottomMargin: 0),
                    MobileSheetTitleBar(
                      eyebrow: l10n.moduleMusicTitle,
                      title: l10n.musicDeckSources,
                      padding: EdgeInsets.fromLTRB(
                        20,
                        isTablet ? 16 : 12,
                        14,
                        8,
                      ),
                      onClose: () => Navigator.of(context).pop(),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final source in availableSources)
                            FilterChip(
                              selected: selectedSources.contains(source),
                              showCheckmark: true,
                              checkmarkColor: env.accentInk,
                              backgroundColor: env.surfaceRaised,
                              selectedColor: env.accent.withValues(alpha: 0.18),
                              side: BorderSide(
                                color:
                                    selectedSources.contains(source)
                                        ? env.accentInk
                                        : env.line12,
                              ),
                              label: Text(
                                musicDeckSourceLabel(l10n, source),
                                style: TextStyle(
                                  color:
                                      selectedSources.contains(source)
                                          ? env.accentInk
                                          : env.ink,
                                  fontSize: AppTypography.labelSmall,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              onSelected: (_) => onToggleSource(source),
                            ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: env.line10),
                    ListTile(
                      leading: OmniIcon(
                        icon: OmniIcons.upload,
                        size: 20,
                        color: env.ink,
                      ),
                      title: Text(
                        l10n.filesImport,
                        style: TextStyle(
                          color: env.ink,
                          fontSize: AppTypography.bodyMedium,
                        ),
                      ),
                      onTap: onImport,
                    ),
                    ListTile(
                      leading: OmniIcon(
                        icon: OmniIcons.refresh,
                        size: 20,
                        color: env.ink,
                      ),
                      title: Text(
                        l10n.musicStartScan,
                        style: TextStyle(
                          color: env.ink,
                          fontSize: AppTypography.bodyMedium,
                        ),
                      ),
                      subtitle: Text(
                        l10n.musicDeckLocalManagement,
                        style: TextStyle(
                          color: env.inkMuted,
                          fontSize: AppTypography.labelSmall,
                        ),
                      ),
                      onTap: onOpenScan,
                    ),
                    ListTile(
                      leading: Badge(
                        isLabelVisible: statuses.isNotEmpty,
                        child: OmniIcon(
                          icon: OmniIcons.cloud,
                          size: 20,
                          color: env.ink,
                        ),
                      ),
                      title: Text(
                        l10n.musicDeckManageAccounts,
                        style: TextStyle(
                          color: env.ink,
                          fontSize: AppTypography.bodyMedium,
                        ),
                      ),
                      onTap: onOpenAccounts,
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<MediaImportCompletionState?> _importExistingMusicFiles(
  BuildContext context,
  WidgetRef ref,
  List<String> fileNodeIds,
) async {
  final tasks = await ref
      .read(fileBrowserControllerProvider.notifier)
      .requestMediaImports(fileNodeIds: fileNodeIds, mediaType: 'MUSIC');
  if (!context.mounted) return null;
  final taskWaiter = ref.read(mediaImportTaskWaiterProvider);
  for (final task in tasks) {
    await taskWaiter.waitForTerminal(task.taskId);
    if (!context.mounted) return null;
  }
  if (!context.mounted) return null;
  await ref.read(musicCenterControllerProvider.notifier).refresh();
  if (!context.mounted) return null;
  return MediaImportCompletionState.completed;
}

Future<MediaImportCompletionState?> _completeMobileMusicImport(
  BuildContext context,
  WidgetRef ref,
  MediaImportBatchResult result,
) async {
  final waiter = ref.read(mediaImportTaskWaiterProvider);
  for (final imported in result.imported) {
    final taskId = imported.mediaAutoImportTaskId;
    if (taskId == null || taskId.isEmpty) continue;
    await waiter.waitForTerminal(taskId);
    if (!context.mounted) return null;
  }
  if (!context.mounted) return null;
  await ref.read(musicScanJobControllerProvider.notifier).startScan();
  if (!context.mounted) return null;
  await ref.read(musicCenterControllerProvider.notifier).refresh();
  if (!context.mounted) return null;
  return MediaImportCompletionState.completed;
}
