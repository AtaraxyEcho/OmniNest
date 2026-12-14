package com.omninest.common.storage;

import java.io.Closeable;
import java.io.IOException;
import java.io.InputStream;
import java.net.URI;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

/**
 * 外部 S3 兼容存储（MinIO / Ceph / OSS / R2 / AWS S3）访问端口。
 *
 * <p>位于 {@code omninest-common}，严禁引入 Spring 或 AWS SDK 类型，由
 * {@code omninest-infrastructure} 基于 AWS SDK v2 实现。</p>
 *
 * @author OmniNest
 */
public interface ExternalS3Gateway {

    /**
     * 分页列举外部 S3 指定前缀下的对象与公共子目录前缀。
     *
     * @param config 外部 S3 连接参数
     * @param prefix 目录前缀（不含前导斜杠）
     * @param delimiter 分隔符（传入 {@code "/"} 时按目录层级列举，传入 {@code null} 时递归列举）
     * @param continuationToken 分页游标
     * @param maxKeys 单页最大条目数
     * @return 分页列举结果
     */
    ExternalS3ListPage listObjects(
            ExternalS3Config config,
            String prefix,
            String delimiter,
            String continuationToken,
            int maxKeys
    );

    /**
     * 查询单个外部 S3 对象元数据。
     *
     * @param config 外部 S3 连接参数
     * @param objectKey 对象键
     * @return 对象元数据
     */
    ExternalS3ObjectMeta headObject(ExternalS3Config config, String objectKey);

    /**
     * 为外部 S3 对象签发短期 GET 预签名直链。
     *
     * @param config 外部 S3 连接参数
     * @param objectKey 对象键
     * @param ttl 有效期
     * @param contentType 覆写响应 Content-Type（可选）
     * @param contentDisposition 覆写响应 Content-Disposition（可选）
     * @return 预签名地址
     */
    URI createPresignedGetUrl(
            ExternalS3Config config,
            String objectKey,
            Duration ttl,
            String contentType,
            String contentDisposition
    );

    /**
     * 按字节区间打开外部 S3 对象流。
     *
     * @param config 外部 S3 连接参数
     * @param objectKey 对象键
     * @param offset 起始字节偏移（从 0 开始）
     * @param length 读取长度（<= 0 时读至对象末尾）
     * @return 区间内容流与对象总大小
     */
    ExternalS3RangeStream openRange(ExternalS3Config config, String objectKey, long offset, long length);

    /**
     * 按外部账号驱逐并关闭缓存的 S3 客户端连接池。
     *
     * @param accountId 外部存储账号 ID
     */
    void invalidateAccount(UUID accountId);

    /**
     * 外部 S3 连接配置快照。
     *
     * @param accountId 外部账号 ID
     * @param credentialFingerprint 凭据版本指纹，用于凭据更新后自动切换客户端
     * @param endpoint 服务端点 URL
     * @param region 区域标识
     * @param bucket 目标桶名
     * @param accessKeyId 访问密钥 ID
     * @param secretAccessKey 访问密钥密文
     * @param pathStyleAccessEnabled 是否启用 Path-Style 访问
     */
    record ExternalS3Config(
            UUID accountId,
            String credentialFingerprint,
            String endpoint,
            String region,
            String bucket,
            String accessKeyId,
            String secretAccessKey,
            boolean pathStyleAccessEnabled
    ) {
    }

    /**
     * 外部 S3 对象元数据。
     *
     * @param key 对象键
     * @param sizeBytes 字节数
     * @param lastModified 修改时间
     * @param etag ETag（去除双引号）
     * @param contentType MIME 类型
     */
    record ExternalS3ObjectMeta(
            String key,
            long sizeBytes,
            Instant lastModified,
            String etag,
            String contentType
    ) {
    }

    /**
     * 外部 S3 分页列举结果。
     *
     * @param objects 对象列表
     * @param commonPrefixes 子目录前缀列表
     * @param nextContinuationToken 下一页游标
     * @param truncated 是否还有下一页
     */
    record ExternalS3ListPage(
            List<ExternalS3ObjectMeta> objects,
            List<String> commonPrefixes,
            String nextContinuationToken,
            boolean truncated
    ) {
    }

    /**
     * 外部 S3 区间内容流。
     *
     * @param inputStream 区间字节流
     * @param totalBytes 完整对象字节数
     * @param contentLength 本次区间字节数
     * @param etag 对象 ETag
     * @param contentType 对象 MIME 类型
     */
    record ExternalS3RangeStream(
            InputStream inputStream,
            long totalBytes,
            long contentLength,
            String etag,
            String contentType
    ) implements Closeable {
        @Override
        public void close() throws IOException {
            if (inputStream != null) {
                inputStream.close();
            }
        }
    }
}
