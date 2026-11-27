package com.omninest.modules.user.service;

import com.omninest.modules.user.service.AdminHealthProbeCache.HealthSnapshot;
import com.omninest.common.enums.ErrorCode;
import com.omninest.modules.task.domain.TaskRecord;
import com.omninest.modules.task.domain.TaskStatus;
import com.omninest.common.error.BusinessException;
import com.omninest.common.runtime.WorkerRuntimeRegistry;
import com.omninest.common.runtime.WorkerRuntimeState;
import com.omninest.common.security.Permissions;
import com.omninest.common.storage.ObjectStorageBuckets;
import com.omninest.modules.configcenter.dto.ConfigEntryDto;
import com.omninest.modules.configcenter.dto.ConfigHistoryDto;
import com.omninest.modules.configcenter.service.ConfigCenterService;
import com.omninest.modules.task.service.TaskRecordService;
import com.omninest.modules.task.service.TaskRedispatchService;
import com.omninest.modules.task.support.TaskSensitiveTextMasker;
import com.omninest.modules.user.domain.AuthActiveSession;
import com.omninest.modules.user.domain.AuthLoginAudit;
import com.omninest.modules.user.domain.AuthUser;
import com.omninest.modules.user.domain.AuditLog;
import com.omninest.modules.user.dto.AdminConsoleSummaryDto;
import com.omninest.modules.user.dto.AdminOperationsDto;
import com.omninest.modules.user.dto.AdminOperationDescription;
import com.omninest.modules.user.port.ExternalStorageAccountSummary;
import com.omninest.modules.user.port.ExternalStorageAdministration;
import com.omninest.modules.user.repository.ActiveSessionRepository;
import com.omninest.modules.user.repository.AdminConsoleMetricsRepository;
import com.omninest.modules.user.repository.AuditLogAdminRepository;
import com.omninest.modules.user.repository.AuthLoginAuditRepository;
import com.omninest.modules.user.repository.AuthUserRepository;
import com.omninest.modules.user.repository.TaskRecordAdminRepository;
import jakarta.persistence.NoResultException;
import org.springframework.dao.EmptyResultDataAccessException;
import java.lang.management.ManagementFactory;
import java.sql.Timestamp;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.function.IntSupplier;
import org.springframework.data.domain.PageRequest;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.health.actuate.endpoint.HealthEndpoint;
import org.springframework.boot.health.contributor.Status;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * 管理控制台操作服务。
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class AdminOperationsService {
    private static final int DEFAULT_TASK_LIMIT = 100;
    private static final int DEFAULT_LOG_LIMIT = 100;
    private static final int DEFAULT_SESSION_LIMIT = 500;
    private static final int DEFAULT_LOGIN_AUDIT_LIMIT = 500;
    private static final Set<String> RETRYABLE_TASK_STATUS = Set.of(
            TaskStatus.FAILED.getValue(),
            TaskStatus.CANCELLED.getValue(),
            TaskStatus.DLQ.getValue()
    );
    /**
     * 允许管理员取消的任务状态：消息已投递但尚未被消费者领取。
     * DISCARDED 是管理员显式丢弃的死信终态，不参与重试。
     */
    private static final Set<String> CANCELLABLE_TASK_STATUS = Set.of(
            TaskStatus.QUEUED.getValue(),
            TaskStatus.RETRY_WAIT.getValue()
    );
    private static final String TASK_CANCEL_REASON = "cancelled by admin";
    private final AuthUserRepository authUserRepository;
    private final ConfigCenterService configCenterService;
    private final AdminConsoleMetricsRepository metricsRepository;
    private final TaskRecordAdminRepository taskRecordRepository;
    private final ExternalStorageAdministration externalStorageAdministration;
    private final AuditLogAdminRepository auditLogAdminRepository;
    private final AdminAuditLogService auditLogService;
    private final TaskRedispatchService taskRedispatchService;
    private final TaskRecordService taskRecordService;
    private final ObjectStorageBuckets objectStorageBuckets;
    private final HealthEndpoint healthEndpoint;

    /** 健康探测短时缓存：内联初始化，避免改变 RequiredArgsConstructor 的签名。 */
    private final AdminHealthProbeCache healthProbeCache = new AdminHealthProbeCache();
    private final ActiveSessionRepository activeSessionRepository;
    private final AuthLoginAuditRepository loginAuditRepository;
    private final SessionRevocationService sessionRevocationService;
    private final AdminActorGuard adminActorGuard;
    private final SystemMetricsCollector systemMetricsCollector;
    private final WorkerRuntimeRegistry workerRuntimeRegistry;
    private final SystemInstanceConfigService systemInstanceConfigService;
    private final TransactionTemplate transactionTemplate;

    private static final int CLEANUP_BATCH_SIZE = 1000;
    private static final int CLEANUP_MAX_BATCHES = 100;

    public AdminOperationsDto.ConfigManagementView configs() {
        return new AdminOperationsDto.ConfigManagementView(configCenterService.list());
    }

    @Transactional(rollbackFor = Exception.class)
    public ConfigEntryDto updateConfig(UUID actorUserId, String key, AdminOperationsDto.UpdateConfigRequest request) {
        adminActorGuard.requireFreshAdminActor(actorUserId, Permissions.SYSTEM_CONFIG_MANAGE);
        // 先取旧值上下文，敏感配置的旧值与新值在入审计载荷前统一掩码。
        ConfigCenterService.ConfigAuditContext auditContext = configCenterService.auditContext(key);
        ConfigEntryDto updated = configCenterService.update(key, request.value(), request.reason(), actorUserId);
        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("key", key);
        payload.put("oldValue", auditContext.sensitive() ? ConfigHistoryDto.MASK : auditContext.oldValue());
        payload.put("newValue", auditContext.sensitive() ? ConfigHistoryDto.MASK : request.value());
        payload.put("reason", request.reason());
        payload.put("changeBy", actorUserId.toString());
        auditLogService.recordWithPayload(actorUserId, "ADMIN_CONFIG_UPDATE", "config_entries", null, payload);
        return updated;
    }

    /**
     * 查询最近任务管理视图。
     *
     * @return 任务管理视图
     */
    @Transactional(readOnly = true)
    public AdminOperationsDto.TaskManagementView tasks(UUID actorUserId) {
        return new AdminOperationsDto.TaskManagementView(
                toTaskRecordItems(taskRecordRepository.findRecent(DEFAULT_TASK_LIMIT), actorUserId)
        );
    }

    private List<AdminOperationsDto.TaskRecordItem> toTaskRecordItems(List<Object[]> rows, UUID actorUserId) {
        return rows.stream().map(row -> {
            String errorSummary = toText(row[5]);
            UUID ownerUserId = toUuidOrNull(row[9]);
            if (ownerUserId != null && !ownerUserId.equals(actorUserId)) {
                errorSummary = TaskSensitiveTextMasker.mask(errorSummary);
            }
            return new AdminOperationsDto.TaskRecordItem(
                    toUuid(row[0]), toText(row[1]), AdminOperationDescription.task(toText(row[1]), toText(row[4])),
                    toText(row[2]), toInt(row[3]),
                    toText(row[4]), errorSummary, toInt(row[6]),
                    toInstant(row[7]), toInstant(row[8]),
                    ownerUserId, toText(row[10])
            );
        }).toList();
    }

    /**
     * 跨用户任务返回前按归属脱敏错误摘要，与分页视图保持同一口径。
     */
    private AdminOperationsDto.TaskRecordItem maskCrossOwnerSummary(
            AdminOperationsDto.TaskRecordItem item,
            UUID actorUserId
    ) {
        if (item == null
                || item.ownerUserId() == null
                || item.ownerUserId().equals(actorUserId)
                || item.errorSummary() == null) {
            return item;
        }
        return new AdminOperationsDto.TaskRecordItem(
                item.id(),
                item.taskType(),
                item.description(),
                item.status(),
                item.progress(),
                item.routingKey(),
                TaskSensitiveTextMasker.mask(item.errorSummary()),
                item.retryCount(),
                item.createdAt(),
                item.updatedAt(),
                item.ownerUserId(),
                item.ownerLabel()
        );
    }

    @Transactional(rollbackFor = Exception.class)
    public AdminOperationsDto.TaskRecordItem retryTask(UUID actorUserId, UUID taskId) {
        adminActorGuard.requireFreshAdminActor(actorUserId, Permissions.TASK_ADMIN);
        TaskRecord record = taskRecordService.findTaskRecord(taskId)
                .orElseThrow(() -> new BusinessException(ErrorCode.NOT_FOUND, "任务不存在"));
        if (!RETRYABLE_TASK_STATUS.contains(record.getStatus())) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "只有失败、取消或死信任务可以重试");
        }
        if (record.getRoutingKey() == null || record.getRoutingKey().isBlank()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "任务缺少路由键，无法重新投递");
        }
        // 与用户侧重试走同一条链路：优先复用 Outbox 里的原始事件载荷，
        // 任务记录载荷只是事件子集的类型（媒体导入、扫描、粉碎、安全扫描）按原样重放。
        taskRedispatchService.redispatch(record);
        // 使用 EntityManager RETURNING 获取更新后的完整记录
        AdminOperationsDto.TaskRecordItem retried;
        try {
            retried = metricsRepository.updateTaskStatusReturning(
                    taskId,
                    TaskStatus.QUEUED.getValue(),
                    0
            );
        } catch (NoResultException | EmptyResultDataAccessException exception) {
            // 并发的恢复器或另一位管理员已把任务拉起：整笔回滚，含上面的重投。
            // 仓储经 PersistenceExceptionTranslation 会把 NoResultException 转成
            // EmptyResultDataAccessException，两种类型都要覆盖。
            throw new BusinessException(ErrorCode.TASK_STATUS_ILLEGAL, "任务状态已变化，请刷新后重试");
        }
        auditLogService.record(actorUserId, "ADMIN_TASK_RETRY", "sys_tasks", taskId);
        taskRecordService.publishSyncEvent(taskId);
        return maskCrossOwnerSummary(retried, actorUserId);
    }

    /**
     * 管理员取消尚未执行的后台任务。
     *
     * <p>仅 QUEUED / RETRY_WAIT 状态可取消；已投递的消息无法撤回，
     * 消费者领取时的状态预检（claimForExecution 只领取 QUEUED / RETRY_WAIT）
     * 会跳过已取消任务。RUNNING 与终态任务返回任务状态非法错误。</p>
     *
     * @param actorUserId 操作者用户标识
     * @param taskId 任务 ID
     * @return 取消后的任务记录
     */
    @Transactional(rollbackFor = Exception.class)
    public AdminOperationsDto.TaskRecordItem cancelTask(UUID actorUserId, UUID taskId) {
        adminActorGuard.requireFreshAdminActor(actorUserId, Permissions.TASK_ADMIN);
        String currentStatus = requireTaskStatus(taskId);
        if (!CANCELLABLE_TASK_STATUS.contains(currentStatus)) {
            throw new BusinessException(ErrorCode.TASK_STATUS_ILLEGAL, "仅排队或等待重试的任务可以取消");
        }
        AdminOperationsDto.TaskRecordItem cancelled = updateTaskTerminal(taskId, TaskStatus.CANCELLED.getValue(),
                currentStatus, TASK_CANCEL_REASON);
        auditLogService.recordWithPayload(
                actorUserId,
                "ADMIN_TASK_CANCEL",
                "sys_tasks",
                taskId,
                Map.of("reason", TASK_CANCEL_REASON, "previousStatus", currentStatus)
        );
        taskRecordService.publishSyncEvent(taskId);
        return maskCrossOwnerSummary(cancelled, actorUserId);
    }

    /**
     * 管理员丢弃死信队列中的任务。
     *
     * <p>仅 DLQ 状态可丢弃；丢弃后进入 DISCARDED 终态且不可重试，
     * 原死信错误摘要保留供事后追溯。</p>
     *
     * @param actorUserId 操作者用户标识
     * @param taskId 任务 ID
     * @return 丢弃后的任务记录
     */
    @Transactional(rollbackFor = Exception.class)
    public AdminOperationsDto.TaskRecordItem discardDlqTask(UUID actorUserId, UUID taskId) {
        adminActorGuard.requireFreshAdminActor(actorUserId, Permissions.TASK_ADMIN);
        String currentStatus = requireTaskStatus(taskId);
        if (!TaskStatus.DLQ.getValue().equals(currentStatus)) {
            throw new BusinessException(ErrorCode.TASK_STATUS_ILLEGAL, "仅死信状态的任务可以丢弃");
        }
        AdminOperationsDto.TaskRecordItem discarded = updateTaskTerminal(
                taskId, TaskStatus.DISCARDED.getValue(), currentStatus, null);
        auditLogService.recordWithPayload(
                actorUserId,
                "ADMIN_TASK_DLQ_DISCARD",
                "sys_tasks",
                taskId,
                Map.of("previousStatus", currentStatus)
        );
        taskRecordService.publishSyncEvent(taskId);
        return maskCrossOwnerSummary(discarded, actorUserId);
    }

    /**
     * 读取任务当前状态，任务不存在时抛出稳定业务错误。
     */
    private String requireTaskStatus(UUID taskId) {
        List<Object[]> rows = taskRecordRepository.findByIdRaw(taskId);
        if (rows.isEmpty()) {
            throw new BusinessException(ErrorCode.NOT_FOUND, "任务不存在");
        }
        Object[] row = rows.get(0);
        return row[2] == null ? "" : row[2].toString();
    }

    /**
     * 以预期状态为守卫原子更新任务为终态，并发状态变化时抛出任务状态非法错误。
     *
     * @param taskId 任务 ID
     * @param targetStatus 目标终态
     * @param expectedStatus 调用方刚读取到的状态，作为更新守卫
     * @param reason 覆盖写入的取消原因，为 null 时保留原错误摘要
     * @return 更新后的任务记录
     */
    private AdminOperationsDto.TaskRecordItem updateTaskTerminal(
            UUID taskId,
            String targetStatus,
            String expectedStatus,
            String reason
    ) {
        try {
            return metricsRepository.updateTaskTerminalReturning(taskId, targetStatus, expectedStatus, reason);
        } catch (NoResultException | EmptyResultDataAccessException exception) {
            throw new BusinessException(ErrorCode.TASK_STATUS_ILLEGAL, "任务状态已变化，请刷新后重试");
        }
    }

    /**
     * 查询最近审计日志管理视图。
     *
     * @return 日志管理视图
     */
    @Transactional(readOnly = true)
    public AdminOperationsDto.LogManagementView logs() {
        return new AdminOperationsDto.LogManagementView(
                toAuditLogItems(auditLogAdminRepository.findAllByOrderByCreatedAtDesc(
                        PageRequest.of(0, DEFAULT_LOG_LIMIT)
                ))
        );
    }

    /**
     * 查询系统监控数据。
     *
     * @return 系统监控视图
     */
    public AdminOperationsDto.MonitoringView monitoring() {
        Instant now = Instant.now();
        SystemSnapshot snapshot = systemSnapshot();
        // MinIO/ClamAV 探活是同步网络 IO，超时以秒计；同一请求内每个组件只探测一次。
        Map<String, HealthSnapshot> health = probeHealth();
        Map<String, Long> taskCounts = taskRecordRepository.countGroupedByStatus();
        long runningTasks = taskCounts.getOrDefault(TaskStatus.RUNNING.getValue(), 0L);
        // 待执行 = 从未启动的 QUEUED + 等待退避到期的 RETRY_WAIT：两者都还没有执行线程，
        // 只算 QUEUED 会让退避重试中的积压从队列深度里消失。
        long queuedTasks = taskCounts.getOrDefault(TaskStatus.QUEUED.getValue(), 0L)
                + taskCounts.getOrDefault(TaskStatus.RETRY_WAIT.getValue(), 0L);
        // DISCARDED 是管理员显式处置后的终态，不计入 failed/dlq 告警桶，避免已处置任务持续触发告警。
        long failedTasks = taskCounts.getOrDefault(TaskStatus.FAILED.getValue(), 0L);
        long dlqTasks = taskCounts.getOrDefault(TaskStatus.DLQ.getValue(), 0L);
        long todayAdminActions = auditLogAdminRepository.countSince(
                LocalDate.now(systemInstanceConfigService.timeZone())
                        .atStartOfDay(systemInstanceConfigService.timeZone()).toInstant()
        );
        // 队列深度只表示尚未执行的待办任务（QUEUED + RETRY_WAIT），死信单独展示，
        // 避免把历史失败量误报为待处理积压。
        long queueDepth = queuedTasks;
        String queueStatus = failedTasks + dlqTasks > 0 ? "WARN" : "UP";
        String overallStatus = snapshot.diskUsage() >= 90 || snapshot.jvmHeapUsage() >= 90 || "WARN".equals(queueStatus)
                ? "WARN"
                : "UP";

        AdminOperationsDto.MonitoringOverview overview = new AdminOperationsDto.MonitoringOverview(
                overallStatus,
                uptime(),
                snapshot.cpuUsage(),
                snapshot.memoryUsage(),
                snapshot.diskUsage(),
                snapshot.jvmHeapUsage(),
                runningTasks,
                queueDepth,
                todayAdminActions
        );
        List<AdminConsoleSummaryDto.HealthItem> healthItems = List.of(
                healthItem("数据库", health.get("db").status(), health.get("db").detail()),
                healthItem("任务队列", queueStatus, queueDetail(runningTasks, failedTasks, dlqTasks)),
                healthItem("对象存储", health.get("minio").status(), health.get("minio").detail()),
                healthItem("病毒防护", health.get("clamAv").status(), health.get("clamAv").detail())
        );
        List<AdminOperationsDto.MonitoringMetric> metrics = List.of(
                new AdminOperationsDto.MonitoringMetric(
                        "系统 CPU", formatPercent(snapshot.cpuUsage()), "%", statusByUsage(snapshot.cpuUsage())
                ),
                new AdminOperationsDto.MonitoringMetric(
                        "系统内存", formatPercent(snapshot.memoryUsage()), "%", statusByUsage(snapshot.memoryUsage())
                ),
                new AdminOperationsDto.MonitoringMetric(
                        "JVM 堆内存", formatPercent(snapshot.jvmHeapUsage()), "%", statusByUsage(snapshot.jvmHeapUsage())
                ),
                new AdminOperationsDto.MonitoringMetric(
                        "磁盘使用率", formatPercent(snapshot.diskUsage()), "%", statusByUsage(snapshot.diskUsage())
                ),
                new AdminOperationsDto.MonitoringMetric("运行中任务", String.valueOf(runningTasks), "count", "UP"),
                new AdminOperationsDto.MonitoringMetric("队列待处理", String.valueOf(queueDepth), "count", queueStatus),
                new AdminOperationsDto.MonitoringMetric("死信任务", String.valueOf(dlqTasks), "count",
                        dlqTasks > 0 ? "WARN" : "UP")
        );
        List<AdminOperationsDto.MonitoringComponent> components = List.of(
                component("PostgreSQL", health.get("db").status(), Map.of(
                        "连接池", "OmniNestHikariPool",
                        "状态", health.get("db").detail()
                )),
                component("Redis", health.get("redis").status(), Map.of(
                        "用途", "限流与配置缓存",
                        "状态", health.get("redis").detail()
                )),
                component("RabbitMQ", queueStatus, Map.of(
                        "queued", queuedTasks,
                        "running", runningTasks,
                        "failed", failedTasks,
                        "dlq", dlqTasks
                )),
                component("MinIO", health.get("minio").status(), Map.of(
                        "userFilesBucket", objectStorageBuckets.userFiles()
                )),
                component("ClamAV", health.get("clamAv").status(), Map.of(
                        "用途", "上传与外部导入入库前病毒扫描",
                        "状态", health.get("clamAv").detail()
                )),
                workerComponent()
        );
        List<AdminOperationsDto.MonitoringAlert> alerts = alerts(snapshot, queueDepth, failedTasks + dlqTasks, now);
        List<AdminOperationsDto.AuditLogItem> auditRecent = toAuditLogItems(
                auditLogAdminRepository.findAllByOrderByCreatedAtDesc(PageRequest.of(0, DEFAULT_LOG_LIMIT))
        );
        // 当前没有持久化历史采样，趋势只返回真实的当前值，避免用合成数据误导管理员。
        List<AdminOperationsDto.MonitoringSeries> series = List.of(
                currentOnlySeries("cpu", "CPU 使用率", "%", now, snapshot.cpuUsage()),
                currentOnlySeries("memory", "系统内存使用率", "%", now, snapshot.memoryUsage()),
                currentOnlySeries("jvmHeap", "JVM 堆内存", "%", now, snapshot.jvmHeapUsage()),
                currentOnlySeries("tasks", "任务队列深度", "count", now, queueDepth)
        );
        return new AdminOperationsDto.MonitoringView(
                overview,
                components,
                alerts,
                auditRecent,
                series,
                healthItems,
                metrics
        );
    }

    /**
     * 查询存储管理视图。
     *
     * @return 存储管理视图
     */
    @Transactional(readOnly = true)
    public AdminOperationsDto.StorageManagementView storage() {
        return new AdminOperationsDto.StorageManagementView(bucketItems());
    }

    private AdminOperationsDto.RuntimeCapabilityItem aggregateRuntimeCapability(
            List<WorkerRuntimeState> states,
            String capabilityName
    ) {
        if (states.isEmpty()) {
            return new AdminOperationsDto.RuntimeCapabilityItem(
                    "UNKNOWN",
                    "未检测到活动 Worker",
                    null,
                    null
            );
        }
        WorkerRuntimeState selected = states.getFirst();
        for (WorkerRuntimeState candidate : states) {
            if (isBetterCapabilityCandidate(candidate, selected, capabilityName)) {
                selected = candidate;
            }
        }
        return runtimeCapability(selected, capabilityName);
    }

    private boolean isBetterCapabilityCandidate(
            WorkerRuntimeState candidate,
            WorkerRuntimeState current,
            String capabilityName
    ) {
        int candidatePriority = capabilityPriority(candidate.capability(capabilityName));
        int currentPriority = capabilityPriority(current.capability(capabilityName));
        if (candidatePriority != currentPriority) {
            return candidatePriority > currentPriority;
        }
        return candidate.reportedAt().isAfter(current.reportedAt());
    }

    private int capabilityPriority(WorkerRuntimeState.CapabilityStatus capability) {
        return switch (capability.status()) {
            case "UP" -> 4;
            case "DOWN" -> 3;
            case "DISABLED" -> 2;
            case "UNKNOWN" -> 1;
            default -> 0;
        };
    }

    private AdminOperationsDto.RuntimeCapabilityItem runtimeCapability(
            WorkerRuntimeState state,
            String capabilityName
    ) {
        WorkerRuntimeState.CapabilityStatus capability = state.capability(capabilityName);
        return new AdminOperationsDto.RuntimeCapabilityItem(
                capability.status(),
                capability.detail(),
                state.reportedAt(),
                state.instanceId()
        );
    }

    private AdminOperationsDto.MonitoringComponent workerComponent() {
        List<WorkerRuntimeState> states = workerRuntimeRegistry.activeInstances();
        if (states.isEmpty()) {
            return component("Worker", "DOWN", Map.of("状态", "未检测到活动 Worker"));
        }
        Map<String, Object> detail = new LinkedHashMap<>();
        detail.put("activeInstanceCount", states.size());
        detail.put("photoAi", aggregateRuntimeCapability(states, WorkerRuntimeState.PHOTO_AI_CAPABILITY));
        detail.put("instances", states.stream().map(this::workerInstanceDetail).toList());
        return component("Worker", "UP", detail);
    }

    private Map<String, Object> workerInstanceDetail(WorkerRuntimeState state) {
        Map<String, Object> detail = new LinkedHashMap<>();
        detail.put("instanceId", state.instanceId());
        detail.put("reportedAt", state.reportedAt());
        detail.put("capabilities", state.capabilities());
        return detail;
    }

    @Transactional(readOnly = true)
    public AdminOperationsDto.ExternalStorageView externalStorage() {
        return new AdminOperationsDto.ExternalStorageView(
                toExternalStorageItems(externalStorageAdministration.listAccounts())
        );
    }

    private List<AdminOperationsDto.ExternalStorageItem> toExternalStorageItems(
            List<ExternalStorageAccountSummary> accounts
    ) {
        return accounts.stream()
                .map(this::toExternalStorageItem)
                .toList();
    }

    private AdminOperationsDto.ExternalStorageItem toExternalStorageItem(ExternalStorageAccountSummary account) {
        return new AdminOperationsDto.ExternalStorageItem(
                account.id(),
                account.ownerUserId(),
                account.provider(),
                account.displayName(),
                account.status(),
                account.createdAt(),
                account.updatedAt()
        );
    }

    @Transactional(rollbackFor = Exception.class)
    public AdminOperationsDto.ExternalStorageItem updateExternalStorageStatus(
            UUID actorUserId,
            UUID id,
            AdminOperationsDto.UpdateExternalStorageStatusRequest request
    ) {
        adminActorGuard.requireFreshAdminActor(actorUserId, Permissions.SYSTEM_CONFIG_MANAGE);
        String status = normalizeText(request.status(), "外部存储状态不能为空").toUpperCase(Locale.ROOT);
        AdminOperationsDto.ExternalStorageItem storage = toExternalStorageItem(
                externalStorageAdministration.updateStatus(id, status)
        );
        auditLogService.record(actorUserId, "ADMIN_EXTERNAL_STORAGE_STATUS_UPDATE", "storage_external_accounts", id);
        return storage;
    }

    private List<AdminOperationsDto.BucketItem> bucketItems() {
        return List.of(
                new AdminOperationsDto.BucketItem(objectStorageBuckets.userFiles(), "用户文件", "CONFIGURED"),
                new AdminOperationsDto.BucketItem(objectStorageBuckets.derivedAssets(), "衍生资源", "CONFIGURED")
        );
    }

    private String normalizeText(String value, String errorMessage) {
        String normalized = value == null ? "" : value.trim();
        if (normalized.isEmpty()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, errorMessage);
        }
        return normalized;
    }

    private AdminConsoleSummaryDto.HealthItem healthItem(String name, String status, String detail) {
        return new AdminConsoleSummaryDto.HealthItem(name, status, detail);
    }

    private String queueDetail(long running, long failed, long dlq) {
        return "运行中 " + running + "，失败 " + failed + "，死信 " + dlq + "。";
    }

    private AdminOperationsDto.MonitoringComponent component(
            String name,
            String status,
            Map<String, Object> detail
    ) {
        return new AdminOperationsDto.MonitoringComponent(name, status, detail);
    }

    private List<AdminOperationsDto.MonitoringAlert> alerts(
            SystemSnapshot snapshot,
            long queueDepth,
            long failedTasks,
            Instant now
    ) {
        ArrayList<AdminOperationsDto.MonitoringAlert> alerts = new ArrayList<>();
        if (snapshot.cpuUsage() >= 80) {
            alerts.add(new AdminOperationsDto.MonitoringAlert("WARNING", "系统 CPU 使用率偏高", now));
        }
        if (snapshot.diskUsage() >= 85) {
            alerts.add(new AdminOperationsDto.MonitoringAlert("WARNING", "磁盘使用率超过 85%", now));
        }
        if (snapshot.jvmHeapUsage() >= 85) {
            alerts.add(new AdminOperationsDto.MonitoringAlert("WARNING", "JVM 堆内存使用率偏高", now));
        }
        if (queueDepth > 0) {
            alerts.add(new AdminOperationsDto.MonitoringAlert("INFO", "后台队列存在待处理任务：" + queueDepth, now));
        }
        if (failedTasks > 0) {
            alerts.add(new AdminOperationsDto.MonitoringAlert("WARNING", "存在失败或死信任务：" + failedTasks, now));
        }
        if (alerts.isEmpty()) {
            alerts.add(new AdminOperationsDto.MonitoringAlert("INFO", "当前没有需要处理的系统告警", now));
        }
        return alerts.stream().limit(10).toList();
    }

    private AdminOperationsDto.MonitoringSeries currentOnlySeries(
            String metric, String label, String unit, Instant now, double current
    ) {
        return new AdminOperationsDto.MonitoringSeries(
                metric, label, unit,
                List.of(new AdminOperationsDto.MonitoringSeriesPoint(now, current))
        );
    }

    /**
     * 一次探测监控页展示的全部组件，供状态与详情复用同一结果。
     */
    private Map<String, HealthSnapshot> probeHealth() {
        return healthProbeCache.get(this::probeAllHealth);
    }

    /**
     * 真正执行一轮探测。
     *
     * <p>MinIO 与 ClamAV 是网络往返，单次超时以秒计；监控页每次刷新都串行跑一遍，
     * 多人同时打开时会把被探测组件打穿，因此结果交给短时缓存复用。</p>
     */
    private Map<String, HealthSnapshot> probeAllHealth() {
        Map<String, HealthSnapshot> results = new LinkedHashMap<>();
        for (String componentName : List.of("db", "redis", "minio", "clamAv")) {
            results.put(componentName, probeHealth(componentName));
        }
        return results;
    }

    private HealthSnapshot probeHealth(String componentName) {
        try {
            var health = healthEndpoint.healthForPath(componentName);
            if (health == null) {
                return new HealthSnapshot("DOWN", "不可用");
            }
            String detail = health.getStatus() == null ? "不可用" : health.getStatus().getCode();
            return new HealthSnapshot(Status.UP.equals(health.getStatus()) ? "UP" : "WARN", detail);
        } catch (Exception e) {
            return new HealthSnapshot("DOWN", "不可用");
        }
    }

    private String uptime() {
        long uptimeMillis = ManagementFactory.getRuntimeMXBean().getUptime();
        long days = uptimeMillis / 86_400_000;
        long hours = (uptimeMillis % 86_400_000) / 3_600_000;
        long minutes = (uptimeMillis % 3_600_000) / 60_000;
        return days + "d " + hours + "h " + minutes + "m";
    }

    private SystemSnapshot systemSnapshot() {
        SystemMetricsCollector.Snapshot metrics = systemMetricsCollector.collect();
        return new SystemSnapshot(
                metrics.cpuUsagePercent(),
                metrics.systemMemoryUsagePercent(),
                metrics.diskUsagePercent(),
                metrics.heapUsagePercent()
        );
    }

    private String formatPercent(double value) {
        return String.format(Locale.ROOT, "%.1f", value);
    }

    private String statusByUsage(double value) {
        return value >= 85 ? "WARN" : "UP";
    }

    private record SystemSnapshot(
            double cpuUsage,
            double memoryUsage,
            double diskUsage,
            double jvmHeapUsage
    ) {
    }

    // ── 会话管理 ──────────────────────────────────────────────────────────

    /**
     * 查询最近的系统会话。
     *
     * @return 会话管理视图
     */
    @Transactional(readOnly = true)
    public AdminOperationsDto.SessionManagementView allSessions() {
        List<AuthActiveSession> sessions = activeSessionRepository.findAllByOrderByCreatedAtDesc(
                PageRequest.of(0, DEFAULT_SESSION_LIMIT)
        );
        return new AdminOperationsDto.SessionManagementView(toSessionItems(sessions));
    }

    private List<AdminOperationsDto.SessionItem> toSessionItems(List<AuthActiveSession> sessions) {
        // 批量查询用户名，避免 N+1。
        Set<UUID> userIds = sessions.stream()
                .map(AuthActiveSession::getUserId)
                .collect(Collectors.toSet());
        Map<UUID, String> usernameMap = userIds.isEmpty()
                ? Map.of()
                : authUserRepository.findAllById(userIds).stream()
                    .collect(Collectors.toMap(
                            AuthUser::getId,
                            u -> u.getUsername() != null ? u.getUsername() : ""));

        return sessions.stream()
                .map(s -> new AdminOperationsDto.SessionItem(
                        s.getId(), s.getUserId(), usernameMap.getOrDefault(s.getUserId(), ""),
                        s.getClientPlatform(), s.getDeviceId(), s.getDeviceName(),
                        s.getIpAddress(), s.getIssuedAt(), s.getExpiresAt(), s.getLastActiveAt(),
                        s.getRevokedAt(), s.getRevokeReason()))
                .toList();
    }

    /**
     * 强制撤销指定会话。不外包事务，避免在活动事务内嵌套 revokeSessionAndDeactivate 的 REQUIRES_NEW 占用双连接。
     */
    public void revokeSession(UUID actorUserId, UUID sessionId) {
        AuthUser actor = adminActorGuard.requireFreshAdminActor(actorUserId, Permissions.SYSTEM_CONFIG_MANAGE);
        var session = activeSessionRepository.findById(sessionId)
                .orElseThrow(() -> new BusinessException(ErrorCode.NOT_FOUND, "会话不存在"));
        // 强制吊销等同于把账户挡在门外，普通管理员不得处置其他管理员的活跃会话
        authUserRepository.findWithRolesById(session.getUserId())
                .ifPresent(target -> adminActorGuard.requireSuperAdminForAdminTarget(
                        actor, target, "强制撤销管理员会话"));
        sessionRevocationService.revokeSessionAndDeactivate(
                session.getUserId(), sessionId, "管理员强制撤销", Duration.ofDays(30));
        auditLogService.record(actorUserId, "ADMIN_SESSION_REVOKE", "auth_active_sessions", sessionId);
    }

    /**
     * 清理指定保留天数之外的操作审计日志。
     *
     * @param actorUserId 操作者用户标识
     * @param retentionDays 保留天数
     * @return 删除数量
     */
    public int cleanupAuditLogs(UUID actorUserId, int retentionDays) {
        AuthUser actor = adminActorGuard.requireFreshAdminActor(actorUserId, Permissions.SYSTEM_CONFIG_MANAGE);
        Instant cutoff = auditCleanupCutoff(actor, retentionDays);
        int deleted = deleteAuditLogBatches(cutoff);
        auditLogService.recordWithMetadata(
                actorUserId,
                "ADMIN_AUDIT_LOG_CLEANUP",
                "audit_logs",
                null,
                Map.of("retentionDays", retentionDays, "deletedCount", deleted)
        );
        return deleted;
    }

    /**
     * 清理指定保留天数之外的登录审计日志。
     *
     * @param actorUserId 操作者用户标识
     * @param retentionDays 保留天数
     * @return 删除数量
     */
    public int cleanupLoginAuditLogs(UUID actorUserId, int retentionDays) {
        AuthUser actor = adminActorGuard.requireFreshAdminActor(actorUserId, Permissions.SYSTEM_CONFIG_MANAGE);
        int deleted = deleteLoginAuditBatches(auditCleanupCutoff(actor, retentionDays));
        auditLogService.recordWithMetadata(
                actorUserId,
                "ADMIN_LOGIN_AUDIT_CLEANUP",
                "auth_login_audits",
                null,
                Map.of("retentionDays", retentionDays, "deletedCount", deleted)
        );
        return deleted;
    }

    private Instant auditCleanupCutoff(AuthUser actor, int retentionDays) {
        // 非超级管理员禁止将审计日志保留天数压低到 7 天以下，防止一次性抹除近期取证记录。
        if (retentionDays < 7 && !adminActorGuard.isSuperAdmin(actor)) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "仅超级管理员可清理 7 天内的审计日志");
        }
        return cleanupCutoff(retentionDays);
    }

    private int deleteAuditLogBatches(Instant cutoff) {
        return deleteInBatches(() -> {
            List<UUID> ids = auditLogAdminRepository.findIdsCreatedBefore(
                    cutoff, PageRequest.of(0, CLEANUP_BATCH_SIZE));
            return ids.isEmpty() ? 0 : auditLogAdminRepository.deleteByIds(ids);
        });
    }

    private int deleteLoginAuditBatches(Instant cutoff) {
        return deleteInBatches(() -> {
            List<UUID> ids = loginAuditRepository.findIdsCreatedBefore(
                    cutoff, PageRequest.of(0, CLEANUP_BATCH_SIZE));
            return ids.isEmpty() ? 0 : loginAuditRepository.deleteByIds(ids);
        });
    }

    private int deleteSessionBatches(Instant cutoff) {
        return deleteInBatches(() -> {
            List<UUID> ids = activeSessionRepository.findIdsInactiveBefore(
                    cutoff, PageRequest.of(0, CLEANUP_BATCH_SIZE));
            return ids.isEmpty() ? 0 : activeSessionRepository.deleteByIds(ids);
        });
    }

    private int deleteInBatches(IntSupplier deleteBatch) {
        int total = 0;
        for (int batch = 0; batch < CLEANUP_MAX_BATCHES; batch++) {
            Integer deleted = transactionTemplate.execute(status -> deleteBatch.getAsInt());
            int count = deleted == null ? 0 : deleted;
            total += count;
            if (count < CLEANUP_BATCH_SIZE) {
                break;
            }
        }
        return total;
    }

    /**
     * 清理指定保留天数之外的过期或已撤销会话。
     *
     * @param actorUserId 操作者用户标识
     * @param retentionDays 保留天数
     * @return 删除数量
     */
    public int cleanupSessions(UUID actorUserId, int retentionDays) {
        adminActorGuard.requireFreshAdminActor(actorUserId, Permissions.SYSTEM_CONFIG_MANAGE);
        int deleted = deleteSessionBatches(cleanupCutoff(retentionDays));
        auditLogService.recordWithMetadata(
                actorUserId,
                "ADMIN_SESSION_CLEANUP",
                "auth_active_sessions",
                null,
                Map.of("retentionDays", retentionDays, "deletedCount", deleted)
        );
        return deleted;
    }

    /**
     * 预估指定保留天数下将被清理的操作审计日志条数。
     *
     * <p>与 {@link #cleanupAuditLogs(UUID, int)} 共用截止时间计算，
     * 计数口径与实际删除条件一致。</p>
     *
     * @param retentionDays 保留天数
     * @return 将被清理的条数
     */
    @Transactional(readOnly = true)
    public int previewCleanupAuditLogs(int retentionDays) {
        long count = auditLogAdminRepository.countCreatedBefore(cleanupCutoff(retentionDays));
        return Math.toIntExact(count);
    }

    /**
     * 预估指定保留天数下将被清理的登录审计日志条数。
     *
     * <p>与 {@link #cleanupLoginAuditLogs(UUID, int)} 共用截止时间计算，
     * 计数口径与实际删除条件一致。</p>
     *
     * @param retentionDays 保留天数
     * @return 将被清理的条数
     */
    @Transactional(readOnly = true)
    public int previewCleanupLoginAuditLogs(int retentionDays) {
        long count = loginAuditRepository.countCreatedBefore(cleanupCutoff(retentionDays));
        return Math.toIntExact(count);
    }

    /**
     * 预估指定保留天数下将被清理的失效会话条数。
     *
     * <p>仅统计已撤销且撤销时间早于截止时间或已过期的会话，
     * 与 {@link #cleanupSessions(UUID, int)} 的删除条件一致。</p>
     *
     * @param retentionDays 保留天数
     * @return 将被清理的条数
     */
    @Transactional(readOnly = true)
    public int previewCleanupSessions(int retentionDays) {
        long count = activeSessionRepository.countInactiveBefore(cleanupCutoff(retentionDays));
        return Math.toIntExact(count);
    }

    private Instant cleanupCutoff(int retentionDays) {
        if (retentionDays < 0 || retentionDays > 3650) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "保留天数必须在 0 到 3650 之间");
        }
        return Instant.now().minus(Duration.ofDays(retentionDays));
    }

    // ── 登录日志 ──────────────────────────────────────────────────────────

    /**
     * 查询最近的登录审计记录。
     *
     * @return 登录审计视图
     */
    @Transactional(readOnly = true)
    public AdminOperationsDto.LoginAuditView loginAuditLogs() {
        return new AdminOperationsDto.LoginAuditView(toLoginAuditItems(
                loginAuditRepository.findAllByOrderByCreatedAtDesc(
                        PageRequest.of(0, DEFAULT_LOGIN_AUDIT_LIMIT)
                )
        ));
    }

    // ── 实体 → DTO 映射 ──────────────────────────────────────────────────

    private List<AdminOperationsDto.AuditLogItem> toAuditLogItems(List<AuditLog> logs) {
        // 批量查询操作人显示名，避免 N+1；历史脏数据操作人缺失时回退空串。
        Set<UUID> actorIds = logs.stream()
                .map(AuditLog::getActorUserId)
                .filter(Objects::nonNull)
                .collect(Collectors.toSet());
        Map<UUID, String> actorLabelMap = actorIds.isEmpty()
                ? Map.of()
                : authUserRepository.findAllById(actorIds).stream()
                    .collect(Collectors.toMap(AuthUser::getId, AdminOperationsService::actorLabelOf));
        return logs.stream()
                .map(log -> AdminOperationsDto.AuditLogItem.from(
                        log,
                        log.getActorUserId() == null
                                ? ""
                                : actorLabelMap.getOrDefault(log.getActorUserId(), "")))
                .toList();
    }

    private static String actorLabelOf(AuthUser user) {
        String displayName = user.getDisplayName();
        if (displayName != null && !displayName.isBlank()) {
            return displayName;
        }
        return user.getUsername() == null ? "" : user.getUsername();
    }

    private List<AdminOperationsDto.LoginAuditItem> toLoginAuditItems(List<AuthLoginAudit> audits) {
        return audits.stream().map(audit -> new AdminOperationsDto.LoginAuditItem(
                audit.getId(), audit.getUserId(), audit.getUsername(), audit.getLoginResult(),
                audit.getClientPlatform(), audit.getIpAddress(), audit.getUserAgent(),
                audit.getFailureReason(), audit.getCreatedAt()
        )).toList();
    }

    private UUID toUuid(Object value) {
        if (value instanceof UUID uuid) return uuid;
        return UUID.fromString(value.toString());
    }

    /**
     * 系统任务的归属用户可以为空，投影转换不得因此中断整页数据。
     */
    private UUID toUuidOrNull(Object value) {
        if (value == null) {
            return null;
        }
        return toUuid(value);
    }

    private String toText(Object value) {
        return value == null ? null : value.toString();
    }

    private int toInt(Object value) {
        if (value instanceof Number n) return n.intValue();
        return Integer.parseInt(value.toString());
    }

    private Instant toInstant(Object value) {
        if (value instanceof Instant i) return i;
        if (value instanceof Timestamp t) return t.toInstant();
        return Instant.parse(value.toString());
    }
}
