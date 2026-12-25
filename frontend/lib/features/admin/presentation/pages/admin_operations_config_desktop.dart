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
      return value.isEmpty ? entry.sensitiveConfigured : true;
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
    final tone = DesktopCanvasTextTone.of(context);
    final groupHeaderInk = tone.text3;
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
                        // 按分组共用单张 DesktopCard（内部分隔线平铺配置行），
                        // 避免 40-60 条配置各挂独立 BackdropFilter 造成滚动严重卡顿。
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
                              child: Row(
                                children: [
                                  Icon(
                                    _configGroupIcon(
                                      entry.value.first.category,
                                    ),
                                    size: 14,
                                    color: groupHeaderInk,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    entry.key.toUpperCase(),
                                    style: DesktopType.eyebrow(
                                      groupHeaderInk,
                                    ).copyWith(shadows: tone.textShadows),
                                  ),
                                ],
                              ),
                            ),
                            DesktopCard(
                              padding: EdgeInsets.zero,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (var i = 0; i < matched.length; i++) ...[
                                    if (i > 0)
                                      Divider(height: 1, color: skin.line),
                                    _row(context, l10n, skin, matched[i], all),
                                  ],
                                ],
                              ),
                            ),
                          ],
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
            variant: DesktopButtonVariant.ghost,
            onPressed: all.isEmpty ? null : () => _export(all),
          ),
          DesktopButton(
            label: l10n.desktopConfigRestoreDefaults,
            icon: DesktopIcons.restore,
            variant: DesktopButtonVariant.ghost,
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
    Widget buildRailColumn() => Column(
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
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Divider(height: 1, color: skin.line),
        ),
        _railButton(
          l10n.desktopConfigHistory,
          '_HISTORY',
          _history.length,
          icon: DesktopIcons.history,
        ),
      ],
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
        final floatingBottom =
            hosted ? DesktopMetrics.playerBarClearance : 20.0;
        final listBottomClearance =
            (_dirtyCount > 0 ? 88.0 : 0.0) +
            (hosted ? DesktopMetrics.playerBarClearance : 32.0);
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
                    SizedBox(width: 210, child: buildRailColumn()),
                    const SizedBox(width: 22),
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
                                width: 210,
                                child: SingleChildScrollView(
                                  padding: EdgeInsets.only(
                                    bottom: listBottomClearance,
                                  ),
                                  child: buildRailColumn(),
                                ),
                              ),
                              const SizedBox(width: 22),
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
        if (entry.editable) {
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
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    return DesktopSurfaceContext(
      onCardSurface: true,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
        decoration: skin.cardDecorationFor(
          solid: solidSurface,
          backdropActive: backdropActive,
          borderRadius: BorderRadius.circular(DesktopMetrics.radius),
        ),
        child: Column(
          children: [
            Icon(DesktopIcons.search, size: 22, color: skin.text3),
            const SizedBox(height: 10),
            Text(
              l10n.desktopConfigNoMatch,
              style: DesktopType.dense(skin.text2),
            ),
            const SizedBox(height: 8),
            DesktopButton(
              label: l10n.adminClearFilters,
              variant: DesktopButtonVariant.ghost,
              onPressed:
                  () => setState(() {
                    _search.clear();
                    _filter = _ConfigFilter.all;
                    _group = 'ALL';
                  }),
            ),
          ],
        ),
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
    final solid = LowPerfScope.isSolidSurface(context);
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    final solidOverBd = solid && backdropActive;
    final tone = DesktopCanvasTextTone.of(context);
    final useWallpaperTone = backdropActive && !solidOverBd;
    final activeBg =
        solidOverBd
            ? skin.panelSolid
            : useWallpaperTone && tone.onDarkBackdrop
            ? DesktopPalette.wallpaperControlGlassTop
            : useWallpaperTone
            ? DesktopPalette.brightWallpaperControlGlass
            : skin.raise2;
    final hoverBg =
        solidOverBd
            ? skin.panelSolid.withValues(alpha: 0.92)
            : useWallpaperTone
            ? tone.hoverFill
            : skin.raise;
    final idleBg =
        solidOverBd
            ? skin.panelSolid.withValues(alpha: 0.78)
            : skin.raise.withValues(alpha: 0);
    final iconColor =
        active
            ? (useWallpaperTone ? tone.accent : skin.accent)
            : (useWallpaperTone ? tone.text3 : skin.text3);
    final countColor = useWallpaperTone ? tone.text3 : skin.text3;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: DesktopHover(
        builder: (context, hovered) {
          final labelColor =
              useWallpaperTone
                  ? (active || hovered ? tone.text : tone.text2)
                  : (active || hovered ? skin.text : skin.text2);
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
                        ? hoverBg
                        : idleBg,
                border:
                    solidOverBd
                        ? Border.all(color: active ? skin.line2 : skin.line)
                        : active && useWallpaperTone
                        ? Border.all(
                          color:
                              tone.onDarkBackdrop
                                  ? DesktopPalette.wallpaperControlBorder
                                  : tone.hairline,
                        )
                        : null,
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
                        shadows: useWallpaperTone ? tone.textShadows : null,
                      ),
                    ),
                  ),
                  Text(
                    '$count',
                    style: DesktopType.nano(countColor).copyWith(
                      shadows: useWallpaperTone ? tone.textShadows : null,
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
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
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
                const SizedBox(height: 2),
                Text(
                  _configDescription(l10n, entry),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: DesktopType.caption(skin.text3),
                ),
                const SizedBox(height: 2),
                Text(entry.key, style: DesktopType.micro(skin.text3)),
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
          const SizedBox(width: 18),
          SizedBox(
            width: 260,
            child: _buildConfigValueEditor(
              l10n: l10n,
              skin: skin,
              entry: entry,
              value: value,
              onChanged: (next) => setState(() => _draft[entry.key] = next),
            ),
          ),
          const SizedBox(width: 4),
          DesktopIconButton(
            icon: canResetToDefault ? DesktopIcons.restore : DesktopIcons.undo,
            size: 30,
            iconSize: 15,
            tooltip:
                canResetToDefault
                    ? l10n.desktopConfigRestoreDefaults
                    : l10n.desktopConfigResetRow,
            onPressed:
                dirty
                    ? () => setState(() => _draft.remove(entry.key))
                    : canResetToDefault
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
    final rows = <_ConfigChange>[];
    var saved = 0;
    try {
      for (final entry in changes) {
        final next = _draft[entry.key]!;
        await actions.updateConfig(entry.key, next);
        rows.add(
          _ConfigChange(
            id: _nextChangeId++,
            key: entry.key,
            label: _configTitle(l10n, entry),
            from: entry.value,
            to: next,
            at: DateTime.now(),
            sensitive: _isSensitiveConfigEntry(entry),
            rollbackAvailable:
                !_isSensitiveConfigEntry(entry) || !entry.sensitiveConfigured,
          ),
        );
        saved++;
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _draft.clear();
        _history.insertAll(0, rows.reversed);
        _historyPage = 0;
      });
      ref.invalidate(adminConfigsProvider);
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
