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
    private static final String DEFAULT_USER_AGENT = "OmniNest/1.0 (ReaderMetadata; +https://omninest.local)";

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
        URI validated = validateEndpoint(configuredBaseUrl, target, useConfiguredProxy);
        HttpRequest.Builder builder = HttpRequest.newBuilder(validated)
                .timeout(DEFAULT_REQUEST_TIMEOUT)
                .header("Accept", "application/json")
                .header("User-Agent", DEFAULT_USER_AGENT)
                .GET();
        headers.forEach(builder::header);
        return sendAndReadJson(builder.build(), useConfiguredProxy);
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
        URI validated = validateEndpoint(configuredBaseUrl, target, useConfiguredProxy);
        HttpRequest.Builder builder = HttpRequest.newBuilder(validated)
                .timeout(DEFAULT_REQUEST_TIMEOUT)
                .header("Accept", "application/json")
                .header("Content-Type", "application/json; charset=UTF-8")
                .header("User-Agent", DEFAULT_USER_AGENT)
                .POST(HttpRequest.BodyPublishers.ofString(jsonBody, StandardCharsets.UTF_8));
        headers.forEach(builder::header);
        return sendAndReadJson(builder.build(), useConfiguredProxy);
    }

    private static final int MAX_COVER_REDIRECTS = 2;

    /**
     * 下载刮削候选远程封面（支持配置的出站代理、强制公网地址校验、最多 2 跳安全重定向与 16 MiB 上限）。
     */
    public ReaderCoverDraft downloadCoverImage(String coverUrl) {
        if (coverUrl == null || coverUrl.isBlank()) {
            return null;
        }
        URI current;
        try {
            current = URI.create(coverUrl.trim());
        } catch (IllegalArgumentException exception) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "远程封面地址格式非法");
        }
        boolean useProxy = resolveConfiguredProxy().isPresent();
        if (useProxy) {
            URI proxyUri = resolveConfiguredProxy().orElseThrow();
            safeUrlValidator.requireSelfHostedSafeHost(proxyUri);
        }
        HttpClient client = useProxy ? proxyAwareClient : directClient;
        try {
            for (int hop = 0; hop <= MAX_COVER_REDIRECTS; hop++) {
                validateCoverTarget(current, useProxy);
                HttpRequest request = HttpRequest.newBuilder(current)
                        .timeout(Duration.ofSeconds(12))
                        .header("User-Agent", DEFAULT_USER_AGENT)
                        .header("Accept", "image/*")
                        .GET()
                        .build();
                HttpResponse<InputStream> response = client.send(request, HttpResponse.BodyHandlers.ofInputStream());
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
                    byte[] bytes = BoundedHttpResponses.readBytes(body, MAX_COVER_BYTES);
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
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
            return null;
        } catch (IOException | RuntimeException exception) {
            log.warn("下载刮削封面异常: host={}, err={}", current.getHost(), exception.getMessage());
            return null;
        }
    }

    private void validateCoverTarget(URI target, boolean useProxy) {
        if (useProxy) {
            safeUrlValidator.requireStaticSafeHost(target, false);
        } else {
            safeUrlValidator.requireSafeHttpUrl(target.toString());
        }
    }

    private static boolean isRedirectStatus(int status) {
        return status == 301 || status == 302 || status == 303 || status == 307 || status == 308;
    }

    private URI validateEndpoint(String configuredBaseUrl, URI target, boolean useConfiguredProxy) {
        if (useConfiguredProxy && resolveConfiguredProxy().isPresent()) {
            OutboundProxyPort proxyPort = new OutboundProxyPort() {
                @Override
                public boolean shouldProxy(URI uri) {
                    return true;
                }

                @Override
                public Optional<URI> resolveConfiguredProxyUri() {
                    return resolveConfiguredProxy();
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

    private JsonNode sendAndReadJson(HttpRequest request, boolean useConfiguredProxy)
            throws IOException, InterruptedException {
        boolean viaProxy = useConfiguredProxy && resolveConfiguredProxy().isPresent();
        HttpClient client = viaProxy ? proxyAwareClient : directClient;
        HttpResponse<InputStream> response = client.send(request, HttpResponse.BodyHandlers.ofInputStream());
        try (InputStream body = response.body()) {
            String payload = BoundedHttpResponses.readUtf8(body, MAX_JSON_BYTES);
            if (response.statusCode() < 200 || response.statusCode() >= 300) {
                log.debug("图书元数据接口返回非 2xx: status={}, host={}",
                        response.statusCode(), request.uri().getHost());
                return null;
            }
            if (payload.isEmpty()) {
                return null;
            }
            return JsonSupport.readTree(payload);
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
            return resolveConfiguredProxy()
                    .map(proxy -> List.of(new Proxy(
                            Proxy.Type.HTTP,
                            InetSocketAddress.createUnresolved(proxy.getHost(), proxy.getPort())
                    )))
                    .orElse(List.of(Proxy.NO_PROXY));
        }

        @Override
        public void connectFailed(URI uri, SocketAddress sa, IOException ioe) {
            log.debug("阅读刮削代理连接失败: targetHost={}, err={}",
                    uri == null ? null : uri.getHost(), ioe.getMessage());
        }
    }
}
