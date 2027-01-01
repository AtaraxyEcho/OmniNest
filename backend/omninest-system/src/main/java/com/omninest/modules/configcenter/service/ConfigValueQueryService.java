package com.omninest.modules.configcenter.service;

import com.omninest.common.config.ConfigValueProvider;
import com.omninest.common.config.RuntimeConfigCache;
import com.omninest.common.security.CredentialCipher;
import com.omninest.modules.configcenter.domain.ConfigDefinition;
import com.omninest.modules.configcenter.domain.ConfigDefinitionCatalog;
import com.omninest.modules.configcenter.domain.ConfigEntry;
import com.omninest.modules.configcenter.repository.ConfigEntryRepository;
import java.util.Locale;
import java.util.Optional;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

/**
 * 配置值查询服务，向其他模块提供不暴露配置实体和仓储的只读端口。
 *
 * @author OmniNest
 */
@Service
public class ConfigValueQueryService implements ConfigValueProvider {

    /** 敏感配置密文使用独立缓存命名空间，避免滚动升级时与旧版明文缓存键互相污染导致解密报错。 */
    private static final String CIPHER_CACHE_PREFIX = "cipher:";

    private final ConfigEntryRepository configEntryRepository;
    private final CredentialCipher credentialCipher;
    private final RuntimeConfigCache runtimeConfigCache;
    /** 记录从数据库动态发现的非目录敏感键，防止外层服务把已解密明文回写进 Redis。 */
    private final Set<String> discoveredSensitiveKeys = ConcurrentHashMap.newKeySet();

    public ConfigValueQueryService(
            ConfigEntryRepository configEntryRepository,
            CredentialCipher credentialCipher
    ) {
        this(configEntryRepository, credentialCipher, null);
    }

    @Autowired
    public ConfigValueQueryService(
            ConfigEntryRepository configEntryRepository,
            CredentialCipher credentialCipher,
            RuntimeConfigCache runtimeConfigCache
    ) {
        this.configEntryRepository = configEntryRepository;
        this.credentialCipher = credentialCipher;
        this.runtimeConfigCache = runtimeConfigCache;
    }

    @Override
    public boolean isSensitive(String key) {
        if (key == null || key.isBlank()) {
            return false;
        }
        if (discoveredSensitiveKeys.contains(key)) {
            return true;
        }
        Optional<ConfigDefinition> definition = ConfigDefinitionCatalog.find(key);
        if (definition.isPresent()) {
            return definition.get().sensitive();
        }
        // 兼容历史隐藏敏感键（含 .private-key 等），避免未在当前目录中的凭据键被误写入明文缓存。
        String lower = key.toLowerCase(Locale.ROOT);
        return lower.endsWith(".password")
                || lower.endsWith(".secret")
                || lower.endsWith(".api-key")
                || lower.endsWith(".access-token")
                || lower.endsWith(".private-key");
    }

    /**
     * 按配置键查询配置值。
     *
     * <p>敏感配置仅在独立密文命名空间缓存原始密文，读出后再于本进程内存解密，
     * 防止明文凭据进入 Redis 或与旧版明文键冲突。</p>
     *
     * @param key 配置键
     * @return 配置值，不存在时返回空
     */
    @Override
    public Optional<String> findByKey(String key) {
        boolean sensitive = isSensitive(key);
        String cipherCacheKey = CIPHER_CACHE_PREFIX + key;
        if (sensitive && runtimeConfigCache != null) {
            Optional<String> cachedCiphertext = runtimeConfigCache.get(cipherCacheKey);
            if (cachedCiphertext.isPresent()) {
                try {
                    return Optional.ofNullable(decryptIfNeeded(cachedCiphertext.get(), true));
                } catch (RuntimeException ignored) {
                    // 缓存密文损坏或格式过旧时驱逐缓存并回源数据库重读一次。
                    runtimeConfigCache.evict(cipherCacheKey);
                }
            }
        }
        Optional<ConfigEntry> entryOptional = configEntryRepository.findByConfigKey(key);
        if (entryOptional.isEmpty()) {
            return Optional.empty();
        }
        ConfigEntry entry = entryOptional.get();
        String rawValue = entry.getConfigValue();
        boolean entrySensitive = sensitive || entry.isSensitive();
        if (entry.isSensitive()) {
            discoveredSensitiveKeys.add(key);
        }
        if (entrySensitive && runtimeConfigCache != null && rawValue != null) {
            runtimeConfigCache.put(cipherCacheKey, rawValue);
        }
        return Optional.ofNullable(decryptIfNeeded(rawValue, entrySensitive));
    }

    private String decryptIfNeeded(String value, boolean sensitive) {
        if (!sensitive || value == null || value.isBlank()) {
            return value;
        }
        return credentialCipher.decrypt(value);
    }
}
