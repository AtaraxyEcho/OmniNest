package com.omninest.common.security;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import java.net.Inet4Address;
import java.net.Inet6Address;
import java.net.InetAddress;
import java.net.URI;
import java.net.UnknownHostException;
import java.security.Security;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;

/**
 * SSRF 防护：验证 URL 是否指向安全的外部地址。
 * 阻止指向本地、内网、元数据服务的请求。
 *
 * @author OmniNest
 */
@Component
@Slf4j
public final class SsrfSafeUrlValidator implements SafeUrlValidator {

    static {
        // 钉住解析结果 60 秒，让紧随其后的请求复用同一次已验证解析，缩小 DNS 重绑定窗口。
        String ttl = Security.getProperty("networkaddress.cache.ttl");
        try {
            if (ttl == null || Integer.parseInt(ttl) < 60) {
                Security.setProperty("networkaddress.cache.ttl", "60");
            }
        } catch (NumberFormatException ignored) {
            Security.setProperty("networkaddress.cache.ttl", "60");
        }
    }

    /**
     * 主机名解析器：生产用系统 DNS，测试可注入以固定公网/内网结果。
     */
    @FunctionalInterface
    interface HostResolver {
        InetAddress[] getAllByName(String host) throws UnknownHostException;
    }

    private static final long PINNED_DNS_TTL_NANOS = TimeUnit.SECONDS.toNanos(5);
    private static final int MAX_PINNED_HOSTS = 1024;
    private static final ConcurrentHashMap<String, PinnedAddresses> VERIFIED_PUBLIC_HOSTS =
            new ConcurrentHashMap<>();
    private static final AtomicBoolean PINNING_WARNING_LOGGED = new AtomicBoolean(false);

    private final HostResolver hostResolver;
    /** 仅系统解析器写入钉死缓存；测试桩不得污染全局 DNS 行为。 */
    private final boolean usesSystemResolver;

    public SsrfSafeUrlValidator() {
        this(InetAddress::getAllByName, true);
    }

    SsrfSafeUrlValidator(HostResolver hostResolver) {
        this(hostResolver, false);
    }

    private SsrfSafeUrlValidator(HostResolver hostResolver, boolean usesSystemResolver) {
        this.hostResolver = hostResolver;
        this.usesSystemResolver = usesSystemResolver;
        if (usesSystemResolver) {
            verifyPinningResolverActive();
        }
    }

    /**
     * 启动/初始化自检：Spring Boot 嵌套 fat-JAR 启动时，JDK SystemClassLoader 可能无法加载
     * {@code BOOT-INF/lib} 中的 SPI 注册，导致 DNS 钉死静默降级；此处显式告警以便及时排查。
     */
    private static void verifyPinningResolverActive() {
        if (!SsrfPinningInetAddressResolverProvider.isActive()) {
            try {
                InetAddress.getAllByName("localhost");
            } catch (UnknownHostException ignored) {
                // 仅用于触发 JDK 惰性加载 InetAddressResolverProvider SPI
            }
        }
        if (!SsrfPinningInetAddressResolverProvider.isActive()
                && PINNING_WARNING_LOGGED.compareAndSet(false, true)) {
            log.warn("SSRF DNS 钉死解析器（SsrfPinningInetAddressResolverProvider）未激活，"
                    + "DNS 重绑定窗口无法通过全局解析器收口；如使用嵌套 JAR 启动请改用展开类路径部署");
        }
    }

    /**
     * @param host 主机名
     * @return 刚通过 SSRF 校验且未过期的地址；无记录或已过期时为空
     */
    public static Optional<InetAddress[]> findPinnedPublicAddresses(String host) {
        String key = normalizePinnedHostKey(host);
        if (key.isEmpty()) {
            return Optional.empty();
        }
        PinnedAddresses pinned = VERIFIED_PUBLIC_HOSTS.get(key);
        if (pinned == null) {
            return Optional.empty();
        }
        if (System.nanoTime() - pinned.verifiedAtNanos() > PINNED_DNS_TTL_NANOS) {
            VERIFIED_PUBLIC_HOSTS.remove(key, pinned);
            return Optional.empty();
        }
        return Optional.of(pinned.addresses().clone());
    }

    /**
     * 测试入口：登记一条已验地址。
     *
     * @param host 主机名
     * @param addresses 已验证地址
     */
    static void pinVerifiedHost(String host, InetAddress[] addresses) {
        pin(host, addresses);
    }

    /**
     * 测试入口：清空短期钉死缓存。
     */
    static void clearPinnedHostsForTest() {
        VERIFIED_PUBLIC_HOSTS.clear();
    }

    private static void pin(String host, InetAddress[] addresses) {
        String key = normalizePinnedHostKey(host);
        if (key.isEmpty() || addresses == null || addresses.length == 0) {
            return;
        }
        if (VERIFIED_PUBLIC_HOSTS.size() >= MAX_PINNED_HOSTS) {
            // 缓存键来自外部域名，必须有上界；过期条目会先被清掉。
            long now = System.nanoTime();
            VERIFIED_PUBLIC_HOSTS.entrySet().removeIf(
                    entry -> now - entry.getValue().verifiedAtNanos() > PINNED_DNS_TTL_NANOS);
            if (VERIFIED_PUBLIC_HOSTS.size() >= MAX_PINNED_HOSTS) {
                // 全量 clear 会让刚验过的域名退回二次解析，这里只淘汰最旧一条。
                evictOldestPinnedHost();
            }
        }
        VERIFIED_PUBLIC_HOSTS.put(
                key,
                new PinnedAddresses(addresses.clone(), System.nanoTime()));
    }

    private static String normalizePinnedHostKey(String host) {
        if (host == null || host.isBlank()) {
            return "";
        }
        String trimmed = host.trim();
        if (trimmed.startsWith("[") && trimmed.endsWith("]") && trimmed.length() >= 2) {
            trimmed = trimmed.substring(1, trimmed.length() - 1);
        }
        return stripTrailingDots(trimmed).toLowerCase(Locale.ROOT);
    }

    private static void evictOldestPinnedHost() {
        String oldestHost = null;
        long oldestVerifiedAt = Long.MAX_VALUE;
        for (Map.Entry<String, PinnedAddresses> entry : VERIFIED_PUBLIC_HOSTS.entrySet()) {
            long verifiedAt = entry.getValue().verifiedAtNanos();
            if (verifiedAt < oldestVerifiedAt) {
                oldestVerifiedAt = verifiedAt;
                oldestHost = entry.getKey();
            }
        }
        if (oldestHost != null) {
            VERIFIED_PUBLIC_HOSTS.remove(oldestHost);
        }
    }

    private record PinnedAddresses(InetAddress[] addresses, long verifiedAtNanos) {
    }

    /**
     * @param uri 待验证的 URI
     * @throws BusinessException 地址指向本地或内网
     */
    @Override
    public void requireSafeHost(URI uri) {
        require(uri, AddressScope.PUBLIC_ONLY);
    }

    /**
     * 同上；allowSiteLocal 放行 RFC1918 与 IPv6 ULA，环回、链路本地、元数据地址始终拒绝。
     *
     * @param uri 待验证的 URI
     * @param allowSiteLocal 是否放行内网专用地址段
     * @throws BusinessException 地址指向受限网段
     */
    @Override
    public void requireSafeHost(URI uri, boolean allowSiteLocal) {
        require(uri, allowSiteLocal ? AddressScope.SITE_LOCAL_ALLOWED : AddressScope.PUBLIC_ONLY);
    }

    /**
     * 校验超管自建的常驻端点：环回与内网段放行，链路本地（含 169.254.0.0/16）与保留段仍拒绝。
     *
     * @param uri 待验证的 URI
     * @throws BusinessException 地址解析失败或落在受限段
     */
    @Override
    public void requireSelfHostedSafeHost(URI uri) {
        require(uri, AddressScope.SELF_HOSTED);
    }

    /**
     * 只校验主机名与字面量地址，不触发 DNS。IPv6 方括号必须剥离后再判网段，
     * 否则 {@code [::1]} 会被当成普通域名放行。
     *
     * @param uri 待验证的 URI
     * @param allowSelfHostedLiteralIp 是否放行环回与内网字面量
     * @throws BusinessException 地址缺失、格式非法或落在受限段
     */
    @Override
    public void requireStaticSafeHost(URI uri, boolean allowSelfHostedLiteralIp) {
        String rawHost = uri == null ? null : uri.getHost();
        if (rawHost == null || rawHost.isBlank()) {
            // java.net.URI 对 127.1、0x7f.0.0.1 等非规范 IPv4 会将 getHost() 置为 null，
            // 需从 rawAuthority 提取主机部分并明确按非规范 IPv4 内网风险拦截。
            String authorityHost = extractAuthorityHost(uri);
            if (authorityHost != null && isNonCanonicalIpv4Literal(stripTrailingDots(authorityHost))) {
                AddressScope scope = allowSelfHostedLiteralIp ? AddressScope.SELF_HOSTED : AddressScope.PUBLIC_ONLY;
                log.warn("出站非规范 IPv4 字面量被拒(静态校验): authorityHost={}, scope={}", authorityHost, scope);
                throw new BusinessException(ErrorCode.BAD_REQUEST, "URL 不能指向本地或内网地址");
            }
            throw new BusinessException(ErrorCode.BAD_REQUEST, "URL 缺少主机名");
        }
        String host = rawHost.trim();
        boolean bracketedIpv6 = host.startsWith("[") && host.endsWith("]");
        if (bracketedIpv6) {
            host = host.substring(1, host.length() - 1);
        }
        if (host.contains("%")) {
            // 带 zoneId 的地址（fe80::1%eth0）必定指向本机链路。
            throw new BusinessException(ErrorCode.BAD_REQUEST, "URL 不能指向本地或内网地址");
        }
        String normalizedHost = stripTrailingDots(host);
        if (normalizedHost.isEmpty()) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "URL 主机名格式无效");
        }
        AddressScope scope = allowSelfHostedLiteralIp ? AddressScope.SELF_HOSTED : AddressScope.PUBLIC_ONLY;
        if (isNonCanonicalIpv4Literal(normalizedHost)) {
            log.warn("出站非规范 IPv4 字面量被拒(静态校验): host={}, scope={}", rawHost, scope);
            throw new BusinessException(ErrorCode.BAD_REQUEST, "URL 不能指向本地或内网地址");
        }
        if (isReservedHostName(normalizedHost, scope)) {
            log.warn("出站主机名被拒(静态校验): host={}, scope={}", rawHost, scope);
            throw new BusinessException(ErrorCode.BAD_REQUEST, "URL 不能指向本地或内网地址");
        }
        InetAddress literal = tryParseIpLiteral(normalizedHost);
        if (literal != null) {
            if (isBlockedAddress(literal, scope)) {
                log.warn("出站字面量地址被拒(静态校验): host={}, scope={}", rawHost, scope);
                throw new BusinessException(ErrorCode.BAD_REQUEST, "URL 不能指向本地或内网地址");
            }
        } else if (bracketedIpv6) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "URL 主机名格式无效");
        }
    }

    private static String extractAuthorityHost(URI uri) {
        String authority = uri == null ? null : uri.getRawAuthority();
        if (authority == null || authority.isBlank()) {
            return null;
        }
        String hostPort = authority.trim();
        int atIndex = hostPort.lastIndexOf('@');
        if (atIndex >= 0) {
            hostPort = hostPort.substring(atIndex + 1);
        }
        if (hostPort.startsWith("[")) {
            int close = hostPort.indexOf(']');
            return close > 1 ? hostPort.substring(1, close) : null;
        }
        int colon = hostPort.indexOf(':');
        String host = colon >= 0 ? hostPort.substring(0, colon) : hostPort;
        return host.isBlank() ? null : host;
    }

    private static InetAddress tryParseIpLiteral(String host) {
        try {
            return InetAddress.ofLiteral(host);
        } catch (IllegalArgumentException ignored) {
            return null;
        }
    }

    /**
     * 识别十进制整数、八进制、十六进制或省略段等非规范 IPv4 字面量（如 2130706433、0177.0.0.1、
     * 0x7f000001、127.1），防止代理或底层解析器按 POSIX inet_aton 语义解析为内网或元数据地址。
     */
    private static boolean isNonCanonicalIpv4Literal(String host) {
        if (host.isEmpty() || host.contains(":")) {
            return false;
        }
        String[] parts = host.split("\\.", -1);
        if (parts.length == 0 || parts.length > 4) {
            return false;
        }
        for (String part : parts) {
            if (!isNumericIpv4Part(part)) {
                return false;
            }
        }
        if (parts.length != 4) {
            return true;
        }
        for (String part : parts) {
            if (part.startsWith("0x") || part.startsWith("0X")) {
                return true;
            }
            if (part.length() > 1 && part.charAt(0) == '0') {
                return true;
            }
            if (part.length() > 3) {
                return true;
            }
            int value = Integer.parseInt(part);
            if (value > 255) {
                return true;
            }
        }
        return false;
    }

    private static boolean isNumericIpv4Part(String part) {
        if (part.isEmpty()) {
            return false;
        }
        if (part.startsWith("0x") || part.startsWith("0X")) {
            if (part.length() == 2) {
                return false;
            }
            for (int index = 2; index < part.length(); index++) {
                char c = part.charAt(index);
                boolean hex = (c >= '0' && c <= '9')
                        || (c >= 'a' && c <= 'f')
                        || (c >= 'A' && c <= 'F');
                if (!hex) {
                    return false;
                }
            }
            return true;
        }
        for (int index = 0; index < part.length(); index++) {
            char c = part.charAt(index);
            if (c < '0' || c > '9') {
                return false;
            }
        }
        return true;
    }

    private static String stripTrailingDots(String host) {
        int end = host.length();
        while (end > 0 && host.charAt(end - 1) == '.') {
            end--;
        }
        return end == host.length() ? host : host.substring(0, end);
    }

    private void require(URI uri, AddressScope scope) {
        String rawHost = uri == null ? null : uri.getHost();
        if (rawHost == null || rawHost.isBlank()) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "URL 缺少主机名");
        }
        String host = rawHost.trim();
        if (host.startsWith("[") && host.endsWith("]") && host.length() >= 2) {
            host = host.substring(1, host.length() - 1);
        }
        String normalizedHost = stripTrailingDots(host);
        if (normalizedHost.isEmpty()) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "URL 主机名格式无效");
        }
        if (isNonCanonicalIpv4Literal(normalizedHost)) {
            log.warn("出站非规范 IPv4 字面量被拒: host={}, scope={}", rawHost, scope);
            throw new BusinessException(ErrorCode.BAD_REQUEST, "URL 不能指向本地或内网地址");
        }
        if (isReservedHostName(normalizedHost, scope)) {
            log.warn("出站主机名被拒: host={}, scope={}", rawHost, scope);
            throw new BusinessException(ErrorCode.BAD_REQUEST, "URL 不能指向本地或内网地址");
        }
        try {
            InetAddress[] addresses = hostResolver.getAllByName(normalizedHost);
            if (addresses.length == 0) {
                throw new BusinessException(ErrorCode.BAD_REQUEST, "URL 无法解析");
            }
            for (InetAddress address : addresses) {
                if (isBlockedAddress(address, scope)) {
                    // 只抛异常看不出是哪个解析结果被拒：DNS 指向、fake-ip 还是 hosts。
                    log.warn("出站地址被拒: host={}, address={}, scope={}",
                            rawHost, address.getHostAddress(), scope);
                    throw new BusinessException(ErrorCode.BAD_REQUEST, "URL 不能指向本地或内网地址");
                }
            }
            if (usesSystemResolver && tryParseIpLiteral(normalizedHost) == null) {
                // 全档位（PUBLIC_ONLY / SITE_LOCAL_ALLOWED / SELF_HOSTED）统一钉死已验 IP，
                // 防止允许私网段时仍被 DNS Rebinding 重定向至回环、链路本地或云元数据地址。
                pin(normalizedHost, addresses);
            }
        } catch (UnknownHostException exception) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "URL 无法解析");
        }
    }

    /**
     * 允许的地址范围档位。自建端点放行环回与内网专用段；
     * 任意本地、链路本地、多播与保留段在任何档位都拒绝。
     */
    private enum AddressScope {
        PUBLIC_ONLY(false, false, false),
        SITE_LOCAL_ALLOWED(true, false, false),
        SELF_HOSTED(true, true, true);

        private final boolean allowSiteLocal;
        private final boolean allowLoopback;
        private final boolean allowLoopbackHostName;

        AddressScope(boolean allowSiteLocal, boolean allowLoopback, boolean allowLoopbackHostName) {
            this.allowSiteLocal = allowSiteLocal;
            this.allowLoopback = allowLoopback;
            this.allowLoopbackHostName = allowLoopbackHostName;
        }
    }

    /**
     * 验证 URL 字符串是否安全（含 scheme 检查）。
     *
     * @param url 待验证的 URL 字符串
     * @throws BusinessException 如果 URL 不安全或格式不正确
     */
    @Override
    public void requireSafeHttpUrl(String url) {
        if (url == null || url.isBlank()) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "URL 不能为空");
        }
        URI uri;
        try {
            uri = URI.create(url.trim());
        } catch (IllegalArgumentException exception) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "URL 格式不正确");
        }
        String scheme = uri.getScheme() == null ? "" : uri.getScheme().toLowerCase(Locale.ROOT);
        if (!"http".equals(scheme) && !"https".equals(scheme)) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "仅支持 HTTP 和 HTTPS 协议");
        }
        if (uri.getUserInfo() != null && !uri.getUserInfo().isBlank()) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "URL 不允许携带用户信息");
        }
        requireSafeHost(uri);
    }

    private static boolean isReservedHostName(String host, AddressScope scope) {
        String normalized = stripTrailingDots(host).toLowerCase(Locale.ROOT);
        if ("metadata.google.internal".equals(normalized)
                || normalized.endsWith(".metadata.google.internal")
                || "metadata".equals(normalized)) {
            return true;
        }
        if (!scope.allowLoopbackHostName
                && ("localhost".equals(normalized) || normalized.endsWith(".localhost"))) {
            return true;
        }
        if (!scope.allowSiteLocal
                && ("local".equals(normalized)
                        || normalized.endsWith(".local")
                        || "internal".equals(normalized)
                        || normalized.endsWith(".internal"))) {
            return true;
        }
        return false;
    }

    private static boolean isBlockedAddress(InetAddress address, AddressScope scope) {
        if (address.isAnyLocalAddress()
                || address.isLinkLocalAddress()
                || address.isMulticastAddress()) {
            return true;
        }
        if (address.isLoopbackAddress()) {
            return !scope.allowLoopback;
        }
        if (address.isSiteLocalAddress()) {
            return !scope.allowSiteLocal;
        }
        if (address instanceof Inet6Address inet6Address) {
            byte[] bytes = inet6Address.getAddress();
            byte[] embeddedIpv4 = extractEmbeddedIpv4(bytes);
            if (embeddedIpv4 != null) {
                return isBlockedIpv4(embeddedIpv4, scope);
            }
            // AWS EC2 IPv6 IMDS（fd00:ec2::254）：位于 ULA 段内，任何模式下都必须显式拒绝，防止 SSRF 窃取云凭证。
            if (isAwsIpv6Imds(bytes)) {
                return true;
            }
            int first = bytes[0] & 0xFF;
            // 唯一本地地址 fc00::/7，含 fd00::/8，视作内网专用段
            if ((first & 0xFE) == 0xFC) {
                return !scope.allowSiteLocal;
            }
            // RFC 8215 本地用途 NAT64 前缀 64:ff9b:1::/48，属于不可路由保留段
            if ((bytes[0] & 0xFF) == 0x00 && (bytes[1] & 0xFF) == 0x64
                    && (bytes[2] & 0xFF) == 0xFF && (bytes[3] & 0xFF) == 0x9B
                    && (bytes[4] & 0xFF) == 0x00 && (bytes[5] & 0xFF) == 0x01) {
                return true;
            }
            // RFC 6666 丢弃前缀 100::/64
            if ((bytes[0] & 0xFF) == 0x01 && (bytes[1] & 0xFF) == 0x00
                    && isZeroPrefix(bytes, 2, 6)) {
                return true;
            }
            // Teredo 2001:0000::/32：内嵌的客户端 IPv4 位取反，不能按普通公网地址放行
            if ((bytes[0] & 0xFF) == 0x20 && (bytes[1] & 0xFF) == 0x01
                    && (bytes[2] & 0xFF) == 0x00 && (bytes[3] & 0xFF) == 0x00) {
                return true;
            }
            // RFC 5180 基准测试保留段 2001:2::/48
            if ((bytes[0] & 0xFF) == 0x20 && (bytes[1] & 0xFF) == 0x01
                    && (bytes[2] & 0xFF) == 0x00 && (bytes[3] & 0xFF) == 0x02
                    && (bytes[4] & 0xFF) == 0x00 && (bytes[5] & 0xFF) == 0x00) {
                return true;
            }
            // 2001:db8::/32 为文档保留地址，出网请求不应落到该段
            if ((bytes[0] & 0xFF) == 0x20 && (bytes[1] & 0xFF) == 0x01
                    && (bytes[2] & 0xFF) == 0x0D && (bytes[3] & 0xFF) == 0xB8) {
                return true;
            }
            return false;
        }
        if (address instanceof Inet4Address inet4Address) {
            return isBlockedIpv4(inet4Address.getAddress(), scope);
        }
        return false;
    }

    /**
     * 提取 IPv6 中嵌入的 IPv4（IPv4-compatible、IPv4-mapped、IPv4-translated、NAT64、6to4），
     * 无法提取时返回 null。
     */
    private static byte[] extractEmbeddedIpv4(byte[] bytes) {
        if (bytes.length != 16) {
            return null;
        }
        // IPv4-compatible IPv6：::a.b.c.d（前 96 位全 0；:: 与 ::1 已由 loopback/any 拦截）
        if (isZeroPrefix(bytes, 0, 12)) {
            return new byte[] {bytes[12], bytes[13], bytes[14], bytes[15]};
        }
        // IPv4-mapped IPv6：::ffff:0:0/96（::ffff:a.b.c.d）
        if (isZeroPrefix(bytes, 0, 10)
                && (bytes[10] & 0xFF) == 0xFF
                && (bytes[11] & 0xFF) == 0xFF) {
            return new byte[] {bytes[12], bytes[13], bytes[14], bytes[15]};
        }
        // RFC 2765 IPv4-translated IPv6：::ffff:0:0:0/96（::ffff:0:a.b.c.d）
        if (isZeroPrefix(bytes, 0, 8)
                && (bytes[8] & 0xFF) == 0xFF
                && (bytes[9] & 0xFF) == 0xFF
                && (bytes[10] & 0xFF) == 0x00
                && (bytes[11] & 0xFF) == 0x00) {
            return new byte[] {bytes[12], bytes[13], bytes[14], bytes[15]};
        }
        // NAT64 知名前缀 64:ff9b::/96
        if ((bytes[0] & 0xFF) == 0x00 && (bytes[1] & 0xFF) == 0x64
                && (bytes[2] & 0xFF) == 0xFF && (bytes[3] & 0xFF) == 0x9B
                && isZeroPrefix(bytes, 4, 8)) {
            return new byte[] {bytes[12], bytes[13], bytes[14], bytes[15]};
        }
        // 6to4 2002::/16：随后 4 字节为嵌入 IPv4
        if ((bytes[0] & 0xFF) == 0x20 && (bytes[1] & 0xFF) == 0x02) {
            return new byte[] {bytes[2], bytes[3], bytes[4], bytes[5]};
        }
        return null;
    }

    private static boolean isAwsIpv6Imds(byte[] bytes) {
        return bytes.length == 16
                && (bytes[0] & 0xFF) == 0xFD
                && (bytes[1] & 0xFF) == 0x00
                && (bytes[2] & 0xFF) == 0x0E
                && (bytes[3] & 0xFF) == 0xC2
                && isZeroPrefix(bytes, 4, 10)
                && (bytes[14] & 0xFF) == 0x02
                && (bytes[15] & 0xFF) == 0x54;
    }

    private static boolean isZeroPrefix(byte[] bytes, int from, int length) {
        for (int index = from; index < from + length; index++) {
            if (bytes[index] != 0) {
                return false;
            }
        }
        return true;
    }

    private static boolean isBlockedIpv4(byte[] bytes, AddressScope scope) {
        int first = bytes[0] & 0xFF;
        int second = bytes[1] & 0xFF;
        int third = bytes[2] & 0xFF;
        boolean siteLocal = first == 10
                || (first == 172 && second >= 16 && second <= 31)
                || (first == 192 && second == 168);
        if (siteLocal) {
            return !scope.allowSiteLocal;
        }
        if (first == 127) {
            return !scope.allowLoopback;
        }
        return first == 0
                || (first == 100 && second >= 64 && second <= 127)
                || (first == 169 && second == 254)
                || (first == 192 && second == 0 && third == 0)
                || (first == 192 && second == 0 && third == 2)
                || (first == 192 && second == 88 && third == 99)
                || (first == 198 && (second == 18 || second == 19))
                || (first == 198 && second == 51 && third == 100)
                || (first == 203 && second == 0 && third == 113)
                // 组播段（224.0.0.0/4，供 IPv6 嵌入式 IPv4 复用）与 Class E 保留段（含 255.255.255.255）均不属于可路由公网地址。
                || first >= 224;
    }
}
