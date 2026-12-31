package com.omninest.modules.music.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.security.SafeUrlValidator;
import com.sun.net.httpserver.HttpServer;
import java.lang.reflect.Field;
import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Method;
import java.net.InetSocketAddress;
import java.net.URI;
import java.net.http.HttpClient;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;

/**
 * LRCLIB 出站地址校验、时长精确检索与模糊择优测试。
 *
 * @author OmniNest
 */
class LrclibLyricsServiceTest {

    private final SafeUrlValidator safeUrlValidator = mock(SafeUrlValidator.class);
    private final LrclibLyricsService service = new LrclibLyricsService(safeUrlValidator);
    private HttpServer server;

    @AfterEach
    void tearDown() {
        if (server != null) {
            server.stop(0);
        }
    }

    @Test
    void requestAddressIsCheckedAsPublicEndpoint() throws Exception {
        URI uri = safeUri("/get?track_name=a");

        assertThat(uri.toString()).isEqualTo("https://lrclib.net/api/get?track_name=a");
        verify(safeUrlValidator).requireSafeHost(uri);
    }

    @Test
    void blockedResolutionIsRejectedBeforeRequest() {
        doThrow(new BusinessException(ErrorCode.BAD_REQUEST, "URL 不能指向本地或内网地址"))
                .when(safeUrlValidator)
                .requireSafeHost(any(URI.class));

        assertThatThrownBy(() -> safeUri("/get?track_name=a"))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("内网地址");
    }

    @Test
    void sharedClientNeverFollowsRedirects() throws Exception {
        Field field = LrclibLyricsService.class.getDeclaredField("httpClient");
        field.setAccessible(true);
        HttpClient client = (HttpClient) field.get(service);

        assertThat(client.followRedirects()).isEqualTo(HttpClient.Redirect.NEVER);
    }

    @Test
    void exactSearchIncludesDurationAndFuzzyFallbackPrefersSyncedMatchingDuration() throws Exception {
        AtomicReference<String> exactQueryCaptured = new AtomicReference<>();
        server = HttpServer.create(new InetSocketAddress(0), 0);
        int port = server.getAddress().getPort();
        server.createContext("/api/get", exchange -> {
            exactQueryCaptured.set(exchange.getRequestURI().getQuery());
            exchange.sendResponseHeaders(404, -1);
            exchange.close();
        });
        server.createContext("/api/search", exchange -> {
            String body = """
                    [
                      {
                        "trackName": "晴天 (Live)",
                        "artistName": "周杰伦",
                        "albumName": "演唱会",
                        "duration": 330.0,
                        "plainLyrics": "纯文本现场版"
                      },
                      {
                        "trackName": "晴天",
                        "artistName": "周杰伦",
                        "albumName": "叶惠美",
                        "duration": 269.0,
                        "syncedLyrics": "[00:01.00] 故事的小黄花"
                      }
                    ]
                    """;
            byte[] bytes = body.getBytes(StandardCharsets.UTF_8);
            exchange.getResponseHeaders().add("Content-Type", "application/json; charset=utf-8");
            exchange.sendResponseHeaders(200, bytes.length);
            try (var os = exchange.getResponseBody()) {
                os.write(bytes);
            }
        });
        server.start();

        MusicRuntimeConfigService configService = mock(MusicRuntimeConfigService.class);
        when(configService.lrclibEnabled()).thenReturn(true);
        when(configService.lrclibBaseUrl()).thenReturn("http://localhost:" + port + "/api");
        when(configService.scrapeProxyUrl()).thenReturn("");
        MusicOutboundHttpClient outboundClient = new MusicOutboundHttpClient(configService, safeUrlValidator);
        LrclibLyricsService wired = new LrclibLyricsService(safeUrlValidator, configService, outboundClient);

        LrclibLyricsService.LyricsResult result = wired.search("周杰伦", "晴天", "叶惠美", 269);

        assertThat(exactQueryCaptured.get()).contains("duration=269");
        assertThat(result).isNotNull();
        assertThat(result.syncedLyrics()).isEqualTo("[00:01.00] 故事的小黄花");
        assertThat(result.albumName()).isEqualTo("叶惠美");
    }

    private URI safeUri(String path) {
        try {
            Method method = LrclibLyricsService.class.getDeclaredMethod("safeUri", String.class);
            method.setAccessible(true);
            return (URI) method.invoke(service, path);
        } catch (InvocationTargetException exception) {
            if (exception.getCause() instanceof RuntimeException runtimeException) {
                throw runtimeException;
            }
            throw new IllegalStateException(exception.getCause());
        } catch (ReflectiveOperationException exception) {
            throw new IllegalStateException(exception);
        }
    }
}
