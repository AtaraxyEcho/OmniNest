package com.omninest.modules.file.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.json.JsonSupport;
import com.omninest.common.storage.ExternalS3Gateway;
import com.omninest.modules.file.domain.ExternalStorageStatus;
import com.omninest.modules.file.domain.StorageExternalAccount;
import com.omninest.modules.file.repository.StorageExternalAccountRepository;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.HexFormat;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;
import tools.jackson.core.type.TypeReference;

/**
 * 外部 S3 账户凭据解密、安全校验与桶/键路由解析器。
 *
 * <p>兼容两种外部 S3 账户配置：若凭据中显式填写了 {@code bucket}，则所有相对路径直接映射为该桶内对象键；
 * 若未填写 {@code bucket}（与现有 rclone S3 账户一致），则将相对路径首段解析为桶名、剩余段解析为对象键。</p>
 *
 * @author OmniNest
 */
@Component
@RequiredArgsConstructor
public class ExternalS3ConfigResolver {

    private final StorageExternalAccountRepository externalAccountRepository;
    private final ExternalStorageCredentialService credentialService;
    private final ExternalStorageEndpointGuard endpointGuard;

    /**
     * 加载并校验外部 S3 账户是否可用且属于 S3/MINIO 类型。
     *
     * @param accountId 外部存储账户 ID
     * @return 已启用的外部存储账户
     */
    public StorageExternalAccount requireActiveS3Account(UUID accountId) {
        if (accountId == null) {
            throw new BusinessException(ErrorCode.CONFIG_VALUE_INVALID, "远程 S3 存储位置未关联外部存储账户");
        }
        StorageExternalAccount account = externalAccountRepository.findById(accountId)
                .orElseThrow(() -> new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "关联的外部存储账户不存在"));
        if (!ExternalStorageStatus.ACTIVE.getValue().equals(account.getStatus())) {
            throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "关联的外部存储账户已停用");
        }
        String provider = account.getProvider() == null ? "" : account.getProvider().trim().toUpperCase(Locale.ROOT);
        if (!"S3".equals(provider) && !"MINIO".equals(provider)) {
            throw new BusinessException(ErrorCode.CONFIG_VALUE_INVALID, "所选外部存储账户不是 S3/MinIO 兼容类型");
        }
        return account;
    }

    /**
     * 将账户与目标远程相对路径解析为完整的 S3 客户端配置与对象键。
     *
     * @param account 外部存储账户
     * @param fullRelativePath 位置根与文件相对路径拼接后的 POSIX 路径
     * @return 解析后的配置与对象键
     */
    public ResolvedS3Target resolveObjectTarget(StorageExternalAccount account, String fullRelativePath) {
        String normalizedPath = RemoteStoragePathNormalizer.normalizeRelativePath(fullRelativePath);
        ParsedCredentials creds = decryptAndValidate(account);
        if (creds.configuredBucket() != null && !creds.configuredBucket().isBlank()) {
            return new ResolvedS3Target(
                    toConfig(account.getId(), creds, creds.configuredBucket()),
                    normalizedPath
            );
        }
        int slash = normalizedPath.indexOf('/');
        if (slash <= 0 || slash == normalizedPath.length() - 1) {
            throw new BusinessException(ErrorCode.FILE_PATH_INVALID, "外部 S3 路径必须包含桶名与对象键");
        }
        String bucket = normalizedPath.substring(0, slash);
        String objectKey = normalizedPath.substring(slash + 1);
        return new ResolvedS3Target(toConfig(account.getId(), creds, bucket), objectKey);
    }

    /**
     * 将账户与目标目录前缀解析为 S3 列举配置与对象前缀。
     *
     * @param account 外部存储账户
     * @param fullRelativeDir 拼接后的 POSIX 目录路径（根目录可为空字符串）
     * @return 解析后的配置与目录前缀；若未配置默认桶且处于根路径，则 {@code bucketRequired} 为 true
     */
    public ResolvedS3Prefix resolvePrefixTarget(StorageExternalAccount account, String fullRelativeDir) {
        String normalizedDir = RemoteStoragePathNormalizer.normalizeOptionalSubPath(fullRelativeDir);
        ParsedCredentials creds = decryptAndValidate(account);
        if (creds.configuredBucket() != null && !creds.configuredBucket().isBlank()) {
            String prefix = normalizedDir.isEmpty() ? "" : normalizedDir + "/";
            return new ResolvedS3Prefix(
                    toConfig(account.getId(), creds, creds.configuredBucket()),
                    prefix,
                    false
            );
        }
        if (normalizedDir.isEmpty()) {
            return new ResolvedS3Prefix(null, "", true);
        }
        int slash = normalizedDir.indexOf('/');
        String bucket = slash < 0 ? normalizedDir : normalizedDir.substring(0, slash);
        String rest = slash < 0 ? "" : normalizedDir.substring(slash + 1);
        String prefix = rest.isEmpty() ? "" : rest + "/";
        return new ResolvedS3Prefix(toConfig(account.getId(), creds, bucket), prefix, false);
    }

    private ParsedCredentials decryptAndValidate(StorageExternalAccount account) {
        String plaintext = credentialService.decryptToJson(account.getEncryptedCredentials());
        Map<String, Object> map;
        try {
            map = JsonSupport.fromJson(plaintext, new TypeReference<Map<String, Object>>() {});
        } catch (RuntimeException exception) {
            throw new BusinessException(ErrorCode.CONFIG_VALUE_INVALID, "外部 S3 凭据解析失败");
        }
        endpointGuard.validate(account.getProvider(), map);

        String endpoint = trimOrNull(map.get("endpoint"));
        String accessKeyId = trimOrNull(map.get("access_key_id"));
        String secretAccessKey = trimOrNull(map.get("secret_access_key"));
        String region = trimOrNull(map.get("region"));
        String bucket = trimOrNull(map.get("bucket"));
        if (endpoint == null || accessKeyId == null || secretAccessKey == null) {
            throw new BusinessException(ErrorCode.CONFIG_VALUE_INVALID, "外部 S3 凭据缺少 endpoint 或访问密钥");
        }
        boolean pathStyle = resolvePathStyle(account.getProvider(), endpoint, map);
        String fingerprint = sha256(String.join("|",
                endpoint,
                region == null ? "us-east-1" : region,
                accessKeyId,
                secretAccessKey,
                Boolean.toString(pathStyle)));
        return new ParsedCredentials(
                endpoint,
                region == null ? "us-east-1" : region,
                accessKeyId,
                secretAccessKey,
                bucket,
                pathStyle,
                fingerprint
        );
    }

    private ExternalS3Gateway.ExternalS3Config toConfig(
            UUID accountId,
            ParsedCredentials creds,
            String bucket
    ) {
        String safeBucket = validateBucketAndVirtualHost(creds, bucket);
        return new ExternalS3Gateway.ExternalS3Config(
                accountId,
                creds.fingerprint(),
                creds.endpoint(),
                creds.region(),
                safeBucket,
                creds.accessKeyId(),
                creds.secretAccessKey(),
                creds.pathStyleAccessEnabled()
        );
    }

    private String validateBucketAndVirtualHost(ParsedCredentials creds, String bucket) {
        if (bucket == null || bucket.isBlank()) {
            throw new BusinessException(ErrorCode.FILE_PATH_INVALID, "外部 S3 桶名不能为空");
        }
        String trimmed = bucket.trim();
        if (!trimmed.matches("^[A-Za-z0-9][A-Za-z0-9._-]{0,62}$") || trimmed.contains("..")) {
            throw new BusinessException(ErrorCode.FILE_PATH_INVALID, "外部 S3 桶名格式不合法");
        }
        // Virtual-Hosted 模式下 AWS SDK 会请求 <bucket>.<endpoint-host>，
        // 必须对该实际目标主机再次做 SSRF 校验，防止利用子域名解析指向内网/云元数据地址。
        if (!creds.pathStyleAccessEnabled()) {
            URI baseUri;
            try {
                baseUri = URI.create(creds.endpoint());
            } catch (IllegalArgumentException exception) {
                throw new BusinessException(ErrorCode.CONFIG_VALUE_INVALID, "外部 S3 端点格式无效");
            }
            String host = baseUri.getHost();
            if (host == null || host.isBlank()) {
                throw new BusinessException(ErrorCode.CONFIG_VALUE_INVALID, "外部 S3 端点缺少主机名");
            }
            // 公有云控制台常默认复制带 <bucket>. 前缀的域名，若在 Virtual-Hosted 模式下再拼一次桶名会导致
            // <bucket>.<bucket>.<endpoint> 解析失败或签名错，直接给出明确配置指引而不静默截断。
            if (host.toLowerCase(Locale.ROOT).startsWith(trimmed.toLowerCase(Locale.ROOT) + ".")) {
                throw new BusinessException(
                        ErrorCode.CONFIG_VALUE_INVALID,
                        "Virtual-Hosted 模式下外部 S3 endpoint 请填写不含桶名的地域端点，避免重复拼接桶名"
                );
            }
            String virtualHostUrl = baseUri.getScheme() + "://" + trimmed + "." + host
                    + (baseUri.getPort() != -1 ? ":" + baseUri.getPort() : "");
            endpointGuard.validateEndpointUri(virtualHostUrl);
        }
        return trimmed;
    }

    private boolean resolvePathStyle(String provider, String endpoint, Map<String, Object> map) {
        String explicit = trimOrNull(map.get("force_path_style"));
        if (explicit == null) {
            explicit = trimOrNull(map.get("path_style"));
        }
        if (explicit != null) {
            return Boolean.parseBoolean(explicit);
        }
        if ("MINIO".equalsIgnoreCase(provider)) {
            return true;
        }
        try {
            URI uri = URI.create(endpoint);
            String host = uri.getHost() == null ? "" : uri.getHost().toLowerCase(Locale.ROOT);
            // 自建 MinIO/IP/非标准端口默认走 Path-Style，公有云标准域名默认 Virtual-Hosted。
            if (uri.getPort() != -1 || host.matches("^\\d+\\.\\d+\\.\\d+\\.\\d+$") || host.equals("localhost")) {
                return true;
            }
            if (host.contains("aliyuncs.com") || host.contains("myqcloud.com") || host.contains("amazonaws.com")) {
                return false;
            }
        } catch (IllegalArgumentException ignored) {
            return true;
        }
        return true;
    }

    private static String trimOrNull(Object value) {
        if (value == null) {
            return null;
        }
        String text = value.toString().trim();
        return text.isEmpty() ? null : text;
    }

    private static String sha256(String input) {
        try {
            MessageDigest digest = MessageDigest.getInstance("SHA-256");
            byte[] hash = digest.digest(input.getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(hash).substring(0, 24);
        } catch (NoSuchAlgorithmException exception) {
            throw new IllegalStateException("SHA-256 不可用", exception);
        }
    }

    private record ParsedCredentials(
            String endpoint,
            String region,
            String accessKeyId,
            String secretAccessKey,
            String configuredBucket,
            boolean pathStyleAccessEnabled,
            String fingerprint
    ) {
    }

    /**
     * 解析后的外部 S3 单对象目标。
     *
     * @param config S3 客户端配置
     * @param objectKey 桶内对象键
     */
    public record ResolvedS3Target(ExternalS3Gateway.ExternalS3Config config, String objectKey) {
    }

    /**
     * 解析后的外部 S3 目录前缀目标。
     *
     * @param config S3 客户端配置（未定桶时可为空）
     * @param prefix 桶内目录前缀（根为空字符串，子目录带尾斜杠）
     * @param bucketSelectionRequired 未配置默认桶且浏览根目录时为 true
     */
    public record ResolvedS3Prefix(
            ExternalS3Gateway.ExternalS3Config config,
            String prefix,
            boolean bucketSelectionRequired
    ) {
    }
}
