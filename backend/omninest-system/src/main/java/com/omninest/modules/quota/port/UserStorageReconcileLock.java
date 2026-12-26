package com.omninest.modules.quota.port;

import java.util.UUID;

/**
 * 用户存储用量校准行锁端口：在每用户短事务内加排他行锁，防止读算写回覆盖并发配额变更。
 *
 * @author OmniNest
 */
public interface UserStorageReconcileLock {

    /**
     * 在当前事务内以 {@code FOR UPDATE} 锁定目标用户行，等待在途配额写入提交。
     *
     * @param userId 目标用户标识
     * @return 用户行存在并成功加锁时返回 true
     */
    boolean lockForReconcile(UUID userId);
}
