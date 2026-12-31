package com.omninest.modules.reader.repository;

import com.omninest.modules.reader.domain.ReaderCollection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

/**
 * 用户自定义书单仓储。
 */
public interface ReaderCollectionRepository extends JpaRepository<ReaderCollection, UUID> {

    List<ReaderCollection> findByOwnerUserIdOrderByPinnedDescSortOrderAscUpdatedAtDesc(UUID ownerUserId);

    Optional<ReaderCollection> findByIdAndOwnerUserId(UUID id, UUID ownerUserId);

    long countByOwnerUserId(UUID ownerUserId);

    boolean existsByOwnerUserIdAndNameIgnoreCase(UUID ownerUserId, String name);

    boolean existsByOwnerUserIdAndNameIgnoreCaseAndIdNot(UUID ownerUserId, String name, UUID excludeId);
}
