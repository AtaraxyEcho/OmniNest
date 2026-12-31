package com.omninest.modules.reader.service;

import com.omninest.modules.reader.domain.ReaderItem;
import com.omninest.modules.reader.service.model.ReaderExtractedMetadata;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;

/**
 * 阅读元数据安全合并服务。
 *
 * <p>统一承载本地内嵌元数据回填与在线刮削自动合并规则：
 * 严禁覆盖用户手工编辑过的条目（{@link ReaderMetadataService#hasManualOverride}），
 * 且默认坚持「只补空位（Fill-Missing-Only）」原则，防止低质量外部源污染本地高质量字段。
 */
public final class ReaderMetadataMergeService {

    private static final String GENRES_ITEMS_KEY = "items";
    private static final String ISBN_KEY = "isbn";
    private static final String SERIES_NAME_KEY = "seriesName";
    private static final String VOLUME_NUMBER_KEY = "volumeNumber";

    public enum MergePolicy {
        /** 导入/解析阶段：非手工覆盖时，标题与作者优先采用文档内嵌元数据，其余字段只补空位。 */
        INITIAL_LOCAL_PARSE,
        /** 存量本地补全 / 在线自动刮削：所有字段严格只补空位，绝不覆盖已有非空内容。 */
        FILL_MISSING_ONLY
    }

    private ReaderMetadataMergeService() {
    }

    /**
     * 将提取或刮削得到的元数据按策略安全合并到条目。
     *
     * @return 是否实际变更了任意元数据字段
     */
    public static boolean merge(
            ReaderItem item,
            ReaderExtractedMetadata extracted,
            MergePolicy policy,
            String targetStatus
    ) {
        if (item == null || extracted == null || !extracted.hasUsefulFields()) {
            return false;
        }
        boolean manualOverride = ReaderMetadataService.hasManualOverride(item)
                || "MANUAL".equalsIgnoreCase(item.getMetadataStatus());
        if (manualOverride) {
            if ((item.getTitle() == null || item.getTitle().isBlank()) && hasText(extracted.title())) {
                item.setTitle(clamp(extracted.title(), 500));
                return true;
            }
            return false;
        }

        boolean changed = false;
        if (policy == MergePolicy.INITIAL_LOCAL_PARSE) {
            if (hasText(extracted.title())) {
                String nextTitle = clamp(extracted.title(), 500);
                if (!nextTitle.equals(item.getTitle())) {
                    item.setTitle(nextTitle);
                    changed = true;
                }
            }
            if (hasText(extracted.authorName())) {
                String nextAuthor = clamp(extracted.authorName(), 300);
                if (!nextAuthor.equals(item.getAuthorName())) {
                    item.setAuthorName(nextAuthor);
                    changed = true;
                }
            }
        } else {
            if (!hasText(item.getTitle()) && hasText(extracted.title())) {
                item.setTitle(clamp(extracted.title(), 500));
                changed = true;
            }
            if (!hasText(item.getAuthorName()) && hasText(extracted.authorName())) {
                item.setAuthorName(clamp(extracted.authorName(), 300));
                changed = true;
            }
        }

        if (!hasText(item.getDescription()) && hasText(extracted.description())) {
            item.setDescription(extracted.description().strip());
            changed = true;
        }
        if (!hasText(item.getPublisher()) && hasText(extracted.publisher())) {
            item.setPublisher(clamp(extracted.publisher(), 300));
            changed = true;
        }
        if (!hasText(item.getLanguage()) && hasText(extracted.language())) {
            item.setLanguage(clamp(extracted.language(), 50));
            changed = true;
        }
        if (item.getReleaseDate() == null && extracted.releaseDate() != null) {
            item.setReleaseDate(extracted.releaseDate());
            changed = true;
        }
        if (item.getRating() == null && extracted.rating() != null) {
            item.setRating(extracted.rating());
            changed = true;
        }
        if (!extracted.genres().isEmpty()) {
            changed |= mergeGenres(item, extracted.genres());
        }

        Map<String, Object> externalIds = copyMap(item.getExternalIds());
        boolean externalChanged = false;
        if (!hasText(stringValue(externalIds.get(ISBN_KEY))) && hasText(extracted.isbn())) {
            externalIds.put(ISBN_KEY, extracted.isbn().strip());
            externalChanged = true;
        }
        if (!hasText(stringValue(externalIds.get(SERIES_NAME_KEY))) && hasText(extracted.seriesName())) {
            externalIds.put(SERIES_NAME_KEY, extracted.seriesName().strip());
            externalChanged = true;
        }
        if (externalIds.get(VOLUME_NUMBER_KEY) == null && extracted.volumeNumber() != null) {
            externalIds.put(VOLUME_NUMBER_KEY, extracted.volumeNumber());
            externalChanged = true;
        }
        if (externalChanged) {
            item.setExternalIds(externalIds);
            changed = true;
        }

        if (changed) {
            if (hasText(extracted.sourceTag()) && !hasText(item.getMetadataSource())) {
                item.setMetadataSource(extracted.sourceTag());
            } else if (hasText(extracted.sourceTag()) && "MATCHED".equalsIgnoreCase(targetStatus)) {
                item.setMetadataSource(extracted.sourceTag());
            }
            if (hasText(targetStatus) && !"MATCHED".equalsIgnoreCase(item.getMetadataStatus())) {
                item.setMetadataStatus(targetStatus);
            }
        }
        return changed;
    }

    private static boolean mergeGenres(ReaderItem item, List<String> incoming) {
        Map<String, Object> genres = copyMap(item.getGenres());
        LinkedHashSet<String> merged = new LinkedHashSet<>();
        Object existing = genres.get(GENRES_ITEMS_KEY);
        if (existing instanceof List<?> list) {
            for (Object value : list) {
                if (value != null) {
                    String text = value.toString().strip();
                    if (!text.isEmpty()) {
                        merged.add(text);
                    }
                }
            }
        }
        int before = merged.size();
        for (String tag : incoming) {
            if (merged.size() >= 8) {
                break;
            }
            if (hasText(tag)) {
                merged.add(tag.strip());
            }
        }
        if (merged.size() == before) {
            return false;
        }
        genres.put(GENRES_ITEMS_KEY, new ArrayList<>(merged));
        item.setGenres(genres);
        return true;
    }

    private static Map<String, Object> copyMap(Object value) {
        Map<String, Object> copy = new LinkedHashMap<>();
        if (value instanceof Map<?, ?> values) {
            values.forEach((key, nested) -> {
                if (key instanceof String name) {
                    copy.put(name, nested);
                }
            });
        }
        return copy;
    }

    private static String stringValue(Object value) {
        return value == null ? null : value.toString();
    }

    private static boolean hasText(String value) {
        return value != null && !value.isBlank();
    }

    private static String clamp(String value, int maxLength) {
        String trimmed = value.strip();
        return trimmed.length() > maxLength ? trimmed.substring(0, maxLength).strip() : trimmed;
    }
}
