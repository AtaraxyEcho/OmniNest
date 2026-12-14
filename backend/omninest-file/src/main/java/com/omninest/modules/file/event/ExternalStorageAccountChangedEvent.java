package com.omninest.modules.file.event;

import java.util.UUID;

/**
 * 外部存储账户发生凭据更新、停用或删除时发布的进程内事件。
 *
 * <p>用于驱逐 S3 客户端池、Rclone 就绪缓存，并通知影视库将关联远程来源标记为离线。</p>
 *
 * @param accountId 外部存储账户 ID
 * @param changeType 变更类型（UPDATED / DISABLED / DELETED）
 * @author OmniNest
 */
public record ExternalStorageAccountChangedEvent(UUID accountId, ChangeType changeType) {

    /** 外部账户变更类型。 */
    public enum ChangeType {
        UPDATED,
        DISABLED,
        DELETED
    }
}
