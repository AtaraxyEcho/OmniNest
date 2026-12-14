package com.omninest.common.config;

import com.omninest.common.storage.ObjectStorageBuckets;
import lombok.Data;
import lombok.ToString;
import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * MinIO 对象存储配置属性。
 *
 * @author OmniNest
 */
@Data
@ConfigurationProperties(prefix = "omninest.minio")
public class MinioProperties implements ObjectStorageBuckets {
    private String endpoint;

    /**
     * 客户端访问预签名地址时使用的公开端点。
     */
    private String publicEndpoint;

    /**
     * Docker 内部网络访问 MinIO 的端点（如 http://omninest-minio:9000）。
     * 为空时回退到 endpoint。
     */
    private String dockerEndpoint;

    @ToString.Exclude
    private String accessKey;

    @ToString.Exclude
    private String secretKey;

    private int apiCallTimeoutSeconds = 1800;

    /**
     * 单次 HTTP 请求尝试超时（秒）。
     * 大文件删除/读取需要较长的单次尝试超时。
     */
    private int apiCallAttemptTimeoutSeconds = 900;

    /**
     * S3 区域标识，默认兼容本地 MinIO，可按阿里云 OSS / AWS S3 / R2 覆盖。
     */
    private String region = "us-east-1";

    /**
     * 是否启用 Path-Style 访问，MinIO/Ceph 默认开启，公有云 Virtual-Host 模式可关闭。
     */
    private boolean pathStyleAccessEnabled = true;

    /**
     * 启动时是否自动创建缺失存储桶；无建桶权限的公有云子账号可关闭。
     */
    private boolean autoCreateBuckets = true;

    /**
     * 启动时是否下发私有桶策略；不接受空 Statement 策略的公有云 S3 可关闭。
     */
    private boolean enforcePrivateBucketPolicy = true;

    private Buckets buckets = new Buckets();

    /**
     * 获取用户文件存储桶名称。
     *
     * @return 用户文件存储桶名称
     */
    @Override
    public String userFiles() {
        return buckets.getUserFiles();
    }

    /**
     * 获取衍生资源存储桶名称。
     *
     * @return 衍生资源存储桶名称
     */
    @Override
    public String derivedAssets() {
        return buckets.getDerivedAssets();
    }

    /**
     * 获取文件安全扫描隔离桶名称。
     *
     * @return 隔离桶名称
     */
    @Override
    public String quarantine() {
        return buckets.getQuarantine();
    }

    /**
     * MinIO 存储桶名称配置。
     *
     * @author OmniNest
     */
    @Data
    public static class Buckets {
        private String userFiles = "user-files";

        private String derivedAssets = "derived-assets";

        private String quarantine = "file-quarantine";

    }
}
