package com.omninest.modules.file.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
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
import com.omninest.modules.file.repository.FileContentRefRepository;
import com.omninest.modules.file.repository.StorageLocationRepository;
import java.io.FilterInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.channels.Channels;
import java.nio.channels.SeekableByteChannel;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardOpenOption;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.core.io.FileSystemResource;
import org.springframework.stereotype.Service;

/**
 * 本地文件系统只读内容提供者。
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class LocalFileContentProvider implements FileContentProvider {
    private static final String PROVIDER_TYPE = "LOCAL_FILESYSTEM";
    private static final String AVAILABLE = "AVAILABLE";

    private final FileContentRefRepository contentRefRepository;
    private final StorageLocationRepository storageLocationRepository;
    private final LocalMediaPathResolver pathResolver;
    private final LocalContentAccessTokenService tokenService;
    private final LocalMediaRuntimeConfigService runtimeConfigService;

    @Override
    public String providerType() {
        return PROVIDER_TYPE;
    }

    @Override
    public boolean supports(FileNode node) {
        // 仅接管本地挂载只读节点，避免与远程引用 Provider 在 currentObjectId == null 时冲突。
        return node.getCurrentObjectId() == null
                && SourceType.LOCAL_FILESYSTEM.getValue().equals(node.getSourceType());
    }

    @Override
    public FileContentStream open(FileNode node) {
        ResolvedContent content = resolve(node);
        try {
            // 先取大小再开流：Files.size 失败时不会留下无人持有的文件句柄。
            long size = Files.size(content.path());
            InputStream stream = Files.newInputStream(content.path());
            return new FileContentStream(
                    stream,
                    node.getName(),
                    size,
                    node.getMimeType()
            );
        } catch (IOException e) {
            throw unavailable();
        }
    }

    @Override
    public FileDownloadUrlDto createDownloadUrl(FileNode node) {
        // 单参入口没有请求者身份，只能按所有者自己签发：非所有者在该入口拿到
        // 的地址会在读取复核时被拒，宁可失败也不发出无主体的授权。
        return createDownloadUrl(node, node.getOwnerUserId());
    }

    @Override
    public FileDownloadUrlDto createDownloadUrl(FileNode node, UUID requesterUserId) {
        resolve(node);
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
        if (nodes == null || nodes.isEmpty() || !runtimeConfigService.isEnabled()) {
            return Map.of();
        }
        Map<UUID, FileDownloadUrlDto> results = new LinkedHashMap<>();
        // 同批次按存储位置复用一次根目录真实路径校验，避免 120 张图重复走 120 次父目录 toRealPath 与符号链接遍历。
        Map<UUID, Optional<Path>> resolvedRoots = new HashMap<>();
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
                Optional<Path> locationRoot = resolvedRoots.computeIfAbsent(location.getId(), ignored -> {
                    try {
                        return Optional.of(pathResolver.resolveLocationRoot(location));
                    } catch (RuntimeException ex) {
                        log.warn("本地存储位置根目录不可用，跳过该位置批量签名: locationId={}", location.getId(), ex);
                        return Optional.empty();
                    }
                });
                if (locationRoot.isEmpty()) {
                    continue;
                }
                pathResolver.validateRelativePathWithinRoot(locationRoot.get(), reference.getRelativePath());
                results.put(node.getId(), issueDownloadUrl(node, requesterUserId));
            } catch (RuntimeException ex) {
                log.warn("本地文件批量下载地址解析失败，跳过: fileId={}", node.getId(), ex);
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
        String relativeUrl = "/api/v1/public/file-content/" + issued.token();
        return new FileDownloadUrlDto(node.getId(), node.getName(), relativeUrl, issued.expiresAt());
    }

    @Override
    public FileProcessInput createProcessInput(FileNode node) {
        ResolvedContent content = resolve(node);
        String processPath = pathResolver.resolveProcessPath(content.location(), content.reference().getRelativePath());
        // ffmpeg 已统一在后端本机进程内执行；开发环境若 process-path 仍保留容器挂载默认路径
        // （如 /mnt/local-media）而本机实际位于 host-path，则回退到已校验的真实本机路径。
        String effectivePath = isReadableLocalPath(processPath)
                ? processPath
                : content.path().toAbsolutePath().toString();
        return new FileProcessInput(node.getId(), PROVIDER_TYPE, effectivePath);
    }

    private boolean isReadableLocalPath(String candidate) {
        if (candidate == null || candidate.isBlank()) {
            return false;
        }
        try {
            Path path = Path.of(candidate);
            return Files.isRegularFile(path) && Files.isReadable(path);
        } catch (RuntimeException ignored) {
            return false;
        }
    }

    @Override
    public Optional<FileContentResource> findRangeResource(FileNode node) {
        ResolvedContent content = resolve(node);
        try {
            return Optional.of(new FileContentResource(
                    new FileSystemResource(content.path()),
                    node.getName(),
                    Files.size(content.path()),
                    node.getMimeType()
            ));
        } catch (IOException e) {
            throw unavailable();
        }
    }

    @Override
    public MediaDeliveryTarget resolvePlaybackDelivery(
            FileNode node,
            MediaDeliveryTarget.DeliveryContext context
    ) {
        FileContentResource resource = findRangeResource(node).orElseThrow(this::unavailable);
        return new MediaDeliveryTarget.LocalResource(
                resource.resource(),
                resource.fileName(),
                resource.sizeBytes(),
                resource.mimeType()
        );
    }

    /**
     * 本地只读文件同样需要区间读：音乐播放等业务在服务端按 Range 转发字节，
     * 不能退化为整文件加载。
     */
    @Override
    public Optional<FileContentRange> openRange(FileNode node, long offset, long length) {
        ResolvedContent content = resolve(node);
        try {
            long total = Files.size(content.path());
            if (offset < 0 || offset >= total || length <= 0) {
                return Optional.empty();
            }
            // SeekableByteChannel.position 是 O(1) 随机定位；skipNBytes 对 4K 视频
            // 拖到后半段要线性跳过数 GB 字节。
            long boundedLength = Math.min(length, total - offset);
            SeekableByteChannel channel = Files.newByteChannel(content.path(), StandardOpenOption.READ);
            try {
                channel.position(offset);
                return Optional.of(new FileContentRange(
                        new BoundedInputStream(Channels.newInputStream(channel), boundedLength),
                        total
                ));
            } catch (Throwable throwable) {
                try {
                    channel.close();
                } catch (IOException closeException) {
                    throwable.addSuppressed(closeException);
                }
                if (throwable instanceof IOException ioException) {
                    throw ioException;
                }
                throw new IOException(throwable);
            }
        } catch (IOException e) {
            throw unavailable();
        }
    }

    private ResolvedContent resolve(FileNode node) {
        if (!runtimeConfigService.isEnabled()) {
            throw unavailable("本地媒体功能未启用");
        }
        FileContentRef reference = contentRefRepository.findByFileNodeId(node.getId())
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "文件内容引用不存在"));
        StorageLocation location = storageLocationRepository.findById(reference.getStorageLocationId())
                .orElseThrow(() -> unavailable("存储位置不存在"));
        if (!location.isEnabled() || !PROVIDER_TYPE.equals(location.getProviderType())) {
            throw unavailable("存储位置已停用或类型不匹配");
        }
        Path path = pathResolver.resolveFile(location, reference.getRelativePath());
        // 读路径不写 availabilityStatus，可用性由扫描/维护流程更新。
        return new ResolvedContent(reference, location, path);
    }

    private BusinessException unavailable() {
        return unavailable("本地媒体文件当前不可用");
    }

    private BusinessException unavailable(String message) {
        return new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, message);
    }

    private record ResolvedContent(FileContentRef reference, StorageLocation location, Path path) {
    }

    /**
     * 只允许读取指定字节数的包装流，读完即视为流结束。
     */
    private static final class BoundedInputStream extends FilterInputStream {
        private long remaining;

        private BoundedInputStream(InputStream input, long remaining) {
            super(input);
            this.remaining = remaining;
        }

        @Override
        public int read() throws IOException {
            if (remaining <= 0) {
                return -1;
            }
            int value = super.read();
            if (value >= 0) {
                remaining--;
            }
            return value;
        }

        @Override
        public int read(byte[] buffer, int offset, int length) throws IOException {
            if (remaining <= 0) {
                return -1;
            }
            int read = super.read(buffer, offset, (int) Math.min(length, remaining));
            if (read > 0) {
                remaining -= read;
            }
            return read;
        }

        @Override
        public long skip(long count) throws IOException {
            long skipped = super.skip(Math.min(count, remaining));
            remaining -= skipped;
            return skipped;
        }

        @Override
        public int available() throws IOException {
            return (int) Math.min(super.available(), remaining);
        }
    }
}
