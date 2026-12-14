package com.omninest.common.security;

import java.util.Enumeration;
import java.util.List;
import java.util.StringJoiner;

/**
 * 按可信代理边界解析客户端 IP。
 *
 * @author OmniNest
 */
public interface ClientIpResolver {

    /**
     * 解析请求的客户端 IP。
     *
     * @param remoteAddress 直接连接地址
     * @param forwardedFor X-Forwarded-For 请求头（多行同名头需先按到达顺序以逗号拼接）
     * @param realIp X-Real-IP 请求头
     * @return 可用于限流和审计的客户端 IP
     */
    String resolve(String remoteAddress, String forwardedFor, String realIp);

    /**
     * 判断直连对端地址是否属于配置的可信反向代理。
     *
     * @param remoteAddress 直接连接地址
     * @return 为可信代理时返回 true
     */
    default boolean isTrustedProxy(String remoteAddress) {
        return false;
    }

    /**
     * 按 RFC 9110 将同一请求中的多行同名转发头合并为单条逗号分隔链路。
     *
     * <p>Servlet {@code getHeader("X-Forwarded-For")} 仅返回第一行，当客户端自行携带
     * 伪造头而反代追加第二行时，只读第一行会截断反代写入的真实来源并导致反代边界被绕过。</p>
     *
     * @param headerValues Servlet {@code getHeaders("X-Forwarded-For")} 枚举，可为 {@code null}
     * @return 合并后的逗号分隔值，无有效项时返回 {@code null}
     */
    static String joinHeaderValues(Enumeration<String> headerValues) {
        if (headerValues == null) {
            return null;
        }
        StringJoiner joiner = new StringJoiner(", ");
        while (headerValues.hasMoreElements()) {
            String value = headerValues.nextElement();
            if (value != null && !value.isBlank()) {
                joiner.add(value.trim());
            }
        }
        return joiner.length() == 0 ? null : joiner.toString();
    }

    /**
     * 将多值请求头列表（如 WebSocket 握手头）合并为单条逗号分隔链路。
     *
     * @param headerValues 请求头值列表，可为 {@code null}
     * @return 合并后的逗号分隔值，无有效项时返回 {@code null}
     */
    static String joinHeaderValues(List<String> headerValues) {
        if (headerValues == null || headerValues.isEmpty()) {
            return null;
        }
        StringJoiner joiner = new StringJoiner(", ");
        for (String value : headerValues) {
            if (value != null && !value.isBlank()) {
                joiner.add(value.trim());
            }
        }
        return joiner.length() == 0 ? null : joiner.toString();
    }
}
