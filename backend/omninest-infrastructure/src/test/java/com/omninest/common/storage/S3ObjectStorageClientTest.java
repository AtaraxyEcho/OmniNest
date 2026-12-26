package com.omninest.common.storage;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import java.io.ByteArrayInputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Instant;
import java.util.List;
import org.assertj.core.api.Assertions;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.ArgumentMatchers;
import org.mockito.Mock;
import org.mockito.Mockito;
import org.mockito.junit.jupiter.MockitoExtension;
import software.amazon.awssdk.core.sync.RequestBody;
import software.amazon.awssdk.services.s3.S3Client;
import software.amazon.awssdk.services.s3.model.AbortMultipartUploadRequest;
import software.amazon.awssdk.services.s3.model.CompleteMultipartUploadRequest;
import software.amazon.awssdk.services.s3.model.CopyObjectRequest;
import software.amazon.awssdk.services.s3.model.CopyPartResult;
import software.amazon.awssdk.services.s3.model.CreateMultipartUploadRequest;
import software.amazon.awssdk.services.s3.model.CreateMultipartUploadResponse;
import software.amazon.awssdk.services.s3.model.DeleteObjectRequest;
import software.amazon.awssdk.services.s3.model.GetObjectRequest;
import software.amazon.awssdk.services.s3.model.HeadObjectRequest;
import software.amazon.awssdk.services.s3.model.HeadObjectResponse;
import software.amazon.awssdk.services.s3.model.ListObjectsV2Request;
import software.amazon.awssdk.services.s3.model.ListObjectsV2Response;
import software.amazon.awssdk.services.s3.model.ListPartsRequest;
import software.amazon.awssdk.services.s3.model.ListPartsResponse;
import software.amazon.awssdk.services.s3.model.NoSuchUploadException;
import software.amazon.awssdk.services.s3.model.PutObjectRequest;
import software.amazon.awssdk.services.s3.model.S3Exception;
import software.amazon.awssdk.services.s3.model.S3Object;
import software.amazon.awssdk.services.s3.model.UploadPartCopyRequest;
import software.amazon.awssdk.services.s3.model.UploadPartCopyResponse;
import software.amazon.awssdk.services.s3.presigner.S3Presigner;

/**
 * 标准 S3 对象存储客户端单元测试。
 *
 * @author OmniNest
 */
@ExtendWith(MockitoExtension.class)
class S3ObjectStorageClientTest {

    @Mock
    private S3Client s3Client;

    @Mock
    private S3Presigner s3Presigner;

    private S3ObjectStorageClient storageClient;

    @BeforeEach
    void setUp() {
        storageClient = new S3ObjectStorageClient(s3Client, s3Presigner, s3Presigner);
    }

    @Test
    void listObjectsMapsBoundedPageAndContinuationToken() {
        Instant modifiedAt = Instant.parse("2026-07-25T00:00:00Z");
        ListObjectsV2Response response = ListObjectsV2Response.builder()
                .contents(S3Object.builder()
                        .key("derived/poster.jpg")
                        .size(128L)
                        .lastModified(modifiedAt)
                        .build())
                .isTruncated(true)
                .nextContinuationToken("next-page")
                .build();
        Mockito.when(s3Client.listObjectsV2(ArgumentMatchers.any(ListObjectsV2Request.class)))
                .thenReturn(response);

        ObjectStoragePage page = storageClient.listObjects(
                "derived-assets",
                "derived/",
                "current-page",
                200
        );

        Assertions.assertThat(page.objects())
                .containsExactly(new ObjectStorageObject("derived/poster.jpg", 128L, modifiedAt));
        Assertions.assertThat(page.nextContinuationToken()).isEqualTo("next-page");
        Assertions.assertThat(page.hasNext()).isTrue();

        ArgumentCaptor<ListObjectsV2Request> requestCaptor = ArgumentCaptor.forClass(
                ListObjectsV2Request.class
        );
        Mockito.verify(s3Client).listObjectsV2(requestCaptor.capture());
        Assertions.assertThat(requestCaptor.getValue().bucket()).isEqualTo("derived-assets");
        Assertions.assertThat(requestCaptor.getValue().prefix()).isEqualTo("derived/");
        Assertions.assertThat(requestCaptor.getValue().continuationToken()).isEqualTo("current-page");
        Assertions.assertThat(requestCaptor.getValue().maxKeys()).isEqualTo(200);
    }

    @Test
    void multipartUploadExistsReturnsTrueWhenUploadIsListable() {
        ObjectStorageKey key = new ObjectStorageKey("file-quarantine", "uploads/demo.bin");
        Mockito.when(s3Client.listParts(ArgumentMatchers.any(ListPartsRequest.class)))
                .thenReturn(ListPartsResponse.builder().build());

        Assertions.assertThat(storageClient.multipartUploadExists(key, "upload-1")).isTrue();
    }

    @Test
    void multipartUploadExistsTreatsMissingUploadAsAbsent() {
        ObjectStorageKey key = new ObjectStorageKey("file-quarantine", "uploads/demo.bin");
        Mockito.when(s3Client.listParts(ArgumentMatchers.any(ListPartsRequest.class)))
                .thenThrow(NoSuchUploadException.builder().message("missing").statusCode(404).build());

        Assertions.assertThat(storageClient.multipartUploadExists(key, "upload-1")).isFalse();
    }

    @Test
    void multipartUploadExistsPropagatesStorageFailure() {
        ObjectStorageKey key = new ObjectStorageKey("file-quarantine", "uploads/demo.bin");
        Mockito.when(s3Client.listParts(ArgumentMatchers.any(ListPartsRequest.class)))
                .thenThrow(S3Exception.builder().message("boom").statusCode(503).build());

        Assertions.assertThatThrownBy(() -> storageClient.multipartUploadExists(key, "upload-1"))
                .isInstanceOf(S3Exception.class);
    }

    @Test
    void getObjectRangeRejectsNegativeOffsetNonPositiveLengthAndOverflow() {
        ObjectStorageKey key = new ObjectStorageKey("user-files", "media/demo.mp4");

        Assertions.assertThatThrownBy(() -> storageClient.getObject(key, -1L, 10L))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("offset");
        Assertions.assertThatThrownBy(() -> storageClient.getObject(key, 0L, 0L))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("length");
        Assertions.assertThatThrownBy(() -> storageClient.getObject(key, 0L, -5L))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("length");
        Assertions.assertThatThrownBy(() -> storageClient.getObject(key, Long.MAX_VALUE - 5L, 10L))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("范围");
        Mockito.verifyNoInteractions(s3Client);
    }

    @Test
    void getObjectRangeBuildsInclusiveByteRangeHeader() {
        ObjectStorageKey key = new ObjectStorageKey("user-files", "media/demo.mp4");

        storageClient.getObject(key, 100L, 256L);

        ArgumentCaptor<GetObjectRequest> captor = ArgumentCaptor.forClass(GetObjectRequest.class);
        Mockito.verify(s3Client).getObject(captor.capture());
        Assertions.assertThat(captor.getValue().range()).isEqualTo("bytes=100-355");
    }

    @Test
    void completeMultipartUploadDelegatesRetriesToSdkWithoutStackingManualLoops() {
        ObjectStorageKey key = new ObjectStorageKey("file-quarantine", "uploads/demo.bin");
        Mockito.when(s3Client.completeMultipartUpload(ArgumentMatchers.any(CompleteMultipartUploadRequest.class)))
                .thenThrow(S3Exception.builder().message("transient").statusCode(503).build());

        Assertions.assertThatThrownBy(() -> storageClient.completeMultipartUpload(
                key,
                "upload-1",
                List.of(new ObjectStorageCompletedPart(1, "\"etag-1\""))
        )).isInstanceOf(S3Exception.class);

        Mockito.verify(s3Client, Mockito.times(1))
                .completeMultipartUpload(ArgumentMatchers.any(CompleteMultipartUploadRequest.class));
    }

    @Test
    void copyObjectUsesMultipartUploadPartCopyAboveThresholdAndPreservesETagGuard() {
        S3ObjectStorageClient client = new S3ObjectStorageClient(
                s3Client, s3Presigner, s3Presigner, 100L, 40L);
        ObjectStorageKey source = new ObjectStorageKey("file-quarantine", "uploads/big.mkv");
        ObjectStorageKey target = new ObjectStorageKey("user-files", "users/1/big.mkv");
        Mockito.when(s3Client.headObject(ArgumentMatchers.any(HeadObjectRequest.class)))
                .thenReturn(HeadObjectResponse.builder().contentLength(105L).build());
        Mockito.when(s3Client.createMultipartUpload(ArgumentMatchers.any(CreateMultipartUploadRequest.class)))
                .thenReturn(CreateMultipartUploadResponse.builder().uploadId("copy-up-1").build());
        Mockito.when(s3Client.uploadPartCopy(ArgumentMatchers.any(UploadPartCopyRequest.class)))
                .thenReturn(
                        UploadPartCopyResponse.builder()
                                .copyPartResult(CopyPartResult.builder().eTag("\"p1\"").build()).build(),
                        UploadPartCopyResponse.builder()
                                .copyPartResult(CopyPartResult.builder().eTag("\"p2\"").build()).build(),
                        UploadPartCopyResponse.builder()
                                .copyPartResult(CopyPartResult.builder().eTag("\"p3\"").build()).build()
                );

        client.copyObject(source, target, "video/x-matroska", "\"src-etag\"");

        Mockito.verify(s3Client, Mockito.never()).copyObject(ArgumentMatchers.any(CopyObjectRequest.class));
        ArgumentCaptor<UploadPartCopyRequest> partCaptor = ArgumentCaptor.forClass(UploadPartCopyRequest.class);
        Mockito.verify(s3Client, Mockito.times(3)).uploadPartCopy(partCaptor.capture());
        Assertions.assertThat(partCaptor.getAllValues())
                .extracting(UploadPartCopyRequest::copySourceRange)
                .containsExactly("bytes=0-39", "bytes=40-79", "bytes=80-104");
        Assertions.assertThat(partCaptor.getAllValues())
                .extracting(UploadPartCopyRequest::copySourceIfMatch)
                .containsOnly("\"src-etag\"");

        ArgumentCaptor<CompleteMultipartUploadRequest> completeCaptor =
                ArgumentCaptor.forClass(CompleteMultipartUploadRequest.class);
        Mockito.verify(s3Client).completeMultipartUpload(completeCaptor.capture());
        Assertions.assertThat(completeCaptor.getValue().multipartUpload().parts())
                .extracting(part -> part.partNumber() + ":" + part.eTag())
                .containsExactly("1:p1", "2:p2", "3:p3");
    }

    @Test
    void multipartCopyAbortsUploadAndTranslates412PreconditionFailure() {
        S3ObjectStorageClient client = new S3ObjectStorageClient(
                s3Client, s3Presigner, s3Presigner, 100L, 60L);
        ObjectStorageKey source = new ObjectStorageKey("file-quarantine", "uploads/big.mkv");
        ObjectStorageKey target = new ObjectStorageKey("user-files", "users/1/big.mkv");
        Mockito.when(s3Client.headObject(ArgumentMatchers.any(HeadObjectRequest.class)))
                .thenReturn(HeadObjectResponse.builder().contentLength(120L).build());
        Mockito.when(s3Client.createMultipartUpload(ArgumentMatchers.any(CreateMultipartUploadRequest.class)))
                .thenReturn(CreateMultipartUploadResponse.builder().uploadId("copy-up-412").build());
        Mockito.when(s3Client.uploadPartCopy(ArgumentMatchers.any(UploadPartCopyRequest.class)))
                .thenThrow(S3Exception.builder().statusCode(412).message("PreconditionFailed").build());

        Assertions.assertThatThrownBy(() -> client.copyObject(source, target, "video/mp4", "\"stale-etag\""))
                .isInstanceOf(BusinessException.class)
                .extracting("errorCode")
                .isEqualTo(ErrorCode.FILE_UPLOAD_FAILED);

        Mockito.verify(s3Client).abortMultipartUpload(ArgumentMatchers.any(AbortMultipartUploadRequest.class));
        Mockito.verify(s3Client, Mockito.never())
                .completeMultipartUpload(ArgumentMatchers.any(CompleteMultipartUploadRequest.class));
    }

    @Test
    void listObjectsValidatesBucketAndMaxKeysBoundaries() {
        Assertions.assertThatThrownBy(() -> storageClient.listObjects(null, "", null, 10))
                .isInstanceOf(IllegalArgumentException.class);
        Assertions.assertThatThrownBy(() -> storageClient.listObjects("   ", "", null, 10))
                .isInstanceOf(IllegalArgumentException.class);
        Assertions.assertThatThrownBy(() -> storageClient.listObjects("user-files", "", null, 0))
                .isInstanceOf(IllegalArgumentException.class);
        Assertions.assertThatThrownBy(() -> storageClient.listObjects("user-files", "", null, -1))
                .isInstanceOf(IllegalArgumentException.class);
        Assertions.assertThatThrownBy(() -> storageClient.listObjects("user-files", "", null, 1001))
                .isInstanceOf(IllegalArgumentException.class);
        Mockito.verifyNoInteractions(s3Client);

        Mockito.when(s3Client.listObjectsV2(ArgumentMatchers.any(ListObjectsV2Request.class)))
                .thenReturn(ListObjectsV2Response.builder()
                        .contents(List.of())
                        .isTruncated(false)
                        .nextContinuationToken("ignored-when-not-truncated")
                        .build());

        ObjectStoragePage minPage = storageClient.listObjects("user-files", null, "   ", 1);
        ObjectStoragePage maxPage = storageClient.listObjects("user-files", "a/", null, 1000);

        Assertions.assertThat(minPage.hasNext()).isFalse();
        Assertions.assertThat(minPage.nextContinuationToken()).isNull();
        Assertions.assertThat(maxPage.hasNext()).isFalse();

        ArgumentCaptor<ListObjectsV2Request> captor = ArgumentCaptor.forClass(ListObjectsV2Request.class);
        Mockito.verify(s3Client, Mockito.times(2)).listObjectsV2(captor.capture());
        Assertions.assertThat(captor.getAllValues().get(0).prefix()).isEmpty();
        Assertions.assertThat(captor.getAllValues().get(0).continuationToken()).isNull();
        Assertions.assertThat(captor.getAllValues().get(0).maxKeys()).isEqualTo(1);
        Assertions.assertThat(captor.getAllValues().get(1).maxKeys()).isEqualTo(1000);
    }

    @Test
    void copyObjectRespectsExactThresholdAndExactPartMultipleBoundaries() {
        S3ObjectStorageClient client = new S3ObjectStorageClient(
                s3Client, s3Presigner, s3Presigner, 100L, 50L);
        ObjectStorageKey source = new ObjectStorageKey("file-quarantine", "uploads/exact.bin");
        ObjectStorageKey target = new ObjectStorageKey("user-files", "users/1/exact.bin");

        // 恰好等于阈值（100B）时仍走单次 CopyObject，不触发分片复制。
        Mockito.when(s3Client.headObject(ArgumentMatchers.any(HeadObjectRequest.class)))
                .thenReturn(HeadObjectResponse.builder().contentLength(100L).contentType("video/mp4").build());
        client.copyObject(source, target, "video/mp4", "\"etag-100\"");
        Mockito.verify(s3Client, Mockito.times(1)).copyObject(ArgumentMatchers.any(CopyObjectRequest.class));
        Mockito.verify(s3Client, Mockito.never())
                .uploadPartCopy(ArgumentMatchers.any(UploadPartCopyRequest.class));

        // 阈值 + 1 且整除分段大小的场景（200B = 4 × 50B）不应多出 0 字节尾段。
        Mockito.when(s3Client.headObject(ArgumentMatchers.any(HeadObjectRequest.class)))
                .thenReturn(HeadObjectResponse.builder().contentLength(200L).contentType("video/mp4").build());
        Mockito.when(s3Client.createMultipartUpload(ArgumentMatchers.any(CreateMultipartUploadRequest.class)))
                .thenReturn(CreateMultipartUploadResponse.builder().uploadId("copy-exact-mult").build());
        Mockito.when(s3Client.uploadPartCopy(ArgumentMatchers.any(UploadPartCopyRequest.class)))
                .thenReturn(UploadPartCopyResponse.builder()
                        .copyPartResult(CopyPartResult.builder().eTag("\"part-etag\"").build()).build());

        client.copyObject(source, target);

        ArgumentCaptor<UploadPartCopyRequest> partCaptor = ArgumentCaptor.forClass(UploadPartCopyRequest.class);
        Mockito.verify(s3Client, Mockito.times(4)).uploadPartCopy(partCaptor.capture());
        Assertions.assertThat(partCaptor.getAllValues())
                .extracting(UploadPartCopyRequest::copySourceRange)
                .containsExactly("bytes=0-49", "bytes=50-99", "bytes=100-149", "bytes=150-199");
    }

    @Test
    void getObjectRangeAllowsMaxLongSingleByteAndRejectsMaxLongOverflow() {
        ObjectStorageKey key = new ObjectStorageKey("user-files", "media/huge.mkv");

        storageClient.getObject(key, Long.MAX_VALUE, 1L);

        ArgumentCaptor<GetObjectRequest> captor = ArgumentCaptor.forClass(GetObjectRequest.class);
        Mockito.verify(s3Client).getObject(captor.capture());
        Assertions.assertThat(captor.getValue().range())
                .isEqualTo("bytes=" + Long.MAX_VALUE + "-" + Long.MAX_VALUE);

        Assertions.assertThatThrownBy(() -> storageClient.getObject(key, Long.MAX_VALUE, 2L))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("范围");
    }

    @Test
    void objectMetadataHandlesZeroByteObjectMissing404AndBlankETag() {
        ObjectStorageKey zeroKey = new ObjectStorageKey("user-files", "empty.txt");
        Mockito.when(s3Client.headObject(ArgumentMatchers.any(HeadObjectRequest.class)))
                .thenReturn(HeadObjectResponse.builder().contentLength(0L).eTag("   ").build());

        Assertions.assertThat(storageClient.objectSize(zeroKey)).isZero();
        Assertions.assertThat(storageClient.objectExists(zeroKey)).isTrue();
        Assertions.assertThat(storageClient.objectETag(zeroKey)).isEmpty();

        Mockito.when(s3Client.headObject(ArgumentMatchers.any(HeadObjectRequest.class)))
                .thenThrow(S3Exception.builder().statusCode(404).message("NotFound").build());

        Assertions.assertThat(storageClient.objectSize(zeroKey)).isEqualTo(-1L);
        Assertions.assertThat(storageClient.objectExists(zeroKey)).isFalse();
        Assertions.assertThat(storageClient.objectETag(zeroKey)).isEmpty();
    }

    @Test
    void putObjectFileStreamAndRemoveObjectVersionForwardExpectedParameters() throws Exception {
        Path tempFile = Files.createTempFile("s3-put-path-", ".bin");
        Files.write(tempFile, new byte[]{1, 2, 3, 4});
        ObjectStorageKey fileKey = new ObjectStorageKey("user-files", "uploads/path.bin");
        ObjectStorageKey streamKey = new ObjectStorageKey("user-files", "uploads/stream.bin");
        try {
            storageClient.putObject(fileKey, tempFile, "application/octet-stream");
            storageClient.putObject(streamKey, new ByteArrayInputStream(new byte[]{5, 6}), 2L, "   ");
            storageClient.removeObjectVersion(fileKey, "ver-42");

            ArgumentCaptor<PutObjectRequest> putCaptor = ArgumentCaptor.forClass(PutObjectRequest.class);
            Mockito.verify(s3Client, Mockito.times(2))
                    .putObject(putCaptor.capture(), ArgumentMatchers.any(RequestBody.class));
            Assertions.assertThat(putCaptor.getAllValues().get(0).contentType()).isEqualTo("application/octet-stream");
            Assertions.assertThat(putCaptor.getAllValues().get(1).contentType()).isNull();

            ArgumentCaptor<DeleteObjectRequest> deleteCaptor = ArgumentCaptor.forClass(DeleteObjectRequest.class);
            Mockito.verify(s3Client).deleteObject(deleteCaptor.capture());
            Assertions.assertThat(deleteCaptor.getValue().bucket()).isEqualTo("user-files");
            Assertions.assertThat(deleteCaptor.getValue().key()).isEqualTo("uploads/path.bin");
            Assertions.assertThat(deleteCaptor.getValue().versionId()).isEqualTo("ver-42");
        } finally {
            Files.deleteIfExists(tempFile);
        }
    }

    @Test
    void copyObjectPropagatesNon412ServerErrorsAndAbortsMultipartOnTransientFailure() {
        ObjectStorageKey source = new ObjectStorageKey("file-quarantine", "uploads/err.bin");
        ObjectStorageKey target = new ObjectStorageKey("user-files", "users/1/err.bin");

        // 单次复制遇到 503 不吞异常、不伪装成 412 篡改错误。
        Mockito.when(s3Client.headObject(ArgumentMatchers.any(HeadObjectRequest.class)))
                .thenReturn(HeadObjectResponse.builder().contentLength(10L).build());
        Mockito.when(s3Client.copyObject(ArgumentMatchers.any(CopyObjectRequest.class)))
                .thenThrow(S3Exception.builder().statusCode(503).message("SlowDown").build());
        Assertions.assertThatThrownBy(() -> storageClient.copyObject(source, target, "text/plain", "\"etag\""))
                .isInstanceOf(S3Exception.class)
                .extracting(ex -> ((S3Exception) ex).statusCode())
                .isEqualTo(503);

        // 分片复制遇到 503 必须中止 multipart 并原样透传 503。
        S3ObjectStorageClient lowThreshold = new S3ObjectStorageClient(
                s3Client, s3Presigner, s3Presigner, 100L, 50L);
        Mockito.when(s3Client.headObject(ArgumentMatchers.any(HeadObjectRequest.class)))
                .thenReturn(HeadObjectResponse.builder().contentLength(150L).build());
        Mockito.when(s3Client.createMultipartUpload(ArgumentMatchers.any(CreateMultipartUploadRequest.class)))
                .thenReturn(CreateMultipartUploadResponse.builder().uploadId("copy-up-503").build());
        Mockito.when(s3Client.uploadPartCopy(ArgumentMatchers.any(UploadPartCopyRequest.class)))
                .thenThrow(S3Exception.builder().statusCode(503).message("ServiceUnavailable").build());
        Assertions.assertThatThrownBy(() -> lowThreshold.copyObject(source, target, "video/mp4", "\"etag\""))
                .isInstanceOf(S3Exception.class)
                .extracting(ex -> ((S3Exception) ex).statusCode())
                .isEqualTo(503);
        Mockito.verify(s3Client).abortMultipartUpload(ArgumentMatchers.any(AbortMultipartUploadRequest.class));
    }
}
