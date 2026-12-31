import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/application/music_scan_job_controller.dart';

/// 桌面端本地音乐库扫描与刮削管理页（对齐 `/music/scan` 深链）。
class DesktopMusicScanPage extends ConsumerWidget {
  const DesktopMusicScanPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final center = ref.watch(musicCenterControllerProvider).asData?.value;
    final scanJob = ref.watch(musicScanJobControllerProvider);
    final activeScan = scanJob.job ?? center?.lastScanJob;

    return DesktopPage(
      maxWidth: 940,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Align(
            alignment: Alignment.centerLeft,
            child: DesktopLink(
              label: l10n.desktopNavMusic,
              icon: DesktopIcons.left,
              trailing: false,
              onPressed:
                  () => exitDetailRoute(
                    context,
                    fallbackRoute: DesktopRoutes.music,
                  ),
            ),
          ),
        ),
        DesktopPageHead(
          eyebrow: l10n.desktopNavMusic,
          title: l10n.musicDeckLocalManagement,
          subtitle: l10n.musicLocalManagementSubtitle,
          actions: [
            DesktopButton(
              label: l10n.musicScrapeLibrary,
              icon: DesktopIcons.sparkle,
              variant: DesktopButtonVariant.soft,
              onPressed: () => unawaited(_confirmScrapeLibrary(context, ref)),
            ),
            DesktopButton(
              label: l10n.musicStartScan,
              icon: DesktopIcons.retry,
              variant: DesktopButtonVariant.primary,
              onPressed: () => unawaited(_confirmStartScan(context, ref)),
            ),
          ],
        ),
        if (activeScan == null)
          DesktopCard(
            child: DesktopEmpty(
              icon: DesktopIcons.music,
              message: l10n.musicScanIdleHint,
              actionLabel: l10n.musicStartScan,
              onAction: () => unawaited(_confirmStartScan(context, ref)),
            ),
          )
        else
          DesktopCard(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: skin.accentWash(0.14),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: skin.accentWash(0.32)),
                      ),
                      child: Icon(
                        DesktopIcons.queue,
                        size: 18,
                        color: skin.accent,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            activeScan.status,
                            style: DesktopType.panelTitle(skin.text),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            l10n.musicScanScannedFiles(activeScan.scannedFiles),
                            style: DesktopType.dense(skin.text2),
                          ),
                        ],
                      ),
                    ),
                    DesktopChip(
                      '${activeScan.progress}%',
                      tone: scanJob.polling ? skin.warn : skin.accent,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: SizedBox(
                    height: 6,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final fraction = (activeScan.progress / 100).clamp(
                          0.0,
                          1.0,
                        );
                        return Stack(
                          fit: StackFit.expand,
                          children: [
                            ColoredBox(color: skin.line),
                            FractionallySizedBox(
                              alignment: Alignment.centerLeft,
                              widthFactor: fraction,
                              child: ColoredBox(
                                color:
                                    scanJob.polling ? skin.warn : skin.accent,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
                if (activeScan.message != null &&
                    activeScan.message!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    activeScan.message!,
                    style: DesktopType.dense(skin.text2),
                  ),
                ],
                if (scanJob.timedOut) ...[
                  const SizedBox(height: 8),
                  Text(
                    l10n.musicScanPollTimeout,
                    style: DesktopType.dense(skin.warn),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _confirmStartScan(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDesktopConfirm(
      context,
      title: l10n.musicStartScan,
      message: l10n.musicScanStartConfirmMessage,
      confirmLabel: l10n.musicStartScan,
      cancelLabel: l10n.musicCancel,
    );
    if (!confirmed || !context.mounted) return;
    try {
      await ref.read(musicScanJobControllerProvider.notifier).startScan();
      if (!context.mounted) return;
      await ref.read(musicCenterControllerProvider.notifier).refresh();
    } on Exception catch (error) {
      if (!context.mounted) return;
      showDesktopToast(
        context,
        failureToast(l10n, l10n.musicStartScan, error),
        kind: DesktopToastKind.error,
      );
    }
  }

  Future<void> _confirmScrapeLibrary(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final l10n = AppLocalizations.of(context);
    var forceOverwrite = false;
    final confirmed = await showDesktopDialog<bool>(
      context,
      builder:
          (dialogContext) => StatefulBuilder(
            builder: (ctx, setDialogState) {
              final skin = DesktopSkin.of(ctx);
              return DesktopDialog(
                eyebrow: l10n.desktopNavMusic,
                title: l10n.musicScrapeLibraryConfirmTitle,
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.musicScrapeLibraryConfirmIncremental,
                      style: DesktopType.dense(skin.text2),
                    ),
                    const SizedBox(height: 14),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap:
                          () => setDialogState(
                            () => forceOverwrite = !forceOverwrite,
                          ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: Checkbox(
                              value: forceOverwrite,
                              onChanged:
                                  (value) => setDialogState(
                                    () => forceOverwrite = value ?? false,
                                  ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              l10n.musicScrapeLibraryForceLabel,
                              style: DesktopType.caption(skin.text),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                actions: [
                  DesktopButton(
                    label: l10n.musicCancel,
                    onPressed: () => closeDesktopModal(ctx, false),
                  ),
                  DesktopButton(
                    label: l10n.musicScrapeLibrary,
                    icon: DesktopIcons.sparkle,
                    variant: DesktopButtonVariant.primary,
                    onPressed: () => closeDesktopModal(ctx, true),
                  ),
                ],
              );
            },
          ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref
          .read(musicCenterControllerProvider.notifier)
          .scrapeLibrary(force: forceOverwrite);
    } on Exception catch (error) {
      if (!context.mounted) return;
      showDesktopToast(
        context,
        failureToast(l10n, l10n.musicScrapeLibrary, error),
        kind: DesktopToastKind.error,
      );
    }
  }
}
