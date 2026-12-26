package com.omninest.common.util;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.LinkOption;
import java.nio.file.Path;
import java.nio.file.attribute.BasicFileAttributes;

/**
 * 本地路径规范化与目录边界校验工具。
 *
 * @author OmniNest
 */
public final class PathSafety {
    private PathSafety() {
    }

    /**
     * 将用户路径解析到指定根目录内，并拒绝词法目录逃逸及经符号链接/重解析点的真实路径逃逸。
     *
     * @param baseDirectory 允许访问的根目录
     * @param userPath 用户提供的相对路径
     * @return 规范化后的绝对路径
     * @throws IllegalArgumentException 路径逃逸根目录或包含符号链接逃逸时抛出
     */
    public static Path normalizeUnderBase(Path baseDirectory, String userPath) {
        Path base = baseDirectory.toAbsolutePath().normalize();
        Path resolved = base.resolve(userPath == null ? "" : userPath).normalize();
        if (!resolved.startsWith(base)) {
            throw new IllegalArgumentException("Path escapes base directory");
        }
        rejectSymlinkTraversal(base, resolved);
        return resolved;
    }

    private static void rejectSymlinkTraversal(Path base, Path resolved) {
        Path relative = base.relativize(resolved);
        Path current = base;
        Path deepestExisting = Files.exists(base, LinkOption.NOFOLLOW_LINKS) ? base : null;
        try {
            for (Path segment : relative) {
                if (segment.toString().isEmpty()) {
                    continue;
                }
                current = current.resolve(segment);
                if (Files.isSymbolicLink(current)) {
                    throw new IllegalArgumentException("Path escapes base directory via symbolic link");
                }
                if (Files.exists(current, LinkOption.NOFOLLOW_LINKS)) {
                    BasicFileAttributes attrs = Files.readAttributes(
                            current, BasicFileAttributes.class, LinkOption.NOFOLLOW_LINKS);
                    if (attrs.isSymbolicLink() || attrs.isOther()) {
                        throw new IllegalArgumentException("Path escapes base directory via symbolic link");
                    }
                    deepestExisting = current;
                }
            }
            if (deepestExisting != null && Files.exists(base)) {
                // 对磁盘上已存在的最深祖先核验真实路径包含关系，防止挂载点或链接绕过词法前缀检查。
                Path realBase = base.toRealPath();
                Path realTarget = deepestExisting.toRealPath();
                if (!realTarget.startsWith(realBase)) {
                    throw new IllegalArgumentException("Path escapes base directory via symbolic link");
                }
            }
        } catch (IOException exception) {
            throw new IllegalArgumentException("Failed to verify path safety", exception);
        }
    }
}
