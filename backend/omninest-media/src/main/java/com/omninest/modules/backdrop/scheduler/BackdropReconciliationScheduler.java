package com.omninest.modules.backdrop.scheduler;

import com.omninest.common.concurrency.DistributedLock;
import com.omninest.modules.backdrop.service.BackdropReconciliationService;
import com.omninest.modules.task.runtime.ConditionalOnSchedulerRuntime;
import java.time.Duration;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * 背景库对账调度器。
 * 每日凌晨执行孤儿清理、缺失对象标记与卡死任务自愈,仅在 scheduler 运行角色节点生效。
 *
 * @author OmniNest
 */
@Slf4j
@Component
@ConditionalOnSchedulerRuntime
public class BackdropReconciliationScheduler {

    private static final String RECONCILE_LOCK_KEY = "omninest:scheduler:backdrop:reconcile";
    private static final Duration RECONCILE_LOCK_TTL = Duration.ofMinutes(30);

    private final BackdropReconciliationService backdropReconciliationService;
    private final DistributedLock distributedLock;

    /**
     * 兼容不注入分布式锁的既有单测构造。
     */
    public BackdropReconciliationScheduler(BackdropReconciliationService backdropReconciliationService) {
        this(backdropReconciliationService, null);
    }

    /**
     * 创建背景库对账调度器。
     *
     * @param backdropReconciliationService 背景库对账服务
     * @param distributedLock 分布式锁（防止多调度实例并发对账）
     */
    @Autowired
    public BackdropReconciliationScheduler(
            BackdropReconciliationService backdropReconciliationService,
            DistributedLock distributedLock
    ) {
        this.backdropReconciliationService = backdropReconciliationService;
        this.distributedLock = distributedLock;
    }

    /**
     * 每天凌晨 3:40 执行背景库对账。
     */
    @Scheduled(cron = "0 40 3 * * *")
    public void reconcile() {
        String token = null;
        if (distributedLock != null) {
            token = distributedLock.newToken();
            if (!distributedLock.tryLock(RECONCILE_LOCK_KEY, token, RECONCILE_LOCK_TTL)) {
                log.info("背景库对账已在其他调度实例执行中，跳过本轮");
                return;
            }
        }
        try {
            log.info("背景库对账调度开始");
            backdropReconciliationService.reconcile();
            log.info("背景库对账调度结束");
        } finally {
            if (distributedLock != null && token != null) {
                try {
                    distributedLock.unlock(RECONCILE_LOCK_KEY, token);
                } catch (RuntimeException ex) {
                    log.warn("背景库对账分布式锁释放失败: lockKey={}", RECONCILE_LOCK_KEY, ex);
                }
            }
        }
    }
}
