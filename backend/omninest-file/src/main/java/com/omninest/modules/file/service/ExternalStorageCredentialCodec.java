package com.omninest.modules.file.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.json.JsonSupport;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import tools.jackson.core.type.TypeReference;

/**
 * 外部存储凭据的安全展示与增量更新工具。
 *
 * @author OmniNest
 */
public final class ExternalStorageCredentialCodec {
    private static final Set<String> SENSITIVE_FIELDS = Set.of(
            "secret_access_key",
            "pass",
            "password",
            "token",
            "bearer_token",
            "access_token",
            "refresh_token",
            "client_secret"
    );

    /**
     * 各提供者允许入库的凭据键白名单（比较时大小写不敏感）。
     * 未列出的键在创建与更新时一并丢弃，阻断任意键透传 rclone config/create。
     */
    private static final Map<String, Set<String>> ALLOWED_FIELDS = Map.of(
            "S3", Set.of("provider", "access_key_id", "secret_access_key", "endpoint", "region", "bucket", "force_path_style"),
            "MINIO", Set.of("provider", "access_key_id", "secret_access_key", "endpoint", "region", "bucket", "force_path_style"),
            "WEBDAV", Set.of("vendor", "url", "user", "pass", "password", "token", "bearer_token"),
            "ONEDRIVE", oauthFields(),
            "GDRIVE", oauthFields(),
            "GOOGLE_DRIVE", oauthFields(),
            "ALIYUN_DRIVE", oauthFields(),
            "DROPBOX", oauthFields()
    );

    private static Set<String> oauthFields() {
        return Set.of("client_id", "client_secret", "access_token", "token_type", "refresh_token", "expiry");
    }

    private ExternalStorageCredentialCodec() {
    }

    /**
     * 提取允许返回客户端的连接元数据。
     *
     * @param provider 存储提供者
     * @param credentialsJson 完整凭据 JSON
     * @return 不包含密码、密钥和令牌的元数据
     */
    public static Map<String, String> extractEditableMetadata(
            String provider,
            String credentialsJson
    ) {
        Map<String, Object> credentials = parseSafely(credentialsJson);
        if (credentials == null) {
            return Map.of();
        }
        List<String> editableFields = switch (provider.trim().toUpperCase(Locale.ROOT)) {
            case "S3", "MINIO" -> List.of("provider", "access_key_id", "endpoint", "region", "bucket", "force_path_style");
            case "WEBDAV" -> List.of("vendor", "url", "user");
            case "ONEDRIVE", "GDRIVE", "GOOGLE_DRIVE", "ALIYUN_DRIVE", "DROPBOX" ->
                    List.of("client_id");
            default -> List.of();
        };
        Map<String, String> metadata = new LinkedHashMap<>();
        for (String field : editableFields) {
            Object value = credentials.get(field);
            if (value != null) {
                metadata.put(field, value.toString());
            }
        }
        return Map.copyOf(metadata);
    }

    /**
     * 将客户端提交的变更合并到已有凭据中。
     * 空的敏感字段表示保留原值，非敏感字段允许显式清空；白名单之外的键直接丢弃。
     *
     * @param provider 存储提供者
     * @param existingCredentialsJson 已保存的完整凭据
     * @param submittedCredentialsJson 客户端提交的凭据变更
     * @return 合并后的完整凭据 JSON
     */
    public static String mergeForUpdate(
            String provider,
            String existingCredentialsJson,
            String submittedCredentialsJson
    ) {
        Map<String, Object> existing = normalizeKeys(parseRequired(existingCredentialsJson));
        Map<String, Object> submitted = parseRequired(submittedCredentialsJson);
        Set<String> allowed = allowedFields(provider);
        Map<String, Object> original = new LinkedHashMap<>(existing);
        Map<String, Object> normalizedSubmitted = normalizeAllowedSubmitted(allowed, submitted);
        for (Map.Entry<String, Object> entry : normalizedSubmitted.entrySet()) {
            String field = entry.getKey();
            Object value = entry.getValue();
            if (SENSITIVE_FIELDS.contains(field)
                    && (value == null || value.toString().isBlank())) {
                continue;
            }
            existing.put(field, value);
        }
        if (original.equals(existing)) {
            return existingCredentialsJson;
        }
        return JsonSupport.toJson(existing);
    }

    /**
     * 过滤创建请求中的凭据 JSON，仅保留该提供者白名单内的键。
     *
     * @param provider 存储提供者
     * @param credentialsJson 客户端提交的凭据 JSON
     * @return 过滤后的凭据 JSON；无可识别键时返回空对象 JSON
     */
    public static String sanitize(String provider, String credentialsJson) {
        Map<String, Object> credentials = parseRequired(credentialsJson);
        Set<String> allowed = allowedFields(provider);
        Map<String, Object> filtered = normalizeAllowedSubmitted(allowed, credentials);
        return filtered.isEmpty() ? "{}" : JsonSupport.toJson(filtered);
    }

    /**
     * 键名统一转小写并拒绝大小写冲突的重复键：避免提交 URL/Endpoint 绕过下游大小写敏感的 SSRF 守卫。
     */
    private static Map<String, Object> normalizeAllowedSubmitted(
            Set<String> allowed,
            Map<String, Object> submitted
    ) {
        Map<String, Object> normalized = new LinkedHashMap<>();
        for (Map.Entry<String, Object> entry : submitted.entrySet()) {
            String rawKey = entry.getKey();
            if (rawKey == null) {
                continue;
            }
            String canonicalKey = rawKey.toLowerCase(Locale.ROOT);
            if (!allowed.contains(canonicalKey)) {
                continue;
            }
            if (normalized.containsKey(canonicalKey)) {
                throw new BusinessException(ErrorCode.PARAM_ERROR, "外部存储凭据包含大小写重复字段: " + canonicalKey);
            }
            normalized.put(canonicalKey, entry.getValue());
        }
        return normalized;
    }

    private static Map<String, Object> normalizeKeys(Map<String, Object> source) {
        Map<String, Object> normalized = new LinkedHashMap<>();
        for (Map.Entry<String, Object> entry : source.entrySet()) {
            if (entry.getKey() == null) {
                continue;
            }
            normalized.put(entry.getKey().toLowerCase(Locale.ROOT), entry.getValue());
        }
        return normalized;
    }

    private static Set<String> allowedFields(String provider) {
        String normalized = provider == null ? "" : provider.trim().toUpperCase(Locale.ROOT);
        return ALLOWED_FIELDS.getOrDefault(normalized, Set.of());
    }

    private static Map<String, Object> parseSafely(String credentialsJson) {
        if (credentialsJson == null || credentialsJson.isBlank()) {
            return null;
        }
        try {
            return JsonSupport.fromJson(credentialsJson, new TypeReference<Map<String, Object>>() {});
        } catch (RuntimeException exception) {
            return null;
        }
    }

    private static Map<String, Object> parseRequired(String credentialsJson) {
        Map<String, Object> credentials = parseSafely(credentialsJson);
        if (credentials == null) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "外部存储凭据格式无效");
        }
        return credentials;
    }
}
