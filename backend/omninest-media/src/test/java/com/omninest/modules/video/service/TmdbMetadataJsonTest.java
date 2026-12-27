package com.omninest.modules.video.service;

import static org.assertj.core.api.Assertions.assertThat;

import com.omninest.common.json.JsonSupport;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.JsonNode;

/**
 * TMDB 详情 JSON 解析与编辑信息合并测试。
 *
 * @author OmniNest
 */
class TmdbMetadataJsonTest {

    @Test
    void parseStudiosPrefersProductionCompaniesAndFallsBackToNetworks() {
        JsonNode withCompanies = JsonSupport.readTree("""
                {
                  "production_companies": [
                    {"id": 3464, "name": "Madhouse", "origin_country": "JP"}
                  ],
                  "networks": [
                    {"id": 57, "name": "Nippon TV", "origin_country": "JP"}
                  ]
                }
                """);
        assertThat(TmdbMetadataJson.parseStudios(
                withCompanies.path("production_companies"), withCompanies.path("networks")))
                .singleElement()
                .satisfies(studio -> assertThat(studio).containsEntry("name", "Madhouse"));

        JsonNode onlyNetworks = JsonSupport.readTree("""
                {
                  "production_companies": [],
                  "networks": [
                    {"id": 213, "name": "Netflix", "origin_country": ""}
                  ]
                }
                """);
        assertThat(TmdbMetadataJson.parseStudios(
                onlyNetworks.path("production_companies"), onlyNetworks.path("networks")))
                .singleElement()
                .satisfies(studio -> assertThat(studio).containsEntry("name", "Netflix"));
    }

    @Test
    void parseCountriesFallsBackToOriginCountryAndParsesStatus() {
        JsonNode tvDetail = JsonSupport.readTree("""
                {
                  "production_countries": [],
                  "origin_country": ["jp", "US", "JP"],
                  "status": " Returning Series "
                }
                """);

        List<Map<String, Object>> countries = TmdbMetadataJson.parseCountries(
                tvDetail.path("production_countries"), tvDetail.path("origin_country"));

        assertThat(countries).hasSize(2);
        assertThat(countries.get(0)).containsEntry("iso_3166_1", "JP");
        assertThat(countries.get(1)).containsEntry("iso_3166_1", "US");
        assertThat(TmdbMetadataJson.parseStatus(tvDetail)).isEqualTo("Returning Series");
    }

    @Test
    void mergeEditorialMetadataEnrichesReadCopyWithoutMutatingEntityMap() {
        Map<String, Object> entityMap = new LinkedHashMap<>();
        entityMap.put("provider", "TMDB");
        entityMap.put("externalId", "209867");
        List<Map<String, Object>> studios = List.of(Map.of("id", 3464, "name", "Madhouse"));
        List<Map<String, Object>> countries = List.of(Map.of("iso_3166_1", "JP", "name", "Japan"));

        Map<String, Object> merged = TmdbMetadataJson.mergeEditorialMetadata(
                entityMap, studios, countries, "ja");

        assertThat(merged)
                .containsEntry("provider", "TMDB")
                .containsEntry("studio", "Madhouse")
                .containsEntry("studios", List.of("Madhouse"))
                .containsEntry("countries", List.of("JP"))
                .containsEntry("originalLanguage", "ja");
        // 只读查询路径不得直接改写 JPA 托管实体自身的 metadata 引用。
        assertThat(entityMap).doesNotContainKey("studio").doesNotContainKey("countries");
    }

    @Test
    void applyEditorialMetadataWritesStudioCountriesAndStatus() {
        Map<String, Object> metadata = new LinkedHashMap<>();
        List<Map<String, Object>> studios = List.of(
                Map.of("id", 1, "name", "Image Ten"),
                Map.of("id", 2, "name", "Laurel Group")
        );
        List<Map<String, Object>> countries = List.of(
                Map.of("iso_3166_1", "US", "name", "United States of America")
        );

        TmdbMetadataJson.applyEditorialMetadata(metadata, studios, countries, "Released", "en");

        assertThat(metadata)
                .containsEntry("studio", "Image Ten")
                .containsEntry("studios", List.of("Image Ten", "Laurel Group"))
                .containsEntry("countries", List.of("US"))
                .containsEntry("status", "Released")
                .containsEntry("originalLanguage", "en");
    }
}
