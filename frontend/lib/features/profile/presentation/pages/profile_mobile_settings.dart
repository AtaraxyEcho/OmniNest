part of 'profile_page.dart';

/// 存储：容量分布（按总配额比例含剩余空间）与重复文件扫描及清理。
class _PmStorageSection extends ConsumerStatefulWidget {
  const _PmStorageSection();

  @override
  ConsumerState<_PmStorageSection> createState() => _PmStorageSectionState();
}

class _PmStorageSectionState extends ConsumerState<_PmStorageSection> {
  bool _scanning = false;
  FileDuplicateSummary? _summary;

  Future<void> _scan() async {
    if (_scanning) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _scanning = true);
    try {
      final summary = await ref.read(mobileDuplicateScanProvider).scan();
      if (!mounted) return;
      setState(() => _summary = summary);
      final message =
          summary.duplicateGroupCount == 0
              ? summary.filesWithoutVerifiedHash == 0
                  ? l10n.desktopStorageDuplicateScanNone
                  : l10n.desktopStorageDuplicateScanNonePartial
              : l10n.desktopStorageDuplicateScanFound(
                formatFileSize(summary.reclaimableBytes),
              );
      showOmniFeedback(context, message);
      if (summary.filesWithoutVerifiedHash > 0) {
        showOmniFeedback(
          context,
          l10n.desktopStorageDuplicateScanSkipped(
            summary.filesWithoutVerifiedHash.toString(),
          ),
        );
      }
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.desktopStorageFindDuplicates, error),
        severity: OmniFeedbackSeverity.error,
      );
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _openDuplicatesSheet() async {
    final cleaned = await _showMobileDuplicatesSheet(context);
    if (!mounted || cleaned != true) return;
    ref.invalidate(fileStorageStatsProvider);
    await _scan();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final stats = ref.watch(fileStorageStatsProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        _PmGroupLabel(l10n.desktopStorageCloudTitle),
        stats.when(
          loading:
              () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: MobileSkeletonBlock(height: 120),
              ),
          error:
              (error, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    failureToast(l10n, l10n.desktopStorageCloudTitle, error),
                    style: TextStyle(
                      fontSize: AppTypography.labelMicro,
                      color: context.env.statusDanger,
                    ),
                  ),
                  _PmSecondaryButton(
                    label: l10n.coreRetry,
                    onPressed: () => ref.invalidate(fileStorageStatsProvider),
                  ),
                ],
              ),
          data: (value) => _PmStorageDistribution(stats: value),
        ),
        const SizedBox(height: 18),
        _PmGroupLabel(l10n.desktopStorageFindDuplicates),
        if (_summary != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              _summary!.duplicateGroupCount == 0
                  ? _summary!.filesWithoutVerifiedHash == 0
                      ? l10n.desktopStorageDuplicateScanNone
                      : l10n.desktopStorageDuplicateScanNonePartial
                  : l10n.desktopStorageDuplicateScanFound(
                    formatFileSize(_summary!.reclaimableBytes),
                  ),
              style: TextStyle(
                fontSize: AppTypography.labelSmall,
                color: context.env.ink,
              ),
            ),
          ),
        _PmPrimaryButton(
          label:
              _scanning
                  ? l10n.musicScanStatusLabel
                  : l10n.desktopStorageFindDuplicates,
          onPressed: _scanning ? null : () => unawaited(_scan()),
        ),
        if (_summary != null && _summary!.duplicateGroupCount > 0) ...[
          const SizedBox(height: 8),
          _PmSecondaryButton(
            label: l10n.filesDuplicateGroupsTitle,
            onPressed:
                _scanning ? null : () => unawaited(_openDuplicatesSheet()),
          ),
        ],
        const SizedBox(height: 8),
        _PmSecondaryButton(
          label: l10n.desktopNavFiles,
          onPressed: () => context.go('/files?section=storageStats'),
        ),
      ],
    );
  }
}

class _PmStorageDistribution extends StatelessWidget {
  const _PmStorageDistribution({required this.stats});

  final FileStorageStats stats;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final rows = <({String category, String label, int bytes, Color color})>[
      for (final entry in _categories(stats).entries)
        (
          category: entry.key,
          label: _categoryLabel(l10n, entry.key),
          bytes: entry.value,
          color: switch (entry.key) {
            'VIDEO' => scheme.primary,
            'IMAGE' => scheme.tertiary,
            'AUDIO' => scheme.secondary,
            _ => scheme.onSurfaceVariant,
          },
        ),
    ];
    final usedTotal = rows.fold<int>(0, (sum, row) => sum + row.bytes);
    final hasQuota = !stats.isQuotaUnlimited && stats.quotaBytes > 0;
    final denominator =
        hasQuota ? math.max(stats.quotaBytes, usedTotal) : usedTotal;
    final remainingBytes =
        hasQuota ? math.max(0, stats.quotaBytes - usedTotal) : 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          formatFileSize(stats.usedBytes),
          style: TextStyle(
            fontSize: AppTypography.headlineMedium,
            fontWeight: FontWeight.w500,
            color: context.env.ink,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          stats.isQuotaUnlimited
              ? l10n.desktopStorageNoQuota
              : l10n.desktopStorageUsage(
                formatFileSize(stats.usedBytes),
                formatFileSize(stats.quotaBytes),
              ),
          style: TextStyle(
            fontSize: AppTypography.labelNano,
            color: context.env.inkMuted,
          ),
        ),
        const SizedBox(height: 14),
        ClipRRect(
          borderRadius: BorderRadius.circular(7),
          child: SizedBox(
            height: 12,
            child: Row(
              children: [
                for (final row in rows)
                  if (row.bytes > 0 && denominator > 0)
                    Expanded(
                      flex: math.max(
                        1,
                        (row.bytes / denominator * 1000).round(),
                      ),
                      child: ColoredBox(color: row.color),
                    ),
                if (remainingBytes > 0 && denominator > 0)
                  Expanded(
                    flex: math.max(
                      1,
                      (remainingBytes / denominator * 1000).round(),
                    ),
                    child: ColoredBox(color: context.env.line12),
                  ),
                if (denominator == 0)
                  Expanded(child: ColoredBox(color: context.env.line12)),
              ],
            ),
          ),
        ),
        if (stats.typeDistribution.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              l10n.desktopStorageNoBreakdown,
              style: TextStyle(
                fontSize: AppTypography.labelMicro,
                color: context.env.inkMuted,
              ),
            ),
          )
        else
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: row.color,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      row.label,
                      style: TextStyle(
                        fontSize: AppTypography.labelMicro,
                        color: context.env.inkMuted,
                      ),
                    ),
                  ),
                  Text(
                    formatFileSize(row.bytes),
                    style: TextStyle(
                      fontSize: AppTypography.labelMicro,
                      color: context.env.ink,
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }

  Map<String, int> _categories(FileStorageStats stats) {
    final result = <String, int>{};
    for (final item in stats.typeDistribution) {
      final category = switch (item.category.toUpperCase()) {
        'VIDEO' || 'IMAGE' || 'AUDIO' => item.category.toUpperCase(),
        _ => 'DOCUMENT',
      };
      result.update(
        category,
        (value) => value + item.sizeBytes,
        ifAbsent: () => item.sizeBytes,
      );
    }
    return result;
  }

  String _categoryLabel(AppLocalizations l10n, String category) =>
      switch (category) {
        'VIDEO' => l10n.desktopStorageVideo,
        'IMAGE' => l10n.desktopStoragePhotos,
        'AUDIO' => l10n.desktopStorageMusic,
        _ => l10n.desktopStorageDocuments,
      };
}

/// 服务：网易云账号、本地曲目数展示与页内确认触发扫库。
class _PmServicesSection extends ConsumerWidget {
  const _PmServicesSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final music = ref.watch(musicCenterControllerProvider).asData?.value;
    final scan = ref.watch(musicScanJobControllerProvider);
    final user = music?.neteaseUserInfo;
    final trackCount = music?.dashboard.trackCount;
    final detail =
        user == null
            ? l10n.musicPlatformNeteaseQrHint
            : '${user.nickname.isEmpty ? l10n.musicPlatformAnonymousUser : user.nickname} · ${l10n.musicPlatformUserId(user.userId)}';
    final scanDetail =
        scan.job == null
            ? l10n.musicScanIdleHint
            : l10n.musicScanStatus(
              scan.job!.id,
              scan.job!.status,
              scan.job!.progress,
              scan.job!.scannedFiles,
            );
    final localSubtitle =
        trackCount == null
            ? scanDetail
            : '$trackCount ${l10n.desktopMusicTracks} · $scanDetail';
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        _PmGroupLabel(l10n.desktopConnectedServices),
        _PmRow(
          icon: Icons.link_rounded,
          label: l10n.musicPlatformNeteaseName,
          subtitle: detail,
          onTap:
              user == null
                  ? () => unawaited(PlatformLoginSheet.show(context))
                  : null,
          trailing:
              user == null
                  ? const Icon(Icons.chevron_right_rounded, size: 18)
                  : TextButton(
                    onPressed: () => unawaited(_logout(context, ref)),
                    child: Text(l10n.musicPlatformLogout),
                  ),
        ),
        _PmRow(
          icon: Icons.library_music_outlined,
          label: l10n.filesLocalLibrary,
          subtitle: localSubtitle,
          onTap: () => context.push('/music/scan'),
          trailing: TextButton(
            onPressed:
                scan.polling
                    ? null
                    : () => unawaited(_confirmAndScanLocalMusic(context, ref)),
            child: Text(
              scan.polling ? l10n.musicScanStatusLabel : l10n.coreConfirm,
            ),
          ),
        ),
        const SizedBox(height: 16),
        _PmGroupLabel(l10n.desktopServicesOther),
        _PmRow(
          icon: Icons.radio_outlined,
          label: l10n.desktopLastFmScrobbling,
          subtitle: l10n.desktopLastFmUnavailable,
          trailing: Text(l10n.adminNotConfigured),
        ),
      ],
    );
  }

  Future<void> _confirmAndScanLocalMusic(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showMobileConfirmSheet(
      context,
      title: l10n.filesLocalLibrary,
      message: l10n.musicScanStartConfirmMessage,
      confirmLabel: l10n.coreConfirm,
    );
    if (!confirmed || !context.mounted) return;
    try {
      await ref.read(musicScanJobControllerProvider.notifier).startScan();
      if (!context.mounted) return;
      showOmniFeedback(context, l10n.musicScanQueued);
    } on Object catch (error) {
      if (!context.mounted) return;
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.filesLocalLibrary, error),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showMobileConfirmSheet(
      context,
      title: l10n.musicPlatformLogoutConfirmTitle,
      message: l10n.musicPlatformLogoutConfirmMessage,
      confirmLabel: l10n.musicPlatformLogout,
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    try {
      await ref
          .read(musicCenterControllerProvider.notifier)
          .platformLogout('netease');
      if (!context.mounted) return;
      showOmniFeedback(context, l10n.musicPlatformLogoutSuccess);
    } on Object catch (error) {
      if (!context.mounted) return;
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.musicPlatformLogout, error),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }
}

/// 关于：随包版本、服务端主机、常驻最新版本状态与真实更新检查。
class _PmAboutSection extends ConsumerStatefulWidget {
  const _PmAboutSection();

  @override
  ConsumerState<_PmAboutSection> createState() => _PmAboutSectionState();
}

class _PmAboutSectionState extends ConsumerState<_PmAboutSection> {
  bool _checking = false;
  AppVersionInfo? _info;
  String? _failure;

  Future<void> _check() async {
    if (_checking) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _checking = true;
      _failure = null;
      _info = null;
    });
    try {
      final info =
          await ref.read(appVersionControllerProvider).checkForUpdate();
      if (!mounted) return;
      setState(() => _info = info);
      final latest = info?.latestVersion;
      if (latest == null) {
        showOmniFeedback(context, l10n.settingsAlreadyLatest);
      } else {
        showOmniFeedback(context, l10n.settingsNewVersionFound(latest));
      }
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _failure = errorReason(error, l10n));
      showOmniFeedback(
        context,
        l10n.settingsCheckUpdateFailed(errorReason(error, l10n)),
        severity: OmniFeedbackSeverity.error,
      );
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _open(String url) async {
    final opened = await ref.read(profileUpdateLinkProvider).open(url);
    if (!mounted || opened) return;
    showOmniFeedback(
      context,
      '${AppLocalizations.of(context).settingsOpenDownloadPage}: $url',
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final version = ref.watch(profileAppVersionProvider).asData?.value;
    final host =
        Uri.tryParse(ref.watch(appEnvironmentProvider)?.apiBaseUrl ?? '')?.host;
    final download = _info?.downloadUrl ?? _info?.releaseNotesUrl;
    final hasNewVersion = _info?.latestVersion != null;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        _PmGroupLabel(l10n.profileGroupAbout),
        _PmRow(
          icon: Icons.auto_awesome_rounded,
          label: 'OmniNest',
          subtitle: version == null ? l10n.settingsAboutHint : 'v$version',
        ),
        _PmRow(
          icon: Icons.dns_outlined,
          label: l10n.profileServerAddress,
          subtitle: host?.isNotEmpty == true ? host! : '—',
        ),
        if (_failure != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              _failure!,
              style: TextStyle(
                fontSize: AppTypography.labelMicro,
                color: context.env.statusDanger,
              ),
            ),
          )
        else if (hasNewVersion)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              l10n.settingsNewVersionFound(_info!.latestVersion!),
              style: TextStyle(
                fontSize: AppTypography.labelSmall,
                color: context.env.accentInk,
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Icon(
                  Icons.check_circle_outline_rounded,
                  size: 16,
                  color: context.env.accentInk,
                ),
                const SizedBox(width: 6),
                Text(
                  l10n.settingsAlreadyLatest,
                  style: TextStyle(
                    fontSize: AppTypography.labelSmall,
                    color: context.env.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        _PmPrimaryButton(
          label: l10n.settingsCheckUpdate,
          onPressed: _checking ? null : () => unawaited(_check()),
        ),
        if (download != null && download.isNotEmpty) ...[
          const SizedBox(height: 8),
          _PmSecondaryButton(
            label: l10n.settingsOpenDownloadPage,
            onPressed: () => unawaited(_open(download)),
          ),
        ],
        const SizedBox(height: 20),
        Center(
          child: Text(
            l10n.profileFooterTag,
            style: TextStyle(
              fontSize: AppTypography.labelNano,
              color: context.env.inkFaint,
            ),
          ),
        ),
      ],
    );
  }
}
