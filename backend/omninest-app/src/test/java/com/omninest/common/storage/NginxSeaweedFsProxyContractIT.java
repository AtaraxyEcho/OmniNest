package com.omninest.common.storage;

import static org.assertj.core.api.Assertions.assertThat;

import com.omninest.common.config.ObjectStorageBucketInitializer;
import com.omninest.common.config.ObjectStorageConfig;
import com.omninest.common.config.ObjectStorageProperties;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.util.Arrays;
import java.util.List;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.mock.env.MockEnvironment;
import org.testcontainers.containers.GenericContainer;
import org.testcontainers.containers.Network;
import org.testcontainers.containers.wait.strategy.Wait;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.utility.MountableFile;
import software.amazon.awssdk.services.s3.S3Client;
import software.amazon.awssdk.services.s3.presigner.S3Presigner;

/**
 * 真实 Nginx 1.30（生产模板 :9000）反向代理真实 SeaweedFS 4.59（:8333）端到端契约集成测试。
 *
 * <p>重点验证生产链路中 S3 SigV4 的 {@code Host} 签名透传、无缓冲直传/分片上传、
 * Range 206 拖拽、响应头覆盖以及 Nginx 安全响应头是否全部与 SeaweedFS 4.59 兼容。</p>
 *
 * @author OmniNest
 */
@Testcontainers(disabledWithoutDocker = true)
class NginxSeaweedFsProxyContractIT {

    private static final String ACCESS_KEY = "omninest-proxy-it-access";
    private static final String SECRET_KEY = "omninest-proxy-it-secret-0123456789";
    private static final int SEAWEEDFS_S3_PORT = 8333;
    private static final int NGINX_HTTP_PORT = 80;
    private static final int NGINX_S3_PORT = 9000;

    private static final Network NETWORK = Network.newNetwork();

    @Container
    private static final GenericContainer<?> SEAWEEDFS = new GenericContainer<>("chrislusf/seaweedfs:4.59")
            .withNetwork(NETWORK)
            .withNetworkAliases("seaweedfs")
            .withCommand("mini", "-dir=/data", "-master.volumeSizeLimitMB=1024", "-master.telemetry=false")
            .withEnv("AWS_ACCESS_KEY_ID", ACCESS_KEY)
            .withEnv("AWS_SECRET_ACCESS_KEY", SECRET_KEY)
            .withExposedPorts(SEAWEEDFS_S3_PORT)
            .waitingFor(Wait.forHttp("/status")
                    .forPort(SEAWEEDFS_S3_PORT)
                    .forStatusCode(200)
                    .withStartupTimeout(Duration.ofSeconds(60)));

    @Container
    private static final GenericContainer<?> NGINX = new GenericContainer<>("nginx:1.30-alpine")
            .withNetwork(NETWORK)
            .dependsOn(SEAWEEDFS)
            .withCopyFileToContainer(
                    MountableFile.forHostPath(resolveRepoFile("deploy/prod/nginx/templates/http.conf.template")),
                    "/opt/omninest/templates/http.conf.template")
            .withCopyFileToContainer(
                    MountableFile.forHostPath(resolveRepoFile("deploy/prod/nginx/render-config.sh")),
                    "/opt/omninest/render-config.sh")
            .withEnv("OMNINEST_HTTPS_ENABLED", "false")
            .withEnv("OMNINEST_PUBLIC_HOST", "localhost")
            .withEnv("OMNINEST_WEB_BASE_HREF", "/")
            .withEnv("RCLONE_RC_USER", "admin")
            .withEnv("RCLONE_RC_PASS", "it-rclone-dummy-pass")
            .withCommand(
                    "sh",
                    "-c",
                    "sed -i 's/\\r$//' /opt/omninest/render-config.sh /opt/omninest/templates/http.conf.template "
                            + "&& sh /opt/omninest/render-config.sh "
                            + "&& nginx -t "
                            + "&& exec nginx -g 'daemon off;'"
            )
            .withExposedPorts(NGINX_HTTP_PORT, NGINX_S3_PORT)
            .waitingFor(Wait.forHttp("/health")
                    .forPort(NGINX_HTTP_PORT)
                    .forStatusCode(200)
                    .withStartupTimeout(Duration.ofSeconds(30)));

    private static ObjectStorageProperties properties;
    private static S3Client s3Client;
    private static S3Presigner s3Presigner;
    private static S3ObjectStorageClient storageClient;
    private static HttpClient httpClient;

    @BeforeAll
    static void setUp() {
        String internalEndpoint = "http://" + SEAWEEDFS.getHost() + ":" + SEAWEEDFS.getMappedPort(SEAWEEDFS_S3_PORT);
        String publicNginxEndpoint = "http://" + NGINX.getHost() + ":" + NGINX.getMappedPort(NGINX_S3_PORT);

        properties = new ObjectStorageProperties();
        properties.setEndpoint(internalEndpoint);
        properties.setPublicEndpoint(publicNginxEndpoint);
        properties.setDockerEndpoint(internalEndpoint);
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
        new ObjectStorageBucketInitializer(s3Client, properties, prodEnv).run(null);
    }

    @AfterAll
    static void tearDown() {
        if (s3Presigner != null) {
            s3Presigner.close();
        }
        if (s3Client != null) {
            s3Client.close();
        }
        NETWORK.close();
    }

    @Test
    @DisplayName("经 Nginx :9000 反代 SeaweedFS :8333 时预签名 PUT/GET、Range 206、响应头覆盖与安全头全部生效")
    void presignedPutGetRangeAndSecurityHeadersWorkThroughNginxProxy() throws Exception {
        byte[] payload = "0123456789-nginx-seaweedfs-sigv4-payload".getBytes(StandardCharsets.UTF_8);
        ObjectStorageKey key = new ObjectStorageKey(properties.userFiles(), "proxy-it/hello.svg");

        // 1. 预签名 PUT 通过 Nginx :9000 直传 SeaweedFS（验证 SigV4 Host 透传与 proxy_request_buffering off）
        URI uploadUrl = storageClient.createUploadUrl(key, Duration.ofMinutes(5));
        assertThat(uploadUrl.getPort()).isEqualTo(NGINX.getMappedPort(NGINX_S3_PORT));
        HttpResponse<Void> putResponse = httpClient.send(
                HttpRequest.newBuilder(uploadUrl)
                        .PUT(HttpRequest.BodyPublishers.ofByteArray(payload))
                        .build(),
                HttpResponse.BodyHandlers.discarding()
        );
        assertThat(putResponse.statusCode()).isEqualTo(200);
        assertThat(storageClient.objectSize(key)).isEqualTo(payload.length);

        // 2. 匿名经 Nginx :9000 直访必须返回 403 且携带安全响应头
        URI directViaNginx = URI.create(properties.getPublicEndpoint() + "/" + key.bucket() + "/" + key.objectKey());
        HttpResponse<byte[]> anonResponse = httpClient.send(
                HttpRequest.newBuilder(directViaNginx).GET().build(),
                HttpResponse.BodyHandlers.ofByteArray()
        );
        assertThat(anonResponse.statusCode()).isEqualTo(403);
        assertThat(anonResponse.headers().firstValue("x-content-type-options")).contains("nosniff");

        // 3. 预签名 GET（强制附件下载覆盖头）经 Nginx :9000 返回 200 与全部安全头
        String encoded = URLEncoder.encode("安全测试.svg", StandardCharsets.UTF_8).replace("+", "%20");
        URI downloadUrl = storageClient.createDownloadUrl(
                key,
                Duration.ofMinutes(5),
                "application/octet-stream",
                "attachment; filename*=UTF-8''" + encoded
        );
        HttpResponse<byte[]> getResponse = httpClient.send(
                HttpRequest.newBuilder(downloadUrl).GET().build(),
                HttpResponse.BodyHandlers.ofByteArray()
        );
        assertThat(getResponse.statusCode()).isEqualTo(200);
        assertThat(getResponse.body()).isEqualTo(payload);
        assertThat(getResponse.headers().firstValue("content-type").orElse(""))
                .startsWith("application/octet-stream");
        assertThat(getResponse.headers().firstValue("content-disposition").orElse(""))
                .contains("attachment");
        assertThat(getResponse.headers().firstValue("x-content-type-options")).contains("nosniff");
        assertThat(getResponse.headers().firstValue("x-frame-options")).contains("SAMEORIGIN");
        assertThat(getResponse.headers().firstValue("referrer-policy")).contains("no-referrer");

        // 4. Range 请求经 Nginx :9000 返回 206 Partial Content
        HttpResponse<byte[]> rangeResponse = httpClient.send(
                HttpRequest.newBuilder(downloadUrl).header("Range", "bytes=2-6").GET().build(),
                HttpResponse.BodyHandlers.ofByteArray()
        );
        assertThat(rangeResponse.statusCode()).isEqualTo(206);
        assertThat(rangeResponse.body()).isEqualTo("23456".getBytes(StandardCharsets.UTF_8));
    }

    @Test
    @DisplayName("经 Nginx :9000 预签名分片上传 5 MiB 分段并完成合并")
    void presignedMultipartUploadWorksThroughNginxProxy() throws Exception {
        ObjectStorageKey key = new ObjectStorageKey(properties.quarantine(), "proxy-it/multipart.bin");
        String uploadId = storageClient.initiateMultipartUpload(key, "application/octet-stream");
        byte[] part1 = new byte[5 * 1024 * 1024];
        Arrays.fill(part1, (byte) 0x3C);
        byte[] part2 = "nginx-tail".getBytes(StandardCharsets.UTF_8);

        URI part1Url = storageClient.createMultipartUploadPartUrl(key, uploadId, 1, Duration.ofMinutes(5));
        URI part2Url = storageClient.createMultipartUploadPartUrl(key, uploadId, 2, Duration.ofMinutes(5));

        HttpResponse<Void> resp1 = httpClient.send(
                HttpRequest.newBuilder(part1Url).PUT(HttpRequest.BodyPublishers.ofByteArray(part1)).build(),
                HttpResponse.BodyHandlers.discarding());
        HttpResponse<Void> resp2 = httpClient.send(
                HttpRequest.newBuilder(part2Url).PUT(HttpRequest.BodyPublishers.ofByteArray(part2)).build(),
                HttpResponse.BodyHandlers.discarding());

        assertThat(resp1.statusCode()).isEqualTo(200);
        assertThat(resp2.statusCode()).isEqualTo(200);
        String etag1 = resp1.headers().firstValue("etag").orElseThrow();
        String etag2 = resp2.headers().firstValue("etag").orElseThrow();

        storageClient.completeMultipartUpload(
                key,
                uploadId,
                List.of(new ObjectStorageCompletedPart(1, etag1), new ObjectStorageCompletedPart(2, etag2))
        );
        assertThat(storageClient.objectSize(key)).isEqualTo((long) part1.length + part2.length);
    }

    private static Path resolveRepoFile(String relativePath) {
        Path current = Path.of("").toAbsolutePath();
        while (current != null) {
            Path candidate = current.resolve(relativePath);
            if (Files.isRegularFile(candidate)) {
                return candidate;
            }
            current = current.getParent();
        }
        throw new IllegalStateException("未找到仓库文件: " + relativePath);
    }
}
