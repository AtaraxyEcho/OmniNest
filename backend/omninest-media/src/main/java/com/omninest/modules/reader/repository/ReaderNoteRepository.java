package com.omninest.modules.reader.repository;

import com.omninest.modules.reader.domain.ReaderNote;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/**
 * 阅读笔记仓储。
 */
public interface ReaderNoteRepository extends JpaRepository<ReaderNote, UUID> {

    List<ReaderNote> findByOwnerUserIdAndReaderItemIdOrderByCreatedAtDesc(UUID ownerUserId, UUID readerItemId);

    Optional<ReaderNote> findByOwnerUserIdAndReaderItemIdAndClientOperationId(
            UUID ownerUserId,
            UUID readerItemId,
            String clientOperationId
    );

    @Modifying
    @Query("""
            UPDATE ReaderNote n
            SET n.readerItemId = :keepItemId,
                n.clientOperationId = null
            WHERE n.ownerUserId = :ownerUserId
              AND n.readerItemId IN :removeItemIds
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
