package com.omninest.common.security;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import org.junit.jupiter.api.Test;

/**
 * 有界 HTTP 响应体读取测试。
 *
 * @author OmniNest
 */
class BoundedHttpResponsesTest {

    @Test
    void readUtf8ReturnsContentWithinLimit() throws Exception {
        byte[] payload = "你好 OmniNest".getBytes(StandardCharsets.UTF_8);

        String text = BoundedHttpResponses.readUtf8(new ByteArrayInputStream(payload), payload.length);

        assertThat(text).isEqualTo("你好 OmniNest");
    }

    @Test
    void readUtf8ThrowsWhenStreamExceedsLimit() {
        byte[] payload = "0123456789".getBytes(StandardCharsets.UTF_8);

        assertThatThrownBy(() -> BoundedHttpResponses.readUtf8(new ByteArrayInputStream(payload), 8))
                .isInstanceOf(IOException.class)
                .hasMessageContaining("超过上限");
    }

    @Test
    void readUtf8ReturnsEmptyForNullInput() throws Exception {
        assertThat(BoundedHttpResponses.readUtf8((InputStream) null, 128)).isEmpty();
    }
}
