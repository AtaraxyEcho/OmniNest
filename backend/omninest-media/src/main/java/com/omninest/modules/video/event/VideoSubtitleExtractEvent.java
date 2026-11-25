package com.omninest.modules.video.event;

import java.util.UUID;

/**
 * 内嵌字幕异步提取请求，由探测入口在请求线程外按 ID 触发提取。
 */
public record VideoSubtitleExtractEvent(UUID videoItemId) {
}
