package com.omninest.modules.reader.repository;

import com.omninest.modules.reader.domain.ReaderAnnotation;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/**
 * 阅读批注仓储。
 */
public interface ReaderAnnotationRepository extends JpaRepository<ReaderAnnotation, UUID> {

    interface ItemCountProjection {
        UUID getItemId();

        long getTotal();
    }

    List<ReaderAnnotation> findByOwnerUserIdAndReaderItemIdOrderByCreatedAtDesc(UUID ownerUserId, UUID readerItemId);

    Optional<ReaderAnnotation> findByOwnerUserIdAndReaderItemIdAndClientOperationId(
            UUID ownerUserId,
            UUID readerItemId,
            String clientOperationId
    );

    @Query("""
            SELECT a.readerItemId AS itemId, COUNT(a) AS total
            FROM ReaderAnnotation a
            WHERE a.ownerUserId = :ownerUserId
              AND a.readerItemId IN :itemIds
            GROUP BY a.readerItemId
            """)
    List<ItemCountProjection> countByOwnerAndItemIds(
            @Param("ownerUserId") UUID ownerUserId,
            @Param("itemIds") Collection<UUID> itemIds
    );

    @Modifying
    @Query("""
            UPDATE ReaderAnnotation a
            SET a.readerItemId = :keepItemId,
                a.clientOperationId = null
            WHERE a.ownerUserId = :ownerUserId
              AND a.readerItemId IN :removeItemIds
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
