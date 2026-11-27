package com.omninest.common.security;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.Collections;
import java.util.Enumeration;
import java.util.List;
import org.junit.jupiter.api.Test;

/**
 * 客户端 IP 转发头多行合并测试。
 *
 * @author OmniNest
 */
class ClientIpResolverTest {

    @Test
    void joinsMultipleHeaderLinesInOrderAndSkipsBlankValues() {
        var enumeration = Collections.enumeration(List.of(" 198.51.100.9 ", "", "   ", "203.0.113.7, 10.0.0.2"));

        assertThat(ClientIpResolver.joinHeaderValues(enumeration))
                .isEqualTo("198.51.100.9, 203.0.113.7, 10.0.0.2");
        assertThat(ClientIpResolver.joinHeaderValues(List.of("198.51.100.9", "203.0.113.7")))
                .isEqualTo("198.51.100.9, 203.0.113.7");
    }

    @Test
    void returnsNullWhenHeadersAreNullOrBlank() {
        assertThat(ClientIpResolver.joinHeaderValues((Enumeration<String>) null)).isNull();
        assertThat(ClientIpResolver.joinHeaderValues((List<String>) null)).isNull();
        assertThat(ClientIpResolver.joinHeaderValues(Collections.emptyEnumeration())).isNull();
        assertThat(ClientIpResolver.joinHeaderValues(List.of("", "  "))).isNull();
    }
}
