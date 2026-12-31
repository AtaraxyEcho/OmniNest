package com.omninest.modules.file.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.storage.ObjectStorageBuckets;
import com.omninest.common.storage.ObjectStorageClient;
import com.omninest.common.storage.ObjectStorageCompletedPart;
import com.omninest.common.storage.ObjectStorageKey;
import com.omninest.modules.file.domain.FileContentRef;
import com.omninest.modules.file.domain.FileNode;
import com.omninest.modules.file.domain.FileObject;
import com.omninest.modules.file.domain.NodeType;
import com.omninest.modules.file.domain.SourceType;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.file.dto.FileContentStream;
import com.omninest.modules.file.repository.FileContentRefRepository;
import com.omninest.modules.file.repository.FileNodeRepository;
import com.omninest.modules.file.repository.FileObjectRepository;
import com.omninest.modules.quota.service.StorageQuotaService;
import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.List;
import java.util.OptionalLong;
import java.util.UUID;
import java.util.function.IntConsumer;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * 外部引用文件晋升到受管主存储（原地晋升或复制到个人网盘）服务。
 *
 * <p>流式拉取远程字节并先写入隔离桶，经 {@link FileIngressSafetyService} 完成 ClamAV 病毒扫描、
 * 魔数探测与 SHA-256 核验后，再按 ETag 条件复制到主对象存储；全程在数据库事务之外完成网络 I/O，
 * 且在流式传输期强制执行配额字节上限，避免远程端超量推送绕过配额。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Service
public class FileExternalPromotionService {

    private static final String RESERVATION_SOURCE = "EXTERNAL_MEDIA_PROMOTE";
    private static final Duration RESERVATION_TTL = Duration.ofHours(6);
    private static final int PART_SIZE_BYTES = 16 * 1024 * 1024;
    private static final long DEFAULT_MAX_PROMOTION_BYTES = 15L * 1024 * 1024 * 1024;
    private static final int MAX_NODE_NAME_LENGTH = 255;
    private static final String PERSONAL_COPY_FOLDER = "外部影视副本";

    private final FileNodeRepository fileNodeRepository;
    private final FileObjectRepository fileObjectRepository;
    private final FileContentRefRepository contentRefRepository;
    private final FileContentAccessService fileContentAccessService;
    private final ObjectStorageBuckets objectStorageBuckets;
    private final ObjectStorageClient objectStorageClient;
    private final StorageQuotaService storageQuotaService;
    private final PlatformTransactionManager transactionManager;
    private final FileIngressSafetyService fileIngressSafetyService;

    @Autowired
    public FileExternalPromotionService(
            FileNodeRepository fileNodeRepository,
            FileObjectRepository fileObjectRepository,
            FileContentRefRepository contentRefRepository,
            FileContentAccessService fileContentAccessService,
            ObjectStorageBuckets objectStorageBuckets,
            ObjectStorageClient objectStorageClient,
            StorageQuotaService storageQuotaService,
            PlatformTransactionManager transactionManager,
            FileIngressSafetyService fileIngressSafetyService
    ) {
        this.fileNodeRepository = fileNodeRepository;
        this.fileObjectRepository = fileObjectRepository;
        this.contentRefRepository = contentRefRepository;
        this.fileContentAccessService = fileContentAccessService;
        this.objectStorageBuckets = objectStorageBuckets;
        this.objectStorageClient = objectStorageClient;
        this.storageQuotaService = storageQuotaService;
        this.transactionManager = transactionManager;
        this.fileIngressSafetyService = fileIngressSafetyService;
    }

    FileExternalPromotionService(
            FileNodeRepository fileNodeRepository,
            FileObjectRepository fileObjectRepository,
            FileContentRefRepository contentRefRepository,
            FileContentAccessService fileContentAccessService,
            ObjectStorageBuckets objectStorageBuckets,
            ObjectStorageClient objectStorageClient,
            StorageQuotaService storageQuotaService,
            PlatformTransactionManager transactionManager
    ) {
        this(
                fileNodeRepository,
                fileObjectRepository,
                contentRefRepository,
                fileContentAccessService,
                objectStorageBuckets,
                objectStorageClient,
                storageQuotaService,
                transactionManager,
                null
        );
    }

    /**
     * 管理员原地晋升：保持原 {@code FileNode.id} 与影视元数据/观看进度/字幕关联不变，
     * 仅将底层字节迁入受管对象存储并将 {@code FileContentRef.promotedToManaged} 置为 true。
     *
     * @param taskId 任务 ID（用于配额预留幂等键）
     * @param catalogOwnerId 媒体库目录所有者 ID
     * @param fileNodeId 原外部引用文件节点 ID
     * @param progressCallback 进度回调（0~100）
     * @return 晋升结果
     */
    public PromotionResult promoteInPlace(
            UUID taskId,
            UUID catalogOwnerId,
            UUID fileNodeId,
            IntConsumer progressCallback
    ) {
        FileNode snapshot = loadExternalNode(fileNodeId);
        long expectedBytes = Math.max(0L, snapshot.getSizeBytes());
        storageQuotaService.reserve(catalogOwnerId, RESERVATION_SOURCE, taskId, expectedBytes,
                Instant.now().plus(RESERVATION_TTL));
        long maxAllowedBytes = resolveMaxAllowedBytes(catalogOwnerId, expectedBytes);
        ObjectStorageKey quarantineKey = new ObjectStorageKey(
                objectStorageBuckets.quarantine(),
                "external-promotions/" + catalogOwnerId + "/" + taskId + "/" + UUID.randomUUID()
        );
        ObjectStorageKey targetKey = new ObjectStorageKey(
                objectStorageBuckets.userFiles(),
                "promoted/" + catalogOwnerId + "/" + fileNodeId + "/" + UUID.randomUUID()
        );
        try {
            UploadedObject uploaded = stageAndPromoteThroughQuarantine(
                    taskId, snapshot, quarantineKey, targetKey, maxAllowedBytes, progressCallback);
            TransactionTemplate writeTx = newWriteTransaction();
            writeTx.executeWithoutResult(status -> {
                FileNode node = fileNodeRepository.findByIdAndDeletedFalse(fileNodeId)
                        .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "文件节点已不存在"));
                if (node.getCurrentObjectId() != null) {
                    throw new BusinessException(ErrorCode.CONFLICT, "该视频已晋升至 OmniNest 受管存储");
                }
                FileObject fileObject = persistFileObject(targetKey, uploaded, uploaded.mimeType());
                fileNodeRepository.lockDirectoryTree(catalogOwnerId, SpaceType.PERSONAL);
                FileNode folder = ensurePersonalCopyFolder(catalogOwnerId);
                String targetName = resolveUniqueFileName(catalogOwnerId, folder.getId(), node.getName());
                node.setParentId(folder.getId());
                node.setName(targetName);
                node.setCurrentObjectId(fileObject.getId());
                node.setSourceType(SourceType.RCLONE.getValue());
                node.setMimeType(uploaded.mimeType());
                node.setSizeBytes(uploaded.sizeBytes());
                // 迁入受管目录并维护 parentId 与 normalizedPath 一致性，避免泄露到个人网盘根目录。
                node.setNormalizedPath(folder.getNormalizedPath() + "/" + targetName);
                fileNodeRepository.save(node);

                contentRefRepository.findByFileNodeId(fileNodeId).ifPresent(ref -> {
                    ref.setPromotedToManaged(true);
                    ref.setAvailabilityStatus("AVAILABLE");
                    contentRefRepository.save(ref);
                });
                storageQuotaService.settleReservation(RESERVATION_SOURCE, taskId, uploaded.sizeBytes());
            });
            return new PromotionResult(fileNodeId, uploaded.sizeBytes(), "IN_PLACE");
        } catch (RuntimeException exception) {
            cleanupOnFailure(taskId, targetKey);
            throw exception;
        } finally {
            removeObjectQuietly(quarantineKey);
        }
    }

    /**
     * 普通成员个人副本：保留共享库原外部引用不变，将远程视频复制到请求者个人网盘。
     *
     * @param taskId 任务 ID
     * @param requesterUserId 请求成员用户 ID
     * @param sourceFileNodeId 源外部引用文件节点 ID
     * @param progressCallback 进度回调（0~100）
     * @return 复制结果（新生成的个人文件节点 ID）
     */
    public PromotionResult copyToPersonalDrive(
            UUID taskId,
            UUID requesterUserId,
            UUID sourceFileNodeId,
            IntConsumer progressCallback
    ) {
        FileNode sourceSnapshot = loadExternalNode(sourceFileNodeId);
        long expectedBytes = Math.max(0L, sourceSnapshot.getSizeBytes());
        storageQuotaService.reserve(requesterUserId, RESERVATION_SOURCE, taskId, expectedBytes,
                Instant.now().plus(RESERVATION_TTL));
        long maxAllowedBytes = resolveMaxAllowedBytes(requesterUserId, expectedBytes);
        ObjectStorageKey quarantineKey = new ObjectStorageKey(
                objectStorageBuckets.quarantine(),
                "external-promotions/" + requesterUserId + "/" + taskId + "/" + UUID.randomUUID()
        );
        ObjectStorageKey targetKey = new ObjectStorageKey(
                objectStorageBuckets.userFiles(),
                "users/" + requesterUserId + "/promoted/" + UUID.randomUUID()
        );
        try {
            UploadedObject uploaded = stageAndPromoteThroughQuarantine(
                    taskId, sourceSnapshot, quarantineKey, targetKey, maxAllowedBytes, progressCallback);
            TransactionTemplate writeTx = newWriteTransaction();
            UUID createdNodeId = writeTx.execute(status -> {
                fileNodeRepository.lockDirectoryTree(requesterUserId, SpaceType.PERSONAL);
                FileNode folder = ensurePersonalCopyFolder(requesterUserId);
                String targetName = resolveUniqueFileName(requesterUserId, folder.getId(), sourceSnapshot.getName());
                FileObject fileObject = persistFileObject(targetKey, uploaded, uploaded.mimeType());
                FileNode copy = new FileNode();
                copy.setId(UUID.randomUUID());
                copy.setOwnerUserId(requesterUserId);
                copy.setParentId(folder.getId());
                copy.setNodeType(NodeType.FILE.getValue());
                copy.setName(targetName);
                copy.setNormalizedPath(folder.getNormalizedPath() + "/" + targetName);
                copy.setMimeType(uploaded.mimeType());
                copy.setSizeBytes(uploaded.sizeBytes());
                copy.setCurrentObjectId(fileObject.getId());
                copy.setSourceType(SourceType.RCLONE.getValue());
                copy.setSpaceType(SpaceType.PERSONAL);
                copy.setUploadedBy(requesterUserId);
                fileNodeRepository.save(copy);
                storageQuotaService.settleReservation(RESERVATION_SOURCE, taskId, uploaded.sizeBytes());
                return copy.getId();
            });
            return new PromotionResult(createdNodeId, uploaded.sizeBytes(), "PERSONAL_COPY");
        } catch (RuntimeException exception) {
            cleanupOnFailure(taskId, targetKey);
            throw exception;
        } finally {
            removeObjectQuietly(quarantineKey);
        }
    }

    /**
     * 先将远端字节有界流式写入隔离桶，经 ClamAV/Tika/SHA-256 核验后再按 ETag 晋升至主桶。
     */
    private UploadedObject stageAndPromoteThroughQuarantine(
            UUID taskId,
            FileNode sourceNode,
            ObjectStorageKey quarantineKey,
            ObjectStorageKey targetKey,
            long maxAllowedBytes,
            IntConsumer progressCallback
    ) {
        UploadedObject staged = streamUpload(sourceNode, quarantineKey, maxAllowedBytes, progressCallback);
        String effectiveMimeType = staged.mimeType();
        String effectiveSha256 = staged.sha256();
        String sourceETag = null;
        if (fileIngressSafetyService != null) {
            FileIngressSafetyService.InspectionResult inspection = fileIngressSafetyService.inspect(
                    quarantineKey,
                    staged.sizeBytes(),
                    sourceNode.getName(),
                    "EXTERNAL_PROMOTE",
                    taskId
            );
            if (inspection.actualSizeBytes() >= 0L && inspection.actualSizeBytes() != staged.sizeBytes()) {
                throw new BusinessException(ErrorCode.FILE_UPLOAD_FAILED, "晋升文件安全扫描校验大小不一致");
            }
            if (inspection.detectedMimeType() != null && !inspection.detectedMimeType().isBlank()) {
                effectiveMimeType = inspection.detectedMimeType();
            }
            if (inspection.sha256() != null && !inspection.sha256().isBlank()) {
                effectiveSha256 = inspection.sha256();
            }
            sourceETag = inspection.sourceETag();
        }
        objectStorageClient.copyObject(quarantineKey, targetKey, effectiveMimeType, sourceETag);
        reportProgress(progressCallback, 95);
        return new UploadedObject(staged.sizeBytes(), effectiveSha256, effectiveMimeType);
    }

    private FileNode loadExternalNode(UUID fileNodeId) {
        FileNode node = fileNodeRepository.findByIdAndDeletedFalse(fileNodeId)
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "文件不存在"));
        if (node.getCurrentObjectId() != null || !SourceType.EXTERNAL.getValue().equals(node.getSourceType())) {
            throw new BusinessException(ErrorCode.CONFLICT, "该文件已在 OmniNest 受管存储中，无需重复复制");
        }
        return node;
    }

    private UploadedObject streamUpload(
            FileNode sourceNode,
            ObjectStorageKey targetKey,
            long maxAllowedBytes,
            IntConsumer progressCallback
    ) {
        String mimeType = sourceNode.getMimeType() == null || sourceNode.getMimeType().isBlank()
                ? "application/octet-stream"
                : sourceNode.getMimeType();
        MessageDigest sha256 = newSha256();
        try (FileContentStream content = fileContentAccessService.open(sourceNode)) {
            if (content.sizeBytes() > maxAllowedBytes) {
                throw new BusinessException(ErrorCode.FILE_QUOTA_EXCEEDED, "外部文件实际大小超过已预留配额上限");
            }
            long totalExpected = content.sizeBytes() > 0L ? content.sizeBytes() : sourceNode.getSizeBytes();
            InputStream input = content.inputStream();
            byte[] chunkBuffer = new byte[PART_SIZE_BYTES];
            int firstLimit = (int) Math.min(PART_SIZE_BYTES, Math.min(maxAllowedBytes + 1L, Integer.MAX_VALUE));
            int firstRead = readFully(input, chunkBuffer, firstLimit);
            if (firstRead > maxAllowedBytes) {
                throw new BusinessException(ErrorCode.FILE_QUOTA_EXCEEDED, "外部文件实际字节数超过已预留配额上限");
            }
            if (firstRead < PART_SIZE_BYTES) {
                if (firstRead == maxAllowedBytes && input.read() >= 0) {
                    throw new BusinessException(ErrorCode.FILE_QUOTA_EXCEEDED, "外部文件实际字节数超过已预留配额上限");
                }
                int len = Math.max(0, firstRead);
                sha256.update(chunkBuffer, 0, len);
                objectStorageClient.putObject(targetKey, new ByteArrayInputStream(chunkBuffer, 0, len), len, mimeType);
                reportProgress(progressCallback, 85);
                return new UploadedObject(len, HexFormat.of().formatHex(sha256.digest()), mimeType);
            }
            String uploadId = objectStorageClient.initiateMultipartUpload(targetKey, mimeType);
            List<ObjectStorageCompletedPart> completedParts = new ArrayList<>();
            long uploadedBytes = 0L;
            int partNumber = 1;
            try {
                int bytesInBuffer = firstRead;
                while (bytesInBuffer > 0) {
                    if (uploadedBytes + bytesInBuffer > maxAllowedBytes) {
                        throw new BusinessException(
                                ErrorCode.FILE_QUOTA_EXCEEDED, "外部文件实际字节数超过已预留配额上限");
                    }
                    sha256.update(chunkBuffer, 0, bytesInBuffer);
                    ObjectStorageCompletedPart part = objectStorageClient.uploadPart(
                            targetKey,
                            uploadId,
                            partNumber++,
                            new ByteArrayInputStream(chunkBuffer, 0, bytesInBuffer),
                            bytesInBuffer
                    );
                    completedParts.add(part);
                    uploadedBytes += bytesInBuffer;
                    if (totalExpected > 0L) {
                        int percent = (int) Math.min(85L, Math.max(5L, (uploadedBytes * 80L) / totalExpected + 5L));
                        reportProgress(progressCallback, percent);
                    }
                    long remainingAllowance = maxAllowedBytes - uploadedBytes;
                    if (remainingAllowance == 0L) {
                        if (input.read() >= 0) {
                            throw new BusinessException(
                                    ErrorCode.FILE_QUOTA_EXCEEDED, "外部文件实际字节数超过已预留配额上限");
                        }
                        break;
                    }
                    int nextLimit = (int) Math.min(
                            PART_SIZE_BYTES, Math.min(remainingAllowance + 1L, Integer.MAX_VALUE));
                    bytesInBuffer = readFully(input, chunkBuffer, nextLimit);
                }
                objectStorageClient.completeMultipartUpload(targetKey, uploadId, completedParts);
                return new UploadedObject(uploadedBytes, HexFormat.of().formatHex(sha256.digest()), mimeType);
            } catch (RuntimeException | IOException exception) {
                try {
                    objectStorageClient.abortMultipartUpload(targetKey, uploadId);
                } catch (RuntimeException abortEx) {
                    log.debug("中止分片上传失败: bucket={}, errorType={}",
                            targetKey.bucket(), abortEx.getClass().getSimpleName());
                }
                throw exception;
            }
        } catch (IOException exception) {
            throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "读取远程文件流失败: " + exception.getMessage());
        }
    }

    private FileObject persistFileObject(ObjectStorageKey key, UploadedObject uploaded, String mimeType) {
        FileObject object = new FileObject();
        object.setId(UUID.randomUUID());
        object.setBucketName(key.bucket());
        object.setObjectKey(key.objectKey());
        object.setSizeBytes(uploaded.sizeBytes());
        object.setSha256(uploaded.sha256());
        object.setMimeType(mimeType == null || mimeType.isBlank() ? "application/octet-stream" : mimeType);
        return fileObjectRepository.save(object);
    }

    /**
     * 计算流式晋升允许读取的最大字节数：
     * 外部元数据缺失大小（{@code expectedBytes == 0}）时，有限额用户必须按当前剩余配额夹紧上限，
     * 防止远端推送远超用户配额的数据并借 0 字节预留绕过配额控制。
     */
    private long resolveMaxAllowedBytes(UUID ownerUserId, long expectedBytes) {
        if (expectedBytes > 0L) {
            return expectedBytes;
        }
        OptionalLong remaining = storageQuotaService.remainingQuotaBytes(ownerUserId);
        if (remaining != null && remaining.isPresent()) {
            long allowance = Math.min(DEFAULT_MAX_PROMOTION_BYTES, Math.max(0L, remaining.getAsLong()));
            if (allowance <= 0L) {
                throw new BusinessException(ErrorCode.FILE_QUOTA_EXCEEDED, "存储配额不足");
            }
            return allowance;
        }
        return DEFAULT_MAX_PROMOTION_BYTES;
    }

    private FileNode ensurePersonalCopyFolder(UUID ownerUserId) {
        String folderName = PERSONAL_COPY_FOLDER;
        int suffix = 1;
        while (true) {
            FileNode existing = fileNodeRepository
                    .findFirstByOwnerUserIdAndSpaceTypeAndParentIdIsNullAndNameAndDeletedFalse(
                            ownerUserId, SpaceType.PERSONAL, folderName)
                    .orElse(null);
            if (existing == null) {
                FileNode folder = new FileNode();
                folder.setId(UUID.randomUUID());
                folder.setOwnerUserId(ownerUserId);
                folder.setParentId(null);
                folder.setNodeType(NodeType.FOLDER.getValue());
                folder.setName(folderName);
                folder.setNormalizedPath("/" + folderName);
                folder.setSizeBytes(0L);
                folder.setSourceType(SourceType.RCLONE.getValue());
                folder.setSpaceType(SpaceType.PERSONAL);
                folder.setUploadedBy(ownerUserId);
                return fileNodeRepository.save(folder);
            }
            if (NodeType.FOLDER.getValue().equals(existing.getNodeType())) {
                return existing;
            }
            // 同名节点已被普通文件占用时不能把 FILE 当父目录，顺延目录名以保证结构合法。
            folderName = PERSONAL_COPY_FOLDER + " (" + suffix++ + ")";
        }
    }

    private String resolveUniqueFileName(UUID ownerUserId, UUID parentId, String originalName) {
        String baseName = truncateFileName(originalName, "");
        String candidate = baseName;
        int suffix = 1;
        while (fileNodeRepository.findFirstByOwnerUserIdAndSpaceTypeAndParentIdAndNameAndDeletedFalse(
                ownerUserId, SpaceType.PERSONAL, parentId, candidate).isPresent()) {
            candidate = truncateFileName(originalName, " (" + suffix + ")");
            suffix++;
        }
        return candidate;
    }

    private static String truncateFileName(String originalName, String suffixText) {
        String safeName = (originalName == null || originalName.isBlank()) ? "unnamed" : originalName;
        int dot = safeName.lastIndexOf('.');
        String stem = dot > 0 ? safeName.substring(0, dot) : safeName;
        String ext = dot > 0 ? safeName.substring(dot) : "";
        int maxLength = MAX_NODE_NAME_LENGTH;
        if (ext.length() + suffixText.length() >= maxLength) {
            int maxExt = Math.max(0, maxLength - suffixText.length() - 1);
            ext = ext.substring(0, Math.min(ext.length(), maxExt));
        }
        int maxStem = Math.max(1, maxLength - ext.length() - suffixText.length());
        String trimmedStem = stem.length() > maxStem ? stem.substring(0, maxStem) : stem;
        return trimmedStem + suffixText + ext;
    }

    private void cleanupOnFailure(UUID taskId, ObjectStorageKey uploadedKey) {
        try {
            storageQuotaService.releaseReservation(RESERVATION_SOURCE, taskId);
        } catch (RuntimeException releaseEx) {
            log.warn("释放晋升配额预留失败: taskId={}, errorType={}",
                    taskId, releaseEx.getClass().getSimpleName());
        }
        removeObjectQuietly(uploadedKey);
    }

    private void removeObjectQuietly(ObjectStorageKey key) {
        if (key == null) {
            return;
        }
        try {
            objectStorageClient.removeObject(key);
        } catch (RuntimeException removeEx) {
            log.warn("清理晋升临时或失败对象失败: bucket={}, errorType={}",
                    key.bucket(), removeEx.getClass().getSimpleName());
        }
    }

    private TransactionTemplate newWriteTransaction() {
        TransactionTemplate tx = new TransactionTemplate(transactionManager);
        tx.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
        return tx;
    }

    private static int readFully(InputStream input, byte[] buffer, int maxLen) throws IOException {
        int limit = Math.min(buffer.length, Math.max(0, maxLen));
        int offset = 0;
        while (offset < limit) {
            int read = input.read(buffer, offset, limit - offset);
            if (read < 0) {
                break;
            }
            offset += read;
        }
        return offset;
    }

    private static void reportProgress(IntConsumer callback, int percent) {
        if (callback != null) {
            callback.accept(percent);
        }
    }

    private static MessageDigest newSha256() {
        try {
            return MessageDigest.getInstance("SHA-256");
        } catch (NoSuchAlgorithmException exception) {
            throw new IllegalStateException("SHA-256 不可用", exception);
        }
    }

    private record UploadedObject(long sizeBytes, String sha256, String mimeType) {
    }

    /**
     * 外部文件晋升结果。
     *
     * @param fileNodeId 晋升或复制后的受管文件节点 ID
     * @param sizeBytes 实际写入字节数
     * @param mode 执行模式（{@code IN_PLACE} / {@code PERSONAL_COPY}）
     */
    public record PromotionResult(UUID fileNodeId, long sizeBytes, String mode) {
    }
}
