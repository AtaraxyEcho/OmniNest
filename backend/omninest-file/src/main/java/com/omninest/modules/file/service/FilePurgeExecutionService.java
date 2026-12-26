package com.omninest.modules.file.service;

import com.omninest.common.storage.ObjectStorageClient;
import com.omninest.common.storage.ObjectStorageKey;
import com.omninest.modules.file.domain.FilePurgeEntry;
import com.omninest.modules.file.event.FilePurgeRequestedEvent;
import com.omninest.modules.task.service.TaskHeartbeatRunner;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.Semaphore;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

/**
 * 文件永久删除 Worker 编排服务。
 *
 * @author OmniNest
 */
@Slf4j
@Service
public class FilePurgeExecutionService {

    private static final int DELETE_PARALLELISM = 4;

    private final FilePurgeStateService stateService;
    private final ObjectStorageClient objectStorageClient;
    private final TaskHeartbeatRunner taskHeartbeatRunner;

    /** 批内删除并发上限；多个任务同时执行时也不会超过该值。 */
    private final Semaphore deletePermits = new Semaphore(DELETE_PARALLELISM);

    public FilePurgeExecutionService(
            FilePurgeStateService stateService,
            ObjectStorageClient objectStorageClient
    ) {
        this(stateService, objectStorageClient, null);
    }

    @Autowired
    public FilePurgeExecutionService(
            FilePurgeStateService stateService,
            ObjectStorageClient objectStorageClient,
            TaskHeartbeatRunner taskHeartbeatRunner
    ) {
        this.stateService = stateService;
        this.objectStorageClient = objectStorageClient;
        this.taskHeartbeatRunner = taskHeartbeatRunner;
    }

    /**
     * 执行一次可幂等重试的永久删除任务。
     *
     * @param event 永久删除任务消息
     */
    public void execute(FilePurgeRequestedEvent event) {
        if (!stateService.markRunning(event)) {
            return;
        }
        // 大目录的规划与终结阶段可能超过 120s 过期阈值，全程续租心跳避免恢复调度器并发重投。
        try (TaskHeartbeatRunner.Heartbeat ignored = taskHeartbeatRunner == null
                ? null
                : taskHeartbeatRunner.start(event.taskId())) {
            stateService.plan(event);
            while (true) {
                List<FilePurgeEntry> entries = stateService.nextEntries(event.taskId());
                if (entries.isEmpty()) {
                    break;
                }
                deleteEntriesInParallel(event, entries);
            }
            stateService.markVerifying(event.taskId());
            stateService.verifyCompleted(event.taskId());
            stateService.markFinalizing(event.taskId());
            stateService.finalizePurge(event);
        }
    }

    /**
     * 批内并行删除对象，缩短单条 purge 总时长。
     * 同一批内的状态回写并发执行；标记失败后由重试机制处理。
     */
    private void deleteEntriesInParallel(FilePurgeRequestedEvent event, List<FilePurgeEntry> entries) {
        if (entries.size() == 1) {
            deleteEntry(entries.getFirst());
            stateService.updateDeletingProgress(event.taskId());
            return;
        }
        RuntimeException firstFailure = null;
        try (ExecutorService executor = Executors.newVirtualThreadPerTaskExecutor()) {
            List<Future<?>> futures = new ArrayList<>();
            for (FilePurgeEntry entry : entries) {
                futures.add(executor.submit(() -> {
                    deletePermits.acquireUninterruptibly();
                    try {
                        deleteEntry(entry);
                    } finally {
                        deletePermits.release();
                    }
                }));
            }
            for (Future<?> future : futures) {
                try {
                    future.get();
                } catch (InterruptedException exception) {
                    Thread.currentThread().interrupt();
                    if (firstFailure == null) {
                        firstFailure = new IllegalStateException("永久删除任务等待并发结果时被中断", exception);
                    }
                } catch (ExecutionException exception) {
                    if (firstFailure == null) {
                        firstFailure = executionFailure(exception);
                    }
                }
            }
        }
        stateService.updateDeletingProgress(event.taskId());
        if (firstFailure != null) {
            throw firstFailure;
        }
    }

    private RuntimeException executionFailure(ExecutionException exception) {
        Throwable cause = exception.getCause();
        if (cause instanceof RuntimeException runtimeException) {
            return runtimeException;
        }
        return new IllegalStateException("永久删除并发条目执行失败", cause);
    }

    private void deleteEntry(FilePurgeEntry entry) {
        ObjectStorageKey key = new ObjectStorageKey(entry.getBucketName(), entry.getObjectKey());
        try {
            if (entry.getObjectVersionId() != null && !entry.getObjectVersionId().isBlank()) {
                objectStorageClient.removeObjectVersion(key, entry.getObjectVersionId());
                stateService.markEntryCompleted(entry.getId(), "DELETED");
                return;
            }
            if (!objectStorageClient.objectExists(key)) {
                stateService.markEntryCompleted(entry.getId(), "NOT_FOUND");
                return;
            }
            objectStorageClient.removeObject(key);
            stateService.markEntryCompleted(entry.getId(), "DELETED");
        } catch (RuntimeException exception) {
            stateService.markEntryFailed(entry.getId(), exception.getClass().getSimpleName());
            throw exception;
        }
    }
}
