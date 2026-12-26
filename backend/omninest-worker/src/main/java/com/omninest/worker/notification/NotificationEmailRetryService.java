package com.omninest.worker.notification;

import com.omninest.common.error.StackSummaries;
import com.omninest.common.messaging.QueueNames;
import com.omninest.modules.notification.event.NotificationEmailRequestedEvent;
import com.omninest.modules.task.service.FailureResolution;
import com.omninest.modules.task.service.TaskDispatchService;
import com.omninest.modules.task.service.TaskRecordService;
import java.time.Instant;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * 通知邮件投递的失败处理：1 分钟、5 分钟、15 分钟各重试一次，第四次进死信。
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class NotificationEmailRetryService {

    private final TaskRecordService taskRecordService;
    private final TaskDispatchService taskDispatchService;

    /**
     * 持久化失败状态并创建延迟 outbox。
     *
     * @param event 邮件投递任务消息
     * @param exception 执行异常
     */
    @Transactional(rollbackFor = Exception.class)
    public void handleFailure(NotificationEmailRequestedEvent event, Throwable exception) {
        String errorSummary = exception.getClass().getSimpleName();
        FailureResolution resolution = taskRecordService.resolveFailure(
                event.taskId(),
                errorSummary,
                StackSummaries.summarize(exception),
                Instant.now()
        );
        if (!resolution.resolved()) {
            log.info("邮件投递任务已终态或不存在，跳过失败裁决: taskId={}, errorType={}",
                    event.taskId(), errorSummary);
            return;
        }
        if (resolution.deadLetter()) {
            log.error("邮件投递任务进入死信终态: taskId={}, retryCount={}, errorType={}",
                    event.taskId(), resolution.retryCount(), errorSummary);
            return;
        }

        taskDispatchService.enqueueAt(
                event.taskId(),
                QueueNames.TASK_EXCHANGE,
                QueueNames.NOTIFICATION_EMAIL_ROUTING_KEY,
                event,
                resolution.nextRetryAt()
        );
        log.warn("邮件投递任务等待重试: taskId={}, retryCount={}, nextRetryAt={}, errorType={}",
                event.taskId(), resolution.retryCount(), resolution.nextRetryAt(), errorSummary);
    }
}
