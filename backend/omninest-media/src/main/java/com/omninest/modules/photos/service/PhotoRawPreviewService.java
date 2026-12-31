package com.omninest.modules.photos.service;

import com.omninest.common.processing.TempStagingPort;
import com.omninest.modules.file.service.DerivedAssetStorageService;
import java.awt.Color;
import java.awt.Graphics2D;
import java.awt.RenderingHints;
import java.awt.image.BufferedImage;
import java.nio.file.Path;
import java.util.UUID;
import java.util.concurrent.Semaphore;
import javax.imageio.ImageIO;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.apache.commons.imaging.ImageInfo;
import org.apache.commons.imaging.Imaging;
import org.springframework.stereotype.Service;

/**
 * RAW 图片预览服务，使用 Apache Commons Imaging 将 RAW 文件转换为 JPEG。
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class PhotoRawPreviewService {

    private final DerivedAssetStorageService derivedAssetStorageService;
    private final PhotoInputGuard inputGuard;
    private final TempStagingPort tempStagingPort;

    private static final String RESOURCE_TYPE = "PHOTO_ITEM";
    private static final String ASSET_TYPE = "RAW_PREVIEW";
    private static final int MAX_PREVIEW_EDGE = 1600;
    /** 串行化大尺寸 RAW 解码，避免并行扫描时多个 50-100MP 位图同时进堆触发 OOM。 */
    private final Semaphore decodeSlots = new Semaphore(1);

    /**
     * 创建 RAW 文件的 JPEG 预览并存储到对象存储。
     *
     * @param ownerUserId 所有者用户 ID
     * @param photoId 照片 ID
     * @param rawFile RAW 本地文件
     * @return 存储后的 FileNode ID，调用方可用于生成下载 URL
     */
    public UUID createPreview(UUID ownerUserId, UUID photoId, Path rawFile) {
        Path previewFile = null;
        boolean acquired = false;
        try {
            decodeSlots.acquire();
            acquired = true;
            ImageInfo imageInfo = Imaging.getImageInfo(rawFile.toFile());
            inputGuard.validateDimensions(imageInfo.getWidth(), imageInfo.getHeight());
            BufferedImage image = Imaging.getBufferedImage(rawFile.toFile());
            if (image == null) {
                return null;
            }
            inputGuard.validateDimensions(image.getWidth(), image.getHeight());
            BufferedImage rgbPreview = downscaleToOpaqueRgb(image);
            previewFile = tempStagingPort.createTempFile(
                    "photo-raw-preview", "omninest-photo-raw-preview-", ".jpg");
            if (!ImageIO.write(rgbPreview, "jpg", previewFile.toFile())) {
                return null;
            }
            String previewFileName = photoId + "_raw_preview.jpg";
            return derivedAssetStorageService.store(
                    ownerUserId,
                    RESOURCE_TYPE,
                    photoId,
                    ASSET_TYPE,
                    previewFileName,
                    "image/jpeg",
                    previewFile
            );
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            return null;
        } catch (Exception ex) {
            log.warn("RAW 转 JPEG 失败", ex);
            return null;
        } finally {
            if (acquired) {
                decodeSlots.release();
            }
            deleteQuietly(previewFile);
        }
    }

    private BufferedImage downscaleToOpaqueRgb(BufferedImage source) {
        int srcW = source.getWidth();
        int srcH = source.getHeight();
        int longest = Math.max(srcW, srcH);
        int targetW = srcW;
        int targetH = srcH;
        if (longest > MAX_PREVIEW_EDGE) {
            double scale = (double) MAX_PREVIEW_EDGE / longest;
            targetW = Math.max(1, (int) Math.round(srcW * scale));
            targetH = Math.max(1, (int) Math.round(srcH * scale));
        }
        if (targetW == srcW && targetH == srcH && source.getType() == BufferedImage.TYPE_INT_RGB) {
            return source;
        }
        BufferedImage rgb = new BufferedImage(targetW, targetH, BufferedImage.TYPE_INT_RGB);
        Graphics2D g = rgb.createGraphics();
        try {
            g.setColor(Color.WHITE);
            g.fillRect(0, 0, targetW, targetH);
            g.setRenderingHint(RenderingHints.KEY_INTERPOLATION, RenderingHints.VALUE_INTERPOLATION_BILINEAR);
            g.drawImage(source, 0, 0, targetW, targetH, null);
        } finally {
            g.dispose();
        }
        return rgb;
    }

    private void deleteQuietly(Path file) {
        tempStagingPort.deleteQuietly(file);
    }
}
