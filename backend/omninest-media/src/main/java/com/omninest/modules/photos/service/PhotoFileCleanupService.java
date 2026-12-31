package com.omninest.modules.photos.service;

import com.omninest.common.cache.ReadThroughCache;
import com.omninest.common.sync.SyncAction;
import com.omninest.common.sync.SyncScope;
import com.omninest.modules.file.event.FileNodesSoftDeletedEvent;
import com.omninest.modules.file.service.FileBusinessReference;
import com.omninest.modules.file.service.FilePurgeParticipant;
import com.omninest.modules.file.service.PurgeContext;
import com.omninest.modules.file.service.PurgeContributionWriter;
import com.omninest.modules.file.service.ResourceShareLinkService;
import com.omninest.modules.media.service.MediaFileVisibilitySyncParticipant;
import com.omninest.modules.media.service.MediaSyncEventService;
import com.omninest.modules.photos.domain.PhotoAlbum;
import com.omninest.modules.photos.domain.PhotoEditVersion;
import com.omninest.modules.photos.domain.PhotoItem;
import com.omninest.modules.photos.repository.PhotoAlbumItemRepository;
import com.omninest.modules.photos.repository.PhotoAlbumRepository;
import com.omninest.modules.photos.repository.PhotoContentAnalysisRunRepository;
import com.omninest.modules.photos.repository.PhotoContentLabelRepository;
import com.omninest.modules.photos.repository.PhotoEditVersionRepository;
import com.omninest.modules.photos.repository.PhotoFavoriteRepository;
import com.omninest.modules.photos.repository.PhotoItemRepository;
import com.omninest.modules.photos.repository.PhotoTagRepository;
import java.util.ArrayList;
import java.util.Collection;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.context.event.EventListener;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/**
 * 文件删除触发的照片业务数据清理服务。
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class PhotoFileCleanupService implements
        FilePurgeParticipant,
        MediaFileVisibilitySyncParticipant {
    private static final String MODULE = "PHOTOS";
    private static final String RESOURCE_TYPE = "PHOTO_ITEM";
    private final PhotoItemRepository itemRepository;
    private final PhotoAlbumItemRepository albumItemRepository;
    private final PhotoFavoriteRepository favoriteRepository;
    private final PhotoAlbumRepository albumRepository;
    private final PhotoTagRepository tagRepository;
    private final PhotoEditVersionRepository editVersionRepository;
    private final PhotoThumbnailService photoThumbnailService;
    private final PhotoContentLabelRepository contentLabelRepository;
    private final PhotoContentAnalysisRunRepository contentAnalysisRunRepository;
    private final MediaSyncEventService syncEventService;
    private final ReadThroughCache readThroughCache;
    private final ResourceShareLinkService resourceShareLinkService;

    /**
     * 查询目标文件的照片条目引用。
     *
     * @param context 删除上下文
     * @return 照片条目引用
     */
    @Override
    @Transactional(readOnly = true)
    public List<FileBusinessReference> findBusinessReferences(PurgeContext context) {
        return itemRepository
                .findByFileNodeIdIn(context.fileNodeIds())
                .stream()
                .map(photo -> new FileBusinessReference(
                        MODULE,
                        RESOURCE_TYPE,
                        photo.getId(),
                        photo.getFileNodeId()
                ))
                .toList();
    }

    /**
     * 贡献照片封面和全部非破坏性编辑版本文件。
     *
     * @param context 删除上下文
     * @param writer 资源写入器
     */
    @Override
    @Transactional(readOnly = true)
    public void contribute(PurgeContext context, PurgeContributionWriter writer) {
        List<PhotoItem> photos = itemRepository
                .findByFileNodeIdIn(context.fileNodeIds());
        if (photos.isEmpty()) {
            return;
        }
        List<UUID> photoIds = photos.stream().map(PhotoItem::getId).toList();
        writer.addFileNodeIds(photos.stream()
                .map(PhotoItem::getCoverFileId)
                .filter(Objects::nonNull)
                .toList());
        writer.addFileNodeIds(photos.stream()
                .map(PhotoItem::getMotionVideoFileNodeId)
                .filter(Objects::nonNull)
                .toList());
        List<PhotoEditVersion> versions = editVersionRepository.findByPhotoIdIn(photoIds);
        writer.addFileNodeIds(versions.stream()
                .map(PhotoEditVersion::getFileId)
                .filter(Objects::nonNull)
                .toList());
        // 收集原图与每个编辑版本的全部候选格式派生缩略图，防止编辑覆盖 coverFileId 或 .jpg/.webp 切换后残留孤儿。
        List<UUID> thumbnailFileIds = new ArrayList<>();
        for (PhotoItem photo : photos) {
            if (photo.getFileNodeId() != null) {
                thumbnailFileIds.addAll(photoThumbnailService.findAllRegisteredThumbnailFileNodeIds(
                        photo.getOwnerUserId(), photo.getFileNodeId()));
            }
        }
        for (PhotoEditVersion version : versions) {
            if (version.getFileId() == null) {
                continue;
            }
            // 事务内只读数据库登记行，禁止发 MinIO HEAD 远程 IO。
            thumbnailFileIds.addAll(photoThumbnailService.findAllRegisteredThumbnailFileNodeIds(
                    version.getOwnerUserId(), version.getFileId()));
        }
        writer.addFileNodeIds(thumbnailFileIds);
    }

    /**
     * 幂等清理照片业务记录并保留空相册。
     *
     * @param context 删除上下文
     */
    @Override
    @Transactional(rollbackFor = Exception.class)
    public void finalizePurge(PurgeContext context) {
        List<UUID> fileNodeIds = List.copyOf(context.fileNodeIds());
        Map<UUID, List<PhotoItem>> photosByOwner = itemRepository.findByFileNodeIdIn(fileNodeIds).stream()
                .collect(Collectors.groupingBy(
                        PhotoItem::getOwnerUserId,
                        LinkedHashMap::new,
                        Collectors.toList()
                ));
        photosByOwner.forEach(this::deletePhotoRows);
        clearDanglingFileReferences(fileNodeIds);
    }

    /**
     * 处理文件移入回收站事件：保留照片业务行，但同步重算受影响相册计数并在提交后失效看板缓存。
     *
     * @param event 文件节点软删除事件
     */
    @EventListener
    @Transactional(rollbackFor = Exception.class)
    public void handleFileNodesSoftDeleted(FileNodesSoftDeletedEvent event) {
        if (event.fileNodeIds() == null || event.fileNodeIds().isEmpty()) {
            return;
        }
        refreshVisibilitySideEffects(event.fileNodeIds());
        log.debug("文件移入回收站，已同步照片相册计数与缓存失效: ownerUserId={}, fileNodeCount={}",
                event.ownerUserId(), event.fileNodeIds().size());
    }

    /**
     * 使引用指定文件节点的照片库缓存失效，并同步重算受影响相册计数。
     *
     * @param fileNodeIds 文件节点 ID
     */
    @Override
    @Transactional(rollbackFor = Exception.class)
    public void invalidateFileVisibility(Collection<UUID> fileNodeIds) {
        if (fileNodeIds == null || fileNodeIds.isEmpty()) {
            return;
        }
        Map<UUID, List<PhotoItem>> photosByOwner = refreshVisibilitySideEffects(fileNodeIds);
        photosByOwner.keySet().forEach(ownerUserId -> syncEventService.invalidate(
                ownerUserId,
                SyncScope.PHOTOS,
                "PHOTO_LIBRARY",
                Map.of("reason", "FILE_VISIBILITY_CHANGED")
        ));
    }

    private Map<UUID, List<PhotoItem>> refreshVisibilitySideEffects(Collection<UUID> fileNodeIds) {
        Map<UUID, List<PhotoItem>> photosByOwner = itemRepository.findByFileNodeIdIn(fileNodeIds).stream()
                .filter(item -> item.getOwnerUserId() != null)
                .collect(Collectors.groupingBy(
                        PhotoItem::getOwnerUserId,
                        LinkedHashMap::new,
                        Collectors.toList()
                ));
        photosByOwner.forEach((ownerUserId, photos) -> {
            List<UUID> photoIds = photos.stream().map(PhotoItem::getId).toList();
            List<UUID> affectedAlbumIds = albumItemRepository.findAlbumIdsByPhotoIdIn(photoIds);
            refreshAffectedAlbums(ownerUserId, affectedAlbumIds);
            invalidateDashboardAfterCommit(ownerUserId);
        });
        return photosByOwner;
    }

    private void invalidateDashboardAfterCommit(UUID ownerUserId) {
        String key = "omninest:dashboard:photo:" + ownerUserId;
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    readThroughCache.invalidate(key);
                }
            });
            return;
        }
        readThroughCache.invalidate(key);
    }

    private void deletePhotoRows(UUID ownerUserId, List<PhotoItem> photos) {
        if (photos.isEmpty()) {
            return;
        }
        List<UUID> photoIds = photos.stream().map(PhotoItem::getId).toList();
        // 照片行删除后公开单图链接必须一起失效，否则 token 仍能读到已永久删除的内容。
        resourceShareLinkService.revokeAllByResourceIds(photoIds);
        tagRepository.deleteByOwnerUserIdAndPhotoIdIn(ownerUserId, photoIds);
        editVersionRepository.deleteByPhotoIdIn(photoIds);
        contentLabelRepository.deleteByPhotoIdIn(photoIds);
        contentAnalysisRunRepository.deleteByPhotoIdIn(photoIds);
        List<UUID> affectedAlbumIds = albumItemRepository.findAlbumIdsByPhotoIdIn(photoIds);
        albumItemRepository.deleteByPhotoIdIn(photoIds);
        favoriteRepository.deleteByPhotoIdIn(photoIds);
        itemRepository.deleteAllInBatch(photos);
        invalidateDashboardAfterCommit(ownerUserId);
        refreshAffectedAlbums(ownerUserId, affectedAlbumIds);
        for (PhotoItem photo : photos) {
            syncEventService.record(
                    ownerUserId,
                    SyncScope.PHOTOS,
                    "PHOTO_ITEM",
                    photo.getId().toString(),
                    SyncAction.DELETED,
                    photo.getVersion(),
                    Map.of()
            );
        }
    }

    private void refreshAffectedAlbums(UUID ownerUserId, List<UUID> affectedAlbumIds) {
        if (affectedAlbumIds.isEmpty()) {
            return;
        }
        List<PhotoAlbum> albums = albumRepository
                .findAllByIdInAndOwnerUserId(affectedAlbumIds, ownerUserId);
        Map<UUID, Long> counts = albumItemRepository
                .countActivePhotosByAlbumIds(affectedAlbumIds)
                .stream()
                .collect(Collectors.toMap(
                        row -> (UUID) row[0],
                        row -> ((Number) row[1]).longValue(),
                        (left, right) -> left
                ));
        for (PhotoAlbum album : albums) {
            // 与 PhotoAlbumService 同一口径：相册计数只算未进回收站且未删除的照片，
            // 用裸 count 会把回收站里的照片重新算回去；按相册批量聚合避免逐行 count。
            album.setPhotoCount(counts.getOrDefault(album.getId(), 0L).intValue());
        }
        if (!albums.isEmpty()) {
            albumRepository.saveAll(albums);
        }
    }

    private void clearDanglingFileReferences(List<UUID> deletedFileIds) {
        Set<UUID> fileIds = new HashSet<>(deletedFileIds);
        itemRepository.findByCoverFileIdIn(fileIds)
                .forEach(photo -> photo.setCoverFileId(null));
        // 活动编辑产物被永久删除后回退到原图（activeFileId 为空即使用 fileNodeId）。
        itemRepository.findByActiveFileIdIn(fileIds)
                .forEach(photo -> photo.setActiveFileId(null));
        // 动态照片运动视频被删除后不再签发播放地址，并同步重置 motionState 避免残留 READY 状态。
        itemRepository.findByMotionVideoFileNodeIdIn(fileIds)
                .forEach(photo -> {
                    photo.setMotionVideoFileNodeId(null);
                    photo.setMotionState(null);
                });
        albumRepository.findByCoverFileIdIn(fileIds)
                .forEach(album -> album.setCoverFileId(null));
    }
}
