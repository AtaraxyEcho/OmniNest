package com.omninest.modules.music.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.json.JsonSupport;
import com.omninest.common.security.BoundedHttpResponses;
import com.omninest.common.security.OutboundEndpointRules;
import com.omninest.common.security.OutboundProxyPort;
import com.omninest.common.security.SafeUrlValidator;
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
 * 音乐多源元数据刮削、歌词查询与远程封面预览/下载共享出站客户端。
 *
 * <p>集中持有单一 {@link HttpClient} 出口（禁用自动重定向），统一校验配置基址与公网封面地址，
 * 并通过 {@code music.scrape.proxy-url} 支持动态代理路由，避免各数据源各自直连造成代理断链或绕过 SSRF 闸门。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Component
public class MusicOutboundHttpClient {

    private static final Duration CONNECT_TIMEOUT = Duration.ofSeconds(8);
    private static final Duration DEFAULT_REQUEST_TIMEOUT = Duration.ofSeconds(12);
    private static final int MAX_JSON_BYTES = 4 * 1024 * 1024;
    private static final int MAX_COVER_BYTES = 16 * 1024 * 1024;
    private static final int MAX_COVER_REDIRECTS = 3;
    private static final String DEFAULT_USER_AGENT = "OmniNest/1.0 (MusicMetadata; +https://omninest.local)";

    /** 允许经服务端代理预览与下载的音乐封面托管域名后缀白名单。 */
    private static final Set<String> ALLOWED_COVER_HOST_SUFFIXES = Set.of(
            "mzstatic.com",
            "coverartarchive.org",
            "archive.org"
    );

    private final MusicRuntimeConfigService configService;
    private final SafeUrlValidator safeUrlValidator;
    private final HttpClient directClient;
    private final HttpClient proxyAwareClient;

    public MusicOutboundHttpClient(
            MusicRuntimeConfigService configService,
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
                .proxy(new DynamicMusicProxySelector())
                .build();
    }

    /** 已下载并经安全校验的远程封面字节草稿。 */
    public record MusicCoverDraft(
            byte[] bytes,
            String contentType,
            String fileName
    ) {
    }

    /**
     * 发起 GET JSON 请求；当配置了 {@code music.scrape.proxy-url} 时自动经代理出站。
     *
     * @param configuredBaseUrl 配置基址（用于同源与防内网校验）
     * @param target 实际请求目标 URI
     * @param headers 额外请求头
     * @return 解析后的 JSON 节点；非 2xx 或空响应返回 {@code null}
     */
    public JsonNode getJson(
            String configuredBaseUrl,
            URI target,
            Map<String, String> headers
    ) throws IOException, InterruptedException {
        Optional<URI> configuredProxy = resolveConfiguredProxy();
        URI validated = validateEndpoint(configuredBaseUrl, target, configuredProxy);
        HttpRequest.Builder builder = HttpRequest.newBuilder(validated)
                .timeout(DEFAULT_REQUEST_TIMEOUT)
                .header("Accept", "application/json")
                .header("User-Agent", DEFAULT_USER_AGENT)
                .GET();
        if (headers != null) {
            // 使用 setHeader 覆盖默认头，避免出现双 User-Agent 触发 MusicBrainz 503 限流拒收。
            headers.forEach(builder::setHeader);
        }
        HttpClient client = configuredProxy.isPresent() ? proxyAwareClient : directClient;
        HttpResponse<InputStream> response = client.send(builder.build(), HttpResponse.BodyHandlers.ofInputStream());
        try (InputStream body = response.body()) {
            int status = response.statusCode();
            if (status == 404) {
                return null;
            }
            if (status < 200 || status >= 300) {
                log.warn("音乐元数据接口返回非 2xx: status={}, host={}", status, validated.getHost());
                return null;
            }
            String payload = BoundedHttpResponses.readUtf8(body, MAX_JSON_BYTES);
            if (payload.isEmpty()) {
                return null;
            }
            return JsonSupport.readTree(payload);
        }
    }

    /**
     * 校验并下载刮削封面（覆盖预览代理与正式落库两条路径）。
     *
     * <p>强校验域名后缀白名单（Apple CDN / Cover Art Archive / Archive.org）、逐跳校验重定向与公网地址，
     * 并拒绝 SVG 等非位图内容。</p>
     *
     * @param coverUrl 远程封面 URL
     * @param maxBytes 允许的最大响应体字节数
     * @return 封面草稿；拉取失败或非有效图片返回 {@code null}
     */
    public MusicCoverDraft downloadCoverImage(String coverUrl, int maxBytes) {
        if (coverUrl == null || coverUrl.isBlank()) {
            return null;
        }
        URI current = parseCoverUri(coverUrl);
        int effectiveMaxBytes = Math.min(Math.max(1024, maxBytes), MAX_COVER_BYTES);
        Optional<URI> configuredProxy = resolveConfiguredProxy();
        boolean useProxy = configuredProxy.isPresent();
        if (useProxy) {
            safeUrlValidator.requireSelfHostedSafeHost(configuredProxy.orElseThrow());
        }
        HttpClient client = useProxy ? proxyAwareClient : directClient;
        try {
            for (int hop = 0; hop <= MAX_COVER_REDIRECTS; hop++) {
                validateCoverTarget(current, useProxy);
                HttpRequest request = HttpRequest.newBuilder(current)
                        .timeout(DEFAULT_REQUEST_TIMEOUT)
                        .header("User-Agent", DEFAULT_USER_AGENT)
                        .header("Accept", "image/*")
                        .GET()
                        .build();
                HttpResponse<InputStream> response = client.send(request, HttpResponse.BodyHandlers.ofInputStream());
                try (InputStream body = response.body()) {
                    int status = response.statusCode();
                    if (isRedirectStatus(status)) {
                        if (hop == MAX_COVER_REDIRECTS) {
                            log.warn("音乐封面重定向次数超限: host={}", current.getHost());
                            return null;
                        }
                        String location = response.headers().firstValue("Location").orElse(null);
                        if (location == null || location.isBlank()) {
                            return null;
                        }
                        // 重定向落点同样复检协议、凭据与路径穿越规则，防止代理模式绕过校验。
                        current = parseCoverUri(current.resolve(location.trim()).toString());
                        continue;
                    }
                    if (status < 200 || status >= 300) {
                        log.debug("下载音乐刮削封面失败: status={}, host={}", status, current.getHost());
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
                    return new MusicCoverDraft(bytes, contentType, "scraped-cover" + ext);
                }
            }
            return null;
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
            return null;
        } catch (IOException | RuntimeException exception) {
            if (exception instanceof BusinessException businessException) {
                throw businessException;
            }
            log.warn("下载音乐刮削封面异常: host={}, errorType={}",
                    current.getHost(), exception.getClass().getSimpleName());
            return null;
        }
    }

    /** 校验远程封面地址是否符合受信任的音乐封面托管域名白名单。 */
    public URI validateCoverPreviewUrl(String coverUrl) {
        URI uri = parseCoverUri(coverUrl);
        validateCoverTarget(uri, resolveConfiguredProxy().isPresent());
        return uri;
    }

    URI validateEndpoint(String configuredBaseUrl, URI target, Optional<URI> configuredProxy) {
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
                    return new DynamicMusicProxySelector();
                }
            };
            return OutboundEndpointRules.requireConfiguredEndpoint(
                    configuredBaseUrl, target, safeUrlValidator, proxyPort);
        }
        return OutboundEndpointRules.requireConfiguredEndpoint(configuredBaseUrl, target, safeUrlValidator);
    }

    private URI parseCoverUri(String coverUrl) {
        String trimmed = coverUrl == null ? "" : coverUrl.trim();
        if (trimmed.isEmpty() || trimmed.length() > 2048 || trimmed.contains("\\")) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "远程封面地址格式非法");
        }
        URI uri;
        try {
            uri = URI.create(trimmed);
        } catch (IllegalArgumentException exception) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "远程封面地址格式非法");
        }
        String scheme = uri.getScheme();
        if (scheme == null
                || !("https".equalsIgnoreCase(scheme) || "http".equalsIgnoreCase(scheme))
                || uri.getHost() == null
                || uri.getUserInfo() != null
                || uri.getFragment() != null) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "远程封面地址不受支持");
        }
        String rawPath = uri.getRawPath();
        if (rawPath != null && (rawPath.contains("..") || rawPath.contains("%2e") || rawPath.contains("%2E"))) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "远程封面地址路径非法");
        }
        return uri;
    }

    private void validateCoverTarget(URI target, boolean useProxy) {
        String host = target.getHost();
        if (!isAllowedCoverHost(host)) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "不支持预览该域名的封面图片");
        }
        if (useProxy) {
            safeUrlValidator.requireStaticSafeHost(target, false);
        } else {
            safeUrlValidator.requireSafeHttpUrl(target.toString());
        }
    }

    private boolean isAllowedCoverHost(String host) {
        if (host == null || host.isBlank()) {
            return false;
        }
        String normalized = host.trim().toLowerCase(Locale.ROOT);
        while (normalized.endsWith(".")) {
            normalized = normalized.substring(0, normalized.length() - 1);
        }
        for (String suffix : ALLOWED_COVER_HOST_SUFFIXES) {
            if (normalized.equals(suffix) || normalized.endsWith("." + suffix)) {
                return true;
            }
        }
        String configuredCoverBase = configService == null ? "" : configService.musicBrainzCoverBaseUrl();
        if (configuredCoverBase != null && !configuredCoverBase.isBlank()) {
            try {
                String configuredHost = URI.create(configuredCoverBase.trim()).getHost();
                if (configuredHost != null && normalized.equalsIgnoreCase(configuredHost.trim())) {
                    return true;
                }
            } catch (IllegalArgumentException ignored) {
                // 配置非法时按白名单拒绝。
            }
        }
        return false;
    }

    private Optional<URI> resolveConfiguredProxy() {
        if (configService == null) {
            return Optional.empty();
        }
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

    private static boolean isRedirectStatus(int status) {
        return status == 301 || status == 302 || status == 303 || status == 307 || status == 308;
    }

    private final class DynamicMusicProxySelector extends ProxySelector {
        @Override
        public List<Proxy> select(URI uri) {
            return resolveConfiguredProxy()
                    .map(proxyUri -> List.of(new Proxy(
                            Proxy.Type.HTTP,
                            InetSocketAddress.createUnresolved(proxyUri.getHost(), proxyUri.getPort())
                    )))
                    .orElseGet(() -> List.of(Proxy.NO_PROXY));
        }

        @Override
        public void connectFailed(URI uri, SocketAddress sa, IOException ioe) {
            log.warn("音乐刮削代理连接失败: host={}, errorType={}",
                    uri == null ? "unknown" : uri.getHost(),
                    ioe == null ? "unknown" : ioe.getClass().getSimpleName());
        }
    }
}
