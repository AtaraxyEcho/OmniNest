package com.omninest.modules.file.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.security.MalwareScanGateway.Status;
import com.omninest.common.storage.ObjectStorageBuckets;
import com.omninest.common.storage.ObjectStorageClient;
import com.omninest.common.storage.ObjectStorageKey;
import com.omninest.modules.file.domain.FileNode;
import com.omninest.modules.file.domain.FileObject;
import com.omninest.modules.file.domain.NodeType;
import com.omninest.modules.file.domain.SourceType;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.file.dto.FileContentStream;
import com.omninest.modules.file.repository.FileContentRefRepository;
import com.omninest.modules.file.repository.FileNodeRepository;
import com.omninest.modules.file.repository.FileObjectRepository;
import com.omninest.modules.file.service.FileIngressSafetyService.InspectionResult;
import com.omninest.modules.quota.service.StorageQuotaService;
import java.io.ByteArrayInputStream;
import java.nio.charset.StandardCharsets;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.SimpleTransactionStatus;

/**
 * 外部引用晋升服务隔离扫描与配额上限护栏测试。
 *
 * @author OmniNest
 */
class FileExternalPromotionServiceTest {

    private static final UUID TASK_ID = UUID.fromString("10000000-0000-0000-0000-000000000010");
    private static final UUID OWNER_ID = UUID.fromString("10000000-0000-0000-0000-000000000011");
    private static final UUID NODE_ID = UUID.fromString("10000000-0000-0000-0000-000000000012");

    private final FileNodeRepository fileNodeRepository = mock(FileNodeRepository.class);
    private final FileObjectRepository fileObjectRepository = mock(FileObjectRepository.class);
    private final FileContentRefRepository contentRefRepository = mock(FileContentRefRepository.class);
    private final FileContentAccessService fileContentAccessService = mock(FileContentAccessService.class);
    private final ObjectStorageBuckets objectStorageBuckets = mock(ObjectStorageBuckets.class);
    private final ObjectStorageClient objectStorageClient = mock(ObjectStorageClient.class);
    private final StorageQuotaService storageQuotaService = mock(StorageQuotaService.class);
    private final PlatformTransactionManager transactionManager = mock(PlatformTransactionManager.class);
    private final FileIngressSafetyService ingressSafetyService = mock(FileIngressSafetyService.class);

    private FileExternalPromotionService service;

    @BeforeEach
    void setUp() {
        when(objectStorageBuckets.quarantine()).thenReturn("file-quarantine");
        when(objectStorageBuckets.userFiles()).thenReturn("user-files");
        when(transactionManager.getTransaction(any())).thenReturn(new SimpleTransactionStatus());
        when(fileObjectRepository.save(any(FileObject.class))).thenAnswer(inv -> inv.getArgument(0));
        when(fileNodeRepository.save(any(FileNode.class))).thenAnswer(inv -> inv.getArgument(0));
        service = new FileExternalPromotionService(
                fileNodeRepository,
                fileObjectRepository,
                contentRefRepository,
                fileContentAccessService,
                objectStorageBuckets,
                objectStorageClient,
                storageQuotaService,
                transactionManager,
                ingressSafetyService
        );
    }

    @Test
    void copyToPersonalDriveRoutesThroughQuarantineAndClamAvBeforeUserFiles() {
        byte[] payload = "safe-video-bytes".getBytes(StandardCharsets.UTF_8);
        FileNode source = externalNode(payload.length);
        when(fileNodeRepository.findByIdAndDeletedFalse(NODE_ID)).thenReturn(Optional.of(source));
        when(fileContentAccessService.open(source)).thenReturn(new FileContentStream(
                new ByteArrayInputStream(payload), "movie.mp4", payload.length, "video/mp4"));
        when(ingressSafetyService.inspect(
                any(ObjectStorageKey.class), eq((long) payload.length), eq("movie.mp4"),
                eq("EXTERNAL_PROMOTE"), eq(TASK_ID)))
                .thenReturn(new InspectionResult(
                        Status.CLEAN, "clean", "a".repeat(64), payload.length, "video/mp4", "\"etag-1\""));

        FileExternalPromotionService.PromotionResult result =
                service.copyToPersonalDrive(TASK_ID, OWNER_ID, NODE_ID, null);

        assertThat(result.mode()).isEqualTo("PERSONAL_COPY");
        assertThat(result.sizeBytes()).isEqualTo(payload.length);
        ArgumentCaptor<ObjectStorageKey> putKey = ArgumentCaptor.forClass(ObjectStorageKey.class);
        verify(objectStorageClient).putObject(putKey.capture(), any(), eq((long) payload.length), eq("video/mp4"));
        assertThat(putKey.getValue().bucket()).isEqualTo("file-quarantine");
        verify(objectStorageClient).copyObject(
                eq(putKey.getValue()),
                any(ObjectStorageKey.class),
                eq("video/mp4"),
                eq("\"etag-1\""));
        verify(objectStorageClient).removeObject(putKey.getValue());
        verify(storageQuotaService).settleReservation("EXTERNAL_MEDIA_PROMOTE", TASK_ID, payload.length);
    }

    @Test
    void promoteInPlaceRejectsStreamExceedingReservedQuotaCap() {
        byte[] oversizePayload = "12345678901234567890".getBytes(StandardCharsets.UTF_8);
        FileNode source = externalNode(10L);
        when(fileNodeRepository.findByIdAndDeletedFalse(NODE_ID)).thenReturn(Optional.of(source));
        when(fileContentAccessService.open(source)).thenReturn(new FileContentStream(
                new ByteArrayInputStream(oversizePayload), "movie.mp4", -1L, "video/mp4"));

        assertThatThrownBy(() -> service.promoteInPlace(TASK_ID, OWNER_ID, NODE_ID, null))
                .isInstanceOf(BusinessException.class)
                .extracting(ex -> ((BusinessException) ex).errorCode())
                .isEqualTo(ErrorCode.FILE_QUOTA_EXCEEDED);

        verify(objectStorageClient, never()).putObject(any(), any(), anyLong(), any());
        verify(objectStorageClient, never()).copyObject(any(), any(), any(), any());
        verify(storageQuotaService).releaseReservation("EXTERNAL_MEDIA_PROMOTE", TASK_ID);
    }

    private FileNode externalNode(long sizeBytes) {
        FileNode node = new FileNode();
        node.setId(NODE_ID);
        node.setOwnerUserId(OWNER_ID);
        node.setNodeType(NodeType.FILE.getValue());
        node.setSourceType(SourceType.EXTERNAL.getValue());
        node.setSpaceType(SpaceType.PERSONAL);
        node.setName("movie.mp4");
        node.setMimeType("video/mp4");
        node.setSizeBytes(sizeBytes);
        return node;
    }
}
