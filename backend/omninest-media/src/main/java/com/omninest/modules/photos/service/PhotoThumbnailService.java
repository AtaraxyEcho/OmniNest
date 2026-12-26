package com.omninest.modules.photos.service;

import com.omninest.common.error.BusinessException;
import com.omninest.common.processing.TempStagingPort;
import com.omninest.modules.file.service.DerivedAssetStorageService;
import com.omninest.modules.file.service.FileLifecycleGuard;
import com.omninest.modules.media.domain.AssetType;
import com.omninest.modules.media.domain.ResourceType;
import com.omninest.modules.video.service.WebpThumbnailEncoder;
import java.io.IOException;
import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Optional;
import java.util.UUID;
import lombok.extern.slf4j.Slf4j;
import net.coobird.thumbnailator.Thumbnails;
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

    // 1024 长边在高 DPI 屏幕的网格/列表场景达到视网膜级清晰度。
    private static final int MAX_THUMBNAIL_WIDTH = 1024;
    private static final int MAX_THUMBNAIL_HEIGHT = 1024;
    private static final double JPEG_QUALITY = 0.82;
    private static final int WEBP_QUALITY = 82;

    private static final String WEBP_MIME_TYPE = "image/webp";
    private static final String WEBP_FILE_NAME = "thumb.webp";
    private static final String JPEG_MIME_TYPE = "image/jpeg";
    private static final String JPEG_FILE_NAME = "thumb.jpg";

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
     * 检查指定源照片的缩略图元数据和物理对象是否可用。
     *
     * @param ownerUserId 所有者用户 ID
     * @param fileNodeId 源照片文件节点 ID
     * @return 缩略图可用时返回 true
     */
    public boolean hasStoredThumbnail(UUID ownerUserId, UUID fileNodeId) {
        return derivedAssetStorageService.isAvailable(
                ownerUserId,
                ResourceType.PHOTO_ITEM.getValue(),
                fileNodeId,
                AssetType.POSTER.getValue(),
                preferredFileName()
        );
    }

    /**
     * 查询已存在缩略图的派生文件节点 ID，供调用方在不重新生成的情况下回填封面引用。
     *
     * @param ownerUserId 所有者用户 ID
     * @param fileNodeId 源照片文件节点 ID
     * @return 缩略图派生文件节点 ID；不可用时返回空
     */
    public Optional<UUID> findStoredThumbnailFileNodeId(UUID ownerUserId, UUID fileNodeId) {
        return derivedAssetStorageService.findStoredFileNodeId(
                ownerUserId,
                ResourceType.PHOTO_ITEM.getValue(),
                fileNodeId,
                AssetType.POSTER.getValue(),
                preferredFileName()
        );
    }

    /**
     * 仅按数据库登记记录查询缩略图文件节点，不触发对象存储 HEAD 远程 IO，适合在事务内调用。
     */
    public Optional<UUID> findRegisteredThumbnailFileNodeId(UUID ownerUserId, UUID fileNodeId) {
        return derivedAssetStorageService.findRegisteredFileNodeId(
                ownerUserId,
                ResourceType.PHOTO_ITEM.getValue(),
                fileNodeId,
                AssetType.POSTER.getValue(),
                preferredFileName()
        );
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
            inputGuard.inspectForDecode(sourceFile, fileName);

            String targetFileName = JPEG_FILE_NAME;
            String targetMimeType = JPEG_MIME_TYPE;
            if (isWebpEnabled()) {
                intermediatePng = createOutputPath("png");
                Thumbnails.of(sourceFile.toFile())
                        .size(MAX_THUMBNAIL_WIDTH, MAX_THUMBNAIL_HEIGHT)
                        .keepAspectRatio(true)
                        .outputFormat("png")
                        .toFile(intermediatePng.toFile());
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
                Thumbnails.of(sourceFile.toFile())
                        .size(MAX_THUMBNAIL_WIDTH, MAX_THUMBNAIL_HEIGHT)
                        .keepAspectRatio(true)
                        .outputFormat("jpg")
                        .outputQuality(JPEG_QUALITY)
                        .toFile(outputFile.toFile());
            }

            if (!fileLifecycleGuard.isOwnedProcessable(ownerUserId, fileNodeId)) {
                log.info("源文件在缩略图生成期间进入永久删除流程，放弃写入: fileNodeId={}", fileNodeId);
                return null;
            }
            return derivedAssetStorageService.store(
                    ownerUserId,
                    ResourceType.PHOTO_ITEM.getValue(),
                    fileNodeId,
                    AssetType.POSTER.getValue(),
                    targetFileName,
                    targetMimeType,
                    outputFile
            );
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

    private String preferredFileName() {
        return isWebpEnabled() ? WEBP_FILE_NAME : JPEG_FILE_NAME;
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
