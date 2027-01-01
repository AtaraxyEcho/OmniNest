package com.omninest.app.migration;

import java.net.URL;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.regex.Pattern;
import java.util.stream.Stream;
import org.assertj.core.api.Assertions;
import org.junit.jupiter.api.Test;

/**
 * Flyway 迁移资源目录约束测试。
 *
 * @author OmniNest
 */
class FlywayMigrationLayoutTest {
    private static final Pattern MIGRATION_NAME = Pattern.compile("V\\d{3}__[a-z0-9_]+\\.sql");

    @Test
    void migrationDirectoryContainsOnlyVersionedScripts() throws Exception {
        URL resource = Thread.currentThread()
                .getContextClassLoader()
                .getResource("db/migration");
        Assertions.assertThat(resource).as("Flyway 迁移目录必须存在").isNotNull();

        List<String> scriptNames;
        try (Stream<Path> files = Files.list(Path.of(resource.toURI()))) {
            scriptNames = files
                    .filter(Files::isRegularFile)
                    .map(path -> path.getFileName().toString())
                    .filter(name -> name.endsWith(".sql"))
                    .sorted()
                    .toList();
        }

        Assertions.assertThat(scriptNames).isNotEmpty();
        Assertions.assertThat(scriptNames).containsExactly(
                "V001__init_schema.sql",
                "V002__builtin_catalog.sql",
                "V003__user_initial_password_change_policy.sql",
                "V004__photo_display_orders_and_music_word_lyrics.sql",
                "V005__drop_redundant_photo_display_orders_owner_index.sql",
                "V006__upload_quota_guard_and_index_tuning.sql",
                "V007__sync_events_retention_indexes.sql",
                "V008__photo_effective_date_index.sql",
                "V009__remote_reference_storage_locations.sql",
                "V010__audit_security_and_index_hardening.sql",
                "V011__audit_full_remediation_constraints_and_cleanup.sql",
                "V012__rename_object_version_id.sql",
                "V013__reader_annotation_style.sql",
                "V014__reader_metadata_scrape_support.sql",
                "V015__music_metadata_scrape_support.sql",
                "V016__photos_music_perf_and_integrity_indexes.sql",
                "V017__reader_status_collections_and_query_indexes.sql",
                "V018__reader_goals_and_activity_indexes.sql",
                "V019__reader_opds_tokens_and_config.sql",
                "V020__video_index_and_scan_hardening.sql",
                "V021__reader_tts_openai_config.sql",
                "V022__reader_tts_multi_provider_config.sql",
                "V023__qweather_api_host_default.sql",
                "V024__reader_tts_independent_channels.sql",
                "V025__drop_redundant_indexes.sql"
        );
        Assertions.assertThat(scriptNames)
                .allMatch(name -> MIGRATION_NAME.matcher(name).matches());
    }

    @Test
    void baselineDoesNotContainRuntimeDataForeignKeysOrKnownSecrets() throws Exception {
        URL resource = Thread.currentThread()
                .getContextClassLoader()
                .getResource("db/migration/V001__init_schema.sql");
        Assertions.assertThat(resource).isNotNull();

        String sql = Files.readString(Path.of(resource.toURI()), StandardCharsets.UTF_8);

        Assertions.assertThat(sql)
                .doesNotContain("INSERT INTO")
                .doesNotContain("flyway_schema_history")
                .doesNotContain("FOREIGN KEY")
                .doesNotContain("REFERENCES")
                .doesNotContain("ON DELETE")
                .doesNotContain("ON UPDATE")
                .doesNotContain("BEGIN PRIVATE KEY")
                .doesNotContain("AIza");
    }
}
