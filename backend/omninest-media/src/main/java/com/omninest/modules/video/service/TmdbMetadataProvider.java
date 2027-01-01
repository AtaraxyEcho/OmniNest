package com.omninest.modules.video.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.json.JsonSupport;
import com.omninest.common.security.BoundedHttpResponses;
import com.omninest.common.security.OutboundEndpointRules;
import com.omninest.common.security.OutboundProxyPort;
import com.omninest.common.security.SafeUrlValidator;
import com.omninest.modules.video.dto.MovieDtos.CastMemberDto;
import com.omninest.modules.video.dto.MovieDtos.CrewMemberDto;
import com.omninest.modules.video.dto.MovieDtos.ScrapeCandidateDto;
import java.io.IOException;
import java.io.InputStream;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.time.LocalDate;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;
import tools.jackson.databind.JsonNode;

@Slf4j
@Component
@RequiredArgsConstructor
public class TmdbMetadataProvider implements MetadataProvider {
    private static final int DEFAULT_MAX_RESULT_SIZE = 8;
    private static final int MAX_RESPONSE_BYTES = 4 * 1024 * 1024;
    private static final int MAX_PREVIEW_IMAGE_BYTES = 8 * 1024 * 1024;
    private static final String DEFAULT_BASE_URL = "https://api.themoviedb.org/3";
    private static final String SEARCH_STRATEGY_NORMALIZED_ONLY = "NORMALIZED_ONLY";
    private static final String SEARCH_STRATEGY_RAW_ONLY = "RAW_ONLY";
    private static final Duration CONNECT_TIMEOUT = Duration.ofSeconds(5);
    private static final Duration MAX_REQUEST_TIMEOUT = Duration.ofSeconds(8);
    private static final Duration SEARCH_BUDGET = Duration.ofSeconds(18);

    private final MediaRuntimeConfigService configService;
    private final SafeUrlValidator safeUrlValidator;
    private final OutboundProxyPort outboundProxy;

    /** 共享客户端：每次新建会泄漏选择器线程与连接池；重定向固定 NEVER，避免凭据被带到别的主机。 */
    private final HttpClient httpClient;

    /**
     * 兼容既有单测的构造器：不接出站代理。
     *
     * @param configService 媒体运行时配置
     * @param safeUrlValidator 出站地址校验器
     */
    public TmdbMetadataProvider(MediaRuntimeConfigService configService, SafeUrlValidator safeUrlValidator) {
        this(configService, safeUrlValidator, null);
    }

    /**
     * @param configService 媒体运行时配置
     * @param safeUrlValidator 出站地址校验器
     * @param outboundProxy 出站代理端口，可为空
     */
    @Autowired
    public TmdbMetadataProvider(
            MediaRuntimeConfigService configService,
            SafeUrlValidator safeUrlValidator,
            OutboundProxyPort outboundProxy
    ) {
        this.configService = configService;
        this.safeUrlValidator = safeUrlValidator;
        this.outboundProxy = outboundProxy;
        HttpClient.Builder builder = HttpClient.newBuilder()
                .connectTimeout(CONNECT_TIMEOUT)
                .followRedirects(HttpClient.Redirect.NEVER);
        if (outboundProxy != null) {
            builder.proxy(outboundProxy.proxySelector());
        }
        this.httpClient = builder.build();
    }

    @Override
    public String providerName() {
        return "TMDB";
    }

    @Override
    public boolean isEnabled() {
        return enabled();
    }

    @Override
    public boolean isConfigured() {
        return credential().configured();
    }

    @Override
    public Optional<ImagePreview> downloadImagePreview(String imageUrl) {
        if (!enabled() || imageUrl == null || imageUrl.isBlank()) {
            return Optional.empty();
        }
        URI target;
        try {
            target = URI.create(imageUrl.trim());
        } catch (IllegalArgumentException ex) {
            return Optional.empty();
        }
        // 拒绝查询参数、锚点与路径穿越，且要求目标路径必须严格位于配置的图床路径前缀之下，
        // 避免管理员将 tmdbImageBaseUrl 配在共享反代子路径下时被同源越权访问。
        if (target.getRawQuery() != null || target.getRawFragment() != null) {
            return Optional.empty();
        }
        String rawPath = target.getRawPath();
        if (rawPath == null || rawPath.isBlank() || rawPath.contains("..") || rawPath.contains("\\")) {
            return Optional.empty();
        }
        String lowerRawPath = rawPath.toLowerCase(Locale.ROOT);
        if (lowerRawPath.contains("%2e") || lowerRawPath.contains("%2f") || lowerRawPath.contains("%5c")) {
            return Optional.empty();
        }
        String decodedPath = target.getPath();
        if (decodedPath == null || decodedPath.contains("..") || decodedPath.contains("\\")) {
            return Optional.empty();
        }
        String imageBase = trimTrailingSlash(configService.tmdbImageBaseUrl());
        URI normalizedTarget = target.normalize();
        if (!isWithinConfiguredImageBasePath(imageBase, normalizedTarget)) {
            return Optional.empty();
        }
        try {
            URI validated = outboundProxy == null
                    ? OutboundEndpointRules.requireConfiguredEndpoint(imageBase, normalizedTarget, safeUrlValidator)
                    : OutboundEndpointRules.requireConfiguredEndpoint(
                            imageBase, normalizedTarget, safeUrlValidator, outboundProxy);
            HttpRequest request = HttpRequest.newBuilder(validated)
                    .timeout(requestTimeout())
                    .header("Accept", "image/*")
                    .GET()
                    .build();
            HttpResponse<InputStream> response = httpClient.send(request, HttpResponse.BodyHandlers.ofInputStream());
            try (InputStream body = response.body()) {
                int status = response.statusCode();
                if (status < 200 || status >= 300) {
                    log.debug("TMDB 预览图拉取失败: status={}, host={}", status, validated.getHost());
                    return Optional.empty();
                }
                byte[] bytes = BoundedHttpResponses.readBytes(body, MAX_PREVIEW_IMAGE_BYTES);
                if (bytes.length < 32) {
                    return Optional.empty();
                }
                String contentType = response.headers()
                        .firstValue("Content-Type")
                        .map(value -> value.split(";")[0].trim().toLowerCase(Locale.ROOT))
                        .orElse("image/jpeg");
                if (!contentType.startsWith("image/") || contentType.contains("svg")) {
                    return Optional.empty();
                }
                return Optional.of(new ImagePreview(bytes, contentType));
            }
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            return Optional.empty();
        } catch (IOException | RuntimeException ex) {
            log.debug("TMDB 预览图拉取异常: host={}, message={}", target.getHost(), ex.getMessage());
            return Optional.empty();
        }
    }

    private boolean isWithinConfiguredImageBasePath(String imageBase, URI normalizedTarget) {
        URI baseUri;
        try {
            baseUri = URI.create(imageBase).normalize();
        } catch (IllegalArgumentException ex) {
            return false;
        }
        String basePath = baseUri.getPath();
        String targetPath = normalizedTarget.getPath();
        if (targetPath == null || targetPath.isBlank()) {
            return false;
        }
        if (basePath == null || basePath.isBlank() || "/".equals(basePath)) {
            return targetPath.startsWith("/") && targetPath.length() > 1;
        }
        String requiredPrefix = basePath.endsWith("/") ? basePath : basePath + "/";
        return targetPath.startsWith(requiredPrefix) && targetPath.length() > requiredPrefix.length();
    }

    @Override
    public List<ScrapeCandidateDto> search(FileNameGuess guess) {
        if (!enabled()) {
            log.debug("TMDB 提供器未启用，跳过搜索");
            return List.of();
        }
        TmdbCredential credential = credential();
        if (!credential.configured()) {
            log.debug("TMDB API Key / Access Token 未配置，跳过搜索");
            return List.of();
        }
        boolean tv = guess.seasonNumber() != null || guess.episodeNumber() != null;
        // 检索词只能从文件名推导，日志是事后唯一能还原「搜了什么」的证据。
        log.info("TMDB 开始搜索: type={}, title={}, year={}, season={}, episode={}",
                tv ? "TV" : "MOVIE", guess.title(), guess.year(),
                guess.seasonNumber(), guess.episodeNumber());

        // 第一轮：按解析结果搜索（tv 或 movie）
        // 首轮与回退共用一个预算：单个请求的超时已由客户端控制，这里限制总变体数。
        long deadlineNanos = System.nanoTime() + SEARCH_BUDGET.toNanos();
        List<ScrapeCandidateDto> result = searchWithType(guess, credential, tv, deadlineNanos);
        if (!result.isEmpty()) {
            return result;
        }

        // 第二轮：回退到另一种类型搜索（主流媒体管理器的标准做法）
        boolean fallbackTv = !tv;
        log.info("TMDB 首轮搜索无结果，回退搜索: fallbackType={}", fallbackTv ? "TV" : "MOVIE");
        result = searchWithType(guess, credential, fallbackTv, deadlineNanos);
        if (!result.isEmpty()) {
            log.info("TMDB 回退搜索命中: type={}, candidates={}", fallbackTv ? "TV" : "MOVIE", result.size());
        }
        return result;
    }

    private List<ScrapeCandidateDto> searchWithType(
            FileNameGuess guess, TmdbCredential credential, boolean tv, long deadlineNanos
    ) {
        for (String query : searchQueries(guess.title())) {
            if (System.nanoTime() > deadlineNanos) {
                log.warn("TMDB 搜索超出总预算，停止后续变体: type={}", tv ? "TV" : "MOVIE");
                break;
            }
            log.debug("TMDB 查询: type={}, query={}, includeYear=true, year={}",
                    tv ? "TV" : "MOVIE", query, guess.year());
            List<ScrapeCandidateDto> candidates = requestCandidates(guess, credential, query, true, tv);
            if (!candidates.isEmpty()) {
                candidates = enrichDetail(candidates, credential, tv);
                log.info("TMDB 搜索命中: type={}, candidates={}", tv ? "TV" : "MOVIE", candidates.size());
                return candidates;
            }
            if (guess.year() != null) {
                log.debug("TMDB 查询: type={}, query={}, includeYear=false", tv ? "TV" : "MOVIE", query);
                candidates = requestCandidates(guess, credential, query, false, tv);
                if (!candidates.isEmpty()) {
                    candidates = enrichDetail(candidates, credential, tv);
                }
                log.info("TMDB 搜索命中(无年份过滤): type={}, candidates={}",
                        tv ? "TV" : "MOVIE", candidates.size());
                if (!candidates.isEmpty()) {
                    return candidates;
                }
            }
        }
        return List.of();
    }

    private boolean enabled() {
        return configService.metadataProvidersEnabled() && configService.tmdbEnabled();
    }

    private List<ScrapeCandidateDto> requestCandidates(
            FileNameGuess guess,
            TmdbCredential credential,
            String queryText,
            boolean includeYear,
            boolean tv
    ) {
        try {
            URI uri = searchUri(guess, credential, queryText, includeYear, tv);
            log.debug("TMDB 请求: uri={}", safeUri(uri));
            HttpRequest request = requestBuilder(uri, credential).GET().build();
            BoundedResponse response = sendBounded(request);
            int status = response.statusCode();
            if (status < 200 || status >= 300) {
                logUpstreamFailure(status, response.body(), tv);
                if (status == 401 || status == 403) {
                    throw new BusinessException(ErrorCode.MEDIA_PROVIDER_AUTH_FAILED,
                            "TMDB 拒绝访问，请检查 API Key 或 Access Token");
                }
                if (status == 407) {
                    throw new BusinessException(ErrorCode.MEDIA_PROVIDER_CONFIG_INVALID,
                            "代理要求认证，请检查 media.tmdb.proxy-url");
                }
                if (status == 429) {
                    throw new BusinessException(ErrorCode.MEDIA_PROVIDER_RATE_LIMITED,
                            "TMDB 请求过于频繁，请稍后重试");
                }
                if (status >= 500) {
                    throw new MetadataProviderUnavailableException(providerName(), "HTTP " + status, null);
                }
                // 400/404 属于提供器正常应答：确实是「没搜到」。
                return List.of();
            }
            String body = response.body();
            log.info("TMDB API 返回: type={}, status={}, bodyLength={}",
                    tv ? "TV" : "MOVIE", response.statusCode(), body.length());
            return parseCandidates(body, tv);
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            log.warn("TMDB 请求被中断");
            return List.of();
        } catch (BusinessException ex) {
            // 基址与安全策略拒绝属于配置问题：原样上抛，不改写成「无法连接」。
            log.warn("TMDB 出站地址被安全策略拒绝: message={}", ex.getMessage());
            throw ex;
        } catch (IOException ex) {
            // 传输层失败上抛，否则会被上层当成「没有候选」。
            log.warn("TMDB 请求异常: errorType={}", ex.getClass().getSimpleName(), ex);
            throw new MetadataProviderUnavailableException(providerName(), ex.getClass().getSimpleName(), ex);
        } catch (RuntimeException ex) {
            // 解析异常按「本次无结果」处理，避免一条脏响应打断整轮刮削。
            log.warn("TMDB 响应处理异常: errorType={}", ex.getClass().getSimpleName(), ex);
            return List.of();
        }
    }

    /**
     * 记录上游拒绝原因：TMDB 在非 2xx 时返回 status_message，缺了它无法区分 Key 失效与代理拦截。
     */
    private void logUpstreamFailure(int status, String body, boolean tv) {
        String upstream = "";
        try {
            upstream = JsonSupport.readTree(body == null ? "" : body).path("status_message").asString("");
        } catch (RuntimeException ignored) {
            // 响应体不是 JSON（例如代理返回的 HTML 错误页）时只记录状态码。
        }
        log.warn("TMDB 请求失败: status={}, type={}, upstream={}",
                status, tv ? "TV" : "MOVIE", upstream.length() > 200 ? upstream.substring(0, 200) : upstream);
    }

    private URI searchUri(FileNameGuess guess, TmdbCredential credential, String queryText, boolean includeYear, boolean tv) {
        String path = tv ? "/search/tv" : "/search/movie";
        StringBuilder query = new StringBuilder();
        if (!credential.useBearer()) {
            query.append("api_key=").append(url(credential.apiKey())).append("&");
        }
        query.append("query=").append(url(queryText))
                .append("&language=").append(url(language()))
                .append("&include_adult=").append(configService.tmdbIncludeAdult())
                .append("&page=1");
        if (includeYear && guess.year() != null) {
            query.append(tv ? "&first_air_date_year=" : "&primary_release_year=").append(guess.year());
        }
        return apiUri(path, query);
    }

    /** 清除中文/西方季集标记的正则 */
    private static final Pattern CLEAN_SEASON_EPISODE = Pattern.compile(
            "(?:第[一二三四五六七八九十百\\d]+[季部][\\s.\\-_]?[Ee]?[Pp]?\\d{0,3})"
            + "|(?:第\\d{1,3}[集话話回])"
            + "|(?i)[Ss]\\d{1,2}[ ._-]?[Ee]\\d{1,2}"
            + "|(?:[Ee][Pp]?\\.?\\d{1,3})"
            + "|(?:\\s[-_ ]\\d{1,3}\\s*$)");

    private Set<String> searchQueries(String title) {
        LinkedHashSet<String> queries = new LinkedHashSet<>();
        String strategy = configService.tmdbSearchQueriesStrategy().trim().toUpperCase(Locale.ROOT);
        if (SEARCH_STRATEGY_RAW_ONLY.equals(strategy)) {
            String raw = title == null ? "" : title.trim();
            if (!raw.isBlank()) {
                queries.add(raw);
            }
            return queries;
        }
        String normalized = normalizeTitle(title);
        if (!normalized.isBlank()) {
            queries.add(normalized);
        }
        if (SEARCH_STRATEGY_NORMALIZED_ONLY.equals(strategy)) {
            return queries;
        }
        // 清除季集标记，提取干净的作品名
        String cleaned = CLEAN_SEASON_EPISODE.matcher(normalized).replaceAll(" ")
                .replaceAll("[._-]+", " ").replaceAll("\\s+", " ").trim();
        if (!cleaned.isBlank() && !cleaned.equals(normalized)) {
            queries.add(cleaned);
        }
        String withoutBrackets = normalized.replaceAll("[（(【\\[].*?[）)】\\]]", " ").replaceAll("\\s+", " ").trim();
        if (!withoutBrackets.isBlank() && !withoutBrackets.equals(normalized)) {
            queries.add(withoutBrackets);
        }
        return queries;
    }

    private String normalizeTitle(String title) {
        if (title == null) {
            return "";
        }
        return title.replaceAll("[._-]+", " ").replaceAll("\\s+", " ").trim();
    }

    private List<ScrapeCandidateDto> parseCandidates(String body, boolean tv) {
        JsonNode json = JsonSupport.readTree(body);
        JsonNode results = json.path("results");
        if (!results.isArray() || results.isEmpty()) {
            log.info("TMDB 解析结果为空: totalResults=0");
            return List.of();
        }
        int totalResults = json.path("total_results").asInt();
        log.info("TMDB 解析候选: totalResults={}, returnedResults={}, tv={}", totalResults, results.size(), tv);
        List<ScrapeCandidateDto> candidates = new ArrayList<>();
        int maxResults = maxResults();
        for (int index = 0; index < results.size() && candidates.size() < maxResults; index++) {
            JsonNode item = results.get(index);
            String title = text(item, tv ? "name" : "title");
            if (title.isBlank()) {
                continue;
            }
            String dateStr = text(item, tv ? "first_air_date" : "release_date");
            LocalDate releaseDate = parseDate(dateStr);
            candidates.add(new ScrapeCandidateDto(
                    providerName(),
                    String.valueOf(item.hasNonNull("id") ? item.path("id").asInt() : null),
                    title,
                    text(item, "original_title").isBlank() ? text(item, "original_name") : text(item, "original_title"),
                    releaseDate,
                    releaseDate != null ? releaseDate.getYear() : null,
                    text(item, "overview"),
                    posterUrl(text(item, "poster_path")),
                    backdropUrl(text(item, "backdrop_path")),
                    null,
                    item.hasNonNull("vote_average") ? item.path("vote_average").asDouble() : null,
                    null,
                    null, null, null, null, null, null, null, null, null, null, null
            ));
        }
        log.info("TMDB 候选列表: title={}, count={}, items={}",
                candidates.isEmpty() ? "(none)" : candidates.get(0).title(),
                candidates.size(),
                candidates.stream().map(ScrapeCandidateDto::title).toList());
        return candidates;
    }

    @Override
    public Optional<ScrapeCandidateDto> fetchByExternalId(String externalId, boolean tv) {
        if (!enabled() || externalId == null || externalId.isBlank()) {
            return Optional.empty();
        }
        String normalizedId = externalId.trim();
        if (!normalizedId.chars().allMatch(Character::isDigit)) {
            return Optional.empty();
        }
        TmdbCredential credential = credential();
        if (!credential.configured()) {
            return Optional.empty();
        }
        try {
            String path = tv ? "/tv/" + normalizedId : "/movie/" + normalizedId;
            StringBuilder query = new StringBuilder();
            if (!credential.useBearer()) {
                query.append("api_key=").append(url(credential.apiKey())).append("&");
            }
            query.append("language=").append(url(language()));
            URI uri = apiUri(path, query);
            HttpRequest request = requestBuilder(uri, credential).GET().build();
            BoundedResponse response = sendBounded(request);
            if (response.statusCode() < 200 || response.statusCode() >= 300) {
                log.warn("TMDB 按外部 ID 拉取详情失败: status={}, externalId={}, tv={}",
                        response.statusCode(), normalizedId, tv);
                return Optional.empty();
            }
            JsonNode detail = JsonSupport.readTree(response.body());
            String title = text(detail, tv ? "name" : "title");
            if (title.isBlank()) {
                return Optional.empty();
            }
            LocalDate releaseDate = parseDate(text(detail, tv ? "first_air_date" : "release_date"));
            ScrapeCandidateDto stub = new ScrapeCandidateDto(
                    providerName(),
                    normalizedId,
                    title,
                    text(detail, tv ? "original_name" : "original_title"),
                    releaseDate,
                    releaseDate != null ? releaseDate.getYear() : null,
                    text(detail, "overview"),
                    posterUrl(text(detail, "poster_path")),
                    backdropUrl(text(detail, "backdrop_path")),
                    null,
                    detail.hasNonNull("vote_average") ? detail.path("vote_average").asDouble() : null,
                    null,
                    null, null, null, null, null, null, null, null, null, null, null
            );
            return Optional.of(buildEnrichedCandidate(stub, detail, credential, tv));
        } catch (IOException ex) {
            throw new MetadataProviderUnavailableException(providerName(), "TMDB 详情拉取网络异常", ex);
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            throw new MetadataProviderUnavailableException(providerName(), "TMDB 详情拉取被中断", ex);
        } catch (Exception ex) {
            log.warn("TMDB 按外部 ID 解析详情异常: externalId={}, message={}", normalizedId, ex.getMessage());
            return Optional.empty();
        }
    }

    private ScrapeCandidateDto buildEnrichedCandidate(
            ScrapeCandidateDto top,
            JsonNode detail,
            TmdbCredential credential,
            boolean tv
    ) {
        Integer runtime = null;
        if (tv) {
            JsonNode episodeRunTime = detail.path("episode_run_time");
            if (episodeRunTime.isArray() && !episodeRunTime.isEmpty()) {
                runtime = episodeRunTime.hasNonNull(0) ? episodeRunTime.get(0).asInt() : null;
            }
        } else {
            runtime = detail.hasNonNull("runtime") ? detail.path("runtime").asInt() : null;
        }
        String imdbId = text(detail, "imdb_id");
        ImageFallback imageFallback = imageFallback(top, credential, tv);
        String posterUrl = posterUrl(text(detail, "poster_path"));
        String backdropUrl = backdropUrl(text(detail, "backdrop_path"));

        List<String> genres = TmdbMetadataJson.extractGenreNames(detail.path("genres"));
        String tagline = detail.path("tagline").asString(null);
        Integer voteCount = detail.hasNonNull("vote_count") ? detail.path("vote_count").asInt() : null;
        Double popularity = detail.hasNonNull("popularity") ? detail.path("popularity").asDouble() : null;
        String originalLanguage = text(detail, "original_language");
        List<Map<String, Object>> studios = TmdbMetadataJson.parseStudios(
                detail.path("production_companies"), detail.path("networks"));
        List<Map<String, Object>> countries = TmdbMetadataJson.parseCountries(
                detail.path("production_countries"), detail.path("origin_country"));
        String status = TmdbMetadataJson.parseStatus(detail);
        List<CastMemberDto> cast = List.of();
        List<CrewMemberDto> crew = List.of();
        try {
            var credits = fetchCredits(top.externalId(), credential, tv);
            cast = credits.cast();
            crew = credits.crew();
        } catch (Exception ex) {
            log.warn("TMDB 演职员获取异常: externalId={}, message={}", top.externalId(), ex.getMessage());
        }
        String contentRating = fetchContentRating(top.externalId(), credential, tv);
        List<String> screenshotUrls = fetchScreenshots(top.externalId(), credential, tv);

        return new ScrapeCandidateDto(
                top.provider(),
                top.externalId(),
                top.title(),
                text(detail, tv ? "original_name" : "original_title"),
                top.releaseDate(),
                top.year(),
                text(detail, "overview"),
                posterUrl == null ? imageFallback.posterUrl() : posterUrl,
                backdropUrl == null ? imageFallback.backdropUrl() : backdropUrl,
                runtime,
                detail.hasNonNull("vote_average") ? detail.path("vote_average").asDouble() : null,
                imdbId.isBlank() ? null : imdbId,
                genres, cast, crew, voteCount,
                contentRating,
                tagline == null || tagline.isBlank() ? null : tagline,
                popularity, originalLanguage, studios, countries, screenshotUrls, status
        );
    }

    private List<ScrapeCandidateDto> enrichDetail(List<ScrapeCandidateDto> candidates, TmdbCredential credential, boolean tv) {
        if (candidates.isEmpty()) {
            return candidates;
        }
        ScrapeCandidateDto top = candidates.get(0);
        try {
            String path = tv ? "/tv/" + top.externalId() : "/movie/" + top.externalId();
            StringBuilder query = new StringBuilder();
            if (!credential.useBearer()) {
                query.append("api_key=").append(url(credential.apiKey())).append("&");
            }
            query.append("language=").append(url(language()));
            URI uri = apiUri(path, query);
            HttpRequest request = requestBuilder(uri, credential).GET().build();
            BoundedResponse response = sendBounded(request);
            if (response.statusCode() >= 200 && response.statusCode() < 300) {
                String body = response.body();
                JsonNode detail = JsonSupport.readTree(body);
                log.info("TMDB 详情返回: externalId={}, bodyLength={}", top.externalId(), body.length());
                ScrapeCandidateDto enriched = buildEnrichedCandidate(top, detail, credential, tv);
                List<ScrapeCandidateDto> enrichedList = new ArrayList<>();
                enrichedList.add(enriched);
                enrichedList.addAll(candidates.subList(1, candidates.size()));
                log.info("TMDB 详情补充完成: externalId={}, runtime={}, imdbId={}, genres={}, cast={}, crew={}, contentRating={}",
                        top.externalId(), enriched.runtimeMinutes(), enriched.imdbId(),
                        enriched.genres() == null ? 0 : enriched.genres().size(),
                        enriched.castMembers() == null ? 0 : enriched.castMembers().size(),
                        enriched.crewMembers() == null ? 0 : enriched.crewMembers().size(),
                        enriched.contentRating());
                return enrichedList;
            }
            log.warn("TMDB 详情请求失败: status={}, externalId={}", response.statusCode(), top.externalId());
        } catch (Exception ex) {
            log.warn("TMDB 详情获取异常: externalId={}, message={}", top.externalId(), ex.getMessage());
        }
        return candidates;
    }

    private record CreditsResult(List<CastMemberDto> cast, List<CrewMemberDto> crew) {}

    private CreditsResult fetchCredits(String externalId, TmdbCredential credential, boolean tv) {
        String path = tv ? "/tv/" + externalId + "/credits" : "/movie/" + externalId + "/credits";
        StringBuilder query = new StringBuilder();
        if (!credential.useBearer()) {
            query.append("api_key=").append(url(credential.apiKey())).append("&");
        }
        query.append("language=").append(url(language()));
        try {
            URI uri = apiUri(path, query);
            HttpRequest request = requestBuilder(uri, credential).GET().build();
            BoundedResponse response = sendBounded(request);
            if (response.statusCode() < 200 || response.statusCode() >= 300) {
                log.warn("TMDB 演职员请求失败: status={}, externalId={}", response.statusCode(), externalId);
                return new CreditsResult(List.of(), List.of());
            }
            JsonNode json = JsonSupport.readTree(response.body());
            List<CastMemberDto> cast = new ArrayList<>();
            JsonNode castArray = json.path("cast");
            if (castArray.isArray()) {
                int limit = Math.min(castArray.size(), 20);
                for (int i = 0; i < limit; i++) {
                    JsonNode c = castArray.get(i);
                    cast.add(new CastMemberDto(
                            text(c, "name"),
                            text(c, "character"),
                            profileUrl(text(c, "profile_path")),
                            c.hasNonNull("order") ? c.path("order").asInt() : null
                    ));
                }
            }
            List<CrewMemberDto> crew = new ArrayList<>();
            JsonNode crewArray = json.path("crew");
            if (crewArray.isArray()) {
                int limit = Math.min(crewArray.size(), 20);
                for (int i = 0; i < limit; i++) {
                    JsonNode c = crewArray.get(i);
                    crew.add(new CrewMemberDto(
                            text(c, "name"),
                            text(c, "job"),
                            text(c, "department"),
                            profileUrl(text(c, "profile_path"))
                    ));
                }
            }
            log.info("TMDB 演职员获取完成: externalId={}, cast={}, crew={}", externalId, cast.size(), crew.size());
            return new CreditsResult(cast, crew);
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            return new CreditsResult(List.of(), List.of());
        } catch (Exception ex) {
            log.warn("TMDB 演职员获取异常: externalId={}, message={}", externalId, ex.getMessage());
            return new CreditsResult(List.of(), List.of());
        }
    }

    private String fetchContentRating(String externalId, TmdbCredential credential, boolean tv) {
        String path = tv ? "/tv/" + externalId + "/content_ratings" : "/movie/" + externalId + "/release_dates";
        StringBuilder query = new StringBuilder();
        if (!credential.useBearer()) {
            query.append("api_key=").append(url(credential.apiKey())).append("&");
        }
        try {
            URI uri = apiUri(path, query);
            HttpRequest request = requestBuilder(uri, credential).GET().build();
            BoundedResponse response = sendBounded(request);
            if (response.statusCode() < 200 || response.statusCode() >= 300) {
                return null;
            }
            JsonNode json = JsonSupport.readTree(response.body());
            if (tv) {
                JsonNode results = json.path("results");
                if (results.isArray()) {
                    for (int i = 0; i < results.size(); i++) {
                        JsonNode entry = results.get(i);
                        if ("US".equals(text(entry, "iso_3166_1"))) {
                            String rating = text(entry, "rating");
                            return rating.isBlank() ? null : rating;
                        }
                    }
                    if (!results.isEmpty()) {
                        String rating = text(results.get(0), "rating");
                        return rating.isBlank() ? null : rating;
                    }
                }
            } else {
                JsonNode results = json.path("results");
                if (results.isArray()) {
                    for (int i = 0; i < results.size(); i++) {
                        JsonNode entry = results.get(i);
                        if ("US".equals(text(entry, "iso_3166_1"))) {
                            JsonNode releaseDates = entry.path("release_dates");
                            if (releaseDates.isArray()) {
                                for (int j = 0; j < releaseDates.size(); j++) {
                                    String cert = text(releaseDates.get(j), "certification");
                                    if (!cert.isBlank()) {
                                        return cert;
                                    }
                                }
                            }
                        }
                    }
                }
            }
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
        } catch (Exception ex) {
            log.warn("TMDB 内容分级获取异常: externalId={}, message={}", externalId, ex.getMessage());
        }
        return null;
    }

    private String profileUrl(String path) {
        return imageUrl(path, "w185");
    }

    private ImageFallback imageFallback(ScrapeCandidateDto top, TmdbCredential credential, boolean tv) {
        if ((top.posterUrl() != null && !top.posterUrl().isBlank())
                && (top.backdropUrl() != null && !top.backdropUrl().isBlank())) {
            return new ImageFallback(top.posterUrl(), top.backdropUrl());
        }
        try {
            String path = tv ? "/tv/" + top.externalId() + "/images" : "/movie/" + top.externalId() + "/images";
            StringBuilder query = new StringBuilder();
            if (!credential.useBearer()) {
                query.append("api_key=").append(url(credential.apiKey())).append("&");
            }
            query.append("include_image_language=")
                    .append(url(imageLanguages()));
            URI uri = apiUri(path, query);
            HttpRequest request = requestBuilder(uri, credential).GET().build();
            BoundedResponse response = sendBounded(request);
            if (response.statusCode() < 200 || response.statusCode() >= 300) {
                log.warn("TMDB 图片请求失败: status={}, externalId={}", response.statusCode(), top.externalId());
                return new ImageFallback(top.posterUrl(), top.backdropUrl());
            }
            JsonNode json = JsonSupport.readTree(response.body());
            String posterUrl = top.posterUrl() == null || top.posterUrl().isBlank()
                    ? posterUrl(firstImagePath(json.path("posters")))
                    : top.posterUrl();
            String backdropUrl = top.backdropUrl() == null || top.backdropUrl().isBlank()
                    ? backdropUrl(firstImagePath(json.path("backdrops")))
                    : top.backdropUrl();
            return new ImageFallback(posterUrl, backdropUrl);
        } catch (Exception ex) {
            log.warn("TMDB 图片兜底获取异常: externalId={}, message={}", top.externalId(), ex.getMessage());
            return new ImageFallback(top.posterUrl(), top.backdropUrl());
        }
    }

    private String firstImagePath(JsonNode images) {
        if (images == null || !images.isArray() || images.isEmpty()) {
            return null;
        }
        for (int index = 0; index < images.size(); index++) {
            String filePath = text(images.get(index), "file_path");
            if (!filePath.isBlank()) {
                return filePath;
            }
        }
        return null;
    }

    private String posterUrl(String path) {
        return imageUrl(path, "w500");
    }

    private String backdropUrl(String path) {
        return imageUrl(path, "w1280");
    }

    private String imageUrl(String path, String size) {
        if (path == null || path.isBlank()) {
            return null;
        }
        return configService.tmdbImageBaseUrl() + "/" + size + path;
    }

    private LocalDate parseDate(String date) {
        if (date == null || date.length() < 10) {
            return null;
        }
        try {
            return LocalDate.parse(date.substring(0, 10));
        } catch (DateTimeParseException ex) {
            return null;
        }
    }

    private String text(JsonNode item, String key) {
        String value = item.path(key).asString(null);
        return value == null ? "" : value.trim();
    }

    private String url(String value) {
        return URLEncoder.encode(value == null ? "" : value, StandardCharsets.UTF_8);
    }

    private HttpRequest.Builder requestBuilder(URI uri, TmdbCredential credential) {
        HttpRequest.Builder builder = HttpRequest.newBuilder(uri)
                .timeout(requestTimeout())
                .header("Accept", "application/json");
        if (credential.useBearer()) {
            builder.header("Authorization", "Bearer " + credential.accessToken());
        }
        return builder;
    }

    private Duration requestTimeout() {
        int seconds = configService.tmdbTimeoutSeconds();
        if (seconds < 3) {
            seconds = 3;
        }
        if (seconds > 120) {
            seconds = 120;
        }
        return Duration.ofSeconds(seconds);
    }

    private String language() {
        String language = configService.tmdbLanguage().trim();
        return language.isBlank() ? "zh-CN" : language;
    }

    private String imageLanguages() {
        String language = language();
        String prefix = language.contains("-") ? language.substring(0, language.indexOf('-')) : language;
        LinkedHashSet<String> values = new LinkedHashSet<>();
        values.add(language);
        values.add(prefix);
        values.add("en");
        values.add("null");
        return String.join(",", values);
    }

    private int maxResults() {
        int value = configService.tmdbMaxResults();
        if (value < 1) {
            return 1;
        }
        return Math.min(value, 20);
    }

    private TmdbCredential credential() {
        return new TmdbCredential(
                configService.tmdbApiKey(),
                configService.tmdbAccessToken(),
                apiVersion()
        );
    }

    private int apiVersion() {
        return apiVersion(configService.tmdbBaseUrl());
    }

    private int apiVersion(String baseUrl) {
        String normalized = trimTrailingSlash(baseUrl);
        Matcher matcher = Pattern.compile("/(\\d+)(?:/|$)").matcher(normalized);
        int version = 3;
        while (matcher.find()) {
            version = Integer.parseInt(matcher.group(1));
        }
        return version;
    }

    private URI apiUri(String path, CharSequence query) {
        String base = normalizedApiBaseUrl(configService.tmdbBaseUrl());
        URI target = URI.create(base + path + "?" + query);
        return outboundProxy == null
                ? OutboundEndpointRules.requireConfiguredEndpoint(base, target, safeUrlValidator)
                : OutboundEndpointRules.requireConfiguredEndpoint(base, target, safeUrlValidator, outboundProxy);
    }

    private String normalizedApiBaseUrl(String value) {
        String base = trimTrailingSlash(value);
        Matcher matcher = Pattern.compile("/(3|4)(?:/|$)").matcher(base);
        if (matcher.find()) {
            return base.substring(0, matcher.start() + 2);
        }
        return base + "/3";
    }

    private String safeUri(URI uri) {
        String text = uri.toString();
        return text.replaceAll("api_key=[^&]+", "api_key=***");
    }

    private String trimTrailingSlash(String value) {
        if (value == null || value.isBlank()) {
            return DEFAULT_BASE_URL;
        }
        return value.endsWith("/") ? value.substring(0, value.length() - 1) : value;
    }

    private record TmdbCredential(String apiKey, String accessToken, int apiVersion) {
        private boolean configured() {
            return (apiKey != null && !apiKey.isBlank()) || (accessToken != null && !accessToken.isBlank());
        }

        /** 配了 Token 就一律走 Bearer：api_key 拼在 URL 里会随日志、代理与异常链扩散。 */
        private boolean useBearer() {
            return accessToken != null && !accessToken.isBlank();
        }
    }

    private BoundedResponse sendBounded(HttpRequest request) throws IOException, InterruptedException {
        HttpResponse<InputStream> response = httpClient.send(request, HttpResponse.BodyHandlers.ofInputStream());
        return new BoundedResponse(
                response.statusCode(),
                BoundedHttpResponses.readUtf8(response, MAX_RESPONSE_BYTES)
        );
    }

    private record BoundedResponse(int statusCode, String body) {
    }

    private record ImageFallback(String posterUrl, String backdropUrl) {
    }

    private static final int MAX_SCREENSHOTS = 12;

    private List<String> fetchScreenshots(String externalId, TmdbCredential credential, boolean tv) {
        try {
            String path = tv ? "/tv/" + externalId + "/images" : "/movie/" + externalId + "/images";
            StringBuilder query = new StringBuilder();
            if (!credential.useBearer()) {
                query.append("api_key=").append(url(credential.apiKey())).append("&");
            }
            query.append("include_image_language=")
                    .append(url(imageLanguages()));
            URI uri = apiUri(path, query);
            HttpRequest request = requestBuilder(uri, credential).GET().build();
            BoundedResponse response = sendBounded(request);
            if (response.statusCode() < 200 || response.statusCode() >= 300) {
                log.warn("TMDB 剧照请求失败: status={}, externalId={}", response.statusCode(), externalId);
                return List.of();
            }
            JsonNode json = JsonSupport.readTree(response.body());
            JsonNode backdrops = json.path("backdrops");
            if (!backdrops.isArray() || backdrops.isEmpty()) {
                return List.of();
            }
            List<String> urls = new ArrayList<>();
            for (int i = 0; i < backdrops.size() && urls.size() < MAX_SCREENSHOTS; i++) {
                JsonNode img = backdrops.get(i);
                String filePath = text(img, "file_path");
                if (!filePath.isBlank()) {
                    urls.add(backdropUrl(filePath));
                }
            }
            log.info("TMDB 剧照获取完成: externalId={}, count={}", externalId, urls.size());
            return urls;
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            return List.of();
        } catch (Exception ex) {
            log.warn("TMDB 剧照获取异常: externalId={}, message={}", externalId, ex.getMessage());
            return List.of();
        }
    }
}
