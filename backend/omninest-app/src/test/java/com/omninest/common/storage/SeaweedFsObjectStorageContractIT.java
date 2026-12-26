package com.omninest.common.storage;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.omninest.common.config.ObjectStorageBucketInitializer;
import com.omninest.common.config.ObjectStorageConfig;
import com.omninest.common.config.ObjectStorageProperties;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import java.io.ByteArrayInputStream;
import java.io.InputStream;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Arrays;
import java.util.List;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.boot.health.contributor.Status;
import org.springframework.mock.env.MockEnvironment;
import org.testcontainers.containers.GenericContainer;
import org.testcontainers.containers.wait.strategy.Wait;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import software.amazon.awssdk.services.s3.S3Client;
import software.amazon.awssdk.services.s3.model.HeadObjectRequest;
import software.amazon.awssdk.services.s3.model.HeadObjectResponse;
import software.amazon.awssdk.services.s3.presigner.S3Presigner;

/**
 * 面向真实 SeaweedFS（4.59 / weed mini）容器的 S3 协议与安全红线契约集成测试。
 *
 * @author OmniNest
 */
@Testcontainers(disabledWithoutDocker = true)
class SeaweedFsObjectStorageContractIT {

    private static final String ACCESS_KEY = "omninest-it-access";
    private static final String SECRET_KEY = "omninest-it-secret-0123456789abcd";
    private static final int S3_PORT = 8333;
    private static final int MASTER_PORT = 9333;

    @Container
    private static final GenericContainer<?> SEAWEEDFS = new GenericContainer<>("chrislusf/seaweedfs:4.59")
            .withCommand("mini", "-dir=/data", "-master.volumeSizeLimitMB=1024", "-master.telemetry=false")
            .withEnv("AWS_ACCESS_KEY_ID", ACCESS_KEY)
            .withEnv("AWS_SECRET_ACCESS_KEY", SECRET_KEY)
            .withExposedPorts(S3_PORT, MASTER_PORT)
            .waitingFor(Wait.forHttp("/status")
                    .forPort(S3_PORT)
                    .forStatusCode(200)
                    .withStartupTimeout(Duration.ofSeconds(60)));

    private static ObjectStorageProperties properties;
    private static S3Client s3Client;
    private static S3Presigner s3Presigner;
    private static S3ObjectStorageClient storageClient;
    private static HttpClient httpClient;

    @BeforeAll
    static void setUpStorage() {
        String endpoint = "http://" + SEAWEEDFS.getHost() + ":" + SEAWEEDFS.getMappedPort(S3_PORT);
        properties = new ObjectStorageProperties();
        properties.setEndpoint(endpoint);
        properties.setPublicEndpoint(endpoint);
        properties.setDockerEndpoint(endpoint);
        properties.setAccessKey(ACCESS_KEY);
        properties.setSecretKey(SECRET_KEY);
        properties.setRegion("us-east-1");
        properties.setPathStyleAccessEnabled(true);
        properties.setAutoCreateBuckets(true);
        properties.setEnforcePrivateBucketPolicy(true);

        ObjectStorageConfig config = new ObjectStorageConfig();
        s3Client = config.s3Client(properties);
        s3Presigner = config.s3Presigner(properties);
        storageClient = new S3ObjectStorageClient(s3Client, s3Presigner, s3Presigner);
        httpClient = HttpClient.newBuilder()
                .connectTimeout(Duration.ofSeconds(10))
                .followRedirects(HttpClient.Redirect.NEVER)
                .build();

        MockEnvironment prodEnv = new MockEnvironment();
        prodEnv.setActiveProfiles("prod");
        ObjectStorageBucketInitializer initializer =
                new ObjectStorageBucketInitializer(s3Client, properties, prodEnv);
        initializer.run(null);
    }

    @AfterAll
    static void tearDownStorage() {
        if (s3Presigner != null) {
            s3Presigner.close();
        }
        if (s3Client != null) {
            s3Client.close();
        }
    }

    @Test
    @DisplayName("匿名直访托管桶必须返回 403，且预签名响应头覆盖严格生效")
    void anonymousReadIsRejectedAndPresignedHeaderOverridesApply() throws Exception {
        byte[] payload = "<svg onload=alert(1)/>".getBytes(StandardCharsets.UTF_8);
        ObjectStorageKey key = new ObjectStorageKey(properties.userFiles(), "security/xss-test.svg");
        storageClient.putObject(key, new ByteArrayInputStream(payload), payload.length, "image/svg+xml");

        URI directUri = URI.create(properties.getEndpoint() + "/" + key.bucket() + "/" + key.objectKey());
        HttpResponse<byte[]> anonymousResponse = httpClient.send(
                HttpRequest.newBuilder(directUri).GET().build(),
                HttpResponse.BodyHandlers.ofByteArray()
        );
        assertThat(anonymousResponse.statusCode()).isEqualTo(403);

        String encodedName = URLEncoder.encode("测试.svg", StandardCharsets.UTF_8).replace("+", "%20");
        String expectedDisposition = "attachment; filename*=UTF-8''" + encodedName;
        URI downloadUri = storageClient.createDownloadUrl(
                key,
                Duration.ofMinutes(5),
                "application/octet-stream",
                expectedDisposition
        );
        HttpResponse<byte[]> signedResponse = httpClient.send(
                HttpRequest.newBuilder(downloadUri).GET().build(),
                HttpResponse.BodyHandlers.ofByteArray()
        );
        assertThat(signedResponse.statusCode()).isEqualTo(200);
        assertThat(signedResponse.body()).isEqualTo(payload);
        assertThat(signedResponse.headers().firstValue("content-type").orElse(""))
                .startsWith("application/octet-stream");
        assertThat(signedResponse.headers().firstValue("content-disposition").orElse(""))
                .contains("attachment");
    }

    @Test
    @DisplayName("单次 CopyObject 支持 MetadataDirective.REPLACE 与 CopySourceIfMatch 412 防 TOCTOU")
    void singleCopyEnforcesCopySourceIfMatchAndReplacesContentType() {
        byte[] payload = "safe-image-bytes".getBytes(StandardCharsets.UTF_8);
        ObjectStorageKey source = new ObjectStorageKey(properties.quarantine(), "scan/img.bin");
        ObjectStorageKey target = new ObjectStorageKey(properties.userFiles(), "users/1/img.png");
        storageClient.putObject(source, new ByteArrayInputStream(payload), payload.length, "application/octet-stream");
        String realETag = storageClient.objectETag(source).orElseThrow();

        assertThatThrownBy(() -> storageClient.copyObject(source, target, "image/png", "\"00000000000000000000000000000000\""))
                .isInstanceOf(BusinessException.class)
                .extracting("errorCode")
                .isEqualTo(ErrorCode.FILE_UPLOAD_FAILED);
        assertThat(storageClient.objectExists(target)).isFalse();

        storageClient.copyObject(source, target, "image/png", realETag);
        HeadObjectResponse targetHead = s3Client.headObject(HeadObjectRequest.builder()
                .bucket(target.bucket())
                .key(target.objectKey())
                .build());
        assertThat(targetHead.contentLength()).isEqualTo(payload.length);
        assertThat(targetHead.contentType()).isEqualTo("image/png");
    }

    @Test
    @DisplayName("超过阈值的对象自动切换 Multipart UploadPartCopy 并保持 412 防篡改校验")
    void multipartCopyPromotesLargeObjectsAndEnforcesETagGuard() throws Exception {
        long fiveMiB = 5L * 1024 * 1024;
        S3ObjectStorageClient lowThresholdClient = new S3ObjectStorageClient(
                s3Client, s3Presigner, s3Presigner, fiveMiB, fiveMiB);
        byte[] payload = new byte[(int) (fiveMiB + 512 * 1024)];
        Arrays.fill(payload, (byte) 0x5A);
        payload[0] = 0x11;
        payload[payload.length - 1] = 0x7F;

        ObjectStorageKey source = new ObjectStorageKey(properties.quarantine(), "scan/large.mkv");
        ObjectStorageKey target = new ObjectStorageKey(properties.userFiles(), "users/1/large.mkv");
        lowThresholdClient.putObject(
                source, new ByteArrayInputStream(payload), payload.length, "application/octet-stream");
        String realETag = lowThresholdClient.objectETag(source).orElseThrow();

        assertThatThrownBy(() -> lowThresholdClient.copyObject(
                source, target, "video/x-matroska", "\"00000000000000000000000000000000\""))
                .isInstanceOf(BusinessException.class)
                .extracting("errorCode")
                .isEqualTo(ErrorCode.FILE_UPLOAD_FAILED);
        assertThat(lowThresholdClient.objectExists(target)).isFalse();

        lowThresholdClient.copyObject(source, target, "video/x-matroska", realETag);
        assertThat(lowThresholdClient.objectSize(target)).isEqualTo(payload.length);
        try (InputStream head = lowThresholdClient.getObject(target, 0L, 1L);
             InputStream tail = lowThresholdClient.getObject(target, payload.length - 1L, 1L)) {
            assertThat(head.readAllBytes()).containsExactly((byte) 0x11);
            assertThat(tail.readAllBytes()).containsExactly((byte) 0x7F);
        }
    }

    @Test
    @DisplayName("分片上传、单分片重传、ListParts 幂等探活、Range 读与分页列举均符合契约")
    void multipartUploadRangeReadAndPaginationWorkEndToEnd() throws Exception {
        ObjectStorageKey key = new ObjectStorageKey(properties.quarantine(), "uploads/part-test.bin");
        String uploadId = storageClient.initiateMultipartUpload(key, "application/octet-stream");
        assertThat(storageClient.multipartUploadExists(key, uploadId)).isTrue();

        byte[] part1First = new byte[5 * 1024 * 1024];
        Arrays.fill(part1First, (byte) 'A');
        byte[] part1Retry = new byte[5 * 1024 * 1024];
        Arrays.fill(part1Retry, (byte) 'B');
        byte[] part2 = "tail-bytes-0123456789".getBytes(StandardCharsets.UTF_8);

        URI part1Url = storageClient.createMultipartUploadPartUrl(key, uploadId, 1, Duration.ofMinutes(5));
        HttpResponse<Void> firstPut = httpClient.send(
                HttpRequest.newBuilder(part1Url).PUT(HttpRequest.BodyPublishers.ofByteArray(part1First)).build(),
                HttpResponse.BodyHandlers.discarding());
        assertThat(firstPut.statusCode()).isEqualTo(200);

        HttpResponse<Void> retryPut = httpClient.send(
                HttpRequest.newBuilder(part1Url).PUT(HttpRequest.BodyPublishers.ofByteArray(part1Retry)).build(),
                HttpResponse.BodyHandlers.discarding());
        assertThat(retryPut.statusCode()).isEqualTo(200);
        String part1ETag = retryPut.headers().firstValue("etag").orElseThrow();

        ObjectStorageCompletedPart part2Result = storageClient.uploadPart(
                key, uploadId, 2, new ByteArrayInputStream(part2), part2.length);
        storageClient.completeMultipartUpload(
                key,
                uploadId,
                List.of(new ObjectStorageCompletedPart(1, part1ETag), part2Result)
        );

        assertThat(storageClient.multipartUploadExists(key, uploadId)).isFalse();
        assertThat(storageClient.objectSize(key)).isEqualTo((long) part1Retry.length + part2.length);
        try (InputStream head = storageClient.getObject(key, 0L, 4L);
             InputStream tail = storageClient.getObject(key, part1Retry.length, part2.length)) {
            assertThat(head.readAllBytes()).containsExactly((byte) 'B', (byte) 'B', (byte) 'B', (byte) 'B');
            assertThat(tail.readAllBytes()).isEqualTo(part2);
        }

        ObjectStorageKey abortedKey = new ObjectStorageKey(properties.quarantine(), "uploads/aborted.bin");
        String abortedUploadId = storageClient.initiateMultipartUpload(abortedKey, "application/octet-stream");
        storageClient.abortMultipartUpload(abortedKey, abortedUploadId);
        assertThat(storageClient.multipartUploadExists(abortedKey, abortedUploadId)).isFalse();

        for (int i = 0; i < 3; i++) {
            byte[] tiny = ("page-" + i).getBytes(StandardCharsets.UTF_8);
            storageClient.putObject(
                    new ObjectStorageKey(properties.derivedAssets(), "page-it/item-" + i + ".txt"),
                    new ByteArrayInputStream(tiny),
                    tiny.length,
                    "text/plain"
            );
        }
        ObjectStoragePage firstPage = storageClient.listObjects(properties.derivedAssets(), "page-it/", null, 2);
        assertThat(firstPage.objects()).hasSize(2);
        assertThat(firstPage.hasNext()).isTrue();
        assertThat(firstPage.objects()).allSatisfy(obj -> assertThat(obj.lastModified()).isNotNull());

        ObjectStoragePage secondPage = storageClient.listObjects(
                properties.derivedAssets(), "page-it/", firstPage.nextContinuationToken(), 2);
        assertThat(secondPage.objects()).hasSize(1);
        assertThat(secondPage.hasNext()).isFalse();
    }

    @Test
    @DisplayName("边界值：0 字节空对象、1 字节对象、中文与特殊字符键名、预签名直传与幂等建桶均正常工作")
    void boundaryValuesEmptyObjectUnicodeKeysPresignedPutAndPaginationWorkOnRealSeaweedFs() throws Exception {
        // 1. 0 字节空对象完整生命周期与幂等删除
        ObjectStorageKey emptySource = new ObjectStorageKey(properties.quarantine(), "boundary/empty-0b.txt");
        ObjectStorageKey emptyTarget = new ObjectStorageKey(properties.userFiles(), "boundary/empty-0b-copy.txt");
        storageClient.putObject(emptySource, new ByteArrayInputStream(new byte[0]), 0L, "text/plain");
        assertThat(storageClient.objectExists(emptySource)).isTrue();
        assertThat(storageClient.objectSize(emptySource)).isZero();
        try (InputStream stream = storageClient.getObject(emptySource)) {
            assertThat(stream.readAllBytes()).isEmpty();
        }
        String emptyETag = storageClient.objectETag(emptySource).orElseThrow();
        storageClient.copyObject(emptySource, emptyTarget, "text/plain", emptyETag);
        assertThat(storageClient.objectSize(emptyTarget)).isZero();
        storageClient.removeObject(emptyTarget);
        storageClient.removeObject(emptyTarget);
        assertThat(storageClient.objectExists(emptyTarget)).isFalse();
        assertThat(storageClient.objectSize(emptyTarget)).isEqualTo(-1L);
        assertThat(storageClient.objectETag(emptyTarget)).isEmpty();

        // 2. 1 字节对象与中文/空格/括号/特殊字符对象键（涵盖预签名 PUT、预签名 GET、容器内下载 URL 与单次 Copy）
        ObjectStorageKey unicodeSource = new ObjectStorageKey(
                properties.quarantine(), "boundary/中文 目录/照片 (1)+#.webp");
        ObjectStorageKey unicodeTarget = new ObjectStorageKey(
                properties.userFiles(), "boundary/中文 目标/照片 (1)+#.webp");
        byte[] oneByte = new byte[]{0x42};
        URI uploadUrl = storageClient.createUploadUrl(unicodeSource, Duration.ofMinutes(5));
        HttpResponse<Void> putResponse = httpClient.send(
                HttpRequest.newBuilder(uploadUrl).PUT(HttpRequest.BodyPublishers.ofByteArray(oneByte)).build(),
                HttpResponse.BodyHandlers.discarding());
        assertThat(putResponse.statusCode()).isEqualTo(200);
        assertThat(storageClient.objectSize(unicodeSource)).isEqualTo(1L);

        String unicodeETag = storageClient.objectETag(unicodeSource).orElseThrow();
        storageClient.copyObject(unicodeSource, unicodeTarget, "image/webp", unicodeETag);
        assertThat(storageClient.objectSize(unicodeTarget)).isEqualTo(1L);
        try (InputStream singleByteStream = storageClient.getObject(unicodeTarget, 0L, 1L)) {
            assertThat(singleByteStream.readAllBytes()).containsExactly((byte) 0x42);
        }
        URI containerDownloadUrl = storageClient.createContainerDownloadUrl(unicodeTarget, Duration.ofMinutes(5));
        HttpResponse<byte[]> containerResp = httpClient.send(
                HttpRequest.newBuilder(containerDownloadUrl).GET().build(),
                HttpResponse.BodyHandlers.ofByteArray());
        assertThat(containerResp.statusCode()).isEqualTo(200);
        assertThat(containerResp.body()).containsExactly((byte) 0x42);

        // 3. 分页列举边界：空前缀、maxKeys=1 逐条翻页、前缀严格隔离（prefix-a/ 不泄露 prefix-ab/）
        ObjectStoragePage emptyPage = storageClient.listObjects(
                properties.derivedAssets(), "boundary-nonexistent-prefix/", null, 10);
        assertThat(emptyPage.objects()).isEmpty();
        assertThat(emptyPage.hasNext()).isFalse();

        storageClient.putObject(
                new ObjectStorageKey(properties.derivedAssets(), "iso-a/1.txt"),
                new ByteArrayInputStream(oneByte), 1L, "text/plain");
        storageClient.putObject(
                new ObjectStorageKey(properties.derivedAssets(), "iso-a/2.txt"),
                new ByteArrayInputStream(oneByte), 1L, "text/plain");
        storageClient.putObject(
                new ObjectStorageKey(properties.derivedAssets(), "iso-ab/leak.txt"),
                new ByteArrayInputStream(oneByte), 1L, "text/plain");

        ObjectStoragePage page1 = storageClient.listObjects(properties.derivedAssets(), "iso-a/", null, 1);
        assertThat(page1.objects()).hasSize(1);
        assertThat(page1.hasNext()).isTrue();
        ObjectStoragePage page2 = storageClient.listObjects(
                properties.derivedAssets(), "iso-a/", page1.nextContinuationToken(), 1);
        assertThat(page2.objects()).hasSize(1);
        assertThat(page2.hasNext()).isFalse();
        assertThat(List.of(page1.objects().get(0).objectKey(), page2.objects().get(0).objectKey()))
                .containsExactlyInAnyOrder("iso-a/1.txt", "iso-a/2.txt");

        // 4. 重复执行生产桶初始化保持幂等，健康探针返回 UP
        MockEnvironment prodEnv = new MockEnvironment();
        prodEnv.setActiveProfiles("prod");
        new ObjectStorageBucketInitializer(s3Client, properties, prodEnv).run(null);

        ObjectStorageHealthIndicator healthIndicator =
                new ObjectStorageHealthIndicator(storageClient, properties);
        assertThat(healthIndicator.health().getStatus()).isEqualTo(Status.UP);
    }
}
