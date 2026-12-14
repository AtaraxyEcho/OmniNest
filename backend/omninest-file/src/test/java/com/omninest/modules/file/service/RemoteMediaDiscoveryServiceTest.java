package com.omninest.modules.file.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.common.rclone.RcloneGateway;
import com.omninest.common.storage.ExternalS3Gateway;
import com.omninest.modules.file.domain.ExternalStorageStatus;
import com.omninest.modules.file.domain.StorageExternalAccount;
import com.omninest.modules.file.domain.StorageLocation;
import com.omninest.modules.file.dto.LocalMediaDiscoveredFile;
import com.omninest.modules.file.repository.StorageExternalAccountRepository;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

/**
 * {@link RemoteMediaDiscoveryService} 路径相对化回归测试（防 Rclone 前缀翻倍与无默认桶 S3 丢桶名）。
 */
class RemoteMediaDiscoveryServiceTest {

    private StorageExternalAccountRepository externalAccountRepository;
    private ExternalS3ConfigResolver s3ConfigResolver;
    private ExternalS3Gateway externalS3Gateway;
    private ExternalStorageService externalStorageService;
    private RcloneContentProvider rcloneContentProvider;
    private RcloneGateway rcloneGateway;
    private LocalMediaRuntimeConfigService runtimeConfigService;
    private RemoteMediaDiscoveryService service;

    @BeforeEach
    void setUp() {
        externalAccountRepository = mock(StorageExternalAccountRepository.class);
        s3ConfigResolver = mock(ExternalS3ConfigResolver.class);
        externalS3Gateway = mock(ExternalS3Gateway.class);
        externalStorageService = mock(ExternalStorageService.class);
        rcloneContentProvider = mock(RcloneContentProvider.class);
        rcloneGateway = mock(RcloneGateway.class);
        runtimeConfigService = mock(LocalMediaRuntimeConfigService.class);
        when(runtimeConfigService.maxFilesPerScan()).thenReturn(1000);

        service = new RemoteMediaDiscoveryService(
                externalAccountRepository,
                s3ConfigResolver,
                externalS3Gateway,
                externalStorageService,
                rcloneContentProvider,
                rcloneGateway,
                runtimeConfigService
        );
    }

    @Test
    void discoverRcloneDoesNotDoubleLocationRootPrefix() {
        UUID accountId = UUID.randomUUID();
        StorageExternalAccount account = new StorageExternalAccount();
        account.setId(accountId);
        account.setStatus(ExternalStorageStatus.ACTIVE.getValue());
        account.setProvider("WEBDAV");

        StorageLocation location = new StorageLocation();
        location.setProviderType(RcloneContentProvider.PROVIDER_TYPE);
        location.setExternalAccountId(accountId);
        location.setRelativeRoot("Media");

        when(externalAccountRepository.findById(accountId)).thenReturn(Optional.of(account));
        when(externalStorageService.toRemoteName(account)).thenReturn("omni-acc");
        when(rcloneGateway.listDirectoryRecursive("omni-acc:Media/Movies", "", false)).thenReturn(List.of(
                new RcloneGateway.DirectoryEntry(
                        "Film.mkv",
                        "Action/Film.mkv",
                        false,
                        1024L,
                        Instant.parse("2026-01-01T00:00:00Z"),
                        "video/x-matroska",
                        "hash-1",
                        Map.of()
                )
        ));

        List<LocalMediaDiscoveredFile> discovered = new ArrayList<>();
        service.discover(location, "Movies", discovered::add);

        verify(rcloneGateway).listDirectoryRecursive("omni-acc:Media/Movies", "", false);
        assertEquals(1, discovered.size());
        assertEquals("Movies/Action/Film.mkv", discovered.getFirst().relativePath());
    }

    @Test
    void discoverS3PreservesBucketSegmentWhenAccountHasNoDefaultBucketAndLocationIsRoot() {
        UUID accountId = UUID.randomUUID();
        StorageExternalAccount account = new StorageExternalAccount();
        account.setId(accountId);
        account.setStatus(ExternalStorageStatus.ACTIVE.getValue());
        account.setProvider("S3");

        StorageLocation location = new StorageLocation();
        location.setProviderType(S3ExternalContentProvider.PROVIDER_TYPE);
        location.setExternalAccountId(accountId);
        location.setRelativeRoot(".");

        ExternalS3Gateway.ExternalS3Config config = new ExternalS3Gateway.ExternalS3Config(
                accountId,
                "fp",
                "https://s3.example.com",
                "us-east-1",
                "media-bucket",
                "ak",
                "sk",
                true
        );
        when(s3ConfigResolver.requireActiveS3Account(accountId)).thenReturn(account);
        when(s3ConfigResolver.resolvePrefixTarget(account, "media-bucket/Movies")).thenReturn(
                new ExternalS3ConfigResolver.ResolvedS3Prefix(config, "Movies/", false)
        );
        when(s3ConfigResolver.resolvePrefixTarget(account, "")).thenReturn(
                new ExternalS3ConfigResolver.ResolvedS3Prefix(null, "", true)
        );
        when(externalS3Gateway.listObjects(eq(config), eq("Movies/"), isNull(), isNull(), anyInt())).thenReturn(
                new ExternalS3Gateway.ExternalS3ListPage(
                        List.of(new ExternalS3Gateway.ExternalS3ObjectMeta(
                                "Movies/Dune.mp4",
                                2048L,
                                Instant.parse("2026-01-01T00:00:00Z"),
                                "etag-dune",
                                "video/mp4"
                        )),
                        List.of(),
                        null,
                        false
                )
        );

        List<LocalMediaDiscoveredFile> discovered = new ArrayList<>();
        service.discover(location, "media-bucket/Movies", discovered::add);

        assertEquals(1, discovered.size());
        assertEquals("media-bucket/Movies/Dune.mp4", discovered.getFirst().relativePath());
    }
}
