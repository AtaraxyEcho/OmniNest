package com.omninest.modules.sync.service;

import com.omninest.modules.sync.config.SyncEventProperties;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;

/**
 * 同步事件 Outbox 调度器。
 *
 * <p>所有运行角色都会轮询：worker 与 scheduler 写入的同步事件不能依赖 api 实例派发。
 * 认领使用 {@code FOR UPDATE SKIP LOCKED} 与实例租约，多实例并发安全。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class SyncOutboxDispatcher {
    private static final int PUBLISH_FLUSH_CHUNK_SIZE = 20;
    private static final int MAX_CONSECUTIVE_FAILURES = 3;
    private static final long MAX_BATCH_MILLIS_BEFORE_FLUSH = 15_000L;

    private final SyncOutboxStateService stateService;
    private final RabbitSyncEventPublisher publisher;
    private final SyncEventProperties properties;

    /**
     * 定期认领并发布一批同步事件。
     *
     * <p>成功发送的事件按小块或耗时阈值分段置为已发布，防止 Broker 抖动导致整批超过租约。</p>
     */
    @Scheduled(fixedDelayString = "${omninest.sync.outbox.interval-millis:500}")
    public void dispatch() {
        if (!properties.getOutbox().isEnabled()) {
            return;
        }
        List<UUID> publishedIds = new ArrayList<>();
        Instant batchStartedAt = Instant.now();
        long lastFlushNanos = System.nanoTime();
        int consecutiveFailures = 0;
        for (ClaimedSyncEvent event : stateService.claimBatch(batchStartedAt)) {
            boolean succeeded = publishOne(event, publishedIds);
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
                log.warn("同步事件连续发布失败达到阈值，提前结束本轮派发: consecutiveFailures={}", consecutiveFailures);
                break;
            }
        }
        flushPublished(publishedIds);
    }

    private void flushPublished(List<UUID> publishedIds) {
        if (publishedIds.isEmpty()) {
            return;
        }
        int settled = stateService.markPublishedBatch(List.copyOf(publishedIds), Instant.now());
        if (settled < publishedIds.size()) {
            log.warn("同步事件发布成功但租约状态已变化: published={}, settled={}",
                    publishedIds.size(), settled);
        }
        publishedIds.clear();
    }

    private boolean publishOne(ClaimedSyncEvent event, List<UUID> publishedIds) {
        Instant publishedAt = Instant.now();
        try {
            publisher.publish(event, publishedAt);
            publishedIds.add(event.id());
            return true;
        } catch (RuntimeException ex) {
            boolean updated = stateService.markFailed(event, Instant.now());
            log.warn(
                    "同步事件发布失败: eventId={}, sequenceNo={}, stateUpdated={}, message={}",
                    event.id(),
                    event.sequenceNo(),
                    updated,
                    ex.getMessage()
            );
            return false;
        }
    }
}
