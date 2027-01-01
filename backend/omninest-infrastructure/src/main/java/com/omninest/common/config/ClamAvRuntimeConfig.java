package com.omninest.common.config;

import java.time.Duration;
import java.util.Optional;
import org.springframework.stereotype.Component;

/**
 * 从配置中心读取 ClamAV 文件扫描运行参数。
 *
 * @author OmniNest
 */
@Component
public class ClamAvRuntimeConfig {
    private static final String ENABLED = "clamav.enabled";
    private static final String HOST = "clamav.host";
    private static final String PORT = "clamav.port";
    private static final String TIMEOUT_MILLIS = "clamav.timeout-millis";
    private static final String CATALOG_DEFAULT_ENABLED = "false";
    private static final String CATALOG_DEFAULT_HOST = "localhost";
    private static final String CATALOG_DEFAULT_PORT = "3310";
    private static final String CATALOG_DEFAULT_TIMEOUT_MILLIS = "2000000";
    private static final int MINIMUM_TIMEOUT_MILLIS = 1_000;
    private static final int MAXIMUM_TIMEOUT_MILLIS = 3_600_000;

    private final ClamAvProperties properties;
    private final LegacyDeploymentConfigResolver legacyDeploymentConfigResolver;
    private final ConfigValueProvider configValueProvider;
    private final RuntimeConfigCache runtimeConfigCache;

    /**
     * 创建 ClamAV 运行时配置读取器。
     *
     * @param properties 环境配置默认值
     */
    public ClamAvRuntimeConfig(
            ClamAvProperties properties,
            LegacyDeploymentConfigResolver legacyDeploymentConfigResolver,
            ConfigValueProvider configValueProvider,
            RuntimeConfigCache runtimeConfigCache
    ) {
        this.properties = properties;
        this.legacyDeploymentConfigResolver = legacyDeploymentConfigResolver;
        this.configValueProvider = configValueProvider;
        this.runtimeConfigCache = runtimeConfigCache;
    }

    /**
     * 创建不接入配置中心的运行时配置实例，仅用于验证部署默认值和兼容旧键。
     *
     * @param properties 环境配置默认值
     * @param legacyDeploymentConfigResolver 部署环境变量与旧键解析器
     * @return 只依赖部署配置的运行时配置实例
     */
    static ClamAvRuntimeConfig withoutConfigCenter(
            ClamAvProperties properties,
            LegacyDeploymentConfigResolver legacyDeploymentConfigResolver
    ) {
        return new ClamAvRuntimeConfig(properties, legacyDeploymentConfigResolver, null, null);
    }

    /**
     * 判断是否启用文件安全扫描。
     *
     * @return 是否启用扫描
     */
    public boolean isEnabled() {
        boolean deploymentEnabled = legacyDeploymentConfigResolver.booleanValue(
                "OMNINEST_CLAMAV_ENABLED",
                ENABLED,
                properties.isEnabled(),
                true
        );
        return nonDefaultConfiguredValue(ENABLED, "security.clamav.enabled", CATALOG_DEFAULT_ENABLED)
                .map(value -> parseBoolean(value, deploymentEnabled))
                .orElse(deploymentEnabled);
    }

    /**
     * 获取 clamd 主机地址。
     *
     * @return clamd 主机地址
     */
    public String host() {
        String deploymentHost = legacyDeploymentConfigResolver.stringValue(
                "OMNINEST_CLAMAV_HOST",
                HOST,
                properties.getHost(),
                CATALOG_DEFAULT_HOST
        );
        return nonDefaultConfiguredValue(HOST, "security.clamav.host", CATALOG_DEFAULT_HOST)
                .orElse(deploymentHost);
    }

    /**
     * 获取 clamd TCP 端口。
     *
     * @return clamd TCP 端口
     */
    public int port() {
        return nonDefaultConfiguredValue(PORT, "security.clamav.port", CATALOG_DEFAULT_PORT)
                .map(value -> parseInt(value, -1))
                .filter(value -> value >= 1 && value <= 65_535)
                .orElse(Math.clamp(properties.getPort(), 1, 65_535));
    }

    /**
     * 获取单文件扫描时限。配置中心热值优先，越界或非法值回落部署默认值。
     *
     * @return 单文件扫描时限
     */
    public Duration timeout() {
        int deploymentTimeout = (int) Math.clamp(
                properties.getTimeout().toMillis(),
                MINIMUM_TIMEOUT_MILLIS,
                MAXIMUM_TIMEOUT_MILLIS
        );
        return nonDefaultConfiguredValue(
                        TIMEOUT_MILLIS, "security.clamav.timeout-millis", CATALOG_DEFAULT_TIMEOUT_MILLIS)
                .map(value -> parseInt(value, -1))
                .filter(value -> value >= MINIMUM_TIMEOUT_MILLIS && value <= MAXIMUM_TIMEOUT_MILLIS)
                .map(Duration::ofMillis)
                .orElse(Duration.ofMillis(deploymentTimeout));
    }

    /**
     * 过滤掉 V002 目录预置的未修改默认值，防止 Docker Compose 等显式环境变量被默认行静默覆盖。
     */
    private Optional<String> nonDefaultConfiguredValue(String key, String legacyKey, String catalogDefault) {
        if (configValueProvider == null) {
            return compatibilityValue(legacyKey);
        }
        return lookupCachedOrLoad(key)
                .map(String::trim)
                .filter(value -> !value.isEmpty() && !value.equalsIgnoreCase(catalogDefault))
                .or(() -> lookupCachedOrLoad(legacyKey)
                        .map(String::trim)
                        .filter(value -> !value.isEmpty() && !value.equalsIgnoreCase(catalogDefault)));
    }

    private Optional<String> lookupCachedOrLoad(String key) {
        Optional<String> cached = runtimeConfigCache == null
                ? Optional.empty()
                : runtimeConfigCache.get(key);
        if (cached.isPresent()) {
            return cached;
        }
        Optional<String> loaded = configValueProvider.findByKey(key);
        if (loaded.isPresent() && runtimeConfigCache != null && !configValueProvider.isSensitive(key)) {
            runtimeConfigCache.put(key, loaded.get());
        }
        return loaded;
    }

    private Optional<String> compatibilityValue(String legacyKey) {
        return switch (legacyKey) {
            case "security.clamav.enabled" -> Optional.of(Boolean.toString(
                    legacyDeploymentConfigResolver.booleanValue(
                            "OMNINEST_CLAMAV_ENABLED",
                            legacyKey,
                            properties.isEnabled(),
                            true
                    )
            ));
            case "security.clamav.host" -> Optional.of(legacyDeploymentConfigResolver.stringValue(
                    "OMNINEST_CLAMAV_HOST",
                    legacyKey,
                    properties.getHost(),
                    "localhost"
            ));
            case "security.clamav.port" -> Optional.of(Integer.toString(
                    legacyDeploymentConfigResolver.integerValue(
                            "OMNINEST_CLAMAV_PORT",
                            legacyKey,
                            properties.getPort(),
                            3310,
                            1,
                            65_535
                    )
            ));
            case "security.clamav.timeout-millis" -> Optional.of(Integer.toString(
                    legacyDeploymentConfigResolver.integerValue(
                            "OMNINEST_CLAMAV_TIMEOUT_MILLIS",
                            legacyKey,
                            (int) Math.clamp(
                                    properties.getTimeout().toMillis(),
                                    MINIMUM_TIMEOUT_MILLIS,
                                    MAXIMUM_TIMEOUT_MILLIS
                            ),
                            10_000,
                            MINIMUM_TIMEOUT_MILLIS,
                            MAXIMUM_TIMEOUT_MILLIS
                    )
            ));
            default -> Optional.empty();
        };
    }

    private boolean parseBoolean(String value, boolean fallback) {
        if (value == null) {
            return fallback;
        }
        if ("true".equalsIgnoreCase(value.trim()) || "1".equals(value.trim())) {
            return true;
        }
        if ("false".equalsIgnoreCase(value.trim()) || "0".equals(value.trim())) {
            return false;
        }
        return fallback;
    }

    private int parseInt(String value, int fallback) {
        try {
            return Integer.parseInt(value.trim());
        } catch (RuntimeException exception) {
            return fallback;
        }
    }
}
