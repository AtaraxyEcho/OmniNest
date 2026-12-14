package com.omninest.modules.file.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.modules.file.domain.ExternalStorageStatus;
import com.omninest.modules.file.domain.StorageExternalAccount;
import com.omninest.modules.file.repository.StorageExternalAccountRepository;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

/**
 * {@link ExternalS3ConfigResolver} 桶名语法与 Virtual-Hosted SSRF 二次校验回归测试。
 */
class ExternalS3ConfigResolverTest {

    private StorageExternalAccountRepository repository;
    private ExternalStorageCredentialService credentialService;
    private ExternalStorageEndpointGuard endpointGuard;
    private ExternalS3ConfigResolver resolver;

    @BeforeEach
    void setUp() {
        repository = mock(StorageExternalAccountRepository.class);
        credentialService = mock(ExternalStorageCredentialService.class);
        endpointGuard = mock(ExternalStorageEndpointGuard.class);
        resolver = new ExternalS3ConfigResolver(repository, credentialService, endpointGuard);
    }

    @Test
    void virtualHostedModeRevalidatesBucketPrefixedHostAgainstEndpointGuard() {
        UUID accountId = UUID.randomUUID();
        StorageExternalAccount account = new StorageExternalAccount();
        account.setId(accountId);
        account.setProvider("S3");
        account.setStatus(ExternalStorageStatus.ACTIVE.getValue());
        account.setEncryptedCredentials("enc");

        when(credentialService.decryptToJson("enc")).thenReturn("""
                {
                  "endpoint": "https://s3.example.com",
                  "region": "us-east-1",
                  "access_key_id": "ak",
                  "secret_access_key": "sk",
                  "bucket": "my-media-bucket",
                  "force_path_style": "false"
                }
                """);

        ExternalS3ConfigResolver.ResolvedS3Target target = resolver.resolveObjectTarget(account, "movies/dune.mkv");

        assertEquals("my-media-bucket", target.config().bucket());
        assertEquals("movies/dune.mkv", target.objectKey());
        verify(endpointGuard).validateEndpointUri("https://my-media-bucket.s3.example.com");
    }

    @Test
    void invalidBucketNameIsRejectedBeforeBuildingClientConfig() {
        UUID accountId = UUID.randomUUID();
        StorageExternalAccount account = new StorageExternalAccount();
        account.setId(accountId);
        account.setProvider("S3");
        account.setStatus(ExternalStorageStatus.ACTIVE.getValue());
        account.setEncryptedCredentials("enc");

        when(credentialService.decryptToJson("enc")).thenReturn("""
                {
                  "endpoint": "https://s3.example.com",
                  "access_key_id": "ak",
                  "secret_access_key": "sk",
                  "bucket": "bad..bucket"
                }
                """);

        BusinessException exception = assertThrows(
                BusinessException.class,
                () -> resolver.resolveObjectTarget(account, "movies/dune.mkv")
        );
        assertEquals(ErrorCode.FILE_PATH_INVALID, exception.errorCode());
    }

    @Test
    void virtualHostedModeRejectsEndpointAlreadyPrefixedWithBucketName() {
        UUID accountId = UUID.randomUUID();
        StorageExternalAccount account = new StorageExternalAccount();
        account.setId(accountId);
        account.setProvider("S3");
        account.setStatus(ExternalStorageStatus.ACTIVE.getValue());
        account.setEncryptedCredentials("enc");

        when(credentialService.decryptToJson("enc")).thenReturn("""
                {
                  "endpoint": "https://my-media-bucket.oss-cn-hangzhou.aliyuncs.com",
                  "region": "oss-cn-hangzhou",
                  "access_key_id": "ak",
                  "secret_access_key": "sk",
                  "bucket": "my-media-bucket"
                }
                """);

        BusinessException exception = assertThrows(
                BusinessException.class,
                () -> resolver.resolveObjectTarget(account, "movies/dune.mkv")
        );
        assertEquals(ErrorCode.CONFIG_VALUE_INVALID, exception.errorCode());
        assertTrue(exception.getMessage().contains("不含桶名的地域端点"));
        verify(endpointGuard, never()).validateEndpointUri(anyString());
    }
}
