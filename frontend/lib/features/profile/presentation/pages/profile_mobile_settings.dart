part of 'profile_page.dart';

/// 存储：容量分布与重复文件扫描；实际清理仍在文件存储管理页执行。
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
    final total = rows.fold<int>(0, (sum, row) => sum + row.bytes);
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
                  if (row.bytes > 0 && total > 0)
                    Expanded(
                      flex: math.max(1, (row.bytes / total * 1000).round()),
                      child: ColoredBox(color: row.color),
                    ),
                if (total == 0)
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

/// 服务：网易云账号与本地音乐扫库状态，扫码复用音乐模块既有移动弹层。
class _PmServicesSection extends ConsumerWidget {
  const _PmServicesSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final music = ref.watch(musicCenterControllerProvider).asData?.value;
    final scan = ref.watch(musicScanJobControllerProvider);
    final user = music?.neteaseUserInfo;
    final detail =
        user == null
            ? l10n.musicPlatformNeteaseQrHint
            : '${user.nickname.isEmpty ? l10n.musicPlatformAnonymousUser : user.nickname} · ${l10n.musicPlatformUserId(user.userId)}';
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
          subtitle:
              scan.job == null
                  ? l10n.musicScanIdleHint
                  : l10n.musicScanStatus(
                    scan.job!.id,
                    scan.job!.status,
                    scan.job!.progress,
                    scan.job!.scannedFiles,
                  ),
          onTap: () => context.push('/music/scan'),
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

/// 背景：素材选择与完整显示参数共用移动环境抽屉的同一控制器与控件。
class _PmBackdropSection extends ConsumerWidget {
  const _PmBackdropSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(appBackdropControllerProvider).asData?.value;
    if (state == null) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          _PmGroupLabel(l10n.desktopBackdropLibrary),
          const MobileSkeletonBlock(height: 180),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        _PmGroupLabel(l10n.desktopBackdropLibrary),
        if (state.backdrops.isEmpty)
          Text(
            l10n.envSheetEmpty,
            style: TextStyle(
              fontSize: AppTypography.labelSmall,
              color: context.env.inkMuted,
            ),
          )
        else
          SizedBox(
            height: 126,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: state.backdrops.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final asset = state.backdrops[index];
                final selected = asset.id == state.selectedBackdropId;
                return Semantics(
                  button: true,
                  selected: selected,
                  label: asset.title,
                  child: InkWell(
                    onTap:
                        asset.isSelectable
                            ? () => ref
                                .read(appBackdropControllerProvider.notifier)
                                .selectBackdrop(asset.id)
                            : null,
                    child: Container(
                      width: 150,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color:
                              selected
                                  ? context.env.accentInk
                                  : context.env.line09,
                          width: selected ? 2 : 1,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(13),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (asset.sourceType ==
                                AppBackdropSourceType.bundled)
                              const BundledWallpaperPoster()
                            else
                              AppBackdropImage(
                                url:
                                    asset.thumbnailPath?.isNotEmpty == true
                                        ? asset.thumbnailPath!
                                        : asset.path,
                                cacheKey: 'profile-backdrop:${asset.id}',
                                fit: BoxFit.cover,
                                maxDecodeWidth: 480,
                              ),
                            if (selected)
                              Align(
                                alignment: Alignment.topRight,
                                child: Padding(
                                  padding: const EdgeInsets.all(7),
                                  child: Icon(
                                    Icons.check_circle_rounded,
                                    color: context.env.accent,
                                  ),
                                ),
                              ),
                            Align(
                              alignment: Alignment.bottomCenter,
                              child: Container(
                                width: double.infinity,
                                color: Theme.of(
                                  context,
                                ).colorScheme.scrim.withValues(alpha: 0.5),
                                padding: const EdgeInsets.all(7),
                                child: Text(
                                  asset.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: AppTypography.labelNano,
                                  ),
                                ),
                              ),
                            ),
                          ],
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
          child: TextButton.icon(
            onPressed:
                () =>
                    ref
                        .read(appBackdropControllerProvider.notifier)
                        .addBackdropFiles(),
            icon: const Icon(Icons.add_photo_alternate_outlined),
            label: Text(l10n.portalLocalBackdropAddFiles),
          ),
        ),
        const SizedBox(height: 18),
        const MobileBackdropControls(),
      ],
    );
  }
}

/// 关于：随包版本、服务端主机和真实更新检查。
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
          ),
        if (_info?.latestVersion != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              l10n.settingsNewVersionFound(_info!.latestVersion!),
              style: TextStyle(
                fontSize: AppTypography.labelSmall,
                color: context.env.accentInk,
              ),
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
