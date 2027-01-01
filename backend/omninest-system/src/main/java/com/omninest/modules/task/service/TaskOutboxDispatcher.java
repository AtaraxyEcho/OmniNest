package com.omninest.modules.task.service;

import com.omninest.modules.task.config.TaskOutboxProperties;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;

/**
 * 任务 Outbox 调度器。
 *
 * <p>所有运行角色都会轮询：worker 与 scheduler 自身也会写入 task_dispatches，
 * 只由 api 派发会让这些角色在 api 重启或缩容时整条任务链停摆。认领基于
 * {@code FOR UPDATE SKIP LOCKED} 与实例租约，多实例并发安全。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class TaskOutboxDispatcher {
    /** 分段提交阈值：避免大批串行 Broker 确认耗时超过租约导致跨实例重复投递。 */
    private static final int PUBLISH_FLUSH_CHUNK_SIZE = 20;
    private static final int MAX_CONSECUTIVE_FAILURES = 3;
    private static final long MAX_BATCH_MILLIS_BEFORE_FLUSH = 15_000L;

    private final TaskDispatchService dispatchService;
    private final RabbitTaskDispatchPublisher publisher;
    private final TaskOutboxProperties properties;

    /**
     * 定时发布一批任务消息。
     *
     * <p>成功发送的记录按小块或耗时阈值分段置为已发布，兼顾批量事务开销与租约安全；
     * 连续发布失败达到阈值时提前结束本轮，避免在 Broker 故障期间耗尽租约。</p>
     */
    @Scheduled(fixedDelayString = "${omninest.task.outbox.interval-millis:500}")
    public void dispatch() {
        if (!properties.isEnabled()) {
            return;
        }
        List<UUID> publishedIds = new ArrayList<>();
        long lastFlushNanos = System.nanoTime();
        int consecutiveFailures = 0;
        List<ClaimedTaskDispatch> batch = dispatchService.claimBatch(Instant.now());
        int stoppedIndex = batch.size();
        for (int index = 0; index < batch.size(); index++) {
            ClaimedTaskDispatch dispatch = batch.get(index);
            boolean succeeded = publishOne(dispatch, publishedIds);
            if (succeeded) {
                consecutiveFailures = 0;
            } else {
                consecutiveFailures++;
            }
            long elapsedMillis = (System.nanoTime() - lastFlushNanos) / 1_000_000L;
            if (publishedIds.size() >= PUBLISH_FLUSH_CHUNK_SIZE
                    || (!publishedIds.isEmpty() && elapsedMillis >= MAX_BATCH_MILLIS_BEFORE_FLUSH)) {
                flushPublished(publishedIds);
                lastFlushNanos = System.nanoTime();
            }
            if (consecutiveFailures >= MAX_CONSECUTIVE_FAILURES) {
                log.warn("任务消息连续发布失败达到阈值，提前结束本轮派发: consecutiveFailures={}", consecutiveFailures);
                stoppedIndex = index + 1;
                break;
            }
        }
        flushPublished(publishedIds);
        if (stoppedIndex < batch.size()) {
            List<UUID> remainingIds = batch.subList(stoppedIndex, batch.size()).stream()
                    .map(ClaimedTaskDispatch::id)
                    .toList();
            try {
                dispatchService.releaseClaimsBatch(remainingIds, Instant.now());
            } catch (RuntimeException exception) {
                log.warn("提前中止派发后释放剩余租约失败，将由租约过期兜底: remaining={}",
                        remainingIds.size(), exception);
            }
        }
    }

    private void flushPublished(List<UUID> publishedIds) {
        if (publishedIds.isEmpty()) {
            return;
        }
        int settled = dispatchService.markPublishedBatch(List.copyOf(publishedIds), Instant.now());
        if (settled < publishedIds.size()) {
            log.warn("任务消息发布成功但租约已变化: published={}, settled={}",
                    publishedIds.size(), settled);
        }
        publishedIds.clear();
    }

    private boolean publishOne(ClaimedTaskDispatch dispatch, List<UUID> publishedIds) {
        if (dispatchService.isDeadLetterPending(dispatch)) {
            return publishDeadLetter(
                    dispatch,
                    dispatchService.deadLetterErrorCode(dispatch),
                    "DEAD_LETTER_RETRY"
            );
        }
        try {
            publisher.publish(dispatch);
            publishedIds.add(dispatch.id());
            return true;
        } catch (TaskDispatchPublishException exception) {
            return handlePublishFailure(dispatch, exception);
        } catch (RuntimeException exception) {
            return handlePublishFailure(dispatch, new TaskDispatchPublishException(
                    "UNEXPECTED_PUBLISH_ERROR",
                    true,
                    exception.getClass().getSimpleName(),
                    "任务消息发布出现未分类错误",
                    exception
            ));
        }
    }

    /**
     * 处理发布失败：当成功转入死信队列时说明 Broker 可达（仅单条不可重试），返回 true 避免误触发连续失败熔断。
     */
    private boolean handlePublishFailure(
            ClaimedTaskDispatch dispatch,
            TaskDispatchPublishException exception
    ) {
        if (dispatchService.requiresDeadLetter(dispatch, exception.retryable())) {
            return publishDeadLetter(dispatch, exception.errorCode(), exception.failureType());
        }
        boolean updated = dispatchService.markFailed(
                dispatch,
                Instant.now(),
                exception.errorCode()
        );
        log.warn("任务消息发布失败并等待重试: dispatchId={}, taskId={}, stateUpdated={}, errorCode={}",
                dispatch.id(), dispatch.taskId(), updated, exception.errorCode());
        return false;
    }

    private boolean publishDeadLetter(
            ClaimedTaskDispatch dispatch,
            String originalErrorCode,
            String failureType
    ) {
        Instant failedAt = Instant.now();
        try {
            publisher.publishDeadLetter(dispatch, originalErrorCode, failureType, failedAt);
            boolean updated = dispatchService.markDeadLetterPublished(
                    dispatch,
                    Instant.now(),
                    originalErrorCode
            );
            log.error("任务消息已转入死信: dispatchId={}, taskId={}, stateUpdated={}, errorCode={}",
                    dispatch.id(), dispatch.taskId(), updated, originalErrorCode);
            return true;
        } catch (RuntimeException exception) {
            boolean updated = dispatchService.markDeadLetterPublishFailed(
                    dispatch,
                    failedAt,
                    originalErrorCode
            );
            log.error("任务死信发布失败并等待恢复: dispatchId={}, taskId={}, stateUpdated={}, errorType={}",
                    dispatch.id(), dispatch.taskId(), updated, exception.getClass().getSimpleName());
            return false;
        }
    }
}
