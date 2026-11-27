package com.omninest.common.config;

import java.util.Optional;

/**
 * 配置值提供者函数式接口。
 * 将配置读取抽象化，使 BaseRuntimeConfigService 不依赖具体的存储实现。
 *
 * @author OmniNest
 */
@FunctionalInterface
public interface ConfigValueProvider {

    /**
     * 根据配置键获取配置值。
     *
     * @param key 配置键
     * @return 配置值，不存在时返回 empty
     */
    Optional<String> findByKey(String key);

    /**
     * 判断指定配置键是否属于敏感凭据（例如密码或第三方密钥）。
     *
     * <p>敏感配置禁止在解密后写入公共运行时明文缓存；默认返回 {@code false}，
     * 保持函数式接口契约与既有测试桩兼容。</p>
     *
     * @param key 配置键
     * @return 为敏感配置时返回 {@code true}
     */
    default boolean isSensitive(String key) {
        return false;
    }
}
