package com.omninest.modules.photos.service;

import com.omninest.common.error.BusinessException;
import com.omninest.common.processing.TempStagingPort;
import com.omninest.modules.file.service.DerivedAssetStorageService;
import com.omninest.modules.file.service.FileLifecycleGuard;
import com.omninest.modules.media.domain.AssetType;
import com.omninest.modules.media.domain.ResourceType;
import com.omninest.modules.video.service.WebpThumbnailEncoder;
import java.awt.Color;
import java.awt.Graphics2D;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Iterator;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.Semaphore;
import javax.imageio.ImageIO;
import javax.imageio.ImageReadParam;
import javax.imageio.ImageReader;
import javax.imageio.stream.ImageInputStream;
import lombok.extern.slf4j.Slf4j;
import net.coobird.thumbnailator.Thumbnails;
import net.coobird.thumbnailator.util.exif.ExifFilterUtils;
import net.coobird.thumbnailator.util.exif.ExifUtils;
import net.coobird.thumbnailator.util.exif.Orientation;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

/**
 * 图片缩略图生成服务。
 *
 * <p>使用 Thumbnailator 将原始图片缩放为 1024×1024 以内，并通过 {@link DerivedAssetStorageService}
 * 持久化到对象存储。当隔离的 FFmpeg {@code libwebp} 编码器可用时输出 {@code thumb.webp}，
 * 避免在 JVM 内加载原生 JNI libwebp 库；不可用或编码失败时自动回退到 JPEG。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Service
public class PhotoThumbnailService {

    private final DerivedAssetStorageService derivedAssetStorageService;
    private final FileLifecycleGuard fileLifecycleGuard;
    private final PhotoSourceFileService sourceFileService;
    private final PhotoInputGuard inputGuard;
    private final TempStagingPort tempStagingPort;
    private final WebpThumbnailEncoder webpThumbnailEncoder;

    // 限制大图解码并发：避免多张 50-100MP 高像素图同时在堆内展开触发 Worker OOM。
    private static final Semaphore DECODE_SEMAPHORE = new Semaphore(2);
    // 1024 长边在高 DPI 屏幕的网格/列表场景达到视网膜级清晰度。
    private static final int MAX_THUMBNAIL_WIDTH = 1024;
    private static final int MAX_THUMBNAIL_HEIGHT = 1024;
    private static final int SUBSAMPLE_TARGET_EDGE_PX = MAX_THUMBNAIL_WIDTH * 2;
    private static final double JPEG_QUALITY = 0.82;
    private static final int WEBP_QUALITY = 82;
    private static final int GRID_THUMB_MAX_EDGE_PX = 360;
    private static final double GRID_THUMB_JPEG_QUALITY = 0.78;

    private static final String WEBP_MIME_TYPE = "image/webp";
    private static final String WEBP_FILE_NAME = "thumb.webp";
    private static final String JPEG_MIME_TYPE = "image/jpeg";
    private static final String JPEG_FILE_NAME = "thumb.jpg";
    /** 照片墙网格专用 360px 轻量微缩图文件名（由 Worker 同步双产，历史存量由 {@link PhotoGridThumbnailService} 按需兜底）。 */
    public static final String GRID_THUMB_FILE_NAME = "grid-thumb-360.jpg";

    /**
     * 兼容不启用 FFmpeg WebP 编码器的单元测试构造函数。
     */
    PhotoThumbnailService(
            DerivedAssetStorageService derivedAssetStorageService,
            FileLifecycleGuard fileLifecycleGuard,
            PhotoSourceFileService sourceFileService,
            PhotoInputGuard inputGuard,
            TempStagingPort tempStagingPort
    ) {
        this(derivedAssetStorageService, fileLifecycleGuard, sourceFileService, inputGuard, tempStagingPort, null);
    }

    @Autowired
    public PhotoThumbnailService(
            DerivedAssetStorageService derivedAssetStorageService,
            FileLifecycleGuard fileLifecycleGuard,
            PhotoSourceFileService sourceFileService,
            PhotoInputGuard inputGuard,
            TempStagingPort tempStagingPort,
            WebpThumbnailEncoder webpThumbnailEncoder
    ) {
        this.derivedAssetStorageService = derivedAssetStorageService;
        this.fileLifecycleGuard = fileLifecycleGuard;
        this.sourceFileService = sourceFileService;
        this.inputGuard = inputGuard;
        this.tempStagingPort = tempStagingPort;
        this.webpThumbnailEncoder = webpThumbnailEncoder;
    }

    /**
     * 检查指定源照片的缩略图元数据和物理对象是否可用（同时兼容 .webp 与历史/降级 .jpg）。
     *
     * @param ownerUserId 所有者用户 ID
     * @param fileNodeId 源照片文件节点 ID
     * @return 缩略图可用时返回 true
     */
    public boolean hasStoredThumbnail(UUID ownerUserId, UUID fileNodeId) {
        for (String fileName : candidateFileNames()) {
            if (derivedAssetStorageService.isAvailable(
                    ownerUserId,
                    ResourceType.PHOTO_ITEM.getValue(),
                    fileNodeId,
                    AssetType.POSTER.getValue(),
                    fileName
            )) {
                return true;
            }
        }
        return false;
    }

    /**
     * 查询已存在缩略图的派生文件节点 ID，供调用方在不重新生成的情况下回填封面引用。
     *
     * @param ownerUserId 所有者用户 ID
     * @param fileNodeId 源照片文件节点 ID
     * @return 缩略图派生文件节点 ID；不可用时返回空
     */
    public Optional<UUID> findStoredThumbnailFileNodeId(UUID ownerUserId, UUID fileNodeId) {
        for (String fileName : candidateFileNames()) {
            Optional<UUID> found = derivedAssetStorageService.findStoredFileNodeId(
                    ownerUserId,
                    ResourceType.PHOTO_ITEM.getValue(),
                    fileNodeId,
                    AssetType.POSTER.getValue(),
                    fileName
            );
            if (found.isPresent()) {
                return found;
            }
        }
        return Optional.empty();
    }

    /**
     * 仅按数据库登记记录查询缩略图文件节点，不触发对象存储 HEAD 远程 IO，适合在事务内调用。
     */
    public Optional<UUID> findRegisteredThumbnailFileNodeId(UUID ownerUserId, UUID fileNodeId) {
        for (String fileName : candidateFileNames()) {
            Optional<UUID> found = derivedAssetStorageService.findRegisteredFileNodeId(
                    ownerUserId,
                    ResourceType.PHOTO_ITEM.getValue(),
                    fileNodeId,
                    AssetType.POSTER.getValue(),
                    fileName
            );
            if (found.isPresent()) {
                return found;
            }
        }
        return Optional.empty();
    }

    /**
     * 仅按数据库登记记录收集源照片下全部候选格式的缩略图节点 ID（供彻底删除回收，避免 .jpg/.webp 双残留）。
     */
    public List<UUID> findAllRegisteredThumbnailFileNodeIds(UUID ownerUserId, UUID fileNodeId) {
        List<UUID> ids = new ArrayList<>(3);
        for (String fileName : candidateFileNames()) {
            derivedAssetStorageService.findRegisteredFileNodeId(
                    ownerUserId,
                    ResourceType.PHOTO_ITEM.getValue(),
                    fileNodeId,
                    AssetType.POSTER.getValue(),
                    fileName
            ).ifPresent(ids::add);
        }
        derivedAssetStorageService.findRegisteredFileNodeId(
                ownerUserId,
                ResourceType.PHOTO_ITEM.getValue(),
                fileNodeId,
                AssetType.POSTER.getValue(),
                GRID_THUMB_FILE_NAME
        ).ifPresent(ids::add);
        return ids;
    }

    private List<String> candidateFileNames() {
        String preferred = preferredFileName();
        String fallback = WEBP_FILE_NAME.equals(preferred)
                ? JPEG_FILE_NAME
                : WEBP_FILE_NAME;
        return List.of(preferred, fallback);
    }

    /**
     * 从图片输入流生成缩略图并存储到对象存储。
     *
     * @param ownerUserId 所有者用户 ID
     * @param fileNodeId  关联的文件节点 ID
     * @param imageStream 图片输入流
     * @param fileName    原始文件名
     * @return 缩略图的 FileNode UUID，失败时返回 null
     */
    public UUID generateAndStore(UUID ownerUserId, UUID fileNodeId, InputStream imageStream, String fileName) {
        try (PhotoSourceFileService.StagedPhotoFile source = sourceFileService.stageInput(
                imageStream,
                fileName,
                null
        )) {
            return generateAndStoreFile(ownerUserId, fileNodeId, source.path(), source.fileName());
        } catch (BusinessException ex) {
            log.warn("缩略图输入暂存失败: fileNodeId={}, error={}", fileNodeId, ex.getMessage());
            return null;
        } catch (Exception ex) {
            log.warn("缩略图生成失败: fileNodeId={}", fileNodeId, ex);
            return null;
        }
    }

    /**
     * 从本地照片文件生成缩略图并存储到对象存储。
     *
     * @param ownerUserId 所有者用户 ID
     * @param fileNodeId 关联的文件节点 ID
     * @param sourceFile 本地照片文件
     * @param fileName 原始文件名
     * @return 缩略图的 FileNode UUID，失败时返回 null
     */
    public UUID generateAndStoreFile(UUID ownerUserId, UUID fileNodeId, Path sourceFile, String fileName) {
        Path intermediatePng = null;
        Path outputFile = null;
        try {
            if (!fileLifecycleGuard.isOwnedProcessable(ownerUserId, fileNodeId)) {
                log.info("源文件已删除或正在永久删除，跳过缩略图生成: fileNodeId={}", fileNodeId);
                return null;
            }
            PhotoInputGuard.ImageDimensions dims = inputGuard.inspectForDecode(sourceFile, fileName);

            String targetFileName = JPEG_FILE_NAME;
            String targetMimeType = JPEG_MIME_TYPE;
            boolean permitAcquired = false;
            try {
                DECODE_SEMAPHORE.acquire();
                permitAcquired = true;
                BufferedImage preSampled = readSubsampledIfLarge(sourceFile, dims);
                if (isWebpEnabled()) {
                    intermediatePng = createOutputPath("png");
                    if (preSampled != null) {
                        Thumbnails.of(preSampled)
                                .size(MAX_THUMBNAIL_WIDTH, MAX_THUMBNAIL_HEIGHT)
                                .keepAspectRatio(true)
                                .outputFormat("png")
                                .toFile(intermediatePng.toFile());
                    } else {
                        Thumbnails.of(sourceFile.toFile())
                                .size(MAX_THUMBNAIL_WIDTH, MAX_THUMBNAIL_HEIGHT)
                                .keepAspectRatio(true)
                                .outputFormat("png")
                                .toFile(intermediatePng.toFile());
                    }
                    Path webpOutput = createOutputPath("webp");
                    if (webpThumbnailEncoder.encode(intermediatePng, webpOutput, WEBP_QUALITY)) {
                        outputFile = webpOutput;
                        targetFileName = WEBP_FILE_NAME;
                        targetMimeType = WEBP_MIME_TYPE;
                    } else {
                        deleteQuietly(webpOutput);
                        log.debug("WebP 子进程编码失败，自动回退 JPEG 缩略图: fileNodeId={}", fileNodeId);
                        outputFile = createOutputPath("jpg");
                        Thumbnails.of(intermediatePng.toFile())
                                .scale(1.0)
                                .outputFormat("jpg")
                                .outputQuality(JPEG_QUALITY)
                                .toFile(outputFile.toFile());
                    }
                } else {
                    outputFile = createOutputPath("jpg");
                    if (preSampled != null) {
                        Thumbnails.of(preSampled)
                                .size(MAX_THUMBNAIL_WIDTH, MAX_THUMBNAIL_HEIGHT)
                                .keepAspectRatio(true)
                                .outputFormat("jpg")
                                .outputQuality(JPEG_QUALITY)
                                .toFile(outputFile.toFile());
                    } else {
                        Thumbnails.of(sourceFile.toFile())
                                .size(MAX_THUMBNAIL_WIDTH, MAX_THUMBNAIL_HEIGHT)
                                .keepAspectRatio(true)
                                .outputFormat("jpg")
                                .outputQuality(JPEG_QUALITY)
                                .toFile(outputFile.toFile());
                    }
                }
            } catch (InterruptedException interrupted) {
                Thread.currentThread().interrupt();
                log.warn("缩略图解码等待信号量被中断: fileNodeId={}", fileNodeId);
                return null;
            } finally {
                if (permitAcquired) {
                    DECODE_SEMAPHORE.release();
                }
            }

            if (!fileLifecycleGuard.isOwnedProcessable(ownerUserId, fileNodeId)) {
                log.info("源文件在缩略图生成期间进入永久删除流程，放弃写入: fileNodeId={}", fileNodeId);
                return null;
            }
            UUID storedCoverId = derivedAssetStorageService.store(
                    ownerUserId,
                    ResourceType.PHOTO_ITEM.getValue(),
                    fileNodeId,
                    AssetType.POSTER.getValue(),
                    targetFileName,
                    targetMimeType,
                    outputFile
            );
            if (storedCoverId != null) {
                Path gridSource = intermediatePng != null ? intermediatePng : outputFile;
                generateAndStoreGridThumbnailBestEffort(ownerUserId, fileNodeId, gridSource);
            }
            return storedCoverId;
        } catch (BusinessException ex) {
            log.warn("缩略图输入校验失败: fileNodeId={}, error={}", fileNodeId, ex.getMessage());
            return null;
        } catch (Exception ex) {
            log.warn("Thumbnailator 处理失败: fileNodeId={}", fileNodeId, ex);
            return null;
        } finally {
            deleteQuietly(intermediatePng);
            deleteQuietly(outputFile);
        }
    }

    private boolean isWebpEnabled() {
        return webpThumbnailEncoder != null && webpThumbnailEncoder.isAvailable();
    }

    /**
     * 在 Worker 生成 1024px 缩略图的同时，利用已转正且缩放后的中间图顺带产出 360px 网格微缩图；
     * 属于最佳努力加速项，失败不影响主缩略图流程，小图（长边 ≤ 360px）不重复存储。
     */
    private void generateAndStoreGridThumbnailBestEffort(
            UUID ownerUserId,
            UUID fileNodeId,
            Path alreadyRotatedCoverFile
    ) {
        if (alreadyRotatedCoverFile == null || !Files.exists(alreadyRotatedCoverFile)) {
            return;
        }
        try {
            if (!fileLifecycleGuard.isOwnedProcessable(ownerUserId, fileNodeId)) {
                return;
            }
            BufferedImage decoded = ImageIO.read(alreadyRotatedCoverFile.toFile());
            if (decoded == null
                    || (decoded.getWidth() <= GRID_THUMB_MAX_EDGE_PX
                    && decoded.getHeight() <= GRID_THUMB_MAX_EDGE_PX)) {
                return;
            }
            BufferedImage opaque = toOpaqueRgb(decoded);
            ByteArrayOutputStream jpegOut = new ByteArrayOutputStream(16 * 1024);
            Thumbnails.of(opaque)
                    .size(GRID_THUMB_MAX_EDGE_PX, GRID_THUMB_MAX_EDGE_PX)
                    .keepAspectRatio(true)
                    .outputFormat("jpg")
                    .outputQuality(GRID_THUMB_JPEG_QUALITY)
                    .toOutputStream(jpegOut);
            byte[] jpegBytes = jpegOut.toByteArray();
            if (jpegBytes.length == 0 || !fileLifecycleGuard.isOwnedProcessable(ownerUserId, fileNodeId)) {
                return;
            }
            derivedAssetStorageService.store(
                    ownerUserId,
                    ResourceType.PHOTO_ITEM.getValue(),
                    fileNodeId,
                    AssetType.POSTER.getValue(),
                    GRID_THUMB_FILE_NAME,
                    JPEG_MIME_TYPE,
                    new ByteArrayInputStream(jpegBytes)
            );
        } catch (Exception ex) {
            log.debug("Worker 同步生成 360px 网格微缩图失败，留待按需兜底: fileNodeId={}, message={}",
                    fileNodeId, ex.getMessage());
        }
    }

    private static BufferedImage toOpaqueRgb(BufferedImage source) {
        if (source.getType() == BufferedImage.TYPE_INT_RGB && !source.getColorModel().hasAlpha()) {
            return source;
        }
        BufferedImage rgb = new BufferedImage(source.getWidth(), source.getHeight(), BufferedImage.TYPE_INT_RGB);
        Graphics2D g = rgb.createGraphics();
        try {
            g.setColor(Color.BLACK);
            g.fillRect(0, 0, source.getWidth(), source.getHeight());
            g.drawImage(source, 0, 0, null);
        } finally {
            g.dispose();
        }
        return rgb;
    }

    private String preferredFileName() {
        return isWebpEnabled() ? WEBP_FILE_NAME : JPEG_FILE_NAME;
    }

    /**
     * 对超大高像素原图在 ImageReader 解码期直接做子采样并显式保留 EXIF 方向，
     * 避免先在堆内展开 200-400 MiB 的全尺寸 ARGB BufferedImage。
     */
    private BufferedImage readSubsampledIfLarge(Path sourceFile, PhotoInputGuard.ImageDimensions dims)
            throws IOException {
        if (dims == null) {
            return null;
        }
        int maxEdge = Math.max(dims.width(), dims.height());
        if (maxEdge <= SUBSAMPLE_TARGET_EDGE_PX) {
            return null;
        }
        int step = Math.max(2, maxEdge / SUBSAMPLE_TARGET_EDGE_PX);
        try (ImageInputStream input = ImageIO.createImageInputStream(sourceFile.toFile())) {
            if (input == null) {
                return null;
            }
            Iterator<ImageReader> readers = ImageIO.getImageReaders(input);
            if (!readers.hasNext()) {
                return null;
            }
            ImageReader reader = readers.next();
            try {
                reader.setInput(input, true, false);
                Orientation orientation = null;
                try {
                    orientation = ExifUtils.getExifOrientation(reader, 0);
                } catch (Exception ignored) {
                    // 非 JPEG 或缺少 EXIF 元数据时按正向处理
                }
                ImageReadParam param = reader.getDefaultReadParam();
                param.setSourceSubsampling(step, step, 0, 0);
                BufferedImage sampled = reader.read(0, param);
                if (sampled != null && orientation != null && orientation != Orientation.TOP_LEFT) {
                    return ExifFilterUtils.getFilterForOrientation(orientation).apply(sampled);
                }
                return sampled;
            } finally {
                reader.dispose();
            }
        }
    }

    private Path createOutputPath(String format) throws IOException {
        Path outputFile = tempStagingPort.createTempFile(
                "photo-thumbnail", "omninest-photo-thumbnail-", "." + format);
        Files.deleteIfExists(outputFile);
        return outputFile;
    }

    private void deleteQuietly(Path file) {
        tempStagingPort.deleteQuietly(file);
    }
}
