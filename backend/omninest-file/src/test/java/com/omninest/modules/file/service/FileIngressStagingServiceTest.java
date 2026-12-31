package com.omninest.modules.file.service;

import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.common.processing.TempStagingPort;
import com.omninest.common.storage.ObjectStorageBuckets;
import com.omninest.common.storage.ObjectStorageClient;
import com.omninest.common.storage.ObjectStorageKey;
import com.omninest.modules.file.repository.FileIngressItemRepository;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;

/**
 * 隔离暂存服务回归测试。
 *
 * @author OmniNest
 */
class FileIngressStagingServiceTest {

    @Test
    void stageDeletesQuarantineObjectWhenIngressOpenFails() throws Exception {
        ObjectStorageClient objectStorageClient = mock(ObjectStorageClient.class);
        ObjectStorageBuckets buckets = mock(ObjectStorageBuckets.class);
        when(buckets.quarantine()).thenReturn("quarantine");
        FileIngressLifecycleService lifecycleService = mock(FileIngressLifecycleService.class);
        FileIngressSafetyService safetyService = mock(FileIngressSafetyService.class);
        FileIngressItemRepository repository = mock(FileIngressItemRepository.class);
        TempStagingPort tempStagingPort = mock(TempStagingPort.class);

        when(lifecycleService.open(any())).thenThrow(new IllegalStateException("db down"));

        FileIngressStagingService service = new FileIngressStagingService(
                objectStorageClient, buckets, lifecycleService, safetyService, repository, tempStagingPort);

        Path stagingFile = Files.createTempFile("ingress-stage-test-", ".png");
        try {
            Files.write(stagingFile, new byte[]{1, 2, 3, 4});

            assertThatThrownBy(() -> service.stage(
                    UUID.randomUUID(), "BACKDROP", UUID.randomUUID(), "original.png", "image/png", stagingFile))
                    .isInstanceOf(IllegalStateException.class)
                    .hasMessage("db down");

            ArgumentCaptor<ObjectStorageKey> keyCaptor = ArgumentCaptor.forClass(ObjectStorageKey.class);
            verify(objectStorageClient).putObject(keyCaptor.capture(), eq(stagingFile), eq("image/png"));
            verify(objectStorageClient).removeObject(keyCaptor.getValue());
        } finally {
            Files.deleteIfExists(stagingFile);
        }
    }
}
