package com.omninest.common.config;

import io.minio.BucketExistsArgs;
import io.minio.MakeBucketArgs;
import io.minio.MinioClient;
import io.minio.SetBucketPolicyArgs;
import java.util.List;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.core.env.Environment;
import org.springframework.core.env.Profiles;
import org.springframework.stereotype.Component;
import software.amazon.awssdk.services.s3.S3Client;
import software.amazon.awssdk.services.s3.model.CreateBucketConfiguration;
import software.amazon.awssdk.services.s3.model.CreateBucketRequest;
import software.amazon.awssdk.services.s3.model.HeadBucketRequest;
import software.amazon.awssdk.services.s3.model.NoSuchBucketException;
import software.amazon.awssdk.services.s3.model.PutBucketPolicyRequest;
import software.amazon.awssdk.services.s3.model.S3Exception;

/**
 * 应用启动时校验并按配置初始化对象存储 bucket 及其私有策略。
 *
 * @author OmniNest
 */
@Slf4j
@Component
public class MinioBucketInitializer implements ApplicationRunner {

    /**
     * 空 Statement 的策略等价于拒绝匿名访问，下载只能走短期签名 URL。
     */
    private static final String PRIVATE_BUCKET_POLICY =
            "{\"Version\":\"2012-10-17\",\"Statement\":[]}";

    private final MinioClient minioClient;
    private final S3Client s3Client;
    private final MinioProperties minioProperties;
    private final Environment environment;

    MinioBucketInitializer(
            MinioClient minioClient,
            MinioProperties minioProperties,
            Environment environment
    ) {
        this(minioClient, null, minioProperties, environment);
    }

    @Autowired
    public MinioBucketInitializer(
            MinioClient minioClient,
            S3Client s3Client,
            MinioProperties minioProperties,
            Environment environment
    ) {
        this.minioClient = minioClient;
        this.s3Client = s3Client;
        this.minioProperties = minioProperties;
        this.environment = environment;
    }

    @Override
    public void run(ApplicationArguments args) {
        MinioProperties.Buckets buckets = minioProperties.getBuckets();
        boolean production = environment != null
                && environment.acceptsProfiles(Profiles.of("prod"));
        List<String> bucketNames = List.of(
                buckets.getUserFiles(),
                buckets.getDerivedAssets(),
                buckets.getQuarantine()
        );
        for (String bucketName : bucketNames) {
            ensureBucket(bucketName, production);
        }
    }

    void ensureBucket(String bucketName, boolean production) {
        try {
            boolean autoCreate = minioProperties.isAutoCreateBuckets();
            boolean enforcePolicy = minioProperties.isEnforcePrivateBucketPolicy();
            if (!autoCreate && !enforcePolicy) {
                verifyBucketReachable(bucketName);
                return;
            }
            if (s3Client != null) {
                ensureBucketWithS3Client(bucketName, autoCreate, enforcePolicy);
                return;
            }
            boolean exists = minioClient.bucketExists(
                    BucketExistsArgs.builder().bucket(bucketName).build()
            );
            if (!exists) {
                if (!autoCreate) {
                    throw new IllegalStateException("目标对象存储 bucket 不存在且已关闭自动建桶: " + bucketName);
                }
                minioClient.makeBucket(
                        MakeBucketArgs.builder().bucket(bucketName).build()
                );
                log.info("MinIO bucket 已创建: {}", bucketName);
            }
            if (enforcePolicy) {
                minioClient.setBucketPolicy(
                        SetBucketPolicyArgs.builder()
                                .bucket(bucketName)
                                .config(PRIVATE_BUCKET_POLICY)
                                .build()
                );
            }
        } catch (Exception e) {
            // 托管桶必须私有：MinIO 不可达或策略下发被拒时，生产 profile 不能带着
            // "桶不存在/策略未验证"的状态起跑，否则健康探针看不出异常而对象可能对外可读。
            if (production) {
                throw new IllegalStateException(
                        "生产环境无法确认 MinIO bucket 及其私有策略，拒绝以未验证状态启动: " + bucketName, e);
            }
            log.error("检查或创建 MinIO bucket 失败: {}", bucketName, e);
        }
    }

    private void verifyBucketReachable(String bucketName) throws Exception {
        // 第三方 S3（OSS / R2 / AWS S3）在关闭建桶和改策略后改用标准 S3 HeadBucket 校验连通性。
        if (s3Client != null) {
            s3Client.headBucket(HeadBucketRequest.builder().bucket(bucketName).build());
            return;
        }
        boolean exists = minioClient.bucketExists(
                BucketExistsArgs.builder().bucket(bucketName).build()
        );
        if (!exists) {
            throw new IllegalStateException("目标对象存储 bucket 不存在: " + bucketName);
        }
    }

    private void ensureBucketWithS3Client(String bucketName, boolean autoCreate, boolean enforcePolicy) {
        boolean exists;
        try {
            s3Client.headBucket(HeadBucketRequest.builder().bucket(bucketName).build());
            exists = true;
        } catch (NoSuchBucketException exception) {
            exists = false;
        } catch (S3Exception exception) {
            if (exception.statusCode() == 404) {
                exists = false;
            } else {
                throw exception;
            }
        }
        if (!exists) {
            if (!autoCreate) {
                throw new IllegalStateException("目标对象存储 bucket 不存在且已关闭自动建桶: " + bucketName);
            }
            CreateBucketRequest.Builder createBuilder = CreateBucketRequest.builder().bucket(bucketName);
            String region = minioProperties.getRegion();
            if (region != null && !region.isBlank() && !"us-east-1".equalsIgnoreCase(region.trim())) {
                createBuilder.createBucketConfiguration(
                        CreateBucketConfiguration.builder().locationConstraint(region.trim()).build()
                );
            }
            s3Client.createBucket(createBuilder.build());
            log.info("对象存储 bucket 已创建: {}", bucketName);
        }
        if (enforcePolicy) {
            s3Client.putBucketPolicy(PutBucketPolicyRequest.builder()
                    .bucket(bucketName)
                    .policy(PRIVATE_BUCKET_POLICY)
                    .build());
        }
    }
}
