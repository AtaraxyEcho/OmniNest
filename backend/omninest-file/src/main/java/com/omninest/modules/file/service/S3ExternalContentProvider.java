package com.omninest.modules.file.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.security.InlineContentPolicy;
import com.omninest.common.storage.ExternalS3Gateway;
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
import com.omninest.modules.file.repository.StorageLocationRepository;
import java.net.URI;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.time.Instant;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.context.event.EventListener;
import org.springframework.stereotype.Service;

/**
 * 外部 S3 兼容只读引用内容提供者（{@code S3_EXTERNAL}）。
 *
 * <p>支持 OSS / R2 / AWS S3 / COS / 远端 MinIO 的只读引用式访问：
 * 开启客户端直连时签发短期预签名 URL 并通过 302 交由播放器直连拉流（零服务器流量中转）；
 * 遇 HTTPS 站点指向 HTTP S3 端点或显式关闭直连时自动降级为后端受控 Range 代理。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class S3ExternalContentProvider implements FileContentProvider {

    public static final String PROVIDER_TYPE = "S3_EXTERNAL";
    private static final int MIN_PRESIGN_TTL_SECONDS = 300;
    private static final int MAX_PRESIGN_TTL_SECONDS = 21600;
    private static final int DEFAULT_PRESIGN_TTL_SECONDS = 7200;

    private final FileContentRefRepository contentRefRepository;
    private final StorageLocationRepository storageLocationRepository;
    private final ExternalS3ConfigResolver s3ConfigResolver;
    private final ExternalS3Gateway externalS3Gateway;
    private final LocalContentAccessTokenService tokenService;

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
        ResolvedS3Node resolved = resolveNode(node);
        ExternalS3Gateway.ExternalS3RangeStream stream = externalS3Gateway.openRange(
                resolved.target().config(),
                resolved.target().objectKey(),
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
        ResolvedS3Node resolved = resolveNode(node);
        return buildDownloadUrl(node, requesterUserId, resolved.location(), resolved.target());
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
        // 同批次按外部账户复用一次 AES 凭据解密与端点安全校验，避免每个文件重复解密。
        Map<UUID, Optional<ExternalS3ConfigResolver.PreparedS3Account>> preparedAccounts = new HashMap<>();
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
                if (account == null) {
                    continue;
                }
                Optional<ExternalS3ConfigResolver.PreparedS3Account> prepared =
                        preparedAccounts.computeIfAbsent(accountId, ignored -> {
                            try {
                                return Optional.of(s3ConfigResolver.prepareAccountCredentials(account));
                            } catch (RuntimeException ex) {
                                log.warn("外部 S3 账户凭据不可用，跳过该账户批量签名: accountId={}", accountId, ex);
                                return Optional.empty();
                            }
                        });
                if (prepared.isEmpty()) {
                    continue;
                }
                String fullPath = RemoteStoragePathNormalizer.join(
                        location.getRelativeRoot(),
                        reference.getRelativePath()
                );
                ExternalS3ConfigResolver.ResolvedS3Target target =
                        s3ConfigResolver.resolveObjectTarget(prepared.get(), fullPath);
                results.put(node.getId(), buildDownloadUrl(node, requesterUserId, location, target));
            } catch (RuntimeException ex) {
                log.warn("外部 S3 文件批量下载地址解析失败，跳过: fileId={}", node.getId(), ex);
            }
        }
        return results;
    }

    private FileDownloadUrlDto buildDownloadUrl(
            FileNode node,
            UUID requesterUserId,
            StorageLocation location,
            ExternalS3ConfigResolver.ResolvedS3Target target
    ) {
        if (location.isDirectAccessible()) {
            Duration ttl = resolvePresignTtl(location);
            URI uri = createSafePresignedUri(target, node.getName(), node.getMimeType(), ttl, false);
            return new FileDownloadUrlDto(node.getId(), node.getName(), uri.toString(), Instant.now().plus(ttl));
        }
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
                "远程外部存储视频暂不支持本地整片转码，请先复制到 OmniNest 或使用支持硬解的客户端播放"
        );
    }

    @Override
    public Optional<FileContentResource> findRangeResource(FileNode node) {
        return Optional.empty();
    }

    @Override
    public Optional<FileContentRange> openRange(FileNode node, long offset, long length) {
        ResolvedS3Node resolved = resolveNode(node);
        ExternalS3Gateway.ExternalS3RangeStream stream = externalS3Gateway.openRange(
                resolved.target().config(),
                resolved.target().objectKey(),
                offset,
                length
        );
        long total = stream.totalBytes() > 0L ? stream.totalBytes() : node.getSizeBytes();
        return Optional.of(new FileContentRange(stream.inputStream(), total));
    }

    @Override
    public MediaDeliveryTarget resolvePlaybackDelivery(FileNode node, MediaDeliveryTarget.DeliveryContext context) {
        ResolvedS3Node resolved = resolveNode(node);
        long sizeBytes = resolved.reference().getSizeBytes() > 0L
                ? resolved.reference().getSizeBytes()
                : node.getSizeBytes();
        if (resolved.location().isDirectAccessible()) {
            Duration ttl = resolvePresignTtl(resolved.location());
            URI uri = createSafePresignedUri(
                    resolved.target(),
                    node.getName(),
                    node.getMimeType(),
                    ttl,
                    context != null && context.attachmentDownload()
            );
            boolean mixedContent = context != null
                    && context.httpsRequest()
                    && "http".equalsIgnoreCase(uri.getScheme());
            if (!mixedContent) {
                return new MediaDeliveryTarget.RedirectUrl(
                        uri,
                        Instant.now().plus(ttl),
                        node.getName(),
                        node.getMimeType(),
                        sizeBytes
                );
            }
            log.debug("外部 S3 预签名地址为 HTTP 而客户端请求为 HTTPS，自动降级为后端 Range 代理: fileId={}",
                    node.getId());
        }
        return new MediaDeliveryTarget.StreamRange(
                (offset, length) -> {
                    ExternalS3Gateway.ExternalS3RangeStream stream = externalS3Gateway.openRange(
                            resolved.target().config(),
                            resolved.target().objectKey(),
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
     * 监听外部账户凭据变更与停用事件，立即清理 S3 客户端缓存池。
     */
    @EventListener
    public void onAccountChanged(ExternalStorageAccountChangedEvent event) {
        if (event != null && event.accountId() != null) {
            externalS3Gateway.invalidateAccount(event.accountId());
        }
    }

    private URI createSafePresignedUri(
            ExternalS3ConfigResolver.ResolvedS3Target target,
            String fileName,
            String mimeType,
            Duration ttl,
            boolean forceAttachment
    ) {
        boolean executable = InlineContentPolicy.isExecutable(mimeType);
        if (!forceAttachment && !executable) {
            return externalS3Gateway.createPresignedGetUrl(target.config(), target.objectKey(), ttl, null, null);
        }
        String encodedName = URLEncoder.encode(fileName == null ? "file" : fileName, StandardCharsets.UTF_8)
                .replace("+", "%20");
        String contentType = executable ? InlineContentPolicy.FALLBACK_MIME_TYPE : mimeType;
        String disposition = "attachment; filename*=UTF-8''" + encodedName;
        return externalS3Gateway.createPresignedGetUrl(
                target.config(),
                target.objectKey(),
                ttl,
                contentType,
                disposition
        );
    }

    private ResolvedS3Node resolveNode(FileNode node) {
        FileContentRef reference = contentRefRepository.findByFileNodeId(node.getId())
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "远程文件内容引用不存在"));
        StorageLocation location = storageLocationRepository.findById(reference.getStorageLocationId())
                .orElseThrow(() -> new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "远程存储位置不存在"));
        if (!location.isEnabled() || !PROVIDER_TYPE.equals(location.getProviderType())) {
            throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "远程存储位置已停用或类型不匹配");
        }
        StorageExternalAccount account = s3ConfigResolver.requireActiveS3Account(location.getExternalAccountId());
        String fullPath = RemoteStoragePathNormalizer.join(location.getRelativeRoot(), reference.getRelativePath());
        ExternalS3ConfigResolver.ResolvedS3Target target = s3ConfigResolver.resolveObjectTarget(account, fullPath);
        return new ResolvedS3Node(reference, location, target);
    }

    private Duration resolvePresignTtl(StorageLocation location) {
        int seconds = location.getPresignTtlSeconds() <= 0
                ? DEFAULT_PRESIGN_TTL_SECONDS
                : location.getPresignTtlSeconds();
        int clamped = Math.max(MIN_PRESIGN_TTL_SECONDS, Math.min(seconds, MAX_PRESIGN_TTL_SECONDS));
        return Duration.ofSeconds(clamped);
    }

    private record ResolvedS3Node(
            FileContentRef reference,
            StorageLocation location,
            ExternalS3ConfigResolver.ResolvedS3Target target
    ) {
    }
}
