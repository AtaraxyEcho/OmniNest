package com.omninest.modules.file.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import java.util.ArrayList;
import java.util.List;

/**
 * 远程存储 POSIX 相对路径归一化与安全校验工具。
 *
 * <p>远程存储（S3 对象键、WebDAV、云盘）不走宿主机 {@link java.nio.file.Path} 解析，
 * 避免 Windows/Linux 分隔符差异或宿主机符号链接逻辑污染远端键名。</p>
 *
 * @author OmniNest
 */
public final class RemoteStoragePathNormalizer {

    private RemoteStoragePathNormalizer() {
    }

    /**
     * 归一化存储位置根目录；空值、{@code /} 或 {@code .} 统一为 {@code .}。
     *
     * @param raw 原始根目录
     * @return 归一化后的 POSIX 根目录（不含前导与尾随斜杠；根为 {@code .}）
     */
    public static String normalizeRoot(String raw) {
        if (raw == null || raw.isBlank()) {
            return ".";
        }
        List<String> segments = parseSafeSegments(raw);
        return segments.isEmpty() ? "." : String.join("/", segments);
    }

    /**
     * 归一化非空远程相对路径（文件路径或子目录路径）。
     *
     * @param raw 原始相对路径
     * @return 归一化后的 POSIX 相对路径（不含前导与尾随斜杠）
     */
    public static String normalizeRelativePath(String raw) {
        if (raw == null || raw.isBlank()) {
            throw new BusinessException(ErrorCode.FILE_PATH_INVALID, "远程路径不能为空");
        }
        List<String> segments = parseSafeSegments(raw);
        if (segments.isEmpty()) {
            throw new BusinessException(ErrorCode.FILE_PATH_INVALID, "远程路径不能为空");
        }
        return String.join("/", segments);
    }

    /**
     * 归一化可为空的子目录路径；空值、{@code /} 或 {@code .} 统一返回空字符串。
     *
     * @param raw 原始子目录路径
     * @return 归一化后的子目录相对路径（根目录返回空字符串）
     */
    public static String normalizeOptionalSubPath(String raw) {
        if (raw == null || raw.isBlank()) {
            return "";
        }
        List<String> segments = parseSafeSegments(raw);
        return String.join("/", segments);
    }

    /**
     * 拼接存储位置根目录与内部相对路径。
     *
     * @param relativeRoot 位置根目录
     * @param relativePath 位置内相对路径
     * @return 拼接后的远程 POSIX 路径（根目录返回空字符串）
     */
    public static String join(String relativeRoot, String relativePath) {
        String root = normalizeRoot(relativeRoot);
        String sub = normalizeOptionalSubPath(relativePath);
        if (".".equals(root)) {
            return sub;
        }
        if (sub.isEmpty()) {
            return root;
        }
        return root + "/" + sub;
    }

    /**
     * 提取路径末段作为文件名或目录名。
     *
     * @param normalizedPath 已归一化的相对路径
     * @return 末段名称
     */
    public static String fileName(String normalizedPath) {
        String clean = normalizeRelativePath(normalizedPath);
        int slash = clean.lastIndexOf('/');
        return slash < 0 ? clean : clean.substring(slash + 1);
    }

    private static List<String> parseSafeSegments(String raw) {
        for (int i = 0; i < raw.length(); i++) {
            char ch = raw.charAt(i);
            if (ch == '\0' || ch < 0x20 || ch == 0x7f) {
                throw new BusinessException(ErrorCode.FILE_PATH_INVALID, "远程路径包含非法控制字符");
            }
        }
        String unified = raw.trim().replace('\\', '/');
        String[] parts = unified.split("/");
        List<String> result = new ArrayList<>(parts.length);
        for (String part : parts) {
            if (part.isEmpty() || ".".equals(part)) {
                continue;
            }
            if ("..".equals(part)) {
                throw new BusinessException(ErrorCode.FILE_PATH_INVALID, "远程路径不允许包含上级目录段");
            }
            result.add(part);
        }
        return result;
    }
}
