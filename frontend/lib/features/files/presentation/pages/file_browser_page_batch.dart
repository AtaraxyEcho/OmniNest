part of 'file_browser_page.dart';

/// 窄屏贴底浮动批量操作条：样例单行 lime（计数 + 全选 +
/// 关键动作 + 关闭）。
class _MobileStickyBatchBar extends ConsumerWidget {
  const _MobileStickyBatchBar({required this.state});

  final FileBrowserState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final controller = ref.read(fileBrowserControllerProvider.notifier);
    final enabled = !state.isBusy;
    final recycle = state.section == FileManagerSection.recycleBin;
    return Padding(
      padding: EdgeInsets.only(
        left: 14,
        right: 14,
        bottom: MediaQuery.paddingOf(context).bottom + 12,
      ),
      child: Container(
        constraints: const BoxConstraints(minHeight: 57),
        padding: const EdgeInsets.only(left: 16, right: 10),
        decoration: BoxDecoration(
          color: context.env.selectionBar,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 28,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                l10n.filesSelectedCount(state.selectionCount),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.env.onSelectionBar,
                  fontSize: AppTypography.labelSmall,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            _SelectionIconButton(
              tooltip: l10n.filesSelectAll,
              icon: OmniIcons.check,
              onTap: enabled ? controller.selectAll : null,
            ),
            if (recycle) ...[
              _SelectionIconButton(
                tooltip: l10n.filesBatchRestore,
                icon: OmniIcons.download,
                onTap:
                    enabled
                        ? () => unawaited(controller.batchRestoreFiles())
                        : null,
              ),
              _SelectionIconButton(
                tooltip: l10n.filesBatchPurge,
                // 与右侧“取消选择”共用 × 会让用户在多选态一键粉碎文件，
                // 永久删除必须换图标并走与桌面同级的输入确认。
                icon: OmniIcons.trash,
                onTap:
                    enabled
                        ? () => unawaited(
                          _confirmTypedAndRun(
                            context,
                            title: l10n.filesBatchPurgeTitle,
                            message: l10n.filesBatchPurgeMessage(
                              state.selectionCount,
                            ),
                            confirmPhrase: state.selectionCount.toString(),
                            confirmLabel: l10n.filesPurge,
                            action: controller.batchPurgeFiles,
                          ),
                        )
                        : null,
              ),
            ] else ...[
              _SelectionIconButton(
                tooltip: l10n.filesBatchMove,
                icon: OmniIcons.share,
                onTap:
                    enabled
                        ? () => unawaited(
                          _showBatchMoveDialog(
                            context: context,
                            controller: controller,
                            count: state.selectionCount,
                            excludeIds: state.selectedFileIds,
                          ),
                        )
                        : null,
              ),
              _SelectionIconButton(
                tooltip: l10n.filesBatchDelete,
                icon: OmniIcons.close,
                onTap:
                    enabled
                        ? () => unawaited(
                          _confirmAndRun(
                            context,
                            title: l10n.filesBatchDeleteTitle,
                            message: l10n.filesBatchDeleteMessage(
                              state.selectionCount,
                            ),
                            confirmLabel: l10n.filesMoveToRecycleBin,
                            action: controller.batchDeleteFiles,
                          ),
                        )
                        : null,
              ),
            ],
            _SelectionIconButton(
              tooltip: l10n.coreClear,
              icon: OmniIcons.close,
              onTap: controller.clearSelection,
            ),
          ],
        ),
      ),
    );
  }
}

/// 样例批量条图标钮（43×43 深色前景）。
class _SelectionIconButton extends StatelessWidget {
  const _SelectionIconButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final OmniIconsData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      icon: OmniIcon(icon: icon, size: 19, color: context.env.onSelectionBar),
      style: IconButton.styleFrom(
        foregroundColor: context.env.onSelectionBar,
        minimumSize: const Size.square(43),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}
