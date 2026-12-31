package com.omninest.modules.backdrop.service;

import com.omninest.common.concurrency.DistributedLock;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.processing.TempStagingPort;
import com.omninest.common.ratelimit.RateLimitService;
import com.omninest.modules.backdrop.config.BackdropRuntimeConfigService;
import com.omninest.modules.backdrop.domain.BackdropAsset;
import com.omninest.modules.backdrop.domain.BackdropAssetStatus;
import com.omninest.modules.backdrop.domain.BackdropMediaType;
import com.omninest.modules.backdrop.domain.BackdropWebPlaybackPolicy;
import com.omninest.modules.backdrop.dto.BackdropDtos.BackdropAssetDto;
import com.omninest.modules.backdrop.repository.BackdropAssetRepository;
import com.omninest.modules.file.dto.FileDownloadUrlDto;
import com.omninest.modules.file.service.DerivedAssetStorageService;
import com.omninest.modules.file.service.FileIngressStagingService;
import com.omninest.modules.file.service.FileQueryService;
import com.omninest.modules.quota.service.StorageQuotaService;
import com.omninest.modules.video.service.WebpThumbnailEncoder;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.io.UncheckedIOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.DigestInputStream;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Duration;
import java.time.Instant;
import java.util.Arrays;
import java.util.HexFormat;
import java.util.Iterator;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import javax.imageio.ImageIO;
import javax.imageio.ImageReader;
import javax.imageio.stream.ImageInputStream;
import lombok.extern.slf4j.Slf4j;
import net.coobird.thumbnailator.Thumbnails;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.dao.OptimisticLockingFailureException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.multipart.MultipartFile;

/**
 * 背景素材应用服务。
 *
 * <p>上传链路:限流 → 扩展名与大小校验 → staging 流式写入并计算 SHA-256 → 魔数校验 →
 * 用户级去重 → 数量预检 → 存储预留 → 事务内落行(PROCESSING) → 隔离桶暂存并受理
 * BACKDROP_SECURITY_SCAN 异步任务 → 立即返回 PROCESSING。Worker 扫描通过后由
 * {@link #completeStagedAsset} 发布对象与缩略图并置 READY;检测到威胁或重试耗尽则
 * 标记 FAILED、释放预留并通知用户。进程崩溃窗口由对账任务兜底。</p>
 *
 * @author OmniNest
 */
@Slf4j
@Service
public class BackdropAssetService {

    private static final String RESOURCE_TYPE = "BACKDROP";
    // 包内共享：对账服务按派生路径定位原始节点回填引用。
    static final String ASSET_TYPE_ORIGINAL = "ORIGINAL";
    static final String ASSET_TYPE_PLAYBACK = "PLAYBACK";
    static final String ASSET_TYPE_THUMBNAIL = "THUMBNAIL";
    // 包内共享：对账服务自愈素材时需要按同一预留口径结算配额。
    static final String RESERVATION_SOURCE_TYPE = "BACKDROP_UPLOAD";
    private static final String ORIGINAL_BASE_NAME = "original";
    private static final String THUMBNAIL_BASE_NAME = "thumbnail";

    private static String originalFileName(String extension) {
        return ORIGINAL_BASE_NAME + "." + extension;
    }
    private static final String DEFAULT_TITLE = "背景素材";
    private static final Set<String> IMAGE_EXTENSIONS = Set.of("jpg", "jpeg", "png", "webp", "gif");
    private static final Set<String> VIDEO_EXTENSIONS = Set.of("mp4", "webm", "mov", "m4v");
    /** 允许的 ISO-BMFF 视频主品牌白名单，排除 HEIC/AVIF/M4A 等非壁纸视频容器。 */
    private static final Set<String> MP4_VIDEO_MAJOR_BRANDS = Set.of(
            "isom", "iso2", "iso3", "iso4", "iso5", "iso6",
            "mp41", "mp42", "avc1", "M4V ", "m4v ", "dash",
            "msnv", "f4v ", "av01", "hev1", "hvc1", "3gp4", "3gp5", "3gp6", "mp71"
    );
    private static final String UPLOAD_LOCK_PREFIX = "omninest:backdrop:upload:user:";
    private static final Duration UPLOAD_LOCK_TTL = Duration.ofSeconds(30);
    private static final int STREAM_COPY_BUFFER_BYTES = 64 * 1024;
    private static final int THUMBNAIL_MAX_WIDTH = 1024;
    private static final int THUMBNAIL_MAX_HEIGHT = 1024;
    /** 解码前置上限：单边 16384、总像素 64MP，超过即拒绝，避免解压炸弹打爆 Worker。 */
    private static final int MAX_IMAGE_DIMENSION = 16384;
    private static final long MAX_IMAGE_PIXELS = 64_000_000L;
    private static final double THUMBNAIL_QUALITY = 0.82;
    private static final int THUMBNAIL_WEBP_QUALITY = 82;
    private static final Duration VIDEO_THUMBNAIL_TIMEOUT = Duration.ofSeconds(30);
    private static final Duration VIDEO_PLAYBACK_ENCODE_TIMEOUT = Duration.ofSeconds(90);
    private static final Duration VIDEO_CODEC_PROBE_TIMEOUT = Duration.ofSeconds(15);
    private static final Duration RESERVATION_TTL = Duration.ofHours(6);
    private static final Duration UPLOAD_RATE_WINDOW = Duration.ofHours(1);

    private final BackdropAssetRepository backdropAssetRepository;
    private final BackdropRuntimeConfigService runtimeConfigService;
    private final DerivedAssetStorageService derivedAssetStorageService;
    private final FileQueryService fileQueryService;
    private final StorageQuotaService storageQuotaService;
    private final FileIngressStagingService ingressStagingService;
    private final BackdropScanTaskService backdropScanTaskService;
    private final RateLimitService rateLimitService;
    private final BackdropVideoThumbnailExtractor videoThumbnailExtractor;
    private final TempStagingPort tempStagingPort;
    private final TransactionTemplate transactionTemplate;
    private final WebpThumbnailEncoder webpThumbnailEncoder;
    private final DistributedLock distributedLock;

    /**
     * 创建背景素材应用服务（兼容不注入 FFmpeg WebP 编码器与分布式锁的既有单元测试）。
     */
    public BackdropAssetService(
            BackdropAssetRepository backdropAssetRepository,
            BackdropRuntimeConfigService runtimeConfigService,
            DerivedAssetStorageService derivedAssetStorageService,
            FileQueryService fileQueryService,
            StorageQuotaService storageQuotaService,
            FileIngressStagingService ingressStagingService,
            BackdropScanTaskService backdropScanTaskService,
            RateLimitService rateLimitService,
            BackdropVideoThumbnailExtractor videoThumbnailExtractor,
            TempStagingPort tempStagingPort,
            PlatformTransactionManager transactionManager
    ) {
        this(
                backdropAssetRepository,
                runtimeConfigService,
                derivedAssetStorageService,
                fileQueryService,
                storageQuotaService,
                ingressStagingService,
                backdropScanTaskService,
                rateLimitService,
                videoThumbnailExtractor,
                tempStagingPort,
                transactionManager,
                null,
                null
        );
    }

    /**
     * 创建背景素材应用服务（兼容不注入分布式锁的既有单元测试）。
     */
    public BackdropAssetService(
            BackdropAssetRepository backdropAssetRepository,
            BackdropRuntimeConfigService runtimeConfigService,
            DerivedAssetStorageService derivedAssetStorageService,
            FileQueryService fileQueryService,
            StorageQuotaService storageQuotaService,
            FileIngressStagingService ingressStagingService,
            BackdropScanTaskService backdropScanTaskService,
            RateLimitService rateLimitService,
            BackdropVideoThumbnailExtractor videoThumbnailExtractor,
            TempStagingPort tempStagingPort,
            PlatformTransactionManager transactionManager,
            WebpThumbnailEncoder webpThumbnailEncoder
    ) {
        this(
                backdropAssetRepository,
                runtimeConfigService,
                derivedAssetStorageService,
                fileQueryService,
                storageQuotaService,
                ingressStagingService,
                backdropScanTaskService,
                rateLimitService,
                videoThumbnailExtractor,
                tempStagingPort,
                transactionManager,
                webpThumbnailEncoder,
                null
        );
    }

    /**
     * 创建背景素材应用服务。
     *
     * @param backdropAssetRepository 素材仓储
     * @param runtimeConfigService 运行时配置服务
     * @param derivedAssetStorageService 派生资产存储服务
     * @param fileQueryService 文件查询服务
     * @param storageQuotaService 存储配额服务
     * @param ingressStagingService 隔离暂存与扫描服务
     * @param backdropScanTaskService 扫描任务服务
     * @param rateLimitService 限流服务
     * @param videoThumbnailExtractor 视频抽帧器
     * @param tempStagingPort 临时文件端口
     * @param transactionManager 事务管理器
     * @param webpThumbnailEncoder 隔离的 FFmpeg WebP 缩略图编码器
     * @param distributedLock 用户级上传并发锁
     */
    @Autowired
    public BackdropAssetService(
            BackdropAssetRepository backdropAssetRepository,
            BackdropRuntimeConfigService runtimeConfigService,
            DerivedAssetStorageService derivedAssetStorageService,
            FileQueryService fileQueryService,
            StorageQuotaService storageQuotaService,
            FileIngressStagingService ingressStagingService,
            BackdropScanTaskService backdropScanTaskService,
            RateLimitService rateLimitService,
            BackdropVideoThumbnailExtractor videoThumbnailExtractor,
            TempStagingPort tempStagingPort,
            PlatformTransactionManager transactionManager,
            WebpThumbnailEncoder webpThumbnailEncoder,
            DistributedLock distributedLock
    ) {
        this.backdropAssetRepository = backdropAssetRepository;
        this.runtimeConfigService = runtimeConfigService;
        this.derivedAssetStorageService = derivedAssetStorageService;
        this.fileQueryService = fileQueryService;
        this.storageQuotaService = storageQuotaService;
        this.ingressStagingService = ingressStagingService;
        this.backdropScanTaskService = backdropScanTaskService;
        this.rateLimitService = rateLimitService;
        this.videoThumbnailExtractor = videoThumbnailExtractor;
        this.tempStagingPort = tempStagingPort;
        this.transactionTemplate = new TransactionTemplate(transactionManager);
        this.webpThumbnailEncoder = webpThumbnailEncoder;
        this.distributedLock = distributedLock;
    }

    /**
     * 查询用户的背景素材列表。
     *
     * @param ownerUserId 归属用户 ID
     * @return 按更新时间倒序的素材 DTO 列表
     */
    @Transactional(readOnly = true)
    public List<BackdropAssetDto> listAssets(UUID ownerUserId) {
        List<BackdropAsset> assets =
                backdropAssetRepository.findByOwnerUserIdOrderByUpdatedAtDesc(ownerUserId);
        Set<UUID> fileIds = assets.stream()
                .flatMap(asset -> Stream.of(asset.getFileNodeId(), asset.getThumbFileId()))
                .filter(Objects::nonNull)
                .collect(Collectors.toSet());
        // 原图与缩略图一次批量签名，避免每张壁纸 4 次单行查询。
        Map<UUID, FileDownloadUrlDto> urls = fileIds.isEmpty()
                ? Map.of()
                : fileQueryService.createDownloadUrlsAs(ownerUserId, fileIds);
        return assets.stream()
                .map(asset -> toDto(asset, urls))
                .toList();
    }

    /**
     * 上传背景素材,全链路同步完成。
     *
     * @param ownerUserId 归属用户 ID
     * @param file 上传文件
     * @return 素材 DTO(READY)
     */
    public BackdropAssetDto uploadAsset(UUID ownerUserId, MultipartFile file) {
        if (file == null || file.isEmpty()) {
            throw new BusinessException(ErrorCode.PARAM_ERROR, "背景素材文件不能为空");
        }
        if (!rateLimitService.tryAcquire(
                "backdrop:upload:" + ownerUserId, runtimeConfigService.uploadRatePerHour(), UPLOAD_RATE_WINDOW)) {
            throw new BusinessException(ErrorCode.RATE_LIMITED, "上传过于频繁，请稍后再试");
        }
        String clientExtension = extractClientExtension(file.getOriginalFilename());
        UUID assetId = UUID.randomUUID();
        Path stagingFile = null;
        try {
            stagingFile = tempStagingPort.createTempFile(
                    "backdrop", "backdrop-upload-", "." + clientExtension);
            long streamMaxBytes = VIDEO_EXTENSIONS.contains(clientExtension)
                    ? runtimeConfigService.maxVideoBytes()
                    : runtimeConfigService.maxImageBytes();
            StreamStageResult staged = copyToStagingBounded(file, stagingFile, streamMaxBytes, clientExtension);
            long writtenBytes = staged.writtenBytes();
            String sha256 = staged.sha256();
            DetectedMedia media = detectMedia(stagingFile, clientExtension);
            enforceSizeLimit(writtenBytes, media, clientExtension);
            return acceptStagedUpload(
                    ownerUserId, assetId, file.getOriginalFilename(), stagingFile, media, writtenBytes, sha256);
        } catch (IOException ex) {
            log.warn("背景素材读取失败: userId={}, assetId={}", ownerUserId, assetId, ex);
            safeReleaseReservation(assetId);
            throw new BusinessException(ErrorCode.FILE_UPLOAD_FAILED, "背景素材读取失败");
        } finally {
            deleteStagingQuietly(stagingFile);
        }
    }

    private StreamStageResult copyToStagingBounded(
            MultipartFile file, Path stagingFile, long streamMaxBytes, String clientExtension) throws IOException {
        byte[] headSample = new byte[32];
        int headCollected = 0;
        boolean magicChecked = false;
        long writtenBytes = 0L;
        try (InputStream input = file.getInputStream()) {
            MessageDigest digest = MessageDigest.getInstance("SHA-256");
            try (DigestInputStream digestInput = new DigestInputStream(input, digest);
                 OutputStream output = Files.newOutputStream(stagingFile)) {
                byte[] buffer = new byte[STREAM_COPY_BUFFER_BYTES];
                int read;
                while ((read = digestInput.read(buffer)) != -1) {
                    if (headCollected < headSample.length) {
                        int copyLen = Math.min(read, headSample.length - headCollected);
                        System.arraycopy(buffer, 0, headSample, headCollected, copyLen);
                        headCollected += copyLen;
                        if (!magicChecked && headCollected >= 12) {
                            magicChecked = true;
                            // 所有支持的格式魔数均在前 12 字节内确定：非法魔数或扩展名错配立刻终止，
                            // 避免大文件空写暂存盘并浪费 SHA-256 算力。
                            byte[] prefix = headCollected == headSample.length
                                    ? headSample
                                    : Arrays.copyOf(headSample, headCollected);
                            DetectedMedia earlyMedia = detectByMagic(prefix);
                            if (earlyMedia == null) {
                                throw new BusinessException(ErrorCode.BACKDROP_UNSUPPORTED_FORMAT,
                                        "仅支持 JPG/PNG/WebP/GIF 图片或 MP4/WebM/MOV 视频");
                            }
                            enforceExtensionMatchesMedia(earlyMedia, clientExtension);
                        }
                    }
                    writtenBytes += read;
                    if (writtenBytes > streamMaxBytes) {
                        throw new BusinessException(ErrorCode.BACKDROP_FILE_TOO_LARGE,
                                "背景素材文件过大,上限为 " + streamMaxBytes + " 字节");
                    }
                    output.write(buffer, 0, read);
                }
            }
            return new StreamStageResult(writtenBytes, HexFormat.of().formatHex(digest.digest()));
        } catch (NoSuchAlgorithmException ex) {
            throw new IllegalStateException("SHA-256 算法不可用", ex);
        }
    }

    private BackdropAssetDto acceptStagedUpload(
            UUID ownerUserId,
            UUID assetId,
            String originalFileName,
            Path stagingFile,
            DetectedMedia media,
            long writtenBytes,
            String sha256
    ) throws IOException {
        // 锁外快速预检：重复可用素材直接返回，明显超配额无需上传至对象存储。
        Optional<BackdropAsset> precheckExisting =
                backdropAssetRepository.findByOwnerUserIdAndSha256(ownerUserId, sha256);
        if (precheckExisting.isPresent()
                && (precheckExisting.get().getStatus() == BackdropAssetStatus.READY
                || precheckExisting.get().getStatus() == BackdropAssetStatus.PROCESSING)) {
            return toDto(precheckExisting.get());
        }
        long precheckCount = backdropAssetRepository.countByOwnerUserIdAndStatusNot(
                ownerUserId, BackdropAssetStatus.FAILED);
        if (precheckCount >= runtimeConfigService.maxAssetsPerUser()) {
            throw new BusinessException(ErrorCode.BACKDROP_QUOTA_EXCEEDED, "背景素材数量已达上限");
        }
        // 在锁外完成耗时对象存储上传，避免 30s 用户分布式锁在大视频上传期间过期失效；
        // sourceId 统一使用本次全新 assetId，避免中止/去重时留存的入库行在清道夫回收时误伤既有 FAILED 资产的新预留。
        UUID ingressItemId = ingressStagingService.stage(
                ownerUserId, "BACKDROP", assetId,
                originalFileName(media.extension()), media.mimeType(), stagingFile);
        String lockKey = UPLOAD_LOCK_PREFIX + ownerUserId;
        String lockToken = null;
        try {
            lockToken = acquireUserUploadLock(lockKey);
            return commitStagedUploadUnderLock(
                    ownerUserId, assetId, originalFileName, media, writtenBytes, sha256, ingressItemId);
        } catch (RuntimeException ex) {
            abortStagedIngressQuietly(ingressItemId, "BACKDROP_UPLOAD_ABORTED", "背景素材上传中止");
            throw ex;
        } finally {
            releaseUserUploadLock(lockKey, lockToken);
        }
    }

    private BackdropAssetDto commitStagedUploadUnderLock(
            UUID ownerUserId,
            UUID assetId,
            String originalFileName,
            DetectedMedia media,
            long writtenBytes,
            String sha256,
            UUID ingressItemId
    ) {
        Optional<BackdropAsset> existing =
                backdropAssetRepository.findByOwnerUserIdAndSha256(ownerUserId, sha256);
        if (existing.isPresent()) {
            BackdropAsset found = existing.get();
            if (found.getStatus() == BackdropAssetStatus.READY
                    || found.getStatus() == BackdropAssetStatus.PROCESSING) {
                abortStagedIngressQuietly(ingressItemId, "BACKDROP_UPLOAD_DEDUP", "重复背景素材已去重");
                return toDto(found);
            }
            // 曾发布 READY 并结算过配额（后经对账标 FAILED）的记录，其旧预留行仍为 COMMITTED；
            // 复用旧 assetId 会使 reserve/settle 空转绕过存储配额，必须删旧行并以新 assetId 建新预留。
            boolean previouslySettled =
                    storageQuotaService.settledBytes(RESERVATION_SOURCE_TYPE, found.getId()) > 0;
            if (!previouslySettled) {
                return reuseExistingAsset(ownerUserId, found, writtenBytes, media, ingressItemId);
            }
            retirePreviouslySettledFailedAsset(ownerUserId, found);
        }
        long usableCount = backdropAssetRepository.countByOwnerUserIdAndStatusNot(
                ownerUserId, BackdropAssetStatus.FAILED);
        if (usableCount >= runtimeConfigService.maxAssetsPerUser()) {
            throw new BusinessException(ErrorCode.BACKDROP_QUOTA_EXCEEDED, "背景素材数量已达上限");
        }
        storageQuotaService.reserve(
                ownerUserId, RESERVATION_SOURCE_TYPE, assetId, writtenBytes, Instant.now().plus(RESERVATION_TTL));
        try {
            BackdropAsset processing = transactionTemplate.execute(status -> {
                long lockedCount = backdropAssetRepository.countByOwnerUserIdAndStatusNot(
                        ownerUserId, BackdropAssetStatus.FAILED);
                if (lockedCount >= runtimeConfigService.maxAssetsPerUser()) {
                    throw new BusinessException(ErrorCode.BACKDROP_QUOTA_EXCEEDED, "背景素材数量已达上限");
                }
                BackdropAsset created = buildNewAsset(
                        ownerUserId, assetId, originalFileName, media, writtenBytes, sha256);
                BackdropAsset saved = backdropAssetRepository.save(created);
                backdropScanTaskService.enqueueScanTask(
                        ownerUserId, assetId, ingressItemId, originalFileName(media.extension()));
                return saved;
            });
            safeExtendReservation(assetId);
            BackdropAsset resolved = processing != null
                    ? processing
                    : backdropAssetRepository.findById(assetId)
                            .orElseThrow(() -> new BusinessException(ErrorCode.BACKDROP_NOT_FOUND, "背景素材不存在"));
            log.info("背景素材上传受理安全扫描: userId={}, assetId={}, mediaType={}, size={}",
                    ownerUserId, assetId, media.mediaType(), writtenBytes);
            return toDto(resolved);
        } catch (DataIntegrityViolationException ex) {
            // 并发上传同 SHA-256 素材命中唯一索引时释放本次预留，仅当已有记录处于可用/处理中时直接返回。
            compensateFailedUpload(ownerUserId, assetId, ingressItemId);
            Optional<BackdropAsset> concurrentExisting =
                    backdropAssetRepository.findByOwnerUserIdAndSha256(ownerUserId, sha256);
            if (concurrentExisting.isPresent()
                    && concurrentExisting.get().getStatus() != BackdropAssetStatus.FAILED) {
                return toDto(concurrentExisting.get());
            }
            throw new BusinessException(ErrorCode.FILE_UPLOAD_FAILED, "背景素材处理失败");
        } catch (RuntimeException ex) {
            compensateFailedUpload(ownerUserId, assetId, ingressItemId);
            if (ex instanceof BusinessException businessException) {
                throw businessException;
            }
            log.warn("背景素材上传受理失败: userId={}, assetId={}", ownerUserId, assetId, ex);
            throw new BusinessException(ErrorCode.FILE_UPLOAD_FAILED, "背景素材处理失败");
        }
    }

    private void retirePreviouslySettledFailedAsset(UUID ownerUserId, BackdropAsset failed) {
        UUID oldFileNodeId = failed.getFileNodeId();
        UUID oldPlaybackFileId = failed.getPlaybackFileId();
        UUID oldThumbFileId = failed.getThumbFileId();
        transactionTemplate.executeWithoutResult(status -> {
            backdropScanTaskService.cancelActiveScanTasks(ownerUserId, failed.getId());
            backdropAssetRepository.delete(failed);
            backdropAssetRepository.flush();
            registerAfterCommitCleanup(() -> {
                deleteDerivedQuietly(ownerUserId, oldFileNodeId);
                deleteDerivedQuietly(ownerUserId, oldPlaybackFileId);
                deleteDerivedQuietly(ownerUserId, oldThumbFileId);
            });
        });
    }

    private void safeExtendReservation(UUID assetId) {
        try {
            storageQuotaService.extendReservation(
                    RESERVATION_SOURCE_TYPE, assetId, Instant.now().plus(RESERVATION_TTL));
        } catch (RuntimeException ex) {
            // 预留刚刚在数毫秒前以 6 小时 TTL 创建，续期瞬态失败绝不能回滚已受理的扫描任务。
            log.warn("背景素材配额预留续期失败（忽略，沿用初始 TTL）: assetId={}", assetId, ex);
        }
    }

    private String acquireUserUploadLock(String lockKey) {
        if (distributedLock == null) {
            return null;
        }
        String token = distributedLock.newToken();
        if (!distributedLock.tryLock(lockKey, token, UPLOAD_LOCK_TTL)) {
            throw new BusinessException(ErrorCode.RATE_LIMITED, "正在处理您的另一份壁纸上传，请稍后重试");
        }
        return token;
    }

    private void releaseUserUploadLock(String lockKey, String token) {
        if (distributedLock == null || token == null) {
            return;
        }
        try {
            distributedLock.unlock(lockKey, token);
        } catch (RuntimeException ex) {
            log.warn("背景素材上传分布式锁释放失败: lockKey={}", lockKey, ex);
        }
    }

    /**
     * 删除背景素材。
     * 数据行与配额先在同一事务内处理(DB-first),对象删除在事务提交后执行,
     * 对象删除失败时由对账任务清理孤儿节点。
     *
     * @param ownerUserId 归属用户 ID
     * @param assetId 素材 ID
     */
    public void deleteAsset(UUID ownerUserId, UUID assetId) {
        transactionTemplate.executeWithoutResult(status -> {
            BackdropAsset asset = backdropAssetRepository.findByIdAndOwnerUserId(assetId, ownerUserId)
                    .orElseThrow(() -> new BusinessException(ErrorCode.BACKDROP_NOT_FOUND, "背景素材不存在"));
            backdropAssetRepository.delete(asset);
            if (asset.getStatus() == BackdropAssetStatus.PROCESSING) {
                backdropScanTaskService.cancelActiveScanTasks(ownerUserId, assetId);
                // 预留释放移至提交后独立执行，避免底层异常把当前删除事务污染为 rollback-only。
                registerAfterCommitCleanup(() -> safeReleaseReservation(assetId));
            } else if (asset.getStatus() == BackdropAssetStatus.READY) {
                // 只退还 READY 素材真正结算进 used_bytes 的部分：扫描失败的素材预留已释放且从未加计，
                // 按 fileSize 扣减会凭空减少用户已用配额。
                long settledBytes = storageQuotaService.settledBytes(RESERVATION_SOURCE_TYPE, assetId);
                if (settledBytes > 0) {
                    // 必须走配额服务而不是命令端口：直接改库会漏掉用户资料缓存失效，
                    // 用户在配额恢复前仍看到旧的已用容量。
                    storageQuotaService.decrementUsage(ownerUserId, settledBytes);
                }
            }
            registerAfterCommitCleanup(() -> {
                deleteDerivedQuietly(ownerUserId, asset.getFileNodeId());
                deleteDerivedQuietly(ownerUserId, asset.getPlaybackFileId());
                deleteDerivedQuietly(ownerUserId, asset.getThumbFileId());
            });
        });
        log.info("背景素材已删除: userId={}, assetId={}", ownerUserId, assetId);
    }

    /**
     * 注册提交后清理动作。
     *
     * <p>事务同步器只允许在活动事务中注册；从无事务上下文调用（例如补偿路径、测试或
     * 未来被非事务入口复用）会直接抛 {@link IllegalStateException}。这里统一收敛为
     * “有事务则提交后执行，无事务则立即执行”，避免调用点各自复制守卫而漏改。</p>
     *
     * @param action 清理动作
     */
    private void registerAfterCommitCleanup(Runnable action) {
        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
            action.run();
            return;
        }
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCommit() {
                action.run();
            }
        });
    }

    /**
     * 删除当前用户全部背景素材。DB-first,单条失败不中断其余删除。
     *
     * @param ownerUserId 归属用户 ID
     * @return 删除结果:成功与失败条数
     */
    public DeleteAllResult deleteAllAssets(UUID ownerUserId) {
        List<UUID> assetIds = backdropAssetRepository.findByOwnerUserIdOrderByUpdatedAtDesc(ownerUserId)
                .stream()
                .map(BackdropAsset::getId)
                .toList();
        int deleted = 0;
        int failed = 0;
        for (UUID assetId : assetIds) {
            try {
                deleteAsset(ownerUserId, assetId);
                deleted++;
            } catch (BusinessException ex) {
                if (ex.errorCode().getCode() == ErrorCode.BACKDROP_NOT_FOUND.getCode()) {
                    continue;
                }
                failed++;
                log.warn("背景素材批量删除单项失败: userId={}, assetId={}, code={}",
                        ownerUserId, assetId, ex.errorCode().getCode());
            } catch (RuntimeException ex) {
                failed++;
                log.warn("背景素材批量删除单项异常: userId={}, assetId={}", ownerUserId, assetId, ex);
            }
        }
        log.info("背景素材批量删除完成: userId={}, requested={}, deleted={}, failed={}",
                ownerUserId, assetIds.size(), deleted, failed);
        return new DeleteAllResult(deleted, failed);
    }

    /**
     * 批量清空结果。
     *
     * @param deleted 成功删除数量
     * @param failed 失败数量
     */
    public record DeleteAllResult(int deleted, int failed) {
    }

    private BackdropAssetDto reuseExistingAsset(
            UUID ownerUserId, BackdropAsset existing, long contentBytes, DetectedMedia media, UUID ingressItemId) {
        // sha256 去重复活 FAILED 行同样会转为可用素材，必须与全新上传同口径校验数量上限
        // 并预留配额；此前直接复活既绕过 maxAssetsPerUser，又因缺少预留行使结算空转。
        long usableCount = backdropAssetRepository.countByOwnerUserIdAndStatusNot(
                ownerUserId, BackdropAssetStatus.FAILED);
        if (usableCount >= runtimeConfigService.maxAssetsPerUser()) {
            throw new BusinessException(ErrorCode.BACKDROP_QUOTA_EXCEEDED, "背景素材数量已达上限");
        }
        storageQuotaService.reserve(
                ownerUserId, RESERVATION_SOURCE_TYPE, existing.getId(),
                contentBytes, Instant.now().plus(RESERVATION_TTL));
        try {
            UUID oldFileNodeId = existing.getFileNodeId();
            UUID oldPlaybackFileId = existing.getPlaybackFileId();
            UUID oldThumbFileId = existing.getThumbFileId();
            // 状态翻转、取消遗留旧任务与新扫描入队在同一事务内原子提交，
            // 防止入队复用到旧 RUNNING 任务后被旧 Worker 覆盖回 FAILED。
            BackdropAsset saved = transactionTemplate.execute(status -> {
                long lockedCount = backdropAssetRepository.countByOwnerUserIdAndStatusNot(
                        ownerUserId, BackdropAssetStatus.FAILED);
                if (lockedCount >= runtimeConfigService.maxAssetsPerUser()) {
                    throw new BusinessException(ErrorCode.BACKDROP_QUOTA_EXCEEDED, "背景素材数量已达上限");
                }
                backdropScanTaskService.cancelActiveScanTasks(ownerUserId, existing.getId());
                existing.setFileNodeId(null);
                existing.setPlaybackFileId(null);
                existing.setThumbFileId(null);
                existing.setFailReason(null);
                existing.setStatus(BackdropAssetStatus.PROCESSING);
                BackdropAsset merged = backdropAssetRepository.save(existing);
                backdropScanTaskService.enqueueScanTask(
                        ownerUserId, existing.getId(), ingressItemId, originalFileName(media.extension()));
                registerAfterCommitCleanup(() -> {
                    deleteDerivedQuietly(ownerUserId, oldFileNodeId);
                    deleteDerivedQuietly(ownerUserId, oldPlaybackFileId);
                    deleteDerivedQuietly(ownerUserId, oldThumbFileId);
                });
                return merged;
            });
            safeExtendReservation(existing.getId());
            log.info("背景素材重新受理安全扫描: userId={}, assetId={}", ownerUserId, existing.getId());
            return toDto(saved != null ? saved : existing);
        } catch (OptimisticLockingFailureException ex) {
            // 并发重试已被另一请求接管：仅释放本次孤儿暂存对象，不得释放已接管请求的配额预留。
            releaseIngressObjectQuietly(ingressItemId);
            Optional<BackdropAsset> latest = backdropAssetRepository.findById(existing.getId());
            if (latest.isPresent() && latest.get().getStatus() != BackdropAssetStatus.FAILED) {
                return toDto(latest.get());
            }
            safeReleaseReservation(existing.getId());
            throw new BusinessException(ErrorCode.FILE_UPLOAD_FAILED, "背景素材状态已变化，请稍后重试");
        } catch (RuntimeException ex) {
            safeReleaseReservation(existing.getId());
            releaseIngressObjectQuietly(ingressItemId);
            if (ex instanceof BusinessException businessException) {
                throw businessException;
            }
            log.warn("背景素材重新受理失败,保留 FAILED 状态等待重试: userId={}, assetId={}",
                    ownerUserId, existing.getId(), ex);
            throw new BusinessException(ErrorCode.FILE_UPLOAD_FAILED, "背景素材处理失败");
        }
    }

    private BackdropAsset buildNewAsset(
            UUID ownerUserId, UUID assetId, String clientFileName,
            DetectedMedia media, long sizeBytes, String sha256) {
        BackdropAsset asset = new BackdropAsset();
        asset.setId(assetId);
        asset.setOwnerUserId(ownerUserId);
        asset.setTitle(resolveTitle(clientFileName));
        asset.setMediaType(media.mediaType());
        asset.setFileSize(sizeBytes);
        asset.setSha256(sha256);
        return asset;
    }

    /**
     * 发布收尾:基于 freshly 加载的实例做且仅做一次 merge 保存,写入节点引用与 READY 状态。
     * 关键约束:实体带 @Version,连续对同一游离引用多次 save 会因版本不递增触发 StaleObjectState。
     */
    private FinalizeResult finalizePublishedAsset(
            UUID ownerUserId, UUID assetId, UUID fileNodeId, UUID playbackFileId,
            UUID thumbFileId, ImageDimensions dimensions, String videoCodec) {
        BackdropAsset asset = backdropAssetRepository.findById(assetId)
                .filter(candidate -> Objects.equals(candidate.getOwnerUserId(), ownerUserId))
                .orElseThrow(() -> new BusinessException(ErrorCode.BACKDROP_NOT_FOUND, "背景素材不存在"));
        if (asset.getStatus() == BackdropAssetStatus.READY) {
            return new FinalizeResult(asset, false);
        }
        if (asset.getStatus() != BackdropAssetStatus.PROCESSING) {
            // 慢 Worker 在任务已进死信释放配额后回写：拒绝将 FAILED 复活成 READY，交由上层回收本次派生节点。
            throw new BusinessException(ErrorCode.BACKDROP_SCAN_FAILED, "背景素材已处于终态，拒绝覆盖发布");
        }
        asset.setFileNodeId(fileNodeId);
        asset.setPlaybackFileId(playbackFileId);
        asset.setThumbFileId(thumbFileId);
        asset.setVideoCodec(videoCodec);
        asset.setFailReason(null);
        asset.setStatus(BackdropAssetStatus.READY);
        if (dimensions != null) {
            asset.setWidth(dimensions.width());
            asset.setHeight(dimensions.height());
        }
        return new FinalizeResult(backdropAssetRepository.save(asset), true);
    }

    private ImageDimensions readImageDimensions(Path stagingFile, DetectedMedia media) {
        if (media.mediaType() == BackdropMediaType.VIDEO) {
            return null;
        }
        try (ImageInputStream input =
                     ImageIO.createImageInputStream(stagingFile.toFile())) {
            if (input == null) {
                return null;
            }
            Iterator<ImageReader> readers = ImageIO.getImageReaders(input);
            if (!readers.hasNext()) {
                return null;
            }
            ImageReader reader = readers.next();
            try {
                reader.setInput(input, true, true);
                int width = reader.getWidth(0);
                int height = reader.getHeight(0);
                if (width <= 0 || height <= 0
                        || width > MAX_IMAGE_DIMENSION || height > MAX_IMAGE_DIMENSION
                        || (long) width * height > MAX_IMAGE_PIXELS) {
                    throw new BusinessException(ErrorCode.FILE_SIZE_EXCEEDED, "图片分辨率超过壁纸上限");
                }
                return new ImageDimensions(width, height);
            } finally {
                reader.dispose();
            }
        } catch (BusinessException ex) {
            throw ex;
        } catch (IOException | RuntimeException ex) {
            log.debug("背景素材尺寸解析失败: extension={}, message={}", media.extension(), ex.getMessage());
            return null;
        }
    }

    /**
     * 为视频生成 ≤1080p 播放衍生文件,降低客户端解码成本;失败不阻断上传。
     *
     * <p>当前有意不接线:壁纸按原片播放,见 {@code completeStagedAsset} 的 playbackFileId 传空。
     * 保留该实现供后续按素材生成兼容版本时复用,删除前需先确认 Web 端兼容策略定稿。</p>
     */
    /**
     * 探测视频编码名，仅用于客户端 Web 端可播提示；图片与探测失败返回空，不影响发布结果。
     */
    private String probeVideoCodecForNotice(Path stagingFile, DetectedMedia media) {
        if (media.mediaType() != BackdropMediaType.VIDEO) {
            return null;
        }
        return videoThumbnailExtractor.probeVideoCodec(stagingFile, VIDEO_CODEC_PROBE_TIMEOUT).orElse(null);
    }

    private UUID generateAndStorePlayback(
            UUID ownerUserId, UUID assetId, Path stagingFile, DetectedMedia media, UUID publishedNodeId) {
        if (media.mediaType() != BackdropMediaType.VIDEO) {
            return null;
        }
        Path playbackFile = null;
        try {
            Optional<Path> scaled = videoThumbnailExtractor.scaleForWallpaperPlayback(
                    stagingFile, VIDEO_PLAYBACK_ENCODE_TIMEOUT);
            if (scaled.isEmpty()) {
                return null;
            }
            playbackFile = scaled.get();
            return derivedAssetStorageService.store(
                    ownerUserId, RESOURCE_TYPE, assetId, ASSET_TYPE_PLAYBACK,
                    "playback.mp4", "video/mp4", playbackFile);
        } catch (RuntimeException ex) {
            log.warn("壁纸播放衍生存储失败,回退原始视频: userId={}, assetId={}",
                    ownerUserId, assetId, ex);
            return null;
        } finally {
            tempStagingPort.deleteQuietly(playbackFile);
        }
    }

    private UUID generateAndStoreThumbnail(
            UUID ownerUserId, UUID assetId, Path stagingFile, DetectedMedia media, UUID publishedNodeId) {
        if (media.mediaType() == BackdropMediaType.VIDEO) {
            return generateAndStoreVideoThumbnail(ownerUserId, assetId, stagingFile, publishedNodeId);
        }
        if (media.mediaType() != BackdropMediaType.IMAGE
                && media.mediaType() != BackdropMediaType.GIF) {
            return null;
        }
        Path intermediatePng = null;
        Path thumbnailFile = null;
        try {
            String format = "jpg";
            String mimeType = "image/jpeg";
            if (isWebpEnabled()) {
                intermediatePng = tempStagingPort.createTempFile(
                        "backdrop", "backdrop-thumb-stage-", ".png");
                Thumbnails.of(stagingFile.toFile())
                        .size(THUMBNAIL_MAX_WIDTH, THUMBNAIL_MAX_HEIGHT)
                        .keepAspectRatio(true)
                        .outputFormat("png")
                        .toFile(intermediatePng.toFile());
                Path webpFile = tempStagingPort.createTempFile(
                        "backdrop", "backdrop-thumb-", ".webp");
                // 先挂入 thumbnailFile，保证 encode 抛出异常时 finally 也能回收临时文件。
                thumbnailFile = webpFile;
                if (webpThumbnailEncoder.encode(intermediatePng, webpFile, THUMBNAIL_WEBP_QUALITY)) {
                    format = "webp";
                    mimeType = "image/webp";
                } else {
                    tempStagingPort.deleteQuietly(webpFile);
                    thumbnailFile = null;
                    log.debug("壁纸 WebP 缩略图子进程编码失败，自动回退 JPEG: assetId={}", assetId);
                    thumbnailFile = tempStagingPort.createTempFile(
                            "backdrop", "backdrop-thumb-", ".jpg");
                    Thumbnails.of(intermediatePng.toFile())
                            .scale(1.0)
                            .outputQuality(THUMBNAIL_QUALITY)
                            .outputFormat("jpg")
                            .toFile(thumbnailFile.toFile());
                }
            } else {
                thumbnailFile = tempStagingPort.createTempFile(
                        "backdrop", "backdrop-thumb-", ".jpg");
                Thumbnails.of(stagingFile.toFile())
                        .size(THUMBNAIL_MAX_WIDTH, THUMBNAIL_MAX_HEIGHT)
                        .keepAspectRatio(true)
                        .outputQuality(THUMBNAIL_QUALITY)
                        .outputFormat("jpg")
                        .toFile(thumbnailFile.toFile());
            }
            return derivedAssetStorageService.store(
                    ownerUserId, RESOURCE_TYPE, assetId, ASSET_TYPE_THUMBNAIL,
                    THUMBNAIL_BASE_NAME + "." + format,
                    mimeType, thumbnailFile);
        } catch (IOException ex) {
            throw new UncheckedIOException("背景素材缩略图生成失败", ex);
        } finally {
            tempStagingPort.deleteQuietly(intermediatePng);
            tempStagingPort.deleteQuietly(thumbnailFile);
        }
    }

    /**
     * 提取视频首帧作为预览缩略图。抽帧失败不阻断上传主流程,仅返回空并保留占位预览。
     */
    private UUID generateAndStoreVideoThumbnail(
            UUID ownerUserId, UUID assetId, Path stagingFile, UUID publishedNodeId) {
        Path thumbnailFile = null;
        try {
            Optional<Path> extracted = videoThumbnailExtractor.extractFirstFrame(
                    stagingFile, VIDEO_THUMBNAIL_TIMEOUT);
            if (extracted.isEmpty()) {
                return null;
            }
            thumbnailFile = extracted.get();
            return derivedAssetStorageService.store(
                    ownerUserId, RESOURCE_TYPE, assetId, ASSET_TYPE_THUMBNAIL,
                    THUMBNAIL_BASE_NAME + ".jpg",
                    "image/jpeg", thumbnailFile);
        } catch (RuntimeException ex) {
            log.warn("背景视频缩略图生成失败,保留无预览状态: userId={}, assetId={}",
                    ownerUserId, assetId, ex);
            return null;
        } finally {
            tempStagingPort.deleteQuietly(thumbnailFile);
        }
    }

    private void compensateFailedUpload(UUID ownerUserId, UUID assetId, UUID ingressItemId) {
        safeReleaseReservation(assetId);
        // 暂存对象清理与数据库补偿彼此隔离：对象存储故障绝不能跳过数据库行回滚导致僵尸 PROCESSING。
        abortStagedIngressQuietly(ingressItemId, "BACKDROP_UPLOAD_ABORTED", "背景素材上传补偿");
        try {
            backdropAssetRepository.findById(assetId).ifPresent(asset -> {
                deleteDerivedQuietly(ownerUserId, asset.getFileNodeId());
                deleteDerivedQuietly(ownerUserId, asset.getPlaybackFileId());
                deleteDerivedQuietly(ownerUserId, asset.getThumbFileId());
                backdropAssetRepository.delete(asset);
            });
        } catch (RuntimeException ex) {
            log.warn("背景素材上传数据库补偿失败,等待对账兜底: userId={}, assetId={}", ownerUserId, assetId, ex);
        }
    }

    private void abortStagedIngressQuietly(UUID ingressItemId, String errorCode, String summary) {
        if (ingressItemId == null) {
            return;
        }
        try {
            ingressStagingService.markAborted(ingressItemId, errorCode, summary);
        } catch (RuntimeException ex) {
            log.warn("背景素材入库记录中止标记失败: ingressItemId={}", ingressItemId, ex);
        }
        releaseIngressObjectQuietly(ingressItemId);
    }

    private void releaseIngressObjectQuietly(UUID ingressItemId) {
        if (ingressItemId == null) {
            return;
        }
        try {
            ingressStagingService.releaseObject(ingressItemId);
        } catch (RuntimeException ex) {
            log.warn("背景素材隔离对象补偿清理失败,等待清道夫兜底: ingressItemId={}", ingressItemId, ex);
        }
    }

    private void deleteDerivedQuietly(UUID ownerUserId, UUID fileNodeId) {
        if (fileNodeId == null) {
            return;
        }
        try {
            derivedAssetStorageService.deleteOwned(ownerUserId, fileNodeId);
        } catch (RuntimeException ex) {
            log.warn("背景派生对象删除失败,等待对账兜底: userId={}, fileNodeId={}", ownerUserId, fileNodeId, ex);
        }
    }

    private void safeReleaseReservation(UUID assetId) {
        try {
            storageQuotaService.releaseReservation(RESERVATION_SOURCE_TYPE, assetId);
        } catch (RuntimeException ex) {
            log.warn("背景素材配额预留释放失败: assetId={}", assetId, ex);
        }
    }

    /**
     * 完成暂存素材的发布:读取暂存对象、存储原始节点、生成缩略图并置 READY。
     * 由安全扫描 Worker 在扫描通过后调用;失败时清理本次派生节点、标记 FAILED 并释放预留。
     *
     * @param ownerUserId 归属用户 ID
     * @param assetId 素材 ID
     * @param ingressItemId 入库记录 ID
     * @param originalFileName 暂存对象原始文件名
     */
    public void completeStagedAsset(UUID ownerUserId, UUID assetId, UUID ingressItemId, String originalFileName) {
        Path stagingFile = null;
        UUID publishedNodeId = null;
        UUID thumbNodeId = null;
        try {
            stagingFile = ingressStagingService.copyToTempFile(ingressItemId);
            DetectedMedia media = detectMedia(stagingFile, extensionOf(originalFileName));
            // 先只读文件头校验像素上限，再落原片与生成缩略图。
            ImageDimensions dimensions = readImageDimensions(stagingFile, media);
            publishedNodeId = derivedAssetStorageService.store(
                    ownerUserId, RESOURCE_TYPE, assetId, ASSET_TYPE_ORIGINAL,
                    originalFileName, media.mimeType(), stagingFile);
            // 不做服务端降质衍生:壁纸默认原片,由客户端可选本地缓存。
            thumbNodeId = generateAndStoreThumbnail(
                    ownerUserId, assetId, stagingFile, media, publishedNodeId);
            String videoCodec = probeVideoCodecForNotice(stagingFile, media);
            UUID publishedOriginalId = publishedNodeId;
            UUID publishedThumbId = thumbNodeId;
            // 资产置 READY、配额结算与入库记录置可用必须同生共死：
            // 任何一步失败都要整体回滚到 PROCESSING，后续 catch 才能安全地把资产置 FAILED。
            FinalizeResult finalizeResult = transactionTemplate.execute(status -> {
                FinalizeResult result = finalizePublishedAsset(
                        ownerUserId, assetId, publishedOriginalId, null, publishedThumbId,
                        dimensions, videoCodec);
                if (!result.newlyPublished()) {
                    // 并发 Worker 已先一步完成发布：直接短路跳过重复结算与入库状态覆盖。
                    return result;
                }
                storageQuotaService.settleReservation(
                        RESERVATION_SOURCE_TYPE, assetId, result.asset().getFileSize());
                ingressStagingService.markAvailableWithinTransaction(ingressItemId, publishedOriginalId);
                return result;
            });
            if (finalizeResult != null && !finalizeResult.newlyPublished()) {
                // 仅回收未被线上 READY 资产引用的异格式冗余派生节点（如 jpg 回退缩略图 vs webp 缩略图），
                // 并释放本次重复任务的隔离暂存对象。
                BackdropAsset liveReady = finalizeResult.asset();
                if (publishedOriginalId != null && !Objects.equals(publishedOriginalId, liveReady.getFileNodeId())) {
                    deleteDerivedQuietly(ownerUserId, publishedOriginalId);
                }
                if (publishedThumbId != null && !Objects.equals(publishedThumbId, liveReady.getThumbFileId())) {
                    deleteDerivedQuietly(ownerUserId, publishedThumbId);
                }
                abortStagedIngressQuietly(ingressItemId, "BACKDROP_ALREADY_READY", "背景素材已由其他任务发布");
                log.info("背景素材已处于 READY，跳过重复发布并回收冗余产物: userId={}, assetId={}",
                        ownerUserId, assetId);
                return;
            }
            // 隔离桶对象只是暂存副本：删除失败不影响业务一致性，由保留期回收兜底。
            try {
                ingressStagingService.releaseObject(ingressItemId);
            } catch (RuntimeException cleanupException) {
                log.warn("背景素材隔离对象清理失败,等待保留期回收: assetId={}, ingressId={}",
                        assetId, ingressItemId, cleanupException);
            }
            log.info("背景素材异步发布完成: userId={}, assetId={}", ownerUserId, assetId);
        } catch (IOException ex) {
            deletePublishedOnFailure(ownerUserId, assetId, publishedNodeId, thumbNodeId);
            // 暂存对象读取 IO 异常属于瞬态故障：保持 PROCESSING 状态交由重试与死信终态收敛，避免首错即置 FAILED 导致重试误判成功。
            throw new BusinessException(ErrorCode.FILE_UPLOAD_FAILED, "背景素材暂存对象读取失败");
        } catch (RuntimeException ex) {
            // 不在此处拆事务提前写 FAILED：统一由 BackdropScanRetryService.handleFailure 在单事务内
            // 原子落 DLQ、写精确 failReason 并释放预留，避免资产与任务状态分裂窗口引发竞态。
            deletePublishedOnFailure(ownerUserId, assetId, publishedNodeId, thumbNodeId);
            throw ex;
        } catch (Error error) {
            deletePublishedOnFailure(ownerUserId, assetId, publishedNodeId, thumbNodeId);
            throw error;
        } finally {
            deleteStagingQuietly(stagingFile);
        }
    }

    private void deletePublishedOnFailure(UUID ownerUserId, UUID assetId, UUID publishedNodeId, UUID thumbNodeId) {
        // DerivedAssetStorageService.store 按确定性路径 upsert，并发 Worker 可能共享同一 FileNode UUID：
        // 若另一 Worker 已将资产提交为 READY，绝不能删除线上 READY 资产正在引用的原片或缩略图节点。
        BackdropAsset current = null;
        try {
            current = backdropAssetRepository.findById(assetId).orElse(null);
        } catch (RuntimeException ex) {
            log.warn("发布失败回读资产状态失败，跳过派生清理等待对账兜底: assetId={}", assetId, ex);
            return;
        }
        boolean liveReady = current != null && current.getStatus() == BackdropAssetStatus.READY;
        if (!liveReady || !Objects.equals(publishedNodeId, current.getFileNodeId())) {
            deleteDerivedQuietly(ownerUserId, publishedNodeId);
        }
        if (!liveReady || !Objects.equals(thumbNodeId, current.getThumbFileId())) {
            deleteDerivedQuietly(ownerUserId, thumbNodeId);
        }
    }

    private String extensionOf(String originalFileName) {
        if (originalFileName == null) {
            return "bin";
        }
        int dotIndex = originalFileName.lastIndexOf('.');
        return dotIndex < 0 || dotIndex == originalFileName.length() - 1
                ? "bin"
                : originalFileName.substring(dotIndex + 1);
    }

    private void enforceSizeLimit(long actualBytes, DetectedMedia media, String clientExtension) {
        enforceExtensionMatchesMedia(media, clientExtension);
        long maxBytes = media.mediaType() == BackdropMediaType.VIDEO
                ? runtimeConfigService.maxVideoBytes()
                : runtimeConfigService.maxImageBytes();
        if (actualBytes > maxBytes) {
            throw new BusinessException(ErrorCode.BACKDROP_FILE_TOO_LARGE,
                    "背景素材文件过大,上限为 " + maxBytes + " 字节");
        }
    }

    private void enforceExtensionMatchesMedia(DetectedMedia media, String clientExtension) {
        boolean clientIsImage = IMAGE_EXTENSIONS.contains(clientExtension);
        boolean clientIsVideo = VIDEO_EXTENSIONS.contains(clientExtension);
        if (media.mediaType() == BackdropMediaType.VIDEO && clientIsImage
                || media.mediaType() != BackdropMediaType.VIDEO && clientIsVideo) {
            throw new BusinessException(ErrorCode.BACKDROP_UNSUPPORTED_FORMAT, "文件扩展名与实际内容不一致");
        }
    }

    private DetectedMedia detectMedia(Path stagingFile, String clientExtension) throws IOException {
        byte[] head;
        try (InputStream input = Files.newInputStream(stagingFile)) {
            head = input.readNBytes(32);
        }
        DetectedMedia media = detectByMagic(head);
        if (media == null) {
            throw new BusinessException(ErrorCode.BACKDROP_UNSUPPORTED_FORMAT,
                    "仅支持 JPG/PNG/WebP/GIF 图片或 MP4/WebM/MOV 视频");
        }
        return media;
    }

    private DetectedMedia detectByMagic(byte[] head) {
        if (head.length >= 3 && head[0] == (byte) 0xFF && head[1] == (byte) 0xD8 && head[2] == (byte) 0xFF) {
            return new DetectedMedia(BackdropMediaType.IMAGE, "image/jpeg", "jpg");
        }
        if (matchesAt(head, 0, new byte[]{(byte) 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A})) {
            return new DetectedMedia(BackdropMediaType.IMAGE, "image/png", "png");
        }
        if (matchesAt(head, 0, "GIF87a".getBytes(StandardCharsets.US_ASCII))
                || matchesAt(head, 0, "GIF89a".getBytes(StandardCharsets.US_ASCII))) {
            return new DetectedMedia(BackdropMediaType.GIF, "image/gif", "gif");
        }
        if (head.length >= 12
                && matchesAt(head, 0, "RIFF".getBytes(StandardCharsets.US_ASCII))
                && matchesAt(head, 8, "WEBP".getBytes(StandardCharsets.US_ASCII))) {
            return new DetectedMedia(BackdropMediaType.IMAGE, "image/webp", "webp");
        }
        if (head.length >= 12 && matchesAt(head, 4, "ftyp".getBytes(StandardCharsets.US_ASCII))) {
            String majorBrand = new String(head, 8, 4, StandardCharsets.US_ASCII);
            if ("qt  ".equals(majorBrand)) {
                return new DetectedMedia(BackdropMediaType.VIDEO, "video/quicktime", "mov");
            }
            if (MP4_VIDEO_MAJOR_BRANDS.contains(majorBrand)) {
                return new DetectedMedia(BackdropMediaType.VIDEO, "video/mp4", "mp4");
            }
            return null;
        }
        if (head.length >= 4
                && head[0] == 0x1A && head[1] == 0x45 && head[2] == (byte) 0xDF && head[3] == (byte) 0xA3) {
            return new DetectedMedia(BackdropMediaType.VIDEO, "video/webm", "webm");
        }
        return null;
    }

    private boolean matchesAt(byte[] bytes, int offset, byte[] expected) {
        if (bytes.length < offset + expected.length) {
            return false;
        }
        for (int index = 0; index < expected.length; index++) {
            if (bytes[offset + index] != expected[index]) {
                return false;
            }
        }
        return true;
    }

    private String extractClientExtension(String originalFileName) {
        String fileName = originalFileName == null ? "" : originalFileName;
        int separatorIndex = Math.max(fileName.lastIndexOf('/'), fileName.lastIndexOf('\\'));
        if (separatorIndex >= 0) {
            fileName = fileName.substring(separatorIndex + 1);
        }
        int dotIndex = fileName.lastIndexOf('.');
        if (dotIndex < 0 || dotIndex == fileName.length() - 1) {
            throw new BusinessException(ErrorCode.BACKDROP_UNSUPPORTED_FORMAT, "无法识别的文件扩展名");
        }
        String extension = fileName.substring(dotIndex + 1).toLowerCase(Locale.ROOT);
        if (!IMAGE_EXTENSIONS.contains(extension) && !VIDEO_EXTENSIONS.contains(extension)) {
            throw new BusinessException(ErrorCode.BACKDROP_UNSUPPORTED_FORMAT,
                    "仅支持 JPG/PNG/WebP/GIF 图片或 MP4/WebM/MOV/M4V 视频");
        }
        return extension;
    }

    private String resolveTitle(String clientFileName) {
        String fileName = clientFileName == null ? "" : clientFileName;
        int separatorIndex = Math.max(fileName.lastIndexOf('/'), fileName.lastIndexOf('\\'));
        if (separatorIndex >= 0) {
            fileName = fileName.substring(separatorIndex + 1);
        }
        int dotIndex = fileName.lastIndexOf('.');
        if (dotIndex > 0) {
            fileName = fileName.substring(0, dotIndex);
        }
        String title = fileName.trim();
        if (title.isEmpty()) {
            return DEFAULT_TITLE;
        }
        return title.length() > 200 ? title.substring(0, 200) : title;
    }

    private BackdropAssetDto toDto(BackdropAsset asset) {
        // 默认下发原片:不擅自降质;客户端可选本地缓存降低网络抖动。
        FileDownloadUrlDto content = safeDownloadUrl(asset.getOwnerUserId(), asset.getFileNodeId());
        FileDownloadUrlDto thumb = safeDownloadUrl(asset.getOwnerUserId(), asset.getThumbFileId());
        return toDto(asset, content, thumb);
    }

    private BackdropAssetDto toDto(
            BackdropAsset asset,
            Map<UUID, FileDownloadUrlDto> urls
    ) {
        FileDownloadUrlDto content = asset.getFileNodeId() == null
                ? null
                : urls.get(asset.getFileNodeId());
        FileDownloadUrlDto thumb = asset.getThumbFileId() == null
                ? null
                : urls.get(asset.getThumbFileId());
        return toDto(asset, content, thumb);
    }

    private BackdropAssetDto toDto(
            BackdropAsset asset,
            FileDownloadUrlDto content,
            FileDownloadUrlDto thumb
    ) {
        return new BackdropAssetDto(
                asset.getId(),
                asset.getTitle(),
                asset.getMediaType().getValue(),
                asset.getStatus().name(),
                asset.getFailReason(),
                content == null ? null : content.downloadUrl(),
                content == null ? null : content.expiresAt(),
                thumb == null ? null : thumb.downloadUrl(),
                thumb == null ? null : thumb.expiresAt(),
                asset.getWidth(),
                asset.getHeight(),
                asset.getDurationMs(),
                asset.getFileSize(),
                asset.getUpdatedAt(),
                asset.getVideoCodec(),
                BackdropWebPlaybackPolicy.isWebPlayable(asset.getVideoCodec())
        );
    }

    private FileDownloadUrlDto safeDownloadUrl(UUID ownerUserId, UUID fileId) {
        if (fileId == null) {
            return null;
        }
        try {
            return fileQueryService.createDownloadUrlAs(ownerUserId, fileId);
        } catch (RuntimeException ex) {
            log.warn("背景素材签名 URL 生成失败: userId={}, fileId={}", ownerUserId, fileId, ex);
            return null;
        }
    }

    private boolean isWebpEnabled() {
        return webpThumbnailEncoder != null && webpThumbnailEncoder.isAvailable();
    }

    private void deleteStagingQuietly(Path stagingFile) {
        tempStagingPort.deleteQuietly(stagingFile);
    }

    /**
     * 魔数探测结果。
     *
     * @param mediaType 媒体类型
     * @param mimeType 规范化 MIME
     * @param extension 规范化扩展名
     */
    private record DetectedMedia(BackdropMediaType mediaType, String mimeType, String extension) {
    }

    /**
     * 服务端解析的展示尺寸。
     *
     * @param width 宽度像素
     * @param height 高度像素
     */
    private record ImageDimensions(int width, int height) {
    }

    private record StreamStageResult(long writtenBytes, String sha256) {
    }

    private record FinalizeResult(BackdropAsset asset, boolean newlyPublished) {
    }
}
