package com.omninest.modules.reader.repository;

import com.omninest.modules.reader.domain.ReaderBookmark;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/**
 * 阅读书签仓储。
 */
public interface ReaderBookmarkRepository extends JpaRepository<ReaderBookmark, UUID> {

    interface ItemCountProjection {
        UUID getItemId();

        long getTotal();
    }

    List<ReaderBookmark> findByOwnerUserIdAndReaderItemIdOrderByCreatedAtDesc(UUID ownerUserId, UUID readerItemId);

    List<ReaderBookmark> findByOwnerUserIdOrderByCreatedAtDesc(UUID ownerUserId);

    Optional<ReaderBookmark> findByOwnerUserIdAndReaderItemIdAndClientOperationId(
            UUID ownerUserId,
            UUID readerItemId,
            String clientOperationId
    );

    @Query("""
            SELECT b.readerItemId AS itemId, COUNT(b) AS total
            FROM ReaderBookmark b
            WHERE b.ownerUserId = :ownerUserId
              AND b.readerItemId IN :itemIds
            GROUP BY b.readerItemId
            """)
    List<ItemCountProjection> countByOwnerAndItemIds(
            @Param("ownerUserId") UUID ownerUserId,
            @Param("itemIds") Collection<UUID> itemIds
    );

    @Modifying
    @Query("""
            UPDATE ReaderBookmark b
            SET b.readerItemId = :keepItemId,
                b.clientOperationId = null
            WHERE b.ownerUserId = :ownerUserId
              AND b.readerItemId IN :removeItemIds
            """)
    int reassignItemForOwner(
            @Param("ownerUserId") UUID ownerUserId,
            @Param("keepItemId") UUID keepItemId,
            @Param("removeItemIds") Collection<UUID> removeItemIds
    );

    long countByReaderItemIdInAndOwnerUserIdNot(Collection<UUID> readerItemIds, UUID ownerUserId);

    void deleteByOwnerUserIdAndId(UUID ownerUserId, UUID id);

    void deleteByOwnerUserIdAndReaderItemIdIn(UUID ownerUserId, Collection<UUID> readerItemIds);

    void deleteByReaderItemIdIn(Collection<UUID> readerItemIds);
}
