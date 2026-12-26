import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/files_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/utils/file_size_formatter.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/files/application/file_media_info_provider.dart';
import 'package:omninest/features/files/domain/file_node.dart';
import 'package:omninest/features/files/presentation/widgets/file_env_glyph.dart';
import 'package:omninest/features/files/presentation/widgets/file_node_actions.dart';
import 'package:omninest/features/files/presentation/widgets/file_thumbnail.dart';
import 'package:omninest/features/files/presentation/widgets/files_toolbar_control.dart';
import 'package:omninest/features/files/presentation/theme/files_workstation_theme.dart';
import 'package:omninest/features/files/domain/file_manager_models.dart';

/// 文件属性详情栏：原型 `Files.tsx:289` 的 `DetailsSheet`。
///
/// 结构为「标题行 → 预览块 → Info / Versions 分段 → 键值表或版本列表 →
/// 底部固定操作钮」。宽屏作为常驻并排侧栏，窄屏复用为贴底抽屉内容。
/// 版本列表懒加载：只有切到 Versions 页签才发请求，避免每次点开详情
/// 都多打一次仅少数用户会看的接口。
class FileInspectorPanel extends StatefulWidget {
  const FileInspectorPanel({
    required this.file,
    required this.actions,
    required this.onClose,
    this.loadVersions,
    super.key,
  });

  final FileNode file;
  final FileNodeActionCallbacks actions;
  final VoidCallback onClose;

  /// 版本加载器；为 null 时不展示 Versions 页签（回收站/共享空间等场景
  /// 没有版本历史，给一个永远为空的页签只会误导）。
  final Future<List<FileVersion>> Function(String fileId)? loadVersions;

  @override
  State<FileInspectorPanel> createState() => _FileInspectorPanelState();
}

enum _InspectorTab { info, versions }

class _FileInspectorPanelState extends State<FileInspectorPanel> {
  _InspectorTab _tab = _InspectorTab.info;
  Future<List<FileVersion>>? _versionsFuture;

  FileNode get file => widget.file;
  FileNodeActionCallbacks get actions => widget.actions;

  @override
  void didUpdateWidget(covariant FileInspectorPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.file.id != widget.file.id) {
      _tab = _InspectorTab.info;
      _versionsFuture = null;
    }
  }

  /// 切到版本页签时才发起请求，并缓存同一个 Future 避免重复重建抖动。
  void _ensureVersionsLoaded() {
    final loader = widget.loadVersions;
    if (loader == null || _versionsFuture != null) {
      return;
    }
    _versionsFuture = loader(file.id);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.filesColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final labelColor =
        isDark
            ? FilesWorkstationPalette.outlineDark
            : FilesWorkstationPalette.outlineLight;
    final locale = Localizations.localeOf(context).toString();
    final modified =
        file.updatedAt == null
            ? '—'
            : DateFormat('yyyy-MM-dd HH:mm:ss', locale).format(file.updatedAt!);
    final rows = <(String, String)>[
      (
        l10n.filesColumnSize,
        file.isFolder ? l10n.filesFolder : formatFileSize(file.sizeBytes),
      ),
      (l10n.filesColumnModified, modified),
      (l10n.filesInspectorMime, file.mimeType ?? '—'),
      (l10n.filesInspectorPath, file.normalizedPath),
      (
        l10n.filesInspectorSpace,
        file.spaceType == SpaceType.shared
            ? l10n.importToSharedSpace
            : l10n.importToPersonalSpace,
      ),
      (l10n.filesColumnUploader, file.uploaderName ?? file.uploadedBy ?? '—'),
      (l10n.filesInspectorExactBytes, '${file.sizeBytes} B'),
    ];
    final isFile = !file.isFolder;
    final hosted = MobileShellScope.isHosted(context);
    if (hosted) {
      final env = context.env;
      final isZh = Localizations.localeOf(context).languageCode == 'zh';
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const MobileSheetDragHandle(topMargin: 10, bottomMargin: 6),
          MobileSheetTitleBar(
            title: l10n.filesInspectorTitle,
            onClose: widget.onClose,
            padding: const EdgeInsets.fromLTRB(20, 4, 14, 10),
          ),
          if (widget.loadVersions != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: MobileSegmentedControl<_InspectorTab>(
                values: _InspectorTab.values,
                selected: _tab,
                labelBuilder:
                    (tab) => switch (tab) {
                      _InspectorTab.info => l10n.filesInspectorTabOverview,
                      _InspectorTab.versions => l10n.filesInspectorTabVersions,
                    },
                onSelected: (tab) {
                  setState(() {
                    _tab = tab;
                    if (tab == _InspectorTab.versions) {
                      _ensureVersionsLoaded();
                    }
                  });
                },
              ),
            ),
          Expanded(
            child:
                _tab == _InspectorTab.versions
                    ? _buildVersionsBody(l10n, colors)
                    : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 原型 Files.tsx:291-310：居中 72×72 r22 图标 Hero + 文件名/元信息。
                          Center(
                            child: Column(
                              children: [
                                Container(
                                  width: 72,
                                  height: 72,
                                  decoration: BoxDecoration(
                                    color: env.surfaceTint,
                                    borderRadius: BorderRadius.circular(22),
                                    border: Border.all(color: env.line10),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  alignment: Alignment.center,
                                  child: _InspectorPreview(file: file),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  file.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: AppTypography.titleSmall,
                                    fontWeight: FontWeight.w600,
                                    color: env.ink,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${file.isFolder ? l10n.filesFolder : formatFileSize(file.sizeBytes)}'
                                  '${file.mimeType == null ? '' : ' · ${file.mimeType}'}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: AppTypography.labelSmall,
                                    color: env.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          Container(
                            decoration: BoxDecoration(
                              color: env.surfaceTint,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: env.line09),
                            ),
                            child: Column(
                              children: [
                                for (var i = 0; i < rows.length; i++) ...[
                                  if (i > 0)
                                    Divider(
                                      height: 1,
                                      indent: 16,
                                      endIndent: 16,
                                      color: env.line07,
                                    ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                    child: Row(
                                      children: [
                                        Text(
                                          rows[i].$1,
                                          style: TextStyle(
                                            fontSize: AppTypography.labelSmall,
                                            color: env.inkMuted,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            rows[i].$2,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            textAlign: TextAlign.end,
                                            style: TextStyle(
                                              fontSize: AppTypography.bodySmall,
                                              color: env.ink,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
          ),
          // 原型 Files.tsx:303-310：底部 4 格快捷操作宫格（收藏/分享/下载/删除）。
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Row(
                children: [
                  _InspectorQuickTile(
                    icon: OmniIcons.heart,
                    label: l10n.filesFavorites,
                    active: file.favorited,
                    onTap:
                        actions.onToggleFavorite != null
                            ? () => actions.onToggleFavorite!(file)
                            : null,
                  ),
                  const SizedBox(width: 8),
                  _InspectorQuickTile(
                    icon: OmniIcons.share,
                    label: l10n.filesShare,
                    onTap:
                        actions.onShare != null
                            ? () => actions.onShare!(file)
                            : null,
                  ),
                  const SizedBox(width: 8),
                  _InspectorQuickTile(
                    icon: OmniIcons.download,
                    label: isZh ? '下载' : 'Download',
                    onTap:
                        actions.onDownload != null && isFile
                            ? () => actions.onDownload!(file)
                            : null,
                  ),
                  const SizedBox(width: 8),
                  _InspectorQuickTile(
                    icon: OmniIcons.trash,
                    label: l10n.coreDelete,
                    danger: true,
                    onTap:
                        actions.onDelete != null
                            ? () => actions.onDelete!(file)
                            : null,
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.filesInspectorTitle,
                  style: TextStyle(
                    fontFamily: AppTypography.monoFamily,
                    fontFamilyFallback: AppTypography.monoFamilyFallback,
                    fontSize: AppTypography.labelSmall,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w600,
                    color: labelColor,
                  ),
                ),
              ),
              FilesToolbarIconButton(
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                icon: Icons.close_rounded,
                onPressed: widget.onClose,
              ),
            ],
          ),
        ),
        Divider(height: 1, thickness: 1, color: colors.outlineVariant),
        if (widget.loadVersions != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: MobileSegmentedControl<_InspectorTab>(
              values: _InspectorTab.values,
              selected: _tab,
              labelBuilder:
                  (tab) => switch (tab) {
                    _InspectorTab.info => l10n.filesInspectorTabOverview,
                    _InspectorTab.versions => l10n.filesInspectorTabVersions,
                  },
              onSelected: (tab) {
                setState(() {
                  _tab = tab;
                  if (tab == _InspectorTab.versions) {
                    _ensureVersionsLoaded();
                  }
                });
              },
            ),
          ),
        Expanded(
          child:
              _tab == _InspectorTab.versions
                  ? _buildVersionsBody(l10n, colors)
                  : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          height: 168,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerLow,
                            border: Border.all(color: colors.outlineVariant),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 96,
                                height: 96,
                                child: Center(
                                  child: _InspectorPreview(file: file),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                file.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: AppTypography.labelSmall,
                                  color: colors.onSurface,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${file.isFolder ? l10n.filesFolder : formatFileSize(file.sizeBytes)}'
                                '${file.mimeType == null ? '' : ' · ${file.mimeType}'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: AppTypography.labelMicro,
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        for (final (label, value) in rows)
                          _InspectorKVRow(
                            label: label,
                            value: value,
                            labelColor: labelColor,
                          ),
                        _InspectorResolutionRow(
                          file: file,
                          labelColor: labelColor,
                        ),
                        _InspectorVideoMediaRows(
                          file: file,
                          labelColor: labelColor,
                        ),
                      ],
                    ),
                  ),
        ),
        Divider(height: 1, thickness: 1, color: colors.outlineVariant),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilesActionButton(
                label: isFile ? l10n.filesPreview : l10n.filesOpen,
                icon:
                    isFile
                        ? Icons.play_arrow_rounded
                        : Icons.folder_open_outlined,
                variant: FilesActionButtonVariant.primary,
                onPressed:
                    isFile
                        ? () => actions.onPreview?.call(file)
                        : () => actions.onOpen?.call(file),
              ),
              const SizedBox(height: 8),
              FilesActionButton(
                label: l10n.filesShare,
                icon: Icons.share_outlined,
                onPressed:
                    actions.onShare != null
                        ? () => actions.onShare!(file)
                        : null,
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// 版本页签：原型 `Files.tsx:296` 的 `v{n} · Current` 行 + 恢复按钮。
  ///
  /// 当前版本显示对勾而非"恢复"，避免用户点一个语义为空的动作。
  Widget _buildVersionsBody(AppLocalizations l10n, FilesColors colors) {
    final future = _versionsFuture;
    if (future == null) {
      return const Center(child: AppLoading());
    }
    return FutureBuilder<List<FileVersion>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: AppLoading());
        }
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    describeUserFacingError(
                      snapshot.error!,
                      l10n: l10n,
                    ).displayMessage,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: AppTypography.labelSmall,
                      color: colors.error,
                    ),
                  ),
                  if (widget.loadVersions != null) ...[
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _versionsFuture = widget.loadVersions!(file.id);
                        });
                      },
                      child: Text(l10n.coreRetry),
                    ),
                  ],
                ],
              ),
            ),
          );
        }
        final versions = snapshot.data ?? const <FileVersion>[];
        if (versions.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                l10n.filesVersionsEmpty,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppTypography.labelSmall,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          itemCount: versions.length,
          separatorBuilder:
              (_, _) => Divider(height: 1, color: colors.outlineVariant),
          itemBuilder: (context, index) {
            final version = versions[index];
            return SizedBox(
              height: 44,
              child: Row(
                children: [
                  Text(
                    'v${version.versionNo}',
                    style: TextStyle(
                      fontSize: AppTypography.labelSmall,
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface,
                    ),
                  ),
                  if (version.isCurrent) ...[
                    const SizedBox(width: 6),
                    Text(
                      '· ${l10n.filesVersionCurrent}',
                      style: TextStyle(
                        fontSize: AppTypography.labelMicro,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const Spacer(),
                  if (version.isCurrent)
                    Icon(Icons.check_rounded, size: 16, color: colors.primary)
                  else
                    TextButton(
                      onPressed:
                          () => widget.actions.onRestoreVersion?.call(
                            file,
                            version,
                          ),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 32),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      child: Text(
                        l10n.filesVersionRestore,
                        style: TextStyle(
                          fontSize: AppTypography.labelSmall,
                          color: colors.primary,
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _InspectorKVRow extends StatelessWidget {
  const _InspectorKVRow({
    required this.label,
    required this.value,
    required this.labelColor,
  });

  final String label;
  final String value;
  final Color labelColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.filesColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: AppTypography.labelMicro,
              letterSpacing: 0.8,
              color: labelColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: AppTypography.labelMedium,
              color: colors.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

/// 预览块内容：图片文件渲染真实缩略图（直角），其余以语义色类型图标呈现。
class _InspectorPreview extends ConsumerWidget {
  const _InspectorPreview({required this.file});

  final FileNode file;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isImage =
        !file.isFolder && (file.mimeType?.startsWith('image/') ?? false);
    if (isImage) {
      return FileThumbnail(
        file: file,
        size: 96,
        borderRadius: BorderRadius.zero,
      );
    }
    final icon = switch (fileCategoryOfNode(file)) {
      FileCategoryLabel.image => Icons.image_outlined,
      FileCategoryLabel.video => Icons.movie_outlined,
      FileCategoryLabel.audio => Icons.audio_file_outlined,
      FileCategoryLabel.document => Icons.description_outlined,
      FileCategoryLabel.novel => Icons.menu_book_outlined,
      FileCategoryLabel.comic => Icons.auto_stories_outlined,
      FileCategoryLabel.archive => Icons.inventory_2_outlined,
      _ =>
        file.isFolder
            ? Icons.folder_outlined
            : Icons.insert_drive_file_outlined,
    };
    final color = switch (fileCategoryOfNode(file)) {
      FileCategoryLabel.image => FilesWorkstationPalette.emerald,
      FileCategoryLabel.video => FileEnvTypeColors.videoCategory,
      FileCategoryLabel.audio => FilesWorkstationPalette.cyan,
      FileCategoryLabel.document => FilesWorkstationPalette.rose,
      _ =>
        file.isFolder
            ? FilesWorkstationPalette.amber
            : context.filesColors.onSurfaceVariant,
    };
    return Icon(icon, size: 40, color: color);
  }
}

/// 图片分辨率行：宽高取后端媒体元数据（与视频行同一口径）。
///
/// 属性面板曾为读一对数字而下载并解码原图：50MP 原图会在主 isolate 上
/// 留下上百 MB 位图，选中即卡顿；后端 ffprobe 已对图片缓存宽高。
class _InspectorResolutionRow extends ConsumerWidget {
  const _InspectorResolutionRow({required this.file, required this.labelColor});

  final FileNode file;
  final Color labelColor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isImage =
        !file.isFolder && (file.mimeType?.startsWith('image/') ?? false);
    if (!isImage) {
      return const SizedBox.shrink();
    }
    final mediaInfo = ref.watch(fileMediaInfoProvider(file.id));
    final info = mediaInfo.asData?.value;
    if (info != null && info.width != null && info.height != null) {
      return _InspectorKVRow(
        label: AppLocalizations.of(context).filesInspectorResolution,
        value: '${info.width} × ${info.height}',
        labelColor: labelColor,
      );
    }
    if (mediaInfo.isLoading) {
      return _InspectorKVRow(
        label: AppLocalizations.of(context).filesInspectorResolution,
        value: '…',
        labelColor: labelColor,
      );
    }
    // 探测失败或该来源不支持探测：没有可靠宽高就不编一个数字出来。
    return const SizedBox.shrink();
  }
}

/// 视频媒体行：时长 + 分辨率，来自后端 ffprobe 探测（内容缓存）；
/// 非视频或探测失败不渲染。
class _InspectorVideoMediaRows extends ConsumerWidget {
  const _InspectorVideoMediaRows({
    required this.file,
    required this.labelColor,
  });

  final FileNode file;
  final Color labelColor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isVideo =
        !file.isFolder && (file.mimeType?.startsWith('video/') ?? false);
    if (!isVideo) {
      return const SizedBox.shrink();
    }
    final info = ref.watch(fileMediaInfoProvider(file.id)).asData?.value;
    if (info == null) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (info.durationLabel != null)
          _InspectorKVRow(
            label: l10n.filesInspectorDuration,
            value: info.durationLabel!,
            labelColor: labelColor,
          ),
        if (info.width != null && info.height != null)
          _InspectorKVRow(
            label: l10n.filesInspectorResolution,
            value: '${info.width} × ${info.height}',
            labelColor: labelColor,
          ),
      ],
    );
  }
}

class _InspectorQuickTile extends StatelessWidget {
  const _InspectorQuickTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
    this.danger = false,
  });

  final OmniIconsData icon;
  final String label;
  final VoidCallback? onTap;
  final bool active;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final enabled = onTap != null;
    final fg =
        !enabled
            ? env.inkFaint
            : danger
            ? env.statusDanger
            : active
            ? env.accentInk
            : env.ink;
    return Expanded(
      child: Opacity(
        opacity: enabled ? 1.0 : 0.45,
        alwaysIncludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
            decoration: BoxDecoration(
              color:
                  danger
                      ? env.statusDanger.withValues(alpha: 0.10)
                      : active
                      ? env.accent.withValues(alpha: 0.14)
                      : env.surfaceTint,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color:
                    danger
                        ? env.statusDanger.withValues(alpha: 0.25)
                        : env.line09,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                OmniIcon(icon: icon, size: 18, filled: active, color: fg),
                const SizedBox(height: 5),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.labelNano,
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
