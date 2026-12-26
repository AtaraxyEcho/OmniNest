package com.omninest.modules.quota.scheduler;

import com.omninest.common.concurrency.DistributedLock;
import com.omninest.modules.quota.port.SharedSpaceUsageReconcile;
import com.omninest.modules.quota.service.StorageQuotaService;
import com.omninest.modules.task.runtime.ConditionalOnSchedulerRuntime;
import java.time.Duration;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * 在 Scheduler 角色中定时校准用户存储配额与共享空间用量账本。
 *
 * @author OmniNest
 */
@Slf4j
@Component
@ConditionalOnSchedulerRuntime
public class StorageQuotaScheduler {

    static final String RECONCILE_LOCK_KEY = "omninest:lock:scheduler:storage-quota:reconcile";
    static final String RECLAIM_LOCK_KEY = "omninest:lock:scheduler:storage-quota:reclaim";
    private static final Duration RECONCILE_LOCK_TTL = Duration.ofMinutes(30);
    private static final Duration RECLAIM_LOCK_TTL = Duration.ofMinutes(5);

    private final StorageQuotaService storageQuotaService;
    private final SharedSpaceUsageReconcile sharedSpaceUsageReconcile;
    private final DistributedLock distributedLock;

    @Autowired
    public StorageQuotaScheduler(
            StorageQuotaService storageQuotaService,
            SharedSpaceUsageReconcile sharedSpaceUsageReconcile,
            DistributedLock distributedLock
    ) {
        this.storageQuotaService = storageQuotaService;
        this.sharedSpaceUsageReconcile = sharedSpaceUsageReconcile;
        this.distributedLock = distributedLock;
    }

    StorageQuotaScheduler(
            StorageQuotaService storageQuotaService,
            SharedSpaceUsageReconcile sharedSpaceUsageReconcile
    ) {
        this(storageQuotaService, sharedSpaceUsageReconcile, null);
    }

    /**
     * 每天凌晨 5 点执行存储用量校准。
     *
     * <p>两张账本同批对账：个人配额按用户重算，共享空间按单行账本重算，
     * 缺一侧都会让偏差永久累积到判满。</p>
     */
    @Scheduled(cron = "0 0 5 * * *")
    public void reconcileQuotaUsage() {
        runWithLock(RECONCILE_LOCK_KEY, RECONCILE_LOCK_TTL, () -> {
            storageQuotaService.reconcileQuotaUsage();
            sharedSpaceUsageReconcile.reconcileUsage();
        });
    }

    /**
     * 每十分钟有界回收过期的存储配额预留。
     */
    @Scheduled(fixedDelay = 600_000L)
    public void reclaimExpiredReservations() {
        runWithLock(RECLAIM_LOCK_KEY, RECLAIM_LOCK_TTL, storageQuotaService::reclaimExpiredReservations);
    }

    private void runWithLock(String lockKey, Duration ttl, Runnable task) {
        if (distributedLock == null) {
            task.run();
            return;
        }
        String token = distributedLock.newToken();
        if (!distributedLock.tryLock(lockKey, token, ttl)) {
            log.debug("跳过存储配额调度任务，已有其他节点持锁执行: key={}", lockKey);
            return;
        }
        try {
            task.run();
        } finally {
            distributedLock.unlock(lockKey, token);
        }
    }
}
