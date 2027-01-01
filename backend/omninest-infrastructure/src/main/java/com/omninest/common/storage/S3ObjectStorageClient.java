package com.omninest.common.storage;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import java.io.InputStream;
import java.net.URI;
import java.net.URL;
import java.nio.file.Path;
import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.stereotype.Component;
import software.amazon.awssdk.core.sync.RequestBody;
import software.amazon.awssdk.services.s3.S3Client;
import software.amazon.awssdk.services.s3.model.AbortMultipartUploadRequest;
import software.amazon.awssdk.services.s3.model.CompleteMultipartUploadRequest;
import software.amazon.awssdk.services.s3.model.CompletedMultipartUpload;
import software.amazon.awssdk.services.s3.model.CompletedPart;
import software.amazon.awssdk.services.s3.model.CopyObjectRequest;
import software.amazon.awssdk.services.s3.model.CreateMultipartUploadRequest;
import software.amazon.awssdk.services.s3.model.DeleteObjectRequest;
import software.amazon.awssdk.services.s3.model.GetObjectRequest;
import software.amazon.awssdk.services.s3.model.HeadBucketRequest;
import software.amazon.awssdk.services.s3.model.HeadObjectRequest;
import software.amazon.awssdk.services.s3.model.HeadObjectResponse;
import software.amazon.awssdk.services.s3.model.ListObjectsV2Request;
import software.amazon.awssdk.services.s3.model.ListObjectsV2Response;
import software.amazon.awssdk.services.s3.model.ListPartsRequest;
import software.amazon.awssdk.services.s3.model.MetadataDirective;
import software.amazon.awssdk.services.s3.model.NoSuchBucketException;
import software.amazon.awssdk.services.s3.model.NoSuchKeyException;
import software.amazon.awssdk.services.s3.model.NoSuchUploadException;
import software.amazon.awssdk.services.s3.model.PutObjectRequest;
import software.amazon.awssdk.services.s3.model.S3Exception;
import software.amazon.awssdk.services.s3.model.UploadPartCopyRequest;
import software.amazon.awssdk.services.s3.model.UploadPartCopyResponse;
import software.amazon.awssdk.services.s3.model.UploadPartRequest;
import software.amazon.awssdk.services.s3.presigner.S3Presigner;
import software.amazon.awssdk.services.s3.presigner.model.PresignedPutObjectRequest;
import software.amazon.awssdk.services.s3.presigner.model.PresignedUploadPartRequest;
import software.amazon.awssdk.services.s3.presigner.model.PutObjectPresignRequest;
import software.amazon.awssdk.services.s3.presigner.model.UploadPartPresignRequest;

/**
 * 基于标准 S3 兼容协议实现对象存储访问。
 *
 * @author OmniNest
 */
@Slf4j
@Component
public class S3ObjectStorageClient implements ObjectStorageClient {

    /**
     * 标准 S3 单次 CopyObject 上限为 5 GiB，取 4 GiB 作为分片复制切换阈值以留出安全余量。
     */
    static final long MULTIPART_COPY_THRESHOLD_BYTES = 4L * 1024 * 1024 * 1024;

    /**
     * 分片服务端复制每段大小（256 MiB），100 GiB 文件仅需约 400 段，远低于 S3 10,000 段上限。
     */
    static final long MULTIPART_COPY_PART_SIZE_BYTES = 256L * 1024 * 1024;

    private final S3Client s3Client;
    private final S3Presigner s3Presigner;
    private final S3Presigner dockerS3Presigner;
    private final long multipartCopyThresholdBytes;
    private final long multipartCopyPartSizeBytes;

    /**
     * 创建对象存储客户端。
     *
     * @param s3Client 服务端视角 S3 客户端
     * @param s3Presigner 服务端视角签名器
     * @param dockerS3Presigner 容器网络视角签名器（转码/探测容器访问用）
     */
    @Autowired
    public S3ObjectStorageClient(
            S3Client s3Client,
            @Qualifier("s3Presigner") S3Presigner s3Presigner,
            @Qualifier("dockerS3Presigner") S3Presigner dockerS3Presigner
    ) {
        this(
                s3Client,
                s3Presigner,
                dockerS3Presigner,
                MULTIPART_COPY_THRESHOLD_BYTES,
                MULTIPART_COPY_PART_SIZE_BYTES
        );
    }

    S3ObjectStorageClient(
            S3Client s3Client,
            S3Presigner s3Presigner,
            S3Presigner dockerS3Presigner,
            long multipartCopyThresholdBytes,
            long multipartCopyPartSizeBytes
    ) {
        this.s3Client = s3Client;
        this.s3Presigner = s3Presigner;
        this.dockerS3Presigner = dockerS3Presigner;
        this.multipartCopyThresholdBytes = multipartCopyThresholdBytes;
        this.multipartCopyPartSizeBytes = multipartCopyPartSizeBytes;
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public URI createUploadUrl(ObjectStorageKey key, Duration ttl) {
        PutObjectRequest putObjectRequest = PutObjectRequest.builder()
                .bucket(key.bucket())
                .key(key.objectKey())
                .build();
        PresignedPutObjectRequest presignedRequest = s3Presigner.presignPutObject(PutObjectPresignRequest.builder()
                .signatureDuration(ttl)
                .putObjectRequest(putObjectRequest)
                .build());
        return toUri(presignedRequest.url());
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public URI createContainerDownloadUrl(ObjectStorageKey key, Duration ttl) {
        return toUri(dockerS3Presigner.presignGetObject(builder -> builder
                        .signatureDuration(ttl)
                        .getObjectRequest(request -> request
                                .bucket(key.bucket())
                                .key(key.objectKey())))
                .url());
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public URI createDownloadUrl(ObjectStorageKey key, Duration ttl) {
        return toUri(s3Presigner.presignGetObject(builder -> builder
                        .signatureDuration(ttl)
                        .getObjectRequest(request -> request
                                .bucket(key.bucket())
                                .key(key.objectKey())))
                .url());
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public URI createDownloadUrl(
            ObjectStorageKey key,
            Duration ttl,
            String responseContentType,
            String responseContentDisposition
    ) {
        GetObjectRequest.Builder request = GetObjectRequest.builder()
                .bucket(key.bucket())
                .key(key.objectKey());
        if (responseContentType != null && !responseContentType.isBlank()) {
            request.responseContentType(responseContentType);
        }
        if (responseContentDisposition != null && !responseContentDisposition.isBlank()) {
            request.responseContentDisposition(responseContentDisposition);
        }
        GetObjectRequest getObjectRequest = request.build();
        return toUri(s3Presigner.presignGetObject(builder -> builder
                        .signatureDuration(ttl)
                        .getObjectRequest(getObjectRequest))
                .url());
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public String initiateMultipartUpload(ObjectStorageKey key, String contentType) {
        CreateMultipartUploadRequest.Builder builder = CreateMultipartUploadRequest.builder()
                .bucket(key.bucket())
                .key(key.objectKey());
        if (contentType != null && !contentType.isBlank()) {
            builder.contentType(contentType);
        }
        return s3Client.createMultipartUpload(builder.build()).uploadId();
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public URI createMultipartUploadPartUrl(ObjectStorageKey key, String uploadId, int partNumber, Duration ttl) {
        UploadPartRequest uploadPartRequest = UploadPartRequest.builder()
                .bucket(key.bucket())
                .key(key.objectKey())
                .uploadId(uploadId)
                .partNumber(partNumber)
                .build();
        PresignedUploadPartRequest presignedRequest = s3Presigner.presignUploadPart(UploadPartPresignRequest.builder()
                .signatureDuration(ttl)
                .uploadPartRequest(uploadPartRequest)
                .build());
        return toUri(presignedRequest.url());
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public void completeMultipartUpload(
            ObjectStorageKey key,
            String uploadId,
            List<ObjectStorageCompletedPart> parts
    ) {
        List<CompletedPart> completedParts = parts.stream()
                .map(part -> CompletedPart.builder()
                        .partNumber(part.partNumber())
                        .eTag(normalizeETag(part.eTag()))
                        .build())
                .toList();
        CompletedMultipartUpload multipartUpload = CompletedMultipartUpload.builder()
                .parts(completedParts)
                .build();
        CompleteMultipartUploadRequest request = CompleteMultipartUploadRequest.builder()
                .bucket(key.bucket())
                .key(key.objectKey())
                .uploadId(uploadId)
                .multipartUpload(multipartUpload)
                .build();
        // 瞬态 5xx/429 重试统一交由 AWS SDK 内置重试策略与 apiCallTimeout 管控，避免手工循环叠加放大延迟。
        s3Client.completeMultipartUpload(request);
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public boolean multipartUploadExists(ObjectStorageKey key, String uploadId) {
        try {
            s3Client.listParts(ListPartsRequest.builder()
                    .bucket(key.bucket())
                    .key(key.objectKey())
                    .uploadId(uploadId)
                    .build());
            return true;
        } catch (NoSuchUploadException exception) {
            return false;
        } catch (S3Exception exception) {
            if (exception.statusCode() == 404) {
                return false;
            }
            throw exception;
        }
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public void abortMultipartUpload(ObjectStorageKey key, String uploadId) {
        s3Client.abortMultipartUpload(AbortMultipartUploadRequest.builder()
                .bucket(key.bucket())
                .key(key.objectKey())
                .uploadId(uploadId)
                .build());
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public ObjectStorageCompletedPart uploadPart(
            ObjectStorageKey key, String uploadId, int partNumber,
            InputStream data, long size
    ) {
        UploadPartRequest request = UploadPartRequest.builder()
                .bucket(key.bucket())
                .key(key.objectKey())
                .uploadId(uploadId)
                .partNumber(partNumber)
                .contentLength(size)
                .build();
        String eTag = s3Client.uploadPart(request, RequestBody.fromInputStream(data, size)).eTag();
        return new ObjectStorageCompletedPart(partNumber, normalizeETag(eTag));
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public void putObject(ObjectStorageKey key, Path source, String contentType) {
        PutObjectRequest.Builder builder = PutObjectRequest.builder()
                .bucket(key.bucket())
                .key(key.objectKey());
        if (contentType != null && !contentType.isBlank()) {
            builder.contentType(contentType);
        }
        s3Client.putObject(builder.build(), RequestBody.fromFile(source));
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public void putObject(ObjectStorageKey key, InputStream data, long size, String contentType) {
        PutObjectRequest.Builder builder = PutObjectRequest.builder()
                .bucket(key.bucket())
                .key(key.objectKey());
        if (contentType != null && !contentType.isBlank()) {
            builder.contentType(contentType);
        }
        s3Client.putObject(builder.build(), RequestBody.fromInputStream(data, size));
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public void copyObject(ObjectStorageKey source, ObjectStorageKey target) {
        HeadObjectResponse sourceHead = headObjectQuietly(source);
        if (sourceHead != null
                && sourceHead.contentLength() != null
                && sourceHead.contentLength() > multipartCopyThresholdBytes) {
            multipartCopyObject(source, target, sourceHead.contentType(), null, sourceHead.contentLength());
            return;
        }
        s3Client.copyObject(CopyObjectRequest.builder()
                .sourceBucket(source.bucket())
                .sourceKey(source.objectKey())
                .destinationBucket(target.bucket())
                .destinationKey(target.objectKey())
                .build());
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public void copyObject(ObjectStorageKey source, ObjectStorageKey target, String contentType) {
        copyObject(source, target, contentType, null);
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public void copyObject(
            ObjectStorageKey source,
            ObjectStorageKey target,
            String contentType,
            String expectedSourceETag
    ) {
        HeadObjectResponse sourceHead = headObjectQuietly(source);
        if (sourceHead != null
                && sourceHead.contentLength() != null
                && sourceHead.contentLength() > multipartCopyThresholdBytes) {
            multipartCopyObject(source, target, contentType, expectedSourceETag, sourceHead.contentLength());
            return;
        }
        CopyObjectRequest.Builder builder = CopyObjectRequest.builder()
                .sourceBucket(source.bucket())
                .sourceKey(source.objectKey())
                .destinationBucket(target.bucket())
                .destinationKey(target.objectKey())
                .metadataDirective(MetadataDirective.REPLACE)
                .contentType(contentType);
        if (expectedSourceETag != null && !expectedSourceETag.isBlank()) {
            builder.copySourceIfMatch(expectedSourceETag);
        }
        try {
            s3Client.copyObject(builder.build());
        } catch (S3Exception exception) {
            if (exception.statusCode() == 412) {
                throw new BusinessException(ErrorCode.FILE_UPLOAD_FAILED, "源文件在安全扫描后发生变更，已拒绝入库");
            }
            throw exception;
        }
    }

    /**
     * 超过单次 CopyObject 阈值的大对象改走 Multipart UploadPartCopy，
     * 并在每一段透传 CopySourceIfMatch 以保持与单次复制一致的防 TOCTOU 语义。
     */
    private void multipartCopyObject(
            ObjectStorageKey source,
            ObjectStorageKey target,
            String contentType,
            String expectedSourceETag,
            long sourceSize
    ) {
        String uploadId = initiateMultipartUpload(target, contentType);
        List<CompletedPart> completedParts = new ArrayList<>();
        try {
            long offset = 0L;
            int partNumber = 1;
            while (offset < sourceSize) {
                long end = Math.min(offset + multipartCopyPartSizeBytes - 1L, sourceSize - 1L);
                UploadPartCopyRequest.Builder partBuilder = UploadPartCopyRequest.builder()
                        .sourceBucket(source.bucket())
                        .sourceKey(source.objectKey())
                        .destinationBucket(target.bucket())
                        .destinationKey(target.objectKey())
                        .uploadId(uploadId)
                        .partNumber(partNumber)
                        .copySourceRange("bytes=" + offset + "-" + end);
                if (expectedSourceETag != null && !expectedSourceETag.isBlank()) {
                    partBuilder.copySourceIfMatch(expectedSourceETag);
                }
                UploadPartCopyResponse partResponse = s3Client.uploadPartCopy(partBuilder.build());
                String partETag = partResponse.copyPartResult() == null
                        ? ""
                        : normalizeETag(partResponse.copyPartResult().eTag());
                completedParts.add(CompletedPart.builder()
                        .partNumber(partNumber)
                        .eTag(partETag)
                        .build());
                offset = end + 1L;
                partNumber++;
            }
            s3Client.completeMultipartUpload(CompleteMultipartUploadRequest.builder()
                    .bucket(target.bucket())
                    .key(target.objectKey())
                    .uploadId(uploadId)
                    .multipartUpload(CompletedMultipartUpload.builder()
                            .parts(completedParts)
                            .build())
                    .build());
        } catch (S3Exception exception) {
            abortMultipartUploadQuietly(target, uploadId);
            if (exception.statusCode() == 412) {
                throw new BusinessException(ErrorCode.FILE_UPLOAD_FAILED, "源文件在安全扫描后发生变更，已拒绝入库");
            }
            throw exception;
        } catch (RuntimeException exception) {
            abortMultipartUploadQuietly(target, uploadId);
            throw exception;
        }
    }

    private HeadObjectResponse headObjectQuietly(ObjectStorageKey key) {
        try {
            return s3Client.headObject(HeadObjectRequest.builder()
                    .bucket(key.bucket())
                    .key(key.objectKey())
                    .build());
        } catch (NoSuchKeyException exception) {
            return null;
        } catch (S3Exception exception) {
            if (exception.statusCode() == 404) {
                return null;
            }
            throw exception;
        }
    }

    private void abortMultipartUploadQuietly(ObjectStorageKey target, String uploadId) {
        try {
            abortMultipartUpload(target, uploadId);
        } catch (RuntimeException abortException) {
            log.warn("大对象分片复制失败后中止 multipart 失败: bucket={}, uploadId={}, errorType={}",
                    target.bucket(), uploadId, abortException.getClass().getSimpleName());
        }
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public InputStream getObject(ObjectStorageKey key) {
        return s3Client.getObject(GetObjectRequest.builder()
                .bucket(key.bucket())
                .key(key.objectKey())
                .build());
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public InputStream getObject(ObjectStorageKey key, long offset, long length) {
        if (offset < 0L) {
            throw new IllegalArgumentException("offset 必须大于等于 0");
        }
        if (length <= 0L) {
            throw new IllegalArgumentException("length 必须大于 0");
        }
        if (offset > Long.MAX_VALUE - (length - 1L)) {
            throw new IllegalArgumentException("offset + length 超出有效字节范围");
        }
        long end = offset + length - 1L;
        return s3Client.getObject(GetObjectRequest.builder()
                .bucket(key.bucket())
                .key(key.objectKey())
                .range("bytes=" + offset + "-" + end)
                .build());
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public boolean bucketExists(String bucket) {
        try {
            s3Client.headBucket(HeadBucketRequest.builder().bucket(bucket).build());
            return true;
        } catch (NoSuchBucketException exception) {
            return false;
        } catch (S3Exception exception) {
            if (exception.statusCode() == 404) {
                return false;
            }
            throw exception;
        }
    }

    @Override
    public boolean objectExists(ObjectStorageKey key) {
        return objectSize(key) >= 0;
    }

    @Override
    public long objectSize(ObjectStorageKey key) {
        try {
            HeadObjectResponse response = s3Client.headObject(HeadObjectRequest.builder()
                    .bucket(key.bucket())
                    .key(key.objectKey())
                    .build());
            Long length = response.contentLength();
            return length == null ? -1L : length;
        } catch (NoSuchKeyException exception) {
            return -1L;
        } catch (S3Exception exception) {
            if (exception.statusCode() == 404) {
                return -1L;
            }
            throw exception;
        }
    }

    @Override
    public Optional<String> objectETag(ObjectStorageKey key) {
        try {
            HeadObjectResponse response = s3Client.headObject(HeadObjectRequest.builder()
                    .bucket(key.bucket())
                    .key(key.objectKey())
                    .build());
            String eTag = response.eTag();
            return eTag == null || eTag.isBlank() ? Optional.empty() : Optional.of(eTag);
        } catch (NoSuchKeyException exception) {
            return Optional.empty();
        } catch (S3Exception exception) {
            if (exception.statusCode() == 404) {
                return Optional.empty();
            }
            throw exception;
        }
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public void removeObject(ObjectStorageKey key) {
        s3Client.deleteObject(DeleteObjectRequest.builder()
                .bucket(key.bucket())
                .key(key.objectKey())
                .build());
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public void removeObjectVersion(ObjectStorageKey key, String versionId) {
        s3Client.deleteObject(DeleteObjectRequest.builder()
                .bucket(key.bucket())
                .key(key.objectKey())
                .versionId(versionId)
                .build());
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public ObjectStoragePage listObjects(
            String bucket,
            String prefix,
            String continuationToken,
            int maxKeys
    ) {
        if (bucket == null || bucket.isBlank()) {
            throw new IllegalArgumentException("bucket is required");
        }
        if (maxKeys < 1 || maxKeys > 1000) {
            throw new IllegalArgumentException("maxKeys must be between 1 and 1000");
        }
        ListObjectsV2Request.Builder request = ListObjectsV2Request.builder()
                .bucket(bucket)
                .prefix(prefix == null ? "" : prefix)
                .maxKeys(maxKeys);
        if (continuationToken != null && !continuationToken.isBlank()) {
            request.continuationToken(continuationToken);
        }
        ListObjectsV2Response response = s3Client.listObjectsV2(request.build());
        List<ObjectStorageObject> objects = response.contents().stream()
                .map(item -> new ObjectStorageObject(item.key(), item.size(), item.lastModified()))
                .toList();
        String nextToken = Boolean.TRUE.equals(response.isTruncated())
                ? response.nextContinuationToken()
                : null;
        return new ObjectStoragePage(objects, nextToken);
    }

    private String normalizeETag(String eTag) {
        if (eTag == null) {
            return "";
        }
        return eTag.replace("\"", "");
    }

    private URI toUri(URL url) {
        return URI.create(url.toString());
    }
}
