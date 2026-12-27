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
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Locale;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.Semaphore;
import java.util.concurrent.TimeUnit;
import java.util.stream.Stream;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

/**
 * 按需抽取并缓存影视预览关键帧，服务卡片悬停预览与播放器进度条缩略图。
 *
 * <p>采用服务端按时间戳快进抽帧（{@code -ss} 置于 {@code -i} 之前）并将 JPEG 落盘至
 * 受控临时目录，避免悬停浏览时拉起整片转码流或重复占满解码槽位。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Service
public class VideoPreviewThumbnailService {

    private static final String CACHE_SEGMENT = "video-preview";
    private static final Duration EXTRACT_TIMEOUT = Duration.ofSeconds(12);
    private static final long MAX_POSITION_SECONDS = 86_400L;
    private static final int MAX_CACHED_FILES = 480;
    private static final int MAX_CONCURRENT_EXTRACTS = 4;
    private static final long SLOT_WAIT_MILLIS = 1_500L;
    private static final String THUMBNAIL_SCALE = "scale=640:-2";

    private final VideoSourceInputResolver sourceInputResolver;
    private final VideoFfmpegRuntime ffmpegRuntime;
    private final VideoProcessExecutor processExecutor;
    private final TempStagingPort tempStagingPort;
    private final FileMetadataQueryService fileMetadataQueryService;
    private final FileProbeSourceService fileProbeSourceService;

    private final Semaphore extractSlots = new Semaphore(MAX_CONCURRENT_EXTRACTS);
    private final ConcurrentHashMap<String, CompletableFuture<Optional<byte[]>>> inFlight =
            new ConcurrentHashMap<>();

    @Autowired
    public VideoPreviewThumbnailService(
            VideoSourceInputResolver sourceInputResolver,
            VideoFfmpegRuntime ffmpegRuntime,
            VideoProcessExecutor processExecutor,
            TempStagingPort tempStagingPort,
            FileMetadataQueryService fileMetadataQueryService,
            FileProbeSourceService fileProbeSourceService
    ) {
        this.sourceInputResolver = sourceInputResolver;
        this.ffmpegRuntime = ffmpegRuntime;
        this.processExecutor = processExecutor;
        this.tempStagingPort = tempStagingPort;
        this.fileMetadataQueryService = fileMetadataQueryService;
        this.fileProbeSourceService = fileProbeSourceService;
    }

    /** 兼容既有单测的 4 参构造器。 */
    public VideoPreviewThumbnailService(
            VideoSourceInputResolver sourceInputResolver,
            VideoFfmpegRuntime ffmpegRuntime,
            VideoProcessExecutor processExecutor,
            TempStagingPort tempStagingPort
    ) {
        this(sourceInputResolver, ffmpegRuntime, processExecutor, tempStagingPort, null, null);
    }

    /**
     * 读取或按需生成指定秒数附近的 JPEG 缩略图。
     *
     * @param item 已校验可读的视频条目
     * @param requestedSeconds 目标时间点（秒）
     * @return JPEG 字节数组；若 ffmpeg 不可用或提取失败则为空
     */
    public Optional<byte[]> loadOrExtractFrame(MediaVideoItem item, long requestedSeconds) {
        if (item == null || ffmpegRuntime.isDisabled()) {
            return Optional.empty();
        }
        long clampedSeconds = clampSeconds(item, requestedSeconds);
        String cacheName = cacheFileName(item.getId(), item.getFileNodeId(), clampedSeconds);
        Path cacheDir = tempStagingPort.ensureDirectory(CACHE_SEGMENT);
        Path cacheFile = cacheDir.resolve(cacheName);
        Optional<byte[]> cached = readCachedBytes(cacheFile);
        if (cached.isPresent()) {
            return cached;
        }

        CompletableFuture<Optional<byte[]>> leader = new CompletableFuture<>();
        CompletableFuture<Optional<byte[]>> existing = inFlight.putIfAbsent(cacheName, leader);
        if (existing != null) {
            return existing.join();
        }

        boolean acquired = false;
        try {
            acquired = extractSlots.tryAcquire(SLOT_WAIT_MILLIS, TimeUnit.MILLISECONDS);
            if (!acquired) {
                leader.complete(Optional.empty());
                return Optional.empty();
            }
            Optional<byte[]> extracted = extractWithFallback(item, clampedSeconds, cacheDir, cacheFile);
            leader.complete(extracted);
            return extracted;
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            leader.complete(Optional.empty());
            return Optional.empty();
        } catch (RuntimeException ex) {
            leader.complete(Optional.empty());
            log.debug("视频预览帧提取异常: videoItemId={}, second={}, message={}",
                    item.getId(), clampedSeconds, ex.getMessage());
            return Optional.empty();
        } finally {
            if (!leader.isDone()) {
                leader.complete(Optional.empty());
            }
            if (acquired) {
                extractSlots.release();
            }
            inFlight.remove(cacheName, leader);
        }
    }

    private Optional<byte[]> extractWithFallback(
            MediaVideoItem item,
            long targetSeconds,
            Path cacheDir,
            Path cacheFile
    ) {
        Optional<byte[]> rechecked = readCachedBytes(cacheFile);
        if (rechecked.isPresent()) {
            return rechecked;
        }
        String demuxer = resolveSafeDemuxer(item);
        if (demuxer == null) {
            return Optional.empty();
        }
        String primaryInput = sourceInputResolver.resolveLocalInput(item.getOwnerUserId(), item.getFileNodeId());
        if (runFfmpegCapture(item.getId(), primaryInput, demuxer, targetSeconds, cacheFile)) {
            pruneCacheIfNeeded(cacheDir);
            return readCachedBytes(cacheFile);
        }
        // 宿主机本地运行后端时，容器网络端点（如 http://omninest-minio:9000）不可解析；
        // 仅当主输入是 HTTP 地址且首次抽取失败时，再回退到本机进程输入重试一次。
        String effectiveInput = primaryInput;
        if (isHttpInput(primaryInput)) {
            String fallbackInput = sourceInputResolver.resolveFallbackProcessInput(
                    item.getOwnerUserId(), item.getFileNodeId());
            if (fallbackInput != null && !fallbackInput.isBlank() && !fallbackInput.equals(primaryInput)) {
                effectiveInput = fallbackInput;
                if (runFfmpegCapture(item.getId(), effectiveInput, demuxer, targetSeconds, cacheFile)) {
                    pruneCacheIfNeeded(cacheDir);
                    return readCachedBytes(cacheFile);
                }
            }
        }
        // 部分容器关键帧偏移或接近片尾时，指定时间点可能产不出帧；退回片头第 1 秒保底。
        if (targetSeconds > 1 && runFfmpegCapture(item.getId(), effectiveInput, demuxer, 1L, cacheFile)) {
            pruneCacheIfNeeded(cacheDir);
            return readCachedBytes(cacheFile);
        }
        tempStagingPort.deleteQuietly(cacheFile);
        return Optional.empty();
    }

    private String resolveSafeDemuxer(MediaVideoItem item) {
        String containerFormat = item.getContainerFormat();
        if (containerFormat != null && !containerFormat.isBlank()) {
            try {
                return VideoLiveInputFormats.requireDemuxer(containerFormat);
            } catch (RuntimeException ex) {
                log.debug("跳过不安全容器的视频预览帧抽取: videoItemId={}, container={}",
                        item.getId(), containerFormat);
                return null;
            }
        }
        // 历史未探测视频（container=null）仍禁止交由 ffmpeg 自动探测：
        // 必须同时通过「扩展名/MIME 白名单」与「真实文件头 512 字节非播放列表魔数校验」，
        // 再以显式 -f <demuxer> 喂给 ffmpeg。
        if (fileMetadataQueryService == null
                || fileProbeSourceService == null
                || item.getOwnerUserId() == null
                || item.getFileNodeId() == null) {
            log.debug("跳过未探测容器的视频预览帧抽取: videoItemId={}, container=null", item.getId());
            return null;
        }
        try {
            FileDescriptor descriptor = fileMetadataQueryService
                    .findOwnedActive(item.getOwnerUserId(), item.getFileNodeId())
                    .orElse(null);
            if (descriptor == null) {
                log.debug("未探测视频找不到关联文件节点，跳过预览帧抽取: videoItemId={}", item.getId());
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
                log.debug("未探测视频无法读取文件头部魔数，拒绝预览帧抽取: videoItemId={}", item.getId());
                return null;
            }
            VideoLiveInputFormats.rejectPlaylistHeader(header.get(), header.get().length);
            return demuxer;
        } catch (RuntimeException ex) {
            log.debug("未探测容器视频未通过安全解封装校验，跳过预览帧抽取: videoItemId={}, message={}",
                    item.getId(), ex.getMessage());
            return null;
        }
    }

    private boolean runFfmpegCapture(
            UUID videoItemId,
            String input,
            String demuxer,
            long second,
            Path targetFile
    ) {
        if (input == null || input.isBlank()) {
            return false;
        }
        Path tempOutput = tempStagingPort.createTempFile(CACHE_SEGMENT, "frame-tmp-", ".jpg");
        try {
            List<String> command = new ArrayList<>();
            command.add("ffmpeg");
            command.add("-y");
            command.add("-loglevel");
            command.add("error");
            command.add("-protocol_whitelist");
            command.add(ffmpegRuntime.protocolWhitelist(input));
            // 强制指定探测落库的安全解封装器，阻断伪装为 .mp4 的 HLS/DASH/concat 触发 SSRF/LFI。
            command.add("-f");
            command.add(demuxer);
            if (second > 0) {
                command.add("-ss");
                command.add(Long.toString(second));
            }
            command.add("-i");
            command.add(input);
            command.add("-an");
            command.add("-sn");
            command.add("-dn");
            command.add("-threads");
            command.add("2");
            command.add("-frames:v");
            command.add("1");
            command.add("-vf");
            command.add(THUMBNAIL_SCALE);
            command.add("-q:v");
            command.add("5");
            command.add("-update");
            command.add("1");
            command.add("-f");
            command.add("image2");
            command.add(tempOutput.toAbsolutePath().toString());

            VideoProcessExecutor.Result result = processExecutor.execute(command, EXTRACT_TIMEOUT);
            if (!result.succeeded() || !Files.isRegularFile(tempOutput) || Files.size(tempOutput) == 0) {
                log.warn("视频预览帧提取失败: videoItemId={}, second={}, exitCode={}, timedOut={}, summary={}",
                        videoItemId, second, result.exitCode(), result.timedOut(),
                        summarizeFailureOutput(result.output()));
                tempStagingPort.deleteQuietly(tempOutput);
                return false;
            }
            Files.move(tempOutput, targetFile, StandardCopyOption.REPLACE_EXISTING);
            return Files.isRegularFile(targetFile) && Files.size(targetFile) > 0;
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            tempStagingPort.deleteQuietly(tempOutput);
            return false;
        } catch (IOException ex) {
            tempStagingPort.deleteQuietly(tempOutput);
            log.debug("写入视频预览帧缓存失败: target={}, message={}",
                    targetFile.getFileName(), ex.getMessage());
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

    /**
     * 截断并脱敏 ffmpeg 错误输出，避免把带签名的预签名 URL 或完整敏感路径写入日志。
     */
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

    private Optional<byte[]> readCachedBytes(Path cacheFile) {
        try {
            if (!Files.isRegularFile(cacheFile) || Files.size(cacheFile) == 0) {
                return Optional.empty();
            }
            return Optional.of(Files.readAllBytes(cacheFile));
        } catch (IOException ex) {
            log.debug("读取视频预览帧缓存失败: file={}, message={}",
                    cacheFile.getFileName(), ex.getMessage());
            return Optional.empty();
        }
    }

    private void pruneCacheIfNeeded(Path cacheDir) {
        try (Stream<Path> listing = Files.list(cacheDir)) {
            List<Path> files = listing
                    .filter(Files::isRegularFile)
                    .filter(path -> path.getFileName().toString().endsWith(".jpg"))
                    .toList();
            if (files.size() <= MAX_CACHED_FILES) {
                return;
            }
            int excess = files.size() - MAX_CACHED_FILES;
            files.stream()
                    .sorted(Comparator.comparing(this::lastModifiedTimeSafely))
                    .limit(excess)
                    .forEach(tempStagingPort::deleteQuietly);
        } catch (IOException ex) {
            log.debug("清理视频预览帧缓存目录忽略: message={}", ex.getMessage());
        }
    }

    private FileTime lastModifiedTimeSafely(Path path) {
        try {
            return Files.getLastModifiedTime(path);
        } catch (IOException ex) {
            return FileTime.fromMillis(0);
        }
    }

    private long clampSeconds(MediaVideoItem item, long requestedSeconds) {
        long clamped = Math.max(0L, Math.min(requestedSeconds, MAX_POSITION_SECONDS));
        Integer duration = item.getDurationSeconds();
        if (duration != null && duration > 2) {
            return Math.min(clamped, Math.max(1L, duration.longValue() - 1L));
        }
        return clamped;
    }

    private String cacheFileName(UUID videoItemId, UUID fileNodeId, long second) {
        return videoItemId + "_" + fileNodeId + "_" + second + ".jpg";
    }
}
