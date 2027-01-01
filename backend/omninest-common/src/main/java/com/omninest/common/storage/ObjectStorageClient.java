package com.omninest.common.storage;

import java.io.InputStream;
import java.net.URI;
import java.nio.file.Path;
import java.time.Duration;
import java.util.List;
import java.util.Optional;

/**
 * 对象存储访问端口。
 *
 * @author OmniNest
 */
public interface ObjectStorageClient {

    /**
     * 创建对象上传地址。
     *
     * @param key 对象存储键
     * @param ttl 地址有效期
     * @return 上传地址
     */
    URI createUploadUrl(ObjectStorageKey key, Duration ttl);

    /**
     * 创建对象下载地址。
     *
     * @param key 对象存储键
     * @param ttl 地址有效期
     * @return 下载地址
     */
    URI createDownloadUrl(ObjectStorageKey key, Duration ttl);

    /**
     * 创建供容器/进程网络视角读取的下载地址（如转码容器访问对象存储）。
     * 默认与普通下载地址一致；对象存储实现覆写为容器网络可达端点的签名。
     *
     * @param key 对象存储键
     * @param ttl 地址有效期
     * @return 下载地址
     */
    default URI createContainerDownloadUrl(ObjectStorageKey key, Duration ttl) {
        return createDownloadUrl(key, ttl);
    }

    /**
     * 创建对象下载地址，可覆盖响应 Content-Type 与 Content-Disposition。
     * 用于把浏览器会执行的类型（HTML/SVG 等）强制为附件下载。
     *
     * @param key 对象存储键
     * @param ttl 地址有效期
     * @param responseContentType 覆盖的 Content-Type；null 表示不覆盖
     * @param responseContentDisposition 覆盖的 Content-Disposition；null 表示不覆盖
     * @return 下载地址
     */
    default URI createDownloadUrl(
            ObjectStorageKey key,
            Duration ttl,
            String responseContentType,
            String responseContentDisposition
    ) {
        return createDownloadUrl(key, ttl);
    }

    /**
     * 初始化分片上传。
     *
     * @param key 对象存储键
     * @param contentType 内容类型
     * @return 上传标识
     */
    String initiateMultipartUpload(ObjectStorageKey key, String contentType);

    /**
     * 创建分片上传地址。
     *
     * @param key 对象存储键
     * @param uploadId 上传标识
     * @param partNumber 分片编号
     * @param ttl 地址有效期
     * @return 分片上传地址
     */
    URI createMultipartUploadPartUrl(ObjectStorageKey key, String uploadId, int partNumber, Duration ttl);

    /**
     * 完成分片上传。
     *
     * @param key 对象存储键
     * @param uploadId 上传标识
     * @param parts 已完成分片
     */
    void completeMultipartUpload(ObjectStorageKey key, String uploadId, List<ObjectStorageCompletedPart> parts);

    /**
     * 判断分片上传是否仍存在。
     *
     * <p>用于区分「合并已完成但收尾失败」与「分片会话已不可重放」：前者对象已存在，
     * 后者 multipart 已被中止或过期。</p>
     *
     * @param key 对象存储键
     * @param uploadId 上传标识
     * @return 分片上传仍存在时返回 true
     */
    boolean multipartUploadExists(ObjectStorageKey key, String uploadId);

    /**
     * 终止分片上传。
     *
     * @param key 对象存储键
     * @param uploadId 上传标识
     */
    void abortMultipartUpload(ObjectStorageKey key, String uploadId);

    /**
     * 上传单个分片。
     *
     * @param key 对象存储键
     * @param uploadId 上传标识
     * @param partNumber 分片编号
     * @param data 分片数据
     * @param size 分片字节数
     * @return 已完成分片
     */
    ObjectStorageCompletedPart uploadPart(
            ObjectStorageKey key, String uploadId, int partNumber,
            InputStream data, long size);

    /**
     * 从本地文件上传对象。
     *
     * @param key 对象存储键
     * @param source 本地文件
     * @param contentType 内容类型
     */
    void putObject(ObjectStorageKey key, Path source, String contentType);

    /**
     * 从输入流上传对象。
     *
     * @param key 对象存储键
     * @param data 输入流
     * @param size 对象字节数
     * @param contentType 内容类型
     */
    void putObject(ObjectStorageKey key, InputStream data, long size, String contentType);

    /**
     * 在对象存储服务端复制对象。
     *
     * @param source 源对象键
     * @param target 目标对象键
     */
    void copyObject(ObjectStorageKey source, ObjectStorageKey target);

    /**
     * 复制对象并以 REPLACE 元数据指令写入目标 Content-Type。
     * 供晋升链把服务端核实的魔数类型固化到对象元数据，
     * 使下载侧的类型判定与存储层直出行为一致。
     *
     * @param source 源对象键
     * @param target 目标对象键
     * @param contentType 目标 Content-Type
     */
    default void copyObject(ObjectStorageKey source, ObjectStorageKey target, String contentType) {
        copyObject(source, target);
    }

    /**
     * 复制对象并以 REPLACE 元数据指令写入目标 Content-Type，同时通过 ETag 锁定源对象版本。
     * 当隔离对象在安全扫描完成后被预签名 URL 并发覆写时，对象存储原子拒绝复制，阻断 TOCTOU 绕过。
     *
     * @param source 源对象键
     * @param target 目标对象键
     * @param contentType 目标 Content-Type
     * @param expectedSourceETag 扫描时记录的源对象 ETag；为 null 或空白时不加条件头
     */
    default void copyObject(
            ObjectStorageKey source,
            ObjectStorageKey target,
            String contentType,
            String expectedSourceETag
    ) {
        copyObject(source, target, contentType);
    }

    /**
     * 获取对象输入流。
     *
     * @param key 对象存储键
     * @return 对象输入流
     */
    InputStream getObject(ObjectStorageKey key);

    /**
     * 获取对象指定字节区间的输入流。
     *
     * <p>用于只需要文件头部与尾部窗口的读取（例如媒体探测需要定位容器尾部索引），
     * 避免为取几十字节元数据而传输整个对象。区间为闭区间 {@code [offset, offset + length - 1]}。</p>
     *
     * @param key 对象存储键
     * @param offset 起始字节偏移，从 0 开始
     * @param length 需要读取的字节数，必须大于 0
     * @return 区间内容输入流，调用方负责关闭
     */
    InputStream getObject(ObjectStorageKey key, long offset, long length);

    /**
     * 判断存储桶是否存在且可访问。
     *
     * @param bucket 存储桶名称
     * @return 存储桶存在并可访问时返回 true
     */
    default boolean bucketExists(String bucket) {
        return true;
    }

    /**
     * 判断对象是否存在。
     *
     * @param key 对象存储键
     * @return 对象存在时返回 true
     */
    boolean objectExists(ObjectStorageKey key);

    /**
     * 读取对象字节数。
     *
     * @param key 对象存储键
     * @return 对象存在时返回字节数；对象不存在时返回 -1
     */
    long objectSize(ObjectStorageKey key);

    /**
     * 读取对象当前 ETag（供安全扫描后在复制阶段通过 CopySourceIfMatch 锁定已检版本）。
     *
     * @param key 对象存储键
     * @return 对象存在且返回 ETag 时有值；对象不存在或实现不支持时为空
     */
    default Optional<String> objectETag(ObjectStorageKey key) {
        return Optional.empty();
    }

    /**
     * 删除对象。
     *
     * @param key 对象存储键
     */
    void removeObject(ObjectStorageKey key);

    /**
     * 删除指定对象版本。
     *
     * @param key 对象存储键
     * @param versionId 对象版本 ID
     */
    default void removeObjectVersion(ObjectStorageKey key, String versionId) {
        removeObject(key);
    }

    /**
     * 按前缀分页列出对象。
     *
     * @param bucket 存储桶名称
     * @param prefix 对象键前缀，空字符串表示整个存储桶
     * @param continuationToken 续查标识，首次查询传入 null
     * @param maxKeys 本页最大对象数，范围为 1 至 1000
     * @return 对象分页结果
     */
    ObjectStoragePage listObjects(String bucket, String prefix, String continuationToken, int maxKeys);
}
