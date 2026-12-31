package com.omninest.modules.file.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.processing.TempStagingPort;
import com.omninest.common.security.MalwareScanGateway;
import com.omninest.common.storage.ObjectStorageBuckets;
import com.omninest.common.storage.ObjectStorageClient;
import com.omninest.common.storage.ObjectStorageKey;
import com.omninest.modules.file.domain.FileIngressItem;
import com.omninest.modules.file.repository.FileIngressItemRepository;
import com.omninest.modules.file.service.FileIngressSafetyService.InspectionResult;
import com.omninest.modules.file.service.FileIngressLifecycleService.IngressCommand;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Locale;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;

/**
 * 外部业务模块的隔离暂存与扫描服务：媒体模块只持有入库记录 ID，不接触对象键。
 * 暂存对象落入隔离桶并创建入库记录；扫描走统一 fail-closed 语义；
 * 终态拒绝抛出 {@link FileIngressRejectedException}，基础设施异常按可重试抛出。
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class FileIngressStagingService {
    private final ObjectStorageClient objectStorageClient;
    private final ObjectStorageBuckets objectStorageBuckets;
    private final FileIngressLifecycleService ingressLifecycleService;
    private final FileIngressSafetyService ingressSafetyService;
    private final FileIngressItemRepository ingressItemRepository;
    private final TempStagingPort tempStagingPort;

    /**
     * 将本地文件暂存至隔离桶并创建入库记录。
     *
     * @param ownerUserId 所属用户 ID
     * @param sourceType 来源类型（如 BACKDROP）
     * @param sourceId 来源业务 ID
     * @param fileName 暂存对象文件名
     * @param mimeType MIME 类型
     * @param file 本地暂存文件
     * @return 入库记录 ID
     */
    public UUID stage(UUID ownerUserId, String sourceType, UUID sourceId, String fileName, String mimeType, Path file) {
        long sizeBytes;
        try {
            sizeBytes = Files.size(file);
        } catch (IOException exception) {
            throw new BusinessException(ErrorCode.FILE_UPLOAD_FAILED, "无法读取暂存文件大小");
        }
        // 每次暂存分配独立对象路径段，防止同资源并发重试或清道夫回收误删新一次暂存对象。
        ObjectStorageKey key = new ObjectStorageKey(
                objectStorageBuckets.quarantine(),
                "staged/" + sourceType.toLowerCase(Locale.ROOT) + "/" + ownerUserId
                        + "/" + sourceId + "/" + UUID.randomUUID() + "/" + fileName
        );
        objectStorageClient.putObject(key, file, mimeType);
        try {
            return ingressLifecycleService.open(new IngressCommand(
                    ownerUserId,
                    sourceType,
                    sourceId,
                    null,
                    key.bucket(),
                    key.objectKey(),
                    "",
                    "",
                    null,
                    fileName,
                    sizeBytes,
                    mimeType
            ));
        } catch (RuntimeException | Error exception) {
            // 入库记录尚未创建，若不立即删除隔离对象将产生无法被清道夫回收的永久孤儿。
            removeObjectQuietly(key);
            throw exception;
        }
    }

    /**
     * 执行安全扫描并回写入库状态。
     *
     * @param ingressItemId 入库记录 ID
     * @return 扫描结果（仅 CLEAN/SKIPPED 会返回）
     */
    public InspectionResult scan(UUID ingressItemId) {
        FileIngressItem item = requireItem(ingressItemId);
        ingressLifecycleService.markScanning(ingressItemId);
        InspectionResult inspection;
        try {
            inspection = ingressSafetyService.inspect(
                    quarantineKey(item),
                    item.getSizeBytes(),
                    item.getTargetName(),
                    item.getSourceType(),
                    item.getSourceTaskId() != null ? item.getSourceTaskId() : ingressItemId
            );
        } catch (BusinessException exception) {
            if (exception.errorCode() == ErrorCode.FILE_SECURITY_REJECTED) {
                ingressLifecycleService.markFailed(
                        ingressItemId, true, exception.errorCode().name(), exception.getMessage());
                throw new FileIngressRejectedException(exception.getMessage(), exception);
            }
            throw exception;
        }
        if (inspection.status() == MalwareScanGateway.Status.INFECTED) {
            ingressLifecycleService.markFailed(
                    ingressItemId, true, ErrorCode.FILE_SECURITY_REJECTED.name(), inspection.message());
            throw new FileIngressRejectedException(inspection.message());
        }
        ingressLifecycleService.markClean(ingressItemId, inspection.sha256(), -1L, null);
        return inspection;
    }

    /**
     * 将暂存对象复制到调用方自有临时文件，调用方负责删除。
     *
     * @param ingressItemId 入库记录 ID
     * @return 临时文件路径
     */
    public Path copyToTempFile(UUID ingressItemId) {
        FileIngressItem item = requireItem(ingressItemId);
        Path tempFile = null;
        try {
            tempFile = tempStagingPort.createTempFile(
                    "ingress", "ingress-staged-", safeSuffix(item.getTargetName()));
            try (InputStream inputStream =
                         objectStorageClient.getObject(quarantineKey(item));
                 OutputStream outputStream = Files.newOutputStream(tempFile)) {
                inputStream.transferTo(outputStream);
            }
            return tempFile;
        } catch (IOException | RuntimeException exception) {
            deleteTempQuietly(tempFile);
            log.warn("读取隔离暂存对象失败: ingressItemId={}, errorType={}",
                    ingressItemId, exception.getClass().getSimpleName(), exception);
            throw new BusinessException(ErrorCode.FILE_UPLOAD_FAILED, "无法读取暂存对象");
        }
    }

    /**
     * 标记入库记录已发布为正式节点并清理暂存对象。
     *
     * @param ingressItemId 入库记录 ID
     * @param resultFileNodeId 正式节点 ID
     */
    public void markAvailable(UUID ingressItemId, UUID resultFileNodeId) {
        ingressLifecycleService.markAvailable(ingressItemId, resultFileNodeId);
        releaseObject(ingressItemId);
    }

    /**
     * 在调用方事务内标记入库记录可用，暂存对象由调用方在提交后清理。
     *
     * @param ingressItemId 入库记录 ID
     * @param resultFileNodeId 发布后的文件节点 ID
     */
    public void markAvailableWithinTransaction(UUID ingressItemId, UUID resultFileNodeId) {
        ingressLifecycleService.markAvailableWithinTransaction(ingressItemId, resultFileNodeId);
    }

    /**
     * 清理暂存对象（入库记录保留，终态记录由保留期回收任务处理）。
     *
     * @param ingressItemId 入库记录 ID
     */
    public void releaseObject(UUID ingressItemId) {
        ingressItemRepository.findById(ingressItemId).ifPresent(item ->
                objectStorageClient.removeObject(quarantineKey(item)));
    }

    /**
     * 将尚未进入扫描的暂存入库记录标记为终态失败，避免中止/去重路径遗留长期 PENDING_SCAN 行。
     *
     * @param ingressItemId 入库记录 ID
     * @param errorCode 稳定错误码
     * @param summary 失败摘要
     */
    public void markAborted(UUID ingressItemId, String errorCode, String summary) {
        if (ingressItemId == null) {
            return;
        }
        try {
            ingressLifecycleService.markFailed(ingressItemId, false, errorCode, summary);
        } catch (RuntimeException exception) {
            log.warn("标记暂存入库记录中止失败，等待清道夫兜底: ingressItemId={}, errorType={}",
                    ingressItemId, exception.getClass().getSimpleName());
        }
    }

    private FileIngressItem requireItem(UUID ingressItemId) {
        return ingressItemRepository.findById(ingressItemId)
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "暂存入库记录不存在"));
    }

    private ObjectStorageKey quarantineKey(FileIngressItem item) {
        return new ObjectStorageKey(item.getQuarantineBucket(), item.getQuarantineObjectKey());
    }

    private String safeSuffix(String fileName) {
        if (fileName == null) {
            return ".bin";
        }
        int dotIndex = fileName.lastIndexOf('.');
        if (dotIndex < 0 || dotIndex == fileName.length() - 1) {
            return ".bin";
        }
        String extension = fileName.substring(dotIndex + 1).toLowerCase(Locale.ROOT);
        return extension.matches("[a-z0-9]{1,10}") ? "." + extension : ".bin";
    }

    private void removeObjectQuietly(ObjectStorageKey key) {
        try {
            objectStorageClient.removeObject(key);
        } catch (RuntimeException cleanupException) {
            log.warn("暂存失败补偿删除隔离对象失败: bucket={}, errorType={}",
                    key.bucket(), cleanupException.getClass().getSimpleName());
        }
    }

    private void deleteTempQuietly(Path tempFile) {
        if (tempFile == null) {
            return;
        }
        try {
            Files.deleteIfExists(tempFile);
        } catch (IOException exception) {
            log.debug("临时文件清理失败，交由系统临时目录策略兜底: errorType={}",
                    exception.getClass().getSimpleName());
        }
    }
}
