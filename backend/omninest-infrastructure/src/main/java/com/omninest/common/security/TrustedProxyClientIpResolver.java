package com.omninest.common.security;

import com.omninest.common.config.SecurityProperties;
import java.net.Inet4Address;
import java.net.Inet6Address;
import java.net.InetAddress;
import java.util.List;
import java.util.Optional;
import java.util.StringJoiner;
import org.springframework.security.web.util.matcher.IpAddressMatcher;
import org.springframework.stereotype.Component;

/**
 * 只在直接连接来自可信代理时解析转发头。
 *
 * @author OmniNest
 */
@Component
public class TrustedProxyClientIpResolver implements ClientIpResolver {
    private static final int MAX_FORWARDED_FOR_LENGTH = 2048;
    private static final int MAX_PROXY_HOPS = 32;
    private static final String UNKNOWN_ADDRESS = "unknown";

    private final List<IpAddressMatcher> trustedProxies;

    /**
     * 根据安全配置构建可信代理匹配器。
     *
     * @param securityProperties 安全配置
     */
    public TrustedProxyClientIpResolver(SecurityProperties securityProperties) {
        List<String> configuredProxies = securityProperties.getTrustedProxies();
        if (configuredProxies == null) {
            this.trustedProxies = List.of();
            return;
        }
        this.trustedProxies = configuredProxies.stream()
                .map(String::trim)
                .filter(value -> !value.isEmpty())
                .map(IpAddressMatcher::new)
                .toList();
    }

    /**
     * {@inheritDoc}
     */
    @Override
    public String resolve(String remoteAddress, String forwardedFor, String realIp) {
        String directPeer = normalizeIp(remoteAddress).orElse(UNKNOWN_ADDRESS);
        if (!isTrustedProxyIp(directPeer)) {
            return directPeer;
        }
        if (forwardedFor != null && !forwardedFor.isBlank()) {
            return resolveFromRight(forwardedFor).orElse(directPeer);
        }
        return normalizeIp(realIp).orElse(directPeer);
    }

    @Override
    public boolean isTrustedProxy(String remoteAddress) {
        Optional<String> normalized = normalizeIp(remoteAddress);
        return normalized.isPresent() && isTrustedProxyIp(normalized.get());
    }

    /**
     * 从最右端可信代理追加的尾部开始自右向左解析首个非可信合法 IP。
     *
     * <p>客户端可以任意伪造左侧垃圾字符串或超长填充：只截取右端有界尾段并限制最大回溯跳数，
     * 既防内存放大，也杜绝左侧非法条目把整条链打废回退为内网反代 IP。</p>
     */
    private Optional<String> resolveFromRight(String forwardedFor) {
        String boundedTail = forwardedFor;
        if (boundedTail.length() > MAX_FORWARDED_FOR_LENGTH) {
            int start = boundedTail.length() - MAX_FORWARDED_FOR_LENGTH;
            int commaIndex = boundedTail.indexOf(',', start);
            boundedTail = commaIndex >= 0 ? boundedTail.substring(commaIndex + 1) : boundedTail.substring(start);
        }
        int end = boundedTail.length();
        int hopsScanned = 0;
        String lastTrusted = null;
        while (end >= 0 && hopsScanned < MAX_PROXY_HOPS) {
            int comma = boundedTail.lastIndexOf(',', end - 1);
            String rawEntry = comma >= 0 ? boundedTail.substring(comma + 1, end) : boundedTail.substring(0, end);
            Optional<String> normalized = normalizeIp(rawEntry);
            if (normalized.isEmpty()) {
                return Optional.empty();
            }
            String candidate = normalized.get();
            if (!isTrustedProxyIp(candidate)) {
                return Optional.of(candidate);
            }
            lastTrusted = candidate;
            hopsScanned++;
            if (comma < 0) {
                break;
            }
            end = comma;
        }
        return Optional.ofNullable(lastTrusted);
    }

    private Optional<String> normalizeIp(String rawAddress) {
        if (rawAddress == null || rawAddress.isBlank()) {
            return Optional.empty();
        }
        String candidate = rawAddress.trim();
        if (candidate.length() >= 2 && candidate.startsWith("\"") && candidate.endsWith("\"")) {
            candidate = candidate.substring(1, candidate.length() - 1).trim();
        }
        if (candidate.startsWith("[")) {
            int closingBracket = candidate.indexOf(']');
            if (closingBracket < 0) {
                return Optional.empty();
            }
            candidate = candidate.substring(1, closingBracket);
        } else if (candidate.indexOf(':') == candidate.lastIndexOf(':') && candidate.contains(".")) {
            int portSeparator = candidate.lastIndexOf(':');
            if (portSeparator > 0) {
                candidate = candidate.substring(0, portSeparator);
            }
        }
        if (candidate.contains("%")) {
            return Optional.empty();
        }
        return candidate.contains(":") ? normalizeIpv6(candidate) : normalizeIpv4(candidate);
    }

    private Optional<String> normalizeIpv4(String candidate) {
        String[] parts = candidate.split("\\.", -1);
        if (parts.length != 4) {
            return Optional.empty();
        }
        StringJoiner normalized = new StringJoiner(".");
        for (String part : parts) {
            if (part.isEmpty() || !part.chars().allMatch(Character::isDigit)) {
                return Optional.empty();
            }
            try {
                int value = Integer.parseInt(part);
                if (value < 0 || value > 255) {
                    return Optional.empty();
                }
                normalized.add(Integer.toString(value));
            } catch (NumberFormatException exception) {
                return Optional.empty();
            }
        }
        return Optional.of(normalized.toString());
    }

    private Optional<String> normalizeIpv6(String candidate) {
        if (!candidate.matches("[0-9A-Fa-f:.]+")) {
            return Optional.empty();
        }
        try {
            // 仅作字面量语法解析，禁止 InetAddress.getByName 在畸形含冒号请求头上触发同步 DNS 阻塞；
            // IPv4-mapped IPv6（如 ::ffff:203.0.113.8）会自动解包为 Inet4Address 并归一为标准 IPv4。
            InetAddress address = Inet6Address.ofLiteral(candidate);
            if (address instanceof Inet4Address || address instanceof Inet6Address) {
                return Optional.of(address.getHostAddress());
            }
        } catch (IllegalArgumentException exception) {
            return Optional.empty();
        }
        return Optional.empty();
    }

    private boolean isTrustedProxyIp(String address) {
        if (UNKNOWN_ADDRESS.equals(address)) {
            return false;
        }
        return trustedProxies.stream().anyMatch(matcher -> matcher.matches(address));
    }
}
