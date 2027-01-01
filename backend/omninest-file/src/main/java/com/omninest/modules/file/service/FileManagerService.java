package com.omninest.modules.file.service;

import com.omninest.common.api.PageClamps;
import com.omninest.common.api.PageResponse;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.storage.ObjectStorageClient;
import com.omninest.common.storage.ObjectStorageKey;
import com.omninest.common.sync.SyncAction;
import com.omninest.common.sync.SyncEventCommand;
import com.omninest.common.sync.SyncScope;
import com.omninest.common.sync.UserSyncEventRecorder;
import com.omninest.common.util.LikePatterns;
import com.omninest.modules.quota.service.StorageQuotaService;
import com.omninest.modules.file.domain.FileNode;
import com.omninest.modules.file.domain.FileObject;
import com.omninest.modules.file.domain.NodeType;
import com.omninest.modules.file.domain.SourceType;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.file.dto.FileNodeDto;
import com.omninest.modules.file.dto.FileContentStream;
import com.omninest.common.security.RequestPrincipal;
import com.omninest.modules.file.repository.FileAccessRecordRepository;
import com.omninest.modules.file.repository.FileNodeRepository;
import com.omninest.modules.file.repository.FileObjectRepository;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.Semaphore;
import java.util.stream.Collectors;
import java.util.zip.ZipEntry;
import java.util.zip.ZipOutputStream;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * 文件核心操作服务。
 * 负责最近访问、访问记录、节点复制与 ZIP 打包下载。
 * 收藏、分享、版本、外部存储与上传队列由对应的专项服务负责。
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class FileManagerService {

    /**
     * {@code file_nodes.name} 列宽；副本追加序号时按它截短词干。
     */
    private static final int MAX_NAME_LENGTH = 255;
    /** 单次同步复制的子树节点上限，与分享转存保持同一量级。 */
    private static final int MAX_SYNC_COPY_NODES = 2_000;

    private final FileNodeRepository fileNodeRepository;
    private final FileAccessRecordRepository accessRecordRepository;
    private final FileObjectRepository fileObjectRepository;
    private final ObjectStorageClient objectStorageClient;
    private final FileNodeSupport fileNodeSupport;
    private final StorageQuotaService storageQuotaService;
    private final SharedSpaceQuotaService sharedSpaceQuotaService;
    private final SharedSpaceService sharedSpaceService;
    private final UserSyncEventRecorder syncEventRecorder;
    private final FileDownloadContentService fileDownloadContentService;
    private final TransactionTemplate transactionTemplate;

    /** 单次打包总字节上限；默认 5GB，超限让客户端分批下载。 */
    private long maxBatchDownloadTotalBytes = 5L * 1024 * 1024 * 1024;

    /**
     * 同实例并发打包上限：防止多个同步流同时占满 Servlet 线程与对象存储带宽。
     *
     * <p>跨 API 副本的全局上限由生产入口 Nginx 的 {@code limit_conn} 按凭据计数；
     * 后端端口只绑定回环地址，外部请求不会绕过该入口。两层上限必须同时存在。</p>
     */
    private final Semaphore batchDownloadSlots = new Semaphore(2);
    /** 单用户并发打包上限（1 路），避免单个慢客户端占满全局 2 槽位饿死其他用户。 */
    private final ConcurrentHashMap<UUID, Boolean> activeBatchDownloadUsers = new ConcurrentHashMap<>();

    @Value("${file.batch-download.max-total-bytes:5368709120}")
    void setMaxBatchDownloadTotalBytes(long maxBatchDownloadTotalBytes) {
        this.maxBatchDownloadTotalBytes = maxBatchDownloadTotalBytes;
    }

    /**
     * 分页查询用户最近访问的文件。
     *
     * @param ownerUserId 用户 ID
     * @param page 页码，从零开始
     * @param size 每页条数
     * @return 最近访问文件分页
     */
    @Transactional(readOnly = true)
    public PageResponse<FileNodeDto> listRecentFiles(UUID ownerUserId, int page, int size) {
        int safePage = PageClamps.safePage(page);
        int safeSize = PageClamps.safeSize(size);
        PageRequest pageRequest = PageRequest.of(safePage, safeSize);
        Page<FileNode> nodes = accessRecordRepository.findRecentNodes(
                ownerUserId,
                SpaceType.PERSONAL,
                pageRequest);
        if (nodes.isEmpty() && nodes.getTotalElements() == 0L) {
            nodes = fileNodeRepository.findRecentPersonalFilesByUpdatedAtDesc(
                    ownerUserId,
                    SpaceType.PERSONAL,
                    pageRequest);
        }
        return PageResponse.of(
                fileNodeSupport.toNodeDtos(nodes.getContent(), ownerUserId),
                safePage,
                safeSize,
                nodes.getTotalElements());
    }

    /**
     * 记录文件访问。
     *
     * @param ownerUserId 用户 ID
     * @param fileId      文件节点 ID
     */
    @Transactional(rollbackFor = Exception.class)
    public void recordAccess(UUID ownerUserId, UUID fileId) {
        fileNodeSupport.findVisibleNode(ownerUserId, fileId);
        accessRecordRepository.upsertAccess(ownerUserId, fileId, Instant.now());
    }

    /**
     * 复制文件或文件夹到目标位置。
     * 文件夹按整棵子树递归复制，节点、层级与配额口径与源子树一致。
     *
     * @param userId         用户 ID
     * @param sourceId       源文件/文件夹 ID
     * @param targetParentId 目标父文件夹 ID，null 表示复制到根目录
     * @return 新创建的文件节点
     */
    @Transactional(rollbackFor = Exception.class)
    public FileNodeDto copyNode(UUID userId, UUID sourceId, UUID targetParentId) {
        return copyNode(userId, sourceId, targetParentId, null);
    }

    /**
     * 复制文件或文件夹到目标位置，允许显式选择个人或共享空间。
     *
     * @param userId         用户 ID
     * @param sourceId       源文件/文件夹 ID
     * @param targetParentId 目标父文件夹 ID，null 表示目标空间根目录
     * @param targetSpace    目标空间；null 时保持旧调用语义
     * @return 新创建的文件节点
     */
    @Transactional(rollbackFor = Exception.class)
    public FileNodeDto copyNode(UUID userId, UUID sourceId, UUID targetParentId, SpaceType targetSpace) {
        // 先读取目标/源涉及的空间轮廓以确定加锁顺序，拿锁后再重载目标与源节点，
        // 避免并发改名/移动导致 parent_id 与 normalized_path 分裂或同名冲突 500。
        FileNode probeSource = fileNodeSupport.findVisibleNode(userId, sourceId);
        FileNode probeTarget = fileNodeSupport.resolveCopyTargetParent(userId, targetParentId);
        SpaceType resolvedSpace = targetSpace != null
                ? targetSpace
                : (probeTarget != null ? probeTarget.getSpaceType() : probeSource.getSpaceType());
        lockCopyDirectoryTrees(probeSource, userId, resolvedSpace);
        FileNode source = fileNodeSupport.findVisibleNode(userId, sourceId);
        FileNode targetParent = fileNodeSupport.resolveCopyTargetParent(userId, targetParentId);
        return copyNode(userId, source, targetParent, targetSpace, null);
    }

    /**
     * 将已完成定向分享授权的个人空间节点复制到接收者个人空间。
     *
     * <p>调用方必须凭真实接收关系校验分享状态、下载能力与访问次数；本方法只负责
     * 已授权源的复制落地，不接受分享令牌，也不根据 shareId 自行放大权限。</p>
     *
     * @param userId         接收者用户 ID
     * @param source         分享所有者个人空间中的存活节点
     * @param targetParentId 接收者个人空间目标目录，null 表示根目录
     * @return 接收者新建的副本
     */
    @Transactional(rollbackFor = Exception.class)
    public FileNodeDto copyNodeFromShare(UUID userId, FileNode source, UUID targetParentId) {
        if (source == null || source.isDeleted() || source.getSpaceType() != SpaceType.PERSONAL) {
            throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "分享源文件不存在或已被删除");
        }
        lockCopyDirectoryTrees(source, userId, SpaceType.PERSONAL);
        FileNode freshSource = fileNodeRepository.findByIdAndOwnerUserIdAndDeletedFalse(
                        source.getId(), source.getOwnerUserId())
                .filter(node -> node.getSpaceType() == SpaceType.PERSONAL)
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "分享源文件不存在或已被删除"));
        fileNodeSupport.requireShareable(freshSource);
        FileNode targetParent = resolvePersonalCopyTargetParent(userId, targetParentId);
        return copyNode(userId, freshSource, targetParent, SpaceType.PERSONAL, SourceType.SHARE);
    }

    /**
     * 按全局一致顺序（SHARED 优先，再按 ownerUserId 升序锁定 PERSONAL）获取目录树锁，
     * 防止跨用户/跨空间并发复制产生死锁或目录路径分裂。
     */
    private void lockCopyDirectoryTrees(FileNode source, UUID targetUserId, SpaceType targetSpace) {
        boolean lockShared = source.getSpaceType() == SpaceType.SHARED || targetSpace == SpaceType.SHARED;
        if (lockShared) {
            fileNodeRepository.lockDirectoryTree(null, SpaceType.SHARED);
        }
        List<UUID> personalOwners = new ArrayList<>(2);
        if (source.getSpaceType() == SpaceType.PERSONAL && source.getOwnerUserId() != null) {
            personalOwners.add(source.getOwnerUserId());
        }
        if (targetSpace == SpaceType.PERSONAL && targetUserId != null && !personalOwners.contains(targetUserId)) {
            personalOwners.add(targetUserId);
        }
        personalOwners.sort(UUID::compareTo);
        for (UUID ownerId : personalOwners) {
            fileNodeRepository.lockDirectoryTree(ownerId, SpaceType.PERSONAL);
        }
    }

    private FileNodeDto copyNode(
            UUID userId,
            FileNode source,
            FileNode targetParent,
            SpaceType targetSpace,
            SourceType copySourceType
    ) {
        fileNodeSupport.requireShareable(source);
        UUID resolvedParentId = targetParent != null ? targetParent.getId() : null;
        SpaceType resolvedSpace = targetSpace != null
                ? targetSpace
                : (targetParent != null ? targetParent.getSpaceType() : source.getSpaceType());

        if (targetSpace == null && targetParent != null && source.getSpaceType() != targetParent.getSpaceType()) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "不能在不同空间之间复制文件");
        }
        if (targetSpace != null && targetParent != null && targetSpace != targetParent.getSpaceType()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "目标空间与目标文件夹不一致");
        }
        if (resolvedSpace == SpaceType.SHARED) {
            sharedSpaceService.requireSharedWrite(userId);
        }
        // 复制共享空间内容会生成本人名下的个人副本；共享空间停用或无下载权限时，原上传者亦不能借复制提取正文。
        if (source.getSpaceType() == SpaceType.SHARED && !sharedSpaceService.canDownload(userId)) {
            throw new BusinessException(ErrorCode.DOWNLOAD_PERMISSION_REQUIRED, "无权限下载该共享文件");
        }

        String copyName = resolveAvailableName(userId, resolvedSpace, resolvedParentId, source.getName());
        boolean isFolder = NodeType.FOLDER.getValue().equals(source.getNodeType());
        if (isFolder && targetParent != null && isInsideSubtree(source, targetParent)) {
            throw new BusinessException(ErrorCode.FILE_PATH_INVALID, "不能把文件夹复制到自身内部");
        }

        // 文件夹必须整棵子树一起复制，否则副本是一个空壳，用户按「复制文件夹」预期丢失全部内容；
        // 后代路径前缀已带尾斜杠，不会把同名前缀的兄弟目录卷进来。
        List<FileNode> subtree = new ArrayList<>();
        subtree.add(source);
        if (isFolder) {
            String prefix = LikePatterns.escapeSpecials(source.getNormalizedPath() + "/");
            // 先按索引计数前置熔断，避免超大目录先全量实体化入 JVM 堆再因超限被拒。
            long descendantCount = source.getSpaceType() == SpaceType.SHARED
                    ? fileNodeRepository.countBySpaceTypeAndNormalizedPathStartingWithAndDeletedFalse(
                            SpaceType.SHARED, prefix)
                    : fileNodeRepository.countByOwnerUserIdAndSpaceTypeAndNormalizedPathStartingWithAndDeletedFalse(
                            source.getOwnerUserId(), SpaceType.PERSONAL, prefix);
            if (descendantCount >= MAX_SYNC_COPY_NODES) {
                throw new BusinessException(ErrorCode.PARAM_ERROR,
                        "单次复制目录包含节点过多（上限 " + MAX_SYNC_COPY_NODES + " 个），请分批复制");
            }
            List<FileNode> descendants = source.getSpaceType() == SpaceType.SHARED
                    ? fileNodeRepository.findBySpaceTypeAndNormalizedPathStartingWithAndDeletedFalse(
                            SpaceType.SHARED, prefix)
                    : fileNodeRepository.findByOwnerUserIdAndSpaceTypeAndNormalizedPathStartingWithAndDeletedFalse(
                            source.getOwnerUserId(), SpaceType.PERSONAL, prefix);
            subtree.addAll(descendants.stream()
                    // 派生资产与只读引用节点（本地挂载/外部云端）没有受管对象：复制会生成
                    // currentObjectId 为空的僵尸文件，并把不计费的字节计入配额。
                    .filter(node -> !SourceType.isHiddenFromFileManager(node.getSourceType()))
                    // 父节点必须先于子节点建副本，才能按父子映射推导新路径
                    .sorted(Comparator.comparingInt(node -> node.getNormalizedPath().length()))
                    .toList());
        }

        if (subtree.size() > MAX_SYNC_COPY_NODES) {
            throw new BusinessException(ErrorCode.PARAM_ERROR,
                    "单次复制目录包含节点过多（上限 " + MAX_SYNC_COPY_NODES + " 个），请分批复制");
        }
        // 无论复制到个人空间还是共享空间内，新副本的 ownerUserId 都会改写为复制者本人；
        // 无 CAN_DOWNLOAD 的成员不得借“复制含他人文件的共享目录”洗白归属从而绕过下载限制。
        if (source.getSpaceType() == SpaceType.SHARED
                && !sharedSpaceService.canDownload(userId)
                && subtree.stream().anyMatch(node -> !userId.equals(node.getOwnerUserId()))) {
            throw new BusinessException(ErrorCode.DOWNLOAD_PERMISSION_REQUIRED, "无权限下载该共享文件");
        }

        // 先按“实际会创建副本的节点”生成复制计划，再按计划计费：
        // 历史数据可能存在父节点缺失或软删除状态不一致的孤儿分支，它们会被跳过；
        // 若按扫到的整棵子树预扣配额，跳过的字节数与文件数就永久虚增在账上。
        Map<UUID, FileNode> copyById = new HashMap<>();
        List<FileNode> copies = new ArrayList<>(subtree.size());
        FileNode copiedRoot = null;
        long fileCount = 0L;
        long totalBytes = 0L;
        for (FileNode node : subtree) {
            FileNode newParent = node == source ? targetParent : copyById.get(node.getParentId());
            if (node != source && newParent == null) {
                // 祖先被回收站或跨空间过滤掉时整条分支一并跳过，避免生成挂空父级的孤儿节点
                continue;
            }
            FileNode copy = copyNodeShape(node, userId, newParent, resolvedSpace,
                    node == source ? copyName : node.getName(), copySourceType);
            if (node == source) {
                copiedRoot = copy;
            }
            copyById.put(node.getId(), copy);
            copies.add(copy);
            if (NodeType.FILE.getValue().equals(node.getNodeType())) {
                totalBytes += node.getSizeBytes();
                fileCount++;
            }
        }
        if (copySourceType == SourceType.SHARE) {
            requireReadableShareSubtree(copies);
        }
        chargeQuotaForCopy(userId, resolvedSpace, totalBytes, fileCount);
        // 预生成主键后整棵子树一次 saveAll：逐节点 save 会为每行单独 flush。
        fileNodeRepository.saveAll(copies);
        // 副本沿用同一 currentObjectId，正文早已索引在本人目录，复制不需要任何索引写入。
        recordFileEvent(userId, copiedRoot.getId(), SyncAction.CREATED);
        log.info("文件复制完成: sourceId={}, copyId={}, ownerUserId={}, 复制节点数={}",
                source.getId(), copiedRoot.getId(), userId, copies.size());
        return fileNodeSupport.toNodeDto(copiedRoot);
    }

    /**
     * 复制节点的形态字段到新的目标父级下，内容对象沿用同一 {@code currentObjectId}。
     *
     * @param source 被复制的源节点
     * @param userId 复制执行者
     * @param targetParent 目标父节点，null 表示根目录
     * @param spaceType 目标空间类型
     * @param name 副本名称；顶层副本可能带 {@code (n)} 序号，子节点沿用自身名称
     */
    private FileNode copyNodeShape(FileNode source, UUID userId, FileNode targetParent, SpaceType spaceType,
            String name, SourceType copySourceType) {
        FileNode copy = new FileNode();
        copy.setId(UUID.randomUUID());
        copy.setOwnerUserId(userId);
        copy.setParentId(targetParent != null ? targetParent.getId() : null);
        copy.setNodeType(source.getNodeType());
        copy.setName(name);
        copy.setNormalizedPath(fileNodeSupport.resolveChildPath(targetParent, name));
        copy.setMimeType(source.getMimeType());
        copy.setSizeBytes(source.getSizeBytes());
        copy.setCurrentObjectId(source.getCurrentObjectId());
        copy.setSpaceType(spaceType);
        if (copySourceType != null) {
            copy.setSourceType(copySourceType.getValue());
        }
        if (spaceType == SpaceType.SHARED) {
            copy.setUploadedBy(userId);
        }
        return copy;
    }

    /**
     * 转存只校验对象元数据与内容引用，不发起对象存储或本地文件 IO。
     *
     * <p>副本复用同一 currentObjectId，真正可读性由统一内容提供者在下载时复核；
     * 若在事务里逐个打开远程流，会把大目录转存变成长时间占用数据库连接的操作。</p>
     */
    private void requireReadableShareSubtree(List<FileNode> subtree) {
        List<UUID> objectIds = subtree.stream()
                .filter(node -> NodeType.FILE.getValue().equals(node.getNodeType()))
                .map(FileNode::getCurrentObjectId)
                .filter(Objects::nonNull)
                .distinct()
                .toList();
        if (subtree.stream().anyMatch(node -> NodeType.FILE.getValue().equals(node.getNodeType())
                && node.getCurrentObjectId() == null)) {
            throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "分享源文件没有可读取内容");
        }
        if (objectIds.isEmpty()) {
            return;
        }
        Set<UUID> readableObjectIds = fileObjectRepository.findAllById(objectIds).stream()
                .map(FileObject::getId)
                .collect(Collectors.toSet());
        if (!readableObjectIds.containsAll(objectIds)) {
            throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "分享源文件内容不存在或已被删除");
        }
    }

    private FileNode resolvePersonalCopyTargetParent(UUID userId, UUID targetParentId) {
        if (targetParentId == null) {
            return null;
        }
        FileNode parent = fileNodeRepository.findByIdAndOwnerUserIdAndDeletedFalse(targetParentId, userId)
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "目标文件夹不存在"));
        if (parent.getSpaceType() != SpaceType.PERSONAL
                || !NodeType.FOLDER.getValue().equals(parent.getNodeType())) {
            throw new BusinessException(ErrorCode.FILE_PATH_INVALID, "目标必须是个人空间文件夹");
        }
        return parent;
    }

    /**
     * 为目标目录选一个未被占用的副本名称：首个保持原名，后续追加 {@code (n)} 序号。
     *
     * <p>复制是"再要一份"的动作，目标目录已有同名项是常态而不是错误，所以不返回冲突；
     * 改名与移动仍然拒绝同名，因为那是用户在指定一个确定的名字。</p>
     *
     * @param userId 副本所有者
     * @param spaceType 目标空间类型
     * @param parentId 目标父目录 ID，null 表示根目录
     * @param preferredName 期望名称，通常为源节点名称
     * @return 目标目录内唯一的名称
     */
    private String resolveAvailableName(UUID userId, SpaceType spaceType, UUID parentId, String preferredName) {
        if (!copyTargetNameExists(userId, spaceType, parentId, preferredName)) {
            return preferredName;
        }
        int suffix = 1;
        String candidate = appendCopySuffix(preferredName, suffix);
        while (copyTargetNameExists(userId, spaceType, parentId, candidate)) {
            candidate = appendCopySuffix(preferredName, ++suffix);
        }
        return candidate;
    }

    /**
     * 共享空间的同级节点可能属于不同上传者，同名冲突必须按空间而不是按所有者查询。
     */
    private boolean copyTargetNameExists(UUID userId, SpaceType spaceType, UUID parentId, String name) {
        if (spaceType == SpaceType.SHARED) {
            return parentId == null
                    ? fileNodeRepository.existsBySpaceTypeAndParentIdIsNullAndNameAndDeletedFalse(
                            spaceType, name)
                    : fileNodeRepository.existsBySpaceTypeAndParentIdAndNameAndDeletedFalse(
                            spaceType, parentId, name);
        }
        return fileNodeSupport.sameNameExists(userId, spaceType, parentId, name);
    }

    /**
     * 把序号插在扩展名之前，并按 {@code file_nodes.name} 列宽截短词干。
     */
    private String appendCopySuffix(String name, int suffix) {
        String suffixText = " (" + suffix + ")";
        int dot = name.lastIndexOf('.');
        String stem = dot <= 0 ? name : name.substring(0, dot);
        String extension = dot <= 0 ? "" : name.substring(dot);
        int stemLimit = Math.max(1, MAX_NAME_LENGTH - suffixText.length() - extension.length());
        if (stem.length() > stemLimit) {
            stem = stem.substring(0, stemLimit);
        }
        return stem + suffixText + extension;
    }

    /**
     * 判断目标父目录是否位于源文件夹子树内（含指向自身）。
     */
    private boolean isInsideSubtree(FileNode source, FileNode targetParent) {
        String sourcePath = source.getNormalizedPath();
        String targetPath = targetParent.getNormalizedPath();
        if (sourcePath == null || targetPath == null) {
            return false;
        }
        return targetPath.equals(sourcePath) || targetPath.startsWith(sourcePath + "/");
    }

    /**
     * 复制产生的新节点按所属空间结算配额，个人空间按用户、共享空间按全空间单行账本。
     *
     * <p>副本按新节点计入配额：账本口径是节点数而非物理对象数，同一对象被两个节点引用
     * 时对账也计两次。不加计会让「复制后彻底删除副本」反向扣减，把已用空间刷空。</p>
     */
    private void chargeQuotaForCopy(UUID userId, SpaceType spaceType, long bytes, long fileCount) {
        if (spaceType == SpaceType.SHARED) {
            // increaseUsage 内部以条件更新复核容量，预检只用于尽早失败，不能作为并发上限。
            sharedSpaceQuotaService.increaseUsage(bytes, fileCount);
            return;
        }
        storageQuotaService.chargeUsage(userId, bytes);
    }

    private void recordFileEvent(UUID ownerUserId, UUID fileId, SyncAction action) {
        syncEventRecorder.record(new SyncEventCommand(
                ownerUserId,
                SyncScope.FILES,
                "FILE_NODE",
                fileId.toString(),
                action,
                null,
                Map.of()
        ));
    }

    /**
     * 将多个文件打包为 ZIP 流式下载。
     * 跳过文件夹、回收站节点和无对象数据的文件；不同目录下的同名文件自动追加序号，
     * 因为 ZipOutputStream 遇到重名条目会直接抛错并截断已经在传输的响应流。
     *
     * @param requester 请求主体
     * @param fileIds   要打包的文件 ID 列表
     * @param out       输出流
     */
    public void packAsZip(RequestPrincipal requester, List<String> fileIds, OutputStream out) {
        UUID userId = requester != null ? requester.userId() : null;
        try (BatchDownloadLease ignored = acquireBatchDownloadLease(userId)) {
            packZipEntries(requester, planZipEntries(requester, fileIds), out);
        }
    }

    /**
     * 获取一个批量打包槽位；拿不到时快速失败，而不是再拉起一条同步压缩流。
     *
     * @return 需要关闭的槽位租约
     */
    public BatchDownloadLease acquireBatchDownloadLease() {
        return acquireBatchDownloadLease(null);
    }

    /**
     * 获取带单用户公平限制的批量打包槽位。
     *
     * @param userId 请求用户 ID，为空时仅受全局槽位约束
     * @return 需要关闭的槽位租约
     */
    public BatchDownloadLease acquireBatchDownloadLease(UUID userId) {
        if (userId != null && activeBatchDownloadUsers.putIfAbsent(userId, Boolean.TRUE) != null) {
            throw new BusinessException(ErrorCode.RATE_LIMITED, "您已有批量下载任务正在进行，请稍后重试");
        }
        if (!batchDownloadSlots.tryAcquire()) {
            if (userId != null) {
                activeBatchDownloadUsers.remove(userId);
            }
            throw new BusinessException(ErrorCode.RATE_LIMITED, "批量下载任务过多，请稍后重试");
        }
        return new BatchDownloadLease(batchDownloadSlots, activeBatchDownloadUsers, userId);
    }

    /**
     * 批量打包并发槽位租约。
     */
    public record BatchDownloadLease(
            Semaphore slots,
            ConcurrentHashMap<UUID, Boolean> activeUsers,
            UUID userId
    ) implements AutoCloseable {
        public BatchDownloadLease(Semaphore slots) {
            this(slots, null, null);
        }

        @Override
        public void close() {
            try {
                if (activeUsers != null && userId != null) {
                    activeUsers.remove(userId);
                }
            } finally {
                slots.release();
            }
        }
    }

    /**
     * 打包条目的数据来源：已校验归属、已定名并指向一个对象存储条目。
     *
     * @param entryName ZIP 内条目名，同名条目已追加序号
     * @param bucketName 对象桶名
     * @param objectKey 对象键
     */
    public record ZipPackEntry(String entryName, String bucketName, String objectKey, UUID fileId) {
    }

    /**
     * 在写出任何响应字节之前完成 ID 解析、归属校验、对象定位与同名去重。
     *
     * <p>ZIP 是流式响应：响应头一旦发出就无法回滚成 JSON 错误体，客户端只会收到 HTTP 200
     * 的半截损坏压缩包。非法 ID、越权节点与缺失对象必须在这里抛出，让上层返回常规错误响应。</p>
     *
     * @param userId 请求用户 ID
     * @param fileIds 待打包文件 ID 列表
     * @return 打包条目，文件夹与回收站节点不产出条目
     */
    public List<ZipPackEntry> planZipEntries(RequestPrincipal requester, List<String> fileIds) {
        // 打包入口在同类内自调用，注解式事务不会经过代理；这里显式开短事务，
        // 保证校验、对象定位与字节合计读取同一快照，同时把本地/SMB 可读性探测放到事务外避免占用数据库连接。
        List<ZipPackEntry> entries = transactionTemplate.execute(
                status -> planZipEntriesInTransaction(requester, fileIds));
        if (entries == null) {
            return List.of();
        }
        for (ZipPackEntry entry : entries) {
            if (entry.fileId() != null) {
                verifyLocalContentReadable(requester, entry.fileId());
            }
        }
        return entries;
    }

    private List<ZipPackEntry> planZipEntriesInTransaction(RequestPrincipal requester, List<String> fileIds) {
        UUID userId = requester.userId();
        List<UUID> nodeIds = fileIds.stream().map(this::parseFileId).distinct().toList();
        Map<UUID, FileNode> nodesById = fileNodeRepository.findAllById(nodeIds).stream()
                .collect(Collectors.toMap(FileNode::getId, node -> node));
        List<UUID> objectIds = nodesById.values().stream()
                .filter(node -> !node.isDeleted())
                .filter(node -> NodeType.FILE.getValue().equals(node.getNodeType()))
                .map(FileNode::getCurrentObjectId)
                .filter(Objects::nonNull)
                .toList();
        Map<UUID, FileObject> objectsById = fileObjectRepository.findAllById(objectIds).stream()
                .collect(Collectors.toMap(FileObject::getId, object -> object));

        Set<String> usedEntryNames = new HashSet<>();
        List<ZipPackEntry> entries = new ArrayList<>(nodeIds.size());
        long totalBytes = 0L;
        boolean sharedChecked = false;
        boolean sharedDownloadAllowed = false;
        for (UUID nodeId : nodeIds) {
            FileNode node = nodesById.get(nodeId);
            if (node == null) {
                throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "文件不存在: " + nodeId);
            }
            if (node.getSpaceType() == SpaceType.SHARED) {
                if (!sharedChecked) {
                    sharedDownloadAllowed = sharedSpaceService.canDownload(userId);
                    sharedChecked = true;
                }
                if (!sharedDownloadAllowed) {
                    throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "文件不存在: " + nodeId);
                }
            } else if (!Objects.equals(node.getOwnerUserId(), userId)) {
                throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "文件不存在: " + nodeId);
            }
            // 回收站节点与文件夹不产出条目，但请求本身合法，沿用既有跳过口径
            if (node.isDeleted() || !NodeType.FILE.getValue().equals(node.getNodeType())) {
                continue;
            }
            if (node.getCurrentObjectId() == null) {
                if (SourceType.EXTERNAL.getValue().equals(node.getSourceType())) {
                    // 外部远程引用节点严禁在数据库事务内发起远程网络 IO，禁止批量 ZIP 打包。
                    throw new BusinessException(ErrorCode.FORBIDDEN, "远程引用文件不支持批量打包下载");
                }
                // 本地只读来源没有对象行，先登记待校验条目，待事务释放连接后再验证内容可读，
                // 避免在数据库事务内执行本地磁盘或 SMB 探测阻塞连接池。
                entries.add(new ZipPackEntry(
                        uniqueEntryName(node.getName(), usedEntryNames),
                        null,
                        null,
                        node.getId()
                ));
                totalBytes += Math.max(0, node.getSizeBytes());
                if (totalBytes > maxBatchDownloadTotalBytes) {
                    throw new BusinessException(ErrorCode.PARAM_ERROR,
                            "打包总大小超过限制，请分批下载或单独下载大文件");
                }
                continue;
            }
            FileObject obj = objectsById.get(node.getCurrentObjectId());
            if (obj == null) {
                // 对象行缺失沿用既有跳过口径：这不是请求方的错，不该让整批打包失败
                continue;
            }
            entries.add(new ZipPackEntry(
                    uniqueEntryName(node.getName(), usedEntryNames),
                    obj.getBucketName(),
                    obj.getObjectKey(),
                    null
            ));
            totalBytes += Math.max(0, obj.getSizeBytes());
            if (totalBytes > maxBatchDownloadTotalBytes) {
                throw new BusinessException(ErrorCode.PARAM_ERROR,
                        "打包总大小超过限制，请分批下载或单独下载大文件");
            }
        }
        return entries;
    }

    private void verifyLocalContentReadable(RequestPrincipal requester, UUID fileId) {
        try (FileContentStream content = fileDownloadContentService.openDownloadableFileContent(
                requester, fileId)) {
            if (content == null) {
                throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "文件不存在: " + fileId);
            }
        } catch (BusinessException exception) {
            throw exception;
        } catch (Exception exception) {
            throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "文件不存在: " + fileId);
        }
    }

    /**
     * 按已规划好的条目写出 ZIP 流。
     *
     * @param entries 打包条目
     * @param out 输出流
     */
    public void packZipEntries(RequestPrincipal requester, List<ZipPackEntry> entries, OutputStream out) {
        try (ZipOutputStream zip = new ZipOutputStream(out)) {
            for (ZipPackEntry entry : entries) {
                zip.putNextEntry(new ZipEntry(entry.entryName()));
                if (entry.fileId() != null) {
                    try (FileContentStream content =
                                 fileDownloadContentService.openDownloadableFileContent(requester, entry.fileId())) {
                        content.inputStream().transferTo(zip);
                    }
                } else {
                    try (InputStream in = objectStorageClient.getObject(
                            new ObjectStorageKey(entry.bucketName(), entry.objectKey()))) {
                        byte[] buffer = new byte[8192];
                        int len;
                        while ((len = in.read(buffer)) > 0) {
                            zip.write(buffer, 0, len);
                        }
                    }
                }
                zip.closeEntry();
            }
        } catch (IOException e) {
            log.error("ZIP 打包失败", e);
            throw new BusinessException(ErrorCode.INTERNAL_ERROR, "文件打包失败");
        }
    }

    private UUID parseFileId(String fileId) {
        try {
            return UUID.fromString(fileId);
        } catch (IllegalArgumentException e) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "文件 ID 不合法: " + fileId);
        }
    }

    /**
     * 生成 ZIP 内唯一的条目名：首个同名条目保持原名，后续追加 {@code (n)} 序号。
     *
     * <p>序号插在扩展名之前，保证解压后的文件仍能按原扩展名识别。</p>
     */
    private String uniqueEntryName(String proposedName, Set<String> usedNames) {
        String candidate = proposedName;
        int suffix = 1;
        while (!usedNames.add(candidate)) {
            candidate = appendSuffix(proposedName, suffix++);
        }
        return candidate;
    }

    private String appendSuffix(String name, int suffix) {
        int dot = name.lastIndexOf('.');
        if (dot <= 0) {
            return name + " (" + suffix + ")";
        }
        return name.substring(0, dot) + " (" + suffix + ")" + name.substring(dot);
    }
}
