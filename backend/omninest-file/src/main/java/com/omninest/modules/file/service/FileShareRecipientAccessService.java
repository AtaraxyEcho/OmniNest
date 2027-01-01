package com.omninest.modules.file.service;

import com.omninest.modules.file.domain.FileNode;
import com.omninest.modules.file.domain.ShareLink;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.file.repository.FileShareRecipientRepository;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Collection;
import java.util.HashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * 定向分享接收人的内容访问判定。
 *
 * <p>定向分享只写 {@code share_links} 与 {@code file_share_recipients}，不写节点的
 * shared 标记或文件权限，因此下载与预览必须按接收关系授权。除直接分享的单文件外，
 * 被分享文件夹的后代也属于授权范围。</p>
 *
 * @author OmniNest
 */
@Service
public class FileShareRecipientAccessService {

    private final FileShareRecipientRepository shareRecipientRepository;
    private final SharedSpaceService sharedSpaceService;

    @Autowired
    public FileShareRecipientAccessService(
            FileShareRecipientRepository shareRecipientRepository,
            SharedSpaceService sharedSpaceService
    ) {
        this.shareRecipientRepository = shareRecipientRepository;
        this.sharedSpaceService = sharedSpaceService;
    }

    FileShareRecipientAccessService(FileShareRecipientRepository shareRecipientRepository) {
        this(shareRecipientRepository, null);
    }

    /**
     * 过滤出当前用户可凭定向分享查看的节点（含只读分享，但排除已禁用、过期或达访问上限的分享）。
     *
     * @param userId 当前用户 ID
     * @param nodes 候选节点
     * @return 可查看节点 ID
     */
    @Transactional(readOnly = true)
    public Set<UUID> filterRecipientAccessible(UUID userId, Collection<FileNode> nodes) {
        return filterRecipientNodes(userId, nodes, false);
    }

    /**
     * 判断当前用户是否可凭定向分享查看单个节点。
     *
     * @param userId 当前用户 ID
     * @param node 文件或文件夹节点
     * @return 可查看时为 true
     */
    @Transactional(readOnly = true)
    public boolean canAccessRecipientNode(UUID userId, FileNode node) {
        return node != null && filterRecipientAccessible(userId, List.of(node)).contains(node.getId());
    }

    /**
     * 过滤出当前用户可凭定向分享直接下载原始内容的节点。
     * 严格排除 {@code allowDownloads=false}、已达 {@code maxAccessCount} 及带提取密码的分享。
     *
     * @param userId 当前用户 ID
     * @param nodes 候选节点
     * @return 可下载节点 ID
     */
    @Transactional(readOnly = true)
    public Set<UUID> filterRecipientDownloadable(UUID userId, Collection<FileNode> nodes) {
        return filterRecipientNodes(userId, nodes, true);
    }

    /**
     * 判断当前用户是否可凭定向分享直接下载单个节点。
     *
     * @param userId 当前用户 ID
     * @param node 文件或文件夹节点
     * @return 允许下载时为 true
     */
    @Transactional(readOnly = true)
    public boolean canDownloadRecipientNode(UUID userId, FileNode node) {
        return node != null && filterRecipientDownloadable(userId, List.of(node)).contains(node.getId());
    }

    private Set<UUID> filterRecipientNodes(
            UUID userId,
            Collection<FileNode> nodes,
            boolean requireDownloadPermission
    ) {
        if (userId == null || nodes == null || nodes.isEmpty()) {
            return Set.of();
        }
        Map<UUID, FileNode> candidatesById = new HashMap<>();
        for (FileNode node : nodes) {
            if (node != null && !node.isDeleted() && !Objects.equals(node.getOwnerUserId(), userId)) {
                candidatesById.put(node.getId(), node);
            }
        }
        if (candidatesById.isEmpty()) {
            return Set.of();
        }

        Set<UUID> accessible = new LinkedHashSet<>();
        addDirectFileShares(userId, candidatesById, accessible, requireDownloadPermission);
        addAncestorFolderShares(userId, candidatesById, accessible, requireDownloadPermission);
        return accessible;
    }

    private void addDirectFileShares(
            UUID userId,
            Map<UUID, FileNode> candidatesById,
            Set<UUID> accessible,
            boolean requireDownloadPermission
    ) {
        List<UUID> candidateIds = new ArrayList<>(candidatesById.keySet());
        List<Object[]> pairs = requireDownloadPermission
                ? shareRecipientRepository.findDownloadableFileSharePairs(userId, candidateIds)
                : shareRecipientRepository.findActiveFileSharePairs(userId, candidateIds);
        Map<UUID, Boolean> sharedOwnerAllowedCache = new HashMap<>();
        for (Object[] pair : pairs) {
            UUID resourceId = (UUID) pair[0];
            UUID ownerUserId = (UUID) pair[1];
            FileNode node = candidatesById.get(resourceId);
            if (node != null && Objects.equals(ownerUserId, node.getOwnerUserId())) {
                // 共享空间关闭或分享者失去共享空间下载权后，既有定向分享不得继续放行共享文件。
                if (node.getSpaceType() == SpaceType.SHARED && sharedSpaceService != null) {
                    boolean ownerAllowed = sharedOwnerAllowedCache.computeIfAbsent(
                            ownerUserId, sharedSpaceService::canDownload);
                    if (!ownerAllowed) {
                        continue;
                    }
                }
                accessible.add(resourceId);
            }
        }
    }

    private void addAncestorFolderShares(
            UUID userId,
            Map<UUID, FileNode> candidatesById,
            Set<UUID> accessible,
            boolean requireDownloadPermission
    ) {
        List<Object[]> roots = requireDownloadPermission
                ? shareRecipientRepository.findDownloadableFolderShareRoots(userId, SpaceType.PERSONAL)
                : shareRecipientRepository.findActiveFolderShareRoots(userId, SpaceType.PERSONAL);
        Instant now = Instant.now();
        for (Object[] row : roots) {
            ShareLink link = (ShareLink) row[0];
            String rootPath = (String) row[1];
            if (link == null
                    || !isEligible(link, now, requireDownloadPermission)
                    || rootPath == null
                    || rootPath.isBlank()) {
                continue;
            }
            for (Map.Entry<UUID, FileNode> entry : candidatesById.entrySet()) {
                FileNode node = entry.getValue();
                // 个人空间目录分享只授权个人空间后代：共享空间可能由同一用户上传
                // 同名路径，前缀命中会把共享空间子树一并放行。
                if (node.getSpaceType() != SpaceType.PERSONAL
                        || !Objects.equals(link.getOwnerUserId(), node.getOwnerUserId())
                        || node.getNormalizedPath() == null) {
                    continue;
                }
                String path = node.getNormalizedPath();
                if (path.equals(rootPath) || path.startsWith(rootPath + "/")) {
                    accessible.add(entry.getKey());
                }
            }
        }
    }

    private boolean isEligible(ShareLink link, Instant now, boolean requireDownloadPermission) {
        if (link.getDisabledAt() != null) {
            return false;
        }
        if (link.getExpiresAt() != null && !link.getExpiresAt().isAfter(now)) {
            return false;
        }
        if (link.getMaxAccessCount() != null && link.getAccessCount() >= link.getMaxAccessCount()) {
            return false;
        }
        // 带提取码的分享无论预览还是下载都必须经口令校验流程，禁止凭接收人身份免密直读元数据或字节流。
        if (link.getPasswordHash() != null && !link.getPasswordHash().isBlank()) {
            return false;
        }
        if (requireDownloadPermission && !link.isAllowDownloads()) {
            return false;
        }
        return true;
    }
}
