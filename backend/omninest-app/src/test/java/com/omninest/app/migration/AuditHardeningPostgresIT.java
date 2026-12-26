package com.omninest.app.migration;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.mock;

import com.omninest.OmniNestApplication;
import com.omninest.modules.sync.repository.SyncEventRepository;
import com.omninest.modules.user.repository.AuthTotpCredentialRepository;
import io.minio.MinioClient;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.time.Instant;
import java.util.UUID;
import javax.sql.DataSource;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.amqp.core.AmqpAdmin;
import org.springframework.amqp.rabbit.config.SimpleRabbitListenerContainerFactory;
import org.springframework.beans.BeansException;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.config.BeanPostProcessor;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.annotation.DirtiesContext;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import software.amazon.awssdk.services.s3.S3Client;

/**
 * 全量审查数据库加固项（V010/V011 唯一约束、MVCC 安全游标、TOTP 防降级）的真实 PostgreSQL 18 集成测试。
 *
 * @author OmniNest
 */
@SpringBootTest(
        classes = OmniNestApplication.class,
        webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT,
        properties = {
                "spring.rabbitmq.dynamic=false",
                "spring.rabbitmq.listener.simple.auto-startup=false",
                "spring.main.allow-bean-definition-overriding=true",
                "omninest.messaging.rabbit.backlog-monitoring-enabled=false",
                "omninest.redis.capacity.monitoring-enabled=false",
                "omninest.runtime.role=api",
                "omninest.runtime.embedded-worker-enabled=false",
                "omninest.setup.persistent-state-enabled=false",
                "file.local-media.enabled=false",
                "omninest.clamav.enabled=false"
        }
)
@ActiveProfiles("dev")
@DirtiesContext(classMode = DirtiesContext.ClassMode.AFTER_CLASS)
@Testcontainers(disabledWithoutDocker = true)
@Import(AuditHardeningPostgresIT.ExternalDependencyOverrides.class)
class AuditHardeningPostgresIT {

    private static final String IMAGE = "postgres:18-alpine";

    @Container
    private static final PostgreSQLContainer<?> POSTGRES = new PostgreSQLContainer<>(IMAGE)
            .withDatabaseName("omninest_audit_hardening_it")
            .withUsername("omninest")
            .withPassword("omninest");

    @Autowired
    private JdbcTemplate jdbcTemplate;

    @Autowired
    private DataSource dataSource;

    @Autowired
    private SyncEventRepository syncEventRepository;

    @Autowired
    private AuthTotpCredentialRepository totpCredentialRepository;

    @DynamicPropertySource
    static void registerDatabaseProperties(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", POSTGRES::getJdbcUrl);
        registry.add("spring.datasource.username", POSTGRES::getUsername);
        registry.add("spring.datasource.password", POSTGRES::getPassword);
    }

    @Test
    @DisplayName("V010/V011 唯一部分索引阻断重复全局权限、重复字幕流、重复远端元数据缓存并移除死表")
    void migrationConstraintsAndDeadTableCleanupEnforcedInPostgres() {
        UUID fileNodeId = UUID.randomUUID();
        UUID ownerId = UUID.randomUUID();
        UUID grantee1 = UUID.randomUUID();
        UUID grantee2 = UUID.randomUUID();

        // 1. file_node_permissions: 全局权限行 (grantee_user_id IS NULL) 唯一
        jdbcTemplate.update("""
                INSERT INTO omni.file_node_permissions
                    (id, file_node_id, grantee_user_id, allow_view, allow_download, allow_share, allow_edit,
                     created_at, updated_at, version)
                VALUES (?, ?, NULL, true, true, false, false, NOW(), NOW(), 0)
                """, UUID.randomUUID(), fileNodeId);
        assertThatThrownBy(() -> jdbcTemplate.update("""
                INSERT INTO omni.file_node_permissions
                    (id, file_node_id, grantee_user_id, allow_view, allow_download, allow_share, allow_edit,
                     created_at, updated_at, version)
                VALUES (?, ?, NULL, true, false, false, false, NOW(), NOW(), 0)
                """, UUID.randomUUID(), fileNodeId))
                .isInstanceOf(DataIntegrityViolationException.class);
        // 明确指定不同 grantee_user_id 仍允许共存
        jdbcTemplate.update("""
                INSERT INTO omni.file_node_permissions
                    (id, file_node_id, grantee_user_id, allow_view, allow_download, allow_share, allow_edit,
                     created_at, updated_at, version)
                VALUES (?, ?, ?, true, true, false, false, NOW(), NOW(), 0)
                """, UUID.randomUUID(), fileNodeId, grantee1);
        jdbcTemplate.update("""
                INSERT INTO omni.file_node_permissions
                    (id, file_node_id, grantee_user_id, allow_view, allow_download, allow_share, allow_edit,
                     created_at, updated_at, version)
                VALUES (?, ?, ?, true, true, false, false, NOW(), NOW(), 0)
                """, UUID.randomUUID(), fileNodeId, grantee2);

        // 2. media_subtitle_tracks: 内嵌流索引唯一，外挂字幕 (stream_index IS NULL) 允许多条
        UUID videoItemId = UUID.randomUUID();
        jdbcTemplate.update("""
                INSERT INTO omni.media_subtitle_tracks
                    (id, owner_user_id, video_item_id, language, label, track_kind, stream_index, sort_order, created_at)
                VALUES (?, ?, ?, 'zh', '中文字幕', 'SUBTITLE', 2, 0, NOW())
                """, UUID.randomUUID(), ownerId, videoItemId);
        assertThatThrownBy(() -> jdbcTemplate.update("""
                INSERT INTO omni.media_subtitle_tracks
                    (id, owner_user_id, video_item_id, language, label, track_kind, stream_index, sort_order, created_at)
                VALUES (?, ?, ?, 'en', '重复流索引', 'SUBTITLE', 2, 1, NOW())
                """, UUID.randomUUID(), ownerId, videoItemId))
                .isInstanceOf(DataIntegrityViolationException.class);
        jdbcTemplate.update("""
                INSERT INTO omni.media_subtitle_tracks
                    (id, owner_user_id, video_item_id, language, label, track_kind, stream_index, sort_order, created_at)
                VALUES (?, ?, ?, 'zh', '外挂字幕1', 'SUBTITLE', NULL, 2, NOW())
                """, UUID.randomUUID(), ownerId, videoItemId);
        jdbcTemplate.update("""
                INSERT INTO omni.media_subtitle_tracks
                    (id, owner_user_id, video_item_id, language, label, track_kind, stream_index, sort_order, created_at)
                VALUES (?, ?, ?, 'en', '外挂字幕2', 'SUBTITLE', NULL, 3, NOW())
                """, UUID.randomUUID(), ownerId, videoItemId);

        // 3. storage_remote_metadata_cache: (external_account_id, remote_path) 唯一
        UUID accountId = UUID.randomUUID();
        jdbcTemplate.update("""
                INSERT INTO omni.storage_remote_metadata_cache
                    (id, external_account_id, remote_path, metadata_json, cached_at, expires_at)
                VALUES (?, ?, '/movies/demo.mkv', '{}'::jsonb, NOW(), NOW() + interval '1 hour')
                """, UUID.randomUUID(), accountId);
        assertThatThrownBy(() -> jdbcTemplate.update("""
                INSERT INTO omni.storage_remote_metadata_cache
                    (id, external_account_id, remote_path, metadata_json, cached_at, expires_at)
                VALUES (?, ?, '/movies/demo.mkv', '{}'::jsonb, NOW(), NOW() + interval '1 hour')
                """, UUID.randomUUID(), accountId))
                .isInstanceOf(DataIntegrityViolationException.class);

        // 4. V011 已清理无引用死表 omni.file_move_records
        String regclass = jdbcTemplate.queryForObject(
                "SELECT to_regclass('omni.file_move_records')::text", String.class);
        assertThat(regclass).isNull();
    }

    @Test
    @DisplayName("SyncEventRepository MVCC 安全游标在 PostgreSQL 18 下不会跳过并发未提交低序号事件")
    void mvccSafeLatestSequenceDoesNotSkipUncommittedLowerSequence() throws Exception {
        UUID userId = UUID.randomUUID();
        long baselineSeq = insertSyncEventAndCommit(userId, "BASELINE");

        assertThat(syncEventRepository.findMvccSafeLatestSequenceNo())
                .isPresent()
                .get()
                .satisfies(seq -> assertThat(seq).isGreaterThanOrEqualTo(baselineSeq));

        // 事务 A 申请低序号 seqA 但暂不提交；事务 B 随后申请高序号 seqB 并立即提交。
        try (Connection txA = dataSource.getConnection()) {
            txA.setAutoCommit(false);
            long seqA = insertSyncEventInConnection(txA, userId, "TX_A_UNCOMMITTED");
            long seqB = insertSyncEventAndCommit(userId, "TX_B_COMMITTED");
            assertThat(seqB).isGreaterThan(seqA);

            // 普通 MAX(sequence_no) 已经看到 seqB，但 MVCC 安全高水位必须停在 seqA 之前，防止跳过 seqA。
            assertThat(syncEventRepository.findLatestSequenceNo()).isGreaterThanOrEqualTo(seqB);
            Long safeWhileTxAOpen = syncEventRepository.findMvccSafeLatestSequenceNo().orElseThrow();
            assertThat(safeWhileTxAOpen).isLessThan(seqA);

            // 事务 A 提交后，MVCC 安全高水位推进覆盖 seqB。
            txA.commit();
            Long safeAfterTxACommit = syncEventRepository.findMvccSafeLatestSequenceNo().orElseThrow();
            assertThat(safeAfterTxACommit).isGreaterThanOrEqualTo(seqB);
        }
    }

    @Test
    @DisplayName("TOTP stageSecret 在真实 PostgreSQL 下不覆盖已启用的 2FA 凭据")
    void stageSecretDoesNotOverwriteEnabledTotpCredential() {
        UUID userId = UUID.randomUUID();
        Instant now = Instant.now();
        assertThat(totpCredentialRepository.stageSecret(userId, "cipher-v1", now)).isEqualTo(1);
        jdbcTemplate.update(
                "UPDATE omni.auth_totp_credentials SET enabled = true WHERE user_id = ?",
                userId
        );

        int updated = totpCredentialRepository.stageSecret(userId, "cipher-v2-overwrite", now.plusSeconds(5));

        assertThat(updated).isZero();
        String secret = jdbcTemplate.queryForObject(
                "SELECT secret FROM omni.auth_totp_credentials WHERE user_id = ?",
                String.class,
                userId
        );
        Boolean enabled = jdbcTemplate.queryForObject(
                "SELECT enabled FROM omni.auth_totp_credentials WHERE user_id = ?",
                Boolean.class,
                userId
        );
        assertThat(secret).isEqualTo("cipher-v1");
        assertThat(enabled).isTrue();
    }

    private long insertSyncEventAndCommit(UUID userId, String resourceId) throws Exception {
        try (Connection connection = dataSource.getConnection()) {
            connection.setAutoCommit(true);
            return insertSyncEventInConnection(connection, userId, resourceId);
        }
    }

    private long insertSyncEventInConnection(Connection connection, UUID userId, String resourceId) throws Exception {
        String sql = """
                INSERT INTO omni.sync_events
                    (id, recipient_user_id, scope, resource_type, resource_id, action, payload,
                     publish_status, publish_attempts, available_at, created_at)
                VALUES (?, ?, 'FILES', 'FILE_NODE', ?, 'UPDATED', '{}'::jsonb, 'PENDING', 0, NOW(), NOW())
                RETURNING sequence_no
                """;
        try (PreparedStatement ps = connection.prepareStatement(sql)) {
            ps.setObject(1, UUID.randomUUID());
            ps.setObject(2, userId);
            ps.setString(3, resourceId);
            try (ResultSet rs = ps.executeQuery()) {
                rs.next();
                return rs.getLong(1);
            }
        }
    }

    @TestConfiguration(proxyBeanMethods = false)
    static class ExternalDependencyOverrides {

        @Bean
        @Primary
        MinioClient itMinioClient() {
            return mock(MinioClient.class);
        }

        @Bean
        @Primary
        S3Client itS3Client() {
            return mock(S3Client.class);
        }

        @Bean
        @Primary
        AmqpAdmin itAmqpAdmin() {
            return mock(AmqpAdmin.class);
        }

        @Bean
        static BeanPostProcessor disableRabbitListenerStartup() {
            return new BeanPostProcessor() {
                @Override
                public Object postProcessBeforeInitialization(Object bean, String beanName) throws BeansException {
                    if (bean instanceof SimpleRabbitListenerContainerFactory factory) {
                        factory.setAutoStartup(false);
                    }
                    return bean;
                }
            };
        }
    }
}
