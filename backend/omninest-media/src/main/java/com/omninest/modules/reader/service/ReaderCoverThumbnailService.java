package com.omninest.modules.reader.service;

import com.omninest.common.config.ProcessingTempProperties;
import com.omninest.modules.file.dto.FileContentStream;
import com.omninest.modules.file.dto.FileDescriptor;
import com.omninest.modules.file.service.DerivedAssetStorageService;
import com.omninest.modules.file.service.FileMetadataQueryService;
import com.omninest.modules.file.service.FileQueryService;
import com.omninest.modules.media.config.MediaProcessingLimitsProperties;
import java.awt.image.BufferedImage;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.util.ArrayList;
import java.util.Iterator;
import java.util.List;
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
 * 阅读封面缩略图的按需派生与协商缓存服务。
 *
 * <p>独立承载阅读封面的 300/600 档位缩略图派生、进程内单飞合并与缓存头决策，
 * 避免继续向超千行的 {@link ReaderItemService} 塞入图像处理逻辑。本类全程不开启数据库事务，确保图像解码与对象存储 IO 不占用数据库连接。</p>
 *
 * <p>派生键采用 {@code READER_COVER/{coverFileId}/THUMBNAIL/cover_{tier}.jpg}。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class ReaderCoverThumbnailService {

    private static final int TIER_SMALL = 300;
    private static final int TIER_LARGE = 600;
    private static final int SMALL_TIER_THRESHOLD = 360;
    private static final double OUTPUT_QUALITY = 0.82;
    private static final String RESOURCE_TYPE = "READER_COVER";
    private static final String ASSET_TYPE = "THUMBNAIL";
    private static final String OUTPUT_FORMAT = "jpg";
    private static final String OUTPUT_MIME_TYPE = "image/jpeg";

    /** 带版本参数且命中稳定资源时的长期私有不可变缓存头。 */
    private static final String IMMUTABLE_CACHE_CONTROL = "private, max-age=2592000, immutable";
    /** 未带版本参数或回退原图时的短期协商缓存头。 */
    private static final String REVALIDATE_CACHE_CONTROL = "private, max-age=300, must-revalidate";
    /** 派生暂时失败（可稍后重试）回退原图时的缩短缓存头。 */
    private static final String RETRY_SOON_CACHE_CONTROL = "private, max-age=60";

    /** 解码前像素总量上限，防止恶意大图占满堆内存。 */
    private static final long MAX_SOURCE_PIXELS = 25_000_000L;
    private static final int MAX_CONCURRENT_DERIVATIONS = 4;
    private static final Duration GENERATION_WAIT = Duration.ofSeconds(60);
    private static final Duration RESOLVED_CACHE_TTL = Duration.ofMinutes(10);
    private static final int RESOLVED_CACHE_MAX_ENTRIES = 4096;

    private final MediaProcessingLimitsProperties processingLimits;
    private final ProcessingTempProperties processingTempProperties;
    private final DerivedAssetStorageService derivedAssetStorageService;
    private final FileMetadataQueryService fileMetadataQueryService;
    private final FileQueryService fileQueryService;

    private final ConcurrentHashMap<CacheKey, CompletableFuture<ThumbnailResult>> inFlight = new ConcurrentHashMap<>();
    private final ConcurrentHashMap<CacheKey, CachedResolution> resolvedCache = new ConcurrentHashMap<>();
    private final Semaphore derivationPermits = new Semaphore(MAX_CONCURRENT_DERIVATIONS);

    private record CacheKey(UUID coverFileId, int tier) {
    }

    private record CachedResolution(ThumbnailResult result, long expireAtMillis) {
        private boolean expired() {
            return System.currentTimeMillis() >= expireAtMillis;
        }
    }

    /**
     * 缩略图派生结果。
     *
     * @param fileId 派生缩略图文件节点 ID；未派生时为 null
     * @param retryLater 未派生时是否值得稍后重试
     */
    public record ThumbnailResult(UUID fileId, boolean retryLater) {
        private static final ThumbnailResult NOT_APPLICABLE = new ThumbnailResult(null, false);
        private static final ThumbnailResult RETRY_SOON = new ThumbnailResult(null, true);

        static ThumbnailResult derived(UUID fileId) {
            return new ThumbnailResult(fileId, false);
        }
    }

    /**
     * 封面响应规划：封装最终待流式输出的描述符、ETag 与 Cache-Control。
     *
     * @param descriptor 实际待输出的流式文件描述符（派生图或原图）
     * @param etag 含封面文件 ID 与档位的强 ETag
     * @param cacheControl 响应使用的 Cache-Control 指令
     * @param derived 是否命中派生缩略图
     * @param sourceCoverFileId 封面原图文件节点 ID
     * @param tier 命中的缩略图档位（300/600），原图时为 null
     */
    public record CoverResponsePlan(
            ReaderItemService.DownloadDescriptor descriptor,
            String etag,
            String cacheControl,
            boolean derived,
            UUID sourceCoverFileId,
            Integer tier
    ) {
    }

    /**
     * 按请求宽度归一化缩略图档位。
     *
     * @param width 请求宽度；为空或非正数表示请求原图
     * @return {@code 300}（{@code width <= 360}）、{@code 600}（{@code width > 360}）或 {@code null}（原图）
     */
    public Integer resolveTier(Integer width) {
        if (width == null || width <= 0) {
            return null;
        }
        return width <= SMALL_TIER_THRESHOLD ? TIER_SMALL : TIER_LARGE;
    }

    /**
     * 根据原图描述符、请求宽度与版本参数规划封面响应（含按需派生、ETag 与缓存头）。
     *
     * @param source 已通过权限校验的原图下载描述符
     * @param width 可选请求宽度
     * @param version 可选版本参数（推荐传入 {@code coverFileId}）
     * @return 封面响应规划
     */
    public CoverResponsePlan prepareCover(
            ReaderItemService.DownloadDescriptor source,
            Integer width,
            String version
    ) {
        Integer tier = resolveTier(width);
        boolean hasVersion = version != null && !version.isBlank()
                && version.trim().equals(source.fileNodeId().toString());
        if (tier == null) {
            String etag = buildEtag(source.fileNodeId(), null);
            String cacheControl = hasVersion ? IMMUTABLE_CACHE_CONTROL : REVALIDATE_CACHE_CONTROL;
            return new CoverResponsePlan(source, etag, cacheControl, false, source.fileNodeId(), null);
        }
        ThumbnailResult result = ensureThumbnail(source.requesterUserId(), source.fileNodeId(), source.sizeBytes(), tier);
        if (result.fileId() != null) {
            Optional<FileDescriptor> derivedNode = fileMetadataQueryService.findActiveById(result.fileId());
            if (derivedNode.isPresent()) {
                FileDescriptor node = derivedNode.orElseThrow();
                ReaderItemService.DownloadDescriptor derivedDescriptor = new ReaderItemService.DownloadDescriptor(
                        source.requesterUserId(),
                        node.id(),
                        node.name(),
                        node.sizeBytes(),
                        null,
                        OUTPUT_MIME_TYPE,
                        true
                );
                String etag = buildEtag(source.fileNodeId(), tier);
                String cacheControl = hasVersion ? IMMUTABLE_CACHE_CONTROL : REVALIDATE_CACHE_CONTROL;
                return new CoverResponsePlan(derivedDescriptor, etag, cacheControl, true, source.fileNodeId(), tier);
            }
            invalidateResolution(source.fileNodeId(), tier);
        }
        String fallbackEtag = buildEtag(source.fileNodeId(), null);
        String fallbackCacheControl = result.retryLater()
                ? RETRY_SOON_CACHE_CONTROL
                : REVALIDATE_CACHE_CONTROL;
        return new CoverResponsePlan(source, fallbackEtag, fallbackCacheControl, false, source.fileNodeId(), null);
    }

    /**
     * 判断请求头 {@code If-None-Match} 是否命中目标 ETag。
     *
     * @param ifNoneMatch 请求头值
     * @param etag 服务端生成的 ETag
     * @return 命中时返回 true
     */
    public boolean isNotModified(String ifNoneMatch, String etag) {
        if (ifNoneMatch == null || ifNoneMatch.isBlank() || etag == null || etag.isBlank()) {
            return false;
        }
        String trimmed = ifNoneMatch.trim();
        if ("*".equals(trimmed) || trimmed.equals(etag)) {
            return true;
        }
        for (String candidate : trimmed.split(",")) {
            String normalized = candidate.trim();
            if (normalized.startsWith("W/")) {
                normalized = normalized.substring(2).trim();
            }
            if (normalized.equals(etag)) {
                return true;
            }
        }
        return false;
    }

    /**
     * 将规划好的封面内容写入响应输出流；若派生对象读取异常则失效进程内缓存。
     *
     * @param plan 封面响应规划
     * @param outputStream HTTP 响应输出流
     * @throws IOException 流写入失败时抛出
     */
    public void streamCover(CoverResponsePlan plan, OutputStream outputStream) throws IOException {
        ReaderItemService.DownloadDescriptor descriptor = plan.descriptor();
        try (FileContentStream stream = fileQueryService.openReadableFileContent(
                descriptor.requesterUserId(), descriptor.fileNodeId());
             InputStream input = stream.inputStream()) {
            input.transferTo(outputStream);
            outputStream.flush();
        } catch (IOException | RuntimeException ex) {
            if (plan.derived() && plan.tier() != null) {
                invalidateResolution(plan.sourceCoverFileId(), plan.tier());
            }
            throw ex;
        }
    }

    /**
     * 查询指定档位的封面缩略图派生节点，缺失时按需生成。
     *
     * @param ownerUserId 封面文件所有者用户 ID
     * @param coverFileId 封面原图文件节点 ID
     * @param sourceSizeBytes 封面原图字节数
     * @param tier 缩略图档位（300 或 600）
     * @return 缩略图派生结果
     */
    public ThumbnailResult ensureThumbnail(UUID ownerUserId, UUID coverFileId, long sourceSizeBytes, int tier) {
        int normalizedTier = normalizeTier(tier);
        CacheKey cacheKey = new CacheKey(coverFileId, normalizedTier);
        CachedResolution cached = resolvedCache.get(cacheKey);
        if (cached != null && !cached.expired()) {
            return cached.result();
        }
        if (cached != null) {
            resolvedCache.remove(cacheKey, cached);
        }
        String fileName = thumbnailFileName(normalizedTier);
        UUID stored = derivedAssetStorageService.findRegisteredFileNodeId(
                ownerUserId,
                RESOURCE_TYPE,
                coverFileId,
                ASSET_TYPE,
                fileName
        ).orElse(null);
        if (stored != null) {
            return remember(cacheKey, ThumbnailResult.derived(stored));
        }
        if (sourceSizeBytes > processingLimits.getMaxCoverThumbnailSourceBytes()) {
            return remember(cacheKey, ThumbnailResult.NOT_APPLICABLE);
        }
        CompletableFuture<ThumbnailResult> future = new CompletableFuture<>();
        CompletableFuture<ThumbnailResult> running = inFlight.putIfAbsent(cacheKey, future);
        if (running != null) {
            return awaitRunning(running, coverFileId, normalizedTier);
        }
        ThumbnailResult generated = ThumbnailResult.RETRY_SOON;
        try {
            generated = generate(ownerUserId, coverFileId, normalizedTier, fileName);
            if (!generated.retryLater()) {
                remember(cacheKey, generated);
            }
        } finally {
            inFlight.remove(cacheKey, future);
            future.complete(generated);
        }
        return generated;
    }

    /**
     * 失效指定封面与档位的进程内缩略图映射。
     *
     * @param coverFileId 封面原图文件节点 ID
     * @param tier 缩略图档位
     */
    public void invalidateResolution(UUID coverFileId, int tier) {
        if (coverFileId != null) {
            resolvedCache.remove(new CacheKey(coverFileId, normalizeTier(tier)));
        }
    }

    /**
     * 查询指定封面已登记的全部缩略图派生节点 ID，供彻底删除流程合并回收。
     *
     * @param ownerUserId 封面所有者用户 ID
     * @param coverFileId 封面原图文件节点 ID
     * @return 已登记的缩略图文件节点 ID 列表
     */
    public List<UUID> findThumbnailFileNodeIds(UUID ownerUserId, UUID coverFileId) {
        if (ownerUserId == null || coverFileId == null) {
            return List.of();
        }
        List<UUID> result = new ArrayList<>(2);
        for (int tier : List.of(TIER_SMALL, TIER_LARGE)) {
            derivedAssetStorageService.findRegisteredFileNodeId(
                    ownerUserId,
                    RESOURCE_TYPE,
                    coverFileId,
                    ASSET_TYPE,
                    thumbnailFileName(tier)
            ).ifPresent(result::add);
        }
        return List.copyOf(result);
    }

    /**
     * 删除指定封面关联的 300/600 档位派生缩略图并清理进程内解析缓存。
     *
     * @param ownerUserId 封面所有者用户 ID
     * @param coverFileId 封面原图文件节点 ID
     */
    public void deleteThumbnails(UUID ownerUserId, UUID coverFileId) {
        if (coverFileId == null) {
            return;
        }
        invalidateResolution(coverFileId, TIER_SMALL);
        invalidateResolution(coverFileId, TIER_LARGE);
        for (UUID thumbnailNodeId : findThumbnailFileNodeIds(ownerUserId, coverFileId)) {
            try {
                derivedAssetStorageService.deleteDerivedFileNode(thumbnailNodeId);
            } catch (RuntimeException exception) {
                log.warn("阅读封面缩略图清理失败: coverFileId={}, thumbnailNodeId={}, errorType={}",
                        coverFileId, thumbnailNodeId, exception.getClass().getSimpleName());
            }
        }
    }

    private static int normalizeTier(int tier) {
        return tier <= SMALL_TIER_THRESHOLD ? TIER_SMALL : TIER_LARGE;
    }

    private static String buildEtag(UUID coverFileId, Integer tier) {
        String suffix = tier == null ? "orig" : "w" + tier;
        return "\"reader-cover-" + coverFileId + "-" + suffix + "\"";
    }

    private static String thumbnailFileName(int tier) {
        return "cover_" + tier + "." + OUTPUT_FORMAT;
    }

    private ThumbnailResult remember(CacheKey cacheKey, ThumbnailResult result) {
        resolvedCache.put(
                cacheKey,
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

    private ThumbnailResult awaitRunning(
            CompletableFuture<ThumbnailResult> running,
            UUID coverFileId,
            int tier
    ) {
        try {
            return running.get(GENERATION_WAIT.toSeconds(), TimeUnit.SECONDS);
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            return ThumbnailResult.RETRY_SOON;
        } catch (TimeoutException | ExecutionException ex) {
            log.warn("等待阅读封面缩略图生成失败: coverFileId={}, tier={}, errorType={}",
                    coverFileId, tier, ex.getClass().getSimpleName());
            return ThumbnailResult.RETRY_SOON;
        }
    }

    private ThumbnailResult generate(UUID ownerUserId, UUID coverFileId, int tier, String fileName) {
        if (!derivationPermits.tryAcquire()) {
            log.debug("阅读封面缩略图并发派生已达上限，本次回退原图: coverFileId={}, tier={}", coverFileId, tier);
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
            Path processingRoot = processingTempProperties.ensureSubdirectory("reader-cover");
            output = Files.createTempFile(processingRoot, "thumbnail-", "." + OUTPUT_FORMAT);
            Thumbnails.of(source.toFile())
                    .size(tier, tier * 2)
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
                    fileName,
                    OUTPUT_MIME_TYPE,
                    output
            ));
        } catch (IOException | RuntimeException ex) {
            log.warn("阅读封面缩略图生成失败: coverFileId={}, tier={}, errorType={}",
                    coverFileId, tier, ex.getClass().getSimpleName());
            return ThumbnailResult.RETRY_SOON;
        } finally {
            deleteQuietly(source);
            deleteQuietly(output);
            derivationPermits.release();
        }
    }

    private Path stageSource(UUID ownerUserId, UUID coverFileId) throws IOException {
        Path processingRoot = processingTempProperties.ensureSubdirectory("reader-cover");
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
                int width = reader.getWidth(0);
                int height = reader.getHeight(0);
                if (width <= 0 || height <= 0) {
                    return false;
                }
                long pixels = Math.multiplyExact((long) width, (long) height);
                return pixels <= MAX_SOURCE_PIXELS;
            } catch (ArithmeticException ex) {
                return false;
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
            log.debug("阅读封面缩略图临时文件清理失败: errorType={}", ex.getClass().getSimpleName());
        }
    }
}
