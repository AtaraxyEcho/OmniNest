package com.omninest.modules.file.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatCode;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyBoolean;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.security.MalwareScanGateway.Status;
import com.omninest.common.storage.ObjectStorageClient;
import com.omninest.common.storage.ObjectStorageKey;
import com.omninest.common.sync.UserSyncEventRecorder;
import com.omninest.modules.file.domain.FileIngressItem;
import com.omninest.modules.file.domain.FileIngressStatus;
import com.omninest.modules.file.domain.FileNode;
import com.omninest.modules.file.domain.FileObject;
import com.omninest.modules.file.domain.FileUploadSession;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.file.domain.UploadStatus;
import com.omninest.modules.file.event.FileSecurityScanRequestedEvent;
import com.omninest.modules.file.repository.FileIngressItemRepository;
import com.omninest.modules.file.repository.FileNodeRepository;
import com.omninest.modules.file.repository.FileObjectRepository;
import com.omninest.modules.file.repository.FileUploadSessionRepository;
import com.omninest.modules.file.service.FileIngressSafetyService.InspectionResult;
import com.omninest.modules.notification.port.NotificationPublisher;
import com.omninest.modules.quota.service.StorageQuotaService;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * 文件安全扫描晋升服务测试。
 *
 * @author OmniNest
 */
class FileIngressPromotionServiceTest {
    private static final UUID OWNER_ID = UUID.fromString("00000000-0000-0000-0000-000000000001");
    private static final UUID SESSION_ID = UUID.fromString("00000000-0000-0000-0000-000000000002");
    private static final UUID INGRESS_ID = UUID.fromString("00000000-0000-0000-0000-000000000003");
    private static final String SHA256 = "a".repeat(64);

    private FileIngressItemRepository ingressItemRepository;
    private FileIngressLifecycleService ingressLifecycleService;
    private FileIngressSafetyService ingressSafetyService;
    private FileUploadSessionRepository uploadSessionRepository;
    private FileObjectRepository fileObjectRepository;
    private FileNodeRepository fileNodeRepository;
    private FileVersionService fileVersionService;
    private FileContentChangePublisher fileContentChangePublisher;
    private FilePostProcessingTaskService postProcessingTaskService;
    private StorageQuotaService storageQuotaService;
    private SharedSpaceQuotaService sharedSpaceQuotaService;
    private ObjectStorageClient objectStorageClient;
    private NotificationPublisher notificationPublisher;
    private FileIngressPromotionService service;

    @BeforeEach
    void setUp() {
        ingressItemRepository = mock(FileIngressItemRepository.class);
        ingressLifecycleService = mock(FileIngressLifecycleService.class);
        ingressSafetyService = mock(FileIngressSafetyService.class);
        uploadSessionRepository = mock(FileUploadSessionRepository.class);
        fileObjectRepository = mock(FileObjectRepository.class);
        fileNodeRepository = mock(FileNodeRepository.class);
        fileVersionService = mock(FileVersionService.class);
        postProcessingTaskService = mock(FilePostProcessingTaskService.class);
        fileContentChangePublisher = new FileContentChangePublisher(postProcessingTaskService);
        storageQuotaService = mock(StorageQuotaService.class);
        sharedSpaceQuotaService = mock(SharedSpaceQuotaService.class);
        objectStorageClient = mock(ObjectStorageClient.class);
        UserSyncEventRecorder syncEventRecorder = mock(UserSyncEventRecorder.class);
        notificationPublisher = mock(NotificationPublisher.class);
        TransactionTemplate transactionTemplate =
                new TransactionTemplate(mock(PlatformTransactionManager.class));
        service = new FileIngressPromotionService(
                ingressItemRepository,
                ingressLifecycleService,
                ingressSafetyService,
                uploadSessionRepository,
                fileObjectRepository,
                fileNodeRepository,
                fileVersionService,
                fileContentChangePublisher,
                storageQuotaService,
                sharedSpaceQuotaService,
                objectStorageClient,
                syncEventRecorder,
                notificationPublisher,
                transactionTemplate
        );
        when(objectStorageClient.objectETag(any(ObjectStorageKey.class)))
                .thenReturn(Optional.of("quarantine-etag"));
    }

    @Test
    void processPromotesCleanIngressAndCompletesSession() {
        FileIngressItem item = ingressItem(FileIngressStatus.PENDING_SCAN, null);
        FileUploadSession session = session();
        when(ingressItemRepository.findById(INGRESS_ID)).thenReturn(Optional.of(item));
        when(ingressItemRepository.findByIdForUpdate(INGRESS_ID)).thenReturn(Optional.of(item));
        when(uploadSessionRepository.findForUpdateById(SESSION_ID)).thenReturn(Optional.of(session));
        when(ingressSafetyService.inspect(any(ObjectStorageKey.class), anyLong(), any(), anyString(), any(UUID.class)))
                .thenReturn(new InspectionResult(Status.CLEAN, "文件安全", SHA256));
        stubMarkClean(item);
        when(fileObjectRepository.save(any())).thenAnswer(invocation -> {
            FileObject object = invocation.getArgument(0);
            object.setId(UUID.randomUUID());
            return object;
        });
        when(fileNodeRepository.save(any())).thenAnswer(invocation -> {
            FileNode node = invocation.getArgument(0);
            node.setId(UUID.randomUUID());
            return node;
        });
        when(postProcessingTaskService.enqueueMediaAutoImport(any())).thenReturn(UUID.randomUUID());

        service.process(event(null));

        assertThat(session.getStatus()).isEqualTo("COMPLETED");
        verify(ingressLifecycleService).markScanning(INGRESS_ID);
        verify(ingressLifecycleService).markClean(INGRESS_ID, SHA256, -1L, null);
        verify(ingressLifecycleService).markAvailableWithinTransaction(eq(INGRESS_ID), any(UUID.class));
        // 晋升复制携带服务端核实的 MIME（REPLACE 元数据）
        verify(objectStorageClient).copyObject(any(), any(), eq("application/pdf"));
        verify(objectStorageClient).removeObject(any(ObjectStorageKey.class));
        verify(storageQuotaService).settleReservation("UPLOAD", SESSION_ID, 512L);
        verify(postProcessingTaskService).enqueueMediaAutoImport(any());
        verify(notificationPublisher, never()).notifyOrLog(any(), anyString(), anyString(), anyString(), any());
    }

    @Test
    void processSkipsAlreadyAvailableIngress() {
        FileIngressItem item = ingressItem(FileIngressStatus.AVAILABLE, SHA256);
        when(ingressItemRepository.findById(INGRESS_ID)).thenReturn(Optional.of(item));

        service.process(event(null));

        verify(ingressLifecycleService, never()).markScanning(any());
        verify(ingressSafetyService, never()).inspect(any(), anyLong(), any(), anyString(), any());
    }

    @Test
    void processResumesFromCleanWithoutRescan() {
        FileIngressItem item = ingressItem(FileIngressStatus.CLEAN, SHA256);
        FileUploadSession session = session();
        when(ingressItemRepository.findById(INGRESS_ID)).thenReturn(Optional.of(item));
        when(ingressItemRepository.findByIdForUpdate(INGRESS_ID)).thenReturn(Optional.of(item));
        when(uploadSessionRepository.findForUpdateById(SESSION_ID)).thenReturn(Optional.of(session));
        when(objectStorageClient.objectETag(any(ObjectStorageKey.class))).thenReturn(Optional.empty());
        when(objectStorageClient.objectExists(any(ObjectStorageKey.class))).thenReturn(true);
        when(fileObjectRepository.save(any())).thenAnswer(invocation -> {
            FileObject object = invocation.getArgument(0);
            object.setId(UUID.randomUUID());
            return object;
        });
        when(fileNodeRepository.save(any())).thenAnswer(invocation -> {
            FileNode node = invocation.getArgument(0);
            node.setId(UUID.randomUUID());
            return node;
        });
        when(postProcessingTaskService.enqueueMediaAutoImport(any())).thenReturn(UUID.randomUUID());

        service.process(event(null));

        verify(ingressLifecycleService, never()).markScanning(any());
        verify(ingressSafetyService, never()).inspect(any(), anyLong(), any(), anyString(), any());
        verify(ingressLifecycleService).markAvailableWithinTransaction(eq(INGRESS_ID), any(UUID.class));
        assertThat(session.getStatus()).isEqualTo("COMPLETED");
    }

    @Test
    void processRejectsInfectedFileAndSettlesSession() {
        FileIngressItem item = ingressItem(FileIngressStatus.PENDING_SCAN, null);
        FileUploadSession session = session();
        when(ingressItemRepository.findById(INGRESS_ID)).thenReturn(Optional.of(item));
        when(uploadSessionRepository.findForUpdateById(SESSION_ID)).thenReturn(Optional.of(session));
        when(ingressSafetyService.inspect(any(ObjectStorageKey.class), anyLong(), any(), anyString(), any(UUID.class)))
                .thenReturn(new InspectionResult(Status.INFECTED, "Eicar-Signature FOUND", SHA256));

        assertThatThrownBy(() -> service.process(event(null)))
                .isInstanceOf(FileIngressRejectedException.class);

        verify(ingressLifecycleService).markFailed(eq(INGRESS_ID), eq(true), anyString(), anyString());
        assertThat(session.getStatus()).isEqualTo("REJECTED");
        assertThat(session.getQuotaReservationId()).isNull();
        verify(storageQuotaService).releaseReservation("UPLOAD", SESSION_ID);
        verify(notificationPublisher).notifyOrLog(any(), anyString(), anyString(), anyString(), any());
        verify(objectStorageClient, never()).copyObject(any(), any(), any());
        verify(fileNodeRepository, never()).save(any());
    }

    @Test
    void processRejectsShaMismatch() {
        FileIngressItem item = ingressItem(FileIngressStatus.PENDING_SCAN, null);
        FileUploadSession session = session();
        when(ingressItemRepository.findById(INGRESS_ID)).thenReturn(Optional.of(item));
        when(uploadSessionRepository.findForUpdateById(SESSION_ID)).thenReturn(Optional.of(session));
        when(ingressSafetyService.inspect(any(ObjectStorageKey.class), anyLong(), any(), anyString(), any(UUID.class)))
                .thenReturn(new InspectionResult(Status.CLEAN, "文件安全", SHA256));

        assertThatThrownBy(() -> service.process(event("b".repeat(64))))
                .isInstanceOf(FileIngressRejectedException.class);

        verify(ingressLifecycleService).markFailed(eq(INGRESS_ID), eq(false), anyString(), anyString());
        assertThat(session.getStatus()).isEqualTo("REJECTED");
        verify(objectStorageClient, never()).copyObject(any(), any(), any());
    }

    @Test
    void processRetriesScanErrors() {
        FileIngressItem item = ingressItem(FileIngressStatus.PENDING_SCAN, null);
        when(ingressItemRepository.findById(INGRESS_ID)).thenReturn(Optional.of(item));
        when(ingressSafetyService.inspect(any(ObjectStorageKey.class), anyLong(), any(), anyString(), any(UUID.class)))
                .thenThrow(new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "ClamAV 安全扫描不可用，文件保持隔离"));

        assertThatCode(() -> service.process(event(null)))
                .isInstanceOf(BusinessException.class);

        verify(ingressLifecycleService).markScanning(INGRESS_ID);
        verify(ingressLifecycleService, never()).markFailed(any(), anyBoolean(), anyString(), anyString());
        verify(ingressLifecycleService, never()).markClean(any(), anyString(), anyLong(), any());
        verify(notificationPublisher, never()).notifyOrLog(any(), anyString(), anyString(), anyString(), any());
    }

    @Test
    void processSkipsMissingIngressItem() {
        when(ingressItemRepository.findById(INGRESS_ID)).thenReturn(Optional.empty());

        service.process(event(null));

        verify(ingressLifecycleService, never()).markScanning(any());
        verify(ingressSafetyService, never()).inspect(any(), anyLong(), any(), anyString(), any());
        Mockito.verifyNoInteractions(objectStorageClient);
    }

    private FileSecurityScanRequestedEvent event(String declaredSha256) {
        return new FileSecurityScanRequestedEvent(UUID.randomUUID(), OWNER_ID, INGRESS_ID, null, declaredSha256);
    }

    private FileIngressItem ingressItem(FileIngressStatus status, String sha256) {
        FileIngressItem item = new FileIngressItem();
        item.setId(INGRESS_ID);
        item.setOwnerUserId(OWNER_ID);
        item.setSourceType("UPLOAD");
        item.setUploadSessionId(SESSION_ID);
        item.setQuarantineBucket("file-quarantine");
        item.setQuarantineObjectKey("uploads/1/demo.pdf");
        item.setTargetBucket("user-files");
        item.setTargetObjectKey("users/1/files/demo.pdf");
        item.setTargetParentId(null);
        item.setTargetName("demo.pdf");
        item.setSizeBytes(512L);
        item.setMimeType("application/pdf");
        item.setStatus(status);
        item.setSha256(sha256);
        return item;
    }

    private FileUploadSession session() {
        FileUploadSession session = new FileUploadSession();
        session.setId(SESSION_ID);
        session.setOwnerUserId(OWNER_ID);
        session.setFileName("demo.pdf");
        session.setTotalSizeBytes(512);
        session.setTotalParts(1);
        session.setMimeType("application/pdf");
        session.setStatus(UploadStatus.SCANNING.getValue());
        session.setQuotaReservationId(UUID.fromString("00000000-0000-0000-0000-000000000005"));
        session.setSpaceType(SpaceType.PERSONAL);
        return session;
    }

    @Test
    void processSettlesSharedQuotaInsteadOfPersonalReservationForSharedSession() {
        FileIngressItem item = ingressItem(FileIngressStatus.PENDING_SCAN, null);
        FileUploadSession session = session();
        session.setSpaceType(SpaceType.SHARED);
        session.setQuotaReservationId(null);
        when(ingressItemRepository.findById(INGRESS_ID)).thenReturn(Optional.of(item));
        when(uploadSessionRepository.findForUpdateById(SESSION_ID)).thenReturn(Optional.of(session));
        when(ingressSafetyService.inspect(any(ObjectStorageKey.class), anyLong(), any(), anyString(), any(UUID.class)))
                .thenReturn(new InspectionResult(Status.CLEAN, "文件安全", SHA256));
        stubMarkClean(item);
        when(fileObjectRepository.save(any())).thenAnswer(invocation -> {
            FileObject object = invocation.getArgument(0);
            object.setId(UUID.randomUUID());
            return object;
        });
        when(fileNodeRepository.save(any())).thenAnswer(invocation -> {
            FileNode node = invocation.getArgument(0);
            node.setId(UUID.randomUUID());
            return node;
        });
        when(postProcessingTaskService.enqueueMediaAutoImport(any())).thenReturn(UUID.randomUUID());

        service.process(event(null));

        assertThat(session.getStatus()).isEqualTo("COMPLETED");
        verify(sharedSpaceQuotaService).settleReservation(512L, 512L, 1L);
        verify(storageQuotaService, never()).settleReservation(anyString(), any(UUID.class), anyLong());
        verify(storageQuotaService, never()).incrementUsage(any(UUID.class), anyLong());
    }

    @Test
    void processSettlesSharedVersionWithoutIncreasingFileCount() {
        FileIngressItem item = ingressItem(FileIngressStatus.PENDING_SCAN, null);
        FileUploadSession session = session();
        session.setSpaceType(SpaceType.SHARED);
        session.setQuotaReservationId(null);
        FileNode target = new FileNode();
        target.setId(UUID.randomUUID());
        target.setSpaceType(SpaceType.SHARED);
        target.setOwnerUserId(OWNER_ID);
        target.setNodeType("FILE");
        when(ingressItemRepository.findById(INGRESS_ID)).thenReturn(Optional.of(item));
        when(uploadSessionRepository.findForUpdateById(SESSION_ID)).thenReturn(Optional.of(session));
        when(fileNodeRepository.findByIdAndOwnerUserIdAndDeletedFalse(target.getId(), OWNER_ID))
                .thenReturn(Optional.of(target));
        when(ingressSafetyService.inspect(any(ObjectStorageKey.class), anyLong(), any(), anyString(), any(UUID.class)))
                .thenReturn(new InspectionResult(Status.CLEAN, "文件安全", SHA256));
        stubMarkClean(item);
        FileObject[] savedObject = new FileObject[1];
        when(fileObjectRepository.save(any())).thenAnswer(invocation -> {
            FileObject object = invocation.getArgument(0);
            object.setId(UUID.randomUUID());
            savedObject[0] = object;
            return object;
        });
        when(postProcessingTaskService.enqueueMediaAutoImport(any())).thenReturn(UUID.randomUUID());
        Mockito.doAnswer(invocation -> {
            fileContentChangePublisher.publish(target, savedObject[0], OWNER_ID);
            return null;
        }).when(fileVersionService).saveNewVersion(
                eq(OWNER_ID), eq(target.getId()), any(), eq(512L), eq(null), eq(false));

        service.process(new FileSecurityScanRequestedEvent(
                UUID.randomUUID(), OWNER_ID, INGRESS_ID, target.getId(), null));

        assertThat(session.getStatus()).isEqualTo("COMPLETED");
        // 版本上传只增加新对象字节，fileCount 不得增加，否则每次版本都会虚增一。
        verify(sharedSpaceQuotaService).settleReservation(512L, 512L, 0L);
        // 内容变更只由 saveNewVersion 发布一次，会话结果不得再次发布。
        verify(postProcessingTaskService, times(1)).enqueueMediaAutoImport(any());
    }

    @Test
    void processRejectsUploadLargerThanDeclaredSize() {
        FileIngressItem item = ingressItem(FileIngressStatus.PENDING_SCAN, null);
        FileUploadSession session = session();
        when(ingressItemRepository.findById(INGRESS_ID)).thenReturn(Optional.of(item));
        when(uploadSessionRepository.findForUpdateById(SESSION_ID)).thenReturn(Optional.of(session));
        when(ingressSafetyService.inspect(any(ObjectStorageKey.class), anyLong(), any(), anyString(), any(UUID.class)))
                .thenReturn(new InspectionResult(Status.CLEAN, "文件安全", SHA256, 2048L, null));

        assertThatThrownBy(() -> service.process(event(null)))
                .isInstanceOf(FileIngressRejectedException.class)
                .hasMessageContaining("实际大小");
        assertThat(session.getStatus()).isEqualTo("REJECTED");
        verify(objectStorageClient, never()).copyObject(any(), any(), any());
    }

    @Test
    void processRejectsUndersizedUploadAsIncomplete() {
        FileIngressItem item = ingressItem(FileIngressStatus.PENDING_SCAN, null);
        item.setMimeType("image/png");
        FileUploadSession session = session();
        when(ingressItemRepository.findById(INGRESS_ID)).thenReturn(Optional.of(item));
        when(uploadSessionRepository.findForUpdateById(SESSION_ID)).thenReturn(Optional.of(session));
        when(ingressSafetyService.inspect(any(ObjectStorageKey.class), anyLong(), any(), anyString(), any(UUID.class)))
                .thenReturn(new InspectionResult(Status.CLEAN, "文件安全", SHA256, 256L, "image/jpeg"));

        assertThatThrownBy(() -> service.process(event(null)))
                .isInstanceOf(FileIngressRejectedException.class)
                .hasMessageContaining("上传内容不完整");

        // 截断文件不得被改写为实际小尺寸后晋升；会话与预留必须落到失败终态。
        assertThat(item.getSizeBytes()).isEqualTo(512L);
        assertThat(item.getMimeType()).isEqualTo("image/png");
        verify(ingressLifecycleService, never()).markClean(any(), anyString(), anyLong(), any());
        verify(fileNodeRepository, never()).save(any());
        verify(storageQuotaService).releaseReservation("UPLOAD", SESSION_ID);
        assertThat(session.getStatus()).isEqualTo(UploadStatus.REJECTED.getValue());
    }

    @Test
    void processSettlesSessionWhenPromotionHitsSameNameConflict() {
        FileIngressItem item = ingressItem(FileIngressStatus.PENDING_SCAN, null);
        FileUploadSession session = session();
        when(ingressItemRepository.findById(INGRESS_ID)).thenReturn(Optional.of(item));
        when(uploadSessionRepository.findForUpdateById(SESSION_ID)).thenReturn(Optional.of(session));
        when(ingressSafetyService.inspect(any(ObjectStorageKey.class), anyLong(), any(), anyString(), any(UUID.class)))
                .thenReturn(new InspectionResult(Status.CLEAN, "文件安全", SHA256));
        stubMarkClean(item);
        when(fileObjectRepository.save(any())).thenAnswer(invocation -> {
            FileObject object = invocation.getArgument(0);
            object.setId(UUID.randomUUID());
            return object;
        });
        when(fileNodeRepository
                .existsByOwnerUserIdAndSpaceTypeAndParentIdIsNullAndNameAndDeletedFalse(any(), any(), anyString()))
                .thenReturn(true);

        assertThatThrownBy(() -> service.process(event(null)))
                .isInstanceOf(FileIngressRejectedException.class);

        // 终态与配额释放必须在晋升事务回滚后独立提交，否则会话永久停在 SCANNING。
        verify(ingressLifecycleService).markFailed(
                eq(INGRESS_ID), eq(false), eq(ErrorCode.CONFLICT.name()), anyString());
        assertThat(session.getStatus()).isEqualTo(UploadStatus.REJECTED.getValue());
        assertThat(session.getQuotaReservationId()).isNull();
        verify(storageQuotaService).releaseReservation("UPLOAD", SESSION_ID);
        verify(fileNodeRepository, never()).save(any());
    }

    @Test
    void processRedeliveryAfterCompletedSessionIsIdempotentAndKeepsTargetObject() {
        FileIngressItem item = ingressItem(FileIngressStatus.CLEAN, SHA256);
        FileUploadSession session = session();
        UUID committedNodeId = UUID.randomUUID();
        session.setStatus(UploadStatus.COMPLETED.getValue());
        session.setResultFileNodeId(committedNodeId);
        session.setSpaceType(SpaceType.SHARED);
        session.setSharedQuotaReleased(true);
        when(ingressItemRepository.findById(INGRESS_ID)).thenReturn(Optional.of(item));
        when(ingressItemRepository.findByIdForUpdate(INGRESS_ID)).thenReturn(Optional.of(item));
        when(uploadSessionRepository.findForUpdateById(SESSION_ID)).thenReturn(Optional.of(session));
        when(objectStorageClient.objectETag(any(ObjectStorageKey.class))).thenReturn(Optional.empty());
        when(objectStorageClient.objectExists(any(ObjectStorageKey.class))).thenReturn(true);

        FileIngressPromotionService.PromotionOutcome outcome = service.process(event(null));

        assertThat(outcome.fileNodeId()).isEqualTo(committedNodeId);
        assertThat(session.getStatus()).isEqualTo(UploadStatus.COMPLETED.getValue());
        verify(fileNodeRepository, never()).save(any());
        verify(objectStorageClient, never()).removeObject(any(ObjectStorageKey.class));
        verify(sharedSpaceQuotaService, never()).releaseReservation(anyLong());
    }

    @Test
    void processDoesNotDeleteCommittedTargetObjectWhenCopyFailsOnConcurrentRedelivery() {
        FileIngressItem item = ingressItem(FileIngressStatus.CLEAN, SHA256);
        when(ingressItemRepository.findById(INGRESS_ID)).thenReturn(Optional.of(item));
        when(ingressSafetyService.inspect(any(ObjectStorageKey.class), anyLong(), any(), anyString(), any(UUID.class)))
                .thenReturn(new InspectionResult(Status.CLEAN, "文件安全", SHA256));
        Mockito.doThrow(new IllegalStateException("NoSuchKey"))
                .when(objectStorageClient).copyObject(any(), any(), any());
        when(fileObjectRepository.existsByBucketNameAndObjectKey("user-files", "users/1/files/demo.pdf"))
                .thenReturn(true);

        assertThatThrownBy(() -> service.process(event(null)))
                .isInstanceOf(IllegalStateException.class);

        verify(objectStorageClient, never()).removeObject(any(ObjectStorageKey.class));
    }

    private void stubMarkClean(FileIngressItem item) {
        when(ingressLifecycleService.markClean(any(), anyString(), anyLong(), any()))
                .thenAnswer(invocation -> {
                    long actualSize = invocation.getArgument(2, Long.class);
                    String detectedMime = invocation.getArgument(3);
                    if (actualSize >= 0) {
                        item.setSizeBytes(actualSize);
                    }
                    if (detectedMime != null) {
                        item.setMimeType(detectedMime);
                    }
                    item.setStatus(FileIngressStatus.CLEAN);
                    item.setSha256(invocation.getArgument(1));
                    return item;
                });
    }
}
