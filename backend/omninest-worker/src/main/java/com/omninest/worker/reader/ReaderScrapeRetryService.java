package com.omninest.worker.reader;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.error.StackSummaries;
import com.omninest.common.messaging.QueueNames;
import com.omninest.modules.reader.event.ReaderScrapeEvent;
import com.omninest.modules.reader.service.ReaderScrapeService;
import com.omninest.modules.task.service.FailureResolution;
import com.omninest.modules.task.service.StaleTaskRecovery;
import com.omninest.modules.task.service.TaskDispatchService;
import com.omninest.modules.task.service.TaskRecordService;
import java.time.Instant;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * 阅读元数据本地回填与在线刮削失败重试与心跳超时恢复服务。
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class ReaderScrapeRetryService {

    private final TaskRecordService taskRecordService;
    private final TaskDispatchService taskDispatchService;

    @Transactional(rollbackFor = Exception.class)
    public void handleFailure(ReaderScrapeEvent event, Throwable exception) {
        String errorSummary = exception.getClass().getSimpleName();
        if (isNonRetryable(exception)) {
            taskRecordService.markDeadLetter(
                    event.taskId(),
                    errorSummary,
                    StackSummaries.summarize(exception)
            );
            log.warn("阅读元数据任务命中不可重试业务异常，直接收敛至终态: taskId={}, errorType={}",
                    event.taskId(), errorSummary);
            return;
        }
        FailureResolution resolution = taskRecordService.resolveFailure(
                event.taskId(),
                errorSummary,
                StackSummaries.summarize(exception),
                Instant.now()
        );
        if (!resolution.resolved() || resolution.deadLetter()) {
            return;
        }
        taskDispatchService.enqueueAt(
                event.taskId(),
                QueueNames.TASK_EXCHANGE,
                QueueNames.READER_SCRAPE_ROUTING_KEY,
                event,
                resolution.nextRetryAt()
        );
        log.warn("阅读元数据任务等待重试: taskId={}, retryCount={}, nextRetryAt={}",
                event.taskId(), resolution.retryCount(), resolution.nextRetryAt());
    }

    private boolean isNonRetryable(Throwable exception) {
        if (!(exception instanceof BusinessException businessException)) {
            return false;
        }
        return switch (businessException.errorCode()) {
            case PARAM_ERROR, BAD_REQUEST, VALIDATION_FAILED, NOT_FOUND,
                    TASK_NOT_FOUND, FORBIDDEN, FILE_NOT_FOUND, BOOK_NOT_FOUND -> true;
            default -> false;
        };
    }

    @Transactional(rollbackFor = Exception.class)
    public void recoverStaleTask(UUID taskId, Instant heartbeatCutoff) {
        StaleTaskRecovery recovery = taskRecordService.recoverStaleTask(
                taskId,
                ReaderScrapeService.TASK_TYPE,
                heartbeatCutoff,
                Instant.now(),
                "WORKER_HEARTBEAT_TIMEOUT"
        );
        if (!recovery.recovered() || recovery.deadLetter()) {
            return;
        }
        ReaderScrapeEvent event;
        try {
            Map<String, Object> payload = taskRecordService.taskPayload(taskId);
            UUID ownerUserId = UUID.fromString(String.valueOf(payload.get("ownerUserId")));
            Object itemRaw = payload.get("itemId");
            UUID itemId = itemRaw == null || String.valueOf(itemRaw).isBlank()
                    ? null
                    : UUID.fromString(String.valueOf(itemRaw));
            String mode = String.valueOf(payload.getOrDefault("mode", ReaderScrapeEvent.MODE_LOCAL_ONLY));
            boolean includeShared = Boolean.parseBoolean(String.valueOf(payload.getOrDefault("includeShared", "false")));
            event = new ReaderScrapeEvent(taskId, ownerUserId, itemId, mode, includeShared);
        } catch (RuntimeException exception) {
            taskRecordService.markDeadLetter(taskId, "INVALID_TASK_PAYLOAD", StackSummaries.summarize(exception));
            log.error("阅读元数据任务载荷异常，转入死信: taskId={}", taskId, exception);
            return;
        }
        taskDispatchService.enqueueAt(
                taskId,
                QueueNames.TASK_EXCHANGE,
                QueueNames.READER_SCRAPE_ROUTING_KEY,
                event,
                recovery.nextRetryAt()
        );
    }
}
