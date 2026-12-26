package com.omninest.modules.music.service;

import com.omninest.modules.file.dto.FileContentStream;
import com.omninest.common.config.ProcessingTempProperties;
import com.omninest.modules.media.config.MediaProcessingLimitsProperties;
import com.omninest.modules.file.service.DerivedAssetStorageService;
import com.omninest.modules.file.service.FileQueryService;
import java.awt.image.BufferedImage;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.util.Iterator;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.Semaphore;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;
import javax.imageio.ImageIO;
import javax.imageio.ImageReader;
import javax.imageio.stream.ImageInputStream;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import net.coobird.thumbnailator.Thumbnails;
import org.springframework.stereotype.Service;

/**
 * 音乐封面缩略图的按需派生服务。
 *
 * <p>列表与封面格子只需要小尺寸图像，直接回源原图会放大传输与解码开销。首次请求
 * 缩略图时把原图缩到 300px 存为派生资产，之后按同一对象键复用。派生不成时回退原图，
 * 展示链路不会因派生失败而缺图，但调用方要按结果区分缓存时长：本就不会有缩略图的
 * 封面不能按重试节奏反复下载原图。</p>
 *
 * <p>派生键以封面文件标识作资源标识（{@code MUSIC_COVER/{coverFileId}/THUMBNAIL}），
 * 与上传、刮削写入原图时各自随机的资源标识解耦，因此两条写入路径的封面都能命中。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class MusicCoverThumbnailService {

    private static final int THUMBNAIL_SIZE_PX = 300;
    private static final double OUTPUT_QUALITY = 0.82;
    private static final String RESOURCE_TYPE = "MUSIC_COVER";
    private static final String ASSET_TYPE = "THUMBNAIL";
    private static final String FILE_NAME = "cover_300.jpg";
    /** 统一输出 JPEG：300px 小图下体积远小于 PNG，透明通道压到黑底与深色主题一致。 */
    private static final String OUTPUT_FORMAT = "jpg";
    private static final String OUTPUT_MIME_TYPE = "image/jpeg";

    /**
     * 受理缩略图派生的原图字节上限。与上传入口一致：更大的原图只可能来自刮削或
     * 历史数据，为其整段解码换一张 300px 小图不划算，直接回退原图。
     */


    /** 解码前的像素总量上限，拦截字节数合规但尺寸巨大的图像占满堆内存。 */
    private static final long MAX_SOURCE_PIXELS = 25_000_000L;

    /** 同一时刻允许解码的封面数：冷启动首屏会一次请求几十张不同缩略图，超限时先回原图。 */
    private static final int MAX_CONCURRENT_DERIVATIONS = 4;

    private static final Duration GENERATION_WAIT = Duration.ofSeconds(60);

    /** 已解析缩略图映射的进程内缓存时长：命中即跳过 DB 与对象探测。 */
    private static final Duration RESOLVED_CACHE_TTL = Duration.ofMinutes(10);

    /** 进程内解析缓存容量上限，超出时淘汰最早过期条目。 */
    private static final int RESOLVED_CACHE_MAX_ENTRIES = 4096;

    private final MediaProcessingLimitsProperties processingLimits;
    private final ProcessingTempProperties processingTempProperties;
    private final DerivedAssetStorageService derivedAssetStorageService;
    private final FileQueryService fileQueryService;

    /** 同一封面的并发首请求只派生一次，其余请求等待结果后复用同一对象键。 */
    private final ConcurrentHashMap<UUID, CompletableFuture<ThumbnailResult>> inFlight = new ConcurrentHashMap<>();
    /** coverFileId → 已解析结果；对象丢失或封面删除时由调用方失效。 */
    private final ConcurrentHashMap<UUID, CachedResolution> resolvedCache = new ConcurrentHashMap<>();
    private final Semaphore derivationPermits = new Semaphore(MAX_CONCURRENT_DERIVATIONS);

    private record CachedResolution(ThumbnailResult result, long expireAtMillis) {
        private boolean expired() {
            return System.currentTimeMillis() >= expireAtMillis;
        }
    }

    /**
     * 缩略图解析结果。
     *
     * @param fileId 缩略图文件节点 ID；未派生时为空
     * @param retryLater 未派生时是否值得稍后重试；{@code false} 表示这张封面不会再有缩略图
     */
    public record ThumbnailResult(UUID fileId, boolean retryLater) {

        private static final ThumbnailResult NOT_APPLICABLE = new ThumbnailResult(null, false);
        private static final ThumbnailResult RETRY_SOON = new ThumbnailResult(null, true);

        static ThumbnailResult derived(UUID fileId) {
            return new ThumbnailResult(fileId, false);
        }
    }

    /**
     * 查询封面已派生的缩略图文件节点。
     *
     * <p>派生键知识只留在本类：封面本体被回收时，调用方据此把缩略图与本体放进同一批
     * 删除，避免中途失败留下无主的缩略图。</p>
     *
     * @param ownerUserId 所有者用户 ID
     * @param coverFileId 封面原图文件节点 ID
     * @return 缩略图文件节点 ID；尚未派生或对象缺失时为空
     */
    public Optional<UUID> findThumbnailFileId(UUID ownerUserId, UUID coverFileId) {
        // 回收路径运行在调用方事务与行锁内，必须只查数据库登记行，严禁发起同步 MinIO HEAD 远程 IO。
        return derivedAssetStorageService.findRegisteredFileNodeId(
                ownerUserId,
                RESOURCE_TYPE,
                coverFileId,
                ASSET_TYPE,
                FILE_NAME
        );
    }

    /**
     * 查询封面缩略图的派生文件节点，缺失时按需生成。
     *
     * @param ownerUserId 所有者用户 ID
     * @param coverFileId 封面原图文件节点 ID
     * @param sourceSizeBytes 封面原图字节数，用于跳过不受理的大图
     * @return 缩略图节点与是否值得重试；调用方据此决定响应的缓存时长
     */
    public ThumbnailResult ensureThumbnail(UUID ownerUserId, UUID coverFileId, long sourceSizeBytes) {
        CachedResolution cached = resolvedCache.get(coverFileId);
        if (cached != null && !cached.expired()) {
            return cached.result();
        }
        if (cached != null) {
            resolvedCache.remove(coverFileId, cached);
        }
        // 热路径用登记查询：对象存在性由读流失败触发 invalidate，避免每张封面一次 MinIO HEAD。
        UUID stored = derivedAssetStorageService.findRegisteredFileNodeId(
                ownerUserId,
                RESOURCE_TYPE,
                coverFileId,
                ASSET_TYPE,
                FILE_NAME
        ).orElse(null);
        if (stored != null) {
            return remember(coverFileId, ThumbnailResult.derived(stored));
        }
        if (sourceSizeBytes > processingLimits.getMaxCoverThumbnailSourceBytes()) {
            return remember(coverFileId, ThumbnailResult.NOT_APPLICABLE);
        }
        CompletableFuture<ThumbnailResult> future = new CompletableFuture<>();
        CompletableFuture<ThumbnailResult> running = inFlight.putIfAbsent(coverFileId, future);
        if (running != null) {
            return awaitRunning(running, coverFileId);
        }
        ThumbnailResult generated = ThumbnailResult.RETRY_SOON;
        try {
            generated = generate(ownerUserId, coverFileId);
            // 临时失败（RETRY_SOON）不写入长期映射，下次请求仍可派生。
            if (!generated.retryLater()) {
                remember(coverFileId, generated);
            }
        } finally {
            inFlight.remove(coverFileId, future);
            future.complete(generated);
        }
        return generated;
    }

    /**
     * 失效封面的缩略图映射。
     *
     * <p>读流发现派生对象缺失或封面本体删除时调用，使下次请求重新派生或回退。</p>
     *
     * @param coverFileId 封面原图文件节点 ID
     */
    public void invalidateResolution(UUID coverFileId) {
        if (coverFileId != null) {
            resolvedCache.remove(coverFileId);
        }
    }

    private ThumbnailResult remember(UUID coverFileId, ThumbnailResult result) {
        resolvedCache.put(
                coverFileId,
                new CachedResolution(result, System.currentTimeMillis() + RESOLVED_CACHE_TTL.toMillis())
        );
        evictResolvedIfNeeded();
        return result;
    }

    private void evictResolvedIfNeeded() {
        if (resolvedCache.size() <= RESOLVED_CACHE_MAX_ENTRIES) {
            return;
        }
        resolvedCache.entrySet().removeIf(entry -> entry.getValue().expired());
        if (resolvedCache.size() <= RESOLVED_CACHE_MAX_ENTRIES) {
            return;
        }
        resolvedCache.entrySet().stream()
                .sorted((a, b) -> Long.compare(a.getValue().expireAtMillis, b.getValue().expireAtMillis))
                .limit(resolvedCache.size() - RESOLVED_CACHE_MAX_ENTRIES)
                .map(entry -> entry.getKey())
                .toList()
                .forEach(resolvedCache::remove);
    }

    private ThumbnailResult awaitRunning(CompletableFuture<ThumbnailResult> running, UUID coverFileId) {
        try {
            return running.get(GENERATION_WAIT.toSeconds(), TimeUnit.SECONDS);
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            return ThumbnailResult.RETRY_SOON;
        } catch (TimeoutException | ExecutionException ex) {
            log.warn("等待封面缩略图生成失败: coverFileId={}, errorType={}",
                    coverFileId, ex.getClass().getSimpleName());
            return ThumbnailResult.RETRY_SOON;
        }
    }

    private ThumbnailResult generate(UUID ownerUserId, UUID coverFileId) {
        if (!derivationPermits.tryAcquire()) {
            log.debug("封面缩略图并发派生已达上限，本次回退原图: coverFileId={}", coverFileId);
            return ThumbnailResult.RETRY_SOON;
        }
        Path source = null;
        Path output = null;
        try {
            source = stageSource(ownerUserId, coverFileId);
            if (source == null) {
                return ThumbnailResult.RETRY_SOON;
            }
            if (!isWithinDecodeLimits(source)) {
                deleteQuietly(source);
                source = null;
                return ThumbnailResult.NOT_APPLICABLE;
            }
            Path processingRoot = processingTempProperties.ensureSubdirectory("music-cover");
            output = Files.createTempFile(processingRoot, "thumbnail-", "." + OUTPUT_FORMAT);
            Thumbnails.of(source.toFile())
                    .size(THUMBNAIL_SIZE_PX, THUMBNAIL_SIZE_PX)
                    .keepAspectRatio(true)
                    .imageType(BufferedImage.TYPE_INT_RGB)
                    .outputFormat(OUTPUT_FORMAT)
                    .outputQuality(OUTPUT_QUALITY)
                    .toFile(output.toFile());
            return ThumbnailResult.derived(derivedAssetStorageService.store(
                    ownerUserId,
                    RESOURCE_TYPE,
                    coverFileId,
                    ASSET_TYPE,
                    FILE_NAME,
                    OUTPUT_MIME_TYPE,
                    output
            ));
        } catch (IOException | RuntimeException ex) {
            log.warn("封面缩略图生成失败: coverFileId={}, errorType={}",
                    coverFileId, ex.getClass().getSimpleName());
            return ThumbnailResult.RETRY_SOON;
        } finally {
            deleteQuietly(source);
            deleteQuietly(output);
            derivationPermits.release();
        }
    }

    /**
     * 把原图落到临时目录；读不到内容或超过受理上限时返回空。
     */
    private Path stageSource(UUID ownerUserId, UUID coverFileId) throws IOException {
        Path processingRoot = processingTempProperties.ensureSubdirectory("music-cover");
        Path target = Files.createTempFile(processingRoot, "source-", ".img");
        try (FileContentStream content = fileQueryService.openReadableFileContent(ownerUserId, coverFileId);
             InputStream input = content.inputStream();
             OutputStream output = Files.newOutputStream(target)) {
            long copied = copyBounded(input, output);
            if (copied <= 0) {
                deleteQuietly(target);
                return null;
            }
            return target;
        } catch (IOException | RuntimeException ex) {
            deleteQuietly(target);
            throw ex;
        }
    }

    private long copyBounded(InputStream input, OutputStream output) throws IOException {
        byte[] buffer = new byte[8192];
        long copied = 0;
        int read;
        while ((read = input.read(buffer)) != -1) {
            copied += read;
            if (copied > processingLimits.getMaxCoverThumbnailSourceBytes()) {
                return -1;
            }
            output.write(buffer, 0, read);
        }
        return copied;
    }

    /**
     * 仅读图像头信息校验格式与像素总量，不做完整解码。返回 false 表示这张封面
     * 不受派生受理（格式不认识或像素超限），重试也不会变好；真正的读取异常向上抛出。
     */
    private boolean isWithinDecodeLimits(Path source) throws IOException {
        try (ImageInputStream imageInput = ImageIO.createImageInputStream(source.toFile())) {
            if (imageInput == null) {
                return false;
            }
            Iterator<ImageReader> readers = ImageIO.getImageReaders(imageInput);
            if (!readers.hasNext()) {
                return false;
            }
            ImageReader reader = readers.next();
            try {
                reader.setInput(imageInput, true, true);
                long pixels = Math.multiplyExact((long) reader.getWidth(0), (long) reader.getHeight(0));
                return pixels <= MAX_SOURCE_PIXELS;
            } finally {
                reader.dispose();
            }
        }
    }

    private void deleteQuietly(Path file) {
        if (file == null) {
            return;
        }
        try {
            Files.deleteIfExists(file);
        } catch (IOException ex) {
            log.debug("封面缩略图临时文件清理失败: errorType={}", ex.getClass().getSimpleName());
        }
    }
}
