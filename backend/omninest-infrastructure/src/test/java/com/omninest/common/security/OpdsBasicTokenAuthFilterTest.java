package com.omninest.common.security;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.common.ratelimit.RateLimitService;
import jakarta.servlet.FilterChain;
import java.nio.charset.StandardCharsets;
import java.util.Base64;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.http.HttpHeaders;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;

/**
 * 验证 OPDS Basic 令牌过滤器的前置 IP 限流行为。
 *
 * @author OmniNest
 */
class OpdsBasicTokenAuthFilterTest {

    @SuppressWarnings("unchecked")
    @Test
    void rejectsRateLimitedIpBeforeAuthenticatingAgainstDatabase() throws Exception {
        OpdsTokenAuthenticator authenticator = mock(OpdsTokenAuthenticator.class);
        when(authenticator.isOpdsEnabled()).thenReturn(true);
        ObjectProvider<OpdsTokenAuthenticator> authProvider = mock(ObjectProvider.class);
        when(authProvider.getIfAvailable()).thenReturn(authenticator);

        RateLimitService rateLimitService = mock(RateLimitService.class);
        when(rateLimitService.tryAcquire(anyString(), anyInt(), any())).thenReturn(false);
        ObjectProvider<RateLimitService> rateLimitProvider = mock(ObjectProvider.class);
        when(rateLimitProvider.getIfAvailable()).thenReturn(rateLimitService);

        OpdsBasicTokenAuthFilter filter = new OpdsBasicTokenAuthFilter(authProvider, rateLimitProvider);
        MockHttpServletRequest request = new MockHttpServletRequest("GET", "/api/v1/reader/opds/v1.2");
        request.setRemoteAddr("198.51.100.7");
        String basic = Base64.getEncoder().encodeToString("alice:secret-token".getBytes(StandardCharsets.UTF_8));
        request.addHeader(HttpHeaders.AUTHORIZATION, "Basic " + basic);
        MockHttpServletResponse response = new MockHttpServletResponse();
        FilterChain chain = mock(FilterChain.class);

        filter.doFilter(request, response, chain);

        assertThat(response.getStatus()).isEqualTo(429);
        verify(authenticator, never()).authenticate(anyString(), anyString());
        verify(chain, never()).doFilter(any(), any());
    }
}
