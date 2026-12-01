part of 'file_browser_page.dart';

enum _FileMoreSectionGroup {
  files,
  sharing,
  transfer,
  storage;

  String labelOf(AppLocalizations l10n) {
    return switch (this) {
      _FileMoreSectionGroup.files => l10n.filesGroupFiles,
      _FileMoreSectionGroup.sharing => l10n.filesGroupSharing,
      _FileMoreSectionGroup.transfer => l10n.filesGroupTransfer,
      _FileMoreSectionGroup.storage => l10n.filesGroupStorage,
    };
  }
}

const _fileMoreSectionGroups =
    <_FileMoreSectionGroup, List<FileManagerSection>>{
      _FileMoreSectionGroup.files: [
        FileManagerSection.allFiles,
        FileManagerSection.recent,
        FileManagerSection.favorites,
        FileManagerSection.recycleBin,
      ],
      // shareManagement 已并入 myShares（页内“我的/全部”作用域切换）。
      _FileMoreSectionGroup.sharing: [
        FileManagerSection.sharedWithMe,
        FileManagerSection.myShares,
      ],
      _FileMoreSectionGroup.transfer: [FileManagerSection.uploadQueue],
      _FileMoreSectionGroup.storage: [
        FileManagerSection.externalStorage,
        FileManagerSection.importTasks,
      ],
    };

const _superAdminOnlySections = <FileManagerSection>{
  FileManagerSection.externalStorage,
  FileManagerSection.importTasks,
};

abstract final class FilesInspectorAdaptive {
  /// 仅文件列表分区提供检视：传输/分享/存储等子页没有可检视的
  /// FileNode，贴底抽屉只会挤占空间。
  static bool sectionHasFileList(FileManagerSection section) {
    return switch (section) {
      FileManagerSection.allFiles ||
      FileManagerSection.sharedSpace ||
      FileManagerSection.recent ||
      FileManagerSection.favorites ||
      FileManagerSection.recycleBin ||
      FileManagerSection.storageStats => true,
      _ => false,
    };
  }
}

extension FileManagerSectionMeta on FileManagerSection {
  String labelOf(AppLocalizations l10n) {
    return switch (this) {
      FileManagerSection.allFiles => l10n.filesAllFiles,
      FileManagerSection.recent => l10n.filesRecent,
      FileManagerSection.favorites => l10n.filesFavorites,
      FileManagerSection.recycleBin => l10n.filesRecycleBin,
      FileManagerSection.sharedSpace => l10n.filesSharedSpace,
      FileManagerSection.sharedWithMe => l10n.filesSharedWithMe,
      FileManagerSection.myShares => l10n.filesMyShares,
      FileManagerSection.shareManagement => l10n.filesShareManagement,
      FileManagerSection.storageStats => l10n.filesStorageStats,
      FileManagerSection.uploadQueue => l10n.filesUploadQueue,
      FileManagerSection.externalStorage => l10n.filesExternalStorage,
      FileManagerSection.importTasks => l10n.filesImportTasks,
    };
  }

  /// 样例 FeaturePage 承载的三个次级分区：页头给 `.feature-hero` 身份块，
  /// 而不是 FolderView 的三档分段。
  bool get isSampleFeaturePage {
    return switch (this) {
      FileManagerSection.recent ||
      FileManagerSection.favorites ||
      FileManagerSection.sharedWithMe => true,
      _ => false,
    };
  }

  /// `.feature-hero-icon` 舱内图标，与样例 featureMeta 各页给的那枚同源。
  /// 只在 [isSampleFeaturePage] 为真时读取。
  OmniIconsData get featureHeroIcon {
    return switch (this) {
      FileManagerSection.recent => OmniIcons.clock,
      FileManagerSection.favorites => OmniIcons.heart,
      FileManagerSection.sharedWithMe => OmniIcons.share,
      _ => OmniIcons.download,
    };
  }

  String descriptionOf(AppLocalizations l10n) {
    return switch (this) {
      FileManagerSection.allFiles => l10n.filesAllFilesDesc,
      FileManagerSection.recent => l10n.filesRecentDesc,
      FileManagerSection.favorites => l10n.filesFavoritesDesc,
      FileManagerSection.recycleBin => l10n.filesRecycleBinDesc,
      FileManagerSection.sharedSpace => l10n.filesSharedSpaceDesc,
      FileManagerSection.sharedWithMe => l10n.filesSharedWithMeDesc,
      FileManagerSection.myShares => l10n.filesMySharesDesc,
      FileManagerSection.shareManagement => l10n.filesShareManagementDesc,
      FileManagerSection.storageStats => l10n.filesStorageStatsDesc,
      FileManagerSection.uploadQueue => l10n.filesUploadQueueDesc,
      FileManagerSection.externalStorage => l10n.filesExternalStorageDesc,
      FileManagerSection.importTasks => l10n.filesImportTasksDesc,
    };
  }

  IconData get icon {
    return switch (this) {
      FileManagerSection.allFiles => Icons.folder_open_outlined,
      FileManagerSection.recent => Icons.history_rounded,
      FileManagerSection.favorites => Icons.star_border_rounded,
      FileManagerSection.recycleBin => Icons.delete_outline_rounded,
      FileManagerSection.sharedSpace => Icons.workspaces_outlined,
      FileManagerSection.sharedWithMe => Icons.group_outlined,
      FileManagerSection.myShares => Icons.ios_share_rounded,
      FileManagerSection.shareManagement => Icons.link_rounded,
      FileManagerSection.storageStats => Icons.pie_chart_outline_rounded,
      FileManagerSection.uploadQueue => Icons.cloud_upload_outlined,
      FileManagerSection.externalStorage => Icons.cloud_queue_rounded,
      FileManagerSection.importTasks => Icons.cloud_download_rounded,
    };
  }
}

extension FileBrowserFileCategoryMeta on FileBrowserFileCategory {
  String labelOf(AppLocalizations l10n) {
    return switch (this) {
      FileBrowserFileCategory.all => l10n.filesCategoryAll,
      FileBrowserFileCategory.folders => l10n.filesCategoryFolder,
      FileBrowserFileCategory.image => l10n.filesCategoryImage,
      FileBrowserFileCategory.video => l10n.filesCategoryVideo,
      FileBrowserFileCategory.audio => l10n.filesCategoryAudio,
      FileBrowserFileCategory.document => l10n.filesCategoryDocument,
      FileBrowserFileCategory.novel => l10n.filesCategoryNovel,
      FileBrowserFileCategory.comic => l10n.filesCategoryComic,
      FileBrowserFileCategory.archive => l10n.filesCategoryArchive,
      FileBrowserFileCategory.other => l10n.filesCategoryOther,
    };
  }

  IconData get icon {
    return switch (this) {
      FileBrowserFileCategory.all => Icons.all_inclusive_rounded,
      FileBrowserFileCategory.folders => Icons.folder_outlined,
      FileBrowserFileCategory.image => Icons.image_outlined,
      FileBrowserFileCategory.video => Icons.movie_outlined,
      FileBrowserFileCategory.audio => Icons.library_music_outlined,
      FileBrowserFileCategory.document => Icons.description_outlined,
      FileBrowserFileCategory.novel => Icons.menu_book_outlined,
      FileBrowserFileCategory.comic => Icons.auto_stories_outlined,
      FileBrowserFileCategory.archive => Icons.inventory_2_outlined,
      FileBrowserFileCategory.other => Icons.category_outlined,
    };
  }
}

/// 按目录标记、MIME 或文件扩展名匹配托管态文件图标。
OmniIconsData _fileGlyphForName(
  String name, {
  bool isDir = false,
  String? mimeType,
}) {
  if (isDir) {
    return OmniIcons.folder;
  }
  final mime = mimeType?.toLowerCase() ?? '';
  if (mime.startsWith('image/')) {
    return OmniIcons.image;
  }
  if (mime.startsWith('video/')) {
    return OmniIcons.film;
  }
  if (mime.startsWith('audio/')) {
    return OmniIcons.music;
  }
  final dot = name.lastIndexOf('.');
  final ext = dot >= 0 ? name.substring(dot + 1).toLowerCase() : '';
  return switch (ext) {
    'jpg' ||
    'jpeg' ||
    'png' ||
    'gif' ||
    'webp' ||
    'heic' ||
    'heif' ||
    'bmp' ||
    'svg' ||
    'avif' => OmniIcons.image,
    'mp4' ||
    'mov' ||
    'mkv' ||
    'avi' ||
    'webm' ||
    'm4v' ||
    'flv' ||
    'ts' ||
    'wmv' => OmniIcons.film,
    'mp3' ||
    'flac' ||
    'wav' ||
    'aac' ||
    'ogg' ||
    'm4a' ||
    'opus' ||
    'wma' => OmniIcons.music,
    'zip' || 'rar' || '7z' || 'tar' || 'gz' || 'bz2' || 'xz' => OmniIcons.grid,
    _ => OmniIcons.book,
  };
}

/// 外部存储 provider 枚举本地化展示。
String _externalProviderLabel(AppLocalizations l10n, String provider) {
  return switch (provider.toUpperCase()) {
    'S3' => l10n.filesS3Compatible,
    'WEBDAV' => 'WebDAV',
    'ONEDRIVE' => 'OneDrive',
    'GDRIVE' || 'GOOGLE_DRIVE' => 'Google Drive',
    'DROPBOX' => 'Dropbox',
    _ => provider,
  };
}
