package com.omninest.modules.reader.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.modules.reader.service.ReaderComicArchiveParser.ImageEntry;
import com.omninest.modules.reader.service.model.ReaderCoverDraft;
import com.omninest.modules.reader.service.model.ReaderExtractedMetadata;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.Set;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.apache.commons.compress.archivers.sevenz.SevenZArchiveEntry;
import org.apache.commons.compress.archivers.sevenz.SevenZFile;
import org.springframework.stereotype.Service;

/**
 * 纯 JVM 7-Zip（`.cb7`）漫画归档支持服务。
 *
 * <p>基于 Apache Commons Compress + Tukaani XZ（纯 Java，零 JNI / 零外部进程），
 * 复用 {@link ReaderArchiveSafetyPolicy} 实施单包体积、条目数上限、单图上限与解压总量守卫。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class ReaderCb7ArchiveSupport {

    private static final byte[] SEVEN_Z_MAGIC = new byte[]{0x37, 0x7A, (byte) 0xBC, (byte) 0xAF, 0x27, 0x1C};
    private static final long MAX_PAGE_IMAGE_SIZE = 20L * 1024 * 1024;
    private static final long MAX_TOTAL_UNCOMPRESSED_BYTES = 1024L * 1024 * 1024;
    private static final int MAX_ENTRIES = 5000;
    private static final int IMAGE_HEADER_BYTES = 64 * 1024;
    private static final int MAX_COMIC_INFO_BYTES = 128 * 1024;
    private static final Set<String> IMAGE_EXTENSIONS = Set.of(
            ".jpg", ".jpeg", ".png", ".gif", ".webp", ".bmp", ".tiff", ".tif", ".avif"
    );
    private static final Set<String> SYSTEM_PREFIXES = Set.of(
            "__macosx/", ".ds_store", "thumbs.db", "desktop.ini"
    );

    private final ReaderArchiveSafetyPolicy archiveSafetyPolicy;

    /**
     * 通过文件头 6 字节魔数判断本地暂存文件是否为 7-Zip 归档。
     */
    public static boolean isSevenZipFile(Path path) {
        if (path == null || !Files.isRegularFile(path)) {
            return false;
        }
        try (InputStream in = Files.newInputStream(path)) {
            byte[] head = in.readNBytes(SEVEN_Z_MAGIC.length);
            if (head.length < SEVEN_Z_MAGIC.length) {
                return false;
            }
            for (int i = 0; i < SEVEN_Z_MAGIC.length; i++) {
                if (head[i] != SEVEN_Z_MAGIC[i]) {
                    return false;
                }
            }
            return true;
        } catch (IOException ignored) {
            return false;
        }
    }

    // 7-Zip 默认 LZMA2 压缩字典（8~64MB）解压需数十 MB 内存；上限设 128 MiB 兼顾常规压缩包并防 GB 级 OOM。
    private static final int SEVEN_Z_MAX_MEMORY_KIB = 128 * 1024;

    /**
     * 单次扫描 `.cb7` 的全部结果（图片条目、可选 ComicInfo.xml 与首张封面）。
     */
    public record Cb7ScanResult(
            List<ImageEntry> images,
            ReaderExtractedMetadata comicInfo,
            ReaderCoverDraft cover
    ) {
    }

    /**
     * 单遍扫描 `.cb7`：同时提取自然序图片清单、`ComicInfo.xml` 与封面，避免实心压缩包重复解压三遍。
     */
    public Cb7ScanResult scanArchive(Path archivePath, long sizeBytes) {
        archiveSafetyPolicy.validateArchiveSize(sizeBytes);
        List<ImageEntry> images = new ArrayList<>();
        Set<String> seenPaths = new HashSet<>();
        long totalDeclaredBytes = 0L;
        int entryCount = 0;
        ReaderExtractedMetadata comicInfo = null;
        String pendingFirstImageName = null;
        byte[] firstImageBytes = null;

        try (SevenZFile sevenZ = openSafeSevenZ(archivePath)) {
            SevenZArchiveEntry entry;
            while ((entry = sevenZ.getNextEntry()) != null) {
                entryCount++;
                if (entryCount > MAX_ENTRIES) {
                    throw new BusinessException(ErrorCode.PARAM_ERROR, "压缩包条目数超过安全上限");
                }
                if (entry.isDirectory() || entry.getName() == null) {
                    continue;
                }
                String name = normalizeSafeEntryName(entry.getName());
                if (!seenPaths.add(name.toLowerCase(Locale.ROOT))) {
                    throw new BusinessException(ErrorCode.PARAM_ERROR, "压缩包存在重复条目路径");
                }
                long declaredSize = Math.max(0L, entry.getSize());
                totalDeclaredBytes += declaredSize;
                if (totalDeclaredBytes > MAX_TOTAL_UNCOMPRESSED_BYTES) {
                    throw new BusinessException(ErrorCode.PARAM_ERROR, "压缩包解压总大小超出安全上限");
                }

                String lower = name.toLowerCase(Locale.ROOT);
                int slash = lower.lastIndexOf('/');
                String base = slash < 0 ? lower : lower.substring(slash + 1);
                if (comicInfo == null && "comicinfo.xml".equals(base)) {
                    byte[] xmlBytes = readAllBounded(sevenZ, MAX_COMIC_INFO_BYTES);
                    try {
                        comicInfo = ReaderMetadataSanitizer.parseComicInfoXml(
                                new String(xmlBytes, StandardCharsets.UTF_8));
                    } catch (RuntimeException ignored) {
                        // ComicInfo.xml 格式异常不影响漫画页面解析
                    }
                    continue;
                }
                if (isSystemFile(lower) || !isImageFile(lower)) {
                    continue;
                }
                if (declaredSize > MAX_PAGE_IMAGE_SIZE) {
                    throw new BusinessException(ErrorCode.PARAM_ERROR, "漫画单页图片超出大小上限");
                }
                if (pendingFirstImageName == null
                        || ReaderComicArchiveParser.naturalCompare(name, pendingFirstImageName) < 0) {
                    byte[] fullBytes = readAllBounded(sevenZ, (int) MAX_PAGE_IMAGE_SIZE);
                    int[] dims = fullBytes.length > 24
                            ? ComicPageAssetService.readImageDimensions(fullBytes)
                            : new int[]{0, 0};
                    images.add(new ImageEntry(name, Math.max(declaredSize, fullBytes.length), entryCount - 1, dims[0], dims[1]));
                    pendingFirstImageName = name;
                    firstImageBytes = fullBytes;
                } else {
                    byte[] header = new byte[IMAGE_HEADER_BYTES];
                    int read = readBoundedHeader(sevenZ, header);
                    int[] dims = read > 24 ? ComicPageAssetService.readImageDimensions(header) : new int[]{0, 0};
                    images.add(new ImageEntry(name, Math.max(declaredSize, read), entryCount - 1, dims[0], dims[1]));
                }
            }
        } catch (BusinessException exception) {
            throw exception;
        } catch (IOException exception) {
            log.warn("CB7 归档扫描失败: errorType={}", exception.getClass().getSimpleName());
            throw new BusinessException(ErrorCode.FILE_UPLOAD_FAILED, "CB7 漫画压缩包读取失败");
        }
        images.sort((a, b) -> ReaderComicArchiveParser.naturalCompare(a.name(), b.name()));
        ReaderCoverDraft cover = null;
        if (firstImageBytes != null && firstImageBytes.length > 0 && pendingFirstImageName != null) {
            cover = new ReaderCoverDraft(
                    firstImageBytes,
                    ComicPageAssetService.detectMimeType(pendingFirstImageName),
                    pendingFirstImageName);
        }
        return new Cb7ScanResult(images, comicInfo, cover);
    }

    /**
     * 扫描 `.cb7` 中所有可阅读图片条目并按自然序排列。
     */
    public List<ImageEntry> parseEntries(Path archivePath, long sizeBytes) {
        return scanArchive(archivePath, sizeBytes).images();
    }

    /**
     * 从 `.cb7` 提取指定图片条目作为封面。
     */
    public ReaderCoverDraft extractCover(Path archivePath, ImageEntry coverEntry) {
        if (coverEntry == null) {
            return null;
        }
        try {
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            streamEntry(archivePath, coverEntry.name(), out, MAX_PAGE_IMAGE_SIZE);
            byte[] bytes = out.toByteArray();
            if (bytes.length == 0) {
                return null;
            }
            return new ReaderCoverDraft(bytes, ComicPageAssetService.detectMimeType(coverEntry.name()), coverEntry.name());
        } catch (RuntimeException | IOException exception) {
            log.warn("CB7 封面提取失败: errorType={}", exception.getClass().getSimpleName());
            return null;
        }
    }

    /**
     * 提取 `.cb7` 内可选的 `ComicInfo.xml` 元数据。
     */
    public ReaderExtractedMetadata extractComicInfo(Path archivePath) {
        try (SevenZFile sevenZ = openSafeSevenZ(archivePath)) {
            SevenZArchiveEntry entry;
            int inspected = 0;
            long totalDeclaredBytes = 0L;
            while ((entry = sevenZ.getNextEntry()) != null && inspected < MAX_ENTRIES) {
                inspected++;
                if (entry.isDirectory() || entry.getName() == null) {
                    continue;
                }
                totalDeclaredBytes += Math.max(0L, entry.getSize());
                if (totalDeclaredBytes > MAX_TOTAL_UNCOMPRESSED_BYTES) {
                    throw new BusinessException(ErrorCode.PARAM_ERROR, "压缩包解压总大小超出安全上限");
                }
                String name = normalizeSafeEntryName(entry.getName());
                int slash = name.lastIndexOf('/');
                String base = slash < 0 ? name : name.substring(slash + 1);
                if (!"comicinfo.xml".equalsIgnoreCase(base)) {
                    continue;
                }
                byte[] bytes = readAllBounded(sevenZ, MAX_COMIC_INFO_BYTES);
                return ReaderMetadataSanitizer.parseComicInfoXml(new String(bytes, StandardCharsets.UTF_8));
            }
        } catch (IOException | RuntimeException exception) {
            log.debug("CB7 ComicInfo.xml 提取失败: err={}", exception.getMessage());
        }
        return null;
    }

    /**
     * 按条目路径流式输出单页图片到目标输出流。
     */
    public void streamEntry(Path archivePath, String targetEntryPath, OutputStream outputStream, long maxBytes)
            throws IOException {
        String normalizedTarget = normalizeSafeEntryName(targetEntryPath);
        try (SevenZFile sevenZ = openSafeSevenZ(archivePath)) {
            SevenZArchiveEntry entry;
            int inspected = 0;
            long totalDeclaredBytes = 0L;
            while ((entry = sevenZ.getNextEntry()) != null && inspected < MAX_ENTRIES) {
                inspected++;
                if (entry.isDirectory() || entry.getName() == null) {
                    continue;
                }
                totalDeclaredBytes += Math.max(0L, entry.getSize());
                if (totalDeclaredBytes > MAX_TOTAL_UNCOMPRESSED_BYTES) {
                    throw new BusinessException(ErrorCode.PARAM_ERROR, "压缩包解压总大小超出安全上限");
                }
                String current = normalizeSafeEntryName(entry.getName());
                if (!current.equals(normalizedTarget) && !current.equalsIgnoreCase(normalizedTarget)) {
                    continue;
                }
                byte[] buffer = new byte[8192];
                long total = 0L;
                int read;
                while ((read = sevenZ.read(buffer)) != -1) {
                    total += read;
                    if (total > maxBytes) {
                        throw new BusinessException(ErrorCode.PARAM_ERROR, "图片过大");
                    }
                    outputStream.write(buffer, 0, read);
                }
                return;
            }
        }
        throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "CB7 漫画页面来源条目不存在");
    }

    private static SevenZFile openSafeSevenZ(Path archivePath) throws IOException {
        return SevenZFile.builder()
                .setPath(archivePath)
                .setMaxMemoryLimitKiB(SEVEN_Z_MAX_MEMORY_KIB)
                .get();
    }

    /**
     * 规范化并校验归档条目路径：拦截 Zip-Slip（..）、绝对路径、空字节与 Windows 盘符前缀。
     */
    static String normalizeSafeEntryName(String rawName) {
        if (rawName == null || rawName.isBlank() || rawName.indexOf('\0') >= 0) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "压缩包包含非法条目路径");
        }
        String normalized = rawName.replace('\\', '/').trim();
        while (normalized.startsWith("./")) {
            normalized = normalized.substring(2);
        }
        if (normalized.isEmpty() || normalized.startsWith("/") || normalized.matches("^[A-Za-z]:.*")) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "压缩包包含非法绝对路径条目");
        }
        for (String segment : normalized.split("/")) {
            if ("..".equals(segment)) {
                throw new BusinessException(ErrorCode.PARAM_ERROR, "压缩包包含非法穿越路径条目");
            }
        }
        return normalized;
    }

    private static int readBoundedHeader(SevenZFile sevenZ, byte[] header) throws IOException {
        int total = 0;
        while (total < header.length) {
            int n = sevenZ.read(header, total, header.length - total);
            if (n == -1) {
                break;
            }
            total += n;
        }
        return total;
    }

    private static byte[] readAllBounded(SevenZFile sevenZ, int maxBytes) throws IOException {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        byte[] buf = new byte[4096];
        int total = 0;
        int n;
        while ((n = sevenZ.read(buf)) != -1) {
            if (total + n > maxBytes) {
                out.write(buf, 0, maxBytes - total);
                break;
            }
            out.write(buf, 0, n);
            total += n;
        }
        return out.toByteArray();
    }

    private static boolean isImageFile(String lower) {
        for (String ext : IMAGE_EXTENSIONS) {
            if (lower.endsWith(ext)) {
                return true;
            }
        }
        return false;
    }

    private static boolean isSystemFile(String lower) {
        for (String prefix : SYSTEM_PREFIXES) {
            if (lower.startsWith(prefix) || lower.contains("/" + prefix)) {
                return true;
            }
        }
        return false;
    }
}
