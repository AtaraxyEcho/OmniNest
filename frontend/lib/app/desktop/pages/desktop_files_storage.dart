part of 'desktop_files_page.dart';

/// 文件存储统计页：容量总览 + 多段式彩色占比条 + 4 格 KPI 指标卡 + 分类明细网格 + 快捷清理入口。
class _StorageSection extends StatelessWidget {
  const _StorageSection({required this.stats, this.onOpenSection});

  final FileStorageStats? stats;
  final ValueChanged<FileManagerSection>? onOpenSection;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final value = stats;
    if (value == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 54),
        child: DesktopEmpty(
          icon: DesktopIcons.panel,
          message: l10n.filesStorageEmptyMessage,
          actionLabel: null,
        ),
      );
    }

    final distribution = List<FileTypeStats>.of(value.typeDistribution)
      ..sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes));
    final totalCategoryBytes = distribution.fold<int>(
      0,
      (sum, entry) => sum + math.max(0, entry.sizeBytes),
    );
    final shareDenominator =
        value.usedBytes > 0
            ? value.usedBytes
            : (totalCategoryBytes > 0 ? totalCategoryBytes : 1);
    final quotaFraction =
        value.isQuotaUnlimited || value.quotaBytes <= 0
            ? null
            : (value.usedBytes / value.quotaBytes).clamp(0.0, 1.0);
    final quotaPercentText =
        quotaFraction == null ? null : '${(quotaFraction * 100).round()}%';

    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1) 容量总览与多段占比条卡片
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: skin.raise,
              borderRadius: BorderRadius.circular(DesktopMetrics.radiusLarge),
              border: Border.all(color: skin.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.desktopFilesGroupStorage,
                            style: DesktopType.eyebrow(skin.text3),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                formatFileSize(value.usedBytes),
                                style: DesktopType.display(skin.text).copyWith(
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Flexible(
                                child: Text(
                                  value.isQuotaUnlimited
                                      ? '/ ${l10n.desktopStorageNoQuota}'
                                      : '/ ${formatFileSize(value.quotaBytes)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: DesktopType.body(skin.text3),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (quotaPercentText != null)
                      DesktopChip(quotaPercentText, tone: skin.accent)
                    else
                      DesktopChip(l10n.desktopStorageNoQuota),
                  ],
                ),
                const SizedBox(height: 18),
                _SegmentedStorageBar(
                  entries: distribution,
                  totalBytes: shareDenominator,
                  skin: skin,
                ),
                if (distribution.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 16,
                    runSpacing: 8,
                    children: [
                      for (final entry in distribution)
                        _StorageLegendChip(
                          color: _storageCategoryColor(entry.category, skin),
                          label: entry.category,
                          size: formatFileSize(entry.sizeBytes),
                        ),
                    ],
                  ),
                ],
                if (quotaFraction != null) ...[
                  const SizedBox(height: 16),
                  Divider(height: 1, color: skin.line),
                  const SizedBox(height: 12),
                  DesktopProgress(
                    fraction: quotaFraction,
                    label: l10n.desktopFilesStorageUsed(
                      formatFileSize(value.usedBytes),
                      formatFileSize(value.quotaBytes),
                    ),
                    large: true,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          // 2) 4 格结构化 KPI 指标卡
          LayoutBuilder(
            builder: (context, constraints) {
              final twoCols = constraints.maxWidth < 680;
              final tiles = <Widget>[
                _StorageKpiTile(
                  icon: DesktopIcons.file,
                  tone:
                      skin.isDark
                          ? DesktopPalette.kindImage
                          : DesktopPalette.kindImageLight,
                  label: l10n.filesCurrentViewTotal,
                  value: '${value.totalFiles}',
                ),
                _StorageKpiTile(
                  icon: DesktopIcons.folderFilled,
                  tone:
                      skin.isDark
                          ? DesktopPalette.kindFolder
                          : DesktopPalette.kindFolderLight,
                  label: l10n.filesStorageSummaryFolders,
                  value: '${value.totalFolders}',
                ),
                _StorageKpiTile(
                  icon: DesktopIcons.server,
                  tone: skin.accent,
                  label: l10n.desktopFilesGroupStorage,
                  value: formatFileSize(value.usedBytes),
                ),
                _StorageKpiTile(
                  icon: DesktopIcons.panel,
                  tone:
                      skin.isDark
                          ? DesktopPalette.kindAudio
                          : DesktopPalette.kindAudioLight,
                  label: l10n.desktopFilesSize,
                  value:
                      value.isQuotaUnlimited
                          ? l10n.desktopStorageNoQuota
                          : formatFileSize(value.quotaBytes),
                ),
              ];
              if (twoCols) {
                return Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: tiles[0]),
                        const SizedBox(width: 12),
                        Expanded(child: tiles[1]),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(child: tiles[2]),
                        const SizedBox(width: 12),
                        Expanded(child: tiles[3]),
                      ],
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  for (var i = 0; i < tiles.length; i++) ...[
                    if (i > 0) const SizedBox(width: 12),
                    Expanded(child: tiles[i]),
                  ],
                ],
              );
            },
          ),
          // 3) 分类容量明细卡片网格
          if (distribution.isNotEmpty) ...[
            const SizedBox(height: 20),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 680 ? 2 : 1;
                final gap = 12.0;
                final tileWidth =
                    (constraints.maxWidth - gap * (columns - 1)) / columns;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final entry in distribution)
                      SizedBox(
                        width: tileWidth,
                        child: _StorageCategoryCard(
                          entry: entry,
                          totalBytes: shareDenominator,
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
          if (onOpenSection != null) ...[
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                DesktopButton(
                  label: l10n.filesRecycleBin,
                  icon: DesktopIcons.trash,
                  variant: DesktopButtonVariant.soft,
                  subtle: true,
                  onPressed:
                      () => onOpenSection!(FileManagerSection.recycleBin),
                ),
                DesktopButton(
                  label: l10n.filesExternalStorage,
                  icon: DesktopIcons.server,
                  variant: DesktopButtonVariant.soft,
                  subtle: true,
                  onPressed:
                      () => onOpenSection!(FileManagerSection.externalStorage),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SegmentedStorageBar extends StatelessWidget {
  const _SegmentedStorageBar({
    required this.entries,
    required this.totalBytes,
    required this.skin,
  });

  final List<FileTypeStats> entries;
  final int totalBytes;
  final DesktopSkin skin;

  @override
  Widget build(BuildContext context) {
    final visible = entries
        .where((entry) => entry.sizeBytes > 0)
        .toList(growable: false);
    if (visible.isEmpty || totalBytes <= 0) {
      return Container(
        height: 10,
        decoration: BoxDecoration(
          color: skin.line,
          borderRadius: BorderRadius.circular(DesktopMetrics.radiusPill),
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(DesktopMetrics.radiusPill),
      child: Container(
        height: 10,
        color: skin.line,
        child: Row(
          children: [
            for (var i = 0; i < visible.length; i++) ...[
              if (i > 0) const SizedBox(width: 2),
              Expanded(
                flex: math.max(
                  1,
                  ((visible[i].sizeBytes / totalBytes) * 1000).round(),
                ),
                child: ColoredBox(
                  color: _storageCategoryColor(visible[i].category, skin),
                  child: const SizedBox.expand(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StorageLegendChip extends StatelessWidget {
  const _StorageLegendChip({
    required this.color,
    required this.label,
    required this.size,
  });

  final Color color;
  final String label;
  final String size;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: DesktopType.caption(skin.text2)),
        const SizedBox(width: 5),
        Text(size, style: DesktopType.numeric(skin.text3)),
      ],
    );
  }
}

class _StorageKpiTile extends StatelessWidget {
  const _StorageKpiTile({
    required this.icon,
    required this.tone,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color tone;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: skin.raise,
        borderRadius: BorderRadius.circular(DesktopMetrics.radius),
        border: Border.all(color: skin.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: tone.withValues(alpha: skin.isDark ? 0.18 : 0.14),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: tone.withValues(alpha: skin.isDark ? 0.28 : 0.22),
                  ),
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 15, color: tone),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DesktopType.caption(skin.text3),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DesktopType.statValue(
              skin.text,
            ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ],
      ),
    );
  }
}

class _StorageCategoryCard extends StatelessWidget {
  const _StorageCategoryCard({required this.entry, required this.totalBytes});

  final FileTypeStats entry;
  final int totalBytes;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final tone = _storageCategoryColor(entry.category, skin);
    final icon = _storageCategoryIcon(entry.category);
    final fraction =
        totalBytes <= 0 ? 0.0 : (entry.sizeBytes / totalBytes).clamp(0.0, 1.0);
    final percentLabel =
        fraction > 0 && fraction < 0.005
            ? '<1%'
            : '${(fraction * 100).toStringAsFixed(fraction >= 0.1 ? 0 : 1)}%';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: skin.raise,
        borderRadius: BorderRadius.circular(DesktopMetrics.radius),
        border: Border.all(color: skin.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: tone.withValues(alpha: skin.isDark ? 0.18 : 0.14),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: tone.withValues(alpha: skin.isDark ? 0.28 : 0.22),
                  ),
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 17, color: tone),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  entry.category,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DesktopType.bodyStrong(skin.text),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatFileSize(entry.sizeBytes),
                style: DesktopType.denseStrong(
                  skin.text,
                ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 42,
                child: Text(
                  percentLabel,
                  textAlign: TextAlign.right,
                  style: DesktopType.numeric(skin.text3),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          DesktopProgress(fraction: fraction, color: tone),
        ],
      ),
    );
  }
}

Color _storageCategoryColor(String rawCategory, DesktopSkin skin) {
  final lower = rawCategory.toLowerCase();
  final dark = skin.isDark;
  if (lower.contains('图') ||
      lower.contains('photo') ||
      lower.contains('image')) {
    return dark ? DesktopPalette.kindImage : DesktopPalette.kindImageLight;
  }
  if (lower.contains('视频') || lower.contains('video')) {
    return dark ? DesktopPalette.kindVideo : DesktopPalette.kindVideoLight;
  }
  if (lower.contains('音') ||
      lower.contains('audio') ||
      lower.contains('music')) {
    return dark ? DesktopPalette.kindAudio : DesktopPalette.kindAudioLight;
  }
  if (lower.contains('文档') || lower.contains('doc') || lower.contains('pdf')) {
    return dark
        ? DesktopPalette.kindDocument
        : DesktopPalette.kindDocumentLight;
  }
  if (lower.contains('压缩') ||
      lower.contains('archive') ||
      lower.contains('zip')) {
    return dark ? DesktopPalette.kindArchive : DesktopPalette.kindArchiveLight;
  }
  if (lower.contains('回收') ||
      lower.contains('版本') ||
      lower.contains('trash') ||
      lower.contains('version')) {
    return dark ? DesktopPalette.kindText : DesktopPalette.kindTextLight;
  }
  return dark ? DesktopPalette.kindFolder : DesktopPalette.kindFolderLight;
}

IconData _storageCategoryIcon(String rawCategory) {
  final lower = rawCategory.toLowerCase();
  if (lower.contains('图') ||
      lower.contains('photo') ||
      lower.contains('image')) {
    return DesktopIcons.image;
  }
  if (lower.contains('视频') || lower.contains('video')) {
    return DesktopIcons.film;
  }
  if (lower.contains('音') ||
      lower.contains('audio') ||
      lower.contains('music')) {
    return DesktopIcons.music;
  }
  if (lower.contains('文档') || lower.contains('doc') || lower.contains('pdf')) {
    return DesktopIcons.book;
  }
  if (lower.contains('压缩') ||
      lower.contains('archive') ||
      lower.contains('zip')) {
    return DesktopIcons.folderFilled;
  }
  if (lower.contains('回收') ||
      lower.contains('版本') ||
      lower.contains('trash') ||
      lower.contains('version')) {
    return DesktopIcons.trash;
  }
  return DesktopIcons.file;
}
