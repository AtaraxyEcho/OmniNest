package com.omninest.modules.sync.service;

import com.omninest.modules.sync.config.SyncEventProperties;
import com.omninest.modules.sync.domain.SyncEventCheckpoint;
import com.omninest.modules.sync.repository.SyncEventCheckpointRepository;
import com.omninest.modules.sync.repository.SyncEventRepository;
import com.omninest.modules.task.runtime.ConditionalOnSchedulerRuntime;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.UUID;
import java.util.function.Supplier;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Scheduler 角色中运行的已发布同步事件保留清理服务。
 *
 * @author OmniNest
 */
@Slf4j
@Service
@ConditionalOnSchedulerRuntime
public class SyncEventRetentionService {

    private static final String RETENTION_FLOOR_KEY = "retention_floor";
    static final int DELETE_BATCH_SIZE = 2000;
    private static final int MAX_BATCHES_PER_RUN = 50;
    /** 毒丸重试阈值：达到该失败次数且超出保留期的未发布事件不再阻塞保留水位推进。 */
    static final int POISON_MAX_PUBLISH_ATTEMPTS = 20;
    /** 毒丸额外宽限天数：超过保留期加宽限期仍未发布的事件按毒丸清理，防止永久滞留。 */
    static final int POISON_EXTRA_GRACE_DAYS = 1;

    private final SyncEventRepository syncEventRepository;
    private final SyncEventCheckpointRepository checkpointRepository;
    private final SyncEventProperties properties;
    private final TransactionTemplate transactionTemplate;

    @Autowired
    public SyncEventRetentionService(
            SyncEventRepository syncEventRepository,
            SyncEventCheckpointRepository checkpointRepository,
            SyncEventProperties properties,
            TransactionTemplate transactionTemplate
    ) {
        this.syncEventRepository = syncEventRepository;
        this.checkpointRepository = checkpointRepository;
        this.properties = properties;
        this.transactionTemplate = transactionTemplate;
    }

    SyncEventRetentionService(
            SyncEventRepository syncEventRepository,
            SyncEventCheckpointRepository checkpointRepository,
            SyncEventProperties properties
    ) {
        this(syncEventRepository, checkpointRepository, properties, null);
    }

    /**
     * 先在短事务中推进保留水位，再分批短事务删除达到保留期限的已发布事件，避免单事务无界锁表。
     */
    @Scheduled(cron = "${omninest.sync.retention.cleanup-cron:0 15 2 * * *}")
    public void cleanup() {
        if (!properties.getRetention().isEnabled()) {
            return;
        }
        int retentionDays = Math.max(1, properties.getRetention().getDays());
        Instant cutoff = Instant.now().minus(retentionDays, ChronoUnit.DAYS);
        Instant poisonCutoff = cutoff.minus(POISON_EXTRA_GRACE_DAYS, ChronoUnit.DAYS);
        Long floorToDelete = inTransaction(() -> advanceRetentionFloor(cutoff, poisonCutoff));
        if (floorToDelete == null) {
            return;
        }
        int totalDeleted = 0;
        int batches = 0;
        while (batches < MAX_BATCHES_PER_RUN) {
            Integer batchDeleted = inTransaction(() -> syncEventRepository.deleteExpiredBatch(
                    cutoff, floorToDelete, POISON_MAX_PUBLISH_ATTEMPTS, poisonCutoff, DELETE_BATCH_SIZE));
            int deleted = batchDeleted == null ? 0 : batchDeleted;
            totalDeleted += deleted;
            batches++;
            if (deleted < DELETE_BATCH_SIZE) {
                break;
            }
        }
        log.info("同步事件保留清理完成: deleted={}, batches={}, retentionFloor={}",
                totalDeleted, batches, floorToDelete);
    }

    private Long advanceRetentionFloor(Instant cutoff, Instant poisonCutoff) {
        SyncEventCheckpoint checkpoint = checkpointRepository
                .findForUpdateByCheckpointKey(RETENTION_FLOOR_KEY)
                .orElseGet(this::newCheckpoint);
        long cleanupFloor = resolveCleanupFloor(cutoff, poisonCutoff);
        if (cleanupFloor > checkpoint.getSequenceNo()) {
            checkpoint.setSequenceNo(cleanupFloor);
            checkpointRepository.saveAndFlush(checkpoint);
        }
        // 即使本次水位未推进，只要已有正水位就继续抽干受单轮批次上限截断的残留已发布过期行。
        return checkpoint.getSequenceNo() > 0 ? checkpoint.getSequenceNo() : null;
    }

    private long resolveCleanupFloor(Instant cutoff, Instant poisonCutoff) {
        Long firstUnpublished = syncEventRepository.findFirstActiveUnpublishedSequence(
                POISON_MAX_PUBLISH_ATTEMPTS, poisonCutoff);
        Long firstRecent = syncEventRepository.findFirstSequenceCreatedAtOrAfter(cutoff);
        Long firstProtected = minNullable(firstUnpublished, firstRecent);
        if (firstProtected == null) {
            return syncEventRepository.findLatestSequenceNo();
        }
        return Math.max(0L, firstProtected - 1L);
    }

    private Long minNullable(Long left, Long right) {
        if (left == null) {
            return right;
        }
        if (right == null) {
            return left;
        }
        return Math.min(left, right);
    }

    private <T> T inTransaction(Supplier<T> action) {
        if (transactionTemplate == null) {
            return action.get();
        }
        return transactionTemplate.execute(status -> action.get());
    }

    private SyncEventCheckpoint newCheckpoint() {
        SyncEventCheckpoint checkpoint = new SyncEventCheckpoint();
        checkpoint.setId(UUID.randomUUID());
        checkpoint.setCheckpointKey(RETENTION_FLOOR_KEY);
        checkpoint.setSequenceNo(0L);
        return checkpoint;
    }
}
