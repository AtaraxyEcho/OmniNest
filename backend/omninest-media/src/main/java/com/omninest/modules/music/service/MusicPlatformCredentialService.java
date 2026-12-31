package com.omninest.modules.music.service;

import com.omninest.common.cache.ReadThroughCache;
import com.omninest.common.security.CredentialCipher;
import com.omninest.modules.integration.service.IntegrationAccountData;
import com.omninest.modules.integration.service.IntegrationAccountService;
import com.omninest.modules.music.dto.OnlineMusicDtos.PlatformUserInfo;
import com.omninest.modules.music.service.platform.MusicPlatform;
import com.omninest.modules.music.service.platform.MusicPlatformCredential;
import java.time.Duration;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/**
 * 管理音乐平台用户凭据的加密持久化和 Redis 短期缓存。
 *
 * <p>Redis 中仅缓存经 {@link CredentialCipher} 加密后的密文信封，绝不以明文存放三方平台 Cookie。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Service
public class MusicPlatformCredentialService {
    private static final String INTEGRATION_TYPE = "MUSIC";
    private static final String COOKIE_KEY = "cookie";
    private static final String VIP_KEY = "vip";
    private static final Duration CACHE_TTL = Duration.ofMinutes(15);
    private static final String CACHE_PREFIX = "omninest:integration:music:";
    private static final String CACHE_AAD_PREFIX = "music-platform-cookie:";

    private final IntegrationAccountService integrationAccountService;
    private final ReadThroughCache readThroughCache;
    private final CredentialCipher credentialCipher;

    @Autowired
    public MusicPlatformCredentialService(
            IntegrationAccountService integrationAccountService,
            ReadThroughCache readThroughCache,
            CredentialCipher credentialCipher
    ) {
        this.integrationAccountService = integrationAccountService;
        this.readThroughCache = readThroughCache;
        this.credentialCipher = credentialCipher;
    }

    /** 兼容既有单测的 2 参构造器。 */
    MusicPlatformCredentialService(
            IntegrationAccountService integrationAccountService,
            ReadThroughCache readThroughCache
    ) {
        this(integrationAccountService, readThroughCache, null);
    }

    /**
     * 查询用户的平台凭据。
     *
     * @param ownerUserId 所属用户 ID
     * @param platform 平台
     * @return 用户级凭据
     */
    public Optional<MusicPlatformCredential> find(UUID ownerUserId, MusicPlatform platform) {
        String cacheKey = cacheKey(ownerUserId, platform);
        String aad = cacheAad(ownerUserId, platform);
        MusicPlatformCredential cached = readThroughCache.getOrLoad(
                cacheKey,
                CACHE_TTL,
                () -> integrationAccountService
                        .find(ownerUserId, INTEGRATION_TYPE, platform.apiValue())
                        .map(data -> toCredential(platform, data))
                        .map(plain -> encryptForCache(plain, aad))
                        .orElse(null),
                MusicPlatformCredential.class
        );
        return Optional.ofNullable(cached).map(entry -> decryptFromCache(entry, aad));
    }

    /**
     * 保存用户的平台凭据。
     *
     * @param ownerUserId 所属用户 ID
     * @param platform 平台
     * @param cookie 平台 Cookie
     * @param userInfo 平台用户信息
     */
    public void save(
            UUID ownerUserId,
            MusicPlatform platform,
            String cookie,
            PlatformUserInfo userInfo
    ) {
        IntegrationAccountData account = integrationAccountService.save(
                ownerUserId,
                INTEGRATION_TYPE,
                platform.apiValue(),
                userInfo.userId(),
                userInfo.nickname(),
                userInfo.avatarUrl(),
                Map.of(
                        COOKIE_KEY, cookie,
                        VIP_KEY, Boolean.toString(userInfo.vip())
                )
        );
        MusicPlatformCredential credential = new MusicPlatformCredential(
                cookie,
                userInfo.userId(),
                userInfo,
                account.lastVerifiedAt()
        );
        MusicPlatformCredential encrypted = encryptForCache(credential, cacheAad(ownerUserId, platform));
        runAfterCommitOrNow(() -> {
            cache(cacheKey(ownerUserId, platform), encrypted);
            evictLibrary(ownerUserId, platform);
        });
    }

    /**
     * 清除用户的平台连接。
     *
     * @param ownerUserId 所属用户 ID
     * @param platform 平台
     */
    public void clear(UUID ownerUserId, MusicPlatform platform) {
        integrationAccountService.delete(ownerUserId, INTEGRATION_TYPE, platform.apiValue());
        runAfterCommitOrNow(() -> {
            invalidate(cacheKey(ownerUserId, platform), ownerUserId, platform);
            evictLibrary(ownerUserId, platform);
        });
    }

    private MusicPlatformCredential encryptForCache(MusicPlatformCredential plain, String aad) {
        if (credentialCipher == null || plain == null || plain.cookie() == null || plain.cookie().isBlank()) {
            return plain;
        }
        return new MusicPlatformCredential(
                credentialCipher.encrypt(plain.cookie(), aad),
                plain.externalUserId(),
                plain.userInfo(),
                plain.lastVerifiedAt()
        );
    }

    private MusicPlatformCredential decryptFromCache(MusicPlatformCredential entry, String aad) {
        if (credentialCipher == null || entry == null || entry.cookie() == null || entry.cookie().isBlank()) {
            return entry;
        }
        return new MusicPlatformCredential(
                credentialCipher.decrypt(entry.cookie(), aad),
                entry.externalUserId(),
                entry.userInfo(),
                entry.lastVerifiedAt()
        );
    }

    private static String cacheAad(UUID ownerUserId, MusicPlatform platform) {
        return CACHE_AAD_PREFIX + ownerUserId + ":" + platform.apiValue();
    }

    private static void runAfterCommitOrNow(Runnable action) {
        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
            action.run();
            return;
        }
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCommit() {
                action.run();
            }
        });
    }

    /**
     * 凭据换绑或解绑后清理该用户在当前平台的只读回源缓存：歌单、歌单曲目、喜欢列表和
     * 当日推荐都按用户归属，不清会让新账号在 TTL 内看到上一账号的内容。
     */
    private void evictLibrary(UUID ownerUserId, MusicPlatform platform) {
        try {
            MusicPlatformLibraryCache.evict(readThroughCache, ownerUserId, platform);
        } catch (RuntimeException exception) {
            log.warn(
                    "清理音乐平台账号内容缓存失败: userId={}, platform={}",
                    ownerUserId,
                    platform.apiValue()
            );
        }
    }

    private void cache(String cacheKey, MusicPlatformCredential credential) {
        try {
            readThroughCache.invalidate(cacheKey);
            readThroughCache.getOrLoad(
                    cacheKey,
                    CACHE_TTL,
                    () -> credential,
                    MusicPlatformCredential.class
            );
        } catch (RuntimeException exception) {
            log.warn("刷新音乐平台凭据缓存失败: key={}", cacheKey);
        }
    }

    private MusicPlatformCredential toCredential(MusicPlatform platform, IntegrationAccountData data) {
        PlatformUserInfo userInfo = new PlatformUserInfo(
                platform.apiValue(),
                valueOrEmpty(data.externalUserId()),
                valueOrEmpty(data.displayName()),
                valueOrEmpty(data.avatarUrl()),
                Boolean.parseBoolean(data.credentials().getOrDefault(VIP_KEY, "false"))
        );
        return new MusicPlatformCredential(
                data.credentials().getOrDefault(COOKIE_KEY, ""),
                valueOrEmpty(data.externalUserId()),
                userInfo,
                data.lastVerifiedAt()
        );
    }

    private void invalidate(String cacheKey, UUID ownerUserId, MusicPlatform platform) {
        try {
            readThroughCache.invalidate(cacheKey);
        } catch (RuntimeException exception) {
            log.warn("清理音乐平台凭据缓存失败: userId={}, platform={}", ownerUserId, platform.apiValue());
        }
    }

    private String cacheKey(UUID ownerUserId, MusicPlatform platform) {
        return CACHE_PREFIX + ownerUserId + ":" + platform.apiValue() + ":account";
    }

    private String valueOrEmpty(String value) {
        return value == null ? "" : value;
    }
}
