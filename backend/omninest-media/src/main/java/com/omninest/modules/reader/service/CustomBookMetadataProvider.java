package com.omninest.modules.reader.service;

import com.omninest.modules.reader.service.ReaderQueryNormalizer.NormalizedBookQuery;
import java.io.IOException;
import java.math.BigDecimal;
import java.net.URI;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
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
 * 自定义图书元数据聚合网关 Provider（供国内自建中文书库/ISBN 桥接服务使用）。
 *
 * <p>协议约定：{@code GET {baseUrl}/search?isbn=&title=&author=&kind=}，
 * 可选鉴权头 {@code Authorization: Bearer {apiKey}}，返回 JSON 数组或 {@code {"items": [...]}}。
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class CustomBookMetadataProvider implements ReaderMetadataProvider {

    private final ReaderRuntimeConfigService configService;
    private final ReaderOutboundHttpClient httpClient;

    @Override
    public String providerId() {
        return "CUSTOM";
    }

    @Override
    public boolean isEnabled() {
        String url = configService.customBaseUrl();
        return url != null && !url.isBlank();
    }

    @Override
    public int priorityFor(String contentKind) {
        return 0;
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
        String baseUrl = trimTrailingSlash(configService.customBaseUrl());
        StringBuilder uriStr = new StringBuilder(baseUrl).append("/search?");
        List<String> params = new ArrayList<>();
        if (query.isbn() != null && !query.isbn().isBlank()) {
            params.add("isbn=" + encode(query.isbn()));
        }
        if (query.cleanTitle() != null && !query.cleanTitle().isBlank()) {
            params.add("title=" + encode(query.cleanTitle()));
        }
        if (query.author() != null && !query.author().isBlank()) {
            params.add("author=" + encode(query.author()));
        }
        params.add("kind=" + encode(query.contentKind()));
        uriStr.append(String.join("&", params));

        Map<String, String> headers = new LinkedHashMap<>();
        String apiKey = configService.customApiKey();
        if (apiKey != null && !apiKey.isBlank()) {
            headers.put("Authorization", "Bearer " + apiKey);
        }

        try {
            JsonNode root = httpClient.getJson(baseUrl, URI.create(uriStr.toString()), headers, false);
            if (root == null) {
                return new ProviderSearchResult(List.of(), false);
            }
            JsonNode array = root.isArray()
                    ? root
                    : (root.path("items").isArray() ? root.path("items") : root.path("data"));
            if (!array.isArray()) {
                return new ProviderSearchResult(List.of(), false);
            }
            List<ReaderScrapeCandidate> results = new ArrayList<>();
            for (JsonNode item : array) {
                String title = textOrNull(item.path("title"));
                if (title == null) {
                    continue;
                }
                String author = textOrNull(item.path("authorName"));
                if (author == null) {
                    author = textOrNull(item.path("author"));
                }
                String description = ReaderMetadataSanitizer.sanitizeDescription(
                        firstNonBlank(textOrNull(item.path("description")), textOrNull(item.path("summary"))));
                String publisher = ReaderMetadataSanitizer.sanitizePublisher(textOrNull(item.path("publisher")));
                String language = ReaderMetadataSanitizer.normalizeLanguage(textOrNull(item.path("language")));
                LocalDate releaseDate = ReaderMetadataSanitizer.parseFlexibleDate(
                        firstNonBlank(textOrNull(item.path("releaseDate")), textOrNull(item.path("publishedDate"))));
                BigDecimal rating = ReaderMetadataSanitizer.parseRating(textOrNull(item.path("rating")));
                List<String> rawGenres = new ArrayList<>();
                JsonNode genresNode = item.path("genres").isArray() ? item.path("genres") : item.path("tags");
                if (genresNode.isArray()) {
                    for (JsonNode g : genresNode) {
                        String text = textOrNull(g);
                        if (text != null) {
                            rawGenres.add(text);
                        }
                    }
                }
                String isbn = ReaderMetadataSanitizer.extractValidIsbn(List.of(
                        textOrNull(item.path("isbn")) == null ? "" : textOrNull(item.path("isbn"))));
                String seriesName = textOrNull(item.path("seriesName"));
                Integer volumeNumber = ReaderMetadataSanitizer.parsePositiveInt(textOrNull(item.path("volumeNumber")));
                String coverUrl = firstNonBlank(
                        textOrNull(item.path("coverUrl")),
                        textOrNull(item.path("cover"))
                );
                String externalId = firstNonBlank(textOrNull(item.path("externalId")), textOrNull(item.path("id")), title);
                int score = ReaderQueryNormalizer.scoreCandidate(query, title, author, isbn);
                results.add(new ReaderScrapeCandidate(
                        providerId(),
                        externalId,
                        title,
                        author,
                        description,
                        publisher,
                        language,
                        releaseDate,
                        rating,
                        ReaderMetadataSanitizer.sanitizeGenres(rawGenres),
                        isbn,
                        seriesName,
                        volumeNumber,
                        coverUrl,
                        score
                ));
            }
            return new ProviderSearchResult(results, false);
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
            return new ProviderSearchResult(List.of(), true);
        } catch (IOException | RuntimeException exception) {
            log.debug("自定义图书元数据网关检索失败: title={}, err={}", query.cleanTitle(), exception.getMessage());
            return new ProviderSearchResult(List.of(), true);
        }
    }

    private static String encode(String value) {
        return URLEncoder.encode(value, StandardCharsets.UTF_8);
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
