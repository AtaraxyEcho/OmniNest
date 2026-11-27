package com.omninest.modules.file.repository;

import com.omninest.modules.file.domain.SpaceType;
import java.util.UUID;

/**
 * 目录树事务级咨询锁仓储片段。
 *
 * <p>在同空间并发移动或重命名目录时串行化目录树结构变更，
 * 防止 READ COMMITTED 隔离级别下并发 {@code move(A->B)} 与 {@code move(B->A)} 形成永久目录环。</p>
 *
 * @author OmniNest
 */
public interface FileNodeTreeLockQuery {

    /**
     * 在当前数据库事务内获取指定空间的目录树咨询锁（事务提交/回滚时自动释放）。
     *
     * @param ownerUserId 个人空间所有者 ID；共享空间可为 {@code null}
     * @param spaceType 目标空间类型
     */
    void lockDirectoryTree(UUID ownerUserId, SpaceType spaceType);
}
