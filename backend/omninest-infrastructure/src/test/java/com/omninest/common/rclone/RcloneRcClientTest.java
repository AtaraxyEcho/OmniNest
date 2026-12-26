package com.omninest.common.rclone;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.omninest.common.config.RcloneProperties;
import com.omninest.common.json.JsonSupport;
import com.omninest.common.security.SsrfSafeUrlValidator;
import com.sun.net.httpserver.HttpServer;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.JsonNode;

/**
 * RcloneRcClient 返回模型转换测试。
 *
 * @author OmniNest
 */
class RcloneRcClientTest {

    @Test
    void parseDirectoryEntriesReturnsTypedValuesAndPlainMetadata() {
        JsonNode result = JsonSupport.readTree("""
                {"list": [{
                  "Name": "report.pdf",
                  "Path": "documents/report.pdf",
                  "IsDir": false,
                  "Size": 2048,
                  "ModTime": "2026-07-22T08:30:00Z",
                  "MimeType": "application/pdf",
                  "Hash": "abc123",
                  "Checksums": {"sha1": "abc123"},
                  "Tags": ["document"]
                }]}
                """);

        List<RcloneGateway.DirectoryEntry> entries = RcloneRcClient.parseDirectoryEntries(result);

        assertThat(entries).singleElement().satisfies(entry -> {
            assertThat(entry.name()).isEqualTo("report.pdf");
            assertThat(entry.path()).isEqualTo("documents/report.pdf");
            assertThat(entry.directory()).isFalse();
            assertThat(entry.sizeBytes()).isEqualTo(2048L);
            assertThat(entry.modifiedAt()).isEqualTo(Instant.parse("2026-07-22T08:30:00Z"));
            assertThat(entry.mimeType()).isEqualTo("application/pdf");
            assertThat(entry.hash()).isEqualTo("abc123");
            assertThat(entry.metadata().get("Checksums")).isInstanceOf(Map.class);
            assertThat(entry.metadata().get("Tags")).isInstanceOf(List.class);
            assertThat(entry.metadata().values())
                    .noneMatch(value -> value instanceof JsonNode);
        });
    }

    @Test
    void parseDirectoryEntriesIgnoresInvalidModificationTime() {
        JsonNode result = JsonSupport.readTree("""
                {"list": [{"Name": "legacy.txt", "ModTime": "not-an-instant"}]}
                """);

        List<RcloneGateway.DirectoryEntry> entries = RcloneRcClient.parseDirectoryEntries(result);

        assertThat(entries).singleElement().extracting(RcloneGateway.DirectoryEntry::modifiedAt).isNull();
    }

    @Test
    void callRejectsOversizedResponseBodyWithoutUnboundedBuffering() throws Exception {
        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        String oversizedPayload = "{\"remotes\":[\"" + "a".repeat(2048) + "\"]}";
        server.createContext("/config/listremotes", exchange -> {
            byte[] bytes = oversizedPayload.getBytes(StandardCharsets.UTF_8);
            exchange.getResponseHeaders().add("Content-Type", "application/json");
            // 使用 chunked 传输验证流式读取上限同样生效（不仅仅依赖 Content-Length 头）。
            exchange.sendResponseHeaders(200, 0);
            try (OutputStream out = exchange.getResponseBody()) {
                out.write(bytes);
            }
        });
        server.start();
        try {
            RcloneProperties properties = new RcloneProperties();
            properties.setEndpoint("http://127.0.0.1:" + server.getAddress().getPort());
            RcloneRcClient client = new RcloneRcClient(properties, new SsrfSafeUrlValidator(), 512);

            assertThatThrownBy(client::listRemoteNames)
                    .isInstanceOf(IllegalStateException.class)
                    .hasMessageContaining("超过上限");
        } finally {
            server.stop(0);
        }
    }

    @Test
    void callSucceedsWithinResponseSizeLimit() throws Exception {
        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/config/listremotes", exchange -> {
            byte[] bytes = "{\"remotes\":[\"remote-a\"]}".getBytes(StandardCharsets.UTF_8);
            exchange.getResponseHeaders().add("Content-Type", "application/json");
            exchange.sendResponseHeaders(200, bytes.length);
            try (OutputStream out = exchange.getResponseBody()) {
                out.write(bytes);
            }
        });
        server.start();
        try {
            RcloneProperties properties = new RcloneProperties();
            properties.setEndpoint("http://127.0.0.1:" + server.getAddress().getPort());
            RcloneRcClient client = new RcloneRcClient(properties, new SsrfSafeUrlValidator(), 512);

            assertThat(client.listRemoteNames()).containsExactly("remote-a");
        } finally {
            server.stop(0);
        }
    }
}
