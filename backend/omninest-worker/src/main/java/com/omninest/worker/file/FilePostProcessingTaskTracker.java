package com.omninest.worker.file;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.error.StackSummaries;
import com.omninest.common.messaging.QueueNames;
import com.omninest.modules.task.service.FailureResolution;
import com.omninest.modules.task.service.TaskDispatchService;
import com.omninest.modules.task.service.TaskHeartbeatRunner;
import com.omninest.modules.task.service.TaskRecordService;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * 文件后处理任务（THUMBNAIL / PHOTO_MOTION）状态跟踪器。
 *
 * <p>此前这三个消费者只执行业务不更新 sys_tasks，任务记录永远停留在 QUEUED。
 * 本组件补齐生命周期：按 (owner, taskType, FILE_NODE, fileNodeId) 解析任务记录，
 * claim 后执行业务，完成标记 COMPLETED，失败按 1/5/15 分钟经任务 Outbox 延迟重投，
 * 超过 3 次或不可重试错误进入死信。</p>
 *
 * <p>找不到任务记录的事件（如文件恢复、历史消息）保持旧行为：只执行业务，
 * 不做任何状态更新。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class FilePostProcessingTaskTracker {

    /** FilePostProcessingTaskService 创建任务时使用的资源类型。 */
    private static final String RESOURCE_TYPE = "FILE_NODE";
    /**
     * 活跃任务状态必须包含 RUNNING：消息重投或恢复器竞态发生在第一个消费者已领取
     * 之后时，漏掉 RUNNING 会让第二个消费者误判"无任务"并以无追踪身份并发裸跑。
     */
    private static final List<String> ACTIVE_STATUSES = List.of("QUEUED", "RETRY_WAIT", "RUNNING");

    private final TaskRecordService taskRecordService;
    private final TaskDispatchService taskDispatchService;
    private final TaskHeartbeatRunner taskHeartbeatRunner;

    /**
     * 领取成功期间持有的心跳租约。
     *
     * <p>恢复调度器按 {@code heartbeatAt is null or heartbeatAt < cutoff} 判定僵尸任务，
     * 而 {@code markRunning} 只在领取时播一次心跳。大文件正文提取、缩略图与实况照片处理
     * 都可能超过 stale 阈值，届时原线程仍在跑、消息却被重投，两个消费者改同一个节点。
     * 租约放在本组件而不是逐个消费者：五个任务类型共用这一条生命周期，漏一个就是复发。</p>
     */
    private final Map<UUID, TaskHeartbeatRunner.Heartbeat> heartbeats = new ConcurrentHashMap<>();

    /**
     * 已解析并领取的任务上下文。
     *
     * @param taskId 任务标识，无任务记录时为 null
     * @param claimed 是否成功领取（false 表示任务已被其他消费者领取或不可领取）
     */
    public record TrackedTask(UUID taskId, boolean claimed) {

        /** @return 是否应跳过执行（任务存在但领取失败，消息可能重复投递） */
        public boolean shouldSkip() {
            return taskId != null && !claimed;
        }

        /** @return 是否需要状态回写 */
        public boolean tracked() {
            return taskId != null && claimed;
        }
    }

    /**
     * 解析并领取与文件节点关联的活跃任务；不存在任务记录时返回未跟踪上下文。
     *
     * @param ownerUserId 所属用户 ID
     * @param taskType 任务类型
     * @param fileNodeId 文件节点 ID
     * @param phase 领取后进入的执行阶段
     * @return 任务上下文
     */
    public TrackedTask begin(UUID ownerUserId, String taskType, UUID fileNodeId, String phase) {
        return taskRecordService
                .findActiveResourceTask(ownerUserId, taskType, RESOURCE_TYPE, fileNodeId, ACTIVE_STATUSES)
                .map(record -> {
                    if (!taskRecordService.claimForExecution(record.getId(), phase)) {
                        return new TrackedTask(record.getId(), false);
                    }
                    TaskHeartbeatRunner.Heartbeat previous = heartbeats.put(
                            record.getId(),
                            taskHeartbeatRunner.start(record.getId())
                    );
                    if (previous != null) {
                        // 重入或重投覆盖旧租约前必须先关闭旧心跳线程，避免虚拟线程泄漏。
                        previous.close();
                    }
                    return new TrackedTask(record.getId(), true);
                })
                .orElse(new TrackedTask(null, false));
    }

    /**
     * 标记任务完成。
     *
     * @param taskId 任务 ID
     * @param result 完成结果
     */
    public void complete(UUID taskId, Map<String, Object> result) {
        if (taskId != null) {
            try {
                taskRecordService.markCompleted(taskId, result);
            } finally {
                stopHeartbeat(taskId);
            }
        }
    }

    /**
     * 兜底释放任务的心跳租约；当 {@link #handleFailure} 因数据库不可用无法开启事务时，
     * 消费者必须在 finally 中调用本方法防止虚拟线程与内存映射泄漏。
     *
     * @param taskId 任务 ID
     */
    public void releaseHeartbeat(UUID taskId) {
        stopHeartbeat(taskId);
    }

    /**
     * 释放任务的心跳租约；租约不存在时为空操作。
     *
     * @param taskId 任务 ID
     */
    private void stopHeartbeat(UUID taskId) {
        if (taskId == null) {
            return;
        }
        TaskHeartbeatRunner.Heartbeat heartbeat = heartbeats.remove(taskId);
        if (heartbeat != null) {
            heartbeat.close();
        }
    }

    /**
     * 处理执行失败：重试期内经任务 Outbox 延迟重投，超过上限或不可重试错误进入死信。
     *
     * <p>状态与 Outbox 必须在同一事务内提交：先落 {@code RETRY_WAIT} 再插投递记录，
     * 中断在两步之间会让任务永久停在重试等待且没有任何消息会被投递。</p>
     *
     * @param taskType 任务类型
     * @param routingKey 重投路由键
     * @param taskId 任务 ID，为 null 时仅记录日志（无任务记录的历史消息）
     * @param event 原始事件（用于延迟重投）
     * @param exception 执行异常
     */
    @Transactional(rollbackFor = Exception.class)
    public void handleFailure(
            String taskType,
            String routingKey,
            UUID taskId,
            Object event,
            Throwable exception) {
        String errorSummary = errorSummary(exception);
        // 重试与死信都要先释放租约：重投后由下一次 begin 重新领取并重新起心跳。
        stopHeartbeat(taskId);
        if (taskId == null) {
            log.warn("文件后处理失败且无任务记录，仅丢弃消息: taskType={}, errorType={}",
                    taskType, errorSummary);
            return;
        }
        String stackSummary = StackSummaries.summarize(exception);
        if (isNonRetryable(exception)) {
            if (taskRecordService.markDeadLetter(taskId, errorSummary, stackSummary)) {
                log.warn("文件后处理任务因业务错误进入死信终态: taskId={}, taskType={}, errorType={}",
                        taskId, taskType, errorSummary);
            }
            return;
        }
        // 使用带行锁的 resolveFailure 原子裁决重试与死信，已终态任务返回 ignored 且严禁发幽灵 Outbox 重试。
        FailureResolution resolution = taskRecordService.resolveFailure(
                taskId,
                errorSummary,
                stackSummary,
                Instant.now()
        );
        if (!resolution.resolved()) {
            log.info("文件后处理任务已不存在或已处于终态，忽略失败重试: taskId={}, taskType={}, errorType={}",
                    taskId, taskType, errorSummary);
            return;
        }
        if (resolution.deadLetter()) {
            log.error("文件后处理任务达到最大重试次数并进入死信: taskId={}, taskType={}, retryCount={}, errorType={}",
                    taskId, taskType, resolution.retryCount(), errorSummary);
            return;
        }
        taskDispatchService.enqueueAt(
                taskId,
                QueueNames.TASK_EXCHANGE,
                routingKey,
                event,
                resolution.nextRetryAt()
        );
        log.warn("文件后处理任务等待重试: taskId={}, taskType={}, retryCount={}, nextRetryAt={}, errorType={}",
                taskId, taskType, resolution.retryCount(), resolution.nextRetryAt(), errorSummary);
    }

    private boolean isNonRetryable(Throwable exception) {
        if (!(exception instanceof BusinessException businessException)) {
            return false;
        }
        return switch (businessException.errorCode()) {
            case PARAM_ERROR, VALIDATION_FAILED, NOT_FOUND, TASK_NOT_FOUND,
                    FORBIDDEN, FILE_NOT_FOUND, FILE_LIFECYCLE_CONFLICT, RATE_LIMITED -> true;
            default -> false;
        };
    }

    private String errorSummary(Throwable exception) {
        return exception instanceof BusinessException businessException
                ? businessException.errorCode().name()
                : exception.getClass().getSimpleName();
    }
}
