package com.omninest.modules.video.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import java.nio.charset.StandardCharsets;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

/**
 * 实时播放允许的输入容器与对应 demuxer。
 *
 * <p>直播链路仍把预签名 HTTP 地址直接交给 ffmpeg（拖动进度条需要 Range 读取，无法整片落盘），
 * 因此不能让 ffmpeg 自行探测容器：HLS/DASH/播放列表等容器会继续解析文件内嵌的远程地址，
 * 后端容器同时有内网和公网出口。这里按扫描阶段已落库的 ffprobe 容器名强制指定 demuxer，
 * 未知或可内嵌引用的容器直接拒绝，不再进入自动探测。</p>
 *
 * @author OmniNest
 */
public final class VideoLiveInputFormats {

    private static final Map<String, String> DEMUXERS = Map.ofEntries(
            Map.entry("mov", "mov"),
            Map.entry("mp4", "mov"),
            Map.entry("m4a", "mov"),
            Map.entry("3gp", "mov"),
            Map.entry("3g2", "mov"),
            Map.entry("mj2", "mov"),
            Map.entry("matroska", "matroska"),
            Map.entry("webm", "matroska"),
            Map.entry("mpegts", "mpegts"),
            Map.entry("avi", "avi"),
            Map.entry("flv", "flv"),
            Map.entry("mpeg", "mpeg"),
            Map.entry("mpegps", "mpeg"),
            Map.entry("mpegvideo", "mpeg"),
            Map.entry("ogg", "ogg"),
            Map.entry("asf", "asf"),
            Map.entry("rm", "rm"),
            Map.entry("mxf", "mxf"),
            Map.entry("dv", "dv"),
            Map.entry("nut", "nut"),
            Map.entry("swf", "swf"),
            Map.entry("h264", "h264"),
            Map.entry("hevc", "hevc")
    );

    /**
     * 可引用外部资源的容器：即使同一 format_name 里混有普通容器名也必须拒绝。
     */
    private static final Set<String> EXTERNAL_REFERENCE_CONTAINERS = Set.of(
            "hls", "applehttp", "dash", "concat", "image2", "image2pipe", "ffconcat"
    );

    /** 未探测视频按文件名扩展名反推安全解封装器的受控白名单（配合头部魔数校验共同防 SSRF/LFI）。 */
    private static final Map<String, String> EXTENSION_DEMUXERS = Map.ofEntries(
            Map.entry("mp4", "mov"),
            Map.entry("m4v", "mov"),
            Map.entry("mov", "mov"),
            Map.entry("3gp", "mov"),
            Map.entry("3g2", "mov"),
            Map.entry("mj2", "mov"),
            Map.entry("mkv", "matroska"),
            Map.entry("webm", "matroska"),
            Map.entry("ts", "mpegts"),
            Map.entry("m2ts", "mpegts"),
            Map.entry("mts", "mpegts"),
            Map.entry("m2t", "mpegts"),
            Map.entry("avi", "avi"),
            Map.entry("flv", "flv"),
            Map.entry("f4v", "flv"),
            Map.entry("mpg", "mpeg"),
            Map.entry("mpeg", "mpeg"),
            Map.entry("m2v", "mpeg"),
            Map.entry("vob", "mpeg"),
            Map.entry("ogg", "ogg"),
            Map.entry("ogv", "ogg"),
            Map.entry("wmv", "asf"),
            Map.entry("asf", "asf"),
            Map.entry("rm", "rm"),
            Map.entry("rmvb", "rm"),
            Map.entry("mxf", "mxf"),
            Map.entry("dv", "dv"),
            Map.entry("nut", "nut")
    );

    private static final Map<String, String> MIME_DEMUXERS = Map.ofEntries(
            Map.entry("video/mp4", "mov"),
            Map.entry("video/quicktime", "mov"),
            Map.entry("video/x-m4v", "mov"),
            Map.entry("video/3gpp", "mov"),
            Map.entry("video/3gpp2", "mov"),
            Map.entry("video/x-matroska", "matroska"),
            Map.entry("video/matroska", "matroska"),
            Map.entry("video/webm", "matroska"),
            Map.entry("video/mp2t", "mpegts"),
            Map.entry("video/x-msvideo", "avi"),
            Map.entry("video/avi", "avi"),
            Map.entry("video/x-flv", "flv"),
            Map.entry("video/mpeg", "mpeg"),
            Map.entry("video/ogg", "ogg"),
            Map.entry("video/x-ms-wmv", "asf"),
            Map.entry("video/x-ms-asf", "asf")
    );

    private static final Set<String> FORBIDDEN_EXTENSIONS = Set.of(
            "m3u", "m3u8", "mpd", "txt", "xml", "ffconcat", "concat", "pls", "xspf", "asx", "smil", "html", "htm", "json"
    );

    public static final int HEADER_SNIFF_BYTES = 512;

    /**
     * 文本播放列表与拼接脚本魔数特征：禁止送入本地 ffprobe/ffmpeg 自动探测，
     * 避免恶意伪装成 .mp4/.mkv 的文件触发 file:// 或远程协议 SSRF/LFI。
     */
    private static final Set<String> FORBIDDEN_PLAYLIST_PREFIXES = Set.of(
            "#extm3u",
            "#ext-x-",
            "ffconcat",
            "<mpd",
            "<?xml",
            "<!doctype",
            "[playlist]"
    );

    private VideoLiveInputFormats() {
    }

    /**
     * 校验输入文件头部字节，拒绝伪装成视频的播放列表或外部引用脚本进入 ffprobe/ffmpeg。
     * 保持纯字节输入，避免在非允许列表类中引入 java.nio.file.Path/Files。
     *
     * @param buffer 文件头部字节缓冲
     * @param read 实际读取字节数
     */
    public static void rejectPlaylistHeader(byte[] buffer, int read) {
        if (buffer == null || read <= 0) {
            return;
        }
        String head = new String(buffer, 0, Math.min(read, buffer.length), StandardCharsets.UTF_8)
                .replace("\uFEFF", "")
                .trim()
                .toLowerCase(Locale.ROOT);
        for (String prefix : FORBIDDEN_PLAYLIST_PREFIXES) {
            if (head.startsWith(prefix)) {
                throw new BusinessException(
                        ErrorCode.MEDIA_FORMAT_UNSUPPORTED,
                        "拒绝将播放列表或外部引用脚本作为视频输入处理"
                );
            }
        }
        if (head.contains("ffconcat version")
                || head.contains("#ext-x-media")
                || head.contains("#extinf:")
                || (head.contains("file '") && head.contains("file://"))) {
            throw new BusinessException(
                    ErrorCode.MEDIA_FORMAT_UNSUPPORTED,
                    "拒绝将播放列表或外部引用脚本作为视频输入处理"
            );
        }
    }

    /**
     * 解析容器名对应的 demuxer。
     *
     * @param containerFormat ffprobe 返回的 format_name，可能是逗号分隔的候选列表
     * @return 可安全自动探测的 demuxer 名称
     */
    static String requireDemuxer(String containerFormat) {
        if (containerFormat == null || containerFormat.isBlank()) {
            throw unsupported();
        }
        String[] tokens = containerFormat.toLowerCase(Locale.ROOT).split(",");
        for (String token : tokens) {
            String normalized = token.trim();
            if (EXTERNAL_REFERENCE_CONTAINERS.contains(normalized)) {
                throw unsupported();
            }
        }
        for (String token : tokens) {
            String demuxer = DEMUXERS.get(token.trim());
            if (demuxer != null) {
                return demuxer;
            }
        }
        throw unsupported();
    }

    /**
     * 仅用于尚未执行 ffprobe（{@code containerFormat == null}）的历史视频条目：
     * 按文件名扩展名与 MIME 白名单反推强制 demuxer；调用方仍必须先通过
     * {@link #rejectPlaylistHeader(byte[], int)} 校验文件真实头部字节。
     *
     * @param fileName 原始文件名
     * @param mimeType 文件节点记录的 MIME 类型
     * @return 可显式传给 ffmpeg {@code -f} 的安全 demuxer
     */
    public static String requireDemuxerFromFileHint(String fileName, String mimeType) {
        String normalizedMime = normalizeMimeType(mimeType);
        if (isForbiddenMime(normalizedMime)) {
            throw unsupported();
        }
        String ext = extractExtension(fileName);
        if (ext != null) {
            if (FORBIDDEN_EXTENSIONS.contains(ext)) {
                throw unsupported();
            }
            String byExt = EXTENSION_DEMUXERS.get(ext);
            if (byExt != null) {
                return byExt;
            }
        }
        if (normalizedMime != null) {
            String byMime = MIME_DEMUXERS.get(normalizedMime);
            if (byMime != null) {
                return byMime;
            }
        }
        throw unsupported();
    }

    private static String extractExtension(String fileName) {
        if (fileName == null || fileName.isBlank()) {
            return null;
        }
        String trimmed = fileName.trim();
        int slash = Math.max(trimmed.lastIndexOf('/'), trimmed.lastIndexOf('\\'));
        String base = slash >= 0 ? trimmed.substring(slash + 1) : trimmed;
        int dot = base.lastIndexOf('.');
        if (dot <= 0 || dot >= base.length() - 1) {
            return null;
        }
        return base.substring(dot + 1).toLowerCase(Locale.ROOT);
    }

    private static String normalizeMimeType(String mimeType) {
        if (mimeType == null || mimeType.isBlank()) {
            return null;
        }
        String normalized = mimeType.trim().toLowerCase(Locale.ROOT);
        int semicolon = normalized.indexOf(';');
        return semicolon > 0 ? normalized.substring(0, semicolon).trim() : normalized;
    }

    private static boolean isForbiddenMime(String normalizedMime) {
        if (normalizedMime == null) {
            return false;
        }
        return normalizedMime.startsWith("text/")
                || normalizedMime.contains("mpegurl")
                || normalizedMime.contains("dash")
                || normalizedMime.contains("playlist")
                || normalizedMime.contains("xml");
    }

    private static BusinessException unsupported() {
        return new BusinessException(ErrorCode.MEDIA_FORMAT_UNSUPPORTED, "该媒体容器不支持安全流式播放");
    }
}
