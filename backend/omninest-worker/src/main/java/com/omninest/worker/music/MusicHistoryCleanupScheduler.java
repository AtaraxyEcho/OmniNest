package com.omninest.worker.music;

import com.omninest.common.concurrency.DistributedLock;
import com.omninest.modules.music.service.MusicLibraryService;
import com.omninest.modules.task.runtime.ConditionalOnSchedulerRuntime;
import java.time.Duration;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * 音乐播放历史过期清理调度器。
 *
 * @author OmniNest
 */
@Slf4j
@Component
@ConditionalOnSchedulerRuntime
public class MusicHistoryCleanupScheduler {

    private static final String LOCK_KEY = "omninest:music:history-cleanup";
    private static final Duration LOCK_TTL = Duration.ofMinutes(15);

    private final MusicLibraryService musicLibraryService;
    private final DistributedLock distributedLock;

    public MusicHistoryCleanupScheduler(MusicLibraryService musicLibraryService) {
        this(musicLibraryService, null);
    }

    @Autowired
    public MusicHistoryCleanupScheduler(
            MusicLibraryService musicLibraryService,
            DistributedLock distributedLock
    ) {
        this.musicLibraryService = musicLibraryService;
        this.distributedLock = distributedLock;
    }

    /**
     * 按计划清理超过保留期的播放历史。
     */
    @Scheduled(cron = "${omninest.music.history-cleanup-cron:0 20 3 * * *}")
    public void cleanupExpiredHistory() {
        String lockToken = null;
        if (distributedLock != null) {
            lockToken = distributedLock.newToken();
            if (!distributedLock.tryLock(LOCK_KEY, lockToken, LOCK_TTL)) {
                log.debug("音乐播放历史过期清理已被其他实例持有，本轮跳过");
                return;
            }
        }
        try {
            musicLibraryService.cleanupExpiredPlayHistory();
        } catch (RuntimeException exception) {
            log.error("音乐播放历史过期清理失败: errorType={}", exception.getClass().getSimpleName(), exception);
        } finally {
            if (distributedLock != null && lockToken != null) {
                distributedLock.unlock(LOCK_KEY, lockToken);
            }
        }
    }
}
