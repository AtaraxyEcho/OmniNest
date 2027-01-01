package com.omninest.modules.file.service;

import com.github.benmanes.caffeine.cache.Cache;
import com.github.benmanes.caffeine.cache.Caffeine;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.rclone.RcloneGateway;
import com.omninest.modules.file.domain.ExternalStorageStatus;
import com.omninest.modules.file.domain.FileContentRef;
import com.omninest.modules.file.domain.FileNode;
import com.omninest.modules.file.domain.SourceType;
import com.omninest.modules.file.domain.StorageExternalAccount;
import com.omninest.modules.file.domain.StorageLocation;
import com.omninest.modules.file.dto.FileContentRange;
import com.omninest.modules.file.dto.FileContentResource;
import com.omninest.modules.file.dto.FileContentStream;
import com.omninest.modules.file.dto.FileDownloadUrlDto;
import com.omninest.modules.file.dto.FileProcessInput;
import com.omninest.modules.file.dto.MediaDeliveryTarget;
import com.omninest.modules.file.event.ExternalStorageAccountChangedEvent;
import com.omninest.modules.file.repository.FileContentRefRepository;
import com.omninest.modules.file.repository.StorageExternalAccountRepository;
import com.omninest.modules.file.repository.StorageLocationRepository;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.TimeUnit;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.event.EventListener;
import org.springframework.stereotype.Service;

/**
 * 外部 Rclone 网盘只读引用内容提供者（{@code RCLONE_EXTERNAL}）。
 *
 * <p>覆盖 WebDAV / OpenList / Google Drive / OneDrive / Dropbox 等协议：
 * 生产环境开启 {@code omninest.media.accel-enabled=true} 时返回 Nginx {@code X-Accel-Redirect}
 * 走 {@code slice 4m} + 磁盘热缓存（零 Java 线程阻塞）；开发环境未部署 Nginx 时自动走后端受控 Range 代理。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Service
public class RcloneContentProvider implements FileContentProvider {

    public static final String PROVIDER_TYPE = "RCLONE_EXTERNAL";
    private static final String ACCEL_PREFIX = "/_internal/rclone";
    private static final long READY_CACHE_MINUTES = 5L;

    private final FileContentRefRepository contentRefRepository;
    private final StorageLocationRepository storageLocationRepository;
    private final StorageExternalAccountRepository externalAccountRepository;
    private final ExternalStorageService externalStorageService;
    private final RcloneGateway rcloneGateway;
    private final LocalContentAccessTokenService tokenService;
    private final boolean accelEnabled;

    /** 缓存已确认激活且 OAuth 未过期的外部账户，避免高频 Range 请求反复触发 rclone config/listremotes。 */
    private final Cache<String, Boolean> remoteReadyCache = Caffeine.newBuilder()
            .maximumSize(512L)
            .expireAfterWrite(READY_CACHE_MINUTES, TimeUnit.MINUTES)
            .build();

    public RcloneContentProvider(
            FileContentRefRepository contentRefRepository,
            StorageLocationRepository storageLocationRepository,
            StorageExternalAccountRepository externalAccountRepository,
            ExternalStorageService externalStorageService,
            RcloneGateway rcloneGateway,
            LocalContentAccessTokenService tokenService,
            @Value("${omninest.media.accel-enabled:false}") boolean accelEnabled
    ) {
        this.contentRefRepository = contentRefRepository;
        this.storageLocationRepository = storageLocationRepository;
        this.externalAccountRepository = externalAccountRepository;
        this.externalStorageService = externalStorageService;
        this.rcloneGateway = rcloneGateway;
        this.tokenService = tokenService;
        this.accelEnabled = accelEnabled;
    }

    @Override
    public String providerType() {
        return PROVIDER_TYPE;
    }

    @Override
    public boolean supports(FileNode node) {
        if (node.getCurrentObjectId() != null
                || !SourceType.EXTERNAL.getValue().equals(node.getSourceType())) {
            return false;
        }
        return contentRefRepository.findByFileNodeId(node.getId())
                .flatMap(ref -> storageLocationRepository.findById(ref.getStorageLocationId()))
                .map(location -> PROVIDER_TYPE.equals(location.getProviderType()))
                .orElse(false);
    }

    @Override
    public FileContentStream open(FileNode node) {
        ResolvedRcloneNode resolved = resolveNode(node);
        ensureRemoteReady(resolved.account());
        RcloneGateway.ServeRangeStream stream = openServeRangeWithAuthRetry(
                resolved.account(),
                resolved.remoteName(),
                resolved.fullPath(),
                0L,
                -1L
        );
        long size = stream.totalBytes() > 0L ? stream.totalBytes() : node.getSizeBytes();
        String mime = node.getMimeType() != null ? node.getMimeType() : stream.contentType();
        return new FileContentStream(stream.inputStream(), node.getName(), size, mime);
    }

    @Override
    public FileDownloadUrlDto createDownloadUrl(FileNode node) {
        return createDownloadUrl(node, node.getOwnerUserId());
    }

    @Override
    public FileDownloadUrlDto createDownloadUrl(FileNode node, UUID requesterUserId) {
        resolveNode(node);
        return issueDownloadUrl(node, requesterUserId);
    }

    @Override
    public Map<UUID, FileDownloadUrlDto> createDownloadUrls(
            UUID requesterUserId,
            List<FileNode> nodes,
            Map<UUID, FileContentRef> refsByFileNodeId,
            Map<UUID, StorageLocation> locationsById,
            Map<UUID, StorageExternalAccount> externalAccountsById
    ) {
        if (nodes == null || nodes.isEmpty()) {
            return Map.of();
        }
        Map<UUID, FileDownloadUrlDto> results = new LinkedHashMap<>();
        for (FileNode node : nodes) {
            try {
                FileContentRef reference = refsByFileNodeId.get(node.getId());
                if (reference == null) {
                    continue;
                }
                StorageLocation location = locationsById.get(reference.getStorageLocationId());
                if (location == null || !location.isEnabled()
                        || !PROVIDER_TYPE.equals(location.getProviderType())) {
                    continue;
                }
                UUID accountId = location.getExternalAccountId();
                if (accountId == null) {
                    continue;
                }
                StorageExternalAccount account = externalAccountsById.get(accountId);
                if (account == null
                        || !ExternalStorageStatus.ACTIVE.getValue().equals(account.getStatus())) {
                    continue;
                }
                RemoteStoragePathNormalizer.join(location.getRelativeRoot(), reference.getRelativePath());
                results.put(node.getId(), issueDownloadUrl(node, requesterUserId));
            } catch (RuntimeException ex) {
                log.warn("外部 Rclone 文件批量下载地址解析失败，跳过: fileId={}", node.getId(), ex);
            }
        }
        return results;
    }

    private FileDownloadUrlDto issueDownloadUrl(FileNode node, UUID requesterUserId) {
        LocalContentAccessTokenService.IssuedAccess issued = tokenService.issue(
                node.getOwnerUserId(),
                node.getId(),
                requesterUserId,
                node.getSpaceType()
        );
        return new FileDownloadUrlDto(
                node.getId(),
                node.getName(),
                "/api/v1/public/file-content/" + issued.token(),
                issued.expiresAt()
        );
    }

    @Override
    public FileProcessInput createProcessInput(FileNode node) {
        throw new BusinessException(
                ErrorCode.MEDIA_FORMAT_UNSUPPORTED,
                "远程网盘引用视频不支持本地实时转码，请先复制到 OmniNest 或使用桌面/移动端播放器原画播放"
        );
    }

    @Override
    public Optional<FileContentResource> findRangeResource(FileNode node) {
        return Optional.empty();
    }

    @Override
    public Optional<FileContentRange> openRange(FileNode node, long offset, long length) {
        ResolvedRcloneNode resolved = resolveNode(node);
        ensureRemoteReady(resolved.account());
        RcloneGateway.ServeRangeStream stream = rcloneGateway.openServeRange(
                resolved.remoteName(),
                resolved.fullPath(),
                offset,
                length
        );
        long total = stream.totalBytes() > 0L ? stream.totalBytes() : node.getSizeBytes();
        return Optional.of(new FileContentRange(stream.inputStream(), total));
    }

    @Override
    public MediaDeliveryTarget resolvePlaybackDelivery(FileNode node, MediaDeliveryTarget.DeliveryContext context) {
        ResolvedRcloneNode resolved = resolveNode(node);
        ensureRemoteReady(resolved.account());
        long sizeBytes = resolved.reference().getSizeBytes() > 0L
                ? resolved.reference().getSizeBytes()
                : node.getSizeBytes();
        if (accelEnabled) {
            String servePath = RcloneGateway.buildServePath(resolved.remoteName(), resolved.fullPath());
            String versionTag = resolveCacheVersionTag(resolved.reference());
            String internalUri = ACCEL_PREFIX + servePath + "?v="
                    + URLEncoder.encode(versionTag, StandardCharsets.UTF_8);
            return new MediaDeliveryTarget.InternalAccel(
                    internalUri,
                    node.getName(),
                    sizeBytes,
                    node.getMimeType(),
                    resolved.reference().getProviderEtag()
            );
        }
        return new MediaDeliveryTarget.StreamRange(
                (offset, length) -> {
                    RcloneGateway.ServeRangeStream stream = openServeRangeWithAuthRetry(
                            resolved.account(),
                            resolved.remoteName(),
                            resolved.fullPath(),
                            offset,
                            length
                    );
                    long total = stream.totalBytes() > 0L ? stream.totalBytes() : sizeBytes;
                    return Optional.of(new FileContentRange(stream.inputStream(), total));
                },
                node.getName(),
                sizeBytes,
                node.getMimeType(),
                resolved.reference().getProviderEtag()
        );
    }

    /**
     * 打开远端切片流；若因 OAuth 令牌过期导致远端拒绝，驱逐本地就绪缓存并刷新一次 remote 后重试。
     */
    private RcloneGateway.ServeRangeStream openServeRangeWithAuthRetry(
            StorageExternalAccount account,
            String remoteName,
            String fullPath,
            long offset,
            long length
    ) {
        try {
            return rcloneGateway.openServeRange(remoteName, fullPath, offset, length);
        } catch (RuntimeException firstFailure) {
            if (!isPotentialAuthFailure(firstFailure)) {
                throw firstFailure;
            }
            evictRemoteReady(account.getId());
            StorageExternalAccount fresh = externalAccountRepository.findById(account.getId()).orElse(account);
            externalStorageService.prepareUsableRemote(fresh);
            remoteReadyCache.put(remoteCacheKey(fresh), Boolean.TRUE);
            return rcloneGateway.openServeRange(
                    externalStorageService.toRemoteName(fresh), fullPath, offset, length);
        }
    }

    private boolean isPotentialAuthFailure(RuntimeException exception) {
        String message = exception.getMessage();
        if (message == null || message.isBlank()) {
            return false;
        }
        String lower = message.toLowerCase(Locale.ROOT);
        return lower.contains("401")
                || lower.contains("unauthorized")
                || lower.contains("expired")
                || lower.contains("invalid_access_token")
                || lower.contains("token");
    }

    private void evictRemoteReady(UUID accountId) {
        if (accountId != null) {
            String prefix = accountId + ":";
            remoteReadyCache.asMap().keySet().removeIf(key -> key.startsWith(prefix));
        }
    }

    /**
     * 确保账户对应的 Rclone remote 在本实例就绪（带 5 分钟本地短缓存，凭据变更立即失效）。
     *
     * @param account 已激活的外部存储账户
     */
    public void ensureRemoteReady(StorageExternalAccount account) {
        String cacheKey = remoteCacheKey(account);
        if (Boolean.TRUE.equals(remoteReadyCache.getIfPresent(cacheKey))) {
            return;
        }
        externalStorageService.prepareUsableRemote(account);
        remoteReadyCache.put(cacheKey, Boolean.TRUE);
    }

    /**
     * 监听外部账户凭据变更与停用事件，立即驱逐 remote 就绪缓存。
     */
    @EventListener
    public void onAccountChanged(ExternalStorageAccountChangedEvent event) {
        if (event != null && event.accountId() != null) {
            String prefix = event.accountId() + ":";
            remoteReadyCache.asMap().keySet().removeIf(key -> key.startsWith(prefix));
        }
    }

    private String remoteCacheKey(StorageExternalAccount account) {
        long version = account.getUpdatedAt() == null ? 0L : account.getUpdatedAt().toEpochMilli();
        return account.getId() + ":" + version;
    }

    /**
     * 供外部直览复用当前实例的 Nginx 切片加速开关判定。
     *
     * @return 已开启 Nginx {@code X-Accel-Redirect} 时返回 true
     */
    public boolean isAccelEnabled() {
        return accelEnabled;
    }

    private ResolvedRcloneNode resolveNode(FileNode node) {
        FileContentRef reference = contentRefRepository.findByFileNodeId(node.getId())
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "远程文件内容引用不存在"));
        StorageLocation location = storageLocationRepository.findById(reference.getStorageLocationId())
                .orElseThrow(() -> new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "远程存储位置不存在"));
        if (!location.isEnabled() || !PROVIDER_TYPE.equals(location.getProviderType())) {
            throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "远程存储位置已停用或类型不匹配");
        }
        UUID accountId = location.getExternalAccountId();
        if (accountId == null) {
            throw new BusinessException(ErrorCode.CONFIG_VALUE_INVALID, "远程网盘存储位置未关联外部存储账户");
        }
        StorageExternalAccount account = externalAccountRepository.findById(accountId)
                .orElseThrow(() -> new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "关联的外部存储账户不存在"));
        if (!ExternalStorageStatus.ACTIVE.getValue().equals(account.getStatus())) {
            throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "关联的外部存储账户已停用");
        }
        String fullPath = RemoteStoragePathNormalizer.join(location.getRelativeRoot(), reference.getRelativePath());
        String remoteName = externalStorageService.toRemoteName(account);
        return new ResolvedRcloneNode(reference, account, remoteName, fullPath);
    }

    private String resolveCacheVersionTag(FileContentRef reference) {
        if (reference.getProviderEtag() != null && !reference.getProviderEtag().isBlank()) {
            return reference.getProviderEtag().trim();
        }
        if (reference.getModifiedAt() != null) {
            return Long.toString(reference.getModifiedAt().toEpochMilli());
        }
        if (reference.getSizeBytes() > 0L) {
            return Long.toString(reference.getSizeBytes());
        }
        return reference.getId().toString();
    }

    private record ResolvedRcloneNode(
            FileContentRef reference,
            StorageExternalAccount account,
            String remoteName,
            String fullPath
    ) {
    }
}
