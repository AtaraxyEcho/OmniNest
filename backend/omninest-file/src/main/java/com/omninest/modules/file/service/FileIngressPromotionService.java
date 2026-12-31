package com.omninest.modules.file.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.security.MalwareScanGateway;
import com.omninest.common.storage.ObjectStorageClient;
import com.omninest.common.storage.ObjectStorageKey;
import com.omninest.common.sync.SyncAction;
import com.omninest.common.sync.SyncEventCommand;
import com.omninest.common.sync.SyncScope;
import com.omninest.common.sync.UserSyncEventRecorder;
import com.omninest.modules.file.domain.FileIngressItem;
import com.omninest.modules.file.domain.FileIngressStatus;
import com.omninest.modules.file.domain.FileNode;
import com.omninest.modules.file.domain.FileObject;
import com.omninest.modules.file.domain.FileUploadSession;
import com.omninest.modules.file.domain.NodeType;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.file.domain.UploadStatus;
import com.omninest.modules.file.event.FileSecurityScanRequestedEvent;
import com.omninest.modules.file.repository.FileIngressItemRepository;
import com.omninest.modules.file.repository.FileNodeRepository;
import com.omninest.modules.file.repository.FileObjectRepository;
import com.omninest.modules.file.repository.FileUploadSessionRepository;
import com.omninest.modules.file.service.FileIngressSafetyService.InspectionResult;
import com.omninest.modules.notification.port.NotificationPublisher;
import com.omninest.modules.quota.service.StorageQuotaService;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * 安全扫描通过后的文件晋升服务：复制对象、创建文件节点并回写上传会话终态。
 * 入库记录状态是幂等依据：AVAILABLE 直接成功，CLEAN 从发布段续跑，其余全量重扫。
 * 晋升事务由 TransactionTemplate 包裹，扫描本身不持有数据库事务。
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class FileIngressPromotionService {
    private final FileIngressItemRepository ingressItemRepository;
    private final FileIngressLifecycleService ingressLifecycleService;
    private final FileIngressSafetyService ingressSafetyService;
    private final FileUploadSessionRepository uploadSessionRepository;
    private final FileObjectRepository fileObjectRepository;
    private final FileNodeRepository fileNodeRepository;
    private final FileVersionService fileVersionService;
    private final FileContentChangePublisher fileContentChangePublisher;
    private final StorageQuotaService storageQuotaService;
    private final SharedSpaceQuotaService sharedSpaceQuotaService;
    private final ObjectStorageClient objectStorageClient;
    private final UserSyncEventRecorder syncEventRecorder;
    private final NotificationPublisher notificationPublisher;
    private final TransactionTemplate transactionTemplate;

    /**
     * 处理一条安全扫描任务消息。
     *
     * @param event 扫描任务消息
     * @return 晋升结果：fileNodeId 为空表示跳过或未晋升
     */
    public PromotionOutcome process(FileSecurityScanRequestedEvent event) {
        FileIngressItem item = ingressItemRepository.findById(event.ingressItemId()).orElse(null);
        if (item == null) {
            log.warn("安全扫描任务缺少入库记录，跳过: taskId={}, ingressItemId={}",
                    event.taskId(), event.ingressItemId());
            return PromotionOutcome.skipped();
        }
        if (item.getStatus() == FileIngressStatus.AVAILABLE
                || item.getStatus() == FileIngressStatus.REJECTED) {
            log.info("入库记录已处于终态，跳过重复扫描: ingressItemId={}, status={}",
                    item.getId(), item.getStatus());
            return PromotionOutcome.skipped();
        }
        String sha256;
        String pinnedSourceETag = null;
        if (item.getStatus() == FileIngressStatus.CLEAN
                && objectStorageClient.objectETag(quarantineKey(item)).isEmpty()) {
            sha256 = item.getSha256();
        } else {
            if (item.getStatus() != FileIngressStatus.CLEAN) {
                ingressLifecycleService.markScanning(item.getId());
            }
            InspectionResult inspection = scanQuietly(item);
            ensureShaMatches(item, event, inspection);
            requireActualSizeWithinDeclaration(item, inspection);
            if (item.getStatus() != FileIngressStatus.CLEAN) {
                item = ingressLifecycleService.markClean(
                        item.getId(),
                        inspection.sha256(),
                        inspection.actualSizeBytes(),
                        inspection.detectedMimeType());
            }
            sha256 = inspection.sha256();
            pinnedSourceETag = inspection.sourceETag();
        }
        return promote(item, sha256, pinnedSourceETag, event);
    }

    /**
     * 晋升执行结果，供任务结果回写与前端等待晋升后消费。
     *
     * @param fileNodeId 晋升后的文件节点 ID
     * @param mediaAutoImportTaskId 媒体自动导入任务 ID
     */
    public record PromotionOutcome(UUID fileNodeId, UUID mediaAutoImportTaskId) {
        public static PromotionOutcome skipped() {
            return new PromotionOutcome(null, null);
        }
    }

    private InspectionResult scanQuietly(FileIngressItem item) {
        InspectionResult inspection;
        try {
            inspection = ingressSafetyService.inspect(
                    quarantineKey(item),
                    item.getSizeBytes(),
                    item.getTargetName(),
                    item.getSourceType(),
                    item.getUploadSessionId() != null ? item.getUploadSessionId() : item.getSourceTaskId()
            );
        } catch (BusinessException exception) {
            if (exception.errorCode() == ErrorCode.FILE_SECURITY_REJECTED) {
                settleTerminalFailure(item, true, exception.errorCode().name(), exception.getMessage(),
                        "文件未通过安全扫描", "文件「" + item.getTargetName() + "」检测到安全威胁，已拒绝入库",
                        "SECURITY_THREAT");
                throw new FileIngressRejectedException(exception.getMessage(), exception);
            }
            throw exception;
        }
        if (inspection.status() == MalwareScanGateway.Status.INFECTED) {
            settleTerminalFailure(item, true, ErrorCode.FILE_SECURITY_REJECTED.name(), inspection.message(),
                    "文件未通过安全扫描", "文件「" + item.getTargetName() + "」检测到安全威胁，已拒绝入库",
                    "SECURITY_THREAT");
            throw new FileIngressRejectedException(inspection.message());
        }
        return inspection;
    }

    private void ensureShaMatches(
            FileIngressItem item,
            FileSecurityScanRequestedEvent event,
            InspectionResult inspection
    ) {
        if (event.declaredSha256() == null || event.declaredSha256().isBlank()) {
            return;
        }
        if (event.declaredSha256().equalsIgnoreCase(inspection.sha256())) {
            return;
        }
        settleTerminalFailure(item, false, ErrorCode.FILE_UPLOAD_FAILED.name(), "服务端计算的文件摘要与客户端声明不一致",
                "文件完整性校验失败", "文件「" + item.getTargetName() + "」服务端摘要与声明不一致，已拒绝入库",
                "SECURITY_SCAN_FAILED");
        throw new FileIngressRejectedException("服务端计算的文件摘要与客户端声明不一致");
    }

    /**
     * 实际字节数超过申报值时拒绝入库：预签名直传未限制大小，
     * 低报大小是绕过配额预留的唯一路径，必须在晋升前核对。
     */
    private void requireActualSizeWithinDeclaration(FileIngressItem item, InspectionResult inspection) {
        if (inspection.actualSizeBytes() < 0 || inspection.actualSizeBytes() == item.getSizeBytes()) {
            return;
        }
        String reason = inspection.actualSizeBytes() > item.getSizeBytes()
                ? "实际大小超过申报大小"
                : "实际大小小于申报大小，上传内容不完整";
        settleTerminalFailure(item, false, ErrorCode.FILE_UPLOAD_FAILED.name(), reason,
                "文件大小校验失败", "文件「" + item.getTargetName() + "」" + reason + "，已拒绝入库",
                "SECURITY_SCAN_FAILED");
        throw new FileIngressRejectedException(reason);
    }

    private PromotionOutcome promote(
            FileIngressItem item,
            String sha256,
            String pinnedSourceETag,
            FileSecurityScanRequestedEvent event
    ) {
        try {
            return copyAndPromote(item, sha256, pinnedSourceETag, event);
        } catch (DataIntegrityViolationException exception) {
            // 并发同名落库命中活动路径唯一索引属确定性冲突，按终态收敛并释放配额，防止无意义重试。
            settleTerminalFailure(item, false, ErrorCode.CONFLICT.name(), "晋升时目标目录已存在同名文件",
                    "文件入库失败", terminalFailureMessage(item, ErrorCode.CONFLICT), "TASK_FAILED");
            throw new FileIngressRejectedException("晋升时目标目录已存在同名文件", exception);
        } catch (BusinessException exception) {
            if (exception.errorCode() == ErrorCode.FILE_QUOTA_EXCEEDED) {
                // 容量在晋升阶段才失败时，事务已回滚；上传会话必须落到明确终态，
                // 否则会停在 SCANNING 并触发 Worker 的无效重试。
                settleTerminalFailure(item, true, ErrorCode.FILE_QUOTA_EXCEEDED.name(), "存储配额不足",
                        "文件上传失败", "文件「" + item.getTargetName() + "」存储配额不足，上传未完成",
                        "QUOTA_WARNING");
                throw new FileIngressRejectedException("存储配额不足", exception);
            }
            if (exception.errorCode() == ErrorCode.FILE_UPLOAD_FAILED) {
                // 扫描后源对象被预签名 PUT 并发覆写（S3 CopySourceIfMatch 412）属明确篡改，立即终态拒绝。
                settleTerminalFailure(item, false, ErrorCode.FILE_UPLOAD_FAILED.name(), exception.getMessage(),
                        "文件完整性校验失败", "文件「" + item.getTargetName() + "」在安全扫描后发生变更，已拒绝入库",
                        "SECURITY_SCAN_FAILED");
                throw new FileIngressRejectedException(exception.getMessage(), exception);
            }
            if (isTerminalPromotionFailure(exception.errorCode())) {
                // 目标目录冲突、目标被删除或路径失效都是确定性终态：重试不会改变结果。
                // 结算必须发生在晋升事务回滚之后，否则终态与配额释放会随事务一起回滚，
                // 会话永久停在 SCANNING。
                settleTerminalFailure(item, false, exception.errorCode().name(), exception.getMessage(),
                        "文件入库失败", terminalFailureMessage(item, exception.errorCode()), "TASK_FAILED");
                throw new FileIngressRejectedException(exception.getMessage(), exception);
            }
            throw exception;
        }
    }

    private boolean isTerminalPromotionFailure(ErrorCode errorCode) {
        return errorCode == ErrorCode.CONFLICT
                || errorCode == ErrorCode.FILE_NOT_FOUND
                || errorCode == ErrorCode.FILE_PATH_INVALID;
    }

    private String terminalFailureMessage(FileIngressItem item, ErrorCode errorCode) {
        return switch (errorCode) {
            case CONFLICT -> "文件「" + item.getTargetName() + "」所在目录已存在同名文件，上传未完成";
            case FILE_NOT_FOUND -> "文件「" + item.getTargetName() + "」的目标目录已不存在，上传未完成";
            default -> "文件「" + item.getTargetName() + "」的目标路径无效，上传未完成";
        };
    }

    private PromotionOutcome copyAndPromote(
            FileIngressItem item, String sha256, String pinnedSourceETag, FileSecurityScanRequestedEvent event) {
        ObjectStorageKey quarantineKey = quarantineKey(item);
        ObjectStorageKey targetKey = new ObjectStorageKey(item.getTargetBucket(), item.getTargetObjectKey());
        // CLEAN 续跑时若隔离对象已缺失，先探测目标对象是否已由上一轮复制完成：
        // 已存在则直接进入元数据晋升，源与目标均丢失则立即终态收敛并释放配额，避免无意义重试。
        boolean skipCopy = false;
        if (item.getStatus() == FileIngressStatus.CLEAN
                && (pinnedSourceETag == null || pinnedSourceETag.isBlank())
                && objectStorageClient.objectETag(quarantineKey).isEmpty()) {
            if (objectStorageClient.objectExists(targetKey)) {
                skipCopy = true;
            } else {
                settleTerminalFailure(
                        item,
                        false,
                        ErrorCode.FILE_UPLOAD_FAILED.name(),
                        "上传临时内容已失效，请重新上传",
                        "上传内容已失效",
                        "文件「" + item.getTargetName() + "」临时内容已丢失，请重新上传",
                        "SECURITY_SCAN_FAILED"
                );
                throw new FileIngressRejectedException("隔离对象与目标对象均已不存在: ingressItemId=" + item.getId());
            }
        }
        // 对象复制是外部网络 I/O，必须在数据库事务之外执行；事务只承担元数据落库。
        // 以服务端核实的魔数类型重写对象元数据，同时通过 CopySourceIfMatch 锁定扫描时的源对象 ETag，
        // 阻断直传 4h 预签名 PUT URL 在扫描完成与复制之间覆写隔离对象绕过 ClamAV 与配额校验。
        if (!skipCopy) {
            try {
                if (pinnedSourceETag != null && !pinnedSourceETag.isBlank()) {
                    objectStorageClient.copyObject(quarantineKey, targetKey, item.getMimeType(), pinnedSourceETag);
                } else {
                    objectStorageClient.copyObject(quarantineKey, targetKey, item.getMimeType());
                }
            } catch (RuntimeException exception) {
                // 隔离对象是这次上传的唯一源文件：清理它会让重试永久 NoSuchKey；
                // 若并发 Worker 已提交目标元数据，则不得删除目标对象，避免误删活文件。
                removeTargetIfUncommitted(item.getId(), targetKey, "清理文件晋升失败对象失败");
                throw exception;
            }
        }
        try {
            PromotionOutcome outcome = transactionTemplate.execute(
                    txStatus -> promoteInTransaction(item, sha256, event, quarantineKey, targetKey));
            if (outcome == null || outcome.fileNodeId() == null) {
                removeTargetIfUncommitted(item.getId(), targetKey, "清理已终结上传的冗余目标对象失败");
                return PromotionOutcome.skipped();
            }
            return outcome;
        } catch (RuntimeException exception) {
            removeTargetIfUncommitted(item.getId(), targetKey, "清理文件晋升失败对象失败");
            throw exception;
        }
    }

    private PromotionOutcome promoteInTransaction(
            FileIngressItem item,
            String sha256,
            FileSecurityScanRequestedEvent event,
            ObjectStorageKey quarantineKey,
            ObjectStorageKey targetKey) {
        // 全局统一锁序：先锁 FileUploadSession，再锁 FileIngressItem，防止与取消/重试交叉死锁。
        FileUploadSession session = item.getUploadSessionId() == null
                ? null
                : uploadSessionRepository.findForUpdateById(item.getUploadSessionId()).orElse(null);
        FileIngressItem lockedItem = ingressItemRepository.findByIdForUpdate(item.getId()).orElse(item);
        if (lockedItem.getStatus() == FileIngressStatus.AVAILABLE
                || (session != null && UploadStatus.COMPLETED.getValue().equals(session.getStatus()))) {
            UUID existingNodeId = session != null && session.getResultFileNodeId() != null
                    ? session.getResultFileNodeId()
                    : lockedItem.getResultFileNodeId();
            UUID existingTaskId = session != null ? session.getCompletionTaskId() : null;
            return new PromotionOutcome(existingNodeId, existingTaskId);
        }
        // 已拒绝/失败入库或已取消/过期/删除/已释放共享预留的会话不得被延迟到达的扫描 Worker 复活或二次释放配额。
        if (lockedItem.getStatus() == FileIngressStatus.REJECTED
                || lockedItem.getStatus() == FileIngressStatus.FAILED) {
            log.info("入库记录已处于失败/拒绝终态，跳过晋升: ingressItemId={}, status={}",
                    lockedItem.getId(), lockedItem.getStatus());
            return PromotionOutcome.skipped();
        }
        if (item.getUploadSessionId() != null && session == null) {
            log.warn("上传会话已不存在，中止延迟晋升避免错落空间或漏计配额: ingressItemId={}, sessionId={}",
                    lockedItem.getId(), item.getUploadSessionId());
            return PromotionOutcome.skipped();
        }
        if (session != null && (UploadStatus.REJECTED.getValue().equals(session.getStatus())
                || UploadStatus.CANCELLED.getValue().equals(session.getStatus())
                || UploadStatus.EXPIRED.getValue().equals(session.getStatus())
                || session.isSharedQuotaReleased())) {
            log.info("上传会话已终结或配额预留已释放，跳过晋升: ingressItemId={}, sessionId={}, status={}",
                    lockedItem.getId(), session.getId(), session.getStatus());
            return PromotionOutcome.skipped();
        }
        if (session != null && session.getTotalSizeBytes() != lockedItem.getSizeBytes()) {
            // 配额结算以服务端核实的实际大小为准
            session.setTotalSizeBytes(lockedItem.getSizeBytes());
        }
        FileObject savedObject = fileObjectRepository.save(toFileObject(lockedItem, sha256));
        boolean versionUpload = event.asVersionOfFileId() != null;
        FileNode promotedNode = versionUpload
                ? promoteAsVersion(lockedItem, event.asVersionOfFileId(), savedObject, session)
                : promoteAsNewNode(lockedItem, savedObject, session);
        UUID mediaAutoImportTaskId = null;
        if (session != null) {
            mediaAutoImportTaskId = applySessionResult(session, lockedItem, savedObject, promotedNode, versionUpload);
        }
        // 在同一晋升事务内将入库记录置为 AVAILABLE，彻底消除提交后重投的非幂等窗口。
        ingressLifecycleService.markAvailableWithinTransaction(lockedItem.getId(), promotedNode.getId());
        if (!versionUpload) {
            recordFileCreated(lockedItem.getOwnerUserId(), promotedNode);
        }
        registerFinalization(lockedItem.getId(), quarantineKey, targetKey);
        return new PromotionOutcome(promotedNode.getId(), mediaAutoImportTaskId);
    }

    private FileNode promoteAsVersion(
            FileIngressItem item, UUID asVersionOfFileId, FileObject savedObject, FileUploadSession session) {
        SpaceType lockSpace = session != null ? session.getSpaceType() : SpaceType.PERSONAL;
        fileNodeRepository.lockDirectoryTree(
                lockSpace == SpaceType.SHARED ? null : item.getOwnerUserId(),
                lockSpace
        );
        FileNode target = fileNodeRepository
                .findByIdAndOwnerUserIdAndDeletedFalse(asVersionOfFileId, item.getOwnerUserId())
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "版本目标文件不存在"));
        // 会话创建后目标可能被移到另一空间：晋升前再核对一次，避免按旧空间结算配额。
        if (session != null && target.getSpaceType() != session.getSpaceType()) {
            throw new BusinessException(ErrorCode.CONFLICT, "版本目标空间已变化，请重新开始上传");
        }
        // 配额已由上传会话在 settleUploadQuota 按会话大小结算，这里不能再计一次。
        fileVersionService.saveNewVersion(
                item.getOwnerUserId(),
                asVersionOfFileId,
                savedObject.getId(),
                savedObject.getSizeBytes(),
                null,
                false);
        return target;
    }

    private FileNode promoteAsNewNode(FileIngressItem item, FileObject savedObject, FileUploadSession session) {
        SpaceType spaceType = session != null ? session.getSpaceType() : SpaceType.PERSONAL;
        // 与目录变更/重命名/移动共用目录树咨询锁，避免晋升时父目录并发改名或删除导致路径分裂或孤儿节点。
        fileNodeRepository.lockDirectoryTree(
                spaceType == SpaceType.SHARED ? null : item.getOwnerUserId(),
                spaceType
        );
        FileNode parent = resolveParent(item.getOwnerUserId(), item.getTargetParentId(), spaceType);
        if (sameNameExists(item.getOwnerUserId(), spaceType, item.getTargetParentId(), item.getTargetName())) {
            // 终态结算不能在这里执行：本方法运行在晋升事务内，随后的异常会回滚
            // 状态更新与配额释放。由 promote 在事务回滚后统一结算。
            throw new BusinessException(ErrorCode.CONFLICT, "晋升时目标目录已存在同名文件");
        }
        return fileNodeRepository.save(toFileNode(item, savedObject, parent, spaceType));
    }

    private UUID applySessionResult(
            FileUploadSession session,
            FileIngressItem item,
            FileObject savedObject,
            FileNode promotedNode,
            boolean versionUpload
    ) {
        // 版本上传已在 saveNewVersion 内发布过内容变更，重复发布会为同一文件
        // 生成两份媒体导入、索引、缩略图与文本提取任务。
        UUID mediaAutoImportTaskId = versionUpload
                ? null
                : fileContentChangePublisher.publish(promotedNode, savedObject, item.getOwnerUserId());
        session.setIngressItemId(item.getId());
        session.setResultFileNodeId(promotedNode.getId());
        session.setResultObjectId(savedObject.getId());
        settleUploadQuota(session, versionUpload);
        if (session.getSpaceType() == SpaceType.SHARED) {
            session.setSharedQuotaReleased(true);
        }
        session.setUploadedParts(session.getTotalParts());
        session.setStatus(UploadStatus.COMPLETED.getValue());
        session.setCompletionTaskId(mediaAutoImportTaskId);
        uploadSessionRepository.save(session);
        return mediaAutoImportTaskId;
    }

    private void settleTerminalFailure(
            FileIngressItem item,
            boolean rejected,
            String errorCode,
            String summary,
            String notifyTitle,
            String notifyMessage,
            String notificationType
    ) {
        // 终态失败必须在事务外清理隔离桶物理对象：病毒、摘要不符、大小不符、配额不足、
        // 目录冲突五条分支统一走这里，避免攻击者用“低报尺寸→直传大对象→校验失败退配额”
        // 的循环在隔离桶留下无主大文件。
        removeObjectQuietly(quarantineKey(item), "清理入库终态失败隔离对象失败");
        ingressLifecycleService.markFailed(item.getId(), rejected, errorCode, summary);
        rejectSession(item);
        notificationPublisher.notifyOrLog(
                item.getOwnerUserId(),
                notificationType,
                notifyTitle,
                notifyMessage,
                Map.of("ingressItemId", item.getId().toString())
        );
    }

    private void rejectSession(FileIngressItem item) {
        if (item.getUploadSessionId() == null) {
            return;
        }
        transactionTemplate.executeWithoutResult(status -> uploadSessionRepository
                .findForUpdateById(item.getUploadSessionId())
                .ifPresent(session -> {
                    String currentStatus = session.getStatus();
                    if (UploadStatus.COMPLETED.getValue().equals(currentStatus)
                            || UploadStatus.REJECTED.getValue().equals(currentStatus)
                            || UploadStatus.CANCELLED.getValue().equals(currentStatus)) {
                        return;
                    }
                    if (session.getQuotaReservationId() != null) {
                        storageQuotaService.releaseReservation("UPLOAD", session.getId());
                        session.setQuotaReservationId(null);
                    }
                    if (session.getSpaceType() == SpaceType.SHARED && !session.isSharedQuotaReleased()) {
                        sharedSpaceQuotaService.releaseReservation(session.getTotalSizeBytes());
                        session.setSharedQuotaReleased(true);
                    }
                    session.setStatus(UploadStatus.REJECTED.getValue());
                    uploadSessionRepository.save(session);
                }));
    }

    private void settleUploadQuota(FileUploadSession session, boolean versionUpload) {
        if (session.getSpaceType() != SpaceType.PERSONAL) {
            // 共享空间按实际字节结算：创建会话时已原子预留配额，这里把预留转为已用。
            // 版本上传只增加新对象字节，文件数不增加，否则每传一个历史版本都会让 fileCount 虚增一。
            sharedSpaceQuotaService.settleReservation(
                    session.getTotalSizeBytes(),
                    session.getTotalSizeBytes(),
                    versionUpload ? 0 : 1);
            return;
        }
        if (session.getQuotaReservationId() == null) {
            // 无预留分支没有 precheck 的原子保护，必须用条件更新扣减。
            storageQuotaService.chargeUsage(session.getOwnerUserId(), session.getTotalSizeBytes());
            return;
        }
        storageQuotaService.settleReservation("UPLOAD", session.getId(), session.getTotalSizeBytes());
    }

    private void registerFinalization(
            UUID ingressId,
            ObjectStorageKey quarantineKey,
            ObjectStorageKey targetKey
    ) {
        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
            objectStorageClient.removeObject(quarantineKey);
            return;
        }
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCompletion(int txStatus) {
                if (txStatus == TransactionSynchronization.STATUS_COMMITTED) {
                    removeObjectQuietly(quarantineKey, "清理文件入库隔离对象失败");
                    return;
                }
                markFailedQuietly(ingressId);
                removeTargetIfUncommitted(ingressId, targetKey, "清理文件晋升对象失败");
            }
        });
    }

    private void removeTargetIfUncommitted(UUID ingressId, ObjectStorageKey targetKey, String message) {
        try {
            if (fileObjectRepository.existsByBucketNameAndObjectKey(targetKey.bucket(), targetKey.objectKey())) {
                return;
            }
            FileIngressItem latest = ingressItemRepository.findById(ingressId).orElse(null);
            if (latest != null && latest.getStatus() == FileIngressStatus.AVAILABLE) {
                return;
            }
        } catch (RuntimeException checkException) {
            // 无法确认目标对象是否已被并发 Worker 提交时保守跳过删除，宁留孤儿由对账清理也不误删活文件。
            log.warn("核验目标对象提交状态失败，跳过清理以防误删活文件: ingressId={}, errorType={}",
                    ingressId, checkException.getClass().getSimpleName());
            return;
        }
        removeObjectQuietly(targetKey, message);
    }

    private void markFailedQuietly(UUID ingressId) {
        try {
            ingressLifecycleService.markFailed(
                    ingressId,
                    false,
                    ErrorCode.FILE_UPLOAD_FAILED.name(),
                    "文件业务元数据提交失败"
            );
        } catch (RuntimeException exception) {
            log.warn("更新文件入库失败状态失败: ingressId={}, errorType={}",
                    ingressId, exception.getClass().getSimpleName());
        }
    }

    private void removeObjectQuietly(ObjectStorageKey key, String message) {
        try {
            objectStorageClient.removeObject(key);
        } catch (RuntimeException exception) {
            log.warn("{}: bucket={}, errorType={}", message, key.bucket(), exception.getClass().getSimpleName());
        }
    }

    private ObjectStorageKey quarantineKey(FileIngressItem item) {
        return new ObjectStorageKey(item.getQuarantineBucket(), item.getQuarantineObjectKey());
    }

    private FileObject toFileObject(FileIngressItem item, String sha256) {
        FileObject fileObject = new FileObject();
        fileObject.setBucketName(item.getTargetBucket());
        fileObject.setObjectKey(item.getTargetObjectKey());
        fileObject.setSha256(sha256);
        fileObject.setSizeBytes(item.getSizeBytes());
        fileObject.setMimeType(item.getMimeType());
        return fileObject;
    }

    private FileNode toFileNode(FileIngressItem item, FileObject object, FileNode parent, SpaceType spaceType) {
        FileNode file = new FileNode();
        file.setOwnerUserId(item.getOwnerUserId());
        file.setParentId(item.getTargetParentId());
        file.setNodeType(NodeType.FILE.getValue());
        file.setName(item.getTargetName());
        file.setNormalizedPath(resolveChildPath(parent, item.getTargetName()));
        file.setMimeType(item.getMimeType());
        file.setSizeBytes(item.getSizeBytes());
        file.setCurrentObjectId(object.getId());
        file.setSpaceType(spaceType);
        if (spaceType == SpaceType.SHARED) {
            file.setUploadedBy(item.getOwnerUserId());
        }
        return file;
    }

    private FileNode resolveParent(UUID ownerUserId, UUID parentId, SpaceType spaceType) {
        if (parentId == null) {
            return null;
        }
        FileNode parent = fileNodeRepository.findByIdAndOwnerUserIdAndDeletedFalse(parentId, ownerUserId)
                .orElseGet(() -> spaceType == SpaceType.SHARED
                        ? fileNodeRepository.findByIdAndSpaceTypeAndDeletedFalse(parentId, SpaceType.SHARED).orElse(null)
                        : null);
        if (parent == null) {
            throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "父级文件夹不存在");
        }
        if (!NodeType.FOLDER.getValue().equals(parent.getNodeType())) {
            throw new BusinessException(ErrorCode.FILE_PATH_INVALID, "父级节点不是文件夹");
        }
        if (parent.getSpaceType() != spaceType) {
            throw new BusinessException(ErrorCode.FILE_PATH_INVALID, "父级目录与目标空间类型不一致");
        }
        return parent;
    }

    private boolean sameNameExists(UUID ownerUserId, SpaceType spaceType, UUID parentId, String fileName) {
        if (spaceType == SpaceType.SHARED) {
            if (parentId == null) {
                return fileNodeRepository.existsBySpaceTypeAndParentIdIsNullAndNameAndDeletedFalse(
                        SpaceType.SHARED, fileName);
            }
            return fileNodeRepository.existsBySpaceTypeAndParentIdAndNameAndDeletedFalse(
                    SpaceType.SHARED, parentId, fileName);
        }
        if (parentId == null) {
            return fileNodeRepository.existsByOwnerUserIdAndSpaceTypeAndParentIdIsNullAndNameAndDeletedFalse(
                    ownerUserId, spaceType, fileName);
        }
        return fileNodeRepository.existsByOwnerUserIdAndSpaceTypeAndParentIdAndNameAndDeletedFalse(
                ownerUserId, spaceType, parentId, fileName);
    }

    private String resolveChildPath(FileNode parent, String childName) {
        if (parent == null) {
            return "/" + childName;
        }
        return parent.getNormalizedPath() + "/" + childName;
    }

    private void recordFileCreated(UUID ownerUserId, FileNode file) {
        syncEventRecorder.record(new SyncEventCommand(
                ownerUserId,
                SyncScope.FILES,
                "FILE_NODE",
                file.getId().toString(),
                SyncAction.CREATED,
                null,
                Map.of("source", "UPLOAD")
        ));
    }
}
