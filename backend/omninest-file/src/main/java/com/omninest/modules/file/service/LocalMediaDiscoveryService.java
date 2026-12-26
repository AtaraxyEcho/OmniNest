package com.omninest.modules.file.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.modules.file.domain.StorageLocation;
import com.omninest.modules.file.dto.LocalMediaDiscoveredFile;
import com.omninest.modules.file.dto.LocalMediaDiscoveryResult;
import java.io.IOException;
import java.nio.file.FileVisitOption;
import java.nio.file.FileVisitResult;
import java.nio.file.Files;
import java.nio.file.LinkOption;
import java.nio.file.Path;
import java.nio.file.SimpleFileVisitor;
import java.nio.file.attribute.BasicFileAttributes;
import java.util.EnumSet;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;
import java.util.function.Consumer;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

/**
 * 以有界流方式遍历本地或远程只读媒体目录，不创建 FileNode 或媒体实体。
 */
@Service
public class LocalMediaDiscoveryService {
    private static final Set<String> VIDEO_EXTENSIONS = Set.of(
            "mp4", "m4v", "mov", "mkv", "webm", "avi", "wmv", "flv", "ts", "m2ts", "3gp"
    );

    private final StorageLocationService storageLocationService;
    private final LocalMediaPathResolver pathResolver;
    private final LocalMediaRuntimeConfigService runtimeConfigService;
    private final RemoteMediaDiscoveryService remoteMediaDiscoveryService;

    @Autowired
    public LocalMediaDiscoveryService(
            StorageLocationService storageLocationService,
            LocalMediaPathResolver pathResolver,
            LocalMediaRuntimeConfigService runtimeConfigService,
            RemoteMediaDiscoveryService remoteMediaDiscoveryService
    ) {
        this.storageLocationService = storageLocationService;
        this.pathResolver = pathResolver;
        this.runtimeConfigService = runtimeConfigService;
        this.remoteMediaDiscoveryService = remoteMediaDiscoveryService;
    }

    /** 兼容旧单测的 3 参构造器。 */
    public LocalMediaDiscoveryService(
            StorageLocationService storageLocationService,
            LocalMediaPathResolver pathResolver,
            LocalMediaRuntimeConfigService runtimeConfigService
    ) {
        this(storageLocationService, pathResolver, runtimeConfigService, null);
    }

    /**
     * 流式发现来源下的视频文件（自动按存储位置提供者分发本地或远程发现）。
     *
     * @param ownerUserId 当前用户
     * @param storageLocationId 存储位置
     * @param sourceRelativeRoot 来源相对根
     * @param visitor 每发现一个视频立即回调
     * @return 遍历汇总
     */
    public LocalMediaDiscoveryResult discover(
            UUID ownerUserId,
            UUID storageLocationId,
            String sourceRelativeRoot,
            Consumer<LocalMediaDiscoveredFile> visitor
    ) {
        StorageLocation location = storageLocationService.requireAccessibleLocation(ownerUserId, storageLocationId);
        if (StorageLocationService.isRemoteProvider(location.getProviderType())) {
            if (remoteMediaDiscoveryService == null) {
                throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "远程媒体发现服务未就绪");
            }
            return remoteMediaDiscoveryService.discover(location, sourceRelativeRoot, visitor);
        }
        Path locationRoot = pathResolver.resolveLocationRoot(location);
        Path scanRoot = pathResolver.resolveDirectory(location, sourceRelativeRoot);
        int maxScanDepth = runtimeConfigService.maxScanDepth();
        int maxFilesPerScan = runtimeConfigService.maxFilesPerScan();
        int[] counters = new int[2];
        try {
            // 使用 walkFileTree 显式跳过符号链接与 Windows NTFS Junction（attrs.isOther()），防止遍历逃逸。
            Files.walkFileTree(
                    scanRoot,
                    EnumSet.noneOf(FileVisitOption.class),
                    maxScanDepth,
                    new SimpleFileVisitor<>() {
                        @Override
                        public FileVisitResult preVisitDirectory(Path dir, BasicFileAttributes attrs) {
                            if (attrs.isSymbolicLink() || attrs.isOther()) {
                                return FileVisitResult.SKIP_SUBTREE;
                            }
                            return FileVisitResult.CONTINUE;
                        }

                        @Override
                        public FileVisitResult visitFile(Path path, BasicFileAttributes attrs) {
                            if (!attrs.isRegularFile() || attrs.isSymbolicLink() || attrs.isOther()) {
                                return FileVisitResult.CONTINUE;
                            }
                            counters[0]++;
                            if (counters[0] > maxFilesPerScan) {
                                throw new BusinessException(ErrorCode.FILE_SIZE_EXCEEDED, "本地媒体发现文件数量超过扫描限制");
                            }
                            if (isVideoFile(path)) {
                                visitor.accept(describe(locationRoot, path));
                                counters[1]++;
                            }
                            return FileVisitResult.CONTINUE;
                        }

                        @Override
                        public FileVisitResult visitFileFailed(Path file, IOException exc) {
                            return FileVisitResult.CONTINUE;
                        }
                    }
            );
            return new LocalMediaDiscoveryResult(counters[0], counters[1]);
        } catch (BusinessException e) {
            throw e;
        } catch (IOException e) {
            throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "本地媒体目录发现失败");
        }
    }

    private LocalMediaDiscoveredFile describe(Path locationRoot, Path path) {
        try {
            Path realPath = path.toRealPath(LinkOption.NOFOLLOW_LINKS);
            if (!realPath.startsWith(locationRoot)) {
                throw new BusinessException(ErrorCode.FILE_PATH_INVALID, "本地媒体文件超出存储位置目录");
            }
            BasicFileAttributes attributes = Files.readAttributes(
                    realPath,
                    BasicFileAttributes.class,
                    LinkOption.NOFOLLOW_LINKS
            );
            String relativePath = locationRoot.relativize(realPath).toString().replace('\\', '/');
            return new LocalMediaDiscoveredFile(
                    relativePath,
                    realPath.getFileName().toString(),
                    attributes.size(),
                    attributes.lastModifiedTime().toInstant(),
                    attributes.size() + ":" + attributes.lastModifiedTime().toMillis()
            );
        } catch (IOException e) {
            throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "本地媒体文件属性读取失败");
        }
    }

    private boolean isVideoFile(Path path) {
        String name = path.getFileName().toString();
        int dot = name.lastIndexOf('.');
        if (dot < 0 || dot == name.length() - 1) {
            return false;
        }
        return VIDEO_EXTENSIONS.contains(name.substring(dot + 1).toLowerCase(Locale.ROOT));
    }
}
