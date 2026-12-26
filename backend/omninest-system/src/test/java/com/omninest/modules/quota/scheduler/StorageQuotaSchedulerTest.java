package com.omninest.modules.quota.scheduler;

import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import com.omninest.common.concurrency.DistributedLock;
import com.omninest.modules.quota.port.SharedSpaceUsageReconcile;
import com.omninest.modules.quota.service.StorageQuotaService;
import java.time.Duration;
import org.junit.jupiter.api.Test;

/**
 * 存储配额调度器分布式锁测试。
 *
 * @author OmniNest
 */
class StorageQuotaSchedulerTest {

    private final StorageQuotaService storageQuotaService = mock(StorageQuotaService.class);
    private final SharedSpaceUsageReconcile sharedSpaceUsageReconcile = mock(SharedSpaceUsageReconcile.class);
    private final DistributedLock distributedLock = mock(DistributedLock.class);
    private final StorageQuotaScheduler scheduler = new StorageQuotaScheduler(
            storageQuotaService,
            sharedSpaceUsageReconcile,
            distributedLock
    );

    @Test
    void reconcileQuotaUsageSkipsWhenLockNotAcquired() {
        when(distributedLock.newToken()).thenReturn("lock-token");
        when(distributedLock.tryLock(
                eq(StorageQuotaScheduler.RECONCILE_LOCK_KEY), eq("lock-token"), any(Duration.class)))
                .thenReturn(false);

        scheduler.reconcileQuotaUsage();

        verifyNoInteractions(storageQuotaService, sharedSpaceUsageReconcile);
    }

    @Test
    void reconcileQuotaUsageRunsAndUnlocksEvenOnFailure() {
        when(distributedLock.newToken()).thenReturn("lock-token");
        when(distributedLock.tryLock(
                eq(StorageQuotaScheduler.RECONCILE_LOCK_KEY), eq("lock-token"), any(Duration.class)))
                .thenReturn(true);
        doThrow(new IllegalStateException("boom")).when(storageQuotaService).reconcileQuotaUsage();

        assertThatThrownBy(scheduler::reconcileQuotaUsage).isInstanceOf(IllegalStateException.class);

        verify(distributedLock).unlock(StorageQuotaScheduler.RECONCILE_LOCK_KEY, "lock-token");
    }

    @Test
    void reclaimExpiredReservationsAcquiresAndReleasesLock() {
        when(distributedLock.newToken()).thenReturn("reclaim-token");
        when(distributedLock.tryLock(
                eq(StorageQuotaScheduler.RECLAIM_LOCK_KEY), eq("reclaim-token"), any(Duration.class)))
                .thenReturn(true);

        scheduler.reclaimExpiredReservations();

        verify(storageQuotaService).reclaimExpiredReservations();
        verify(distributedLock).unlock(StorageQuotaScheduler.RECLAIM_LOCK_KEY, "reclaim-token");
    }
}
