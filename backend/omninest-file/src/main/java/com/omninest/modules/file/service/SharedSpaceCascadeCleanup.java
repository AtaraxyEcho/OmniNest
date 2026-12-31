package com.omninest.modules.file.service;

import com.omninest.common.cache.ReadThroughCache;
import com.omninest.modules.file.domain.ShareLink;
import com.omninest.modules.file.repository.FileAccessRecordRepository;
import com.omninest.modules.file.repository.FileFavoriteRepository;
import com.omninest.modules.file.repository.FileNodePermissionRepository;
import com.omninest.modules.file.repository.ShareLinkRepository;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/**
 * 跨空间移动整棵子树时撤销其对外授权：公开分享链接、细粒度节点权限与非所有者收藏。
 *
 * <p>从 {@link SharedSpaceService} 拆出：这两类撤销只按资源集合分块批量处理，
 * 避免大目录超过 PostgreSQL JDBC 参数上限；缓存驱逐延后至事务提交后执行。</p>
 *
 * @author OmniNest
 */
@Service
public class SharedSpaceCascadeCleanup {

    private static final String SHARE_LINK_CACHE_PREFIX = "omninest:share:link:";
    private static final int BATCH_SIZE = 500;

    private final ShareLinkRepository shareLinkRepository;
    private final FileNodePermissionRepository fileNodePermissionRepository;
    private final ReadThroughCache readThroughCache;
    private final FileFavoriteRepository fileFavoriteRepository;
    private final FileAccessRecordRepository fileAccessRecordRepository;

    @Autowired
    public SharedSpaceCascadeCleanup(
            ShareLinkRepository shareLinkRepository,
            FileNodePermissionRepository fileNodePermissionRepository,
            ReadThroughCache readThroughCache,
            FileFavoriteRepository fileFavoriteRepository,
            FileAccessRecordRepository fileAccessRecordRepository
    ) {
        this.shareLinkRepository = shareLinkRepository;
        this.fileNodePermissionRepository = fileNodePermissionRepository;
        this.readThroughCache = readThroughCache;
        this.fileFavoriteRepository = fileFavoriteRepository;
        this.fileAccessRecordRepository = fileAccessRecordRepository;
    }

    SharedSpaceCascadeCleanup(
            ShareLinkRepository shareLinkRepository,
            FileNodePermissionRepository fileNodePermissionRepository,
            ReadThroughCache readThroughCache,
            FileFavoriteRepository fileFavoriteRepository
    ) {
        this(shareLinkRepository, fileNodePermissionRepository, readThroughCache, fileFavoriteRepository, null);
    }

    SharedSpaceCascadeCleanup(
            ShareLinkRepository shareLinkRepository,
            FileNodePermissionRepository fileNodePermissionRepository,
            ReadThroughCache readThroughCache
    ) {
        this(shareLinkRepository, fileNodePermissionRepository, readThroughCache, null, null);
    }

    /**
     * 撤销整棵子树的公开分享链接，并在事务提交后清掉读穿透缓存。
     *
     * @param fileNodeIds 子树节点 ID 集合
     */
    @Transactional(rollbackFor = Exception.class)
    public void revokeShareLinks(List<UUID> fileNodeIds) {
        if (fileNodeIds.isEmpty()) {
            return;
        }
        Instant now = Instant.now();
        List<String> keysToInvalidate = new ArrayList<>();
        for (int start = 0; start < fileNodeIds.size(); start += BATCH_SIZE) {
            List<UUID> batch = fileNodeIds.subList(start, Math.min(start + BATCH_SIZE, fileNodeIds.size()));
            List<ShareLink> active = shareLinkRepository.findByResourceIdInAndDisabledAtIsNull(batch);
            shareLinkRepository.disableByResourceIdIn(batch, now);
            for (ShareLink link : active) {
                keysToInvalidate.add(SHARE_LINK_CACHE_PREFIX + link.getTokenHash());
            }
        }
        invalidateAfterCommit(keysToInvalidate);
    }

    /**
     * 撤销整棵子树的细粒度节点权限（移入共享空间时）。
     *
     * @param fileNodeIds 子树节点 ID 集合
     */
    @Transactional(rollbackFor = Exception.class)
    public void revokeFilePermissions(List<UUID> fileNodeIds) {
        for (int start = 0; start < fileNodeIds.size(); start += BATCH_SIZE) {
            List<UUID> batch = fileNodeIds.subList(start, Math.min(start + BATCH_SIZE, fileNodeIds.size()));
            fileNodePermissionRepository.deleteByFileNodeIdIn(batch);
        }
    }

    /**
     * 清理共享文件移回个人空间后其他成员遗留的收藏行。
     *
     * @param fileNodeIds 迁移节点 ID 集合
     * @param ownerUserId 个人空间目标所有者 ID
     */
    @Transactional(rollbackFor = Exception.class)
    public void cleanupNonOwnerFavorites(List<UUID> fileNodeIds, UUID ownerUserId) {
        if (fileFavoriteRepository == null || fileNodeIds == null || fileNodeIds.isEmpty() || ownerUserId == null) {
            return;
        }
        for (int start = 0; start < fileNodeIds.size(); start += BATCH_SIZE) {
            List<UUID> batch = fileNodeIds.subList(start, Math.min(start + BATCH_SIZE, fileNodeIds.size()));
            fileFavoriteRepository.deleteByFileNode_IdInAndOwnerUserIdNot(batch, ownerUserId);
        }
    }

    /**
     * 清理共享文件移回个人空间后其他成员遗留的最近访问记录，阻断私密元数据泄露。
     *
     * @param fileNodeIds 迁移节点 ID 集合
     * @param ownerUserId 个人空间目标所有者 ID
     */
    @Transactional(rollbackFor = Exception.class)
    public void cleanupNonOwnerAccessRecords(List<UUID> fileNodeIds, UUID ownerUserId) {
        if (fileAccessRecordRepository == null
                || fileNodeIds == null
                || fileNodeIds.isEmpty()
                || ownerUserId == null) {
            return;
        }
        for (int start = 0; start < fileNodeIds.size(); start += BATCH_SIZE) {
            List<UUID> batch = fileNodeIds.subList(start, Math.min(start + BATCH_SIZE, fileNodeIds.size()));
            fileAccessRecordRepository.deleteByFileNode_IdInAndOwnerUserIdNot(batch, ownerUserId);
        }
    }

    private void invalidateAfterCommit(List<String> keys) {
        if (keys.isEmpty()) {
            return;
        }
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    keys.forEach(readThroughCache::invalidate);
                }
            });
            return;
        }
        keys.forEach(readThroughCache::invalidate);
    }
}
