package com.omninest.common.security;

import java.time.Duration;
import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Objects;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.TimeUnit;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.redis.core.RedisOperations;
import org.springframework.data.redis.core.SessionCallback;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.stereotype.Component;

/**
 * 使用 Redis 保存会话撤销黑名单与短期「经数据库确认未撤销」判定。
 *
 * @author OmniNest
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class RedisSessionRevocationCache implements SessionRevocationCache {

    private static final String BLACKLIST_PREFIX = "session:blacklist:";
    private static final String NOT_REVOKED_PREFIX = "session:blacklist-ok:";
    private static final String ACCESS_TOKEN_CUTOFF_PREFIX = "session:access-cutoff:";
    private static final String NO_CUTOFF_SENTINEL = "NONE";
    /** 旧版按用户存的 Set 无 TTL 时，迁移出的单会话键保留期。 */
    private static final Duration LEGACY_MIGRATION_TTL = Duration.ofDays(30);

    private final StringRedisTemplate redis;

    /**
     * {@inheritDoc}
     */
    @Override
    public void markRevoked(UUID userId, Collection<UUID> sessionIds, Duration ttl) {
        if (sessionIds == null || sessionIds.isEmpty()) {
            return;
        }
        List<UUID> validSessionIds = sessionIds.stream().filter(Objects::nonNull).toList();
        if (validSessionIds.isEmpty()) {
            return;
        }
        try {
            // 每个 sessionId 独立键：不同吊销来源的 TTL 互不覆盖，历史 sid 也能逐个过期。
            // 退出全部设备或管理员禁用用户时可能一次吊销数十个会话，逐条串行会产生
            // 2N 次网络往返；管道化后整批只等一次 RTT。
            redis.executePipelined(new SessionCallback<>() {
                @Override
                @SuppressWarnings("unchecked")
                public <K, V> Object execute(RedisOperations<K, V> operations) {
                    RedisOperations<String, String> stringOperations = (RedisOperations<String, String>) operations;
                    for (UUID sessionId : validSessionIds) {
                        stringOperations.opsForValue().set(revokedKey(userId, sessionId), "1", ttl);
                    }
                    // 未撤销判定必须同时作废，否则旧的 ok 标记会在自身 TTL 内压住这次撤销
                    stringOperations.delete(validSessionIds.stream()
                            .map(sessionId -> notRevokedKey(userId, sessionId))
                            .toList());
                    return null;
                }
            });
        } catch (RuntimeException exception) {
            log.warn("Redis 会话撤销缓存写入失败: userId={}, count={}", userId, validSessionIds.size(), exception);
        }
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public boolean contains(UUID userId, UUID sessionId) {
        return checkRevoked(userId, sessionId).orElse(false);
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public Optional<Boolean> checkRevoked(UUID userId, UUID sessionId) {
        try {
            // 将单会话黑名单、旧版 Set 兼容项与未撤销短期标记合并为单次管道 RTT，
            // 避免正常认证流量每次多耗 3 次串行 Redis 往返。
            List<Object> results = redis.executePipelined(new SessionCallback<>() {
                @Override
                @SuppressWarnings("unchecked")
                public <K, V> Object execute(RedisOperations<K, V> operations) {
                    RedisOperations<String, String> stringOperations = (RedisOperations<String, String>) operations;
                    stringOperations.hasKey(revokedKey(userId, sessionId));
                    stringOperations.opsForSet().isMember(legacySetKey(userId), sessionId.toString());
                    stringOperations.hasKey(notRevokedKey(userId, sessionId));
                    return null;
                }
            });
            if (results == null || results.size() < 3) {
                return Optional.empty();
            }
            if (Boolean.TRUE.equals(results.get(0))) {
                return Optional.of(true);
            }
            if (Boolean.TRUE.equals(results.get(1))) {
                migrateLegacyRevocation(userId, sessionId);
                return Optional.of(true);
            }
            if (Boolean.TRUE.equals(results.get(2))) {
                return Optional.of(false);
            }
            return Optional.empty();
        } catch (RuntimeException exception) {
            log.warn("Redis 会话撤销缓存查询失败: userId={}", userId, exception);
            return Optional.empty();
        }
    }

    private void migrateLegacyRevocation(UUID userId, UUID sessionId) {
        try {
            Long remainingMillis = redis.getExpire(legacySetKey(userId), TimeUnit.MILLISECONDS);
            Duration ttl = remainingMillis != null && remainingMillis > 0
                    ? Duration.ofMillis(remainingMillis)
                    : LEGACY_MIGRATION_TTL;
            redis.opsForValue().set(revokedKey(userId, sessionId), "1", ttl);
        } catch (RuntimeException exception) {
            // 迁移只是优化；失败时仍按旧 Set 命中处理，撤销判定不受影响。
            log.debug("旧版会话撤销标记迁移失败: userId={}, errorType={}",
                    userId, exception.getClass().getSimpleName());
        }
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public void markNotRevoked(UUID userId, UUID sessionId, Duration ttl) {
        try {
            redis.opsForValue().set(notRevokedKey(userId, sessionId), "1", ttl);
        } catch (RuntimeException exception) {
            log.warn("Redis 会话未撤销标记写入失败: userId={}, sessionId={}", userId, sessionId, exception);
        }
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public void markAccessTokenCutoff(UUID userId, Instant cutoff, Duration ttl) {
        if (userId == null || cutoff == null || ttl == null || ttl.isZero() || ttl.isNegative()) {
            return;
        }
        // 存秒级 epoch：JWT 的 iat 同样是秒级，比较时不会因毫秒截断把刷新后的
        // 同秒新令牌误判为陈旧，导致前端 401 刷新死循环。
        try {
            redis.opsForValue().set(accessTokenCutoffKey(userId), Long.toString(cutoff.getEpochSecond()), ttl);
        } catch (RuntimeException exception) {
            log.warn("Redis 访问令牌截止时间写入失败: userId={}", userId, exception);
        }
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public Optional<Instant> accessTokenCutoff(UUID userId) {
        return lookupAccessTokenCutoff(userId).cutoffOptional();
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public CutoffLookup lookupAccessTokenCutoff(UUID userId) {
        if (userId == null) {
            return CutoffLookup.miss();
        }
        try {
            String value = redis.opsForValue().get(accessTokenCutoffKey(userId));
            if (value == null || value.isBlank()) {
                return CutoffLookup.miss();
            }
            if (NO_CUTOFF_SENTINEL.equals(value)) {
                return CutoffLookup.none();
            }
            return CutoffLookup.of(Instant.ofEpochSecond(Long.parseLong(value)));
        } catch (RuntimeException exception) {
            log.warn("Redis 访问令牌截止时间读取失败: userId={}", userId, exception);
            return CutoffLookup.miss();
        }
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public void markNoAccessTokenCutoff(UUID userId, Duration ttl) {
        if (userId == null || ttl == null || ttl.isZero() || ttl.isNegative()) {
            return;
        }
        try {
            // 仅在键不存在时写入空截止哨兵（SET NX EX），防止并发读库旧快照覆写刚提交的真实 access_cutoff_at。
            redis.opsForValue().setIfAbsent(accessTokenCutoffKey(userId), NO_CUTOFF_SENTINEL, ttl);
        } catch (RuntimeException exception) {
            log.warn("Redis 访问令牌空截止哨兵写入失败: userId={}", userId, exception);
        }
    }

    private String accessTokenCutoffKey(UUID userId) {
        return ACCESS_TOKEN_CUTOFF_PREFIX + userId;
    }

    private String revokedKey(UUID userId, UUID sessionId) {
        return BLACKLIST_PREFIX + userId + ":" + sessionId;
    }

    private String legacySetKey(UUID userId) {
        return BLACKLIST_PREFIX + userId;
    }

    private String notRevokedKey(UUID userId, UUID sessionId) {
        return NOT_REVOKED_PREFIX + userId + ":" + sessionId;
    }
}
