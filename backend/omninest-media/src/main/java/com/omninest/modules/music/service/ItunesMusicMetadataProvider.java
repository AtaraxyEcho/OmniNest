package com.omninest.modules.music.service;

import com.omninest.modules.music.domain.MusicTrack;
import com.omninest.modules.music.dto.MusicDtos.MusicScrapeCandidateDto;
import java.io.IOException;
import java.net.URI;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.atomic.AtomicLong;
import java.util.regex.Pattern;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;
import tools.jackson.databind.JsonNode;

/**
 * iTunes Search API 音乐元数据与高清专辑封面提供方（零 Key 主力源）。
 *
 * <p>对华语、日韩与欧美流行曲库响应快、命中率高；预览统一升级为 {@code 600x600bb}
 * 以复用前端 LRU 预览缓存，正式落库时由刮削服务升级为 {@code 1000x1000bb} 高清封面。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class ItunesMusicMetadataProvider implements MusicMetadataProvider {

    private static final int MAX_RESULTS = 12;
    private static final int MIN_CANDIDATE_SCORE = 25;
    private static final Pattern ARTWORK_SIZE_PATTERN = Pattern.compile("/\\d+x\\d+bb([^/]*)$");
    private static final Pattern LEADING_TRACK_NO_PATTERN = Pattern.compile("^\\s*\\d{1,3}\\s*[.\\-_、]\\s*");
    private static final Pattern NOISE_BRACKET_PATTERN =
            Pattern.compile("\\s*[\\[【(（](?:flac|mp3|wav|alac|ape|hi-?res|320k(?:bps)?|sq|hq|无损)[^\\]】)）]*[\\]】)）]",
                    Pattern.CASE_INSENSITIVE);

    private final MusicRuntimeConfigService configService;
    private final MusicOutboundHttpClient outboundHttpClient;
    private final AtomicLong nextBatchAllowedAtMillis = new AtomicLong(0L);

    @Override
    public String providerName() {
        return "iTunes";
    }

    @Override
    public String providerId() {
        return "itunes";
    }

    @Override
    public int priority() {
        return 10;
    }

    @Override
    public boolean isEnabled() {
        return configService.itunesEnabled();
    }

    @Override
    public List<MusicScrapeCandidateDto> search(MusicTrack track) {
        return search(track, null, null, false);
    }

    @Override
    public List<MusicScrapeCandidateDto> search(
            MusicTrack track,
            String customQuery,
            String customArtist,
            boolean batchMode
    ) {
        if (!isEnabled()) {
            log.debug("iTunes 元数据提供方未启用，跳过: trackId={}", track.getId());
            return List.of();
        }
        String effectiveTitle = hasText(customQuery) ? customQuery.trim() : cleanTrackTitle(track.getTitle());
        String effectiveArtist = hasText(customArtist) ? customArtist.trim() : cleanArtist(track.getArtistName());
        String term = buildSearchTerm(effectiveTitle, effectiveArtist);
        if (term.isBlank()) {
            return List.of();
        }
        String country = resolveCountry(term);
        boolean autoCountry = isAutoCountry();
        try {
            List<MusicScrapeCandidateDto> candidates = new ArrayList<>(queryItunes(
                    track, term, effectiveTitle, effectiveArtist, country, batchMode));
            // AUTO 模式下若首查地区（如 CN/JP/KR）无结果，回退 US 全球曲库兜底。
            if (candidates.isEmpty() && autoCountry && !"US".equals(country)) {
                candidates = new ArrayList<>(queryItunes(
                        track, term, effectiveTitle, effectiveArtist, "US", batchMode));
            }
            // 本地标签带多艺人/别名时 iTunes AND 匹配易返回空：去掉艺人只搜歌名再试一次。
            if (candidates.isEmpty() && hasText(effectiveTitle) && !effectiveTitle.equals(term)) {
                candidates = new ArrayList<>(queryItunes(
                        track, effectiveTitle, effectiveTitle, effectiveArtist, country, batchMode));
                if (candidates.isEmpty() && autoCountry && !"US".equals(country)) {
                    candidates = new ArrayList<>(queryItunes(
                            track, effectiveTitle, effectiveTitle, effectiveArtist, "US", batchMode));
                }
            }
            if (candidates.size() > 1) {
                candidates.sort((left, right) -> Integer.compare(
                        right.score() == null ? 0 : right.score(),
                        left.score() == null ? 0 : left.score()
                ));
            }
            return candidates;
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
            log.warn("iTunes 请求被中断: trackId={}", track.getId());
            return List.of();
        } catch (IOException | RuntimeException exception) {
            log.warn("iTunes 请求异常: trackId={}, country={}, errorType={}, message={}",
                    track.getId(), country, exception.getClass().getSimpleName(), exception.getMessage());
            return List.of();
        }
    }

    /** 将 iTunes 缩略图地址升级到目标正方形边长（如 600 或 1000）。 */
    public static String upgradeArtworkUrl(String artworkUrl, int size) {
        if (artworkUrl == null || artworkUrl.isBlank()) {
            return null;
        }
        String trimmed = artworkUrl.trim();
        if (!trimmed.contains("mzstatic.com")) {
            return trimmed;
        }
        int safeSize = Math.max(100, Math.min(1400, size));
        var matcher = ARTWORK_SIZE_PATTERN.matcher(trimmed);
        if (matcher.find()) {
            return matcher.replaceFirst("/" + safeSize + "x" + safeSize + "bb$1");
        }
        return trimmed;
    }

    private List<MusicScrapeCandidateDto> queryItunes(
            MusicTrack track,
            String term,
            String effectiveTitle,
            String effectiveArtist,
            String country,
            boolean batchMode
    ) throws IOException, InterruptedException {
        if (batchMode) {
            throttleBatch();
        }
        String baseUrl = trimTrailingSlash(configService.itunesBaseUrl());
        StringBuilder uriBuilder = new StringBuilder(baseUrl)
                .append("/search?media=music&entity=song&limit=").append(MAX_RESULTS)
                .append("&country=").append(encode(country))
                .append("&term=").append(encode(term));
        if ("CN".equals(country)) {
            uriBuilder.append("&lang=zh_cn");
        }
        JsonNode root = outboundHttpClient.getJson(baseUrl, URI.create(uriBuilder.toString()), Map.of());
        if (root == null) {
            return List.of();
        }
        JsonNode results = root.path("results");
        if (!results.isArray() || results.isEmpty()) {
            return List.of();
        }
        Set<String> seenTrackIds = new LinkedHashSet<>();
        List<MusicScrapeCandidateDto> candidates = new ArrayList<>();
        for (int index = 0; index < results.size(); index++) {
            JsonNode item = results.get(index);
            String kind = text(item, "kind");
            if (!kind.isBlank() && !"song".equalsIgnoreCase(kind)) {
                continue;
            }
            String trackId = text(item, "trackId");
            String title = text(item, "trackName");
            String artistName = text(item, "artistName");
            if (trackId.isBlank() || title.isBlank() || !seenTrackIds.add(trackId)) {
                continue;
            }
            String albumTitle = text(item, "collectionName");
            String artworkRaw = firstText(text(item, "artworkUrl100"), text(item, "artworkUrl60"));
            String previewCoverUrl = upgradeArtworkUrl(artworkRaw, 600);
            String hdCoverUrl = upgradeArtworkUrl(artworkRaw, 1000);
            LocalDate releaseDate = parseDate(text(item, "releaseDate"));
            Integer durationSeconds = parseDurationSeconds(item);
            Integer trackNumber = positiveInt(item, "trackNumber");
            Integer discNumber = positiveInt(item, "discNumber");
            String genre = text(item, "primaryGenreName");

            int score = computeScore(
                    track,
                    effectiveTitle,
                    effectiveArtist,
                    title,
                    artistName,
                    albumTitle,
                    durationSeconds,
                    trackNumber
            );
            if (score < MIN_CANDIDATE_SCORE) {
                continue;
            }

            Map<String, Object> externalIds = new LinkedHashMap<>();
            externalIds.put("itunesTrackId", trackId);
            String collectionId = text(item, "collectionId");
            if (!collectionId.isBlank()) {
                externalIds.put("itunesCollectionId", collectionId);
            }
            String artistId = text(item, "artistId");
            if (!artistId.isBlank()) {
                externalIds.put("itunesArtistId", artistId);
            }

            Map<String, Object> providerMetadata = new LinkedHashMap<>();
            providerMetadata.put("provider", providerName());
            providerMetadata.put("country", country);
            providerMetadata.put("searchTerm", term);
            if (hdCoverUrl != null) {
                providerMetadata.put("hdCoverUrl", hdCoverUrl);
            }
            String trackViewUrl = text(item, "trackViewUrl");
            if (!trackViewUrl.isBlank()) {
                providerMetadata.put("trackViewUrl", trackViewUrl);
            }

            candidates.add(new MusicScrapeCandidateDto(
                    providerName(),
                    trackId,
                    title,
                    artistName.isBlank() ? "Unknown Artist" : artistName,
                    albumTitle.isBlank() ? title : albumTitle,
                    releaseDate,
                    durationSeconds,
                    trackNumber,
                    discNumber,
                    previewCoverUrl,
                    score,
                    genre.isBlank() ? null : genre,
                    externalIds,
                    providerMetadata
            ));
        }
        return candidates;
    }

    private int computeScore(
            MusicTrack track,
            String targetTitle,
            String targetArtist,
            String candidateTitle,
            String candidateArtist,
            String candidateAlbum,
            Integer candidateDuration,
            Integer candidateTrackNumber
    ) {
        int score = 0;
        if (equalsNormalized(targetTitle, candidateTitle)) {
            score += 44;
        } else {
            score += similarityScore(targetTitle, candidateTitle, 36);
        }

        if (hasText(targetArtist)) {
            if (equalsNormalized(targetArtist, candidateArtist)) {
                score += 24;
            } else {
                score += similarityScore(targetArtist, candidateArtist, 18);
            }
        } else if (containsTokenOverlap(targetTitle, candidateArtist)) {
            // 无标签文件名常形如「艺人 - 歌名」，命中艺人字面加权。
            score += 12;
        }

        String localAlbum = cleanAlbum(track.getAlbumTitle());
        if (hasText(localAlbum) && hasText(candidateAlbum)) {
            if (equalsNormalized(localAlbum, candidateAlbum)) {
                score += 14;
            } else {
                score += similarityScore(localAlbum, candidateAlbum, 10);
            }
        }

        score += durationScore(track.getDurationSeconds(), candidateDuration);

        if (track.getTrackNumber() != null && candidateTrackNumber != null
                && track.getTrackNumber().equals(candidateTrackNumber)) {
            score += 4;
        }

        return Math.max(0, Math.min(100, score));
    }

    private int durationScore(Integer localSeconds, Integer candidateSeconds) {
        if (localSeconds == null || candidateSeconds == null || localSeconds <= 0 || candidateSeconds <= 0) {
            return 0;
        }
        int diff = Math.abs(localSeconds - candidateSeconds);
        if (diff <= 3) {
            return 14;
        }
        if (diff <= 6) {
            return 10;
        }
        if (diff <= 12) {
            return 5;
        }
        if (diff > 25) {
            return -10;
        }
        return 0;
    }

    private void throttleBatch() throws InterruptedException {
        long delay = Math.max(0L, configService.itunesBatchRequestDelayMs());
        if (delay <= 0L) {
            return;
        }
        long slotMillis = nextBatchAllowedAtMillis.getAndUpdate(prev -> {
            long now = System.currentTimeMillis();
            return Math.max(now, prev) + delay;
        });
        long wait = slotMillis - System.currentTimeMillis();
        if (wait > 0L) {
            Thread.sleep(wait);
        }
    }

    private boolean isAutoCountry() {
        String configured = configService.itunesCountry();
        return configured == null || configured.isBlank() || "AUTO".equalsIgnoreCase(configured);
    }

    private String resolveCountry(String term) {
        String configured = configService.itunesCountry();
        if (configured != null && !configured.isBlank() && !"AUTO".equalsIgnoreCase(configured)) {
            return configured.trim().toUpperCase(Locale.ROOT);
        }
        if (containsKana(term)) {
            return "JP";
        }
        if (containsHangul(term)) {
            return "KR";
        }
        return containsHan(term) ? "CN" : "US";
    }

    private String buildSearchTerm(String title, String artist) {
        if (hasText(artist) && hasText(title)) {
            String normalizedTitle = normalize(title).toLowerCase(Locale.ROOT);
            String normalizedArtist = normalize(artist).toLowerCase(Locale.ROOT);
            if (!normalizedArtist.isBlank() && normalizedTitle.contains(normalizedArtist)) {
                return title;
            }
            return title + " " + artist;
        }
        return hasText(title) ? title : artist;
    }

    private String cleanTrackTitle(String rawTitle) {
        if (rawTitle == null) {
            return "";
        }
        String cleaned = NOISE_BRACKET_PATTERN.matcher(rawTitle).replaceAll(" ");
        cleaned = LEADING_TRACK_NO_PATTERN.matcher(cleaned).replaceFirst("");
        return cleaned.replaceAll("\\s+", " ").trim();
    }

    private String cleanArtist(String rawArtist) {
        if (rawArtist == null || rawArtist.isBlank()) {
            return "";
        }
        String lower = rawArtist.trim().toLowerCase(Locale.ROOT);
        if ("unknown artist".equals(lower) || "未知艺术家".equals(lower) || "未知歌手".equals(lower)) {
            return "";
        }
        return rawArtist.trim();
    }

    private String cleanAlbum(String rawAlbum) {
        if (rawAlbum == null || rawAlbum.isBlank()) {
            return "";
        }
        String lower = rawAlbum.trim().toLowerCase(Locale.ROOT);
        if ("unknown album".equals(lower) || "未知专辑".equals(lower)) {
            return "";
        }
        return rawAlbum.trim();
    }

    private boolean containsHan(String text) {
        if (text == null) {
            return false;
        }
        for (int i = 0; i < text.length(); i++) {
            if (Character.UnicodeScript.of(text.charAt(i)) == Character.UnicodeScript.HAN) {
                return true;
            }
        }
        return false;
    }

    private boolean containsKana(String text) {
        if (text == null) {
            return false;
        }
        for (int i = 0; i < text.length(); i++) {
            Character.UnicodeScript script = Character.UnicodeScript.of(text.charAt(i));
            if (script == Character.UnicodeScript.HIRAGANA || script == Character.UnicodeScript.KATAKANA) {
                return true;
            }
        }
        return false;
    }

    private boolean containsHangul(String text) {
        if (text == null) {
            return false;
        }
        for (int i = 0; i < text.length(); i++) {
            if (Character.UnicodeScript.of(text.charAt(i)) == Character.UnicodeScript.HANGUL) {
                return true;
            }
        }
        return false;
    }

    private boolean equalsNormalized(String left, String right) {
        String a = normalize(left);
        String b = normalize(right);
        return !a.isBlank() && a.equalsIgnoreCase(b);
    }

    private int similarityScore(String left, String right, int maxScore) {
        String a = normalize(left).toLowerCase(Locale.ROOT);
        String b = normalize(right).toLowerCase(Locale.ROOT);
        if (a.isBlank() || b.isBlank()) {
            return 0;
        }
        if (a.equals(b)) {
            return maxScore;
        }
        if (a.contains(b) || b.contains(a)) {
            int shorter = Math.min(a.length(), b.length());
            int longer = Math.max(a.length(), b.length());
            return Math.max(maxScore / 2, (int) Math.round(maxScore * 0.85 * shorter / Math.max(1, longer)));
        }
        String[] tokens = a.split("\\s+");
        int hits = 0;
        for (String token : tokens) {
            if (token.length() >= 2 && b.contains(token)) {
                hits++;
            }
        }
        if (hits == 0) {
            return 0;
        }
        return Math.min(maxScore - 4, (int) Math.round(maxScore * 0.7 * hits / Math.max(1, tokens.length)));
    }

    private boolean containsTokenOverlap(String query, String candidateArtist) {
        String a = normalize(query).toLowerCase(Locale.ROOT);
        String b = normalize(candidateArtist).toLowerCase(Locale.ROOT);
        return !a.isBlank() && b.length() >= 2 && a.contains(b);
    }

    private String normalize(String value) {
        return value == null ? "" : value.replaceAll("[\\p{Punct}]+", " ").replaceAll("\\s+", " ").trim();
    }

    private Integer parseDurationSeconds(JsonNode item) {
        if (!item.hasNonNull("trackTimeMillis")) {
            return null;
        }
        long millis = item.path("trackTimeMillis").asLong(0L);
        return millis > 0 ? (int) Math.round(millis / 1000.0) : null;
    }

    private Integer positiveInt(JsonNode item, String field) {
        if (!item.hasNonNull(field)) {
            return null;
        }
        int value = item.path(field).asInt(0);
        return value > 0 ? value : null;
    }

    private LocalDate parseDate(String raw) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        try {
            if (raw.length() >= 10) {
                return LocalDate.parse(raw.substring(0, 10));
            }
            if (raw.length() == 4) {
                return LocalDate.of(Integer.parseInt(raw), 1, 1);
            }
            return LocalDate.parse(raw);
        } catch (DateTimeParseException | NumberFormatException exception) {
            return null;
        }
    }

    private String text(JsonNode node, String field) {
        String value = node.path(field).asString(null);
        return value == null ? "" : value.trim();
    }

    private String firstText(String primary, String fallback) {
        return hasText(primary) ? primary : fallback;
    }

    private boolean hasText(String value) {
        return value != null && !value.isBlank();
    }

    private String trimTrailingSlash(String value) {
        if (value == null || value.isBlank()) {
            return "https://itunes.apple.com";
        }
        return value.endsWith("/") ? value.substring(0, value.length() - 1) : value;
    }

    private String encode(String value) {
        return URLEncoder.encode(value == null ? "" : value, StandardCharsets.UTF_8);
    }
}
