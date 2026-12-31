package com.omninest.modules.reader.service;

import com.omninest.modules.reader.service.ReaderQueryNormalizer.NormalizedBookQuery;
import com.omninest.modules.reader.service.model.ReaderExtractedMetadata;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;

/**
 * 阅读器外部元数据提供方策略接口（Bangumi / Google Books / Open Library / Custom）。
 */
public interface ReaderMetadataProvider {

    /** 稳定提供方标识：BANGUMI / GOOGLE_BOOKS / OPEN_LIBRARY / CUSTOM。 */
    String providerId();

    /** 当前运行时配置下是否启用。 */
    boolean isEnabled();

    /** 面向指定内容类型（TEXT / COMIC）的查询优先级，数值越小越优先。 */
    int priorityFor(String contentKind);

    /** 根据归一化查询检索候选列表。 */
    List<ReaderScrapeCandidate> search(NormalizedBookQuery query);

    /** 单个刮削候选模型。 */
    record ReaderScrapeCandidate(
            String provider,
            String externalId,
            String title,
            String authorName,
            String description,
            String publisher,
            String language,
            LocalDate releaseDate,
            BigDecimal rating,
            List<String> genres,
            String isbn,
            String seriesName,
            Integer volumeNumber,
            String coverUrl,
            int matchScore
    ) {
        public ReaderScrapeCandidate {
            genres = genres == null ? List.of() : List.copyOf(genres);
        }

        public ReaderExtractedMetadata toExtractedMetadata() {
            return new ReaderExtractedMetadata(
                    title,
                    authorName,
                    description,
                    publisher,
                    language,
                    releaseDate,
                    rating,
                    genres,
                    isbn,
                    seriesName,
                    volumeNumber,
                    null,
                    provider
            );
        }
    }
}
