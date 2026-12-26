package com.omninest.modules.video.service;

import com.omninest.common.cache.ReadThroughCache;
import com.omninest.modules.media.domain.MediaPlaybackType;
import com.omninest.modules.media.event.MediaProgressChangedEvent;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/**
 * 监听播放进度变化并失效视频仪表盘缓存，保证继续观看列表与统计及时刷新。
 *
 * @author OmniNest
 */
@Component
@RequiredArgsConstructor
public class VideoDashboardCacheInvalidator {
    private static final String CACHE_KEY_PREFIX = "omninest:dashboard:video:";

    private final ReadThroughCache readThroughCache;

    /**
     * 处理视频播放进度变化事件。
     *
     * <p>延迟至事务提交后执行，避免事务回滚或未提交前并发读把旧数据重新写回缓存。</p>
     *
     * @param event 播放进度变化事件
     */
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT, fallbackExecution = true)
    public void onProgressChanged(MediaProgressChangedEvent event) {
        if (event.mediaType() != MediaPlaybackType.VIDEO) {
            return;
        }
        invalidateAfterCommit(readThroughCache, event.ownerUserId());
    }

    /**
     * 在活动事务提交后失效视频仪表盘缓存；若当前无事务上下文则立即失效。
     *
     * @param readThroughCache 缓存客户端
     * @param ownerUserId 所有者用户 ID
     */
    public static void invalidateAfterCommit(ReadThroughCache readThroughCache, UUID ownerUserId) {
        if (readThroughCache == null || ownerUserId == null) {
            return;
        }
        String cacheKey = CACHE_KEY_PREFIX + ownerUserId;
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    readThroughCache.invalidate(cacheKey);
                }
            });
            return;
        }
        readThroughCache.invalidate(cacheKey);
    }
}
