package com.omninest.app.migration;

import static org.assertj.core.api.Assertions.assertThat;

import com.omninest.modules.configcenter.domain.ConfigDefinition;
import com.omninest.modules.configcenter.domain.ConfigDefinitionCatalog;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.util.LinkedHashSet;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.stream.Collectors;
import org.junit.jupiter.api.Test;

/**
 * 无需 Docker 即可验证 V002 与配置中心代码目录没有漂移。
 */
class BuiltinConfigCatalogScriptContractTest {
    private static final Pattern CONFIG_ROW = Pattern.compile("\\('([^']+)',");

    @Test
    void baselineCatalogKeysMatchCodeCatalogExactly() throws IOException {
        String migration = readResource("db/migration/V002__builtin_catalog.sql");
        int start = migration.indexOf("-- 配置中心受控目录");
        int end = migration.indexOf("-- 内置角色。", start);
        assertThat(start).isGreaterThanOrEqualTo(0);
        assertThat(end).isGreaterThan(start);

        Set<String> baselineKeys = new LinkedHashSet<>();
        Matcher matcher = CONFIG_ROW.matcher(migration.substring(start, end));
        while (matcher.find()) {
            baselineKeys.add(matcher.group(1));
        }
        for (String migrationFile : java.util.List.of(
                "db/migration/V014__reader_metadata_scrape_support.sql",
                "db/migration/V019__reader_opds_tokens_and_config.sql",
                "db/migration/V021__reader_tts_openai_config.sql",
                "db/migration/V022__reader_tts_multi_provider_config.sql",
                "db/migration/V024__reader_tts_independent_channels.sql")) {
            String extraMigration = readResource(migrationFile);
            int configStart = extraMigration.indexOf("INSERT INTO omni.config_entries");
            assertThat(configStart).as("迁移脚本 %s 缺少配置目录插入语句", migrationFile).isGreaterThanOrEqualTo(0);
            Matcher extraMatcher = CONFIG_ROW.matcher(extraMigration.substring(configStart));
            while (extraMatcher.find()) {
                baselineKeys.add(extraMatcher.group(1));
            }
        }
        Set<String> catalogKeys = ConfigDefinitionCatalog.definitions().stream()
                .map(ConfigDefinition::key)
                .collect(Collectors.toCollection(LinkedHashSet::new));

        assertThat(baselineKeys).hasSize(98).containsExactlyInAnyOrderElementsOf(catalogKeys);
        assertThat(baselineKeys).doesNotContain("auth.two-factor.required-roles");
    }

    private String readResource(String resourceName) throws IOException {
        try (InputStream stream = getClass().getClassLoader().getResourceAsStream(resourceName)) {
            assertThat(stream).as("迁移资源 %s", resourceName).isNotNull();
            return new String(stream.readAllBytes(), StandardCharsets.UTF_8);
        }
    }
}
