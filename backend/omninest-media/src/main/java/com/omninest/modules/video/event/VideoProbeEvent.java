package com.omninest.modules.video.event;

import java.util.UUID;

/**
 * 视频探测事件：仅携带条目 ID，避免跨事务与异步线程传递脱管 JPA 实体引发乐观锁冲突。
 */
public record VideoProbeEvent(UUID videoItemId) {
}
