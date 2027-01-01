package com.omninest.modules.task.service;

import com.omninest.common.audit.AdminAuditRecorder;
import com.omninest.common.enums.ErrorCode;
import com.omninest.modules.task.domain.TaskStatus;
import com.omninest.common.error.BusinessException;
import com.omninest.common.ratelimit.RateLimitService;
import com.omninest.modules.task.domain.TaskRecord;
import com.omninest.modules.task.dto.TaskDto;
import com.omninest.modules.task.dto.TaskSummaryDto;
import com.omninest.modules.task.repository.TaskRecordRepository;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.function.Supplier;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * 任务查询服务
 */
@Slf4j
@Service
public class TaskQueryService {

    /** 单用户主动重试的额度：窗口内允许的次数。 */
    private static final int RETRY_LIMIT = 10;
    private static final Duration RETRY_LIMIT_WINDOW = Duration.ofMinutes(5);
    private static final String RETRY_LIMIT_KEY_PREFIX = "task:retry:";

    /** 单用户主动取消的额度：窗口内允许的次数。 */
    private static final int CANCEL_LIMIT = 10;
    private static final Duration CANCEL_LIMIT_WINDOW = Duration.ofMinutes(5);
    private static final String CANCEL_LIMIT_KEY_PREFIX = "task:cancel:";
    private static final String USER_CANCEL_REASON = "cancelled by user";
    private static final Set<String> CANCELLABLE_STATUSES = Set.of(
            TaskStatus.QUEUED.getValue(),
            TaskStatus.RETRY_WAIT.getValue()
    );

    private final TaskRecordRepository taskRecordRepository;
    private final TaskRecordService taskRecordService;
    private final TaskRedispatchService taskRedispatchService;
    private final RateLimitService rateLimitService;
    private final PlatformTransactionManager transactionManager;
    private final AdminAuditRecorder adminAuditRecorder;

    public TaskQueryService(
            TaskRecordRepository taskRecordRepository,
            TaskRecordService taskRecordService,
            TaskRedispatchService taskRedispatchService,
            RateLimitService rateLimitService
    ) {
        this(taskRecordRepository, taskRecordService, taskRedispatchService, rateLimitService, null, null);
    }

    public TaskQueryService(
            TaskRecordRepository taskRecordRepository,
            TaskRecordService taskRecordService,
            TaskRedispatchService taskRedispatchService,
            RateLimitService rateLimitService,
            PlatformTransactionManager transactionManager
    ) {
        this(taskRecordRepository, taskRecordService, taskRedispatchService, rateLimitService, transactionManager, null);
    }

    @Autowired
    public TaskQueryService(
            TaskRecordRepository taskRecordRepository,
            TaskRecordService taskRecordService,
            TaskRedispatchService taskRedispatchService,
            RateLimitService rateLimitService,
            PlatformTransactionManager transactionManager,
            AdminAuditRecorder adminAuditRecorder
    ) {
        this.taskRecordRepository = taskRecordRepository;
        this.taskRecordService = taskRecordService;
        this.taskRedispatchService = taskRedispatchService;
        this.rateLimitService = rateLimitService;
        this.transactionManager = transactionManager;
        this.adminAuditRecorder = adminAuditRecorder;
    }

    /**
     * 查询最近任务列表
     */
    @Transactional(readOnly = true)
    public List<TaskDto> recentTasks() {
        return taskRecordRepository.findAllByOrderByCreatedAtDesc(PageRequest.of(0, 50))
                .stream()
                .map(TaskDto::from)
                .toList();
    }

    /**
     * 按状态查询任务
     */
    @Transactional(readOnly = true)
    public List<TaskDto> tasksByStatus(String status) {
        return taskRecordRepository.findByStatusOrderByCreatedAtDesc(status, PageRequest.of(0, 50))
                .stream()
                .map(TaskDto::from)
                .toList();
    }

    /**
     * 分页查询任务列表，支持可选的状态过滤
     *
     * @param ownerUserId 所属用户 ID
     * @param status 任务状态过滤条件，为 null 或空则查询全部
     * @param pageable 分页参数
     * @return 任务分页结果
     */
    @Transactional(readOnly = true)
    public Page<TaskDto> listOwned(UUID ownerUserId, String status, Pageable pageable) {
        Pageable ordered = withDefaultOrder(pageable);
        Page<TaskRecord> page;
        if (status != null && !status.isBlank()) {
            page = taskRecordRepository.findByOwnerUserIdAndStatus(ownerUserId, status, ordered);
        } else {
            page = taskRecordRepository.findByOwnerUserId(ownerUserId, ordered);
        }
        return page.map(TaskDto::from);
    }

    /**
     * 请求未指定排序时按创建时间倒序。
     *
     * <p>数据库不分页有序会让同一查询两次翻页的结果抖动，摘要里的"优先展示任务"
     * 也会取到物理页顺序上的任意旧任务而不是最近任务。</p>
     */
    private Pageable withDefaultOrder(Pageable pageable) {
        if (pageable.getSort().isSorted()) {
            return pageable;
        }
        return PageRequest.of(pageable.getPageNumber(), pageable.getPageSize(),
                Sort.by(Sort.Direction.DESC, "createdAt"));
    }

    /**
     * 本人任务轻量摘要：统计进行中/失败数量并选出优先展示任务。
     *
     * <p>不返回堆栈；用于 Portal 角标，GUEST 等无 task:read 的角色可调用。</p>
     */
    @Transactional(readOnly = true)
    public TaskSummaryDto summaryOwned(UUID ownerUserId) {
        // 排队、运行与等待重试都属于用户可见的未终局任务。
        List<String> activeStatuses = List.of(
                TaskStatus.QUEUED.getValue(),
                TaskStatus.RUNNING.getValue(),
                TaskStatus.RETRY_WAIT.getValue()
        );
        List<String> failedStatuses = List.of(
                TaskStatus.FAILED.getValue(),
                TaskStatus.DLQ.getValue()
        );
        long active = taskRecordRepository.countByOwnerUserIdAndStatusIn(ownerUserId, activeStatuses);
        long failed = taskRecordRepository.countByOwnerUserIdAndStatusIn(ownerUserId, failedStatuses);
        // 优先任务必须直接按状态查询：限制在最近 50 条全状态记录里过滤，
        // 会被一批快速完成的小任务挤出窗口，角标有数但摘要卡片为空。
        TaskDto priority = taskRecordRepository
                .findFirstByOwnerUserIdAndStatusInOrderByCreatedAtDesc(ownerUserId, failedStatuses)
                .map(TaskDto::from)
                .orElseGet(() -> taskRecordRepository
                        .findFirstByOwnerUserIdAndStatusInOrderByCreatedAtDesc(
                                ownerUserId, List.of(TaskStatus.RUNNING.getValue()))
                        .map(TaskDto::from)
                        .orElseGet(() -> taskRecordRepository
                                .findFirstByOwnerUserIdAndStatusInOrderByCreatedAtDesc(
                                        ownerUserId, activeStatuses)
                                .map(TaskDto::from)
                                .orElse(null)));
        return new TaskSummaryDto(active, failed, priority);
    }

    /**
     * 查询当前用户拥有的指定任务。
     *
     * @param ownerUserId 所属用户 ID
     * @param taskId 任务 ID
     * @return 任务信息
     */
    @Transactional(readOnly = true)
    public TaskDto getOwned(UUID ownerUserId, UUID taskId) {
        TaskRecord task = taskRecordRepository.findById(taskId)
                .filter(record -> ownerUserId.equals(record.getOwnerUserId()))
                .orElseThrow(() -> new BusinessException(ErrorCode.TASK_NOT_FOUND, "任务不存在"));
        return TaskDto.from(task);
    }

    /**
     * 查询死信队列中的任务
     *
     * @param limit 最大返回数量
     * @param operatorUserId 当前管理员 ID，用于判断是否需要脱敏
     * @return 死信任务列表
     */
    @Transactional(readOnly = true)
    public List<TaskDto> listDlq(int limit, UUID operatorUserId) {
        return taskRecordRepository.findByStatusOrderByCreatedAtDesc(
                        TaskStatus.DLQ.getValue(), PageRequest.of(0, limit))
                .stream()
                .map(record -> TaskDto.fromForAdmin(record, operatorUserId))
                .toList();
    }

    /**
     * 重试死信队列中的任务。
     *
     * <p>除重置状态外，还必须按记录重建载荷并经 Outbox 重新投递；只改状态
     * 不投递会让任务永远停留在 QUEUED。</p>
     *
     * @param taskId 任务 ID
     */
    @Transactional(rollbackFor = Exception.class)
    public void retryDlqEntry(UUID taskId) {
        retryDlqEntryWithAudit(null, taskId);
    }

    /**
     * 在同一数据库事务内重试死信任务并记录管理员审计，保证重投与审计原子提交。
     */
    @Transactional(rollbackFor = Exception.class)
    public void retryDlqEntryWithAudit(UUID actorUserId, UUID taskId) {
        TaskRecord task = taskRecordRepository.findByIdForUpdate(taskId)
                .orElseThrow(() -> new BusinessException(ErrorCode.TASK_NOT_FOUND, "任务不存在"));
        if (!TaskStatus.DLQ.getValue().equals(task.getStatus())) {
            throw new BusinessException(ErrorCode.TASK_STATUS_ILLEGAL, "仅可重试死信队列中的任务");
        }
        taskRecordService.resetToQueued(task);
        taskRedispatchService.redispatch(task);
        if (adminAuditRecorder != null && actorUserId != null) {
            adminAuditRecorder.recordWithMetadata(
                    actorUserId,
                    "ADMIN_DLQ_RETRY",
                    "sys_tasks",
                    taskId,
                    Map.of()
            );
        }
        log.info("重试死信任务并重新投递: taskId={}, taskType={}", taskId, task.getTaskType());
    }

    /**
     * 本人任务重试。
     *
     * <p>Redis 限流在数据库事务外执行，避免连接池在限流拒绝或 Redis 抖动时被空占；
     * 写库段通过行锁防并发重复入队。</p>
     *
     * @param ownerUserId 所属用户 ID
     * @param taskId 任务 ID
     */
    public void retryOwned(UUID ownerUserId, UUID taskId) {
        requireRetryBudget(ownerUserId);
        Runnable action = () -> {
            TaskRecord task = taskRecordRepository.findByIdForUpdate(taskId)
                    .filter(record -> ownerUserId.equals(record.getOwnerUserId()))
                    .orElseThrow(() -> new BusinessException(ErrorCode.TASK_NOT_FOUND, "任务不存在"));
            if (!TaskStatus.FAILED.getValue().equals(task.getStatus())) {
                throw new BusinessException(ErrorCode.TASK_STATUS_ILLEGAL, "仅可重试失败状态的本人任务");
            }
            taskRecordService.resetToQueued(task);
            taskRedispatchService.redispatch(task);
            log.info("本人任务重试并重新投递: taskId={}, taskType={}", taskId, task.getTaskType());
        };
        if (transactionManager == null) {
            action.run();
            return;
        }
        new TransactionTemplate(transactionManager).executeWithoutResult(status -> action.run());
    }

    /**
     * 本人取消待执行任务。
     *
     * <p>Redis 限流在数据库事务外执行，避免连接池被空占；事务内加行锁校验归属与状态，
     * 仅放行 {@code QUEUED} / {@code RETRY_WAIT}，其余状态（含运行中与终态）一律拒绝。</p>
     *
     * @param ownerUserId 所属用户 ID
     * @param taskId 任务 ID
     * @return 取消后的任务视图
     */
    public TaskDto cancelOwned(UUID ownerUserId, UUID taskId) {
        requireCancelBudget(ownerUserId);
        Supplier<TaskDto> action = () -> {
            TaskRecord task = taskRecordRepository.findByIdForUpdate(taskId)
                    .filter(record -> ownerUserId.equals(record.getOwnerUserId()))
                    .orElseThrow(() -> new BusinessException(ErrorCode.TASK_NOT_FOUND, "任务不存在"));
            if (!CANCELLABLE_STATUSES.contains(task.getStatus())) {
                throw new BusinessException(ErrorCode.TASK_STATUS_ILLEGAL, "仅可取消排队或等待重试状态的本人任务");
            }
            task.setStatus(TaskStatus.CANCELLED.getValue());
            task.setErrorMessage(USER_CANCEL_REASON);
            task.setNextRetryAt(null);
            task.setCompletedAt(Instant.now());
            taskRecordRepository.save(task);
            taskRecordService.publishSyncEvent(taskId);
            log.info("本人取消待执行任务: taskId={}, taskType={}", taskId, task.getTaskType());
            return TaskDto.from(task);
        };
        if (transactionManager == null) {
            return action.get();
        }
        return new TransactionTemplate(transactionManager).execute(status -> action.get());
    }

    /**
     * 限制单个用户的主动重试频率。
     *
     * <p>重试会把 {@code retryCount} 归零并重新投递，等于绕开"默认最多 3 次重试"的重试阶梯；
     * 转码/刮削/解析都是高成本任务，没频率闸门就能被无限重放。AGENTS 要求这类入口走
     * Redis + Lua 限流，额度与登录档同量级。
     */
    private void requireRetryBudget(UUID ownerUserId) {
        if (!rateLimitService.tryAcquire(
                RETRY_LIMIT_KEY_PREFIX + ownerUserId, RETRY_LIMIT, RETRY_LIMIT_WINDOW)) {
            throw new BusinessException(ErrorCode.RATE_LIMITED, "任务重试过于频繁，请稍后再试");
        }
    }

    /**
     * 限制单个用户的主动取消频率。
     *
     * @param ownerUserId 所属用户 ID
     */
    private void requireCancelBudget(UUID ownerUserId) {
        if (!rateLimitService.tryAcquire(
                CANCEL_LIMIT_KEY_PREFIX + ownerUserId, CANCEL_LIMIT, CANCEL_LIMIT_WINDOW)) {
            throw new BusinessException(ErrorCode.RATE_LIMITED, "任务取消过于频繁，请稍后再试");
        }
    }
}
