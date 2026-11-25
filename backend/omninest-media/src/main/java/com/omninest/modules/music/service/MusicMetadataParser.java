package com.omninest.modules.music.service;

import com.omninest.modules.file.domain.NodeType;
import com.omninest.modules.file.dto.FileDescriptor;
import java.util.Locale;
import java.util.regex.Pattern;

/** 音乐扫描与导入共用的纯文件元数据解析。 */
final class MusicMetadataParser {

    private static final Pattern FILE_NAME_WITH_ALBUM =
            Pattern.compile("^(.+?)\\s*-\\s*(.+?)\\[(.+?)\\]$");
    private static final Pattern FILE_NAME_WITH_ARTIST = Pattern.compile("^(.+?)\\s+-\\s+(.+)$");

    private MusicMetadataParser() {
    }

    static boolean isAudioFile(FileDescriptor file) {
        if (!NodeType.FILE.getValue().equals(file.nodeType())) {
            return false;
        }
        // 排除视频转码派生的音频文件（如 AC3→AAC 提取的 audio_only.aac）。
        if ("DERIVED".equals(file.sourceType())) {
            return false;
        }
        String mimeType = file.mimeType();
        if (mimeType != null && mimeType.toLowerCase(Locale.ROOT).startsWith("audio/")) {
            return true;
        }
        return switch (formatFromFileName(file.name())) {
            case "mp3", "flac", "aac", "m4a", "ogg", "opus", "wav", "wma", "ape", "aiff", "aif", "alac" -> true;
            default -> false;
        };
    }

    static boolean isLrcFile(FileDescriptor file) {
        return matchSidecarLyric(file) != null;
    }

    static SidecarLyricMatch matchSidecarLyric(FileDescriptor file) {
        if (file == null || !NodeType.FILE.getValue().equals(file.nodeType()) || file.name() == null) {
            return null;
        }
        String lowerName = file.name().trim().toLowerCase(Locale.ROOT);
        SidecarLyricKind kind;
        String suffix;
        if (lowerName.endsWith(".zh.lrc")) {
            kind = SidecarLyricKind.TRANSLATION;
            suffix = ".zh.lrc";
        } else if (lowerName.endsWith(".tlyric.lrc")) {
            kind = SidecarLyricKind.TRANSLATION;
            suffix = ".tlyric.lrc";
        } else if (lowerName.endsWith(".yrc")) {
            kind = SidecarLyricKind.WORDS;
            suffix = ".yrc";
        } else if (lowerName.endsWith(".elrc")) {
            kind = SidecarLyricKind.WORDS;
            suffix = ".elrc";
        } else if (lowerName.endsWith(".krc")) {
            kind = SidecarLyricKind.WORDS;
            suffix = ".krc";
        } else if (lowerName.endsWith(".lrc")) {
            kind = SidecarLyricKind.RAW;
            suffix = ".lrc";
        } else {
            return null;
        }
        String baseNameLower = lowerName.substring(0, lowerName.length() - suffix.length());
        if (baseNameLower.isEmpty()) {
            return null;
        }
        String normalizedPath = file.normalizedPath() == null
                ? ""
                : file.normalizedPath().toLowerCase(Locale.ROOT);
        String basePath = normalizedPath.endsWith(suffix)
                ? normalizedPath.substring(0, normalizedPath.length() - suffix.length())
                : basePathKey(file.normalizedPath());
        return new SidecarLyricMatch(kind, basePath, baseNameLower);
    }

    static String titleFromFileName(String fileName) {
        String name = fileName == null ? "Unknown Track" : fileName.trim();
        int dotIndex = name.lastIndexOf('.');
        return dotIndex <= 0 ? name : name.substring(0, dotIndex);
    }

    static String formatFromFileName(String fileName) {
        if (fileName == null) {
            return "";
        }
        int dotIndex = fileName.lastIndexOf('.');
        return dotIndex < 0 || dotIndex == fileName.length() - 1
                ? ""
                : fileName.substring(dotIndex + 1).toLowerCase(Locale.ROOT);
    }

    static String firstText(String first, String fallback) {
        return first == null || first.isBlank() ? fallback : first;
    }

    /** 从音频文件名解析 title/artist/album，作为无标签文件的元数据兜底。 */
    static MusicFileNameGuess parseFileName(String fileName) {
        if (fileName == null || fileName.isBlank()) {
            return MusicFileNameGuess.empty();
        }
        String name = titleFromFileName(fileName).trim();
        if (name.isEmpty()) {
            return MusicFileNameGuess.empty();
        }

        name = name.replaceFirst("^\\d{1,3}[.\\-_\\s]+", "").trim();

        var albumMatch = FILE_NAME_WITH_ALBUM.matcher(name);
        if (albumMatch.matches()) {
            return new MusicFileNameGuess(
                    cleanGuess(albumMatch.group(1)),
                    cleanGuess(albumMatch.group(2)),
                    cleanGuess(albumMatch.group(3))
            );
        }

        var artistMatch = FILE_NAME_WITH_ARTIST.matcher(name);
        if (artistMatch.matches()) {
            return new MusicFileNameGuess(
                    cleanGuess(artistMatch.group(1)),
                    cleanGuess(artistMatch.group(2)),
                    null
            );
        }

        return new MusicFileNameGuess(cleanGuess(name), null, null);
    }

    private static String cleanGuess(String value) {
        if (value == null) {
            return null;
        }
        String cleaned = value.trim();
        return cleaned.isEmpty() ? null : cleaned;
    }

    static Integer parseNullableInt(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        try {
            String trimmed = value.contains("/")
                    ? value.substring(0, value.indexOf('/')).trim()
                    : value.trim();
            return Integer.parseInt(trimmed);
        } catch (NumberFormatException exception) {
            return null;
        }
    }

    static boolean hasText(String value) {
        return value != null && !value.isBlank();
    }

    static String basePathKey(String path) {
        if (path == null || path.isBlank()) {
            return "";
        }
        String normalized = path.trim().toLowerCase(Locale.ROOT);
        int dotIndex = normalized.lastIndexOf('.');
        return dotIndex <= 0 ? normalized : normalized.substring(0, dotIndex);
    }

    enum SidecarLyricKind {
        RAW,
        TRANSLATION,
        WORDS
    }

    record SidecarLyricMatch(
            SidecarLyricKind kind,
            String basePathKey,
            String baseNameLower
    ) {
    }

    record SidecarLyricFiles(
            FileDescriptor rawFile,
            FileDescriptor translationFile,
            FileDescriptor wordsFile
    ) {
        static final SidecarLyricFiles EMPTY = new SidecarLyricFiles(null, null, null);

        SidecarLyricFiles merge(SidecarLyricKind kind, FileDescriptor file) {
            return switch (kind) {
                case RAW -> rawFile == null
                        ? new SidecarLyricFiles(file, translationFile, wordsFile)
                        : this;
                case TRANSLATION -> translationFile == null
                        ? new SidecarLyricFiles(rawFile, file, wordsFile)
                        : this;
                case WORDS -> wordsFile == null
                        ? new SidecarLyricFiles(rawFile, translationFile, file)
                        : this;
            };
        }
    }

    record MusicFileNameGuess(String title, String artistName, String albumTitle) {
        static MusicFileNameGuess empty() {
            return new MusicFileNameGuess(null, null, null);
        }
    }
}
