package com.omninest.modules.reader.service;

import com.omninest.modules.reader.service.ReaderQueryNormalizer.NormalizedBookQuery;
import java.io.IOException;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.net.URI;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;
import tools.jackson.databind.JsonNode;

/**
 * Google Books API v1 刮削源（ISBN 与出版书主力；国内需配置代理或反代地址）。
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class GoogleBooksMetadataProvider implements ReaderMetadataProvider {

    private static final int MAX_RESULTS = 6;

    private final ReaderRuntimeConfigService configService;
    private final ReaderOutboundHttpClient httpClient;

    @Override
    public String providerId() {
        return "GOOGLE_BOOKS";
    }

    @Override
    public boolean isEnabled() {
        return configService.googleBooksEnabled();
    }

    @Override
    public int priorityFor(String contentKind) {
        return "COMIC".equalsIgnoreCase(contentKind) ? 2 : 1;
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
        List<String> queries = buildQuerySequence(query);
        if (queries.isEmpty()) {
            return new ProviderSearchResult(List.of(), false);
        }
        String baseUrl = trimTrailingSlash(configService.googleBooksUrl());
        String apiKey = configService.googleBooksApiKey();
        boolean anySucceeded = false;
        boolean anyTransientError = false;

        for (String q : queries) {
            try {
                StringBuilder uriStr = new StringBuilder(baseUrl)
                        .append("/volumes?q=")
                        .append(URLEncoder.encode(q, StandardCharsets.UTF_8))
                        .append("&maxResults=").append(MAX_RESULTS)
                        .append("&printType=books");
                if (apiKey != null && !apiKey.isBlank()) {
                    uriStr.append("&key=").append(URLEncoder.encode(apiKey, StandardCharsets.UTF_8));
                }
                JsonNode root = httpClient.getJson(baseUrl, URI.create(uriStr.toString()), Map.of(), true);
                anySucceeded = true;
                if (root == null || !root.path("items").isArray() || root.path("items").isEmpty()) {
                    continue;
                }
                List<ReaderScrapeCandidate> candidates = new ArrayList<>();
                for (JsonNode item : root.path("items")) {
                    ReaderScrapeCandidate candidate = toCandidate(query, item);
                    if (candidate != null) {
                        candidates.add(candidate);
                    }
                }
                if (!candidates.isEmpty()) {
                    return new ProviderSearchResult(candidates, false);
                }
            } catch (InterruptedException exception) {
                Thread.currentThread().interrupt();
                return new ProviderSearchResult(List.of(), true);
            } catch (IOException | RuntimeException exception) {
                anyTransientError = true;
                log.debug("Google Books 检索失败: q={}, err={}", q, exception.getMessage());
            }
        }
        return new ProviderSearchResult(List.of(), anyTransientError && !anySucceeded);
    }

    private List<String> buildQuerySequence(NormalizedBookQuery query) {
        List<String> list = new ArrayList<>();
        if (query.isbn() != null && !query.isbn().isBlank()) {
            list.add("isbn:" + query.isbn());
        }
        if (query.cleanTitle() != null && !query.cleanTitle().isBlank()) {
            if (query.author() != null && !query.author().isBlank()) {
                // 使用空格分隔查询词，URLEncoder 会将其正确编码为 '+'，避免 "+inauthor:" 被双重编码成 "%2Binauthor:"。
                list.add("intitle:" + query.cleanTitle() + " inauthor:" + query.author());
            }
            list.add(query.cleanTitle());
        }
        return list;
    }

    private ReaderScrapeCandidate toCandidate(NormalizedBookQuery query, JsonNode item) {
        JsonNode info = item.path("volumeInfo");
        String title = textOrNull(info.path("title"));
        if (title == null) {
            return null;
        }
        String externalId = textOrNull(item.path("id"));
        List<String> authors = new ArrayList<>();
        if (info.path("authors").isArray()) {
            for (JsonNode a : info.path("authors")) {
                String v = textOrNull(a);
                if (v != null) {
                    authors.add(v);
                }
            }
        }
        String author = ReaderMetadataSanitizer.joinDistinctAuthors(authors);
        String description = ReaderMetadataSanitizer.sanitizeDescription(textOrNull(info.path("description")));
        String publisher = ReaderMetadataSanitizer.sanitizePublisher(textOrNull(info.path("publisher")));
        String language = ReaderMetadataSanitizer.normalizeLanguage(textOrNull(info.path("language")));
        LocalDate releaseDate = ReaderMetadataSanitizer.parseFlexibleDate(textOrNull(info.path("publishedDate")));

        List<String> rawCategories = new ArrayList<>();
        if (info.path("categories").isArray()) {
            for (JsonNode cat : info.path("categories")) {
                String v = textOrNull(cat);
                if (v != null) {
                    rawCategories.add(v);
                }
            }
        }
        List<String> genres = ReaderMetadataSanitizer.sanitizeGenres(rawCategories);

        List<String> rawIsbns = new ArrayList<>();
        if (info.path("industryIdentifiers").isArray()) {
            for (JsonNode idNode : info.path("industryIdentifiers")) {
                String v = textOrNull(idNode.path("identifier"));
                if (v != null) {
                    rawIsbns.add(v);
                }
            }
        }
        String isbn = ReaderMetadataSanitizer.extractValidIsbn(rawIsbns);

        BigDecimal rating = null;
        double avg = info.path("averageRating").asDouble(0.0);
        if (avg > 0.0 && avg <= 5.0) {
            rating = BigDecimal.valueOf(avg * 2.0).setScale(1, RoundingMode.HALF_UP);
        }

        String coverUrl = firstNonBlank(
                textOrNull(info.path("imageLinks").path("thumbnail")),
                textOrNull(info.path("imageLinks").path("small")),
                textOrNull(info.path("imageLinks").path("medium")),
                textOrNull(info.path("imageLinks").path("smallThumbnail"))
        );
        if (coverUrl != null && coverUrl.startsWith("http://")) {
            coverUrl = "https://" + coverUrl.substring("http://".length());
        }

        int score = ReaderQueryNormalizer.scoreCandidate(query, title, author, isbn);
        return new ReaderScrapeCandidate(
                providerId(),
                externalId == null ? title : externalId,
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
                score
        );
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
