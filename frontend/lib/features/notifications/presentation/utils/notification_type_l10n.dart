import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/features/notifications/domain/notification_models.dart';

/// 通知类型 typeCode 到本地化标签的映射。
String notificationTypeLabel(String typeCode, AppLocalizations l10n) {
  return switch (typeCode) {
    'TASK_COMPLETED' => l10n.notificationTypeTaskCompleted,
    'TASK_FAILED' => l10n.notificationTypeTaskFailed,
    'SHARE_ACCESS' => l10n.notificationTypeShareAccess,
    'SYSTEM_MESSAGE' => l10n.notificationTypeSystemMessage,
    'MEDIA_SCRAPED' => l10n.notificationTypeMetadataScrape,
    'SHARE_ACCESSED' => l10n.notificationTypeShareVisited,
    'QUOTA_WARNING' => l10n.notificationTypeStorageWarning,
    'NEW_DEVICE_LOGIN' => l10n.notificationTypeNewDeviceLogin,
    'PASSWORD_CHANGED' => l10n.notificationTypePasswordChanged,
    'SECURITY_THREAT' => l10n.notificationTypeSecurityThreat,
    'SECURITY_SCAN_FAILED' => l10n.notificationTypeSecurityScanFailed,
    'MEDIA_AUTO_IMPORT_COMPLETED' => l10n.notificationTypeMediaImportCompleted,
    'MEDIA_AUTO_IMPORT_FAILED' => l10n.notificationTypeMediaImportFailed,
    _ => typeCode,
  };
}

/// 通知类型 typeCode 到图标的映射（覆盖具体码与语义前缀，避免全部退回通用铃铛）。
IconData notificationTypeIcon(String typeCode) {
  final exact = switch (typeCode) {
    'TASK_COMPLETED' => Icons.task_alt_outlined,
    'TASK_FAILED' => Icons.error_outline_rounded,
    'SHARE_ACCESS' || 'SHARE_ACCESSED' => Icons.share_outlined,
    'SYSTEM_MESSAGE' => Icons.info_outline_rounded,
    'MEDIA_SCRAPED' => Icons.movie_outlined,
    'QUOTA_WARNING' => Icons.cloud_outlined,
    'NEW_DEVICE_LOGIN' => Icons.shield_outlined,
    'PASSWORD_CHANGED' => Icons.lock_outline_rounded,
    'SECURITY_THREAT' => Icons.security_outlined,
    'SECURITY_SCAN_FAILED' => Icons.health_and_safety_outlined,
    'MEDIA_AUTO_IMPORT_COMPLETED' => Icons.download_done_rounded,
    'MEDIA_AUTO_IMPORT_FAILED' => Icons.error_outline_rounded,
    _ => null,
  };
  if (exact != null) {
    return exact;
  }
  final upper = typeCode.toUpperCase();
  if (upper.contains('FAIL') ||
      upper.contains('ERROR') ||
      upper.contains('THREAT')) {
    return Icons.error_outline_rounded;
  }
  if (upper.contains('MUSIC') ||
      upper.contains('AUDIO') ||
      upper.contains('TRACK')) {
    return Icons.music_note_rounded;
  }
  if (upper.contains('PHOTO') ||
      upper.contains('IMAGE') ||
      upper.contains('ALBUM')) {
    return Icons.photo_outlined;
  }
  if (upper.contains('VIDEO') ||
      upper.contains('MOVIE') ||
      upper.contains('MEDIA')) {
    return Icons.movie_outlined;
  }
  if (upper.contains('BOOK') ||
      upper.contains('READER') ||
      upper.contains('COMIC')) {
    return Icons.menu_book_outlined;
  }
  if (upper.contains('SHARE')) {
    return Icons.share_outlined;
  }
  if (upper.contains('LOGIN') ||
      upper.contains('PASSWORD') ||
      upper.contains('SECURITY') ||
      upper.contains('SESSION')) {
    return Icons.shield_outlined;
  }
  if (upper.contains('STORAGE') ||
      upper.contains('QUOTA') ||
      upper.contains('BACKUP') ||
      upper.contains('FILE') ||
      upper.contains('UPLOAD')) {
    return Icons.cloud_outlined;
  }
  if (upper.contains('TASK') ||
      upper.contains('SCAN') ||
      upper.contains('SYNC')) {
    return Icons.task_alt_outlined;
  }
  return Icons.notifications_none_rounded;
}

/// 结合通知元数据（文件名/媒体类型）与文案细化图标，避免自动导入和扫描完成清一色退回同一图标。
IconData notificationIconFor(NotificationDto notification) {
  final upper = notification.type.toUpperCase();
  if (upper.contains('FAIL') ||
      upper.contains('ERROR') ||
      upper.contains('THREAT')) {
    return notificationTypeIcon(notification.type);
  }
  final isGenericMediaOrTask =
      notification.type == 'MEDIA_AUTO_IMPORT_COMPLETED' ||
      notification.type == 'TASK_COMPLETED' ||
      upper.contains('IMPORT') ||
      upper.contains('SCAN');
  if (isGenericMediaOrTask) {
    final hint =
        [
          notification.metadata['mediaType']?.toString(),
          notification.metadata['module']?.toString(),
          notification.metadata['fileName']?.toString(),
          notification.metadata['filePath']?.toString(),
          notification.title,
          notification.message,
        ].whereType<String>().join(' ').toLowerCase();
    if (_audioExtOrKeyword.hasMatch(hint)) {
      return Icons.music_note_rounded;
    }
    if (_imageExtOrKeyword.hasMatch(hint)) {
      return Icons.photo_outlined;
    }
    if (_videoExtOrKeyword.hasMatch(hint)) {
      return Icons.movie_outlined;
    }
    if (_readerExtOrKeyword.hasMatch(hint)) {
      return Icons.menu_book_outlined;
    }
  }
  return notificationTypeIcon(notification.type);
}

final RegExp _audioExtOrKeyword = RegExp(
  r'\.(mp3|flac|wav|aac|m4a|ogg|opus|ape|wma)\b|music|audio|track|音乐|音频|歌曲',
);
final RegExp _imageExtOrKeyword = RegExp(
  r'\.(jpg|jpeg|png|webp|heic|heif|gif|bmp|raw|dng|avif)\b|screenshot|photo|image|album|照片|相册|图片',
);
final RegExp _videoExtOrKeyword = RegExp(
  r'\.(mp4|mkv|mov|avi|webm|m4v|ts|wmv)\b|video|movie|series|anime|影视|电影|视频|剧集|动漫|转码',
);
final RegExp _readerExtOrKeyword = RegExp(
  r'\.(epub|pdf|cbz|cbr|mobi|azw3|txt|fb2)\b|book|comic|reader|manga|kmoe|图书|漫画|阅读|电子书',
);

/// 通知类型 typeCode 到本地化描述的映射。
String? notificationTypeDescription(String typeCode, AppLocalizations l10n) {
  return switch (typeCode) {
    'TASK_COMPLETED' => l10n.notificationTypeTaskCompletedDesc,
    'TASK_FAILED' => l10n.notificationTypeTaskFailedDesc,
    'SHARE_ACCESS' => l10n.notificationTypeShareAccessDesc,
    'SYSTEM_MESSAGE' => l10n.notificationTypeSystemMessageDesc,
    'MEDIA_SCRAPED' => l10n.notificationTypeMetadataScrapeDesc,
    'SHARE_ACCESSED' => l10n.notificationTypeShareVisitedDesc,
    'QUOTA_WARNING' => l10n.notificationTypeStorageWarningDesc,
    'NEW_DEVICE_LOGIN' => l10n.notificationTypeNewDeviceLoginDesc,
    'PASSWORD_CHANGED' => l10n.notificationTypePasswordChangedDesc,
    'SECURITY_THREAT' => l10n.notificationTypeSecurityThreatDesc,
    'SECURITY_SCAN_FAILED' => l10n.notificationTypeSecurityScanFailedDesc,
    'MEDIA_AUTO_IMPORT_COMPLETED' =>
      l10n.notificationTypeMediaImportCompletedDesc,
    'MEDIA_AUTO_IMPORT_FAILED' => l10n.notificationTypeMediaImportFailedDesc,
    _ => null,
  };
}

/// 语义通知（后端只落类型与元数据、不落文案）的展示文案合成。
///
/// 返回 null 表示该通知不属于可合成类型，调用方回退到 title/message
/// 或既有占位逻辑。
String? synthesizedNotificationText(
  NotificationDto notification,
  AppLocalizations l10n,
) {
  if (notification.title?.isNotEmpty == true ||
      notification.message?.isNotEmpty == true) {
    return null;
  }
  final fileName = notification.metadata['fileName']?.toString();
  final hasName = fileName != null && fileName.isNotEmpty;
  return switch (notification.type) {
    'MEDIA_AUTO_IMPORT_COMPLETED' =>
      hasName
          ? l10n.notificationMediaImportCompletedWithName(fileName)
          : l10n.notificationMediaImportCompleted,
    'MEDIA_AUTO_IMPORT_FAILED' =>
      hasName
          ? l10n.notificationMediaImportFailedWithName(fileName)
          : l10n.notificationMediaImportFailed,
    _ => null,
  };
}
