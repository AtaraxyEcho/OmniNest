package com.omninest.common.playback;

import java.time.Instant;
import java.util.UUID;

/**
 * 跨模块通用的媒体播放与外部文件直览滑动会话记录。
 *
 * <p>{@code authSessionId}（登录态 JWT {@code sid}）仅保存在服务端缓存中用于
 * 单设备登出即时撤销，严禁拼入公开 URL、响应 DTO 或日志。</p>
 *
 * @param sessionId 播放会话标识
 * @param userId 请求者用户标识
 * @param authSessionId 登录态会话标识（可为空）
 * @param issuedAt 签发时间
 * @param resourceType 资源类型（VIDEO_ITEM / EXTERNAL_CONTENT / MUSIC_TRACK）
 * @param resourceId 资源主键或外部账户 ID
 * @param resourcePath 外部资源相对路径（可选）
 * @param forceAttachment 是否强制按附件下载
 * @param expiresAt 当前滑动过期时间
 * @param maxExpiresAt 会话最长硬顶时间
 * @author OmniNest
 */
public record PlaybackSessionRecord(
        String sessionId,
        UUID userId,
        UUID authSessionId,
        Instant issuedAt,
        String resourceType,
        UUID resourceId,
        String resourcePath,
        boolean forceAttachment,
        Instant expiresAt,
        Instant maxExpiresAt
) {
    /**
     * 返回续期后的新会话快照。
     *
     * @param nextExpiresAt 新过期时间
     * @return 更新后的会话记录
     */
    public PlaybackSessionRecord withExpiresAt(Instant nextExpiresAt) {
        return new PlaybackSessionRecord(
                sessionId,
                userId,
                authSessionId,
                issuedAt,
                resourceType,
                resourceId,
                resourcePath,
                forceAttachment,
                nextExpiresAt,
                maxExpiresAt
        );
    }
}
