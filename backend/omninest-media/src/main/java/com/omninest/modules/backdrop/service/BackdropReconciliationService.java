package com.omninest.modules.backdrop.service;

import com.omninest.modules.backdrop.domain.BackdropAsset;
import com.omninest.modules.backdrop.domain.BackdropAssetStatus;
import com.omninest.modules.backdrop.repository.BackdropAssetRepository;
import com.omninest.modules.file.service.DerivedAssetStorageService;
import com.omninest.modules.quota.service.StorageQuotaService;
import java.time.Duration;
import java.time.Instant;
import java.util.HashSet;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;

/**
 * 背景库对账服务。
 *
 * <p>仅作为灾难恢复与进程异常后的兜底机制,不承担正常上传链路职责。三类检查:
 * 孤儿派生节点(MinIO/节点存在但素材行不存在)立即清理;素材行存在但原始对象缺失的标记 FAILED;
 * 卡死超过阈值且无进行中安全扫描任务的 PROCESSING 依据 ORIGINAL 节点存在性自愈或标记 FAILED。
 * 自愈必须能回填原始节点引用并结算预留配额,无法恢复时标记 FAILED 让用户重新上传,
 * 不得留下 READY 但缺失内容引用的半愈数据。
 * 存在进行中扫描任务的素材一律跳过,避免把正在异步扫描的素材误判为卡死。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class BackdropReconciliationService {

    private static final String RESOURCE_TYPE = "BACKDROP";
    private static final Duration STUCK_THRESHOLD = Duration.ofMinutes(10);

    private final BackdropAssetRepository backdropAssetRepository;
    private final DerivedAssetStorageService derivedAssetStorageService;
    private final BackdropScanTaskService backdropScanTaskService;
    private final StorageQuotaService storageQuotaService;

    /**
     * 执行一轮对账。
     */
    public void reconcile() {
        Set<UUID> ownerIds = new LinkedHashSet<>(
                derivedAssetStorageService.listOwnerIdsByDerivedPathPrefix(RESOURCE_TYPE));
        // 直接从素材表补充卡在 PROCESSING 超时以及处于 READY 状态的归属用户，
        // 避免派生节点全部丢失后按对象存储前缀枚举漏掉受影响用户。
        List<UUID> stuckOwnerIds = backdropAssetRepository.findDistinctOwnerUserIdsByStatusAndUpdatedAtBefore(
                BackdropAssetStatus.PROCESSING, Instant.now().minus(STUCK_THRESHOLD));
        if (stuckOwnerIds != null) {
            ownerIds.addAll(stuckOwnerIds);
        }
        List<UUID> readyOwnerIds = backdropAssetRepository.findDistinctOwnerUserIdsByStatus(
                BackdropAssetStatus.READY);
        if (readyOwnerIds != null) {
            ownerIds.addAll(readyOwnerIds);
        }
        for (UUID ownerId : ownerIds) {
            try {
                reconcileOwner(ownerId);
            } catch (RuntimeException ex) {
                log.error("背景库对账失败: userId={}", ownerId, ex);
            }
        }
    }

    private void reconcileOwner(UUID ownerId) {
        List<DerivedAssetStorageService.DerivedNodeRef> nodeRefs =
                derivedAssetStorageService.listDerivedNodeRefs(ownerId, RESOURCE_TYPE);
        List<BackdropAsset> assets = backdropAssetRepository.findByOwnerUserIdOrderByUpdatedAtDesc(ownerId);
        Set<String> liveAssetIds = new HashSet<>();
        for (BackdropAsset asset : assets) {
            reconcileAsset(asset, nodeRefs, asset.getUpdatedAt().isBefore(Instant.now().minus(STUCK_THRESHOLD)));
            // 仅 READY 与 PROCESSING 资产保留派生节点，FAILED 资产遗留的孤儿缩略图/衍生节点交由下方统一清理。
            if (asset.getStatus() != BackdropAssetStatus.FAILED) {
                liveAssetIds.add(asset.getId().toString());
            }
        }
        deleteOrphanNodes(ownerId, nodeRefs, liveAssetIds);
    }

    private void reconcileAsset(BackdropAsset asset, List<DerivedAssetStorageService.DerivedNodeRef> nodeRefs,
                                boolean beyondThreshold) {
        UUID originalNodeId = findOriginalNodeId(asset.getId(), nodeRefs);
        boolean hasOriginalObject = originalNodeId != null;
        if (asset.getStatus() == BackdropAssetStatus.PROCESSING && beyondThreshold) {
            if (backdropScanTaskService.hasActiveScanTask(asset.getOwnerUserId(), asset.getId())) {
                log.debug("背景素材存在进行中安全扫描任务,跳过对账: assetId={}", asset.getId());
                return;
            }
            if (hasOriginalObject) {
                // 自愈必须留下可用数据：从既有 ORIGINAL 派生节点回填 fileNodeId，
                // 否则素材会以 READY 但空引用的状态发布，内容 URL 无法生成；
                // 回填后按上传口径结算预留配额，结算失败仅记日志，预留行由过期回收兜底。
                asset.setFileNodeId(originalNodeId);
                // 已生成的派生资产同样要回填，否则自愈后视频壁纸缺播放流、所有壁纸缺缩略图。
                if (asset.getThumbFileId() == null) {
                    asset.setThumbFileId(findDerivedNodeId(
                            asset.getId(), nodeRefs, BackdropAssetService.ASSET_TYPE_THUMBNAIL));
                }
                if (asset.getPlaybackFileId() == null) {
                    asset.setPlaybackFileId(findDerivedNodeId(
                            asset.getId(), nodeRefs, BackdropAssetService.ASSET_TYPE_PLAYBACK));
                }
                asset.setStatus(BackdropAssetStatus.READY);
                asset.setFailReason(null);
                backdropAssetRepository.save(asset);
                settleReservationQuietly(asset);
                log.info("背景素材卡死自愈: assetId={} 回填原始节点并恢复 READY", asset.getId());
            } else {
                // 原始节点缺失（即使缩略图等派生对象存在）时不可恢复为可用素材：
                // 清空失效引用并标记 FAILED 让用户按去重复活路径重新上传。
                asset.setFileNodeId(null);
                asset.setThumbFileId(null);
                asset.setPlaybackFileId(null);
                asset.setStatus(BackdropAssetStatus.FAILED);
                asset.setFailReason("原始对象缺失，对账标记");
                log.warn("背景素材卡死标记失败: assetId={} 原始对象不存在", asset.getId());
                backdropAssetRepository.save(asset);
                releaseReservationQuietly(asset);
            }
            return;
        }
        if (asset.getStatus() == BackdropAssetStatus.READY && !hasOriginalObject) {
            // T1(列派生节点) 与 T2(查资产表) 之间若 Worker 刚好发布 READY，T1 快照可能滞后；
            // 对近 10 分钟内更新的 READY 素材强制在 T2 之后二次复核，避免误把刚发布成功的壁纸标 FAILED。
            if (!beyondThreshold) {
                List<DerivedAssetStorageService.DerivedNodeRef> freshRefs =
                        derivedAssetStorageService.listDerivedNodeRefs(asset.getOwnerUserId(), RESOURCE_TYPE);
                if (findOriginalNodeId(asset.getId(), freshRefs) != null) {
                    return;
                }
            }
            asset.setFileNodeId(null);
            asset.setThumbFileId(null);
            asset.setPlaybackFileId(null);
            asset.setStatus(BackdropAssetStatus.FAILED);
            asset.setFailReason("原始对象缺失，对账标记");
            log.warn("背景素材对象缺失标记失败: assetId={}", asset.getId());
            backdropAssetRepository.save(asset);
            // READY 资产此前已将 fileSize 结算进 used_bytes；转为 FAILED 后删除或重传不会再触发 READY 退款路径，
            // 必须在此处退还已结算字节，避免用户配额永久泄漏。
            refundSettledUsageQuietly(asset);
        }
    }

    private void refundSettledUsageQuietly(BackdropAsset asset) {
        try {
            long settledBytes = storageQuotaService.settledBytes(
                    BackdropAssetService.RESERVATION_SOURCE_TYPE, asset.getId());
            if (settledBytes > 0) {
                storageQuotaService.decrementUsage(asset.getOwnerUserId(), settledBytes);
            }
        } catch (RuntimeException ex) {
            log.warn("背景素材对账退还已结算配额失败: assetId={}", asset.getId(), ex);
        }
    }

    /**
     * 按派生路径定位素材的 ORIGINAL 节点引用，用于卡死自愈回填。
     *
     * @param assetId 素材 ID
     * @param nodeRefs 该用户的派生节点引用列表
     * @return 原始节点 ID；不存在时返回 null
     */
    private UUID findOriginalNodeId(UUID assetId, List<DerivedAssetStorageService.DerivedNodeRef> nodeRefs) {
        return findDerivedNodeId(assetId, nodeRefs, BackdropAssetService.ASSET_TYPE_ORIGINAL);
    }

    private UUID findDerivedNodeId(
            UUID assetId, List<DerivedAssetStorageService.DerivedNodeRef> nodeRefs, String assetType) {
        String marker = "/" + assetId + "/" + assetType + "/";
        return nodeRefs.stream()
                .filter(nodeRef -> nodeRef.normalizedPath().contains(marker))
                .map(DerivedAssetStorageService.DerivedNodeRef::fileNodeId)
                .findFirst()
                .orElse(null);
    }

    private void releaseReservationQuietly(BackdropAsset asset) {
        try {
            storageQuotaService.releaseReservation(BackdropAssetService.RESERVATION_SOURCE_TYPE, asset.getId());
        } catch (RuntimeException ex) {
            log.warn("背景素材对账释放配额预留失败,预留行由过期回收兜底: assetId={}", asset.getId(), ex);
        }
    }

    private void settleReservationQuietly(BackdropAsset asset) {
        try {
            storageQuotaService.settleReservation(
                    BackdropAssetService.RESERVATION_SOURCE_TYPE, asset.getId(), asset.getFileSize());
        } catch (RuntimeException ex) {
            log.warn("背景素材自愈结算配额预留失败,预留行由过期回收兜底: assetId={}", asset.getId(), ex);
        }
    }

    private void deleteOrphanNodes(
            UUID ownerId,
            List<DerivedAssetStorageService.DerivedNodeRef> nodeRefs,
            Set<String> liveAssetIds) {
        List<UUID> orphanIds = nodeRefs.stream()
                .filter(nodeRef -> !liveAssetIds.contains(extractAssetId(nodeRef.normalizedPath())))
                .map(DerivedAssetStorageService.DerivedNodeRef::fileNodeId)
                .toList();
        if (orphanIds.isEmpty()) {
            return;
        }
        int deleted = derivedAssetStorageService.deleteOwnedBatch(ownerId, orphanIds);
        log.info("背景库孤儿派生节点已清理: userId={}, orphanCount={}, deleted={}",
                ownerId, orphanIds.size(), deleted);
    }

    private String extractAssetId(String normalizedPath) {
        String[] segments = normalizedPath.split("/");
        return segments.length >= 4 ? segments[3] : "";
    }
}
