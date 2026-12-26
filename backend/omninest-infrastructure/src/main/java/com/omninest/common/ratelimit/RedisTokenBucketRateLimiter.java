package com.omninest.common.ratelimit;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import java.time.Duration;
import java.util.List;
import lombok.RequiredArgsConstructor;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.script.DefaultRedisScript;
import org.springframework.stereotype.Service;

/**
 * 基于 Redis Lua 脚本的令牌桶限速器。
 * <p>
 * 令牌桶以 HASH 存储：key=omninest:token-bucket:{key}, field=tokens, field=last_refill。
 * 每次请求消耗 1 个令牌，按 refillRatePerSecond 持续补充，不超过 bucketCapacity。
 *
 * @author OmniNest
 */
@Service
@RequiredArgsConstructor
public class RedisTokenBucketRateLimiter implements TokenBucketRateLimiter {

    static final long MIN_TTL_MS = 60_000L;
    static final long MAX_TTL_MS = 86_400_000L;
    /** 独立本地降级键前缀，防止与 RedisLuaRateLimiter 共享 LocalFallbackRateLimiter 键空间产生碰撞。 */
    static final String LOCAL_FALLBACK_KEY_PREFIX = "token-bucket:";

    /**
     * Lua 脚本：原子令牌桶操作。
     * <p>
     * KEYS[1] = 令牌桶 key
     * ARGV[1] = 桶容量
     * ARGV[2] = 每秒补充速率（浮点文本，保留极低速率 < 0.001 而不被截断归零）
     * ARGV[3] = 桶键动态过期时间（毫秒，按满桶补齐窗口计算）
     * <p>
     * 时间必须取 Redis 服务端时钟：客户端时间在多实例时钟漂移下会让同一桶
     * 出现"时间倒流"或提前补充。
     * <p>
     * 返回：0 = 允许（无需等待）；正整数 = 拒绝且表示建议等待的毫秒数。
     * 放行与拒绝必须共用一个返回值域，否则 wait_ms 恰好为 1 的拒绝会被读成放行。
     */
    static final String TOKEN_BUCKET_SCRIPT = """
            local key = KEYS[1]
            local capacity = tonumber(ARGV[1])
            local refill_rate_per_sec = tonumber(ARGV[2])
            local ttl_ms = tonumber(ARGV[3])
            local redis_time = redis.call('TIME')
            local now_ms = tonumber(redis_time[1]) * 1000 + math.floor(tonumber(redis_time[2]) / 1000)

            local tokens = tonumber(redis.call('HGET', key, 'tokens'))
            local last_refill = tonumber(redis.call('HGET', key, 'last_refill'))

            if tokens == nil then
              tokens = capacity
              last_refill = now_ms
            end

            -- 补充令牌
            local elapsed = now_ms - last_refill
            if elapsed > 0 and refill_rate_per_sec > 0 then
              local refill = (elapsed * refill_rate_per_sec) / 1000
              tokens = math.min(capacity, tokens + refill)
              last_refill = now_ms
            end

            if ttl_ms == nil or ttl_ms < 60000 then
              ttl_ms = 60000
            end

            -- 尝试消耗
            if tokens >= 1 then
              tokens = tokens - 1
              redis.call('HSET', key, 'tokens', tostring(tokens), 'last_refill', tostring(last_refill))
              redis.call('PEXPIRE', key, ttl_ms)
              return 0
            else
              -- 计算需要等待的时间（毫秒），至少 1ms，保证与放行的 0 不冲突
              local wait_ms = 1000
              if refill_rate_per_sec > 0 then
                local deficit = 1 - tokens
                wait_ms = math.ceil((deficit * 1000) / refill_rate_per_sec)
              end
              if wait_ms < 1 then
                wait_ms = 1
              end
              redis.call('HSET', key, 'tokens', tostring(tokens), 'last_refill', tostring(last_refill))
              redis.call('PEXPIRE', key, ttl_ms)
              return wait_ms
            end
            """;

    private final StringRedisTemplate redisTemplate;
    private final RateLimitProperties properties;
    private final DefaultRedisScript<Long> script = new DefaultRedisScript<>(TOKEN_BUCKET_SCRIPT, Long.class);

    /**
     * 尝试消耗一个令牌。
     *
     * @param key                 限速键（如 "upload:{userId}"）
     * @param bucketCapacity      桶容量（突发上限）
     * @param refillRatePerSecond 每秒补充令牌数
     * @return 结果
     */
    @Override
    public TokenBucketResult tryConsumeToken(
            String key,
            int bucketCapacity,
            double refillRatePerSecond
    ) {
        if (!properties.enabled()) {
            // 总开关关闭时仍保留极小本地限额，避免高风险路径完全 fail-open。
            return localFallback(key, bucketCapacity);
        }
        if (bucketCapacity <= 0 || !Double.isFinite(refillRatePerSecond) || refillRatePerSecond <= 0.0) {
            return new TokenBucketResult(false, 1000);
        }
        String redisKey = properties.keyPrefix() + ":token-bucket:" + key;
        String refillRateArg = Double.toString(refillRatePerSecond);
        long ttlMs = computeTtlMs(bucketCapacity, refillRatePerSecond);

        Long result;
        try {
            result = RedisRateLimitExecutor.execute(
                    "token-bucket",
                    () -> redisTemplate.execute(
                            script,
                            List.of(redisKey),
                            Integer.toString(bucketCapacity),
                            refillRateArg,
                            Long.toString(ttlMs)
                    )
            );
        } catch (BusinessException exception) {
            if (exception.errorCode() != ErrorCode.DEPENDENCY_UNAVAILABLE) {
                throw exception;
            }
            // Redis 故障时退化为 1 秒窗口的极小本地令牌数，而不是让整条链路 503。
            return localFallback(key, bucketCapacity);
        }

        return toTokenBucketResult(result);
    }

    /**
     * 根据桶从空补满所需时长动态计算键过期时间（2 倍安全余量，钳制在 60s 到 24h 之间），
     * 避免低速率令牌桶在尚未补满前被 60s 硬编码提前驱逐并瞬间恢复满额。
     */
    static long computeTtlMs(int bucketCapacity, double refillRatePerSecond) {
        if (bucketCapacity <= 0 || !Double.isFinite(refillRatePerSecond) || refillRatePerSecond <= 0.0) {
            return MIN_TTL_MS;
        }
        double bufferedRefillMs = (bucketCapacity / refillRatePerSecond) * 1000.0 * 2.0;
        if (!Double.isFinite(bufferedRefillMs) || bufferedRefillMs >= MAX_TTL_MS) {
            return MAX_TTL_MS;
        }
        return Math.max(MIN_TTL_MS, (long) Math.ceil(bufferedRefillMs));
    }

    /**
     * Redis 总开关关闭或不可用时的本地兜底：每秒最多 min(容量, 3) 次。
     *
     * <p>本地限额不跨实例，只承担"故障窗口内不产生无限尝试"这一档风险。</p>
     */
    private TokenBucketResult localFallback(String key, int bucketCapacity) {
        int limit = Math.min(Math.max(bucketCapacity, 1), 3);
        boolean allowed = LocalFallbackRateLimiter.tryAcquire(
                LOCAL_FALLBACK_KEY_PREFIX + key,
                limit,
                Duration.ofSeconds(1)
        );
        return allowed ? new TokenBucketResult(true, 0) : new TokenBucketResult(false, 1000);
    }

    /**
     * 把 Lua 返回值翻译为限流结论：0 放行，正数即拒绝并给出等待毫秒数。
     *
     * <p>放行与拒绝必须落在不重叠的返回值域，否则 wait_ms 为 1 的拒绝会被读成放行。</p>
     *
     * @param scriptResult 脚本返回的等待毫秒数，0 表示无需等待
     * @return 令牌消费结果
     */
    static TokenBucketResult toTokenBucketResult(long scriptResult) {
        if (scriptResult == 0L) {
            return new TokenBucketResult(true, 0);
        }
        return new TokenBucketResult(false, scriptResult);
    }
}
