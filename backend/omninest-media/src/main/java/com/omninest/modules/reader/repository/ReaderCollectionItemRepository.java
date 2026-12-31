package com.omninest.modules.reader.repository;

import com.omninest.modules.reader.domain.ReaderCollectionItem;
import java.util.Collection;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/**
 * 书单条目关联仓储。
 */
public interface ReaderCollectionItemRepository extends JpaRepository<ReaderCollectionItem, UUID> {

    List<ReaderCollectionItem> findByCollectionIdOrderBySortOrderAscAddedAtDesc(UUID collectionId);

    List<ReaderCollectionItem> findByOwnerUserIdAndReaderItemIdIn(UUID ownerUserId, Collection<UUID> readerItemIds);

    List<ReaderCollectionItem> findByCollectionIdInOrderBySortOrderAscAddedAtDesc(Collection<UUID> collectionIds);

    /**
     * 仅返回关联文件未软删且对当前用户空间可见的书单条目映射，避免回收站或撤权共享书泄露计数与封面。
     */
    @Query(value = """
            SELECT rci.*
            FROM omni.reader_collection_items rci
            JOIN omni.reader_items ri ON rci.reader_item_id = ri.id
            JOIN omni.file_nodes f ON ri.file_node_id = f.id
            WHERE rci.collection_id IN :collectionIds
              AND f.is_deleted = false
              AND (ri.owner_user_id = :ownerUserId
                   OR (:sharedVisible = true AND f.space_type = 'SHARED'))
            ORDER BY rci.sort_order ASC, rci.added_at DESC
            """, nativeQuery = true)
    List<ReaderCollectionItem> findVisibleActiveByCollectionIdIn(
            @Param("ownerUserId") UUID ownerUserId,
            @Param("sharedVisible") boolean sharedVisible,
            @Param("collectionIds") Collection<UUID> collectionIds);

    boolean existsByCollectionIdAndReaderItemId(UUID collectionId, UUID readerItemId);

    @Query("""
            SELECT COALESCE(MAX(rci.sortOrder), -1)
            FROM ReaderCollectionItem rci
            WHERE rci.collectionId = :collectionId
            """)
    int findMaxSortOrderByCollectionId(@Param("collectionId") UUID collectionId);

    @Modifying
    @Query("""
            DELETE FROM ReaderCollectionItem rci
            WHERE rci.collectionId = :collectionId
              AND rci.readerItemId IN :readerItemIds
            """)
    void deleteByCollectionIdAndReaderItemIdIn(
            @Param("collectionId") UUID collectionId,
            @Param("readerItemIds") Collection<UUID> readerItemIds);

    @Modifying
    @Query("""
            DELETE FROM ReaderCollectionItem rci
            WHERE rci.collectionId = :collectionId
            """)
    void deleteByCollectionId(@Param("collectionId") UUID collectionId);

    @Modifying
    @Query("""
            DELETE FROM ReaderCollectionItem rci
            WHERE rci.readerItemId IN :readerItemIds
            """)
    void deleteByReaderItemIdIn(@Param("readerItemIds") Collection<UUID> readerItemIds);
}
