package com.omninest.modules.file.service;

import com.omninest.common.audit.AdminAuditRecorder;
import com.omninest.common.cache.ReadThroughCache;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.modules.file.domain.FileNode;
import com.omninest.modules.file.domain.NodeType;
import com.omninest.modules.file.domain.ShareLink;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.file.dto.FileNodeDto;
import com.omninest.modules.file.dto.ShareTransferRequest;
import com.omninest.modules.file.dto.ShareTransferResult;
import com.omninest.modules.file.repository.FileNodeRepository;
import com.omninest.modules.file.repository.FileShareRecipientRepository;
import com.omninest.modules.file.repository.ShareLinkRepository;
import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * 定向分享转存服务。
 *
 * <p>shareId 只是定位入口，授权必须同时满足真实接收关系、分享下载能力与链接状态。
 * 转存复用文件复制、配额和同步机制，并在同一数据库事务内写入审计；全过程不签发或复制
 * 分享令牌，也不发起对象存储或本地文件 IO。</p>
 *
 * @author OmniNest
 */
@Service
public class FileShareTransferService {

    private static final String SHARE_LINK_CACHE_PREFIX = "omninest:share:link:";

    private final FileShareRecipientRepository shareRecipientRepository;
    private final ShareLinkRepository shareLinkRepository;
    private final FileNodeRepository fileNodeRepository;
    private final FileManagerService fileManagerService;
    private final AdminAuditRecorder adminAuditRecorder;
    private final TransactionTemplate transactionTemplate;
    private final ReadThroughCache readThroughCache;

    @Autowired
    public FileShareTransferService(
            FileShareRecipientRepository shareRecipientRepository,
            ShareLinkRepository shareLinkRepository,
            FileNodeRepository fileNodeRepository,
            FileManagerService fileManagerService,
            AdminAuditRecorder adminAuditRecorder,
            TransactionTemplate transactionTemplate,
            ReadThroughCache readThroughCache
    ) {
        this.shareRecipientRepository = shareRecipientRepository;
        this.shareLinkRepository = shareLinkRepository;
        this.fileNodeRepository = fileNodeRepository;
        this.fileManagerService = fileManagerService;
        this.adminAuditRecorder = adminAuditRecorder;
        this.transactionTemplate = transactionTemplate;
        this.readThroughCache = readThroughCache;
    }

    FileShareTransferService(
            FileShareRecipientRepository shareRecipientRepository,
            ShareLinkRepository shareLinkRepository,
            FileNodeRepository fileNodeRepository,
            FileManagerService fileManagerService,
            AdminAuditRecorder adminAuditRecorder,
            TransactionTemplate transactionTemplate
    ) {
        this(shareRecipientRepository, shareLinkRepository, fileNodeRepository,
                fileManagerService, adminAuditRecorder, transactionTemplate, null);
    }

    /**
     * 将定向分享给当前用户的个人空间节点转存到其个人空间。
     *
     * @param userId  当前登录用户 ID
     * @param shareId 分享链接 ID
     * @param request 目标目录请求，可为空
     * @return 接收者新创建的副本摘要
     */
    public ShareTransferResult transfer(UUID userId, UUID shareId, ShareTransferRequest request) {
        return transactionTemplate.execute(status -> transferInTransaction(userId, shareId, request));
    }

    private ShareTransferResult transferInTransaction(
            UUID userId,
            UUID shareId,
            ShareTransferRequest request
    ) {
        // 先查接收关系，避免非接收者仅凭 shareId 探测他人私人分享的存在性。
        if (!shareRecipientRepository.existsByShareLink_IdAndRecipientUserId(shareId, userId)) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "该分享不是分享给你的");
        }
        ShareLink link = shareLinkRepository.findByIdForUpdate(shareId)
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "分享链接不存在"));
        requireTransferable(link, Instant.now());
        if (link.getPasswordHash() != null && !link.getPasswordHash().isBlank()) {
            throw new BusinessException(ErrorCode.SHARE_PASSWORD_REQUIRED, "该分享需要访问密码，请通过分享口令验证后转存");
        }
        if (!link.isAllowDownloads()) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "分享所有者已禁止下载和转存");
        }

        // 不在此处先对 file_nodes 加 FOR UPDATE 行锁：下游 copyNodeFromShare 会按全局一致序先获取目录树锁
        // 再重载源节点；先锁行再拿目录树锁会与属主并发重命名/移动/删除形成 AB-BA 死锁。
        FileNode source = fileNodeRepository.findByIdAndOwnerUserIdAndDeletedFalse(
                        link.getResourceId(), link.getOwnerUserId())
                .filter(node -> !node.isDeleted())
                .filter(node -> node.getSpaceType() == SpaceType.PERSONAL)
                .filter(node -> Objects.equals(node.getNodeType(), link.getResourceType()))
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "分享源文件不存在或已被删除"));

        // 条件更新在数据库内复核撤销、过期与剩余次数，避免并发转存共同越过上限。
        if (shareLinkRepository.consumeAccess(shareId, Instant.now()) == 0) {
            ShareLink current = shareLinkRepository.findByIdForUpdate(shareId)
                    .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "分享链接不存在"));
            requireTransferable(current, Instant.now());
            throw new BusinessException(ErrorCode.CONFLICT, "分享链接访问次数已达上限");
        }
        invalidateShareCacheAfterCommit(link.getTokenHash());

        UUID targetParentId = request != null ? request.targetParentId() : null;
        FileNodeDto copied = fileManagerService.copyNodeFromShare(userId, source, targetParentId);
        Map<String, Object> metadata = new LinkedHashMap<>();
        metadata.put("recipientUserId", userId);
        metadata.put("sourceOwnerUserId", link.getOwnerUserId());
        metadata.put("sourceNodeId", source.getId());
        metadata.put("targetNodeId", copied.id());
        if (targetParentId != null) {
            metadata.put("targetParentId", targetParentId);
        }
        adminAuditRecorder.recordWithMetadata(
                userId,
                "FILE_SHARE_TRANSFER",
                "FILE_SHARE",
                shareId,
                Map.copyOf(metadata)
        );
        return new ShareTransferResult(copied.id(), copied.name(), copied.nodeType(), copied.sizeBytes());
    }

    private void requireTransferable(ShareLink link, Instant now) {
        if (link.getDisabledAt() != null) {
            throw new BusinessException(ErrorCode.CONFLICT, "分享链接已撤销");
        }
        if (link.getExpiresAt() != null && !link.getExpiresAt().isAfter(now)) {
            throw new BusinessException(ErrorCode.CONFLICT, "分享链接已过期");
        }
        if (link.getMaxAccessCount() != null && link.getAccessCount() >= link.getMaxAccessCount()) {
            throw new BusinessException(ErrorCode.CONFLICT, "分享链接访问次数已达上限");
        }
        if (!NodeType.FILE.getValue().equals(link.getResourceType())
                && !NodeType.FOLDER.getValue().equals(link.getResourceType())) {
            throw new BusinessException(ErrorCode.CONFLICT, "分享资源类型无效");
        }
    }

    private void invalidateShareCacheAfterCommit(String tokenHash) {
        if (readThroughCache == null || tokenHash == null || tokenHash.isBlank()) {
            return;
        }
        String cacheKey = SHARE_LINK_CACHE_PREFIX + tokenHash;
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    readThroughCache.invalidate(cacheKey);
                }
            });
            return;
        }
        readThroughCache.invalidate(cacheKey);
    }
}
