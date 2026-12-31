package com.omninest.modules.reader.repository;

import com.omninest.modules.reader.domain.ReaderBookshelf;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/**
 * 阅读书架仓储。
 */
public interface ReaderBookshelfRepository extends JpaRepository<ReaderBookshelf, UUID> {

    Optional<ReaderBookshelf> findByOwnerUserIdAndReaderItemId(UUID ownerUserId, UUID readerItemId);

    /**
     * 批量查询用户在指定条目上的书架记录。
     */
    List<ReaderBookshelf> findByOwnerUserIdAndReaderItemIdIn(UUID ownerUserId, Collection<UUID> readerItemIds);

    boolean existsByOwnerUserIdAndReaderItemId(UUID ownerUserId, UUID readerItemId);

    void deleteByOwnerUserIdAndReaderItemId(UUID ownerUserId, UUID readerItemId);

    void deleteByOwnerUserIdAndReaderItemIdIn(UUID ownerUserId, Collection<UUID> readerItemIds);

    void deleteByReaderItemIdIn(Collection<UUID> readerItemIds);

    /**
     * 对单用户单条目的书架写入加事务级咨询锁，避免并发导入与手动加书架命中唯一约束污染外层事务。
     */
    @Query(value = """
            SELECT pg_advisory_xact_lock(
                hashtextextended('bookshelf:' || CAST(:ownerUserId AS text) || ':' || CAST(:readerItemId AS text), 0)
            )
            """, nativeQuery = true)
    void lockBookshelfEntry(@Param("ownerUserId") UUID ownerUserId, @Param("readerItemId") UUID readerItemId);
}
