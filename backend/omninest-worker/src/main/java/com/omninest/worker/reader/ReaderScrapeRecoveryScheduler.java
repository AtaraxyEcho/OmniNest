package com.omninest.worker.reader;

import com.omninest.common.concurrency.DistributedLock;
import com.omninest.modules.reader.service.ReaderScrapeService;
import com.omninest.modules.task.runtime.ConditionalOnSchedulerRuntime;
import com.omninest.modules.task.service.TaskRecordService;
import java.time.Duration;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * 阅读元数据本地回填与在线刮削任务心跳超时恢复调度器。
 */
@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnSchedulerRuntime
public class ReaderScrapeRecoveryScheduler {

    private static final String RECOVERY_LOCK_KEY = "omninest:worker:recovery:reader-scrape";
    private static final Duration RECOVERY_LOCK_TTL = Duration.ofMinutes(2);
    private static final int RECOVERY_BATCH_SIZE = 50;

    private final TaskRecordService taskRecordService;
    private final DistributedLock distributedLock;
    private final ReaderScrapeRetryService retryService;

    @Value("${omninest.reader.scrape.stale-heartbeat-seconds:180}")
    private long staleHeartbeatSeconds;

    @Scheduled(fixedDelayString = "${omninest.reader.scrape.recovery-interval-millis:60000}")
    public void recoverStaleTasks() {
        String token = distributedLock.newToken();
        if (!distributedLock.tryLock(RECOVERY_LOCK_KEY, token, RECOVERY_LOCK_TTL)) {
            return;
        }
        try {
            Instant cutoff = Instant.now().minus(Math.max(30L, staleHeartbeatSeconds), ChronoUnit.SECONDS);
            taskRecordService.listStaleRunningTaskIds(ReaderScrapeService.TASK_TYPE, cutoff, RECOVERY_BATCH_SIZE)
                    .forEach(taskId -> recoverOne(taskId, cutoff));
        } finally {
            distributedLock.unlock(RECOVERY_LOCK_KEY, token);
        }
    }

    private void recoverOne(UUID taskId, Instant cutoff) {
        try {
            retryService.recoverStaleTask(taskId, cutoff);
        } catch (RuntimeException exception) {
            log.error("阅读元数据超时任务恢复失败: taskId={}", taskId, exception);
        }
    }
}
