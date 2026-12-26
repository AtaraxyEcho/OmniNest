part of 'admin_mobile_lite_page.dart';

/// 管理台平板 v2 通用面板卡片：自动匹配 4 种环境态（浅/深 × 玻璃/实底），
/// 支持统一标题栏、尾部动作区以及内部发丝线分隔列表。
class _AdminPanelCard extends StatelessWidget {
  const _AdminPanelCard({
    required this.children,
    this.title,
    this.subtitle,
    this.trailing,
    this.padding,
    this.showDividers = true,
  });

  final List<Widget> children;
  final String? title;
  final String? subtitle;
  final Widget? trailing;
  final EdgeInsetsGeometry? padding;
  final bool showDividers;

  @override
  Widget build(BuildContext context) {
    final tb = TabletV2Tokens.of(context);
    final env = context.env;
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    final radius = BorderRadius.circular(isTablet ? 20 : 18);
    // 浅色玻璃落于 #EEF1EC 纯色 14D 页底，使用 tb.line 确保卡片外轮廓清晰可读。
    final borderColor =
        isTablet
            ? (tb.isLight && !tb.isSolid ? tb.line : tb.panelBorder)
            : env.line09;
    final decoration =
        isTablet
            ? BoxDecoration(
              color: tb.panelColor,
              gradient: tb.panelGradient,
              borderRadius: radius,
              border: Border.all(color: borderColor),
              boxShadow: tb.panelShadows,
            )
            : BoxDecoration(
              color:
                  LowPerfScope.isSolidSurface(context) ||
                          env.brightness == Brightness.light
                      ? env.surfaceGlass
                      : env.surfaceTint,
              borderRadius: radius,
              border: Border.all(color: env.line09),
            );
    final dividerColor = isTablet ? tb.line : env.line07;
    final hasHeader = title != null || trailing != null;
    return DecoratedBox(
      decoration: decoration,
      child: ClipRRect(
        borderRadius: radius,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hasHeader) ...[
              Padding(
                padding: EdgeInsets.fromLTRB(
                  isTablet ? 18 : 14,
                  isTablet ? 15 : 13,
                  isTablet ? 16 : 14,
                  isTablet ? 13 : 11,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (title != null)
                            Text(
                              title!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isTablet ? tb.panelInk : env.ink,
                                fontSize: AppTypography.titleSmall,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          if (subtitle != null && subtitle!.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isTablet ? tb.panelMuted : env.inkMuted,
                                fontSize: AppTypography.labelSmall,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (trailing != null) ...[
                      const SizedBox(width: 12),
                      trailing!,
                    ],
                  ],
                ),
              ),
              Divider(height: 1, thickness: 1, color: dividerColor),
            ],
            if (padding != null)
              Padding(
                padding: padding!,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _joinWithDividers(children, dividerColor),
                ),
              )
            else
              ..._joinWithDividers(children, dividerColor),
          ],
        ),
      ),
    );
  }

  List<Widget> _joinWithDividers(List<Widget> items, Color color) {
    if (!showDividers || items.length <= 1) return items;
    return [
      for (var i = 0; i < items.length; i++) ...[
        if (i > 0) Divider(height: 1, thickness: 1, color: color),
        items[i],
      ],
    ];
  }
}

/// 语义状态胶囊（带 6px 状态圆点，统一度量与对比度）。
class _AdminStatusBadge extends StatelessWidget {
  const _AdminStatusBadge({
    required this.label,
    required this.tone,
    this.showDot = true,
  });

  final String label;
  final Color tone;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: tone.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(shape: BoxShape.circle, color: tone),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: tone,
              fontSize: AppTypography.labelNano,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// 滑动胶囊栏单项模型（支持标签、右侧计数与告警语义）。
class _AdminSlidingPillItem {
  const _AdminSlidingPillItem({
    required this.label,
    this.count,
    this.danger = false,
  });

  final String label;
  final int? count;

  /// 告警语义：未选中时突出告警计数色，主过滤条选中时滑块切换告警底色。
  final bool danger;
}

/// 管理台统一五态材质分页/筛选条：主页签使用 [TabletSegmentedTabs]，次级筛选使用 [TabletFilterChipRow]。
class _AdminSlidingPillBar extends StatelessWidget {
  const _AdminSlidingPillBar({
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    this.height = 40,
    this.isPrimaryTab = false,
  });

  final List<_AdminSlidingPillItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final double height;
  final bool isPrimaryTab;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final mapped = <TabletTabItem>[
      for (final item in items)
        TabletTabItem(
          label: item.label,
          count: item.count,
          danger: !isPrimaryTab && item.danger,
        ),
    ];
    if (isPrimaryTab) {
      return TabletSegmentedTabs(
        items: mapped,
        selectedIndex: selectedIndex,
        onSelected: onSelected,
      );
    }
    return TabletFilterChipRow(
      items: mapped,
      selectedIndex: selectedIndex,
      onSelected: onSelected,
    );
  }
}

/// 紧凑筛选/开关胶囊（复用全局 [TabletFilterChip]，对齐桌面 soft 强调色体系）。
class _AdminFilterPill extends StatelessWidget {
  const _AdminFilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final OmniIconsData? icon;

  @override
  Widget build(BuildContext context) {
    return TabletFilterChip(
      label: label,
      selected: selected,
      onTap: onTap,
      icon: icon == null ? null : OmniIcon(icon: icon!, size: 14),
    );
  }
}

enum _AdminPillButtonTone { primary, ghost, danger }

/// 统一管理台紧凑胶囊动作按钮。
class _AdminPillButton extends StatelessWidget {
  const _AdminPillButton({
    required this.label,
    required this.onTap,
    this.tone = _AdminPillButtonTone.ghost,
    this.icon,
    this.loading = false,
    this.compact = true,
  });

  final String label;
  final VoidCallback? onTap;
  final _AdminPillButtonTone tone;
  final OmniIconsData? icon;
  final bool loading;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final tb = TabletV2Tokens.of(context);
    final env = context.env;
    final (Color bg, Color fg, Color border) = switch (tone) {
      _AdminPillButtonTone.primary => (
        tb.btnAccent,
        tb.btnAccentInk,
        Colors.transparent,
      ),
      _AdminPillButtonTone.danger => (
        env.statusDanger.withValues(alpha: 0.12),
        env.statusDanger,
        env.statusDanger.withValues(alpha: 0.32),
      ),
      _AdminPillButtonTone.ghost => (
        tb.isSolid ? tb.selFill : (tb.panelColor ?? env.surfaceTint),
        tb.panelInk,
        tb.line2,
      ),
    };
    return MobilePressable(
      onTap: loading ? null : onTap,
      child: Container(
        height: compact ? 34 : 40,
        padding: EdgeInsets.symmetric(horizontal: compact ? 13 : 18),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (loading) ...[
              SizedBox.square(
                dimension: 14,
                child: CircularProgressIndicator(strokeWidth: 2, color: fg),
              ),
              const SizedBox(width: 7),
            ] else if (icon != null) ...[
              OmniIcon(icon: icon!, size: compact ? 14 : 16, color: fg),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                color: fg,
                fontSize:
                    compact
                        ? AppTypography.labelSmall
                        : AppTypography.bodyMedium,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 紧凑搜索输入框（用于任务列表与配置中心过滤）。
class _AdminSearchField extends StatelessWidget {
  const _AdminSearchField({
    required this.controller,
    required this.hintText,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final tb = TabletV2Tokens.of(context);
    final env = context.env;
    final hasText = controller.text.isNotEmpty;
    return Container(
      height: 36,
      decoration: BoxDecoration(
        color: tb.panelColor,
        gradient: tb.panelGradient,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: tb.line),
      ),
      alignment: Alignment.center,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        textAlignVertical: TextAlignVertical.center,
        style: TextStyle(color: tb.panelInk, fontSize: AppTypography.bodySmall),
        decoration: InputDecoration(
          isDense: true,
          filled: false,
          fillColor: Colors.transparent,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
          hintText: hintText,
          hintStyle: TextStyle(
            color: tb.panelMuted,
            fontSize: AppTypography.labelSmall,
          ),
          prefixIcon: Padding(
            padding: const EdgeInsets.only(left: 12, right: 6),
            child: OmniIcon(
              icon: OmniIcons.search,
              size: 15,
              color: tb.panelMuted,
            ),
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 32,
            minHeight: 32,
          ),
          suffixIcon:
              hasText
                  ? MobilePressable(
                    onTap: () {
                      controller.clear();
                      onChanged('');
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: OmniIcon(
                        icon: OmniIcons.close,
                        size: 14,
                        color: env.inkMuted,
                      ),
                    ),
                  )
                  : null,
          suffixIconConstraints: const BoxConstraints(
            minWidth: 32,
            minHeight: 32,
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 8,
          ),
        ),
      ),
    );
  }
}

/// 手机端分段条（保留在窄屏下复用，带平滑滑块过渡）。
class _AdminNeutralSeg<T> extends StatelessWidget {
  const _AdminNeutralSeg({
    required this.values,
    required this.selected,
    required this.labelBuilder,
    required this.onSelected,
  });

  final List<T> values;
  final T selected;
  final String Function(T value) labelBuilder;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) return const SizedBox.shrink();
    final env = context.env;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final isLight = env.brightness == Brightness.light;
    final selectedIdx = math.max(0, values.indexOf(selected));
    final duration = MotionToken.reduced(context, MotionToken.pageSwitch);
    final pillColor =
        solidSurface
            ? (isLight
                ? MobileSurfaceTokens.segSelectedLightSolid
                : MobileSurfaceTokens.segSelectedDarkSolid)
            : (isLight
                ? MobileSurfaceTokens.segSelectedLightGlass
                : env.line15);

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color:
            solidSurface
                ? env.segmentBg
                : (isLight ? env.ink.withValues(alpha: 0.06) : env.surfaceTint),
        borderRadius: BorderRadius.circular(13),
        border: solidSurface ? Border.all(color: env.line12) : null,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final segW = constraints.maxWidth / values.length;
          return SizedBox(
            height: 38,
            child: Stack(
              children: [
                AnimatedPositioned(
                  duration: duration,
                  curve: MobileLayoutTokens.motionCurve,
                  left: segW * selectedIdx,
                  top: 0,
                  width: segW,
                  height: 38,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: pillColor,
                        borderRadius: BorderRadius.circular(10),
                        border:
                            !solidSurface
                                ? Border.all(color: env.line10)
                                : null,
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < values.length; i++)
                      Expanded(
                        child: Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () {
                              if (i == selectedIdx) return;
                              OmniHaptic.tap();
                              onSelected(values[i]);
                            },
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                child: AnimatedDefaultTextStyle(
                                  duration: duration,
                                  curve: MobileLayoutTokens.motionCurve,
                                  style: TextStyle(
                                    color:
                                        i == selectedIdx
                                            ? env.ink
                                            : env.inkMuted,
                                    fontSize: AppTypography.labelSmall,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  child: Text(
                                    labelBuilder(values[i]),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// 统一管理台居中详情弹窗（任务详情 / 会话详情复用）。
Future<void> _showAdminDetailModal(
  BuildContext context, {
  required String title,
  String? subtitle,
  Widget? badge,
  required List<({String label, String value, bool mono, Color? tone})> fields,
  List<Widget> actions = const <Widget>[],
}) async {
  final l10n = AppLocalizations.of(context);
  final ambience = MobileSheetAmbience.capture(context);
  final env = context.env;
  final tb = TabletV2Tokens.of(context);
  await showMobileModalSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: false,
    backgroundColor: Colors.transparent,
    sheetSize: MobileSheetSize.standard,
    builder: (sheetContext) {
      final isTablet = ResponsiveBreakpoints.isTabletViewport(
        MediaQuery.sizeOf(sheetContext),
      );
      final radius = mobileSheetBorderRadius(sheetContext);
      final safeBottom = MediaQuery.paddingOf(sheetContext).bottom;
      return MobileSheetSemantics(
        child: Container(
          decoration: BoxDecoration(
            color: env.sheetSolid,
            borderRadius: radius,
            border: isTablet ? Border.all(color: env.line13) : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: BackdropVisualScope(
            data: BackdropVisualData.inactive,
            child: ambience.wrap(
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.82,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        22,
                        isTablet ? 20 : 18,
                        18,
                        14,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: AppTypography.serifFamily,
                                          fontFamilyFallback:
                                              AppTypography.serifFamilyFallback,
                                          color: tb.panelInk,
                                          fontSize: AppTypography.headlineSmall,
                                          height: 1.15,
                                        ),
                                      ),
                                    ),
                                    if (badge != null) ...[
                                      const SizedBox(width: 10),
                                      badge,
                                    ],
                                  ],
                                ),
                                if (subtitle != null &&
                                    subtitle.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    subtitle,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: tb.panelMuted,
                                      fontFamily: AppTypography.monoFamily,
                                      fontFamilyFallback:
                                          AppTypography.monoFamilyFallback,
                                      fontSize: AppTypography.labelSmall,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          MobileGlassIconButton(
                            vector: OmniIcons.close,
                            tooltip: l10n.coreClose,
                            size: isTablet ? 40 : 36,
                            onPressed: () => Navigator.of(sheetContext).pop(),
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, thickness: 1, color: tb.line),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(
                          22,
                          14,
                          22,
                          actions.isEmpty ? (safeBottom + 20) : 16,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < fields.length; i++) ...[
                              if (i > 0)
                                Divider(
                                  height: 1,
                                  thickness: 1,
                                  color: tb.line,
                                ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 11,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                      width: isTablet ? 132 : 100,
                                      child: Text(
                                        fields[i].label,
                                        style: TextStyle(
                                          color: tb.panelMuted,
                                          fontSize: AppTypography.labelSmall,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: SelectableText(
                                        fields[i].value,
                                        style: TextStyle(
                                          color: fields[i].tone ?? tb.panelInk,
                                          fontFamily:
                                              fields[i].mono
                                                  ? AppTypography.monoFamily
                                                  : null,
                                          fontFamilyFallback:
                                              fields[i].mono
                                                  ? AppTypography
                                                      .monoFamilyFallback
                                                  : null,
                                          fontSize: AppTypography.bodySmall,
                                          height: 1.45,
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
                    ),
                    if (actions.isNotEmpty) ...[
                      Divider(height: 1, thickness: 1, color: tb.line),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          22,
                          14,
                          22,
                          safeBottom + 18,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            for (var i = 0; i < actions.length; i++) ...[
                              if (i > 0) const SizedBox(width: 10),
                              actions[i],
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

String _formatAdminTimestamp(String raw) {
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) return raw;
  final local = parsed.toLocal();
  final mm = local.month.toString().padLeft(2, '0');
  final dd = local.day.toString().padLeft(2, '0');
  final hh = local.hour.toString().padLeft(2, '0');
  final min = local.minute.toString().padLeft(2, '0');
  return '$mm/$dd $hh:$min';
}

bool _isHealthOk(String status) {
  final upper = status.trim().toUpperCase();
  return upper == 'UP' || upper == 'OK' || upper == 'HEALTHY';
}

bool _isHealthWarn(String status) {
  final upper = status.trim().toUpperCase();
  return upper == 'WARN' || upper == 'WARNING' || upper == 'DEGRADED';
}

String _localizeHealthStatus(
  BuildContext context,
  AppLocalizations l10n,
  String status,
) {
  if (_isHealthOk(status)) return l10n.adminHealthy;
  if (_isHealthWarn(status)) {
    return Localizations.localeOf(context).languageCode == 'zh'
        ? '需关注'
        : 'Degraded';
  }
  return l10n.desktopTaskStatusFailed;
}
