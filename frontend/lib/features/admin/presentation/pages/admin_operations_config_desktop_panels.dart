part of 'admin_operations_pages.dart';

/// 行内文本框：外部值变化且未聚焦时回灌，避免覆盖正在输入的内容。
/// 敏感项提供明文/掩码切换眼睛按钮，数值项提供格式校验与单位后缀提示。
class _ConfigField extends StatefulWidget {
  const _ConfigField({
    required this.value,
    required this.obscure,
    required this.onChanged,
    this.numeric = false,
    this.unitSuffix,
  });

  final String value;
  final bool obscure;
  final ValueChanged<String> onChanged;
  final bool numeric;
  final String? unitSuffix;

  @override
  State<_ConfigField> createState() => _ConfigFieldState();
}

class _ConfigFieldState extends State<_ConfigField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.value,
  );
  final FocusNode _focus = FocusNode();
  bool _revealed = false;

  @override
  void didUpdateWidget(_ConfigField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_focus.hasFocus && widget.value != _controller.text) {
      _controller.text = widget.value;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool get _hasInvalidNumber {
    if (!widget.numeric) return false;
    final trimmed = _controller.text.trim();
    if (trimmed.isEmpty) return false;
    final parsed = num.tryParse(trimmed);
    return parsed == null || parsed < 0;
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final invalid = _hasInvalidNumber;
    final field = DesktopTextField(
      controller: _controller,
      focusNode: _focus,
      height: 32,
      obscure: widget.obscure && !_revealed,
      onChanged: (next) {
        if (widget.numeric) setState(() {});
        widget.onChanged(next);
      },
    );
    return Row(
      children: [
        Expanded(
          child: DecoratedBox(
            decoration:
                invalid
                    ? BoxDecoration(
                      borderRadius: BorderRadius.circular(
                        DesktopMetrics.radiusSmall,
                      ),
                      border: Border.all(color: skin.bad),
                    )
                    : const BoxDecoration(),
            child: field,
          ),
        ),
        if (widget.unitSuffix != null && widget.unitSuffix!.isNotEmpty) ...[
          const SizedBox(width: 6),
          Text(widget.unitSuffix!, style: DesktopType.micro(skin.text3)),
        ],
        if (widget.obscure) ...[
          const SizedBox(width: 4),
          DesktopIconButton(
            icon: _revealed ? DesktopIcons.eyeOff : DesktopIcons.eye,
            size: 28,
            iconSize: 14,
            tooltip:
                _revealed
                    ? AppLocalizations.of(context).coreHidePassword
                    : AppLocalizations.of(context).coreShowPassword,
            onPressed: () => setState(() => _revealed = !_revealed),
          ),
        ],
      ],
    );
  }
}

/// 字节数配置专用编辑器（样例 `AdminConfig.tsx` bytes editor）：
/// 数值输入 + B/KB/MB/GB/TB 单位下拉，实时折算为字节整数字符串提交。
class _ConfigBytesField extends StatefulWidget {
  const _ConfigBytesField({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  State<_ConfigBytesField> createState() => _ConfigBytesFieldState();
}

class _ConfigBytesFieldState extends State<_ConfigBytesField> {
  static const _units = <({String label, int factor})>[
    (label: 'B', factor: 1),
    (label: 'KB', factor: 1024),
    (label: 'MB', factor: 1024 * 1024),
    (label: 'GB', factor: 1024 * 1024 * 1024),
    (label: 'TB', factor: 1024 * 1024 * 1024 * 1024),
  ];

  late final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();
  int _unitIndex = 2;

  @override
  void initState() {
    super.initState();
    _syncFromBytes(widget.value);
  }

  @override
  void didUpdateWidget(_ConfigBytesField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_focus.hasFocus && oldWidget.value != widget.value) {
      _syncFromBytes(widget.value);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _syncFromBytes(String raw) {
    final bytes = int.tryParse(raw.trim());
    if (bytes == null || bytes <= 0) {
      _unitIndex = 2;
      _controller.text = raw.trim();
      return;
    }
    var chosen = 0;
    for (var i = _units.length - 1; i >= 0; i--) {
      if (bytes >= _units[i].factor && bytes % _units[i].factor == 0) {
        chosen = i;
        break;
      }
    }
    _unitIndex = chosen;
    final scaled = bytes / _units[chosen].factor;
    _controller.text =
        scaled == scaled.roundToDouble()
            ? '${scaled.round()}'
            : scaled.toStringAsFixed(2);
  }

  void _emit(String text, int unitIndex) {
    final numValue = double.tryParse(text.trim());
    if (numValue == null || numValue < 0) {
      widget.onChanged(text.trim());
      return;
    }
    final bytes = (numValue * _units[unitIndex].factor).round();
    widget.onChanged('$bytes');
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final parsed = double.tryParse(_controller.text.trim());
    final invalid =
        _controller.text.trim().isNotEmpty && (parsed == null || parsed < 0);
    return Row(
      children: [
        Expanded(
          child: DecoratedBox(
            decoration:
                invalid
                    ? BoxDecoration(
                      borderRadius: BorderRadius.circular(
                        DesktopMetrics.radiusSmall,
                      ),
                      border: Border.all(color: skin.bad),
                    )
                    : const BoxDecoration(),
            child: DesktopTextField(
              controller: _controller,
              focusNode: _focus,
              height: 32,
              onChanged: (next) {
                setState(() {});
                _emit(next, _unitIndex);
              },
            ),
          ),
        ),
        const SizedBox(width: 6),
        SizedBox(
          width: 72,
          child: DesktopSelect<int>(
            value: _unitIndex,
            variant: DesktopSelectVariant.small,
            options: [
              for (var i = 0; i < _units.length; i++)
                DesktopSelectOption(value: i, label: _units[i].label),
            ],
            onChanged: (next) {
              setState(() => _unitIndex = next);
              _emit(_controller.text, next);
            },
          ),
        ),
      ],
    );
  }
}

/// 角色多选配置专用编辑器（如 `auth.two-factor.required-roles`）。
class _ConfigRolesField extends StatelessWidget {
  const _ConfigRolesField({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final selected =
        value
            .split(',')
            .map((e) => e.trim().toUpperCase())
            .where((e) => e.isNotEmpty)
            .toSet();
    return Align(
      alignment: Alignment.centerRight,
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        alignment: WrapAlignment.end,
        children: [
          for (final role in AdminRoles.allRoles)
            DesktopChipButton(
              label: _adminRoleName(l10n, role),
              selected: selected.contains(role),
              onTap: () {
                final next = Set<String>.from(selected);
                if (!next.remove(role)) {
                  next.add(role);
                }
                final ordered = AdminRoles.allRoles
                    .where(next.contains)
                    .join(',');
                onChanged(ordered);
              },
            ),
        ],
      ),
    );
  }
}

bool _isBytesConfigEntry(AdminConfigEntry entry) {
  final key = entry.key.toLowerCase();
  final type = entry.valueType.toUpperCase();
  return type == 'BYTES' ||
      key.endsWith('-bytes') ||
      key.endsWith('.bytes') ||
      key.contains('max-bytes') ||
      key.contains('size-bytes');
}

bool _isRolesConfigEntry(AdminConfigEntry entry) {
  final key = entry.key.toLowerCase();
  return key.endsWith('.required-roles') || key.endsWith('-roles');
}

bool _isNumericConfigEntry(AdminConfigEntry entry) {
  final type = entry.valueType.toUpperCase();
  return type == 'INTEGER' ||
      type == 'INT' ||
      type == 'LONG' ||
      type == 'DOUBLE' ||
      type == 'NUMBER';
}

bool _isInvalidConfigValue(AdminConfigEntry entry, String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return false;
  if (_isBytesConfigEntry(entry) || _isNumericConfigEntry(entry)) {
    final parsed = num.tryParse(trimmed);
    return parsed == null || parsed < 0;
  }
  return false;
}

String? _configNumericUnit(AdminConfigEntry entry) {
  final key = entry.key.toLowerCase();
  if (key.endsWith('-ms') || key.endsWith('-millis')) return 'ms';
  if (key.endsWith('-seconds') || key.endsWith('.timeout')) return 's';
  if (key.endsWith('-minutes')) return 'min';
  if (key.endsWith('-hours')) return 'h';
  if (key.endsWith('-days')) return 'd';
  if (key.endsWith('-mb')) return 'MB';
  return null;
}

bool _isConfigParentDisabled(
  AdminConfigEntry entry,
  List<AdminConfigEntry> all,
  String Function(AdminConfigEntry) valueOf,
) {
  if (entry.key.endsWith('.enabled')) return false;
  final lastDot = entry.key.lastIndexOf('.');
  if (lastDot <= 0) return false;
  final parentKey = '${entry.key.substring(0, lastDot)}.enabled';
  for (final candidate in all) {
    if (candidate.key == parentKey) {
      return valueOf(candidate) == 'false';
    }
  }
  return false;
}

Widget _buildConfigValueEditor({
  required AppLocalizations l10n,
  required DesktopSkin skin,
  required AdminConfigEntry entry,
  required String value,
  required ValueChanged<String> onChanged,
}) {
  final isBool = entry.valueType.toUpperCase() == 'BOOLEAN';
  final choices = entry.allowedValues;
  if (!entry.editable) {
    return Text(
      isBool
          ? (value == 'true' ? l10n.adminConfigOn : l10n.adminConfigOff)
          : _configValueSummary(l10n, entry),
      textAlign: TextAlign.right,
      style: DesktopType.dense(skin.text2),
    );
  }
  if (isBool) {
    return Align(
      alignment: Alignment.centerRight,
      child: DesktopToggle(
        value: value == 'true',
        label: entry.key,
        onChanged: (next) => onChanged(next ? 'true' : 'false'),
      ),
    );
  }
  if (_isRolesConfigEntry(entry)) {
    return _ConfigRolesField(value: value, onChanged: onChanged);
  }
  if (choices.isNotEmpty && choices.length <= 6) {
    return Align(
      alignment: Alignment.centerRight,
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        alignment: WrapAlignment.end,
        children: [
          for (final choice in choices)
            DesktopChipButton(
              label: choice,
              selected: value == choice,
              onTap: () => onChanged(choice),
            ),
        ],
      ),
    );
  }
  if (_isBytesConfigEntry(entry)) {
    return _ConfigBytesField(value: value, onChanged: onChanged);
  }
  return _ConfigField(
    value: value,
    obscure: _isSensitiveConfigEntry(entry),
    numeric: _isNumericConfigEntry(entry),
    unitSuffix: _configNumericUnit(entry),
    onChanged: onChanged,
  );
}

/// 配置控制台的历史与复核：从主面板拆出，避免单文件越过 800 行闸门。
extension _DesktopConfigPanels on _DesktopConfigPanelState {
  Widget _historyCard(AppLocalizations l10n, DesktopSkin skin) {
    final totalPages =
        (_history.length / _DesktopConfigPanelState._historyPageSize).ceil();
    final page = totalPages == 0 ? 0 : _historyPage.clamp(0, totalPages - 1);
    final items =
        _history
            .skip(page * _DesktopConfigPanelState._historyPageSize)
            .take(_DesktopConfigPanelState._historyPageSize)
            .toList();
    return AdminCard(
      title: l10n.desktopConfigHistory,
      count: _history.length,
      subtitle: l10n.desktopConfigHistoryScope,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_history.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                l10n.desktopConfigHistoryEmpty,
                style: DesktopType.dense(skin.text3),
              ),
            )
          else ...[
            for (final change in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                  decoration: BoxDecoration(
                    color: skin.panel,
                    borderRadius: BorderRadius.circular(DesktopMetrics.radius),
                    border: Border.all(color: skin.line),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              change.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DesktopType.denseStrong(skin.text),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${change.key} · '
                              '${DateFormat.Hms().format(change.at)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DesktopType.caption(skin.text3),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        change.display(change.from),
                        style: DesktopType.dense(skin.bad).copyWith(
                          decoration: TextDecoration.lineThrough,
                          decorationColor: skin.bad,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Icon(
                          DesktopIcons.chevron,
                          size: 13,
                          color: skin.text3,
                        ),
                      ),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 180),
                        child: Text(
                          change.display(change.to),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.dense(
                            skin.ok,
                          ).copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                      const SizedBox(width: 10),
                      DesktopButton(
                        label: l10n.adminRollback,
                        variant: DesktopButtonVariant.ghost,
                        tooltip:
                            change.rollbackAvailable
                                ? null
                                : l10n.desktopConfigSecretRollbackUnavailable,
                        onPressed:
                            _rollingBack || !change.rollbackAvailable
                                ? null
                                : () => _rollback(change),
                      ),
                    ],
                  ),
                ),
              ),
            AdminPager(
              page: page,
              totalPages: totalPages,
              totalItems: _history.length,
              pageSize: _DesktopConfigPanelState._historyPageSize,
              summary: l10n.desktopConfigHistoryTotal(_history.length),
              onPageChanged: (next) => _rebuild(() => _historyPage = next),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _review(List<AdminConfigEntry> items) async {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final changes = items.where(_isDirty).toList();
    if (changes.isEmpty) {
      return;
    }
    final confirmed = await showDesktopDialog<bool>(
      context,
      builder:
          (dialogContext) => DesktopDialog(
            title: l10n.desktopConfigReviewTitle(changes.length),
            eyebrow: l10n.desktopConfigReview,
            lead: Icon(DesktopIcons.settings, size: 20, color: skin.text2),
            width: 640,
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.desktopConfigReviewHint,
                  style: DesktopType.caption(skin.text3),
                ),
                const SizedBox(height: 12),
                for (final entry in changes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                      decoration: BoxDecoration(
                        color: skin.panel,
                        borderRadius: BorderRadius.circular(
                          DesktopMetrics.radius,
                        ),
                        border: Border.all(color: skin.line),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _configTitle(l10n, entry),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: DesktopType.denseStrong(skin.text),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  entry.key,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: DesktopType.caption(skin.text3),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            _display(entry, entry.value),
                            style: DesktopType.dense(skin.bad).copyWith(
                              decoration: TextDecoration.lineThrough,
                              decorationColor: skin.bad,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Icon(
                              DesktopIcons.chevron,
                              size: 13,
                              color: skin.text3,
                            ),
                          ),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 190),
                            child: Text(
                              _display(entry, _draft[entry.key] ?? ''),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DesktopType.dense(
                                skin.ok,
                              ).copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            actions: [
              DesktopButton(
                label: l10n.adminCancel,
                variant: DesktopButtonVariant.ghost,
                onPressed: () => closeDesktopModal(dialogContext, false),
              ),
              DesktopButton(
                label: l10n.desktopConfigSaveChanges,
                variant: DesktopButtonVariant.primary,
                onPressed: () => closeDesktopModal(dialogContext, true),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    await _save(changes);
  }
}

/// 配置中心底部/顶部悬浮保存操作条，统一复用保证悬浮形态与内嵌态视觉一致。
class _DesktopConfigSaveBar extends StatelessWidget {
  const _DesktopConfigSaveBar({
    required this.dirtyCount,
    required this.hasRestartRequired,
    this.hasInvalid = false,
    required this.saving,
    required this.onDiscard,
    required this.onReview,
    required this.onSave,
  });

  final int dirtyCount;
  final bool hasRestartRequired;
  final bool hasInvalid;
  final bool saving;
  final VoidCallback onDiscard;
  final VoidCallback onReview;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final blocked = saving || hasInvalid;
    return DesktopSurfaceContext(
      onCardSurface: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 12, 12, 12),
        decoration: BoxDecoration(
          color: solidSurface ? skin.panelSolid : skin.pop,
          borderRadius: BorderRadius.circular(DesktopMetrics.radiusCard),
          border: Border.all(
            color: hasInvalid ? skin.bad.withValues(alpha: 0.65) : skin.line2,
          ),
          boxShadow: skin.shadow,
        ),
        child: Row(
          children: [
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: hasInvalid ? skin.bad : skin.warm,
                boxShadow: [
                  BoxShadow(
                    color: (hasInvalid ? skin.bad : skin.warm).withValues(
                      alpha: 0.25,
                    ),
                    blurRadius: 0,
                    spreadRadius: 4,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    hasInvalid
                        ? l10n.adminConfigInvalidBanner
                        : l10n.desktopConfigUnsaved(dirtyCount),
                    style: DesktopType.denseStrong(
                      hasInvalid ? skin.bad : skin.text,
                    ),
                  ),
                  if (hasRestartRequired)
                    DesktopChip(l10n.adminRestartRequired, tone: skin.warm),
                ],
              ),
            ),
            DesktopButton(
              label: l10n.desktopConfigDiscard,
              variant: DesktopButtonVariant.ghost,
              onPressed: saving ? null : onDiscard,
            ),
            const SizedBox(width: 8),
            DesktopButton(
              label: l10n.desktopConfigReview,
              variant: DesktopButtonVariant.soft,
              onPressed: blocked ? null : onReview,
            ),
            const SizedBox(width: 8),
            DesktopButton(
              label: l10n.desktopConfigSaveChanges,
              variant: DesktopButtonVariant.primary,
              busy: saving,
              onPressed: blocked ? null : onSave,
            ),
          ],
        ),
      ),
    );
  }
}
