package com.omninest.common.config;

import java.util.List;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.core.env.Environment;
import org.springframework.core.env.Profiles;
import org.springframework.stereotype.Component;
import software.amazon.awssdk.services.s3.S3Client;
import software.amazon.awssdk.services.s3.model.CreateBucketConfiguration;
import software.amazon.awssdk.services.s3.model.CreateBucketRequest;
import software.amazon.awssdk.services.s3.model.DeleteBucketPolicyRequest;
import software.amazon.awssdk.services.s3.model.HeadBucketRequest;
import software.amazon.awssdk.services.s3.model.NoSuchBucketException;
import software.amazon.awssdk.services.s3.model.S3Exception;

/**
 * 应用启动时校验并按配置初始化对象存储 bucket 及其私有策略。
 *
 * <p>标准 S3 桶在无策略时默认私有；早期使用空 {@code Statement: []} 的
 * {@code PutBucketPolicy} 仅在 MinIO 宽松校验下成立，在标准 S3 与 SeaweedFS 中可能被判
 * {@code MalformedPolicy}，因此统一改为 {@code DeleteBucketPolicy} 清除公开策略。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Component
public class ObjectStorageBucketInitializer implements ApplicationRunner {

    private final S3Client s3Client;
    private final ObjectStorageProperties properties;
    private final Environment environment;

    public ObjectStorageBucketInitializer(
            S3Client s3Client,
            ObjectStorageProperties properties,
            Environment environment
    ) {
        this.s3Client = s3Client;
        this.properties = properties;
        this.environment = environment;
    }

    @Override
    public void run(ApplicationArguments args) {
        ObjectStorageProperties.Buckets buckets = properties.getBuckets();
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
            boolean autoCreate = properties.isAutoCreateBuckets();
            boolean enforcePolicy = properties.isEnforcePrivateBucketPolicy();
            if (!autoCreate && !enforcePolicy) {
                s3Client.headBucket(HeadBucketRequest.builder().bucket(bucketName).build());
                return;
            }
            ensureBucketWithS3Client(bucketName, autoCreate, enforcePolicy);
        } catch (Exception e) {
            // 托管桶必须私有：对象存储不可达或策略校验被拒时，生产 profile 不能带着
            // "桶不存在/策略未验证"的状态起跑，否则健康探针看不出异常而对象可能对外可读。
            if (production) {
                throw new IllegalStateException(
                        "生产环境无法确认对象存储 bucket 及其私有策略，拒绝以未验证状态启动: " + bucketName, e);
            }
            log.error("检查或创建对象存储 bucket 失败: {}", bucketName, e);
        }
    }

    private void ensureBucketWithS3Client(String bucketName, boolean autoCreate, boolean enforcePolicy) {
        boolean exists = bucketExists(bucketName);
        if (!exists) {
            if (!autoCreate) {
                throw new IllegalStateException("目标对象存储 bucket 不存在且已关闭自动建桶: " + bucketName);
            }
            CreateBucketRequest.Builder createBuilder = CreateBucketRequest.builder().bucket(bucketName);
            String region = properties.getRegion();
            if (region != null && !region.isBlank() && !"us-east-1".equalsIgnoreCase(region.trim())) {
                createBuilder.createBucketConfiguration(
                        CreateBucketConfiguration.builder().locationConstraint(region.trim()).build()
                );
            }
            s3Client.createBucket(createBuilder.build());
            log.info("对象存储 bucket 已创建: {}", bucketName);
        }
        if (enforcePolicy) {
            clearPublicBucketPolicy(bucketName);
        }
    }

    private boolean bucketExists(String bucketName) {
        try {
            s3Client.headBucket(HeadBucketRequest.builder().bucket(bucketName).build());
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

    private void clearPublicBucketPolicy(String bucketName) {
        try {
            s3Client.deleteBucketPolicy(DeleteBucketPolicyRequest.builder()
                    .bucket(bucketName)
                    .build());
        } catch (S3Exception exception) {
            String errorCode = exception.awsErrorDetails() == null
                    ? null
                    : exception.awsErrorDetails().errorCode();
            if (exception.statusCode() == 404 || "NoSuchBucketPolicy".equalsIgnoreCase(errorCode)) {
                return;
            }
            throw exception;
        }
    }
}
