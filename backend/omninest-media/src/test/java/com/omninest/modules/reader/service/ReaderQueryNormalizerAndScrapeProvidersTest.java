package com.omninest.modules.reader.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyBoolean;
import static org.mockito.ArgumentMatchers.anyMap;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import com.omninest.common.error.BusinessException;
import com.omninest.common.json.JsonSupport;
import com.omninest.common.security.SafeUrlValidator;
import com.omninest.modules.reader.domain.ReaderItem;
import com.omninest.modules.reader.dto.ReaderDtos.UpdateItemMetadataRequest;
import com.omninest.modules.reader.repository.ReaderItemRepository;
import com.omninest.modules.reader.service.ReaderMetadataProvider.ReaderScrapeCandidate;
import com.omninest.modules.reader.service.ReaderQueryNormalizer.NormalizedBookQuery;
import com.omninest.modules.reader.service.model.ReaderCoverDraft;
import com.omninest.modules.reader.service.model.ReaderExtractedMetadata;
import com.sun.net.httpserver.HttpServer;
import java.math.BigDecimal;
import java.net.InetSocketAddress;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class ReaderQueryNormalizerAndScrapeProvidersTest {

    @Test
    void normalizesNoisyBookFilenamesAndAppliesSafeConfidenceThresholds() {
        NormalizedBookQuery query = ReaderQueryNormalizer.normalize(
                "[鲁迅] 故事新编 (果麦经典) Vol.01.epub",
                null,
                null,
                null,
                "TEXT",
                "zh-CN"
        );

        assertThat(query.cleanTitle()).isEqualTo("故事新编");
        assertThat(query.author()).isEqualTo("鲁迅");
        assertThat(query.volumeNumber()).isEqualTo(1);

        // 书名+作者双核验达标 -> 允许自动应用 (>=85)
        assertThat(ReaderQueryNormalizer.scoreCandidate(query, "故事新编", "鲁迅", null))
                .isGreaterThanOrEqualTo(ReaderQueryNormalizer.AUTO_APPLY_THRESHOLD);

        // 仅书名一致但无作者交叉印证 -> 封顶 75，不自动入库
        NormalizedBookQuery noAuthorQuery = ReaderQueryNormalizer.normalize(
                "故事新编", null, null, null, "TEXT", "zh-CN");
        assertThat(ReaderQueryNormalizer.scoreCandidate(noAuthorQuery, "故事新编", "其他作者", null))
                .isLessThan(ReaderQueryNormalizer.AUTO_APPLY_THRESHOLD)
                .isGreaterThanOrEqualTo(ReaderQueryNormalizer.CANDIDATE_MIN_SCORE);

        // ISBN 精确命中 -> 满分 100
        NormalizedBookQuery isbnQuery = ReaderQueryNormalizer.normalize(
                "任意文件名", null, "978-7-02-000220-7", null, "TEXT", "zh-CN");
        assertThat(ReaderQueryNormalizer.scoreCandidate(isbnQuery, "不同版本名", null, "9787020002207"))
                .isEqualTo(100);
    }

    @Test
    void mergeRespectsManualOverrideAndFillMissingOnlyPolicy() {
        ReaderItem item = new ReaderItem();
        item.setTitle("原始书名");
        item.setAuthorName("原作者");
        item.setDescription(null);

        ReaderExtractedMetadata extracted = new ReaderExtractedMetadata(
                "新提取书名",
                "新作者",
                "新提取的完整简介",
                "人民文学出版社",
                "zh-CN",
                LocalDate.of(2020, 1, 1),
                new BigDecimal("8.8"),
                List.of("文学", "经典"),
                "9787020002207",
                "经典丛书",
                1,
                null,
                "LOCAL_EPUB"
        );

        boolean changed = ReaderMetadataMergeService.merge(
                item,
                extracted,
                ReaderMetadataMergeService.MergePolicy.FILL_MISSING_ONLY,
                "LOCAL_EXTRACTED"
        );
        assertThat(changed).isTrue();
        assertThat(item.getTitle()).isEqualTo("原始书名");
        assertThat(item.getAuthorName()).isEqualTo("原作者");
        assertThat(item.getDescription()).isEqualTo("新提取的完整简介");
        assertThat(item.getPublisher()).isEqualTo("人民文学出版社");
        assertThat(item.getMetadataStatus()).isEqualTo("LOCAL_EXTRACTED");

        // 用户手工编辑后，任何自动提取或刮削均不可再覆写
        ReaderMetadataService.apply(item, new UpdateItemMetadataRequest(
                "手工定稿书名", "手工作者", "", null, null, null, null, null, null, null));
        assertThat(item.getDescription()).isNull();
        assertThat(ReaderMetadataService.hasManualOverride(item)).isTrue();

        boolean overwritten = ReaderMetadataMergeService.merge(
                item,
                extracted,
                ReaderMetadataMergeService.MergePolicy.FILL_MISSING_ONLY,
                "MATCHED"
        );
        assertThat(overwritten).isFalse();
        assertThat(item.getTitle()).isEqualTo("手工定稿书名");
        assertThat(item.getDescription()).isNull();
    }

    @Test
    void bangumiProviderParsesSearchAndDetailInfobox() throws Exception {
        ReaderRuntimeConfigService config = mock(ReaderRuntimeConfigService.class);
        ReaderOutboundHttpClient http = mock(ReaderOutboundHttpClient.class);
        when(config.bangumiEnabled()).thenReturn(true);
        when(config.bangumiUrl()).thenReturn("https://api.bgm.tv");

        String searchJson = """
                {
                  "data": [
                    { "id": 4201, "name": "チェンソーマン", "name_cn": "电锯人" }
                  ]
                }
                """;
        String detailJson = """
                {
                  "id": 4201,
                  "name": "チェンソーマン",
                  "name_cn": "电锯人",
                  "summary": "背负债务的少年电次与链锯恶魔的故事。",
                  "date": "2019-03-04",
                  "rating": { "score": 8.4 },
                  "images": { "large": "https://lain.bgm.tv/pic/cover/l/test.jpg" },
                  "tags": [ { "name": "漫画" }, { "name": "黑暗奇幻" } ],
                  "infobox": [
                    { "key": "作者", "value": "藤本树" },
                    { "key": "出版社", "value": "集英社" },
                    { "key": "ISBN", "value": "978-7-02-000220-7" }
                  ]
                }
                """;
        when(http.postJson(anyString(), any(), anyString(), anyMap(), anyBoolean()))
                .thenReturn(JsonSupport.readTree(searchJson));
        when(http.getJson(anyString(), any(), anyMap(), anyBoolean()))
                .thenReturn(JsonSupport.readTree(detailJson));

        BangumiMetadataProvider provider = new BangumiMetadataProvider(config, http);
        NormalizedBookQuery query = ReaderQueryNormalizer.normalize("电锯人", "藤本树", null, null, "COMIC", "zh-CN");
        List<ReaderScrapeCandidate> candidates = provider.search(query);

        assertThat(candidates).hasSize(1);
        ReaderScrapeCandidate hit = candidates.getFirst();
        assertThat(hit.provider()).isEqualTo("BANGUMI");
        assertThat(hit.title()).isEqualTo("电锯人");
        assertThat(hit.authorName()).isEqualTo("藤本树");
        assertThat(hit.description()).contains("链锯恶魔");
        assertThat(hit.publisher()).isEqualTo("集英社");
        assertThat(hit.rating()).isEqualByComparingTo(new BigDecimal("8.4"));
        assertThat(hit.genres()).containsExactly("漫画", "黑暗奇幻");
        assertThat(hit.matchScore()).isGreaterThanOrEqualTo(85);
    }

    @Test
    void googleBooksProviderParsesVolumesAndScalesRatingToTen() throws Exception {
        ReaderRuntimeConfigService config = mock(ReaderRuntimeConfigService.class);
        ReaderOutboundHttpClient http = mock(ReaderOutboundHttpClient.class);
        when(config.googleBooksEnabled()).thenReturn(true);
        when(config.googleBooksUrl()).thenReturn("https://www.googleapis.com/books/v1");
        when(config.googleBooksApiKey()).thenReturn("");

        String json = """
                {
                  "items": [
                    {
                      "id": "gb-001",
                      "volumeInfo": {
                        "title": "故事新编",
                        "authors": ["鲁迅"],
                        "publisher": "人民文学出版社",
                        "publishedDate": "2018-06",
                        "description": "<p>鲁迅代表作之一。</p>",
                        "categories": ["Fiction / Classics"],
                        "language": "zh-CN",
                        "averageRating": 4.5,
                        "industryIdentifiers": [
                          { "type": "ISBN_13", "identifier": "9787020002207" }
                        ],
                        "imageLinks": {
                          "thumbnail": "http://books.google.com/cover.jpg"
                        }
                      }
                    }
                  ]
                }
                """;
        when(http.getJson(anyString(), any(), anyMap(), anyBoolean()))
                .thenReturn(JsonSupport.readTree(json));

        GoogleBooksMetadataProvider provider = new GoogleBooksMetadataProvider(config, http);
        NormalizedBookQuery query = ReaderQueryNormalizer.normalize(
                "故事新编", "鲁迅", "9787020002207", null, "TEXT", "zh-CN");
        List<ReaderScrapeCandidate> candidates = provider.search(query);

        assertThat(candidates).hasSize(1);
        ReaderScrapeCandidate hit = candidates.getFirst();
        assertThat(hit.provider()).isEqualTo("GOOGLE_BOOKS");
        assertThat(hit.rating()).isEqualByComparingTo(new BigDecimal("9.0"));
        assertThat(hit.coverUrl()).isEqualTo("https://books.google.com/cover.jpg");
        assertThat(hit.matchScore()).isEqualTo(100);
    }

    @Test
    void captureOriginalSnapshotSerializesWithoutCyclicReferenceAndRestoresCleanly() {
        ReaderItem item = new ReaderItem();
        item.setTitle("原始标题");
        item.setAuthorName("原作者");
        item.setDescription("原始简介");
        item.setMetadataStatus("LOCAL_EXTRACTED");
        item.setMetadataSource("LOCAL_EPUB");
        item.setExternalIds(Map.of("isbn", "9787020002207"));

        ReaderMetadataService.captureOriginalSnapshot(item);
        item.setTitle("修改后标题");
        item.setMetadataStatus("MATCHED");
        item.setMetadataSource("BANGUMI");

        // 必须能被 Jackson 正常序列化写入 PostgreSQL jsonb，绝不能出现自引用循环
        String json = JsonSupport.toJson(item.getExternalIds());
        assertThat(json).contains("manualMetadataOriginal").contains("9787020002207");

        assertThat(ReaderMetadataService.restoreOriginal(item)).isTrue();
        assertThat(item.getTitle()).isEqualTo("原始标题");
        assertThat(item.getMetadataStatus()).isEqualTo("LOCAL_EXTRACTED");
        assertThat(item.getMetadataSource()).isEqualTo("LOCAL_EPUB");
        assertThat(item.getExternalIds()).containsEntry("isbn", "9787020002207")
                .doesNotContainKey("manualMetadataOriginal");
    }

    @Test
    void searchCandidatesBlocksOutboundCallsWhenScrapeMasterSwitchDisabled() {
        ReaderRuntimeConfigService config = mock(ReaderRuntimeConfigService.class);
        when(config.scrapeEnabled()).thenReturn(false);
        ReaderMetadataProvider provider = mock(ReaderMetadataProvider.class);
        ReaderItemRepository repo = mock(ReaderItemRepository.class);
        ReaderScrapeService service = new ReaderScrapeService(
                repo, null, null, config, null, null, List.of(provider),
                null, null, null, null, null, null);

        assertThatThrownBy(() -> service.searchCandidates(
                UUID.randomUUID(), UUID.randomUUID(), true, "故事新编", null, null))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("reader.scrape.enabled");
        verifyNoInteractions(provider);
    }

    @Test
    void outboundClientFollowsSafeCoverRedirectAndRevalidatesEveryHop() throws Exception {
        byte[] fakePng = new byte[64];
        fakePng[0] = (byte) 0x89;
        fakePng[1] = 0x50;
        fakePng[2] = 0x4E;
        fakePng[3] = 0x47;

        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        try {
            int port = server.getAddress().getPort();
            server.createContext("/cover-start.jpg", exchange -> {
                exchange.getResponseHeaders().add("Location", "/cover-final.png");
                exchange.sendResponseHeaders(302, -1);
                exchange.close();
            });
            server.createContext("/cover-final.png", exchange -> {
                exchange.getResponseHeaders().add("Content-Type", "image/png");
                exchange.sendResponseHeaders(200, fakePng.length);
                exchange.getResponseBody().write(fakePng);
                exchange.close();
            });
            server.start();

            ReaderRuntimeConfigService config = mock(ReaderRuntimeConfigService.class);
            when(config.scrapeProxyUrl()).thenReturn("");
            when(config.customBaseUrl()).thenReturn("http://127.0.0.1:" + port);
            SafeUrlValidator validator = mock(SafeUrlValidator.class);

            ReaderOutboundHttpClient client = new ReaderOutboundHttpClient(config, validator);
            ReaderCoverDraft cover = client.downloadCoverImage("http://127.0.0.1:" + port + "/cover-start.jpg");

            assertThat(cover).isNotNull();
            assertThat(cover.mimeType()).isEqualTo("image/png");
            assertThat(cover.content()).hasSize(fakePng.length);
            // 起始地址与 302 跳转目标均须经过安全校验
            verify(validator, times(2)).requireSafeHttpUrl(anyString());
            // 非白名单托管域名必须被直接拒绝，阻止开放图片代理滥用
            assertThatThrownBy(() -> client.downloadCoverImage("https://evil.example.com/cover.jpg"))
                    .isInstanceOf(BusinessException.class)
                    .hasMessageContaining("不支持的远程封面托管域名");
        } finally {
            server.stop(0);
        }
    }

    @Test
    void bangumiProviderDetectsJapaneseForOriginalEditionWithoutChineseName() throws Exception {
        ReaderRuntimeConfigService config = mock(ReaderRuntimeConfigService.class);
        ReaderOutboundHttpClient http = mock(ReaderOutboundHttpClient.class);
        when(config.bangumiEnabled()).thenReturn(true);
        when(config.bangumiUrl()).thenReturn("https://api.bgm.tv");

        String searchJson = """
                {
                  "data": [
                    { "id": 9901, "name": "チェンソーマン", "name_cn": "" }
                  ]
                }
                """;
        String detailJson = """
                {
                  "id": 9901,
                  "name": "チェンソーマン",
                  "name_cn": "",
                  "summary": "悪魔の心臓を持つ少年デンジの物語。"
                }
                """;
        when(http.postJson(anyString(), any(), anyString(), anyMap(), anyBoolean()))
                .thenReturn(JsonSupport.readTree(searchJson));
        when(http.getJson(anyString(), any(), anyMap(), anyBoolean()))
                .thenReturn(JsonSupport.readTree(detailJson));

        BangumiMetadataProvider provider = new BangumiMetadataProvider(config, http);
        NormalizedBookQuery query = ReaderQueryNormalizer.normalize("チェンソーマン", null, null, null, "COMIC", "ja");
        List<ReaderScrapeCandidate> candidates = provider.search(query);

        assertThat(candidates).hasSize(1);
        assertThat(candidates.getFirst().language()).isEqualTo("ja");
        // Bangumi 必须在配置代理时透传 useConfiguredProxy=true（未配代理时客户端自动直连）。
        verify(http).postJson(anyString(), any(), anyString(), anyMap(), eq(true));
        verify(http).getJson(anyString(), any(), anyMap(), eq(true));
    }

    @Test
    void outboundClientRejectsSvgCoverAndPreviewRespectsMasterSwitch() throws Exception {
        byte[] fakeSvg = "<svg xmlns=\"http://www.w3.org/2000/svg\"></svg>".getBytes();
        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        try {
            int port = server.getAddress().getPort();
            server.createContext("/bad.svg", exchange -> {
                exchange.getResponseHeaders().add("Content-Type", "image/svg+xml");
                exchange.sendResponseHeaders(200, fakeSvg.length);
                exchange.getResponseBody().write(fakeSvg);
                exchange.close();
            });
            server.start();

            ReaderRuntimeConfigService config = mock(ReaderRuntimeConfigService.class);
            when(config.scrapeProxyUrl()).thenReturn("");
            when(config.customBaseUrl()).thenReturn("http://127.0.0.1:" + port);
            SafeUrlValidator validator = mock(SafeUrlValidator.class);

            ReaderOutboundHttpClient client = new ReaderOutboundHttpClient(config, validator);
            assertThat(client.downloadCoverImage("http://127.0.0.1:" + port + "/bad.svg")).isNull();
        } finally {
            server.stop(0);
        }

        ReaderRuntimeConfigService disabledConfig = mock(ReaderRuntimeConfigService.class);
        when(disabledConfig.scrapeEnabled()).thenReturn(false);
        ReaderOutboundHttpClient mockHttp = mock(ReaderOutboundHttpClient.class);
        ReaderScrapeService service = new ReaderScrapeService(
                mock(ReaderItemRepository.class), null, null, disabledConfig, mockHttp, null, List.of(),
                null, null, null, null, null, null);
        assertThatThrownBy(() -> service.previewCover("https://books.google.com/cover.jpg"))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("reader.scrape.enabled");
        verifyNoInteractions(mockHttp);
    }
}
