package com.omninest.worker.photos;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.error.StackSummaries;
import com.omninest.common.messaging.QueueNames;
import com.omninest.modules.photos.event.PhotoGeoImportEvent;
import com.omninest.modules.photos.service.GeoDatasetService;
import com.omninest.modules.task.service.FailureResolution;
import com.omninest.modules.task.service.StaleTaskRecovery;
import com.omninest.modules.task.service.TaskDispatchService;
import com.omninest.modules.task.service.TaskRecordService;
import com.omninest.worker.support.DomainTaskFailureConverger;
import java.time.Instant;
import java.util.UUID;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * 照片 GeoNames 导入任务的失败重试与心跳恢复服务。
 * 阶段状态保存在任务 phase 中，重试从失败阶段继续；延迟重投通过任务 Outbox 发布。
 *
 * @author OmniNest
 */
@Slf4j
@Service
public class PhotoGeoImportRetryService {

    private final TaskRecordService taskRecordService;
    private final TaskDispatchService taskDispatchService;
    private final DomainTaskFailureConverger domainFailureConverger;

    @Autowired
    public PhotoGeoImportRetryService(
            TaskRecordService taskRecordService,
            TaskDispatchService taskDispatchService,
            DomainTaskFailureConverger domainFailureConverger
    ) {
        this.taskRecordService = taskRecordService;
        this.taskDispatchService = taskDispatchService;
        this.domainFailureConverger = domainFailureConverger;
    }

    /** 兼容旧单测的双参构造。 */
    PhotoGeoImportRetryService(
            TaskRecordService taskRecordService,
            TaskDispatchService taskDispatchService
    ) {
        this(taskRecordService, taskDispatchService, null);
    }

    /**
     * 处理 GeoNames 导入任务失败。
     *
     * @param event 原任务事件
     * @param exception 执行异常
     */
    @Transactional(rollbackFor = Exception.class)
    public void handleImportFailure(PhotoGeoImportEvent event, Throwable exception) {
        handleFailure(event.taskId(), exception, () -> rebuildImportEvent(event.taskId()));
    }

    /**
     * 恢复心跳超时的 GeoNames 导入任务。
     *
     * @param taskId 任务 ID
     * @param heartbeatCutoff 心跳截止时间
     */
    @Transactional(rollbackFor = Exception.class)
    public void recoverStaleTask(UUID taskId, Instant heartbeatCutoff) {
        StaleTaskRecovery recovery = taskRecordService.recoverStaleTask(
                taskId,
                GeoDatasetService.TASK_TYPE_IMPORT,
                heartbeatCutoff,
                Instant.now(),
                "WORKER_HEARTBEAT_TIMEOUT"
        );
        if (!recovery.recovered()) {
            return;
        }
        if (recovery.deadLetter()) {
            convergeDomainFailure(taskId, "WORKER_HEARTBEAT_TIMEOUT");
            return;
        }
        PhotoGeoImportEvent event;
        try {
            event = rebuildImportEvent(taskId);
        } catch (RuntimeException exception) {
            if (taskRecordService.markDeadLetter(taskId, "INVALID_TASK_PAYLOAD", StackSummaries.summarize(exception))) {
                convergeDomainFailure(taskId, "INVALID_TASK_PAYLOAD");
            }
            log.error("GeoNames 导入任务载荷畸形，转入死信: taskId={}", taskId, exception);
            return;
        }
        taskDispatchService.enqueueAt(
                taskId,
                QueueNames.TASK_EXCHANGE,
                QueueNames.PHOTO_GEO_IMPORT_ROUTING_KEY,
                event,
                recovery.nextRetryAt()
        );
    }

    private void handleFailure(UUID taskId, Throwable exception, EventSupplier eventSupplier) {
        String errorSummary = errorSummary(exception);
        String stackSummary = StackSummaries.summarize(exception);
        if (isNonRetryable(exception)) {
            if (taskRecordService.markDeadLetter(taskId, errorSummary, stackSummary)) {
                convergeDomainFailure(taskId, errorSummary);
                log.warn("GeoNames 任务因业务错误进入死信终态: taskId={}, errorType={}", taskId, errorSummary);
            }
            return;
        }
        FailureResolution resolution = taskRecordService.resolveFailure(
                taskId,
                errorSummary,
                stackSummary,
                Instant.now()
        );
        if (!resolution.resolved()) {
            log.info("GeoNames 任务已终态或不存在，跳过失败裁决: taskId={}, errorType={}", taskId, errorSummary);
            return;
        }
        if (resolution.deadLetter()) {
            convergeDomainFailure(taskId, errorSummary);
            log.error("GeoNames 任务达到最大重试次数并进入死信: taskId={}, retryCount={}, errorType={}",
                    taskId, resolution.retryCount(), errorSummary);
            return;
        }
        taskDispatchService.enqueueAt(
                taskId,
                QueueNames.TASK_EXCHANGE,
                QueueNames.PHOTO_GEO_IMPORT_ROUTING_KEY,
                eventSupplier.get(),
                resolution.nextRetryAt()
        );
        log.warn("GeoNames 任务等待重试: taskId={}, retryCount={}, nextRetryAt={}, errorType={}",
                taskId, resolution.retryCount(), resolution.nextRetryAt(), errorSummary);
    }

    private void convergeDomainFailure(UUID taskId, String reason) {
        if (domainFailureConverger != null) {
            domainFailureConverger.converge(GeoDatasetService.TASK_TYPE_IMPORT, taskId, reason);
        }
    }

    private PhotoGeoImportEvent rebuildImportEvent(UUID taskId) {
        var payload = taskRecordService.taskPayload(taskId);
        UUID datasetId = parseUuid(payload.get("datasetId"));
        if (datasetId == null) {
            throw new IllegalArgumentException("导入任务载荷缺少 datasetId");
        }
        return new PhotoGeoImportEvent(
                taskId,
                datasetId,
                string(payload.get("datasetVersion")),
                string(payload.get("dumpDate"))
        );
    }

    private boolean isNonRetryable(Throwable exception) {
        if (!(exception instanceof BusinessException businessException)) {
            return false;
        }
        return switch (businessException.errorCode()) {
            case PARAM_ERROR, VALIDATION_FAILED, NOT_FOUND, TASK_NOT_FOUND, FORBIDDEN -> true;
            default -> false;
        };
    }

    private String errorSummary(Throwable exception) {
        return exception instanceof BusinessException businessException
                ? businessException.errorCode().name()
                : exception.getClass().getSimpleName();
    }

    private UUID parseUuid(Object value) {
        try {
            return value == null ? null : UUID.fromString(String.valueOf(value));
        } catch (IllegalArgumentException ex) {
            return null;
        }
    }

    private String string(Object value) {
        return value == null ? null : String.valueOf(value);
    }

    /** 延迟重投事件的惰性构建器：仅在确定重试时才读取任务载荷。 */
    @FunctionalInterface
    private interface EventSupplier {

        /**
         * @return 重投事件
         */
        Object get();
    }
}
