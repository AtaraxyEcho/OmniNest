package com.omninest.modules.video.service;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import tools.jackson.databind.JsonNode;

/**
 * TMDB 详情里的数组与发行状态字段解析，以及实体到响应 metadata 的编辑信息合并。
 * 供 TMDB 提供器、刮削执行服务与详情查询转换器复用。
 *
 * @author OmniNest
 */
final class TmdbMetadataJson {

    private static final int MAX_EDITORIAL_ITEMS = 4;

    private TmdbMetadataJson() {
    }

    static List<String> extractGenreNames(JsonNode genres) {
        if (genres == null || !genres.isArray() || genres.isEmpty()) {
            return List.of();
        }
        List<String> names = new ArrayList<>();
        for (int i = 0; i < genres.size(); i++) {
            String name = genres.get(i).path("name").asString(null);
            if (name != null && !name.isBlank()) {
                names.add(name);
            }
        }
        return names;
    }

    static List<Map<String, Object>> parseCompanyList(JsonNode companies) {
        if (companies == null || !companies.isArray() || companies.isEmpty()) {
            return List.of();
        }
        List<Map<String, Object>> result = new ArrayList<>();
        for (int i = 0; i < companies.size(); i++) {
            JsonNode company = companies.get(i);
            String name = text(company, "name");
            if (name.isBlank()) {
                continue;
            }
            Map<String, Object> map = new LinkedHashMap<>();
            map.put("id", company.hasNonNull("id") ? company.path("id").asInt() : null);
            map.put("name", name);
            map.put("origin_country", text(company, "origin_country"));
            result.add(map);
        }
        return result;
    }

    /**
     * 优先解析制作公司；若 TMDB 剧集仅填写了播出平台（networks），回退到 networks。
     */
    static List<Map<String, Object>> parseStudios(JsonNode productionCompanies, JsonNode networks) {
        List<Map<String, Object>> companies = parseCompanyList(productionCompanies);
        if (!companies.isEmpty()) {
            return companies;
        }
        return parseCompanyList(networks);
    }

    static List<Map<String, Object>> parseCountryList(JsonNode countries) {
        if (countries == null || !countries.isArray() || countries.isEmpty()) {
            return List.of();
        }
        List<Map<String, Object>> result = new ArrayList<>();
        for (int i = 0; i < countries.size(); i++) {
            JsonNode country = countries.get(i);
            String iso = text(country, "iso_3166_1").toUpperCase(Locale.ROOT);
            String name = text(country, "name");
            if (iso.isBlank() && name.isBlank()) {
                continue;
            }
            Map<String, Object> map = new LinkedHashMap<>();
            map.put("iso_3166_1", iso);
            map.put("name", name);
            result.add(map);
        }
        return result;
    }

    /**
     * 优先解析 production_countries；部分 TMDB 剧集/动漫仅填写 origin_country（ISO 国家码数组）时按后者补齐。
     */
    static List<Map<String, Object>> parseCountries(JsonNode productionCountries, JsonNode originCountry) {
        List<Map<String, Object>> countries = parseCountryList(productionCountries);
        if (!countries.isEmpty() || originCountry == null || !originCountry.isArray() || originCountry.isEmpty()) {
            return countries;
        }
        List<Map<String, Object>> fallback = new ArrayList<>();
        Set<String> seen = new LinkedHashSet<>();
        for (int i = 0; i < originCountry.size(); i++) {
            String raw = originCountry.get(i).asString(null);
            if (raw == null || raw.isBlank()) {
                continue;
            }
            String code = raw.trim().toUpperCase(Locale.ROOT);
            if (!seen.add(code)) {
                continue;
            }
            Map<String, Object> map = new LinkedHashMap<>();
            map.put("iso_3166_1", code);
            map.put("name", "");
            fallback.add(map);
        }
        return fallback;
    }

    /**
     * 提取 TMDB 发行/完结状态（如 Ended / Returning Series / Released / In Production）。
     */
    static String parseStatus(JsonNode detail) {
        if (detail == null) {
            return null;
        }
        String raw = detail.path("status").asString(null);
        if (raw == null || raw.isBlank()) {
            return null;
        }
        return raw.trim();
    }

    static List<String> extractStudioNames(List<Map<String, Object>> studios) {
        if (studios == null || studios.isEmpty()) {
            return List.of();
        }
        Set<String> names = new LinkedHashSet<>();
        for (Map<String, Object> studio : studios) {
            if (studio == null) {
                continue;
            }
            Object raw = studio.get("name");
            if (raw instanceof String name && !name.isBlank()) {
                names.add(name.trim());
                if (names.size() >= MAX_EDITORIAL_ITEMS) {
                    break;
                }
            }
        }
        return List.copyOf(names);
    }

    static List<String> extractCountryCodesOrNames(List<Map<String, Object>> countries) {
        if (countries == null || countries.isEmpty()) {
            return List.of();
        }
        Set<String> values = new LinkedHashSet<>();
        for (Map<String, Object> country : countries) {
            if (country == null) {
                continue;
            }
            String iso = stringField(country.get("iso_3166_1"));
            String name = stringField(country.get("name"));
            String picked = !iso.isBlank() ? iso.toUpperCase(Locale.ROOT) : name;
            if (!picked.isBlank()) {
                values.add(picked);
                if (values.size() >= MAX_EDITORIAL_ITEMS) {
                    break;
                }
            }
        }
        return List.copyOf(values);
    }

    /**
     * 刮削落库时将制作公司、国家地区、完结/上映状态与原始语言同步写入 provider_metadata，便于客户端统一读取。
     */
    static void applyEditorialMetadata(
            Map<String, Object> metadata,
            List<Map<String, Object>> studios,
            List<Map<String, Object>> countries,
            String status,
            String originalLanguage
    ) {
        if (metadata == null) {
            return;
        }
        List<String> studioNames = extractStudioNames(studios);
        if (!studioNames.isEmpty()) {
            metadata.put("studio", studioNames.get(0));
            metadata.put("studios", studioNames);
        }
        List<String> countryCodes = extractCountryCodesOrNames(countries);
        if (!countryCodes.isEmpty()) {
            metadata.put("countries", countryCodes);
        }
        if (status != null && !status.isBlank()) {
            metadata.put("status", status.trim());
        }
        if (originalLanguage != null && !originalLanguage.isBlank()) {
            metadata.put("originalLanguage", originalLanguage.trim());
        }
    }

    /**
     * 读取 DTO 时将实体列中已落库的 studios / countries 合并进 metadata 浅拷贝，
     * 使历史已刮削影片无需重新刮削即可直接展示制作公司与国家地区，且不修改 JPA 托管实体。
     */
    static Map<String, Object> mergeEditorialMetadata(
            Map<String, Object> baseMetadata,
            List<Map<String, Object>> studios,
            List<Map<String, Object>> countries,
            String originalLanguage
    ) {
        Map<String, Object> merged = baseMetadata == null
                ? new LinkedHashMap<>()
                : new LinkedHashMap<>(baseMetadata);
        List<String> studioNames = extractStudioNames(studios);
        if (!studioNames.isEmpty()) {
            merged.putIfAbsent("studio", studioNames.get(0));
            merged.putIfAbsent("studios", studioNames);
        }
        List<String> countryCodes = extractCountryCodesOrNames(countries);
        if (!countryCodes.isEmpty()) {
            merged.putIfAbsent("countries", countryCodes);
        }
        if (originalLanguage != null && !originalLanguage.isBlank()) {
            merged.putIfAbsent("originalLanguage", originalLanguage.trim());
        }
        return merged;
    }

    private static String stringField(Object value) {
        if (value instanceof String s) {
            return s.trim();
        }
        return "";
    }

    private static String text(JsonNode item, String key) {
        String value = item.path(key).asString(null);
        return value == null ? "" : value.trim();
    }
}
