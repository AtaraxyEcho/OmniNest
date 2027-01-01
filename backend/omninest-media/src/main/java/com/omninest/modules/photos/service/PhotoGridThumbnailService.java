package com.omninest.modules.photos.service;

import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.modules.file.dto.FileContentStream;
import com.omninest.modules.file.dto.FileDescriptor;
import com.omninest.modules.file.service.DerivedAssetStorageService;
import com.omninest.modules.file.service.FileLifecycleGuard;
import com.omninest.modules.file.service.FileMetadataQueryService;
import com.omninest.modules.file.service.FileQueryService;
import com.omninest.modules.media.domain.AssetType;
import com.omninest.modules.media.domain.ResourceType;
import com.omninest.modules.photos.domain.PhotoItem;
import com.omninest.modules.photos.repository.PhotoItemRepository;
import java.awt.Color;
import java.awt.Graphics2D;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.time.Duration;
import java.util.Collections;
import java.util.Iterator;
import java.util.LinkedHashMap;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.Semaphore;
import java.util.concurrent.TimeUnit;
import javax.imageio.ImageIO;
import javax.imageio.ImageReader;
import javax.imageio.stream.ImageInputStream;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import net.coobird.thumbnailator.Thumbnails;
import org.springframework.stereotype.Service;

/**
 * 照片墙网格专用 360px 轻量微缩图按需派生与流式读取服务。
 *
 * <p>对齐 Immich / Apple Photos / Ente Photos 双档缩略图架构：网格滚动只拉取 360px JPEG
 * （约 10–18 KB，客户端 libjpeg-turbo 解码耗时 &lt; 0.4ms），查看器保留 1024px 预览与原图；
 * 首次请求时从已生成的 1024px 缩略图或安全栅格原图按需派生并持久化到派生资产存储，
 * 后续命中进程内缓存直接流式返回并配合强 ETag + immutable 长期缓存。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class PhotoGridThumbnailService {

    static final int GRID_THUMB_MAX_EDGE_PX = 360;
    private static final double JPEG_QUALITY = 0.78;
    private static final String OUTPUT_MIME_TYPE = "image/jpeg";
    private static final long MAX_DERIVATION_SOURCE_BYTES = 15L * 1024 * 1024;
    private static final long MAX_SOURCE_PIXELS = 25_000_000L;
    private static final int MAX_CONCURRENT_DERIVATIONS = 4;
    private static final long IN_FLIGHT_WAIT_SECONDS = 15L;
    private static final int BUFFER_SIZE = 16 * 1024;
    private static final int RESOLVED_CACHE_MAX_ENTRIES = 8192;
    private static final Duration RESOLVED_CACHE_TTL = Duration.ofMinutes(15);

    private static final Set<String> SAFE_INLINE_IMAGE_MIME_TYPES = Set.of(
            "image/jpeg",
            "image/jpg",
            "image/png",
            "image/webp",
            "image/gif",
            "image/bmp",
            "image/avif"
    );

    private final PhotoItemRepository photoItemRepository;
    private final DerivedAssetStorageService derivedAssetStorageService;
    private final FileQueryService fileQueryService;
    private final FileMetadataQueryService fileMetadataQueryService;
    private final FileLifecycleGuard fileLifecycleGuard;

    private final Map<UUID, CachedEntry> resolvedCache = Collections.synchronizedMap(
            new LinkedHashMap<>(256, 0.75f, true) {
                @Override
                protected boolean removeEldestEntry(Map.Entry<UUID, CachedEntry> eldest) {
                    return size() > RESOLVED_CACHE_MAX_ENTRIES;
                }
            }
    );
    private final ConcurrentHashMap<UUID, CompletableFuture<DerivationOutcome>> inFlight = new ConcurrentHashMap<>();
    private final Semaphore derivationPermits = new Semaphore(MAX_CONCURRENT_DERIVATIONS);

    private record ImageDimensions(long width, long height) {
    }

    public enum Freshness {
        DERIVED,
        STABLE_FALLBACK,
        RETRY_SOON
    }

    public record GridThumbnailStream(
            UUID ownerUserId,
            UUID fileId,
            String contentType,
            long sizeBytes,
            Freshness freshness
    ) {
    }

    private record DerivationOutcome(UUID fileId, Freshness freshness) {
    }

    private record CachedEntry(UUID fileId, Freshness freshness, long expireAtMillis) {
        private boolean expired() {
            return System.currentTimeMillis() >= expireAtMillis;
        }
    }

    /**
     * 校验归属并准备照片墙 360px 网格微缩图描述符；尚未派生时按需派生，
     * 并发满载或源图不受理时优雅回退至现有 1024px 封面图。
     */
    public GridThumbnailStream prepareGridThumbnail(UUID ownerUserId, UUID photoId) {
        PhotoItem photo = photoItemRepository.findByOwnerUserIdAndId(ownerUserId, photoId)
                .orElseThrow(() -> new BusinessException(ErrorCode.MEDIA_NOT_FOUND, "照片不存在"));
        UUID keyFileNodeId = photo.activeOrSourceFileId();
        UUID fallbackSourceFileId = photo.getCoverFileId() != null ? photo.getCoverFileId() : keyFileNodeId;
        if (fallbackSourceFileId == null) {
            throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "照片缩略图不存在");
        }

        DerivationOutcome outcome = resolveOrDerive(ownerUserId, keyFileNodeId, fallbackSourceFileId);
        UUID targetFileId = outcome.fileId() != null ? outcome.fileId() : fallbackSourceFileId;
        Freshness freshness = outcome.fileId() != null ? outcome.freshness() : outcome.freshness();

        FileDescriptor descriptor = fileMetadataQueryService.findById(targetFileId).orElse(null);
        if (descriptor == null || descriptor.deleted()) {
            // 缓存命中的派生节点若已被清理，驱逐缓存并立即回退到当前封面源。
            resolvedCache.remove(keyFileNodeId);
            if (!targetFileId.equals(fallbackSourceFileId)) {
                descriptor = fileMetadataQueryService.findById(fallbackSourceFileId).orElse(null);
                targetFileId = fallbackSourceFileId;
                freshness = Freshness.RETRY_SOON;
            }
        }
        if (descriptor == null || descriptor.deleted()) {
            throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "照片缩略图文件不存在");
        }
        String contentType = sanitizeInlineImageMimeType(descriptor.mimeType());
        if (contentType == null) {
            throw new BusinessException(ErrorCode.FILE_NOT_FOUND, "照片缩略图类型不支持内联展示");
        }
        return new GridThumbnailStream(
                ownerUserId,
                targetFileId,
                contentType,
                Math.max(0L, descriptor.sizeBytes()),
                freshness
        );
    }

    /**
     * 将已准备好的网格缩略图流式写出到 HTTP 响应流。
     */
    public void streamGridThumbnail(GridThumbnailStream stream, OutputStream outputStream) throws IOException {
        try (FileContentStream content = fileQueryService.openOwnedFileContent(
                stream.ownerUserId(), stream.fileId());
             InputStream input = content.inputStream()) {
            byte[] buffer = new byte[BUFFER_SIZE];
            int read;
            while ((read = input.read(buffer)) != -1) {
                outputStream.write(buffer, 0, read);
            }
            outputStream.flush();
        }
    }

    private DerivationOutcome resolveOrDerive(
            UUID ownerUserId,
            UUID keyFileNodeId,
            UUID sourceFileId
    ) {
        if (keyFileNodeId == null) {
            return new DerivationOutcome(null, Freshness.STABLE_FALLBACK);
        }
        CachedEntry cached = resolvedCache.get(keyFileNodeId);
        if (cached != null && !cached.expired()) {
            return new DerivationOutcome(cached.fileId(), cached.freshness());
        }
        Optional<UUID> registered = derivedAssetStorageService.findRegisteredFileNodeId(
                ownerUserId,
                ResourceType.PHOTO_ITEM.getValue(),
                keyFileNodeId,
                AssetType.POSTER.getValue(),
                PhotoThumbnailService.GRID_THUMB_FILE_NAME
        );
        if (registered.isPresent()) {
            putCache(keyFileNodeId, registered.get(), Freshness.DERIVED);
            return new DerivationOutcome(registered.get(), Freshness.DERIVED);
        }

        CompletableFuture<DerivationOutcome> existing = inFlight.get(keyFileNodeId);
        if (existing != null) {
            return joinQuietly(existing);
        }
        CompletableFuture<DerivationOutcome> created = new CompletableFuture<>();
        CompletableFuture<DerivationOutcome> raced = inFlight.putIfAbsent(keyFileNodeId, created);
        if (raced != null) {
            return joinQuietly(raced);
        }
        try {
            DerivationOutcome derived = deriveWithPermit(ownerUserId, keyFileNodeId, sourceFileId);
            if (derived.freshness() != Freshness.RETRY_SOON) {
                putCache(keyFileNodeId, derived.fileId(), derived.freshness());
            }
            created.complete(derived);
            return derived;
        } catch (RuntimeException ex) {
            DerivationOutcome fallback = new DerivationOutcome(null, Freshness.RETRY_SOON);
            created.complete(fallback);
            return fallback;
        } finally {
            inFlight.remove(keyFileNodeId, created);
        }
    }

    private DerivationOutcome deriveWithPermit(
            UUID ownerUserId,
            UUID keyFileNodeId,
            UUID sourceFileId
    ) {
        if (!fileLifecycleGuard.isOwnedProcessable(ownerUserId, keyFileNodeId)) {
            return new DerivationOutcome(null, Freshness.STABLE_FALLBACK);
        }
        FileDescriptor sourceDesc = fileMetadataQueryService.findById(sourceFileId).orElse(null);
        if (sourceDesc == null || sourceDesc.deleted() || sourceDesc.sizeBytes() <= 0) {
            return new DerivationOutcome(null, Freshness.STABLE_FALLBACK);
        }
        if (sourceDesc.sizeBytes() > MAX_DERIVATION_SOURCE_BYTES) {
            return new DerivationOutcome(null, Freshness.STABLE_FALLBACK);
        }
        String sourceMime = sanitizeInlineImageMimeType(sourceDesc.mimeType());
        if (sourceMime == null || "image/gif".equals(sourceMime) || "image/avif".equals(sourceMime)) {
            return new DerivationOutcome(null, Freshness.STABLE_FALLBACK);
        }
        if (!derivationPermits.tryAcquire()) {
            // 并发首屏翻页超过 4 路派生上限时立即回退 1024px 封面，不阻塞请求线程。
            return new DerivationOutcome(null, Freshness.RETRY_SOON);
        }
        try {
            byte[] sourceBytes = readBoundedSourceBytes(ownerUserId, sourceFileId);
            if (sourceBytes == null || sourceBytes.length == 0) {
                return new DerivationOutcome(null, Freshness.RETRY_SOON);
            }
            ImageDimensions dimensions = readImageDimensions(sourceBytes);
            if (dimensions == null || dimensions.width() * dimensions.height() > MAX_SOURCE_PIXELS) {
                return new DerivationOutcome(null, Freshness.STABLE_FALLBACK);
            }
            // 原图/封面已满足 ≤ 360px 时无需全量解码重编，直接作为稳定回退复用。
            if (dimensions.width() <= GRID_THUMB_MAX_EDGE_PX
                    && dimensions.height() <= GRID_THUMB_MAX_EDGE_PX) {
                return new DerivationOutcome(null, Freshness.STABLE_FALLBACK);
            }
            // 直接经 Thumbnailator 输入流读取以自动应用 EXIF Orientation（保护无 coverFileId 直读原图场景）。
            BufferedImage resized = Thumbnails.of(new ByteArrayInputStream(sourceBytes))
                    .size(GRID_THUMB_MAX_EDGE_PX, GRID_THUMB_MAX_EDGE_PX)
                    .keepAspectRatio(true)
                    .asBufferedImage();
            if (resized == null || resized.getWidth() <= 0 || resized.getHeight() <= 0) {
                return new DerivationOutcome(null, Freshness.STABLE_FALLBACK);
            }
            BufferedImage opaque = toOpaqueRgb(resized);
            ByteArrayOutputStream jpegOut = new ByteArrayOutputStream(16 * 1024);
            Thumbnails.of(opaque)
                    .scale(1.0)
                    .outputFormat("jpg")
                    .outputQuality(JPEG_QUALITY)
                    .toOutputStream(jpegOut);
            byte[] jpegBytes = jpegOut.toByteArray();
            if (jpegBytes.length == 0 || !fileLifecycleGuard.isOwnedProcessable(ownerUserId, keyFileNodeId)) {
                return new DerivationOutcome(null, Freshness.RETRY_SOON);
            }
            UUID storedId = derivedAssetStorageService.store(
                    ownerUserId,
                    ResourceType.PHOTO_ITEM.getValue(),
                    keyFileNodeId,
                    AssetType.POSTER.getValue(),
                    PhotoThumbnailService.GRID_THUMB_FILE_NAME,
                    OUTPUT_MIME_TYPE,
                    new ByteArrayInputStream(jpegBytes)
            );
            return new DerivationOutcome(storedId, Freshness.DERIVED);
        } catch (IOException | RuntimeException ex) {
            log.debug("照片网格 360px 微缩图按需派生失败，回退封面图: keyFileId={}, message={}",
                    keyFileNodeId, ex.getMessage());
            return new DerivationOutcome(null, Freshness.RETRY_SOON);
        } finally {
            derivationPermits.release();
        }
    }

    private byte[] readBoundedSourceBytes(UUID ownerUserId, UUID sourceFileId) throws IOException {
        try (FileContentStream stream = fileQueryService.openOwnedFileContent(ownerUserId, sourceFileId);
             InputStream input = stream.inputStream()) {
            ByteArrayOutputStream out = new ByteArrayOutputStream(64 * 1024);
            byte[] buffer = new byte[BUFFER_SIZE];
            long total = 0L;
            int read;
            while ((read = input.read(buffer)) != -1) {
                total += read;
                if (total > MAX_DERIVATION_SOURCE_BYTES) {
                    return null;
                }
                out.write(buffer, 0, read);
            }
            return out.toByteArray();
        }
    }

    private ImageDimensions readImageDimensions(byte[] bytes) {
        try (ImageInputStream iis = ImageIO.createImageInputStream(new ByteArrayInputStream(bytes))) {
            if (iis == null) {
                return null;
            }
            Iterator<ImageReader> readers = ImageIO.getImageReaders(iis);
            if (!readers.hasNext()) {
                return null;
            }
            ImageReader reader = readers.next();
            try {
                reader.setInput(iis, true, true);
                long width = reader.getWidth(0);
                long height = reader.getHeight(0);
                if (width <= 0 || height <= 0) {
                    return null;
                }
                return new ImageDimensions(width, height);
            } finally {
                reader.dispose();
            }
        } catch (IOException | RuntimeException ex) {
            return null;
        }
    }

    private BufferedImage toOpaqueRgb(BufferedImage source) {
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

    private DerivationOutcome joinQuietly(CompletableFuture<DerivationOutcome> future) {
        try {
            return future.get(IN_FLIGHT_WAIT_SECONDS, TimeUnit.SECONDS);
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            return new DerivationOutcome(null, Freshness.RETRY_SOON);
        } catch (Exception ex) {
            return new DerivationOutcome(null, Freshness.RETRY_SOON);
        }
    }

    private void putCache(UUID keyFileNodeId, UUID targetFileId, Freshness freshness) {
        resolvedCache.put(
                keyFileNodeId,
                new CachedEntry(targetFileId, freshness, System.currentTimeMillis() + RESOLVED_CACHE_TTL.toMillis())
        );
    }

    private static String sanitizeInlineImageMimeType(String raw) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        String normalized = raw.split(";", 2)[0].trim().toLowerCase(Locale.ROOT);
        if (!SAFE_INLINE_IMAGE_MIME_TYPES.contains(normalized)) {
            return null;
        }
        return "image/jpg".equals(normalized) ? "image/jpeg" : normalized;
    }
}
