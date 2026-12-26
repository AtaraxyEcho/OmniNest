package com.omninest.common.config;

import static org.assertj.core.api.Assertions.assertThat;

import java.net.URI;
import java.time.Duration;
import org.junit.jupiter.api.Test;
import software.amazon.awssdk.services.s3.S3Client;
import software.amazon.awssdk.services.s3.presigner.S3Presigner;
import software.amazon.awssdk.services.s3.presigner.model.PresignedGetObjectRequest;

/**
 * 对象存储客户端端点配置测试。
 *
 * @author OmniNest
 */
class ObjectStorageConfigTest {

    @Test
    void clientPresignerUsesPublicEndpoint() {
        ObjectStorageProperties properties = properties();
        properties.setPublicEndpoint("http://192.168.1.206:9000");

        ObjectStorageConfig config = new ObjectStorageConfig();
        try (S3Presigner presigner = config.s3Presigner(properties)) {
            PresignedGetObjectRequest request = presigner.presignGetObject(builder -> builder
                    .signatureDuration(Duration.ofMinutes(5))
                    .getObjectRequest(object -> object.bucket("user-files").key("cover.jpg")));

            assertThat(request.url().getHost()).isEqualTo("192.168.1.206");
        }
    }

    @Test
    void clientPresignerFallsBackToInternalEndpoint() {
        ObjectStorageProperties properties = properties();

        ObjectStorageConfig config = new ObjectStorageConfig();
        try (S3Presigner presigner = config.s3Presigner(properties)) {
            PresignedGetObjectRequest request = presigner.presignGetObject(builder -> builder
                    .signatureDuration(Duration.ofMinutes(5))
                    .getObjectRequest(object -> object.bucket("user-files").key("cover.jpg")));

            assertThat(request.url().getHost()).isEqualTo("localhost");
        }
    }

    @Test
    void presignerHonorsCustomRegionAndVirtualHostStyle() {
        ObjectStorageProperties properties = properties();
        properties.setEndpoint("https://oss-cn-hangzhou.aliyuncs.com");
        properties.setRegion("cn-hangzhou");
        properties.setPathStyleAccessEnabled(false);

        ObjectStorageConfig config = new ObjectStorageConfig();
        try (S3Presigner presigner = config.s3Presigner(properties)) {
            PresignedGetObjectRequest request = presigner.presignGetObject(builder -> builder
                    .signatureDuration(Duration.ofMinutes(5))
                    .getObjectRequest(object -> object.bucket("omninest-prod").key("video.mkv")));

            assertThat(request.url().getHost()).isEqualTo("omninest-prod.oss-cn-hangzhou.aliyuncs.com");
            assertThat(request.url().getQuery()).contains("cn-hangzhou");
        }
    }

    @Test
    void dockerPresignerPrefersDockerEndpointAndFallsBackToInternalEndpoint() {
        ObjectStorageProperties customDocker = properties();
        customDocker.setDockerEndpoint("http://seaweedfs:8333");
        ObjectStorageConfig config = new ObjectStorageConfig();
        try (S3Presigner dockerPresigner = config.dockerS3Presigner(customDocker)) {
            PresignedGetObjectRequest request = dockerPresigner.presignGetObject(builder -> builder
                    .signatureDuration(Duration.ofMinutes(5))
                    .getObjectRequest(object -> object.bucket("user-files").key("movie.mkv")));

            assertThat(request.url().getHost()).isEqualTo("seaweedfs");
            assertThat(request.url().getPort()).isEqualTo(8333);
        }

        ObjectStorageProperties fallback = properties();
        fallback.setDockerEndpoint("   ");
        try (S3Presigner dockerPresigner = config.dockerS3Presigner(fallback)) {
            PresignedGetObjectRequest request = dockerPresigner.presignGetObject(builder -> builder
                    .signatureDuration(Duration.ofMinutes(5))
                    .getObjectRequest(object -> object.bucket("user-files").key("movie.mkv")));

            assertThat(request.url().getHost()).isEqualTo("localhost");
            assertThat(request.url().getPort()).isEqualTo(9000);
        }
    }

    @Test
    void s3ClientAppliesEndpointRegionAndPathStyleConfiguration() {
        ObjectStorageProperties properties = properties();
        properties.setEndpoint("http://seaweedfs:8333");
        properties.setRegion("us-east-1");
        properties.setPathStyleAccessEnabled(true);

        ObjectStorageConfig config = new ObjectStorageConfig();
        try (S3Client client = config.s3Client(properties)) {
            assertThat(client.serviceClientConfiguration().region().id()).isEqualTo("us-east-1");
            assertThat(client.serviceClientConfiguration().endpointOverride())
                    .contains(URI.create("http://seaweedfs:8333"));
        }
    }

    private ObjectStorageProperties properties() {
        ObjectStorageProperties properties = new ObjectStorageProperties();
        properties.setEndpoint("http://localhost:9000");
        properties.setAccessKey("test-access-key");
        properties.setSecretKey("test-secret-key");
        return properties;
    }
}
