package com.omninest.modules.integration.service;

import com.omninest.common.json.JsonSupport;
import com.omninest.common.security.CredentialCipher;
import com.omninest.modules.integration.domain.IntegrationAccount;
import com.omninest.modules.integration.repository.IntegrationAccountRepository;
import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.dao.OptimisticLockingFailureException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;
import tools.jackson.core.type.TypeReference;

/**
 * 管理用户外部集成账号及其加密凭据。
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class IntegrationAccountService {
    private static final String ACTIVE_STATUS = "ACTIVE";

    /**
     * 乐观锁冲突最大重试次数：QR 登录与并发拉取用户信息可能同时写同一账号。
     */
    private static final int SAVE_MAX_ATTEMPTS = 3;

    private final IntegrationAccountRepository accountRepository;
    private final CredentialCipher credentialCipher;
    private final PlatformTransactionManager transactionManager;

    /**
     * 查询并解密用户的集成账号。
     *
     * @param ownerUserId 所属用户 ID
     * @param integrationType 集成类型
     * @param provider 提供者
     * @return 账号数据
     */
    @Transactional(readOnly = true)
    public Optional<IntegrationAccountData> find(
            UUID ownerUserId,
            String integrationType,
            String provider
    ) {
        return accountRepository.findByOwnerUserIdAndIntegrationTypeAndProvider(
                        ownerUserId,
                        normalize(integrationType),
                        normalize(provider)
                )
                .map(this::toData);
    }

    /**
     * 创建或更新外部集成账号。
     *
     * <p>并发写同一账号时乐观锁可能冲突（如 QR 登录与 likedTracks 同时刷新
     * 用户信息），此处按新版本重读重试，而不是把冲突抛给调用方。
     *
     * @param ownerUserId 所属用户 ID
     * @param integrationType 集成类型
     * @param provider 提供者
     * @param externalUserId 外部用户 ID
     * @param displayName 显示名称
     * @param avatarUrl 头像地址
     * @param credentials 明文凭据
     * @return 保存后的账号数据
     */
    public IntegrationAccountData save(
            UUID ownerUserId,
            String integrationType,
            String provider,
            String externalUserId,
            String displayName,
            String avatarUrl,
            Map<String, String> credentials
    ) {
        // 使用 REQUIRES_NEW 隔离每次重试尝试，避免唯一键或乐观锁冲突把外层事务污染为 rollback-only。
        TransactionTemplate transactionTemplate = new TransactionTemplate(transactionManager);
        transactionTemplate.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
        RuntimeException lastConflict = null;
        for (int attempt = 1; attempt <= SAVE_MAX_ATTEMPTS; attempt++) {
            try {
                IntegrationAccountData saved = transactionTemplate.execute(
                        status -> saveInTransaction(
                                ownerUserId,
                                integrationType,
                                provider,
                                externalUserId,
                                displayName,
                                avatarUrl,
                                credentials
                        )
                );
                if (saved != null) {
                    return saved;
                }
            } catch (OptimisticLockingFailureException | DataIntegrityViolationException conflict) {
                // 首次并发绑定可能触发唯一键冲突，更新并发可能触发乐观锁冲突，统一重读重试。
                lastConflict = conflict;
                log.warn(
                        "集成账号并发写入冲突，准备重试: ownerUserId={}, provider={}, attempt={}",
                        ownerUserId,
                        provider,
                        attempt
                );
            }
        }
        throw lastConflict != null
                ? lastConflict
                : new IllegalStateException("集成账号保存未返回结果");
    }

    private IntegrationAccountData saveInTransaction(
            UUID ownerUserId,
            String integrationType,
            String provider,
            String externalUserId,
            String displayName,
            String avatarUrl,
            Map<String, String> credentials
    ) {
        String normalizedType = normalize(integrationType);
        String normalizedProvider = normalize(provider);
        IntegrationAccount account = accountRepository
                .findByOwnerUserIdAndIntegrationTypeAndProvider(ownerUserId, normalizedType, normalizedProvider)
                .orElseGet(IntegrationAccount::new);
        account.setOwnerUserId(ownerUserId);
        account.setIntegrationType(normalizedType);
        account.setProvider(normalizedProvider);
        account.setExternalUserId(externalUserId);
        account.setDisplayName(displayName);
        account.setAvatarUrl(avatarUrl);
        account.setEncryptedCredentials(
                credentialCipher.encrypt(JsonSupport.toJson(credentials == null ? Map.of() : credentials))
        );
        account.setCredentialKeyVersion(credentialCipher.currentKeyVersion());
        account.setStatus(ACTIVE_STATUS);
        account.setLastVerifiedAt(Instant.now());
        return toData(accountRepository.saveAndFlush(account));
    }

    /**
     * 删除用户的外部集成账号。
     *
     * @param ownerUserId 所属用户 ID
     * @param integrationType 集成类型
     * @param provider 提供者
     */
    @Transactional(rollbackFor = Exception.class)
    public void delete(UUID ownerUserId, String integrationType, String provider) {
        accountRepository.findByOwnerUserIdAndIntegrationTypeAndProvider(
                        ownerUserId,
                        normalize(integrationType),
                        normalize(provider)
                )
                .ifPresent(accountRepository::delete);
    }

    private IntegrationAccountData toData(IntegrationAccount account) {
        String plaintext = credentialCipher.decrypt(account.getEncryptedCredentials());
        Map<String, String> parsed = JsonSupport.fromJson(
                plaintext,
                new TypeReference<Map<String, String>>() {
                }
        );
        Map<String, String> safeCredentials = new LinkedHashMap<>();
        if (parsed != null) {
            for (Map.Entry<String, String> entry : parsed.entrySet()) {
                if (entry.getKey() != null && entry.getValue() != null) {
                    safeCredentials.put(entry.getKey(), entry.getValue());
                }
            }
        }
        return new IntegrationAccountData(
                account.getId(),
                account.getOwnerUserId(),
                account.getIntegrationType(),
                account.getProvider(),
                account.getExternalUserId(),
                account.getDisplayName(),
                account.getAvatarUrl(),
                Map.copyOf(safeCredentials),
                account.getStatus(),
                account.getLastVerifiedAt()
        );
    }

    private String normalize(String value) {
        return value == null ? "" : value.trim().toUpperCase(Locale.ROOT);
    }
}
