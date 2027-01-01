package com.omninest.modules.file.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.error.StackSummaries;
import com.omninest.common.messaging.QueueNames;
import com.omninest.modules.file.event.ExternalImportRequestedEvent;
import com.omninest.modules.file.repository.StorageImportTaskRepository;
import com.omninest.modules.notification.port.NotificationPublisher;
import com.omninest.modules.task.service.FailureResolution;
import com.omninest.modules.task.service.TaskDispatchService;
import com.omninest.modules.task.service.TaskRecordService;
import java.time.Instant;
import java.util.Collections;
import java.util.IdentityHashMap;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/**
 * 外部存储导入的失败分类与标准退避重试。
 *
 * <p>导入是分钟级长任务，rclone 与远端账号的瞬时抖动是常态。此前执行侧把所有异常一律
 * 判成业务终态 FAILED 并确认消息，既绕过了 1/5/15 分钟 ×3 的重试约定，也让断点续传
 * 逻辑（{@code ExternalImportResumeDetector}）没有第二次机会被用到。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class ExternalImportRetryService {

    private final StorageImportTaskRepository importTaskRepository;
    private final TaskRecordService taskRecordService;
    private final TaskDispatchService taskDispatchService;
    private final NotificationPublisher notificationService;
    private final ExternalImportTaskStatusService taskStatusService;

    /**
     * 按异常类型决定终止、延后重投或转入死信。
     *
     * @param event 导入请求事件
     * @param exception 执行异常
     */
    @Transactional(rollbackFor = Exception.class)
    public void handleFailure(ExternalImportRequestedEvent event, Throwable exception) {
        UUID systemTaskId = systemTaskId(event.taskId());
        String errorSummary = errorSummary(exception);
        String stackSummary = StackSummaries.summarize(exception);
        if (!isTransient(exception)) {
            taskRecordService.markFailed(systemTaskId, errorSummary, stackSummary);
            // 业务行必须同步收敛：否则 sys_tasks 已是 FAILED，storage_import_tasks
            // 会永久停在 SCANNING，并一直占着外导配额预占。
            markTaskRowFailed(event.taskId(), errorSummary);
            notifyFailed(event.taskId(), errorSummary);
            log.warn("外部存储导入因业务错误终止: taskId={}, error={}", event.taskId(), errorSummary);
            return;
        }
        // 带行锁原子决策：已取消/已完成/已死信的终态任务返回 resolved=false，严禁再写幽灵 Outbox。
        FailureResolution resolution = taskRecordService.resolveFailure(
                systemTaskId, errorSummary, stackSummary, Instant.now());
        if (!resolution.resolved()) {
            log.info("外部存储导入已处于终态，忽略重复失败回调: taskId={}", event.taskId());
            return;
        }
        if (resolution.deadLetter()) {
            markTaskRowFailed(event.taskId(), errorSummary);
            notifyFailed(event.taskId(), errorSummary);
            log.error("外部存储导入达到最大重试次数并进入死信: taskId={}, retryCount={}, error={}",
                    event.taskId(), resolution.retryCount(), errorSummary);
            return;
        }
        taskDispatchService.enqueueAt(
                systemTaskId,
                QueueNames.TASK_EXCHANGE,
                QueueNames.EXTERNAL_IMPORT_ROUTING_KEY,
                event,
                resolution.nextRetryAt()
        );
        log.warn("外部存储导入等待重试: taskId={}, retryCount={}, nextRetryAt={}, error={}",
                event.taskId(), resolution.retryCount(), resolution.nextRetryAt(), errorSummary);
    }

    /**
     * 判断这次失败是否值得按标准退避再试一次。
     *
     * <p>与媒体库扫描同口径：病毒拒绝、配置非法、路径/体积越界等确定性业务错误直接终态，
     * 避免反复下载扫描并长期锁占外部导入配额；仅网络/依赖瞬时故障允许退避重试。</p>
     */
    static boolean isTransient(Throwable exception) {
        BusinessException businessException = findBusinessError(exception);
        if (businessException != null) {
            ErrorCode code = businessException.errorCode();
            return code != ErrorCode.NOT_FOUND
                    && code != ErrorCode.BAD_REQUEST
                    && code != ErrorCode.PARAM_ERROR
                    && code != ErrorCode.VALIDATION_FAILED
                    && code != ErrorCode.FORBIDDEN
                    && code != ErrorCode.CONFLICT
                    && code != ErrorCode.CONFIG_VALUE_INVALID
                    && code != ErrorCode.FILE_NOT_FOUND
                    && code != ErrorCode.FILE_PATH_INVALID
                    && code != ErrorCode.FILE_SIZE_EXCEEDED
                    && code != ErrorCode.FILE_QUOTA_EXCEEDED
                    && code != ErrorCode.FILE_SECURITY_REJECTED
                    && code != ErrorCode.MEDIA_FORMAT_UNSUPPORTED;
        }
        return true;
    }

    /**
     * 业务表与 {@code sys_tasks} 的关联键：导入任务可能未挂系统任务。
     *
     * <p>与执行侧 {@code systemTaskId} 同一判据，两处不一致会让重试状态写在另一行上，
     * 领取守卫因此永远看不到 RETRY_WAIT。</p>
     */
    private UUID systemTaskId(UUID importTaskId) {
        return importTaskRepository.findById(importTaskId)
                .map(task -> task.getTaskId() == null ? task.getId() : task.getTaskId())
                .orElse(importTaskId);
    }

    /**
     * 死信收口时把业务行也落到失败终态并结算预留，避免停留在传输中。
     *
     * <p>执行侧 {@code markFailed}/{@code markCancelled} 都会先按实际入库字节结算，
     * 但死信路径由消息重试耗尽触发，此时执行线程早已退出，没有人再碰这条预留；
     * 漏掉结算会让 {@code EXTERNAL_IMPORT} 的预留锁死到 24 小时过期。</p>
     */
    private void markTaskRowFailed(UUID importTaskId, String errorSummary) {
        taskStatusService.markFailed(importTaskId, errorSummary);
    }

    private void notifyFailed(UUID importTaskId, String errorSummary) {
        importTaskRepository.findById(importTaskId).ifPresent(task -> {
            UUID ownerUserId = task.getOwnerUserId();
            Runnable publishNotification = () -> notificationService.notifyOrLog(
                    ownerUserId,
                    "TASK_FAILED",
                    "文件导入失败",
                    "导入失败: " + errorSummary,
                    Map.of("taskId", importTaskId.toString())
            );
            if (TransactionSynchronizationManager.isSynchronizationActive()) {
                TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                    @Override
                    public void afterCommit() {
                        publishNotification.run();
                    }
                });
            } else {
                publishNotification.run();
            }
        });
    }

    private String errorSummary(Throwable exception) {
        BusinessException businessException = findBusinessError(exception);
        if (businessException != null) {
            return businessException.errorCode().name();
        }
        return rootCause(exception).getClass().getSimpleName();
    }

    /**
     * 从最外层异常沿 cause 链向下查找第一个业务错误：业务异常（如配额不足或权限拒绝）
     * 常包裹底层 IOException，若从叶子根因倒查会漏判并触发无效退避重试。
     */
    private static BusinessException findBusinessError(Throwable exception) {
        Set<Throwable> visited = Collections.newSetFromMap(new IdentityHashMap<>());
        for (Throwable cursor = exception; cursor != null && visited.add(cursor); cursor = cursor.getCause()) {
            if (cursor instanceof BusinessException businessException) {
                return businessException;
            }
        }
        return null;
    }

    private static Throwable rootCause(Throwable exception) {
        Throwable cursor = exception;
        while (cursor.getCause() != null && cursor.getCause() != cursor) {
            cursor = cursor.getCause();
        }
        return cursor;
    }
}
