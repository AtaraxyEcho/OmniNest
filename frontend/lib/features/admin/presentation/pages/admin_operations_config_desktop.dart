part of 'admin_operations_pages.dart';

/// 配置筛选口径（样例 `AdminConfig.tsx` 的四枚 chip）。
enum _ConfigFilter { all, modified, restart, secrets }

/// 本会话内的一次改动：保存时记录，回滚时把旧值写回服务端。
class _ConfigChange {
  const _ConfigChange({
    required this.id,
    required this.key,
    required this.label,
    required this.from,
    required this.to,
    required this.at,
    this.sensitive = false,
    this.rollbackAvailable = true,
  });

  final int id;
  final String key;
  final String label;

  /// 原始旧值：回滚要把它原样写回服务端，不能存掩码。
  final String from;

  /// 原始新值。
  final String to;
  final DateTime at;
  final bool sensitive;
  final bool rollbackAvailable;

  /// 展示值：敏感项与空值都换成不可回写的占位。
  String display(String value) {
    if (sensitive) {
      return value.isEmpty ? '—' : '••••••••';
    }
    return value.isEmpty ? '—' : value;
  }
}

/// 配置控制台（样例 `AdminConfig.tsx`）：左侧分组轨 + 右侧行式编辑器，
/// 修改先落本地草稿，底部浮动保存条统一提交。保存前可开复核 diff，
/// 保存后把本次改动记进会话历史，可逐条回滚。
class _DesktopConfigPanel extends ConsumerStatefulWidget {
  const _DesktopConfigPanel({required this.view});

  final AdminConfigManagementView view;

  @override
  ConsumerState<_DesktopConfigPanel> createState() =>
      _DesktopConfigPanelState();
}

class _DesktopConfigPanelState extends ConsumerState<_DesktopConfigPanel> {
  static const _historyPageSize = 5;

  String _group = 'ALL';
  final Map<String, String> _draft = {};
  final TextEditingController _search = TextEditingController();
  _ConfigFilter _filter = _ConfigFilter.all;
  final List<_ConfigChange> _history = [];
  int _historyPage = 0;
  int _nextChangeId = 0;
  bool _saving = false;
  bool _rollingBack = false;

  /// 拆到 part 里的面板片段没有 `setState` 权限（受保护成员），统一走这里。
  void _rebuild(VoidCallback update) => setState(update);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _valueOf(AdminConfigEntry entry) => _draft[entry.key] ?? entry.value;

  bool _isDirty(AdminConfigEntry entry) {
    if (!_draft.containsKey(entry.key)) {
      return false;
    }
    final value = _draft[entry.key]!;
    if (_isSensitiveConfigEntry(entry)) {
      // 敏感项在列表响应中不回传明文，留空表示“保持现有密钥不变”，避免误清空已配置凭据。
      return value.isNotEmpty;
    }
    return value != entry.value;
  }

  bool _modifiedFromDefault(AdminConfigEntry entry) {
    if (!_draft.containsKey(entry.key)) {
      return entry.modifiedFromDefault;
    }
    final value = _draft[entry.key]!;
    return _isSensitiveConfigEntry(entry)
        ? value.isNotEmpty
        : value != entry.defaultValue;
  }

  int get _dirtyCount => widget.view.items.where(_isDirty).length;

  bool _passesFilter(AdminConfigEntry entry) => switch (_filter) {
    _ConfigFilter.all => true,
    _ConfigFilter.modified => _modifiedFromDefault(entry) || _isDirty(entry),
    _ConfigFilter.restart => entry.refreshScope == 'RESTART_REQUIRED',
    _ConfigFilter.secrets => _isSensitiveConfigEntry(entry),
  };

  /// 表格与历史里展示的取值：敏感项只给掩码，避免把密钥写进界面或导出物。
  String _display(AdminConfigEntry entry, String value) {
    if (_isSensitiveConfigEntry(entry)) {
      return value.isEmpty ? '—' : '••••••••';
    }
    return value.isEmpty ? '—' : value;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final all =
        widget.view.items
            .where((item) => !_isRemovedConfigKey(item.key))
            .toList();
    final query = _search.text.trim().toLowerCase();
    final base =
        query.isEmpty
            ? all
            : all.where((item) {
              return item.key.toLowerCase().contains(query) ||
                  _configTitle(l10n, item).toLowerCase().contains(query) ||
                  item.description.toLowerCase().contains(query);
            }).toList();
    final groups = <String, List<AdminConfigEntry>>{};
    for (final item in base) {
      groups.putIfAbsent(_configGroup(l10n, item), () => []).add(item);
    }
    final names = groups.keys.toList();
    final visible =
        base.where((item) {
          return (_group == 'ALL' || _configGroup(l10n, item) == _group) &&
              _passesFilter(item);
        }).toList();
    final modifiedCount = all.where((item) => item.modifiedFromDefault).length;
    final modifiedFilterCount =
        all
            .where((item) => _modifiedFromDefault(item) || _isDirty(item))
            .length;
    final parameterList =
        _group == '_HISTORY'
            ? _historyCard(l10n, skin)
            : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (visible.isEmpty)
                  _emptyState(l10n, skin)
                else
                  for (final entry in groups.entries)
                    if (_group == 'ALL' || entry.key == _group) ...[
                      () {
                        final matched =
                            entry.value.where(_passesFilter).toList();
                        if (matched.isEmpty) return const SizedBox.shrink();
                        // 与上方「配置中心」AdminCard 统一使用纯净无色卡头 + 细分隔线，
                        // 不再在卡片顶部叠放色带，Glass/Solid 双态保持通透克制。
                        return DesktopCard(
                          padding: EdgeInsets.zero,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  16,
                                  20,
                                  12,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      _configGroupIcon(
                                        entry.value.first.category,
                                      ),
                                      size: 16,
                                      color: skin.accent,
                                    ),
                                    const SizedBox(width: 9),
                                    Text.rich(
                                      TextSpan(
                                        text: entry.key,
                                        style: DesktopType.cardTitle(skin.text),
                                        children: [
                                          TextSpan(
                                            text: ' · ${matched.length}',
                                            style: DesktopType.caption(
                                              skin.text3,
                                            ).copyWith(
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Divider(height: 1, color: skin.line),
                              if (entry.value.first.category == 'reader' &&
                                  _search.text.trim().isEmpty &&
                                  _filter == _ConfigFilter.all) ...[
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    20,
                                    16,
                                    20,
                                    16,
                                  ),
                                  child: AdminReaderTtsSection(
                                    isDesktop: true,
                                    onConfigSaved: () {
                                      setState(() {
                                        _draft.removeWhere(
                                          (key, _) =>
                                              key.startsWith('reader.tts.'),
                                        );
                                      });
                                    },
                                  ),
                                ),
                                Divider(height: 1, color: skin.line),
                              ],
                              for (var i = 0; i < matched.length; i++) ...[
                                if (i > 0) Divider(height: 1, color: skin.line),
                                _row(context, l10n, skin, matched[i], all),
                              ],
                            ],
                          ),
                        );
                      }(),
                    ],
              ],
            );

    final headerCard = AdminCard(
      title: l10n.adminConfigCenter,
      subtitle: l10n.desktopConfigOverview(all.length, modifiedCount),
      childGap: 14,
      action: Wrap(
        spacing: 8,
        children: [
          DesktopButton(
            label: l10n.desktopConfigExport,
            icon: DesktopIcons.download,
            variant: DesktopButtonVariant.soft,
            onPressed: all.isEmpty ? null : () => _export(all),
          ),
          DesktopButton(
            label: l10n.desktopConfigRestoreDefaults,
            icon: DesktopIcons.restore,
            variant: DesktopButtonVariant.soft,
            onPressed:
                modifiedCount == 0 && _dirtyCount == 0
                    ? null
                    : () => _stageDefaults(all),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 280,
                child: DesktopTextField(
                  controller: _search,
                  hint: l10n.desktopConfigSearchHint,
                  prefixIcon: DesktopIcons.search,
                  height: DesktopMetrics.searchBoxHeight,
                  clearable: true,
                  keyName: 'desktopConfigSearch',
                  onChanged: (_) => setState(() {}),
                ),
              ),
              _filterChip(l10n.desktopFilterAll, _ConfigFilter.all, all.length),
              _filterChip(
                l10n.desktopConfigFilterModified,
                _ConfigFilter.modified,
                modifiedFilterCount,
              ),
              _filterChip(
                l10n.adminRestartRequired,
                _ConfigFilter.restart,
                all
                    .where((item) => item.refreshScope == 'RESTART_REQUIRED')
                    .length,
              ),
              _filterChip(
                l10n.desktopConfigFilterSecrets,
                _ConfigFilter.secrets,
                all.where(_isSensitiveConfigEntry).length,
              ),
            ],
          ),
        ],
      ),
    );
    final hasInvalid = all.any(
      (item) => _isDirty(item) && _isInvalidConfigValue(item, _valueOf(item)),
    );
    final saveBar =
        _dirtyCount > 0
            ? _DesktopConfigSaveBar(
              dirtyCount: _dirtyCount,
              hasRestartRequired: all.any(
                (item) =>
                    _isDirty(item) && item.refreshScope == 'RESTART_REQUIRED',
              ),
              hasInvalid: hasInvalid,
              saving: _saving,
              onDiscard: () => setState(_draft.clear),
              onReview: () => _review(all),
              onSave: () => _save(all),
            )
            : null;
    // 左侧分类轨收纳进统一 DesktopCard（Glass 自动毛玻璃、Solid 自动纯色不透明），
    // 彻底消除 Solid 模式下逐条半透明黑底胶囊浮于壁纸上的割裂感。
    Widget buildRailColumn() => DesktopCard(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _railButton(
            l10n.desktopFilterAll,
            'ALL',
            all.length,
            icon: DesktopIcons.settings,
          ),
          for (final name in names)
            _railButton(
              name,
              name,
              groups[name]!.length,
              icon: _configGroupIcon(groups[name]!.first.category),
              dirty: groups[name]!.any(_isDirty),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            child: Divider(height: 1, color: skin.line),
          ),
          _railButton(
            l10n.desktopConfigHistory,
            '_HISTORY',
            _history.length,
            icon: DesktopIcons.history,
          ),
        ],
      ),
    );
    Widget buildChipStrip() => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _chipButton(l10n.desktopFilterAll, all.length, value: 'ALL'),
          for (final name in names) ...[
            const SizedBox(width: 6),
            _chipButton(
              name,
              groups[name]!.length,
              dirty: groups[name]!.any(_isDirty),
            ),
          ],
          const SizedBox(width: 6),
          _chipButton(
            l10n.desktopConfigHistory,
            _history.length,
            value: '_HISTORY',
          ),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        final bounded = constraints.maxHeight.isFinite;
        final hosted = DesktopShellScope.isHosted(context);
        final playerClearance = DesktopMetrics.playerBarClearanceFor(
          MediaQuery.sizeOf(context).width,
        );
        final floatingBottom = hosted ? playerClearance : 20.0;
        final listBottomClearance =
            (_dirtyCount > 0 ? 88.0 : 0.0) + (hosted ? playerClearance : 32.0);
        if (!bounded) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              headerCard,
              const SizedBox(height: 12),
              if (saveBar != null) ...[saveBar, const SizedBox(height: 12)],
              if (!wide) ...[
                buildChipStrip(),
                const SizedBox(height: 8),
                parameterList,
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 216, child: buildRailColumn()),
                    const SizedBox(width: 16),
                    Expanded(child: parameterList),
                  ],
                ),
            ],
          );
        }

        // 有界视口内固定顶部概览与底部保存操作条，分组与参数区在视口内独立滚动，
        // 避免长表单把未保存操作条挤出视野。
        return Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                headerCard,
                const SizedBox(height: 12),
                Expanded(
                  child:
                      wide
                          ? Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(
                                width: 216,
                                child: SingleChildScrollView(
                                  padding: EdgeInsets.only(
                                    bottom: listBottomClearance,
                                  ),
                                  child: buildRailColumn(),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: SingleChildScrollView(
                                  padding: EdgeInsets.only(
                                    bottom: listBottomClearance,
                                  ),
                                  child: parameterList,
                                ),
                              ),
                            ],
                          )
                          : SingleChildScrollView(
                            padding: EdgeInsets.only(
                              bottom: listBottomClearance,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                buildChipStrip(),
                                const SizedBox(height: 8),
                                parameterList,
                              ],
                            ),
                          ),
                ),
              ],
            ),
            if (saveBar != null)
              Positioned(
                left: 0,
                right: 0,
                bottom: floatingBottom,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 780),
                    child: saveBar,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  void _stageDefaults(List<AdminConfigEntry> entries) {
    setState(() {
      for (final entry in entries) {
        // 恢复默认不得把已配置的敏感密钥批量置空，防止无回滚地抹除 SMTP/天气/刮削/TTS 凭据。
        if (entry.editable && !_isSensitiveConfigEntry(entry)) {
          _draft[entry.key] = entry.defaultValue;
        }
      }
    });
  }

  IconData _configGroupIcon(String category) => switch (category) {
    'media' => DesktopIcons.film,
    'reader' => DesktopIcons.book,
    'music' => DesktopIcons.music,
    'photo' => DesktopIcons.image,
    'storage' || 'upload' => DesktopIcons.server,
    'security' || 'auth' => DesktopIcons.shield,
    'weather' => DesktopIcons.cloudSun,
    'backdrop' => DesktopIcons.wallpaper,
    'notification' => DesktopIcons.mail,
    _ => DesktopIcons.settings,
  };

  Widget _filterChip(String label, _ConfigFilter filter, int count) {
    return DesktopChipButton(
      label: '$label · $count',
      selected: _filter == filter,
      onTap: () => setState(() => _filter = filter),
    );
  }

  Widget _emptyState(AppLocalizations l10n, DesktopSkin skin) {
    return DesktopCard(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
      child: Column(
        children: [
          Icon(DesktopIcons.search, size: 22, color: skin.text3),
          const SizedBox(height: 10),
          Text(l10n.desktopConfigNoMatch, style: DesktopType.dense(skin.text2)),
          const SizedBox(height: 8),
          DesktopButton(
            label: l10n.adminClearFilters,
            variant: DesktopButtonVariant.soft,
            onPressed:
                () => setState(() {
                  _search.clear();
                  _filter = _ConfigFilter.all;
                  _group = 'ALL';
                }),
          ),
        ],
      ),
    );
  }

  Widget _railButton(
    String label,
    String value,
    int count, {
    IconData? icon,
    bool dirty = false,
  }) {
    final skin = DesktopSkin.of(context);
    final active = _group == value;
    final activeBg = skin.accentWash(skin.isDark ? 0.16 : 0.12);
    final activeBorder = skin.accentWash(skin.isDark ? 0.30 : 0.24);
    final iconColor = active ? skin.accent : skin.text3;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: DesktopHover(
        builder: (context, hovered) {
          final labelColor = active || hovered ? skin.text : skin.text2;
          return GestureDetector(
            onTap: () => setState(() => _group = value),
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              curve: DesktopMotion.ease,
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color:
                    active
                        ? activeBg
                        : hovered
                        ? skin.raise
                        : Colors.transparent,
                border: Border.all(
                  color: active ? activeBorder : Colors.transparent,
                ),
                borderRadius: BorderRadius.circular(DesktopMetrics.radiusSmall),
              ),
              child: Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 14, color: iconColor),
                    const SizedBox(width: 8),
                  ],
                  if (dirty)
                    Container(
                      width: 7,
                      height: 7,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: skin.warm,
                      ),
                    ),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.dense(labelColor).copyWith(
                        fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ),
                  Text(
                    '$count',
                    style: DesktopType.nano(
                      active ? skin.accent : skin.text3,
                    ).copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _chipButton(
    String label,
    int count, {
    String? value,
    bool dirty = false,
  }) {
    final target = value ?? label;
    return DesktopChipButton(
      label: dirty ? '$label · $count •' : '$label · $count',
      selected: _group == target,
      onTap: () => setState(() => _group = target),
    );
  }

  Widget _row(
    BuildContext context,
    AppLocalizations l10n,
    DesktopSkin skin,
    AdminConfigEntry entry,
    List<AdminConfigEntry> all,
  ) {
    final dirty = _isDirty(entry);
    final canEdit = entry.editable;
    final value = _valueOf(entry);
    final restart = entry.refreshScope == 'RESTART_REQUIRED';
    final parentDisabled = _isConfigParentDisabled(entry, all, _valueOf);
    final canResetToDefault =
        !dirty &&
        canEdit &&
        entry.modifiedFromDefault &&
        !_isSensitiveConfigEntry(entry);
    final rowContent = Container(
      padding: const EdgeInsets.fromLTRB(18, 13, 14, 13),
      decoration:
          dirty
              ? BoxDecoration(
                color: skin.warm.withValues(alpha: 0.08),
                border: Border(left: BorderSide(color: skin.warm, width: 3)),
              )
              : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        _configTitle(l10n, entry),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.denseStrong(skin.text),
                      ),
                    ),
                    if (restart) ...[
                      const SizedBox(width: 8),
                      DesktopChip(l10n.adminRestartRequired),
                    ],
                    if (_isSensitiveConfigEntry(entry)) ...[
                      const SizedBox(width: 8),
                      DesktopChip(l10n.desktopConfigSensitiveTag),
                    ],
                    if (!canEdit) ...[
                      const SizedBox(width: 8),
                      DesktopChip(l10n.adminConfigReadOnly),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  _configDescription(l10n, entry),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: DesktopType.caption(skin.text2),
                ),
                const SizedBox(height: 3),
                Text(entry.key, style: DesktopType.mono(skin.text3)),
                if (parentDisabled) ...[
                  const SizedBox(height: 4),
                  Text(
                    l10n.adminConfigDependsOnParent,
                    style: DesktopType.micro(skin.warm),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 20),
          SizedBox(
            width: 300,
            child: _buildConfigValueEditor(
              l10n: l10n,
              skin: skin,
              entry: entry,
              value: value,
              onChanged: (next) {
                setState(() {
                  if (_isSensitiveConfigEntry(entry) && next.isEmpty) {
                    _draft.remove(entry.key);
                  } else {
                    _draft[entry.key] = next;
                  }
                });
              },
            ),
          ),
          const SizedBox(width: 6),
          DesktopIconButton(
            icon:
                (canResetToDefault && !_isSensitiveConfigEntry(entry))
                    ? DesktopIcons.restore
                    : DesktopIcons.undo,
            size: 32,
            iconSize: 15,
            tooltip:
                (canResetToDefault && !_isSensitiveConfigEntry(entry))
                    ? l10n.desktopConfigRestoreDefaults
                    : l10n.desktopConfigResetRow,
            onPressed:
                dirty
                    ? () => setState(() => _draft.remove(entry.key))
                    : (canResetToDefault && !_isSensitiveConfigEntry(entry))
                    ? () =>
                        setState(() => _draft[entry.key] = entry.defaultValue)
                    : null,
          ),
        ],
      ),
    );
    if (!parentDisabled) return rowContent;
    return Opacity(
      opacity: 0.52,
      alwaysIncludeSemantics: true,
      child: rowContent,
    );
  }

  Future<void> _save(List<AdminConfigEntry> items) async {
    final l10n = AppLocalizations.of(context);
    final actions = ref.read(adminOperationsActionsProvider);
    final changes = items.where(_isDirty).toList();
    if (changes.isEmpty) {
      return;
    }
    setState(() => _saving = true);
    var saved = 0;
    try {
      for (final entry in changes) {
        final next = _draft[entry.key]!;
        await actions.updateConfig(entry.key, next);
        saved++;
        final change = _ConfigChange(
          id: _nextChangeId++,
          key: entry.key,
          label: _configTitle(l10n, entry),
          from: entry.value,
          to: next,
          at: DateTime.now(),
          sensitive: _isSensitiveConfigEntry(entry),
          rollbackAvailable:
              !_isSensitiveConfigEntry(entry) || !entry.sensitiveConfigured,
        );
        // 逐条成功即同步清理草稿并写入历史，避免批量保存中途失败导致已落库项仍滞留在待保存草稿中。
        if (mounted) {
          setState(() {
            _draft.remove(entry.key);
            _history.insert(0, change);
            _historyPage = 0;
          });
        } else {
          _draft.remove(entry.key);
        }
      }
      if (!mounted) {
        return;
      }
      showOmniFeedback(
        context,
        l10n.adminConfigSaved('$saved'),
        severity: OmniFeedbackSeverity.success,
      );
    } on Object catch (error) {
      if (mounted) {
        showOmniFeedback(
          context,
          errorReason(error, l10n),
          severity: OmniFeedbackSeverity.error,
        );
      }
    } finally {
      if (saved > 0) {
        ref.invalidate(adminConfigsProvider);
      }
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _rollback(_ConfigChange change) async {
    if (!change.rollbackAvailable) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final actions = ref.read(adminOperationsActionsProvider);
    setState(() => _rollingBack = true);
    try {
      await actions.updateConfig(change.key, change.from);
      if (!mounted) {
        return;
      }
      setState(() {
        _history.removeWhere((item) => item.id == change.id);
        _historyPage = 0;
      });
      ref.invalidate(adminConfigsProvider);
      showOmniFeedback(
        context,
        l10n.desktopConfigRolledBack,
        severity: OmniFeedbackSeverity.success,
      );
    } on Object catch (error) {
      if (mounted) {
        showOmniFeedback(
          context,
          errorReason(error, l10n),
          severity: OmniFeedbackSeverity.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _rollingBack = false);
      }
    }
  }

  Future<void> _export(List<AdminConfigEntry> items) async {
    final l10n = AppLocalizations.of(context);
    final payload = <String, String>{
      for (final entry in items)
        entry.key: _isSensitiveConfigEntry(entry) ? '***' : entry.value,
    };
    final text = const JsonEncoder.withIndent('  ').convert(payload);
    try {
      final path = await saveAdminCsvBytes(
        suggestedName: 'omninest-config.json',
        bytes: utf8.encode(text),
      );
      if (!mounted || path == null) {
        return;
      }
      showOmniFeedback(
        context,
        l10n.desktopConfigExported,
        severity: OmniFeedbackSeverity.success,
      );
    } on Object catch (error) {
      if (mounted) {
        showOmniFeedback(
          context,
          errorReason(error, l10n),
          severity: OmniFeedbackSeverity.error,
        );
      }
    }
  }
}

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
      height: DesktopMetrics.searchBoxHeight,
      hasError: invalid,
      obscure: widget.obscure && !_revealed,
      onChanged: (next) {
        if (widget.numeric) setState(() {});
        widget.onChanged(next);
      },
    );
    return Row(
      children: [
        Expanded(child: field),
        if (widget.unitSuffix != null && widget.unitSuffix!.isNotEmpty) ...[
          const SizedBox(width: 6),
          Text(widget.unitSuffix!, style: DesktopType.caption(skin.text3)),
        ],
        if (widget.obscure) ...[
          const SizedBox(width: 4),
          DesktopIconButton(
            icon: _revealed ? DesktopIcons.eyeOff : DesktopIcons.eye,
            size: 32,
            iconSize: 15,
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
    final parsed = double.tryParse(_controller.text.trim());
    final invalid =
        _controller.text.trim().isNotEmpty && (parsed == null || parsed < 0);
    return Row(
      children: [
        Expanded(
          child: DesktopTextField(
            controller: _controller,
            focusNode: _focus,
            height: DesktopMetrics.searchBoxHeight,
            hasError: invalid,
            onChanged: (next) {
              setState(() {});
              _emit(next, _unitIndex);
            },
          ),
        ),
        const SizedBox(width: 6),
        SizedBox(
          width: 76,
          child: DesktopSelect<int>(
            value: _unitIndex,
            variant: DesktopSelectVariant.small,
            height: DesktopMetrics.searchBoxHeight,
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
  // 逐级向上检查所有祖先 `.enabled` 开关（如 reader.scrape.bangumi.url ->
  // reader.scrape.bangumi.enabled -> reader.scrape.enabled），保证总开关关闭时整棵子树同步置灰。
  var cursor = entry.key;
  while (true) {
    final lastDot = cursor.lastIndexOf('.');
    if (lastDot <= 0) return false;
    final prefix = cursor.substring(0, lastDot);
    final parentKey = '$prefix.enabled';
    if (parentKey != entry.key) {
      for (final candidate in all) {
        if (candidate.key == parentKey && valueOf(candidate) == 'false') {
          return true;
        }
      }
    }
    cursor = prefix;
  }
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
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    final radius = BorderRadius.circular(DesktopMetrics.radiusCard);
    final blocked = saving || hasInvalid;
    final bar = DesktopSurfaceContext(
      onCardSurface: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 12, 12, 12),
        decoration: BoxDecoration(
          color: solidSurface ? skin.panelSolid : skin.pop,
          borderRadius: radius,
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
    return backdropActive && !solidSurface
        ? DesktopGlassSurface(
          borderRadius: radius,
          grouped: false,
          blur: 20,
          saturation: 1.25,
          child: bar,
        )
        : bar;
  }
}

/// 配置中心文案映射与判定：分组归类、标题、描述、当前值摘要与敏感判定。
bool _isRemovedConfigKey(String key) {
  return const {
    'media.metadata-providers.enabled',
    'reader.metadata-providers.enabled',
    'reader.metadata-provider.open-library.timeout-seconds',
    'reader.metadata-provider.open-library.max-results',
    'music.metadata-providers.enabled',
    'music.metadata-provider.musicbrainz.request-delay-ms',
    'music.platform.netease.request-delay-ms',
    'music.qq.enabled',
    'music.qq.u-url',
    'music.qq.c-url',
    'music.qq.hosts',
    'media.subtitle.key',
    'media.subtitle.opensubtitles-api-key',
    'photo.geo.cache-enabled',
    'upload.bandwidth.max-parts-per-second',
    'upload.bandwidth.burst-capacity',
    'security.clamav.timeout-millis',
    'file.local-media.enabled',
    'file.local-media.max-files-per-scan',
    'file.local-media.max-scan-depth',
  }.contains(key);
}

String _configGroup(AppLocalizations l10n, AdminConfigEntry entry) {
  return switch (entry.category) {
    'media' => l10n.adminConfigGroupMedia,
    'reader' => l10n.adminConfigGroupReader,
    'music' => l10n.adminConfigGroupMusic,
    'photo' => l10n.adminConfigGroupPhotos,
    'storage' || 'upload' => l10n.adminConfigGroupStorage,
    'security' => l10n.adminConfigGroupSecurity,
    'auth' => l10n.adminConfigGroupAuth,
    'weather' => l10n.adminConfigGroupWeather,
    'backdrop' => l10n.adminConfigGroupBackdrop,
    'notification' => l10n.settingsEmailNotification,
    'general' => l10n.adminConfigGroupSystem,
    _ => l10n.adminConfigGroupOther,
  };
}

String _configTitle(AppLocalizations l10n, AdminConfigEntry entry) {
  final keyTitle =
      <String, String>{
        'media.tmdb.enabled': l10n.adminConfigTmdbEnabled,
        'media.metadata-provider.tmdb.enabled': l10n.adminConfigTmdbEnabled,
        'media.tmdb.token': l10n.adminConfigTmdbAccessToken,
        'media.metadata-provider.tmdb.access-token':
            l10n.adminConfigTmdbAccessToken,
        'media.tmdb.key': l10n.adminConfigTmdbApiKey,
        'media.metadata-provider.tmdb.api-key': l10n.adminConfigTmdbApiKey,
        'media.tmdb.url': l10n.adminConfigTmdbBaseUrl,
        'media.metadata-provider.tmdb.base-url': l10n.adminConfigTmdbBaseUrl,
        'media.tmdb.image-url': l10n.adminConfigTmdbImageUrl,
        'media.tmdb.proxy-url': l10n.adminConfigTmdbProxyUrl,
        'media.tmdb.lang': l10n.adminConfigTmdbLanguage,
        'media.metadata-provider.tmdb.language': l10n.adminConfigTmdbLanguage,
        'media.tmdb.timeout': l10n.adminConfigTmdbTimeout,
        'media.metadata-provider.tmdb.timeout-seconds':
            l10n.adminConfigTmdbTimeout,
        'media.tmdb.strategy': l10n.adminConfigTmdbStrategy,
        'media.metadata-provider.tmdb.search-queries-strategy':
            l10n.adminConfigTmdbStrategy,
        'media.tmdb.limit': l10n.adminConfigTmdbLimit,
        'media.metadata-provider.tmdb.max-results': l10n.adminConfigTmdbLimit,
        'media.tmdb.adult': l10n.adminConfigTmdbAdult,
        'media.metadata-provider.tmdb.include-adult': l10n.adminConfigTmdbAdult,
        'media.transcode.enabled': l10n.adminConfigMediaTranscode,
        'transcode.enabled': l10n.adminConfigMediaTranscode,
        'media.import.enabled': l10n.adminConfigMediaAutoImport,
        'media.auto-import.enabled': l10n.adminConfigMediaAutoImport,
        'reader.gbooks.enabled': l10n.adminConfigReaderGoogleBooksEnabled,
        'reader.metadata-provider.google-books.enabled':
            l10n.adminConfigReaderGoogleBooksEnabled,
        'reader.gbooks.url': l10n.adminConfigReaderGoogleBooksUrl,
        'reader.metadata-provider.google-books.base-url':
            l10n.adminConfigReaderGoogleBooksUrl,
        'reader.gbooks.lang': l10n.adminConfigReaderGoogleBooksLanguage,
        'reader.metadata-provider.google-books.language':
            l10n.adminConfigReaderGoogleBooksLanguage,
        'reader.gbooks.limit': l10n.adminConfigReaderGoogleBooksLimit,
        'reader.metadata-provider.google-books.max-results':
            l10n.adminConfigReaderGoogleBooksLimit,
        'reader.gbooks.timeout': l10n.adminConfigReaderGoogleBooksTimeout,
        'reader.metadata-provider.google-books.timeout-seconds':
            l10n.adminConfigReaderGoogleBooksTimeout,
        'reader.gbooks.key': l10n.adminConfigReaderGoogleBooksApiKey,
        'reader.metadata-provider.google-books.api-key':
            l10n.adminConfigReaderGoogleBooksApiKey,
        'reader.openlib.enabled': l10n.adminConfigReaderOpenLibraryEnabled,
        'reader.metadata-provider.open-library.enabled':
            l10n.adminConfigReaderOpenLibraryEnabled,
        'reader.openlib.url': l10n.adminConfigReaderOpenLibraryUrl,
        'reader.metadata-provider.open-library.base-url':
            l10n.adminConfigReaderOpenLibraryUrl,
        'reader.openlib.lang': l10n.adminConfigReaderOpenLibraryLanguage,
        'reader.metadata-provider.open-library.language':
            l10n.adminConfigReaderOpenLibraryLanguage,
        'reader.import.enabled': l10n.adminConfigReaderAutoImport,
        'reader.auto-import.enabled': l10n.adminConfigReaderAutoImport,
        'reader.local-metadata.extract-intro-chapter':
            l10n.adminConfigReaderLocalIntro,
        'reader.scrape.enabled': l10n.adminConfigReaderScrapeEnabled,
        'reader.scrape.auto-on-import':
            l10n.adminConfigReaderScrapeAutoOnImport,
        'reader.scrape.proxy-url': l10n.adminConfigReaderScrapeProxyUrl,
        'reader.scrape.bangumi.enabled': l10n.adminConfigReaderBangumiEnabled,
        'reader.scrape.bangumi.url': l10n.adminConfigReaderBangumiUrl,
        'reader.scrape.google-books.enabled':
            l10n.adminConfigReaderGoogleBooksEnabled,
        'reader.scrape.google-books.url': l10n.adminConfigReaderGoogleBooksUrl,
        'reader.scrape.google-books.api-key':
            l10n.adminConfigReaderGoogleBooksApiKey,
        'reader.scrape.open-library.enabled':
            l10n.adminConfigReaderOpenLibraryEnabled,
        'reader.scrape.open-library.url': l10n.adminConfigReaderOpenLibraryUrl,
        'reader.scrape.custom.base-url': l10n.adminConfigReaderCustomBaseUrl,
        'reader.scrape.custom.api-key': l10n.adminConfigReaderCustomApiKey,
        'reader.opds.enabled': 'OPDS 外部书库目录服务',
        'reader.opds.page-size': 'OPDS 单页条目上限',
        'reader.tts.provider': '阅读器默认推荐语音渠道',
        'reader.tts.sidecar.enabled': '本地 AI 侧车离线语音开关',
        'reader.tts.sidecar.voice': '本地 AI 侧车默认音色',
        'reader.tts.azure.enabled': '微软 Azure Speech 语音开关',
        'reader.tts.azure.region': '微软 Azure Speech 区域',
        'reader.tts.azure.api-key': '微软 Azure Speech 订阅密钥',
        'reader.tts.azure.voice': '微软 Azure Speech 默认音色',
        'reader.tts.openai.enabled': 'OpenAI 兼容语音渠道开关',
        'reader.tts.openai.base-url': 'OpenAI 兼容 TTS 服务地址',
        'reader.tts.openai.api-key': 'OpenAI 兼容 TTS 鉴权密钥',
        'reader.tts.openai.model': 'OpenAI 兼容 TTS 模型名称',
        'reader.tts.openai.voice': 'OpenAI 兼容 TTS 默认音色',
        'music.musicbrainz.enabled': l10n.adminConfigMusicBrainzEnabled,
        'music.metadata-provider.musicbrainz.enabled':
            l10n.adminConfigMusicBrainzEnabled,
        'music.import.enabled': l10n.adminConfigMusicAutoImport,
        'music.auto-import.enabled': l10n.adminConfigMusicAutoImport,
        'music.musicbrainz.url': l10n.adminConfigMusicBrainzBaseUrl,
        'music.metadata-provider.musicbrainz.base-url':
            l10n.adminConfigMusicBrainzBaseUrl,
        'music.musicbrainz.ua': l10n.adminConfigMusicBrainzUserAgent,
        'music.metadata-provider.musicbrainz.user-agent':
            l10n.adminConfigMusicBrainzUserAgent,
        'music.musicbrainz.cover-url': l10n.adminConfigMusicBrainzCoverUrl,
        'music.metadata-provider.musicbrainz.cover-base-url':
            l10n.adminConfigMusicBrainzCoverUrl,
        'music.online.enabled': l10n.adminConfigMusicOnlineEnabled,
        'music.platform.online.enabled': l10n.adminConfigMusicOnlineEnabled,
        'music.netease.enabled': l10n.adminConfigNeteaseEnabled,
        'music.platform.netease.enabled': l10n.adminConfigNeteaseEnabled,
        'music.netease.url': l10n.adminConfigNeteaseBaseUrl,
        'music.platform.netease.base-url': l10n.adminConfigNeteaseBaseUrl,
        'music.netease.hosts': l10n.adminConfigNeteaseHosts,
        'music.platform.netease.playback-host-suffixes':
            l10n.adminConfigNeteaseHosts,
        'photo.ai.enabled': l10n.adminConfigPhotoAiEnabled,
        'photo.ai.url': l10n.adminConfigPhotoAiEndpoint,
        'photo.ai.endpoint': l10n.adminConfigPhotoAiEndpoint,
        'photo.ai.timeout': l10n.adminConfigPhotoAiTimeout,
        'photo.ai.timeout-seconds': l10n.adminConfigPhotoAiTimeout,
        'photo.geo.rate': l10n.adminConfigPhotoGeoRate,
        'photo.geo.rate-limit-per-second': l10n.adminConfigPhotoGeoRate,
        'storage.quota.default': l10n.adminConfigDefaultQuota,
        'storage.quota.default.gb': l10n.adminConfigDefaultQuota,
        'storage.quota.warning': l10n.adminConfigQuotaWarning,
        'storage.quota.warning.percent': l10n.adminConfigQuotaWarning,
        'share.enabled': l10n.adminConfigSharedSpace,
        'shared_space.enabled': l10n.adminConfigSharedSpace,
        'share.max-bytes': l10n.adminConfigSharedSpaceLimit,
        'shared_space.max_bytes': l10n.adminConfigSharedSpaceLimit,
        'upload.rate.enabled': l10n.adminConfigUploadRateEnabled,
        'upload.bandwidth.enabled': l10n.adminConfigUploadRateEnabled,
        'security.rate-limit': l10n.adminConfigSecurityRateLimit,
        'rate-limit.default-limit': l10n.adminConfigSecurityRateLimit,
        'clamav.enabled': l10n.adminConfigClamavEnabled,
        'security.clamav.enabled': l10n.adminConfigClamavEnabled,
        'clamav.host': l10n.adminConfigClamavHost,
        'security.clamav.host': l10n.adminConfigClamavHost,
        'clamav.port': l10n.adminConfigClamavPort,
        'security.clamav.port': l10n.adminConfigClamavPort,
        'weather.enabled': l10n.adminConfigWeather,
        'weather.qweather.project': l10n.adminConfigQWeatherProjectId,
        'weather.qweather.project-id': l10n.adminConfigQWeatherProjectId,
        'weather.qweather.credential': l10n.adminConfigQWeatherCredentialId,
        'weather.qweather.credential-id': l10n.adminConfigQWeatherCredentialId,
        'weather.qweather.url': l10n.adminConfigQWeatherBaseUrl,
        'weather.qweather.base-url': l10n.adminConfigQWeatherBaseUrl,
        'weather.qweather.key': l10n.adminConfigQWeatherPrivateKey,
        'weather.qweather.private-key': l10n.adminConfigQWeatherPrivateKey,
        'weather.location': l10n.adminConfigWeatherLocation,
        'log-retention.enabled': l10n.adminConfigLogRetentionEnabled,
        'log-retention.retention-days': l10n.adminConfigLogRetentionDays,
        'log-retention.scan-paths': l10n.adminConfigLogRetentionPaths,
        'photo.geo.offline': l10n.adminConfigPhotoGeoOffline,
        'photo.geo.nominatim': l10n.adminConfigPhotoGeoNominatim,
        'photo.geo.max-distance-km': l10n.adminConfigPhotoGeoMaxDistance,
        'photo.geo.import.batch-size': l10n.adminConfigPhotoGeoImportBatchSize,
        'photo.geo.import.auto': l10n.adminConfigPhotoGeoImportAuto,
        'security.quarantine.retention-days':
            l10n.adminConfigQuarantineRetentionDays,
        'clamav.timeout-millis': l10n.adminConfigClamavTimeout,
        'auth.two-factor.required-roles':
            l10n.adminConfigTwoFactorRequiredRoles,
        'backdrop.max-image-bytes': l10n.adminConfigBackdropMaxImageBytes,
        'backdrop.max-video-bytes': l10n.adminConfigBackdropMaxVideoBytes,
        'backdrop.max-assets-per-user': l10n.adminConfigBackdropMaxAssets,
        'backdrop.upload.rate-per-hour': l10n.adminConfigBackdropUploadRate,
        'app.version.latest': l10n.adminConfigAppVersionLatest,
        'app.version.release-notes-url': l10n.adminConfigAppVersionReleaseNotes,
        'app.version.download-url': l10n.adminConfigAppVersionDownloadUrl,
      }[entry.key];
  if (keyTitle != null) {
    return keyTitle;
  }
  return switch (entry.displayCode) {
    'config.media.autoImport' => l10n.adminConfigMediaAutoImport,
    'config.logRetention.enabled' => l10n.adminConfigLogRetentionEnabled,
    'config.logRetention.retentionDays' => l10n.adminConfigLogRetentionDays,
    'config.logRetention.scanPaths' => l10n.adminConfigLogRetentionPaths,
    'config.storage.defaultQuota' => l10n.adminConfigDefaultQuota,
    'config.storage.warningPercent' => l10n.adminConfigQuotaWarning,
    'config.storage.sharedSpace' => l10n.adminConfigSharedSpace,
    'config.storage.sharedSpaceLimit' => l10n.adminConfigSharedSpaceLimit,
    'config.storage.localMedia' => l10n.adminConfigLocalMedia,
    'config.weather.enabled' => l10n.adminConfigWeather,
    'config.integration.musicbrainz.enabled' =>
      l10n.adminConfigMusicBrainzEnabled,
    'config.integration.tmdb.enabled' => l10n.adminConfigTmdbEnabled,
    'config.integration.tmdb.apiKey' => l10n.adminConfigTmdbApiKey,
    'config.integration.tmdb.accessToken' => l10n.adminConfigTmdbAccessToken,
    'config.integration.tmdb.language' => l10n.adminConfigTmdbLanguage,
    'config.integration.tmdb.includeAdult' => l10n.adminConfigTmdbAdult,
    'config.integration.photoAi.enabled' => l10n.adminConfigPhotoAiEnabled,
    'config.integration.netease.enabled' => l10n.adminConfigNeteaseEnabled,
    'config.integration.qweather.projectId' =>
      l10n.adminConfigQWeatherProjectId,
    'config.integration.qweather.credentialId' =>
      l10n.adminConfigQWeatherCredentialId,
    'config.integration.qweather.privateKey' =>
      l10n.adminConfigQWeatherPrivateKey,
    'config.reader.localMetadataIntroChapter' =>
      l10n.adminConfigReaderLocalIntro,
    'config.integration.reader.enabled' => l10n.adminConfigReaderScrapeEnabled,
    'config.integration.reader.autoOnImport' =>
      l10n.adminConfigReaderScrapeAutoOnImport,
    'config.integration.reader.proxyUrl' =>
      l10n.adminConfigReaderScrapeProxyUrl,
    'config.integration.reader.bangumiEnabled' =>
      l10n.adminConfigReaderBangumiEnabled,
    'config.integration.reader.bangumiUrl' => l10n.adminConfigReaderBangumiUrl,
    'config.integration.reader.googleBooksEnabled' =>
      l10n.adminConfigReaderGoogleBooksEnabled,
    'config.integration.reader.googleBooksUrl' =>
      l10n.adminConfigReaderGoogleBooksUrl,
    'config.integration.reader.googleBooksApiKey' =>
      l10n.adminConfigReaderGoogleBooksApiKey,
    'config.integration.reader.openLibraryEnabled' =>
      l10n.adminConfigReaderOpenLibraryEnabled,
    'config.integration.reader.openLibraryUrl' =>
      l10n.adminConfigReaderOpenLibraryUrl,
    'config.integration.reader.customBaseUrl' =>
      l10n.adminConfigReaderCustomBaseUrl,
    'config.integration.reader.customApiKey' =>
      l10n.adminConfigReaderCustomApiKey,
    _ => l10n.adminConfigUnknownItem,
  };
}

String _configDescription(AppLocalizations l10n, AdminConfigEntry entry) {
  final keyDescription =
      <String, String>{
        'storage.quota.default': l10n.adminConfigQuotaUnlimitedDescription,
        'storage.quota.default.gb': l10n.adminConfigQuotaUnlimitedDescription,
        'share.max-bytes': l10n.adminConfigQuotaUnlimitedDescription,
        'shared_space.max_bytes': l10n.adminConfigQuotaUnlimitedDescription,
        'media.tmdb.url': l10n.adminConfigEndpointDescription,
        'media.metadata-provider.tmdb.base-url':
            l10n.adminConfigEndpointDescription,
        'music.musicbrainz.url': l10n.adminConfigEndpointDescription,
        'music.metadata-provider.musicbrainz.base-url':
            l10n.adminConfigEndpointDescription,
        'weather.qweather.url': l10n.adminConfigEndpointDescription,
        'weather.qweather.base-url': l10n.adminConfigEndpointDescription,
        'music.netease.url': l10n.adminConfigEndpointDescription,
        'music.platform.netease.base-url': l10n.adminConfigEndpointDescription,
        'photo.ai.url': l10n.adminConfigEndpointDescription,
        'photo.ai.endpoint': l10n.adminConfigEndpointDescription,
        'reader.gbooks.url': l10n.adminConfigEndpointDescription,
        'reader.metadata-provider.google-books.base-url':
            l10n.adminConfigEndpointDescription,
        'reader.openlib.url': l10n.adminConfigEndpointDescription,
        'reader.metadata-provider.open-library.base-url':
            l10n.adminConfigEndpointDescription,
        'weather.location': l10n.adminConfigWeatherLocationDescription,
        'media.tmdb.lang': l10n.adminConfigTmdbLanguageDescription,
        'media.metadata-provider.tmdb.language':
            l10n.adminConfigTmdbLanguageDescription,
        'media.tmdb.adult': l10n.adminConfigTmdbAdultDescription,
        'media.metadata-provider.tmdb.include-adult':
            l10n.adminConfigTmdbAdultDescription,
        'media.tmdb.key': l10n.adminConfigCredentialDescription,
        'media.tmdb.token': l10n.adminConfigCredentialDescription,
        'media.metadata-provider.tmdb.api-key':
            l10n.adminConfigCredentialDescription,
        'media.metadata-provider.tmdb.access-token':
            l10n.adminConfigCredentialDescription,
        'reader.gbooks.key': l10n.adminConfigCredentialDescription,
        'reader.metadata-provider.google-books.api-key':
            l10n.adminConfigCredentialDescription,
        'weather.qweather.key': l10n.adminConfigCredentialDescription,
        'weather.qweather.private-key': l10n.adminConfigCredentialDescription,
        'weather.qweather.project':
            l10n.adminConfigProviderIdentifierDescription,
        'weather.qweather.project-id':
            l10n.adminConfigProviderIdentifierDescription,
        'weather.qweather.credential':
            l10n.adminConfigProviderIdentifierDescription,
        'weather.qweather.credential-id':
            l10n.adminConfigProviderIdentifierDescription,
        'media.tmdb.timeout': l10n.adminConfigInternalNumericDescription,
        'media.metadata-provider.tmdb.timeout-seconds':
            l10n.adminConfigInternalNumericDescription,
        'media.tmdb.limit': l10n.adminConfigInternalNumericDescription,
        'media.metadata-provider.tmdb.max-results':
            l10n.adminConfigInternalNumericDescription,
        'reader.gbooks.timeout': l10n.adminConfigInternalNumericDescription,
        'reader.metadata-provider.google-books.timeout-seconds':
            l10n.adminConfigInternalNumericDescription,
        'reader.gbooks.limit': l10n.adminConfigInternalNumericDescription,
        'reader.metadata-provider.google-books.max-results':
            l10n.adminConfigInternalNumericDescription,
        'photo.ai.timeout': l10n.adminConfigInternalNumericDescription,
        'photo.ai.timeout-seconds': l10n.adminConfigInternalNumericDescription,
        'media.tmdb.strategy': l10n.adminConfigTmdbStrategyDescription,
        'media.metadata-provider.tmdb.search-queries-strategy':
            l10n.adminConfigTmdbStrategyDescription,
        'media.import.enabled': l10n.adminConfigMediaAutoImportDescription,
        'media.auto-import.enabled': l10n.adminConfigMediaAutoImportDescription,
        'media.transcode.enabled': l10n.adminConfigMediaTranscodeDescription,
        'transcode.enabled': l10n.adminConfigMediaTranscodeDescription,
        'reader.import.enabled': l10n.adminConfigReaderAutoImportDescription,
        'reader.auto-import.enabled':
            l10n.adminConfigReaderAutoImportDescription,
        'reader.local-metadata.extract-intro-chapter':
            l10n.adminConfigReaderLocalIntroDescription,
        'reader.scrape.enabled': l10n.adminConfigReaderScrapeEnabledDescription,
        'reader.scrape.auto-on-import':
            l10n.adminConfigReaderScrapeAutoOnImportDescription,
        'reader.scrape.proxy-url':
            l10n.adminConfigReaderScrapeProxyUrlDescription,
        'reader.scrape.bangumi.enabled':
            l10n.adminConfigReaderBangumiEnabledDescription,
        'reader.scrape.bangumi.url': l10n.adminConfigEndpointDescription,
        'reader.scrape.google-books.url': l10n.adminConfigEndpointDescription,
        'reader.scrape.google-books.api-key':
            l10n.adminConfigCredentialDescription,
        'reader.scrape.open-library.url': l10n.adminConfigEndpointDescription,
        'reader.scrape.custom.base-url':
            l10n.adminConfigReaderCustomBaseUrlDescription,
        'reader.scrape.custom.api-key': l10n.adminConfigCredentialDescription,
        'reader.opds.enabled':
            '启用后对外提供 OPDS 1.2/2.0 目录（设备访问令牌请在「阅读 → 阅读管理」中签发）',
        'reader.opds.page-size': 'OPDS 目录分页单页最大返回书籍条数（10–200）',
        'reader.tts.provider':
            '选择服务端语音引擎：system=设备系统语音、sidecar=本地 AI 侧车离线 Kokoro、azure=微软 Azure Speech、openai=自定义 OpenAI 兼容',
        'reader.tts.sidecar.voice':
            '本地 AI 侧车 Kokoro-int8 默认音色（如 zf_xiaoxiao、zm_yunxi、zm_yunjian）',
        'reader.tts.azure.region':
            '微软 Azure Speech 区域编码（如 eastasia、southeastasia）',
        'reader.tts.azure.api-key': l10n.adminConfigCredentialDescription,
        'reader.tts.azure.voice':
            '微软 Azure Speech 默认神经音色（如 zh-CN-XiaoxiaoNeural、zh-CN-YunxiNeural）',
        'reader.tts.openai.enabled': '旧版 OpenAI 兼容开关（现由「阅读器神经语音提供方」统一接管）',
        'reader.tts.openai.base-url': l10n.adminConfigEndpointDescription,
        'reader.tts.openai.api-key': l10n.adminConfigCredentialDescription,
        'reader.tts.openai.model':
            '语音合成模型标识（如 tts-1、FunAudioLLM/CosyVoice2-0.5B）',
        'reader.tts.openai.voice':
            '默认发音人音色（如 alloy、FunAudioLLM/CosyVoice2-0.5B:alex）',
        'music.import.enabled': l10n.adminConfigMusicAutoImportDescription,
        'music.auto-import.enabled': l10n.adminConfigMusicAutoImportDescription,
        'photo.geo.rate': l10n.adminConfigPhotoGeoRateDescription,
        'photo.geo.rate-limit-per-second':
            l10n.adminConfigPhotoGeoRateDescription,
        'upload.rate.enabled': l10n.adminConfigUploadRateDescription,
        'upload.bandwidth.enabled': l10n.adminConfigUploadRateDescription,
        'security.rate-limit': l10n.adminConfigSecurityRateLimitDescription,
        'rate-limit.default-limit':
            l10n.adminConfigSecurityRateLimitDescription,
        'music.musicbrainz.ua': l10n.adminConfigMusicBrainzUserAgentDescription,
        'music.metadata-provider.musicbrainz.user-agent':
            l10n.adminConfigMusicBrainzUserAgentDescription,
        'music.musicbrainz.cover-url': l10n.adminConfigEndpointDescription,
        'music.metadata-provider.musicbrainz.cover-base-url':
            l10n.adminConfigEndpointDescription,
        'music.netease.hosts': l10n.adminConfigHostSuffixesDescription,
        'music.platform.netease.playback-host-suffixes':
            l10n.adminConfigHostSuffixesDescription,
        'log-retention.enabled': l10n.adminConfigLogRetentionEnabledDescription,
        'log-retention.retention-days':
            l10n.adminConfigLogRetentionDaysDescription,
        'log-retention.scan-paths':
            l10n.adminConfigLogRetentionPathsDescription,
        'photo.geo.offline': l10n.adminConfigPhotoGeoOfflineDescription,
        'photo.geo.nominatim': l10n.adminConfigPhotoGeoNominatimDescription,
        'photo.geo.max-distance-km':
            l10n.adminConfigPhotoGeoMaxDistanceDescription,
        'photo.geo.import.batch-size':
            l10n.adminConfigPhotoGeoImportBatchSizeDescription,
        'photo.geo.import.auto': l10n.adminConfigPhotoGeoImportAutoDescription,
        'security.quarantine.retention-days':
            l10n.adminConfigQuarantineRetentionDaysDescription,
        'clamav.timeout-millis': l10n.adminConfigClamavTimeoutDescription,
        'auth.two-factor.required-roles':
            l10n.adminConfigTwoFactorRequiredRolesDescription,
        'backdrop.max-image-bytes':
            l10n.adminConfigBackdropMaxImageBytesDescription,
        'backdrop.max-video-bytes':
            l10n.adminConfigBackdropMaxVideoBytesDescription,
        'backdrop.max-assets-per-user':
            l10n.adminConfigBackdropMaxAssetsDescription,
        'backdrop.upload.rate-per-hour':
            l10n.adminConfigBackdropUploadRateDescription,
        'app.version.latest': l10n.adminConfigAppVersionLatestDescription,
        'app.version.release-notes-url':
            l10n.adminConfigAppVersionReleaseNotesDescription,
        'app.version.download-url':
            l10n.adminConfigAppVersionDownloadUrlDescription,
      }[entry.key];
  if (keyDescription != null) {
    return keyDescription;
  }
  return switch (entry.displayCode) {
    'config.media.autoImport' => l10n.adminConfigMediaAutoImportDescription,
    'config.storage.defaultQuota' => l10n.adminConfigDefaultQuotaDescription,
    'config.storage.warningPercent' => l10n.adminConfigQuotaWarningDescription,
    'config.storage.sharedSpace' => l10n.adminConfigSharedSpaceDescription,
    'config.storage.sharedSpaceLimit' =>
      l10n.adminConfigSharedSpaceLimitDescription,
    'config.storage.localMedia' => l10n.adminConfigLocalMediaDescription,
    'config.weather.enabled' => l10n.adminConfigWeatherDescription,
    'config.integration.tmdb.language' =>
      l10n.adminConfigTmdbLanguageDescription,
    'config.integration.tmdb.includeAdult' =>
      l10n.adminConfigTmdbAdultDescription,
    'config.integration.qweather.projectId' ||
    'config.integration.qweather.credentialId' =>
      l10n.adminConfigProviderIdentifierDescription,
    'config.integration.tmdb.apiKey' ||
    'config.integration.tmdb.accessToken' ||
    'config.integration.qweather.privateKey' =>
      l10n.adminConfigCredentialDescription,
    // 集成开关文案仅对布尔项成立；其余未映射项回退后端目录描述，
    // 避免字符串/数字配置被误标为“控制是否允许使用此集成服务”。
    _ =>
      entry.valueType == 'BOOLEAN' || entry.description.isEmpty
          ? l10n.adminConfigProviderToggleDescription
          : entry.description,
  };
}

String _configValueSummary(AppLocalizations l10n, AdminConfigEntry entry) {
  if (_isSensitiveConfigEntry(entry)) {
    return entry.sensitiveConfigured
        ? l10n.adminConfigSecretConfigured
        : l10n.adminConfigNeedsSetup;
  }
  if (entry.valueType == 'BOOLEAN') {
    return entry.value == 'true' ? l10n.adminEnabled : l10n.adminDisabled;
  }
  if (_isQuotaConfigEntry(entry) && _isUnlimitedQuota(entry)) {
    return l10n.adminConfigUnlimited;
  }
  if (entry.value.isEmpty) {
    return l10n.adminConfigNeedsSetup;
  }
  return l10n.adminConfigCurrentValue(
    _formatConfigValue(entry.key, entry.value),
  );
}

bool _isQuotaConfigEntry(AdminConfigEntry entry) {
  return entry.key == 'storage.quota.default' ||
      entry.key == 'storage.quota.default.gb' ||
      entry.key == 'share.max-bytes' ||
      entry.key == 'shared_space.max_bytes';
}

bool _isUnlimitedQuota(AdminConfigEntry entry) {
  final value = double.tryParse(entry.value);
  return value != null && value <= 0;
}

bool _isSensitiveConfigEntry(AdminConfigEntry entry) {
  if (entry.sensitive) {
    return true;
  }
  const sensitiveDisplayCodes = {
    'config.integration.tmdb.apiKey',
    'config.integration.tmdb.accessToken',
    'config.integration.qweather.privateKey',
    'config.integration.mail.password',
    'config.integration.reader.googleBooksApiKey',
    'config.integration.reader.customApiKey',
    'config.integration.reader.ttsAzureApiKey',
    'config.integration.reader.ttsOpenAiApiKey',
  };
  const sensitiveKeys = {
    'media.tmdb.key',
    'media.tmdb.token',
    'reader.gbooks.key',
    'reader.scrape.google-books.api-key',
    'reader.scrape.custom.api-key',
    'reader.tts.azure.api-key',
    'reader.tts.openai.api-key',
    'weather.qweather.key',
    'media.metadata-provider.tmdb.api-key',
    'media.metadata-provider.tmdb.access-token',
    'reader.metadata-provider.google-books.api-key',
    'weather.qweather.private-key',
    'notification.email.password',
  };
  return sensitiveDisplayCodes.contains(entry.displayCode) ||
      sensitiveKeys.contains(entry.key);
}

/// 供移动/平板端轻量管理台复用的公开配置中心标签与摘要映射，确保三端配置展示口径一致。
bool adminConfigIsRemovedKey(String key) => _isRemovedConfigKey(key);

String adminConfigGroupLabel(AppLocalizations l10n, AdminConfigEntry entry) =>
    _configGroup(l10n, entry);

String adminConfigTitle(AppLocalizations l10n, AdminConfigEntry entry) =>
    _configTitle(l10n, entry);

String adminConfigDescription(AppLocalizations l10n, AdminConfigEntry entry) =>
    _configDescription(l10n, entry);

String adminConfigValueSummary(AppLocalizations l10n, AdminConfigEntry entry) =>
    _configValueSummary(l10n, entry);

bool adminConfigIsSensitive(AdminConfigEntry entry) =>
    _isSensitiveConfigEntry(entry);

bool adminConfigIsParentDisabled(
  AdminConfigEntry entry,
  List<AdminConfigEntry> all,
  String Function(AdminConfigEntry) valueOf,
) => _isConfigParentDisabled(entry, all, valueOf);

String adminConfigFormatValue(String key, String value) =>
    _formatConfigValue(key, value);
