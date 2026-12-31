package com.omninest.modules.video.service;

import com.omninest.common.user.UserDataPurgePort;
import com.omninest.modules.media.service.MediaPlaybackCleanupService;
import com.omninest.modules.video.repository.MediaLibraryAccessRepository;
import com.omninest.modules.video.repository.MediaSeriesFavoriteRepository;
import com.omninest.modules.video.repository.MediaVideoCollectionItemRepository;
import com.omninest.modules.video.repository.MediaVideoCollectionRepository;
import com.omninest.modules.video.repository.MediaVideoFavoriteRepository;
import com.omninest.modules.video.repository.MediaWatchHistoryRepository;
import java.util.UUID;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * 媒体模块的用户删除清理：影视库成员授权、观看历史、收藏、合集与播放进度。
 *
 * <p>照片检索已收敛到数据库，用户删除只依赖行级清理，不再需要跨进程清理索引卷。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Service
public class MediaUserDataPurgeService implements UserDataPurgePort {

    private final MediaLibraryAccessRepository mediaLibraryAccessRepository;
    private final MediaWatchHistoryRepository watchHistoryRepository;
    private final MediaVideoFavoriteRepository videoFavoriteRepository;
    private final MediaSeriesFavoriteRepository seriesFavoriteRepository;
    private final MediaVideoCollectionItemRepository collectionItemRepository;
    private final MediaVideoCollectionRepository collectionRepository;
    private final MediaPlaybackCleanupService playbackCleanupService;

    @Autowired
    public MediaUserDataPurgeService(
            MediaLibraryAccessRepository mediaLibraryAccessRepository,
            MediaWatchHistoryRepository watchHistoryRepository,
            MediaVideoFavoriteRepository videoFavoriteRepository,
            MediaSeriesFavoriteRepository seriesFavoriteRepository,
            MediaVideoCollectionItemRepository collectionItemRepository,
            MediaVideoCollectionRepository collectionRepository,
            MediaPlaybackCleanupService playbackCleanupService
    ) {
        this.mediaLibraryAccessRepository = mediaLibraryAccessRepository;
        this.watchHistoryRepository = watchHistoryRepository;
        this.videoFavoriteRepository = videoFavoriteRepository;
        this.seriesFavoriteRepository = seriesFavoriteRepository;
        this.collectionItemRepository = collectionItemRepository;
        this.collectionRepository = collectionRepository;
        this.playbackCleanupService = playbackCleanupService;
    }

    /** 兼容旧单测的单参构造器。 */
    public MediaUserDataPurgeService(MediaLibraryAccessRepository mediaLibraryAccessRepository) {
        this(mediaLibraryAccessRepository, null, null, null, null, null, null);
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public void purgeUserData(UUID userId) {
        mediaLibraryAccessRepository.deleteByUserId(userId);
        if (watchHistoryRepository != null) {
            watchHistoryRepository.deleteByOwnerUserId(userId);
        }
        if (videoFavoriteRepository != null) {
            videoFavoriteRepository.deleteByOwnerUserId(userId);
        }
        if (seriesFavoriteRepository != null) {
            seriesFavoriteRepository.deleteByOwnerUserId(userId);
        }
        if (collectionItemRepository != null) {
            collectionItemRepository.deleteByOwnerUserId(userId);
        }
        if (collectionRepository != null) {
            collectionRepository.deleteByOwnerUserId(userId);
        }
        if (playbackCleanupService != null) {
            playbackCleanupService.deleteAllByOwnerUserId(userId);
        }
        log.info("已清理媒体模块用户授权与活动记录: userId={}", userId);
    }
}
