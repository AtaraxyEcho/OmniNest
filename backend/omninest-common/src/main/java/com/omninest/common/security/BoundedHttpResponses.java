package com.omninest.common.security;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;

/**
 * 有界 HTTP 响应体读取工具：防止异常上游返回超大响应触发堆内存溢出。
 *
 * @author OmniNest
 */
public final class BoundedHttpResponses {

    private static final int CHUNK_SIZE = 8192;

    private BoundedHttpResponses() {
    }

    /**
     * 读取不超过指定字节上限的 UTF-8 响应体；超限时立即关闭流并抛出 {@link IOException}。
     *
     * @param response 流式 HTTP 响应
     * @param maxBytes 允许读取的最大字节数
     * @return UTF-8 解码后的响应文本
     * @throws IOException 读取失败或响应体超过上限
     */
    public static String readUtf8(HttpResponse<InputStream> response, int maxBytes) throws IOException {
        if (response == null) {
            return "";
        }
        return readUtf8(response.body(), maxBytes);
    }

    /**
     * 读取不超过指定字节上限的 UTF-8 输入流。
     *
     * @param input 输入流，可为 null
     * @param maxBytes 允许读取的最大字节数
     * @return UTF-8 解码后的文本
     * @throws IOException 读取失败或流字节数超过上限
     */
    public static String readUtf8(InputStream input, int maxBytes) throws IOException {
        byte[] bytes = readBytes(input, maxBytes);
        return bytes.length == 0 ? "" : new String(bytes, StandardCharsets.UTF_8);
    }

    /**
     * 读取不超过指定字节上限的二进制输入流；超限时立即关闭流并抛出 {@link IOException}。
     *
     * @param input 输入流，可为 null
     * @param maxBytes 允许读取的最大字节数
     * @return 字节数组
     * @throws IOException 读取失败或流字节数超过上限
     */
    public static byte[] readBytes(InputStream input, int maxBytes) throws IOException {
        if (maxBytes <= 0) {
            throw new IllegalArgumentException("maxBytes 必须大于 0");
        }
        if (input == null) {
            return new byte[0];
        }
        try (InputStream stream = input) {
            ByteArrayOutputStream buffer = new ByteArrayOutputStream(Math.min(maxBytes, CHUNK_SIZE));
            byte[] chunk = new byte[CHUNK_SIZE];
            int total = 0;
            int read;
            while ((read = stream.read(chunk)) != -1) {
                total += read;
                if (total > maxBytes) {
                    throw new IOException("HTTP 响应体超过上限: maxBytes=" + maxBytes);
                }
                buffer.write(chunk, 0, read);
            }
            return buffer.toByteArray();
        }
    }
}
