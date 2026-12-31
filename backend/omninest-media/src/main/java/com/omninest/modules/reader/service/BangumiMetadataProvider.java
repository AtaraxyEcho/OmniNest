package com.omninest.modules.reader.service;

import com.omninest.common.json.JsonSupport;
import com.omninest.modules.reader.service.ReaderQueryNormalizer.NormalizedBookQuery;
import java.io.IOException;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.net.URI;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;
import tools.jackson.databind.JsonNode;

/**
 * Bangumi API v0 书籍与漫画刮削源（国内直连可用，漫画/轻小说/中文书籍主力）。
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class BangumiMetadataProvider implements ReaderMetadataProvider {

    private static final int MAX_SEARCH_RESULTS = 6;
    private static final int MAX_DETAIL_ENRICH = 3;

    private final ReaderRuntimeConfigService configService;
    private final ReaderOutboundHttpClient httpClient;

    @Override
    public String providerId() {
        return "BANGUMI";
    }

    @Override
    public boolean isEnabled() {
        return configService.bangumiEnabled();
    }

    @Override
    public int priorityFor(String contentKind) {
        return "COMIC".equalsIgnoreCase(contentKind) ? 1 : 2;
    }

    @Override
    public List<ReaderScrapeCandidate> search(NormalizedBookQuery query) {
        return searchWithStatus(query).candidates();
    }

    @Override
    public ProviderSearchResult searchWithStatus(NormalizedBookQuery query) {
        if (!isEnabled()) {
            return new ProviderSearchResult(List.of(), false);
        }
        String keyword = query.cleanTitle();
        if (keyword == null || keyword.isBlank()) {
            return new ProviderSearchResult(List.of(), false);
        }
        String baseUrl = trimTrailingSlash(configService.bangumiUrl());
        try {
            Map<String, Object> payload = new LinkedHashMap<>();
            payload.put("keyword", keyword);
            payload.put("filter", Map.of("type", List.of(1)));
            URI searchUri = URI.create(baseUrl + "/v0/search/subjects?limit=" + MAX_SEARCH_RESULTS);
            // 当管理员配置了 reader.scrape.proxy-url 时同步经代理出站，留空则自动直连，
            // 解决部分国内宽带直连 api.bgm.tv 出现 TCP connect timeout 的问题。
            JsonNode root = httpClient.postJson(baseUrl, searchUri, JsonSupport.toJson(payload), Map.of(), true);
            if (root == null || !root.path("data").isArray()) {
                return new ProviderSearchResult(List.of(), false);
            }
            List<ReaderScrapeCandidate> candidates = new ArrayList<>();
            int enriched = 0;
            for (JsonNode item : root.path("data")) {
                long subjectId = item.path("id").asLong(0);
                if (subjectId <= 0) {
                    continue;
                }
                JsonNode detail = item;
                if (enriched < MAX_DETAIL_ENRICH) {
                    JsonNode fetched = fetchSubjectDetail(baseUrl, subjectId);
                    if (fetched != null) {
                        detail = fetched;
                        enriched++;
                    }
                }
                ReaderScrapeCandidate candidate = toCandidate(query, detail, subjectId);
                if (candidate != null) {
                    candidates.add(candidate);
                }
            }
            return new ProviderSearchResult(candidates, false);
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
            return new ProviderSearchResult(List.of(), true);
        } catch (IOException | RuntimeException exception) {
            log.debug("Bangumi 检索失败: title={}, err={}", keyword, exception.getMessage());
            return new ProviderSearchResult(List.of(), true);
        }
    }

    private JsonNode fetchSubjectDetail(String baseUrl, long subjectId) {
        try {
            URI detailUri = URI.create(baseUrl + "/v0/subjects/" + subjectId);
            return httpClient.getJson(baseUrl, detailUri, Map.of(), true);
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
            return null;
        } catch (IOException | RuntimeException exception) {
            return null;
        }
    }

    private ReaderScrapeCandidate toCandidate(NormalizedBookQuery query, JsonNode node, long subjectId) {
        String nameCn = textOrNull(node.path("name_cn"));
        String name = textOrNull(node.path("name"));
        String title = nameCn != null ? nameCn : name;
        if (title == null) {
            return null;
        }
        String description = ReaderMetadataSanitizer.sanitizeDescription(textOrNull(node.path("summary")));
        String author = null;
        String publisher = null;
        String isbn = null;
        LocalDate releaseDate = ReaderMetadataSanitizer.parseFlexibleDate(textOrNull(node.path("date")));

        JsonNode infobox = node.path("infobox");
        if (infobox.isArray()) {
            List<String> authorParts = new ArrayList<>();
            List<String> isbnCandidates = new ArrayList<>();
            for (JsonNode entry : infobox) {
                String key = textOrNull(entry.path("key"));
                String val = flattenInfoboxValue(entry.path("value"));
                if (key == null || val == null) {
                    continue;
                }
                if ("作者".equals(key) || "原作".equals(key) || "作画".equals(key)) {
                    authorParts.add(val);
                } else if (publisher == null && ("出版社".equals(key) || "出品方".equals(key))) {
                    publisher = ReaderMetadataSanitizer.sanitizePublisher(val);
                } else if ("ISBN".equalsIgnoreCase(key)) {
                    isbnCandidates.add(val);
                } else if (releaseDate == null && ("发售日".equals(key) || "出版时间".equals(key))) {
                    releaseDate = ReaderMetadataSanitizer.parseFlexibleDate(val);
                }
            }
            author = ReaderMetadataSanitizer.joinDistinctAuthors(authorParts);
            isbn = ReaderMetadataSanitizer.extractValidIsbn(isbnCandidates);
        }

        List<String> rawTags = new ArrayList<>();
        JsonNode tags = node.path("tags");
        if (tags.isArray()) {
            for (JsonNode tag : tags) {
                String tagName = textOrNull(tag.path("name"));
                if (tagName != null) {
                    rawTags.add(tagName);
                }
                if (rawTags.size() >= 10) {
                    break;
                }
            }
        }
        List<String> genres = ReaderMetadataSanitizer.sanitizeGenres(rawTags, title, author);

        BigDecimal rating = null;
        double scoreVal = node.path("rating").path("score").asDouble(0.0);
        if (scoreVal > 0.0 && scoreVal <= 10.0) {
            rating = BigDecimal.valueOf(scoreVal).setScale(1, RoundingMode.HALF_UP);
        }

        String coverUrl = firstNonBlank(
                textOrNull(node.path("images").path("large")),
                textOrNull(node.path("images").path("common")),
                textOrNull(node.path("images").path("medium")),
                textOrNull(node.path("image"))
        );

        String language = nameCn != null
                ? "zh-CN"
                : ReaderMetadataSanitizer.detectScriptLanguage(
                        title + " " + (description == null ? "" : description));
        int matchScore = Math.max(
                ReaderQueryNormalizer.scoreCandidate(query, title, author, isbn),
                name != null ? ReaderQueryNormalizer.scoreCandidate(query, name, author, isbn) : 0
        );
        return new ReaderScrapeCandidate(
                providerId(),
                String.valueOf(subjectId),
                title,
                author,
                description,
                publisher,
                language,
                releaseDate,
                rating,
                genres,
                isbn,
                null,
                null,
                coverUrl,
                matchScore
        );
    }

    private String flattenInfoboxValue(JsonNode valueNode) {
        if (valueNode == null || valueNode.isMissingNode() || valueNode.isNull()) {
            return null;
        }
        if (valueNode.isTextual()) {
            return textOrNull(valueNode);
        }
        if (valueNode.isArray()) {
            List<String> parts = new ArrayList<>();
            for (JsonNode item : valueNode) {
                String v = textOrNull(item.path("v"));
                if (v != null) {
                    parts.add(v);
                }
            }
            return parts.isEmpty() ? null : String.join("、", parts);
        }
        return null;
    }

    private static String textOrNull(JsonNode node) {
        if (node == null || node.isMissingNode() || node.isNull()) {
            return null;
        }
        String text = node.asText("").strip();
        return text.isEmpty() ? null : text;
    }

    private static String firstNonBlank(String... values) {
        for (String v : values) {
            if (v != null && !v.isBlank()) {
                return v;
            }
        }
        return null;
    }

    private static String trimTrailingSlash(String url) {
        String trimmed = url == null ? "" : url.trim();
        while (trimmed.endsWith("/")) {
            trimmed = trimmed.substring(0, trimmed.length() - 1);
        }
        return trimmed;
    }
}
