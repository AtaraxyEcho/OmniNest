import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/core/widgets/workstation_dialog.dart';

/// 空间选择结果。
enum SpaceSelection { personal, shared }

/// 显示空间选择弹窗，桌面端用 Dialog，移动端用 BottomSheet。
///
/// 返回 [SpaceSelection]，取消返回 `null`。
/// [allowShared] 为 `false` 时直接返回 [SpaceSelection.personal]，不弹窗。
Future<SpaceSelection?> showSpaceSelectorSheet(
  BuildContext context, {
  bool allowShared = true,
}) async {
  if (!allowShared) {
    return SpaceSelection.personal;
  }

  final isCompact = ResponsiveBreakpoints.isCompact(
    MediaQuery.sizeOf(context).width,
  );

  if (isCompact || MobileShellScope.isHosted(context)) {
    final ambience = MobileSheetAmbience.capture(context);
    return showMobileModalSheet<SpaceSelection>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      sheetSize: MobileSheetSize.compact,
      presentation: MobileSheetPresentation.dialog,
      backgroundColor: Colors.transparent,
      builder:
          (_) => ambience.wrap(
            const MobileSheetSemantics(
              child: MobileModalGlassShell(child: _SpaceSelectorContent()),
            ),
          ),
    );
  }
  return showWorkstationDialog<SpaceSelection>(
    context: context,
    builder:
        (_) => Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: const _SpaceSelectorContent(),
          ),
        ),
  );
}

class _SpaceSelectorContent extends StatefulWidget {
  const _SpaceSelectorContent();

  @override
  State<_SpaceSelectorContent> createState() => _SpaceSelectorContentState();
}

class _SpaceSelectorContentState extends State<_SpaceSelectorContent> {
  SpaceSelection _selection = SpaceSelection.personal;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final isTabletModal = isMobileTabletModal(context);

    return SafeArea(
      top: false,
      bottom: !isTabletModal,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          isTabletModal ? 18 : 10,
          20,
          isTabletModal ? 20 : 18,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!isTabletModal)
              const MobileSheetDragHandle(topMargin: 0, bottomMargin: 10),
            MobileSheetTitleBar(
              title: l10n.importSpaceSelectorTitle,
              subtitle: l10n.importSpaceSelectorDesc,
              padding: const EdgeInsets.only(bottom: 16),
              onClose: () => Navigator.pop(context),
            ),
            _SpaceOption(
              title: l10n.importToPersonalSpace,
              subtitle: l10n.importPersonalSpaceDesc,
              icon: Icons.person_outline_rounded,
              selected: _selection == SpaceSelection.personal,
              onTap: () => setState(() => _selection = SpaceSelection.personal),
            ),
            const SizedBox(height: 10),
            _SpaceOption(
              title: l10n.importToSharedSpace,
              subtitle: l10n.importSharedSpaceDesc,
              icon: Icons.people_outline_rounded,
              selected: _selection == SpaceSelection.shared,
              onTap: () => setState(() => _selection = SpaceSelection.shared),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: env.inkMuted,
                      side: BorderSide(color: env.line13),
                      minimumSize: const Size(0, 44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: Text(
                      MaterialLocalizations.of(context).cancelButtonLabel,
                      style: const TextStyle(
                        fontSize: AppTypography.bodySmall,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context, _selection),
                    style: FilledButton.styleFrom(
                      backgroundColor: env.accent,
                      foregroundColor: env.onAccent,
                      minimumSize: const Size(0, 44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: Text(
                      MaterialLocalizations.of(context).okButtonLabel,
                      style: const TextStyle(
                        fontSize: AppTypography.bodySmall,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SpaceOption extends StatelessWidget {
  const _SpaceOption({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final solid = LowPerfScope.isSolidSurface(context);
    final fill =
        selected
            ? env.accent.withValues(alpha: 0.14)
            : (solid ? env.surfaceRaised : env.surfaceTint);
    final border = selected ? env.accent.withValues(alpha: 0.55) : env.line10;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border, width: selected ? 1.5 : 1),
            color: fill,
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color:
                      selected
                          ? env.accent.withValues(alpha: 0.18)
                          : env.surfaceTint,
                  borderRadius: BorderRadius.circular(11),
                ),
                alignment: Alignment.center,
                child: Icon(
                  icon,
                  size: 20,
                  color: selected ? env.accentInk : env.inkMuted,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: env.ink,
                        fontSize: AppTypography.bodyMedium,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: env.inkMuted,
                        fontSize: AppTypography.labelSmall,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                Icon(
                  Icons.check_circle_rounded,
                  size: 20,
                  color: env.accentInk,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
