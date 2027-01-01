package com.omninest.common.config;

import static org.assertj.core.api.Assertions.assertThat;

import jakarta.servlet.FilterChain;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;

/**
 * 浏览器安全响应头过滤器回归测试。
 *
 * @author OmniNest
 */
class SecurityHeaderFilterTest {

    @Test
    void emitsHstsWhenRefreshCookieSecureEnabledBehindReverseProxy() throws Exception {
        SecurityProperties properties = new SecurityProperties();
        properties.setRefreshCookieSecure(true);
        SecurityHeaderFilter filter = new SecurityHeaderFilter(properties);

        MockHttpServletRequest request = new MockHttpServletRequest("GET", "/api/v1/me");
        request.setSecure(false);
        MockHttpServletResponse response = new MockHttpServletResponse();
        FilterChain chain = (req, res) -> { };

        filter.doFilter(request, response, chain);

        assertThat(response.getHeader("Strict-Transport-Security"))
                .isEqualTo("max-age=31536000; includeSubDomains");
        assertThat(response.getHeader("X-Frame-Options")).isEqualTo("SAMEORIGIN");
        assertThat(response.getHeader("X-Content-Type-Options")).isEqualTo("nosniff");
        assertThat(response.getHeader("X-Permitted-Cross-Domain-Policies")).isEqualTo("none");
        assertThat(response.getHeader("Referrer-Policy"))
                .isEqualTo("strict-origin-when-cross-origin");
        assertThat(response.getHeader("Content-Security-Policy"))
                .isEqualTo(properties.getContentSecurityPolicy());
    }

    @Test
    void emitsHstsWhenRequestIsDirectlySecure() throws Exception {
        SecurityProperties properties = new SecurityProperties();
        properties.setRefreshCookieSecure(false);
        SecurityHeaderFilter filter = new SecurityHeaderFilter(properties);

        MockHttpServletRequest request = new MockHttpServletRequest("GET", "/api/v1/me");
        request.setSecure(true);
        MockHttpServletResponse response = new MockHttpServletResponse();
        FilterChain chain = (req, res) -> { };

        filter.doFilter(request, response, chain);

        assertThat(response.getHeader("Strict-Transport-Security"))
                .isEqualTo("max-age=31536000; includeSubDomains");
    }

    @Test
    void omitsHstsOverPlainHttpWhenRefreshCookieSecureDisabled() throws Exception {
        SecurityProperties properties = new SecurityProperties();
        properties.setRefreshCookieSecure(false);
        SecurityHeaderFilter filter = new SecurityHeaderFilter(properties);

        MockHttpServletRequest request = new MockHttpServletRequest("GET", "/api/v1/me");
        request.setSecure(false);
        MockHttpServletResponse response = new MockHttpServletResponse();
        FilterChain chain = (req, res) -> { };

        filter.doFilter(request, response, chain);

        assertThat(response.getHeader("Strict-Transport-Security")).isNull();
        assertThat(response.getHeader("X-Content-Type-Options")).isEqualTo("nosniff");
    }
}
