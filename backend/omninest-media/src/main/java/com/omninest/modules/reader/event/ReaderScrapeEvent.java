package com.omninest.modules.reader.event;

import java.util.UUID;

/**
 * 阅读元数据本地回填与在线刮削异步任务事件。
 *
 * @param taskId 任务中心任务 ID
 * @param ownerUserId 发起用户 ID
 * @param itemId 可选单条目 ID（为 null 表示整库批量）
 * @param mode 执行模式：LOCAL_ONLY / ONLINE_FILL_MISSING / ONLINE_FORCE
 * @param includeShared 管理员批量执行时是否包含共享空间条目
 */
public record ReaderScrapeEvent(
        UUID taskId,
        UUID ownerUserId,
        UUID itemId,
        String mode,
        boolean includeShared
) {
    public static final String MODE_LOCAL_ONLY = "LOCAL_ONLY";
    public static final String MODE_ONLINE_FILL_MISSING = "ONLINE_FILL_MISSING";
    public static final String MODE_ONLINE_FORCE = "ONLINE_FORCE";
}
