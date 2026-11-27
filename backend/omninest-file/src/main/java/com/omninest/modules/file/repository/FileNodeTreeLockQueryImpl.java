package com.omninest.modules.file.repository;

import com.omninest.modules.file.domain.SpaceType;
import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import java.util.UUID;

/**
 * 基于 PostgreSQL {@code pg_advisory_xact_lock} 的目录树事务锁实现。
 *
 * @author OmniNest
 */
public class FileNodeTreeLockQueryImpl implements FileNodeTreeLockQuery {

    private static final int NAMESPACE_TREE_LOCK = 0x4F4E544C;
    private static final int SHARED_SPACE_LOCK_ID = 0x53484152;

    @PersistenceContext
    private EntityManager entityManager;

    @Override
    public void lockDirectoryTree(UUID ownerUserId, SpaceType spaceType) {
        int key2 = spaceType == SpaceType.SHARED || ownerUserId == null
                ? SHARED_SPACE_LOCK_ID
                : Long.hashCode(ownerUserId.getMostSignificantBits() ^ ownerUserId.getLeastSignificantBits());
        entityManager.createNativeQuery("SELECT pg_advisory_xact_lock(:key1, :key2)")
                .setParameter("key1", NAMESPACE_TREE_LOCK)
                .setParameter("key2", key2)
                .getSingleResult();
    }
}
