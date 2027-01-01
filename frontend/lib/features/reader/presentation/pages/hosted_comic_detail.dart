import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/widgets/app_error_view.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/features/reader/application/reader_comic_service.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/domain/comic_navigation.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/domain/reader_status_constants.dart';
import 'package:omninest/features/reader/presentation/widgets/book_detail_space.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_detail_header.dart';

/// 托管漫画详情：清单监听与来源重试仍由原控制器负责，展示统一到书籍空间。
class HostedComicDetail extends ConsumerStatefulWidget {
  const HostedComicDetail({
    required this.item,
    required this.bookshelfBusy,
    required this.progress,
    required this.onToggleBookshelf,
    required this.onBack,
    required this.onOpenMore,
    super.key,
  });

  final ReaderItem item;
  final bool bookshelfBusy;
  final ReaderProgress? progress;
  final Future<void> Function() onToggleBookshelf;
  final VoidCallback onBack;
  final VoidCallback onOpenMore;

  @override
  ConsumerState<HostedComicDetail> createState() => _HostedComicDetailState();
}

class _HostedComicDetailState extends ConsumerState<HostedComicDetail> {
  Timer? _reconcileTimer;
  bool _reconcileScheduled = false;

  @override
  void dispose() {
    _reconcileTimer?.cancel();
    super.dispose();
  }

  void _scheduleReconcile() {
    if (_reconcileScheduled) return;
    _reconcileScheduled = true;
    _reconcileTimer = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      ref.invalidate(readerItemDetailProvider(widget.item.id));
    });
  }

  Future<bool> _retrySource(ComicSource source) async {
    try {
      final ok = await ref
          .read(readerComicServiceProvider)
          .retrySource(widget.item.id, source.id);
      if (ok && mounted) {
        ref.invalidate(comicManifestMonitorProvider(widget.item.id));
      }
      return ok;
    } on Object catch (error) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        showOmniFeedback(
          context,
          l10n.readerOperationFailedError(
            describeUserFacingError(error, l10n: l10n).displayMessage,
          ),
          severity: OmniFeedbackSeverity.error,
        );
      }
      return false;
    }
  }

  Future<bool> _deleteSource(ComicSource source) async {
    try {
      await ref
          .read(readerComicServiceProvider)
          .deleteSource(widget.item.id, source.id);
      if (!mounted) return true;
      ref.invalidate(comicManifestMonitorProvider(widget.item.id));
      ref.invalidate(readerItemDetailProvider(widget.item.id));
      await ref.read(comicManifestMonitorProvider(widget.item.id).future);
      return true;
    } on Exception {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = comicManifestMonitorProvider(widget.item.id);
    final monitor = ref.watch(provider);
    ref.listen(provider, (previous, next) {
      final manifest = next.asData?.value.manifest;
      final terminal =
          manifest != null &&
          manifest.importStatus != ReaderImportStatus.pending &&
          manifest.importStatus != ReaderImportStatus.parsing;
      if (terminal && widget.item.isParsing) _scheduleReconcile();
    });
    final manifest = monitor.asData?.value.manifest;
    final hasError =
        monitor.hasError || monitor.asData?.value.refreshError != null;
    Widget wrapFallback(Widget child) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SafeArea(
            bottom: false,
            child: ReaderDetailHeader(
              title: widget.item.title,
              onBack: widget.onBack,
            ),
          ),
          Expanded(child: child),
        ],
      );
    }

    if (manifest == null && !hasError) {
      return wrapFallback(const Center(child: AppLoading()));
    }
    if (manifest == null) {
      final l10n = AppLocalizations.of(context);
      final errorMessage =
          monitor.hasError
              ? describeUserFacingError(
                monitor.error!,
                l10n: l10n,
              ).displayMessage
              : l10n.readerRefreshFailed;
      return wrapFallback(
        AppErrorView(
          message: errorMessage,
          onRetry: () => ref.invalidate(provider),
        ),
      );
    }
    final terminal =
        manifest.importStatus != ReaderImportStatus.pending &&
        manifest.importStatus != ReaderImportStatus.parsing;
    if (terminal && widget.item.isParsing) _scheduleReconcile();
    final canManageSources = ref.watch(mediaWriteCapabilityProvider);

    return BookDetailSpace(
      itemId: widget.item.id,
      bookshelfBusy: widget.bookshelfBusy,
      bookshelfAdded: widget.item.addedToBookshelf,
      onToggleBookshelf: widget.onToggleBookshelf,
      onBack: widget.onBack,
      onOpenMore: widget.onOpenMore,
      onReadChapter: (chapterId, {required resume, int? charOffset}) {
        context.push(
          comicReaderRoute(
            widget.item.id,
            catalogNodeId: chapterId.isEmpty ? null : chapterId,
          ),
        );
      },
      comicManifest: manifest,
      comicParseProgress: manifest.parseTask?.progress,
      onRetryComicSource: canManageSources ? _retrySource : null,
      onDeleteComicSource: canManageSources ? _deleteSource : null,
      onReadOverride:
          manifest.pages.isEmpty
              ? null
              : () => context.push(comicReaderRoute(widget.item.id)),
      onStartFromBeginning:
          manifest.pages.isEmpty
              ? null
              : () => context.push(
                '${comicReaderRoute(widget.item.id)}?fromStart=1',
              ),
      hasProgressOverride:
          (widget.progress?.progressPercent ??
              widget.item.progressPercent ??
              0) >
          0,
    );
  }
}
