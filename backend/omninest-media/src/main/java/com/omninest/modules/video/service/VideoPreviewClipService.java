package com.omninest.modules.video.service;

import com.omninest.common.processing.TempStagingPort;
import com.omninest.modules.file.dto.FileDescriptor;
import com.omninest.modules.file.service.FileMetadataQueryService;
import com.omninest.modules.file.service.FileProbeSourceService;
import com.omninest.modules.video.domain.MediaVideoItem;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.nio.file.attribute.FileTime;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Locale;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.Executor;
import java.util.concurrent.Semaphore;
import java.util.stream.Stream;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

/**
 * 影视卡片悬停 Animated WebP 动图预览生成与有界 LRU 缓存服务。
 *
 * <p>采用「首次悬停异步懒生成 + 固定容量 {@code mtime}-LRU 缓存 + 并发信号量限流」：
 * 既能提供连贯静音动图预览且零音频焦点冲突，又避免在导入阶段或 API 线程中堆积重型转码。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Service
public class VideoPreviewClipService {

    private static final String CACHE_SEGMENT = "video-preview-clips";
    private static final Duration ENCODE_TIMEOUT = Duration.ofSeconds(30);
    private static final Duration FAILURE_BACKOFF = Duration.ofMinutes(5);
    private static final Duration LRU_TOUCH_INTERVAL = Duration.ofHours(1);
    private static final long DEFAULT_MAX_CACHE_BYTES = 512L * 1024 * 1024;
    private static final int MAX_CONCURRENT_ENCODES = 2;
    private static final String FILTER_SCALE = "fps=10,scale=360:-2:flags=lanczos,setsar=1";

    private final VideoSourceInputResolver sourceInputResolver;
    private final VideoFfmpegRuntime ffmpegRuntime;
    private final VideoProcessExecutor processExecutor;
    private final TempStagingPort tempStagingPort;
    private final Executor asyncExecutor;
    private final long maxCacheBytes;
    private final FileMetadataQueryService fileMetadataQueryService;
    private final FileProbeSourceService fileProbeSourceService;

    private final Semaphore encodeSlots = new Semaphore(MAX_CONCURRENT_ENCODES);
    private final Set<String> inFlight = ConcurrentHashMap.newKeySet();
    private final ConcurrentHashMap<String, Instant> failureBackoff = new ConcurrentHashMap<>();

    @Autowired
    public VideoPreviewClipService(
            VideoSourceInputResolver sourceInputResolver,
            VideoFfmpegRuntime ffmpegRuntime,
            VideoProcessExecutor processExecutor,
            TempStagingPort tempStagingPort,
            @Qualifier("mediaAsyncExecutor") Executor asyncExecutor,
            @Value("${omninest.video.preview-clip-cache-max-bytes:536870912}") long maxCacheBytes,
            FileMetadataQueryService fileMetadataQueryService,
            FileProbeSourceService fileProbeSourceService
    ) {
        this.sourceInputResolver = sourceInputResolver;
        this.ffmpegRuntime = ffmpegRuntime;
        this.processExecutor = processExecutor;
        this.tempStagingPort = tempStagingPort;
        this.asyncExecutor = asyncExecutor;
        this.maxCacheBytes = maxCacheBytes > 0 ? maxCacheBytes : DEFAULT_MAX_CACHE_BYTES;
        this.fileMetadataQueryService = fileMetadataQueryService;
        this.fileProbeSourceService = fileProbeSourceService;
    }

    /** 兼容既有单测的 6 参构造器。 */
    public VideoPreviewClipService(
            VideoSourceInputResolver sourceInputResolver,
            VideoFfmpegRuntime ffmpegRuntime,
            VideoProcessExecutor processExecutor,
            TempStagingPort tempStagingPort,
            Executor asyncExecutor,
            long maxCacheBytes
    ) {
        this(
                sourceInputResolver,
                ffmpegRuntime,
                processExecutor,
                tempStagingPort,
                asyncExecutor,
                maxCacheBytes,
                null,
                null
        );
    }

    /**
     * 检查指定影片的 Animated WebP 预览动图是否已落盘就绪。
     *
     * @param item 已校验可读的视频条目
     * @return 已就绪且非空时返回 true
     */
    public boolean isClipReady(MediaVideoItem item) {
        if (item == null || item.getId() == null || item.getFileNodeId() == null) {
            return false;
        }
        Path cacheFile = resolveCacheFile(item);
        try {
            return Files.isRegularFile(cacheFile) && Files.size(cacheFile) > 0;
        } catch (IOException ex) {
            return false;
        }
    }

    /**
     * 读取已缓存的 Animated WebP 字节，并在必要时刷新 {@code mtime} 以维持 LRU 热度。
     *
     * @param item 已校验可读的视频条目
     * @return WebP 字节数组；未就绪时返回空
     */
    public Optional<byte[]> loadCachedClip(MediaVideoItem item) {
        if (item == null || item.getId() == null || item.getFileNodeId() == null) {
            return Optional.empty();
        }
        Path cacheFile = resolveCacheFile(item);
        try {
            if (!Files.isRegularFile(cacheFile) || Files.size(cacheFile) == 0) {
                return Optional.empty();
            }
            touchLruIfStale(cacheFile);
            return Optional.of(Files.readAllBytes(cacheFile));
        } catch (IOException ex) {
            log.debug("读取视频预览动图缓存失败: videoItemId={}, message={}",
                    item.getId(), ex.getMessage());
            return Optional.empty();
        }
    }

    /**
     * 非阻塞触发后台异步生成 Animated WebP 预览动图。
     *
     * <p>若编码器不可用、文件已就绪、处于失败退避期、同片正在生成或并发槽位已满，
     * 立即返回 {@code false}，绝不阻塞 HTTP 请求线程。</p>
     *
     * @param item 视频条目
     * @param durationSeconds 已知总时长（秒）
     * @return 是否成功提交了新的后台生成任务
     */
    public boolean triggerAsyncGeneration(MediaVideoItem item, long durationSeconds) {
        if (item == null || item.getId() == null || item.getFileNodeId() == null) {
            return false;
        }
        if (!ffmpegRuntime.supportsAnimatedWebp()) {
            return false;
        }
        if (isClipReady(item)) {
            return false;
        }
        String cacheKey = cacheFileName(item.getId(), item.getFileNodeId());
        if (isInFailureBackoff(cacheKey)) {
            return false;
        }
        if (!inFlight.add(cacheKey)) {
            return false;
        }
        if (!encodeSlots.tryAcquire()) {
            inFlight.remove(cacheKey);
            return false;
        }
        try {
            asyncExecutor.execute(() -> {
                try {
                    generateClipNow(item, durationSeconds);
                } finally {
                    encodeSlots.release();
                    inFlight.remove(cacheKey);
                }
            });
            return true;
        } catch (RuntimeException ex) {
            encodeSlots.release();
            inFlight.remove(cacheKey);
            log.debug("提交视频预览动图生成任务失败: videoItemId={}, message={}",
                    item.getId(), ex.getMessage());
            return false;
        }
    }

    /**
     * 同步生成指定影片的 Animated WebP 并写入缓存目录。
     *
     * @param item 视频条目
     * @param durationSeconds 已知总时长（秒）
     * @return 生成成功并落盘时返回 true
     */
    boolean generateClipNow(MediaVideoItem item, long durationSeconds) {
        if (item == null || item.getId() == null || item.getFileNodeId() == null) {
            return false;
        }
        if (!ffmpegRuntime.supportsAnimatedWebp()) {
            return false;
        }
        Path cacheDir = tempStagingPort.ensureDirectory(CACHE_SEGMENT);
        String cacheKey = cacheFileName(item.getId(), item.getFileNodeId());
        Path targetFile = cacheDir.resolve(cacheKey);
        if (isRegularNonEmpty(targetFile)) {
            return true;
        }
        String demuxer = resolveSafeDemuxer(item);
        if (demuxer == null) {
            return false;
        }
        long effectiveDuration = resolveDuration(item, durationSeconds);
        List<ClipSegment> segments = planSegments(effectiveDuration);
        try {
            String primaryInput = sourceInputResolver.resolveLocalInput(item.getOwnerUserId(), item.getFileNodeId());
            if (runFfmpegWebp(item.getId(), primaryInput, demuxer, segments, targetFile)) {
                failureBackoff.remove(cacheKey);
                pruneCacheByLru(cacheDir);
                return true;
            }
            if (isHttpInput(primaryInput)) {
                String fallbackInput = sourceInputResolver.resolveFallbackProcessInput(
                        item.getOwnerUserId(), item.getFileNodeId());
                if (fallbackInput != null && !fallbackInput.isBlank() && !fallbackInput.equals(primaryInput)) {
                    if (runFfmpegWebp(item.getId(), fallbackInput, demuxer, segments, targetFile)) {
                        failureBackoff.remove(cacheKey);
                        pruneCacheByLru(cacheDir);
                        return true;
                    }
                }
            }
        } catch (RuntimeException ex) {
            log.warn("视频预览动图生成异常: videoItemId={}, message={}", item.getId(), ex.getMessage());
        }
        failureBackoff.put(cacheKey, Instant.now().plus(FAILURE_BACKOFF));
        tempStagingPort.deleteQuietly(targetFile);
        return false;
    }

    /**
     * 清理指定视频条目关联的所有预览动图缓存文件。
     *
     * @param videoItemId 视频条目 ID
     */
    public void evictClipsForVideo(UUID videoItemId) {
        if (videoItemId == null) {
            return;
        }
        Path cacheDir = tempStagingPort.ensureDirectory(CACHE_SEGMENT);
        String prefix = videoItemId + "_";
        try (Stream<Path> listing = Files.list(cacheDir)) {
            listing.filter(Files::isRegularFile)
                    .filter(path -> path.getFileName().toString().startsWith(prefix))
                    .forEach(tempStagingPort::deleteQuietly);
        } catch (IOException ex) {
            log.debug("清理视频预览动图缓存忽略: videoItemId={}, message={}",
                    videoItemId, ex.getMessage());
        }
    }

    List<ClipSegment> planSegments(long durationSeconds) {
        if (durationSeconds <= 0) {
            return List.of(new ClipSegment(0L, "6"));
        }
        if (durationSeconds <= 15) {
            long start = durationSeconds > 6 ? 1L : 0L;
            long len = Math.max(1L, Math.min(6L, durationSeconds - start));
            return List.of(new ClipSegment(start, Long.toString(len)));
        }
        if (durationSeconds <= 60) {
            long s0 = Math.clamp(Math.round(durationSeconds * 0.20), 1L, Math.max(1L, durationSeconds - 3L));
            long s1 = Math.clamp(Math.round(durationSeconds * 0.65), s0 + 3L, Math.max(s0 + 3L, durationSeconds - 3L));
            if (s1 >= durationSeconds - 1L) {
                return List.of(new ClipSegment(s0, "4"));
            }
            return List.of(
                    new ClipSegment(s0, "2.5"),
                    new ClipSegment(s1, "2.5")
            );
        }
        long maxStart = Math.max(1L, durationSeconds - 3L);
        long s0 = Math.clamp(Math.round(durationSeconds * 0.15), 1L, maxStart);
        long s1 = Math.clamp(Math.round(durationSeconds * 0.45), 1L, maxStart);
        long s2 = Math.clamp(Math.round(durationSeconds * 0.75), 1L, maxStart);
        return List.of(
                new ClipSegment(s0, "2"),
                new ClipSegment(s1, "2"),
                new ClipSegment(s2, "2")
        );
    }

    private String resolveSafeDemuxer(MediaVideoItem item) {
        String containerFormat = item.getContainerFormat();
        if (containerFormat != null && !containerFormat.isBlank()) {
            try {
                return VideoLiveInputFormats.requireDemuxer(containerFormat);
            } catch (RuntimeException ex) {
                log.debug("跳过不安全容器的视频预览动图生成: videoItemId={}, container={}",
                        item.getId(), containerFormat);
                return null;
            }
        }
        if (fileMetadataQueryService == null
                || fileProbeSourceService == null
                || item.getOwnerUserId() == null
                || item.getFileNodeId() == null) {
            log.debug("跳过未探测容器的视频预览动图生成: videoItemId={}, container=null", item.getId());
            return null;
        }
        try {
            FileDescriptor descriptor = fileMetadataQueryService
                    .findOwnedActive(item.getOwnerUserId(), item.getFileNodeId())
                    .orElse(null);
            if (descriptor == null) {
                return null;
            }
            String demuxer = VideoLiveInputFormats.requireDemuxerFromFileHint(
                    descriptor.name(), descriptor.mimeType());
            Optional<byte[]> header = fileProbeSourceService.readOwnedHeaderBytes(
                    item.getOwnerUserId(),
                    item.getFileNodeId(),
                    VideoLiveInputFormats.HEADER_SNIFF_BYTES
            );
            if (header.isEmpty()) {
                return null;
            }
            VideoLiveInputFormats.rejectPlaylistHeader(header.get(), header.get().length);
            return demuxer;
        } catch (RuntimeException ex) {
            log.debug("未探测容器视频未通过安全解封装校验，跳过预览动图生成: videoItemId={}, message={}",
                    item.getId(), ex.getMessage());
            return null;
        }
    }

    private boolean runFfmpegWebp(
            UUID videoItemId,
            String input,
            String demuxer,
            List<ClipSegment> segments,
            Path targetFile
    ) {
        if (input == null || input.isBlank() || segments.isEmpty()) {
            return false;
        }
        Path tempOutput = tempStagingPort.createTempFile(CACHE_SEGMENT, "clip-tmp-", ".webp");
        try {
            List<String> command = buildFfmpegCommand(input, demuxer, segments, tempOutput);
            VideoProcessExecutor.Result result = processExecutor.execute(command, ENCODE_TIMEOUT);
            if (!result.succeeded() || !isRegularNonEmpty(tempOutput)) {
                log.warn("视频预览动图生成失败: videoItemId={}, exitCode={}, timedOut={}, summary={}",
                        videoItemId, result.exitCode(), result.timedOut(),
                        summarizeFailureOutput(result.output()));
                tempStagingPort.deleteQuietly(tempOutput);
                return false;
            }
            Files.move(tempOutput, targetFile, StandardCopyOption.REPLACE_EXISTING);
            return isRegularNonEmpty(targetFile);
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            tempStagingPort.deleteQuietly(tempOutput);
            return false;
        } catch (IOException ex) {
            tempStagingPort.deleteQuietly(tempOutput);
            log.debug("写入视频预览动图缓存失败: target={}, message={}",
                    targetFile.getFileName(), ex.getMessage());
            return false;
        }
    }

    private List<String> buildFfmpegCommand(
            String input,
            String demuxer,
            List<ClipSegment> segments,
            Path tempOutput
    ) {
        String whitelist = ffmpegRuntime.protocolWhitelist(input);
        List<String> command = new ArrayList<>();
        command.add("ffmpeg");
        command.add("-y");
        command.add("-loglevel");
        command.add("error");
        // 每个 -i 之前都必须独立声明 -protocol_whitelist 与 -f <demuxer>，防止后续输入绕过协议与容器限制。
        for (ClipSegment segment : segments) {
            command.add("-protocol_whitelist");
            command.add(whitelist);
            command.add("-f");
            command.add(demuxer);
            if (segment.startSeconds() > 0) {
                command.add("-ss");
                command.add(Long.toString(segment.startSeconds()));
            }
            command.add("-t");
            command.add(segment.durationSpec());
            command.add("-i");
            command.add(input);
        }
        if (segments.size() == 1) {
            command.add("-vf");
            command.add(FILTER_SCALE + ",format=yuv420p");
        } else {
            StringBuilder filter = new StringBuilder();
            StringBuilder concatInputs = new StringBuilder();
            for (int i = 0; i < segments.size(); i++) {
                filter.append('[').append(i).append(":v]")
                        .append(FILTER_SCALE)
                        .append("[v").append(i).append("];");
                concatInputs.append("[v").append(i).append(']');
            }
            filter.append(concatInputs)
                    .append("concat=n=").append(segments.size())
                    .append(":v=1:a=0,format=yuv420p[out]");
            command.add("-filter_complex");
            command.add(filter.toString());
            command.add("-map");
            command.add("[out]");
        }
        command.add("-an");
        command.add("-sn");
        command.add("-dn");
        command.add("-threads");
        command.add("2");
        command.add("-c:v");
        command.add("libwebp_anim");
        command.add("-lossless");
        command.add("0");
        command.add("-compression_level");
        command.add("3");
        command.add("-q:v");
        command.add("60");
        command.add("-loop");
        command.add("0");
        command.add("-preset");
        command.add("default");
        command.add(tempOutput.toAbsolutePath().toString());
        return command;
    }

    private void touchLruIfStale(Path cacheFile) {
        try {
            FileTime current = Files.getLastModifiedTime(cacheFile);
            Instant now = Instant.now();
            if (current.toInstant().isBefore(now.minus(LRU_TOUCH_INTERVAL))) {
                Files.setLastModifiedTime(cacheFile, FileTime.from(now));
            }
        } catch (IOException ignored) {
            // 续期失败不影响读取。
        }
    }

    private void pruneCacheByLru(Path cacheDir) {
        try (Stream<Path> listing = Files.list(cacheDir)) {
            List<CachedEntry> entries = listing
                    .filter(Files::isRegularFile)
                    .filter(path -> path.getFileName().toString().endsWith(".webp"))
                    .filter(path -> !path.getFileName().toString().startsWith("clip-tmp-"))
                    .map(this::toCachedEntry)
                    .filter(entry -> entry.sizeBytes() > 0)
                    .sorted(Comparator.comparing(CachedEntry::lastModified))
                    .toList();
            long totalBytes = entries.stream().mapToLong(CachedEntry::sizeBytes).sum();
            if (totalBytes <= maxCacheBytes) {
                return;
            }
            long remaining = totalBytes;
            for (CachedEntry entry : entries) {
                if (remaining <= maxCacheBytes) {
                    break;
                }
                tempStagingPort.deleteQuietly(entry.path());
                remaining -= entry.sizeBytes();
            }
        } catch (IOException ex) {
            log.debug("清理视频预览动图 LRU 缓存忽略: message={}", ex.getMessage());
        }
    }

    private CachedEntry toCachedEntry(Path path) {
        try {
            return new CachedEntry(path, Files.size(path), Files.getLastModifiedTime(path));
        } catch (IOException ex) {
            return new CachedEntry(path, 0L, FileTime.fromMillis(0));
        }
    }

    private Path resolveCacheFile(MediaVideoItem item) {
        Path cacheDir = tempStagingPort.ensureDirectory(CACHE_SEGMENT);
        return cacheDir.resolve(cacheFileName(item.getId(), item.getFileNodeId()));
    }

    private boolean isInFailureBackoff(String cacheKey) {
        Instant expiresAt = failureBackoff.get(cacheKey);
        if (expiresAt == null) {
            return false;
        }
        if (Instant.now().isAfter(expiresAt)) {
            failureBackoff.remove(cacheKey, expiresAt);
            return false;
        }
        return true;
    }

    private long resolveDuration(MediaVideoItem item, long durationSeconds) {
        if (durationSeconds > 0) {
            return durationSeconds;
        }
        Integer itemDuration = item.getDurationSeconds();
        return itemDuration != null && itemDuration > 0 ? itemDuration.longValue() : 0L;
    }

    private boolean isRegularNonEmpty(Path path) {
        try {
            return Files.isRegularFile(path) && Files.size(path) > 0;
        } catch (IOException ex) {
            return false;
        }
    }

    private boolean isHttpInput(String input) {
        if (input == null) {
            return false;
        }
        String lower = input.toLowerCase(Locale.ROOT);
        return lower.startsWith("http://") || lower.startsWith("https://");
    }

    private String summarizeFailureOutput(String rawOutput) {
        if (rawOutput == null || rawOutput.isBlank()) {
            return "<empty>";
        }
        String sanitized = rawOutput
                .replaceAll("https?://\\S+", "<redacted-url>")
                .replace('\r', ' ')
                .replace('\n', ' ')
                .trim();
        return sanitized.length() > 180 ? sanitized.substring(0, 180) + "..." : sanitized;
    }

    private String cacheFileName(UUID videoItemId, UUID fileNodeId) {
        return videoItemId + "_" + fileNodeId + ".webp";
    }

    record ClipSegment(long startSeconds, String durationSpec) {
    }

    private record CachedEntry(Path path, long sizeBytes, FileTime lastModified) {
    }
}
