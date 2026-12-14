package com.omninest.modules.video.event;

import java.util.UUID;

/**
 * 外部引用视频复制到 OmniNest 受管存储的异步任务事件。
 *
 * @param taskId 系统任务 ID
 * @param videoItemId 视频条目 ID
 * @param requesterUserId 发起操作的用户 ID
 * @param mode 执行模式（{@code IN_PLACE} 管理员原地晋升 / {@code PERSONAL_COPY} 成员另存到个人网盘）
 * @author OmniNest
 */
public record ExternalMediaPromotionRequestedEvent(
        UUID taskId,
        UUID videoItemId,
        UUID requesterUserId,
        String mode
) {
}
