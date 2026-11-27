package com.omninest.common.security;

import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.TimeUnit;
import org.assertj.core.api.Assertions;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.data.redis.core.RedisOperations;
import org.springframework.data.redis.core.SessionCallback;
import org.springframework.data.redis.core.SetOperations;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.ValueOperations;

/**
 * Redis 会话撤销缓存适配器测试。
 *
 * @author OmniNest
 */
class RedisSessionRevocationCacheTest {

    private StringRedisTemplate redis;
    private ValueOperations<String, String> valueOperations;
    private RedisSessionRevocationCache cache;

    @SuppressWarnings("unchecked")
    @BeforeEach
    void setUp() {
        redis = Mockito.mock(StringRedisTemplate.class);
        valueOperations = Mockito.mock(ValueOperations.class);
        Mockito.lenient().when(redis.opsForValue()).thenReturn(valueOperations);
        cache = new RedisSessionRevocationCache(redis);
    }

    @Test
    @SuppressWarnings("unchecked")
    void markRevokedWritesIndependentKeyPerSessionThroughOnePipeline() {
        UUID userId = UUID.randomUUID();
        UUID firstSessionId = UUID.randomUUID();
        UUID secondSessionId = UUID.randomUUID();
        RedisOperations<String, String> pipelinedOperations = Mockito.mock(RedisOperations.class);
        ValueOperations<String, String> pipelinedValues = Mockito.mock(ValueOperations.class);
        Mockito.when(pipelinedOperations.opsForValue()).thenReturn(pipelinedValues);
        // 管道内的命令在回调中登记，整批只有一次网络往返。
        Mockito.when(redis.executePipelined(Mockito.any(SessionCallback.class)))
                .thenAnswer(invocation -> {
                    SessionCallback<?> callback = invocation.getArgument(0);
                    callback.execute(pipelinedOperations);
                    return List.of();
                });

        cache.markRevoked(
                userId,
                List.of(firstSessionId, secondSessionId),
                Duration.ofDays(30)
        );

        Mockito.verify(pipelinedValues).set(
                "session:blacklist:" + userId + ":" + firstSessionId,
                "1",
                Duration.ofDays(30)
        );
        Mockito.verify(pipelinedValues).set(
                "session:blacklist:" + userId + ":" + secondSessionId,
                "1",
                Duration.ofDays(30)
        );
        Mockito.verify(pipelinedOperations).delete(List.of(
                "session:blacklist-ok:" + userId + ":" + firstSessionId,
                "session:blacklist-ok:" + userId + ":" + secondSessionId
        ));
        // 逐条 set/delete 的旧路径不能再出现，否则批量吊销又退回 2N 次往返。
        Mockito.verify(redis, Mockito.never()).opsForValue();
        Mockito.verify(redis, Mockito.never()).delete(Mockito.anyString());
    }

    @Test
    @SuppressWarnings("unchecked")
    void containsReturnsCachedResult() {
        UUID userId = UUID.randomUUID();
        UUID sessionId = UUID.randomUUID();
        Mockito.when(redis.executePipelined(Mockito.any(SessionCallback.class)))
                .thenReturn(List.of(Boolean.TRUE, Boolean.FALSE, Boolean.FALSE));

        boolean result = cache.contains(userId, sessionId);

        Assertions.assertThat(result).isTrue();
    }

    @Test
    @SuppressWarnings("unchecked")
    void checkRevokedFallsBackToLegacySetAndMigrates() {
        UUID userId = UUID.randomUUID();
        UUID sessionId = UUID.randomUUID();
        RedisOperations<String, String> pipelinedOperations = Mockito.mock(RedisOperations.class);
        SetOperations<String, String> setOperations = Mockito.mock(SetOperations.class);
        Mockito.when(pipelinedOperations.opsForSet()).thenReturn(setOperations);
        Mockito.when(redis.executePipelined(Mockito.any(SessionCallback.class)))
                .thenAnswer(invocation -> {
                    SessionCallback<?> callback = invocation.getArgument(0);
                    callback.execute(pipelinedOperations);
                    return List.of(Boolean.FALSE, Boolean.TRUE, Boolean.FALSE);
                });
        Mockito.when(redis.getExpire("session:blacklist:" + userId, TimeUnit.MILLISECONDS))
                .thenReturn(60_000L);

        Assertions.assertThat(cache.checkRevoked(userId, sessionId)).contains(true);
        Mockito.verify(valueOperations).set(
                "session:blacklist:" + userId + ":" + sessionId,
                "1",
                Duration.ofMillis(60_000)
        );
    }

    @Test
    @SuppressWarnings("unchecked")
    void containsTreatsRedisFailureAsCacheMiss() {
        Mockito.when(redis.executePipelined(Mockito.any(SessionCallback.class)))
                .thenThrow(new IllegalStateException("Redis unavailable"));

        boolean result = cache.contains(UUID.randomUUID(), UUID.randomUUID());

        Assertions.assertThat(result).isFalse();
    }

    @Test
    void lookupAccessTokenCutoffDistinguishesMissNoneAndCutoff() {
        UUID userId = UUID.randomUUID();
        Mockito.when(valueOperations.get("session:access-cutoff:" + userId)).thenReturn(null);
        Assertions.assertThat(cache.lookupAccessTokenCutoff(userId).hit()).isFalse();

        Mockito.when(valueOperations.get("session:access-cutoff:" + userId)).thenReturn("NONE");
        SessionRevocationCache.CutoffLookup none = cache.lookupAccessTokenCutoff(userId);
        Assertions.assertThat(none.hit()).isTrue();
        Assertions.assertThat(none.cutoff()).isNull();

        Mockito.when(valueOperations.get("session:access-cutoff:" + userId)).thenReturn("1700000000");
        SessionRevocationCache.CutoffLookup present = cache.lookupAccessTokenCutoff(userId);
        Assertions.assertThat(present.hit()).isTrue();
        Assertions.assertThat(present.cutoff()).isEqualTo(Instant.ofEpochSecond(1700000000L));

        cache.markNoAccessTokenCutoff(userId, Duration.ofMinutes(1));
        Mockito.verify(valueOperations).setIfAbsent(
                "session:access-cutoff:" + userId, "NONE", Duration.ofMinutes(1));
    }
}
