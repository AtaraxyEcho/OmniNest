package com.omninest.modules.file.service;

import com.omninest.common.api.PageClamps;
import com.omninest.common.api.PageResponse;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.rclone.RcloneGateway;
import com.omninest.common.storage.ExternalS3Gateway;
import com.omninest.modules.file.domain.ExternalStorageStatus;
import com.omninest.modules.file.domain.StorageExternalAccount;
import com.omninest.modules.file.domain.StorageLocation;
import com.omninest.modules.file.dto.StorageLocationDtos.StorageDirectoryDto;
import com.omninest.modules.file.repository.StorageExternalAccountRepository;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;

/**
 * 远程只读存储位置目录浏览与可用性探测服务（覆盖 {@code S3_EXTERNAL} 与 {@code RCLONE_EXTERNAL}）。
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class RemoteStorageDirectoryService {

    private static final int S3_LIST_PAGE_LIMIT = 1000;

    private final StorageExternalAccountRepository externalAccountRepository;
    private final ExternalS3ConfigResolver s3ConfigResolver;
    private final ExternalS3Gateway externalS3Gateway;
    private final ExternalStorageService externalStorageService;
    private final RcloneContentProvider rcloneContentProvider;
    private final RcloneGateway rcloneGateway;

    /**
     * 判断存储位置是否为远程引用提供者。
     *
     * @param location 存储位置
     * @return 为 {@code S3_EXTERNAL} 或 {@code RCLONE_EXTERNAL} 时返回 true
     */
    public boolean isRemoteLocation(StorageLocation location) {
        if (location == null) {
            return false;
        }
        String provider = location.getProviderType();
        return S3ExternalContentProvider.PROVIDER_TYPE.equals(provider)
                || RcloneContentProvider.PROVIDER_TYPE.equals(provider);
    }

    /**
     * 快速检查远程存储位置对应的外部账户是否处于可用状态（不发起慢网络探测，避免列表接口阻塞）。
     *
     * @param location 远程存储位置
     * @return 关联外部账户存在且 ACTIVE 时返回 true
     */
    public boolean isAccountActive(StorageLocation location) {
        if (location == null || location.getExternalAccountId() == null) {
            return false;
        }
        return externalAccountRepository.findById(location.getExternalAccountId())
                .map(account -> ExternalStorageStatus.ACTIVE.getValue().equals(account.getStatus()))
                .orElse(false);
    }

    /**
     * 校验远程存储位置的外部账户与根目录配置是否合法可用。
     *
     * @param location 远程存储位置
     */
    public void validateRemoteLocation(StorageLocation location) {
        UUID accountId = location.getExternalAccountId();
        if (accountId == null) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "远程存储位置必须绑定外部存储账户");
        }
        if (S3ExternalContentProvider.PROVIDER_TYPE.equals(location.getProviderType())) {
            StorageExternalAccount account = s3ConfigResolver.requireActiveS3Account(accountId);
            String root = RemoteStoragePathNormalizer.normalizeRoot(location.getRelativeRoot());
            String fullDir = ".".equals(root) ? "" : root;
            s3ConfigResolver.resolvePrefixTarget(account, fullDir);
            return;
        }
        if (RcloneContentProvider.PROVIDER_TYPE.equals(location.getProviderType())) {
            StorageExternalAccount account = requireActiveAccount(accountId);
            externalStorageService.validateEndpointSafety(account);
            return;
        }
        throw new BusinessException(ErrorCode.PARAM_ERROR, "不支持的远程存储提供者类型");
    }

    /**
     * 懒加载远程存储位置指定目录下的直接子目录。
     *
     * @param location 远程存储位置
     * @param parentRelativePath 存储位置内相对目录路径
     * @param page 页码（从 0 开始）
     * @param size 每页大小
     * @return 子目录分页列表
     */
    public PageResponse<StorageDirectoryDto> listChildren(
            StorageLocation location,
            String parentRelativePath,
            int page,
            int size
    ) {
        int safePage = Math.max(0, page);
        int safeSize = PageClamps.safeSize(size);
        String parent = RemoteStoragePathNormalizer.normalizeOptionalSubPath(parentRelativePath);
        String fullDir = RemoteStoragePathNormalizer.join(location.getRelativeRoot(), parent);

        List<StorageDirectoryDto> directories;
        if (S3ExternalContentProvider.PROVIDER_TYPE.equals(location.getProviderType())) {
            directories = listS3Directories(location, parent, fullDir);
        } else if (RcloneContentProvider.PROVIDER_TYPE.equals(location.getProviderType())) {
            directories = listRcloneDirectories(location, parent, fullDir);
        } else {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "不支持的远程存储提供者类型");
        }
        List<StorageDirectoryDto> sorted = directories.stream()
                .sorted(Comparator.comparing(StorageDirectoryDto::name, String.CASE_INSENSITIVE_ORDER))
                .toList();
        List<StorageDirectoryDto> sliced = PageClamps.slice(sorted, safePage, safeSize);
        return PageResponse.of(sliced, safePage, safeSize, sorted.size());
    }

    private List<StorageDirectoryDto> listS3Directories(
            StorageLocation location,
            String parentWithinLocation,
            String fullDir
    ) {
        StorageExternalAccount account = s3ConfigResolver.requireActiveS3Account(location.getExternalAccountId());
        ExternalS3ConfigResolver.ResolvedS3Prefix resolved = s3ConfigResolver.resolvePrefixTarget(account, fullDir);
        if (resolved.bucketSelectionRequired()) {
            // 未在凭据中固定 bucket 且处于根路径时，借助 rclone 列举桶列表作为顶级目录。
            return listRcloneDirectories(location, parentWithinLocation, fullDir);
        }
        List<StorageDirectoryDto> results = new ArrayList<>();
        String continuationToken = null;
        do {
            ExternalS3Gateway.ExternalS3ListPage page = externalS3Gateway.listObjects(
                    resolved.config(),
                    resolved.prefix(),
                    "/",
                    continuationToken,
                    S3_LIST_PAGE_LIMIT
            );
            for (String commonPrefix : page.commonPrefixes()) {
                String trimmed = commonPrefix.endsWith("/")
                        ? commonPrefix.substring(0, commonPrefix.length() - 1)
                        : commonPrefix;
                String basePrefix = resolved.prefix();
                String childName = trimmed.startsWith(basePrefix)
                        ? trimmed.substring(basePrefix.length())
                        : trimmed;
                if (childName.isBlank()) {
                    continue;
                }
                String relPath = parentWithinLocation.isEmpty()
                        ? childName
                        : parentWithinLocation + "/" + childName;
                results.add(new StorageDirectoryDto(relPath, childName, relPath, true));
            }
            continuationToken = page.truncated() ? page.nextContinuationToken() : null;
        } while (continuationToken != null && results.size() < 5000);
        return results;
    }

    private List<StorageDirectoryDto> listRcloneDirectories(
            StorageLocation location,
            String parentWithinLocation,
            String fullDir
    ) {
        StorageExternalAccount account = requireActiveAccount(location.getExternalAccountId());
        rcloneContentProvider.ensureRemoteReady(account);
        String fs = externalStorageService.toRemoteName(account) + ":";
        List<RcloneGateway.DirectoryEntry> entries = rcloneGateway.listDirectory(fs, fullDir, false);
        List<StorageDirectoryDto> results = new ArrayList<>();
        for (RcloneGateway.DirectoryEntry entry : entries) {
            if (!entry.directory() || entry.name() == null || entry.name().isBlank()) {
                continue;
            }
            String childName = entry.name().trim();
            String relPath = parentWithinLocation.isEmpty()
                    ? childName
                    : parentWithinLocation + "/" + childName;
            results.add(new StorageDirectoryDto(relPath, childName, relPath, true));
        }
        return results;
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
}
