part of 'reader_metadata_edit_page.dart';

extension _ReaderMetadataCover on _ReaderMetadataEditPageState {
  Widget _buildCoverSection(ReaderItem item) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Column(
        children: [
          Container(
            width: 160,
            height: 224,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: context.env.surfaceRaised,
              border: Border.all(
                color: context.env.line10.withValues(alpha: 0.3),
              ),
            ),
            child:
                item.hasCover
                    ? AuthCoverImage(
                      itemId: item.id,
                      coverUrl: item.coverUrl,
                      thumbnailWidth: 600,
                      fit: BoxFit.cover,
                      fallback: _coverPlaceholder(),
                    )
                    : _coverPlaceholder(),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _pickFromFiles,
                icon: const Icon(Icons.folder_open_rounded, size: 18),
                label: Text(l10n.readerSelectFromFile),
                style: OutlinedButton.styleFrom(
                  foregroundColor: context.env.ink,
                  side: BorderSide(
                    color: context.env.line10.withValues(alpha: 0.4),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: _pickAndUpload,
                icon: const Icon(Icons.upload_rounded, size: 18),
                label: Text(l10n.readerUploadCover),
                style: OutlinedButton.styleFrom(
                  foregroundColor: context.env.ink,
                  side: BorderSide(
                    color: context.env.line10.withValues(alpha: 0.4),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _coverPlaceholder() {
    return Center(
      child: Icon(
        Icons.image_outlined,
        size: 48,
        color: context.env.inkMuted.withValues(alpha: 0.4),
      ),
    );
  }

  Future<void> _pickFromFiles() async {
    // 弹出文件选择对话框，列出托管存储中的图片文件。
    try {
      final candidates =
          await ref
              .read(readerCenterControllerProvider.notifier)
              .coverCandidates();
      if (!mounted) {
        return;
      }
      if (candidates.isEmpty) {
        final l10n = AppLocalizations.of(context);
        showReaderSnackBar(context, l10n.readerNoImageFiles);
        return;
      }
      final ambience = MobileSheetAmbience.capture(context);
      final selected = await showModalBottomSheet<ReaderCoverCandidate>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        barrierColor: context.env.modalScrim,
        builder:
            (sheetContext) => MobileSheetSemantics(
              child: ambience.wrap(
                ReaderCoverFilePickerDialog(
                  files: candidates,
                  title: AppLocalizations.of(context).readerSelectCoverImage,
                ),
              ),
            ),
      );
      if (selected == null || !mounted) return;
      final fileNodeId = selected.fileNodeId;
      if (fileNodeId.isEmpty) return;
      await ref
          .read(readerCenterControllerProvider.notifier)
          .setCoverFromFile(itemId: widget.itemId, fileNodeId: fileNodeId);
      if (!mounted) {
        return;
      }
      // 新封面上传后旧字节缓存必须同步失效，否则 LRU 会继续命中旧图。
      ReaderCoverByteCache.remove(widget.itemId);
      ref.invalidate(coverBytesProvider(widget.itemId));
      ref.invalidate(readerItemDetailProvider(widget.itemId));
      _coverImageUrlCtrl.clear();
      final l10n = AppLocalizations.of(context);
      showReaderSnackBar(context, l10n.readerCoverUpdated);
    } on Exception catch (e) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        showReaderSnackBar(
          context,
          describeUserFacingError(e, l10n: l10n).displayMessage,
        );
      }
    }
  }

  Future<void> _pickAndUpload() async {
    try {
      final result = await FilePick.pickFiles(
        allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
      );
      if (result.isEmpty) return;
      if (!mounted) {
        return;
      }
      final file = result.first;
      final length = await file.length();
      if (!mounted) {
        return;
      }
      if (length != null && length > FileSizeThresholds.readerCoverMaxBytes) {
        final l10n = AppLocalizations.of(context);
        showReaderSnackBar(context, l10n.readerCoverTooLarge);
        return;
      }
      final bytes = await file.readBytes();
      if (!mounted) {
        return;
      }
      if (bytes.isEmpty) return;
      await ref
          .read(readerCenterControllerProvider.notifier)
          .uploadCover(
            itemId: widget.itemId,
            // readBytes 已经返回 Uint8List，再包一层 fromList 只是白拷一份。
            imageBytes: bytes,
            fileName: file.name,
          );
      if (!mounted) {
        return;
      }
      // 新封面上传后旧字节缓存必须同步失效，否则 LRU 会继续命中旧图。
      ReaderCoverByteCache.remove(widget.itemId);
      ref.invalidate(coverBytesProvider(widget.itemId));
      ref.invalidate(readerItemDetailProvider(widget.itemId));
      _coverImageUrlCtrl.clear();
      final l10n = AppLocalizations.of(context);
      showReaderSnackBar(context, l10n.readerCoverUploaded);
    } on Exception catch (e) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        showReaderSnackBar(
          context,
          l10n.readerUploadFailed(
            describeUserFacingError(e, l10n: l10n).displayMessage,
          ),
        );
      }
    }
  }
}
