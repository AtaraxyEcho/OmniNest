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
}
