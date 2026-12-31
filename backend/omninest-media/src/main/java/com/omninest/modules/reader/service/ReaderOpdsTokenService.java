package com.omninest.modules.reader.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.security.OpdsTokenAuthenticator;
import com.omninest.common.security.Permissions;
import com.omninest.common.user.UserAccountDetails;
import com.omninest.common.user.UserAccountQuery;
import com.omninest.modules.reader.domain.ReaderOpdsToken;
import com.omninest.modules.reader.dto.ReaderOpdsDtos.CreateOpdsTokenRequest;
import com.omninest.modules.reader.dto.ReaderOpdsDtos.CreateOpdsTokenResponse;
import com.omninest.modules.reader.dto.ReaderOpdsDtos.ReaderOpdsOverviewDto;
import com.omninest.modules.reader.dto.ReaderOpdsDtos.ReaderOpdsTokenDto;
import com.omninest.modules.reader.repository.ReaderOpdsTokenRepository;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.HexFormat;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * OPDS 独立作用域应用令牌管理与认证服务。
 *
 * <p>每个令牌以 256-bit 随机熵生成（格式 {@code on_opds_<base64url>}），
 * 数据库仅保存 16 字符前缀与 SHA-256 摘要，认证采用恒定时间比对，
 * 并仅在距离上次使用超过 5 分钟时更新 {@code last_used_at} 避免翻页高频写库。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class ReaderOpdsTokenService implements OpdsTokenAuthenticator {

    public static final String TOKEN_SCHEME_PREFIX = "on_opds_";
    private static final int PREFIX_LENGTH = 16;
    private static final int MAX_ACTIVE_TOKENS_PER_USER = 20;
    private static final Duration LAST_USED_UPDATE_INTERVAL = Duration.ofMinutes(5);
    private static final SecureRandom SECURE_RANDOM = new SecureRandom();

    private final ReaderOpdsTokenRepository tokenRepository;
    private final ReaderRuntimeConfigService runtimeConfigService;
    private final UserAccountQuery userAccountQuery;

    @Override
    public boolean isOpdsEnabled() {
        return runtimeConfigService.opdsEnabled();
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public Optional<OpdsPrincipal> authenticate(String username, String rawToken) {
        if (!runtimeConfigService.opdsEnabled()
                || username == null || username.isBlank()
                || rawToken == null || !rawToken.startsWith(TOKEN_SCHEME_PREFIX)
                || rawToken.length() < PREFIX_LENGTH + 8) {
            return Optional.empty();
        }
        Optional<UUID> userIdOpt = userAccountQuery.findActiveUserIdByUsername(username.trim());
        if (userIdOpt.isEmpty()) {
            return Optional.empty();
        }
        UUID userId = userIdOpt.get();
        // 实时校验角色权限是否仍含 media:read，防止管理员撤权后旧 OPDS 令牌继续访问书库。
        Optional<UserAccountDetails> detailsOpt = userAccountQuery.findDetailsById(userId);
        if (detailsOpt.isEmpty() || !detailsOpt.get().permissions().contains(Permissions.MEDIA_READ)) {
            return Optional.empty();
        }
        String prefix = rawToken.substring(0, PREFIX_LENGTH);
        byte[] presentedHash = sha256Hex(rawToken).getBytes(StandardCharsets.UTF_8);
        Instant now = Instant.now();

        List<ReaderOpdsToken> candidates = tokenRepository
                .findByOwnerUserIdAndTokenPrefixAndRevokedAtIsNull(userId, prefix);
        for (ReaderOpdsToken candidate : candidates) {
            if (candidate.getExpiresAt() != null && candidate.getExpiresAt().isBefore(now)) {
                continue;
            }
            byte[] storedHash = candidate.getTokenHash().getBytes(StandardCharsets.UTF_8);
            if (MessageDigest.isEqual(presentedHash, storedHash)) {
                if (candidate.getLastUsedAt() == null
                        || Duration.between(candidate.getLastUsedAt(), now).compareTo(LAST_USED_UPDATE_INTERVAL) >= 0) {
                    candidate.setLastUsedAt(now);
                    tokenRepository.save(candidate);
                }
                return Optional.of(new OpdsPrincipal(userId, username.trim(), candidate.getId()));
            }
        }
        return Optional.empty();
    }

    @Transactional(readOnly = true)
    public ReaderOpdsOverviewDto getOverview(UUID ownerUserId) {
        List<ReaderOpdsTokenDto> tokens = tokenRepository
                .findByOwnerUserIdAndRevokedAtIsNullOrderByCreatedAtDesc(ownerUserId)
                .stream()
                .map(this::toDto)
                .toList();
        return new ReaderOpdsOverviewDto(
                runtimeConfigService.opdsEnabled(),
                runtimeConfigService.opdsPageSize(),
                "/api/v1/reader/opds/v1.2",
                "/api/v1/reader/opds/v2",
                tokens
        );
    }

    @Transactional(rollbackFor = Exception.class)
    public CreateOpdsTokenResponse createToken(UUID ownerUserId, CreateOpdsTokenRequest request) {
        if (request == null || request.label() == null || request.label().trim().isEmpty()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "令牌名称不能为空");
        }
        List<ReaderOpdsToken> active = tokenRepository
                .findByOwnerUserIdAndRevokedAtIsNullOrderByCreatedAtDesc(ownerUserId);
        if (active.size() >= MAX_ACTIVE_TOKENS_PER_USER) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "有效 OPDS 令牌数量已达上限（20 个）");
        }
        String rawToken = generateRawToken();
        ReaderOpdsToken entity = new ReaderOpdsToken();
        entity.setOwnerUserId(ownerUserId);
        entity.setLabel(request.label().trim());
        entity.setTokenPrefix(rawToken.substring(0, PREFIX_LENGTH));
        entity.setTokenHash(sha256Hex(rawToken));
        if (request.expiresInDays() != null && request.expiresInDays() > 0) {
            entity.setExpiresAt(Instant.now().plus(Duration.ofDays(request.expiresInDays())));
        }
        ReaderOpdsToken saved = tokenRepository.save(entity);
        log.info("创建 OPDS 应用令牌: userId={}, tokenId={}, prefix={}",
                ownerUserId, saved.getId(), saved.getTokenPrefix());
        return new CreateOpdsTokenResponse(toDto(saved), rawToken);
    }

    @Transactional(rollbackFor = Exception.class)
    public void revokeToken(UUID ownerUserId, UUID tokenId) {
        ReaderOpdsToken token = tokenRepository.findByIdAndOwnerUserId(tokenId, ownerUserId)
                .orElseThrow(() -> new BusinessException(ErrorCode.NOT_FOUND, "OPDS 令牌不存在"));
        if (token.getRevokedAt() == null) {
            token.setRevokedAt(Instant.now());
            tokenRepository.save(token);
            log.info("吊销 OPDS 应用令牌: userId={}, tokenId={}", ownerUserId, tokenId);
        }
    }

    private ReaderOpdsTokenDto toDto(ReaderOpdsToken entity) {
        return new ReaderOpdsTokenDto(
                entity.getId(),
                entity.getLabel(),
                entity.getTokenPrefix(),
                entity.getLastUsedAt(),
                entity.getExpiresAt(),
                entity.getCreatedAt()
        );
    }

    private static String generateRawToken() {
        byte[] randomBytes = new byte[32];
        SECURE_RANDOM.nextBytes(randomBytes);
        return TOKEN_SCHEME_PREFIX + Base64.getUrlEncoder().withoutPadding().encodeToString(randomBytes);
    }

    static String sha256Hex(String raw) {
        try {
            MessageDigest md = MessageDigest.getInstance("SHA-256");
            byte[] digest = md.digest(raw.getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(digest);
        } catch (NoSuchAlgorithmException exception) {
            throw new IllegalStateException("SHA-256 不可用", exception);
        }
    }
}
