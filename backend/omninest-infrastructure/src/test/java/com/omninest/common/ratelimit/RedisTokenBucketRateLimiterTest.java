package com.omninest.common.ratelimit;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.mock;

import java.time.Duration;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.data.redis.core.StringRedisTemplate;

/**
 * RedisTokenBucketRateLimiter 单元测试。
 * <p>
 * 由于 StringRedisTemplate.execute() 重载方法过多导致 Mockito stubbing 歧义，
 * Redis 交互部分通过集成测试覆盖，此处仅测试参数校验和脚本结构。
 *
 * @author OmniNest
 */
class RedisTokenBucketRateLimiterTest {

    private RateLimitProperties properties;
    private RedisTokenBucketRateLimiter limiter;

    @BeforeEach
    void setUp() {
        StringRedisTemplate redisTemplate = mock(StringRedisTemplate.class);
        properties = new RateLimitProperties(true, 120, null, "omninest:rate-limit");
        limiter = new RedisTokenBucketRateLimiter(redisTemplate, properties);
    }

    @Test
    @DisplayName("Lua 脚本包含令牌桶核心操作")
    void scriptContainsTokenBucketOperations() {
        assertThat(RedisTokenBucketRateLimiter.TOKEN_BUCKET_SCRIPT)
                .contains("HGET")
                .contains("HSET")
                .contains("PEXPIRE")
                .contains("math.min")
                .contains("math.ceil");
    }

    @Test
    @DisplayName("Lua 脚本处理 refill_rate 为零的除零保护并按动态 TTL 续期")
    void scriptGuardsAgainstDivisionByZero() {
        assertThat(RedisTokenBucketRateLimiter.TOKEN_BUCKET_SCRIPT)
                .contains("refill_rate_per_sec > 0")
                .contains("tonumber(ARGV[3])")
                .contains("redis.call('PEXPIRE', key, ttl_ms)");
    }

    @Test
    @DisplayName("放行返回 0，拒绝返回的等待毫秒数下限钳到 1")
    void scriptKeepsAllowedAndRejectedReturnValueRangesDisjoint() {
        assertThat(RedisTokenBucketRateLimiter.TOKEN_BUCKET_SCRIPT)
                .contains("return 0")
                .contains("if wait_ms < 1 then");
    }

    @Test
    @DisplayName("脚本返回 1 是等待 1ms 的拒绝，不得读成放行")
    void classifiesOneMillisecondWaitAsRejection() {
        TokenBucketRateLimiter.TokenBucketResult rejected =
                RedisTokenBucketRateLimiter.toTokenBucketResult(1L);

        assertThat(rejected.allowed()).isFalse();
        assertThat(rejected.retryAfterMs()).isEqualTo(1);
        assertThat(RedisTokenBucketRateLimiter.toTokenBucketResult(0L).allowed()).isTrue();
    }

    @Test
    @DisplayName("禁用限速时始终允许")
    void allowsWhenDisabled() {
        RateLimitProperties disabled = new RateLimitProperties(false, 120, null, "omninest:rate-limit");
        StringRedisTemplate redisTemplate = mock(StringRedisTemplate.class);
        RedisTokenBucketRateLimiter disabledLimiter = new RedisTokenBucketRateLimiter(redisTemplate, disabled);

        TokenBucketRateLimiter.TokenBucketResult result = disabledLimiter.tryConsumeToken("test", 10, 5.0);

        assertThat(result.allowed()).isTrue();
        assertThat(result.retryAfterMs()).isEqualTo(0);
    }

    @Test
    @DisplayName("bucketCapacity <= 0 时拒绝")
    void rejectsWhenBucketCapacityIsZero() {
        TokenBucketRateLimiter.TokenBucketResult result = limiter.tryConsumeToken("test", 0, 5.0);

        assertThat(result.allowed()).isFalse();
        assertThat(result.retryAfterMs()).isEqualTo(1000);
    }

    @Test
    @DisplayName("bucketCapacity 为负数时拒绝")
    void rejectsWhenBucketCapacityIsNegative() {
        TokenBucketRateLimiter.TokenBucketResult result = limiter.tryConsumeToken("test", -1, 5.0);

        assertThat(result.allowed()).isFalse();
        assertThat(result.retryAfterMs()).isEqualTo(1000);
    }

    @Test
    @DisplayName("refillRatePerSecond 为零时拒绝")
    void rejectsWhenRefillRateIsZero() {
        TokenBucketRateLimiter.TokenBucketResult result = limiter.tryConsumeToken("test", 10, 0);

        assertThat(result.allowed()).isFalse();
        assertThat(result.retryAfterMs()).isEqualTo(1000);
    }

    @Test
    @DisplayName("refillRatePerSecond 为负数时拒绝")
    void rejectsWhenRefillRateIsNegative() {
        TokenBucketRateLimiter.TokenBucketResult result = limiter.tryConsumeToken("test", 10, -1.0);

        assertThat(result.allowed()).isFalse();
        assertThat(result.retryAfterMs()).isEqualTo(1000);
    }

    @Test
    @DisplayName("TokenBucketResult record 正确存储字段")
    void tokenBucketResultFields() {
        TokenBucketRateLimiter.TokenBucketResult allowed = new TokenBucketRateLimiter.TokenBucketResult(true, 0);
        assertThat(allowed.allowed()).isTrue();
        assertThat(allowed.retryAfterMs()).isEqualTo(0);

        TokenBucketRateLimiter.TokenBucketResult denied = new TokenBucketRateLimiter.TokenBucketResult(false, 500);
        assertThat(denied.allowed()).isFalse();
        assertThat(denied.retryAfterMs()).isEqualTo(500);
    }

    @Test
    @DisplayName("Redis 实现遵循令牌桶限流契约")
    void implementsTokenBucketContract() {
        assertThat(limiter).isInstanceOf(TokenBucketRateLimiter.class);
    }

    @Test
    @DisplayName("Redis 脚本返回空结果时退化为极小本地限额")
    void fallsBackToLocalLimitWhenScriptResultIsNull() {
        String key = "fallback-" + UUID.randomUUID();

        assertThat(limiter.tryConsumeToken(key, 10, 5.0).allowed()).isTrue();
        assertThat(limiter.tryConsumeToken(key, 10, 5.0).allowed()).isTrue();
        assertThat(limiter.tryConsumeToken(key, 10, 5.0).allowed()).isTrue();
        TokenBucketRateLimiter.TokenBucketResult rejected = limiter.tryConsumeToken(key, 10, 5.0);
        assertThat(rejected.allowed()).isFalse();
        assertThat(rejected.retryAfterMs()).isPositive();
    }

    @Test
    @DisplayName("低速率令牌桶动态计算 PEXPIRE，且保留小于 0.001/s 的补桶速率")
    void computesDynamicTtlForSlowRefillBuckets() {
        assertThat(RedisTokenBucketRateLimiter.computeTtlMs(10, 5.0))
                .isEqualTo(RedisTokenBucketRateLimiter.MIN_TTL_MS);
        assertThat(RedisTokenBucketRateLimiter.computeTtlMs(10, 0.01))
                .isEqualTo(2_000_000L);
        assertThat(RedisTokenBucketRateLimiter.computeTtlMs(1, 0.0005))
                .isEqualTo(4_000_000L);
        assertThat(RedisTokenBucketRateLimiter.computeTtlMs(100, 1e-9))
                .isEqualTo(RedisTokenBucketRateLimiter.MAX_TTL_MS);
    }

    @Test
    @DisplayName("非有限 refillRatePerSecond（NaN / Infinity）被拒绝")
    void rejectsNonFiniteRefillRate() {
        assertThat(limiter.tryConsumeToken("nan-key", 10, Double.NaN).allowed()).isFalse();
        assertThat(limiter.tryConsumeToken("inf-key", 10, Double.POSITIVE_INFINITY).allowed()).isFalse();
    }

    @Test
    @DisplayName("本地降级使用独立键前缀，不与固定窗口限流器键空间碰撞")
    void localFallbackUsesDistinctKeyNamespaceFromFixedWindowLimiter() {
        String sharedKey = "collision-" + UUID.randomUUID();
        // 先把固定窗口同名的本地限额耗尽（3 次）
        assertThat(LocalFallbackRateLimiter.tryAcquire(sharedKey, 3, Duration.ofSeconds(1))).isTrue();
        assertThat(LocalFallbackRateLimiter.tryAcquire(sharedKey, 3, Duration.ofSeconds(1))).isTrue();
        assertThat(LocalFallbackRateLimiter.tryAcquire(sharedKey, 3, Duration.ofSeconds(1))).isTrue();
        assertThat(LocalFallbackRateLimiter.tryAcquire(sharedKey, 3, Duration.ofSeconds(1))).isFalse();

        // 令牌桶本地降级使用 token-bucket: 前缀，不受固定窗口键耗尽影响
        assertThat(limiter.tryConsumeToken(sharedKey, 10, 0.0005).allowed()).isTrue();
    }
}
