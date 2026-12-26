package com.omninest.common.config;

import org.assertj.core.api.Assertions;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.mockito.Mockito;
import org.springframework.boot.ApplicationArguments;
import org.springframework.core.env.Environment;
import org.springframework.core.env.Profiles;
import software.amazon.awssdk.awscore.exception.AwsErrorDetails;
import software.amazon.awssdk.services.s3.S3Client;
import software.amazon.awssdk.services.s3.model.CreateBucketRequest;
import software.amazon.awssdk.services.s3.model.DeleteBucketPolicyRequest;
import software.amazon.awssdk.services.s3.model.HeadBucketRequest;
import software.amazon.awssdk.services.s3.model.NoSuchBucketException;
import software.amazon.awssdk.services.s3.model.S3Exception;

/**
 * 验证对象存储启动建桶与标准 DeleteBucketPolicy 私有化校验。
 *
 * @author OmniNest
 */
class ObjectStorageBucketInitializerTest {

    @Test
    void initializesOnlyBucketsUsedByProductionCodeAndClearsPublicPolicy() {
        S3Client s3Client = Mockito.mock(S3Client.class);
        ObjectStorageProperties properties = new ObjectStorageProperties();
        properties.getBuckets().setUserFiles("user-files-test");
        properties.getBuckets().setDerivedAssets("derived-assets-test");
        properties.getBuckets().setQuarantine("file-quarantine-test");
        ObjectStorageBucketInitializer initializer =
                new ObjectStorageBucketInitializer(s3Client, properties, environment(false));

        initializer.run(Mockito.mock(ApplicationArguments.class));

        ArgumentCaptor<HeadBucketRequest> headCaptor = ArgumentCaptor.forClass(HeadBucketRequest.class);
        Mockito.verify(s3Client, Mockito.times(3)).headBucket(headCaptor.capture());
        Assertions.assertThat(headCaptor.getAllValues())
                .extracting(HeadBucketRequest::bucket)
                .containsExactly("user-files-test", "derived-assets-test", "file-quarantine-test");
        Mockito.verify(s3Client, Mockito.never()).createBucket(Mockito.any(CreateBucketRequest.class));

        ArgumentCaptor<DeleteBucketPolicyRequest> policyCaptor =
                ArgumentCaptor.forClass(DeleteBucketPolicyRequest.class);
        Mockito.verify(s3Client, Mockito.times(3)).deleteBucketPolicy(policyCaptor.capture());
        Assertions.assertThat(policyCaptor.getAllValues())
                .extracting(DeleteBucketPolicyRequest::bucket)
                .containsExactly("user-files-test", "derived-assets-test", "file-quarantine-test");
    }

    @Test
    void treatsMissingBucketPolicy404AsAlreadyPrivate() {
        S3Client s3Client = Mockito.mock(S3Client.class);
        ObjectStorageProperties properties = new ObjectStorageProperties();
        Mockito.when(s3Client.deleteBucketPolicy(Mockito.any(DeleteBucketPolicyRequest.class)))
                .thenThrow(S3Exception.builder()
                        .statusCode(404)
                        .awsErrorDetails(AwsErrorDetails.builder().errorCode("NoSuchBucketPolicy").build())
                        .build());
        ObjectStorageBucketInitializer initializer =
                new ObjectStorageBucketInitializer(s3Client, properties, environment(true));

        Assertions.assertThatCode(() -> initializer.run(Mockito.mock(ApplicationArguments.class)))
                .doesNotThrowAnyException();
    }

    @Test
    void createsMissingBucketWithRegionConstraintWhenNeeded() {
        S3Client s3Client = Mockito.mock(S3Client.class);
        ObjectStorageProperties properties = new ObjectStorageProperties();
        properties.setRegion("cn-hangzhou");
        Mockito.when(s3Client.headBucket(Mockito.any(HeadBucketRequest.class)))
                .thenThrow(NoSuchBucketException.builder().message("missing").statusCode(404).build());
        ObjectStorageBucketInitializer initializer =
                new ObjectStorageBucketInitializer(s3Client, properties, environment(true));

        initializer.run(Mockito.mock(ApplicationArguments.class));

        ArgumentCaptor<CreateBucketRequest> captor = ArgumentCaptor.forClass(CreateBucketRequest.class);
        Mockito.verify(s3Client, Mockito.times(3)).createBucket(captor.capture());
        Assertions.assertThat(captor.getAllValues())
                .allSatisfy(request -> Assertions.assertThat(
                        request.createBucketConfiguration().locationConstraintAsString()).isEqualTo("cn-hangzhou"));
    }

    @Test
    void productionRefusesToStartWhenBucketStateCannotBeVerified() {
        S3Client s3Client = Mockito.mock(S3Client.class);
        ObjectStorageProperties properties = new ObjectStorageProperties();
        Mockito.when(s3Client.headBucket(Mockito.any(HeadBucketRequest.class)))
                .thenThrow(new IllegalStateException("object storage unreachable"));
        ObjectStorageBucketInitializer initializer =
                new ObjectStorageBucketInitializer(s3Client, properties, environment(true));

        Assertions.assertThatThrownBy(() -> initializer.run(Mockito.mock(ApplicationArguments.class)))
                .isInstanceOf(IllegalStateException.class)
                .hasMessageContaining("拒绝以未验证状态启动");
    }

    @Test
    void nonProductionToleratesStorageFailureSoLocalStartupSurvives() {
        S3Client s3Client = Mockito.mock(S3Client.class);
        ObjectStorageProperties properties = new ObjectStorageProperties();
        Mockito.when(s3Client.headBucket(Mockito.any(HeadBucketRequest.class)))
                .thenThrow(new IllegalStateException("object storage unreachable"));
        ObjectStorageBucketInitializer initializer =
                new ObjectStorageBucketInitializer(s3Client, properties, environment(false));

        initializer.run(Mockito.mock(ApplicationArguments.class));

        Mockito.verify(s3Client, Mockito.times(3))
                .headBucket(Mockito.any(HeadBucketRequest.class));
    }

    @Test
    void thirdPartyS3SkipsBucketCreationAndPolicyAndVerifiesViaHeadBucket() {
        S3Client s3Client = Mockito.mock(S3Client.class);
        ObjectStorageProperties properties = new ObjectStorageProperties();
        properties.setAutoCreateBuckets(false);
        properties.setEnforcePrivateBucketPolicy(false);
        ObjectStorageBucketInitializer initializer =
                new ObjectStorageBucketInitializer(s3Client, properties, environment(true));

        initializer.run(Mockito.mock(ApplicationArguments.class));

        Mockito.verify(s3Client, Mockito.times(3)).headBucket(Mockito.any(HeadBucketRequest.class));
        Mockito.verify(s3Client, Mockito.never()).deleteBucketPolicy(Mockito.any(DeleteBucketPolicyRequest.class));
    }

    private static Environment environment(boolean production) {
        Environment environment = Mockito.mock(Environment.class);
        Mockito.when(environment.acceptsProfiles(Mockito.any(Profiles.class))).thenReturn(production);
        return environment;
    }
}
