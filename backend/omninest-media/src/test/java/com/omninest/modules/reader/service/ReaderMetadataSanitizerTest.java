package com.omninest.modules.reader.service;

import static org.assertj.core.api.Assertions.assertThat;

import com.omninest.modules.reader.service.model.ReaderExtractedMetadata;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.w3c.dom.Document;

class ReaderMetadataSanitizerTest {

    @Test
    void sanitizesHtmlDescriptionPreservingParagraphBreaksAndDecodingEntities() {
        String raw = "<p>第一篇《补天》&mdash;&mdash;原先题作《不周山》。</p>"
                + "<p>女娲炼石补天<br/>神话新编 &amp; 经典故事。</p>";

        String cleaned = ReaderMetadataSanitizer.sanitizeDescription(raw);

        assertThat(cleaned).isEqualTo("第一篇《补天》——原先题作《不周山》。\n女娲炼石补天\n神话新编 & 经典故事。");
    }

    @Test
    void filtersNoisyGenresClassificationCodesAndLimitsCount() {
        List<String> genres = ReaderMetadataSanitizer.sanitizeGenres(List.of(
                "文学 / 现代小说、鲁迅研究; I246.5",
                "ePUBw.COM下载, kindle推送, 精校版, 杂文集, 历史, 哲学, 散文, 社科, 政治, 传记"
        ));

        assertThat(genres)
                .containsExactly("文学", "现代小说", "鲁迅研究", "杂文集", "历史", "哲学", "散文", "社科")
                .doesNotContain("I246.5", "ePUBw.COM下载", "kindle推送", "精校版");
    }

    @Test
    void filtersTitleAuthorMagazineRegionAndLcYearPrefixesFromGenres() {
        List<String> genres = ReaderMetadataSanitizer.sanitizeGenres(
                List.of("1801-1825--Fiction", "三体", "刘慈欣", "科幻", "硬科幻", "周刊少年JUMP", "国产"),
                "三体",
                "刘慈欣"
        );

        assertThat(genres)
                .containsExactly("Fiction", "科幻", "硬科幻")
                .doesNotContain("1801-1825", "三体", "刘慈欣", "周刊少年JUMP", "国产");
    }

    @Test
    void validatesIsbn13AndIsbn10WithChecksums() {
        assertThat(ReaderMetadataSanitizer.extractValidIsbn(List.of(
                "urn:uuid:12345678-1234-1234-1234-123456789012",
                "urn:isbn:978-7-02-000220-7",
                "9780000000000"
        ))).isEqualTo("9787020002207");

        assertThat(ReaderMetadataSanitizer.extractValidIsbn(List.of(
                "ISBN 0-306-40615-2"
        ))).isEqualTo("0306406152");

        assertThat(ReaderMetadataSanitizer.extractValidIsbn(List.of(
                "978-7-02-000220-0"
        ))).isNull();
    }

    @Test
    void parsesFlexibleDatesAndNormalizesLanguagesIgnoringCharsets() {
        assertThat(ReaderMetadataSanitizer.parseFlexibleDate("2021-05-12T00:00:00Z"))
                .isEqualTo(LocalDate.of(2021, 5, 12));
        assertThat(ReaderMetadataSanitizer.parseFlexibleDate("2021-05"))
                .isEqualTo(LocalDate.of(2021, 5, 1));
        assertThat(ReaderMetadataSanitizer.parseFlexibleDate("1936"))
                .isEqualTo(LocalDate.of(1936, 1, 1));

        assertThat(ReaderMetadataSanitizer.normalizeLanguage("zh-Hans")).isEqualTo("zh-CN");
        assertThat(ReaderMetadataSanitizer.normalizeLanguage("zh_TW")).isEqualTo("zh-TW");
        assertThat(ReaderMetadataSanitizer.normalizeLanguage("en-US")).isEqualTo("en");
        assertThat(ReaderMetadataSanitizer.normalizeLanguage("UTF-8")).isNull();
        assertThat(ReaderMetadataSanitizer.normalizeLanguage("GB18030")).isNull();
    }

    @Test
    void parsesComicInfoXmlSafelyAndExtractsFullMetadata() {
        String xml = """
                <?xml version="1.0" encoding="UTF-8"?>
                <ComicInfo>
                  <Title>电锯人 第1卷</Title>
                  <Series>电锯人</Series>
                  <Number>1</Number>
                  <Summary>背负债务的少年电次与链锯恶魔波奇塔相依为命。</Summary>
                  <Writer>藤本树</Writer>
                  <Publisher>集英社</Publisher>
                  <Genre>少年, 黑暗奇幻</Genre>
                  <LanguageISO>zh-CN</LanguageISO>
                  <Year>2019</Year>
                  <Month>3</Month>
                  <Day>4</Day>
                  <Manga>YesAndRightToLeft</Manga>
                </ComicInfo>
                """;

        ReaderExtractedMetadata meta = ReaderMetadataSanitizer.parseComicInfoXml(xml);

        assertThat(meta.title()).isEqualTo("电锯人 第1卷");
        assertThat(meta.seriesName()).isEqualTo("电锯人");
        assertThat(meta.volumeNumber()).isEqualTo(1);
        assertThat(meta.authorName()).isEqualTo("藤本树");
        assertThat(meta.description()).contains("链锯恶魔波奇塔");
        assertThat(meta.publisher()).isEqualTo("集英社");
        assertThat(meta.genres()).containsExactly("少年", "黑暗奇幻");
        assertThat(meta.language()).isEqualTo("zh-CN");
        assertThat(meta.releaseDate()).isEqualTo(LocalDate.of(2019, 3, 4));
        assertThat(meta.readingDirection()).isEqualTo("rtl");
    }

    @Test
    void extractsTxtPreambleMetadataWithoutPollutingLanguageWithCharset() {
        String preamble = """
                书名：诡秘之主
                作者：爱潜水的乌贼
                分类：奇幻 / 克苏鲁
                内容简介：
                蒸汽与机械的浪潮中，谁能触及非凡？
                历史和黑暗的迷雾里，又是谁在耳语？
                ====
                """;

        ReaderExtractedMetadata meta = ReaderMetadataSanitizer.extractTxtPreambleMetadata(preamble);

        assertThat(meta.authorName()).isEqualTo("爱潜水的乌贼");
        assertThat(meta.genres()).containsExactly("奇幻", "克苏鲁");
        assertThat(meta.description()).contains("蒸汽与机械的浪潮中").contains("历史和黑暗的迷雾里");
        assertThat(meta.language()).isEqualTo("zh-CN");
    }

    @Test
    void extractsFullOpfMetadataIncludingGenresIsbnSeriesAndCalibreRating() {
        String opf = """
                <?xml version="1.0" encoding="UTF-8"?>
                <package xmlns="http://www.idpf.org/2007/opf"
                         xmlns:dc="http://purl.org/dc/elements/1.1/"
                         xmlns:opf="http://www.idpf.org/2007/opf"
                         version="3.0">
                  <metadata>
                    <dc:title>故事新编</dc:title>
                    <dc:creator opf:role="aut">鲁迅</dc:creator>
                    <dc:creator opf:role="trl">某译者</dc:creator>
                    <dc:description>&lt;p&gt;鲁迅唯一一部以历史神话为题材的短篇小说集。&lt;/p&gt;</dc:description>
                    <dc:publisher>人民文学出版社</dc:publisher>
                    <dc:language>zh-Hans</dc:language>
                    <dc:date opf:event="publication">1973-03-01</dc:date>
                    <dc:subject>中国现代文学 / 短篇小说</dc:subject>
                    <dc:subject>神话改写</dc:subject>
                    <dc:identifier opf:scheme="ISBN">978-7-02-000220-7</dc:identifier>
                    <meta name="calibre:series" content="鲁迅全集"/>
                    <meta name="calibre:series_index" content="2.0"/>
                    <meta name="calibre:rating" content="9.2"/>
                  </metadata>
                </package>
                """;
        Document doc = ReaderXmlSafety.parse(opf);
        ReaderExtractedMetadata meta = new ComicEpubParser().extractOpfMetadata(doc, "ltr");

        assertThat(meta.title()).isEqualTo("故事新编");
        assertThat(meta.authorName()).isEqualTo("鲁迅");
        assertThat(meta.description()).isEqualTo("鲁迅唯一一部以历史神话为题材的短篇小说集。");
        assertThat(meta.publisher()).isEqualTo("人民文学出版社");
        assertThat(meta.language()).isEqualTo("zh-CN");
        assertThat(meta.releaseDate()).isEqualTo(LocalDate.of(1973, 3, 1));
        assertThat(meta.genres()).containsExactly("中国现代文学", "短篇小说", "神话改写");
        assertThat(meta.isbn()).isEqualTo("9787020002207");
        assertThat(meta.seriesName()).isEqualTo("鲁迅全集");
        assertThat(meta.volumeNumber()).isEqualTo(2);
        assertThat(meta.rating()).isEqualByComparingTo(new BigDecimal("9.2"));
    }
}
