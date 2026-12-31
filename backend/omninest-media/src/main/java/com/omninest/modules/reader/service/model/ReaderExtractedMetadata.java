package com.omninest.modules.reader.service.model;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;

/**
 * 从本地阅读文件或旁挂元数据文件提取的结构化元数据草稿。
 *
 * @param title 书名
 * @param authorName 作者名
 * @param description 简介
 * @param publisher 出版社
 * @param language 规范化语言码（如 zh-CN / en / ja）
 * @param releaseDate 出版日期
 * @param rating 评分（0-10）
 * @param genres 分类/标签列表
 * @param isbn 标准 ISBN-13 或 ISBN-10
 * @param seriesName 系列名
 * @param volumeNumber 卷号
 * @param readingDirection 阅读方向提示（ltr / rtl）
 * @param sourceTag 元数据来源标签（LOCAL_EPUB / LOCAL_COMICINFO / LOCAL_PDF / LOCAL_TXT）
 */
public record ReaderExtractedMetadata(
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
        String readingDirection,
        String sourceTag
) {

    public ReaderExtractedMetadata {
        genres = genres == null ? List.of() : List.copyOf(genres);
    }

    public static ReaderExtractedMetadata empty(String sourceTag) {
        return new ReaderExtractedMetadata(
                null, null, null, null, null, null, null, List.of(), null, null, null, null, sourceTag);
    }

    public boolean hasUsefulFields() {
        return hasText(title)
                || hasText(authorName)
                || hasText(description)
                || hasText(publisher)
                || hasText(language)
                || releaseDate != null
                || rating != null
                || !genres.isEmpty()
                || hasText(isbn)
                || hasText(seriesName)
                || volumeNumber != null;
    }

    public ReaderExtractedMetadata withDescription(String nextDescription) {
        return new ReaderExtractedMetadata(
                title,
                authorName,
                nextDescription,
                publisher,
                language,
                releaseDate,
                rating,
                genres,
                isbn,
                seriesName,
                volumeNumber,
                readingDirection,
                sourceTag
        );
    }

    public ReaderExtractedMetadata withSourceTag(String nextSourceTag) {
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
                readingDirection,
                nextSourceTag
        );
    }

    private static boolean hasText(String value) {
        return value != null && !value.isBlank();
    }
}
