package com.omninest.modules.reader.service;

import com.omninest.common.access.SharedSpaceAccessQuery;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.sync.SyncAction;
import com.omninest.common.sync.SyncScope;
import com.omninest.modules.media.service.MediaSyncEventService;
import com.omninest.modules.reader.domain.ReaderCollection;
import com.omninest.modules.reader.domain.ReaderCollectionItem;
import com.omninest.modules.reader.domain.ReaderItem;
import com.omninest.modules.reader.dto.ReaderDtos.CreateCollectionRequest;
import com.omninest.modules.reader.dto.ReaderDtos.ReaderCollectionDto;
import com.omninest.modules.reader.dto.ReaderDtos.UpdateCollectionRequest;
import com.omninest.modules.reader.repository.ReaderCollectionItemRepository;
import com.omninest.modules.reader.repository.ReaderCollectionRepository;
import com.omninest.modules.reader.repository.ReaderItemRepository;
import java.util.ArrayList;
import java.util.Collection;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * 用户自定义书单 / 收藏集管理服务。
 */
@Slf4j
@Service
public class ReaderCollectionService {

    private static final int MAX_COLLECTIONS_PER_USER = 50;
    private static final int MAX_PREVIEW_COVERS = 4;

    private final ReaderCollectionRepository collectionRepository;
    private final ReaderCollectionItemRepository collectionItemRepository;
    private final ReaderItemRepository itemRepository;
    private final ReaderItemService readerItemService;
    private final MediaSyncEventService syncEventService;
    private final SharedSpaceAccessQuery sharedSpaceAccessQuery;

    @Autowired
    public ReaderCollectionService(
            ReaderCollectionRepository collectionRepository,
            ReaderCollectionItemRepository collectionItemRepository,
            ReaderItemRepository itemRepository,
            ReaderItemService readerItemService,
            MediaSyncEventService syncEventService,
            SharedSpaceAccessQuery sharedSpaceAccessQuery
    ) {
        this.collectionRepository = collectionRepository;
        this.collectionItemRepository = collectionItemRepository;
        this.itemRepository = itemRepository;
        this.readerItemService = readerItemService;
        this.syncEventService = syncEventService;
        this.sharedSpaceAccessQuery = sharedSpaceAccessQuery;
    }

    ReaderCollectionService(
            ReaderCollectionRepository collectionRepository,
            ReaderCollectionItemRepository collectionItemRepository,
            ReaderItemRepository itemRepository,
            ReaderItemService readerItemService,
            MediaSyncEventService syncEventService
    ) {
        this(collectionRepository, collectionItemRepository, itemRepository, readerItemService, syncEventService, null);
    }

    /**
     * 列出当前用户的全部自定义书单（含可见活跃条目计数与最多 4 册预览封面）。
     */
    @Transactional(readOnly = true)
    public List<ReaderCollectionDto> listCollections(UUID ownerUserId) {
        List<ReaderCollection> collections = collectionRepository
                .findByOwnerUserIdOrderByPinnedDescSortOrderAscUpdatedAtDesc(ownerUserId);
        if (collections.isEmpty()) {
            return List.of();
        }
        return hydrateCollectionDtos(ownerUserId, collections);
    }

    private List<ReaderCollectionDto> hydrateCollectionDtos(
            UUID ownerUserId,
            List<ReaderCollection> collections
    ) {
        List<UUID> collectionIds = collections.stream().map(ReaderCollection::getId).toList();
        boolean sharedVisible = sharedSpaceAccessQuery != null && sharedSpaceAccessQuery.canBrowse(ownerUserId);
        List<ReaderCollectionItem> mappings = collectionItemRepository
                .findVisibleActiveByCollectionIdIn(ownerUserId, sharedVisible, collectionIds);

        Map<UUID, List<UUID>> itemIdsByCollection = new LinkedHashMap<>();
        Set<UUID> previewCandidateIds = new LinkedHashSet<>();
        for (ReaderCollectionItem mapping : mappings) {
            List<UUID> list = itemIdsByCollection.computeIfAbsent(mapping.getCollectionId(), ignored -> new ArrayList<>());
            list.add(mapping.getReaderItemId());
            if (list.size() <= MAX_PREVIEW_COVERS) {
                previewCandidateIds.add(mapping.getReaderItemId());
            }
        }

        Map<UUID, ReaderItem> previewItems = previewCandidateIds.isEmpty()
                ? Map.of()
                : itemRepository.findAllById(previewCandidateIds).stream()
                        .collect(Collectors.toMap(ReaderItem::getId, item -> item));

        List<ReaderCollectionDto> result = new ArrayList<>(collections.size());
        for (ReaderCollection collection : collections) {
            List<UUID> itemIds = itemIdsByCollection.getOrDefault(collection.getId(), List.of());
            List<String> coverUrls = new ArrayList<>(MAX_PREVIEW_COVERS);
            for (UUID itemId : itemIds) {
                if (coverUrls.size() >= MAX_PREVIEW_COVERS) {
                    break;
                }
                ReaderItem item = previewItems.get(itemId);
                if (item != null) {
                    String coverUrl = ReaderMetadataService.visibleCoverUrl(item);
                    if (coverUrl != null && coverUrl.startsWith("/api/v1/reader/items/")
                            && item.getCoverFileId() != null) {
                        coverUrl = coverUrl + (coverUrl.contains("?") ? "&v=" : "?v=") + item.getCoverFileId();
                    }
                    if (coverUrl != null && !coverUrl.isBlank()) {
                        coverUrls.add(coverUrl);
                    }
                }
            }
            result.add(toDto(collection, itemIds.size(), coverUrls));
        }
        return result;
    }

    /**
     * 新建自定义书单。
     */
    @Transactional(rollbackFor = Exception.class)
    public ReaderCollectionDto createCollection(UUID ownerUserId, CreateCollectionRequest request) {
        if (request == null || request.name() == null || request.name().trim().isEmpty()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "书单名称不能为空");
        }
        if (collectionRepository.countByOwnerUserId(ownerUserId) >= MAX_COLLECTIONS_PER_USER) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "自定义书单数量已达上限（" + MAX_COLLECTIONS_PER_USER + "）");
        }
        String trimmedName = request.name().trim();
        if (collectionRepository.existsByOwnerUserIdAndNameIgnoreCase(ownerUserId, trimmedName)) {
            throw new BusinessException(ErrorCode.CONFLICT, "已存在同名书单");
        }

        ReaderCollection collection = new ReaderCollection();
        collection.setOwnerUserId(ownerUserId);
        collection.setName(trimmedName);
        collection.setDescription(trimToNull(request.description()));
        collection.setIcon(trimToNull(request.icon()));
        collection.setAccentColor(trimToNull(request.accentColor()));
        collection.setPinned(Boolean.TRUE.equals(request.pinned()));
        try {
            collectionRepository.saveAndFlush(collection);
        } catch (DataIntegrityViolationException ex) {
            throw new BusinessException(ErrorCode.CONFLICT, "已存在同名书单");
        }
        recordCollectionSync(ownerUserId, collection.getId(), SyncAction.CREATED);
        log.info("创建自定义书单: userId={}, collectionId={}, name={}", ownerUserId, collection.getId(), trimmedName);
        return toDto(collection, 0L, List.of());
    }

    /**
     * 更新自定义书单信息。
     */
    @Transactional(rollbackFor = Exception.class)
    public ReaderCollectionDto updateCollection(UUID ownerUserId, UUID collectionId, UpdateCollectionRequest request) {
        ReaderCollection collection = requireOwnedCollection(ownerUserId, collectionId);
        if (request != null) {
            if (request.name() != null) {
                String trimmedName = request.name().trim();
                if (trimmedName.isEmpty()) {
                    throw new BusinessException(ErrorCode.PARAM_ERROR, "书单名称不能为空");
                }
                if (collectionRepository.existsByOwnerUserIdAndNameIgnoreCaseAndIdNot(
                        ownerUserId, trimmedName, collectionId)) {
                    throw new BusinessException(ErrorCode.CONFLICT, "已存在同名书单");
                }
                collection.setName(trimmedName);
            }
            if (request.description() != null) {
                collection.setDescription(trimToNull(request.description()));
            }
            if (request.icon() != null) {
                collection.setIcon(trimToNull(request.icon()));
            }
            if (request.accentColor() != null) {
                collection.setAccentColor(trimToNull(request.accentColor()));
            }
            if (request.sortOrder() != null) {
                collection.setSortOrder(request.sortOrder());
            }
            if (request.pinned() != null) {
                collection.setPinned(request.pinned());
            }
        }
        try {
            collectionRepository.saveAndFlush(collection);
        } catch (DataIntegrityViolationException ex) {
            throw new BusinessException(ErrorCode.CONFLICT, "已存在同名书单");
        }
        recordCollectionSync(ownerUserId, collectionId, SyncAction.UPDATED);
        return hydrateCollectionDtos(ownerUserId, List.of(collection)).getFirst();
    }

    /**
     * 删除自定义书单（仅删除书单与条目映射，绝不删除原书）。
     */
    @Transactional(rollbackFor = Exception.class)
    public void deleteCollection(UUID ownerUserId, UUID collectionId) {
        ReaderCollection collection = requireOwnedCollection(ownerUserId, collectionId);
        collectionItemRepository.deleteByCollectionId(collectionId);
        collectionRepository.delete(collection);
        recordCollectionSync(ownerUserId, collectionId, SyncAction.DELETED);
        log.info("删除自定义书单: userId={}, collectionId={}", ownerUserId, collectionId);
    }

    /**
     * 批量将条目加入书单（幂等跳过已在书单中的条目）。
     */
    @Transactional(rollbackFor = Exception.class)
    public int addItems(UUID ownerUserId, UUID collectionId, Collection<UUID> itemIds) {
        ReaderCollection collection = requireOwnedCollection(ownerUserId, collectionId);
        if (itemIds == null || itemIds.isEmpty()) {
            return 0;
        }
        int nextSort = collectionItemRepository.findMaxSortOrderByCollectionId(collectionId) + 1;
        int added = 0;
        for (UUID itemId : new LinkedHashSet<>(itemIds)) {
            if (itemId == null) {
                continue;
            }
            readerItemService.requireItem(ownerUserId, itemId);
            if (collectionItemRepository.existsByCollectionIdAndReaderItemId(collectionId, itemId)) {
                continue;
            }
            ReaderCollectionItem mapping = new ReaderCollectionItem();
            mapping.setCollectionId(collection.getId());
            mapping.setOwnerUserId(ownerUserId);
            mapping.setReaderItemId(itemId);
            mapping.setSortOrder(nextSort++);
            collectionItemRepository.save(mapping);
            added++;
        }
        if (added > 0) {
            collectionRepository.save(collection);
            recordCollectionSync(ownerUserId, collectionId, SyncAction.UPDATED);
        }
        return added;
    }

    /**
     * 批量将条目移出书单。
     */
    @Transactional(rollbackFor = Exception.class)
    public void removeItems(UUID ownerUserId, UUID collectionId, Collection<UUID> itemIds) {
        requireOwnedCollection(ownerUserId, collectionId);
        if (itemIds == null || itemIds.isEmpty()) {
            return;
        }
        List<UUID> distinct = itemIds.stream().filter(Objects::nonNull).distinct().toList();
        if (distinct.isEmpty()) {
            return;
        }
        collectionItemRepository.deleteByCollectionIdAndReaderItemIdIn(collectionId, distinct);
        recordCollectionSync(ownerUserId, collectionId, SyncAction.UPDATED);
    }

    /**
     * 重排书单内条目顺序。
     */
    @Transactional(rollbackFor = Exception.class)
    public void reorderItems(UUID ownerUserId, UUID collectionId, List<UUID> orderedItemIds) {
        requireOwnedCollection(ownerUserId, collectionId);
        List<ReaderCollectionItem> existing = collectionItemRepository
                .findByCollectionIdOrderBySortOrderAscAddedAtDesc(collectionId);
        if (existing.isEmpty()) {
            return;
        }
        Map<UUID, ReaderCollectionItem> byItemId = existing.stream()
                .collect(Collectors.toMap(ReaderCollectionItem::getReaderItemId, m -> m, (a, b) -> a));
        int order = 0;
        Set<UUID> applied = new LinkedHashSet<>();
        for (UUID itemId : orderedItemIds) {
            ReaderCollectionItem mapping = byItemId.get(itemId);
            if (mapping != null && applied.add(itemId)) {
                mapping.setSortOrder(order++);
            }
        }
        for (ReaderCollectionItem mapping : existing) {
            if (!applied.contains(mapping.getReaderItemId())) {
                mapping.setSortOrder(order++);
            }
        }
        collectionItemRepository.saveAll(existing);
        recordCollectionSync(ownerUserId, collectionId, SyncAction.UPDATED);
    }

    /**
     * 校验书单归属当前用户。
     */
    @Transactional(readOnly = true)
    public ReaderCollection requireOwnedCollection(UUID ownerUserId, UUID collectionId) {
        return collectionRepository.findByIdAndOwnerUserId(collectionId, ownerUserId)
                .orElseThrow(() -> new BusinessException(ErrorCode.NOT_FOUND, "书单不存在或无权访问"));
    }

    private void recordCollectionSync(UUID ownerUserId, UUID collectionId, SyncAction action) {
        syncEventService.record(
                ownerUserId,
                SyncScope.READER,
                "READER_COLLECTION",
                collectionId.toString(),
                action,
                null,
                Map.of()
        );
        syncEventService.invalidate(ownerUserId, SyncScope.READER, "READER_LIBRARY", Map.of());
    }

    private ReaderCollectionDto toDto(ReaderCollection collection, long itemCount, List<String> previewCoverUrls) {
        return new ReaderCollectionDto(
                collection.getId(),
                collection.getName(),
                collection.getDescription(),
                collection.getIcon(),
                collection.getAccentColor(),
                collection.getSortOrder(),
                collection.isPinned(),
                itemCount,
                previewCoverUrls,
                collection.getCreatedAt(),
                collection.getUpdatedAt()
        );
    }

    private String trimToNull(String value) {
        if (value == null) {
            return null;
        }
        String trimmed = value.trim();
        return trimmed.isEmpty() ? null : trimmed;
    }
}
