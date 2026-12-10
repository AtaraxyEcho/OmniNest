part of 'reader_metadata_edit_page.dart';

extension _ReaderMetadataCover on _ReaderMetadataEditPageState {
  Widget _buildCoverSection(ReaderItem item) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    // 对齐原型 `MetaFields.tsx` `MCover`：左侧 2:3 封面预览 + 右侧操作按钮列。
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: env.surfaceTint,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: env.line10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          GestureDetector(
            onTap: _pickAndUpload,
            child: Container(
              width: 84,
              height: 122,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: env.surfaceRaised,
                border: Border.all(color: env.line12),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (item.hasCover)
                    AuthCoverImage(
                      itemId: item.id,
                      coverUrl: item.coverUrl,
                      thumbnailWidth: 400,
                      fit: BoxFit.cover,
                      fallback: ReaderBookCover(
                        item: item,
                        size: ReaderCoverSize.grid,
                      ),
                    )
                  else
                    ReaderBookCover(
                      item: item,
                      size: ReaderCoverSize.grid,
                    ),
                  Positioned(
                    right: 5,
                    bottom: 5,
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.64),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.camera_alt_outlined,
                        size: 13,
                        color: MobileEnvPalette.dark.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton.tonalIcon(
                  onPressed: _pickAndUpload,
                  icon: Icon(
                    Icons.upload_rounded,
                    size: 16,
                    color: env.accentInk,
                  ),
                  label: Text(
                    l10n.readerUploadCover,
                    style: TextStyle(
                      fontSize: AppTypography.bodySmall,
                      color: env.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: env.surfaceRaised,
                    minimumSize: const Size.fromHeight(40),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: env.line12),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _pickFromFiles,
                  icon: Icon(
                    Icons.folder_open_rounded,
                    size: 16,
                    color: env.inkMuted,
                  ),
                  label: Text(
                    l10n.readerSelectFromFile,
                    style: TextStyle(
                      fontSize: AppTypography.bodySmall,
                      color: env.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: env.ink,
                    minimumSize: const Size.fromHeight(40),
                    side: BorderSide(color: env.line12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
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
      final selected = await showMobileModalSheet<ReaderCoverCandidate>(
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
