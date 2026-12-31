package com.omninest.modules.backdrop.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyBoolean;
import static org.mockito.ArgumentMatchers.anyMap;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.modules.backdrop.domain.BackdropAsset;
import com.omninest.modules.backdrop.domain.BackdropAssetStatus;
import com.omninest.modules.backdrop.event.BackdropSecurityScanRequestedEvent;
import com.omninest.modules.backdrop.repository.BackdropAssetRepository;
import com.omninest.modules.file.service.FileIngressLifecycleService;
import com.omninest.modules.file.service.FileIngressStagingService;
import com.omninest.modules.notification.port.NotificationPublisher;
import com.omninest.modules.quota.service.StorageQuotaService;
import com.omninest.modules.task.service.FailureResolution;
import com.omninest.modules.task.service.TaskDispatchService;
import com.omninest.modules.task.service.TaskRecordService;
import java.time.Instant;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

/**
 * 背景素材安全扫描重试与死信收敛服务测试。
 *
 * @author OmniNest
 */
class BackdropScanRetryServiceTest {

    private static final UUID OWNER_ID = UUID.fromString("11111111-1111-1111-1111-111111111111");

    private TaskRecordService taskRecordService;
    private TaskDispatchService taskDispatchService;
    private FileIngressLifecycleService ingressLifecycleService;
    private FileIngressStagingService ingressStagingService;
    private BackdropAssetRepository backdropAssetRepository;
    private StorageQuotaService storageQuotaService;
    private NotificationPublisher notificationPublisher;
    private BackdropScanRetryService service;

    @BeforeEach
    void setUp() {
        taskRecordService = mock(TaskRecordService.class);
        taskDispatchService = mock(TaskDispatchService.class);
        ingressLifecycleService = mock(FileIngressLifecycleService.class);
        ingressStagingService = mock(FileIngressStagingService.class);
        backdropAssetRepository = mock(BackdropAssetRepository.class);
        storageQuotaService = mock(StorageQuotaService.class);
        notificationPublisher = mock(NotificationPublisher.class);
        service = new BackdropScanRetryService(
                taskRecordService,
                taskDispatchService,
                ingressLifecycleService,
                ingressStagingService,
                backdropAssetRepository,
                storageQuotaService,
                notificationPublisher
        );
    }

    @Test
    void deletedAssetDuringScanCancelsTaskWithoutSendingFailureNotification() {
        UUID taskId = UUID.randomUUID();
        UUID assetId = UUID.randomUUID();
        UUID ingressId = UUID.randomUUID();
        BackdropSecurityScanRequestedEvent event = new BackdropSecurityScanRequestedEvent(
                taskId, OWNER_ID, assetId, ingressId, "original.png");

        service.handleFailure(event, new BusinessException(ErrorCode.BACKDROP_NOT_FOUND, "背景素材不存在"));

        verify(taskRecordService).markCancelled(taskId);
        verify(ingressLifecycleService).markFailed(eq(ingressId), eq(false), eq("BACKDROP_DELETED"), anyString());
        verify(ingressStagingService).releaseObject(ingressId);
        verify(notificationPublisher, never()).notifyOrLog(any(), anyString(), anyString(), anyString(), anyMap());
        verify(taskDispatchService, never()).enqueueAt(any(), anyString(), anyString(), any(), any());
    }

    @Test
    void deletedAssetToleratesMissingTaskAndStillCleansStaging() {
        UUID taskId = UUID.randomUUID();
        UUID assetId = UUID.randomUUID();
        UUID ingressId = UUID.randomUUID();
        BackdropSecurityScanRequestedEvent event = new BackdropSecurityScanRequestedEvent(
                taskId, OWNER_ID, assetId, ingressId, "original.png");
        doThrow(new BusinessException(ErrorCode.TASK_NOT_FOUND, "任务不存在"))
                .when(taskRecordService).markCancelled(taskId);

        service.handleFailure(event, new BusinessException(ErrorCode.BACKDROP_NOT_FOUND, "背景素材不存在"));

        verify(ingressLifecycleService).markFailed(eq(ingressId), eq(false), eq("BACKDROP_DELETED"), anyString());
        verify(ingressStagingService).releaseObject(ingressId);
    }

    @Test
    void alreadyReadyAssetDoesNotSendFalseFailureNotification() {
        UUID taskId = UUID.randomUUID();
        UUID assetId = UUID.randomUUID();
        UUID ingressId = UUID.randomUUID();
        BackdropSecurityScanRequestedEvent event = new BackdropSecurityScanRequestedEvent(
                taskId, OWNER_ID, assetId, ingressId, "original.png");
        BackdropAsset ready = new BackdropAsset();
        ready.setId(assetId);
        ready.setOwnerUserId(OWNER_ID);
        ready.setTitle("already-ready");
        ready.setStatus(BackdropAssetStatus.READY);

        when(taskRecordService.markDeadLetter(eq(taskId), anyString(), any())).thenReturn(true);
        when(backdropAssetRepository.findById(assetId)).thenReturn(Optional.of(ready));

        service.handleFailure(event, new BusinessException(ErrorCode.BACKDROP_SCAN_FAILED, "已终态"));

        verify(notificationPublisher, never()).notifyOrLog(any(), anyString(), anyString(), anyString(), anyMap());
        verify(storageQuotaService, never()).releaseReservation(anyString(), any());
    }

    @Test
    void fileSizeExceededEntersDlqPreservesSpecificFailReasonAndToleratesMissingIngressRow() {
        UUID taskId = UUID.randomUUID();
        UUID assetId = UUID.randomUUID();
        UUID ingressId = UUID.randomUUID();
        BackdropSecurityScanRequestedEvent event = new BackdropSecurityScanRequestedEvent(
                taskId, OWNER_ID, assetId, ingressId, "original.png");
        BackdropAsset asset = new BackdropAsset();
        asset.setId(assetId);
        asset.setOwnerUserId(OWNER_ID);
        asset.setTitle("huge");
        asset.setStatus(BackdropAssetStatus.PROCESSING);

        when(taskRecordService.markDeadLetter(eq(taskId), anyString(), any())).thenReturn(true);
        when(backdropAssetRepository.findById(assetId)).thenReturn(Optional.of(asset));
        doThrow(new IllegalStateException("文件入库记录不存在"))
                .when(ingressLifecycleService).markFailed(eq(ingressId), anyBoolean(), anyString(), anyString());

        service.handleFailure(event, new BusinessException(ErrorCode.FILE_SIZE_EXCEEDED, "图片分辨率超过壁纸上限"));

        assertThat(asset.getStatus()).isEqualTo(BackdropAssetStatus.FAILED);
        assertThat(asset.getFailReason()).isEqualTo("图片分辨率超过壁纸上限");
        verify(storageQuotaService).releaseReservation("BACKDROP_UPLOAD", assetId);
        verify(notificationPublisher).notifyOrLog(
                eq(OWNER_ID), eq("SECURITY_SCAN_FAILED"), anyString(), anyString(), anyMap());
    }

    @Test
    void alreadyFailedAssetDoesNotSendDuplicateFailureNotification() {
        UUID taskId = UUID.randomUUID();
        UUID assetId = UUID.randomUUID();
        UUID ingressId = UUID.randomUUID();
        BackdropSecurityScanRequestedEvent event = new BackdropSecurityScanRequestedEvent(
                taskId, OWNER_ID, assetId, ingressId, "original.png");
        BackdropAsset alreadyFailed = new BackdropAsset();
        alreadyFailed.setId(assetId);
        alreadyFailed.setOwnerUserId(OWNER_ID);
        alreadyFailed.setTitle("already-failed");
        alreadyFailed.setStatus(BackdropAssetStatus.FAILED);
        alreadyFailed.setFailReason("原始对象缺失，对账标记");

        when(taskRecordService.markDeadLetter(eq(taskId), anyString(), any())).thenReturn(true);
        when(backdropAssetRepository.findById(assetId)).thenReturn(Optional.of(alreadyFailed));

        service.handleFailure(event, new BusinessException(ErrorCode.BACKDROP_SCAN_FAILED, "已终态"));

        verify(notificationPublisher, never()).notifyOrLog(any(), anyString(), anyString(), anyString(), anyMap());
        verify(storageQuotaService, never()).releaseReservation(anyString(), any());
    }

    @Test
    void transientFailureSkippedWhenTaskAlreadyTerminalStillCleansStaging() {
        UUID taskId = UUID.randomUUID();
        UUID assetId = UUID.randomUUID();
        UUID ingressId = UUID.randomUUID();
        BackdropSecurityScanRequestedEvent event = new BackdropSecurityScanRequestedEvent(
                taskId, OWNER_ID, assetId, ingressId, "original.mp4");

        when(taskRecordService.resolveFailure(eq(taskId), anyString(), any(), any(Instant.class)))
                .thenReturn(FailureResolution.ignored());

        service.handleFailure(event, new IllegalStateException("transient timeout"));

        verify(ingressLifecycleService).markFailed(eq(ingressId), eq(false), eq("BACKDROP_TASK_STALE"), anyString());
        verify(ingressStagingService).releaseObject(ingressId);
        verify(taskDispatchService, never()).enqueueAt(any(), anyString(), anyString(), any(), any());
        verify(notificationPublisher, never()).notifyOrLog(any(), anyString(), anyString(), anyString(), anyMap());
    }
}
