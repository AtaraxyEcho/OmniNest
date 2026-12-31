package com.omninest.modules.music.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.omninest.common.security.SafeUrlValidator;
import com.omninest.modules.music.domain.MusicTrack;
import com.omninest.modules.music.dto.MusicDtos.MusicScrapeCandidateDto;
import com.sun.net.httpserver.HttpServer;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;

/**
 * iTunes Search API 音乐刮削提供方单测：验证地区切换、高清封面升级、时长加权与文件名去噪。
 *
 * @author OmniNest
 */
class ItunesMusicMetadataProviderTest {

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
    void upgradeArtworkUrlReplacesThumbnailDimensionsWithRequestedSize() {
        assertThat(ItunesMusicMetadataProvider.upgradeArtworkUrl(
                "https://is1-ssl.mzstatic.com/image/thumb/Music126/v4/aa/bb/cc/100x100bb.jpg", 1000))
                .isEqualTo("https://is1-ssl.mzstatic.com/image/thumb/Music126/v4/aa/bb/cc/1000x1000bb.jpg");

        assertThat(ItunesMusicMetadataProvider.upgradeArtworkUrl(
                "https://is1-ssl.mzstatic.com/image/thumb/Music126/v4/aa/bb/cc/100x100bb-85.jpg", 600))
                .isEqualTo("https://is1-ssl.mzstatic.com/image/thumb/Music126/v4/aa/bb/cc/600x600bb-85.jpg");

        assertThat(ItunesMusicMetadataProvider.upgradeArtworkUrl(
                "https://coverartarchive.org/release/abc/front-500", 1000))
                .isEqualTo("https://coverartarchive.org/release/abc/front-500");
    }

    @Test
    void searchParsesCandidatesWithDurationWeightingAndUpgradedCoverUrls() throws Exception {
        server = HttpServer.create(new InetSocketAddress(0), 0);
        server.createContext("/search", exchange -> {
            String body = """
                    {
                      "resultCount": 2,
                      "results": [
                        {
                          "kind": "song",
                          "trackId": 1001,
                          "collectionId": 2001,
                          "artistId": 3001,
                          "trackName": "晴天",
                          "artistName": "周杰伦",
                          "collectionName": "叶惠美",
                          "artworkUrl100": "https://is1-ssl.mzstatic.com/image/thumb/Music/v4/a/b/c/100x100bb.jpg",
                          "releaseDate": "2003-07-31T07:00:00Z",
                          "trackTimeMillis": 269000,
                          "trackNumber": 3,
                          "discNumber": 1,
                          "primaryGenreName": "Mandopop"
                        },
                        {
                          "kind": "song",
                          "trackId": 1002,
                          "collectionId": 2002,
                          "artistId": 3001,
                          "trackName": "晴天 (Live)",
                          "artistName": "周杰伦",
                          "collectionName": "魔天伦世界巡回演唱会",
                          "artworkUrl100": "https://is1-ssl.mzstatic.com/image/thumb/Music/v4/d/e/f/100x100bb.jpg",
                          "releaseDate": "2016-05-10T07:00:00Z",
                          "trackTimeMillis": 325000,
                          "trackNumber": 8,
                          "discNumber": 1,
                          "primaryGenreName": "Mandopop"
                        }
                      ]
                    }
                    """;
            byte[] bytes = body.getBytes(StandardCharsets.UTF_8);
            exchange.getResponseHeaders().add("Content-Type", "application/json; charset=utf-8");
            exchange.sendResponseHeaders(200, bytes.length);
            try (var os = exchange.getResponseBody()) {
                os.write(bytes);
            }
        });
        server.start();

        when(configService.itunesEnabled()).thenReturn(true);
        when(configService.itunesBaseUrl()).thenReturn("http://localhost:" + server.getAddress().getPort());
        when(configService.itunesCountry()).thenReturn("AUTO");
        when(configService.scrapeProxyUrl()).thenReturn("");

        MusicOutboundHttpClient outboundClient = new MusicOutboundHttpClient(configService, safeUrlValidator);
        ItunesMusicMetadataProvider provider = new ItunesMusicMetadataProvider(configService, outboundClient);

        MusicTrack track = new MusicTrack();
        track.setId(UUID.fromString("10000000-0000-0000-0000-000000000099"));
        track.setTitle("03. 晴天 [FLAC]");
        track.setArtistName("周杰伦");
        track.setAlbumTitle("叶惠美");
        track.setDurationSeconds(269);
        track.setTrackNumber(3);

        List<MusicScrapeCandidateDto> candidates = provider.search(track);

        assertThat(candidates).hasSize(2);
        MusicScrapeCandidateDto best = candidates.get(0);
        assertThat(best.provider()).isEqualTo("iTunes");
        assertThat(best.externalId()).isEqualTo("1001");
        assertThat(best.title()).isEqualTo("晴天");
        assertThat(best.albumTitle()).isEqualTo("叶惠美");
        assertThat(best.coverUrl()).isEqualTo("https://is1-ssl.mzstatic.com/image/thumb/Music/v4/a/b/c/600x600bb.jpg");
        assertThat(best.providerMetadata()).containsEntry(
                "hdCoverUrl", "https://is1-ssl.mzstatic.com/image/thumb/Music/v4/a/b/c/1000x1000bb.jpg");
        assertThat(best.externalIds()).containsEntry("itunesTrackId", "1001");
        assertThat(best.score()).isGreaterThan(candidates.get(1).score());
    }

    @Test
    void emptySearchResultReturnsEmptyListWithoutUnsupportedOperationAndFallsBackToUsAndTitleOnly() throws Exception {
        List<String> requestedQueries = new ArrayList<>();
        server = HttpServer.create(new InetSocketAddress(0), 0);
        server.createContext("/search", exchange -> {
            String query = exchange.getRequestURI().getQuery();
            requestedQueries.add(query);
            // 仅在回退到纯歌名 + US 时返回命中，验证空列表不抛 UnsupportedOperationException 且多级兜底生效。
            boolean hit = query != null && query.contains("country=US") && !query.contains("Messy");
            String body = hit
                    ? """
                      {
                        "resultCount": 1,
                        "results": [
                          {
                            "kind": "song",
                            "trackId": 9001,
                            "trackName": "稻香",
                            "artistName": "周杰伦",
                            "collectionName": "魔杰座",
                            "artworkUrl100": "https://is1-ssl.mzstatic.com/image/thumb/Music/v4/1/2/3/100x100bb.jpg",
                            "trackTimeMillis": 223000
                          }
                        ]
                      }
                      """
                    : "{\"resultCount\": 0, \"results\": []}";
            byte[] bytes = body.getBytes(StandardCharsets.UTF_8);
            exchange.getResponseHeaders().add("Content-Type", "application/json; charset=utf-8");
            exchange.sendResponseHeaders(200, bytes.length);
            try (var os = exchange.getResponseBody()) {
                os.write(bytes);
            }
        });
        server.start();

        when(configService.itunesEnabled()).thenReturn(true);
        when(configService.itunesBaseUrl()).thenReturn("http://localhost:" + server.getAddress().getPort());
        when(configService.itunesCountry()).thenReturn("AUTO");
        when(configService.scrapeProxyUrl()).thenReturn("");

        MusicOutboundHttpClient outboundClient = new MusicOutboundHttpClient(configService, safeUrlValidator);
        ItunesMusicMetadataProvider provider = new ItunesMusicMetadataProvider(configService, outboundClient);

        MusicTrack track = new MusicTrack();
        track.setId(UUID.fromString("10000000-0000-0000-0000-000000000100"));
        track.setTitle("稻香");
        track.setArtistName("Messy Artist Tag");
        track.setDurationSeconds(223);

        List<MusicScrapeCandidateDto> candidates = provider.search(track);

        assertThat(candidates).hasSize(1);
        assertThat(candidates.get(0).externalId()).isEqualTo("9001");
        assertThat(requestedQueries).hasSize(4);
    }

    @Test
    void zeroResultsAcrossAllFallbacksReturnsEmptyListCleanly() throws Exception {
        server = HttpServer.create(new InetSocketAddress(0), 0);
        server.createContext("/search", exchange -> {
            byte[] bytes = "{\"resultCount\": 0, \"results\": []}".getBytes(StandardCharsets.UTF_8);
            exchange.getResponseHeaders().add("Content-Type", "application/json; charset=utf-8");
            exchange.sendResponseHeaders(200, bytes.length);
            try (var os = exchange.getResponseBody()) {
                os.write(bytes);
            }
        });
        server.start();

        when(configService.itunesEnabled()).thenReturn(true);
        when(configService.itunesBaseUrl()).thenReturn("http://localhost:" + server.getAddress().getPort());
        when(configService.itunesCountry()).thenReturn("CN");
        when(configService.scrapeProxyUrl()).thenReturn("");

        MusicOutboundHttpClient outboundClient = new MusicOutboundHttpClient(configService, safeUrlValidator);
        ItunesMusicMetadataProvider provider = new ItunesMusicMetadataProvider(configService, outboundClient);

        MusicTrack track = new MusicTrack();
        track.setId(UUID.fromString("10000000-0000-0000-0000-000000000101"));
        track.setTitle("不存在的冷门音频");

        assertThat(provider.search(track)).isEmpty();
    }
}
