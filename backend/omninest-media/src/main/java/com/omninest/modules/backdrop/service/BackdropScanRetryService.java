package com.omninest.modules.backdrop.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.json.JsonSupport;
import com.omninest.common.error.StackSummaries;
import com.omninest.common.messaging.QueueNames;
import com.omninest.modules.backdrop.domain.BackdropAsset;
import com.omninest.modules.backdrop.domain.BackdropAssetStatus;
import com.omninest.modules.backdrop.event.BackdropSecurityScanRequestedEvent;
import com.omninest.modules.backdrop.repository.BackdropAssetRepository;
import com.omninest.modules.file.service.FileIngressLifecycleService;
import com.omninest.modules.file.service.FileIngressRejectedException;
import com.omninest.modules.file.service.FileIngressStagingService;
import com.omninest.modules.notification.port.NotificationPublisher;
import com.omninest.modules.quota.service.StorageQuotaService;
import com.omninest.modules.task.domain.TaskRecord;
import com.omninest.modules.task.service.FailureResolution;
import com.omninest.modules.task.service.StaleTaskRecovery;
import com.omninest.modules.task.service.TaskDispatchService;
import com.omninest.modules.task.service.TaskRecordService;
import java.io.UncheckedIOException;
import java.time.Instant;
import java.util.Map;
import tools.jackson.core.type.TypeReference;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/**
 * 背景素材安全扫描失败和退避重试协调服务。
 * 终态拒绝立即进入死信；基础设施类失败按 1/5/15 分钟退避重试，超过上限进入死信。
 * 终态时素材标记 FAILED、释放配额预留并通知用户。
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class BackdropScanRetryService {
    private static final int FAIL_REASON_MAX_LENGTH = 200;

    private final TaskRecordService taskRecordService;
    private final TaskDispatchService taskDispatchService;
    private final FileIngressLifecycleService ingressLifecycleService;
    private final FileIngressStagingService ingressStagingService;
    private final BackdropAssetRepository backdropAssetRepository;
    private final StorageQuotaService storageQuotaService;
    private final NotificationPublisher notificationPublisher;

    /**
     * 持久化失败状态并决定重试或进入死信终态。
     *
     * @param event 扫描任务消息
     * @param exception 执行异常
     */
    @Transactional(rollbackFor = Exception.class)
    public void handleFailure(BackdropSecurityScanRequestedEvent event, Throwable exception) {
        // 用户在扫描期间删除素材属于正常取消，静默清理暂存对象与入库记录且不向用户推送失败通知。
        if (exception instanceof BusinessException businessException
                && businessException.errorCode() == ErrorCode.BACKDROP_NOT_FOUND) {
            cancelTaskQuietly(event.taskId());
            markIngressFailedQuietly(event.ingressItemId(), "BACKDROP_DELETED", "背景素材已删除");
            releaseStagingObjectAfterCommit(event.ingressItemId());
            log.info("背景素材在安全扫描期间已被删除，取消任务并释放暂存: taskId={}, assetId={}",
                    event.taskId(), event.assetId());
            return;
        }
        String errorSummary = exception.getClass().getSimpleName();
        String detailReason = extractDetailReason(exception);
        if (isTerminalFailure(exception)) {
            boolean marked = taskRecordService.markDeadLetter(
                    event.taskId(), errorSummary, StackSummaries.summarize(exception));
            if (!marked) {
                log.info("背景素材安全扫描任务已处于终态，清理本任务暂存并跳过重复结算: taskId={}", event.taskId());
                cleanupStaleTaskStaging(event);
                return;
            }
            settleTerminal(event, "安全扫描未通过", detailReason);
            log.error("背景素材安全扫描任务终态拒绝进入死信: taskId={}, errorType={}",
                    event.taskId(), errorSummary);
            return;
        }
        // 使用行锁裁决重试或死信，避免与取消/心跳恢复并发时重复投递延迟重试消息。
        FailureResolution resolution = taskRecordService.resolveFailure(
                event.taskId(), errorSummary, StackSummaries.summarize(exception), Instant.now());
        if (!resolution.resolved()) {
            log.info("背景素材安全扫描任务已处于终态或已取消，清理本任务暂存并忽略失败回调: taskId={}", event.taskId());
            cleanupStaleTaskStaging(event);
            return;
        }
        if (resolution.deadLetter()) {
            settleTerminal(event, "安全扫描未通过", detailReason);
            log.error("背景素材安全扫描任务重试耗尽进入死信终态: taskId={}, retryCount={}, errorType={}",
                    event.taskId(), resolution.retryCount(), errorSummary);
            return;
        }
        taskDispatchService.enqueueAt(
                event.taskId(),
                QueueNames.TASK_EXCHANGE,
                QueueNames.BACKDROP_SECURITY_SCAN_ROUTING_KEY,
                event,
                resolution.nextRetryAt()
        );
        log.warn("背景素材安全扫描任务等待重试: taskId={}, retryCount={}, nextRetryAt={}, errorType={}",
                event.taskId(), resolution.retryCount(), resolution.nextRetryAt(), errorSummary);
    }

    /**
     * 恢复心跳超时的背景素材安全扫描任务。
     *
     * @param taskId 任务 ID
     * @param heartbeatCutoff 心跳截止时间
     */
    @Transactional(rollbackFor = Exception.class)
    public void recoverStaleTask(UUID taskId, Instant heartbeatCutoff) {
        StaleTaskRecovery recovery = taskRecordService.recoverStaleTask(
                taskId,
                "BACKDROP_SECURITY_SCAN",
                heartbeatCutoff,
                Instant.now(),
                "WORKER_HEARTBEAT_TIMEOUT"
        );
        if (!recovery.recovered()) {
            return;
        }
        BackdropSecurityScanRequestedEvent event = rebuildEvent(taskId, recovery);
        if (recovery.deadLetter()) {
            settleTerminal(event, "安全扫描执行中断", "安全扫描执行中断");
            log.error("心跳超时的背景素材安全扫描任务进入死信终态: taskId={}, retryCount={}",
                    taskId, recovery.retryCount());
            return;
        }
        taskDispatchService.enqueueAt(
                taskId,
                QueueNames.TASK_EXCHANGE,
                QueueNames.BACKDROP_SECURITY_SCAN_ROUTING_KEY,
                event,
                recovery.nextRetryAt()
        );
        log.warn("心跳超时的背景素材安全扫描任务已重新排队: taskId={}, retryCount={}, nextRetryAt={}",
                taskId, recovery.retryCount(), recovery.nextRetryAt());
    }

    private void settleTerminal(BackdropSecurityScanRequestedEvent event, String title, String reason) {
        markIngressFailedQuietly(event.ingressItemId(), "BACKDROP_SCAN_DLQ", title);
        // 远端暂存对象清理必须移出数据库事务且捕获异常，避免存储短暂故障回滚死信落库与配额释放。
        releaseStagingObjectAfterCommit(event.ingressItemId());
        Optional<String> failedTitle = markAssetFailed(event.assetId(), reason == null ? title : reason);
        // 仅当素材真实从非 READY 态落为 FAILED 时才通知用户，避免已删除或已就绪素材误发失败通知。
        failedTitle.ifPresent(assetName -> notificationPublisher.notifyOrLog(
                event.ownerUserId(),
                "SECURITY_SCAN_FAILED",
                title,
                "背景素材「" + assetName + "」" + title + "，已释放占用量",
                Map.of("assetId", event.assetId().toString())
        ));
    }

    private void cancelTaskQuietly(UUID taskId) {
        try {
            taskRecordService.markCancelled(taskId);
        } catch (BusinessException exception) {
            if (exception.errorCode() != ErrorCode.TASK_NOT_FOUND) {
                throw exception;
            }
            log.info("取消背景扫描任务时任务记录已不存在，跳过: taskId={}", taskId);
        }
    }

    private void markIngressFailedQuietly(UUID ingressItemId, String errorCode, String summary) {
        if (ingressItemId == null) {
            return;
        }
        // 独立 REQUIRES_NEW 事务更新入库项状态；若记录已被保留期清理，
        // 捕获异常防止外层死信事务回滚引发心跳恢复 60 秒死循环。
        try {
            ingressLifecycleService.markFailed(ingressItemId, false, errorCode, summary);
        } catch (RuntimeException exception) {
            log.warn("背景素材入库记录终态写入跳过: ingressItemId={}, errorType={}",
                    ingressItemId, exception.getClass().getSimpleName());
        }
    }

    private void cleanupStaleTaskStaging(BackdropSecurityScanRequestedEvent event) {
        if (event.ingressItemId() == null) {
            return;
        }
        // 任务已处于终态（COMPLETED/CANCELLED/DLQ/DISCARDED），本任务独享的暂存对象不再会被使用；
        // markFailed 内部已保护 AVAILABLE 与 REJECTED 记录不被降级，可直接清理释放隔离桶空间。
        markIngressFailedQuietly(event.ingressItemId(), "BACKDROP_TASK_STALE", "关联扫描任务已终态");
        releaseStagingObjectAfterCommit(event.ingressItemId());
    }

    private String extractDetailReason(Throwable exception) {
        if (exception instanceof BusinessException || exception instanceof FileIngressRejectedException) {
            String message = exception.getMessage();
            if (message != null && !message.isBlank()) {
                return message;
            }
        }
        return null;
    }

    private void runAfterCommit(Runnable action) {
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    action.run();
                }
            });
            return;
        }
        action.run();
    }

    private void releaseStagingObjectAfterCommit(UUID ingressItemId) {
        if (ingressItemId == null) {
            return;
        }
        runAfterCommit(() -> {
            try {
                ingressStagingService.releaseObject(ingressItemId);
            } catch (RuntimeException exception) {
                log.warn("背景素材暂存对象释放失败，交由清道夫兜底回收: ingressItemId={}, errorType={}",
                        ingressItemId, exception.getClass().getSimpleName());
            }
        });
    }

    private Optional<String> markAssetFailed(UUID assetId, String reason) {
        Optional<BackdropAsset> found = backdropAssetRepository.findById(assetId);
        if (found.isEmpty()) {
            return Optional.empty();
        }
        BackdropAsset asset = found.get();
        if (asset.getStatus() == BackdropAssetStatus.READY
                || asset.getStatus() == BackdropAssetStatus.FAILED) {
            // 已 READY 不可回退；已 FAILED（如对账或先前终态已标记）跳过重复写库与重复通知。
            return Optional.empty();
        }
        asset.setStatus(BackdropAssetStatus.FAILED);
        // 保留已写入的精确失败原因（如图片分辨率超限），仅在空白时写入本次原因。
        if (asset.getFailReason() == null || asset.getFailReason().isBlank()) {
            asset.setFailReason(bound(reason));
        }
        backdropAssetRepository.save(asset);
        // 预留释放移至提交后独立执行，避免配额漂移异常回滚死信落库导致恢复调度器死循环。
        runAfterCommit(() -> {
            try {
                storageQuotaService.releaseReservation("BACKDROP_UPLOAD", assetId);
            } catch (RuntimeException exception) {
                log.warn("背景素材死信释放配额预留失败，由过期回收兜底: assetId={}, errorType={}",
                        assetId, exception.getClass().getSimpleName());
            }
        });
        return Optional.of(asset.getTitle() == null || asset.getTitle().isBlank() ? "未知素材" : asset.getTitle());
    }

    private BackdropSecurityScanRequestedEvent rebuildEvent(UUID taskId, StaleTaskRecovery recovery) {
        Map<String, Object> payload = Map.of();
        Optional<TaskRecord> record = taskRecordService.findTaskRecord(taskId);
        if (record.isPresent() && record.get().getPayload() != null) {
            payload = JsonSupport.fromJson(
                    record.get().getPayload(), new TypeReference<Map<String, Object>>() {});
        }
        UUID assetId = parseUuid(payload.get("assetId"));
        return new BackdropSecurityScanRequestedEvent(
                taskId,
                recovery.ownerUserId(),
                assetId == null ? recovery.resourceId() : assetId,
                parseUuid(payload.get("ingressItemId")),
                payload.get("originalFileName") == null ? "" : payload.get("originalFileName").toString()
        );
    }

    private UUID parseUuid(Object raw) {
        if (raw == null) {
            return null;
        }
        String value = raw.toString();
        return value.isBlank() ? null : UUID.fromString(value);
    }

    private String bound(String message) {
        if (message == null || message.isBlank()) {
            return "安全扫描未完成";
        }
        return message.length() <= FAIL_REASON_MAX_LENGTH ? message : message.substring(0, FAIL_REASON_MAX_LENGTH);
    }

    private boolean isTerminalFailure(Throwable exception) {
        if (exception instanceof FileIngressRejectedException
                || exception instanceof UncheckedIOException) {
            return true;
        }
        if (exception instanceof BusinessException businessException) {
            ErrorCode code = businessException.errorCode();
            return code == ErrorCode.BACKDROP_UNSUPPORTED_FORMAT
                    || code == ErrorCode.BACKDROP_FILE_TOO_LARGE
                    || code == ErrorCode.BACKDROP_SCAN_FAILED
                    || code == ErrorCode.FILE_SIZE_EXCEEDED
                    || code == ErrorCode.BACKDROP_NOT_FOUND
                    || code == ErrorCode.PARAM_ERROR;
        }
        return false;
    }
}
