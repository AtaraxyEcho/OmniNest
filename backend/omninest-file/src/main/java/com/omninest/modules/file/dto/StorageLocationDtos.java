package com.omninest.modules.file.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.util.UUID;

/**
 * 存储位置接口数据结构（覆盖本地只读挂载、外部 S3 与外部 Rclone 网盘位置）。
 *
 * @author OmniNest
 */
public final class StorageLocationDtos {

    public static final int DEFAULT_PRESIGN_TTL_SECONDS = 7200;

    private StorageLocationDtos() {
    }

    /**
     * 创建存储位置请求。
     *
     * @param name 显示名称
     * @param mountKey 部署挂载键（本地位置必填；远程位置留空时自动生成 {@code ext:<accountId>}）
     * @param relativeRoot 挂载点或远端内相对根目录
     * @param scopeType 作用域类型（SYSTEM / USER）
     * @param scopeId 作用域 ID
     * @param enabled 是否启用
     * @param providerType 提供者类型（留空默认 {@code LOCAL_FILESYSTEM}，可选 {@code S3_EXTERNAL} / {@code RCLONE_EXTERNAL}）
     * @param externalAccountId 远程提供者绑定的外部存储账户 ID
     * @param directAccessible 是否允许客户端直连预签名 URL（仅 {@code S3_EXTERNAL} 生效）
     * @param presignTtlSeconds 预签名有效期（秒，300~21600，默认 7200）
     */
    @Schema(description = "创建只读存储位置请求")
    public record CreateStorageLocationRequest(
            @NotBlank @Size(max = 160) String name,
            @Size(max = 80) String mountKey,
            @Size(max = 2048) String relativeRoot,
            @NotBlank @Size(max = 24) String scopeType,
            UUID scopeId,
            boolean enabled,
            @Size(max = 32) String providerType,
            UUID externalAccountId,
            Boolean directAccessible,
            @Min(300) @Max(21600) Integer presignTtlSeconds
    ) {
        /** 兼容仅本地存储位置的 6 参构造器。 */
        public CreateStorageLocationRequest(
                String name,
                String mountKey,
                String relativeRoot,
                String scopeType,
                UUID scopeId,
                boolean enabled
        ) {
            this(name, mountKey, relativeRoot, scopeType, scopeId, enabled,
                    null, null, null, null);
        }
    }

    /**
     * 更新存储位置请求。
     *
     * @param name 显示名称
     * @param enabled 是否启用
     * @param directAccessible 可选更新 S3 直连开关
     * @param presignTtlSeconds 可选更新 S3 预签名有效期（秒，300~21600）
     */
    @Schema(description = "更新只读存储位置请求")
    public record UpdateStorageLocationRequest(
            @NotBlank @Size(max = 160) String name,
            boolean enabled,
            Boolean directAccessible,
            @Min(300) @Max(21600) Integer presignTtlSeconds
    ) {
        /** 兼容仅更新名称与启用状态的 2 参构造器。 */
        public UpdateStorageLocationRequest(String name, boolean enabled) {
            this(name, enabled, null, null);
        }
    }

    /**
     * 存储位置响应。
     */
    @Schema(description = "只读存储位置")
    public record StorageLocationDto(
            UUID id,
            String name,
            String providerType,
            String managementMode,
            String mountKey,
            String relativeRoot,
            String scopeType,
            UUID scopeId,
            boolean enabled,
            String healthStatus,
            String nodeId,
            Instant createdAt,
            Instant updatedAt,
            UUID externalAccountId,
            boolean directAccessible,
            int presignTtlSeconds
    ) {
        public StorageLocationDto(
                UUID id,
                String name,
                String providerType,
                String managementMode,
                String mountKey,
                String relativeRoot,
                String scopeType,
                UUID scopeId,
                boolean enabled,
                String healthStatus,
                String nodeId,
                Instant createdAt,
                Instant updatedAt
        ) {
            this(id, name, providerType, managementMode, mountKey, relativeRoot, scopeType, scopeId,
                    enabled, healthStatus, nodeId, createdAt, updatedAt,
                    null, false, DEFAULT_PRESIGN_TTL_SECONDS);
        }
    }

    /**
     * 跨模块使用的存储位置描述符。
     */
    public record StorageLocationDescriptor(
            UUID id,
            String name,
            String providerType,
            String mountKey,
            String relativeRoot,
            String scopeType,
            UUID scopeId,
            boolean enabled,
            String healthStatus,
            String rootName,
            UUID externalAccountId,
            boolean directAccessible,
            int presignTtlSeconds
    ) {
        public StorageLocationDescriptor(
                UUID id,
                String name,
                String providerType,
                String mountKey,
                String relativeRoot,
                String scopeType,
                UUID scopeId,
                boolean enabled,
                String healthStatus,
                String rootName
        ) {
            this(id, name, providerType, mountKey, relativeRoot, scopeType, scopeId,
                    enabled, healthStatus, rootName,
                    null, false, DEFAULT_PRESIGN_TTL_SECONDS);
        }
    }

    /**
     * 存储位置即时探测结果。
     *
     * @param locationId 存储位置 ID
     * @param providerType 提供者类型
     * @param healthStatus 探测后的健康态（AVAILABLE / UNAVAILABLE / DISABLED）
     * @param reachable 目标是否可达可读
     * @param latencyMs 探测耗时（毫秒）
     * @param message 面向管理员的脱敏诊断说明（不含宿主机绝对路径与凭据）
     * @param probedAt 探测完成时间
     */
    @Schema(description = "存储位置即时探测结果")
    public record StorageLocationProbeResultDto(
            UUID locationId,
            String providerType,
            String healthStatus,
            boolean reachable,
            long latencyMs,
            String message,
            Instant probedAt
    ) {
    }

    /**
     * 安全目录树节点。
     *
     * @param nodeId 服务端稳定节点标识
     * @param name 目录名称
     * @param relativePath 存储位置内安全相对路径
     * @param hasChildren 是否存在可展开子目录
     */
    public record StorageDirectoryDto(
            String nodeId,
            String name,
            String relativePath,
            boolean hasChildren
    ) {
    }

    /** 不暴露物理路径的部署可信挂载描述。 */
    public record TrustedMountDto(
            String mountKey,
            String displayName,
            boolean available
    ) {
    }
}
