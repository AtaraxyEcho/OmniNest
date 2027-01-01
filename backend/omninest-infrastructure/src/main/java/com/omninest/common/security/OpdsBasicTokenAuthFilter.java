package com.omninest.common.security;

import com.omninest.common.api.ApiResponse;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.json.JsonSupport;
import com.omninest.common.ratelimit.RateLimitService;
import com.omninest.common.security.OpdsTokenAuthenticator.OpdsPrincipal;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Base64;
import java.util.List;
import java.util.Optional;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.web.filter.OncePerRequestFilter;

/**
 * OPDS 专用 HTTP Basic 令牌认证过滤器。
 *
 * <p>仅拦截 {@code /api/v1/reader/opds/**} 安全链：开关关闭时返回 404，
 * 开启时强制校验独立 OPDS 应用令牌（绝不放行主账号密码），未通过认证时返回带
 * {@code WWW-Authenticate: Basic} 头的 401 以触发外部阅读器凭据弹窗。</p>
 *
 * @author OmniNest
 */
public class OpdsBasicTokenAuthFilter extends OncePerRequestFilter {

    public static final String OPDS_READ_AUTHORITY = "OPDS_READ";
    private static final String BASIC_PREFIX = "Basic ";
    private static final String REALM_HEADER = "Basic realm=\"OmniNest OPDS\", charset=\"UTF-8\"";
    private static final int RATE_LIMIT_MAX_ATTEMPTS = 120;
    private static final Duration RATE_LIMIT_WINDOW = Duration.ofMinutes(1);

    private final ObjectProvider<OpdsTokenAuthenticator> authenticatorProvider;
    private final ObjectProvider<RateLimitService> rateLimitServiceProvider;

    public OpdsBasicTokenAuthFilter(ObjectProvider<OpdsTokenAuthenticator> authenticatorProvider) {
        this(authenticatorProvider, null);
    }

    public OpdsBasicTokenAuthFilter(
            ObjectProvider<OpdsTokenAuthenticator> authenticatorProvider,
            ObjectProvider<RateLimitService> rateLimitServiceProvider
    ) {
        this.authenticatorProvider = authenticatorProvider;
        this.rateLimitServiceProvider = rateLimitServiceProvider;
    }

    @Override
    protected void doFilterInternal(
            HttpServletRequest request,
            HttpServletResponse response,
            FilterChain filterChain
    ) throws ServletException, IOException {
        OpdsTokenAuthenticator authenticator = authenticatorProvider.getIfAvailable();
        if (authenticator == null || !authenticator.isOpdsEnabled()) {
            response.setStatus(HttpServletResponse.SC_NOT_FOUND);
            response.setCharacterEncoding(StandardCharsets.UTF_8.name());
            response.setContentType(MediaType.APPLICATION_JSON_VALUE);
            response.getWriter().write(JsonSupport.toJson(ApiResponse.error(ErrorCode.NOT_FOUND, "OPDS 目录服务未启用")));
            return;
        }

        // 在触达数据库校验 OPDS 令牌前按来源 IP 限流，阻断针对 Basic 认证的暴力枚举与连接池打满。
        RateLimitService rateLimitService =
                rateLimitServiceProvider == null ? null : rateLimitServiceProvider.getIfAvailable();
        if (rateLimitService != null) {
            String clientIp = request.getRemoteAddr() == null ? "unknown" : request.getRemoteAddr();
            if (!rateLimitService.tryAcquire("opds:auth:" + clientIp, RATE_LIMIT_MAX_ATTEMPTS, RATE_LIMIT_WINDOW)) {
                SecurityContextHolder.clearContext();
                response.setStatus(429);
                response.setCharacterEncoding(StandardCharsets.UTF_8.name());
                response.setContentType(MediaType.APPLICATION_JSON_VALUE);
                response.getWriter().write(JsonSupport.toJson(
                        ApiResponse.error(ErrorCode.RATE_LIMITED, "OPDS 认证请求过于频繁，请稍后再试")));
                return;
            }
        }

        Optional<OpdsPrincipal> principal = extractAndVerify(request.getHeader(HttpHeaders.AUTHORIZATION), authenticator);
        if (principal.isEmpty()) {
            SecurityContextHolder.clearContext();
            response.setHeader(HttpHeaders.WWW_AUTHENTICATE, REALM_HEADER);
            response.setStatus(HttpServletResponse.SC_UNAUTHORIZED);
            response.setCharacterEncoding(StandardCharsets.UTF_8.name());
            response.setContentType(MediaType.APPLICATION_JSON_VALUE);
            response.getWriter().write(JsonSupport.toJson(ApiResponse.error(ErrorCode.UNAUTHORIZED, "OPDS 令牌认证失败")));
            return;
        }

        UsernamePasswordAuthenticationToken authentication = new UsernamePasswordAuthenticationToken(
                principal.get(),
                null,
                List.of(new SimpleGrantedAuthority(OPDS_READ_AUTHORITY))
        );
        SecurityContextHolder.getContext().setAuthentication(authentication);
        filterChain.doFilter(request, response);
    }

    private Optional<OpdsPrincipal> extractAndVerify(String authorization, OpdsTokenAuthenticator authenticator) {
        if (authorization == null || !authorization.regionMatches(true, 0, BASIC_PREFIX, 0, BASIC_PREFIX.length())) {
            return Optional.empty();
        }
        String encoded = authorization.substring(BASIC_PREFIX.length()).trim();
        if (encoded.isEmpty()) {
            return Optional.empty();
        }
        String decoded;
        try {
            decoded = new String(Base64.getDecoder().decode(encoded), StandardCharsets.UTF_8);
        } catch (IllegalArgumentException exception) {
            return Optional.empty();
        }
        int colon = decoded.indexOf(':');
        if (colon <= 0 || colon >= decoded.length() - 1) {
            return Optional.empty();
        }
        String username = decoded.substring(0, colon);
        String token = decoded.substring(colon + 1);
        return authenticator.authenticate(username, token);
    }
}
