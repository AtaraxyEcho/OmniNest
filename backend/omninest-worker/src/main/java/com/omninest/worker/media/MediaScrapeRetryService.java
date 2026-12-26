package com.omninest.worker.media;

import com.omninest.common.error.StackSummaries;
import com.omninest.common.messaging.QueueNames;
import com.omninest.modules.task.service.FailureResolution;
import com.omninest.modules.task.service.TaskDispatchService;
import com.omninest.modules.task.service.TaskRecordService;
import com.omninest.modules.video.event.MediaScrapeRequestedEvent;
import java.time.Instant;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * 媒体刮削任务失败重试服务。
 *
 * <p>与媒体自动导入重试同构：经带行锁的 {@code resolveFailure} 原子裁决重试或死信，
 * 已终态任务不再发幽灵 Outbox 重试；持久化失败时异常向上抛出，由消费者 nack 进死信。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class MediaScrapeRetryService {

    private final TaskRecordService taskRecordService;
    private final TaskDispatchService taskDispatchService;

    /**
     * 持久化失败状态并创建延迟 Outbox 投递。
     *
     * @param event 媒体刮削任务消息
     * @param exception 执行异常
     */
    @Transactional(rollbackFor = Exception.class)
    public void handleFailure(MediaScrapeRequestedEvent event, Throwable exception) {
        String errorSummary = exception.getClass().getSimpleName();
        FailureResolution resolution = taskRecordService.resolveFailure(
                event.taskId(),
                errorSummary,
                StackSummaries.summarize(exception),
                Instant.now()
        );
        if (!resolution.resolved()) {
            log.info("媒体刮削任务已终态或不存在，跳过失败裁决: taskId={}, errorType={}",
                    event.taskId(), errorSummary);
            return;
        }
        if (resolution.deadLetter()) {
            log.error("媒体刮削任务进入死信终态: taskId={}, retryCount={}, errorType={}",
                    event.taskId(), resolution.retryCount(), errorSummary);
            return;
        }
        taskDispatchService.enqueueAt(
                event.taskId(),
                QueueNames.TASK_EXCHANGE,
                QueueNames.MEDIA_SCRAPE_ROUTING_KEY,
                event,
                resolution.nextRetryAt()
        );
        log.warn("媒体刮削任务等待重试: taskId={}, retryCount={}, nextRetryAt={}, errorType={}",
                event.taskId(), resolution.retryCount(), resolution.nextRetryAt(), errorSummary);
    }
}
