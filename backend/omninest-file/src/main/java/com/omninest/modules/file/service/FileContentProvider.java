package com.omninest.modules.file.service;

import com.omninest.modules.file.domain.FileContentRef;
import com.omninest.modules.file.domain.FileNode;
import com.omninest.modules.file.domain.FileObject;
import com.omninest.modules.file.domain.StorageExternalAccount;
import com.omninest.modules.file.domain.StorageLocation;
import com.omninest.modules.file.dto.FileContentRange;
import com.omninest.modules.file.dto.FileContentResource;
import com.omninest.modules.file.dto.FileContentStream;
import com.omninest.modules.file.dto.FileDownloadUrlDto;
import com.omninest.modules.file.dto.FileProcessInput;
import com.omninest.modules.file.dto.MediaDeliveryTarget;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

/**
 * 文件内容提供者统一契约。
 *
 * @author OmniNest
 */
public interface FileContentProvider {

    /**
     * 返回稳定提供者编码。
     *
     * @return 提供者编码
     */
    String providerType();

    /**
     * 判断提供者是否负责指定文件节点。
     *
     * @param node 文件节点
     * @return 负责时返回 true
     */
    boolean supports(FileNode node);

    /**
     * 打开文件内容流。
     *
     * @param node 文件节点
     * @return 内容流
     */
    FileContentStream open(FileNode node);

    /**
     * 创建短期下载地址。
     *
     * @param node 文件节点
     * @return 下载地址
     */
    FileDownloadUrlDto createDownloadUrl(FileNode node);

    /**
     * 以指定请求者身份创建短期下载地址。
     *
     * <p>本地只读内容签的是可撤销的短期令牌，必须把"谁申请"写进授权范围；默认
     * 退化为按节点所有者签发的单参实现，对象存储预签名 URL 不区分请求者。</p>
     *
     * @param node 文件节点
     * @param requesterUserId 本次请求者 ID
     * @return 下载地址
     */
    default FileDownloadUrlDto createDownloadUrl(FileNode node, UUID requesterUserId) {
        return createDownloadUrl(node);
    }
    /**
     * 基于已加载的对象元数据创建下载地址，批量场景避免逐节点回查对象记录。
     * 默认退化为单节点查询实现。
     *
     * @param node 文件节点
     * @param object 节点当前对象元数据
     * @return 下载地址
     */
    default FileDownloadUrlDto createDownloadUrl(FileNode node, FileObject object) {
        return createDownloadUrl(node);
    }

    /**
     * 基于批量预加载的内容引用、存储位置与外部账户创建短期下载地址，避免逐节点查库与重复解密/目录遍历。
     * 默认退化为逐节点调用 {@link #createDownloadUrl(FileNode, UUID)}。
     *
     * @param requesterUserId 本次请求者 ID
     * @param nodes 归属当前提供者的文件节点列表
     * @param refsByFileNodeId 预加载的文件内容引用映射
     * @param locationsById 预加载的存储位置映射
     * @param externalAccountsById 预加载的外部存储账户映射
     * @return 文件节点 ID 到下载地址的映射
     */
    default Map<UUID, FileDownloadUrlDto> createDownloadUrls(
            UUID requesterUserId,
            List<FileNode> nodes,
            Map<UUID, FileContentRef> refsByFileNodeId,
            Map<UUID, StorageLocation> locationsById,
            Map<UUID, StorageExternalAccount> externalAccountsById
    ) {
        Map<UUID, FileDownloadUrlDto> results = new LinkedHashMap<>();
        for (FileNode node : nodes) {
            results.put(node.getId(), createDownloadUrl(node, requesterUserId));
        }
        return results;
    }

    /**
     * 创建受信任媒体进程输入。
     *
     * @param node 文件节点
     * @return 进程输入
     */
    FileProcessInput createProcessInput(FileNode node);

    /**
     * 创建容器/进程网络视角可读取的输入地址。
     * 默认与 {@link #createProcessInput(FileNode)} 一致（本地只读路径本就容器可达）；
     * 对象存储提供者覆写为容器网络端点的签名 URL，业务模块不再自行改签。
     */
    default FileProcessInput createContainerProcessInput(FileNode node) {
        return createProcessInput(node);
    }

    /**
     * 返回可直接处理 Range 的本地资源。
     *
     * @param node 文件节点
     * @return 本地资源，不支持时返回空
     */
    Optional<FileContentResource> findRangeResource(FileNode node);

    /**
     * 按字节区间打开内容。
     *
     * <p>只有内容需要跨网络取回的提供者实现它；返回空表示该提供者不提供区间读，
     * 调用方必须放弃区间路径而不是退化成整对象读取。</p>
     *
     * @param node 已完成权限校验的文件节点
     * @param offset 起始字节偏移，从 0 开始
     * @param length 需要读取的字节数
     * @return 区间内容与对象完整字节数，不支持时返回空
     */
    default Optional<FileContentRange> openRange(FileNode node, long offset, long length) {
        return Optional.empty();
    }

    /**
     * 解析适合当前内容提供者与客户端协议的统一分发目标。
     *
     * <p>本地文件返回 {@link MediaDeliveryTarget.LocalResource}；S3/MinIO 在直连且无 Mixed Content 时返回
     * {@link MediaDeliveryTarget.RedirectUrl}；Rclone 远端在生产 Nginx 加速下返回
     * {@link MediaDeliveryTarget.InternalAccel}；其余情况退化为受控 {@link MediaDeliveryTarget.StreamRange}。</p>
     *
     * @param node 已完成权限校验的文件节点
     * @param context 客户端协议与下载模式上下文
     * @return 统一分发目标
     */
    default MediaDeliveryTarget resolvePlaybackDelivery(
            FileNode node,
            MediaDeliveryTarget.DeliveryContext context
    ) {
        return findRangeResource(node)
                .<MediaDeliveryTarget>map(resource -> new MediaDeliveryTarget.LocalResource(
                        resource.resource(),
                        resource.fileName(),
                        resource.sizeBytes(),
                        resource.mimeType()
                ))
                .orElseGet(() -> new MediaDeliveryTarget.StreamRange(
                        (offset, length) -> openRange(node, offset, length),
                        node.getName(),
                        node.getSizeBytes(),
                        node.getMimeType(),
                        null
                ));
    }
}
