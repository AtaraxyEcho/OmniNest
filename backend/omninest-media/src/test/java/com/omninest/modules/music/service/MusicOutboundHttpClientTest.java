package com.omninest.modules.music.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.omninest.common.error.BusinessException;
import com.omninest.common.security.SafeUrlValidator;
import com.sun.net.httpserver.HttpServer;
import java.net.InetSocketAddress;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;

/**
 * 音乐统一出站客户端封面预览白名单、重定向复检与 MIME 守卫测试。
 *
 * @author OmniNest
 */
class MusicOutboundHttpClientTest {

    private final MusicRuntimeConfigService configService = mock(MusicRuntimeConfigService.class);
    private final SafeUrlValidator safeUrlValidator = mock(SafeUrlValidator.class);
    private HttpServer server;

    @AfterEach
    void tearDown() {
        if (server != null) {
            server.stop(0);
        }
    }

    @Test
    void allowsAppleAndCoverArtArchiveCoverHosts() {
        when(configService.scrapeProxyUrl()).thenReturn("");
        when(configService.musicBrainzCoverBaseUrl()).thenReturn("https://coverartarchive.org/release");
        MusicOutboundHttpClient client = new MusicOutboundHttpClient(configService, safeUrlValidator);

        assertThat(client.validateCoverPreviewUrl(
                "https://is1-ssl.mzstatic.com/image/thumb/Music126/v4/a/b/c/600x600bb.jpg").getHost())
                .isEqualTo("is1-ssl.mzstatic.com");
        assertThat(client.validateCoverPreviewUrl(
                "https://coverartarchive.org/release/abc/front-500").getHost())
                .isEqualTo("coverartarchive.org");
        assertThat(client.validateCoverPreviewUrl(
                "https://ia800102.us.archive.org/1/items/mbid-abc/thumb.jpg").getHost())
                .isEqualTo("ia800102.us.archive.org");
    }

    @Test
    void rejectsArbitraryHostAndPathTraversalInCoverPreviewUrl() {
        when(configService.scrapeProxyUrl()).thenReturn("");
        when(configService.musicBrainzCoverBaseUrl()).thenReturn("https://coverartarchive.org/release");
        MusicOutboundHttpClient client = new MusicOutboundHttpClient(configService, safeUrlValidator);

        assertThatThrownBy(() -> client.validateCoverPreviewUrl("https://evil.example.com/cover.jpg"))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("不支持预览");

        assertThatThrownBy(() -> client.validateCoverPreviewUrl(
                "https://is1-ssl.mzstatic.com/image/thumb/../secret.jpg"))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("路径非法");

        assertThatThrownBy(() -> client.validateCoverPreviewUrl(
                "https://user:pass@is1-ssl.mzstatic.com/cover.jpg"))
                .isInstanceOf(BusinessException.class);
    }

    @Test
    void downloadCoverImageFollowsAllowedRedirectAndRejectsSvgOrUntrustedRedirect() throws Exception {
        byte[] fakeJpeg = new byte[64];
        fakeJpeg[0] = (byte) 0xFF;
        fakeJpeg[1] = (byte) 0xD8;

        server = HttpServer.create(new InetSocketAddress(0), 0);
        int port = server.getAddress().getPort();
        server.createContext("/release/ok/front-500", exchange -> {
            exchange.getResponseHeaders().add("Location", "http://localhost:" + port + "/cdn/cover.jpg");
            exchange.sendResponseHeaders(307, -1);
            exchange.close();
        });
        server.createContext("/cdn/cover.jpg", exchange -> {
            exchange.getResponseHeaders().add("Content-Type", "image/jpeg");
            exchange.sendResponseHeaders(200, fakeJpeg.length);
            try (var os = exchange.getResponseBody()) {
                os.write(fakeJpeg);
            }
        });
        server.createContext("/release/evil/front-500", exchange -> {
            exchange.getResponseHeaders().add("Location", "https://evil.example.com/cover.jpg");
            exchange.sendResponseHeaders(307, -1);
            exchange.close();
        });
        server.createContext("/release/traversal/front-500", exchange -> {
            exchange.getResponseHeaders().add("Location", "http://localhost:" + port + "/cdn/..%2fsecret.jpg");
            exchange.sendResponseHeaders(307, -1);
            exchange.close();
        });
        server.createContext("/release/svg/front-500", exchange -> {
            byte[] svg = "<svg xmlns='http://www.w3.org/2000/svg'><script>alert(1)</script></svg>"
                    .getBytes(StandardCharsets.UTF_8);
            exchange.getResponseHeaders().add("Content-Type", "image/svg+xml");
            exchange.sendResponseHeaders(200, svg.length);
            try (var os = exchange.getResponseBody()) {
                os.write(svg);
            }
        });
        server.start();

        when(configService.scrapeProxyUrl()).thenReturn("");
        when(configService.musicBrainzCoverBaseUrl()).thenReturn("http://localhost:" + port + "/release");
        MusicOutboundHttpClient client = new MusicOutboundHttpClient(configService, safeUrlValidator);

        MusicOutboundHttpClient.MusicCoverDraft okDraft = client.downloadCoverImage(
                "http://localhost:" + port + "/release/ok/front-500", 1024 * 1024);
        assertThat(okDraft).isNotNull();
        assertThat(okDraft.contentType()).isEqualTo("image/jpeg");
        assertThat(okDraft.bytes()).hasSize(fakeJpeg.length);

        assertThatThrownBy(() -> client.downloadCoverImage(
                "http://localhost:" + port + "/release/evil/front-500", 1024 * 1024))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("不支持预览");

        assertThatThrownBy(() -> client.downloadCoverImage(
                "http://localhost:" + port + "/release/traversal/front-500", 1024 * 1024))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("路径非法");

        assertThat(client.downloadCoverImage(
                "http://localhost:" + port + "/release/svg/front-500", 1024 * 1024))
                .isNull();
    }

    @Test
    void getJsonOverridesDefaultUserAgentWithoutSendingDuplicateHeaders() throws Exception {
        List<String> capturedUserAgents = new ArrayList<>();
        server = HttpServer.create(new InetSocketAddress(0), 0);
        int port = server.getAddress().getPort();
        server.createContext("/ws/2/release/", exchange -> {
            var headers = exchange.getRequestHeaders().get("User-Agent");
            if (headers != null) {
                capturedUserAgents.addAll(headers);
            }
            byte[] body = "{\"releases\":[]}".getBytes(StandardCharsets.UTF_8);
            exchange.getResponseHeaders().add("Content-Type", "application/json; charset=utf-8");
            exchange.sendResponseHeaders(200, body.length);
            try (var os = exchange.getResponseBody()) {
                os.write(body);
            }
        });
        server.start();

        when(configService.scrapeProxyUrl()).thenReturn("");
        MusicOutboundHttpClient client = new MusicOutboundHttpClient(configService, safeUrlValidator);
        String baseUrl = "http://localhost:" + port + "/ws/2";
        var json = client.getJson(
                baseUrl,
                URI.create(baseUrl + "/release/?fmt=json"),
                Map.of("User-Agent", "OmniNestCustomUA/2.0")
        );

        assertThat(json).isNotNull();
        assertThat(capturedUserAgents).containsExactly("OmniNestCustomUA/2.0");
    }
}
