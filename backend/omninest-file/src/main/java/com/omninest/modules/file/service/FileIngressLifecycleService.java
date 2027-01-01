package com.omninest.modules.file.service;

import com.omninest.modules.file.domain.FileIngressItem;
import com.omninest.modules.file.domain.FileIngressStatus;
import com.omninest.modules.file.repository.FileIngressItemRepository;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/**
 * 在独立事务中维护文件安全入库状态。
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class FileIngressLifecycleService {
    private final FileIngressItemRepository ingressItemRepository;

    /**
     * 创建或复用上传会话的入库记录。
     *
     * @param command 入库命令
     * @return 入库记录标识
     */
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public UUID open(IngressCommand command) {
        return applyOpen(command);
    }

    /**
     * 在调用方现有事务内创建或复用上传会话的入库记录，避免外层完成事务回滚后残留孤儿入库项。
     *
     * @param command 入库命令
     * @return 入库记录标识
     */
    @Transactional(propagation = Propagation.MANDATORY)
    public UUID openWithinTransaction(IngressCommand command) {
        return applyOpen(command);
    }

    private UUID applyOpen(IngressCommand command) {
        FileIngressItem item = command.uploadSessionId() == null
                ? new FileIngressItem()
                : ingressItemRepository.findByUploadSessionId(command.uploadSessionId())
                        .orElseGet(FileIngressItem::new);
        if (item.getId() != null && item.getStatus() == FileIngressStatus.AVAILABLE) {
            return item.getId();
        }
        item.setOwnerUserId(command.ownerUserId());
        item.setSourceType(command.sourceType());
        item.setSourceTaskId(command.sourceTaskId());
        item.setUploadSessionId(command.uploadSessionId());
        item.setQuarantineBucket(command.quarantineBucket());
        item.setQuarantineObjectKey(command.quarantineObjectKey());
        item.setTargetBucket(command.targetBucket());
        item.setTargetObjectKey(command.targetObjectKey());
        item.setTargetParentId(command.targetParentId());
        item.setTargetName(command.targetName());
        item.setSizeBytes(command.sizeBytes());
        item.setMimeType(command.mimeType());
        item.setStatus(FileIngressStatus.PENDING_SCAN);
        item.setThreatName(null);
        item.setErrorCode(null);
        return ingressItemRepository.save(item).getId();
    }

    /**
     * 标记扫描开始。
     *
     * @param ingressId 入库记录标识
     */
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void markScanning(UUID ingressId) {
        FileIngressItem item = requireItem(ingressId);
        // 终态（已入库或已安全拒绝）禁止在消息重投下回退为 SCANNING，避免复活隔离项。
        if (item.getStatus() == FileIngressStatus.AVAILABLE || item.getStatus() == FileIngressStatus.REJECTED) {
            return;
        }
        item.setStatus(FileIngressStatus.SCANNING);
        item.setScanAttemptCount(item.getScanAttemptCount() + 1);
        ingressItemRepository.save(item);
    }

    /**
     * 标记扫描通过，并在同一独立事务内以服务端事实修正实际字节数与魔数探测的 MIME。
     *
     * <p>状态与修正必须一次提交：调用方在扫描前持有的入库记录会在本方法两次
     * {@code REQUIRES_NEW} 提交后变成脱管实体（{@code @Version} 已过期），
     * 再由调用方 {@code save} 修正值必然触发乐观锁冲突；冲突后重试又因状态已是
     * {@code CLEAN} 跳过扫描分支，修正值被永久丢弃。返回本次提交后的实体供晋升使用。</p>
     *
     * @param ingressId 入库记录标识
     * @param sha256 服务端摘要
     * @param actualSizeBytes 服务端核实字节数，负数表示未知
     * @param detectedMimeType 魔数探测类型，空表示无结论
     * @return 已提交的入库记录
     */
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public FileIngressItem markClean(
            UUID ingressId,
            String sha256,
            long actualSizeBytes,
            String detectedMimeType
    ) {
        FileIngressItem item = requireItem(ingressId);
        // 终态记录禁止被迟到扫描结果改写回 CLEAN。
        if (item.getStatus() == FileIngressStatus.AVAILABLE || item.getStatus() == FileIngressStatus.REJECTED) {
            return item;
        }
        item.setStatus(FileIngressStatus.CLEAN);
        item.setSha256(sha256);
        item.setErrorCode(null);
        if (actualSizeBytes >= 0 && actualSizeBytes != item.getSizeBytes()) {
            item.setSizeBytes(actualSizeBytes);
        }
        if (detectedMimeType != null && !detectedMimeType.isBlank()
                && !detectedMimeType.equals(item.getMimeType())) {
            log.info("入库 MIME 按魔数修正: ingressItemId={}, declared={}, detected={}",
                    ingressId, item.getMimeType(), detectedMimeType);
            item.setMimeType(detectedMimeType);
        }
        return ingressItemRepository.save(item);
    }

    /**
     * 标记文件已经发布为业务节点。
     *
     * @param ingressId 入库记录标识
     * @param fileNodeId 文件节点标识
     */
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void markAvailable(UUID ingressId, UUID fileNodeId) {
        applyAvailable(ingressId, fileNodeId);
    }

    /**
     * 在调用方现有事务内标记文件已经发布为业务节点。
     *
     * <p>发布链路要求“业务资产置可用 + 配额结算 + 入库记录置可用”原子提交，任何一步失败
     * 都必须整体回滚；{@link #markAvailable} 的独立事务会破坏该原子性，因此发布方在
     * 自身事务块内改用本方法。无事务上下文调用直接抛异常，避免误用后静默降级。</p>
     *
     * @param ingressId 入库记录标识
     * @param fileNodeId 文件节点标识
     */
    @Transactional(propagation = Propagation.MANDATORY)
    public void markAvailableWithinTransaction(UUID ingressId, UUID fileNodeId) {
        applyAvailable(ingressId, fileNodeId);
    }

    private void applyAvailable(UUID ingressId, UUID fileNodeId) {
        FileIngressItem item = requireItem(ingressId);
        item.setStatus(FileIngressStatus.AVAILABLE);
        item.setResultFileNodeId(fileNodeId);
        item.setNextScanAt(null);
        item.setErrorCode(null);
        ingressItemRepository.save(item);
    }

    /**
     * 标记扫描或发布失败。
     *
     * @param ingressId 入库记录标识
     * @param rejected 是否因威胁被拒绝
     * @param errorCode 稳定错误码
     * @param summary 有界错误摘要
     */
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void markFailed(UUID ingressId, boolean rejected, String errorCode, String summary) {
        applyFailed(ingressId, rejected, errorCode, summary);
    }

    /**
     * 在调用方现有事务内标记扫描或发布失败，避免在已有事务中嵌套 REQUIRES_NEW 占用双连接并引发回滚分裂。
     *
     * @param ingressId 入库记录标识
     * @param rejected 是否因威胁被拒绝
     * @param errorCode 稳定错误码
     * @param summary 有界错误摘要
     */
    @Transactional(propagation = Propagation.MANDATORY)
    public void markFailedWithinTransaction(UUID ingressId, boolean rejected, String errorCode, String summary) {
        applyFailed(ingressId, rejected, errorCode, summary);
    }

    private void applyFailed(UUID ingressId, boolean rejected, String errorCode, String summary) {
        FileIngressItem item = requireItem(ingressId);
        // 已晋升为 AVAILABLE 的入库记录不可回退为失败态，避免重投/延迟死信覆盖活文件状态；
        // 已因安全威胁标记为 REJECTED 的记录不可被外层通用 FAILED 抹去威胁审计字段。
        if (item.getStatus() == FileIngressStatus.AVAILABLE) {
            return;
        }
        if (item.getStatus() == FileIngressStatus.REJECTED && !rejected) {
            return;
        }
        item.setStatus(rejected ? FileIngressStatus.REJECTED : FileIngressStatus.FAILED);
        item.setErrorCode(errorCode);
        item.setThreatName(rejected ? bounded(summary) : null);
        ingressItemRepository.save(item);
    }

    private FileIngressItem requireItem(UUID ingressId) {
        return ingressItemRepository.findById(ingressId)
                .orElseThrow(() -> new IllegalStateException("文件入库记录不存在: " + ingressId));
    }

    private String bounded(String summary) {
        if (summary == null || summary.isBlank()) {
            return null;
        }
        return summary.length() <= 255 ? summary : summary.substring(0, 255);
    }

    /**
     * 创建文件安全入库记录所需的数据。
     *
     * @param ownerUserId 所属用户
     * @param sourceType 来源类型
     * @param sourceTaskId 来源任务
     * @param uploadSessionId 上传会话
     * @param quarantineBucket 隔离桶
     * @param quarantineObjectKey 隔离对象键
     * @param targetBucket 目标桶
     * @param targetObjectKey 目标对象键
     * @param targetParentId 目标父节点
     * @param targetName 目标文件名
     * @param sizeBytes 文件大小
     * @param mimeType MIME 类型
     * @author OmniNest
     */
    public record IngressCommand(
            UUID ownerUserId,
            String sourceType,
            UUID sourceTaskId,
            UUID uploadSessionId,
            String quarantineBucket,
            String quarantineObjectKey,
            String targetBucket,
            String targetObjectKey,
            UUID targetParentId,
            String targetName,
            long sizeBytes,
            String mimeType
    ) {
    }
}
