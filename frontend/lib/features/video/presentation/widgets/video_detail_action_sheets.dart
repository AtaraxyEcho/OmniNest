import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';

class VideoDetailSheetAction {
  const VideoDetailSheetAction({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.danger = false,
  });

  final String label;
  final OmniIconsData icon;
  final VoidCallback onPressed;
  final bool danger;
}

class VideoManageSheetRow {
  const VideoManageSheetRow({
    required this.label,
    required this.state,
    required this.icon,
    required this.onPressed,
    this.enabled = true,
  });

  final String label;
  final String state;
  final OmniIconsData icon;
  final VoidCallback onPressed;
  final bool enabled;
}

Future<void> showVideoDetailMoreSheet(
  BuildContext context, {
  required String title,
  required String eyebrow,
  required List<VideoDetailSheetAction> actions,
}) => _showVideoDetailSheet(
  context,
  title: title,
  eyebrow: eyebrow,
  actions: actions,
);

Future<void> showVideoManageSheet(
  BuildContext context, {
  required String title,
  required String eyebrow,
  required List<VideoManageSheetRow> rows,
}) => _showVideoDetailSheet(
  context,
  title: title,
  eyebrow: eyebrow,
  manageRows: rows,
);

Future<void> _showVideoDetailSheet(
  BuildContext context, {
  required String title,
  required String eyebrow,
  List<VideoDetailSheetAction> actions = const [],
  List<VideoManageSheetRow> manageRows = const [],
}) {
  final ambience = MobileSheetAmbience.capture(context);
  final env = context.env;
  return showMobileModalSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: env.modalScrim,
    builder: (sheetContext) {
      final isTablet = isMobileTabletModal(sheetContext);
      final maxHeight = MediaQuery.sizeOf(sheetContext).height * 0.92;
      return ambience.wrap(
        MobileSheetSemantics(
          child: Align(
            alignment: isTablet ? Alignment.center : Alignment.bottomCenter,
            heightFactor: 1.0,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 650, maxHeight: maxHeight),
              child: Container(
                decoration: BoxDecoration(
                  color: env.sheetSolid,
                  borderRadius: mobileSheetBorderRadius(sheetContext),
                  border: isTablet ? Border.all(color: env.line13) : null,
                ),
                clipBehavior: Clip.antiAlias,
                child: Material(
                  color: Colors.transparent,
                  child: SafeArea(
                    top: false,
                    bottom: !isTablet,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!isTablet)
                          const MobileSheetDragHandle(
                            topMargin: 10,
                            bottomMargin: 10,
                          ),
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            20,
                            isTablet ? 18 : 2,
                            16,
                            12,
                          ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    eyebrow.toUpperCase(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: AppTypography.monoFamily,
                                      fontFamilyFallback:
                                          AppTypography.monoFamilyFallback,
                                      fontSize: AppTypography.labelMicro,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.3,
                                      color: env.groupLabelInk,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: AppTypography.serifFamily,
                                      fontFamilyFallback:
                                          AppTypography.serifFamilyFallback,
                                      fontSize: AppTypography.titleLarge,
                                      color: env.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              onPressed: () => Navigator.of(sheetContext).pop(),
                              style: IconButton.styleFrom(
                                backgroundColor: env.surfaceTint,
                                foregroundColor: env.ink,
                                minimumSize: const Size.square(36),
                                shape: const CircleBorder(),
                              ),
                              icon: const Icon(Icons.close_rounded, size: 18),
                            ),
                          ],
                        ),
                      ),
                      Divider(height: 1, color: env.line09),
                      Flexible(
                        child: ListView(
                          shrinkWrap: true,
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
                          children: [
                            if (actions.isNotEmpty)
                              Container(
                                decoration: BoxDecoration(
                                  color: env.surfaceTint,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: env.line09),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Column(
                                  children: [
                                    for (
                                      var i = 0;
                                      i < actions.length;
                                      i++
                                    ) ...[
                                      if (i > 0)
                                        Divider(
                                          height: 1,
                                          indent: 46,
                                          color: env.line09,
                                        ),
                                      _ActionRow(
                                        action: actions[i],
                                        onTap: () {
                                          Navigator.of(sheetContext).pop();
                                          actions[i].onPressed();
                                        },
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            if (actions.isNotEmpty && manageRows.isNotEmpty)
                              const SizedBox(height: 12),
                            if (manageRows.isNotEmpty)
                              Container(
                                decoration: BoxDecoration(
                                  color: env.surfaceTint,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: env.line09),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Column(
                                  children: [
                                    for (
                                      var i = 0;
                                      i < manageRows.length;
                                      i++
                                    ) ...[
                                      if (i > 0)
                                        Divider(
                                          height: 1,
                                          indent: 46,
                                          color: env.line09,
                                        ),
                                      _ManageRow(
                                        row: manageRows[i],
                                        onTap:
                                            manageRows[i].enabled
                                                ? () {
                                                  Navigator.of(
                                                    sheetContext,
                                                  ).pop();
                                                  manageRows[i].onPressed();
                                                }
                                                : null,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    },
  );
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({required this.action, required this.onTap});

  final VideoDetailSheetAction action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final color = action.danger ? env.statusDanger : env.ink;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: 52,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                OmniIcon(icon: action.icon, size: 18, color: color),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    action.label,
                    style: TextStyle(
                      fontSize: AppTypography.bodySmall,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ManageRow extends StatelessWidget {
  const _ManageRow({required this.row, required this.onTap});

  final VideoManageSheetRow row;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Opacity(
      opacity: row.enabled ? 1.0 : 0.42,
      alwaysIncludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  OmniIcon(icon: row.icon, size: 18, color: env.accentInk),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          row.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: AppTypography.bodySmall,
                            fontWeight: FontWeight.w600,
                            color: env.ink,
                          ),
                        ),
                        if (row.state.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: env.line09,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              row.state,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: AppTypography.labelNano,
                                fontWeight: FontWeight.w600,
                                color: env.inkMuted,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  OmniIcon(
                    icon: OmniIcons.chevron,
                    size: 14,
                    color: env.inkMuted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
