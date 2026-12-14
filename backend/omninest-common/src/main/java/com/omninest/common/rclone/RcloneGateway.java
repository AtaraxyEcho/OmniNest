package com.omninest.common.rclone;

import java.io.Closeable;
import java.io.IOException;
import java.io.InputStream;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * 定义业务模块使用的 Rclone 远程存储能力。
 *
 * @author OmniNest
 */
public interface RcloneGateway {

    /**
     * 创建远程存储配置。
     *
     * @param name       远程存储名称
     * @param type       Rclone 存储类型
     * @param parameters 配置参数
     */
    void createRemote(String name, String type, Map<String, String> parameters);

    /**
     * 删除远程存储配置。
     *
     * @param name 远程存储名称
     */
    void deleteRemote(String name);

    /**
     * 查询已配置的远程存储名称。
     *
     * @return 远程存储名称列表
     */
    List<String> listRemoteNames();

    /**
     * 查询远程目录内容。
     *
     * @param fileSystem Rclone 文件系统标识
     * @param remotePath 远程目录路径
     * @param includeHash 是否读取文件哈希
     * @return 目录条目列表
     */
    List<DirectoryEntry> listDirectory(String fileSystem, String remotePath, boolean includeHash);

    /**
     * 递归列举远程目录下的文件与子目录（用于远程媒体库一次性低请求数发现）。
     *
     * @param fileSystem Rclone 文件系统标识
     * @param remotePath 远程目录路径
     * @param includeHash 是否读取文件哈希
     * @return 递归目录条目列表
     */
    default List<DirectoryEntry> listDirectoryRecursive(
            String fileSystem,
            String remotePath,
            boolean includeHash
    ) {
        return listDirectory(fileSystem, remotePath, includeHash);
    }

    /**
     * 查询单个远程文件或目录元数据（{@code operations/stat}）。
     *
     * @param fileSystem Rclone 文件系统标识
     * @param remotePath 远程文件路径
     * @return 条目元数据；路径不存在时返回 null
     */
    default DirectoryEntry stat(String fileSystem, String remotePath) {
        throw new UnsupportedOperationException("当前 RcloneGateway 实现不支持 operations/stat");
    }

    /**
     * 查询远程存储空间使用情况。
     *
     * @param fileSystem Rclone 文件系统标识
     * @return 空间使用情况
     */
    SpaceUsage querySpaceUsage(String fileSystem);

    /**
     * 查询远程文件系统能力。
     *
     * @param fileSystem Rclone 文件系统标识
     * @return 只包含普通 Java 类型的能力信息
     */
    Map<String, Object> queryFileSystemInfo(String fileSystem);

    /**
     * 创建远程目录。
     *
     * @param fileSystem Rclone 文件系统标识
     * @param remotePath 远程目录路径
     */
    void createDirectory(String fileSystem, String remotePath);

    /**
     * 删除远程文件。
     *
     * @param fileSystem Rclone 文件系统标识
     * @param remotePath 远程文件路径
     */
    void deleteFile(String fileSystem, String remotePath);

    /**
     * 移动远程文件。
     *
     * @param sourceFileSystem 源文件系统标识
     * @param sourceRemotePath 源文件路径
     * @param targetFileSystem 目标文件系统标识
     * @param targetRemotePath 目标文件路径
     */
    void moveFile(
            String sourceFileSystem,
            String sourceRemotePath,
            String targetFileSystem,
            String targetRemotePath
    );

    /**
     * 异步复制目录。
     *
     * @param sourceFileSystem 源文件系统标识
     * @param targetFileSystem 目标文件系统标识
     * @param group             传输统计分组
     * @return Rclone 作业编号
     */
    int startDirectoryCopy(String sourceFileSystem, String targetFileSystem, String group);

    /**
     * 异步复制单个文件。
     *
     * @param sourceFileSystem 源文件系统标识
     * @param sourceRemotePath 源文件路径
     * @param targetFileSystem 目标文件系统标识
     * @param targetRemotePath 目标文件路径
     * @param group             传输统计分组
     * @return Rclone 作业编号
     */
    int startFileCopy(
            String sourceFileSystem,
            String sourceRemotePath,
            String targetFileSystem,
            String targetRemotePath,
            String group
    );

    /**
     * 查询异步作业状态。
     *
     * @param jobId Rclone 作业编号
     * @return 作业状态
     */
    JobStatus queryJobStatus(int jobId);

    /**
     * 停止异步作业。
     *
     * @param jobId Rclone 作业编号
     */
    void stopJob(int jobId);

    /**
     * 查询传输统计。
     *
     * @param group 传输统计分组
     * @return 传输统计
     */
    TransferStats queryTransferStats(String group);

    /**
     * 通过 {@code rclone rcd --rc-serve} 按字节区间读取远端文件内容。
     *
     * @param remoteName 已激活的 rclone remote 名称（不含冒号）
     * @param posixRelativePath 归一化后的 POSIX 相对路径
     * @param offset 起始字节偏移（从 0 开始）
     * @param length 请求读取的字节长度（<= 0 表示读至末尾）
     * @return 区间内容流与总大小
     */
    default ServeRangeStream openServeRange(
            String remoteName,
            String posixRelativePath,
            long offset,
            long length
    ) {
        throw new UnsupportedOperationException("当前 RcloneGateway 实现不支持 --rc-serve 区间读取");
    }

    /**
     * 构造 {@code rclone rcd --rc-serve} 规范路径：{@code /[remoteName:]/encoded/segments}。
     *
     * <p>目录段严格置于方括号外部并对每个路径段独立百分号编码，避免影视目录名中的
     * {@code [1080p]}、{@code ?}、{@code #}、{@code %} 与中文空格触发路由截断或 404。</p>
     *
     * @param remoteName 已校验的 remote 名称（不含冒号）
     * @param posixRelativePath 归一化 POSIX 相对路径
     * @return 规范的 serve 相对路径（以 {@code /} 开头）
     */
    static String buildServePath(String remoteName, String posixRelativePath) {
        if (remoteName == null || remoteName.isBlank()) {
            throw new IllegalArgumentException("remoteName 不能为空");
        }
        String trimmedRemote = remoteName.trim();
        if (!trimmedRemote.matches("^[A-Za-z0-9_-]{1,64}$")) {
            throw new IllegalArgumentException("非法 Rclone remote 名称");
        }
        // RFC 2396 / java.net.URI 禁止路径段含裸方括号，使用百分号编码 %5B/%5D：
        // Java URI.create()、Nginx X-Accel-Redirect 与 Go rclone --rc-serve 均可稳定解码为 [<remoteName>:]。
        StringBuilder builder = new StringBuilder();
        builder.append("/%5B").append(trimmedRemote).append(":%5D");
        if (posixRelativePath == null || posixRelativePath.isBlank() || ".".equals(posixRelativePath.trim())) {
            return builder.append('/').toString();
        }
        String cleaned = posixRelativePath.replace('\\', '/');
        for (String segment : cleaned.split("/")) {
            if (segment.isEmpty() || ".".equals(segment)) {
                continue;
            }
            if ("..".equals(segment)) {
                throw new IllegalArgumentException("远程路径不允许包含上级目录段");
            }
            String encoded = URLEncoder.encode(segment, StandardCharsets.UTF_8)
                    .replace("+", "%20");
            builder.append('/').append(encoded);
        }
        return builder.toString();
    }

    /**
     * Rclone {@code --rc-serve} 区间读取结果。
     *
     * @param inputStream 区间字节流
     * @param totalBytes 完整对象字节数
     * @param contentLength 本次区间字节数
     * @param etag 响应 ETag（可为空）
     * @param contentType 响应 MIME 类型（可为空）
     */
    record ServeRangeStream(
            InputStream inputStream,
            long totalBytes,
            long contentLength,
            String etag,
            String contentType
    ) implements Closeable {
        @Override
        public void close() throws IOException {
            if (inputStream != null) {
                inputStream.close();
            }
        }
    }

    /**
     * 远程目录条目。
     *
     * @param name       条目名称
     * @param path       条目相对路径
     * @param directory  是否为目录
     * @param sizeBytes  文件大小
     * @param modifiedAt 修改时间
     * @param mimeType   媒体类型
     * @param hash       文件哈希
     * @param metadata   Rclone 返回的普通 Java 元数据
     * @author OmniNest
     */
    record DirectoryEntry(
            String name,
            String path,
            boolean directory,
            long sizeBytes,
            Instant modifiedAt,
            String mimeType,
            String hash,
            Map<String, Object> metadata
    ) {

        /**
         * 创建不可变目录条目。
         */
        public DirectoryEntry {
            Map<String, Object> values = metadata == null ? Map.of() : new LinkedHashMap<>(metadata);
            metadata = Collections.unmodifiableMap(values);
        }
    }

    /**
     * 远程存储空间使用情况。
     *
     * @param totalBytes   总空间字节数
     * @param usedBytes    已用空间字节数
     * @param freeBytes    可用空间字节数
     * @param trashedBytes 回收站占用字节数
     * @author OmniNest
     */
    record SpaceUsage(long totalBytes, long usedBytes, long freeBytes, long trashedBytes) {
    }

    /**
     * Rclone 异步作业状态。
     *
     * @param finished   是否结束
     * @param successful 是否成功
     * @param error      错误摘要
     * @author OmniNest
     */
    record JobStatus(boolean finished, boolean successful, String error) {
    }

    /**
     * Rclone 传输统计。
     *
     * @param totalBytes       总字节数
     * @param transferredBytes 已传输字节数
     * @param speedBytes       每秒传输字节数
     * @author OmniNest
     */
    record TransferStats(long totalBytes, long transferredBytes, long speedBytes) {
    }
}
