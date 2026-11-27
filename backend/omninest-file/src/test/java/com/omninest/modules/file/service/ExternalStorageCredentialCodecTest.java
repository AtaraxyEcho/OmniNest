package com.omninest.modules.file.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.omninest.common.error.BusinessException;
import com.omninest.common.json.JsonSupport;
import tools.jackson.core.type.TypeReference;
import java.util.Map;
import org.junit.jupiter.api.Test;

/**
 * 外部存储凭据安全编解码测试。
 *
 * @author OmniNest
 */
class ExternalStorageCredentialCodecTest {

    @Test
    void editableMetadataExcludesSecretsAndTokens() {
        String credentials = """
                {
                  "provider":"Minio",
                  "access_key_id":"access-id",
                  "secret_access_key":"secret-value",
                  "endpoint":"https://storage.example.com",
                  "region":"cn-east-1"
                }
                """;

        Map<String, String> metadata = ExternalStorageCredentialCodec.extractEditableMetadata("S3", credentials);

        assertThat(metadata).containsEntry("provider", "Minio")
                .containsEntry("access_key_id", "access-id")
                .containsEntry("endpoint", "https://storage.example.com")
                .containsEntry("region", "cn-east-1")
                .doesNotContainKeys("secret_access_key", "token", "client_secret");
    }

    @Test
    void updatePreservesOmittedSecretsAndAppliesMetadataChanges() {
        String existing = """
                {
                  "vendor":"nextcloud",
                  "url":"https://old.example.com/dav",
                  "user":"alice",
                  "pass":"stored-password"
                }
                """;
        String submitted = """
                {
                  "vendor":"nextcloud",
                  "url":"https://new.example.com/dav",
                  "user":"alice",
                  "pass":""
                }
                """;

        Map<String, Object> merged = JsonSupport.fromJson(
                ExternalStorageCredentialCodec.mergeForUpdate("WEBDAV", existing, submitted),
                new TypeReference<Map<String, Object>>() {}
        );

        assertThat(merged.get("url")).isEqualTo("https://new.example.com/dav");
        assertThat(merged.get("pass")).isEqualTo("stored-password");
    }

    @Test
    void updatePreservesBlankSensitiveFieldsRegardlessOfCase() {
        String existing = """
                {
                  "PASSWORD":"stored-password"
                }
                """;
        String submitted = """
                {
                  "PASSWORD":""
                }
                """;

        Map<String, Object> merged = JsonSupport.fromJson(
                ExternalStorageCredentialCodec.mergeForUpdate("WEBDAV", existing, submitted),
                new TypeReference<Map<String, Object>>() {}
        );

        assertThat(merged.get("PASSWORD")).isEqualTo("stored-password");
    }

    @Test
    void sanitizeDropsFieldsOutsideProviderWhitelist() {
        String credentials = """
                {
                  "vendor":"nextcloud",
                  "url":"https://dav.example.com",
                  "user":"alice",
                  "pass":"secret",
                  "type":"s3",
                  "config_is_local":"true"
                }
                """;

        Map<String, Object> sanitized = JsonSupport.fromJson(
                ExternalStorageCredentialCodec.sanitize("WEBDAV", credentials),
                new TypeReference<Map<String, Object>>() {}
        );

        assertThat(sanitized).containsOnlyKeys("vendor", "url", "user", "pass");
    }

    @Test
    void mergeForUpdateDropsFieldsOutsideProviderWhitelist() {
        String existing = """
                {
                  "vendor":"nextcloud",
                  "url":"https://old.example.com",
                  "user":"alice"
                }
                """;
        String submitted = """
                {
                  "url":"https://new.example.com",
                  "type":"s3",
                  "config_is_local":"true"
                }
                """;

        Map<String, Object> merged = JsonSupport.fromJson(
                ExternalStorageCredentialCodec.mergeForUpdate("WEBDAV", existing, submitted),
                new TypeReference<Map<String, Object>>() {}
        );

        assertThat(merged).containsOnlyKeys("vendor", "url", "user");
        assertThat(merged.get("url")).isEqualTo("https://new.example.com");
    }

    @Test
    void sanitizeKeepsS3FieldsAndDropsWebdavOnlyKeys() {
        String credentials = """
                {
                  "access_key_id":"key",
                  "secret_access_key":"secret",
                  "endpoint":"https://s3.example.com",
                  "region":"us-east-1",
                  "url":"https://should-drop.example.com"
                }
                """;

        Map<String, Object> sanitized = JsonSupport.fromJson(
                ExternalStorageCredentialCodec.sanitize("S3", credentials),
                new TypeReference<Map<String, Object>>() {}
        );

        assertThat(sanitized).containsOnlyKeys("access_key_id", "secret_access_key", "endpoint", "region");
    }

    @Test
    void sanitizeNormalizesKeysToLowercaseAndRejectsCaseCollisions() {
        String upper = """
                {
                  "URL":"https://dav.example.com",
                  "User":"alice"
                }
                """;
        Map<String, Object> sanitized = JsonSupport.fromJson(
                ExternalStorageCredentialCodec.sanitize("WEBDAV", upper),
                new TypeReference<Map<String, Object>>() {}
        );
        assertThat(sanitized).containsOnlyKeys("url", "user");

        String duplicate = """
                {
                  "url":"https://safe.example.com",
                  "URL":"http://169.254.169.254/"
                }
                """;
        assertThatThrownBy(() -> ExternalStorageCredentialCodec.sanitize("WEBDAV", duplicate))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("重复字段");
    }
}
