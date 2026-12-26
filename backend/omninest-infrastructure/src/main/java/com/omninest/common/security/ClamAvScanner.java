package com.omninest.common.security;

import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.net.Socket;
import java.net.SocketTimeoutException;
import java.net.URI;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.TimeUnit;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;

/**
 * 通过 clamd INSTREAM 协议流式扫描文件内容。
 *
 * @author OmniNest
 */
@Slf4j
@Component
public class ClamAvScanner {
    private static final int CHUNK_SIZE = 4096;
    private static final int RESPONSE_LIMIT_BYTES = 4096;
    /** 与部署模板 CLAMD_CONF_StreamMaxLength=2047M 对齐的默认最大扫描流字节数。 */
    static final long DEFAULT_MAX_STREAM_BYTES = 2047L * 1024L * 1024L;
    private static final byte[] INSTREAM_COMMAND = "zINSTREAM\0".getBytes(StandardCharsets.US_ASCII);
    private static final byte[] PING_COMMAND = "zPING\0".getBytes(StandardCharsets.US_ASCII);

    private final SocketFactory socketFactory;
    private final SafeUrlValidator safeUrlValidator;

    /**
     * 创建使用系统 TCP Socket 的扫描客户端。
     */
    public ClamAvScanner() {
        this(Socket::new, null);
    }

    @Autowired
    public ClamAvScanner(SafeUrlValidator safeUrlValidator) {
        this(Socket::new, safeUrlValidator);
    }

    ClamAvScanner(SocketFactory socketFactory) {
        this(socketFactory, null);
    }

    ClamAvScanner(SocketFactory socketFactory, SafeUrlValidator safeUrlValidator) {
        this.socketFactory = socketFactory;
        this.safeUrlValidator = safeUrlValidator;
    }

    private void requireSafeClamdHost(String host, int port) {
        if (safeUrlValidator == null || host == null || host.isBlank()) {
            return;
        }
        String normalizedHost = host.trim();
        String authorityHost = normalizedHost.contains(":") && !normalizedHost.startsWith("[")
                ? "[" + normalizedHost + "]"
                : normalizedHost;
        safeUrlValidator.requireSelfHostedSafeHost(URI.create("tcp://" + authorityHost + ":" + port));
    }

    /**
     * 扫描输入流中的文件内容，输入流生命周期由调用方管理。
     *
     * @param content   文件内容输入流
     * @param host      clamd 地址
     * @param port      clamd 端口
     * @param timeoutMs 连接和响应读取总时限，单位为毫秒
     * @return 扫描结果
     */
    public ScanResult scan(InputStream content, String host, int port, int timeoutMs) {
        return scan(content, host, port, timeoutMs, DEFAULT_MAX_STREAM_BYTES);
    }

    /**
     * 扫描输入流中的文件内容并限制最大发送字节数与单调总截止时间。
     *
     * @param content        文件内容输入流
     * @param host           clamd 地址
     * @param port           clamd 端口
     * @param timeoutMs      连接、写出与响应读取的单调总时限，单位为毫秒
     * @param maxStreamBytes 允许发送给 clamd 的最大字节数
     * @return 扫描结果
     */
    public ScanResult scan(
            InputStream content,
            String host,
            int port,
            int timeoutMs,
            long maxStreamBytes
    ) {
        if (maxStreamBytes <= 0L) {
            return ScanResult.error("扫描流大小限制不合法");
        }
        try {
            requireSafeClamdHost(host, port);
        } catch (RuntimeException e) {
            log.warn("ClamAV 目标地址被安全策略拒绝: host={}:{}, errorType={}",
                    host, port, e.getClass().getSimpleName());
            return ScanResult.error("扫描服务地址不合法");
        }
        int safeTimeoutMs = Math.max(1, timeoutMs);
        long deadlineNanos = System.nanoTime() + TimeUnit.MILLISECONDS.toNanos(safeTimeoutMs);
        try (Socket socket = socketFactory.create()) {
            socket.connect(new InetSocketAddress(host, port), safeTimeoutMs);
            socket.setSoTimeout(requireRemainingTimeoutMs(deadlineNanos, "ClamAV 扫描超过总时限"));
            try (OutputStream output = socket.getOutputStream();
                    InputStream response = socket.getInputStream()) {
                writeScanRequest(content, output, maxStreamBytes, deadlineNanos);
                return parseResponse(readResponse(socket, response, deadlineNanos));
            }
        } catch (StreamSizeExceededException e) {
            log.warn("ClamAV 待扫描内容超过大小上限: host={}:{}, maxStreamBytes={}",
                    host, port, maxStreamBytes);
            return ScanResult.error("待扫描内容超过扫描大小上限");
        } catch (SocketTimeoutException e) {
            log.warn("ClamAV 扫描超时: host={}:{}, timeoutMs={}", host, port, timeoutMs);
            return ScanResult.error("扫描服务超时");
        } catch (Exception e) {
            log.warn("ClamAV 扫描失败: host={}:{}, errorType={}",
                    host, port, e.getClass().getSimpleName());
            return ScanResult.error("扫描服务不可用");
        }
    }

    /**
     * 通过 clamd PING 命令检查服务连通性。
     *
     * @param host clamd 地址
     * @param port clamd 端口
     * @param timeoutMs 连接和读取总时限毫秒数
     * @return 收到 PONG 时返回 true
     */
    public boolean ping(String host, int port, int timeoutMs) {
        try {
            requireSafeClamdHost(host, port);
        } catch (RuntimeException e) {
            log.warn("ClamAV 连通性检查目标地址被拒绝: host={}:{}", host, port);
            return false;
        }
        long deadlineNanos = System.nanoTime() + TimeUnit.MILLISECONDS.toNanos(Math.max(1, timeoutMs));
        try (Socket socket = socketFactory.create()) {
            socket.connect(
                    new InetSocketAddress(host, port),
                    requireRemainingTimeoutMs(deadlineNanos, "ClamAV 探针连接超时")
            );
            socket.setSoTimeout(requireRemainingTimeoutMs(deadlineNanos, "ClamAV 探针超时"));
            try (OutputStream output = socket.getOutputStream();
                    InputStream response = socket.getInputStream()) {
                output.write(PING_COMMAND);
                output.flush();
                return "PONG".equalsIgnoreCase(readResponse(socket, response, deadlineNanos));
            }
        } catch (Exception exception) {
            log.debug("ClamAV 健康探针失败: host={}:{}, errorType={}",
                    host, port, exception.getClass().getSimpleName());
            return false;
        }
    }

    private void writeScanRequest(
            InputStream content,
            OutputStream output,
            long maxStreamBytes,
            long deadlineNanos
    ) throws IOException {
        requireRemainingTimeoutMs(deadlineNanos, "ClamAV 写出请求前已超过总时限");
        output.write(INSTREAM_COMMAND);
        byte[] chunk = new byte[CHUNK_SIZE];
        ByteBuffer header = ByteBuffer.allocate(Integer.BYTES).order(ByteOrder.BIG_ENDIAN);
        long totalSent = 0L;
        int read;
        while ((read = content.read(chunk)) != -1) {
            if (read == 0) {
                continue;
            }
            // 流实际字节数超过上限时立即中止发送，避免把超大载荷送入 clamd 触发模糊的断连错误。
            if (read > maxStreamBytes - totalSent) {
                throw new StreamSizeExceededException();
            }
            requireRemainingTimeoutMs(deadlineNanos, "ClamAV 写出内容超过总时限");
            header.clear();
            header.putInt(read);
            output.write(header.array());
            output.write(chunk, 0, read);
            totalSent += read;
        }
        requireRemainingTimeoutMs(deadlineNanos, "ClamAV 写出结束帧超过总时限");
        header.clear();
        header.putInt(0);
        output.write(header.array());
        output.flush();
    }

    private String readResponse(Socket socket, InputStream input, long deadlineNanos) throws IOException {
        // 使用批量缓冲块读并在每次迭代按单调截止时间重设 soTimeout，
        // 避免逐字节慢速滴流把单次 soTimeout 放大至数千倍。
        byte[] response = new byte[RESPONSE_LIMIT_BYTES + 1];
        int length = 0;
        while (length < response.length) {
            int remainingMs = requireRemainingTimeoutMs(deadlineNanos, "ClamAV 响应读取超过总时限");
            socket.setSoTimeout(remainingMs);
            int read = input.read(response, length, response.length - length);
            if (read == -1) {
                return new String(response, 0, length, StandardCharsets.UTF_8).trim();
            }
            if (read == 0) {
                continue;
            }
            for (int index = length; index < length + read; index++) {
                if (response[index] == 0) {
                    if (index > RESPONSE_LIMIT_BYTES) {
                        throw new IOException("ClamAV 响应超过限制");
                    }
                    return new String(response, 0, index, StandardCharsets.UTF_8).trim();
                }
            }
            length += read;
            if (length > RESPONSE_LIMIT_BYTES) {
                throw new IOException("ClamAV 响应超过限制");
            }
        }
        throw new IOException("ClamAV 响应超过限制");
    }

    private static int requireRemainingTimeoutMs(long deadlineNanos, String message)
            throws SocketTimeoutException {
        long remainingNanos = deadlineNanos - System.nanoTime();
        if (remainingNanos <= 0L) {
            throw new SocketTimeoutException(message);
        }
        long remainingMs = TimeUnit.NANOSECONDS.toMillis(remainingNanos);
        if (remainingMs <= 0L) {
            return 1;
        }
        return remainingMs > Integer.MAX_VALUE ? Integer.MAX_VALUE : (int) remainingMs;
    }

    private static final class StreamSizeExceededException extends IOException {
    }

    private ScanResult parseResponse(String response) {
        if (response.endsWith(" OK")) {
            return ScanResult.clean();
        }
        if (response.endsWith(" FOUND")) {
            return ScanResult.infected(response);
        }
        if (response.isBlank()) {
            return ScanResult.error("扫描服务未返回结果");
        }
        return ScanResult.error(summarizeResponse(response));
    }

    /**
     * 扫描服务异常响应可能包含完整文件路径，进入日志前压平并截断。
     */
    private static String summarizeResponse(String response) {
        String flattened = response.replaceAll("\\s+", " ").trim();
        return flattened.length() <= 256 ? flattened : flattened.substring(0, 256) + "...";
    }

    /**
     * 扫描结果。
     *
     * @param status  扫描状态
     * @param message 结果描述
     * @author OmniNest
     */
    public record ScanResult(Status status, String message) {
        /**
         * 创建安全结果。
         *
         * @return 安全扫描结果
         */
        public static ScanResult clean() {
            return new ScanResult(Status.CLEAN, "文件安全");
        }

        /**
         * 创建感染结果。
         *
         * @param detail 病毒详情
         * @return 感染扫描结果
         */
        public static ScanResult infected(String detail) {
            return new ScanResult(Status.INFECTED, detail);
        }

        /**
         * 创建错误结果。
         *
         * @param detail 错误详情
         * @return 错误扫描结果
         */
        public static ScanResult error(String detail) {
            return new ScanResult(Status.ERROR, detail);
        }

        /**
         * 判断文件是否安全。
         *
         * @return 状态为 CLEAN 时返回 true
         */
        public boolean isClean() {
            return status == Status.CLEAN;
        }

        /**
         * 判断文件是否感染病毒。
         *
         * @return 状态为 INFECTED 时返回 true
         */
        public boolean isInfected() {
            return status == Status.INFECTED;
        }
    }

    /**
     * ClamAV 扫描状态。
     *
     * @author OmniNest
     */
    public enum Status {
        /** 文件安全。 */
        CLEAN,
        /** 文件感染病毒。 */
        INFECTED,
        /** 扫描出错。 */
        ERROR
    }

    /**
     * 创建 ClamAV TCP Socket。
     *
     * @author OmniNest
     */
    @FunctionalInterface
    interface SocketFactory {
        /**
         * 创建未连接的 Socket。
         *
         * @return 未连接的 Socket
         * @throws IOException Socket 创建失败
         */
        Socket create() throws IOException;
    }
}
