package com.omninest.modules.reader.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.json.JsonSupport;
import com.omninest.common.security.BoundedHttpResponses;
import com.omninest.common.security.OutboundEndpointRules;
import com.omninest.common.security.OutboundProxyPort;
import com.omninest.common.security.SafeUrlValidator;
import com.omninest.modules.reader.service.model.ReaderCoverDraft;
import java.io.IOException;
import java.io.InputStream;
import java.net.InetSocketAddress;
import java.net.Proxy;
import java.net.ProxySelector;
import java.net.SocketAddress;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;
import tools.jackson.databind.JsonNode;

/**
 * 阅读器多源刮削与远程封面下载共享出站客户端。
 *
 * <p>集中持有单一 {@link HttpClient}（禁用自动重定向），统一校验配置基址与公网封面地址，
 * 并通过 {@code reader.scrape.proxy-url} 支持国内代理出站，避免多 Provider 重复建客户端或绕过 SSRF 闸门。
 */
@Slf4j
@Component
public class ReaderOutboundHttpClient {

    private static final Duration CONNECT_TIMEOUT = Duration.ofSeconds(8);
    private static final Duration DEFAULT_REQUEST_TIMEOUT = Duration.ofSeconds(12);
    private static final int MAX_JSON_BYTES = 4 * 1024 * 1024;
    private static final int MAX_COVER_BYTES = 16 * 1024 * 1024;
    private static final int MAX_COVER_URL_LENGTH = 2048;
    private static final String DEFAULT_USER_AGENT = "OmniNest/1.0 (ReaderMetadata; +https://omninest.local)";

    /** 允许经服务端代理预览与下载的图书封面托管域名后缀白名单（含 Bangumi/Google Books/Open Library/豆瓣）。 */
    private static final Set<String> ALLOWED_COVER_HOST_SUFFIXES = Set.of(
            "bgm.tv",
            "bangumi.tv",
            "chii.in",
            "books.google.com",
            "googleusercontent.com",
            "openlibrary.org",
            "archive.org",
            "doubanio.com"
    );

    /** 单次请求周期内钉死的代理地址，避免配置热清除瞬间跳过 DNS 校验并回落直连。 */
    private final ThreadLocal<URI> activeRequestProxy = new ThreadLocal<>();

    private final ReaderRuntimeConfigService configService;
    private final SafeUrlValidator safeUrlValidator;
    private final HttpClient directClient;
    private final HttpClient proxyAwareClient;

    public ReaderOutboundHttpClient(
            ReaderRuntimeConfigService configService,
            SafeUrlValidator safeUrlValidator
    ) {
        this.configService = configService;
        this.safeUrlValidator = safeUrlValidator;
        this.directClient = HttpClient.newBuilder()
                .connectTimeout(CONNECT_TIMEOUT)
                .followRedirects(HttpClient.Redirect.NEVER)
                .build();
        this.proxyAwareClient = HttpClient.newBuilder()
                .connectTimeout(CONNECT_TIMEOUT)
                .followRedirects(HttpClient.Redirect.NEVER)
                .proxy(new DynamicReaderProxySelector())
                .build();
    }

    /**
     * 发起 GET JSON 请求；[useConfiguredProxy] 为 true 时按 `reader.scrape.proxy-url` 路由。
     */
    public JsonNode getJson(
            String configuredBaseUrl,
            URI target,
            Map<String, String> headers,
            boolean useConfiguredProxy
    ) throws IOException, InterruptedException {
        Optional<URI> configuredProxy = useConfiguredProxy ? resolveConfiguredProxy() : Optional.empty();
        URI validated = validateEndpoint(configuredBaseUrl, target, configuredProxy);
        HttpRequest.Builder builder = HttpRequest.newBuilder(validated)
                .timeout(DEFAULT_REQUEST_TIMEOUT)
                .header("Accept", "application/json")
                .header("User-Agent", DEFAULT_USER_AGENT)
                .GET();
        headers.forEach(builder::header);
        return sendAndReadJson(builder.build(), configuredProxy);
    }

    /**
     * 发起 POST JSON 请求（供 Bangumi v0 搜索接口使用）。
     */
    public JsonNode postJson(
            String configuredBaseUrl,
            URI target,
            String jsonBody,
            Map<String, String> headers,
            boolean useConfiguredProxy
    ) throws IOException, InterruptedException {
        Optional<URI> configuredProxy = useConfiguredProxy ? resolveConfiguredProxy() : Optional.empty();
        URI validated = validateEndpoint(configuredBaseUrl, target, configuredProxy);
        HttpRequest.Builder builder = HttpRequest.newBuilder(validated)
                .timeout(DEFAULT_REQUEST_TIMEOUT)
                .header("Accept", "application/json")
                .header("Content-Type", "application/json; charset=UTF-8")
                .header("User-Agent", DEFAULT_USER_AGENT)
                .POST(HttpRequest.BodyPublishers.ofString(jsonBody, StandardCharsets.UTF_8));
        headers.forEach(builder::header);
        return sendAndReadJson(builder.build(), configuredProxy);
    }

    private static final int MAX_COVER_REDIRECTS = 2;

    /**
     * 下载刮削候选远程封面（默认最大 16 MiB）。
     */
    public ReaderCoverDraft downloadCoverImage(String coverUrl) {
        return downloadCoverImage(coverUrl, MAX_COVER_BYTES);
    }

    /**
     * 下载刮削候选远程封面（强校验白名单域名、单次请求固定代理、最多 2 跳逐跳重验重定向与有界字节上限）。
     */
    public ReaderCoverDraft downloadCoverImage(String coverUrl, int maxBytes) {
        if (coverUrl == null || coverUrl.isBlank()) {
            return null;
        }
        String trimmed = coverUrl.trim();
        if (trimmed.length() > MAX_COVER_URL_LENGTH) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "远程封面地址过长");
        }
        URI current;
        try {
            current = URI.create(trimmed);
        } catch (IllegalArgumentException exception) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "远程封面地址格式非法");
        }
        int effectiveMaxBytes = Math.min(Math.max(1024, maxBytes), MAX_COVER_BYTES);
        Optional<URI> configuredProxy = resolveConfiguredProxy();
        boolean useProxy = configuredProxy.isPresent();
        if (useProxy) {
            safeUrlValidator.requireSelfHostedSafeHost(configuredProxy.orElseThrow());
        }
        try {
            for (int hop = 0; hop <= MAX_COVER_REDIRECTS; hop++) {
                validateCoverTarget(current, useProxy);
                HttpRequest request = HttpRequest.newBuilder(current)
                        .timeout(Duration.ofSeconds(12))
                        .header("User-Agent", DEFAULT_USER_AGENT)
                        .header("Accept", "image/*")
                        .GET()
                        .build();
                HttpResponse<InputStream> response = sendRequest(request, configuredProxy);
                try (InputStream body = response.body()) {
                    int status = response.statusCode();
                    if (isRedirectStatus(status)) {
                        if (hop == MAX_COVER_REDIRECTS) {
                            log.warn("刮削封面重定向次数超限: host={}", current.getHost());
                            return null;
                        }
                        String location = response.headers().firstValue("Location").orElse(null);
                        if (location == null || location.isBlank()) {
                            return null;
                        }
                        current = current.resolve(location.trim());
                        continue;
                    }
                    if (status < 200 || status >= 300) {
                        log.warn("下载刮削封面失败: status={}, host={}", status, current.getHost());
                        return null;
                    }
                    byte[] bytes = BoundedHttpResponses.readBytes(body, effectiveMaxBytes);
                    if (bytes.length < 32) {
                        return null;
                    }
                    String contentType = response.headers()
                            .firstValue("Content-Type")
                            .map(value -> value.split(";")[0].trim().toLowerCase(Locale.ROOT))
                            .orElse("image/jpeg");
                    if (!contentType.startsWith("image/") || contentType.contains("svg")) {
                        return null;
                    }
                    String ext = switch (contentType) {
                        case "image/png" -> ".png";
                        case "image/webp" -> ".webp";
                        case "image/gif" -> ".gif";
                        default -> ".jpg";
                    };
                    return new ReaderCoverDraft(bytes, contentType, "scraped-cover" + ext);
                }
            }
            return null;
        } catch (BusinessException exception) {
            throw exception;
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
            return null;
        } catch (IOException | RuntimeException exception) {
            log.warn("下载刮削封面异常: host={}, err={}", current.getHost(), exception.getMessage());
            return null;
        }
    }

    private void validateCoverTarget(URI target, boolean useProxy) {
        String scheme = target.getScheme() == null ? "" : target.getScheme().toLowerCase(Locale.ROOT);
        if (!"http".equals(scheme) && !"https".equals(scheme)) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "远程封面仅支持 HTTP/HTTPS 协议");
        }
        if (target.getUserInfo() != null && !target.getUserInfo().isBlank()) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "远程封面地址不允许携带用户信息");
        }
        String host = target.getHost();
        if (host == null || host.isBlank() || !isAllowedCoverHost(host)) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "不支持的远程封面托管域名");
        }
        if (useProxy) {
            safeUrlValidator.requireStaticSafeHost(target, false);
        } else {
            safeUrlValidator.requireSafeHttpUrl(target.toString());
        }
    }

    private boolean isAllowedCoverHost(String rawHost) {
        String host = rawHost.trim().toLowerCase(Locale.ROOT);
        while (host.endsWith(".")) {
            host = host.substring(0, host.length() - 1);
        }
        for (String suffix : ALLOWED_COVER_HOST_SUFFIXES) {
            if (host.equals(suffix) || host.endsWith("." + suffix)) {
                return true;
            }
        }
        return matchesConfiguredHost(host, configService.customBaseUrl())
                || matchesConfiguredHost(host, configService.bangumiUrl())
                || matchesConfiguredHost(host, configService.googleBooksUrl())
                || matchesConfiguredHost(host, configService.openLibraryUrl());
    }

    private static boolean matchesConfiguredHost(String targetHost, String configuredUrl) {
        if (configuredUrl == null || configuredUrl.isBlank()) {
            return false;
        }
        try {
            String configuredHost = URI.create(configuredUrl.trim()).getHost();
            return configuredHost != null && targetHost.equalsIgnoreCase(configuredHost.trim());
        } catch (IllegalArgumentException ignored) {
            return false;
        }
    }

    private static boolean isRedirectStatus(int status) {
        return status == 301 || status == 302 || status == 303 || status == 307 || status == 308;
    }

    private URI validateEndpoint(String configuredBaseUrl, URI target, Optional<URI> configuredProxy) {
        if (configuredProxy.isPresent()) {
            OutboundProxyPort proxyPort = new OutboundProxyPort() {
                @Override
                public boolean shouldProxy(URI uri) {
                    return true;
                }

                @Override
                public Optional<URI> resolveConfiguredProxyUri() {
                    return configuredProxy;
                }

                @Override
                public ProxySelector proxySelector() {
                    return new DynamicReaderProxySelector();
                }
            };
            return OutboundEndpointRules.requireConfiguredEndpoint(
                    configuredBaseUrl, target, safeUrlValidator, proxyPort);
        }
        return OutboundEndpointRules.requireConfiguredEndpoint(configuredBaseUrl, target, safeUrlValidator);
    }

    /** 上游返回 429 或 5xx 等瞬时异常，调用方不得据此将条目标记为永久 UNMATCHED。 */
    public static final class TransientUpstreamException extends IOException {
        private final int statusCode;

        public TransientUpstreamException(int statusCode, String message) {
            super(message);
            this.statusCode = statusCode;
        }

        public int statusCode() {
            return statusCode;
        }
    }

    private JsonNode sendAndReadJson(HttpRequest request, Optional<URI> configuredProxy)
            throws IOException, InterruptedException {
        HttpResponse<InputStream> response = sendRequest(request, configuredProxy);
        try (InputStream body = response.body()) {
            String payload = BoundedHttpResponses.readUtf8(body, MAX_JSON_BYTES);
            int status = response.statusCode();
            if (status == 429 || status >= 500) {
                log.debug("图书元数据接口返回瞬时错误: status={}, host={}",
                        status, request.uri().getHost());
                throw new TransientUpstreamException(status, "upstream status " + status);
            }
            if (status < 200 || status >= 300) {
                log.debug("图书元数据接口返回非 2xx: status={}, host={}",
                        status, request.uri().getHost());
                return null;
            }
            if (payload.isEmpty()) {
                return null;
            }
            return JsonSupport.readTree(payload);
        }
    }

    private HttpResponse<InputStream> sendRequest(HttpRequest request, Optional<URI> configuredProxy)
            throws IOException, InterruptedException {
        if (configuredProxy.isEmpty()) {
            return directClient.send(request, HttpResponse.BodyHandlers.ofInputStream());
        }
        activeRequestProxy.set(configuredProxy.get());
        try {
            return proxyAwareClient.send(request, HttpResponse.BodyHandlers.ofInputStream());
        } finally {
            activeRequestProxy.remove();
        }
    }

    private Optional<URI> resolveConfiguredProxy() {
        String raw = configService.scrapeProxyUrl();
        if (raw == null || raw.isBlank()) {
            return Optional.empty();
        }
        try {
            URI uri = URI.create(raw.trim());
            if (!"http".equalsIgnoreCase(uri.getScheme()) || uri.getHost() == null || uri.getPort() <= 0) {
                return Optional.empty();
            }
            return Optional.of(uri);
        } catch (IllegalArgumentException exception) {
            return Optional.empty();
        }
    }

    private final class DynamicReaderProxySelector extends ProxySelector {
        @Override
        public List<Proxy> select(URI uri) {
            URI pinned = activeRequestProxy.get();
            if (pinned == null) {
                // 走代理客户端却没有单次请求钉死的代理地址，必须 fail-closed 禁止静默降级直连。
                throw new BusinessException(ErrorCode.BAD_REQUEST, "阅读刮削代理会话未就绪");
            }
            return List.of(new Proxy(
                    Proxy.Type.HTTP,
                    InetSocketAddress.createUnresolved(pinned.getHost(), pinned.getPort())
            ));
        }

        @Override
        public void connectFailed(URI uri, SocketAddress sa, IOException ioe) {
            log.debug("阅读刮削代理连接失败: targetHost={}, err={}",
                    uri == null ? null : uri.getHost(), ioe.getMessage());
        }
    }
}
