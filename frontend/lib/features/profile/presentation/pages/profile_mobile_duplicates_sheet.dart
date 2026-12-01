part of 'profile_page.dart';

/// 重复文件清理底部面板：分页展示重复组、标注原件默认不勾选、安全移入回收站。
Future<bool?> _showMobileDuplicatesSheet(BuildContext context) {
  final ambience = MobileSheetAmbience.capture(context);
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder:
        (_) => ambience.wrap(
          const MobileSheetSemantics(child: _PmDuplicatesSheet()),
        ),
  );
}

class _PmDuplicatesSheet extends ConsumerStatefulWidget {
  const _PmDuplicatesSheet();

  @override
  ConsumerState<_PmDuplicatesSheet> createState() => _PmDuplicatesSheetState();
}

class _PmDuplicatesSheetState extends ConsumerState<_PmDuplicatesSheet> {
  final List<FileDuplicateGroup> _groups = <FileDuplicateGroup>[];
  final Set<String> _selectedIds = <String>{};
  int _page = 0;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  bool _trashing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_loadPage(0, reset: true));
  }

  Future<void> _loadPage(int page, {required bool reset}) async {
    if (reset) {
      setState(() {
        _loading = true;
        _error = null;
      });
    } else {
      if (_loadingMore || !_hasMore) return;
      setState(() => _loadingMore = true);
    }
    try {
      final result = await ref
          .read(mobileDuplicateScanProvider)
          .listGroups(page: page, size: 20);
      if (!mounted) return;
      setState(() {
        if (reset) {
          _groups
            ..clear()
            ..addAll(result.items);
          _selectedIds.clear();
        } else {
          _groups.addAll(result.items);
        }
        _page = result.page;
        _hasMore = result.hasMore;
        _loading = false;
        _loadingMore = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _error = errorReason(error, l10n);
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  void _toggleItem(FileDuplicateGroup group, FileDuplicateItem item) {
    final l10n = AppLocalizations.of(context);
    if (_selectedIds.contains(item.id)) {
      setState(() => _selectedIds.remove(item.id));
      return;
    }
    final selectedInGroup =
        group.items.where((entry) => _selectedIds.contains(entry.id)).length;
    if (selectedInGroup + 1 >= group.items.length) {
      showOmniFeedback(
        context,
        l10n.filesDuplicateMustKeepOne,
        severity: OmniFeedbackSeverity.warning,
      );
      return;
    }
    setState(() => _selectedIds.add(item.id));
  }

  Future<void> _trashSelected() async {
    if (_trashing || _selectedIds.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final ids = _selectedIds.toList(growable: false);
    final confirmed = await showMobileConfirmSheet(
      context,
      title: l10n.filesDuplicateMoveToTrash,
      message: l10n.filesDuplicateTrashConfirmMessage(ids.length),
      confirmLabel: l10n.filesDuplicateMoveToTrash,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _trashing = true);
    try {
      final results = await ref
          .read(mobileDuplicateScanProvider)
          .trashDuplicates(ids);
      if (!mounted) return;
      ref.invalidate(fileStorageStatsProvider);
      final failed = results.where((r) => !r.isSuccess).toList(growable: false);
      if (failed.isNotEmpty) {
        final firstMessage = failed
            .map((r) => r.message?.trim() ?? '')
            .firstWhere((m) => m.isNotEmpty, orElse: () => '');
        showOmniFeedback(
          context,
          firstMessage.isNotEmpty
              ? firstMessage
              : l10n.filesDuplicateMustKeepOne,
          severity: OmniFeedbackSeverity.warning,
        );
        await _loadPage(0, reset: true);
        return;
      }
      showOmniFeedback(
        context,
        l10n.filesDuplicateMoveToTrash,
        severity: OmniFeedbackSeverity.success,
      );
      Navigator.of(context).pop(true);
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.filesDuplicateMoveToTrash, error),
        severity: OmniFeedbackSeverity.error,
      );
    } finally {
      if (mounted) {
        setState(() => _trashing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.82;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: env.sheetSolid,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          border: Border(top: BorderSide(color: env.line09)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: env.line15,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.filesDuplicateGroupsTitle,
                            style: TextStyle(
                              fontSize: AppTypography.headlineSection,
                              fontWeight: FontWeight.w500,
                              color: env.ink,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.coreCancel,
                          onPressed: () => Navigator.of(context).pop(false),
                          icon: Icon(Icons.close_rounded, color: env.inkMuted),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Flexible(child: _buildBody(env, l10n)),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                child: _PmPrimaryButton(
                  label:
                      _selectedIds.isEmpty
                          ? l10n.filesDuplicateMoveToTrash
                          : '${l10n.filesDuplicateMoveToTrash} (${_selectedIds.length})',
                  onPressed:
                      _trashing || _selectedIds.isEmpty
                          ? null
                          : () => unawaited(_trashSelected()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(MobileEnvPalette env, AppLocalizations l10n) {
    if (_loading) {
      return ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        children: const [
          MobileSkeletonBlock(height: 86),
          SizedBox(height: 12),
          MobileSkeletonBlock(height: 86),
        ],
      );
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _error!,
              style: TextStyle(
                fontSize: AppTypography.labelSmall,
                color: env.statusDanger,
              ),
            ),
            const SizedBox(height: 12),
            _PmSecondaryButton(
              label: l10n.coreRetry,
              onPressed: () => unawaited(_loadPage(0, reset: true)),
            ),
          ],
        ),
      );
    }
    if (_groups.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
        child: Center(
          child: Text(
            l10n.desktopStorageDuplicateScanNone,
            style: TextStyle(
              fontSize: AppTypography.labelSmall,
              color: env.inkMuted,
            ),
          ),
        ),
      );
    }
    return ListView.separated(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      itemCount: _groups.length + (_hasMore ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        if (index == _groups.length) {
          return _PmSecondaryButton(
            label: _loadingMore ? l10n.photosLoading : l10n.filesLoadMoreAction,
            onPressed:
                _loadingMore
                    ? null
                    : () => unawaited(_loadPage(_page + 1, reset: false)),
          );
        }
        return _buildGroupCard(env, l10n, _groups[index]);
      },
    );
  }

  Widget _buildGroupCard(
    MobileEnvPalette env,
    AppLocalizations l10n,
    FileDuplicateGroup group,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: env.line07,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: env.line09),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.filesDuplicateGroupSummary(
              group.fileCount,
              formatFileSize(group.reclaimableBytes),
            ),
            style: TextStyle(
              fontSize: AppTypography.labelSmall,
              fontWeight: FontWeight.w700,
              color: env.accentInk,
            ),
          ),
          const SizedBox(height: 8),
          for (final item in group.items)
            _buildItemTile(env, l10n, group, item),
        ],
      ),
    );
  }

  Widget _buildItemTile(
    MobileEnvPalette env,
    AppLocalizations l10n,
    FileDuplicateGroup group,
    FileDuplicateItem item,
  ) {
    final checked = _selectedIds.contains(item.id);
    return InkWell(
      onTap: () => _toggleItem(group, item),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Checkbox(
              value: checked,
              onChanged: (_) => _toggleItem(group, item),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: AppTypography.labelSmall,
                            fontWeight: FontWeight.w600,
                            color: env.ink,
                          ),
                        ),
                      ),
                      if (item.recommendedKeep) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: env.accentInk.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            l10n.filesDuplicateKeepOriginal,
                            style: TextStyle(
                              fontSize: AppTypography.labelNano,
                              fontWeight: FontWeight.w700,
                              color: env.accentInk,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${item.path} · ${formatFileSize(item.sizeBytes)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppTypography.labelNano,
                      color: env.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
