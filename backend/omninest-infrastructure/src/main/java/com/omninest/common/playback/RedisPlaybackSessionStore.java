package com.omninest.common.playback;

import com.github.benmanes.caffeine.cache.Cache;
import com.github.benmanes.caffeine.cache.Caffeine;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.json.JsonSupport;
import com.omninest.common.util.RedisUtil;
import java.time.Duration;
import java.time.Instant;
import java.util.Optional;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.core.env.Environment;
import org.springframework.core.env.Profiles;
import org.springframework.stereotype.Component;

/**
 * 基于 Redis 的统一播放与外部直览滑动会话存储；非生产环境 Redis 不可用时降级为进程内缓存。
 *
 * @author OmniNest
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class RedisPlaybackSessionStore implements PlaybackSessionStore {

    private static final String KEY_PREFIX = "omninest:playback:session:";
    private static final Duration FALLBACK_TTL = Duration.ofHours(2);
    private static final long MAX_FALLBACK_SESSIONS = 20_000L;

    private final RedisUtil redisUtil;
    private final Environment environment;
    private final Cache<String, PlaybackSessionRecord> fallback = Caffeine.newBuilder()
            .expireAfterWrite(FALLBACK_TTL)
            .maximumSize(MAX_FALLBACK_SESSIONS)
            .build();

    @Override
    public void save(PlaybackSessionRecord session) {
        Duration ttl = Duration.between(Instant.now(), session.expiresAt());
        if (ttl.isZero() || ttl.isNegative()) {
            return;
        }
        try {
            redisUtil.set(key(session.sessionId()), JsonSupport.toJson(session), ttl);
        } catch (RuntimeException exception) {
            if (isProduction()) {
                throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "播放会话存储不可用");
            }
            log.warn("写入播放会话 Redis 失败，非生产环境降级进程内缓存: sessionId={}", session.sessionId());
        }
        if (!isProduction()) {
            fallback.put(session.sessionId(), session);
        }
    }

    @Override
    public Optional<PlaybackSessionRecord> find(String sessionId) {
        if (sessionId == null || sessionId.isBlank()) {
            return Optional.empty();
        }
        try {
            String payload = redisUtil.get(key(sessionId));
            if (payload == null || payload.isBlank()) {
                if (!isProduction()) {
                    fallback.invalidate(sessionId);
                }
                return Optional.empty();
            }
            PlaybackSessionRecord session = JsonSupport.fromJson(payload, PlaybackSessionRecord.class);
            if (!isProduction()) {
                fallback.put(sessionId, session);
            }
            return Optional.of(session);
        } catch (RuntimeException exception) {
            if (isProduction()) {
                throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "播放会话存储不可用");
            }
            log.warn("读取播放会话 Redis 失败，尝试进程内缓存: sessionId={}", sessionId);
            PlaybackSessionRecord cached = fallback.getIfPresent(sessionId);
            if (cached == null || !cached.expiresAt().isAfter(Instant.now())) {
                fallback.invalidate(sessionId);
                return Optional.empty();
            }
            return Optional.of(cached);
        }
    }

    @Override
    public void delete(String sessionId) {
        if (sessionId == null || sessionId.isBlank()) {
            return;
        }
        fallback.invalidate(sessionId);
        try {
            redisUtil.delete(key(sessionId));
        } catch (RuntimeException exception) {
            log.warn("删除播放会话 Redis 记录失败: sessionId={}", sessionId);
        }
    }

    private String key(String sessionId) {
        return KEY_PREFIX + sessionId;
    }

    private boolean isProduction() {
        return environment != null && environment.acceptsProfiles(Profiles.of("prod"));
    }
}
