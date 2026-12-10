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
    final shellBottom = MobileShellScope.overlayInsetsOf(context).bottom;
    final bottomPadding =
        shellBottom > 0
            ? shellBottom + 12.0
            : MediaQuery.paddingOf(context).bottom + 12.0;
    return Padding(
      padding: EdgeInsets.only(left: 14, right: 14, bottom: bottomPadding),
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1,
        child: ConstrainedBox(
          // 对齐原型 index.css:841,951：平板多选栏限宽 640 居中，避免宽屏横向拉散。
          constraints: const BoxConstraints(maxWidth: 640),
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
                // 对齐原型 Files.tsx:214-217 顺序：[收藏/移动/删除 或 恢复/彻底删除] [全选] [反选] [关闭]。
                if (recycle) ...[
                  _SelectionIconButton(
                    tooltip: l10n.filesBatchRestore,
                    icon: OmniIcons.undo,
                    onTap:
                        enabled
                            ? () => unawaited(controller.batchRestoreFiles())
                            : null,
                  ),
                  _SelectionIconButton(
                    tooltip: l10n.filesBatchPurge,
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
                  Builder(
                    builder: (context) {
                      final favSet = state.favoriteIdSet;
                      final allFavorited =
                          state.selectedFileIds.isNotEmpty &&
                          state.selectedFileIds.every(favSet.contains);
                      return _SelectionIconButton(
                        tooltip: l10n.filesFavorites,
                        icon: OmniIcons.heart,
                        filled: allFavorited,
                        onTap:
                            enabled
                                ? () => unawaited(
                                  allFavorited
                                      ? controller.batchRemoveFavorites()
                                      : controller.batchAddFavorites(),
                                )
                                : null,
                      );
                    },
                  ),
                  _SelectionIconButton(
                    tooltip: l10n.filesBatchMove,
                    icon: OmniIcons.move,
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
                    icon: OmniIcons.trash,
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
                                action: () async {
                                  final deletedIds = state.selectedFileIds
                                      .toList(growable: false);
                                  await controller.batchDeleteFiles();
                                  if (!context.mounted || deletedIds.isEmpty) {
                                    return;
                                  }
                                  final isZh =
                                      Localizations.localeOf(
                                        context,
                                      ).languageCode ==
                                      'zh';
                                  showOmniFeedback(
                                    context,
                                    isZh
                                        ? '已移入回收站（${deletedIds.length} 项）'
                                        : 'Moved ${deletedIds.length} item(s) to recycle bin',
                                    severity: OmniFeedbackSeverity.success,
                                    actionLabel: isZh ? '撤销' : 'Undo',
                                    onAction:
                                        () => unawaited(
                                          controller.undoDelete(deletedIds),
                                        ),
                                  );
                                },
                              ),
                            )
                            : null,
                  ),
                ],
                _SelectionTextButton(
                  label: l10n.filesSelectAll,
                  onTap: enabled ? controller.selectAll : null,
                ),
                _SelectionTextButton(
                  label: l10n.filesInvertSelection,
                  onTap: enabled ? controller.invertSelection : null,
                ),
                _SelectionIconButton(
                  tooltip: l10n.coreClear,
                  icon: OmniIcons.close,
                  onTap: controller.clearSelection,
                ),
              ],
            ),
          ),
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
    this.filled = false,
  });

  final String tooltip;
  final OmniIconsData icon;
  final VoidCallback? onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      icon: OmniIcon(
        icon: icon,
        size: 19,
        filled: filled,
        color: context.env.onSelectionBar,
      ),
      style: IconButton.styleFrom(
        foregroundColor: context.env.onSelectionBar,
        minimumSize: const Size.square(38),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}

/// 样例批量条文本钮（全选 / 反选）。
class _SelectionTextButton extends StatelessWidget {
  const _SelectionTextButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: context.env.onSelectionBar,
        minimumSize: const Size(0, 38),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(
        label,
        style: TextStyle(
          color: context.env.onSelectionBar,
          fontSize: AppTypography.labelSmall,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
