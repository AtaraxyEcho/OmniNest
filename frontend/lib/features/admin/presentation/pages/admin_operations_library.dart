part of 'admin_operations_pages.dart';

// ── 媒体库管理段区 ──────────────────────────────────────────────────────

/// 上次扫描摘要：从未扫描或全零时显示占位符。
String _lastScanSummary(AppLocalizations l10n, VideoLibrarySource source) {
  if (source.scanStatus == 'NEVER_SCANNED' ||
      (source.lastScannedCount == 0 &&
          source.lastCreatedCount == 0 &&
          source.lastCandidateCount == 0 &&
          source.lastMissingCount == 0)) {
    return '—';
  }
  return l10n.adminLibraryLastScanSummary(
    source.lastCandidateCount,
    source.lastCreatedCount,
    source.lastMissingCount,
  );
}

String _scanStatusLabel(AppLocalizations l10n, String status) {
  return switch (status) {
    'READY' => l10n.statusScanReady,
    'QUEUED' => l10n.statusScanQueued,
    'DISCOVERING' || 'SCANNING' => l10n.statusScanDiscovering,
    'APPLYING' => l10n.statusScanApplying,
    'FAILED' => l10n.statusScanFailed,
    'CANCELLED' => l10n.statusScanCancelled,
    'PAUSED' => l10n.statusScanPaused,
    'PARTIAL' => l10n.statusScanPartial,
    // 后端的 completed 没有独立文案，沿用可用状态表示来源已完成扫描。
    'COMPLETED' => l10n.statusHealthAvailable,
    'NEVER_SCANNED' => l10n.adminLibraryScanNever,
    _ => status,
  };
}

/// 后端 phase 是稳定的协议值；在桌面卡片中必须转换为用户语言，不能直接泄露枚举。
String _scanPhaseLabel(AppLocalizations l10n, String phase) {
  return switch (phase) {
    'DISCOVERY' => l10n.statusScanDiscovering,
    'APPLY' => l10n.statusScanApplying,
    _ => _scanStatusLabel(l10n, phase),
  };
}

String _libraryVisibilityLabel(
  AppLocalizations l10n,
  MediaLibraryVisibility visibility,
) {
  return switch (visibility) {
    MediaLibraryVisibility.private => l10n.videoLibraryVisibilityPrivate,
    MediaLibraryVisibility.selectedUsers => l10n.videoLibraryVisibilitySelected,
    MediaLibraryVisibility.allMembers => l10n.videoLibraryVisibilityMembers,
  };
}

String _libraryHealthLabel(AppLocalizations l10n, String healthStatus) {
  return switch (healthStatus.toUpperCase()) {
    'AVAILABLE' => l10n.statusHealthAvailable,
    'UNAVAILABLE' || 'DEGRADED' => l10n.statusHealthUnavailable,
    _ => healthStatus,
  };
}

AdminTagTone _scanStatusTone(String status) {
  return switch (status) {
    'READY' => AdminTagTone.success,
    'DISCOVERING' || 'SCANNING' || 'QUEUED' => AdminTagTone.info,
    'FAILED' => AdminTagTone.error,
    'PAUSED' => AdminTagTone.warning,
    _ => AdminTagTone.neutral,
  };
}

/// 是否为挂载约定目录（Movie/TV/Anime，忽略大小写）。
bool _isManagedCatalogRoot(String relativeRoot) {
  final root = relativeRoot.toLowerCase();
  return root == 'movie' || root == 'tv' || root == 'anime';
}

/// 库类型展示名。
String _libraryTypeLabel(AppLocalizations l10n, VideoLibraryType libraryType) {
  return switch (libraryType) {
    VideoLibraryType.movie => l10n.videoLibraryTypeMovie,
    VideoLibraryType.tvSeries => l10n.videoLibraryTypeTvSeries,
    VideoLibraryType.anime => l10n.videoLibraryTypeAnime,
    VideoLibraryType.root => l10n.videoLibraryTypeRoot,
  };
}

class _LibrarySourcesSection extends ConsumerStatefulWidget {
  const _LibrarySourcesSection({required this.canManage});

  final bool canManage;

  @override
  ConsumerState<_LibrarySourcesSection> createState() =>
      _LibrarySourcesSectionState();
}

class _LibrarySourcesSectionState
    extends ConsumerState<_LibrarySourcesSection> {
  /// 正在执行"发现更新"扫描的库源，用于行内按钮转圈与禁用。
  String? _scanningSourceId;

  bool get canManage => widget.canManage;

  Widget _buildAddButton(
    BuildContext context,
    AppLocalizations l10n,
    bool canAdd,
    List<VideoStorageLocation> locations,
  ) {
    final button = OutlinedButton.icon(
      onPressed:
          canAdd
              ? () => showWorkstationDialog<void>(
                context: context,
                builder:
                    (dialogContext) => VideoLibrarySourceDialog(
                      source: null,
                      locations: locations,
                    ),
              )
              : null,
      icon: const Icon(Icons.add_rounded, size: 18),
      label: Text(l10n.adminLibraryAdvancedAdd),
    );
    if (canAdd) {
      return button;
    }
    return Tooltip(
      message: l10n.videoNoAvailableStorageLocationHint,
      child: button,
    );
  }

  /// 触发库源"发现更新"扫描：入队后由后台任务继续展示真实进度。
  Future<void> _discoverUpdates(VideoLibrarySource source) async {
    if (_scanningSourceId != null) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _scanningSourceId = source.id);
    try {
      final task = await ref
          .read(videoLibrarySourceActionsProvider)
          .scan(source.id);
      if (mounted) {
        showOmniFeedback(context, task.message);
      }
    } on Exception catch (error) {
      if (mounted) {
        showOmniFeedback(
          context,
          l10n.adminLoadFailed(userFacingErrorText(error, l10n: l10n)),
          severity: OmniFeedbackSeverity.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _scanningSourceId = null);
      }
    }
  }

  Future<void> _deleteSource(VideoLibrarySource source) async {
    final l10n = AppLocalizations.of(context);
    // 删除属高危破坏性操作：走工位确认弹窗（默认聚焦取消、绯红警示线）。
    final confirmed = await showWorkstationConfirmDialog(
      context,
      title: l10n.adminLibraryDeleteSourceTitle,
      message: l10n.adminLibraryDeleteSourceBody(source.name),
      confirmLabel: l10n.adminStorageDeleteAction,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await ref.read(videoLibrarySourceActionsProvider).delete(source.id);
    } on Exception catch (error) {
      if (mounted) {
        showOmniFeedback(
          context,
          l10n.adminLoadFailed(userFacingErrorText(error, l10n: l10n)),
          severity: OmniFeedbackSeverity.error,
        );
      }
      return;
    }
    if (!mounted) return;
    // 删除后刷新存储管理视图，计算已无库源引用的孤立挂载位置并提示清理；
    // 实际删除仍走存储位置删除接口，后端内容引用与业务使用双检查兜底。
    ref.invalidate(adminStorageProvider);
    List<AdminStorageLocation> orphans;
    List<VideoLibrarySource> remainingSources;
    try {
      final view = await ref.read(adminStorageProvider.future);
      if (!mounted) return;
      remainingSources = await ref.read(videoLibrarySourcesProvider.future);
      if (!mounted) return;
      final referencedIds =
          remainingSources.map((item) => item.storageLocationId).toSet();
      orphans =
          view.locations
              .where((location) => !referencedIds.contains(location.id))
              .toList();
    } on Exception {
      return;
    }
    if (!mounted || orphans.isEmpty) return;
    showOmniFeedback(
      context,
      l10n.adminLibraryOrphanLocation(orphans.length),
      actionLabel: orphans.length == 1 ? l10n.adminLibraryCleanupOrphan : null,
      onAction:
          orphans.length == 1
              ? () => _cleanupOrphanLocation(orphans.first)
              : null,
    );
  }

  /// 删除单个孤立挂载位置；失败时以 snackbar 反馈。
  Future<void> _cleanupOrphanLocation(AdminStorageLocation location) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(adminOperationsActionsProvider)
          .deleteStorageLocation(location.id);
      // deleteStorageLocation 已安排合并失效，此处不再重复 invalidate。
    } on Exception catch (error) {
      if (mounted) {
        showOmniFeedback(
          context,
          l10n.adminLoadFailed(userFacingErrorText(error, l10n: l10n)),
          severity: OmniFeedbackSeverity.error,
        );
      }
    }
  }

  void _editSource(
    VideoLibrarySource source,
    List<VideoStorageLocation> locations,
  ) {
    showWorkstationDialog<void>(
      context: context,
      builder:
          (dialogContext) =>
              VideoLibrarySourceDialog(source: source, locations: locations),
    );
  }

  /// 打开访问管理弹窗：可见性与授权用户。
  void _openAccessDialog(VideoLibrarySource source) {
    final l10n = AppLocalizations.of(context);
    showWorkstationDialog<void>(
      context: context,
      builder:
          (dialogContext) => WorkstationDialogFrame(
            title: l10n.adminLibraryAccessTitle,
            width: 480,
            body: MediaLibraryAccessPanel(source: source),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(l10n.coreClose),
              ),
            ],
          ),
    );
  }

  /// 打开媒体库管理窗口：父子嵌套布局承载库源信息与审阅工作区。
  void _openManageWindow(VideoLibrarySource source, String locationName) {
    showWorkstationDialog<void>(
      context: context,
      builder:
          (dialogContext) =>
              _LibraryManageWindow(source: source, locationName: locationName),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sourcesAsync = ref.watch(videoLibrarySourcesProvider);
    final locationsAsync = ref.watch(videoStorageLocationsProvider);
    final locations =
        locationsAsync.asData?.value ?? const <VideoStorageLocation>[];
    final sources = sourcesAsync.asData?.value ?? const <VideoLibrarySource>[];
    final canAdd = locations.any((location) => location.available);
    final query = ref.watch(adminSearchProvider).toLowerCase();
    final filtered =
        query.isEmpty
            ? sources
            : sources
                .where(
                  (source) =>
                      source.name.toLowerCase().contains(query) ||
                      source.relativeRoot.toLowerCase().contains(query),
                )
                .toList();
    String locationName(VideoLibrarySource source) =>
        locations
            .where((item) => item.id == source.storageLocationId)
            .firstOrNull
            ?.name ??
        source.storageLocationId;

    return AdminTableSection(
      title: l10n.adminLibrarySourcesSection,
      subtitle: l10n.adminLibrarySourcesSubtitle,
      trailing: [
        AdminStatusTag(
          label: l10n.adminLibrarySourceCountLabel(filtered.length),
          tone: AdminTagTone.info,
        ),
        const SizedBox(width: 8),
        if (canManage) _buildAddButton(context, l10n, canAdd, locations),
      ],
      children: [
        AdminDataTable(
          showIndex: true,
          // 列宽分配：库名称固定窄列，存储位置与扫描摘要承担弹性，
          // 补充可见性/健康字段消耗富余宽度；列增多后 1040 下限，
          // 窄视口横向滚动优于挤压。
          minTableWidth: 1040,
          // 4 个操作按钮在触控密度下需 4×48，默认 168 宽度会横向溢出。
          actionColumnWidth: 168,
          rowCount: filtered.length,
          onRowTap:
              (index) => _openManageWindow(
                filtered[index],
                locationName(filtered[index]),
              ),
          emptyState: AdminListEmptyState(
            message:
                query.isEmpty
                    ? l10n.adminLibrarySourcesEmpty
                    : l10n.adminNoMatch,
          ),
          columns: [
            // 库名称固定窄列（名称就几个字，不给弹性）；宽度让给补充的
            // 可见性/健康字段，存储位置与扫描摘要承担弹性。
            AdminListColumn(
              key: 'name',
              label: l10n.adminLibraryColumnName,
              minWidth: 150,
            ),
            AdminListColumn(
              key: 'location',
              label: l10n.adminLibraryColumnLocation,
              flex: 1,
            ),
            AdminListColumn(
              key: 'type',
              label: l10n.videoLibraryType,
              minWidth: 90,
            ),
            AdminListColumn(
              key: 'visibility',
              label: l10n.adminLibraryColumnVisibility,
              minWidth: 92,
            ),
            AdminListColumn(
              key: 'scanStatus',
              label: l10n.adminLibraryColumnScanStatus,
              minWidth: 100,
            ),
            AdminListColumn(
              key: 'lastScan',
              label: l10n.adminLibraryColumnLastScan,
              flex: 1,
            ),
            AdminListColumn(
              key: 'health',
              label: l10n.adminLibraryColumnHealth,
              minWidth: 100,
            ),
            AdminListColumn(
              key: 'status',
              label: l10n.adminFilterStatus,
              minWidth: 80,
            ),
          ],
          rowCellsBuilder: (context, index) {
            final source = filtered[index];
            final scheme = Theme.of(context).colorScheme;
            return [
              AdminCellText(
                source.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              AdminCellText(
                '${locationName(source)} · ${source.relativeRoot}',
                style: TextStyle(
                  fontFamily: AppTypography.monoFamily,
                  fontFamilyFallback: AppTypography.monoFamilyFallback,
                  fontSize: AppTypography.labelSmall,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              Tooltip(
                message:
                    _isManagedCatalogRoot(source.relativeRoot)
                        ? l10n.adminLibrarySourceManaged
                        : l10n.adminLibrarySourceCustom,
                child: AdminCellText(
                  _libraryTypeLabel(l10n, source.libraryType),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              AdminCellText(
                source.visibility.name,
                style: TextStyle(
                  fontFamily: AppTypography.monoFamily,
                  fontFamilyFallback: AppTypography.monoFamilyFallback,
                  fontSize: AppTypography.labelSmall,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              AdminStatusTag(
                label: _scanStatusLabel(l10n, source.scanStatus),
                tone: _scanStatusTone(source.scanStatus),
              ),
              AdminCellText(
                _lastScanSummary(l10n, source),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              AdminStatusTag(
                label: source.healthStatus,
                tone:
                    source.healthStatus.toUpperCase() == 'AVAILABLE'
                        ? AdminTagTone.success
                        : AdminTagTone.warning,
              ),
              AdminStatusTag(
                label:
                    source.enabled
                        ? l10n.adminStatusEnabled
                        : l10n.adminStatusDisabled,
                tone:
                    source.enabled
                        ? AdminTagTone.success
                        : AdminTagTone.neutral,
              ),
            ];
          },
          actionsBuilder: (context, index) {
            final source = filtered[index];
            final scanning = _scanningSourceId == source.id;
            return [
              AdminRowIconAction(
                tooltip: l10n.adminLibraryDiscoverUpdates,
                icon: Icons.manage_search_outlined,
                busy: scanning,
                onTap:
                    canManage && source.enabled && !scanning
                        ? () => _discoverUpdates(source)
                        : null,
              ),
              AdminRowIconAction(
                tooltip: l10n.adminLibraryAccessTitle,
                icon: Icons.people_outline,
                onTap: canManage ? () => _openAccessDialog(source) : null,
              ),
              AdminRowIconAction(
                tooltip: l10n.videoEditLibrarySource,
                icon: Icons.edit_outlined,
                onTap: canManage ? () => _editSource(source, locations) : null,
              ),
              AdminRowIconAction(
                tooltip: l10n.adminLibraryDeleteSourceTitle,
                icon: Icons.delete_outline,
                color: context.adminColors.error,
                onTap: canManage ? () => _deleteSource(source) : null,
              ),
            ];
          },
        ),
      ],
    );
  }
}

/// 媒体库管理窗口：父子嵌套布局。
///
/// 顶层为"库源信息"与"发现与审阅"两个可折叠父区，子内容整体缩进；
/// 窗口内容超出最大高度时整体滚动，审阅工作区按窗口高度自适应树高，
/// 避免有界高度溢出。
class _LibraryManageWindow extends StatefulWidget {
  const _LibraryManageWindow({
    required this.source,
    required this.locationName,
  });

  final VideoLibrarySource source;
  final String locationName;

  @override
  State<_LibraryManageWindow> createState() => _LibraryManageWindowState();
}

class _LibraryManageWindowState extends State<_LibraryManageWindow> {
  bool _infoExpanded = true;
  bool _reviewExpanded = true;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final source = widget.source;
    // 窗口最大高 85% 屏高，扣除头部、信息区与审阅摘要后为媒体树高度，
    // 下限保证树区至少可见数行，上限避免大屏过度拉伸。
    final treeHeight = ((MediaQuery.sizeOf(context).height * 0.85) - 330).clamp(
      280.0,
      520.0,
    );
    // 工位弹窗容器：surfaceContainer 底 + 1px outline 强边框，零阴影零圆角，
    // 与 WorkstationDialogFrame 同壳；窗口内容为自定义父子嵌套布局。
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainer,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: 920,
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        decoration: BoxDecoration(
          border: Border.all(color: scheme.outline, width: 1),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 8, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${l10n.videoSectionLibraryScan} · ${source.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: l10n.coreClose,
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _ManageSectionParent(
                      title: l10n.adminLibraryManageInfoSection,
                      expanded: _infoExpanded,
                      onToggle:
                          () => setState(() => _infoExpanded = !_infoExpanded),
                      trailing: [
                        AdminStatusTag(
                          label: _scanStatusLabel(l10n, source.scanStatus),
                          tone: _scanStatusTone(source.scanStatus),
                        ),
                        AdminStatusTag(
                          label:
                              source.enabled
                                  ? l10n.adminStatusEnabled
                                  : l10n.adminStatusDisabled,
                          tone:
                              source.enabled
                                  ? AdminTagTone.success
                                  : AdminTagTone.neutral,
                        ),
                      ],
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(40, 4, 20, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${l10n.videoLibraryType}：${_libraryTypeLabel(l10n, source.libraryType)} · ${widget.locationName} · ${source.relativeRoot}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${l10n.adminLibraryColumnLastScan}：${_lastScanSummary(l10n, source)}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                    Divider(
                      height: 1,
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                    _ManageSectionParent(
                      title: l10n.adminLibraryManageReviewSection,
                      expanded: _reviewExpanded,
                      onToggle:
                          () => setState(
                            () => _reviewExpanded = !_reviewExpanded,
                          ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        child: MediaLibraryReviewWorkspace(
                          source: source,
                          treeHeight: treeHeight,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 管理窗口父子嵌套父行：展开箭头 + 标题 + 可选状态标签，子内容整体
/// 缩进展示，点击父行切换折叠。
class _ManageSectionParent extends StatelessWidget {
  const _ManageSectionParent({
    required this.title,
    required this.expanded,
    required this.onToggle,
    required this.child,
    this.trailing = const <Widget>[],
  });

  final String title;
  final bool expanded;
  final VoidCallback onToggle;
  final List<Widget> trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                AnimatedRotation(
                  turns: expanded ? 0.25 : 0,
                  duration: MotionToken.reduced(
                    context,
                    const Duration(milliseconds: 150),
                  ),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                for (var i = 0; i < trailing.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  trailing[i],
                ],
              ],
            ),
          ),
        ),
        if (expanded) child,
      ],
    );
  }
}

class _DesktopOtherMediaLibrariesCard extends ConsumerStatefulWidget {
  const _DesktopOtherMediaLibrariesCard();

  @override
  ConsumerState<_DesktopOtherMediaLibrariesCard> createState() =>
      _DesktopOtherMediaLibrariesCardState();
}

class _DesktopOtherMediaLibrariesCardState
    extends ConsumerState<_DesktopOtherMediaLibrariesCard> {
  bool _musicScanning = false;
  bool _photoScanning = false;
  String? _musicScanNote;
  String? _photoScanNote;

  Future<void> _triggerAdminScan({
    required String endpoint,
    required bool isMusic,
  }) async {
    if (isMusic ? _musicScanning : _photoScanning) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() {
      if (isMusic) {
        _musicScanning = true;
      } else {
        _photoScanning = true;
      }
    });
    try {
      final result = await ref
          .read(adminOperationsActionsProvider)
          .startMediaScan(endpoint);
      final note = [
        if (result.status.isNotEmpty) result.status,
        if (result.jobId != null) '#${result.jobId}',
      ].join(' · ');
      if (!mounted) return;
      setState(() {
        if (isMusic) {
          _musicScanNote = note.isEmpty ? l10n.musicScanQueued : note;
        } else {
          _photoScanNote = note.isEmpty ? l10n.musicScanQueued : note;
        }
      });
      showOmniFeedback(
        context,
        note.isEmpty ? l10n.musicScanQueued : '${l10n.musicStartScan}: $note',
        severity: OmniFeedbackSeverity.success,
      );
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        l10n.adminLoadFailed(userFacingErrorText(error, l10n: l10n)),
        severity: OmniFeedbackSeverity.error,
      );
    } finally {
      if (mounted) {
        setState(() {
          if (isMusic) {
            _musicScanning = false;
          } else {
            _photoScanning = false;
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final permissions =
        ref.watch(authSessionProvider).value?.user?.permissions ??
        const <String>{};
    final canManage = permissions.contains('media:library:manage');
    final musicDashboard =
        ref.watch(musicCenterControllerProvider).asData?.value.dashboard;
    final photoDashboard = ref.watch(photoDashboardProvider).asData?.value;
    final readerOverview =
        ref
            .watch(readerCenterControllerProvider)
            .asData
            ?.value
            .dashboard
            .overview;

    final musicSummary =
        musicDashboard == null
            ? '—'
            : '${l10n.adminOtherLibraryMusicSummary(musicDashboard.trackCount, musicDashboard.albumCount, musicDashboard.artistCount)}'
                '${_musicScanNote != null ? ' · $_musicScanNote' : ''}';

    final photoSummary =
        photoDashboard == null
            ? '—'
            : '${l10n.adminOtherLibraryPhotoSummary(photoDashboard.totalPhotos, photoDashboard.totalVideos, photoDashboard.totalAlbums)}'
                '${_photoScanNote != null ? ' · $_photoScanNote' : ''}';

    final readerSummary =
        readerOverview == null
            ? '—'
            : l10n.adminOtherLibraryReaderSummary(
              readerOverview.totalItems,
              readerOverview.continueCount,
            );

    return AdminCard(
      title: l10n.adminLibraryOtherMediaTitle,
      subtitle: l10n.adminLibraryOtherMediaSubtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _OtherMediaLibraryRow(
            icon: DesktopIcons.music,
            title: l10n.desktopNavMusic,
            detail: musicSummary,
            first: true,
            action: DesktopButton(
              label: l10n.musicStartScan,
              icon: DesktopIcons.retry,
              variant: DesktopButtonVariant.soft,
              busy: _musicScanning,
              onPressed:
                  canManage && !_musicScanning
                      ? () => _triggerAdminScan(
                        endpoint: '/admin/music/scan',
                        isMusic: true,
                      )
                      : null,
            ),
          ),
          _OtherMediaLibraryRow(
            icon: DesktopIcons.image,
            title: l10n.desktopNavPhotos,
            detail: photoSummary,
            action: DesktopButton(
              label: l10n.musicStartScan,
              icon: DesktopIcons.retry,
              variant: DesktopButtonVariant.soft,
              busy: _photoScanning,
              onPressed:
                  canManage && !_photoScanning
                      ? () => _triggerAdminScan(
                        endpoint: '/admin/photos/scan',
                        isMusic: false,
                      )
                      : null,
            ),
          ),
          _OtherMediaLibraryRow(
            icon: DesktopIcons.book,
            title: l10n.desktopNavReader,
            detail: readerSummary,
            action: DesktopButton(
              label: l10n.desktopFilesOpen,
              icon: DesktopIcons.chevron,
              variant: DesktopButtonVariant.ghost,
              onPressed: () => context.go(DesktopRoutes.reader),
            ),
          ),
        ],
      ),
    );
  }
}

class _OtherMediaLibraryRow extends StatelessWidget {
  const _OtherMediaLibraryRow({
    required this.icon,
    required this.title,
    required this.detail,
    required this.action,
    this.first = false,
  });

  final IconData icon;
  final String title;
  final String detail;
  final Widget action;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: first ? null : Border(top: BorderSide(color: skin.line)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: skin.accentWash(0.12),
              borderRadius: BorderRadius.circular(DesktopMetrics.radiusSmall),
            ),
            child: Icon(icon, size: 17, color: skin.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: DesktopType.rowTitle(skin.text)),
                const SizedBox(height: 2),
                Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DesktopType.caption(skin.text3),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          action,
        ],
      ),
    );
  }
}
