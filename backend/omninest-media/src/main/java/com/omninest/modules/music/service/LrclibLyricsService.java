package com.omninest.modules.music.service;

import com.omninest.common.json.JsonSupport;
import com.omninest.common.security.BoundedHttpResponses;
import com.omninest.common.security.OutboundEndpointRules;
import com.omninest.common.security.SafeUrlValidator;
import java.io.IOException;
import java.io.InputStream;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Locale;
import java.util.Map;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;
import tools.jackson.databind.JsonNode;

/**
 * LRCLIB 歌词搜索服务。
 *
 * <p>LRCLIB (lrclib.net) 是开源免费同步歌词 API，无需 API Key；支持传入歌名、艺人、专辑名
 * 与音频时长做精确匹配，命中失败时自动回退模糊检索并按同步歌词与时长贴合度择优。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Component
public class LrclibLyricsService {
    private static final String DEFAULT_BASE_URL = "https://lrclib.net/api";
    private static final Duration TIMEOUT = Duration.ofSeconds(15);
    private static final String USER_AGENT = "OmniNest/0.1.0 (https://github.com/omninest)";
    private static final int MAX_RESPONSE_BYTES = 2 * 1024 * 1024;

    private final SafeUrlValidator safeUrlValidator;
    private final MusicRuntimeConfigService configService;
    private final MusicOutboundHttpClient outboundHttpClient;

    private final HttpClient httpClient = HttpClient.newBuilder()
            .connectTimeout(TIMEOUT)
            .followRedirects(HttpClient.Redirect.NEVER)
            .build();

    /** 保留既有单参构造器，供单元测试直接实例化。 */
    public LrclibLyricsService(SafeUrlValidator safeUrlValidator) {
        this(safeUrlValidator, null, null);
    }

    @Autowired
    public LrclibLyricsService(
            SafeUrlValidator safeUrlValidator,
            MusicRuntimeConfigService configService,
            MusicOutboundHttpClient outboundHttpClient
    ) {
        this.safeUrlValidator = safeUrlValidator;
        this.configService = configService;
        this.outboundHttpClient = outboundHttpClient;
    }

    /** LRCLIB 歌词服务在配置中心是否已开启。 */
    public boolean isEnabled() {
        return configService == null || configService.lrclibEnabled();
    }

    /**
     * 搜索歌词（向后兼容旧签名，不带时长参数）。
     */
    public LyricsResult search(String artistName, String trackTitle, String albumName) {
        return search(artistName, trackTitle, albumName, null);
    }

    /**
     * 搜索歌词，支持传入音频时长（秒）以精确定位同步时间轴。
     *
     * @param artistName 艺术家名
     * @param trackTitle 曲目标题
     * @param albumName 专辑名（可选）
     * @param durationSeconds 曲目时长（秒，可选，用于防 Live/Remix 错位）
     * @return 最佳匹配的歌词结果，无匹配返回 {@code null}
     */
    public LyricsResult search(
            String artistName,
            String trackTitle,
            String albumName,
            Integer durationSeconds
    ) {
        if (configService != null && !configService.lrclibEnabled()) {
            return null;
        }
        if (isBlank(trackTitle)) {
            return null;
        }
        try {
            if (!isBlank(artistName)) {
                LyricsResult exact = searchExact(artistName, trackTitle, albumName, durationSeconds);
                if (exact != null) {
                    return exact;
                }
            }
            String fuzzyQuery = isBlank(artistName) ? trackTitle.trim() : (artistName.trim() + " " + trackTitle.trim());
            return searchFuzzy(fuzzyQuery, artistName, trackTitle, albumName, durationSeconds);
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            log.warn("LRCLIB 请求被中断");
            return null;
        } catch (IOException | RuntimeException ex) {
            log.warn("LRCLIB 请求异常: errorType={}", ex.getClass().getSimpleName());
            return null;
        }
    }

    private LyricsResult searchExact(
            String artistName,
            String trackTitle,
            String albumName,
            Integer durationSeconds
    ) throws IOException, InterruptedException {
        StringBuilder params = new StringBuilder();
        params.append("artist_name=").append(encode(artistName));
        params.append("&track_name=").append(encode(trackTitle));
        if (!isBlank(albumName)) {
            params.append("&album_name=").append(encode(albumName));
        }
        if (durationSeconds != null && durationSeconds > 0) {
            params.append("&duration=").append(durationSeconds);
        }
        JsonNode json = fetchJson("/get?" + params);
        if (json == null || !json.isObject()) {
            return null;
        }
        return parseResult(json);
    }

    private LyricsResult searchFuzzy(
            String query,
            String targetArtist,
            String targetTitle,
            String targetAlbum,
            Integer targetDuration
    ) throws IOException, InterruptedException {
        JsonNode results = fetchJson("/search?q=" + encode(query));
        if (results == null || !results.isArray() || results.isEmpty()) {
            return null;
        }
        LyricsResult best = null;
        int bestScore = Integer.MIN_VALUE;
        for (int index = 0; index < results.size(); index++) {
            JsonNode item = results.get(index);
            LyricsResult parsed = parseResult(item);
            if (parsed == null) {
                continue;
            }
            int score = scoreCandidate(item, parsed, targetArtist, targetTitle, targetAlbum, targetDuration);
            if (score > bestScore) {
                bestScore = score;
                best = parsed;
            }
        }
        return best;
    }

    private int scoreCandidate(
            JsonNode raw,
            LyricsResult parsed,
            String targetArtist,
            String targetTitle,
            String targetAlbum,
            Integer targetDuration
    ) {
        int score = 0;
        if (!isBlank(parsed.syncedLyrics())) {
            score += 40;
        }
        if (equalsNormalized(targetTitle, parsed.trackName())) {
            score += 30;
        } else if (containsNormalized(parsed.trackName(), targetTitle)) {
            score += 15;
        }
        if (equalsNormalized(targetArtist, parsed.artistName())) {
            score += 20;
        } else if (containsNormalized(parsed.artistName(), targetArtist)) {
            score += 10;
        }
        if (equalsNormalized(targetAlbum, parsed.albumName())) {
            score += 10;
        }
        if (targetDuration != null && targetDuration > 0 && raw.hasNonNull("duration")) {
            int candidateDuration = (int) Math.round(raw.path("duration").asDouble(0.0));
            if (candidateDuration > 0) {
                int diff = Math.abs(targetDuration - candidateDuration);
                if (diff <= 2) {
                    score += 25;
                } else if (diff <= 5) {
                    score += 16;
                } else if (diff <= 10) {
                    score += 6;
                } else if (diff > 20) {
                    score -= 18;
                }
            }
        }
        return score;
    }

    private LyricsResult parseResult(JsonNode json) {
        String plainLyrics = json.path("plainLyrics").asString(null);
        String syncedLyrics = json.path("syncedLyrics").asString(null);
        String trackName = json.path("trackName").asString(null);
        String artistName = json.path("artistName").asString(null);
        String albumName = json.path("albumName").asString(null);
        if (isBlank(plainLyrics) && isBlank(syncedLyrics)) {
            return null;
        }
        return new LyricsResult(plainLyrics, syncedLyrics, trackName, artistName, albumName);
    }

    /**
     * 拼出请求地址并按内置公网服务校验；基址是编译期常量，仍逐次复核以拒绝任何解析到受限地址的结果。
     */
    private URI safeUri(String path) {
        return OutboundEndpointRules.requirePublicEndpoint(URI.create(baseUrl() + path), safeUrlValidator);
    }

    private JsonNode fetchJson(String path) throws IOException, InterruptedException {
        if (outboundHttpClient != null) {
            String configuredBase = baseUrl();
            URI target = URI.create(configuredBase + path);
            return outboundHttpClient.getJson(configuredBase, target, Map.of("User-Agent", USER_AGENT));
        }
        HttpRequest request = HttpRequest.newBuilder(safeUri(path))
                .timeout(TIMEOUT)
                .header("User-Agent", USER_AGENT)
                .header("Accept", "application/json")
                .GET()
                .build();
        HttpResponse<InputStream> response = httpClient.send(request, HttpResponse.BodyHandlers.ofInputStream());
        if (response.statusCode() == 404) {
            closeQuietly(response.body());
            return null;
        }
        if (response.statusCode() < 200 || response.statusCode() >= 300) {
            closeQuietly(response.body());
            log.warn("LRCLIB 请求失败: status={}, path={}", response.statusCode(), path);
            return null;
        }
        return JsonSupport.readTree(BoundedHttpResponses.readUtf8(response, MAX_RESPONSE_BYTES));
    }

    private String baseUrl() {
        String configured = configService == null ? DEFAULT_BASE_URL : configService.lrclibBaseUrl();
        if (configured == null || configured.isBlank()) {
            return DEFAULT_BASE_URL;
        }
        return configured.endsWith("/") ? configured.substring(0, configured.length() - 1) : configured;
    }

    private void closeQuietly(InputStream body) {
        if (body == null) {
            return;
        }
        try {
            body.close();
        } catch (IOException ignored) {
            // 非 2xx 忽略响应体关闭错误。
        }
    }

    private boolean equalsNormalized(String left, String right) {
        String a = normalize(left);
        String b = normalize(right);
        return !a.isBlank() && a.equalsIgnoreCase(b);
    }

    private boolean containsNormalized(String container, String sub) {
        String a = normalize(container).toLowerCase(Locale.ROOT);
        String b = normalize(sub).toLowerCase(Locale.ROOT);
        return !a.isBlank() && !b.isBlank() && (a.contains(b) || b.contains(a));
    }

    private String normalize(String value) {
        return value == null ? "" : value.replaceAll("[\\p{Punct}]+", " ").replaceAll("\\s+", " ").trim();
    }

    private String encode(String value) {
        return URLEncoder.encode(value == null ? "" : value, StandardCharsets.UTF_8);
    }

    private boolean isBlank(String value) {
        return value == null || value.isBlank();
    }

    /**
     * 歌词搜索结果。
     *
     * @param plainLyrics  纯文本歌词
     * @param syncedLyrics LRC 格式同步歌词（带时间戳）
     * @param trackName    曲目名
     * @param artistName   艺术家名
     * @param albumName    专辑名
     */
    public record LyricsResult(
            String plainLyrics,
            String syncedLyrics,
            String trackName,
            String artistName,
            String albumName
    ) {
        /** 返回首选可写入歌词（优先带时间戳的同步 LRC，否则回退纯文本）。 */
        public String preferredLyrics() {
            if (syncedLyrics != null && !syncedLyrics.isBlank()) {
                return syncedLyrics;
            }
            return plainLyrics;
        }
    }
}
