import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_detail_kit.dart';
import 'package:omninest/app/desktop/widgets/desktop_error_view.dart';
import 'package:omninest/app/desktop/widgets/desktop_skeleton.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/utils/clipboard_writer.dart';
import 'package:omninest/core/utils/download_url_opener.dart';
import 'package:omninest/core/utils/file_saver.dart';
import 'package:omninest/core/utils/file_size_formatter.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/features/files/application/file_browser_controller.dart';
import 'package:omninest/features/files/application/file_node_providers.dart';
import 'package:omninest/features/files/domain/file_node.dart';
import 'package:omninest/features/files/presentation/pages/file_preview_page.dart';

/// 桌面端按文件 ID 预览详情页：统一桌面头部操作条与自适应视口预览画布。
class DesktopFilePreviewPage extends ConsumerStatefulWidget {
  const DesktopFilePreviewPage({required this.fileId, super.key});

  final String fileId;

  @override
  ConsumerState<DesktopFilePreviewPage> createState() =>
      _DesktopFilePreviewPageState();
}

class _DesktopFilePreviewPageState
    extends ConsumerState<DesktopFilePreviewPage> {
  bool _downloading = false;

  Future<void> _download(FileNode file) async {
    if (_downloading) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _downloading = true);
    try {
      final url = await ref
          .read(fileBrowserControllerProvider.notifier)
          .downloadUrl(file);
      if (!mounted) return;
      if (kIsWeb) {
        if (openDownloadUrl(url)) {
          showDesktopToast(
            context,
            l10n.filesDownloadOpened,
            icon: DesktopIcons.download,
          );
          return;
        }
        final copied = await copyTextToClipboard(url);
        if (!mounted) return;
        showDesktopToast(
          context,
          copied ? l10n.filesDownloadLinkCopied : l10n.clipboardCopyFailed,
          kind: copied ? DesktopToastKind.info : DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
        return;
      }
      final result = await saveDownloadUrlToLocalFile(
        url: url,
        fileName: file.name,
        sizeBytes: file.sizeBytes,
      );
      if (!mounted || result is LocalFileSaveCancelled) return;
      showDesktopToast(
        context,
        l10n.filesDownloadSaved,
        kind: DesktopToastKind.success,
        icon: DesktopIcons.check,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.filesDownload, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  (IconData, Color) _kindStyle(FileNode file, DesktopSkin skin) {
    final dark = skin.isDark;
    final mime = (file.mimeType ?? '').toLowerCase();
    if (file.isFolder) {
      return (
        DesktopIcons.folderFilled,
        dark ? DesktopPalette.kindFolder : DesktopPalette.kindFolderLight,
      );
    }
    if (mime.startsWith('image/')) {
      return (
        DesktopIcons.image,
        dark ? DesktopPalette.kindImage : DesktopPalette.kindImageLight,
      );
    }
    if (mime.startsWith('video/')) {
      return (
        DesktopIcons.film,
        dark ? DesktopPalette.kindVideo : DesktopPalette.kindVideoLight,
      );
    }
    if (mime.startsWith('audio/')) {
      return (
        DesktopIcons.music,
        dark ? DesktopPalette.kindAudio : DesktopPalette.kindAudioLight,
      );
    }
    if (mime.contains('zip') ||
        mime.contains('rar') ||
        mime.contains('7z') ||
        mime.contains('tar')) {
      return (
        DesktopIcons.file,
        dark ? DesktopPalette.kindArchive : DesktopPalette.kindArchiveLight,
      );
    }
    return (
      DesktopIcons.file,
      dark ? DesktopPalette.kindDocument : DesktopPalette.kindDocumentLight,
    );
  }

  String _shortDate(DateTime value) {
    final local = value.toLocal();
    String two(int part) => part.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final nodeAsync = ref.watch(fileNodeByIdProvider(widget.fileId));
    final viewport = MediaQuery.sizeOf(context);
    final bottomClearance = DesktopMetrics.playerBarClearanceFor(
      viewport.width,
    );
    final horizontal = (viewport.width * 0.035).clamp(
      DesktopMetrics.pageHorizontalMin,
      DesktopMetrics.pageHorizontalMax,
    );

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: DesktopMetrics.pageMaxWidth,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            horizontal,
            DesktopMetrics.pageTopPaddingCompact,
            horizontal,
            bottomClearance,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DesktopDetailBackBar(
                label: l10n.desktopNavFiles,
                onBack:
                    () => exitDetailRoute(
                      context,
                      fallbackRoute: DesktopRoutes.files,
                    ),
              ),
              Expanded(
                child: nodeAsync.when(
                  loading:
                      () => const Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          DesktopSkeletonBox(height: 92, radius: 18),
                          SizedBox(height: 16),
                          Expanded(
                            child: DesktopSkeletonBox(
                              height: 480,
                              radius: DesktopMetrics.radiusCard,
                            ),
                          ),
                        ],
                      ),
                  error:
                      (error, _) => DesktopErrorView(
                        message: userFacingErrorText(error, l10n: l10n),
                        onBack:
                            () => exitDetailRoute(
                              context,
                              fallbackRoute: DesktopRoutes.files,
                            ),
                        onRetry:
                            () => ref.invalidate(
                              fileNodeByIdProvider(widget.fileId),
                            ),
                      ),
                  data: (file) {
                    final (icon, tint) = _kindStyle(file, skin);
                    final updated = file.updatedAt;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DesktopDetailPanel(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 16,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: tint.withValues(
                                    alpha: skin.isDark ? 0.16 : 0.12,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: tint.withValues(
                                      alpha: skin.isDark ? 0.28 : 0.24,
                                    ),
                                  ),
                                ),
                                child: Icon(icon, size: 22, color: tint),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      file.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: DesktopType.sectionTitle(
                                        skin.text,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          formatFileSize(file.sizeBytes),
                                          style: DesktopType.numeric(
                                            skin.text2,
                                          ),
                                        ),
                                        if ((file.mimeType ?? '')
                                            .trim()
                                            .isNotEmpty)
                                          DesktopChip(file.mimeType!.trim()),
                                        if (updated != null)
                                          Text(
                                            _shortDate(updated),
                                            style: DesktopType.caption(
                                              skin.text3,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 16),
                              DesktopButton(
                                label: l10n.filesDownload,
                                icon: DesktopIcons.download,
                                variant: DesktopButtonVariant.primary,
                                busy: _downloading,
                                onPressed:
                                    _downloading
                                        ? null
                                        : () => unawaited(_download(file)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Expanded(
                          child: DesktopDetailPanel(
                            padding: EdgeInsets.zero,
                            child: FilePreviewPage(file: file, embedded: true),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
