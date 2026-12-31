package com.omninest.modules.file.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.security.SessionRevocationChecker;
import com.omninest.common.user.UserAccountQuery;
import com.omninest.modules.file.domain.FileContentRef;
import com.omninest.modules.file.domain.FileNode;
import com.omninest.modules.file.domain.FileObject;
import com.omninest.modules.file.domain.FilePurgeState;
import com.omninest.modules.file.domain.MediaContentPurpose;
import com.omninest.modules.file.domain.NodeType;
import com.omninest.modules.file.domain.SourceType;
import com.omninest.modules.file.domain.SpaceType;
import com.omninest.modules.file.domain.StorageExternalAccount;
import com.omninest.modules.file.domain.StorageLocation;
import com.omninest.modules.file.dto.FileContentRange;
import com.omninest.modules.file.dto.FileContentResource;
import com.omninest.modules.file.dto.FileContentStream;
import com.omninest.modules.file.dto.FileDownloadUrlDto;
import com.omninest.modules.file.dto.FileProcessInput;
import com.omninest.modules.file.dto.MediaDeliveryTarget;
import com.omninest.modules.file.repository.FileContentRefRepository;
import com.omninest.modules.file.repository.FileNodeRepository;
import com.omninest.modules.file.repository.FileObjectRepository;
import com.omninest.modules.file.repository.StorageExternalAccountRepository;
import com.omninest.modules.file.repository.StorageLocationRepository;
import java.util.ArrayList;
import java.util.Collection;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

/**
 * 文件内容提供者解析与统一访问服务。
 *
 * @author OmniNest
 */
@Slf4j
@Service
public class FileContentAccessService {

    private final List<FileContentProvider> providers;
    private final FileNodeRepository fileNodeRepository;
    private final FileObjectRepository fileObjectRepository;
    private final LocalContentAccessTokenService tokenService;
    private final SharedSpaceService sharedSpaceService;
    private final FileShareRecipientAccessService shareRecipientAccessService;
    private final UserAccountQuery userAccountQuery;
    private final SessionRevocationChecker sessionRevocationChecker;
    private final FileContentRefRepository fileContentRefRepository;
    private final StorageLocationRepository storageLocationRepository;
    private final StorageExternalAccountRepository storageExternalAccountRepository;

    @Autowired
    public FileContentAccessService(
            List<FileContentProvider> providers,
            FileNodeRepository fileNodeRepository,
            FileObjectRepository fileObjectRepository,
            LocalContentAccessTokenService tokenService,
            SharedSpaceService sharedSpaceService,
            FileShareRecipientAccessService shareRecipientAccessService,
            UserAccountQuery userAccountQuery,
            SessionRevocationChecker sessionRevocationChecker,
            FileContentRefRepository fileContentRefRepository,
            StorageLocationRepository storageLocationRepository,
            StorageExternalAccountRepository storageExternalAccountRepository
    ) {
        this.providers = providers;
        this.fileNodeRepository = fileNodeRepository;
        this.fileObjectRepository = fileObjectRepository;
        this.tokenService = tokenService;
        this.sharedSpaceService = sharedSpaceService;
        this.shareRecipientAccessService = shareRecipientAccessService;
        this.userAccountQuery = userAccountQuery;
        this.sessionRevocationChecker = sessionRevocationChecker;
        this.fileContentRefRepository = fileContentRefRepository;
        this.storageLocationRepository = storageLocationRepository;
        this.storageExternalAccountRepository = storageExternalAccountRepository;
    }

    public FileContentAccessService(
            List<FileContentProvider> providers,
            FileNodeRepository fileNodeRepository,
            FileObjectRepository fileObjectRepository,
            LocalContentAccessTokenService tokenService,
            SharedSpaceService sharedSpaceService,
            FileShareRecipientAccessService shareRecipientAccessService,
            UserAccountQuery userAccountQuery,
            SessionRevocationChecker sessionRevocationChecker
    ) {
        this(
                providers,
                fileNodeRepository,
                fileObjectRepository,
                tokenService,
                sharedSpaceService,
                shareRecipientAccessService,
                userAccountQuery,
                sessionRevocationChecker,
                null,
                null,
                null
        );
    }

    FileContentAccessService(
            List<FileContentProvider> providers,
            FileNodeRepository fileNodeRepository,
            FileObjectRepository fileObjectRepository,
            LocalContentAccessTokenService tokenService,
            SharedSpaceService sharedSpaceService,
            FileShareRecipientAccessService shareRecipientAccessService
    ) {
        this(
                providers,
                fileNodeRepository,
                fileObjectRepository,
                tokenService,
                sharedSpaceService,
                shareRecipientAccessService,
                null,
                null,
                null,
                null,
                null
        );
    }

    /**
     * 打开文件内容流。
     *
     * @param node 已完成权限校验的文件节点
     * @return 文件内容流
     */
    public FileContentStream open(FileNode node) {
        return requireProvider(node).open(node);
    }

    /**
     * 创建文件短期下载地址。
     *
     * @param node 已完成权限校验的文件节点
     * @param requesterUserId 本次请求者 ID，写入本地媒体令牌的授权范围
     * @return 下载地址
     */
    public FileDownloadUrlDto createDownloadUrl(FileNode node, UUID requesterUserId) {
        return requireProvider(node).createDownloadUrl(node, requesterUserId);
    }

    /**
     * 创建媒体进程输入。
     *
     * @param node 已完成权限校验的文件节点
     * @return 进程输入
     */
    public FileProcessInput createContainerProcessInput(FileNode node) {
        return requireProvider(node).createContainerProcessInput(node);
    }

    public FileProcessInput createProcessInput(FileNode node) {
        return requireProvider(node).createProcessInput(node);
    }

    /**
     * 按字节区间打开内容。提供者不支持区间读时返回空，调用方不得退化成整对象读取。
     *
     * @param node 已完成权限校验的文件节点
     * @param offset 起始字节偏移，从 0 开始
     * @param length 需要读取的字节数
     * @return 区间内容与对象完整字节数
     */
    public Optional<FileContentRange> openRange(FileNode node, long offset, long length) {
        return requireProvider(node).openRange(node, offset, length);
    }

    /**
     * 通过短期令牌解析统一内容分发目标（同时支持本地挂载、外部 S3 与外部 Rclone 节点）。
     *
     * @param token 短期令牌
     * @param context 客户端协议与下载模式上下文
     * @return 统一内容分发目标
     */
    public MediaDeliveryTarget resolvePublicTokenDelivery(
            String token,
            MediaDeliveryTarget.DeliveryContext context
    ) {
        LocalContentAccessTokenService.AccessGrant grant = tokenService.requireGrant(token);
        FileNode node = fileNodeRepository.findByIdAndOwnerUserIdAndDeletedFalse(
                        grant.fileId(),
                        grant.ownerUserId()
                )
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "文件不存在"));
        // 令牌只证明"申请那一刻有权限"，不能替代读取时的复核：撤销分享、成员降权、
        // 移入回收站在 2 小时有效期内都可能发生，而播放器每发一次 Range 都会带着它。
        requireGrantStillValid(grant, node);
        return requireProvider(node).resolvePlaybackDelivery(node, context);
    }

    /**
     * 通过短期令牌打开本地 Range 资源。
     *
     * @param token 短期令牌
     * @return 本地文件资源
     */
    public FileContentResource openPublicLocalResource(String token) {
        LocalContentAccessTokenService.AccessGrant grant = tokenService.requireGrant(token);
        FileNode node = fileNodeRepository.findByIdAndOwnerUserIdAndDeletedFalse(
                        grant.fileId(),
                        grant.ownerUserId()
                )
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "文件不存在"));
        requireGrantStillValid(grant, node);
        return requireProvider(node).findRangeResource(node)
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "文件资源不存在"));
    }

    private void requireGrantStillValid(
            LocalContentAccessTokenService.AccessGrant grant, FileNode node) {
        if (!NodeType.FILE.getValue().equals(node.getNodeType())) {
            throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "文件不存在");
        }
        FilePurgeState purgeState = node.getPurgeState();
        if (purgeState != null && purgeState != FilePurgeState.NONE) {
            throw new BusinessException(ErrorCode.FILE_LIFECYCLE_CONFLICT, "文件正在执行永久删除任务");
        }
        // 空间在令牌有效期内被移动/改归属时，旧地址的授权语义已不成立。
        if (node.getSpaceType() != grant.spaceType()) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "本地媒体访问授权已失效");
        }
        UUID requesterUserId = grant.requesterUserId();
        // 即使请求者是文件所有者，也必须实时复核账号状态、会话吊销与权限变更，
        // 防止被封禁用户、已登出会话或被关闭的共享空间在 2 小时 TTL 内继续读取内容。
        if (userAccountQuery != null) {
            Map<UUID, String> statuses = userAccountQuery.findStatuses(List.of(requesterUserId));
            if (!"ACTIVE".equals(statuses.get(requesterUserId))) {
                throw new BusinessException(ErrorCode.FORBIDDEN, "账户状态异常，本地媒体访问授权已失效");
            }
        }
        if (sessionRevocationChecker != null) {
            if (grant.authSessionId() != null
                    && sessionRevocationChecker.isRevoked(requesterUserId, grant.authSessionId())) {
                throw new BusinessException(ErrorCode.FORBIDDEN, "会话已失效，本地媒体访问授权已撤销");
            }
            if (grant.issuedAt() != null
                    && sessionRevocationChecker.isTokenStale(requesterUserId, grant.issuedAt())) {
                throw new BusinessException(ErrorCode.FORBIDDEN, "权限已变更，本地媒体访问授权已失效");
            }
        }
        if (node.getSpaceType() == SpaceType.SHARED) {
            if (sharedSpaceService.canDownload(requesterUserId)) {
                return;
            }
            if (!requesterUserId.equals(node.getOwnerUserId())
                    && shareRecipientAccessService.canDownloadRecipientNode(requesterUserId, node)) {
                return;
            }
            throw new BusinessException(ErrorCode.FORBIDDEN, "本地媒体访问授权已失效");
        }
        if (requesterUserId.equals(node.getOwnerUserId())) {
            return;
        }
        if (shareRecipientAccessService.canDownloadRecipientNode(requesterUserId, node)) {
            return;
        }
        throw new BusinessException(ErrorCode.FORBIDDEN, "本地媒体访问授权已失效");
    }

    /**
     * 为已在业务模块完成授权的媒体请求打开 Range 资源。
     *
     * <p>该方法不暴露为 File Controller，调用方必须先校验媒体业务权限。File 模块仍负责节点状态、Provider
     * 和真实路径安全。</p>
     *
     * @param fileId 文件节点 ID
     * @param purpose 媒体读取用途
     * @return Range 资源
     */
    public FileContentResource openAuthorizedMediaResource(
            UUID fileId, MediaContentPurpose purpose, UUID expectedOwnerUserId) {
        if (purpose != MediaContentPurpose.MEDIA_PLAYBACK) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "媒体 Range 读取用途无效");
        }
        FileNode node = fileNodeRepository.findByIdAndDeletedFalse(fileId)
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "文件不存在"));
        requireOwner(node, expectedOwnerUserId);
        return requireProvider(node).findRangeResource(node)
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "当前内容提供者不支持 Range 读取"));
    }

    /**
     * 为已在业务模块完成授权的媒体播放请求解析统一内容分发目标（支持本地、MinIO、外部 S3 与外部 Rclone）。
     *
     * @param fileId 文件节点 ID
     * @param purpose 媒体读取用途（必须为 {@link MediaContentPurpose#MEDIA_PLAYBACK}）
     * @param expectedOwnerUserId 节点预期所有者
     * @param context 客户端协议与下载模式上下文
     * @return 统一内容分发目标
     */
    public MediaDeliveryTarget resolveAuthorizedMediaDelivery(
            UUID fileId,
            MediaContentPurpose purpose,
            UUID expectedOwnerUserId,
            MediaDeliveryTarget.DeliveryContext context
    ) {
        if (purpose != MediaContentPurpose.MEDIA_PLAYBACK) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "媒体播放分发用途无效");
        }
        FileNode node = fileNodeRepository.findByIdAndDeletedFalse(fileId)
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "文件不存在"));
        requireOwner(node, expectedOwnerUserId);
        return requireProvider(node).resolvePlaybackDelivery(node, context);
    }

    /**
     * 返回文件节点对应内容提供者的稳定编码（{@code MINIO} / {@code LOCAL_FILESYSTEM} / {@code S3_EXTERNAL} / {@code RCLONE_EXTERNAL}）。
     *
     * @param node 文件节点
     * @return 提供者编码
     */
    public String resolveProviderType(FileNode node) {
        return requireProvider(node).providerType();
    }

    /**
     * 按文件节点 ID 解析对外展示的存储源类型（{@code MANAGED} / {@code LOCAL_FILESYSTEM} / {@code S3_EXTERNAL} / {@code RCLONE_EXTERNAL}）。
     *
     * @param fileNodeId 文件节点 ID
     * @return 存储源类型编码
     */
    public String resolveStorageSourceKind(UUID fileNodeId) {
        if (fileNodeId == null) {
            return "MANAGED";
        }
        return fileNodeRepository.findByIdAndDeletedFalse(fileNodeId)
                .map(node -> {
                    if (node.getCurrentObjectId() != null) {
                        return "MANAGED";
                    }
                    return providers.stream()
                            .filter(provider -> provider.supports(node))
                            .map(FileContentProvider::providerType)
                            .findFirst()
                            .orElse("MANAGED");
                })
                .orElse("MANAGED");
    }

    /**
     * 判断文件节点是否为尚未晋升到受管主存储的外部引用节点（{@code SourceType.EXTERNAL} 且无受管对象）。
     *
     * @param fileNodeId 文件节点 ID
     * @return 为外部只读引用节点时返回 true
     */
    public boolean isExternalReferenceNode(UUID fileNodeId) {
        if (fileNodeId == null) {
            return false;
        }
        return fileNodeRepository.findByIdAndDeletedFalse(fileNodeId)
                .map(node -> node.getCurrentObjectId() == null
                        && SourceType.EXTERNAL.getValue().equals(node.getSourceType()))
                .orElse(false);
    }

    /**
     * 为已在业务模块完成授权的媒体请求打开顺序内容流。
     *
     * <p>该内部能力主要用于 MinIO 派生海报、背景图和字幕；它不接受路径或对象键，也不暴露为
     * File Controller。</p>
     *
     * @param fileId 文件节点 ID
     * @param purpose 媒体读取用途
     * @return 受控内容流
     */
    public FileContentStream openAuthorizedMediaStream(
            UUID fileId, MediaContentPurpose purpose, UUID expectedOwnerUserId) {
        if (purpose == null || purpose == MediaContentPurpose.MEDIA_PLAYBACK) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "媒体顺序读取用途无效");
        }
        FileNode node = fileNodeRepository.findByIdAndDeletedFalse(fileId)
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "文件不存在"));
        requireOwner(node, expectedOwnerUserId);
        return requireProvider(node).open(node);
    }

    private void requireOwner(FileNode node, UUID expectedOwnerUserId) {
        if (expectedOwnerUserId == null || !expectedOwnerUserId.equals(node.getOwnerUserId())) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "无权访问该文件内容");
        }
    }

    private FileContentProvider requireProvider(FileNode node) {
        return providers.stream()
                .filter(provider -> provider.supports(node))
                .findFirst()
                .orElseThrow(() -> new BusinessException(ErrorCode.FILE_NOT_FOUND, "文件节点没有可读取内容"));
    }

    /**
     * 批量创建下载地址：预先加载对象元数据，避免逐节点回查。
     * 缺失对象、文件夹节点或提供器解析失败的节点会被跳过。
     *
     * @param requesterUserId 本次下载地址的请求者
     * @param nodes 已完成归属校验的文件节点
     * @return 文件节点 ID 到下载地址的映射
     */
    public Map<UUID, FileDownloadUrlDto> createDownloadUrls(
            UUID requesterUserId, Collection<FileNode> nodes) {
        if (nodes == null || nodes.isEmpty()) {
            return Map.of();
        }
        List<UUID> objectIds = new ArrayList<>();
        List<FileNode> nonManagedNodes = new ArrayList<>();
        for (FileNode node : nodes) {
            if (node.getCurrentObjectId() != null) {
                objectIds.add(node.getCurrentObjectId());
            } else {
                nonManagedNodes.add(node);
            }
        }
        Map<UUID, FileObject> objectsById = objectIds.isEmpty()
                ? Map.of()
                : fileObjectRepository.findAllById(objectIds).stream()
                        .collect(Collectors.toMap(FileObject::getId, Function.identity(), (first, second) -> first));
        Map<UUID, FileDownloadUrlDto> nonManagedUrls = resolveNonManagedDownloadUrls(
                requesterUserId, nonManagedNodes);

        Map<UUID, FileDownloadUrlDto> result = new LinkedHashMap<>();
        for (FileNode node : nodes) {
            if (node.getCurrentObjectId() == null) {
                FileDownloadUrlDto url = nonManagedUrls.get(node.getId());
                if (url != null) {
                    result.put(node.getId(), url);
                }
                continue;
            }
            FileObject object = objectsById.get(node.getCurrentObjectId());
            if (object == null) {
                continue;
            }
            try {
                result.put(node.getId(), requireProvider(node).createDownloadUrl(node, object));
            } catch (RuntimeException ex) {
                log.warn("批量下载地址解析失败，跳过: fileId={}", node.getId(), ex);
            }
        }
        return result;
    }

    /**
     * 批量解析非受管节点（本地只读挂载、外部 S3、外部 Rclone）的短期下载地址。
     *
     * <p>通过 2-3 次批量查询一次性预加载内容引用、存储位置与外部账户，直接按
     * {@code StorageLocation.providerType} 分发到对应提供者批量签发，消除每节点
     * {@code supports()} 探测与逐节点回查数据库的 N+1 开销。</p>
     */
    private Map<UUID, FileDownloadUrlDto> resolveNonManagedDownloadUrls(
            UUID requesterUserId, List<FileNode> nonManagedNodes) {
        if (nonManagedNodes.isEmpty()) {
            return Map.of();
        }
        if (fileContentRefRepository == null || storageLocationRepository == null) {
            return resolveNonManagedIndividually(requesterUserId, nonManagedNodes);
        }
        List<UUID> fileIds = nonManagedNodes.stream()
                .map(FileNode::getId)
                .filter(Objects::nonNull)
                .toList();
        if (fileIds.isEmpty()) {
            return Map.of();
        }
        Map<UUID, FileContentRef> refsByFileNodeId = fileContentRefRepository.findByFileNodeIdIn(fileIds).stream()
                .collect(Collectors.toMap(
                        FileContentRef::getFileNodeId,
                        Function.identity(),
                        (first, second) -> first
                ));
        Set<UUID> locationIds = refsByFileNodeId.values().stream()
                .map(FileContentRef::getStorageLocationId)
                .filter(Objects::nonNull)
                .collect(Collectors.toCollection(LinkedHashSet::new));
        Map<UUID, StorageLocation> locationsById = locationIds.isEmpty()
                ? Map.of()
                : storageLocationRepository.findAllById(locationIds).stream()
                        .collect(Collectors.toMap(
                                StorageLocation::getId,
                                Function.identity(),
                                (first, second) -> first
                        ));
        Set<UUID> accountIds = locationsById.values().stream()
                .map(StorageLocation::getExternalAccountId)
                .filter(Objects::nonNull)
                .collect(Collectors.toCollection(LinkedHashSet::new));
        Map<UUID, StorageExternalAccount> accountsById =
                (accountIds.isEmpty() || storageExternalAccountRepository == null)
                        ? Map.of()
                        : storageExternalAccountRepository.findAllById(accountIds).stream()
                                .collect(Collectors.toMap(
                                        StorageExternalAccount::getId,
                                        Function.identity(),
                                        (first, second) -> first
                                ));

        Map<String, FileContentProvider> providersByType = new LinkedHashMap<>();
        for (FileContentProvider provider : providers) {
            String type = provider.providerType();
            if (type != null) {
                providersByType.putIfAbsent(type, provider);
            }
        }

        Map<FileContentProvider, List<FileNode>> grouped = new LinkedHashMap<>();
        List<FileNode> fallbackNodes = new ArrayList<>();
        for (FileNode node : nonManagedNodes) {
            FileContentRef ref = refsByFileNodeId.get(node.getId());
            StorageLocation location = ref == null ? null : locationsById.get(ref.getStorageLocationId());
            FileContentProvider provider = location == null ? null : providersByType.get(location.getProviderType());
            if (provider != null) {
                grouped.computeIfAbsent(provider, ignored -> new ArrayList<>()).add(node);
            } else {
                fallbackNodes.add(node);
            }
        }

        Map<UUID, FileDownloadUrlDto> resolved = new LinkedHashMap<>();
        for (Map.Entry<FileContentProvider, List<FileNode>> entry : grouped.entrySet()) {
            try {
                Map<UUID, FileDownloadUrlDto> batch = entry.getKey().createDownloadUrls(
                        requesterUserId,
                        entry.getValue(),
                        refsByFileNodeId,
                        locationsById,
                        accountsById
                );
                if (batch != null) {
                    resolved.putAll(batch);
                }
            } catch (RuntimeException ex) {
                log.warn("非受管提供者批量下载地址解析失败，回退逐节点处理: provider={}",
                        entry.getKey().providerType(), ex);
                resolved.putAll(resolveNonManagedIndividually(requesterUserId, entry.getValue()));
            }
        }
        if (!fallbackNodes.isEmpty()) {
            resolved.putAll(resolveNonManagedIndividually(requesterUserId, fallbackNodes));
        }
        return resolved;
    }

    private Map<UUID, FileDownloadUrlDto> resolveNonManagedIndividually(
            UUID requesterUserId, List<FileNode> nodes) {
        Map<UUID, FileDownloadUrlDto> resolved = new LinkedHashMap<>();
        for (FileNode node : nodes) {
            try {
                resolved.put(node.getId(), requireProvider(node).createDownloadUrl(node, requesterUserId));
            } catch (RuntimeException ex) {
                log.warn("本地文件下载地址解析失败，跳过: fileId={}", node.getId(), ex);
            }
        }
        return resolved;
    }
}
