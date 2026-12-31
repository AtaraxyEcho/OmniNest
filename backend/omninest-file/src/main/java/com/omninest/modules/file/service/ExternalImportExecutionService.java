package com.omninest.modules.file.service;

import com.omninest.common.error.BusinessException;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.rclone.RcloneGateway;
import com.omninest.common.storage.LocalExternalStorageSettings;
import com.omninest.common.storage.ObjectStorageBuckets;
import com.omninest.common.storage.ObjectStorageClient;
import com.omninest.modules.file.domain.ImportTaskStatus;
import com.omninest.modules.file.domain.NodeType;
import com.omninest.modules.file.domain.SourceType;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.common.storage.ObjectStorageCompletedPart;
import com.omninest.common.storage.ObjectStorageKey;
import com.omninest.modules.file.domain.FileNode;
import com.omninest.modules.file.domain.FileObject;
import com.omninest.modules.file.domain.ImportSourceKind;
import com.omninest.modules.file.domain.StorageExternalAccount;
import com.omninest.modules.file.domain.StorageImportTask;
import com.omninest.modules.file.event.ExternalImportRequestedEvent;
import com.omninest.modules.file.event.FileUploadedEvent;
import com.omninest.modules.file.service.FileIngressSafetyService.InspectionResult;
import com.omninest.modules.file.service.FileIngressLifecycleService.IngressCommand;
import com.omninest.modules.file.repository.FileNodeRepository;
import com.omninest.modules.file.repository.FileObjectRepository;
import com.omninest.modules.file.repository.StorageExternalAccountRepository;
import com.omninest.modules.file.repository.FileIngressItemRepository;
import com.omninest.modules.file.repository.StorageImportTaskRepository;
import com.omninest.modules.notification.port.NotificationPublisher;
import com.omninest.modules.quota.service.StorageQuotaService;
import com.omninest.modules.task.service.TaskHeartbeatRunner;
import com.omninest.modules.task.service.TaskRecordService;
import com.omninest.common.util.ThrowableDescriber;
import java.io.IOException;
import java.io.InputStream;
import java.io.RandomAccessFile;
import java.nio.file.Files;
import java.nio.file.LinkOption;
import java.nio.file.Path;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.Semaphore;
import java.util.concurrent.atomic.AtomicLong;
import java.util.concurrent.atomic.AtomicReference;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * 外部存储导入执行服务。
 * <p>
 * 负责从外部存储（rclone remote）下载文件到本地临时目录，
 * 然后上传到 MinIO 并创建 FileNode/FileObject 业务记录。
 * <p>
 * 外部存储导入模式：rclone sync/copy → 轮询进度 → 上传 MinIO → 创建文件树。
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class ExternalImportExecutionService {
    private final StorageImportTaskRepository importTaskRepository;
    private final FileIngressItemRepository ingressItemRepository;
    private final StorageExternalAccountRepository accountRepository;
    private final FileNodeRepository fileNodeRepository;
    private final FileObjectRepository fileObjectRepository;
    private final StorageQuotaService storageQuotaService;
    private final SharedSpaceQuotaService sharedSpaceQuotaService;
    private final ObjectStorageClient objectStorageClient;
    private final FilePostProcessingTaskService postProcessingTaskService;
    private final RcloneGateway rcloneGateway;
    private final LocalExternalStorageSettings localStorageSettings;
    private final ExternalStorageService externalStorageService;
    private final ObjectStorageBuckets objectStorageBuckets;
    private final TransactionTemplate transactionTemplate;
    private final NotificationPublisher notificationService;
    private final TaskRecordService taskRecordService;
    private final TaskHeartbeatRunner taskHeartbeatRunner;
    private final BoundedFileTreeScanner fileTreeScanner;
    private final FileIngressSafetyService ingressSafetyService;
    private final FileIngressLifecycleService ingressLifecycleService;

    private static final int POLL_INTERVAL_SECONDS = 2;
    private static final int MAX_RCLONE_RETRIES = 3;
    private static final long RCLONE_IDLE_TIMEOUT_MINUTES = 30;
    private static final long RCLONE_MAX_TOTAL_HOURS = 12;

    /** 大于此阈值的文件使用 multipart 并行上传。 */
    private static final long MULTIPART_THRESHOLD_BYTES = 64L * 1024 * 1024;

    /**
     * 本次执行是否为重入（崩溃恢复或重试）。
     *
     * <p>同名同内容跳过与目录复用只允许发生在重入里：首次导入是用户的显式意图，
     * 即便目标里已有同内容文件也必须按改名规则新建副本。标记在 {@code markRunning}
     * 领取成功时写入，随 {@code execute} 的 finally 一起清理，与进度节流的键同生命周期。</p>
     */
    private final Map<UUID, Boolean> resumedRuns = new ConcurrentHashMap<>();
    /** 每个分片大小：32MB。 */
    private static final long PART_SIZE_BYTES = 32L * 1024 * 1024;
    /** 并行上传分片数。 */
    private static final int MULTIPART_CONCURRENCY = 4;
    /** S3 分片上传并发；默认 4。 */
    @Value("${omninest.concurrency.import-multipart:4}")
    int multipartConcurrency = MULTIPART_CONCURRENCY;

    /**
     * 执行外部存储导入任务。
     * <p>
     * LOCAL provider 直接从宿主机路径读取文件上传到 MinIO，绕过 rclone。
     * 其他 provider 使用 rclone sync/copy 下载到临时目录后再上传。
     *
     * @param event 外部存储导入请求事件
     */
    public void execute(ExternalImportRequestedEvent event) {
        TaskHeartbeatRunner.Heartbeat heartbeat = null;
        try {
            StorageImportTask task = markRunning(event.taskId());
            if (task == null) {
                log.warn("导入任务未能进入执行态: taskId={}", event.taskId());
                return;
            }
            // 单文件 ClamAV 扫描上限 30 分钟、大文件 MinIO 复制同样耗时；
            // 不播心跳会被通用恢复器按 600s 假死重投，两个 Worker 并发导入同一任务。
            if (task.getTaskId() != null) {
                heartbeat = taskHeartbeatRunner.start(task.getTaskId(), 60);
            }

            StorageExternalAccount account = accountRepository.findById(task.getExternalAccountId())
                    .orElseThrow(() -> new BusinessException(ErrorCode.NOT_FOUND, "外部存储账户不存在"));

            if ("LOCAL".equalsIgnoreCase(account.getProvider())) {
                markFailed(task.getId(), "本地目录导入已停用，请使用存储位置或上传");
                return;
            }
            executeRcloneImport(task, account);
        } finally {
            if (heartbeat != null) {
                heartbeat.close();
            }
            progressThrottle.remove(event.taskId());
            resumedRuns.remove(event.taskId());
        }
    }

    private FileNode importSingleFile(
            StorageImportTask task,
            UUID destinationParentId,
            String fileName,
            Path file,
            long totalSize,
            long baseTransferred
    ) {
        if (isCancelled(task.getId())) {
            return null;
        }

        FileNode alreadyImported = isResumedRun(task.getId())
                ? ExternalImportResumeDetector.findAlreadyImported(
                        fileNodeRepository,
                        fileObjectRepository,
                        task,
                        resolveSpaceType(task),
                        destinationParentId,
                        fileName,
                        file
                ).orElse(null)
                : null;
        if (alreadyImported != null) {
            log.info("导入重试命中同名同内容文件，跳过重复导入: taskId={}, fileNodeId={}, fileName={}",
                    task.getId(), alreadyImported.getId(), fileName);
            return alreadyImported;
        }

        String quarantineBucket = objectStorageBuckets.quarantine();
        String targetBucket = objectStorageBuckets.userFiles();
        String mimeType = ExternalImportFiles.detectMimeType(file);
        long size = ExternalImportFiles.fileSize(file);
        externalStorageService.ensureSingleFileAllowed(size);

        // 事务内：准备 objectKey 和 availableName
        var prepResult = transactionTemplate.execute(status -> {
            StorageImportTask t = requireTask(task.getId());
            if (ImportTaskStatus.CANCELLED.getValue().equals(t.getStatus())) {
                return null;
            }

            FileNode targetParent = resolveParent(t, destinationParentId);
            SpaceType spaceType = resolveSpaceType(t);
            String availableName = ExternalImportNames.resolveAvailable(
                    fileNodeRepository,
                    t,
                    spaceType,
                    targetParent == null ? null : targetParent.getId(),
                    fileName
            );

            String quarantineObjectKey = "external-imports/" + t.getOwnerUserId() + "/" + task.getId()
                    + "/" + UUID.randomUUID() + "/" + availableName;
            String targetObjectKey = "users/" + t.getOwnerUserId() + "/imports/" + task.getId()
                    + "/" + UUID.randomUUID() + "/" + availableName;

            return new ImportPrep(
                    targetParent,
                    availableName,
                    quarantineObjectKey,
                    targetObjectKey,
                    spaceType
            );
        });

        if (prepResult == null) {
            return null;
        }

        // 事务外：上传到 MinIO，大文件走 multipart 并行上传
        ObjectStorageKey quarantineKey = new ObjectStorageKey(
                quarantineBucket,
                prepResult.quarantineObjectKey
        );
        if (size > MULTIPART_THRESHOLD_BYTES) {
            boolean uploaded = multipartUpload(
                    task.getId(), quarantineKey, file, size, mimeType, baseTransferred);
            if (!uploaded) {
                return null;
            }
        } else {
            try (InputStream raw = Files.newInputStream(file)) {
                InputStream progressStream = ExternalImportStreams.tracking(raw, bytesRead -> {
                    long current = baseTransferred + bytesRead;
                    updateTransferredBytes(task.getId(), current);
                });
                objectStorageClient.putObject(quarantineKey, progressStream, size, mimeType);
            } catch (IOException e) {
                // 不在异常消息中拼接宿主机临时绝对路径，避免写入 error_summary 并暴露给用户通知。
                throw new IllegalStateException("读取导入临时文件失败", e);
            }
        }

        ObjectStorageKey targetKey = new ObjectStorageKey(targetBucket, prepResult.targetObjectKey);
        UUID ingressId = ingressLifecycleService.open(new IngressCommand(
                task.getOwnerUserId(),
                "EXTERNAL",
                task.getId(),
                null,
                quarantineKey.bucket(),
                quarantineKey.objectKey(),
                targetKey.bucket(),
                targetKey.objectKey(),
                destinationParentId,
                prepResult.availableName,
                size,
                mimeType
        ));
        ingressLifecycleService.markScanning(ingressId);
        InspectionResult inspection;
        try {
            inspection = ingressSafetyService.inspect(
                    quarantineKey,
                    size,
                    null,
                    "EXTERNAL",
                    task.getId()
            );
        } catch (BusinessException exception) {
            ingressLifecycleService.markFailed(
                    ingressId,
                    exception.errorCode() == ErrorCode.FILE_SECURITY_REJECTED,
                    exception.errorCode().name(),
                    exception.getMessage()
            );
            // 安全拒绝的临时大文件不能留到孤儿清理周期。
            removeObjectQuietly(quarantineKey);
            throw exception;
        }
        ingressLifecycleService.markClean(ingressId, inspection.sha256(), -1L, null);
        String effectiveMimeType = ExternalImportFiles.resolveDetectedMimeType(
                prepResult.availableName, mimeType, inspection.detectedMimeType());
        try {
            objectStorageClient.copyObject(quarantineKey, targetKey, effectiveMimeType);
        } catch (RuntimeException exception) {
            ingressLifecycleService.markFailed(
                    ingressId,
                    false,
                    ErrorCode.FILE_UPLOAD_FAILED.name(),
                    ExternalImportFiles.summarize(exception)
            );
            removeObjectQuietly(quarantineKey);
            removeObjectQuietly(targetKey);
            throw exception;
        }

        // 事务内：创建 FileObject、FileNode
        try {
            FileNode savedNode = transactionTemplate.execute(status -> {
                StorageImportTask t = requireTask(task.getId());
                if (ImportTaskStatus.CANCELLED.getValue().equals(t.getStatus())) {
                    return null;
                }

                // 耗时数分钟的上传与安全扫描结束后，必须先获取目录树锁并重新加载父节点与可用名称，
                // 避免复用事务 1 的陈旧快照导致 normalized_path 错乱、挂到已删除目录或并发同名冲突。
                SpaceType spaceType = resolveSpaceType(t);
                fileNodeRepository.lockDirectoryTree(
                        spaceType == SpaceType.SHARED ? null : t.getOwnerUserId(),
                        spaceType
                );
                FileNode freshParent = resolveParent(t, destinationParentId);
                String freshAvailableName = ExternalImportNames.resolveAvailable(
                        fileNodeRepository,
                        t,
                        spaceType,
                        freshParent == null ? null : freshParent.getId(),
                        fileName
                );

                FileObject fileObject = new FileObject();
                fileObject.setBucketName(targetBucket);
                fileObject.setObjectKey(prepResult.targetObjectKey);
                fileObject.setSha256(inspection.sha256());
                fileObject.setSizeBytes(size);
                fileObject.setMimeType(effectiveMimeType);
                FileObject savedObject = fileObjectRepository.save(fileObject);

                FileNode fileNode = new FileNode();
                fileNode.setOwnerUserId(t.getOwnerUserId());
                fileNode.setParentId(freshParent == null ? null : freshParent.getId());
                fileNode.setNodeType(NodeType.FILE.getValue());
                fileNode.setName(freshAvailableName);
                fileNode.setNormalizedPath(resolveChildPath(freshParent, freshAvailableName));
                fileNode.setMimeType(effectiveMimeType);
                fileNode.setSizeBytes(savedObject.getSizeBytes());
                fileNode.setCurrentObjectId(savedObject.getId());
                fileNode.setSourceType(SourceType.RCLONE.getValue());
                fileNode.setSpaceType(spaceType);
                if (spaceType == SpaceType.SHARED) {
                    fileNode.setUploadedBy(t.getOwnerUserId());
                }
                FileNode persistedNode = fileNodeRepository.save(fileNode);
                if (spaceType == SpaceType.SHARED) {
                    // 与节点落库同事务原子记账：超额时连同 FileNode/FileObject 一起回滚。
                    // 断点续传会跳过已入库文件，重试不会重复进入本事务。
                    sharedSpaceQuotaService.increaseUsage(savedObject.getSizeBytes(), 1L);
                }
                // 与节点落库同事务置 AVAILABLE，消除事务提交后进程崩溃导致 CLEAN 残留与配额漏算窗口。
                ingressLifecycleService.markAvailableWithinTransaction(ingressId, persistedNode.getId());
                registerUploadEvents(persistedNode, savedObject);
                return persistedNode;
            });
            removeObjectQuietly(quarantineKey);
            if (savedNode == null) {
                ingressLifecycleService.markFailed(
                        ingressId,
                        false,
                        ErrorCode.FILE_UPLOAD_FAILED.name(),
                        "外部导入在发布前被取消"
                );
                removeObjectQuietly(targetKey);
            }
            return savedNode;
        } catch (RuntimeException exception) {
            ingressLifecycleService.markFailed(
                    ingressId,
                    false,
                    ErrorCode.FILE_UPLOAD_FAILED.name(),
                    ExternalImportFiles.summarize(exception)
            );
            removeObjectQuietly(targetKey);
            throw exception;
        }
    }

    /**
     * 更新已传输字节和速率（节流：每秒最多写一次数据库）。
     */
    private void updateTransferredBytes(UUID taskId, long bytes) {
        long now = System.currentTimeMillis();
        ProgressSnapshot last = progressThrottle.get(taskId);
        if (last != null && now - last.timestampMs() < 1000) {
            return;
        }

        long speed = 0;
        if (last != null) {
            long elapsed = now - last.timestampMs();
            if (elapsed > 0 && bytes > last.bytes()) {
                speed = (bytes - last.bytes()) * 1000L / elapsed;
            }
        }
        progressThrottle.put(taskId, new ProgressSnapshot(bytes, now));

        final long finalSpeed = speed;
        try {
            transactionTemplate.executeWithoutResult(status -> {
                StorageImportTask t = importTaskRepository.findById(taskId).orElse(null);
                if (t == null || ImportTaskStatus.CANCELLED.getValue().equals(t.getStatus())) {
                    return;
                }
                t.setTransferredBytes(bytes);
                t.setSpeedBytes(finalSpeed);
                importTaskRepository.save(t);
                taskRecordService.updateProgress(systemTaskId(t), progressFromBytes(t.getTotalBytes(), bytes));
            });
        } catch (Exception e) {
            log.debug("更新进度失败: taskId={}", taskId, e);
        }
    }

    /** 进度快照：用于计算传输速率。 */
    private record ProgressSnapshot(long bytes, long timestampMs) {}

    /** 进度节流：避免频繁写库。 */
    private final ConcurrentHashMap<UUID, ProgressSnapshot> progressThrottle =
            new ConcurrentHashMap<>();

    private record ImportPrep(
            FileNode targetParent,
            String availableName,
            String quarantineObjectKey,
            String targetObjectKey,
            SpaceType spaceType
    ) {
    }

    private void removeObjectQuietly(ObjectStorageKey key) {
        try {
            objectStorageClient.removeObject(key);
        } catch (RuntimeException exception) {
            log.warn("清理外部导入临时对象失败: bucket={}, errorType={}",
                    key.bucket(), exception.getClass().getSimpleName());
        }
    }

    /**
     * 使用 S3 multipart 并行上传大文件。
     * <p>
     * 将文件分为多个 32MB 分片，使用 4 个虚拟线程并行上传，
     * 每个分片的进度通过回调汇总到任务进度。
     */
    private boolean multipartUpload(
            UUID taskId, ObjectStorageKey key, Path file,
            long size, String mimeType, long baseTransferred
    ) {
        List<PartRange> parts = calculateParts(size);
        String uploadId = objectStorageClient.initiateMultipartUpload(key, mimeType);

        AtomicLong transferredPartBytes = new AtomicLong(0);
        ConcurrentHashMap<Integer, Long> inFlightPartBytes = new ConcurrentHashMap<>();
        AtomicReference<Throwable> error = new AtomicReference<>();
        int concurrency = Math.min(Math.max(1, multipartConcurrency), parts.size());
        Semaphore permits = new Semaphore(concurrency);
        List<ObjectStorageCompletedPart> completedParts =
                Collections.synchronizedList(new ArrayList<>(parts.size()));

        try (ExecutorService executor = Executors.newVirtualThreadPerTaskExecutor()) {
            List<Future<?>> futures = new ArrayList<>(parts.size());
            for (PartRange part : parts) {
                futures.add(executor.submit(() -> {
                    if (error.get() != null || isCancelled(taskId)) {
                        return;
                    }
                    boolean acquired = false;
                    try {
                        permits.acquire();
                        acquired = true;
                        if (error.get() != null || isCancelled(taskId)) {
                            return;
                        }
                        try (RandomAccessFile raf = new RandomAccessFile(file.toFile(), "r")) {
                            raf.seek(part.offset());
                            InputStream partStream = ExternalImportStreams.bounded(
                                    raf, part.length(), bytesRead -> {
                                Long previous = inFlightPartBytes.put(part.partNumber(), bytesRead);
                                long delta = bytesRead - (previous == null ? 0L : previous);
                                if (delta > 0) {
                                    long total = baseTransferred
                                            + transferredPartBytes.addAndGet(delta);
                                    updateTransferredBytes(taskId, total);
                                }
                            });
                            ObjectStorageCompletedPart completed =
                                    objectStorageClient.uploadPart(
                                            key,
                                            uploadId,
                                            part.partNumber(),
                                            partStream,
                                            part.length()
                                    );
                            completedParts.add(completed);
                            Long previous = inFlightPartBytes.remove(part.partNumber());
                            long remaining = part.length() - (previous == null ? 0L : previous);
                            if (remaining > 0) {
                                long total = baseTransferred
                                        + transferredPartBytes.addAndGet(remaining);
                                updateTransferredBytes(taskId, total);
                            }
                        }
                    } catch (InterruptedException exception) {
                        Thread.currentThread().interrupt();
                        error.compareAndSet(null, exception);
                    } catch (Throwable throwable) {
                        error.compareAndSet(null, throwable);
                    } finally {
                        inFlightPartBytes.remove(part.partNumber());
                        if (acquired) {
                            permits.release();
                        }
                    }
                }));
            }
            for (Future<?> future : futures) {
                future.get();
            }
        } catch (InterruptedException exception) {
            objectStorageClient.abortMultipartUpload(key, uploadId);
            Thread.currentThread().interrupt();
            throw new IllegalStateException("分片上传被中断", exception);
        } catch (ExecutionException exception) {
            objectStorageClient.abortMultipartUpload(key, uploadId);
            throw new IllegalStateException("分片上传失败", exception.getCause());
        }

        if (error.get() != null) {
            objectStorageClient.abortMultipartUpload(key, uploadId);
            throw new IllegalStateException("分片上传失败", error.get());
        }
        if (isCancelled(taskId)) {
            objectStorageClient.abortMultipartUpload(key, uploadId);
            return false;
        }

        completedParts.sort(Comparator.comparingInt(ObjectStorageCompletedPart::partNumber));
        objectStorageClient.completeMultipartUpload(key, uploadId, completedParts);
        return true;
    }

    /** 计算文件分片信息。 */
    private List<PartRange> calculateParts(long fileSize) {
        List<PartRange> parts = new ArrayList<>();
        int partNumber = 1;
        long offset = 0;
        while (offset < fileSize) {
            long length = Math.min(PART_SIZE_BYTES, fileSize - offset);
            parts.add(new PartRange(partNumber++, offset, length));
            offset += length;
        }
        return parts;
    }

    private record PartRange(int partNumber, long offset, long length) {}

    /**
     * 非 LOCAL provider：通过 rclone sync/copy 下载到临时目录再导入。
     */
    private void executeRcloneImport(StorageImportTask task, StorageExternalAccount account) {
        Path tempDir = Path.of(localStorageSettings.importHostRoot(), task.getId().toString())
                .toAbsolutePath().normalize();

        try {
            Files.createDirectories(tempDir);
            // 后台导入可能晚于 OAuth access_token 过期，必须先刷新再激活 remote。
            externalStorageService.prepareUsableRemote(account);

            String sourceFs = externalStorageService.resolveFs(account);
            String sourcePath = normalizeRclonePath(task.getSourcePath());
            externalStorageService.validateRemotePathSafety(account, sourcePath);
            // 启动 rclone 落盘前先按远端元数据预检体积与配额，防止低配额用户拉取超大远端目录写满 Worker 磁盘。
            ensureImportSizeWithinGuard(task, sourceFs, sourcePath);
            String dstFs = "local:" + resolveContainerImportPath(task.getId());
            String group = "import-" + task.getId();
            markTransferring(task.getId());
            int rcloneJobId;
            if (isDirectoryTask(task)) {
                String directoryFs = sourcePath.isEmpty()
                        ? sourceFs
                        : sourceFs.endsWith("/") ? sourceFs + sourcePath : sourceFs + "/" + sourcePath;
                rcloneJobId = rcloneGateway.startDirectoryCopy(directoryFs, dstFs, group);
            } else {
                rcloneJobId = rcloneGateway.startFileCopy(
                        sourceFs,
                        sourcePath,
                        dstFs,
                        task.getFileName(),
                        group
                );
            }
            updateRcloneJobId(task.getId(), rcloneJobId);

            log.info("Rclone 导入已启动: taskId={}, jobId={}, sourceKind={}",
                    task.getId(), rcloneJobId, task.getSourceKind());

            // 轮询等待完成
            boolean completed = waitForCompletion(task, rcloneJobId, group);
            if (!completed) {
                return;
            }

            importCompletedFiles(task.getId(), tempDir);

        } catch (Exception e) {
            if (ExternalImportRetryService.isTransient(e)) {
                // 瞬时故障不在这里判终态：业务行留在执行中状态，由消费者按 1/5/15 分钟
                // 重投并复用断点续传。此前一律 markFailed 让重试与 DLQ 都失去意义。
                log.warn("外部存储导入瞬时失败，转入重试调度: taskId={}, errorType={}",
                        task.getId(), e.getClass().getSimpleName());
                throw ExternalImportTransientException.wrap(e);
            }
            log.warn("外部存储导入失败: taskId={}, errorType={}", task.getId(), e.getClass().getSimpleName());
            markFailed(task.getId(), ExternalImportFiles.summarize(e), ThrowableDescriber.describe(e));
        } finally {
            ExternalImportFiles.cleanupTempDir(fileTreeScanner, tempDir);
        }
    }

    /**
     * 可重入的业务状态。
     *
     * <p>心跳超时恢复与用户/管理员重试只会重置 sys_tasks，不会改业务表状态；
     * 崩溃时业务表可能停留在任意执行中状态，失败重试时停留在 FAILED。
     * 若只接受 QUEUED，重投消息会因状态不符被静默确认，任务永远无法真正重跑。
     * 并发安全由 {@code claimForExecution} 的行锁与状态守卫保证。</p>
     */
    private static final Set<String> CLAIMABLE_IMPORT_STATUSES = Set.of(
            ImportTaskStatus.QUEUED.getValue(),
            ImportTaskStatus.SCANNING.getValue(),
            ImportTaskStatus.TRANSFERRING.getValue(),
            ImportTaskStatus.IMPORTING.getValue(),
            ImportTaskStatus.RUNNING.getValue(),
            ImportTaskStatus.FAILED.getValue()
    );

    private StorageImportTask markRunning(UUID taskId) {
        return transactionTemplate.execute(status ->
                importTaskRepository.findById(taskId)
                        .filter(t -> CLAIMABLE_IMPORT_STATUSES.contains(t.getStatus()))
                        .map(t -> {
                            if (!taskRecordService.claimForExecution(systemTaskId(t), "SCANNING")) {
                                return null;
                            }
                            resumedRuns.put(
                                    taskId,
                                    !ImportTaskStatus.QUEUED.getValue().equals(t.getStatus())
                            );
                            t.setStatus(ImportTaskStatus.SCANNING.getValue());
                            t.setErrorSummary(null);
                            t.setCompletedFileId(null);
                            t.setSpeedBytes(0L);
                            t.setCurrentFileName(null);
                            return importTaskRepository.save(t);
                        })
                        .orElse(null)
        );
    }

    private boolean isResumedRun(UUID taskId) {
        return Boolean.TRUE.equals(resumedRuns.get(taskId));
    }

    private void markTransferring(UUID taskId) {
        transactionTemplate.executeWithoutResult(status -> {
            StorageImportTask task = requireTask(taskId);
            task.setStatus(ImportTaskStatus.TRANSFERRING.getValue());
            task.setCurrentFileName(task.getSourcePath());
            importTaskRepository.save(task);
        });
    }

    private void updateRcloneJobId(UUID taskId, int rcloneJobId) {
        transactionTemplate.executeWithoutResult(status -> {
            StorageImportTask task = requireTask(taskId);
            task.setRcloneJobId(rcloneJobId);
            task.setRcloneGroup("import-" + taskId);
            importTaskRepository.save(task);
        });
    }

    /**
     * 在启动 rclone 落盘下载前，通过 stat/递归列举预检远端体积与配额护栏。
     */
    private void ensureImportSizeWithinGuard(
            StorageImportTask task, String sourceFs, String sourcePath) {
        if (isDirectoryTask(task)) {
            List<RcloneGateway.DirectoryEntry> entries;
            try {
                entries = rcloneGateway.listDirectoryRecursive(sourceFs, sourcePath, false);
            } catch (UnsupportedOperationException exception) {
                log.debug("当前 rclone 后端不支持递归预检，将在传输轮询期持续校验: taskId={}", task.getId());
                return;
            } catch (RuntimeException exception) {
                log.warn("远端目录体积预检失败，降级到传输轮询护栏: taskId={}, errorType={}",
                        task.getId(), exception.getClass().getSimpleName());
                return;
            }
            if (entries == null || entries.isEmpty()) {
                return;
            }
            long totalBytes = 0L;
            for (RcloneGateway.DirectoryEntry entry : entries) {
                if (entry == null || entry.directory() || entry.sizeBytes() <= 0L) {
                    continue;
                }
                externalStorageService.ensureSingleFileAllowed(entry.sizeBytes());
                try {
                    totalBytes = Math.addExact(totalBytes, entry.sizeBytes());
                } catch (ArithmeticException overflow) {
                    throw new BusinessException(ErrorCode.PARAM_ERROR, "导入总量超过限制");
                }
                enforceImportTotalAndQuotaGuard(task, totalBytes);
            }
            return;
        }
        RcloneGateway.DirectoryEntry entry;
        try {
            entry = rcloneGateway.stat(sourceFs, sourcePath);
        } catch (UnsupportedOperationException exception) {
            log.debug("当前 rclone 后端不支持 stat 预检，将在传输轮询期持续校验: taskId={}", task.getId());
            return;
        } catch (RuntimeException exception) {
            log.warn("远端单文件体积预检失败，降级到传输轮询护栏: taskId={}, errorType={}",
                    task.getId(), exception.getClass().getSimpleName());
            return;
        }
        if (entry != null && !entry.directory() && entry.sizeBytes() > 0L) {
            externalStorageService.ensureSingleFileAllowed(entry.sizeBytes());
            enforceImportTotalAndQuotaGuard(task, entry.sizeBytes());
        }
    }

    private void enforceImportTotalAndQuotaGuard(StorageImportTask task, long bytes) {
        if (bytes <= 0L) {
            return;
        }
        externalStorageService.ensureImportBytesAllowed(bytes);
        if (SpaceType.SHARED == resolveSpaceType(task)) {
            sharedSpaceQuotaService.checkQuota(bytes);
        } else {
            storageQuotaService.checkQuota(task.getOwnerUserId(), bytes);
        }
    }

    private void stopRcloneJobQuietly(int rcloneJobId) {
        try {
            rcloneGateway.stopJob(rcloneJobId);
        } catch (Exception exception) {
            log.warn("停止 rclone job 失败: jobId={}", rcloneJobId, exception);
        }
    }

    /**
     * 轮询 rclone job 状态和传输进度。
     */
    private boolean waitForCompletion(StorageImportTask task, int rcloneJobId, String group) {
        UUID taskId = task.getId();
        int consecutiveFailures = 0;
        Instant startedAt = Instant.now();
        Instant lastProgressAt = startedAt;
        long lastTransferredBytes = -1L;
        while (true) {
            // 检查是否被取消
            if (isCancelled(taskId)) {
                stopRcloneJobQuietly(rcloneJobId);
                markCancelled(taskId);
                return false;
            }
            Instant now = Instant.now();
            // 空闲超时按真实传输字节推进刷新，避免 15GB 合法大文件正常传输超过 30 分钟被误杀；
            // 同时保留 12 小时绝对总时长上限兜底。
            if (Duration.between(lastProgressAt, now).toMinutes() >= RCLONE_IDLE_TIMEOUT_MINUTES
                    || Duration.between(startedAt, now).toHours() >= RCLONE_MAX_TOTAL_HOURS) {
                stopRcloneJobQuietly(rcloneJobId);
                markFailed(taskId, "外部导入长时间无进度或超时，已中止");
                return false;
            }

            try {
                RcloneGateway.JobStatus jobStatus = rcloneGateway.queryJobStatus(rcloneJobId);

                // 获取传输统计并实时执行体积/配额护栏；超限时立即终止 rclone 作业。
                long observedTransferred = updateProgressFromStats(task, rcloneJobId, group);
                if (observedTransferred > lastTransferredBytes) {
                    lastTransferredBytes = observedTransferred;
                    lastProgressAt = Instant.now();
                }

                if (jobStatus.finished()) {
                    if (jobStatus.successful()) {
                        return true;
                    }
                    String error = jobStatus.error();
                    markFailed(taskId, error != null && !error.isBlank() ? error : "Rclone 传输失败");
                    return false;
                }

                consecutiveFailures = 0;
            } catch (BusinessException guardViolation) {
                stopRcloneJobQuietly(rcloneJobId);
                markFailed(taskId, guardViolation.getMessage());
                return false;
            } catch (Exception e) {
                consecutiveFailures++;
                log.warn("Rclone 状态查询失败 ({}): taskId={}, jobId={}", consecutiveFailures, taskId, rcloneJobId, e);
                if (consecutiveFailures >= MAX_RCLONE_RETRIES) {
                    markFailed(taskId, "Rclone 连接失败，已重试 " + MAX_RCLONE_RETRIES + " 次");
                    return false;
                }
            }

            ExternalImportFiles.sleep(POLL_INTERVAL_SECONDS);
        }
    }

    /**
     * 从 rclone core/stats 获取传输进度并更新任务；若发现总量或已传输字节超限则立即终止作业。
     */
    private long updateProgressFromStats(StorageImportTask task, int rcloneJobId, String group) {
        UUID taskId = task.getId();
        try {
            RcloneGateway.TransferStats stats = rcloneGateway.queryTransferStats(group);
            long totalBytes = stats.totalBytes();
            long transferredBytes = stats.transferredBytes();
            long speed = stats.speedBytes();
            long observedBytes = Math.max(totalBytes, transferredBytes);
            if (observedBytes > 0L) {
                if (!isDirectoryTask(task)) {
                    externalStorageService.ensureSingleFileAllowed(observedBytes);
                }
                enforceImportTotalAndQuotaGuard(task, observedBytes);
            }

            transactionTemplate.executeWithoutResult(status -> {
                StorageImportTask current = requireTask(taskId);
                if (ImportTaskStatus.CANCELLED.getValue().equals(current.getStatus())) {
                    return;
                }
                current.setTotalBytes(totalBytes);
                current.setTransferredBytes(transferredBytes);
                current.setSpeedBytes(speed);
                importTaskRepository.save(current);
                taskRecordService.updateProgress(systemTaskId(current), progressFromBytes(totalBytes, transferredBytes));
            });
            return transferredBytes;
        } catch (BusinessException guardViolation) {
            stopRcloneJobQuietly(rcloneJobId);
            throw guardViolation;
        } catch (Exception e) {
            log.debug("获取 rclone 传输统计失败: taskId={}", taskId, e);
            return -1L;
        }
    }

    /**
     * 扫描临时目录中的文件，上传到 MinIO 并创建 FileNode/FileObject 记录。
     */
    private void importCompletedFiles(UUID taskId, Path tempDir) {
        List<Path> files;
        try {
            files = fileTreeScanner.listRegularFiles(tempDir);
        } catch (IOException e) {
            throw new IllegalStateException("读取导入结果失败", e);
        }

        if (files.isEmpty()) {
            markFailed(taskId, "Rclone 未生成可导入文件");
            return;
        }

        StorageImportTask task = requireTask(taskId);
        long totalSize = files.stream().mapToLong(ExternalImportFiles::fileSize).sum();
        prepareImportPhase(taskId, totalSize, files.size());
        if (isCancelled(taskId)) {
            markCancelled(taskId);
            return;
        }

        UUID importRootId = isDirectoryTask(task) ? createImportRoot(task) : task.getTargetParentId();
        Map<String, UUID> folderCache = new HashMap<>();
        FileNode lastImported = null;
        long transferred = 0L;
        int completedFiles = 0;
        long lastProgressWriteMillis = 0L;
        for (Path file : files) {
            if (isCancelled(taskId)) {
                markCancelled(taskId);
                return;
            }
            Path relative = tempDir.relativize(file).normalize();
            UUID destinationParentId = isDirectoryTask(task)
                    ? ensureRelativeFolders(task, importRootId, relative.getParent(), folderCache)
                    : importRootId;
            lastImported = importSingleFile(
                    task,
                    destinationParentId,
                    file.getFileName().toString(),
                    file,
                    totalSize,
                    transferred
            );
            if (lastImported == null) {
                // 返回 null 只可能是该文件上传途中被取消：末个文件（或单文件导入）也会走这里，
                // 必须按取消结算，否则会累加进度、漏退预留并向用户误报“导入完成”。
                markCancelled(taskId);
                return;
            }
            transferred += ExternalImportFiles.fileSize(file);
            completedFiles++;
            // 进度落库按 1 秒窗口节流：大目录导入时逐文件写库会显著放大事务数，
            // 而 UI 只需要近似实时；最后一件无条件写入，保证终态可见。
            long now = System.currentTimeMillis();
            if (now - lastProgressWriteMillis >= 1_000L || completedFiles == files.size()) {
                updateCompletedFile(taskId, relative.toString(), transferred, completedFiles);
                lastProgressWriteMillis = now;
            }
        }

        UUID completedNodeId = isDirectoryTask(task)
                ? importRootId
                : lastImported == null ? null : lastImported.getId();
        markCompleted(taskId, completedNodeId, totalSize, files.size());
        // 发送完成通知
        StorageImportTask completedTask = importTaskRepository.findById(taskId).orElse(null);
        if (completedTask == null
                || !ImportTaskStatus.COMPLETED.getValue().equals(completedTask.getStatus())) {
            return;
        }
        log.info("外部存储导入完成: taskId={}, files={}, totalBytes={}", taskId, files.size(), totalSize);
        notificationService.notifyOrLog(completedTask.getOwnerUserId(), "TASK_COMPLETED",
                "文件导入完成", "外部存储导入已完成",
                Map.of("taskId", taskId.toString()));
    }

    private void prepareImportPhase(UUID taskId, long totalSize, int totalFiles) {
        transactionTemplate.executeWithoutResult(status -> {
            StorageImportTask task = requireTask(taskId);
            if (ImportTaskStatus.CANCELLED.getValue().equals(task.getStatus())) {
                return;
            }
            if (SpaceType.SHARED == resolveSpaceType(task)) {
                sharedSpaceQuotaService.checkQuota(totalSize);
            } else {
                storageQuotaService.reserve(
                        task.getOwnerUserId(),
                        "EXTERNAL_IMPORT",
                        task.getId(),
                        totalSize,
                        Instant.now().plus(Duration.ofHours(24))
                );
            }
            externalStorageService.ensureImportBytesAllowed(totalSize);
            resolveParent(task, task.getTargetParentId());
            task.setStatus(ImportTaskStatus.IMPORTING.getValue());
            task.setTotalBytes(totalSize);
            task.setTransferredBytes(0L);
            task.setSpeedBytes(0L);
            task.setTotalFiles(totalFiles);
            task.setCompletedFiles(0);
            task.setCurrentFileName(null);
            importTaskRepository.save(task);
            taskRecordService.updateProgress(systemTaskId(task), 10);
        });
    }

    private UUID createImportRoot(StorageImportTask task) {
        return transactionTemplate.execute(status -> {
            StorageImportTask currentTask = requireTask(task.getId());
            SpaceType spaceType = resolveSpaceType(currentTask);
            fileNodeRepository.lockDirectoryTree(
                    spaceType == SpaceType.SHARED ? null : currentTask.getOwnerUserId(),
                    spaceType
            );
            if (isResumedRun(task.getId())) {
                Optional<UUID> reusableRoot = ExternalImportResumeDetector.reusableRoot(
                        fileNodeRepository, currentTask, spaceType);
                if (reusableRoot.isPresent()) {
                    if (currentTask.getImportRootNodeId() == null) {
                        // 旧任务没有记录根目录：找回后补写，后续重入直接走 ID。
                        currentTask.setImportRootNodeId(reusableRoot.get());
                        importTaskRepository.save(currentTask);
                    }
                    log.info("导入重试沿用已创建的根目录: taskId={}, folderId={}",
                            currentTask.getId(), reusableRoot.get());
                    return reusableRoot.get();
                }
            }
            FileNode targetParent = resolveParent(currentTask, currentTask.getTargetParentId());
            String availableName = ExternalImportNames.resolveAvailable(
                    fileNodeRepository,
                    currentTask,
                    spaceType,
                    targetParent == null ? null : targetParent.getId(),
                    currentTask.getFileName()
            );
            FileNode folder = new FileNode();
            folder.setOwnerUserId(currentTask.getOwnerUserId());
            folder.setParentId(targetParent == null ? null : targetParent.getId());
            folder.setNodeType(NodeType.FOLDER.getValue());
            folder.setName(availableName);
            folder.setNormalizedPath(resolveChildPath(targetParent, availableName));
            folder.setSizeBytes(0L);
            folder.setSourceType(SourceType.RCLONE.getValue());
            folder.setSpaceType(spaceType);
            if (spaceType == SpaceType.SHARED) {
                folder.setUploadedBy(currentTask.getOwnerUserId());
            }
            UUID folderId = fileNodeRepository.save(folder).getId();
            currentTask.setImportRootNodeId(folderId);
            importTaskRepository.save(currentTask);
            return folderId;
        });
    }

    private UUID ensureRelativeFolders(
            StorageImportTask task,
            UUID rootFolderId,
            Path relativeParent,
            Map<String, UUID> folderCache
    ) {
        if (relativeParent == null || relativeParent.getNameCount() == 0) {
            return rootFolderId;
        }
        UUID parentId = rootFolderId;
        StringBuilder cacheKey = new StringBuilder();
        for (Path segment : relativeParent) {
            if (!cacheKey.isEmpty()) {
                cacheKey.append('/');
            }
            cacheKey.append(segment);
            String key = cacheKey.toString();
            UUID cached = folderCache.get(key);
            if (cached != null) {
                parentId = cached;
                continue;
            }
            parentId = createChildFolder(task, parentId, segment.toString());
            folderCache.put(key, parentId);
        }
        return parentId;
    }

    private UUID createChildFolder(StorageImportTask task, UUID parentId, String folderName) {
        return transactionTemplate.execute(status -> {
            StorageImportTask currentTask = requireTask(task.getId());
            SpaceType spaceType = resolveSpaceType(currentTask);
            fileNodeRepository.lockDirectoryTree(
                    spaceType == SpaceType.SHARED ? null : currentTask.getOwnerUserId(),
                    spaceType
            );
            FileNode parent = resolveParent(currentTask, parentId);
            if (isResumedRun(task.getId())) {
                Optional<UUID> reusable = ExternalImportResumeDetector.reusableFolder(
                        fileNodeRepository, currentTask, spaceType, parentId, folderName);
                if (reusable.isPresent()) {
                    return reusable.get();
                }
            }
            String availableName = ExternalImportNames.resolveAvailable(
                    fileNodeRepository, currentTask, spaceType, parentId, folderName);
            FileNode folder = new FileNode();
            folder.setOwnerUserId(currentTask.getOwnerUserId());
            folder.setParentId(parentId);
            folder.setNodeType(NodeType.FOLDER.getValue());
            folder.setName(availableName);
            folder.setNormalizedPath(resolveChildPath(parent, availableName));
            folder.setSizeBytes(0L);
            folder.setSourceType(SourceType.RCLONE.getValue());
            folder.setSpaceType(spaceType);
            if (spaceType == SpaceType.SHARED) {
                folder.setUploadedBy(currentTask.getOwnerUserId());
            }
            return fileNodeRepository.save(folder).getId();
        });
    }

    private void updateCompletedFile(
            UUID taskId,
            String currentFileName,
            long transferredBytes,
            int completedFiles
    ) {
        transactionTemplate.executeWithoutResult(status -> {
            StorageImportTask task = requireTask(taskId);
            if (ImportTaskStatus.CANCELLED.getValue().equals(task.getStatus())) {
                return;
            }
            task.setCurrentFileName(currentFileName);
            task.setTransferredBytes(transferredBytes);
            task.setCompletedFiles(completedFiles);
            importTaskRepository.save(task);
            int progress = task.getTotalFiles() <= 0
                    ? progressFromBytes(task.getTotalBytes(), transferredBytes)
                    : Math.max(10, Math.min(99, completedFiles * 100 / task.getTotalFiles()));
            taskRecordService.updateProgress(systemTaskId(task), progress);
        });
    }

    private void markCompleted(UUID taskId, UUID completedNodeId, long totalSize, int fileCount) {
        transactionTemplate.executeWithoutResult(status -> {
            StorageImportTask task = requireTask(taskId);
            if (ImportTaskStatus.CANCELLED.getValue().equals(task.getStatus())) {
                return;
            }
            // 共享空间已在每个文件入库的同一事务内记账，这里只结算个人空间预留；
            // 再做一次汇总入账会在重试后重复计入。
            if (SpaceType.SHARED != resolveSpaceType(task)) {
                storageQuotaService.settleReservation("EXTERNAL_IMPORT", task.getId(), totalSize);
            }
            task.setStatus(ImportTaskStatus.COMPLETED.getValue());
            task.setTransferredBytes(totalSize);
            task.setSpeedBytes(0L);
            task.setCompletedFiles(fileCount);
            task.setCurrentFileName(null);
            task.setCompletedFileId(completedNodeId);
            importTaskRepository.save(task);
            taskRecordService.markCompleted(systemTaskId(task), Map.of(
                    "completedFileId", completedNodeId == null ? "" : completedNodeId.toString(),
                    "totalBytes", totalSize,
                    "fileCount", fileCount
            ));
        });
    }

    /**
     * 终态结算：个人任务沿用预留结算（失败路径即释放差额）；共享任务在失败路径不入账。
     *
     * <p>共享账本把唯一记账点放在完成态的累计入库量上：失败路径也记一次的话，
     * 管理端重试后同一批字节会被计入两次（FAILED 是可再次领取的状态）。
     * 失败/取消时已入库的字节会短暂少计，由每十分钟的共享用量对账补齐。</p>
     */
    private void settleImportQuota(StorageImportTask task) {
        long importedBytes = ingressItemRepository.sumImportedBytesByTaskId(task.getId());
        if (SpaceType.SHARED == resolveSpaceType(task)) {
            return;
        }
        storageQuotaService.settleReservation("EXTERNAL_IMPORT", task.getId(), importedBytes);
    }

    private boolean isDirectoryTask(StorageImportTask task) {
        return ImportSourceKind.DIRECTORY == ImportSourceKind.fromValue(task.getSourceKind());
    }

    private String normalizeRclonePath(String sourcePath) {
        if (sourcePath == null || sourcePath.isBlank() || "/".equals(sourcePath)) {
            return "";
        }
        String normalized = sourcePath.startsWith("/") ? sourcePath.substring(1) : sourcePath;
        return normalized.endsWith("/") ? normalized.substring(0, normalized.length() - 1) : normalized;
    }

    private String resolveContainerImportPath(UUID taskId) {
        String root = localStorageSettings.importContainerRoot().replace('\\', '/');
        String normalizedRoot = root.endsWith("/") ? root.substring(0, root.length() - 1) : root;
        return normalizedRoot + "/" + taskId;
    }

    /**
     * 登记"提交后再投递索引与后处理任务"。
     *
     * <p>RabbitMQ 投递不受数据库事务回滚影响：在事务闭包里直接发，回滚后 Worker 仍会收到
     * 一个不存在的 FileNode/FileObject，产生幽灵索引与注定失败的任务。AGENTS 要求耗时任务
     * 先落任务记录、提交后再投递，这里按 {@code FileIngressPromotionService} 同一范式处理。
     * 没有事务同步在跑时（无事务上下文的调用路径）保持原语义直接投递。
     *
     * <p>包内可见只为让单测能分别断言"提交前不投递 / 提交后投递"两条分支。
     *
     * @param fileNode 已落库的文件节点
     * @param object   已落库的文件对象
     */
    void registerUploadEvents(FileNode fileNode, FileObject object) {
        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
            publishFileUploaded(fileNode, object);
            return;
        }
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCommit() {
                publishFileUploaded(fileNode, object);
            }
        });
    }

    private void publishFileUploaded(FileNode fileNode, FileObject object) {
        FileUploadedEvent event = new FileUploadedEvent(
                fileNode.getId(),
                object.getId(),
                fileNode.getOwnerUserId(),
                object.getBucketName(),
                object.getObjectKey(),
                fileNode.getName(),
                fileNode.getMimeType(),
                fileNode.getSizeBytes(),
                Instant.now()
        );
        postProcessingTaskService.enqueueMediaAutoImport(event);
        // 与上传、版本保存走同一后处理管线：索引、文本提取与缩略图都要落 sys_tasks 记录，
        // 否则 Worker 侧失败既不会重试也不会进死信。
        postProcessingTaskService.enqueuePostProcess(event, fileNode.getMimeType());
    }

    // ========== 辅助方法 ==========

    private boolean isCancelled(UUID taskId) {
        return Boolean.TRUE.equals(transactionTemplate.execute(status ->
                importTaskRepository.findById(taskId)
                        .map(task -> ImportTaskStatus.CANCELLED.getValue().equals(task.getStatus()))
                        .orElse(true)
        ));
    }

    private void markCancelled(UUID taskId) {
        transactionTemplate.executeWithoutResult(status -> {
            StorageImportTask task = requireTask(taskId);
            settleImportQuota(task);
            task.setStatus(ImportTaskStatus.CANCELLED.getValue());
            task.setSpeedBytes(0L);
            importTaskRepository.save(task);
            taskRecordService.markCancelled(systemTaskId(task));
        });
    }

    private void markFailed(UUID taskId, String errorSummary) {
        markFailed(taskId, errorSummary, null);
    }

    private void markFailed(UUID taskId, String errorSummary, String stackSummary) {
        transactionTemplate.executeWithoutResult(status -> {
            StorageImportTask task = requireTask(taskId);
            if (ImportTaskStatus.CANCELLED.getValue().equals(task.getStatus())) {
                return;
            }
            settleImportQuota(task);
            task.setStatus(ImportTaskStatus.FAILED.getValue());
            task.setSpeedBytes(0L);
            task.setErrorSummary(errorSummary);
            importTaskRepository.save(task);
            taskRecordService.markFailed(systemTaskId(task), errorSummary, stackSummary);
        });
        // 发送失败通知
        StorageImportTask failedTask = importTaskRepository.findById(taskId).orElse(null);
        if (failedTask != null) {
            notificationService.notifyOrLog(failedTask.getOwnerUserId(), "TASK_FAILED",
                    "文件导入失败", "导入失败: " + errorSummary,
                    Map.of("taskId", taskId.toString()));
        }
    }

    private StorageImportTask requireTask(UUID taskId) {
        return importTaskRepository.findById(taskId)
                .orElseThrow(() -> new BusinessException(ErrorCode.TASK_NOT_FOUND, "导入任务不存在"));
    }

    private UUID systemTaskId(StorageImportTask task) {
        return task.getTaskId() == null ? task.getId() : task.getTaskId();
    }

    private int progressFromBytes(long totalBytes, long transferredBytes) {
        if (totalBytes <= 0L) {
            return 10;
        }
        long progress = transferredBytes * 100L / totalBytes;
        return (int) Math.max(10L, Math.min(99L, progress));
    }

    private FileNode resolveParent(StorageImportTask task, UUID parentId) {
        if (parentId == null) {
            return null;
        }
        if (resolveSpaceType(task) == SpaceType.SHARED) {
            return fileNodeRepository.findByIdAndSpaceTypeAndDeletedFalse(parentId, SpaceType.SHARED)
                    .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "共享空间父级文件夹不存在"));
        }
        return fileNodeRepository.findByIdAndOwnerUserIdAndDeletedFalse(parentId, task.getOwnerUserId())
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "父级文件夹不存在"));
    }

    private SpaceType resolveSpaceType(StorageImportTask task) {
        try {
            return SpaceType.fromValue(task.getSpaceType());
        } catch (IllegalArgumentException exception) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "导入目标空间不合法");
        }
    }

    private String resolveChildPath(FileNode parent, String childName) {
        if (parent == null) {
            return "/" + childName;
        }
        return parent.getNormalizedPath() + "/" + childName;
    }
}
