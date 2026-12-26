package com.omninest.modules.file.service;

import com.omninest.common.concurrency.DistributedLock;
import com.omninest.modules.file.domain.UploadStatus;
import com.omninest.modules.file.domain.FileNode;
import com.omninest.modules.file.domain.FileUploadSession;
import com.omninest.modules.file.repository.FileNodeRepository;
import com.omninest.modules.file.repository.FileUploadSessionRepository;
import java.time.Duration;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;
import lombok.extern.slf4j.Slf4j;
import com.omninest.modules.task.runtime.ConditionalOnSchedulerRuntime;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.PageRequest;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;

/**
 * 在 Scheduler 角色中清理过期文件和上传会话。
 *
 * @author OmniNest
 */
@Slf4j
@Service
@ConditionalOnSchedulerRuntime
public class FileCleanupService {

    private static final int BATCH_SIZE = 500;
    private static final int MAX_BATCHES_PER_RUN = 20;
    private static final UUID CURSOR_START = new UUID(0L, 0L);
    private static final String RECYCLE_BIN_LOCK_KEY = "lock:scheduler:file-recycle-bin-purge";
    private static final String UPLOAD_SESSION_LOCK_KEY = "lock:scheduler:file-upload-session-cleanup";
    private static final Duration RECYCLE_BIN_LOCK_TTL = Duration.ofMinutes(30);
    private static final Duration UPLOAD_SESSION_LOCK_TTL = Duration.ofMinutes(20);

    private final FileNodeRepository fileNodeRepository;
    private final FileUploadSessionRepository uploadSessionRepository;
    private final FileDeletionService fileDeletionService;
    private final FileUploadCancellationService fileUploadCancellationService;
    private final DistributedLock distributedLock;

    @Autowired
    public FileCleanupService(
            FileNodeRepository fileNodeRepository,
            FileUploadSessionRepository uploadSessionRepository,
            FileDeletionService fileDeletionService,
            FileUploadCancellationService fileUploadCancellationService,
            DistributedLock distributedLock
    ) {
        this.fileNodeRepository = fileNodeRepository;
        this.uploadSessionRepository = uploadSessionRepository;
        this.fileDeletionService = fileDeletionService;
        this.fileUploadCancellationService = fileUploadCancellationService;
        this.distributedLock = distributedLock;
    }

    FileCleanupService(
            FileNodeRepository fileNodeRepository,
            FileUploadSessionRepository uploadSessionRepository,
            FileDeletionService fileDeletionService,
            FileUploadCancellationService fileUploadCancellationService
    ) {
        this(
                fileNodeRepository,
                uploadSessionRepository,
                fileDeletionService,
                fileUploadCancellationService,
                null
        );
    }

    @Scheduled(cron = "0 0 4 * * *")
    public void purgeExpiredRecycleBin() {
        runWithDistributedLock(RECYCLE_BIN_LOCK_KEY, RECYCLE_BIN_LOCK_TTL, this::doPurgeExpiredRecycleBin);
    }

    private void doPurgeExpiredRecycleBin() {
        Instant cutoff = Instant.now().minus(30, ChronoUnit.DAYS);
        int purged = 0;
        int failed = 0;
        int batches = 0;
        UUID cursor = CURSOR_START;
        while (batches < MAX_BATCHES_PER_RUN) {
            List<FileNode> expired = fileNodeRepository.findExpiredDeletedNodesAfter(
                    cutoff, cursor, PageRequest.of(0, BATCH_SIZE));
            if (expired.isEmpty()) {
                break;
            }
            for (FileNode node : expired) {
                try {
                    if (fileDeletionService.deleteExpiredNodeForSystemCleanup(node.getId()).isPresent()) {
                        purged++;
                    }
                } catch (Exception e) {
                    failed++;
                    log.warn("回收站自动清理跳过异常节点: nodeId={}", node.getId(), e);
                }
            }
            cursor = expired.getLast().getId();
            batches++;
            if (expired.size() < BATCH_SIZE) {
                break;
            }
        }
        log.info("回收站自动清理: purged={}, failed={}, batches={}", purged, failed, batches);
    }

    /**
     * 每小时及时回收已超过有效期的上传会话及未释放预留的终态会话，避免配额预留锁定长达 7 天。
     */
    @Scheduled(cron = "0 30 * * * *")
    public void cleanupExpiredUploadSessions() {
        runWithDistributedLock(UPLOAD_SESSION_LOCK_KEY, UPLOAD_SESSION_LOCK_TTL, this::doCleanupExpiredUploadSessions);
    }

    private void doCleanupExpiredUploadSessions() {
        Instant now = Instant.now();
        Instant staleCutoff = now.minus(1, ChronoUnit.HOURS);
        List<String> statuses = List.of(
                UploadStatus.CREATED.getValue(),
                UploadStatus.UPLOADING.getValue(),
                UploadStatus.FINALIZING.getValue(),
                UploadStatus.SCANNING.getValue(),
                UploadStatus.REJECTED.getValue(),
                UploadStatus.EXPIRED.getValue(),
                UploadStatus.CANCELLED.getValue()
        );
        int cleaned = 0;
        int batches = 0;
        UUID cursor = CURSOR_START;
        while (batches < MAX_BATCHES_PER_RUN) {
            List<FileUploadSession> expired = uploadSessionRepository.findReclaimableExpiredAfter(
                    statuses, now, staleCutoff, cursor, PageRequest.of(0, BATCH_SIZE));
            if (expired.isEmpty()) {
                break;
            }
            for (FileUploadSession session : expired) {
                try {
                    fileUploadCancellationService.forceCancelForCleanup(session.getOwnerUserId(), session.getUploadId());
                    cleaned++;
                } catch (Exception e) {
                    log.warn("过期上传会话清理失败: uploadId={}", session.getUploadId(), e);
                }
            }
            cursor = expired.getLast().getId();
            batches++;
            if (expired.size() < BATCH_SIZE) {
                break;
            }
        }
        log.info("过期上传会话清理: cleaned={}, batches={}", cleaned, batches);
    }

    private void runWithDistributedLock(String lockKey, Duration ttl, Runnable task) {
        if (distributedLock == null) {
            task.run();
            return;
        }
        String token = distributedLock.newToken();
        boolean acquired;
        try {
            acquired = distributedLock.tryLock(lockKey, token, ttl);
        } catch (RuntimeException exception) {
            log.warn("获取定时清理分布式锁失败，跳过本轮执行: key={}, errorType={}",
                    lockKey, exception.getClass().getSimpleName());
            return;
        }
        if (!acquired) {
            log.debug("定时清理分布式锁已被其他调度节点持有，跳过本轮执行: key={}", lockKey);
            return;
        }
        try {
            task.run();
        } finally {
            try {
                distributedLock.unlock(lockKey, token);
            } catch (RuntimeException exception) {
                log.warn("释放定时清理分布式锁失败: key={}, errorType={}",
                        lockKey, exception.getClass().getSimpleName());
            }
        }
    }
}
