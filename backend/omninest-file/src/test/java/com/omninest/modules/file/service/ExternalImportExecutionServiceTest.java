package com.omninest.modules.file.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.common.error.BusinessException;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.rclone.RcloneGateway;
import com.omninest.common.storage.LocalExternalStorageSettings;
import com.omninest.common.storage.ObjectStorageBuckets;
import com.omninest.common.storage.ObjectStorageClient;
import com.omninest.common.storage.ObjectStorageKey;
import com.omninest.modules.file.config.FileTransferLimitsProperties;
import com.omninest.modules.file.domain.FileNode;
import com.omninest.modules.file.domain.FileObject;
import com.omninest.modules.file.domain.ImportSourceKind;
import com.omninest.modules.file.domain.ImportTaskStatus;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.file.domain.StorageExternalAccount;
import com.omninest.modules.file.domain.StorageImportTask;
import com.omninest.modules.file.event.ExternalImportRequestedEvent;
import com.omninest.modules.file.service.FileIngressSafetyService.InspectionResult;
import com.omninest.common.security.MalwareScanGateway.Status;
import com.omninest.modules.file.repository.FileNodeRepository;
import com.omninest.modules.file.repository.FileObjectRepository;
import com.omninest.modules.file.repository.StorageExternalAccountRepository;
import com.omninest.modules.file.repository.FileIngressItemRepository;
import com.omninest.modules.file.repository.StorageImportTaskRepository;
import com.omninest.modules.notification.service.NotificationService;
import com.omninest.modules.quota.service.StorageQuotaService;
import com.omninest.modules.task.service.TaskRecordService;
import com.omninest.modules.task.service.TaskHeartbeatRunner;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.function.Consumer;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.mockito.Mockito;
import org.springframework.transaction.TransactionStatus;
import org.springframework.transaction.support.TransactionCallback;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * ExternalImportExecutionService 单元测试。
 *
 * @author OmniNest
 */
class ExternalImportExecutionServiceTest {

    private static final UUID TASK_ID = UUID.fromString("10000000-0000-0000-0000-000000000001");
    private static final UUID ACCOUNT_ID = UUID.fromString("20000000-0000-0000-0000-000000000001");
    private static final UUID OWNER_ID = UUID.fromString("30000000-0000-0000-0000-000000000001");

    private final StorageImportTaskRepository importTaskRepository =
            mock(StorageImportTaskRepository.class);
    private final FileIngressItemRepository ingressItemRepository =
            mock(FileIngressItemRepository.class);
    private final StorageExternalAccountRepository accountRepository =
            mock(StorageExternalAccountRepository.class);
    private final FileNodeRepository fileNodeRepository = mock(FileNodeRepository.class);
    private final FileObjectRepository fileObjectRepository = mock(FileObjectRepository.class);
    private final StorageQuotaService storageQuotaService = mock(StorageQuotaService.class);
    private final ObjectStorageClient objectStorageClient = mock(ObjectStorageClient.class);
    private final FilePostProcessingTaskService postProcessingTaskService =
            mock(FilePostProcessingTaskService.class);
    private final RcloneGateway rcloneGateway = mock(RcloneGateway.class);
    private final LocalExternalStorageSettings localStorageSettings = mock(LocalExternalStorageSettings.class);
    private final ExternalStorageService externalStorageService = mock(ExternalStorageService.class);
    private final ObjectStorageBuckets objectStorageBuckets = mock(ObjectStorageBuckets.class);
    private final TransactionTemplate transactionTemplate = mock(TransactionTemplate.class);
    private final NotificationService notificationService = mock(NotificationService.class);
    private final TaskRecordService taskRecordService = mock(TaskRecordService.class);
    private final BoundedFileTreeScanner fileTreeScanner = fileTreeScanner();
    private final FileIngressSafetyService ingressSafetyService = mock(FileIngressSafetyService.class);
    private final FileIngressLifecycleService ingressLifecycleService = mock(FileIngressLifecycleService.class);

    private final ExternalImportExecutionService service = new ExternalImportExecutionService(
            importTaskRepository, ingressItemRepository, accountRepository, fileNodeRepository, fileObjectRepository,
            storageQuotaService, mock(SharedSpaceQuotaService.class), objectStorageClient, postProcessingTaskService,
            rcloneGateway, localStorageSettings, externalStorageService,
            objectStorageBuckets, transactionTemplate, notificationService, taskRecordService,
            mock(TaskHeartbeatRunner.class), fileTreeScanner, ingressSafetyService, ingressLifecycleService
    );

    private static BoundedFileTreeScanner fileTreeScanner() {
        return new BoundedFileTreeScanner(new FileTransferLimitsProperties());
    }

    @BeforeEach
    void setUpTaskClaim() {
        when(taskRecordService.claimForExecution(any(UUID.class), any(String.class))).thenReturn(true);
        when(objectStorageBuckets.quarantine()).thenReturn("file-quarantine");
        when(ingressLifecycleService.open(any())).thenReturn(UUID.randomUUID());
        when(ingressSafetyService.inspect(any(ObjectStorageKey.class), anyLong(), any(), anyString(), any(UUID.class)))
                .thenReturn(new InspectionResult(Status.CLEAN, "文件安全", "0".repeat(64)));
    }

    @Test
    void execute_throwsWhenAccountNotFound() throws Exception {
        // 模拟 TransactionTemplate 直接执行回调（markRunning 使用）
        when(transactionTemplate.execute(any())).thenAnswer(invocation -> {
            TransactionCallback<?> callback = invocation.getArgument(0);
            return callback.doInTransaction(null);
        });

        // 构造 QUEUED 状态的导入任务
        StorageImportTask task = new StorageImportTask();
        task.setId(TASK_ID);
        task.setOwnerUserId(OWNER_ID);
        task.setExternalAccountId(ACCOUNT_ID);
        task.setSourcePath("/mnt/local/test.mp4");
        task.setFileName("test.mp4");
        task.setStatus(ImportTaskStatus.QUEUED.getValue());
        when(importTaskRepository.findById(TASK_ID)).thenReturn(Optional.of(task));
        when(importTaskRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));

        Method updateProgress = ExternalImportExecutionService.class
                .getDeclaredMethod("updateTransferredBytes", UUID.class, long.class);
        updateProgress.setAccessible(true);
        updateProgress.invoke(service, TASK_ID, 1L);
        Field throttleField = ExternalImportExecutionService.class.getDeclaredField("progressThrottle");
        throttleField.setAccessible(true);
        @SuppressWarnings("unchecked")
        Map<UUID, Object> throttle = (Map<UUID, Object>) throttleField.get(service);
        assertThat(throttle).containsKey(TASK_ID);

        // 模拟外部存储账户不存在
        when(accountRepository.findById(ACCOUNT_ID)).thenReturn(Optional.empty());

        // 执行并验证异常
        ExternalImportRequestedEvent event = new ExternalImportRequestedEvent(TASK_ID);
        assertThatThrownBy(() -> service.execute(event))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("外部存储账户不存在");

        // 验证账户查询被正确调用
        verify(accountRepository).findById(ACCOUNT_ID);
        assertThat(throttle).doesNotContainKey(TASK_ID);
    }

    @Test
    void execute_rejectsLocalProvider() throws Exception {
        when(transactionTemplate.execute(any())).thenAnswer(invocation -> {
            TransactionCallback<?> callback = invocation.getArgument(0);
            return callback.doInTransaction(null);
        });
        Mockito.doAnswer(invocation -> {
            @SuppressWarnings("unchecked")
            Consumer<TransactionStatus> callback =
                    (Consumer<TransactionStatus>) invocation.getArgument(0);
            callback.accept(null);
            return null;
        }).when(transactionTemplate).executeWithoutResult(any());

        StorageImportTask task = new StorageImportTask();
        task.setId(TASK_ID);
        task.setOwnerUserId(OWNER_ID);
        task.setExternalAccountId(ACCOUNT_ID);
        task.setSourcePath("movies/a.mkv");
        task.setFileName("a.mkv");
        task.setStatus(ImportTaskStatus.QUEUED.getValue());
        when(importTaskRepository.findById(TASK_ID)).thenReturn(Optional.of(task));
        when(importTaskRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));

        StorageExternalAccount account = new StorageExternalAccount();
        account.setId(ACCOUNT_ID);
        account.setOwnerUserId(OWNER_ID);
        account.setProvider("LOCAL");
        account.setEncryptedCredentials("{\"path\":\"/mnt/local\"}");
        account.setStatus("ACTIVE");
        when(accountRepository.findById(ACCOUNT_ID)).thenReturn(Optional.of(account));

        service.execute(new ExternalImportRequestedEvent(TASK_ID));

        verify(objectStorageClient, Mockito.never()).putObject(any(), any(), any(long.class), any());
        assertThat(task.getStatus()).isEqualTo(ImportTaskStatus.FAILED.getValue());
    }

    @Test
    void execute_reclaimsTaskLeftInProgressByCrashedWorker() {
        when(transactionTemplate.execute(any())).thenAnswer(invocation -> {
            TransactionCallback<?> callback = invocation.getArgument(0);
            return callback.doInTransaction(null);
        });
        Mockito.doAnswer(invocation -> {
            @SuppressWarnings("unchecked")
            Consumer<TransactionStatus> callback =
                    (Consumer<TransactionStatus>) invocation.getArgument(0);
            callback.accept(null);
            return null;
        }).when(transactionTemplate).executeWithoutResult(any());

        // 崩溃恢复/重试只重置 sys_tasks，业务表停在执行中状态；重入必须继续执行。
        StorageImportTask task = new StorageImportTask();
        task.setId(TASK_ID);
        task.setOwnerUserId(OWNER_ID);
        task.setExternalAccountId(ACCOUNT_ID);
        task.setSourcePath("movies/a.mkv");
        task.setFileName("a.mkv");
        task.setStatus(ImportTaskStatus.TRANSFERRING.getValue());
        when(importTaskRepository.findById(TASK_ID)).thenReturn(Optional.of(task));
        when(importTaskRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));

        StorageExternalAccount account = new StorageExternalAccount();
        account.setId(ACCOUNT_ID);
        account.setOwnerUserId(OWNER_ID);
        account.setProvider("LOCAL");
        account.setEncryptedCredentials("{\"path\":\"/mnt/local\"}");
        account.setStatus("ACTIVE");
        when(accountRepository.findById(ACCOUNT_ID)).thenReturn(Optional.of(account));

        service.execute(new ExternalImportRequestedEvent(TASK_ID));

        verify(taskRecordService).claimForExecution(TASK_ID, "SCANNING");
        assertThat(task.getStatus()).isEqualTo(ImportTaskStatus.FAILED.getValue());
        assertThat(task.getErrorSummary()).contains("本地目录导入已停用");
    }

    @Test
    void execute_usesFileCopyForRcloneFileSource() throws Exception {
        when(transactionTemplate.execute(any())).thenAnswer(invocation -> {
            TransactionCallback<?> callback = invocation.getArgument(0);
            return callback.doInTransaction(null);
        });
        Mockito.doAnswer(invocation -> {
            @SuppressWarnings("unchecked")
            Consumer<TransactionStatus> callback =
                    (Consumer<TransactionStatus>) invocation.getArgument(0);
            callback.accept(null);
            return null;
        }).when(transactionTemplate).executeWithoutResult(any());

        Path importRoot = Files.createTempDirectory("omni-rclone-import-test");
        try {
            StorageImportTask task = new StorageImportTask();
            task.setId(TASK_ID);
            task.setOwnerUserId(OWNER_ID);
            task.setExternalAccountId(ACCOUNT_ID);
            task.setSourcePath("series/episode-01.mkv");
            task.setSourceKind(ImportSourceKind.FILE.getValue());
            task.setFileName("episode-01.mkv");
            task.setStatus(ImportTaskStatus.QUEUED.getValue());
            when(importTaskRepository.findById(TASK_ID)).thenReturn(Optional.of(task));
            when(importTaskRepository.save(any())).thenAnswer(invocation -> invocation.getArgument(0));

            StorageExternalAccount account = new StorageExternalAccount();
            account.setId(ACCOUNT_ID);
            account.setOwnerUserId(OWNER_ID);
            account.setProvider("S3");
            account.setStatus("ACTIVE");
            when(accountRepository.findById(ACCOUNT_ID)).thenReturn(Optional.of(account));
            when(externalStorageService.resolveFs(account)).thenReturn("remote:");
            when(localStorageSettings.importHostRoot()).thenReturn(importRoot.toString());
            when(localStorageSettings.importContainerRoot()).thenReturn("/mnt/imports");
            when(rcloneGateway.startFileCopy(
                    eq("remote:"),
                    eq("series/episode-01.mkv"),
                    eq("local:/mnt/imports/" + TASK_ID),
                    eq("episode-01.mkv"),
                    eq("import-" + TASK_ID)
            )).thenReturn(42);
            when(rcloneGateway.queryJobStatus(42)).thenReturn(
                    new RcloneGateway.JobStatus(true, true, null)
            );

            service.execute(new ExternalImportRequestedEvent(TASK_ID));

            verify(rcloneGateway).startFileCopy(
                    "remote:",
                    "series/episode-01.mkv",
                    "local:/mnt/imports/" + TASK_ID,
                    "episode-01.mkv",
                    "import-" + TASK_ID
            );
        } finally {
            Files.deleteIfExists(importRoot);
        }
    }

    @Test
    void importPersistsMagicByteMimeTypeInsteadOfTheGuessedOne() throws Exception {
        stubTransactionPassthrough();
        when(objectStorageBuckets.userFiles()).thenReturn("files");
        when(ingressSafetyService.inspect(any(ObjectStorageKey.class), anyLong(), any(), anyString(), any(UUID.class)))
                .thenReturn(new InspectionResult(Status.CLEAN, "文件安全", "0".repeat(64), 8L, "video/mp4"));

        StorageImportTask task = importTask();
        when(importTaskRepository.findById(TASK_ID)).thenReturn(Optional.of(task));
        when(fileObjectRepository.save(any(FileObject.class))).thenAnswer(invocation -> {
            FileObject object = invocation.getArgument(0);
            object.setId(UUID.fromString("40000000-0000-0000-0000-000000000002"));
            return object;
        });
        when(fileNodeRepository.save(any(FileNode.class))).thenAnswer(invocation -> invocation.getArgument(0));

        Path staged = Files.createTempFile("omni-import-mime-", ".mkv");
        try {
            Files.write(staged, "01234567".getBytes());
            Method importSingleFile = ExternalImportExecutionService.class.getDeclaredMethod(
                    "importSingleFile",
                    StorageImportTask.class, UUID.class, String.class, Path.class, long.class, long.class);
            importSingleFile.setAccessible(true);
            importSingleFile.invoke(service, task, null, "episode-01.mkv", staged, 8L, 0L);
        } finally {
            Files.deleteIfExists(staged);
        }

        // 外部来源没有客户端申报，入库类型必须取扫描阶段的魔数结果。
        ArgumentCaptor<FileObject> objectCaptor = ArgumentCaptor.forClass(FileObject.class);
        verify(fileObjectRepository).save(objectCaptor.capture());
        assertThat(objectCaptor.getValue().getMimeType()).isEqualTo("video/mp4");
        ArgumentCaptor<FileNode> nodeCaptor = ArgumentCaptor.forClass(FileNode.class);
        verify(fileNodeRepository).save(nodeCaptor.capture());
        assertThat(nodeCaptor.getValue().getMimeType()).isEqualTo("video/mp4");
        verify(objectStorageClient).copyObject(any(ObjectStorageKey.class), any(ObjectStorageKey.class),
                eq("video/mp4"));
    }

    @Test
    void importKeepsGuessedMimeTypeWhenMagicSniffingHasNoConclusion() {
        assertThat(ExternalImportFiles.resolveDetectedMimeType("a.mkv", "video/x-matroska", null))
                .isEqualTo("video/x-matroska");
        assertThat(ExternalImportFiles.resolveDetectedMimeType("a.mkv", "video/x-matroska", "video/x-matroska"))
                .isEqualTo("video/x-matroska");
        assertThat(ExternalImportFiles.resolveDetectedMimeType("a.mkv", "video/x-matroska", "video/mp4"))
                .isEqualTo("video/mp4");
    }

    @Test
    void freshImportStillCreatesCopyWhenSameContentAlreadyExists() throws Exception {
        stubSameContentExistingNode();

        Path staged = Files.createTempFile("omni-import-fresh-", ".mkv");
        try {
            Files.write(staged, "01234567".getBytes());
            invokeImportSingleFile(staged);
        } finally {
            Files.deleteIfExists(staged);
        }

        // 首次导入是显式意图：目标里已有同内容文件也必须按改名规则新建副本。
        ArgumentCaptor<FileNode> nodeCaptor = ArgumentCaptor.forClass(FileNode.class);
        verify(fileNodeRepository).save(nodeCaptor.capture());
        assertThat(nodeCaptor.getValue().getName()).isEqualTo("episode-01 (1).mkv");
    }

    @Test
    void resumedImportSkipsSameContentExistingNode() throws Exception {
        stubSameContentExistingNode();
        markResumedRun();

        Path staged = Files.createTempFile("omni-import-resume-", ".mkv");
        try {
            Files.write(staged, "01234567".getBytes());
            Method importSingleFile = importSingleFileMethod();
            FileNode result = (FileNode) importSingleFile.invoke(service, importTask(), null,
                    "episode-01.mkv", staged, 8L, 0L);
            assertThat(result.getId()).isEqualTo(UUID.fromString("40000000-0000-0000-0000-000000000001"));
        } finally {
            Files.deleteIfExists(staged);
        }

        // 重入只跳过已入库的那一份，不得再写节点或对象。
        verify(fileNodeRepository, never()).save(any(FileNode.class));
        verify(fileObjectRepository, never()).save(any(FileObject.class));
    }

    private Method importSingleFileMethod() throws NoSuchMethodException {
        Method importSingleFile = ExternalImportExecutionService.class.getDeclaredMethod(
                "importSingleFile",
                StorageImportTask.class, UUID.class, String.class, Path.class, long.class, long.class);
        importSingleFile.setAccessible(true);
        return importSingleFile;
    }

    private void invokeImportSingleFile(Path staged) throws Exception {
        importSingleFileMethod().invoke(service, importTask(), null, "episode-01.mkv", staged, 8L, 0L);
    }

    @SuppressWarnings("unchecked")
    private void markResumedRun() throws Exception {
        Field resumedField = ExternalImportExecutionService.class.getDeclaredField("resumedRuns");
        resumedField.setAccessible(true);
        ((Map<UUID, Boolean>) resumedField.get(service)).put(TASK_ID, Boolean.TRUE);
    }

    private void stubSameContentExistingNode() {
        stubTransactionPassthrough();
        when(objectStorageBuckets.userFiles()).thenReturn("files");
        when(objectStorageBuckets.quarantine()).thenReturn("file-quarantine");
        when(ingressSafetyService.inspect(any(ObjectStorageKey.class), anyLong(), any(), anyString(), any(UUID.class)))
                .thenReturn(new InspectionResult(Status.CLEAN, "文件安全",
                        "924592b9b103f14f833faafb67f480691f01988aa457c0061769f58cd47311bc", 8L, "video/mp4"));

        FileNode existing = new FileNode();
        existing.setId(UUID.fromString("40000000-0000-0000-0000-000000000001"));
        existing.setOwnerUserId(OWNER_ID);
        existing.setName("episode-01.mkv");
        existing.setCurrentObjectId(UUID.fromString("40000000-0000-0000-0000-000000000002"));
        when(fileNodeRepository.findFirstByOwnerUserIdAndSpaceTypeAndParentIdIsNullAndNameAndDeletedFalse(
                OWNER_ID, SpaceType.PERSONAL, "episode-01.mkv"))
                .thenReturn(Optional.of(existing));
        when(fileNodeRepository.existsByOwnerUserIdAndSpaceTypeAndParentIdIsNullAndNameAndDeletedFalse(
                OWNER_ID, SpaceType.PERSONAL, "episode-01.mkv"))
                .thenReturn(true);
        FileObject existingObject = new FileObject();
        existingObject.setId(UUID.fromString("40000000-0000-0000-0000-000000000002"));
        existingObject.setSha256("924592b9b103f14f833faafb67f480691f01988aa457c0061769f58cd47311bc");
        when(fileObjectRepository.findById(UUID.fromString("40000000-0000-0000-0000-000000000002")))
                .thenReturn(Optional.of(existingObject));
        when(importTaskRepository.findById(TASK_ID)).thenAnswer(invocation -> Optional.of(importTask()));
        when(fileObjectRepository.save(any(FileObject.class))).thenAnswer(invocation -> {
            FileObject object = invocation.getArgument(0);
            object.setId(UUID.fromString("40000000-0000-0000-0000-000000000003"));
            return object;
        });
        when(fileNodeRepository.save(any(FileNode.class))).thenAnswer(invocation -> invocation.getArgument(0));
    }

    private StorageImportTask importTask() {
        StorageImportTask task = new StorageImportTask();
        task.setId(TASK_ID);
        task.setOwnerUserId(OWNER_ID);
        task.setExternalAccountId(ACCOUNT_ID);
        task.setFileName("episode-01.mkv");
        task.setSpaceType("PERSONAL");
        task.setStatus(ImportTaskStatus.QUEUED.getValue());
        return task;
    }

    private void stubTransactionPassthrough() {
        when(transactionTemplate.execute(any())).thenAnswer(invocation -> {
            TransactionCallback<?> callback = invocation.getArgument(0);
            return callback.doInTransaction(null);
        });
        Mockito.doAnswer(invocation -> {
            @SuppressWarnings("unchecked")
            Consumer<TransactionStatus> callback = (Consumer<TransactionStatus>) invocation.getArgument(0);
            callback.accept(null);
            return null;
        }).when(transactionTemplate).executeWithoutResult(any());
    }

    private static FileNode uploadedNode() {
        FileNode node = new FileNode();
        node.setId(UUID.fromString("40000000-0000-0000-0000-000000000001"));
        node.setOwnerUserId(OWNER_ID);
        node.setName("episode-01.mkv");
        node.setMimeType("video/x-matroska");
        node.setSizeBytes(10L);
        return node;
    }

    private static FileObject uploadedObject() {
        FileObject object = new FileObject();
        object.setId(UUID.fromString("40000000-0000-0000-0000-000000000002"));
        object.setBucketName("files");
        object.setObjectKey("raw/episode-01.mkv");
        return object;
    }

    @Test
    void uploadEventsArePublishedOnlyAfterCommit() {
        // 事务闭包内直接投 MQ 会让回滚后的 Worker 收到不存在的节点：
        // 有事务同步在跑时必须等到提交之后再投。
        TransactionSynchronizationManager.initSynchronization();
        try {
            service.registerUploadEvents(uploadedNode(), uploadedObject());

            verify(postProcessingTaskService, Mockito.never())
                    .enqueuePostProcess(any(), anyString());

            TransactionSynchronizationManager.getSynchronizations()
                    .forEach(TransactionSynchronization::afterCommit);

            verify(postProcessingTaskService).enqueueMediaAutoImport(any());
            verify(postProcessingTaskService).enqueuePostProcess(any(), eq("video/x-matroska"));
        } finally {
            TransactionSynchronizationManager.clearSynchronization();
        }
    }

    @Test
    void uploadEventsArePublishedImmediatelyWithoutTransactionSynchronization() {
        service.registerUploadEvents(uploadedNode(), uploadedObject());

        verify(postProcessingTaskService).enqueueMediaAutoImport(any());
        verify(postProcessingTaskService).enqueuePostProcess(any(), eq("video/x-matroska"));
    }

    @Test
    void execute_abortsBeforeRcloneDownloadWhenStatExceedsQuotaGuard() {
        stubTransactionPassthrough();
        when(localStorageSettings.importHostRoot()).thenReturn(System.getProperty("java.io.tmpdir"));
        when(localStorageSettings.importContainerRoot()).thenReturn("/tmp/import");
        StorageImportTask task = new StorageImportTask();
        task.setId(TASK_ID);
        task.setOwnerUserId(OWNER_ID);
        task.setExternalAccountId(ACCOUNT_ID);
        task.setSourcePath("/movies/huge.mkv");
        task.setFileName("huge.mkv");
        task.setSourceKind(ImportSourceKind.FILE.getValue());
        task.setSpaceType(SpaceType.PERSONAL.getValue());
        task.setStatus(ImportTaskStatus.QUEUED.getValue());
        when(importTaskRepository.findById(TASK_ID)).thenReturn(Optional.of(task));
        when(importTaskRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));

        StorageExternalAccount account = new StorageExternalAccount();
        account.setId(ACCOUNT_ID);
        account.setOwnerUserId(OWNER_ID);
        account.setProvider("WEBDAV");
        account.setStatus("ACTIVE");
        when(accountRepository.findById(ACCOUNT_ID)).thenReturn(Optional.of(account));
        when(externalStorageService.resolveFs(account)).thenReturn("ext_1:");
        when(rcloneGateway.stat("ext_1:", "movies/huge.mkv"))
                .thenReturn(new RcloneGateway.DirectoryEntry(
                        "huge.mkv", "movies/huge.mkv", false, 50L * 1024 * 1024 * 1024,
                        null, "video/x-matroska", null, Map.of()));
        Mockito.doThrow(new BusinessException(ErrorCode.FILE_QUOTA_EXCEEDED, "存储配额不足"))
                .when(storageQuotaService).checkQuota(OWNER_ID, 50L * 1024 * 1024 * 1024);

        service.execute(new ExternalImportRequestedEvent(TASK_ID));

        verify(rcloneGateway, never()).startFileCopy(any(), any(), any(), any(), any());
        assertThat(task.getStatus()).isEqualTo(ImportTaskStatus.FAILED.getValue());
    }

    @Test
    void execute_stopsRcloneJobWhenTransferStatsExceedQuotaGuard() {
        stubTransactionPassthrough();
        when(localStorageSettings.importHostRoot()).thenReturn(System.getProperty("java.io.tmpdir"));
        when(localStorageSettings.importContainerRoot()).thenReturn("/tmp/import");
        StorageImportTask task = new StorageImportTask();
        task.setId(TASK_ID);
        task.setOwnerUserId(OWNER_ID);
        task.setExternalAccountId(ACCOUNT_ID);
        task.setSourcePath("/movies/grow.mkv");
        task.setFileName("grow.mkv");
        task.setSourceKind(ImportSourceKind.FILE.getValue());
        task.setSpaceType(SpaceType.PERSONAL.getValue());
        task.setStatus(ImportTaskStatus.QUEUED.getValue());
        when(importTaskRepository.findById(TASK_ID)).thenReturn(Optional.of(task));
        when(importTaskRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));

        StorageExternalAccount account = new StorageExternalAccount();
        account.setId(ACCOUNT_ID);
        account.setOwnerUserId(OWNER_ID);
        account.setProvider("WEBDAV");
        account.setStatus("ACTIVE");
        when(accountRepository.findById(ACCOUNT_ID)).thenReturn(Optional.of(account));
        when(externalStorageService.resolveFs(account)).thenReturn("ext_1:");
        when(rcloneGateway.stat("ext_1:", "movies/grow.mkv")).thenReturn(null);
        when(rcloneGateway.startFileCopy(any(), any(), any(), any(), any())).thenReturn(42);
        when(rcloneGateway.queryJobStatus(42)).thenReturn(new RcloneGateway.JobStatus(false, false, null));
        when(rcloneGateway.queryTransferStats("import-" + TASK_ID))
                .thenReturn(new RcloneGateway.TransferStats(10_000_000L, 5_000_000L, 1_000_000L));
        Mockito.doThrow(new BusinessException(ErrorCode.FILE_QUOTA_EXCEEDED, "存储配额不足"))
                .when(storageQuotaService).checkQuota(OWNER_ID, 10_000_000L);

        service.execute(new ExternalImportRequestedEvent(TASK_ID));

        verify(rcloneGateway, Mockito.atLeastOnce()).stopJob(42);
        assertThat(task.getStatus()).isEqualTo(ImportTaskStatus.FAILED.getValue());
    }

}

