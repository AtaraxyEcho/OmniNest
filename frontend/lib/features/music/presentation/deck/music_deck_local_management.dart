part of 'music_deck_content.dart';

/// 本地资源分区：导入、刮削、扫描入口与曲目行的编辑/删除动作。
class _LocalManagementContent extends ConsumerWidget {
  const _LocalManagementContent({required this.center, super.key});

  final MusicCenterState center;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scanJob = ref.watch(musicScanJobControllerProvider);
    final activeScan = scanJob.job ?? center.lastScanJob;
    final scanRunning = scanJob.polling;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ContentHeader(
          title: l10n.musicDeckLocalManagement,
          subtitle: l10n.musicLocalManagementSubtitle,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 三个操作按钮统一为描边样式 + 中性前景，
              // 不使用主题 primary（模块语境下为绿色）。
              MediaImportButton(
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
                  // 上传完成后立即扫描，把新文件导入曲库并刷新列表。
                  await ref
                      .read(musicScanJobControllerProvider.notifier)
                      .startScan();
                  if (!context.mounted) {
                    return;
                  }
                  await ref
                      .read(musicCenterControllerProvider.notifier)
                      .refresh();
                },
                onImportCompleteWithOptions: (
                  result, {
                  required matchMetadata,
                }) async {
                  final waiter = ref.read(mediaImportTaskWaiterProvider);
                  for (final imported in result.imported) {
                    final taskId = imported.mediaAutoImportTaskId;
                    if (taskId == null || taskId.isEmpty) continue;
                    await waiter.waitForTerminal(taskId);
                    if (!context.mounted) return null;
                  }
                  if (!context.mounted) return null;
                  await ref
                      .read(musicScanJobControllerProvider.notifier)
                      .startScan();
                  if (!context.mounted) return null;
                  await ref
                      .read(musicCenterControllerProvider.notifier)
                      .refresh();
                  return MediaImportCompletionState.completed;
                },
                onExistingFilesPicked: ({
                  required fileNodeIds,
                  required spaceType,
                  required matchMetadata,
                }) async {
                  final tasks = await ref
                      .read(fileBrowserControllerProvider.notifier)
                      .requestMediaImports(
                        fileNodeIds: fileNodeIds,
                        mediaType: 'MUSIC',
                      );
                  final waiter = ref.read(mediaImportTaskWaiterProvider);
                  for (final task in tasks) {
                    await waiter.waitForTerminal(task.taskId);
                    if (!context.mounted) return null;
                  }
                  if (!context.mounted) return null;
                  await ref
                      .read(musicCenterControllerProvider.notifier)
                      .refresh();
                  return MediaImportCompletionState.completed;
                },
                style: ImportButtonStyle.outlinedButton,
                color: context.musicColors.onSurface,
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: () => _confirmScrapeLibrary(context, ref),
                style: OutlinedButton.styleFrom(
                  foregroundColor: context.musicColors.onSurface,
                ),
                icon: const Icon(
                  Icons.travel_explore_rounded,
                  size: AppControlTokens.buttonIconSize,
                ),
                label: Text(l10n.musicScrapeLibrary),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed:
                    scanRunning ? null : () => _confirmStartScan(context, ref),
                style: OutlinedButton.styleFrom(
                  foregroundColor: context.musicColors.onSurface,
                ),
                icon: const Icon(
                  Icons.radar_rounded,
                  size: AppControlTokens.buttonIconSize,
                ),
                label: Text(l10n.musicStartScan),
              ),
            ],
          ),
        ),
        if (activeScan != null) ...[
          const SizedBox(height: 12),
          Text(
            l10n.musicScanStatus(
              activeScan.id,
              activeScan.status,
              activeScan.progress,
              activeScan.scannedFiles,
            ),
            style: TextStyle(
              color: context.musicColors.onSurfaceVariant,
              fontSize: AppTypography.bodySmall,
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: activeScan.progress > 0 ? activeScan.progress / 100 : null,
              minHeight: 4,
            ),
          ),
          if (activeScan.message != null && activeScan.message!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              activeScan.message!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.musicColors.onSurfaceVariant,
                fontSize: AppTypography.bodySmall,
              ),
            ),
          ],
          if (scanJob.timedOut)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                l10n.musicScanPollTimeout,
                style: TextStyle(
                  color: context.musicColors.onSurfaceVariant,
                  fontSize: AppTypography.bodySmall,
                ),
              ),
            ),
        ],
        const SizedBox(height: 16),
        Expanded(
          child:
              center.tracks.isEmpty
                  ? _InlineEmpty(message: l10n.musicNoMetadataHint)
                  : ListView.separated(
                    itemCount: center.tracks.length,
                    separatorBuilder:
                        (context, index) => Divider(
                          color: context.musicColors.outline,
                          height: 1,
                        ),
                    itemBuilder: (context, index) {
                      final track = center.tracks[index];
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        leading: SizedBox.square(
                          dimension: 44,
                          child: MusicDeckArtwork(
                            title: track.title,
                            imageUrl: track.listCoverUrl,
                          ),
                        ),
                        title: Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.musicColors.onSurface,
                          ),
                        ),
                        subtitle: Text(
                          '${track.artistName} · ${track.albumTitle}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.musicColors.onSurfaceVariant,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: l10n.musicEditMetadata,
                              onPressed: () => _editMetadata(context, track),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            IconButton(
                              tooltip: l10n.musicDeleteLocalTrack,
                              onPressed:
                                  () => _deleteTrackHandler(context, ref)(
                                    MusicPlayableItem.local(track),
                                  ),
                              icon: Icon(
                                Icons.delete_outline_rounded,
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
        ),
      ],
    );
  }

  /// 打开元数据编辑弹窗；保存成功后给一次全局瞬时成功反馈。
  Future<void> _editMetadata(BuildContext context, MusicTrack track) async {
    final saved =
        MobileShellScope.isHosted(context)
            ? await showMusicMetadataEditMobileSheet(
              context: context,
              trackId: track.id,
              initialTrack: track,
            )
            : await showMusicMetadataEditDialog(
              context: context,
              trackId: track.id,
            );
    if (saved != true || !context.mounted) {
      return;
    }
    showOmniFeedback(
      context,
      AppLocalizations.of(context).musicMetadataSaved,
      severity: OmniFeedbackSeverity.success,
    );
  }
}
