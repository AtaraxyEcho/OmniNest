package com.omninest.worker.support;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.io.IOException;
import java.util.concurrent.atomic.AtomicInteger;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

/**
 * 死信前的本地重试语义。
 *
 * @author OmniNest
 */
class TransientRetryTest {

    @Test
    @DisplayName("瞬时失败重试后成功，不向上抛异常")
    void retriesTransientFailureAndSucceeds() throws Exception {
        AtomicInteger attempts = new AtomicInteger();

        String result = TransientRetry.call("测试动作", () -> {
            if (attempts.incrementAndGet() < 3) {
                throw new IOException("写锁冲突");
            }
            return "ok";
        });

        assertThat(result).isEqualTo("ok");
        assertThat(attempts).hasValue(3);
    }

    @Test
    @DisplayName("连续失败达到上限后抛出最后一次的原因")
    void rethrowsAfterAttemptsExhausted() {
        AtomicInteger attempts = new AtomicInteger();

        assertThatThrownBy(() -> TransientRetry.call("测试动作", () -> {
            attempts.incrementAndGet();
            throw new IOException("始终失败");
        }))
                .isInstanceOf(IOException.class)
                .hasMessage("始终失败");
        // 退避扩到 500/1500/3000ms 后总尝试次数为 4：索引写锁窗口常超过 600ms。
        assertThat(attempts).hasValue(4);
    }

    @Test
    @DisplayName("命中不可重试谓词时立即抛出，避免白白等待退避窗口")
    void stopsImmediatelyWhenPredicateRejectsException() {
        AtomicInteger attempts = new AtomicInteger();

        assertThatThrownBy(() -> TransientRetry.call(
                "测试确定性失败",
                exception -> !(exception instanceof IllegalArgumentException),
                () -> {
                    attempts.incrementAndGet();
                    throw new IllegalArgumentException("确定性业务错误");
                }
        ))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessage("确定性业务错误");

        assertThat(attempts).hasValue(1);
    }
}
