part of 'file_browser_page.dart';

/// 托管态存储统计：原型 `.feature-page` + `.storage-*` 语言的移动版。
///
/// 三格摘要取真实计数，配额与类型分布用 3px 占比条 + 百分比状态丸。稿子里的
/// 14 天增长柱与重复文件清理卡没有对应数据源，因此不实现，避免做出假数据。
class _HostedStorageStatsPage extends ConsumerWidget {
  const _HostedStorageStatsPage({required this.stats});

  final FileStorageStats? stats;

  static FileBrowserFileCategory _categoryOf(String category) {
    final normalized = category.trim();
    return switch (normalized.toUpperCase()) {
      'IMAGE' ||
      'IMAGES' ||
      'PHOTO' ||
      'PHOTOS' ||
      '图片' ||
      '照片' => FileBrowserFileCategory.image,
      'VIDEO' || 'VIDEOS' || '视频' => FileBrowserFileCategory.video,
      'AUDIO' || 'MUSIC' || '音频' || '音乐' => FileBrowserFileCategory.audio,
      'DOCUMENT' ||
      'DOCUMENTS' ||
      'DOC' ||
      '文档' => FileBrowserFileCategory.document,
      'NOVEL' ||
      'BOOK' ||
      'EBOOK' ||
      '小说' ||
      '电子书' => FileBrowserFileCategory.novel,
      'COMIC' || 'MANGA' || '漫画' => FileBrowserFileCategory.comic,
      'ARCHIVE' || 'ZIP' || '压缩包' || '归档' => FileBrowserFileCategory.archive,
      _ => FileBrowserFileCategory.other,
    };
  }

  static String _categoryLabel(String rawCategory, AppLocalizations l10n) {
    final parsed = _categoryOf(rawCategory);
    if (parsed != FileBrowserFileCategory.other) {
      return parsed.labelOf(l10n);
    }
    final trimmed = rawCategory.trim();
    if (trimmed.isEmpty ||
        trimmed.toUpperCase() == 'OTHER' ||
        trimmed == '其他') {
      return parsed.labelOf(l10n);
    }
    // 后端特有聚合项（如「历史版本与回收站」）保留原始分类名，避免全部退化成重复「其他」。
    return trimmed;
  }

  static OmniIconsData _categoryIcon(String rawCategory) {
    final trimmed = rawCategory.trim();
    if (trimmed.contains('回收站') || trimmed.contains('历史版本')) {
      return OmniIcons.trash;
    }
    return _categoryOf(trimmed).omniIcon;
  }

  static MobileStatusTone _quotaTone(String status) {
    return switch (status.toUpperCase()) {
      'EXCEEDED' || 'OVER' => MobileStatusTone.danger,
      'WARNING' || 'NEAR_LIMIT' => MobileStatusTone.warning,
      _ => MobileStatusTone.calm,
    };
  }

  void _retry(WidgetRef ref) {
    unawaited(
      ref
          .read(fileBrowserControllerProvider.notifier)
          .loadSection(FileManagerSection.storageStats),
    );
  }

  String _localizedQuotaStatus(BuildContext context, String status) {
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    return switch (status.trim().toUpperCase()) {
      'OK' || 'NORMAL' || 'HEALTHY' => isZh ? '正常' : 'Normal',
      'WARNING' || 'WARN' || 'NEAR_LIMIT' => isZh ? '接近上限' : 'Near limit',
      'EXCEEDED' ||
      'CRITICAL' ||
      'OVER_QUOTA' ||
      'FULL' => isZh ? '已超配额' : 'Exceeded',
      'UNLIMITED' => AppLocalizations.of(context).filesStorageQuotaUnlimited,
      _ => status,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final current = stats;
    if (current == null) {
      return SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _HostedSectionMetaRow(text: l10n.filesStorageStatsDesc),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              child: EnvEmptyState(
                icon: OmniIcons.cloud,
                title: l10n.filesStorageEmptyTitle,
                message: l10n.filesStorageEmptyMessage,
                actionLabel: l10n.filesStorageRetry,
                onAction: () => _retry(ref),
              ),
            ),
          ],
        ),
      );
    }

    final usedBytes = current.usedBytes;
    final types = current.typeDistribution;
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _HostedSectionMetaRow(
            text:
                current.isQuotaUnlimited
                    ? l10n.filesStorageQuotaUnlimited
                    : l10n.filesStorageQuotaLine(
                      formatFileSize(usedBytes),
                      formatFileSize(current.quotaBytes),
                    ),
            action:
                current.isQuotaUnlimited
                    ? null
                    : MobileStatusPill(
                      label: _localizedQuotaStatus(
                        context,
                        current.quotaStatus,
                      ),
                      tone: _quotaTone(current.quotaStatus),
                    ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MobileTransferSummary(
                  entries: [
                    MobileTransferSummaryEntry(
                      value: '${current.totalFiles}',
                      label: l10n.filesStorageSummaryFiles,
                    ),
                    MobileTransferSummaryEntry(
                      value: '${current.totalFolders}',
                      label: l10n.filesStorageSummaryFolders,
                    ),
                    MobileTransferSummaryEntry(
                      value: formatFileSize(usedBytes),
                      label: l10n.filesStorageSummaryUsed,
                    ),
                  ],
                ),
                if (!current.isQuotaUnlimited) ...[
                  const SizedBox(height: 14),
                  MobileTransferRow(
                    icon: OmniIcons.cloud,
                    title: l10n.filesStorageQuotaTitle,
                    detail:
                        '${formatFileSize(usedBytes)} / '
                        '${formatFileSize(current.quotaBytes)}',
                    progress: current.usageRatio,
                    statusLabel: '${(current.usageRatio * 100).round()}%',
                  ),
                ],
                if (types.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(0, 20, 0, 6),
                    child: Text(
                      l10n.filesStorageTypeDistribution.toUpperCase(),
                      style: TextStyle(
                        fontSize: AppTypography.labelMicro,
                        height: 1.45,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w700,
                        color: context.env.groupLabelInk,
                      ),
                    ),
                  ),
                  for (final type in types)
                    MobileTransferRow(
                      icon: _categoryIcon(type.category),
                      title: _categoryLabel(type.category, l10n),
                      detail:
                          '${type.count} · '
                          '${formatFileSize(type.sizeBytes)}',
                      progress:
                          usedBytes <= 0 ? 0.0 : type.sizeBytes / usedBytes,
                      statusLabel:
                          '${usedBytes <= 0 ? 0 : ((type.sizeBytes / usedBytes) * 100).round()}%',
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

extension _FileBrowserFileCategoryOmniIcon on FileBrowserFileCategory {
  /// 类型分布行用稿子同源的手绘描边图标，避免混入 Material 图标。
  OmniIconsData get omniIcon {
    return switch (this) {
      FileBrowserFileCategory.image => OmniIcons.image,
      FileBrowserFileCategory.video => OmniIcons.film,
      FileBrowserFileCategory.audio => OmniIcons.music,
      FileBrowserFileCategory.document ||
      FileBrowserFileCategory.novel ||
      FileBrowserFileCategory.comic => OmniIcons.book,
      FileBrowserFileCategory.archive => OmniIcons.folder,
      _ => OmniIcons.grid,
    };
  }
}
