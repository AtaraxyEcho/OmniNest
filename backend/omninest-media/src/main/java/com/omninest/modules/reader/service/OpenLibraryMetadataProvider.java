package com.omninest.modules.reader.service;

import com.omninest.modules.reader.service.ReaderQueryNormalizer.NormalizedBookQuery;
import java.io.IOException;
import java.net.URI;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.concurrent.atomic.AtomicLong;
import java.util.regex.Pattern;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;
import tools.jackson.databind.JsonNode;

/**
 * Open Library 开源图书元数据刮削源（外版书与英文书免费兜底，内置简单请求间隔限频）。
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class OpenLibraryMetadataProvider implements ReaderMetadataProvider {

    private static final int MAX_RESULTS = 5;
    private static final int MAX_WORK_ENRICH = 2;
    private static final long MIN_REQUEST_INTERVAL_MS = 600L;
    private static final Pattern SAFE_WORK_KEY = Pattern.compile("^/works/[A-Za-z0-9_-]+$");

    private final ReaderRuntimeConfigService configService;
    private final ReaderOutboundHttpClient httpClient;
    private final AtomicLong nextAllowedAtMs = new AtomicLong(0L);

    @Override
    public String providerId() {
        return "OPEN_LIBRARY";
    }

    @Override
    public boolean isEnabled() {
        return configService.openLibraryEnabled();
    }

    @Override
    public int priorityFor(String contentKind) {
        return 3;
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
        String baseUrl = trimTrailingSlash(configService.openLibraryUrl());
        StringBuilder uriStr = new StringBuilder(baseUrl).append("/search.json?limit=").append(MAX_RESULTS);
        if (query.isbn() != null && !query.isbn().isBlank()) {
            uriStr.append("&isbn=").append(URLEncoder.encode(query.isbn(), StandardCharsets.UTF_8));
        } else if (query.cleanTitle() != null && !query.cleanTitle().isBlank()) {
            uriStr.append("&title=").append(URLEncoder.encode(query.cleanTitle(), StandardCharsets.UTF_8));
            if (query.author() != null && !query.author().isBlank()) {
                uriStr.append("&author=").append(URLEncoder.encode(query.author(), StandardCharsets.UTF_8));
            }
        } else {
            return new ProviderSearchResult(List.of(), false);
        }

        try {
            throttleSlot();
            JsonNode root = httpClient.getJson(baseUrl, URI.create(uriStr.toString()), Map.of(), true);
            if (root == null || !root.path("docs").isArray()) {
                return new ProviderSearchResult(List.of(), false);
            }
            List<ReaderScrapeCandidate> candidates = new ArrayList<>();
            int enriched = 0;
            for (JsonNode doc : root.path("docs")) {
                String title = textOrNull(doc.path("title"));
                if (title == null) {
                    continue;
                }
                String workKey = textOrNull(doc.path("key"));
                String description = null;
                if (workKey != null && SAFE_WORK_KEY.matcher(workKey).matches() && enriched < MAX_WORK_ENRICH) {
                    description = fetchWorkDescription(baseUrl, workKey);
                    enriched++;
                }
                List<String> authors = readStringArray(doc.path("author_name"));
                String author = ReaderMetadataSanitizer.joinDistinctAuthors(authors);
                List<String> publishers = readStringArray(doc.path("publisher"));
                String publisher = publishers.isEmpty()
                        ? null
                        : ReaderMetadataSanitizer.sanitizePublisher(publishers.getFirst());
                List<String> langs = readStringArray(doc.path("language"));
                String language = langs.isEmpty() ? null : ReaderMetadataSanitizer.normalizeLanguage(langs.getFirst());
                LocalDate releaseDate = ReaderMetadataSanitizer.parseFlexibleDate(
                        textOrNull(doc.path("first_publish_year")));
                List<String> genres = ReaderMetadataSanitizer.sanitizeGenres(readStringArray(doc.path("subject")));
                String isbn = ReaderMetadataSanitizer.extractValidIsbn(readStringArray(doc.path("isbn")));

                String coverUrl = null;
                long coverId = doc.path("cover_i").asLong(0);
                if (coverId > 0) {
                    coverUrl = "https://covers.openlibrary.org/b/id/" + coverId + "-L.jpg";
                }
                int score = ReaderQueryNormalizer.scoreCandidate(query, title, author, isbn);
                candidates.add(new ReaderScrapeCandidate(
                        providerId(),
                        workKey != null ? workKey : title,
                        title,
                        author,
                        description,
                        publisher,
                        language,
                        releaseDate,
                        null,
                        genres,
                        isbn,
                        null,
                        null,
                        coverUrl,
                        score
                ));
            }
            return new ProviderSearchResult(candidates, false);
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
            return new ProviderSearchResult(List.of(), true);
        } catch (IOException | RuntimeException exception) {
            log.debug("Open Library 检索失败: title={}, err={}", query.cleanTitle(), exception.getMessage());
            return new ProviderSearchResult(List.of(), true);
        }
    }

    private String fetchWorkDescription(String baseUrl, String workKey) {
        try {
            throttleSlot();
            JsonNode work = httpClient.getJson(baseUrl, URI.create(baseUrl + workKey + ".json"), Map.of(), true);
            if (work == null) {
                return null;
            }
            JsonNode desc = work.path("description");
            if (desc.isTextual()) {
                return ReaderMetadataSanitizer.sanitizeDescription(desc.asText());
            }
            if (desc.isObject()) {
                return ReaderMetadataSanitizer.sanitizeDescription(textOrNull(desc.path("value")));
            }
            return null;
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
            return null;
        } catch (IOException | RuntimeException exception) {
            return null;
        }
    }

    private void throttleSlot() throws InterruptedException {
        while (true) {
            long now = System.currentTimeMillis();
            long prev = nextAllowedAtMs.get();
            long scheduled = Math.max(now, prev);
            if (nextAllowedAtMs.compareAndSet(prev, scheduled + MIN_REQUEST_INTERVAL_MS)) {
                long waitMs = scheduled - now;
                if (waitMs > 0) {
                    Thread.sleep(waitMs);
                }
                return;
            }
        }
    }

    private static List<String> readStringArray(JsonNode node) {
        if (node == null || !node.isArray()) {
            return List.of();
        }
        List<String> out = new ArrayList<>();
        for (JsonNode child : node) {
            String text = textOrNull(child);
            if (text != null) {
                out.add(text);
            }
        }
        return out;
    }

    private static String textOrNull(JsonNode node) {
        if (node == null || node.isMissingNode() || node.isNull()) {
            return null;
        }
        String text = node.asText("").strip();
        return text.isEmpty() ? null : text;
    }

    private static String trimTrailingSlash(String url) {
        String trimmed = url == null ? "" : url.trim();
        while (trimmed.endsWith("/")) {
            trimmed = trimmed.substring(0, trimmed.length() - 1);
        }
        return trimmed;
    }
}
