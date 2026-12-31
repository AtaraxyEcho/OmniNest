package com.omninest.modules.backdrop.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.modules.backdrop.domain.BackdropAsset;
import com.omninest.modules.backdrop.domain.BackdropAssetStatus;
import com.omninest.modules.backdrop.event.BackdropSecurityScanRequestedEvent;
import com.omninest.modules.backdrop.repository.BackdropAssetRepository;
import com.omninest.modules.file.service.FileIngressStagingService;
import com.omninest.modules.file.service.FileIngressSafetyService.InspectionResult;
import com.omninest.modules.file.service.FileIngressRejectedException;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;

/**
 * 背景素材安全扫描执行服务：扫描暂存对象，通过后委托素材服务完成发布。
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class BackdropScanExecutionService {
    private final BackdropAssetRepository backdropAssetRepository;
    private final FileIngressStagingService ingressStagingService;
    private final BackdropAssetService backdropAssetService;

    /**
     * 处理一条背景素材安全扫描任务消息。
     *
     * @param event 扫描任务消息
     */
    public void process(BackdropSecurityScanRequestedEvent event) {
        BackdropAsset asset = backdropAssetRepository
                .findByIdAndOwnerUserId(event.assetId(), event.ownerUserId())
                .orElse(null);
        if (asset == null) {
            log.warn("背景素材安全扫描任务缺少素材行或归属不匹配，清理暂存并跳过: taskId={}, assetId={}",
                    event.taskId(), event.assetId());
            releaseStagingQuietly(event.ingressItemId());
            return;
        }
        if (asset.getStatus() == BackdropAssetStatus.READY) {
            log.info("背景素材已就绪，清理冗余暂存并跳过重复扫描: assetId={}", asset.getId());
            releaseStagingQuietly(event.ingressItemId());
            return;
        }
        if (asset.getStatus() != BackdropAssetStatus.PROCESSING) {
            log.warn("背景素材已处于终态，清理暂存并终止扫描任务: assetId={}, status={}",
                    asset.getId(), asset.getStatus());
            releaseStagingQuietly(event.ingressItemId());
            throw new BusinessException(ErrorCode.BACKDROP_SCAN_FAILED, "背景素材已处于终态，终止重复扫描");
        }
        try {
            InspectionResult inspection = ingressStagingService.scan(event.ingressItemId());
            log.info("背景素材安全扫描通过: assetId={}, status={}", event.assetId(), inspection.status());
            backdropAssetService.completeStagedAsset(
                    event.ownerUserId(),
                    event.assetId(),
                    event.ingressItemId(),
                    event.originalFileName()
            );
        } catch (FileIngressRejectedException exception) {
            log.warn("背景素材安全扫描终态拒绝: assetId={}, detail={}", event.assetId(), exception.getMessage());
            throw exception;
        }
    }

    private void releaseStagingQuietly(UUID ingressItemId) {
        if (ingressItemId == null) {
            return;
        }
        try {
            ingressStagingService.releaseObject(ingressItemId);
        } catch (RuntimeException exception) {
            log.warn("跳过扫描时释放暂存对象失败，交由清道夫回收: ingressItemId={}, errorType={}",
                    ingressItemId, exception.getClass().getSimpleName());
        }
    }
}
