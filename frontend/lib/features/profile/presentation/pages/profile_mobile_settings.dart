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
    final hPad = _pmSectionHPad(context);
    return ListView(
      padding: EdgeInsets.fromLTRB(
        hPad,
        8,
        hPad,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        MobileSettingsGroupCard(
          title: l10n.desktopStorageCloudTitle,
          padding: const EdgeInsets.all(16),
          showDividers: false,
          children: [
            stats.when(
              loading: () => const MobileSkeletonBlock(height: 120),
              error:
                  (error, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        failureToast(
                          l10n,
                          l10n.desktopStorageCloudTitle,
                          error,
                        ),
                        style: TextStyle(
                          fontSize: AppTypography.labelMicro,
                          color: context.env.statusDanger,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _PmSecondaryButton(
                        label: l10n.coreRetry,
                        onPressed:
                            () => ref.invalidate(fileStorageStatsProvider),
                      ),
                    ],
                  ),
              data: (value) => _PmStorageDistribution(stats: value),
            ),
          ],
        ),
        const SizedBox(height: 22),
        MobileSettingsGroupCard(
          children: [
            _PmRow(
              icon: Icons.storage_rounded,
              label:
                  _scanning
                      ? l10n.musicScanStatusLabel
                      : l10n.desktopStorageFindDuplicates,
              subtitle:
                  _summary == null
                      ? ''
                      : _summary!.duplicateGroupCount == 0
                      ? (_summary!.filesWithoutVerifiedHash == 0
                          ? l10n.desktopStorageDuplicateScanNone
                          : l10n.desktopStorageDuplicateScanNonePartial)
                      : l10n.desktopStorageDuplicateScanFound(
                        formatFileSize(_summary!.reclaimableBytes),
                      ),
              showDivider: false,
              onTap: _scanning ? null : () => unawaited(_scan()),
            ),
            if (_summary != null && _summary!.duplicateGroupCount > 0)
              _PmRow(
                icon: Icons.info_outline_rounded,
                label: l10n.filesDuplicateGroupsTitle,
                showDivider: false,
                onTap:
                    _scanning ? null : () => unawaited(_openDuplicatesSheet()),
              ),
          ],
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
    final rows = <({String category, String label, int bytes, Color color})>[
      for (final entry in _categories(stats).entries)
        (
          category: entry.key,
          label: _categoryLabel(l10n, entry.key),
          bytes: entry.value,
          color: switch (entry.key) {
            'VIDEO' => TabletV2Tokens.kindDotVideo,
            'IMAGE' => TabletV2Tokens.kindDotImage,
            'AUDIO' => TabletV2Tokens.kindDotAudio,
            _ => TabletV2Tokens.kindDotDocument,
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
            fontFamily: AppTypography.serifFamily,
            fontFamilyFallback: AppTypography.serifFamilyFallback,
            fontSize: AppTypography.displayLarge,
            fontWeight: FontWeight.w400,
            height: 1.0,
            color: context.env.ink,
            fontFeatures: const [FontFeature.tabularFigures()],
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
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 10,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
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
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              l10n.desktopStorageNoBreakdown,
              style: TextStyle(
                fontSize: AppTypography.labelMicro,
                color: context.env.inkMuted,
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(top: 14),
            // 360dp 窄屏用动态 2 列宽度，避免固定 140dp 导致 140+16+140>288 折成单列。
            child: LayoutBuilder(
              builder: (context, constraints) {
                final itemWidth = ((constraints.maxWidth - 16) / 2).clamp(
                  110.0,
                  double.infinity,
                );
                return Wrap(
                  spacing: 16,
                  runSpacing: 10,
                  children: [
                    for (final row in rows)
                      SizedBox(
                        width: itemWidth,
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
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                row.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: AppTypography.labelMicro,
                                  color: context.env.inkMuted,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              formatFileSize(row.bytes),
                              style: TextStyle(
                                fontSize: AppTypography.labelMicro,
                                fontWeight: FontWeight.w600,
                                color: context.env.ink,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
      ],
    );
  }

  Map<String, int> _categories(FileStorageStats stats) {
    final result = <String, int>{};
    for (final item in stats.typeDistribution) {
      final raw = item.category.trim();
      final upper = raw.toUpperCase();
      final category = switch (upper) {
        'VIDEO' || 'VIDEOS' || '视频' || '影视' => 'VIDEO',
        'IMAGE' || 'IMAGES' || 'PHOTO' || 'PHOTOS' || '图片' || '照片' => 'IMAGE',
        'AUDIO' || 'AUDIOS' || 'MUSIC' || '音频' || '音乐' => 'AUDIO',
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
    final hPad = _pmSectionHPad(context);
    return ListView(
      padding: EdgeInsets.fromLTRB(
        hPad,
        8,
        hPad,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        _PmGroupLabel(l10n.desktopConnectedServices),
        MobileSettingsGroupCard(
          children: [
            _PmRow(
              icon: Icons.link_rounded,
              label: l10n.musicPlatformNeteaseName,
              subtitle: detail,
              showChevron: false,
              showDivider: false,
              onTap:
                  user == null
                      ? () => unawaited(PlatformLoginSheet.show(context))
                      : null,
              trailing:
                  user == null
                      ? _PmServicePillButton(
                        label: l10n.musicPlatformQrAction,
                        onPressed:
                            () => unawaited(PlatformLoginSheet.show(context)),
                      )
                      : _PmServicePillButton(
                        label: l10n.musicPlatformLogout,
                        destructive: true,
                        onPressed: () => unawaited(_logout(context, ref)),
                      ),
            ),
            _PmRow(
              icon: Icons.library_music_outlined,
              label: l10n.filesLocalLibrary,
              subtitle: localSubtitle,
              showChevron: false,
              showDivider: false,
              onTap: () => context.push('/music/scan'),
              trailing: _PmServicePillButton(
                label:
                    scan.polling
                        ? l10n.musicScanStatusLabel
                        : l10n.portalQuickScan,
                accent: true,
                onPressed:
                    scan.polling
                        ? null
                        : () =>
                            unawaited(_confirmAndScanLocalMusic(context, ref)),
              ),
            ),
          ],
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

/// 已连接服务行尾胶囊操作钮（对齐原型 `settings.css:121` `.sv-btn`）。
class _PmServicePillButton extends StatelessWidget {
  const _PmServicePillButton({
    required this.label,
    required this.onPressed,
    this.destructive = false,
    this.accent = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool destructive;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final disabled = onPressed == null;
    final foreground =
        disabled
            ? env.inkMuted
            : destructive
            ? env.statusDanger
            : accent
            ? env.accentInk
            : env.ink;
    final borderColor =
        destructive ? env.statusDanger.withValues(alpha: 0.28) : env.line12;
    return MobilePressable(
      semanticLabel: label,
      onTap: onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: env.surfaceTint,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: borderColor),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: foreground,
            fontSize: AppTypography.labelSmall,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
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
    final versionLine = [
      version == null ? l10n.settingsAboutHint : 'v$version',
      if (host?.isNotEmpty == true) host!,
    ].join(' · ');
    final hPad = _pmSectionHPad(context);
    return ListView(
      padding: EdgeInsets.fromLTRB(
        hPad,
        8,
        hPad,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        // 对齐原型 Settings.tsx:279-290 `.m-about`：单张居中卡片 + 28px Serif 标题 + 紧凑居中按钮。
        MobileSettingsGroupCard(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 26, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'OmniNest',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: AppTypography.serifFamily,
                      fontFamilyFallback: AppTypography.serifFamilyFallback,
                      // ignore: font_size_whitelist
                      fontSize: 28,
                      fontWeight: FontWeight.w400,
                      height: 1.1,
                      color: context.env.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    versionLine,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: AppTypography.labelSmall,
                      color: context.env.inkMuted,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (_failure != null)
                    Text(
                      _failure!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: AppTypography.labelMicro,
                        color: context.env.statusDanger,
                      ),
                    )
                  else if (hasNewVersion)
                    Text(
                      l10n.settingsNewVersionFound(_info!.latestVersion!),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: AppTypography.labelSmall,
                        color: context.env.accentInk,
                      ),
                    )
                  else if (_info != null)
                    Text(
                      l10n.settingsAlreadyLatest,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: AppTypography.labelSmall,
                        color: context.env.inkMuted,
                      ),
                    ),
                  const SizedBox(height: 18),
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: 180,
                        maxWidth: 240,
                      ),
                      child: _PmPrimaryButton(
                        label: l10n.settingsCheckUpdate,
                        onPressed: _checking ? null : () => unawaited(_check()),
                      ),
                    ),
                  ),
                  if (download != null && download.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: 180,
                          maxWidth: 240,
                        ),
                        child: _PmSecondaryButton(
                          label: l10n.settingsOpenDownloadPage,
                          onPressed: () => unawaited(_open(download)),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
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
