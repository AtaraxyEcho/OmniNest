package com.omninest.common.rclone;

import com.omninest.common.config.RcloneProperties;
import com.omninest.common.error.BusinessException;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.json.JsonSupport;
import com.omninest.common.security.BoundedHttpResponses;
import com.omninest.common.security.OutboundEndpointRules;
import com.omninest.common.security.SafeUrlValidator;
import java.io.IOException;
import java.io.InputStream;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.time.Instant;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.regex.Pattern;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;
import tools.jackson.databind.JsonNode;

/**
 * Rclone RC API 客户端。
 * <p>
 * 通过 HTTP POST 调用 Rclone Remote Control API，支持同步和异步操作。
 * 异步操作通过 {@code _async=true} 参数返回 jobid，可轮询 job/status 查询进度。
 *
 * @author OmniNest
 */
@Slf4j
@Component
public class RcloneRcClient implements RcloneGateway {
    private static final Set<String> ALLOWED_REMOTE_TYPES =
            Set.of("s3", "webdav", "onedrive", "drive", "dropbox");
    private static final Pattern REMOTE_NAME_PATTERN =
            Pattern.compile("^[A-Za-z0-9_-]{1,64}$");
    /** RC 响应体硬上限（16 MiB），防止超大远程目录清单导致堆内存放大 OOM。 */
    static final int MAX_RC_RESPONSE_BYTES = 16 * 1024 * 1024;

    private final RcloneProperties properties;
    private final SafeUrlValidator safeUrlValidator;
    private final HttpClient httpClient;
    private final String authHeader;
    private final int maxResponseBytes;

    /**
     * 根据 Rclone 运行配置创建 RC 客户端。
     *
     * @param properties Rclone 运行配置
     * @param safeUrlValidator 出站地址校验器
     */
    @Autowired
    public RcloneRcClient(RcloneProperties properties, SafeUrlValidator safeUrlValidator) {
        this(properties, safeUrlValidator, MAX_RC_RESPONSE_BYTES);
    }

    RcloneRcClient(RcloneProperties properties, SafeUrlValidator safeUrlValidator, int maxResponseBytes) {
        if (maxResponseBytes <= 0) {
            throw new IllegalArgumentException("maxResponseBytes 必须大于 0");
        }
        this.properties = properties;
        this.safeUrlValidator = safeUrlValidator;
        this.maxResponseBytes = maxResponseBytes;
        this.httpClient = HttpClient.newBuilder()
                .connectTimeout(Duration.ofSeconds(properties.getConnectTimeoutSeconds()))
                .followRedirects(HttpClient.Redirect.NEVER)
                .build();
        this.authHeader = buildAuthHeader(properties);
        log.debug("RcloneRcClient 初始化: endpoint={}, user={}, authHeader={}",
                properties.getEndpoint(), properties.getUsername(),
                authHeader != null ? "已设置" : "未设置");
    }

    // ========== 核心调用 ==========

    /**
     * 错误响应可能包含远端路径或凭据报错原文：压平换行并截断，避免整段进入任务表与日志。
     */
    private static String summarizeErrorBody(String body) {
        if (body == null || body.isBlank()) {
            return "";
        }
        String flattened = body.replaceAll("\\s+", " ").trim();
        return flattened.length() <= 512 ? flattened : flattened.substring(0, 512) + "...";
    }

    /**
     * 同步调用 Rclone RC API。
     */
    private JsonNode call(String endpoint, Map<String, Object> params) {
        HttpRequest request = buildRequest(endpoint, params);
        log.debug("Rclone RC 调用: {} {}", request.method(), request.uri());
        try {
            HttpResponse<InputStream> response = httpClient.send(
                    request,
                    HttpResponse.BodyHandlers.ofInputStream()
            );
            if (response.statusCode() >= 400) {
                throw new IllegalStateException(
                        "Rclone RC 调用失败，状态码=" + response.statusCode()
                                + "，响应=" + readShortError(response.body())
                );
            }
            long contentLength = response.headers().firstValueAsLong("Content-Length").orElse(-1L);
            if (contentLength > maxResponseBytes) {
                try (InputStream ignored = response.body()) {
                    // 响应头已声明超限，立即关闭连接避免无界缓冲。
                }
                throw new IllegalStateException("Rclone RC 响应体超过上限: maxBytes=" + maxResponseBytes);
            }
            String rawBody = BoundedHttpResponses.readUtf8(response, maxResponseBytes);
            if (rawBody == null || rawBody.isBlank()) {
                throw new IllegalStateException("Rclone RC 响应为空");
            }
            JsonNode body = JsonSupport.readTree(rawBody);
            String error = JsonSupport.textOrNull(body, "error");
            if (error != null && !error.isBlank()) {
                throw new IllegalStateException("Rclone RC 错误: " + summarizeErrorBody(error));
            }
            return body;
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
            throw new IllegalStateException("Rclone RC 调用被中断", exception);
        } catch (IllegalStateException exception) {
            throw exception;
        } catch (IOException exception) {
            if (exception.getMessage() != null && exception.getMessage().contains("超过上限")) {
                throw new IllegalStateException("Rclone RC 响应体超过上限: maxBytes=" + maxResponseBytes, exception);
            }
            throw new IllegalStateException("Rclone RC 调用失败", exception);
        } catch (Exception exception) {
            throw new IllegalStateException("Rclone RC 调用失败", exception);
        }
    }

    /**
     * 异步调用 Rclone RC API，返回 jobid。
     */
    private int callAsync(String endpoint, Map<String, Object> params) {
        Map<String, Object> asyncParams = new LinkedHashMap<>(params != null ? params : Map.of());
        asyncParams.put("_async", true);
        JsonNode result = call(endpoint, asyncParams);
        return result.path("jobid").asInt();
    }

    // ========== Config 管理 ==========

    /**
     * 创建 rclone remote。
     */
    @Override
    public void createRemote(String name, String type, Map<String, String> parameters) {
        if (name == null || !REMOTE_NAME_PATTERN.matcher(name).matches()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "外部存储远端名称不合法");
        }
        if (type == null || !ALLOWED_REMOTE_TYPES.contains(type)) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "不支持的外部存储类型");
        }
        Map<String, Object> params = new LinkedHashMap<>();
        params.put("name", name);
        params.put("type", type);
        params.put("parameters", parameters);
        call("config/create", params);
        log.info("Rclone remote 已创建: name={}, type={}", name, type);
    }

    /**
     * 删除 rclone remote。
     */
    @Override
    public void deleteRemote(String name) {
        call("config/delete", Map.of("name", name));
        log.info("Rclone remote 已删除: name={}", name);
    }

    /**
     * 列出所有已配置的 remote。
     */
    @Override
    public List<String> listRemoteNames() {
        JsonNode result = call("config/listremotes", Map.of());
        List<String> names = new ArrayList<>();
        for (JsonNode remote : result.path("remotes")) {
            names.add(remote.asString());
        }
        return names;
    }

    // ========== 文件操作 ==========

    /**
     * 列出远程目录内容。
     */
    @Override
    public List<DirectoryEntry> listDirectory(String fs, String remote, boolean showHash) {
        Map<String, Object> params = new LinkedHashMap<>();
        params.put("fs", fs);
        params.put("remote", remote);
        if (showHash) {
            params.put("opt", Map.of("showHash", true));
        }
        return parseDirectoryEntries(call("operations/list", params));
    }

    @Override
    public List<DirectoryEntry> listDirectoryRecursive(String fs, String remote, boolean showHash) {
        Map<String, Object> params = new LinkedHashMap<>();
        params.put("fs", fs);
        params.put("remote", remote);
        Map<String, Object> opt = new LinkedHashMap<>();
        opt.put("recurse", true);
        opt.put("filesOnly", true);
        if (showHash) {
            opt.put("showHash", true);
        }
        params.put("opt", opt);
        return parseDirectoryEntries(call("operations/list", params));
    }

    @Override
    public DirectoryEntry stat(String fs, String remote) {
        Map<String, Object> params = new LinkedHashMap<>();
        params.put("fs", fs);
        params.put("remote", remote);
        JsonNode result = call("operations/stat", params);
        JsonNode item = result.path("item");
        if (item == null || item.isMissingNode() || item.isNull() || !item.isObject()) {
            return null;
        }
        return new DirectoryEntry(
                JsonSupport.textOrNull(item, "Name"),
                JsonSupport.textOrNull(item, "Path"),
                item.path("IsDir").asBoolean(false),
                item.path("Size").asLong(),
                parseInstant(JsonSupport.textOrNull(item, "ModTime")),
                JsonSupport.textOrNull(item, "MimeType"),
                JsonSupport.textOrNull(item, "Hash"),
                toPlainMap(item)
        );
    }

    /**
     * 获取 remote 空间使用情况。
     */
    @Override
    public SpaceUsage querySpaceUsage(String fs) {
        JsonNode result = call("operations/about", Map.of("fs", fs));
        return new SpaceUsage(
                result.path("total").asLong(),
                result.path("used").asLong(),
                result.path("free").asLong(),
                result.path("trashed").asLong()
        );
    }

    /**
     * 获取 remote 文件系统信息和能力。
     */
    @Override
    public Map<String, Object> queryFileSystemInfo(String fs) {
        return toPlainMap(call("operations/fsinfo", Map.of("fs", fs)));
    }

    /**
     * 创建远程目录。
     */
    @Override
    public void createDirectory(String fs, String remote) {
        call("operations/mkdir", Map.of("fs", fs, "remote", remote));
        log.info("Rclone 创建目录: fs={}, remote={}", fs, remote);
    }

    /**
     * 删除单个远程文件。
     */
    @Override
    public void deleteFile(String fs, String remote) {
        call("operations/deletefile", Map.of("fs", fs, "remote", remote));
        log.info("Rclone 删除文件: fs={}, remote={}", fs, remote);
    }

    /**
     * 移动单个文件。
     */
    @Override
    public void moveFile(String srcFs, String srcRemote, String dstFs, String dstRemote) {
        Map<String, Object> params = new LinkedHashMap<>();
        params.put("srcFs", srcFs);
        params.put("srcRemote", srcRemote);
        params.put("dstFs", dstFs);
        params.put("dstRemote", dstRemote);
        call("operations/movefile", params);
        log.info("Rclone 移动文件: {}:{} → {}:{}", srcFs, srcRemote, dstFs, dstRemote);
    }

    // ========== 同步操作（异步） ==========

    /**
     * 异步复制目录（不删除目标多余文件），返回 jobid。
     */
    @Override
    public int startDirectoryCopy(String srcFs, String dstFs, String group) {
        Map<String, Object> params = new LinkedHashMap<>();
        params.put("srcFs", srcFs);
        params.put("dstFs", dstFs);
        params.put("_group", group);
        return callAsync("sync/copy", params);
    }

    /**
     * 异步复制单个文件，返回作业编号。
     *
     * @param srcFs 源文件系统标识
     * @param srcRemote 源文件路径
     * @param dstFs 目标文件系统标识
     * @param dstRemote 目标文件路径
     * @param group 传输统计分组
     * @return Rclone 作业编号
     */
    @Override
    public int startFileCopy(String srcFs, String srcRemote, String dstFs, String dstRemote, String group) {
        Map<String, Object> params = new LinkedHashMap<>();
        params.put("srcFs", srcFs);
        params.put("srcRemote", srcRemote);
        params.put("dstFs", dstFs);
        params.put("dstRemote", dstRemote);
        params.put("_group", group);
        return callAsync("operations/copyfile", params);
    }

    // ========== Job 管理 ==========

    /**
     * 查询异步 job 状态。
     */
    @Override
    public JobStatus queryJobStatus(int jobId) {
        JsonNode result = call("job/status", Map.of("jobid", jobId));
        return new JobStatus(
                result.path("finished").asBoolean(false),
                result.path("success").asBoolean(false),
                JsonSupport.textOrNull(result, "error")
        );
    }

    /**
     * 停止正在运行的 job。
     */
    @Override
    public void stopJob(int jobId) {
        call("job/stop", Map.of("jobid", jobId));
        log.info("Rclone job 已停止: jobId={}", jobId);
    }

    // ========== Core 操作 ==========

    /**
     * 获取当前传输统计信息。
     */
    @Override
    public TransferStats queryTransferStats(String group) {
        JsonNode result;
        if (group == null || group.isBlank()) {
            result = call("core/stats", Map.of());
        } else {
            result = call("core/stats", Map.of("_group", group));
        }
        return new TransferStats(
                result.path("totalBytes").asLong(),
                result.path("bytes").asLong(),
                result.path("speed").asLong()
        );
    }

    @Override
    public ServeRangeStream openServeRange(
            String remoteName,
            String posixRelativePath,
            long offset,
            long length
    ) {
        if (remoteName == null || !REMOTE_NAME_PATTERN.matcher(remoteName.trim()).matches()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "非法 Rclone remote 名称");
        }
        long start = Math.max(0L, offset);
        URI target;
        try {
            String servePath = RcloneGateway.buildServePath(remoteName.trim(), posixRelativePath);
            String url = properties.getEndpoint().replaceAll("/+$", "") + servePath;
            target = OutboundEndpointRules.requireConfiguredEndpoint(
                    properties.getEndpoint(), URI.create(url), safeUrlValidator);
        } catch (IllegalArgumentException exception) {
            throw new BusinessException(ErrorCode.FILE_PATH_INVALID, "远程文件路径不合法");
        }

        HttpRequest.Builder builder = HttpRequest.newBuilder(target)
                .timeout(Duration.ofSeconds(Math.max(30, properties.getReadTimeoutSeconds())))
                .GET();
        if (authHeader != null) {
            builder.header("Authorization", authHeader);
        }
        if (length > 0L) {
            long end = length > Long.MAX_VALUE - start ? Long.MAX_VALUE : start + length - 1L;
            builder.header("Range", "bytes=" + start + "-" + end);
        } else if (start > 0L) {
            builder.header("Range", "bytes=" + start + "-");
        }

        try {
            HttpResponse<InputStream> response = httpClient.send(
                    builder.build(), HttpResponse.BodyHandlers.ofInputStream());
            int status = response.statusCode();
            if (status == 206 || (status == 200 && start == 0L)) {
                long contentLength = response.headers()
                        .firstValueAsLong("Content-Length")
                        .orElse(-1L);
                long totalBytes = parseTotalBytesFromContentRange(
                        response.headers().firstValue("Content-Range").orElse(null),
                        contentLength);
                String etag = response.headers().firstValue("ETag").orElse(null);
                String contentType = response.headers().firstValue("Content-Type").orElse(null);
                return new ServeRangeStream(
                        response.body(),
                        totalBytes,
                        contentLength,
                        etag,
                        contentType
                );
            }
            if (status == 200) {
                try (InputStream ignored = response.body()) {
                    // 偏移大于 0 却收到 200 说明上游忽略了 Range，直接关闭流避免以 206 错位下发字节 0。
                }
                throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "远程存储不支持字节区间读取");
            }
            String errSummary = readShortError(response.body());
            if (status == 404) {
                throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "远程存储文件不存在");
            }
            if (status == 416) {
                throw new BusinessException(ErrorCode.PARAM_ERROR, "请求字节区间超出文件范围");
            }
            log.warn("Rclone --rc-serve 读取失败: status={}, remote={}, error={}",
                    status, remoteName, errSummary);
            throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE,
                    "远程存储读取失败（HTTP " + status + "）");
        } catch (BusinessException exception) {
            throw exception;
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
            throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "远程存储读取被中断");
        } catch (Exception exception) {
            log.warn("Rclone --rc-serve 请求异常: remote={}, message={}", remoteName, exception.getMessage());
            throw new BusinessException(ErrorCode.DEPENDENCY_UNAVAILABLE, "远程存储读取异常");
        }
    }

    private static long parseTotalBytesFromContentRange(String contentRange, long fallbackLength) {
        if (contentRange != null) {
            int slash = contentRange.lastIndexOf('/');
            if (slash > 0 && slash + 1 < contentRange.length()) {
                String totalPart = contentRange.substring(slash + 1).trim();
                if (!"*".equals(totalPart)) {
                    try {
                        return Long.parseLong(totalPart);
                    } catch (NumberFormatException ignored) {
                        // 回退到 Content-Length
                    }
                }
            }
        }
        return fallbackLength;
    }

    private static String readShortError(InputStream body) {
        if (body == null) {
            return "";
        }
        try (InputStream stream = body) {
            byte[] buf = stream.readNBytes(512);
            return summarizeErrorBody(new String(buf, StandardCharsets.UTF_8));
        } catch (IOException ignored) {
            return "";
        }
    }

    // ========== 内部方法 ==========

    private HttpRequest buildRequest(String endpoint, Map<String, Object> params) {
        String url = properties.getEndpoint().replaceAll("/+$", "") + "/" + endpoint;
        // RC 端点由部署配置决定；逐次请求复核协议、来源与自建端点档位，
        // 防止配置被写成 file:// 或跳到元数据/保留地址。
        URI target = OutboundEndpointRules.requireConfiguredEndpoint(
                properties.getEndpoint(), URI.create(url), safeUrlValidator);
        String jsonBody = JsonSupport.toJson(params != null ? params : Map.of());

        HttpRequest.Builder builder = HttpRequest.newBuilder(target)
                .timeout(Duration.ofSeconds(properties.getReadTimeoutSeconds()))
                .header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(jsonBody, StandardCharsets.UTF_8));

        if (authHeader != null) {
            builder.header("Authorization", authHeader);
        }

        return builder.build();
    }

    private String buildAuthHeader(RcloneProperties properties) {
        String user = properties.getUsername();
        String pass = properties.getPassword();
        if (user == null || user.isBlank()) {
            return null;
        }
        String credentials = user + ":" + (pass != null ? pass : "");
        return "Basic " + Base64.getEncoder().encodeToString(credentials.getBytes(StandardCharsets.UTF_8));
    }

    static List<DirectoryEntry> parseDirectoryEntries(JsonNode result) {
        JsonNode entries = result.path("list");
        if (!entries.isArray()) {
            return List.of();
        }
        List<DirectoryEntry> mapped = new ArrayList<>();
        for (JsonNode value : entries) {
            if (!value.isObject()) {
                continue;
            }
            mapped.add(new DirectoryEntry(
                    JsonSupport.textOrNull(value, "Name"),
                    JsonSupport.textOrNull(value, "Path"),
                    value.path("IsDir").asBoolean(false),
                    value.path("Size").asLong(),
                    parseInstant(JsonSupport.textOrNull(value, "ModTime")),
                    JsonSupport.textOrNull(value, "MimeType"),
                    JsonSupport.textOrNull(value, "Hash"),
                    toPlainMap(value)
            ));
        }
        return List.copyOf(mapped);
    }

    static Map<String, Object> toPlainMap(JsonNode source) {
        Map<String, Object> mapped = new LinkedHashMap<>();
        for (Map.Entry<String, JsonNode> property : source.properties()) {
            mapped.put(property.getKey(), toPlainValue(property.getValue()));
        }
        return mapped;
    }

    private static Object toPlainValue(JsonNode value) {
        if (value == null || value.isMissingNode() || value.isNull()) {
            return null;
        }
        if (value.isObject()) {
            return toPlainMap(value);
        }
        if (value.isArray()) {
            List<Object> mapped = new ArrayList<>();
            for (JsonNode item : value) {
                mapped.add(toPlainValue(item));
            }
            return mapped;
        }
        if (value.isBoolean()) {
            return value.booleanValue();
        }
        if (value.isNumber()) {
            return value.isFloatingPointNumber() ? value.doubleValue() : value.longValue();
        }
        return value.asString();
    }

    private static Instant parseInstant(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        try {
            return Instant.parse(value);
        } catch (DateTimeParseException exception) {
            return null;
        }
    }
}
