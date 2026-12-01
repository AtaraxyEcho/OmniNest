part of 'music_deck_shell.dart';

/// 来源状态横幅（样例 source-banner）：平台同步异常时提示本地曲库可用
/// 并给重试；有已连接平台时显示连接徽标；无平台数据时不渲染。
class _MobileSourceBanner extends ConsumerWidget {
  const _MobileSourceBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(musicPlatformLibraryProvider);
    if (async.hasError) {
      return MusicDeckGlass(
        opacity: 0.14,
        blur: 12,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          children: [
            const Icon(
              Icons.sync_problem_rounded,
              size: 15,
              color: MusicChromeColors.goldWarning,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n.musicSourceSyncError,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: AppTypography.labelSmall),
              ),
            ),
            TextButton(
              onPressed:
                  () => unawaited(
                    ref
                        .read(musicCenterControllerProvider.notifier)
                        .refreshAfterPlatformChange(),
                  ),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(l10n.commonRetry),
            ),
          ],
        ),
      );
    }
    final connected =
        async.asData?.value.connectedStatuses ?? const <MusicPlatformStatus>[];
    if (connected.isEmpty) {
      return const SizedBox.shrink();
    }
    return MusicDeckGlass(
      opacity: 0.1,
      blur: 12,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          const Icon(
            Icons.cloud_done_outlined,
            size: 14,
            color: MusicChromeColors.tealSoft,
          ),
          const SizedBox(width: 8),
          Text(
            l10n.musicDeckConnectedSources,
            style: TextStyle(
              fontSize: AppTypography.labelSmall,
              color: context.musicColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Wrap(
              spacing: 6,
              children: [
                for (final status in connected)
                  MusicDeckSourceBadge(
                    platform: MusicPlatform.fromApiValue(status.platform),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 右下播放设置悬浮钮（样例 music-settings-fab）：打开睡眠定时/倍速/音质。
class _MobileSettingsFab extends StatelessWidget {
  const _MobileSettingsFab({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SizedBox.square(
      dimension: 48,
      child: IconButton(
        onPressed: onPressed,
        tooltip: l10n.musicPlaybackSettings,
        icon: const Icon(Icons.equalizer_rounded, size: 20),
        style: IconButton.styleFrom(
          backgroundColor: MusicChromeColors.panelBackground,
          foregroundColor: MusicChromeColors.nearWhite,
          side: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
        ),
      ),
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
    required this.onOpenScan,
    required this.onOpenAccounts,
  });

  final ValueChanged<MusicPlatform> onToggleSource;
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
    return SafeArea(
      top: false,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: Material(
              color: env.sheetSolid,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 10),
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: env.line25,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                    child: Text(
                      l10n.musicDeckSources,
                      style: TextStyle(
                        color: env.inkMuted,
                        fontSize: AppTypography.labelSmall,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final source in availableSources)
                          FilterChip(
                            selected: selectedSources.contains(source),
                            showCheckmark: true,
                            backgroundColor: env.surfaceRaised,
                            selectedColor: env.accent.withValues(alpha: 0.18),
                            side: BorderSide(
                              color:
                                  selectedSources.contains(source)
                                      ? env.accentInk
                                      : env.line12,
                            ),
                            label: MusicDeckSourceBadge(platform: source),
                            onSelected: (_) => onToggleSource(source),
                          ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: env.line10),
                  MediaImportButton(
                    subsystemDirectory: 'Music',
                    allowSharedSpace: false,
                    acceptedExtensions: const [
                      'mp3',
                      'flac',
                      'aac',
                      'm4a',
                      'ogg',
                      'opus',
                      'wav',
                      'wma',
                    ],
                    onImportComplete: () async {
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
                    buttonBuilder:
                        (btnContext, {required onPressed, required busy}) =>
                            ListTile(
                              leading: Icon(
                                Icons.upload_file_rounded,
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
                              enabled: !busy,
                              onTap:
                                  onPressed == null
                                      ? null
                                      : () {
                                        Navigator.of(context).pop();
                                        onPressed();
                                      },
                            ),
                  ),
                  ListTile(
                    leading: Icon(
                      Icons.radar_rounded,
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
                      child: Icon(
                        Icons.cloud_sync_outlined,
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
    );
  }
}
