package com.omninest.modules.file.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.rclone.RcloneGateway;
import com.omninest.common.storage.ExternalS3Gateway;
import com.omninest.modules.file.domain.ExternalStorageStatus;
import com.omninest.modules.file.domain.StorageExternalAccount;
import com.omninest.modules.file.domain.StorageLocation;
import com.omninest.modules.file.dto.LocalMediaDiscoveredFile;
import com.omninest.modules.file.dto.LocalMediaDiscoveryResult;
import com.omninest.modules.file.repository.StorageExternalAccountRepository;
import java.time.Instant;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;
import java.util.function.Consumer;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;

/**
 * 远程只读存储位置（{@code S3_EXTERNAL} / {@code RCLONE_EXTERNAL}）流式媒体发现服务。
 *
 * <p>单次分页或递归列表即可同时带回相对路径、大小、修改时间与 ETag，彻底避免 Apply 阶段
 * 逐文件发起远端 {@code HEAD/stat} 产生 N+1 网络放大与云盘限流。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class RemoteMediaDiscoveryService {

    private static final int S3_LIST_PAGE_SIZE = 1000;
    private static final Set<String> VIDEO_EXTENSIONS = Set.of(
            "mp4", "m4v", "mov", "mkv", "webm", "avi", "wmv", "flv", "ts", "m2ts", "3gp"
    );

    private final StorageExternalAccountRepository externalAccountRepository;
    private final ExternalS3ConfigResolver s3ConfigResolver;
    private final ExternalS3Gateway externalS3Gateway;
    private final ExternalStorageService externalStorageService;
    private final RcloneContentProvider rcloneContentProvider;
    private final RcloneGateway rcloneGateway;
    private final LocalMediaRuntimeConfigService runtimeConfigService;

    /**
     * 发现远程存储位置指定来源目录下的全部视频文件。
     *
     * @param location 远程存储位置
     * @param sourceRelativeRoot 来源相对根目录（相对存储位置根）
     * @param visitor 每发现一个视频文件回调一次
     * @return 发现统计
     */
    public LocalMediaDiscoveryResult discover(
            StorageLocation location,
            String sourceRelativeRoot,
            Consumer<LocalMediaDiscoveredFile> visitor
    ) {
        String sourceRoot = RemoteStoragePathNormalizer.normalizeOptionalSubPath(sourceRelativeRoot);
        String fullScanDir = RemoteStoragePathNormalizer.join(location.getRelativeRoot(), sourceRoot);
        String locationRootPrefix = normalizePrefix(location.getRelativeRoot());
        int maxFiles = Math.max(1, runtimeConfigService.maxFilesPerScan());

        if (S3ExternalContentProvider.PROVIDER_TYPE.equals(location.getProviderType())) {
            return discoverS3(location, fullScanDir, locationRootPrefix, maxFiles, visitor);
        }
        if (RcloneContentProvider.PROVIDER_TYPE.equals(location.getProviderType())) {
            return discoverRclone(location, sourceRoot, fullScanDir, maxFiles, visitor);
        }
        throw new BusinessException(ErrorCode.PARAM_ERROR, "不支持的远程存储提供者类型");
    }

    private LocalMediaDiscoveryResult discoverS3(
            StorageLocation location,
            String fullScanDir,
            String locationRootPrefix,
            int maxFiles,
            Consumer<LocalMediaDiscoveredFile> visitor
    ) {
        StorageExternalAccount account = s3ConfigResolver.requireActiveS3Account(location.getExternalAccountId());
        ExternalS3ConfigResolver.ResolvedS3Prefix resolved =
                s3ConfigResolver.resolvePrefixTarget(account, fullScanDir);
        if (resolved.bucketSelectionRequired()) {
            throw new BusinessException(
                    ErrorCode.CONFIG_VALUE_INVALID,
                    "外部 S3 账户未指定默认存储桶，请在存储位置或媒体库根目录中指定桶名"
            );
        }
        String locationPrefixInBucket = resolveLocationPrefixInBucket(account, location, resolved.config().bucket());
        boolean prependBucketToRelativePath = shouldPrependBucketToRelativePath(account, location);
        int scanned = 0;
        int videos = 0;
        String continuationToken = null;
        do {
            ExternalS3Gateway.ExternalS3ListPage page = externalS3Gateway.listObjects(
                    resolved.config(),
                    resolved.prefix(),
                    null,
                    continuationToken,
                    S3_LIST_PAGE_SIZE
            );
            for (ExternalS3Gateway.ExternalS3ObjectMeta object : page.objects()) {
                String key = object.key();
                if (key == null || key.isBlank() || key.endsWith("/")) {
                    continue;
                }
                scanned++;
                if (scanned > maxFiles) {
                    throw new BusinessException(ErrorCode.FILE_SIZE_EXCEEDED, "远程媒体发现文件数量超过扫描限制");
                }
                String fileName = extractFileName(key);
                if (!isVideoFileName(fileName)) {
                    continue;
                }
                String relativePath = stripPrefix(key, locationPrefixInBucket);
                if (relativePath.isBlank()) {
                    continue;
                }
                if (prependBucketToRelativePath) {
                    relativePath = resolved.config().bucket() + "/" + relativePath;
                }
                Instant modifiedAt = object.lastModified() != null ? object.lastModified() : Instant.EPOCH;
                String etag = (object.etag() != null && !object.etag().isBlank())
                        ? object.etag()
                        : object.sizeBytes() + ":" + modifiedAt.toEpochMilli();
                visitor.accept(new LocalMediaDiscoveredFile(
                        relativePath,
                        fileName,
                        object.sizeBytes(),
                        modifiedAt,
                        etag
                ));
                videos++;
            }
            continuationToken = page.truncated() ? page.nextContinuationToken() : null;
        } while (continuationToken != null);
        return new LocalMediaDiscoveryResult(scanned, videos);
    }

    private LocalMediaDiscoveryResult discoverRclone(
            StorageLocation location,
            String sourceRootWithinLocation,
            String fullScanDir,
            int maxFiles,
            Consumer<LocalMediaDiscoveredFile> visitor
    ) {
        StorageExternalAccount account = requireActiveAccount(location.getExternalAccountId());
        rcloneContentProvider.ensureRemoteReady(account);
        // 将待扫描目录直接拼入 fs（remote:fullScanDir）并传 remote=""：
        // rclone operations/list 返回的 Path 严格相对于 fs 根，避免再拼 sourceRootWithinLocation 时前缀重复。
        String remoteRoot = RemoteStoragePathNormalizer.normalizeOptionalSubPath(fullScanDir);
        String fs = externalStorageService.toRemoteName(account) + ":" + remoteRoot;
        List<RcloneGateway.DirectoryEntry> entries =
                rcloneGateway.listDirectoryRecursive(fs, "", false);
        int scanned = 0;
        int videos = 0;
        for (RcloneGateway.DirectoryEntry entry : entries) {
            if (entry.directory()) {
                continue;
            }
            scanned++;
            if (scanned > maxFiles) {
                throw new BusinessException(ErrorCode.FILE_SIZE_EXCEEDED, "远程媒体发现文件数量超过扫描限制");
            }
            String rawPath = entry.path() != null && !entry.path().isBlank() ? entry.path() : entry.name();
            if (rawPath == null || rawPath.isBlank()) {
                continue;
            }
            String normalizedEntryPath = RemoteStoragePathNormalizer.normalizeOptionalSubPath(rawPath);
            String relativePath = sourceRootWithinLocation.isEmpty()
                    ? normalizedEntryPath
                    : sourceRootWithinLocation + "/" + normalizedEntryPath;
            String fileName = entry.name() != null && !entry.name().isBlank()
                    ? entry.name().trim()
                    : extractFileName(relativePath);
            if (!isVideoFileName(fileName)) {
                continue;
            }
            Instant modifiedAt = entry.modifiedAt() != null ? entry.modifiedAt() : Instant.EPOCH;
            String etag = (entry.hash() != null && !entry.hash().isBlank())
                    ? entry.hash()
                    : entry.sizeBytes() + ":" + modifiedAt.toEpochMilli();
            visitor.accept(new LocalMediaDiscoveredFile(
                    relativePath,
                    fileName,
                    entry.sizeBytes(),
                    modifiedAt,
                    etag
            ));
            videos++;
        }
        return new LocalMediaDiscoveryResult(scanned, videos);
    }

    private boolean shouldPrependBucketToRelativePath(
            StorageExternalAccount account,
            StorageLocation location
    ) {
        String locRoot = RemoteStoragePathNormalizer.normalizeOptionalSubPath(location.getRelativeRoot());
        if (!locRoot.isEmpty()) {
            return false;
        }
        // 未在凭据中固定默认 bucket 且位置根为 "." 时，S3 首段桶名属于相对路径的一部分，必须保留。
        return s3ConfigResolver.resolvePrefixTarget(account, "").bucketSelectionRequired();
    }

    private String resolveLocationPrefixInBucket(
            StorageExternalAccount account,
            StorageLocation location,
            String resolvedBucket
    ) {
        String locRoot = RemoteStoragePathNormalizer.normalizeOptionalSubPath(location.getRelativeRoot());
        if (locRoot.isEmpty()) {
            return "";
        }
        ExternalS3ConfigResolver.ResolvedS3Prefix rootResolved =
                s3ConfigResolver.resolvePrefixTarget(account, locRoot);
        if (!rootResolved.bucketSelectionRequired()
                && rootResolved.config() != null
                && resolvedBucket.equals(rootResolved.config().bucket())) {
            return rootResolved.prefix();
        }
        return "";
    }

    private StorageExternalAccount requireActiveAccount(UUID accountId) {
        if (accountId == null) {
            throw new BusinessException(ErrorCode.CONFIG_VALUE_INVALID, "远程存储位置未关联外部存储账户");
        }
        StorageExternalAccount account = externalAccountRepository.findById(accountId)
                .orElseThrow(() -> new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "关联的外部存储账户不存在"));
        if (!ExternalStorageStatus.ACTIVE.getValue().equals(account.getStatus())) {
            throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "关联的外部存储账户已停用");
        }
        return account;
    }

    private static String normalizePrefix(String rawRoot) {
        String clean = RemoteStoragePathNormalizer.normalizeOptionalSubPath(rawRoot);
        return clean.isEmpty() ? "" : clean + "/";
    }

    private static String stripPrefix(String key, String prefix) {
        String cleaned = RemoteStoragePathNormalizer.normalizeOptionalSubPath(key);
        if (prefix != null && !prefix.isEmpty() && cleaned.startsWith(prefix)) {
            return cleaned.substring(prefix.length());
        }
        return cleaned;
    }

    private static String extractFileName(String path) {
        int slash = path.lastIndexOf('/');
        return slash < 0 ? path : path.substring(slash + 1);
    }

    private static boolean isVideoFileName(String fileName) {
        if (fileName == null || fileName.isBlank()) {
            return false;
        }
        int dot = fileName.lastIndexOf('.');
        if (dot < 0 || dot == fileName.length() - 1) {
            return false;
        }
        return VIDEO_EXTENSIONS.contains(fileName.substring(dot + 1).toLowerCase(Locale.ROOT));
    }
}
