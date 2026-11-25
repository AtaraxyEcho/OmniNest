package com.omninest.modules.video.service;

import com.omninest.modules.file.service.FileQueryService;
import java.util.UUID;
import org.springframework.stereotype.Service;

/**
 * 将统一文件内容输入转换为本机 FFmpeg 可读取的地址。
 *
 * <p>地址改签由 File 模块的进程输入端口完成（对象存储实现内部选择容器网络端点），
 * 本模块不再接触 S3 签名器或解析预签名 URL 结构。</p>
 *
 * @author OmniNest
 */
@Service
public class VideoSourceInputResolver {

    private final FileQueryService fileQueryService;

    public VideoSourceInputResolver(FileQueryService fileQueryService) {
        this.fileQueryService = fileQueryService;
    }

    /**
     * 解析在后端本机运行的 FFmpeg 输入。
     *
     * <p>对象存储内容使用容器网络端点（生产后端容器内可解析 {@code minio}）；
     * LOCAL_FILESYSTEM 内容使用 File 模块暴露的本机进程路径，避免把 ffmpeg 容器
     * 专用的挂载路径交给宿主机/后端容器外的进程。</p>
     *
     * @param ownerUserId 所有者用户 ID
     * @param fileNodeId 文件节点 ID
     * @return 本机进程可读取的地址或路径
     */
    public String resolveLocalInput(UUID ownerUserId, UUID fileNodeId) {
        // 容器视角输入对 LOCAL_FILESYSTEM 与进程路径一致，对象存储只在这里签一次；
        // 先取 createOwnedProcessInput 再按 provider 判一次会白查一次库、白签一次 URL。
        return fileQueryService.createOwnedContainerProcessInput(ownerUserId, fileNodeId).input();
    }

    /**
     * 解析非容器网络视角的回退进程输入。
     *
     * <p>后端在宿主机本地直接启动（非 Docker 容器内）时，对象存储的容器端点
     * （如 {@code http://omninest-minio:9000}）无法解析，调用方可在首次执行失败后
     * 回退到此地址（对应本机可达的 MinIO 端点）。</p>
     *
     * @param ownerUserId 所有者用户 ID
     * @param fileNodeId 文件节点 ID
     * @return 回退输入地址；不可用时可能为 null
     */
    public String resolveFallbackProcessInput(UUID ownerUserId, UUID fileNodeId) {
        var input = fileQueryService.createOwnedProcessInput(ownerUserId, fileNodeId);
        return input == null ? null : input.input();
    }
}
