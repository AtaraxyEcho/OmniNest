part of 'admin_mobile_lite_page.dart';

enum _AdminConfigQuickFilter { all, modified, restart }

class _AdminLiteConfigTab extends ConsumerStatefulWidget {
  const _AdminLiteConfigTab({required this.horizontalPad});

  final double horizontalPad;

  @override
  ConsumerState<_AdminLiteConfigTab> createState() =>
      _AdminLiteConfigTabState();
}

class _AdminLiteConfigTabState extends ConsumerState<_AdminLiteConfigTab> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  String? _selectedGroup;
  _AdminConfigQuickFilter _quickFilter = _AdminConfigQuickFilter.all;
  bool _hideSensitive = true;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tb = TabletV2Tokens.of(context);
    final env = context.env;
    final configsAsync = ref.watch(adminConfigsProvider);
    final bottomPad = 28 + MediaQuery.paddingOf(context).bottom;

    return configsAsync.when(
      loading:
          () => ListView(
            padding: EdgeInsets.fromLTRB(
              widget.horizontalPad,
              4,
              widget.horizontalPad,
              24,
            ),
            children: const [
              MobileSkeletonBlock(height: 56),
              SizedBox(height: 10),
              MobileSkeletonBlock(height: 160),
            ],
          ),
      error:
          (error, _) => MobileErrorState(
            title: l10n.errorOperationFailed,
            body: describeUserFacingError(error, l10n: l10n).message,
            retryLabel: l10n.coreRetry,
            onRetry: () => ref.invalidate(adminConfigsProvider),
          ),
      data: (view) {
        final activeItems = view.items
            .where((item) => !adminConfigIsRemovedKey(item.key))
            .toList(growable: false);

        final q = _query.trim().toLowerCase();
        final base = activeItems
            .where((item) {
              if (_hideSensitive && adminConfigIsSensitive(item)) return false;
              final matchesQuick = switch (_quickFilter) {
                _AdminConfigQuickFilter.all => true,
                _AdminConfigQuickFilter.modified => item.modifiedFromDefault,
                _AdminConfigQuickFilter.restart =>
                  item.refreshScope == 'RESTART_REQUIRED',
              };
              if (!matchesQuick) return false;
              if (q.isEmpty) return true;
              final title = adminConfigTitle(l10n, item).toLowerCase();
              final desc = adminConfigDescription(l10n, item).toLowerCase();
              return title.contains(q) ||
                  desc.contains(q) ||
                  item.key.toLowerCase().contains(q);
            })
            .toList(growable: false);

        // 按桌面端一致的 adminConfigGroupOrder 顺序构建分组与条目计数。
        final groupMap = <String, List<AdminConfigEntry>>{};
        for (final item in base) {
          final label = adminConfigGroupLabel(l10n, item);
          groupMap.putIfAbsent(label, () => <AdminConfigEntry>[]).add(item);
        }
        final groupNames = groupMap.keys.toList(growable: false);
        final effectiveGroup =
            _selectedGroup != null && groupMap.containsKey(_selectedGroup)
                ? _selectedGroup
                : null;
        final visible =
            effectiveGroup == null
                ? base
                : (groupMap[effectiveGroup] ?? const <AdminConfigEntry>[]);

        final modifiedCount =
            activeItems.where((i) => i.modifiedFromDefault).length;
        final restartCount =
            activeItems
                .where((i) => i.refreshScope == 'RESTART_REQUIRED')
                .length;

        Future<void> refreshConfigs() async {
          ref.invalidate(adminConfigsProvider);
          ref.invalidate(readerTtsConfigStatusProvider);
          await ref.read(adminConfigsProvider.future);
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            final twoPane = constraints.maxWidth >= 820;
            final isZh = Localizations.localeOf(context).languageCode == 'zh';

            final utilityBar = _buildUtilityBar(
              context,
              l10n: l10n,
              tb: tb,
              twoPane: twoPane,
              isZh: isZh,
              totalCount: activeItems.length,
              modifiedCount: modifiedCount,
              restartCount: restartCount,
            );

            final showReaderTtsCard =
                visible.any((item) => item.category == 'reader') &&
                (effectiveGroup != null ||
                    q.contains('tts') ||
                    q.contains('语音'));
            final readerTtsCard =
                showReaderTtsCard
                    ? _AdminPanelCard(
                      showDividers: false,
                      padding: const EdgeInsets.all(16),
                      children: const [AdminReaderTtsSection()],
                    )
                    : null;

            final itemsPanel =
                visible.isEmpty
                    ? _AdminPanelCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 34,
                      ),
                      showDividers: false,
                      children: [
                        MobileStateView(
                          icon: OmniIcons.settings,
                          title: l10n.adminNoMatch,
                        ),
                      ],
                    )
                    : _AdminPanelCard(
                      title: effectiveGroup ?? l10n.adminConfigItems,
                      subtitle: l10n.adminConfigGroupItemCount(visible.length),
                      children: [
                        for (final item in visible)
                          _buildConfigRow(
                            context,
                            item: item,
                            l10n: l10n,
                            tb: tb,
                            env: env,
                            isZh: isZh,
                          ),
                      ],
                    );

            // 平板双栏布局：顶部筛选条与左侧分类侧栏固定不动，仅右侧配置内容独立滚动。
            if (twoPane) {
              return Padding(
                padding: EdgeInsets.fromLTRB(
                  widget.horizontalPad,
                  4,
                  widget.horizontalPad,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    utilityBar,
                    const SizedBox(height: 14),
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 224,
                            child: SingleChildScrollView(
                              padding: EdgeInsets.only(bottom: bottomPad),
                              child: _buildCategoryRail(
                                context,
                                l10n: l10n,
                                tb: tb,
                                groupMap: groupMap,
                                groupNames: groupNames,
                                selectedGroup: effectiveGroup,
                                totalVisible: base.length,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: RefreshIndicator(
                              onRefresh: refreshConfigs,
                              child: ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: EdgeInsets.only(bottom: bottomPad),
                                children: [
                                  if (readerTtsCard != null) ...[
                                    readerTtsCard,
                                    const SizedBox(height: 12),
                                  ],
                                  itemsPanel,
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }

            return RefreshIndicator(
              onRefresh: refreshConfigs,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  widget.horizontalPad,
                  4,
                  widget.horizontalPad,
                  bottomPad,
                ),
                children: [
                  utilityBar,
                  const SizedBox(height: 10),
                  _AdminConfigCategoryBar(
                    categories: [l10n.readerSegmentAll, ...groupNames],
                    selectedIndex:
                        effectiveGroup == null
                            ? 0
                            : (groupNames.indexOf(effectiveGroup) + 1),
                    onSelected: (index) {
                      OmniHaptic.tap();
                      setState(
                        () =>
                            _selectedGroup =
                                index == 0 ? null : groupNames[index - 1],
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  if (readerTtsCard != null) ...[
                    readerTtsCard,
                    const SizedBox(height: 12),
                  ],
                  itemsPanel,
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildUtilityBar(
    BuildContext context, {
    required AppLocalizations l10n,
    required TabletV2Tokens tb,
    required bool twoPane,
    required bool isZh,
    required int totalCount,
    required int modifiedCount,
    required int restartCount,
  }) {
    final searchField = _AdminSearchField(
      controller: _searchController,
      hintText: l10n.adminSearchHint,
      onChanged: (value) => setState(() => _query = value),
    );
    final filterPills = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          _AdminSlidingPillBar(
            height: 40,
            selectedIndex: _AdminConfigQuickFilter.values.indexOf(_quickFilter),
            onSelected:
                (index) => setState(
                  () => _quickFilter = _AdminConfigQuickFilter.values[index],
                ),
            items: [
              _AdminSlidingPillItem(
                label: l10n.desktopFilterAll,
                count: totalCount,
              ),
              _AdminSlidingPillItem(
                label: isZh ? '已修改' : 'Modified',
                count: modifiedCount,
              ),
              _AdminSlidingPillItem(
                label: l10n.adminRestartRequired,
                count: restartCount,
              ),
            ],
          ),
          const SizedBox(width: 10),
          _AdminFilterPill(
            label: l10n.adminHideSensitive,
            icon: OmniIcons.shield,
            selected: _hideSensitive,
            onTap: () {
              OmniHaptic.tap();
              setState(() => _hideSensitive = !_hideSensitive);
            },
          ),
        ],
      ),
    );
    if (twoPane) {
      return Row(
        children: [
          Expanded(child: filterPills),
          const SizedBox(width: 14),
          SizedBox(width: 260, child: searchField),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [searchField, const SizedBox(height: 10), filterPills],
    );
  }

  Widget _buildCategoryRail(
    BuildContext context, {
    required AppLocalizations l10n,
    required TabletV2Tokens tb,
    required Map<String, List<AdminConfigEntry>> groupMap,
    required List<String> groupNames,
    required String? selectedGroup,
    required int totalVisible,
  }) {
    final entries = <({String? key, String label, int count})>[
      (key: null, label: l10n.readerSegmentAll, count: totalVisible),
      for (final name in groupNames)
        (key: name, label: name, count: groupMap[name]?.length ?? 0),
    ];
    final selectedIdx =
        selectedGroup == null
            ? 0
            : math.max(0, groupNames.indexOf(selectedGroup) + 1);
    const itemHeight = 42.0;
    const itemGap = 4.0;
    final duration = MotionToken.reduced(context, MotionToken.pageSwitch);

    return _AdminPanelCard(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      showDividers: false,
      children: [
        Stack(
          children: [
            AnimatedPositioned(
              duration: duration,
              curve: MobileLayoutTokens.motionCurve,
              left: 0,
              right: 0,
              top: selectedIdx * (itemHeight + itemGap),
              height: itemHeight,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: tb.selFill,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: 3,
                      height: 18,
                      margin: const EdgeInsets.only(left: 10),
                      decoration: BoxDecoration(
                        color: tb.progAccent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < entries.length; i++) ...[
                  if (i > 0) const SizedBox(height: itemGap),
                  Builder(
                    builder: (context) {
                      final entry = entries[i];
                      final active = i == selectedIdx;
                      return SizedBox(
                        height: itemHeight,
                        child: Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(13),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(13),
                            hoverColor: tb.selFill.withValues(alpha: 0.45),
                            splashColor: tb.selFill.withValues(alpha: 0.65),
                            onTap: () {
                              if (active) return;
                              OmniHaptic.tap();
                              setState(() => _selectedGroup = entry.key);
                            },
                            child: Padding(
                              padding: const EdgeInsets.only(
                                left: 22,
                                right: 12,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: AnimatedDefaultTextStyle(
                                      duration: duration,
                                      curve: MobileLayoutTokens.motionCurve,
                                      style: TextStyle(
                                        color:
                                            active ? tb.panelInk : tb.panelInk2,
                                        fontSize: AppTypography.bodySmall,
                                        fontWeight:
                                            active
                                                ? FontWeight.w600
                                                : FontWeight.w500,
                                      ),
                                      child: Text(
                                        entry.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  AnimatedDefaultTextStyle(
                                    duration: duration,
                                    curve: MobileLayoutTokens.motionCurve,
                                    style: TextStyle(
                                      color:
                                          active ? tb.accText : tb.panelMuted,
                                      fontSize: AppTypography.labelNano,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                    child: Text('${entry.count}'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildConfigRow(
    BuildContext context, {
    required AdminConfigEntry item,
    required AppLocalizations l10n,
    required TabletV2Tokens tb,
    required MobileEnvPalette env,
    required bool isZh,
  }) {
    final sensitive = adminConfigIsSensitive(item);
    final isBool =
        item.valueType.toUpperCase() == 'BOOLEAN' &&
        item.editable &&
        !sensitive;
    final canEditText = item.editable && !isBool && !sensitive;
    final boolVal = item.value.toLowerCase() == 'true';
    final title = adminConfigTitle(l10n, item);
    final description = adminConfigDescription(l10n, item);
    final needsRestart = item.refreshScope == 'RESTART_REQUIRED';
    final valueDisplay =
        sensitive
            ? (item.sensitiveConfigured ? '••••••' : l10n.adminConfigNeedsSetup)
            : (item.value.isEmpty
                ? l10n.adminConfigNeedsSetup
                : adminConfigFormatValue(item.key, item.value));

    final rowContent = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 7,
                  runSpacing: 5,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: tb.panelInk,
                        fontSize: AppTypography.bodyLarge,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (needsRestart)
                      _AdminStatusBadge(
                        label: l10n.adminRestartRequired,
                        tone: env.statusWarning,
                        showDot: false,
                      ),
                    if (item.modifiedFromDefault)
                      _AdminStatusBadge(
                        label: isZh ? '已修改' : 'Modified',
                        tone: tb.accText,
                        showDot: false,
                      ),
                    if (!item.editable)
                      _AdminStatusBadge(
                        label: l10n.adminConfigReadOnly,
                        tone: tb.panelMuted,
                        showDot: false,
                      ),
                  ],
                ),
                if (description.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tb.panelMuted,
                      fontSize: AppTypography.labelSmall,
                      height: 1.4,
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  item.key,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tb.panelMuted.withValues(alpha: 0.78),
                    fontFamily: AppTypography.monoFamily,
                    fontFamilyFallback: AppTypography.monoFamilyFallback,
                    fontSize: AppTypography.labelNano,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          if (isBool)
            MobileEnvSwitch(
              value: boolVal,
              onChanged: (next) async {
                try {
                  await ref
                      .read(adminOperationsActionsProvider)
                      .updateConfig(item.key, next.toString());
                  if (!context.mounted) return;
                  ref.invalidate(adminConfigsProvider);
                  OmniHaptic.success();
                  showOmniFeedback(
                    context,
                    isZh ? '已更新 $title' : 'Updated $title',
                    severity: OmniFeedbackSeverity.success,
                  );
                } on Object catch (error) {
                  if (!context.mounted) return;
                  showOmniFeedback(
                    context,
                    failureToast(l10n, title, error),
                    severity: OmniFeedbackSeverity.error,
                  );
                }
              },
            )
          else
            Container(
              constraints: const BoxConstraints(maxWidth: 220),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              decoration: BoxDecoration(
                color: canEditText ? tb.selFill : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: canEditText ? tb.line : tb.line),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      valueDisplay,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        color: canEditText ? tb.panelInk : tb.panelMuted,
                        fontFamily: AppTypography.monoFamily,
                        fontFamilyFallback: AppTypography.monoFamilyFallback,
                        fontSize: AppTypography.labelSmall,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (canEditText) ...[
                    const SizedBox(width: 6),
                    OmniIcon(
                      icon: OmniIcons.chevron,
                      size: 12,
                      color: tb.panelMuted,
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
    if (!canEditText) return rowContent;
    return MobilePressable(
      semanticLabel: title,
      onTap: () => unawaited(_openAdminConfigEditor(context, ref, item: item)),
      child: rowContent,
    );
  }
}

/// 手机与窄屏横向分类栏。
class _AdminConfigCategoryBar extends StatefulWidget {
  const _AdminConfigCategoryBar({
    required this.categories,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<String> categories;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  State<_AdminConfigCategoryBar> createState() =>
      _AdminConfigCategoryBarState();
}

class _AdminConfigCategoryBarState extends State<_AdminConfigCategoryBar> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollActiveIntoCenter(animate: false);
    });
  }

  @override
  void didUpdateWidget(covariant _AdminConfigCategoryBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex ||
        oldWidget.categories.length != widget.categories.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollActiveIntoCenter(animate: true);
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollActiveIntoCenter({required bool animate}) {
    if (!mounted || !_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.maxScrollExtent <= 1.0) return;
    final index = widget.selectedIndex.clamp(0, widget.categories.length - 1);
    final centerX = MobileSlidingSegmentRow.segmentCenterOffset(
      context: context,
      labels: widget.categories,
      selectedIndex: index,
      gap: 6,
      containerPadding: 0,
      minimumSegmentWidth: 0,
      labelPadding: 14,
      labelSize: AppTypography.labelSmall,
    );
    final target = (centerX - position.viewportDimension / 2).clamp(
      0.0,
      position.maxScrollExtent,
    );
    if ((target - position.pixels).abs() < 1.0) return;
    final duration = MotionToken.reduced(context, MotionToken.pageSwitch);
    if (!animate || duration == Duration.zero) {
      _scrollController.jumpTo(target);
    } else {
      _scrollController.animateTo(
        target,
        duration: duration,
        curve: MobileLayoutTokens.motionCurve,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return TabletFilterChipRow(
      selectedIndex: widget.selectedIndex.clamp(
        0,
        widget.categories.isEmpty ? 0 : widget.categories.length - 1,
      ),
      onSelected: widget.onSelected,
      items: [
        for (final label in widget.categories) TabletTabItem(label: label),
      ],
    );
  }
}

Future<void> _openAdminConfigEditor(
  BuildContext context,
  WidgetRef ref, {
  required AdminConfigEntry item,
}) async {
  final l10n = AppLocalizations.of(context);
  final ambience = MobileSheetAmbience.capture(context);
  final env = context.env;
  final tb = TabletV2Tokens.of(context);
  final title = adminConfigTitle(l10n, item);
  final description = adminConfigDescription(l10n, item);

  final submitted = await showMobileModalSheet<String>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: false,
    backgroundColor: Colors.transparent,
    sheetSize: MobileSheetSize.standard,
    builder: (sheetContext) {
      return MobileSheetSemantics(
        child: ambience.wrap(
          MobileModalGlassShell(
            child: BackdropVisualScope(
              data: BackdropVisualData.inactive,
              child: _AdminConfigEditorSheet(
                item: item,
                title: title,
                description: description,
                env: env,
                tb: tb,
                l10n: l10n,
              ),
            ),
          ),
        ),
      );
    },
  );
  if (submitted == null || submitted == item.value || !context.mounted) return;
  try {
    await ref
        .read(adminOperationsActionsProvider)
        .updateConfig(item.key, submitted);
    if (!context.mounted) return;
    ref.invalidate(adminConfigsProvider);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    OmniHaptic.success();
    showOmniFeedback(
      context,
      isZh ? '已更新 $title' : 'Updated $title',
      severity: OmniFeedbackSeverity.success,
    );
  } on Object catch (error) {
    if (!context.mounted) return;
    showOmniFeedback(
      context,
      failureToast(l10n, title, error),
      severity: OmniFeedbackSeverity.error,
    );
  }
}

/// 独立持有 [TextEditingController] 的配置编辑弹窗，支持 Tablet v2 居中模态与规范按钮。
class _AdminConfigEditorSheet extends StatefulWidget {
  const _AdminConfigEditorSheet({
    required this.item,
    required this.title,
    required this.description,
    required this.env,
    required this.tb,
    required this.l10n,
  });

  final AdminConfigEntry item;
  final String title;
  final String description;
  final MobileEnvPalette env;
  final TabletV2Tokens tb;
  final AppLocalizations l10n;

  @override
  State<_AdminConfigEditorSheet> createState() =>
      _AdminConfigEditorSheetState();
}

class _AdminConfigEditorSheetState extends State<_AdminConfigEditorSheet> {
  static const int _bytesPerMb = 1024 * 1024;
  static const int _bytesPerGb = 1024 * 1024 * 1024;

  late final TextEditingController _controller;
  String? _validationError;

  bool get _isBytesConfig =>
      widget.item.key.endsWith('_bytes') ||
      widget.item.key.endsWith('Bytes') ||
      widget.item.key.endsWith('.bytes');

  bool get _useGbUnit =>
      _isBytesConfig &&
      (widget.item.key.contains('quota') ||
          widget.item.key.contains('max_file_size') ||
          widget.item.key.contains('storage'));

  bool get _isIntegerType => widget.item.valueType.toUpperCase() == 'INTEGER';

  bool get _isNumberType =>
      _isIntegerType || widget.item.valueType.toUpperCase() == 'NUMBER';

  String _initialDisplayValue() {
    final raw = widget.item.value.trim();
    if (!_isBytesConfig) return widget.item.value;
    final parsed = num.tryParse(raw);
    if (parsed == null || !parsed.isFinite) return widget.item.value;
    final divisor = _useGbUnit ? _bytesPerGb : _bytesPerMb;
    final scaled = parsed / divisor;
    return scaled == scaled.roundToDouble()
        ? scaled.round().toString()
        : scaled.toStringAsFixed(2);
  }

  String? _buildSubmittedValue() {
    final raw = _controller.text.trim();
    if (widget.item.allowedValues.isNotEmpty) {
      return raw;
    }
    if (_isBytesConfig) {
      final parsed = double.tryParse(raw);
      if (parsed == null || !parsed.isFinite || parsed < 0) {
        setState(() => _validationError = widget.l10n.adminConfigInvalidNumber);
        return null;
      }
      final multiplier = _useGbUnit ? _bytesPerGb : _bytesPerMb;
      return (parsed * multiplier).round().toString();
    }
    if (_isIntegerType) {
      final parsed = int.tryParse(raw);
      if (parsed == null) {
        setState(() => _validationError = widget.l10n.adminConfigInvalidNumber);
        return null;
      }
      return parsed.toString();
    }
    if (_isNumberType) {
      final parsed = double.tryParse(raw);
      if (parsed == null || !parsed.isFinite) {
        setState(() => _validationError = widget.l10n.adminConfigInvalidNumber);
        return null;
      }
      return raw;
    }
    return _controller.text;
  }

  void _submit() {
    final value = _buildSubmittedValue();
    if (value == null) return;
    Navigator.of(context).pop(value);
  }

  @override
  void initState() {
    super.initState();
    final initial =
        widget.item.allowedValues.isNotEmpty
            ? (widget.item.allowedValues.contains(widget.item.value)
                ? widget.item.value
                : widget.item.allowedValues.first)
            : _initialDisplayValue();
    _controller = TextEditingController(text: initial);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final env = widget.env;
    final tb = widget.tb;
    final l10n = widget.l10n;
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    final insetBottom = MediaQuery.viewInsetsOf(context).bottom;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final summaryText = adminConfigValueSummary(l10n, item);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          22,
          isTablet ? 20 : 16,
          22,
          insetBottom + safeBottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppTypography.serifFamily,
                          fontFamilyFallback: AppTypography.serifFamilyFallback,
                          color: tb.panelInk,
                          fontSize: AppTypography.headlineSmall,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.key,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tb.panelMuted,
                          fontFamily: AppTypography.monoFamily,
                          fontFamilyFallback: AppTypography.monoFamilyFallback,
                          fontSize: AppTypography.labelSmall,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                MobileGlassIconButton(
                  vector: OmniIcons.close,
                  tooltip: l10n.coreClose,
                  size: isTablet ? 40 : 36,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ],
            ),
            if (widget.description.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                widget.description,
                style: TextStyle(
                  color: tb.panelMuted,
                  fontSize: AppTypography.bodySmall,
                  height: 1.45,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              summaryText,
              style: TextStyle(
                color: tb.accText,
                fontSize: AppTypography.labelSmall,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            if (item.allowedValues.isNotEmpty)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final candidate in item.allowedValues)
                    ChoiceChip(
                      label: Text(candidate),
                      selected: _controller.text == candidate,
                      onSelected: (_) {
                        setState(() {
                          _controller.text = candidate;
                          _validationError = null;
                        });
                      },
                    ),
                ],
              )
            else
              TextField(
                controller: _controller,
                autofocus: true,
                keyboardType:
                    _isBytesConfig || _isNumberType
                        ? const TextInputType.numberWithOptions(decimal: true)
                        : TextInputType.text,
                onChanged: (_) {
                  if (_validationError != null) {
                    setState(() => _validationError = null);
                  }
                },
                style: TextStyle(
                  color: tb.panelInk,
                  fontFamily: AppTypography.monoFamily,
                  fontFamilyFallback: AppTypography.monoFamilyFallback,
                  fontSize: AppTypography.bodyLarge,
                ),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: env.surfaceTint,
                  suffixText:
                      _isBytesConfig ? (_useGbUnit ? 'GB' : 'MB') : null,
                  errorText: _validationError,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: tb.line2),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: tb.progAccent, width: 1.5),
                  ),
                ),
                onSubmitted: (_) => _submit(),
              ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment:
                  isTablet ? MainAxisAlignment.end : MainAxisAlignment.center,
              children: [
                if (isTablet) ...[
                  _AdminPillButton(
                    label: l10n.coreCancel,
                    tone: _AdminPillButtonTone.ghost,
                    compact: false,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 10),
                  _AdminPillButton(
                    label: l10n.coreSave,
                    tone: _AdminPillButtonTone.primary,
                    compact: false,
                    onTap: _submit,
                  ),
                ] else ...[
                  Expanded(
                    child: MobilePressable(
                      semanticLabel: l10n.coreCancel,
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: env.line09,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          l10n.coreCancel,
                          style: TextStyle(
                            color: tb.panelInk,
                            fontSize: AppTypography.bodyMedium,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: MobilePressable(
                      semanticLabel: l10n.coreSave,
                      onTap: _submit,
                      child: Container(
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: tb.btnAccent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          l10n.coreSave,
                          style: TextStyle(
                            color: tb.btnAccentInk,
                            fontSize: AppTypography.bodyMedium,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
