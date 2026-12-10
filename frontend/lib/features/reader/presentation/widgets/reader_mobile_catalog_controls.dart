part of 'reader_mobile_catalog_view.dart';

class _StatusFilterChip extends StatelessWidget {
  const _StatusFilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final idleBg =
        isLight ? env.surfaceTint : Colors.white.withValues(alpha: 0.06);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: MotionToken.reduced(context, MotionToken.fast),
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? env.accent.withValues(alpha: 0.16) : idleBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? env.accent : env.line07),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: selected ? env.ink : env.inkMuted,
                fontSize: AppTypography.bodySmall,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '$count',
              style: TextStyle(
                color: (selected ? env.ink : env.inkMuted).withValues(
                  alpha: 0.72,
                ),
                fontSize: AppTypography.labelSmall,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TagFilterChip extends StatelessWidget {
  const _TagFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: MotionToken.reduced(context, MotionToken.fast),
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          color:
              selected
                  ? env.accent.withValues(alpha: 0.16)
                  : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? env.accent : env.line09),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: selected ? env.ink : env.inkMuted,
            fontSize: AppTypography.labelSmall,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _ToolsPillButton extends StatelessWidget {
  const _ToolsPillButton({
    required this.onTap,
    required this.child,
    this.active = false,
  });

  final VoidCallback onTap;
  final Widget child;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final idleBg =
        isLight ? env.surfaceTint : Colors.white.withValues(alpha: 0.065);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: MotionToken.reduced(context, MotionToken.fast),
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        decoration: BoxDecoration(
          color: active ? env.accent : idleBg,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: active ? Colors.transparent : env.line09),
        ),
        alignment: Alignment.center,
        child: child,
      ),
    );
  }
}

class _ViewModeToggle extends StatelessWidget {
  const _ViewModeToggle({required this.layout, required this.onSelect});

  final ReaderShelfLayout layout;
  final ValueChanged<ReaderShelfLayout> onSelect;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color:
            isLight ? env.surfaceTint : Colors.white.withValues(alpha: 0.065),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _toggleBtn(
            context,
            tooltip: l10n.filesViewGrid,
            icon: OmniIcons.grid,
            active: layout == ReaderShelfLayout.grid,
            onTap: () => onSelect(ReaderShelfLayout.grid),
          ),
          _toggleBtn(
            context,
            tooltip: l10n.filesViewList,
            icon: OmniIcons.list,
            active: layout == ReaderShelfLayout.list,
            onTap: () => onSelect(ReaderShelfLayout.list),
          ),
        ],
      ),
    );
  }

  Widget _toggleBtn(
    BuildContext context, {
    required String tooltip,
    required OmniIconsData icon,
    required bool active,
    required VoidCallback onTap,
  }) {
    final env = context.env;
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: MotionToken.reduced(context, MotionToken.fast),
          width: 34,
          height: 28,
          decoration: BoxDecoration(
            color: active ? env.line15 : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          alignment: Alignment.center,
          child: OmniIcon(
            icon: icon,
            size: 15,
            color: active ? env.ink : env.inkMuted,
          ),
        ),
      ),
    );
  }
}

/// 分段类型控件：直接复用全局 [MobileSegmentedControl]，与 Photos / Movies / Music 等模块完全同源。
class _CatalogSegmentedTabs extends StatelessWidget {
  const _CatalogSegmentedTabs({
    required this.selected,
    required this.labels,
    required this.onSelected,
    this.expand = false,
  });

  final _CatalogTypeTab selected;
  final List<String> labels;
  final ValueChanged<_CatalogTypeTab> onSelected;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    return MobileSegmentedControl<_CatalogTypeTab>(
      values: _CatalogTypeTab.values,
      selected: selected,
      expand: expand,
      labelBuilder: (tab) => labels[_CatalogTypeTab.values.indexOf(tab)],
      onSelected: onSelected,
    );
  }
}
