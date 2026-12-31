import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/features/reader/application/reader_collections_controller.dart';
import 'package:omninest/features/reader/application/reader_read_status.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';

/// 显示创建或编辑自定义书单弹窗（三端通用，纯 Theme Token 驱动）。
Future<ReaderCollection?> showReaderCollectionEditorDialog(
  BuildContext context,
  WidgetRef ref, {
  ReaderCollection? existing,
}) {
  return showDialog<ReaderCollection?>(
    context: context,
    builder: (ctx) => _ReaderCollectionEditorDialog(
      ref: ref,
      existing: existing,
    ),
  );
}

class _ReaderCollectionEditorDialog extends StatefulWidget {
  const _ReaderCollectionEditorDialog({required this.ref, this.existing});

  final WidgetRef ref;
  final ReaderCollection? existing;

  @override
  State<_ReaderCollectionEditorDialog> createState() =>
      _ReaderCollectionEditorDialogState();
}

class _ReaderCollectionEditorDialogState
    extends State<_ReaderCollectionEditorDialog> {
  late final TextEditingController _nameController = TextEditingController(
    text: widget.existing?.name ?? '',
  );
  late final TextEditingController _descController = TextEditingController(
    text: widget.existing?.description ?? '',
  );
  late bool _pinned = widget.existing?.pinned ?? false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = '请输入书单名称');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final ctrl = widget.ref.read(readerCollectionsProvider.notifier);
      final desc = _descController.text.trim();
      final result =
          widget.existing == null
              ? await ctrl.createCollection(
                name: name,
                description: desc.isEmpty ? null : desc,
                pinned: _pinned,
              )
              : await ctrl.updateCollection(
                widget.existing!.id,
                name: name,
                description: desc,
                pinned: _pinned,
              );
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = userFacingErrorText(e);
      });
    }
  }

  Future<void> _delete() async {
    final existing = widget.existing;
    if (existing == null || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.ref
          .read(readerCollectionsProvider.notifier)
          .deleteCollection(existing.id);
      if (!mounted) return;
      Navigator.of(context).pop(null);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = userFacingErrorText(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final editing = widget.existing != null;
    return AlertDialog(
      title: Text(editing ? '编辑书单' : '新建书单'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400, minWidth: 280),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _nameController,
              autofocus: true,
              maxLength: 120,
              decoration: const InputDecoration(
                labelText: '书单名称',
                hintText: '如：科幻精读、通勤漫画、2026 必读',
              ),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _descController,
              maxLines: 2,
              maxLength: 500,
              decoration: const InputDecoration(
                labelText: '简介（可选）',
                hintText: '记录这份书单的主题或阅读计划',
              ),
            ),
            const SizedBox(height: 4),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('置顶书单'),
              subtitle: const Text('在书架和书库顶部优先展示'),
              value: _pinned,
              onChanged: _saving ? null : (v) => setState(() => _pinned = v),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(
                  color: scheme.error,
                  fontSize: AppTypography.bodySmall,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (editing)
          TextButton(
            onPressed: _saving ? null : _delete,
            child: Text('删除书单', style: TextStyle(color: scheme.error)),
          ),
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.coreCancel),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: Text(editing ? l10n.coreSave : '创建'),
        ),
      ],
    );
  }
}

/// 将一本或多本书籍归入自定义书单的弹窗；支持单书多选切换、批量追加与就地新建书单。
Future<bool> showReaderCollectionPickerDialog(
  BuildContext context,
  WidgetRef ref, {
  required List<String> itemIds,
  Set<String> initialCollectionIds = const <String>{},
  bool singleItemToggleMode = false,
}) async {
  final changed = await showDialog<bool>(
    context: context,
    builder: (ctx) => _ReaderCollectionPickerDialog(
      ref: ref,
      itemIds: itemIds,
      initialCollectionIds: initialCollectionIds,
      singleItemToggleMode: singleItemToggleMode,
    ),
  );
  return changed == true;
}

class _ReaderCollectionPickerDialog extends ConsumerStatefulWidget {
  const _ReaderCollectionPickerDialog({
    required this.ref,
    required this.itemIds,
    required this.initialCollectionIds,
    required this.singleItemToggleMode,
  });

  final WidgetRef ref;
  final List<String> itemIds;
  final Set<String> initialCollectionIds;
  final bool singleItemToggleMode;

  @override
  ConsumerState<_ReaderCollectionPickerDialog> createState() =>
      _ReaderCollectionPickerDialogState();
}

class _ReaderCollectionPickerDialogState
    extends ConsumerState<_ReaderCollectionPickerDialog> {
  late final Set<String> _selectedIds = Set<String>.from(
    widget.initialCollectionIds,
  );
  bool _saving = false;
  String? _error;

  Future<void> _createNew() async {
    final created = await showReaderCollectionEditorDialog(context, ref);
    if (!mounted || created == null) return;
    setState(() => _selectedIds.add(created.id));
  }

  Future<void> _apply() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final ctrl = ref.read(readerCollectionsProvider.notifier);
      if (widget.singleItemToggleMode && widget.itemIds.length == 1) {
        final toAdd = _selectedIds.difference(widget.initialCollectionIds);
        final toRemove = widget.initialCollectionIds.difference(_selectedIds);
        for (final id in toAdd) {
          await ctrl.addItems(id, widget.itemIds);
        }
        for (final id in toRemove) {
          await ctrl.removeItems(id, widget.itemIds);
        }
      } else {
        for (final id in _selectedIds) {
          await ctrl.addItems(id, widget.itemIds);
        }
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = userFacingErrorText(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final collectionsAsync = ref.watch(readerCollectionsProvider);
    final collections =
        collectionsAsync.asData?.value ?? const <ReaderCollection>[];
    final title =
        widget.singleItemToggleMode
            ? '加入自定义书单'
            : '将 ${widget.itemIds.length} 本书加入书单';
    return AlertDialog(
      title: Row(
        children: [
          Expanded(child: Text(title)),
          TextButton.icon(
            onPressed: _saving ? null : _createNew,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('新建'),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: 420,
          minWidth: 280,
          maxHeight: 340,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (collections.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '还没有自定义书单',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _saving ? null : _createNew,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('创建第一个书单'),
                    ),
                  ],
                ),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: collections.length,
                  itemBuilder: (context, index) {
                    final col = collections[index];
                    final checked = _selectedIds.contains(col.id);
                    return CheckboxListTile(
                      value: checked,
                      dense: true,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Row(
                        children: [
                          if (col.pinned) ...[
                            Icon(
                              Icons.push_pin_rounded,
                              size: 14,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Expanded(
                            child: Text(
                              col.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      subtitle: Text('${col.itemCount} 本'),
                      onChanged:
                          _saving
                              ? null
                              : (v) {
                                setState(() {
                                  if (v == true) {
                                    _selectedIds.add(col.id);
                                  } else {
                                    _selectedIds.remove(col.id);
                                  }
                                });
                              },
                    );
                  },
                ),
              ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(
                  color: scheme.error,
                  fontSize: AppTypography.bodySmall,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: Text(l10n.coreCancel),
        ),
        FilledButton(
          onPressed:
              _saving ||
                      (!widget.singleItemToggleMode && _selectedIds.isEmpty)
                  ? null
                  : _apply,
          child: Text(l10n.coreConfirm),
        ),
      ],
    );
  }
}

/// 纯 3 态阅读状态切换弹窗（未读 / 在读 / 已读完），设为未读时可选重置进度。
Future<bool> showReaderStatusPickerDialog(
  BuildContext context,
  WidgetRef ref, {
  required ReaderItem item,
  List<ReaderChapter> chapters = const <ReaderChapter>[],
}) async {
  var selected = item.effectiveReadingStatus;
  var resetProgress = false;
  var saving = false;
  String? error;
  final changed = await showDialog<bool>(
    context: context,
    builder:
        (ctx) => StatefulBuilder(
          builder: (ctx, setState) {
            final l10n = AppLocalizations.of(ctx);
            final scheme = Theme.of(ctx).colorScheme;
            Widget option(String status, String title, String subtitle) {
              final active = selected == status;
              return ListTile(
                dense: true,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                selected: active,
                leading: Icon(
                  active
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 20,
                ),
                title: Text(title),
                subtitle: Text(subtitle),
                onTap:
                    saving ? null : () => setState(() => selected = status),
              );
            }

            return AlertDialog(
              title: const Text('设置阅读状态'),
              content: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    option(
                      ReaderReadingStatus.unread,
                      '未读',
                      '标记为尚未开始阅读',
                    ),
                    option(
                      ReaderReadingStatus.reading,
                      '在读',
                      '纳入「继续阅读」与在读筛选',
                    ),
                    option(
                      ReaderReadingStatus.completed,
                      '已读完',
                      '锁定为已读完，后续回翻不会退回在读',
                    ),
                    if (selected == ReaderReadingStatus.unread) ...[
                      const SizedBox(height: 6),
                      CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        value: resetProgress,
                        title: const Text('同时清零阅读进度'),
                        onChanged:
                            saving
                                ? null
                                : (v) => setState(
                                  () => resetProgress = v ?? false,
                                ),
                      ),
                    ],
                    if (error != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        error!,
                        style: TextStyle(
                  color: scheme.error,
                  fontSize: AppTypography.bodySmall,
                ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed:
                      saving ? null : () => Navigator.of(ctx).pop(false),
                  child: Text(l10n.coreCancel),
                ),
                FilledButton(
                  onPressed:
                      saving
                          ? null
                          : () async {
                            setState(() {
                              saving = true;
                              error = null;
                            });
                            try {
                              await setReaderItemReadingStatus(
                                ref,
                                item: item,
                                readingStatus: selected,
                                resetProgress: resetProgress,
                                chapters: chapters,
                              );
                              if (!ctx.mounted) return;
                              Navigator.of(ctx).pop(true);
                            } on Object catch (e) {
                              if (!ctx.mounted) return;
                              setState(() {
                                saving = false;
                                error = userFacingErrorText(e);
                              });
                            }
                          },
                  child: Text(l10n.coreConfirm),
                ),
              ],
            );
          },
        ),
  );
  return changed == true;
}
