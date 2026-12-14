package com.omninest.modules.file.service;

import com.github.benmanes.caffeine.cache.Cache;
import com.github.benmanes.caffeine.cache.Caffeine;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.playback.PlaybackSessionRecord;
import com.omninest.common.rclone.RcloneGateway;
import com.omninest.common.security.HkdfSha256;
import com.omninest.common.security.InlineContentPolicy;
import com.omninest.common.security.SessionRevocationChecker;
import com.omninest.common.storage.ExternalS3Gateway;
import com.omninest.modules.file.domain.ExternalStorageStatus;
import com.omninest.modules.file.domain.StorageExternalAccount;
import com.omninest.modules.file.dto.ExternalContentTicketDtos.CreateExternalContentTicketRequest;
import com.omninest.modules.file.dto.ExternalContentTicketDtos.ExternalContentTicketDto;
import com.omninest.modules.file.dto.FileContentRange;
import com.omninest.modules.file.dto.MediaDeliveryTarget;
import com.omninest.modules.file.repository.StorageExternalAccountRepository;
import java.net.URI;
import java.net.URLConnection;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.SecureRandom;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.Locale;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.TimeUnit;
import javax.crypto.Cipher;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.SecretKeySpec;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

/**
 * 外部存储文件直览与直下服务（零入库污染、零主存储复制）。
 *
 * <p>复用与影视库完全一致的交付层（S3 短期 302 预签名 / Rclone Nginx {@code X-Accel-Redirect} 或受控 Range 代理）
 * 与解耦式滑动播放会话。每次真实访问均实时复核外部账户归属、{@code ACTIVE} 状态、SSRF 端点守卫及登录会话撤销状态。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Service
public class ExternalContentDirectAccessService {

    private static final String ACCEL_PREFIX = "/_internal/rclone";
    private static final Duration FALLBACK_TICKET_TTL = Duration.ofMinutes(30);
    private static final Duration S3_DIRECT_TICKET_TTL = Duration.ofMinutes(30);
    private static final String FALLBACK_PREFIX = "ef2.";
    private static final String CIPHER_TRANSFORMATION = "AES/GCM/NoPadding";
    private static final int GCM_IV_BYTES = 12;
    private static final int GCM_TAG_BITS = 128;
    private static final String KEY_INFO = "omninest-external-direct-ticket-aes-v2";
    private static final long REMOTE_META_CACHE_SECONDS = 30L;
    private static final long REMOTE_META_CACHE_MAX_SIZE = 2048L;
    private static final Base64.Encoder BASE64_ENCODER = Base64.getUrlEncoder().withoutPadding();
    private static final Base64.Decoder BASE64_DECODER = Base64.getUrlDecoder();

    private final StorageExternalAccountRepository externalAccountRepository;
    private final ExternalS3ConfigResolver s3ConfigResolver;
    private final ExternalS3Gateway externalS3Gateway;
    private final ExternalStorageService externalStorageService;
    private final RcloneContentProvider rcloneContentProvider;
    private final RcloneGateway rcloneGateway;
    private final PlaybackSessionService playbackSessionService;
    private final SessionRevocationChecker sessionRevocationChecker;
    private final SecretKeySpec fallbackEncryptionKey;
    private final SecureRandom secureRandom = new SecureRandom();
    private final Cache<String, CachedRemoteStat> remoteStatCache = Caffeine.newBuilder()
            .maximumSize(REMOTE_META_CACHE_MAX_SIZE)
            .expireAfterWrite(REMOTE_META_CACHE_SECONDS, TimeUnit.SECONDS)
            .build();

    public ExternalContentDirectAccessService(
            StorageExternalAccountRepository externalAccountRepository,
            ExternalS3ConfigResolver s3ConfigResolver,
            ExternalS3Gateway externalS3Gateway,
            ExternalStorageService externalStorageService,
            RcloneContentProvider rcloneContentProvider,
            RcloneGateway rcloneGateway,
            PlaybackSessionService playbackSessionService,
            SessionRevocationChecker sessionRevocationChecker,
            @Value("${omninest.security.jwt-secret}") String secret
    ) {
        if (secret == null || secret.isBlank()) {
            throw new IllegalStateException("外部直览签名密钥不能为空");
        }
        this.externalAccountRepository = externalAccountRepository;
        this.s3ConfigResolver = s3ConfigResolver;
        this.externalS3Gateway = externalS3Gateway;
        this.externalStorageService = externalStorageService;
        this.rcloneContentProvider = rcloneContentProvider;
        this.rcloneGateway = rcloneGateway;
        this.playbackSessionService = playbackSessionService;
        this.sessionRevocationChecker = sessionRevocationChecker;
        this.fallbackEncryptionKey = new SecretKeySpec(
                HkdfSha256.deriveKey(
                        secret.getBytes(StandardCharsets.UTF_8),
                        HkdfSha256.defaultSalt(),
                        KEY_INFO,
                        32
                ),
                "AES"
        );
    }

    /**
     * 为当前用户拥有的外部存储文件签发直览/直下短期票据。
     *
     * @param requesterUserId 当前认证用户 ID
     * @param authSessionId 当前登录态 JWT 的 sid
     * @param accountId 外部存储账户 ID
     * @param request 票据请求
     * @return 直览与下载票据
     */
    public ExternalContentTicketDto issueTicket(
            UUID requesterUserId,
            UUID authSessionId,
            UUID accountId,
            CreateExternalContentTicketRequest request
    ) {
        StorageExternalAccount account = requireOwnedActiveAccount(requesterUserId, accountId);
        String normalizedPath = RemoteStoragePathNormalizer.normalizeRelativePath(request.path());
        String fileName = RemoteStoragePathNormalizer.fileName(normalizedPath);
        RemoteFileMeta meta = probeRemoteFile(account, normalizedPath, fileName);

        Optional<PlaybackSessionService.IssuedPlaybackSession> session = playbackSessionService.tryCreateSession(
                requesterUserId,
                authSessionId,
                PlaybackSessionService.RESOURCE_EXTERNAL_FILE,
                accountId,
                normalizedPath
        );
        String token;
        String playbackSessionId;
        Instant expiresAt;
        if (session.isPresent()) {
            token = session.get().token();
            playbackSessionId = session.get().sessionId();
            expiresAt = session.get().expiresAt();
        } else {
            FallbackToken fallback = issueFallbackToken(requesterUserId, authSessionId, accountId, normalizedPath);
            token = fallback.token();
            playbackSessionId = null;
            expiresAt = fallback.expiresAt();
        }

        String baseUrl = "/api/v1/public/external-content/" + token;
        String contentUrl = baseUrl;
        String downloadUrl = baseUrl + "?download=true";
        String sourceKind = isS3Provider(account)
                ? S3ExternalContentProvider.PROVIDER_TYPE
                : RcloneContentProvider.PROVIDER_TYPE;
        return new ExternalContentTicketDto(
                playbackSessionId,
                contentUrl,
                downloadUrl,
                fileName,
                meta.sizeBytes(),
                meta.mimeType(),
                expiresAt,
                sourceKind
        );
    }

    /**
     * 校验外部文件直览票据并解析统一分发目标。
     *
     * @param token 滑动会话令牌或降级无状态票据
     * @param context 客户端协议与下载模式上下文
     * @return 统一内容分发目标
     */
    public MediaDeliveryTarget resolveDirectDelivery(
            String token,
            MediaDeliveryTarget.DeliveryContext context
    ) {
        TicketGrant grant = verifyTicket(token);
        StorageExternalAccount account = requireOwnedActiveAccount(grant.userId(), grant.accountId());
        String normalizedPath = RemoteStoragePathNormalizer.normalizeRelativePath(grant.relativePath());
        String fileName = RemoteStoragePathNormalizer.fileName(normalizedPath);
        if (isS3Provider(account)) {
            return resolveS3Delivery(account, normalizedPath, fileName, context);
        }
        return resolveRcloneDelivery(account, normalizedPath, fileName);
    }

    private MediaDeliveryTarget resolveS3Delivery(
            StorageExternalAccount account,
            String normalizedPath,
            String fileName,
            MediaDeliveryTarget.DeliveryContext context
    ) {
        ExternalS3ConfigResolver.ResolvedS3Target target =
                s3ConfigResolver.resolveObjectTarget(account, normalizedPath);
        CachedRemoteStat meta = resolveCachedS3Stat(account, target, normalizedPath);
        String mimeType = resolveMimeType(fileName, meta.mimeType());
        boolean forceAttachment = context != null && context.attachmentDownload();
        boolean executable = InlineContentPolicy.isExecutable(mimeType);
        String contentType = (forceAttachment || executable)
                ? (executable ? InlineContentPolicy.FALLBACK_MIME_TYPE : mimeType)
                : null;
        String disposition = (forceAttachment || executable)
                ? "attachment; filename*=UTF-8''"
                        + URLEncoder.encode(fileName, StandardCharsets.UTF_8).replace("+", "%20")
                : null;
        URI presigned = externalS3Gateway.createPresignedGetUrl(
                target.config(),
                target.objectKey(),
                S3_DIRECT_TICKET_TTL,
                contentType,
                disposition
        );
        boolean mixedContent = context != null
                && context.httpsRequest()
                && "http".equalsIgnoreCase(presigned.getScheme());
        if (!mixedContent) {
            return new MediaDeliveryTarget.RedirectUrl(
                    presigned,
                    Instant.now().plus(S3_DIRECT_TICKET_TTL),
                    fileName,
                    mimeType,
                    meta.sizeBytes()
            );
        }
        return new MediaDeliveryTarget.StreamRange(
                (offset, length) -> {
                    ExternalS3Gateway.ExternalS3RangeStream stream = externalS3Gateway.openRange(
                            target.config(), target.objectKey(), offset, length);
                    long total = stream.totalBytes() > 0L ? stream.totalBytes() : meta.sizeBytes();
                    return Optional.of(new FileContentRange(stream.inputStream(), total));
                },
                fileName,
                meta.sizeBytes(),
                mimeType,
                meta.etag()
        );
    }

    private MediaDeliveryTarget resolveRcloneDelivery(
            StorageExternalAccount account,
            String normalizedPath,
            String fileName
    ) {
        rcloneContentProvider.ensureRemoteReady(account);
        String remoteName = externalStorageService.toRemoteName(account);
        CachedRemoteStat stat = resolveCachedRcloneStat(account, remoteName, normalizedPath);
        String mimeType = resolveMimeType(fileName, stat.mimeType());
        if (rcloneContentProvider.isAccelEnabled()) {
            String servePath = RcloneGateway.buildServePath(remoteName, normalizedPath);
            String versionTag = stat.modifiedAt() != null
                    ? Long.toString(stat.modifiedAt().toEpochMilli())
                    : Long.toString(stat.sizeBytes());
            String internalUri = ACCEL_PREFIX + servePath + "?v="
                    + URLEncoder.encode(versionTag, StandardCharsets.UTF_8);
            return new MediaDeliveryTarget.InternalAccel(
                    internalUri,
                    fileName,
                    stat.sizeBytes(),
                    mimeType,
                    stat.etag()
            );
        }
        return new MediaDeliveryTarget.StreamRange(
                (offset, length) -> {
                    RcloneGateway.ServeRangeStream stream = rcloneGateway.openServeRange(
                            remoteName, normalizedPath, offset, length);
                    long total = stream.totalBytes() > 0L ? stream.totalBytes() : stat.sizeBytes();
                    return Optional.of(new FileContentRange(stream.inputStream(), total));
                },
                fileName,
                stat.sizeBytes(),
                mimeType,
                stat.etag()
        );
    }

    private CachedRemoteStat resolveCachedS3Stat(
            StorageExternalAccount account,
            ExternalS3ConfigResolver.ResolvedS3Target target,
            String normalizedPath
    ) {
        String key = statCacheKey(account, normalizedPath);
        CachedRemoteStat cached = remoteStatCache.getIfPresent(key);
        if (cached != null) {
            return cached;
        }
        ExternalS3Gateway.ExternalS3ObjectMeta meta =
                externalS3Gateway.headObject(target.config(), target.objectKey());
        CachedRemoteStat loaded = new CachedRemoteStat(
                meta.sizeBytes(), meta.contentType(), meta.etag(), meta.lastModified());
        remoteStatCache.put(key, loaded);
        return loaded;
    }

    private CachedRemoteStat resolveCachedRcloneStat(
            StorageExternalAccount account,
            String remoteName,
            String normalizedPath
    ) {
        String key = statCacheKey(account, normalizedPath);
        CachedRemoteStat cached = remoteStatCache.getIfPresent(key);
        if (cached != null) {
            return cached;
        }
        RcloneGateway.DirectoryEntry entry = rcloneGateway.stat(remoteName + ":", normalizedPath);
        if (entry == null || entry.directory()) {
            throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "外部文件不存在或为目录");
        }
        CachedRemoteStat loaded = new CachedRemoteStat(
                entry.sizeBytes(), entry.mimeType(), entry.hash(), entry.modifiedAt());
        remoteStatCache.put(key, loaded);
        return loaded;
    }

    private String statCacheKey(StorageExternalAccount account, String normalizedPath) {
        long version = account.getUpdatedAt() == null ? 0L : account.getUpdatedAt().toEpochMilli();
        return account.getId() + ":" + version + ":" + normalizedPath;
    }

    private RemoteFileMeta probeRemoteFile(
            StorageExternalAccount account,
            String normalizedPath,
            String fileName
    ) {
        if (isS3Provider(account)) {
            ExternalS3ConfigResolver.ResolvedS3Target target =
                    s3ConfigResolver.resolveObjectTarget(account, normalizedPath);
            ExternalS3Gateway.ExternalS3ObjectMeta meta =
                    externalS3Gateway.headObject(target.config(), target.objectKey());
            return new RemoteFileMeta(meta.sizeBytes(), resolveMimeType(fileName, meta.contentType()));
        }
        rcloneContentProvider.ensureRemoteReady(account);
        String fs = externalStorageService.toRemoteName(account) + ":";
        RcloneGateway.DirectoryEntry entry = rcloneGateway.stat(fs, normalizedPath);
        if (entry == null) {
            throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "远程文件不存在");
        }
        if (entry.directory()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "不支持直接预览目录，请选择具体文件");
        }
        return new RemoteFileMeta(entry.sizeBytes(), resolveMimeType(fileName, entry.mimeType()));
    }

    private StorageExternalAccount requireOwnedActiveAccount(UUID userId, UUID accountId) {
        StorageExternalAccount account = externalAccountRepository.findByIdAndOwnerUserId(accountId, userId)
                .orElseThrow(() -> new BusinessException(ErrorCode.NOT_FOUND, "外部存储账户不存在"));
        if (!ExternalStorageStatus.ACTIVE.getValue().equals(account.getStatus())) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "外部存储账户已停用");
        }
        return account;
    }

    private TicketGrant verifyTicket(String token) {
        if (playbackSessionService.isPlaybackSessionToken(token)) {
            PlaybackSessionRecord session = playbackSessionService.requireValidSession(
                    token,
                    PlaybackSessionService.RESOURCE_EXTERNAL_FILE,
                    null
            );
            if (session.resourcePath() == null || session.resourcePath().isBlank()) {
                throw new BusinessException(ErrorCode.FORBIDDEN, "外部直览会话缺少文件路径");
            }
            return new TicketGrant(session.userId(), session.resourceId(), session.resourcePath());
        }
        return verifyFallbackToken(token);
    }

    private FallbackToken issueFallbackToken(
            UUID userId,
            UUID authSessionId,
            UUID accountId,
            String normalizedPath
    ) {
        Instant now = Instant.now();
        Instant expiresAt = now.plus(FALLBACK_TICKET_TTL);
        byte[] iv = new byte[GCM_IV_BYTES];
        secureRandom.nextBytes(iv);
        String encodedPath = BASE64_ENCODER.encodeToString(normalizedPath.getBytes(StandardCharsets.UTF_8));
        String payload = String.join("|",
                userId.toString(),
                authSessionId == null ? "" : authSessionId.toString(),
                accountId.toString(),
                encodedPath,
                Long.toString(now.getEpochSecond()),
                Long.toString(expiresAt.getEpochSecond()));
        byte[] ciphertext = encryptPayload(payload.getBytes(StandardCharsets.UTF_8), iv);
        // 使用 AES-256-GCM 认证加密封装降级票据，避免在公开 URL/访问日志中明文暴露登录 sid 与远端路径。
        String token = FALLBACK_PREFIX
                + BASE64_ENCODER.encodeToString(iv)
                + "."
                + BASE64_ENCODER.encodeToString(ciphertext);
        return new FallbackToken(token, expiresAt);
    }

    private TicketGrant verifyFallbackToken(String token) {
        if (token == null || !token.startsWith(FALLBACK_PREFIX)) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "外部文件访问票据无效或已过期");
        }
        String rest = token.substring(FALLBACK_PREFIX.length());
        int dot = rest.indexOf('.');
        if (dot <= 0 || dot == rest.length() - 1) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "外部文件访问票据无效或已过期");
        }
        String payload;
        try {
            byte[] iv = BASE64_DECODER.decode(rest.substring(0, dot));
            byte[] ciphertext = BASE64_DECODER.decode(rest.substring(dot + 1));
            if (iv.length != GCM_IV_BYTES) {
                throw new BusinessException(ErrorCode.FORBIDDEN, "外部文件访问票据无效或已过期");
            }
            payload = new String(decryptPayload(ciphertext, iv), StandardCharsets.UTF_8);
        } catch (IllegalArgumentException | GeneralSecurityException exception) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "外部文件访问票据无效或已过期");
        }
        String[] parts = payload.split("\\|", -1);
        if (parts.length != 6) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "外部文件访问票据无效或已过期");
        }
        try {
            UUID userId = UUID.fromString(parts[0]);
            UUID authSessionId = parts[1].isBlank() ? null : UUID.fromString(parts[1]);
            UUID accountId = UUID.fromString(parts[2]);
            String path = new String(BASE64_DECODER.decode(parts[3]), StandardCharsets.UTF_8);
            Instant issuedAt = Instant.ofEpochSecond(Long.parseLong(parts[4]));
            Instant expiresAt = Instant.ofEpochSecond(Long.parseLong(parts[5]));
            if (!expiresAt.isAfter(Instant.now())) {
                throw new BusinessException(ErrorCode.FORBIDDEN, "外部文件访问票据已过期");
            }
            if (authSessionId != null && sessionRevocationChecker.isRevoked(userId, authSessionId)) {
                throw new BusinessException(ErrorCode.FORBIDDEN, "登录会话已退出，票据已失效");
            }
            if (sessionRevocationChecker.isTokenStale(userId, issuedAt)) {
                throw new BusinessException(ErrorCode.FORBIDDEN, "用户权限已变更，请重新打开");
            }
            return new TicketGrant(userId, accountId, path);
        } catch (IllegalArgumentException exception) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "外部文件访问票据无效或已过期");
        }
    }

    private byte[] encryptPayload(byte[] plaintext, byte[] iv) {
        try {
            Cipher cipher = Cipher.getInstance(CIPHER_TRANSFORMATION);
            cipher.init(Cipher.ENCRYPT_MODE, fallbackEncryptionKey, new GCMParameterSpec(GCM_TAG_BITS, iv));
            return cipher.doFinal(plaintext);
        } catch (GeneralSecurityException exception) {
            throw new IllegalStateException("外部直览票据加密失败", exception);
        }
    }

    private byte[] decryptPayload(byte[] ciphertext, byte[] iv) throws GeneralSecurityException {
        Cipher cipher = Cipher.getInstance(CIPHER_TRANSFORMATION);
        cipher.init(Cipher.DECRYPT_MODE, fallbackEncryptionKey, new GCMParameterSpec(GCM_TAG_BITS, iv));
        return cipher.doFinal(ciphertext);
    }

    private boolean isS3Provider(StorageExternalAccount account) {
        String provider = account.getProvider() == null
                ? ""
                : account.getProvider().trim().toUpperCase(Locale.ROOT);
        return "S3".equals(provider) || "MINIO".equals(provider);
    }

    private static String resolveMimeType(String fileName, String probedMimeType) {
        if (probedMimeType != null && !probedMimeType.isBlank()
                && !"application/octet-stream".equalsIgnoreCase(probedMimeType.trim())) {
            return probedMimeType.trim();
        }
        String lower = fileName == null ? "" : fileName.toLowerCase(Locale.ROOT);
        if (lower.endsWith(".mkv")) {
            return "video/x-matroska";
        }
        if (lower.endsWith(".mp4") || lower.endsWith(".m4v")) {
            return "video/mp4";
        }
        if (lower.endsWith(".webm")) {
            return "video/webm";
        }
        if (lower.endsWith(".flac")) {
            return "audio/flac";
        }
        if (lower.endsWith(".mp3")) {
            return "audio/mpeg";
        }
        if (lower.endsWith(".m4a")) {
            return "audio/mp4";
        }
        if (lower.endsWith(".ogg")) {
            return "audio/ogg";
        }
        if (lower.endsWith(".pdf")) {
            return "application/pdf";
        }
        if (lower.endsWith(".md") || lower.endsWith(".markdown")) {
            return "text/markdown; charset=utf-8";
        }
        if (lower.endsWith(".txt") || lower.endsWith(".log") || lower.endsWith(".srt") || lower.endsWith(".vtt")) {
            return "text/plain; charset=utf-8";
        }
        if (lower.endsWith(".json")) {
            return "application/json; charset=utf-8";
        }
        if (lower.endsWith(".webp")) {
            return "image/webp";
        }
        String guessed = URLConnection.guessContentTypeFromName(fileName);
        return guessed != null ? guessed : "application/octet-stream";
    }

    private record RemoteFileMeta(long sizeBytes, String mimeType) {
    }

    private record CachedRemoteStat(long sizeBytes, String mimeType, String etag, Instant modifiedAt) {
    }

    private record FallbackToken(String token, Instant expiresAt) {
    }

    private record TicketGrant(UUID userId, UUID accountId, String relativePath) {
    }
}
