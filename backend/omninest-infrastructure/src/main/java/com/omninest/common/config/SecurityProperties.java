package com.omninest.common.config;

import com.omninest.common.security.AuthenticationTokenPolicy;
import com.omninest.common.security.BrowserSecurityPolicy;
import jakarta.annotation.PostConstruct;
import java.time.Duration;
import java.util.ArrayList;
import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import lombok.Data;
import lombok.ToString;
import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * 面向浏览器访问的安全与跨域配置项。
 *
 * @author OmniNest
 */
@Data
@ConfigurationProperties(prefix = "omninest.security")
public class SecurityProperties implements AuthenticationTokenPolicy, BrowserSecurityPolicy {
    private static final int AES_256_KEY_BYTES = 32;

    @ToString.Exclude
    private String jwtSecret = "change-me-omninest-local-jwt-secret-at-least-32-bytes";

    /**
     * 是否显式豁免“公开默认 JWT secret”的启动拦截。
     * 仅限本机回环调试；生产 profile 无论该值如何都拒绝默认 secret。
     */
    private boolean allowInsecureLocalSecret = false;

    @ToString.Exclude
    private String credentialEncryptionKey = "";

    private int credentialEncryptionKeyVersion = 1;

    /**
     * 历史凭据加密密钥：版本号到 Base64 密钥。轮换 KEK 后旧密文仍可按其版本解密，
     * 避免外部存储令牌、分享口令与 TOTP 密钥在轮换瞬间全部不可用。
     */
    @ToString.Exclude
    private Map<Integer, String> credentialEncryptionPreviousKeys = new LinkedHashMap<>();

    private Duration accessTokenTtl = Duration.ofMinutes(30);

    private Duration refreshTokenTtl = Duration.ofDays(30);

    private Duration refreshSessionMaxLifetime = Duration.ofDays(90);

    private boolean refreshCookieSecure = false;

    private String refreshCookieSameSite = "Strict";

    private boolean registrationEnabled = false;

    private List<String> trustedProxies = new ArrayList<>();

    private boolean allowCredentials = true;

    private List<String> allowedOrigins = new ArrayList<>(List.of(
            "http://localhost:3000",
            "http://127.0.0.1:3000"
    ));

    /**
     * 浏览器 CSP。script-src 禁止 unsafe-inline（启动脚本已外置到 web/js）。
     * style-src 保留 unsafe-inline：Flutter Web 引擎/CanvasKit 运行时会注入内联 style，
     * 去掉会导致文本编辑与渲染层样式失效；待 Flutter 提供 nonce/hash 方案后再收紧。
     * worker-src 必须放行 blob：pdfrx 的 pdfium 客户端从 blob URL 创建 Worker，
     * 未显式声明时会回落到 script-src 并被拦截，表现为 PDF 预览区一片空白且不报错。
     */
    private String contentSecurityPolicy = "default-src 'self'; "
            + "script-src 'self' 'wasm-unsafe-eval'; "
            + "worker-src 'self' blob:; "
            + "style-src 'self' 'unsafe-inline'; "
            + "font-src 'self' data:; "
            + "img-src 'self' data: blob: http: https:; "
            + "media-src 'self' blob: http: https:; "
            + "connect-src 'self' http: https: ws: wss:; "
            + "frame-src 'self' blob:; "
            + "object-src 'none'; "
            + "base-uri 'self'; "
            + "frame-ancestors 'self'";

    private String permissionsPolicy =
            "camera=(self), geolocation=(self), microphone=(), payment=()";

    @Override
    public Duration accessTokenTtl() {
        return accessTokenTtl;
    }

    @Override
    public Duration refreshTokenTtl() {
        return refreshTokenTtl;
    }

    @Override
    public Duration refreshSessionMaxLifetime() {
        return refreshSessionMaxLifetime;
    }

    @Override
    public boolean refreshCookieSecure() {
        return refreshCookieSecure;
    }

    @Override
    public String refreshCookieSameSite() {
        return refreshCookieSameSite;
    }

    @Override
    public List<String> allowedOrigins() {
        return List.copyOf(allowedOrigins);
    }

    /**
     * 启动时校验所有非空 KEK 的 Base64 格式与 32 字节长度，避免配置错误延迟到首次加解密才暴露。
     */
    @PostConstruct
    public void validateCredentialEncryptionKeys() {
        if (credentialEncryptionKey != null && !credentialEncryptionKey.isBlank()) {
            validateBase64Aes256Key(
                    credentialEncryptionKey,
                    "omninest.security.credential-encryption-key"
            );
        }
        if (credentialEncryptionPreviousKeys == null || credentialEncryptionPreviousKeys.isEmpty()) {
            return;
        }
        for (Map.Entry<Integer, String> entry : credentialEncryptionPreviousKeys.entrySet()) {
            Integer version = entry.getKey();
            if (version == null || version <= 0) {
                throw new IllegalStateException(
                        "omninest.security.credential-encryption-previous-keys 的密钥版本号必须为正整数");
            }
            validateBase64Aes256Key(
                    entry.getValue(),
                    "omninest.security.credential-encryption-previous-keys[" + version + "]"
            );
        }
    }

    static void validateBase64Aes256Key(String configured, String propertyLabel) {
        if (configured == null || configured.isBlank()) {
            throw new IllegalStateException(
                    "凭据加密密钥不能为空: " + propertyLabel);
        }
        byte[] decoded;
        try {
            decoded = Base64.getDecoder().decode(configured.trim());
        } catch (IllegalArgumentException exception) {
            throw new IllegalStateException(
                    "凭据加密密钥必须使用有效 Base64 编码: " + propertyLabel, exception);
        }
        if (decoded.length != AES_256_KEY_BYTES) {
            throw new IllegalStateException(
                    "凭据加密密钥解码后必须为 32 字节（AES-256），当前为 "
                            + decoded.length + " 字节: " + propertyLabel);
        }
    }
}
