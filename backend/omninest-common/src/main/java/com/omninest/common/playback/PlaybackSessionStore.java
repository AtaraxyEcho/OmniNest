package com.omninest.common.playback;

import java.util.Optional;

/**
 * 统一播放与外部直览会话存储端口（由基础设施层提供 Redis 实现）。
 *
 * @author OmniNest
 */
public interface PlaybackSessionStore {

    /**
     * 写入或刷新播放会话。
     *
     * @param session 播放会话记录
     */
    void save(PlaybackSessionRecord session);

    /**
     * 按会话标识读取播放会话。
     *
     * @param sessionId 播放会话标识
     * @return 命中的会话记录
     */
    Optional<PlaybackSessionRecord> find(String sessionId);

    /**
     * 删除播放会话。
     *
     * @param sessionId 播放会话标识
     */
    void delete(String sessionId);
}
