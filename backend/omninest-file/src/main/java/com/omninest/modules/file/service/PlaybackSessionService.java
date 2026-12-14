package com.omninest.modules.file.service;

import com.github.benmanes.caffeine.cache.Cache;
import com.github.benmanes.caffeine.cache.Caffeine;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.playback.PlaybackSessionRecord;
import com.omninest.common.playback.PlaybackSessionStore;
import com.omninest.common.security.HkdfSha256;
import com.omninest.common.security.Permissions;
import com.omninest.common.security.SessionRevocationChecker;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.Collection;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.TimeUnit;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

/**
 * 解耦式滑动播放会话管理服务。
 *
 * <p>播放 URL 携带轻量不透明会话令牌（{@code ps1.<sessionId>.<sig>}），会话记录存储于 Redis：
 * 初始 TTL 60 分钟、总寿命硬上限 12 小时；客户端携带 JWT 心跳每 10 分钟续期一次且 URL 全程不变，
 * 避免播放器热替换地址引起卡顿。每次数据面 Range 校验与心跳都会校验登录会话撤销状态与权限变更时间戳，
 * 确保退出登录、踢出设备或角色降权在秒级内切断播放会话。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Service
public class PlaybackSessionService {

    public static final String RESOURCE_VIDEO_ITEM = "VIDEO_ITEM";
    public static final String RESOURCE_EXTERNAL_FILE = "EXTERNAL_FILE";
    public static final String RESOURCE_FILE_NODE = "FILE_NODE";

    private static final String TOKEN_PREFIX = "ps1.";
    private static final String HMAC_ALGORITHM = "HmacSHA256";
    private static final String KEY_INFO = "omninest-playback-session-v1";
    private static final int SESSION_ID_BYTES = 18;
    private static final long LOCAL_CACHE_SECONDS = 30L;
    private static final long LOCAL_CACHE_MAX_SIZE = 4096L;
    private static final Base64.Encoder BASE64_ENCODER = Base64.getUrlEncoder().withoutPadding();
    private static final Base64.Decoder BASE64_DECODER = Base64.getUrlDecoder();

    private final PlaybackSessionStore sessionStore;
    private final SessionRevocationChecker sessionRevocationChecker;
    private final SecretKeySpec signingKey;
    private final Duration slidingTtl;
    private final Duration maxLifetime;
    private final SecureRandom secureRandom = new SecureRandom();
    private final Cache<String, PlaybackSessionRecord> localMetadataCache = Caffeine.newBuilder()
            .maximumSize(LOCAL_CACHE_MAX_SIZE)
            .expireAfterWrite(LOCAL_CACHE_SECONDS, TimeUnit.SECONDS)
            .build();

    public PlaybackSessionService(
            PlaybackSessionStore sessionStore,
            SessionRevocationChecker sessionRevocationChecker,
            @Value("${omninest.security.jwt-secret}") String secret,
            @Value("${omninest.playback-session.sliding-ttl-minutes:60}") long slidingTtlMinutes,
            @Value("${omninest.playback-session.max-lifetime-hours:12}") long maxLifetimeHours
    ) {
        if (secret == null || secret.isBlank()) {
            throw new IllegalStateException("播放会话签名密钥不能为空");
        }
        this.sessionStore = sessionStore;
        this.sessionRevocationChecker = sessionRevocationChecker;
        this.slidingTtl = Duration.ofMinutes(Math.max(5L, slidingTtlMinutes));
        this.maxLifetime = Duration.ofHours(Math.max(1L, maxLifetimeHours));
        this.signingKey = new SecretKeySpec(
                HkdfSha256.deriveKey(
                        secret.getBytes(StandardCharsets.UTF_8),
                        HkdfSha256.defaultSalt(),
                        KEY_INFO,
                        32
                ),
                HMAC_ALGORITHM
        );
    }

    /**
     * 判断令牌字符串是否属于滑动播放会话令牌。
     *
     * @param token 原始令牌
     * @return 为滑动会话令牌时返回 true
     */
    public boolean isPlaybackSessionToken(String token) {
        return token != null && token.startsWith(TOKEN_PREFIX);
    }

    /**
     * 尝试创建滑动播放会话；Redis 不可用时返回空以便调用方平滑降级到无状态 2h 令牌。
     *
     * @param userId 请求用户 ID
     * @param authSessionId 登录态 JWT 的 sid（可为空）
     * @param resourceType 资源类型（{@code VIDEO_ITEM} / {@code EXTERNAL_FILE} / {@code FILE_NODE}）
     * @param resourceId 资源标识（视频 ID / 账户 ID / 文件节点 ID）
     * @param resourceSubPath 附加子路径（外部直览文件相对路径，可为空）
     * @return 已创建的会话与令牌，Redis 故障时返回空
     */
    public Optional<IssuedPlaybackSession> tryCreateSession(
            UUID userId,
            UUID authSessionId,
            String resourceType,
            UUID resourceId,
            String resourceSubPath
    ) {
        String sessionId = generateSessionId();
        Instant now = Instant.now();
        Instant expiresAt = now.plus(slidingTtl);
        Instant maxExpiresAt = now.plus(maxLifetime);
        PlaybackSessionRecord record = new PlaybackSessionRecord(
                sessionId,
                userId,
                authSessionId,
                now,
                resourceType,
                resourceId,
                resourceSubPath,
                false,
                expiresAt,
                maxExpiresAt
        );
        try {
            sessionStore.save(record);
            localMetadataCache.put(sessionId, record);
            String token = buildToken(sessionId);
            return Optional.of(new IssuedPlaybackSession(sessionId, token, expiresAt, maxExpiresAt));
        } catch (RuntimeException exception) {
            log.warn("创建 Redis 滑动播放会话失败，将回退到无状态短期令牌: resourceType={}, resourceId={}, message={}",
                    resourceType, resourceId, exception.getMessage());
            return Optional.empty();
        }
    }

    /**
     * 校验滑动播放会话令牌（用于数据面 Range/HEAD/字幕/直览请求）。
     *
     * @param token 播放会话令牌
     * @param expectedResourceType 期望资源类型
     * @param expectedResourceId 期望资源 ID（为 null 时不校对资源 ID）
     * @return 校验通过的会话记录
     */
    public PlaybackSessionRecord requireValidSession(
            String token,
            String expectedResourceType,
            UUID expectedResourceId
    ) {
        String sessionId = parseAndVerifyToken(token);
        PlaybackSessionRecord record = loadSession(sessionId);
        if (record == null) {
            throw invalidSession();
        }
        Instant now = Instant.now();
        if (!record.expiresAt().isAfter(now) || !record.maxExpiresAt().isAfter(now)) {
            localMetadataCache.invalidate(sessionId);
            throw invalidSession();
        }
        if (expectedResourceType != null && !expectedResourceType.equals(record.resourceType())) {
            throw invalidSession();
        }
        if (expectedResourceId != null && !expectedResourceId.equals(record.resourceId())) {
            throw invalidSession();
        }
        // 本地短缓存仅缓存会话元数据，登录会话撤销与权限变更时间戳每次必检，保证秒级止血。
        assertAuthSessionActive(record);
        return record;
    }

    /**
     * 续约播放会话：必须由同一用户在有效 JWT 登录态下发起，并校验资源对应业务权限。
     *
     * @param requesterUserId 当前认证用户 ID
     * @param callerAuthSessionId 当前登录 JWT 的 sid
     * @param sessionId 播放会话 ID
     * @param grantedAuthorities 当前用户具备的权限标识集合
     * @return 续约后的会话过期时间信息
     */
    public HeartbeatResult heartbeat(
            UUID requesterUserId,
            UUID callerAuthSessionId,
            String sessionId,
            Collection<String> grantedAuthorities
    ) {
        if (sessionId == null || sessionId.isBlank()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "播放会话 ID 不能为空");
        }
        PlaybackSessionRecord current = sessionStore.find(sessionId)
                .orElseThrow(this::invalidSession);
        if (!requesterUserId.equals(current.userId())) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "无权续约他人播放会话");
        }
        requireResourceAuthority(current.resourceType(), grantedAuthorities);
        assertAuthSessionActive(current);
        if (callerAuthSessionId != null && sessionRevocationChecker.isRevoked(requesterUserId, callerAuthSessionId)) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED, "登录会话已失效");
        }

        Instant now = Instant.now();
        if (!current.expiresAt().isAfter(now) || !current.maxExpiresAt().isAfter(now)) {
            sessionStore.delete(sessionId);
            throw new BusinessException(ErrorCode.FORBIDDEN, "播放会话已过期或达到最大寿命上限，请刷新播放计划");
        }
        Instant candidate = now.plus(slidingTtl);
        Instant nextExpiresAt = candidate.isAfter(current.maxExpiresAt()) ? current.maxExpiresAt() : candidate;
        Duration remainingTtl = Duration.between(now, nextExpiresAt);
        if (remainingTtl.isZero() || remainingTtl.isNegative()) {
            sessionStore.delete(sessionId);
            throw invalidSession();
        }
        PlaybackSessionRecord updated = current.withExpiresAt(nextExpiresAt);
        sessionStore.save(updated);
        return new HeartbeatResult(sessionId, nextExpiresAt, current.maxExpiresAt());
    }

    /**
     * 主动销毁播放会话（切集、退出播放器、关闭预览弹窗时触发）。
     *
     * @param requesterUserId 当前认证用户 ID
     * @param sessionId 播放会话 ID
     */
    public void revoke(UUID requesterUserId, String sessionId) {
        if (sessionId == null || sessionId.isBlank()) {
            return;
        }
        Optional<PlaybackSessionRecord> current = sessionStore.find(sessionId);
        if (current.isEmpty()) {
            localMetadataCache.invalidate(sessionId);
            return;
        }
        if (!requesterUserId.equals(current.get().userId())) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "无权销毁他人播放会话");
        }
        sessionStore.delete(sessionId);
        localMetadataCache.invalidate(sessionId);
    }

    private PlaybackSessionRecord loadSession(String sessionId) {
        // 直接以 Redis 为单一权威事实源，避免多实例场景下本地短缓存造成显式 DELETE 撤销延迟。
        return sessionStore.find(sessionId).orElse(null);
    }

    private void assertAuthSessionActive(PlaybackSessionRecord record) {
        if (record.issuedAt() == null) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "播放会话缺少签发时间，已拒绝访问");
        }
        if (record.authSessionId() != null
                && sessionRevocationChecker.isRevoked(record.userId(), record.authSessionId())) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "登录会话已退出，播放授权已撤销");
        }
        if (sessionRevocationChecker.isTokenStale(record.userId(), record.issuedAt())) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "用户权限已变更，请重新获取播放地址");
        }
    }

    private void requireResourceAuthority(String resourceType, Collection<String> authorities) {
        String required = switch (resourceType) {
            case RESOURCE_VIDEO_ITEM -> Permissions.MEDIA_READ;
            case RESOURCE_EXTERNAL_FILE, RESOURCE_FILE_NODE -> Permissions.FILE_READ;
            default -> null;
        };
        if (required == null || authorities == null || !authorities.contains(required)) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "缺少对应资源的访问权限");
        }
    }

    private String generateSessionId() {
        byte[] bytes = new byte[SESSION_ID_BYTES];
        secureRandom.nextBytes(bytes);
        return BASE64_ENCODER.encodeToString(bytes);
    }

    private String buildToken(String sessionId) {
        String signature = BASE64_ENCODER.encodeToString(sign(sessionId));
        return TOKEN_PREFIX + sessionId + "." + signature;
    }

    private String parseAndVerifyToken(String token) {
        if (token == null || !token.startsWith(TOKEN_PREFIX)) {
            throw invalidSession();
        }
        String rest = token.substring(TOKEN_PREFIX.length());
        int dot = rest.indexOf('.');
        if (dot <= 0 || dot == rest.length() - 1) {
            throw invalidSession();
        }
        String sessionId = rest.substring(0, dot);
        byte[] providedSig;
        try {
            providedSig = BASE64_DECODER.decode(rest.substring(dot + 1));
        } catch (IllegalArgumentException exception) {
            throw invalidSession();
        }
        if (!MessageDigest.isEqual(sign(sessionId), providedSig)) {
            throw invalidSession();
        }
        return sessionId;
    }

    private byte[] sign(String sessionId) {
        try {
            Mac mac = Mac.getInstance(HMAC_ALGORITHM);
            mac.init(signingKey);
            return mac.doFinal(sessionId.getBytes(StandardCharsets.US_ASCII));
        } catch (Exception exception) {
            throw new IllegalStateException("播放会话令牌签名失败", exception);
        }
    }

    private BusinessException invalidSession() {
        return new BusinessException(ErrorCode.FORBIDDEN, "播放会话无效或已过期");
    }

    /**
     * 新建播放会话结果。
     *
     * @param sessionId 会话 ID（供前端心跳与销毁调用）
     * @param token 不透明会话令牌（用于媒体/直览 URL）
     * @param expiresAt 当前滑动过期时间
     * @param maxExpiresAt 绝对寿命上限时间
     */
    public record IssuedPlaybackSession(
            String sessionId,
            String token,
            Instant expiresAt,
            Instant maxExpiresAt
    ) {
    }

    /**
     * 心跳续约结果。
     *
     * @param sessionId 会话 ID
     * @param expiresAt 续约后的滑动过期时间
     * @param maxExpiresAt 绝对寿命上限时间
     */
    public record HeartbeatResult(
            String sessionId,
            Instant expiresAt,
            Instant maxExpiresAt
    ) {
    }
}
