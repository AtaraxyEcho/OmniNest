/// 文件预览类型分类。
enum FilePreviewType { image, video, audio, text, pdf, unsupported }

const _imageExtensions = <String>{
  'jpg',
  'jpeg',
  'png',
  'gif',
  'webp',
  'bmp',
  'heic',
  'heif',
  'avif',
};

const _videoExtensions = <String>{
  'mp4',
  'm4v',
  'mov',
  'mkv',
  'webm',
  'avi',
  'wmv',
  'flv',
  'ts',
  'm2ts',
  '3gp',
};

const _audioExtensions = <String>{
  'mp3',
  'flac',
  'wav',
  'aac',
  'm4a',
  'ogg',
  'opus',
  'wma',
  'aiff',
};

const _textExtensions = <String>{
  'txt',
  'md',
  'markdown',
  'json',
  'xml',
  'yaml',
  'yml',
  'csv',
  'log',
  'srt',
  'vtt',
  'ass',
  'ini',
  'conf',
  'toml',
  'sh',
  'dart',
  'java',
  'py',
  'js',
  'css',
  'sql',
};

/// 根据 MIME 类型和文件名扩展名判断预览类型。
///
/// 外部云盘与 S3 经常返回空 MIME 或 `application/octet-stream`，此时按文件名后缀回退，
/// 确保 PDF、文本、图片、音视频直览与受管网盘保持一致体验。
FilePreviewType classifyForPreview(String? mimeType, String fileName) {
  final normalizedMime = mimeType?.trim().toLowerCase();
  if (normalizedMime != null &&
      normalizedMime.isNotEmpty &&
      normalizedMime != 'application/octet-stream') {
    if (normalizedMime.startsWith('image/')) return FilePreviewType.image;
    if (normalizedMime.startsWith('video/')) return FilePreviewType.video;
    if (normalizedMime.startsWith('audio/')) return FilePreviewType.audio;
    if (normalizedMime.startsWith('text/') ||
        normalizedMime == 'application/json' ||
        normalizedMime == 'application/xml' ||
        normalizedMime == 'application/javascript' ||
        normalizedMime == 'application/typescript') {
      return FilePreviewType.text;
    }
    if (normalizedMime == 'application/pdf') return FilePreviewType.pdf;
  }

  final dot = fileName.lastIndexOf('.');
  if (dot < 0 || dot == fileName.length - 1) {
    return FilePreviewType.unsupported;
  }
  final ext = fileName.substring(dot + 1).trim().toLowerCase();
  if (_imageExtensions.contains(ext)) return FilePreviewType.image;
  if (_videoExtensions.contains(ext)) return FilePreviewType.video;
  if (_audioExtensions.contains(ext)) return FilePreviewType.audio;
  if (_textExtensions.contains(ext)) return FilePreviewType.text;
  if (ext == 'pdf') return FilePreviewType.pdf;
  return FilePreviewType.unsupported;
}
